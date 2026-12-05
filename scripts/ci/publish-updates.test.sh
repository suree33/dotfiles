#!/usr/bin/env bash

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="${1:-${root}/scripts/ci/publish-updates.sh}"
script="$(cd "$(dirname "${script}")" && pwd)/$(basename "${script}")"
transcript="${2:-}"

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME='CI test'
export GIT_AUTHOR_EMAIL='ci@example.invalid'
export GIT_COMMITTER_NAME='CI test'
export GIT_COMMITTER_EMAIL='ci@example.invalid'

declare -i failures=0
declare -a record=()

origin="${tmp}/origin.git"
seed="${tmp}/seed"
git init --quiet --bare --initial-branch=main "${origin}"
git init --quiet --initial-branch=main "${seed}"
mkdir -p "${seed}/nix/packages/demo" "${seed}/nix/packages/other"
cat >"${seed}/nix/packages/demo/default.nix" <<'NIX'
{ fetchurl, stdenv }:

stdenv.mkDerivation rec {
  pname = "demo";
  version = "1.0.0";

  src = fetchurl {
    url = "https://example.invalid/demo-${version}.tar.gz";
    hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };

  meta.description = "demo package";
}
NIX
cat >"${seed}/nix/packages/other/default.nix" <<'NIX'
{ stdenv }:

stdenv.mkDerivation {
  pname = "other";
  version = "2.0.0";
}
NIX
cat >"${seed}/flake.lock" <<'JSON'
{
  "nodes": {
    "root": {
      "inputs": {}
    }
  },
  "root": "root",
  "version": 7
}
JSON
git -C "${seed}" add --all
git -C "${seed}" commit --quiet -m 'fixture'
git -C "${seed}" remote add origin "${origin}"
git -C "${seed}" push --quiet origin main

mkdir -p "${tmp}/bin"
cat >"${tmp}/bin/gh" <<'GH'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
  "pr list"*) exit 0 ;;
  "pr create"*) printf 'https://example.invalid/pull/1\n' ;;
  "pr merge"*) exit 0 ;;
  *)
    printf 'unexpected gh call: %s\n' "$*" >&2
    exit 1
    ;;
esac
GH
chmod +x "${tmp}/bin/gh"

build_patch() {
  local name="$1"
  shift
  local work="${tmp}/patch-${name}" change file expression
  rm -rf "${work}"
  git clone --quiet "${origin}" "${work}"
  for change in "$@"; do
    file="${change%%|*}"
    expression="${change#*|}"
    sed -i "${expression}" "${work}/${file}"
  done
  git -C "${work}" diff >"${tmp}/${name}.patch"
  rm -rf "${work}"
}

build_new_file_patch() {
  local name="$1" file="$2"
  local work="${tmp}/patch-${name}"
  rm -rf "${work}"
  git clone --quiet "${origin}" "${work}"
  mkdir -p "$(dirname "${work}/${file}")"
  printf '{ }:\n{ }\n' >"${work}/${file}"
  git -C "${work}" add --intent-to-add "${file}"
  git -C "${work}" diff >"${tmp}/${name}.patch"
  rm -rf "${work}"
}

demo='nix/packages/demo/default.nix'
build_patch success \
  "${demo}|s/1\\.0\\.0/1.0.1/" \
  "${demo}|s/AAAA/BBBB/"
build_patch downgrade "${demo}|s/1\\.0\\.0/0.9.0/"
build_patch prerelease "${demo}|s/1\\.0\\.0/1.1.0-rc1/"
build_patch invalid-hash "${demo}|s/AAAA/AA!A/"
build_patch unrelated-line "${demo}|s/\"demo\"/\"demo2\"/"
build_patch outside-package-path 'nix/packages/other/default.nix|s/2\.0\.0/2.0.1/'
build_patch flake-lock 'flake.lock|s/"version": 7/"version": 6/'
build_patch flake-outside-path "${demo}|s/1\\.0\\.0/1.0.1/"
build_new_file_patch added-file "${demo%default.nix}extra.nix"
build_new_file_patch missing-package 'nix/packages/missing/default.nix'

prepare_mode_patch() {
  local work="${tmp}/patch-file-mode"
  rm -rf "${work}"
  git clone --quiet "${origin}" "${work}"
  chmod +x "${work}/nix/packages/demo/default.nix"
  git -C "${work}" diff >"${tmp}/file-mode.patch"
  rm -rf "${work}"
}
prepare_mode_patch

