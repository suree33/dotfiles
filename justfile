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

# 作業中の変更を upgrade のコミットに混ぜないよう、きれいな状態で pull する
sync:
  #!/usr/bin/env bash
  set -euo pipefail
  if [ -n "$(git status --porcelain)" ]; then
    echo "sync: 未コミットの変更があります。先にコミットか退避をしてください" >&2
    git status --short >&2
    exit 1
  fi
  git pull --ff-only

push-lock:
  #!/usr/bin/env bash
  set -euo pipefail
  git add -u -- flake.lock nix/packages
  if ! git diff --cached --quiet; then git commit -m "chore(nix): upgrade" && git push; fi

upgrade *args:
  #!/usr/bin/env bash
  set -euo pipefail
  just sync
  just update {{args}}
  # 失敗したパッケージは元の版に戻っているので、残りの更新は続ける
  packages_ok=true
  just update-packages || packages_ok=false
  just switch
  just push-lock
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
