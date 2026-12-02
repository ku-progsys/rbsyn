# AI generated (2026-12-01): count-based exploration for the inference search.
# A count, per inference search, of how often each term has been part of a program that was actually run against the
# specs. Counting happens only when a program is tested, never when it is generated. A term is identified by its name
# alone: a method name for a call, a variable, constant or literal for a leaf. A hole is not a term (adds 0).
# The score of a program is the sum, over every term occurrence in it, of that term's count; unseen terms add 0.
# Example: after a.b(c) and a.b(a) are run, a = 3, b = 2, c = 1, so a.j(□) scores 3 and a.b(□) scores 5.
# The inference work list is sorted by this score (see SynHelper#comparator_key), so terms tried least come first.
#
# AI altered (2026-12-01, speed): each term gets a small integer id (IDS), the counts are a plain array indexed by id,
# and a program keeps a sparse occurrence vector [id, occurrences, id, occurrences, ...] (cached on the wrapper).
# The score is the dot product of that vector with the counts. Scoring the whole work list every loop with hashed
# array keys took 31% of an inference run (profile 2026-12-01); the order is unchanged.
module TermCounts
  # COUNTS = Hash.new(0) # AI altered: counts indexed by term id, see IDS
  IDS = {}     # term => id
  COUNTS = []  # id => number of run programs the term occurred in (once per occurrence)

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

  # AI generated: sparse occurrence vector of a program's terms, flat [id, occurrences, ...]; new terms get an id
  def self.vector(node)
    terms(node).tally.flat_map { |t, n| [(IDS[t] ||= (COUNTS << 0).size - 1), n] }
  end

  # AI generated (2026-12-01): counts start from 0 for each inference search (each generate call with add_dyn), so the
  # order of one search (e.g. a merge-condition search) does not depend on what earlier searches ran; term ids are kept.
  # With one global count, synthetic/branch went from 6.9 s to no solution in 7 min.
  def self.reset # AI generated
    COUNTS.fill(0) # AI generated
  end

  # a program was run against the specs: count each of its term occurrences once
  def self.record(prog_wrap)
    # prog_wrap.term_list.each { |t| COUNTS[t] += 1 } # AI altered: occurrence vector
    v = prog_wrap.term_vector # AI generated
    i = 0 # AI generated
    while i < v.size # AI generated
      COUNTS[v[i]] += v[i + 1] # AI generated
      i += 2 # AI generated
    end # AI generated
  end

  def self.score(prog_wrap)
    # prog_wrap.term_list.sum { |t| COUNTS[t] } # AI altered: dot product of the occurrence vector with COUNTS
    v = prog_wrap.term_vector # AI generated
    s = 0 # AI generated
    i = 0 # AI generated
    while i < v.size # AI generated
      s += COUNTS[v[i]] * v[i + 1] # AI generated
      i += 2 # AI generated
    end # AI generated
    s # AI generated
  end
end
