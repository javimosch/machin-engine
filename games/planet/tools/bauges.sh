#!/bin/sh
# Real terrain for the planet: the Coeur des Bauges (Savoie), from the public repo github.com/javimosch/machin-carto-bauges (data: IGN LiDAR HD
# elevation and BD ORTHO photos, Licence Ouverte 2.0; OpenStreetMap places, ODbL). Fetches it into data/bauges-src (not committed) and bakes
# data/bauges/{height.i16, ortho.rgb, meta.txt} for games/planet (read with mmap). usage: games/planet/tools/bauges.sh [path-to-a-checkout]
set -e
cd "$(dirname "$0")/../../.."
SRC="${1:-data/bauges-src}"
[ -d "$SRC/web/data" ] || git clone -q --depth 1 https://github.com/javimosch/machin-carto-bauges "$SRC"
python3 games/planet/tools/bauges_bake.py "$SRC/web/data" data/bauges
