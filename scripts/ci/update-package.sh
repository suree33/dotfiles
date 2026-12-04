#!/usr/bin/env bash
# 自作パッケージを 1 つ更新し、変わったら更新案を $PROPOSAL_DIR に書く。
# PR は出さない。App のトークンを持つ publish ジョブ（scripts/ci/publish-updates.sh）が出す。
#
#   PROPOSAL_DIR=... scripts/ci/update-package.sh <name>
#
# 出力: $PROPOSAL_DIR/{title,body.md,changes.patch}、$GITHUB_OUTPUT に updated=true|false

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

name="$1"
dir="nix/packages/${name}"
system="$(nix eval --raw --impure --expr builtins.currentSystem)"
attr=".#packages.${system}.${name}"

before="$(nix eval --raw "${attr}.version")"
# 失敗すると元の版に戻して非 0 で終わるので、そのまま落とす
./scripts/update-packages.sh "${name}"

if git diff --quiet -- "${dir}"; then
  echo "updated=false" >>"${GITHUB_OUTPUT:-/dev/stdout}"
  exit 0
fi

after="$(nix eval --raw "${attr}.version")"
mkdir -p "${PROPOSAL_DIR}"
printf 'chore(nix): update %s (%s → %s)\n' "${name}" "${before}" "${after}" >"${PROPOSAL_DIR}/title"
cat >"${PROPOSAL_DIR}/body.md" <<EOF
Automated update of package \`${name}\` via \`nix-update\`.

## Changes
- **${name}**: \`${before}\` :arrow_right: \`${after}\` (built on ${system})

---
This PR was automatically created by the package update workflow.
EOF
git diff --binary -- "${dir}" >"${PROPOSAL_DIR}/changes.patch"
echo "updated=true" >>"${GITHUB_OUTPUT:-/dev/stdout}"
