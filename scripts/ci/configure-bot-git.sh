#!/usr/bin/env bash

set -euo pipefail

bot="${APP_SLUG:?APP_SLUG is required}[bot]"
id="$(gh api "/users/${bot}" --jq .id)"
git config user.name "${bot}"
git config user.email "${id}+${bot}@users.noreply.github.com"
gh auth setup-git
