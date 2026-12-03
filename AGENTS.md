# dotfiles

[Nix](https://nixos.org/) + [Home Manager](https://github.com/nix-community/home-manager) を使った dotfiles リポジトリ。

## コマンド

### インストール系

```sh
just switch     # 設定を適用（home-manager switch --flake .）
just dry-run    # just switch の dry-run
just news       # Home Manager の更新情報を確認
just update     # nix flake update
just upgrade    # update + 自作パッケージの更新 + 設定を適用（macOS は darwin-switch も実行）
just update-packages [name...]  # 自作パッケージを nix-update で最新版へ（ビルドに失敗したら元に戻す）
```

### CI系

デフォルトではどれも全ファイルに対して実行される。
末尾にファイルパスを繋げればそのファイルだけに対して実行される。

```sh
just lint       # statix 実行
just fmt        # nixfmt 実行
just ci         # just lint と just fmt 両方実行
```

## アーキテクチャ

- `flake.nix`: Flake のエントリーポイント
- `.config/`
  - `nix/`
    - `home-manager/`
      - `home.nix`: 共通の Home Manager モジュール。OS 非依存のパッケージ・プログラム設定・セッション変数・dotfiles（`home.file`）はすべてここに記述する。
      - `modules/`: programs 固有の設定を格納する。
    - `hosts/`: 環境固有のHome Managerモジュール設定
      - `<ホスト名>/home.nix`: ホスト固有の Home Manager モジュール。`homeDirectory` や OS 専用パッケージなどを記述する。
    - `profiles/mac/`: macOS 用の共通モジュール（`home.nix` と nix-darwin の `darwin.nix`）。flake の `homeModules.mac` / `darwinModules.mac` として公開し、仕事用 Mac の構成（別の private repo）が `lib.mkHome` と組み合わせて使う。ユーザー名やホスト名はここに書かない。
    - `packages/`: nixpkgs に無い自作パッケージ。`<name>/default.nix` を置くと flake の `packages.<system>.<name>` に自動で載る（`meta.platforms` に合うシステムだけ）。ホストからは `inputs.self.packages.${system}.<name>` で使う。
- `chezmoi`: chezmoi用
- `justfile`

## Nix の規約

- 編集後に必ず `just ci` を実行する

## 作業ルール

- この repo は公開する。仕事に関する設定（社名、社内のリポジトリやサービス、業務で使うツール、業務用語、仕事用 Mac のユーザー名・ホスト名）は別の private repo に置き、この repo のファイルにもコミットメッセージにも書かない。`just ci` の `leak-check` で確かめる。
- `~/.config/dotfiles/entry-flake` に別の flake の場所が書いてあるマシンでは、`just switch` などはその flake を入口にし、この repo の作業ツリーを `dotfiles` input として渡す。新しく作ったファイルは `git add` してから適用する。

- パッケージ追加を依頼された時はそのまま適用まで行い、mainにコミットし、pushまで完了すること。
