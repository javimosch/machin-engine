#!/bin/sh
# render the flight sounds with refrain (https://github.com/javimosch/refrain, noncommercial licence); outputs WAVs next to this file
cd "$(dirname "$0")"
REFRAIN=${REFRAIN:-$HOME/ai/refrain/refrain}
export REFRAIN_TELEMETRY=0
"$REFRAIN" render flight.ref --out .
"$REFRAIN" check engine_loop.wav afterburner_loop.wav wind_loop.wav rain_loop.wav ground_rush_loop.wav whoosh.wav warn_pullup.wav impact.wav
