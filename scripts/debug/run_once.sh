#!/bin/bash
# usage: run_long.sh <label> <list of benchmark names like diaspora/pod_schedule_check_if_needed>
# one run each (rake bench), 2 at a time, TIMEOUT=1200 (override with EXTRA_ENV), debug logging + memory sampler,
# memory watcher kills a run above 7000 MB; appends one row per benchmark to docs/benchmark_times.csv
LABEL="$1"; shift
OUT=~/rbsyn_debug_logs/long_$LABEL; mkdir -p "$OUT"
export OUT LABEL
run_one() {
  f="$1"; name=$(echo "$f" | tr / _); LOG_F=$OUT/$name.log; start=$(date +%s)
  cd /home/bryanr/rbsyn2/rbsyn
  ( env $EXTRA_ENV RUBYOPT="-r$HOME/rbsyn_debug_logs/trace_mem.rb" TIMEOUT=${T:-1200} LOG=DEBUG CONSOLE_LOG=1 timeout -s KILL $(( ${T:-1200} + 120 )) bundle exec rake bench TEST=test/benchmark/${f}_benchmark.rb > $LOG_F 2>&1 < /dev/null ) &
  RUN=$!; wpid=""
  while kill -0 $RUN 2>/dev/null; do
    sleep 2
    [ -z "$wpid" ] && wpid=$(grep -m1 -oE "pid=[0-9]+" $LOG_F 2>/dev/null | cut -d= -f2)
    for p in $(pgrep -f "bin/ruby .*rake_test_loader.rb test/benchmark/${f}_benchmark" ); do
      rss=$(awk '/VmRSS/{print int($2/1024)}' /proc/$p/status 2>/dev/null); [ -z "$rss" ] && continue
      if [ $rss -gt 7000 ]; then echo "watcher: killing pid $p at ${rss}MB after $(( $(date +%s)-start ))s" >> $LOG_F; kill -9 $p; fi
    done
  done
  pkill -9 -f "bin/ruby .*rake_test_loader.rb test/benchmark/${f}_benchmark" 2>/dev/null  # orphan if rake was killed
  L=$(sed 's/\x1b\[[0-9;]*m//g' $LOG_F)
  line=$(echo "$L" | grep -m1 -E "^ +test_[0-9]+.*(PASS|FAIL|ERROR|SKIP) \(")
  status=$(echo "$line" | grep -oE "(PASS|FAIL|ERROR|SKIP)" | head -1)
  t=$(echo "$line" | grep -oE "\(([0-9.]+)s\)" | tr -d '()s')
  err=$(echo "$L" | grep -m1 -A1 "UnexpectedError" | tr '\n' ' ' | sed 's/Minitest::UnexpectedError: *//; s/  */ /g; s/,/;/g' | cut -c1-120)
  if grep -q watcher $LOG_F; then status=MEMORY_KILLED
  elif [ "$status" = ERROR ] && echo "$err" | grep -q "Timeout::Error"; then status=TIMEOUT
  elif [ "$status" = ERROR ] && echo "$err" | grep -q "No candidates"; then status=NO_CANDIDATES
  elif [ -z "$status" ]; then status=NO_RESULT; fi
  peak=$(echo "$L" | grep "^\[MEM\]" | awk -F'rss=' '{split($2,a,"MB"); if (a[1]+0>m) m=a[1]+0} END {print m}')
  inf=$(echo "$L" | grep -E "Inferring Types with|Inference Complete" | head -2 | awk '{print $2}' | tr -d '[' | cut -c12-19 | tr '\n' ' ')
  last_inf=$(echo "$L" | grep -E "Inferring Types|Inference Complete|Inference limit reached" | tail -1)
  stall=""; echo "$last_inf" | grep -q "Inferring Types" && [ "$status" = TIMEOUT ] && stall="STALLED_IN_INFERENCE; "
  note="${stall}inference ${inf}; $err"
  [ "$status" = PASS ] && note="inference ${inf}"
  echo "$(date +%F),$f,bench $EXTRA_ENV,${T:-1200},$status,${t:-$(( $(date +%s)-start ))},$peak,$(echo "$note" | sed 's/,/;/g'),long_$LABEL/$name.log" >> /home/bryanr/rbsyn2/rbsyn/docs/benchmark_times.csv
}
export -f run_one
printf "%s\n" "$@" | xargs -P 2 -I{} bash -c 'run_one "$0"' {}
echo "done: $LABEL"