build_proposal() {
  local name="$1" root_dir="$2" target
  case "${name}" in
    invalid-branch) target="${root_dir}/demo" ;;
    flake-lock | flake-outside-path) target="${root_dir}/update-flake-nixpkgs" ;;
    missing-package) target="${root_dir}/update-package-missing" ;;
    *) target="${root_dir}/update-package-demo" ;;
  esac
  mkdir -p "${target}"
  printf '%s\n' 'chore(nix): update demo' >"${target}/title"
  printf 'Automated update.\n' >"${target}/body.md"
  cp "${tmp}/success.patch" "${target}/changes.patch"
  case "${name}" in
    symlink-title)
      printf '%s\n' 'chore(nix): update demo' >"${target}/title.real"
      rm "${target}/title"
      ln -s title.real "${target}/title"
      ;;
    empty-patch) : >"${target}/changes.patch" ;;
    binary-patch)
      printf 'diff --git a/x b/x\nGIT binary patch\nliteral 0\n' >"${target}/changes.patch"
      ;;
    closing-keyword)
      printf '%s\n\n%s\n' 'chore(nix): update demo' 'Fixes #12' >"${target}/title"
      ;;
    *)
      if [ -f "${tmp}/${name}.patch" ]; then cp "${tmp}/${name}.patch" "${target}/changes.patch"; fi
      ;;
  esac
}

run_case() {
  local name="$1" kind="$2" expected_status="$3" expected_message="$4"
  local work="${tmp}/work-${name}" proposals="${tmp}/proposals-${name}" output status
  rm -rf "${work}" "${proposals}"
  git clone --quiet "${origin}" "${work}"
  build_proposal "${name}" "${proposals}"
  output="$(cd "${work}" && PATH="${tmp}/bin:${PATH}" bash "${script}" "${kind}" "${proposals}" 2>&1)"
  status=$?
  record+=("### ${name} exit=${status}" "${output}")
  if [ "${status}" -ne "${expected_status}" ]; then
    failures+=1
    printf 'FAIL %s: exit %s, want %s\n%s\n' "${name}" "${status}" "${expected_status}" "${output}"
    return 1
  fi
  if [ -n "${expected_message}" ] && ! grep -Fq -- "${expected_message}" <<<"${output}"; then
    failures+=1
    printf 'FAIL %s: output lacks %s\n%s\n' "${name}" "${expected_message}" "${output}"
    return 1
  fi
  printf 'ok %s exit=%s\n' "${name}" "${status}"
}

run_case invalid-branch package 1 'ブランチ名として受け付けません'
run_case empty-patch package 1 '差分が空です'
run_case symlink-title package 1 'title が通常ファイルではありません'
run_case binary-patch package 1 'バイナリ形式のパッチは受け付けません'
run_case closing-keyword package 1 'Issue を閉じるキーワードがあります'
run_case outside-package-path package 1 '受け付けない変更です'
run_case added-file package 1 '受け付けない変更です'
run_case file-mode package 1 '受け付けない変更です'
run_case missing-package package 1 'main に無いパッケージです'
run_case downgrade package 1 '版とハッシュの行の値のほか'
run_case prerelease package 1 '版とハッシュの行の値のほか'
run_case invalid-hash package 1 '版とハッシュの行の値のほか'
run_case unrelated-line package 1 '版とハッシュの行の値のほか'
run_case flake-outside-path flake 1 '受け付けない変更です'
run_case success package 0 ''
run_case flake-lock flake 0 ''

if ! git -C "${origin}" rev-parse --verify --quiet refs/heads/update-package-demo >/dev/null; then
  failures+=1
  echo 'FAIL success: branch was not pushed'
else
  pushed='refs/heads/update-package-demo'
  if ! git -C "${origin}" show "${pushed}:nix/packages/demo/default.nix" | grep -Fq 'version = "1.0.1";'; then
    failures+=1
    echo 'FAIL success: version was not updated on the branch'
  fi
  if [ "$(git -C "${origin}" log -1 --format=%s "${pushed}")" != 'chore(nix): update demo' ]; then
    failures+=1
    echo 'FAIL success: commit subject is not the proposal title'
  fi
fi

if [ -n "${transcript}" ]; then
  printf '%s\n' "${record[@]}" >"${transcript}"
fi

if [ "${failures}" -gt 0 ]; then
  printf '%s checks failed\n' "${failures}"
  exit 1
fi
echo 'publish-updates regression checks passed'
