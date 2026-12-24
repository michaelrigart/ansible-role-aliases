#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export ANSIBLE_DEPRECATION_WARNINGS=true

check() {
  local output status=0
  output=$("$@" 2>&1) || status=$?
  echo "$output"
  [ "$status" -eq 0 ] || exit "$status"
  if grep -q '\[DEPRECATION WARNING\]' <<<"$output"; then
    echo "FAIL: $1 printed a deprecation warning" >&2
    exit 1
  fi
}

check ansible-playbook -i tests/inventory tests/test.yml --syntax-check
check ansible-lint --offline
