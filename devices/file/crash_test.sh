#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
driver="${script_dir}/bin/file_device_crash_driver"
test_dir="$(mktemp -d)"
trap 'rm -rf "${test_dir}"' EXIT

wait_for_marker() {
  local marker="$1"
  local pid="$2"
  local attempts=0

  while [[ ! -f "${marker}" ]]; do
    if ! kill -0 "${pid}" 2>/dev/null; then
      wait "${pid}" || true
      echo "Crash driver exited before reaching ${marker}" >&2
      return 1
    fi
    attempts=$((attempts + 1))
    if (( attempts > 200 )); then
      kill -KILL "${pid}" 2>/dev/null || true
      wait "${pid}" 2>/dev/null || true
      echo "Timed out waiting for ${marker}" >&2
      return 1
    fi
    sleep 0.05
  done
}

run_crash_case() {
  local phase="$1"
  local verify_mode="$2"
  local marker="${test_dir}/${phase}.ready"
  local pid

  (
    cd "${test_dir}"
    "${driver}" prepare "${test_dir}/unused.marker"
  )
  (
    cd "${test_dir}"
    exec "${driver}" "${phase}" "${marker}"
  ) &
  pid=$!
  wait_for_marker "${marker}" "${pid}"
  kill -KILL "${pid}" 2>/dev/null || true
  wait "${pid}" 2>/dev/null || true

  (
    cd "${test_dir}"
    "${driver}" "${verify_mode}" "${test_dir}/unused.marker"
  )
}

run_crash_case before-sync verify-before
run_crash_case after-sync verify-after
echo "File-device process-crash checks passed (process termination, not power-loss testing)."
