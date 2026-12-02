# AI generated (2026-12-01): count-based exploration for the inference search.
# A global (whole-process) count of how often each term has been part of a program that was actually run against the
# specs. Counting happens only when a program is tested, never when it is generated. A term is identified by its name
# alone: a method name for a call, a variable, constant or literal for a leaf. A hole is not a term (adds 0).
# The score of a program is the sum, over every term occurrence in it, of that term's count; unseen terms add 0.
# Example: after a.b(c) and a.b(a) are run, a = 3, b = 2, c = 1, so a.j(□) scores 3 and a.b(□) scores 5.
# The inference work list is sorted by this score (see SynHelper#comparator_key), so terms tried least come first.
# Scores are stored on the program (term_score) and recomputed in batches, see assign.
#
# AI altered (2026-12-01, speed): each term gets a small integer id (IDS), the counts are a plain array indexed by id,
# and a program keeps a sparse occurrence vector [id, occurrences, id, occurrences, ...] (cached on the wrapper).
# The score is the dot product of that vector with the counts. Scoring the whole work list every loop with hashed
# array keys took 31% of an inference run (profile 2026-12-01); the order is unchanged.
module TermCounts
  # COUNTS = Hash.new(0) # AI altered: counts indexed by term id, see IDS
  IDS = {}     # term => id
  COUNTS = []  # id => number of run programs the term occurred in (once per occurrence); live, updated on every run
  # AI generated (batched scoring, 2026-12-01): scores are computed against SNAPSHOT, a copy of COUNTS taken every
  # REFRESH_EVERY loops that ran programs. Every score on the work list comes from the same snapshot, so a new program is
  # neither favoured nor penalised against older ones by counts they have not seen. Scores are computed in one place
  # only, TermCounts.assign, called once per loop before new programs are merged into the work list.
  REFRESH_EVERY = 20 # AI generated
  SNAPSHOT = [] # AI generated: id => count at the last refresh (missing id = 0)
  @runs_since_refresh = 0 # AI generated: loops that ran programs since the last refresh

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

  # def self.score(prog_wrap) # AI altered (2026-12-01): batched scoring, see assign; the sort reads term_score
  #   v = prog_wrap.term_vector
  #   s = 0
  #   i = 0
  #   while i < v.size
  #     s += COUNTS[v[i]] * v[i + 1]
  #     i += 2
  #   end
  #   s
  # end

  # AI generated: the only place scores are computed. Called once per loop of the inference search, before the new
  # programs are merged into the work list. ran = this loop ran programs against the specs.
  #   1. a loop that ran programs counts towards the refresh; at REFRESH_EVERY: copy COUNTS into SNAPSHOT and rescore
  #      every program already on the work list (before the new batch, so nothing is scored twice)
  #   2. score the new batch against the (possibly just refreshed) snapshot
  def self.assign(work_list, new_programs, ran) # AI generated
    if ran # AI generated
      @runs_since_refresh += 1 # AI generated
      if @runs_since_refresh >= REFRESH_EVERY # AI generated
        @runs_since_refresh = 0 # AI generated
        SNAPSHOT.replace(COUNTS) # AI generated
        work_list.each { |pw| pw.term_score = dot(pw.term_vector) } # AI generated
      end # AI generated
    end # AI generated
    new_programs.each { |pw| pw.term_score = dot(pw.term_vector) } # AI generated
  end

  # AI generated: dot product of a sparse occurrence vector [id, n, id, n, ...] with SNAPSHOT
  def self.dot(v) # AI generated
    s = 0 # AI generated
    i = 0 # AI generated
    while i < v.size # AI generated
      s += (SNAPSHOT[v[i]] || 0) * v[i + 1] # AI generated
      i += 2 # AI generated
    end # AI generated
    s # AI generated
  end
end
