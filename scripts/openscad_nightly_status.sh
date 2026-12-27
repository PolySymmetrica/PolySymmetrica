#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SPEC_FILE="${1:-${REPO_ROOT}/.tmp/openscad_nightly_render.spec}"
STATUS_FILE="${STATUS_FILE:-${SPEC_FILE}.status}"
LOG_FILE="${LOG_FILE:-${SPEC_FILE}.log}"
POLL_SECS="${POLL_SECS:-5}"
TAIL_LINES=120

timestamp() {
    date '+%Y-%m-%d %H:%M:%S%z'
}

status_field() {
    local key="$1"
    if [[ -f "${STATUS_FILE}" ]]; then
        sed -n "s/^${key}=//p" "${STATUS_FILE}" | tail -n 1
    fi
}

snapshot_field() {
    local snapshot="$1"
    local key="$2"
    printf '%s\n' "${snapshot}" | awk -F= -v key="${key}" '
        $1 == key {
            sub(/^[^=]*=/, "")
            value = $0
        }
        END { print value }
    '
}

print_snapshot() {
    local job_log

    echo "== watcher job status =="
    if [[ -f "${STATUS_FILE}" ]]; then
        cat "${STATUS_FILE}"
    else
        echo "status file not found: ${STATUS_FILE}"
    fi

    echo
    echo "== watcher log tail =="
    if [[ -f "${LOG_FILE}" ]]; then
        tail -n "${TAIL_LINES}" "${LOG_FILE}"
    else
        echo "log file not found: ${LOG_FILE}"
    fi

    job_log="$(status_field job_log_file || true)"
    if [[ -n "${job_log}" ]]; then
        echo
        echo "== job output tail =="
        if [[ -f "${job_log}" ]]; then
            tail -n "${TAIL_LINES}" "${job_log}"
        else
            echo "job log file not found: ${job_log}"
        fi
    fi
}

last_line=""

while true; do
    if [[ ! -f "${SPEC_FILE}" ]]; then
        line="$(timestamp) waiting for spec file: ${SPEC_FILE}"
        if [[ "${line}" != "${last_line}" ]]; then
            echo "${line}"
            last_line="${line}"
        fi
        sleep "${POLL_SECS}"
        continue
    fi

    current_signature="$(sha256sum -- "${SPEC_FILE}" 2>/dev/null | awk 'NR == 1 { print $1 }')" || current_signature=""
    status_snapshot="$(cat "${STATUS_FILE}" 2>/dev/null || true)"
    state="$(snapshot_field "${status_snapshot}" state)"
    message="$(snapshot_field "${status_snapshot}" message)"
    recorded_signature="$(snapshot_field "${status_snapshot}" spec_signature)"

    if [[ -z "${state}" || -z "${current_signature}" || "${recorded_signature}" != "${current_signature}" ]]; then
        line="$(timestamp) waiting for watcher status for current spec (state=${state:-unknown})"
        if [[ "${line}" != "${last_line}" ]]; then
            echo "${line}"
            last_line="${line}"
        fi
        sleep "${POLL_SECS}"
        continue
    fi

    if [[ "${state}" != "running" ]]; then
        final_signature="$(sha256sum -- "${SPEC_FILE}" 2>/dev/null | awk 'NR == 1 { print $1 }')" || final_signature=""
        if [[ "${final_signature}" != "${current_signature}" ]]; then
            sleep "${POLL_SECS}"
            continue
        fi
    fi

    line="$(timestamp) state=${state} message=${message}"
    if [[ "${line}" != "${last_line}" ]]; then
        echo "${line}"
        last_line="${line}"
    fi

    if [[ "${state}" != "running" ]]; then
        print_snapshot
        [[ "${state}" != "error" ]]
        exit $?
    fi

    sleep "${POLL_SECS}"
done
