#!/usr/bin/env bash

set -euo pipefail

readonly proposal_files=(title body.md changes.patch)
readonly artifact_size_limit=1048576
readonly extraction_read_limit=$((artifact_size_limit + 1))
readonly proposal_name_prefix="update-${KIND:?KIND is required}-"
readonly run_api_path="${REPO:?REPO is required}/actions/runs/${RUN_ID:?RUN_ID is required}"
readonly attempt_api_path="${run_api_path}/attempts/${ATTEMPT:?ATTEMPT is required}"
readonly proposals_dir="${RUNNER_TEMP:?RUNNER_TEMP is required}/proposals"

artifact_list_filter() {
  local attempt_started_at="$1"
  printf '%s\n' \
    '.artifacts[]' \
    "  | select((.name | startswith(\"${proposal_name_prefix}\")) and .created_at >= \"${attempt_started_at}\")" \
    '  | "\(.id)\t\(.name)\t\(.size_in_bytes)"'
}

download_proposal() {
  local artifact_id="$1" name="$2" size="$3" file work
  work="$(mktemp -d)"
  if [ "${size}" -gt "${artifact_size_limit}" ]; then
    rm -rf "${work}"
    return 1
  fi
  if ! gh api "${REPO}/actions/artifacts/${artifact_id}/zip" >"${work}/artifact.zip"; then
    rm -rf "${work}"
    return 1
  fi
  for file in "${proposal_files[@]}"; do
    if ! unzip -p "${work}/artifact.zip" "${file}" | head -c "${extraction_read_limit}" >"${work}/${file}"; then
      rm -rf "${work}"
      return 1
    fi
    if [ "$(wc -c <"${work}/${file}")" -gt "${artifact_size_limit}" ]; then
      rm -rf "${work}"
      return 1
    fi
  done
  mv "${work}/title" "${work}/body.md" "${work}/changes.patch" "${proposals_dir}/${name}/"
  rm -rf "${work}"
}

main() {
  local attempt_started_at artifact_id name size
  mkdir -p "${proposals_dir}"
  attempt_started_at="$(gh api "${attempt_api_path}" --jq .run_started_at)"
  gh api --paginate "${run_api_path}/artifacts" --jq "$(artifact_list_filter "${attempt_started_at}")" |
    while IFS=$'\t' read -r artifact_id name size; do
      mkdir -p "${proposals_dir}/${name}"
      if ! download_proposal "${artifact_id}" "${name}" "${size}"; then
        echo "::warning::${name} を取れませんでした"
      fi
    done
}

main "$@"
