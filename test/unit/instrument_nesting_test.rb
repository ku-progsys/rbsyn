# AI generated (2026-12-01): does the w_instrument wrapper record one event per method-of-interest call when calls of
# interest are nested? Candidate: arg0.upcase.center(arg0.length), moi = [:upcase, :length, :center].
#   upcase  is a moi call used as the RECEIVER of another moi call (center)
#   length  is a moi call used as an ARGUMENT of another moi call (center)
# The candidate goes through the same steps as AST#eval_ast_second: TrackerRewrite, unparse, instance_eval, then a
# call with @dummyclass set to an InferTypes recorder.
require "test_helper"

describe "w_instrument with nested methods of interest" do
  include AST

  MOI = [:upcase, :length, :center]

  def dyn
    RDL::Type::DynamicType.new
  end

  # arg0.upcase.center(arg0.length), every node typed %dyn as in an inference candidate
  def candidate
    arg0 = s(dyn, :lvar, :arg0)
    upcase = s(dyn, :send, arg0, :upcase)
    length = s(dyn, :send, s(dyn, :lvar, :arg0), :length)
    s(dyn, :send, upcase, :center, length)
  end

  # rewrite, define it as activate-style method `candidate(arg0)` on a fresh class, run it with a fresh recorder
  def run_candidate(value)
    rewriter = TrackerRewrite.new(MOI, {})
    body = rewriter.process(candidate)
    func = s(RDL::Globals.types[:top], :def, :candidate,
             s(RDL::Globals.types[:top], :args, s(RDL::Globals.types[:top], :arg, :arg0)), body)
    src = Unparser.unparse(func)
    recorder = InferTypes.new(MOI, { :"%any" => [] }) # the form DSL#extract_exclude builds from exclude: []
    klass = Class.new
    klass.instance_eval src
    klass.instance_variable_set(:@dummyclass, recorder)
    recorder.reset_instrumentation(rewriter.tracelist)
    result = klass.candidate(value)
    [result, recorder, src, rewriter.tracelist]
  end

  it "wraps all three calls" do
    _, _, src, tracelist = run_candidate("ab")
    _(src.scan("w_instrument").size).must_equal 3
    _(tracelist.size).must_equal 3
  end

  it "returns the same value as the plain program" do
    result, = run_candidate("ab")
    _(result).must_equal "ab".upcase.center("ab".length)
  end

  it "records a success for every call of interest" do
    _, recorder, = run_candidate("ab")
    MOI.each { |m| _(recorder.type_successes[m].size).must_equal 1, "no success recorded for #{m}" }
  end

  it "records the right receiver, argument and result types" do
    _, recorder, = run_candidate("ab")
    str = RDL::Type::NominalType.new("String")
    int = RDL::Type::NominalType.new("Integer")

    up = recorder.type_successes[:upcase].first
    _([up[:recvr], up[:args], up[:result]]).must_equal [str, [], str]

    len = recorder.type_successes[:length].first
    _([len[:recvr], len[:args], len[:result]]).must_equal [str, [], int]

    # center's receiver comes from the nested upcase call, its argument from the nested length call
    cen = recorder.type_successes[:center].first
    _([cen[:recvr], cen[:args], cen[:result]]).must_equal [str, [int], str]
  end

  it "reports all three as new types" do
    _, recorder, = run_candidate("ab")
    _(recorder.get_reset_newtypes.map { |t| t[:method] }.sort).must_equal MOI.sort
  end
end
