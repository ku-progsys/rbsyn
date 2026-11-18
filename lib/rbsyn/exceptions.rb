class RbSynError < StandardError; end
# AI generated (2026-11-18): the inference budget ran out. Its own class, so a NameError/NoMethodError raised by a
# bug during inference is no longer taken for the end of inference.
class InferenceTimeout < StandardError; end

class AssertionError < RbSynError
  attr_reader :passed_count, :read_set, :write_set

  def initialize(passed_count, read_set, write_set)
    @passed_count = passed_count
    @read_set = read_set
    @write_set = write_set
  end
end
