#!/usr/bin/env bash
## OpenSCAD Snap watcher bridge
##
## Purpose
##   OpenSCAD Snap can fail when an AI tool launches it directly from its own
##   sandbox. This long-running watcher is started by the human user in a
##   terminal, outside that tool sandbox. It launches OpenSCAD and test scripts
##   from its own process context, where Snap access works.
##
## Starting and checking it
##   From the repository root, the human user starts:
##       scripts/watch_openscad_nightly.sh
##   Leave it running while jobs are needed. The watcher hashes the default spec
##   every five seconds, so content changes are noticed even if file timestamps
##   have only one-second precision. On startup, it arms the current spec without
##   running it; a later edit starts a batch. Add or increment a comment such as
##   `# rerun: 2` to rerun unchanged jobs after editing their source code.
##   Blocks run in order; the first failed block stops the rest. Batch status
##   stays running until all blocks finish. The status checker waits for a result
##   carrying the current spec signature. The AI should not silently start a
##   second watcher. The human user can inspect status and logs with:
##       scripts/openscad_nightly_status.sh
##
## Default files
##   Spec:   .tmp/openscad_nightly_render.spec
##   Status: .tmp/openscad_nightly_render.spec.status
##   Log:    .tmp/openscad_nightly_render.spec.log
##   Per-job runner logs: .tmp/watcher-jobs/
##
## Spec format
##   Blank lines separate jobs. Lines beginning with # are ignored.
##   Comments still change the spec signature, so `# rerun: N` is a useful
##   explicit trigger without changing any job's arguments.
##
##   A direct render block is output path, input path, then OpenSCAD arguments:
##       preview.stl
##       src/examples/basics/main_basics.scad
##       -D T=0
##
##   Typed runner blocks call fixed scripts:
##       @unit
##       env UNIT_TEST_JOBS=1
##
##       @regression
##       args diff --tolerance normal --case segments/retrograde_seam_supports.scad
##       env REGRESSION_JOBS=1
##   @unit invokes src/tests/run_all.sh and accepts env settings but no args.
##   @regression invokes src/tests/regression/run_regression.sh. Args are passed
##   as whitespace-separated tokens; each env line contains one NAME=VALUE.
##   Runner blocks never invoke a shell. Regression mode `generate` can update
##   baselines, so use it only when that is explicitly intended.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${REPO_ROOT}/.tmp"
SPEC_FILE="${1:-${TMP_DIR}/openscad_nightly_render.spec}"
POLL_SECS="${POLL_SECS:-5}"
STATUS_FILE="${STATUS_FILE:-${SPEC_FILE}.status}"
LOG_FILE="${LOG_FILE:-${SPEC_FILE}.log}"

if ! command -v openscad-nightly >/dev/null 2>&1; then
    echo "watch_openscad_nightly: openscad-nightly not found in PATH" >&2
    exit 1
fi

mkdir -p "${TMP_DIR}"
mkdir -p "$(dirname "${STATUS_FILE}")"
mkdir -p "$(dirname "${LOG_FILE}")"

timestamp() {
    date '+%Y-%m-%d %H:%M:%S%z'
}

log_event() {
    local level="$1"
    shift
    local msg="$*"
    printf '%s [%s] %s\n' "$(timestamp)" "${level}" "${msg}" | tee -a "${LOG_FILE}"
}

write_status() {
    local state="$1"
    shift
    local msg="$*"
    local status_tmp="${STATUS_FILE}.tmp.$$"
    cat > "${status_tmp}" <<EOF
timestamp=$(timestamp)
state=${state}
spec_file=${SPEC_FILE}
output_file=${LAST_OUTPUT_PATH:-}
input_file=${LAST_INPUT_PATH:-}
job_type=${LAST_JOB_TYPE:-}
spec_signature=${CURRENT_SPEC_SIGNATURE:-}
cmd=${LAST_CMD_STR:-}
job_log_file=${LAST_JOB_LOG_PATH:-}
message=${msg}
EOF
    mv -f "${status_tmp}" "${STATUS_FILE}"
}

