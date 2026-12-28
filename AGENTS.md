# dotfiles

- この repo は公開する。仕事に関する情報（社名、社内のリポジトリやサービス、業務で使うツール、業務用語、仕事用のユーザー名・ホスト名）は、ファイルにもコミットメッセージにも書かない。仕事用の値は repo の外（`darwinModules.mac` を読み込む別の flake か、追跡しないローカルファイル）に置く。
- Home Manager では `config.my.profile` で利用環境（`personal` / `work`）を取得できる。
- 構成や書き方で迷ったときは、[ryoppippi/dotfiles](https://github.com/ryoppippi/dotfiles) を拠り所にして合わせる。この repo で決めた規則があれば、そちらを優先する。
- PRタイトル作成・変更時は `pull-request` スキルを使う
