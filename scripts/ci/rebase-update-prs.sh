#!/usr/bin/env bash
# ryoppippi/dotfiles の .github/workflows/auto-rebase.yaml（79e32fb, MIT, Copyright (c) 2022 Ryotaro "Justin" Kimura）を元にしている。

set -euo pipefail

prs="$(gh pr list --state open --base main --limit 1000 --json number,headRefName,isCrossRepository \
  --jq '.[] | select((.isCrossRepository | not) and (.headRefName | test("^update-(flake|package)-"))) | "\(.number)\t\(.headRefName)"')"

if [ -z "${prs}" ]; then
  echo "開いている更新 PR はありません"
  exit 0
fi

rebase() {
  local number="$1" branch="$2" head behind
  git fetch --quiet origin "${branch}" || {
    echo "::warning::#${number}: ブランチを取れないので飛ばします"
    return 0
  }
  head="$(git rev-parse "origin/${branch}")"
  behind="$(git rev-list --count "${head}..origin/main")"
  if [ "${behind}" -eq 0 ]; then
    echo "main に追いついています"
    return 0
  fi
  git checkout --quiet -B "${branch}" "${head}"
  if ! git rebase origin/main; then
    echo "::warning::#${number}: rebase が衝突したので飛ばします"
    git rebase --abort
    return 0
  fi
  if git push --quiet --force-with-lease="refs/heads/${branch}:${head}" origin "${branch}"; then
    echo "rebase しました（main から ${behind} コミット遅れていた）"
  else
    echo "::warning::#${number}: ブランチが先に更新されたので飛ばします"
  fi
}

git fetch --quiet origin main
while IFS=$'\t' read -r number branch; do
  echo "::group::#${number} (${branch})"
  rebase "${number}" "${branch}"
  git checkout --quiet --detach origin/main
  echo "::endgroup::"
done <<<"${prs}"
