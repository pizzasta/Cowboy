#!/usr/bin/env bash
# Run a build step, retrying with exponential backoff (60 s, then 180 s) when
# it fails on a dependency download: e.g. Maven Central's 429 Too Many
# Requests. Any other failure (a compile error, a failing test) fails at
# once; this never turns a real failure into a pass.
#   tool/ci/with_retry.sh flutter build apk --debug
set -uo pipefail
delays=(60 180)
log=$(mktemp)
for attempt in 1 2 3; do
  "$@" 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  [ "$status" -eq 0 ] && exit 0
  if ! grep -qE "Received status code (429|5[0-9][0-9])|Could not resolve all (files|dependencies)|Connection (reset|timed out)|Read timed out" "$log"; then
    exit "$status"   # not a download problem: report it as it is
  fi
  if [ "$attempt" -eq 3 ]; then
    echo "::error::Still failing to download dependencies after 3 attempts."
    exit "$status"
  fi
  wait=${delays[$((attempt - 1))]}
  echo "::warning::Dependency download failed (attempt $attempt); retrying in ${wait}s."
  sleep "$wait"
done
