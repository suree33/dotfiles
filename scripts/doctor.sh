#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

query_failed() {
  echo "error: could not read $1; run it by hand to see why" >&2
  exit 2
}

joined() {
  nix eval --raw --file flake.nix "nixConfig.$1" --apply 'builtins.concatStringsSep " "'
}

user=${USER:-$(id -un)}
trusted_out=$(nix config show trusted-users) || query_failed "nix config show trusted-users"
groups_out=$(id -Gn "$user") || query_failed "id -Gn $user"
read -r -a trusted <<<"$trusted_out"
read -r -a groups <<<"$groups_out"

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

missing() {
  local allowed=" $1 " item out=()
  read -r -a items <<<"$2"
  for item in "${items[@]}"; do
    [[ $allowed == *" $item "* ]] || out+=("$item")
  done
  echo "${out[*]}"
}

# 信頼されていないユーザーでも、daemon が URL と鍵を許していればキャッシュは使える
flake_subs=$(joined extra-substituters) || query_failed "nixConfig.extra-substituters in flake.nix"
flake_keys=$(joined extra-trusted-public-keys) || query_failed "nixConfig.extra-trusted-public-keys in flake.nix"
daemon_subs=$(nix config show trusted-substituters) || query_failed "nix config show trusted-substituters"
daemon_keys=$(nix config show trusted-public-keys) || query_failed "nix config show trusted-public-keys"
missing_subs=$(missing "$daemon_subs" "$flake_subs")
missing_keys=$(missing "$daemon_keys" "$flake_keys")

if [[ -z $missing_subs && -z $missing_keys ]]; then
  echo "ok: the daemon allows every substituter and key the flake asks for"
  exit 0
fi

case "$(uname -s)" in
  Darwin) restart="sudo launchctl kickstart -k system/org.nixos.nix-daemon" ;;
  *) restart="sudo systemctl restart nix-daemon" ;;
esac

cat >&2 <<EOF
ng: $user is not a trusted Nix user (trusted-users = ${trusted[*]}),
and the daemon does not allow ${missing_subs:+substituters [$missing_subs] }${missing_keys:+keys [$missing_keys]}
Nix ignores the flake's extra-substituters ("ignoring untrusted substituter"), so builds skip the binary cache.
Fix:
  sudoedit /etc/nix/nix.conf   # trusted-users = ${trusted[*]} $user
  $restart
EOF
exit 1
