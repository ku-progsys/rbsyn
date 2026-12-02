#!/bin/bash
# AI generated (2026-12-01): inference-only runs of one benchmark with doubling ITERS, until a learned-type line
# matching PATTERN appears in the log, or until CAP seconds in total. Each run exits right after the inference pass
# prints its learned types (stop_after_inference.rb), so the typed search never runs.
#
# Usage:   PATTERN='<grep -E regex>' [START=19] [CAP=900] [EXTRA_ENV="DYN_ONLY_MOI=1 ..."] infer_ladder.sh <bench> [label]
#   bench    path under test/benchmark without _benchmark.rb, e.g. gitlab/discussion_build
#   PATTERN  regex matched against the ANSI-stripped log, e.g. '^--- NOMINAL: GitlabDiscussion :save'
# Output:  one line per run (ITERS, wall seconds, inference start/end time, matching lines), then FOUND or NOT FOUND.
# Logs:    ~/rbsyn_debug_logs/ladder_<label>/iters_<N>.log
D=$HOME/rbsyn_debug_logs
BENCH=$1; LABEL=${2:-$(basename "$BENCH")_$(date +%m%d_%H%M)}
[ -z "$BENCH" ] || [ -z "$PATTERN" ] && { echo "usage: PATTERN=... infer_ladder.sh <bench> [label]"; exit 2; }
OUT=$D/ladder_$LABEL; mkdir -p "$OUT"
cd /home/bryanr/rbsyn2/rbsyn; start=$(date +%s); it=${START:-19}; cap=${CAP:-900}
while :; do
  left=$(( cap - ($(date +%s) - start) )); [ $left -le 0 ] && { echo "NOT FOUND (cap ${cap}s)"; exit 1; }
  log=$OUT/iters_$it.log; t0=$(date +%s)
  timeout $left env $EXTRA_ENV ITERS=$it LOG=DEBUG CONSOLE_LOG=1 RUBYOPT="-r$D/stop_after_inference.rb" \
    bundle exec rake bench TEST=test/benchmark/${BENCH}_benchmark.rb > "$log" 2>&1 < /dev/null
  clean=$(sed 's/\x1b\[[0-9;]*m//g' "$log")
  span=$(echo "$clean" | grep -E "Inferring Types with|PRUNE: inference ended" | sed -E 's/^D, \[[^T]+T([0-9:.]+).*/\1/' | tr '\n' ' ')
  hits=$(echo "$clean" | grep -E -- "$PATTERN" | sort -u)
  echo "ITERS=$it wall=$(( $(date +%s) - t0 ))s inference=[${span}] matches=$(echo -n "$hits" | grep -c .)"
  [ -n "$hits" ] && { echo "$hits" | cut -c1-160; echo "FOUND at ITERS=$it ($log)"; exit 0; }
  grep -q "STOP_AFTER_INFERENCE" "$log" || { echo "NOT FOUND (run at ITERS=$it did not finish inference)"; exit 1; }
  it=$(( it * 2 ))
done
