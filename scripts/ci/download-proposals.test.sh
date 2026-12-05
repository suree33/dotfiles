#!/usr/bin/env bash

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="${1:-${root}/scripts/ci/download-proposals.sh}"
script="$(cd "$(dirname "${script}")" && pwd)/$(basename "${script}")"
transcript="${2:-}"

for tool in zip unzip; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    printf 'download-proposals test needs %s; run it through nix develop\n' "${tool}"
    exit 1
  fi
done

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

declare -i failures=0
declare -a record=()

bin="${tmp}/bin"
zip_dir="${tmp}/zips"
gh_log="${tmp}/gh.log"
mkdir -p "${bin}" "${zip_dir}"

cat >"${bin}/gh" <<'GH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >>"${FAKE_GH_LOG}"
if [[ "$*" == *"/attempts/"* ]]; then
  printf '%s\n' "${FAKE_RUN_STARTED_AT}"
  exit 0
fi
if [[ "$*" == *"/zip"* ]]; then
  for arg in "$@"; do
    if [[ "${arg}" =~ /actions/artifacts/([0-9]+)/zip ]]; then
      cat "${FAKE_ZIP_DIR}/${BASH_REMATCH[1]}.zip"
      exit 0
    fi
  done
  exit 1
fi
if [[ "$*" == *"/artifacts"* ]]; then
  if [ -n "${FAKE_ARTIFACTS}" ]; then printf '%s\n' "${FAKE_ARTIFACTS}"; fi
  exit 0
fi
exit 1
GH
chmod +x "${bin}/gh"

fake_run_started_at='2026-01-01T00:00:00Z'
fake_artifacts=''
last_output=''
last_status=0

fail() {
  failures+=1
  printf 'FAIL %s\n' "$*"
}

make_zip() {
  local id="$1" name="$2"
  local src="${tmp}/src-${id}"
  rm -rf "${src}"
  mkdir -p "${src}"
  printf 'chore(nix): update %s\n' "${name}" >"${src}/title"
  printf 'Automated update of %s.\n' "${name}" >"${src}/body.md"
  printf 'diff --git a/x b/x\n' >"${src}/changes.patch"
  (cd "${src}" && zip -q "${zip_dir}/${id}.zip" title body.md changes.patch)
}

run_download() {
  local out_dir="$1"
  rm -rf "${out_dir}"
  mkdir -p "${out_dir}"
  : >"${gh_log}"
  last_output="$(env \
    RUNNER_TEMP="${out_dir}" \
    KIND=package \
    REPO=repos/example/dotfiles \
    RUN_ID=42 \
    ATTEMPT=3 \
    FAKE_ARTIFACTS="${fake_artifacts}" \
    FAKE_RUN_STARTED_AT="${fake_run_started_at}" \
    FAKE_ZIP_DIR="${zip_dir}" \
    FAKE_GH_LOG="${gh_log}" \
    PATH="${bin}:${PATH}" \
    bash "${script}" 2>&1)"
  last_status=$?
  record+=("### ${out_dir##*/} exit=${last_status}" "${last_output}")
}

listing() {
  local path="$1" entry
  local -a entries=()
  for entry in "${path}"/*; do
    [ -e "${entry}" ] || continue
    entries+=("${entry##*/}")
  done
  [ "${#entries[@]}" -gt 0 ] || return 0
  printf '%s\n' "${entries[@]}" | sort | tr '\n' ' '
}

make_zip 11 update-package-demo
make_zip 12 update-package-other
fake_artifacts=$'11\tupdate-package-demo\t5000\n12\tupdate-package-other\t6000'
run_download "${tmp}/out-normal"
[ "${last_status}" -eq 0 ] || fail "normal: exit ${last_status}: ${last_output}"
[ -z "${last_output}" ] || fail "normal: unexpected output: ${last_output}"
[ "$(listing "${tmp}/out-normal/proposals/update-package-demo")" = 'body.md changes.patch title ' ] ||
  fail "normal: unexpected files in update-package-demo: $(listing "${tmp}/out-normal/proposals/update-package-demo")"
[ "$(cat "${tmp}/out-normal/proposals/update-package-demo/title")" = 'chore(nix): update update-package-demo' ] ||
  fail 'normal: title content'
[ "$(cat "${tmp}/out-normal/proposals/update-package-other/title")" = 'chore(nix): update update-package-other' ] ||
  fail 'normal: other title content'
grep -Fq 'startswith("update-package-")' "${gh_log}" || fail 'normal: filter lacks the name prefix'
grep -Fq 'created_at >= "2026-01-01T00:00:00Z"' "${gh_log}" || fail 'normal: filter lacks the attempt start'

make_zip 21 update-package-oversize
fake_artifacts=$'21\tupdate-package-oversize\t2000000'
run_download "${tmp}/out-oversize"
[ "${last_status}" -eq 0 ] || fail "oversize: exit ${last_status}"
grep -Fq '::warning::update-package-oversize を取れませんでした' <<<"${last_output}" || fail 'oversize: no warning'
grep -Fq '/actions/artifacts/21/zip' "${gh_log}" && fail 'oversize: artifact was downloaded'
[ -z "$(listing "${tmp}/out-oversize/proposals/update-package-oversize")" ] || fail 'oversize: files were kept'

printf 'not a zip\n' >"${zip_dir}/31.zip"
fake_artifacts=$'31\tupdate-package-broken\t5000'
run_download "${tmp}/out-broken"
[ "${last_status}" -eq 0 ] || fail "broken: exit ${last_status}"
grep -Fq '::warning::update-package-broken を取れませんでした' <<<"${last_output}" || fail 'broken: no warning'
[ -z "$(listing "${tmp}/out-broken/proposals/update-package-broken")" ] || fail 'broken: files were kept'

make_zip 41 update-package-expanding
head -c 1200000 /dev/zero | tr '\0' 'a' >"${tmp}/src-41/changes.patch"
(cd "${tmp}/src-41" && rm -f "${zip_dir}/41.zip" && zip -q "${zip_dir}/41.zip" title body.md changes.patch)
fake_artifacts=$'41\tupdate-package-expanding\t5000'
run_download "${tmp}/out-expanding"
[ "${last_status}" -eq 0 ] || fail "expanding: exit ${last_status}"
grep -Fq '::warning::update-package-expanding を取れませんでした' <<<"${last_output}" || fail 'expanding: no warning'
[ -z "$(listing "${tmp}/out-expanding/proposals/update-package-expanding")" ] || fail 'expanding: files were kept'

if [ -n "${transcript}" ]; then
  printf '%s\n' "${record[@]}" >"${transcript}"
fi

if [ "${failures}" -gt 0 ]; then
  printf '%s\n' "${record[@]}"
  printf '%s checks failed\n' "${failures}"
  exit 1
fi
echo 'download-proposals regression checks passed'
