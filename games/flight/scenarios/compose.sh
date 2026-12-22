#!/bin/sh
# compose the scenario sources with decor (>= 0.5.0) into games/flight/scenarios/plans/NAME/plan.json; the engine reads the plans, never the sources.
# usage: games/flight/scenarios/compose.sh [decor-binary]   (default: $DECOR, ~/ai/decor/decor, then decor on PATH)
cd "$(dirname "$0")/.."
D="${1:-${DECOR:-$HOME/ai/decor/decor}}"; [ -x "$D" ] || D=$(command -v decor)
for f in games/flight/scenarios/*.dec; do
  n=$(basename "$f" .dec); mkdir -p "games/flight/scenarios/plans/$n"
  "$D" compose "$f" -o "games/flight/scenarios/plans/$n" || exit 1
done
