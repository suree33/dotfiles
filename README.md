# dotfiles

[![CI](https://github.com/suree33/dotfiles/actions/workflows/ci.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/ci.yaml)
[![CI: Nix build](https://github.com/suree33/dotfiles/actions/workflows/nix-build.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/nix-build.yaml)
[![Gitleaks](https://github.com/suree33/dotfiles/actions/workflows/gitleaks.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/gitleaks.yaml)

[Nix](https://nixos.org/) + [Home Manager](https://github.com/nix-community/home-manager) + [chezmoi](https://www.chezmoi.io/) で管理する個人用 dotfiles。
Linux（x86_64）と macOS（aarch64）を対象にする。

Home Manager はパッケージ、CLI の設定、Linux では systemd のユーザーサービスも Nix で宣言する。
chezmoi は fish、zsh、zed など、Home Manager で表現しづらい設定ファイルを `chezmoi/` に置いて管理する。

## 前提

- Nix（flakes を有効にする）を導入しておく。導入手順は [Nix の配布ページ](https://nixos.org/download/) を見る。
- このリポジトリを `~/dotfiles` に clone する。`chezmoi/.chezmoi.toml.tmpl` が `~/dotfiles/chezmoi` を前提にしている。
- このリポジトリは作者個人の設定である。そのままでは動かない。`nix/flake/hosts.nix` の `homeConfigurations."suree"` と、
  `nix/hosts/quokka/default.nix` の `username`、`homeDirectory` を自分の値に変える。

```sh
git clone https://github.com/suree33/dotfiles.git ~/dotfiles
cd ~/dotfiles
nix develop
```

devShell には `home-manager`、`nixfmt`、`nushell` などが入っている。`just` も devShell で使える。
以下のコマンドは devShell の中で実行する。

## セットアップ

Linux では、Home Manager の設定を適用してから、chezmoi を初期化して反映する。macOS の適用方法は「macOS」を見る。

```sh
just switch
chezmoi init --source ~/dotfiles/chezmoi
chezmoi apply
```

- `just switch` は Home Manager の設定を適用し、管理している fish 補完を
  `$XDG_CONFIG_HOME/fish/completions/`（未設定なら `~/.config/fish/completions/`）に再生成する。
- `chezmoi init` は `chezmoi/.chezmoi.toml.tmpl` から `~/.config/chezmoi/chezmoi.toml` を作る。
  `sourceDir` は `~/dotfiles/chezmoi` になる。
- `chezmoi apply` が `chezmoi/` 配下の設定ファイルをホームディレクトリへ反映する。

`chezmoi/.chezmoi.toml.tmpl` を変えたら、`chezmoi init --source ~/dotfiles/chezmoi` を実行して
`~/.config/chezmoi/chezmoi.toml` を作り直す。

設定ファイルを変えるときは `chezmoi/` を直接編集するか、`chezmoi add` / `chezmoi re-add` で取り込む。
未管理のファイルは `chezmoi add <path>` で追加できる。
取り込んだ変更は `git add` してから `git diff --cached` で確認する（新しく追加したファイルは `git diff` に出ない）。
公開リポジトリなので、何を載せてよいかは [AGENTS.md](AGENTS.md) に従う。

### macOS

macOS では Home Manager を [nix-darwin](https://github.com/nix-darwin/nix-darwin) に組み込む。
このリポジトリは `darwinModules.mac` を公開するが、実機用の flake は含まない。
`darwinModules.mac` を import し、`system.primaryUser` に自分のユーザー名を設定した flake を別に用意する。
初回は `darwin-rebuild` が PATH にないため、nix-darwin の手順に従って
`sudo nix run nix-darwin/master#darwin-rebuild -- switch --flake .#<host>` で先に適用する
（`<host>` は flake の `darwinConfigurations` の名前）。
2 回目以降は、その flake のディレクトリで `sudo darwin-rebuild switch --flake .` を実行する。
`darwin-rebuild` は fish 補完を再生成しないので、適用後に `nix develop` へ入り、
このリポジトリで `just refresh-fish-completions` を実行する。

`darwinConfigurations."ci-mac"` は CI で評価するためだけの構成で、実機用ではない。
`nix.enable = false` のため、nix-darwin は Nix を管理しない。Nix は先に導入しておく。
chezmoi の初期化と反映は、「セットアップ」と同じ手順で行う。
`just switch` は Linux 用である。

## 構成

- `nix/`: flake の出力（`nix/flake/`）、ホストごとの構成（`nix/hosts/`）、ホストをまたいで使うモジュール（`nix/modules/`）、
  自作パッケージ（`nix/packages/`）。`nix/modules/` は nix-darwin 用の `darwin/` と Home Manager 用の `home/` に分かれる。
  `nix/hosts/mac/` は Mac 共通の設定で、`darwinModules.mac` として公開する。
- `chezmoi/`: chezmoi のソース状態。fish、zsh、zed などの設定ファイル。
- `skills/`: 自作の Agent Skills と、外部から再配布するスキル（`skills/external/`）。[skills/README.md](skills/README.md) を見る。
- `scripts/`: fish 補完の再生成、外部スキルの同期、CI 用のスクリプト。
- `docs/`: CI とトラブルシューティングの説明。

Home Manager が生成する設定ファイル（`home.file`）は `nix/modules/home/programs/` の各モジュールに置く。

## コマンド

レシピの一覧と説明は `just` を引数なしで実行すると出る。
devShell の外からは `nix develop -c just` で同じものが出る。
レシピの説明は justfile のコメントから作られるので、コマンドの一覧はここには書かない。

## CI

PR と main への push で CI が動く。main の ruleset が必須にするのは Build、Lint、Tirith の 3 つ。
手元で実行できるチェックと CI の違いは [docs/ci.md](docs/ci.md) を見る。

## ドキュメント

- [CI と自動更新](docs/ci.md)
- [トラブルシューティング](docs/troubleshoot.md)
- [AGENTS.md](AGENTS.md): エージェント向けの作業ルール
- [LICENSE](LICENSE): MIT
