# 評価ツールの使い方

同梱の [skill-creator](skill-creator/guide.md) のディレクトリを `creator`、書き込み可能な評価用の `iteration-N` ディレクトリを `iteration` に設定する。どちらも絶対パスを使う。`name` は作成したスキルの名前。

レビュー画面と呼び出し最適化には Python 3.10 以降が必要。静的検証とパッケージ化には PyYAML も使う。標準の Python が古く、uv が使える場合は、以下の `python3` を `uv run --no-project --python 3.12 python` に置き換えられる。

## 複数の試行を集計する場合

[集計スクリプト](skill-creator/scripts/aggregate_benchmark.py) は各条件の下の `run-*` を探索する。1 回だけでも次の配置にする。

```text
iteration-1/
└── eval-0/
    ├── eval_metadata.json
    ├── with_skill/
    │   └── run-1/
    │       ├── eval_metadata.json
    │       ├── outputs/
    │       └── grading.json
    └── without_skill/
        └── run-1/
            └── …
```

旧版比較では `new_skill` と `old_skill` を使う。各試行に同じケースのメタデータをコピーすると、レビュー画面にも依頼文が表示される。[採点形式](skill-creator/references/schemas.md) に従い、計測できた場合は `timing.json` も試行ごとに保存する。

```sh
python3 -B "$creator/scripts/aggregate_benchmark.py" "$iteration" --skill-name "$name"
python3 -B "$creator/eval-viewer/generate_review.py" "$iteration" --skill-name "$name" \
  --benchmark "$iteration/benchmark.json" --static "$iteration/review.html"
```

`benchmark.json` の `runs` に全ケース・条件・試行が揃っていることを確認する。集計スクリプトが出す `metadata.runs_per_configuration` は固定値なので実数は `runs` から数える。未計測の時間やトークン数は比較から外す。レビュー画面には実際の出力が埋め込まれるため、共有範囲を確認する。

## 呼び出し条件を最適化する場合

`run_loop.py` と `run_eval.py` は認証済みの `claude -p` で Claude Code の選択を測る。対象が Claude Code で、反復実行が依頼の範囲に入るときだけ使う。書き込み可能な独立した作業ディレクトリで `PYTHONPATH="$creator" python3 -B -m scripts.run_loop --help` から始める。ほかの環境での自動選択はその環境で確認する。
