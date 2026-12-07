# dotfiles

- この repo は公開する。仕事に関する情報（社名、社内のリポジトリやサービス、業務で使うツール、業務用語、仕事用のユーザー名・ホスト名）は、ファイルにもコミットメッセージにも書かない。仕事用の値は repo の外（`darwinModules.mac` を読み込む別の flake か、追跡しないローカルファイル）に置く。
- main へ直接 push しない。作業ブランチでコミットして PR を出す。
- 構成や書き方で迷ったら [ryoppippi/dotfiles](https://github.com/ryoppippi/dotfiles) に合わせる。この repo で決めた規則があれば、そちらを優先する。
- Nix のモジュールの `.nix` を、`default.nix` と同じディレクトリに置かない。`default.nix` が読むデータのファイルは置いてよい。
