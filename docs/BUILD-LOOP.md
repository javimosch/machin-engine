# The edit-to-see loop: `eng`

One command takes a change to where you look at it, and says how long each step took. `eng` is its own small program (`./build-eng.sh`), separate from `eng-read`.

    eng doctor                    # are the tools the game needs there?
    eng loop page                 # change -> running page
    eng loop pc                   # change -> test PC (needs the variables the loop lists under env)
    eng loop page --dry-run       # what would run
    eng guide                     # the manifest format

The game owns the steps, in `game.json` (at its root or in `games/NAME/`): `name`, `root` (relative to the manifest), `needs`, and `loops`, each with `name`, `steps` (`name`, `run`) and optionally `env`, `url`, `serve`. Machine names, folders and secrets never go in the file: put them in environment variables and list them under `env`.

Behaviour is checked headless first (see `eng-read guide`); this loop is for what has to be looked at.

Not done yet: skipping unchanged steps and version stamps inside builds (today a step's own script has to skip), web packaging and its checks, text checks for games other than flight.
