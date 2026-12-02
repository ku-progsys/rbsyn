# Todos (2026-11-05)

Next session, first: pass `wrap: false` in `InferTypes#register_learned`, so a learned signature cannot wrap the real
method. Do this before item 5.

1. Clean up `lib/rbsyn/ast/infer_types.rb` to make the error system modular: error handlers loaded from a separate
   `error_handlers` file.
2. Blame arguments of a missing-method error directly: when a `NoMethodError` comes from inside the called method,
   compare `e.receiver` by identity (`equal?`) with each raw argument (and hash value) and blame the one that matches,
   instead of matching class names in the message text. Works when two arguments share a class (the text rule gives up).
3. Collapse `RefineTypesV2` and `CheckErrorPassV2` into one pass.
4. Update concretized programs only after execution, and only if a new type was discovered.
5. Cleanly separate collection from computation in `InferTypes`: `w_instrument` only collects what each call did, and
   merging and registering types is computed later, from what was collected.
6. Test the spec type guard (`lib/rbsyn/spec_type_guard.rb`). It skips inference for a later spec when its argument
   types and assertion calls were seen before, but the branch condition depends on the setup, not the assertions, and
   can need methods no earlier spec used. Its fallback to inference only fires on "No candidates", not on timeout.
   Compare against `INFERENCE_EVERY_PASS=1`.
7. If time: report learned types that are too broad for the user to annotate by hand (an argument position that
   succeeded with several unrelated classes and never failed, e.g. `state_id=` in `issue_close`). Evaluate by
   simulating from run logs: what if the user had been shown the report at round N?
8. Test whether pruning before running (DeadCallPrune rules, PRUNE_CHECK) speeds up synthesis end to end. Earlier
   checks only counted programs run (unstage_user 695 -> 493, activate 716 -> 460), never time or solved count.
   Compare runs with `PRUNE=off` against the default on the passing benchmarks; also the mid-batch re-prune that
   `docs/paper_tracking.md` lists as under evaluation.
9. Make `compute_tout` (`type_ops.rb`) actually consider every overloaded signature. It loops over `tmethod`, but
   every branch returns on the first signature, because the check that would skip non-matching overloads is commented
   out ("BR: TODO force this next statement to respect variance"). Library calls therefore still use only the first
   overload. (Found 2026-11-15.)
10. Nullable results: a `nil` result is lost once the same call is seen returning anything else (RDL puts nil below
    every type, and drops nil from a union on the first comparison). Idea: record a nil result as a stub type `NA`
    (a plain class, not below other types), merge `X` and `NA` into the union `X or NA`, treat `NA` like nil in the
    checker's nil carve-out. Risk: the typed search would no longer put a nullable result where `X` is expected
    (a search change, needs a before/after comparison). (2026-11-15)
10. Soon: success merging is order-independent only for tree-shaped types (`consolidate_type_successes`,
   `infer_types.rb`). The fixpoint re-merge (7e950b1) handles nominal single-inheritance types (Integer, Float, Numeric
   give {Numeric} in any order), but not hash arguments: {a: Integer}, {a: String}, {b: X} gives
   {a: ?Integer, b: ?X} + {a: String}, while {b: X}, {a: String}, {a: Integer} gives {a: ?String, b: ?X} + {a: Integer}.
   Modules (several ancestors) may break it too, unchecked. The paper will describe merging as order-independent, so
   fix before submission. (Noted 2026-11-15, corrected 2026-11-18.)
11. Paper, not code: describe the `RefineTypesV3` check in `ProgWrapper#build_candidates` as part of generation (it
   types each new candidate with the learned records, and drops one that is pruned). It is intended: it serves
   double duty as retyping. Algorithm 1 in the paper leaves it inside Expand. (Noted 2026-11-16.)
12. Inventory of errors: list every error class and message shape thrown while running candidates (all 21 original
    benchmarks), with counts, and for each say what inference currently does with it: method missing (ALL / ComplexError),
    wildcard blame from a named class (ANY / AnyKeysHash), wrong-key no-go, type-level prune, merely counted, or not
    exploited at all. Mark the unexploited ones that could feed new rules or the speculative-errors branch (e.g.
    `TypeError: can't cast Class`, ActiveRecord's "pass the id" ArgumentError, `missing keyword`, NOT NULL / validation
    errors that say a key or setter is required). The scratchpad harnesses msg_tally.rb / survey.rb already collect the
    messages per run. (Noted 2026-11-17.)
13. `finite_hash` (`expand_hole_pass.rb`) builds every key combination even when a recorded key failure already
    rules a literal out (e.g. `UserEmail.exists?(name: □)` after `{name: ANY}` failed); the checker then prunes it
    right after. Skip those keys at generation instead of building and pruning them. (Noted 2026-11-18.)
14. Inference search is slow, not incomplete (2026-11-18): activate, unstage_user, discussion_build end with "No
    candidates" because inference never learns a method on an object another call returned (activate needs
    `arg0.email_tokens.first.token`, depth 3, for `EmailToken.confirm`). Observed in activate: every reachability call
    during inference was depth 1; the depth-1 level (about 25 calls times every argument fill, column hashes included)
    uses the whole budget (171 iterations). In the limit the search reaches every chain up to the cap, except
    for two settings: holes deeper than INFO_MAX_HOLE_DEPTH (3) are never created in inference, and pruning
    (wrong-type drop, learned failures) can cut a path. A better search technique is advisable: reach deeper chains
    sooner (e.g. narrow depth-1 argument fills, or interleave depths) instead of strict smallest-first. For the
    paper: complete up to the depth cap, minus prunes; slow in the width of each depth.
15. Try (Bryan's note, 2026-11-22): leave obvious operator types annotated (`==`, `!=`, `<`, `>`) instead of
    learning them, or merge their records eagerly. In the 2026-11-18 run these operators (plus `!`) account for many
    of the learned (receiver, method) pairs and success records, inflating the "types recovered" count and spending
    inference budget on methods whose types are not in question. Compare solved count, time and types recovered.
16. Run the 2 missing benchmarks (noted 2026-11-22): the original RbSyn repo (~/rbsyn, master) has 23 benchmark
    files; rbsyn2 has 21. Missing here: `synthetic/odd_even` and `gitlab/user_disable_2fa`. Convert them to the %dyn
    setting and run both fully typed and with inference, then update the paper's counts ("18 benchmarks", 16 of 18,
    11 of 16, and the 45 annotated methods, which already include odd_even's 5).
