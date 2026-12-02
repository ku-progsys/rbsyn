# Debug scripts (copied from ~/rbsyn_debug_logs, 2026-12-02)

Copies of the reusable run/probe scripts, so they travel with the repo. SCRIPTS.md describes each one. They expect to
live in ~/rbsyn_debug_logs and the repo in /home/bryanr/rbsyn2/rbsyn (hardcoded in run_once.sh and infer_ladder.sh).
On another machine: `mkdir -p ~/rbsyn_debug_logs && cp scripts/debug/* ~/rbsyn_debug_logs/` and fix the `cd` lines.
run_once.sh also reads ~/rbsyn_debug_logs/trace_mem.rb (copied here).
