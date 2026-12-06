#!/usr/bin/env bash
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/doctor.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

stub() {
  cat >"$tmp/nix" <<EOF
#!/bin/sh
echo "$1"
EOF
  cat >"$tmp/id" <<EOF
#!/bin/sh
echo "$2"
EOF
  chmod +x "$tmp/nix" "$tmp/id"
}

expect() {
  local want=$1 trusted=$2 groups=$3 rc=0
  stub "$trusted" "$groups"
  USER=alice PATH="$tmp:$PATH" bash "$script" >"$tmp/out" 2>&1 || rc=$?
  if [[ $want == ok && $rc -ne 0 ]] || [[ $want == ng && $rc -eq 0 ]]; then
    echo "doctor: trusted-users='$trusted' groups='$groups': want $want, got rc=$rc" >&2
    cat "$tmp/out" >&2
    exit 1
  fi
  if [[ $want == ng ]] && ! grep -qF "trusted-users = $trusted alice" "$tmp/out"; then
    echo "doctor: the fix line is missing" >&2
    cat "$tmp/out" >&2
    exit 1
  fi
}

expect ok "root alice" "alice"
expect ok "*" "alice"
expect ok "root @wheel" "alice wheel"
expect ng "root" "alice"
expect ng "root @wheel" "alice staff"

echo 'doctor checks passed'
