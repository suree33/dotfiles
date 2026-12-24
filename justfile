set shell := ["bash", "-cu"]

# レシピ一覧を表示する
default:
  @just --list

# Home Manager 設定を適用する。引数は home-manager に渡す
switch *args:
  home-manager switch --flake . -b hm-backup {{args}}
  just refresh-fish-completions

# 適用内容を確認する（dry-run）
dry-run *args:
  home-manager switch --flake . --dry-run {{args}}

# 管理している fish 補完を再生成する
refresh-fish-completions:
  ./scripts/refresh-fish-completions.sh

# Home Manager の更新情報を確認する
news *args:
  home-manager news --flake . {{args}}

# 7 日より古い Nix の世代を削除する
clean:
  nix-collect-garbage --delete-older-than 7d

# flake input を更新する。引数は nix flake update に渡す
update *args:
  nix flake update {{args}}

# 自作パッケージ（nix/packages）を最新版へ。名前を渡すとそれだけ
update-packages *names:
  ./scripts/update-packages.sh {{names}}

# 更新 PR（.github/workflows/update-*.yaml）が main にマージされるので、未 push のコミットは rebase で載せ直して pull する
sync:
  #!/usr/bin/env bash
  set -euo pipefail
  if [ -n "$(git status --porcelain)" ]; then
    echo "sync: 未コミットの変更があります。先にコミットか退避をしてください" >&2
    git status --short >&2
    exit 1
  fi
  git pull --rebase

# lock と自作パッケージの更新は CI が行うので、取り込んで適用する
upgrade:
  just sync
  just switch
  just clean

alias up := upgrade

# Nix と Python の書式を整える。引数がなければ全 .nix / .py ファイル
fmt *args:
  nixfmt {{ if args == "" { "$(git ls-files -co --exclude-standard '*.nix')" } else { args } }}
  ruff format --force-exclude {{ if args == "" { "$(git ls-files -co --exclude-standard '*.py')" } else { args } }}

# Nix と Python の書式を検査する。引数がなければ全 .nix / .py ファイル
fmt-check *args:
  nixfmt --check {{ if args == "" { "$(git ls-files -co --exclude-standard '*.nix')" } else { args } }}
  ruff format --check --force-exclude {{ if args == "" { "$(git ls-files -co --exclude-standard '*.py')" } else { args } }}

# statix と deadnix で Nix を、ruff で Python を lint する。引数で対象を絞れる
lint *args:
  statix check {{ if args == "" { "" } else { "-- " + args } }}
  deadnix {{ if args == "" { "." } else { args } }}
  ruff check --force-exclude {{ if args == "" { "$(git ls-files -co --exclude-standard '*.py')" } else { args } }}

# 設定とスクリプトの回帰チェックを実行する
test:
  python3 scripts/ci/agent-instructions.test.py
  bash scripts/ci/codex-attribution.test.sh
  nu --no-config-file scripts/ci/flake-inputs.test.nu
  nu --no-config-file scripts/ci/agent-rules.nu
  nu --no-config-file scripts/ci/agent-rules.test.nu
  nu --no-config-file scripts/ci/agent-plugins.test.nu
  nu --no-config-file scripts/ci/sync-external-skills.test.nu
  bash scripts/ci/publish-updates.test.sh
  bash scripts/ci/download-proposals.test.sh

# fmt と lint をまとめて実行する
ci *args:
  just fmt {{args}}
  just lint {{args}}
