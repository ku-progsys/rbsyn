# AI generated (2026-12-01): count-based exploration for the inference search.
# A global (whole-process) count of how often each term has been part of a program that was actually run against the
# specs. Counting happens only when a program is tested, never when it is generated. A term is identified by its name
# alone: a method name for a call, a variable, constant or literal for a leaf. A hole is not a term (adds 0).
# The score of a program is the sum, over every term occurrence in it, of that term's count; unseen terms add 0.
# Example: after a.b(c) and a.b(a) are run, a = 3, b = 2, c = 1, so a.j(□) scores 3 and a.b(□) scores 5.
# The inference work list is sorted by this score (see SynHelper#comparator_key), so terms tried least come first.
module TermCounts
  COUNTS = Hash.new(0)

  # term occurrences of a (flattened) program AST, holes excluded
  def self.terms(node, acc = [])
    return acc unless node.is_a?(Parser::AST::Node)
    case node.type
    when :hole then return acc
    when :send then acc << [:send, node.children[1]]
    when :const then acc << [:const, node.children[1]]
    when :lvar, :ivar, :envref then acc << [node.type, node.children[0]]
    when :int, :float, :str, :sym then acc << [node.type, node.children[0]]
    when :true, :false, :nil, :self then acc << [node.type]
    end
    node.children.each { |c| terms(c, acc) }
    acc
  end

  # a program was run against the specs: count each of its term occurrences once
  def self.record(prog_wrap)
    prog_wrap.term_list.each { |t| COUNTS[t] += 1 }
  end

  def self.score(prog_wrap)
    prog_wrap.term_list.sum { |t| COUNTS[t] }
  end
end
