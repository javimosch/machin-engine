# North star

**An engine whose development loop is cheapest for an AI agent, measured in tokens x tries, without giving up determinism or speed.**

Everything else (genre, graphics, platform) is a means. If a feature makes an agent's loop longer, noisier or less checkable, it loses.

## Principles
1. **A run is a pure function.** Scenario + integer input journal -> state. No clocks, no unseeded randomness. A bug report is a journal; a fix is verified by replaying it.
2. **Headless first.** Everything that happens is checkable from a command line: events and why, state by name, check files, hashes. The sim builds and runs without a renderer. A still is for lighting, art, readability and feel; needing one to answer a behaviour question means a query is missing.
3. **State is small, integer and hashable.** One `world_hash` covers all sim state; it is compared between the CLI and the live server and between machines. New state that is not hashed does not exist.
4. **Scenarios are data.** Worlds, units and starts are text (decor `.dec` -> `plan.json`), reviewable in a diff, not code.
5. **Cheap to read, cheap to edit.** One file per system, no annotations, no module system (machin). A cold agent reads README + ENGINE + AGENTS (~4k tokens) and finishes a typical task in 4-10 tool calls.
6. **Honest measurement.** Report cost as tokens x tries on named tasks, with the baseline and the limits stated. A claim without a measurement is a hypothesis.

## What "good" looks like (targets, not yet all met)
| Measure | Last measured | Target |
|---|---|---|
| Build after an edit, sim only (`build-headless.sh`) | ~9 s (24 Dec, busy 8-core laptop) | < 5 s |
| Build after an edit, everything (`build.sh`) | 114-165 s (same day and machine) | < 5 s (incremental) |
| Test suite | ~100 s, 62 checks (same) | parallel, < 20 s |
| Frame (352x192 software, scene with units) | ~15 ms (22 Dec) | stay < 20 ms with 20+ units (needs LOD) |
| Cold agent, typical task | ~50k tokens, 4-10 calls (22 Dec, 6 tasks, n=1) | halve it |
| Replay agrees across machines | yes (22 Dec, x86-64, 2 machines) | also CI on a clean machine |
| Hot reload of scripts/scenarios | no | yes, same journal keeps replaying |

## Not goals
Competing with Unreal/Unity for human teams working in an editor. Photoreal rendering. A general-purpose scripting layer: the engine and the games are machin.

## Appendix: input journal bits (flight game)
1 throttle up/W, 2 down/S, 4 left/A, 8 right/D, 16 roll L, 32 roll R, 64 up/Space, 128 down/Ctrl (crouch), 256 afterburner/Shift (run), 512 VTOL toggle, 1024 terrain assist, 2048 rain, 4096 free look, 8192 third person, 16384 gear, 32768 wheel brake; bits 16-27 analog yaw, 28-39 analog pitch (signed 12 bit, 0.05 deg/tick); 2^40 eject, 2^41 halt toggle, 2^42 dismount/board/exit tank, 2^43 fire, 2^44 place C4, 2^45 detonate. (Low bits double up per mode; high bits are pulses.)
