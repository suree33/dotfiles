#!/usr/bin/env bash

set -uo pipefail

readonly proposal_files=(title body.md changes.patch)
readonly url_safe_version_value='[A-Za-z0-9._+-]'
readonly url_safe_hash_value='[A-Za-z0-9+/=_-]'
readonly version_line="^([[:space:]]*(version|rev) = )\"${url_safe_version_value}+\";$"
readonly hash_line="^([[:space:]]*(hash|sha256|[A-Za-z]+Hash) = )\"${url_safe_hash_value}+\";$"
readonly numeric_version='^[0-9]+(\.[0-9]+)*$'
readonly issue_closing_keyword='(close|fix|resolve)[a-z]*:?[[:space:]]+[^[:space:]]*#[0-9]'

kind="$1"
proposals="$2"
base=""
failed=()

case "${kind}" in
  flake | package) ;;
  *)
    echo "::error::種類は flake か package: ${kind}"
    exit 2
    ;;
esac

quoted_value() {
  local quoted="${1#*\"}"
  printf '%s' "${quoted%\"*}"
}

version_is_numeric_and_not_older() {
  local old_version new_version
  old_version="$(quoted_value "$1")"
  new_version="$(quoted_value "$2")"
  [[ "${old_version}" =~ ${numeric_version} && "${new_version}" =~ ${numeric_version} ]] || return 1
  [ "$(printf '%s\n%s\n' "${old_version}" "${new_version}" | sort -V | tail -n 1)" = "${new_version}" ]
}

only_version_and_hash_values_changed() {
  local path="$1" i key
  local -a old new
  mapfile -t old < <(git show "${base}:${path}") || return 1
  mapfile -t new < <(git show ":${path}") || return 1
  [ "${#old[@]}" -eq "${#new[@]}" ] || return 1
  for i in "${!old[@]}"; do
    [ "${old[i]}" = "${new[i]}" ] && continue
    if [[ "${old[i]}" =~ ${version_line} ]]; then
      key="${BASH_REMATCH[1]}"
      [[ "${new[i]}" =~ ${version_line} ]] && [ "${BASH_REMATCH[1]}" = "${key}" ] || return 1
      version_is_numeric_and_not_older "${old[i]}" "${new[i]}" || return 1
    elif [[ "${old[i]}" =~ ${hash_line} ]]; then
      key="${BASH_REMATCH[1]}"
      [[ "${new[i]}" =~ ${hash_line} ]] && [ "${BASH_REMATCH[1]}" = "${key}" ] || return 1
    else
      return 1
    fi
  done
}

package_prefix() {
  printf 'nix/packages/%s/' "${1#update-package-}"
}

require_package_in_base() {
  local branch="$1"
  if git cat-file -e "${base}:$(package_prefix "${branch}")default.nix" 2>/dev/null; then
    return 0
  fi
  echo "::error::${branch}: main に無いパッケージです"
  return 1
}

reject_binary_staged_changes() {
  local branch="$1" numstat="$2"
  if [[ $'\n'"${numstat}" == *$'\n-\t-\t'* ]]; then
    echo "::error::${branch}: バイナリの変更は受け付けません"
    return 1
  fi
}

allowed_change_flake() {
  local path="$2" status="$3" old_mode="$4" new_mode="$5"
  [ "${path}:${status}:${old_mode}:${new_mode}" = flake.lock:M:100644:100644 ]
}

allowed_change_package() {
  local branch="$1" path="$2" status="$3" old_mode="$4" new_mode="$5"
  [[ "${path}" == "$(package_prefix "${branch}")"* ]] || return 1
  [[ "/${path}/" != */../* ]] || return 1
  [ "${status}:${old_mode}:${new_mode}" = M:100644:100644 ]
}

allowed_change_content_flake() {
  return 0
}

allowed_change_content_package() {
  only_version_and_hash_values_changed "$2"
}

check_staged() {
  local branch="$1" meta path old_mode new_mode status numstat raw
  if [ "${kind}" = package ]; then
    require_package_in_base "${branch}" || return 1
  fi
  numstat="$(git diff --cached --numstat --no-renames "${base}")" || return 1
  reject_binary_staged_changes "${branch}" "${numstat}" || return 1
  raw="$(mktemp)"
  git diff --cached --raw -z --no-renames "${base}" >"${raw}" || return 1
  while IFS= read -r -d '' meta && IFS= read -r -d '' path; do
    read -r old_mode new_mode _ _ status <<<"${meta#:}"
    if ! "allowed_change_${kind}" "${branch}" "${path}" "${status}" "${old_mode}" "${new_mode}"; then
      echo "::error::${branch}: 受け付けない変更です: ${status} ${old_mode} -> ${new_mode} ${path}"
      return 1
    fi
    if "allowed_change_content_${kind}" "${branch}" "${path}"; then
      continue
    fi
    echo "::error::${branch}: 版とハッシュの行の値のほかを変える差分です: ${path}"
    return 1
  done <"${raw}"
}

require_regular_files() {
  local branch="$1" dir="$2" file
  for file in "${proposal_files[@]}"; do
    if [ ! -f "${dir}/${file}" ] || [ -L "${dir}/${file}" ]; then
      echo "::error::${branch}: ${file} が通常ファイルではありません"
      return 1
    fi
  done
}

reject_binary_patch() {
  local branch="$1" patch="$2"
  if grep -q '^GIT binary patch$' "${patch}"; then
    echo "::error::${branch}: バイナリ形式のパッチは受け付けません"
    return 1
  fi
}

reject_issue_closing_keywords() {
  local branch="$1" dir="$2"
  if grep -Eiq "${issue_closing_keyword}" "${dir}/title" "${dir}/body.md"; then
    echo "::error::${branch}: タイトルか本文に Issue を閉じるキーワードがあります"
    return 1
  fi
}

publish() {
  local dir="$1" branch patch title number remote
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
  require_regular_files "${branch}" "${dir}" || return 1
  reject_binary_patch "${branch}" "${patch}" || return 1
  title="$(head -n 1 "${dir}/title")"
  reject_issue_closing_keywords "${branch}" "${dir}" || return 1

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
