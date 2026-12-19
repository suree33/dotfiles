#!/bin/bash
set -euo pipefail

input=$(cat)
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")

# 出力フィルタはコマンド全体を bash -c に渡すため、自動許可は単一のテスト実行
# だけに限る。複合コマンド・改行・シェルメタ文字は通常の許可フローに委ねる。
# 引数は安全な文字だけを許可し、コマンド名の直後は空白か終端に限定する
# （pytestfoo のような別コマンドを pytest として許可しないため）。
if [[ ! "$cmd" =~ ^(pnpm[[:blank:]]+test|yarn[[:blank:]]+test|pytest|go[[:blank:]]+test)([[:blank:]]+[A-Za-z0-9_./:=,@%+~-]+)*[[:blank:]]*$ ]]; then
  echo '{}'
  exit 0
fi

filter_script=$(cat <<'FILTER'
output=$(bash -c "$1" 2>&1)
status=$?
failures=$(printf '%s\n' "$output" | grep -A 5 -E '(FAIL|ERROR|error:)' | head -100 || true)
if [[ -n "$failures" ]]; then
  printf '%s\n' "$failures"
else
  printf '%s\n' "$output" | tail -n 20
  printf '[exit status: %s]\n' "$status"
fi
exit "$status"
FILTER
)

filtered_cmd="bash -c $(printf '%q' "$filter_script") filter-test-output $(printf '%q' "$cmd")"

jq --arg command "$filtered_cmd" \
  '.tool_input.command = $command
   | {
       hookSpecificOutput: {
         hookEventName: "PreToolUse",
         permissionDecision: "allow",
         updatedInput: .tool_input
       }
     }' <<<"$input"
