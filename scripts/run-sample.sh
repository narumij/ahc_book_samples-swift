#!/usr/bin/env bash
# Keep the submission's exit status and timing even when the tester ignores them.
set -u
export LC_ALL=C
TIMEFORMAT='%R'
{ time "$1" 2> "$2.stderr"; } 2> "$2.time"
status=$?
printf '%s\n' "$status" > "$2.status"
exit "$status"
