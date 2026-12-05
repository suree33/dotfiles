# AGENTS.md

このディレクトリは Fish shell の設定を管理します。Fish ネイティブで、静かに速く起動し、責務ごとに小さく分ける方針で変更してください。

## ファイル構成

- `config.fish`: 全プロセス共通の初期化と環境変数だけを置く
- `conf.d/*.fish`: 機能ごとの起動処理を置く。番号プレフィックスは必要なときだけ使う
- `functions/*.fish`: 原則 1 ファイル 1 関数
- `completions/*.fish`: 補完定義だけを置く
- `fish_plugins` と生成ファイル: プラグイン管理が目的でない限り直接触らない

## ルール

- Bash 互換コードではなく Fish の構文と builtin を使う
- 対話専用の初期化は `conf.d` で `status is-interactive; or return` を先に置く
- 起動時の重い処理や不要な外部コマンドは避け、必要なら遅延初期化する
- PATH の追加は `fish_add_path` を使う
- 変数は用途に応じて `set -gx`、`set -g`、`set -U` を使い分ける
- 再利用処理は関数にまとめ、入力短縮は `abbr` を優先する
- 任意ツールへの依存は `type -q` やファイル存在確認でガードする
- パスは適切にクォートし、設定は冪等に保つ
- 全体設定は `config.fish`、ツール固有の初期化は個別の `conf.d` に分ける
- 読み込み順の理由は短いコメントで残し、プレフィックスは最小限にする
- 既存ファイルを膨らませるより、小さい新規ファイルを足す
- `conf.d` や `functions` で対応できるなら vendor やプラグイン管理ファイルは直接編集しない

## Completion

- 手書きより `dotfiles` 内の生成コマンドを優先する
- `dotfiles` の場所は環境ごとに変わりうる

## 検証

shell 設定を変更したら確認すること:

- `fish -n config.fish`
- `fish -n conf.d/*.fish`
- 新しい対話 Fish shell を起動し、エラーや不要な出力が出ないことを確認する

## chezmoi

このfish設定はchezmoiで管理されている。chezmoiの使い方は `chezmoi -h` を確認すること。

chezmoi の `add` / `re-add` などは source state を更新するだけで、コミットも push もしない。取り込んだら dotfiles リポジトリで `git add` し、`git diff --cached` で仕事の情報や秘密が入っていないことを確かめ（新しく追加したファイルは `git diff` に出ない）、作業ブランチでコミットして PR を出す。

```shell
# 既存のファイルを変更したら実行する
chezmoi re-add .

# 新規ファイルを追加したら実行する
chezmoi add {{relative file path}}

# ファイルを削除するときに実行する（chezmoi の管理からも外れる）
chezmoi destroy {{relative file path}}

# ファイルをリネームしたら実行する
chezmoi forget {{old relative file path}}
chezmoi add {{new relative file path}}
```
