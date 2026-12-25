#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export LC_ALL=C
unset CODEX_THREAD_ID CODEX_HOME CODEX_SQLITE_HOME PI_SESSION_ID PI_MODEL PI_REASONING_LEVEL
cd "$tmp"
git init -q -b main
git config user.name Test
git config user.email test@example.invalid
git config hook.agent-attribution.event prepare-commit-msg
hook="$root/nix/modules/home/programs/prepare-commit-msg.py"
git config hook.agent-attribution.command "test -z \"\$PI_SESSION_ID\$CODEX_THREAD_ID\" || python3 -I \"$hook\""

git config hook.pi-edited-attribution.event commit-msg
git config hook.pi-edited-attribution.command "test -z \"\$PI_SESSION_ID\" || test \"\$GIT_EDITOR\" = : || python3 -I \"$hook\" --edited"

codex='Co-authored-by: Codex <noreply@openai.com>'
alice='Co-authored-by: Alice <alice@example.invalid>'
check_message() {
  diff -u <(printf '%s\n' "$@") <(git log -1 --pretty=format:%B)
}

git commit -q --allow-empty -m manual
check_message manual
PI_CODING_AGENT=true PI_MODEL=gpt-5.4 PI_REASONING_LEVEL=high git commit -q --allow-empty -m "manual in Pi"
check_message "manual in Pi"
git switch -qc topic
echo change >file
git add file
git commit -qm original
git switch -q main

export CODEX_SQLITE_HOME="$tmp/state" CODEX_THREAD_ID=test
mkdir "$CODEX_SQLITE_HOME"
echo test >other
git add other && git commit -qm "変更" -m "$alice" && git status --short
check_message "変更" '' "$alice" "$codex"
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

codex_gpt='Co-authored-by: Codex GPT-6.3 Astra High <noreply@openai.com>'
for _ in 1 2; do
  git commit -q --amend --no-edit
  check_message "変更" '' "$alice" "$codex_gpt"
done
codex_commit=$(git rev-parse HEAD)

printf 'from file\n\n%s\n%s\n' "$codex" 'Co-authored-by: Codex GPT <noreply@openai.com>' >message
git commit -q --allow-empty --no-verify -F message
check_message "from file" '' "$codex_gpt"

CODEX_THREAD_ID=other git commit -q --allow-empty -m other
check_message "other" '' "Co-authored-by: Codex GPT-5.4 XHigh <noreply@openai.com>"

CODEX_THREAD_ID=new-effort git commit -q --allow-empty -m new-effort
check_message "new-effort" '' "Co-authored-by: Codex GPT-5.4 Adaptive <noreply@openai.com>"

for id in missing no-model no-effort empty-effort invalid-effort long-effort invalid; do
  CODEX_THREAD_ID="$id" git commit -q --allow-empty -m "$id"
  check_message "$id" '' "$codex"
done

printf 'invalid database' >"$CODEX_SQLITE_HOME/state_5.sqlite"
git commit -q --allow-empty -m fallback
check_message "fallback" '' "$codex"

git switch -q topic
git rebase -q main
check_message original
git switch -q main
git cherry-pick topic
check_message original

git commit -q --allow-empty -C topic
check_message original

unset CODEX_THREAD_ID
export PI_SESSION_ID=test PI_MODEL=gpt-6.3-astra PI_REASONING_LEVEL=xhigh
pi='Co-authored-by: Pi <noreply@pi.dev>'
pi_gpt='Co-authored-by: Pi GPT-6.3 Astra XHigh <noreply@pi.dev>'
pi_claude='Co-authored-by: Pi claude-opus-5-6 Medium <noreply@pi.dev>'

CODEX_THREAD_ID="test" git commit -q --allow-empty -C "$codex_commit"
check_message "変更" '' "$alice" "$codex_gpt" "$pi_gpt"

for _ in 1 2; do
  PI_MODEL=claude-opus-5-6 PI_REASONING_LEVEL=medium git commit -q --amend --no-edit --allow-empty
  check_message "変更" '' "$alice" "$codex_gpt" "$pi_claude"
done

git commit -q --allow-empty -m "Pi only"
check_message "Pi only" '' "$pi_gpt"

printf 'from file\n\n%s\n%s\n%s\n' "$pi" "$alice" "$pi_claude" >message
git commit -q --allow-empty --no-verify -F message
check_message "from file" '' "$alice" "$pi_gpt"

for var in PI_MODEL PI_REASONING_LEVEL; do
  env -u "$var" git commit -q --allow-empty -m missing
  check_message "missing" '' "$pi"
done
PI_MODEL=$'gpt-6.3\nSigned-off-by: Test' git commit -q --allow-empty -m invalid
check_message "invalid" '' "$pi"

GIT_EDITOR='printf "edited\n" >' git commit -q --allow-empty
check_message "edited" '' "$pi_gpt"
for editor in true :; do
  if GIT_EDITOR="$editor" git commit -q --allow-empty 2>error; then
    echo 'Unexpected commit with an empty message' >&2
    exit 1
  fi
  grep -q 'empty commit message' error
done

echo verbose >verbose
git add verbose
for prefix in '#' ';'; do
  if GIT_EDITOR=true git -c core.commentChar="$prefix" commit -q -v 2>error; then
    echo 'Unexpected verbose commit with an empty message' >&2
    exit 1
  fi
  grep -q 'empty commit message' error
done
GIT_EDITOR='sed -i.bak "1s/^/verbose/"' git commit -q -v
check_message "verbose" '' "$pi_gpt"

echo 'Template subject' >template
if GIT_EDITOR=true git commit -q --allow-empty -t template 2>error; then
  echo 'Unexpected commit with an untouched template' >&2
  exit 1
fi
grep -q 'did not edit the message' error
GIT_EDITOR='printf "filled in\n" >' git commit -q --allow-empty -t template
check_message "filled in" '' "$pi_gpt"

git switch -qc replay topic
echo extra >extra
git add extra
env -u PI_SESSION_ID git commit -qm extra
git rebase -q main
check_message extra
git switch -q main
git cherry-pick replay
check_message extra

git switch -qc branch
echo branch >branch
git add branch
git commit -qm branch
git switch -q main
git merge -q --no-ff branch -m merge
check_message "merge" '' "$pi_gpt"

git switch -qc squash
echo squash >squash
git add squash
git commit -qm squash
git switch -q main
git merge -q --squash squash
git commit -q --no-edit
git log -1 --format='%(trailers:key=Co-authored-by)' | grep -Fx "$pi_gpt"
