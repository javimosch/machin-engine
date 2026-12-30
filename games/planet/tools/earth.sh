#!/bin/sh
# The rest of the Earth, coarse: downloads the AWS Terrarium elevation tiles (zoom 5, ~65 MB; land and ocean floor) and the NASA GIBS Blue Marble
# (4096 x 2048 PNG, ~7.5 MB) into data/earth-src, then bakes data/earth/{height.i16, color.rgb, meta.txt} (~92 MB) with `planet bake-earth`.
# Needs ./planet (./build-planet.sh native) and curl. Data credits: Terrarium (SRTM, ETOPO1 and others, AWS Open Data terrain tiles), NASA Blue Marble.
set -e
cd "$(dirname "$0")/../../.."
[ -x ./planet ] || ./build-planet.sh native
./planet earth-urls --out data/earth-urls.cfg --z 5 --dir data/earth-src
mkdir -p data/earth-src
curl --create-dirs --parallel --parallel-max 24 --retry 3 --fail -s -K data/earth-urls.cfg
./planet bake-earth --src data/earth-src --out data/earth
