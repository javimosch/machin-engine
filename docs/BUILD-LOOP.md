# The edit-to-see loop: `eng`

One command takes a change to where you look at it, and says how long each step took. `eng` is its own small program (`./build-eng.sh`), separate from `eng-read`.

    eng doctor                    # are the tools the game needs there?
    eng loop page                 # change -> running page
    eng loop pc                   # change -> test PC (needs the variables the loop lists under env)
    eng loop page --dry-run       # what would run
    eng guide                     # the manifest format
    eng phone BUILD --places F    # time a web build at a phone's size (PHONE-CHECK.md)

The game owns the steps, in `game.json` (at its root or in `games/NAME/`): `name`, `root` (relative to the manifest), `needs`, and `loops`, each with `name`, `steps` (`name`, `run`) and optionally `env`, `url`, `serve`.

With `url`, `serving` only says something answers. Add `dir` and `check` (a file under `dir`, as `url` serves it) and the loop fails with `stale_page` when the served file is not the one just built. `wait` gives a server started by a step that many seconds to listen. A step that found nothing to do prints the line `eng: skipped` and is reported as skipped. In the answer, `dirty` means tracked files differ from `commit`; `untracked` counts the rest. Machine names, folders and secrets never go in the file: put them in environment variables and list them under `env`.

Behaviour is checked headless first (see `eng-read guide`); this loop is for what has to be looked at.

Not done yet: eng skipping unchanged steps itself and version stamps inside builds (today a step's own script skips), web packaging and its checks, text checks for games other than flight.
