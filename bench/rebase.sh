#!/bin/sh
# regenerate the scene, recompose, rebuild, re-record baselines, run the tests (what an intended visible change costs)
set -e
cd "$(dirname "$0")/.."
python3 alley/gen_alley.py >/dev/null
../tools/decor compose alley/alley.dec -o alley/out >/dev/null
./build.sh >/dev/null
./eng-read record alley/alley.dec alley/out -o tests/walk.rr --ticks 600 --every 60 >/dev/null
./eng-read record alley/alley.dec alley/out -o tests/wall.rr --ticks 200 --every 50 --bot wall >/dev/null
./eng-read golden update tests/golden alley/alley.dec alley/out >/dev/null
./eng-read swarm-run alley/alley.dec alley/out --from 5 --to 5 --ticks 600 | sed 's/.*"cam"/cam/' > tests/seed5.txt
tests/run.sh ./eng-read | tail -1
