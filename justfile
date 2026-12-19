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

# Home Manager の直近 3 世代を残して Nix の世代を削除し、不要なストアを回収する
clean:
  #!/usr/bin/env bash
  set -euo pipefail
  state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
  user_profiles_dir="$state_home/nix/profiles"
  global_profiles_dir="${NIX_STATE_DIR:-/nix/var/nix}/profiles/per-user/${USER:-$(id -un)}"
  # Home Manager と同じ優先順位でプロファイルの置き場を決める
  if [ -d "$user_profiles_dir" ]; then
    profiles_dir="$user_profiles_dir"
  elif [ -d "$global_profiles_dir" ]; then
    profiles_dir="$global_profiles_dir"
  else
    profiles_dir=""
  fi
  profile="${profiles_dir:+$profiles_dir/home-manager}"
  if [ -n "$profile" ] && { [ -e "$profile" ] || [ -L "$profile" ]; }; then
    nix-env --delete-generations +3 --profile "$profile"
  else
    echo "clean: Home Manager のプロファイルが見つからないため、世代の削除を飛ばして Nix のストアだけ回収します" >&2
  fi
  nix-collect-garbage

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

# Nix の書式を整える。引数がなければ全 .nix ファイル
fmt *args:
  nixfmt {{ if args == "" { "$(git ls-files -co --exclude-standard '*.nix')" } else { args } }}

# Nix の書式を検査する。引数がなければ全 .nix ファイル
fmt-check *args:
  nixfmt --check {{ if args == "" { "$(git ls-files -co --exclude-standard '*.nix')" } else { args } }}

# statix と deadnix で lint する。引数で対象を絞れる
lint *args:
  statix check {{ if args == "" { "" } else { "-- " + args } }}
  deadnix {{ if args == "" { "." } else { args } }}

# 設定とスクリプトの回帰チェックを実行する
test:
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
