#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
unset CODEX_THREAD_ID
cd "$tmp"
git init -q -b main
git config user.name Test
git config user.email test@example.invalid
git config hook.codex-attribution.event prepare-commit-msg
hook="$root/nix/modules/home/programs/codex/prepare-commit-msg.py"
git config hook.codex-attribution.command "test -z \"\$CODEX_THREAD_ID\" || python3 -I \"$hook\""

codex='Co-authored-by: Codex <noreply@openai.com>'
alice='Co-authored-by: Alice <alice@example.invalid>'
check_message() {
  diff -u <(printf '%s\n' "$1") <(git log -1 --pretty=format:%B)
}

git commit -q --allow-empty -m manual
check_message manual
git switch -qc topic
echo change >file
git add file
git commit -qm original
git switch -q main

export CODEX_SQLITE_HOME="$tmp/state" CODEX_THREAD_ID=test
mkdir "$CODEX_SQLITE_HOME"
echo test >other
git add other && git commit -qm "変更" -m "$alice" && git status --short
check_message "変更

$alice
$codex"
test ! -e "$CODEX_SQLITE_HOME/state_5.sqlite"

python3 - <<'PY'
import os
import sqlite3
from pathlib import Path

with sqlite3.connect(Path(os.environ["CODEX_SQLITE_HOME"]) / "state_5.sqlite") as db:
    db.execute("CREATE TABLE threads (id TEXT PRIMARY KEY, model TEXT, reasoning_effort TEXT)")
    db.executemany("INSERT INTO threads VALUES (?, ?, ?)", [
        ("other", "gpt-5.4", "xhigh"),
        ("test", "gpt-6.3-astra", "high"),
        ("new-effort", "gpt-5.4", "adaptive"),
        ("no-model", None, "high"),
        ("no-effort", "gpt-6.3-astra", None),
        ("empty-effort", "gpt-5.4", ""),
        ("invalid-effort", "gpt-5.4", "high\n"),
        ("long-effort", "gpt-5.4", "a" * 33),
        ("invalid", "gpt-6.3\nSigned-off-by: Test", "high"),
    ])
PY

with_model='Co-authored-by: Codex GPT-6.3 Astra High <noreply@openai.com>'
git commit -q --amend --no-edit
check_message "変更

$alice
$with_model"

git commit -q --amend --no-edit
check_message "変更

$alice
$with_model"

printf 'from file\n\n%s\n%s\n' "$codex" 'Co-authored-by: Codex GPT <noreply@openai.com>' >message
git commit -q --allow-empty --no-verify -F message
check_message "from file

$with_model"

CODEX_THREAD_ID=other git commit -q --allow-empty -m other
check_message "other

Co-authored-by: Codex GPT-5.4 XHigh <noreply@openai.com>"

CODEX_THREAD_ID=new-effort git commit -q --allow-empty -m new-effort
check_message "new-effort

Co-authored-by: Codex GPT-5.4 Adaptive <noreply@openai.com>"

for id in missing no-model no-effort empty-effort invalid-effort long-effort invalid; do
  CODEX_THREAD_ID="$id" git commit -q --allow-empty -m "$id"
  check_message "$id

$codex"
done

printf 'invalid database' >"$CODEX_SQLITE_HOME/state_5.sqlite"
git commit -q --allow-empty -m fallback
check_message "fallback

$codex"

git switch -q topic
git rebase -q main
check_message original
git switch -q main
git cherry-pick topic
check_message original
