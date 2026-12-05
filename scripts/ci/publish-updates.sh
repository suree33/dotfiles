#!/usr/bin/env bash

set -uo pipefail

kind="$1"
proposals="$2"
case "${kind}" in
  flake | package) ;;
  *)
    echo "::error::種類は flake か package: ${kind}"
    exit 2
    ;;
esac
base=""
failed=()
package_line='^([[:space:]]*(version|rev) = )"[A-Za-z0-9._+-]+";$|^([[:space:]]*(hash|sha256|[A-Za-z]+Hash) = )"[A-Za-z0-9+/=_-]+";$'

check_lines() {
  local path="$1" i key old_version new_version
  local -a old new
  mapfile -t old < <(git show "${base}:${path}") || return 1
  mapfile -t new < <(git show ":${path}") || return 1
  [ "${#old[@]}" -eq "${#new[@]}" ] || return 1
  for i in "${!old[@]}"; do
    [ "${old[i]}" = "${new[i]}" ] && continue
    [[ "${old[i]}" =~ ${package_line} ]] || return 1
    key="${BASH_REMATCH[1]}${BASH_REMATCH[3]}"
    [[ "${new[i]}" =~ ${package_line} ]] && [ "${BASH_REMATCH[1]}${BASH_REMATCH[3]}" = "${key}" ] || return 1
    # プレリリースの順序は sort -V と SemVer で食い違うので、数字だけの版どうしに限る
    if [[ "${key}" =~ version\ =\ $ ]]; then
      old_version="${old[i]#*\"}" new_version="${new[i]#*\"}"
      old_version="${old_version%\"*}" new_version="${new_version%\"*}"
      [[ "${old_version}" =~ ^[0-9]+(\.[0-9]+)*$ && "${new_version}" =~ ^[0-9]+(\.[0-9]+)*$ ]] || return 1
      [ "$(printf '%s\n%s\n' "${old_version}" "${new_version}" | sort -V | tail -n 1)" = "${new_version}" ] || return 1
    fi
  done
}

check_staged() {
  local branch="$1" meta path old_mode new_mode status prefix numstat raw
  prefix="nix/packages/${branch#update-package-}/"
  if [ "${kind}" = package ] && ! git cat-file -e "${base}:${prefix}default.nix" 2>/dev/null; then
    echo "::error::${branch}: main に無いパッケージです"
    return 1
  fi
  numstat="$(git diff --cached --numstat --no-renames "${base}")" || return 1
  if [[ $'\n'"${numstat}" == *$'\n-\t-\t'* ]]; then
    echo "::error::${branch}: バイナリの変更は受け付けません"
    return 1
  fi
  raw="$(mktemp)"
  git diff --cached --raw -z --no-renames "${base}" >"${raw}" || return 1
  while IFS= read -r -d '' meta && IFS= read -r -d '' path; do
    read -r old_mode new_mode _ _ status <<<"${meta#:}"
    case "${kind}" in
      flake)
        [ "${path}:${status}:${old_mode}:${new_mode}" = flake.lock:M:100644:100644 ] && continue
        ;;
      package)
        if [[ "${path}" == "${prefix}"* && "/${path}/" != */../* ]]; then
          if [ "${status}:${old_mode}:${new_mode}" = M:100644:100644 ]; then
            check_lines "${path}" && continue
            echo "::error::${branch}: 版とハッシュの行の値のほかを変える差分です: ${path}"
            return 1
          fi
        fi
        ;;
    esac
    echo "::error::${branch}: 受け付けない変更です: ${status} ${old_mode} -> ${new_mode} ${path}"
    return 1
  done <"${raw}"
}

publish() {
  local dir="$1" branch patch title number remote file
  branch="$(basename "${dir}")"
  patch="${dir}/changes.patch"

  if [[ ! "${branch}" =~ ^update-${kind}-[A-Za-z0-9._-]+$ ]]; then
    echo "::error::${branch}: ${kind} の更新案のブランチ名として受け付けません"
    return 1
  fi
  if [ ! -s "${patch}" ]; then
    echo "::error::${branch}: 差分が空です"
    return 1
  fi
  for file in title body.md changes.patch; do
    if [ ! -f "${dir}/${file}" ] || [ -L "${dir}/${file}" ]; then
      echo "::error::${branch}: ${file} が通常ファイルではありません"
      return 1
    fi
  done
  if grep -q '^GIT binary patch$' "${patch}"; then
    echo "::error::${branch}: バイナリ形式のパッチは受け付けません"
    return 1
  fi
  title="$(head -n 1 "${dir}/title")"
  if grep -Eiq '(close|fix|resolve)[a-z]*:?[[:space:]]+[^[:space:]]*#[0-9]' "${dir}/title" "${dir}/body.md"; then
    echo "::error::${branch}: タイトルか本文に Issue を閉じるキーワードがあります"
    return 1
  fi

  remote="$(git ls-remote origin "refs/heads/${branch}" | cut -f1)" || return 1
  if [ -n "${remote}" ]; then git fetch --quiet origin "${remote}" || return 1; fi
  git fetch --quiet origin main && base="$(git rev-parse FETCH_HEAD)" || return 1
  git reset --quiet --hard "${base}" &&
    git checkout --quiet -B "${branch}" &&
    git apply --index "${patch}" &&
    check_staged "${branch}" &&
    git commit --quiet -m "${title}" || return 1

  if [ -n "${remote}" ] &&
    [ "$(git rev-parse "${remote}^{tree}")" = "$(git rev-parse "HEAD^{tree}")" ] &&
    [ "$(git rev-parse "${remote}^")" = "${base}" ]; then
    echo "前回と同じ更新なので push しません"
  else
    git push --quiet --force-with-lease="refs/heads/${branch}:${remote}" origin "HEAD:refs/heads/${branch}" || return 1
  fi

  # 同じ名前の fork の PR や main 以外への PR は対象にしない
  number="$(gh pr list --head "${branch}" --base main --state open --json number,isCrossRepository \
    --jq '[.[] | select(.isCrossRepository | not)][0].number // empty')" || return 1
  if [ -z "${number}" ]; then
    number="$(gh pr create --head "${branch}" --base main --title "${title}" --body-file "${dir}/body.md")" || return 1
  else
    gh pr edit "${number}" --title "${title}" --body-file "${dir}/body.md" || return 1
  fi
  gh pr merge "${number}" --auto --squash
}

shopt -s nullglob
if [ -d "${proposals}" ]; then
  for dir in "${proposals}"/*/; do
    dir="${dir%/}"
    echo "::group::$(basename "${dir}")"
    publish "${dir}" || failed+=("$(basename "${dir}")")
    echo "::endgroup::"
  done
fi

if [ "${#failed[@]}" -gt 0 ]; then
  echo "::error::PR にできなかった更新案: ${failed[*]}"
  exit 1
fi
