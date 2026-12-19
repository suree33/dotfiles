#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
hook="$root/nix/modules/home/programs/claude-code/hooks/filter-test-output.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

run_hook() {
  jq -n --arg command "$1" '{tool_input: {command: $command}}' | bash "$hook"
}

assert_allow() {
  local cmd="$1" out
  out="$(run_hook "$cmd")"
  if ! jq -e '
    .hookSpecificOutput.hookEventName == "PreToolUse"
    and .hookSpecificOutput.permissionDecision == "allow"
    and (.hookSpecificOutput.updatedInput.command | type == "string")
  ' <<<"$out" >/dev/null; then
    printf 'expected allow for %q, got %s\n' "$cmd" "$out" >&2
    exit 1
  fi
}

assert_fallback() {
  local cmd="$1" out
  out="$(run_hook "$cmd")"
  if [[ "$out" != "{}" ]]; then
    printf 'expected {} for %q, got %s\n' "$cmd" "$out" >&2
    exit 1
  fi
}

# 安全な単一のテスト実行は従来どおり出力フィルタ付きで許可する
assert_allow 'pnpm test'
assert_allow 'yarn test'
assert_allow 'pytest'
assert_allow 'pytest -q tests/foo.py'
assert_allow 'go test ./...'
assert_allow 'pnpm test -- --run'

# 複合コマンド・制御文字・シェルメタ文字を含むもの、コマンド名が一致しないものは許可しない
assert_fallback 'pnpm test; touch /tmp/x'
assert_fallback 'pnpm test && echo ok'
assert_fallback 'pnpm test || true'
assert_fallback 'pnpm test | cat'
assert_fallback 'pnpm test > /tmp/out'
assert_fallback 'pnpm test &'
assert_fallback $'pytest\nrm -rf /'
assert_fallback 'pytest $(touch /tmp/x)'
assert_fallback 'pytest `touch /tmp/x`'
assert_fallback 'pytest (touch /tmp/x)'
assert_fallback 'pytestfoo'
assert_fallback 'pytestx -q'
assert_fallback 'ls'
assert_fallback 'echo pnpm test'
assert_fallback ''
assert_fallback ' pnpm test'

# 許可されたコマンドでも出力フィルタの抽出と exit status の維持が壊れない
mkdir -p "$tmp/bin"
cat >"$tmp/bin/pytest" <<'SH'
#!/usr/bin/env bash
printf 'collected 1 item\nFAILED tests/test_a.py::test_x - AssertionError\n'
exit 3
SH
chmod +x "$tmp/bin/pytest"

out="$(PATH="$tmp/bin:$PATH" run_hook 'pytest -q tests/foo.py')"
wrapped="$(jq -r '.hookSpecificOutput.updatedInput.command' <<<"$out")"
set +e
filtered="$(PATH="$tmp/bin:$PATH" bash -c "$wrapped" 2>&1)"
status=$?
set -e
if [[ "$status" -ne 3 ]]; then
  printf 'expected exit status 3 from filter, got %s\n' "$status" >&2
  exit 1
fi
if [[ "$filtered" != *'FAILED tests/test_a.py::test_x'* ]]; then
  printf 'expected failure lines in filtered output, got:\n%s\n' "$filtered" >&2
  exit 1
fi

echo 'claude-test-filter: ok'
