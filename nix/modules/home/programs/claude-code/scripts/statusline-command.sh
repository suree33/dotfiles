#!/bin/bash
input=$(cat)

echo "$input" | ~/.claude/runcat-statusline.py >/dev/null 2>&1

rl=$(echo "$input" | jq -c '.rate_limits // empty')
if [ -n "$rl" ]; then
  mkdir -p ~/.claude/state && echo "$rl" > ~/.claude/state/rate-limits.json.tmp && mv ~/.claude/state/rate-limits.json.tmp ~/.claude/state/rate-limits.json
fi

cwd=$(echo "$input" | jq -r '.workspace.current_dir // empty')
if [ -z "$cwd" ]; then
  cwd=$(pwd)
fi
dir_name=$(basename "$cwd")

branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null)

model=$(echo "$input" | jq -r '.model.display_name // "Claude"')
used=$(echo "$input" | jq -r '.context_window.used_percentage // "0"')
duration_ms=$(echo "$input" | jq -r '.cost.total_api_duration_ms // "0"')

latency=$(echo "scale=1; $duration_ms / 1000" | bc)

if [ -n "$branch" ]; then
  prefix="${dir_name} (${branch})"
else
  prefix="${dir_name}"
fi

echo "${prefix} | ${model} | Context: ${used}% used | ${latency}s"
