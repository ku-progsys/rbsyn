# Preliminary results (AI generated, 2026-11-18)

Benchmarks: the original RbSyn benchmarks that fully-typed RbSyn solves (16 of the 21 files; 3 are marked `skip` in
the original files, and fully-typed does not solve `merge` or `clear_global_notice_if_needed` either).

Runs: one run per benchmark (`rake bench`), debug logging.
- Fully-typed: run `bench_vanilla_prog`, 2026-10-12, 300 s limit.
- Ours (%dyn conversion with inference): run `long_full1118`, 2026-11-18, 1200 s limit, commit b117ec1;
  `activate` and `user_exists` re-run after commits 6b8575e and 27926f8 (same day).

Times are test times in seconds.

| Benchmark | Fully-typed | Ours | Result |
|---|---|---|---|
| synthetic/false | 0.12 | 0.02 | solved |
| synthetic/lvar | 0.13 | 0.02 | solved |
| synthetic/branch | 13.7 | 6.9 | solved |
| synthetic/method_chain | 11.7 | 1.75 | solved |
| synthetic/user_exists | 11.0 | 1.36 | solved |
| synthetic/overview_example | 2.7 | - | timeout (1200 s) |
| discourse/activate | 44.8 | - | types not yet discovered (1.85 s) |
| discourse/check_site_contact_username | 148.2 | 206.3 | solved |
| discourse/unstage_user | 24.8 | - | types not yet discovered |
| gitlab/issue_close | 1.13 | 0.57 | solved |
| gitlab/issue_reopen | 90.4 | 3.0 | solved |
| gitlab/discussion_build | 0.23 | - | types not yet discovered |
| diaspora/invitation_code_use | 0.07 | 0.20 | solved |
| diaspora/pod_schedule_check_if_needed | 100.2 | - | timeout (1200 s), in the merge-condition search |
| diaspora/user_confirm_email | 3.3 | 65.0 | solved |
| diaspora/user_process_invite_acceptence | 4.1 | 0.76 | solved |

Solved: fully-typed 16 of 16, ours 11 of 16.

## Types not yet discovered

The run reports "No candidates found": the typed search after inference used every learned signature without passing
the specs, because inference had not yet learned a type the solution needs. In all three cases the missing type is a
method on an object returned by another call:
- `activate`: `EmailToken.confirm(arg0.email_tokens.first.token)` needs `.first` on the collection and
  `EmailToken#token`; neither was learned, so `confirm` never received a String.
- `unstage_user`: no method was run on the `AnotherUser` returned by `AnotherUser.where(nil).first`.
- `discussion_build`: no method was run on the `GitlabDiscussion` returned by `GitlabDiscussion.new`.

Cause (observed in `activate`): every reachability call during inference was depth 1. Smallest programs go first, and
the depth-1 level (about 25 calls, times every argument fill including column hashes) uses the whole inference budget
before any depth-2 or depth-3 chain is built. The search is slow here, not incomplete: in the limit it reaches every
chain up to the inference depth cap (`INFO_MAX_HOLE_DEPTH`, 3), minus what pruning removes. A better search technique
(reaching deeper chains sooner) is advisable; see docs/todos.md item 14.
