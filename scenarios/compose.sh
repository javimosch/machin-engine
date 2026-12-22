#!/bin/sh
# compose the scenario sources with decor (>= 0.5.0) into scenarios/plans/NAME/plan.json; the engine reads the plans, never the sources.
# usage: scenarios/compose.sh [decor-binary]   (default: $DECOR, ~/ai/decor/decor, then decor on PATH)
cd "$(dirname "$0")/.."
D="${1:-${DECOR:-$HOME/ai/decor/decor}}"; [ -x "$D" ] || D=$(command -v decor)
for f in scenarios/*.dec; do
  n=$(basename "$f" .dec); mkdir -p "scenarios/plans/$n"
  "$D" compose "$f" -o "scenarios/plans/$n" || exit 1
done
