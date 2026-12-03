# dotfiles

[Nix](https://nixos.org/) + [Home Manager](https://github.com/nix-community/home-manager) を使った dotfiles リポジトリ。

## コマンド

### インストール系

```sh
just switch     # 設定を適用（home-manager switch --flake .）
just dry-run    # just switch の dry-run
just news       # Home Manager の更新情報を確認
just update     # nix flake update
just upgrade    # update + 自作パッケージの更新 + 設定を適用 + flake.lock を push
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

- `flake.nix`: Flake のエントリーポイント。inputs だけを記述する。
- `nix/`
  - `flake/`: flake の outputs を記述する flake-parts モジュール
    - `default.nix`: 対象システム、自作パッケージ、devShell
    - `hosts.nix`: `homeConfigurations` / `darwinConfigurations` と、他の flake に公開する `lib.mkHome` / `homeModules.mac` / `darwinModules.mac`
  - `modules/`
    - `home/`
      - `default.nix`: 共通の Home Manager モジュール。OS 非依存のパッケージ・プログラム設定・セッション変数・dotfiles（`home.file`）はすべてここに記述する。
      - `programs/`: programs 固有の設定を格納する。
    - `darwin/`: macOS 用の共通モジュール（Home Manager の `default.nix` と nix-darwin の `system.nix`）。flake の `homeModules.mac` / `darwinModules.mac` として公開し、他の flake が `lib.mkHome` と組み合わせて使う。ユーザー名やホスト名はここに書かない。
    - `linux/`: Linux ホスト固有のHome Managerモジュール設定
      - `<ホスト名>.nix`: ホスト固有の Home Manager モジュール。`homeDirectory` や OS 専用パッケージなどを記述する。
  - `packages/`: nixpkgs に無い自作パッケージ。`<name>/default.nix` を置くと flake の `packages.<system>.<name>` に自動で載る（`meta.platforms` に合うシステムだけ）。ホストからは `inputs.self.packages.${system}.<name>` で使う。
- `chezmoi`: chezmoi用
- `justfile`

## Nix の規約

- 編集後に必ず `just ci` を実行する

## 作業ルール

- この repo は公開する。仕事に関する情報（社名、社内のリポジトリやサービス、業務で使うツール、業務用語、仕事用のユーザー名・ホスト名）は、この repo のファイルにもコミットメッセージにも書かない。

- パッケージ追加を依頼された時はそのまま適用まで行い、mainにコミットし、pushまで完了すること。
