# Journal and runner

`engine/07_journal.src` writes a run down as its input words and replays it against pinned results. It knows nothing
of a game's state: the game passes closures. Flight (`fly-record`, `fly-verify`) and the alley demo (`record`,
`verify`) use it; `tools/journal/50_main.src` is the smallest example (`tests/journal.sh`).

```
eng-replay 1
game dot              header lines, "key value", the game's own (what the run was made against)
inputs 1:20 2:10      input word : ticks
check 0 1 0b9f...     tick, then one result per column
```

| Function | What |
| --- | --- |
| `jn_record(ticks, every, bot, step, cols)` | run the game; `bot(t)` gives the input word, `step(bits, t)` advances, each `cols[i](t)` gives a result. Returns `bits, cks` |
| `jn_verify(j, step, cols, names)` | replay. Columns are computed in order until one differs (cheap one first). Returns `bad` (-1: all matched), `what`, `seen` |
| `jn_load(path)`, `jn_parse(text)`, `jn_head(j, key)`, `jn_text(heads, bits, cks)` | read and write recordings |
| `jn_rle`, `jn_unrle`, `jn_text_hash`, `jn_fold(h, ints, offset)` | run-length code, text fingerprint, state hash folding |

A recording with no checkpoints, or cut short before them, does not verify.
Not in the library yet: many seeded runs in parallel (the alley demo's `swarm`).
