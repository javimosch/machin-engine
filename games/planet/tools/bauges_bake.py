#!/usr/bin/env python3
"""Bake the Coeur des Bauges data for games/planet.
 height.i16 : the 20 m elevation grid, int16 little endian, decimetres, row 0 = north, nx x ny (as in machin-carto-bauges web/data/height.bin)
 ortho.rgb  : the four photo quadrants joined (NW NE / SW SE), 8-bit RGB, row 0 = north, OW x OH (2x reduced: about 8.5 m a pixel)
 meta.txt   : lines `key value`: nx ny step x0 y1 (Lambert-93 of the west edge / north edge of the grid) cx cy (Lambert-93 of lon/lat below)
              lon lat (degrees, the grid centre as given by the source) ow oh
Data: (c) IGN Geoplateforme, Licence Ouverte 2.0; OpenStreetMap contributors (ODbL) for places. Not redistributed by the engine repo."""
import json, math, os, sys
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
m = json.load(open(os.path.join(src, 'meta.json')))
def lambert93(lon, lat):
    a, e = 6378137.0, 0.0818191910428158
    lat1, lat2, lat0, lon0 = map(math.radians, (49.0, 44.0, 46.5, 3.0))
    mm = lambda p: math.cos(p) / math.sqrt(1 - (e * math.sin(p)) ** 2)
    tt = lambda p: math.tan(math.pi / 4 - p / 2) / ((1 - e * math.sin(p)) / (1 + e * math.sin(p))) ** (e / 2)
    n = math.log(mm(lat1) / mm(lat2)) / math.log(tt(lat1) / tt(lat2))
    F = mm(lat1) / (n * tt(lat1) ** n)
    r, r0 = a * F * tt(math.radians(lat)) ** n, a * F * tt(lat0) ** n
    th = n * (math.radians(lon) - lon0)
    return 700000 + r * math.sin(th), 6600000 + r0 - r * math.cos(th)
cx, cy = lambert93(m['lon'], m['lat'])
open(os.path.join(out, 'height.i16'), 'wb').write(open(os.path.join(src, 'height.bin'), 'rb').read())
q = [Image.open(os.path.join(src, 'ortho%d.jpg' % k)).convert('RGB') for k in range(4)]
w, h = q[0].size
full = Image.new('RGB', (2 * w, 2 * h))
for k, (ox, oy) in enumerate(((0, 0), (w, 0), (0, h), (w, h))):
    full.paste(q[k], (ox, oy))
full = full.resize((w, h), Image.LANCZOS)
open(os.path.join(out, 'ortho.rgb'), 'wb').write(full.tobytes())
with open(os.path.join(out, 'meta.txt'), 'w') as f:
    for k, v in (('nx', m['nx']), ('ny', m['ny']), ('step', m['step']), ('x0', m['origin'][0]), ('y1', m['origin'][1]),
                 ('cx', round(cx, 1)), ('cy', round(cy, 1)), ('lon', m['lon']), ('lat', m['lat']), ('ow', w), ('oh', h)):
        f.write('%s %s\n' % (k, v))
print('height.i16 %dx%d, ortho.rgb %dx%d, centre L93 (%.0f, %.0f)' % (m['nx'], m['ny'], w, h, cx, cy))
