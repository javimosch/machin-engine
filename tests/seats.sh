#!/bin/sh
# tests/seats.sh: who may watch planet-serve --seats, who waits and who has to go (games/planet/seats.src), with a clock of its own. Needs machin only, 1 s
cd "$(dirname "$0")/.." || exit 1; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
{ machin encode games/planet/seats.src tests/seats.src > "$T/s.mfl" && machin build "$T/s.mfl" -o "$T/s"; } > "$T/log" 2>&1 || { tail -20 "$T/log"; echo "seats: build"; exit 1; }
"$T/s"
