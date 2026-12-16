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

export CODEX_THREAD_ID=test
echo test >other
git add other && git commit -qm "変更" -m "$alice" && git status --short
check_message "変更

$alice
$codex"

git commit -q --amend --no-edit
check_message "変更

$alice
$codex"

printf 'from file\n\n%s\n%s\n' "$codex" 'Co-authored-by: Codex GPT <noreply@openai.com>' >message
git commit -q --allow-empty --no-verify -F message
check_message "from file

$codex"

git switch -q topic
git rebase -q main
check_message original
git switch -q main
git cherry-pick topic
check_message original
