#!/usr/bin/env python3
"""Finer photo for the planet's Bauges area: IGN BD ORTHO through the Geoplateforme WMS (Licence Ouverte 2.0), 2 m a pixel over the grid of <dir>/meta.txt,
written to <dir>/ortho.rgb (8-bit RGB, row 0 = north) with ow/oh updated in meta.txt. About 50 MB fetched, 400 MB on disk. usage: ortho2.py <data/bauges5> [metres per pixel=2]"""
import io, sys, time, urllib.parse, urllib.request, os
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
d = sys.argv[1]; P = float(sys.argv[2]) if len(sys.argv) > 2 else 2.0
m = dict(l.split() for l in open(os.path.join(d, 'meta.txt')) if l.strip())
x0, y1, st = float(m['x0']), float(m['y1']), float(m['step'])
W, H = (int(m['nx']) - 1) * st, (int(m['ny']) - 1) * st
ow, oh = int(W / P), int(H / P)
full = Image.new('RGB', (ow, oh)); T = 2048
def get(box, w, h):
    q = dict(SERVICE='WMS', VERSION='1.3.0', REQUEST='GetMap', STYLES='', CRS='EPSG:2154', LAYERS='ORTHOIMAGERY.ORTHOPHOTOS', FORMAT='image/jpeg', BBOX=','.join(map(str, box)), WIDTH=w, HEIGHT=h)
    for k in range(4):
        try:
            r = urllib.request.urlopen(urllib.request.Request('https://data.geopf.fr/wms-r?' + urllib.parse.urlencode(q), headers={'User-Agent': 'machin-engine'}), timeout=120).read()
            return Image.open(io.BytesIO(r)).convert('RGB')
        except Exception: time.sleep(3 * (k + 1))
    raise SystemExit('tile failed')
def one(j):
    i0, j0 = j; w, h = min(T, ow - i0), min(T, oh - j0)
    box = (x0 + i0 * P, y1 - (j0 + h) * P, x0 + (i0 + w) * P, y1 - j0 * P)
    full.paste(get(box, w, h), (i0, j0)); print('tile', i0, j0, flush=True)
jobs = [(i, j) for j in range(0, oh, T) for i in range(0, ow, T)]
with ThreadPoolExecutor(3) as ex: list(ex.map(one, jobs))
open(os.path.join(d, 'ortho.rgb'), 'wb').write(full.tobytes())
m.update(ow=ow, oh=oh)
open(os.path.join(d, 'meta.txt'), 'w').write(''.join('%s %s\n' % kv for kv in m.items()))
print('ortho.rgb %dx%d at %.1f m' % (ow, oh, P))
