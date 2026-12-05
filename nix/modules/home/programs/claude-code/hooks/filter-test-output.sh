#!/bin/bash
set -euo pipefail

input=$(cat)
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")

if [[ ! "$cmd" =~ ^(pnpm test|yarn test|pytest|go test) ]]; then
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
