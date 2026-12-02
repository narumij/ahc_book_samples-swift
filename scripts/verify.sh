#!/usr/bin/env bash
# Usage: bash scripts/verify.sh batch|interactive chapter/tools executable...
set -euo pipefail
export LC_ALL=C

mode=$1
tools=$(cd "$2" && pwd)
shift 2
[[ "$mode" == batch || "$mode" == interactive ]]
(( $# > 0 ))
runner=$(cd "$(dirname "$0")" && pwd)/run-sample.sh
out="$tools/out"
mkdir -p "$out"
summary="$out/summary.md"
cat > "$summary" <<'REPORT'
## Sample execution

Inputs: 0000–0009. Times are wall-clock seconds on the CI runner, not AtCoder judge timings.
For interactive runs, time includes waiting for the official tester.
All five problems have a 2-second limit. Exceedances are reported, not used to change the algorithm or fail an otherwise successful run.

| Sample | Input | Score | Seconds | Result | Over 2s |
| --- | --- | ---: | ---: | --- | --- |
REPORT
printf 'sample,input,score,seconds,result,over_2s\n' > "$out/results.csv"
failed=0
for executable in "$@"; do
  executable=$(cd "$(dirname "$executable")" && pwd)/$(basename "$executable")
  name=$(basename "$executable")
  for seed in {0..9}; do
    input=$(printf '%04d' "$seed")
    prefix="$out/$name-$input"
    # Discard only this run's status files, so a previous success cannot mask a failure.
    rm -f "$prefix.status" "$prefix.time"
    result=PASS
    score=-
    seconds=-
    over=-
    if [[ "$mode" == interactive ]]; then
      if ! "$tools/target/release/tester" "$tools/in/$input.txt" \
        bash "$runner" "$executable" "$prefix" > "$prefix.txt" 2> "$prefix.judge"; then
        result=FAIL
      fi
    else
      if ! bash "$runner" "$executable" "$prefix" \
        < "$tools/in/$input.txt" > "$prefix.txt"; then
        result=FAIL
      fi
    fi
    if [[ ! -f "$prefix.status" ]] || [[ $(cat "$prefix.status") != 0 ]]; then
      result=FAIL
    fi
    if [[ "$mode" == interactive ]]; then
      judge=$(cat "$prefix.judge")
      if [[ "$judge" =~ ^Score\ =\ ([0-9]+)$ ]]; then
        score=${BASH_REMATCH[1]}
      else
        result=FAIL
      fi
    fi
    if [[ -f "$prefix.time" ]] && grep -Eq '^[0-9]+\.[0-9]+$' "$prefix.time"; then
      seconds=$(cat "$prefix.time")
      over=no
      if awk -v seconds="$seconds" 'BEGIN { exit !(seconds > 2) }'; then
        over=yes
        printf '::warning::%s / %s: %ss exceeds the problem limit of 2s\n' "$name" "$input" "$seconds"
      fi
    else
      result=FAIL
    fi
    if [[ "$result" == FAIL ]]; then
      failed=1
      printf '::error::%s / %s failed; see verification artifact logs\n' "$name" "$input"
    fi
    printf '| %s | %s | %s | %s | %s | %s |\n' "$name" "$input" "$score" "$seconds" "$result" "$over" >> "$summary"
    printf '%s,%s,%s,%s,%s,%s\n' "$name" "$input" "$score" "$seconds" "$result" "$over" >> "$out/results.csv"
    printf '%s / %s: %s, score=%s, %ss\n' "$name" "$input" "$result" "$score" "$seconds"
  done
done
exit "$failed"
