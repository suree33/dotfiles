#!/usr/bin/env bash
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/doctor.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

cat >"$tmp/nix" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  *"show trusted-users"*) [[ ${FAIL:-} == users ]] && exit 1; echo "$TRUSTED" ;;
  *"show trusted-substituters"*) echo "$DAEMON_SUBS" ;;
  *"show trusted-public-keys"*) echo "$DAEMON_KEYS" ;;
  *extra-substituters*) printf 'https://a https://b' ;;
  *extra-trusted-public-keys*) printf 'a:1 b:2' ;;
  *) exit 1 ;;
esac
EOF
cat >"$tmp/id" <<'EOF'
#!/bin/sh
echo "$GROUPS_OUT"
EOF
chmod +x "$tmp/nix" "$tmp/id"

expect() {
  local want=$1 rc=0
  shift
  env USER=alice PATH="$tmp:$PATH" DAEMON_SUBS="" DAEMON_KEYS="" FAIL="" "$@" bash "$script" >"$tmp/out" 2>&1 || rc=$?
  local got=ok
  ((rc == 1)) && got=ng
  ((rc == 2)) && got=error
  ((rc > 2)) && got="rc=$rc"
  if [[ $got != "$want" ]]; then
    echo "doctor: $*: want $want, got $got" >&2
    cat "$tmp/out" >&2
    exit 1
  fi
  if [[ $want == ng ]] && ! grep -qF "trusted-users = root alice" "$tmp/out"; then
    echo "doctor: $*: the fix line is missing" >&2
    cat "$tmp/out" >&2
    exit 1
  fi
}

expect ok TRUSTED="root alice" GROUPS_OUT="alice"
expect ok TRUSTED="*" GROUPS_OUT="alice"
expect ok TRUSTED="root @wheel" GROUPS_OUT="alice wheel"
expect ng TRUSTED="root" GROUPS_OUT="alice"
expect ok TRUSTED="root" GROUPS_OUT="alice" DAEMON_SUBS="https://a https://b https://c" DAEMON_KEYS="a:1 b:2"
expect ng TRUSTED="root" GROUPS_OUT="alice" DAEMON_SUBS="https://a https://b" DAEMON_KEYS="a:1"
expect error TRUSTED="root" GROUPS_OUT="alice" FAIL=users

echo 'doctor checks passed'
