# dotfiles

[Nix](https://nixos.org/) + [Home Manager](https://github.com/nix-community/home-manager) を使った dotfiles リポジトリ。Linux は Home Manager 単体、macOS は [nix-darwin](https://github.com/nix-darwin/nix-darwin) に Home Manager を組み込んで使う。

## コマンド

### インストール系

```sh
just switch     # 設定を適用（home-manager switch --flake .）。Linux 用
just dry-run    # just switch の dry-run
just news       # Home Manager の更新情報を確認
just update     # nix flake update
just upgrade    # pull（rebase）+ 設定を適用 + 古い世代を削除
just update-packages [name...]  # 自作パッケージを nix-update で最新版へ（ビルドに失敗したら元に戻す）
```

更新は GitHub Actions が行い、更新 1 件ごとに GitHub App の名前で PR を出して auto-merge を有効にする。マージは main の ruleset の required status checks が通ってから行われる。

- flake input は input ごとに 1 PR にする。`update-flake.yaml` は毎日 06:00 JST に、公開から 3 日経ったコミットまで上げる。`update-flake-frequent.yaml` は 3 時間ごとに、待たずに最新まで上げる。どちらで上げるかは `scripts/ci/discover-flake-inputs.nu` の `FREQUENT_INPUTS` で決める。
- 自作パッケージはパッケージごとに 1 PR にする。`update-packages.yaml` が毎週月曜 06:30 JST に上げる。
- ワークフローが使う Actions は、Dependabot が公開から 3 日経った版に上げる。`.github/workflows/` の変更には承認が要るので、PR を承認すると、`dependabot-auto-merge.yaml` が有効にした auto-merge でマージされる。
- 更新 PR が main に入るたびに、`auto-rebase.yaml` が残りの更新 PR を main に rebase する。

リポジトリの secrets に `UPGRADE_APP_CLIENT_ID` と `UPGRADE_APP_PRIVATE_KEY` を置く。App には Contents と Pull requests の read/write だけを付ける。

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
    - `hosts.nix`: `homeConfigurations`（Linux）/ `darwinConfigurations`（CI 用）と、他の flake に公開する `darwinModules.mac`
  - `modules/`
    - `home/`
      - `default.nix`: 共通の Home Manager モジュール。OS 非依存のパッケージ・プログラム設定・セッション変数・dotfiles（`home.file`）はすべてここに記述する。
      - `programs/`: programs 固有の設定を格納する。
    - `darwin/`: macOS 用の共通モジュール（Home Manager の `default.nix` と nix-darwin の `system.nix`）。`hosts.nix` が両方をまとめ、Home Manager を組み込んだ nix-darwin モジュール `darwinModules.mac` として公開する。他の flake は `system.primaryUser` を決めて `darwinSystem` に渡し、自分の Home Manager モジュールを `home-manager.users.<ユーザー>.imports` に足す。ユーザー名やホスト名はここに書かない。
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
