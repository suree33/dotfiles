#!/usr/bin/env bash

set -uo pipefail

cd "$(git rev-parse --show-toplevel)" || exit 1

pkg_root="nix/packages"
system="$(nix eval --raw --impure --expr builtins.currentSystem)"
# nix-update は --flake でも updateScript で <nixpkgs> を参照するので、固定したソースをストアに取得する。
nixpkgs="$(nix flake prefetch --json --inputs-from . nixpkgs | jq -er .storePath)" || exit 1
nix_update=(nix run --inputs-from . nixpkgs#nix-update --)

names=()
if [ "$#" -gt 0 ]; then
  names=("$@")
else
  package_names="$(nix eval --json ".#packages.${system}" --apply builtins.attrNames | jq -r '.[]')" || {
    echo "update-packages: パッケージ一覧の取得に失敗しました" >&2
    exit 1
  }
  if [ -n "${package_names}" ]; then
    mapfile -t names <<<"${package_names}"
  fi
fi

if [ "${#names[@]}" -eq 0 ]; then
  echo "update-packages: ${system} 向けの自作パッケージはありません"
  exit 0
fi

failed=()
updated=()

restore() {
  git restore --source=HEAD --staged --worktree -- "${pkg_root}/$1" 2>/dev/null || true
}

for name in "${names[@]}"; do
  dir="${pkg_root}/${name}"
  if [ ! -f "${dir}/default.nix" ]; then
    echo "update-packages: ${dir}/default.nix がありません" >&2
    failed+=("${name} (not found)")
    continue
  fi

  if [ "$(nix eval ".#packages.${system}.${name}.passthru.skipUpdate" 2>/dev/null || echo false)" = "true" ]; then
    echo "==> ${name}: skipUpdate のため飛ばします"
    continue
  fi

  before="$(nix eval --raw ".#packages.${system}.${name}.version")"
  echo "==> ${name} (${before})"

  if ! NIX_PATH="nixpkgs=${nixpkgs}" "${nix_update[@]}" --flake --use-update-script "${name}"; then
    echo "update-packages: ${name}: nix-update に失敗したので元に戻します" >&2
    restore "${name}"
    failed+=("${name} (nix-update)")
    continue
  fi

  if git diff --quiet -- "${dir}"; then
    echo "    最新です"
    continue
  fi

  after="$(nix eval --raw ".#packages.${system}.${name}.version")"
  echo "    ${before} -> ${after}: ビルドして確かめます"
  if ! nix build --no-link -L ".#packages.${system}.${name}"; then
    echo "update-packages: ${name}: ${after} のビルドに失敗したので ${before} に戻します" >&2
    restore "${name}"
    failed+=("${name} (build ${after})")
    continue
  fi
  updated+=("${name} ${before} -> ${after}")
done

if [ "${#updated[@]}" -gt 0 ]; then
  echo
  echo "更新したパッケージ:"
  printf '  %s\n' "${updated[@]}"
fi

if [ "${#failed[@]}" -gt 0 ]; then
  echo
  echo "更新できなかったパッケージ（元の版のまま）:" >&2
  printf '  %s\n' "${failed[@]}" >&2
  exit 1
fi
