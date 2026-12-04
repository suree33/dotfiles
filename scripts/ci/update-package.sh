#!/usr/bin/env bash

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

name="$1"
dir="nix/packages/${name}"
system="$(nix eval --raw --impure --expr builtins.currentSystem)"
attr=".#packages.${system}.${name}"

before="$(nix eval --raw "${attr}.version")"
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
