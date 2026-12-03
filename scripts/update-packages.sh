#!/usr/bin/env bash
# 自作パッケージ（.config/nix/packages/<name>）を nix-update で最新版へ上げる。
#
# - 対象は、このマシンの system で flake の packages に出ているもの（meta.platforms で決まる）。
# - passthru.skipUpdate = true のパッケージは飛ばす。
# - 版が上がったら、そのパッケージをこのマシンでビルドして確かめる。
#   nix-update かビルドが失敗したら、そのパッケージのファイルを HEAD に戻して次へ進む。
# - 1つでも失敗があれば最後に一覧を出して非0で終わる（成功した分の変更は残す）。
# - 引数でパッケージ名を渡すと、それだけを対象にする。

set -uo pipefail

cd "$(git rev-parse --show-toplevel)"

pkg_root=".config/nix/packages"
system="$(nix eval --raw --impure --expr builtins.currentSystem)"
# flake.lock の nixpkgs に入っている nix-update を使う（registry の最新に引きずられない）
nix_update=(nix run --inputs-from . nixpkgs#nix-update --)

if [ "$#" -gt 0 ]; then
  names=("$@")
else
  mapfile -t names < <(nix eval --json ".#packages.${system}" --apply builtins.attrNames | jq -r '.[]')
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

  if ! "${nix_update[@]}" --flake "${name}"; then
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
