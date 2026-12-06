#!/usr/bin/env bash
set -euo pipefail

user=${USER:-$(id -un)}
read -r -a trusted <<<"$(nix config show trusted-users)"
read -r -a groups <<<"$(id -Gn "$user")"

is_trusted() {
  local entry group
  for entry in "${trusted[@]}"; do
    [[ $entry == "*" || $entry == "$user" ]] && return 0
    if [[ $entry == @* ]]; then
      for group in "${groups[@]}"; do
        [[ "@$group" == "$entry" ]] && return 0
      done
    fi
  done
  return 1
}

if is_trusted; then
  echo "ok: $user is a trusted Nix user; the flake's extra-substituters are used"
  exit 0
fi

case "$(uname -s)" in
  Darwin) restart="sudo launchctl kickstart -k system/org.nixos.nix-daemon" ;;
  *) restart="sudo systemctl restart nix-daemon" ;;
esac

cat >&2 <<EOF
ng: $user is not a trusted Nix user (trusted-users = ${trusted[*]})
Nix ignores the flake's extra-substituters ("ignoring untrusted substituter"), so builds skip the binary cache.
Fix:
  sudoedit /etc/nix/nix.conf   # trusted-users = ${trusted[*]} $user
  $restart
EOF
exit 1
