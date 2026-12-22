# Token-cost benchmark v0 (2026-12-22, agent mg)

Six tasks on the engine itself, done in order, each as one commit, each leaving all 15 tests green (re-baselined where the change is meant to alter output).
Measured by `bench/log.sh` from the git diff: added source lines and their tokens (tiktoken o200k_base, a proxy for the real tokenizer), plus the number of agent tool calls and failed builds.

| # | task | lines | edit tokens | tool calls | failed builds |
|---|---|---|---|---|---|
| 1 | add a prop: barrel (mesh, light, steam, collider, 3 placements) | +9 | 297 | 3 | 0 |
| 2 | write an invariant (camera never inside a static figure) and run the swarm | +6 | 92 | 2 | 0 |
| 3 | fix a swarm-found bug: new invariant exposes 83 of 128 seeds walking through pedestrians; add the solid-figure rule | +56 -17 | 727 | 4 | 0 |
| 4 | add an input: RUN (double speed; names, explain --why, bot policy) | +11 -6 | 345 | 3 | 0 |
| 5 | tune the look: fog tint, bloom, ambient (includes viewing the result) | +5 -5 | 67 | 3 | 0 |
| 6 | add a collision rule: stools and tarp poles become solid; swarm re-run | +3 | 200 | 2 | 0 |
| | **total** | | **1,728** | **17** | **0** |

Fixed costs: ENGINE.md + README.md = 1,410 tokens (what a cold agent should read first); the whole engine source = 40,890 tokens / 3,170 lines (never needed in full: each task touched 1-3 files and `grep` found the spot).
`bench/rebase.sh` (regenerate scene, recompose, rebuild, re-record baselines, run tests) is one call and about 6 s; the full test suite is about 10 s; a 128-seed x 2000-tick swarm is about 1.5 s on 8 processes.

## Honest limits
- The agent doing the tasks wrote the engine and had the code in context: this is a floor, not a cold-start number. Input (context) tokens, reasoning tokens and tool-call overhead are NOT counted; only the tokens of lines added.
- Tokenizer is a proxy (tiktoken), not Claude's.
- No baseline engine was measured (the owner dropped the Godot comparison). The numbers are absolute and repeatable (`git checkout` the commit before a task and redo it), not relative.
- "0 failed builds" holds for these six, done with the engine fresh in mind; earlier development had many compile errors (typical: function-scoped `:=`, no nested slice literals, arena string lifetime) now listed in ENGINE.md.
- Task 2 found nothing (the scene was clean for that invariant); a clean swarm is a legitimate result.
- A fair comparison needs the same six tasks on a baseline stack, done by a cold agent, several times (variance).

## What the loop gives (qualitative)
Every task ended with an exact pass/fail (tests, swarm exit code), and the one bug found (task 3) came with a replayable recording, a causal explanation (`explain --why`) and a fix verified by re-running the same seeds.

## Cold-agent run (same six tasks, 2026-12-22)
Six fresh Sonnet subagents, one per task, each with only README.md + ENGINE.md, in a copy of the repo at the commit before that task (`../cold/taskN`), no hints beyond the plain-language task. Token numbers are the subagent's total usage (input + output, as reported by the harness); edit tokens are measured from the diff with `bench/cold_diff.sh`.

| # | total tokens | tool calls | time | edit tokens (cold / mine) | result |
|---|---|---|---|---|---|
| 1 barrel | 54,311 | 4 | 30 s | 286 / 297 | tests 15/15, swarm clean |
| 2 invariant | 49,573 | 5 | 32 s | 177 / 92 | tests 15/15, swarm clean |
| 3 swarm bug | 53,207 | 10 | 104 s | 708 / 727 | 82 violations found, fixed to 0, tests 15/15 |
| 4 RUN input | 52,024 | 6 | 41 s | 531 / 345 | tests 15/15, swarm clean |
| 5 look | 47,306 | 5 | 28 s | 67 / 67 | tests 15/15 |
| 6 collision | 49,597 | 5 | 40 s | 366 / 200 | tests 15/15, swarm clean |
| **total** | **306,018** | **35** (mine 17) | | **2,135 / 1,728** | 6/6 done first try |

Reading: a cold agent finishes each task in 4-10 tool calls and about 50k total tokens, almost all of it reading and orientation (the edits are 0.1-1.4% of that); every task passed first time with no failed build reported. Familiarity roughly halves tool calls and trims the diff (1,728 vs 2,135 edit tokens).
Weak spots seen: two cold agents did not run `explain --why` to confirm their change; task 2's agent chose its own 0.6 m "inside a figure" radius (the task did not say), and task 3's agent reproduced the bug by temporarily disabling its fix (a fine method, but not a recorded replay).
Still missing: a baseline stack (Godot/other) done by cold agents on the same tasks, and repeats for variance (n=1 per task here).
