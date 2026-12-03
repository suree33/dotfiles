set shell := ["bash", "-cu"]

# 別の flake がこの repo を input にして構成を組むマシンでは、その flake の場所がこのファイルに書いてある。
# そのときはその flake を入口にし、この repo の作業ツリーを dotfiles input として渡す
entry_file := home_directory() / ".config/dotfiles/entry-flake"
entry := if path_exists(entry_file) == "true" { trim(read(entry_file)) } else { "" }
flake := if entry != "" { entry + " --override-input dotfiles git+file://" + justfile_directory() + " --no-write-lock-file" } else { "." }

default:
  @just --list

switch *args:
  home-manager switch --flake {{flake}} -b hm-backup {{args}}
  just refresh-fish-completions

darwin-switch *args:
  sudo darwin-rebuild switch --flake {{flake}} {{args}}

[macos]
sys-switch:
  just darwin-switch
  just switch

[linux]
sys-switch:
  just switch

dry-run *args:
  home-manager switch --flake {{flake}} --dry-run {{args}}

refresh-fish-completions:
  ./scripts/refresh-fish-completions.sh

build-ci:
  home-manager build --flake .#ci-mac

news *args:
  home-manager news --flake {{flake}} {{args}}

clean:
  nix-collect-garbage --delete-older-than 7d

update *args:
  nix flake update {{args}}

# 自作パッケージ（.config/nix/packages）を最新版へ。名前を渡すとそれだけ
update-packages *names:
  ./scripts/update-packages.sh {{names}}

upgrade *args:
  #!/usr/bin/env bash
  set -euo pipefail
  # 作業中の変更を upgrade のコミットに混ぜない
  for repo in . {{entry}}; do
    if [ -n "$(git -C "$repo" status --porcelain)" ]; then
      echo "upgrade: $repo に未コミットの変更があります。先にコミットか退避をしてください" >&2
      git -C "$repo" status --short >&2
      exit 1
    fi
    git -C "$repo" pull
  done
  just update {{args}}
  if [ -n "{{entry}}" ]; then nix flake update --flake "{{entry}}"; fi
  # 失敗したパッケージは元の版に戻っているので、残りの更新は続ける
  packages_ok=true
  just update-packages || packages_ok=false
  just sys-switch
  git add -u -- flake.lock .config/nix/packages
  if ! git diff --cached --quiet; then git commit -m "chore(nix): upgrade" && git push; fi
  if [ -n "{{entry}}" ]; then
    # push した dotfiles を指すように入口の flake の lock を更新する
    nix flake update dotfiles --flake "{{entry}}"
    git -C "{{entry}}" add flake.lock
    if ! git -C "{{entry}}" diff --cached --quiet; then git -C "{{entry}}" commit -m "chore(nix): upgrade" && git -C "{{entry}}" push; fi
  fi
  just clean
  if [ "$packages_ok" = false ]; then
    echo "upgrade: 更新できなかった自作パッケージがあります（上の一覧を参照）" >&2
    exit 1
  fi

alias up := upgrade

fmt *args:
  nixfmt {{ if args == "" { "$(git ls-files -co --exclude-standard '*.nix')" } else { args } }}

fmt-check *args:
  nixfmt --check {{ if args == "" { "$(git ls-files -co --exclude-standard '*.nix')" } else { args } }}

lint *args:
  statix check {{ if args == "" { "" } else { "-- " + args } }}
  deadnix {{ if args == "" { "." } else { args } }}

ci *args:
  just fmt {{args}}
  just lint {{args}}
  just leak-check

# 公開してはいけない語が入っていないか調べる（語の一覧は入口の flake の repo にだけ置く）
leak-check:
  if [ -n "{{entry}}" ] && [ -x "{{entry}}/scripts/leak-check.sh" ]; then "{{entry}}/scripts/leak-check.sh" "{{justfile_directory()}}"; fi
