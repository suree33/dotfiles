#!/usr/bin/env bash

set -euo pipefail

completion_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions"

mkdir -p "${completion_dir}"

refresh_completion() {
  local output_name="$1"
  local command_name="$2"
  shift 2

  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "${command_name} is not installed; skipping ${output_name} fish completion." >&2
    return 0
  fi

  local completion_file="${completion_dir}/${output_name}.fish"
  local tmp_file
  tmp_file="$(mktemp)"

  if ! "$@" >"${tmp_file}"; then
    rm -f "${tmp_file}"
    echo "Failed to generate ${output_name} fish completion." >&2
    return 1
  fi

  if [[ -f "${completion_file}" ]] && cmp -s "${tmp_file}" "${completion_file}"; then
    rm -f "${tmp_file}"
    echo "${output_name} fish completion is already up to date."
    return 0
  fi

  mv "${tmp_file}" "${completion_file}"
  echo "Updated ${completion_file}"
}

# himalaya completion は標準出力に出さずファイルに書き込むので、それを標準出力に出させる
generate_himalaya_completion() (
  local tmp_dir
  tmp_dir="$(mktemp -d)"
  trap 'rm -rf -- "${tmp_dir}"' EXIT

  himalaya completion --dir "${tmp_dir}" fish >/dev/null
  command cat "${tmp_dir}/himalaya.fish"
)

refresh_completion codex codex codex completion fish
refresh_completion fnm fnm fnm completions --shell fish
refresh_completion himalaya himalaya generate_himalaya_completion
