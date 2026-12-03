#!/bin/bash
# 標準入力からJSON形式のデータを読み込む
input=$(cat)

# RunCat Neo 用に使用状況スナップショットを書き出す（表示出力は捨てる）
echo "$input" | ~/.claude/runcat-statusline.py >/dev/null 2>&1

# Herdr の使用枠表示用に rate_limits を書き出す（無いときは前回値を残す）
rl=$(echo "$input" | jq -c '.rate_limits // empty')
if [ -n "$rl" ]; then
  mkdir -p ~/.claude/state && echo "$rl" > ~/.claude/state/rate-limits.json.tmp && mv ~/.claude/state/rate-limits.json.tmp ~/.claude/state/rate-limits.json
fi

# カレントディレクトリ名を取得
cwd=$(echo "$input" | jq -r '.workspace.current_dir // empty')
if [ -z "$cwd" ]; then
  cwd=$(pwd)
fi
dir_name=$(basename "$cwd")

# ブランチ名を取得（git コマンドはオプショナルロックをスキップ）
branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null)

# 各種情報を取得
model=$(echo "$input" | jq -r '.model.display_name // "Claude"')
used=$(echo "$input" | jq -r '.context_window.used_percentage // "0"')
duration_ms=$(echo "$input" | jq -r '.cost.total_api_duration_ms // "0"')

# レイテンシを秒に変換（小数点1桁）
latency=$(echo "scale=1; $duration_ms / 1000" | bc)

# ディレクトリ・ブランチのプレフィックスを組み立て
if [ -n "$branch" ]; then
  prefix="${dir_name} (${branch})"
else
  prefix="${dir_name}"
fi

# ステータスライン表示
echo "${prefix} | ${model} | Context: ${used}% used | ${latency}s"
