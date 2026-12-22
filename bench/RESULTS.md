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
