set shell := ["bash", "-cu"]

default:
  @just --list

switch *args:
  home-manager switch --flake . -b hm-backup {{args}}
  just refresh-fish-completions

dry-run *args:
  home-manager switch --flake . --dry-run {{args}}

refresh-fish-completions:
  ./scripts/refresh-fish-completions.sh

build-ci:
  nix build --no-link .#darwinConfigurations.ci-mac.system

news *args:
  home-manager news --flake . {{args}}

clean:
  nix-collect-garbage --delete-older-than 7d

update *args:
  nix flake update {{args}}

# 自作パッケージ（nix/packages）を最新版へ。名前を渡すとそれだけ
update-packages *names:
  ./scripts/update-packages.sh {{names}}

# CI（.github/workflows/upgrade.yaml）も main に push するので、未 push のコミットは rebase で載せ直して pull する
sync:
  #!/usr/bin/env bash
  set -euo pipefail
  if [ -n "$(git status --porcelain)" ]; then
    echo "sync: 未コミットの変更があります。先にコミットか退避をしてください" >&2
    git status --short >&2
    exit 1
  fi
  git pull --rebase

push-lock:
  #!/usr/bin/env bash
  set -euo pipefail
  git add -u -- flake.lock nix/packages
  if ! git diff --cached --quiet; then git commit -m "chore(nix): upgrade" && git push; fi

# lock と自作パッケージの更新は CI が行うので、取り込んで適用する
upgrade:
  just sync
  just switch
  just clean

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
