# loaded with RUBYOPT=-r (no source edits): logs this process's resident memory every MEM_EVERY seconds (default 10),
# with the current search phase (ADD_DYN) and the iteration count from trace_learned.rb if loaded.
$__mem_t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
Thread.new {
  loop {
    sleep((ENV["MEM_EVERY"] || "10").to_f)
    rss = File.read("/proc/self/status")[/VmRSS:\s+(\d+)/, 1].to_i / 1024
    t = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - $__mem_t0).round
    warn "[MEM] t=#{t}s rss=#{rss}MB phase=#{ENV['ADD_DYN'] == 'TRUE' ? 'inference' : 'typed'} iter=#{$__iters.to_i}"
  }
}
