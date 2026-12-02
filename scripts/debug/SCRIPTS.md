# Debug scripts (AI generated index, started 2026-12-01)

Reusable run and probe scripts in ~/rbsyn_debug_logs. Paths in usage lines are relative to the rbsyn repo
(test/benchmark/<bench>_benchmark.rb). Add a line here whenever a script is kept for reuse.

## Running benchmarks
- `run_once.sh <label> <bench...>` — one `rake bench` run per benchmark, 2 at a time, 20 min (T=seconds to change),
  debug logging, memory sampler, kill above 7000 MB; row per benchmark in docs/benchmark_times.csv; logs in long_<label>/.
  EXTRA_ENV="ITERS=304 DYN_ONLY_MOI=1" passes env to the run.
- `run_long.sh <label> <bench...>` — same as run_once.sh but with INFO_ORDER off.
- `escalate.sh <label> <bench...>` — the user's escalation ladder for unsolved benchmarks (10 min, 20 min, ITERS x2/x4).
- `quickcheck.sh <bench> [secs]` — short traced run of one benchmark, prints what matters for checking a conversion.

## Inference only
- `infer_ladder.sh <bench> [label]` with PATTERN='<regex>' [START=19] [CAP=900] [EXTRA_ENV=...] — inference-only runs
  with doubling ITERS until a learned-type line matching PATTERN appears ("how big a budget until type X is learned").
  Prints ITERS, inference time and the matching lines; logs in ladder_<label>/iters_<N>.log.
  Example: PATTERN='^--- NOMINAL: GitlabDiscussion :noteable_id= => NOMINAL: Integer' EXTRA_ENV="DYN_ONLY_MOI=1"
  infer_ladder.sh gitlab/discussion_build  (2026-12-01: found at ITERS=304, 67 s inference).
- `stop_after_inference.rb` — RUBYOPT=-r harness: exits right after the inference pass prints its learned types; if
  StackProf is running and PROF_OUT is set, saves the profile first.

## Profiling and memory (RUBYOPT=-r harnesses, no source edits)
- `profile.rb` — stackprof over the whole run, PROF_OUT, PROF_MODE=wall|cpu, PROF_STOP_AFTER=<secs> for runs that
  would time out. Read with `bundle exec stackprof <dump> --text`. Combine with stop_after_inference.rb to profile
  inference only.
- `trace_mem.rb` — logs resident memory every MEM_EVERY seconds with the search phase ([MEM] lines).

## Older probes
The trace_*.rb and *_check.rb files are one-off probes from earlier debugging; each has a header comment saying what it
traces. Not indexed yet.
