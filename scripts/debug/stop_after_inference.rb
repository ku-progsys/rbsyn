# AI generated debug harness: exit right after the first inference pass prints its learned types (no typed pass)
TracePoint.new(:end) do |tp|
  next unless tp.self.name == "Synthesizer" && !tp.self.instance_variable_get(:@__dl)
  tp.self.instance_variable_set(:@__dl, true)
  tp.self.prepend(Module.new {
    def print_inferred_types(*a)
      super
      $stdout.flush; $stderr.flush
      warn "STOP_AFTER_INFERENCE"
      if defined?(StackProf) && ENV["PROF_OUT"] # AI generated: save the profile before exiting
        StackProf.stop
        StackProf.results(ENV["PROF_OUT"])
      end
      exit!(0)
    end
  })
end.enable