normalize_output_path() {
    local path="$1"
    if [[ "${path}" = /* ]]; then
        printf '%s\n' "${path}"
    else
        printf '%s\n' "${TMP_DIR}/${path}"
    fi
}

normalize_input_path() {
    local path="$1"
    if [[ "${path}" = /* ]]; then
        printf '%s\n' "${path}"
    else
        printf '%s\n' "${REPO_ROOT}/${path}"
    fi
}

spec_job_count() {
    local spec_file="$1"
    local line in_job=0 count=0

    while IFS= read -r line || [[ -n "${line}" ]]; do
        if [[ "${line}" =~ ^[[:space:]]*# ]]; then
            continue
        fi
        if [[ "${line}" =~ ^[[:space:]]*$ ]]; then
            if (( in_job )); then
                count=$((count + 1))
                in_job=0
            fi
            continue
        fi
        in_job=1
    done < "${spec_file}"

    if (( in_job )); then
        count=$((count + 1))
    fi

    printf '%s\n' "${count}"
}

render_job() {
    local spec_file="$1"
    local job_idx="$2"
    local job_total="$3"
    shift 3
    local output_raw input_raw
    local -a spec_lines extra_args cmd
    local args_str="" output_path input_path job_log_path
    local rc

    spec_lines=("$@")

    if (( ${#spec_lines[@]} < 2 )); then
        log_event ERROR "job ${job_idx}/${job_total}: needs at least output and input lines: ${spec_file}"
        write_status error "job ${job_idx}/${job_total} needs at least output and input lines"
        return 1
    fi

    output_raw="${spec_lines[0]}"
    input_raw="${spec_lines[1]}"

    if (( ${#spec_lines[@]} > 2 )); then
        args_str="$(printf '%s ' "${spec_lines[@]:2}")"
    fi

    output_path="$(normalize_output_path "${output_raw}")"
    input_path="$(normalize_input_path "${input_raw}")"
    job_log_path="${output_path}.openscad.log"
    LAST_JOB_TYPE="direct-render"
    LAST_OUTPUT_PATH="${output_path}"
    LAST_INPUT_PATH="${input_path}"
    LAST_JOB_LOG_PATH="${job_log_path}"

    if [[ ! -f "${input_path}" ]]; then
        log_event ERROR "job ${job_idx}/${job_total}: input file not found: ${input_path}"
        write_status error "job ${job_idx}/${job_total}: input file not found"
        return 1
    fi

    mkdir -p "$(dirname "${output_path}")"

    extra_args=()
    if [[ -n "${args_str// }" ]]; then
        # User-controlled local convenience script: allow ordinary shell quoting
        # in the spec file for -D expressions and similar flags.
        if ! eval "extra_args=( ${args_str} )" 2>"${job_log_path}"; then
            log_event ERROR "job ${job_idx}/${job_total}: could not parse direct-render arguments"
            if [[ -s "${job_log_path}" ]]; then
                sed 's/^/    /' "${job_log_path}" | tee -a "${LOG_FILE}"
            fi
            write_status error "job ${job_idx}/${job_total}: could not parse direct-render arguments"
            return 2
        fi
    fi

    cmd=(openscad-nightly -o "${output_path}" "${extra_args[@]}" "${input_path}")
    printf -v LAST_CMD_STR '%q ' "${cmd[@]}"
    LAST_CMD_STR="${LAST_CMD_STR% }"

    log_event INFO "job ${job_idx}/${job_total}: running ${LAST_CMD_STR}"
    write_status running "job ${job_idx}/${job_total}: render started"

    if "${cmd[@]}" > "${job_log_path}" 2>&1; then
        log_event INFO "job ${job_idx}/${job_total}: completed output=${output_path} log=${job_log_path}"
        write_status running "job ${job_idx}/${job_total}: render completed; batch still in progress"
    else
        rc=$?
        log_event ERROR "job ${job_idx}/${job_total}: render failed rc=${rc} output=${output_path} log=${job_log_path}"
        if [[ -s "${job_log_path}" ]]; then
            log_event ERROR "job ${job_idx}/${job_total}: OpenSCAD output follows"
            sed 's/^/    /' "${job_log_path}" | tee -a "${LOG_FILE}"
        fi
        write_status error "job ${job_idx}/${job_total}: render failed rc=${rc}"
        return "${rc}"
    fi
}

runner_job() {
    local job_idx="$1"
    local job_total="$2"
    shift 2
    local -a spec_lines cmd args env_assignments parsed_words
    local header directive value job_type script_path job_log_path rc

    spec_lines=("$@")
    header="${spec_lines[0]:-}"
    case "${header}" in
        @unit)
            job_type="unit"
            script_path="${REPO_ROOT}/src/tests/run_all.sh"
            ;;
        @regression)
            job_type="regression"
            script_path="${REPO_ROOT}/src/tests/regression/run_regression.sh"
            ;;
        *)
            log_event ERROR "job ${job_idx}/${job_total}: unknown runner marker: ${header}"
            write_status error "job ${job_idx}/${job_total}: unknown runner marker"
            return 1
            ;;
    esac

    LAST_JOB_TYPE="${job_type}"
    LAST_OUTPUT_PATH=""
    LAST_INPUT_PATH=""
    job_log_path="${TMP_DIR}/watcher-jobs/job_$(printf '%02d' "${job_idx}")_${job_type}.log"
    LAST_JOB_LOG_PATH="${job_log_path}"
    args=()
    env_assignments=()

    for value in "${spec_lines[@]:1}"; do
        [[ -n "${value//[[:space:]]/}" ]] || continue
        directive="${value%%[[:space:]]*}"
        case "${directive}" in
            args)
                value="${value#args}"
                value="${value#${value%%[![:space:]]*}}"
                if [[ -n "${value}" ]]; then
                    parsed_words=()
                    read -r -a parsed_words <<<"${value}"
                    args+=("${parsed_words[@]}")
                fi
                ;;
            env)
                value="${value#env}"
                value="${value#${value%%[![:space:]]*}}"
                if [[ ! "${value}" =~ ^[A-Za-z_][A-Za-z0-9_]*=.*$ ]]; then
                    log_event ERROR "job ${job_idx}/${job_total}: env directive needs NAME=VALUE"
                    write_status error "job ${job_idx}/${job_total}: invalid env directive"
                    return 1
                fi
                env_assignments+=("${value}")
                ;;
            *)
                log_event ERROR "job ${job_idx}/${job_total}: expected args or env directive, got: ${value}"
                write_status error "job ${job_idx}/${job_total}: invalid runner directive"
                return 1
                ;;
        esac
    done

    if [[ "${job_type}" == "unit" && ${#args[@]} -gt 0 ]]; then
        log_event ERROR "job ${job_idx}/${job_total}: @unit accepts env directives; run_all.sh has no positional arguments"
        write_status error "job ${job_idx}/${job_total}: @unit does not accept args"
        return 1
    fi

    cmd=(env "OPENSCAD_BIN=openscad-nightly" "${env_assignments[@]}" "${script_path}" "${args[@]}")
    printf -v LAST_CMD_STR '%q ' "${cmd[@]}"
    LAST_CMD_STR="${LAST_CMD_STR% }"

    mkdir -p "$(dirname "${job_log_path}")"
    log_event INFO "job ${job_idx}/${job_total}: running ${LAST_CMD_STR}"
    write_status running "job ${job_idx}/${job_total}: ${job_type} runner started"

    if (cd "${REPO_ROOT}" && "${cmd[@]}") >"${job_log_path}" 2>&1; then
        log_event INFO "job ${job_idx}/${job_total}: ${job_type} runner completed log=${job_log_path}"
        write_status running "job ${job_idx}/${job_total}: ${job_type} runner completed; batch still in progress"
    else
        rc=$?
        log_event ERROR "job ${job_idx}/${job_total}: ${job_type} runner failed rc=${rc} log=${job_log_path}"
        if [[ -s "${job_log_path}" ]]; then
            log_event ERROR "job ${job_idx}/${job_total}: runner output tail follows"
            tail -n 120 "${job_log_path}" | sed 's/^/    /' | tee -a "${LOG_FILE}"
        fi
        write_status error "job ${job_idx}/${job_total}: ${job_type} runner failed rc=${rc}"
        return "${rc}"
    fi
}

run_job() {
    local spec_file="$1"
    local job_idx="$2"
    local job_total="$3"
    shift 3

    case "${1:-}" in
        @*)
            runner_job "${job_idx}" "${job_total}" "$@"
            ;;
        *)
            render_job "${spec_file}" "${job_idx}" "${job_total}" "$@"
            ;;
    esac
}

render_from_spec() {
    local spec_file="$1"
    local line
    local -a job_lines=()
    local job_total job_idx=0

    job_total="$(spec_job_count "${spec_file}")"
    if (( job_total == 0 )); then
        log_event INFO "spec contains no active jobs: ${spec_file}"
        write_status idle "spec contains no active jobs"
        return 0
    fi

    while IFS= read -r line || [[ -n "${line}" ]]; do
        if [[ "${line}" =~ ^[[:space:]]*# ]]; then
            continue
        fi
        if [[ "${line}" =~ ^[[:space:]]*$ ]]; then
            if (( ${#job_lines[@]} > 0 )); then
                job_idx=$((job_idx + 1))
                if ! run_job "${spec_file}" "${job_idx}" "${job_total}" "${job_lines[@]}"; then
                    log_event ERROR "stopping after failed job ${job_idx}/${job_total}"
                    return 1
                fi
                job_lines=()
            fi
            continue
        fi
        job_lines+=("${line}")
    done < "${spec_file}"

    if (( ${#job_lines[@]} > 0 )); then
        job_idx=$((job_idx + 1))
        if ! run_job "${spec_file}" "${job_idx}" "${job_total}" "${job_lines[@]}"; then
            log_event ERROR "stopping after failed job ${job_idx}/${job_total}"
            return 1
        fi
    fi

    write_status success "all ${job_total} jobs completed"
}

CURRENT_SPEC_SIGNATURE=""
last_sig=""
if [[ -f "${SPEC_FILE}" ]]; then
    startup_sig="$(sha256sum -- "${SPEC_FILE}" 2>/dev/null | awk 'NR == 1 { print $1 }')" || startup_sig=""
    if [[ -n "${startup_sig}" ]]; then
        CURRENT_SPEC_SIGNATURE="${startup_sig}"
        last_sig="${startup_sig}"
    fi
fi

log_event INFO "polling ${SPEC_FILE} every ${POLL_SECS}s"
log_event INFO "relative outputs go to ${TMP_DIR}/"
log_event INFO "relative inputs are resolved from ${REPO_ROOT}/"
log_event INFO "status file: ${STATUS_FILE}"
log_event INFO "log file: ${LOG_FILE}"
write_status idle "watcher started; waiting for a spec change"

while true; do
    if [[ -f "${SPEC_FILE}" ]]; then
        sig="$(sha256sum -- "${SPEC_FILE}" 2>/dev/null | awk 'NR == 1 { print $1 }')" || sig=""
        if [[ -n "${sig}" && "${sig}" != "${last_sig}" ]]; then
            CURRENT_SPEC_SIGNATURE="${sig}"
            if render_from_spec "${SPEC_FILE}"; then
                last_sig="${sig}"
            else
                log_event ERROR "job failed; waiting for spec change"
                last_sig="${sig}"
            fi
        fi
    fi
    sleep "${POLL_SECS}"
done
