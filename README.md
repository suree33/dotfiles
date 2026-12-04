# dotfiles

[![CI Status](https://github.com/suree33/dotfiles/actions/workflows/ci.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/ci.yaml)

[Nix](https://nixos.org/) + [Home Manager](https://github.com/nix-community/home-manager) + [chezmoi](https://www.chezmoi.io/) を使った dotfiles リポジトリ。

Home Manager ではパッケージや Nix 関連の設定を管理し、各種設定ファイルは `chezmoi/` 配下で管理する。

## セットアップ

```sh
just switch
```

`just switch` で Home Manager 側の設定を適用し、`chezmoi` コマンドもインストールする。
あわせて管理している fish 補完を `~/.config/fish/completions/` に再生成する。

macOS では Home Manager を [nix-darwin](https://github.com/nix-darwin/nix-darwin) に組み込んである。`darwinModules.mac` を読み込む flake を別に用意し、その flake のディレクトリで `sudo darwin-rebuild switch --flake .` を実行して適用する。`darwin-rebuild switch` は fish 補完を再生成しないので、適用後にこの repo で `just refresh-fish-completions` を実行する。`just switch` は Linux で使う。

`chezmoi` は `~/.config/chezmoi/chezmoi.toml` の `sourceDir` でこのリポジトリの `chezmoi/` を参照する。
例えば以下のように設定しておく。

```toml
sourceDir = "~/dotfiles/chezmoi"
```

設定後は `--source` を付けずに `chezmoi/` 配下の内容をローカル環境へ反映できる。

```sh
chezmoi diff         # 反映差分を確認
chezmoi apply        # ローカルに反映
chezmoi add ~/.zshrc # 既存ファイルを管理対象に追加
```

## コマンド

### Home Manager / Nix

```sh
just                # コマンド一覧の表示
just switch         # Home Manager 設定を適用
just dry-run        # 適用内容を確認（dry-run）
just news           # Home Manager 更新情報を確認
just refresh-fish-completions # 管理している fish 補完を手動更新
just update         # nix flake update
just upgrade        # pull（rebase）+ 設定を適用 + 古い世代を削除
```

flake.lock と自作パッケージは `.github/workflows/upgrade.yaml` が毎日更新し、GitHub App の名前で PR を出して auto-merge を有効にする。マージは main の ruleset の required status checks が通ってから行われる。リポジトリの secrets に `UPGRADE_APP_CLIENT_ID` と `UPGRADE_APP_PRIVATE_KEY` を置き、承認を必須にする ruleset の bypass にその App を入れておく。

### CI

デフォルトではどれも全ファイルに対して実行される。
末尾にファイルパスを付けると、そのファイルだけに対して実行できる。

```sh
just fmt        # nixfmt 実行
just fmt-check  # nixfmt --check 実行
just lint       # statix と deadnix を実行
just ci         # just fmt と just lint を実行
```

## ドキュメント

- [トラブルシューティング](docs/troubleshoot.md)
