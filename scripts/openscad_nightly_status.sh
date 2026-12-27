#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SPEC_FILE="${REPO_ROOT}/.tmp/openscad_nightly_render.spec"
STATUS_FILE="${SPEC_FILE}.status"
LOG_FILE="${SPEC_FILE}.log"
POLL_SECS=5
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
    state="$(status_field state || true)"
    message="$(status_field message || true)"

    if [[ -z "${state}" ]]; then
        echo "$(timestamp) waiting for status file: ${STATUS_FILE}"
        sleep "${POLL_SECS}"
        continue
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
