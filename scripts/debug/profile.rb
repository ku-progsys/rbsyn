# loaded with RUBYOPT=-r (no source edits): profiles the whole run with stackprof and writes PROF_OUT (default
# ~/rbsyn_debug_logs/prof.dump) at exit. PROF_MODE=wall (default; includes DB/IO waits) or cpu.
# PROF_STOP_AFTER=<seconds>: write the profile from a timer thread and exit the process, so a run that would time out
# still leaves a complete profile. PROF_RAW=0 skips raw samples (much smaller dump, no flamegraph).
require "stackprof"
$__prof_out = (ENV["PROF_OUT"] || File.expand_path("~/rbsyn_debug_logs/prof.dump"))
$__prof_written = false
def __prof_write
  return if $__prof_written
  $__prof_written = true
  StackProf.stop
  out = "#{$__prof_out}.#{Process.pid}"  # rake runs tests in a child process
  StackProf.results(out)
  warn "[PROF] written #{out}"
end
StackProf.start(mode: (ENV["PROF_MODE"] || "wall").to_sym, interval: 1000, raw: ENV["PROF_RAW"] != "0")
at_exit { __prof_write }
if ENV["PROF_STOP_AFTER"]
  Thread.new {
    sleep ENV["PROF_STOP_AFTER"].to_f
    if $0.include?("rake_test_loader")  # only the test child, not the rake parent
      warn "[PROF] stop timer fired after #{ENV['PROF_STOP_AFTER']}s"
      __prof_write
      $stderr.flush
      exit!(0)
    end
  }
end
