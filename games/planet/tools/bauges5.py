#!/usr/bin/env python3
"""Finer elevation for the planet's Bauges area: the same grid points as data/bauges (every 4th one coincides) at 5 m instead of 20 m, from IGN's
LiDAR HD terrain model through the Geoplateforme WMS (Licence Ouverte 2.0, data.geopf.fr). About 86 MB transferred, 43 MB baked.
usage: bauges5.py <existing data/bauges> <out dir>   writes height.i16 (int16 decimetres), meta.txt (step 5), and links ortho.rgb from the source dir."""
import array, os, shutil, sys, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
m = dict(l.split() for l in open(os.path.join(src, 'meta.txt')) if l.strip())
nx0, ny0, S0 = int(m['nx']), int(m['ny']), int(float(m['step']))
S = 5; f = S0 // S
nx, ny = (nx0 - 1) * f + 1, (ny0 - 1) * f + 1
x0, y1 = float(m['x0']), float(m['y1'])
MNT, FALL = 'IGNF_LIDAR-HD_MNT_ELEVATION.ELEVATIONGRIDCOVERAGE.LAMB93', 'ELEVATION.ELEVATIONGRIDCOVERAGE.HIGHRES'
def get(layer, box, w, h):
    q = dict(SERVICE='WMS', VERSION='1.3.0', REQUEST='GetMap', STYLES='', CRS='EPSG:2154', LAYERS=layer, FORMAT='image/x-bil;bits=32',
             BBOX=','.join(map(str, box)), WIDTH=w, HEIGHT=h)
    for k in range(4):
        try:
            raw = urllib.request.urlopen(urllib.request.Request('https://data.geopf.fr/wms-r?' + urllib.parse.urlencode(q), headers={'User-Agent': 'machin-engine'}), timeout=120).read()
            if len(raw) >= w * h * 4:
                a = array.array('f'); a.frombytes(raw[:w * h * 4]); return a
        except Exception as e:
            time.sleep(3 * (k + 1))
    raise SystemExit('tile failed')
T = 1000
jobs = [(i0, j0) for j0 in range(0, ny, T) for i0 in range(0, nx, T)]
height = array.array('h', bytes(2 * nx * ny)); holes = [0]
def one(j):
    i0, j0 = j; w, h = min(T, nx - i0), min(T, ny - j0)
    box = (x0 + i0 * S - S / 2, y1 - (j0 + h - 1) * S - S / 2, x0 + (i0 + w - 1) * S + S / 2, y1 - j0 * S + S / 2)
    a = get(MNT, box, w, h)
    if any(not (100 < v < 3000) for v in a):
        b = get(FALL, box, w, h)
        for k, v in enumerate(a):
            if not (100 < v < 3000): a[k] = b[k]; holes[0] += 1
    for r in range(h):
        base = (j0 + r) * nx + i0
        for c in range(w): height[base + c] = int(round(a[r * w + c] * 10))
    print('tile', i0, j0, flush=True)
with ThreadPoolExecutor(3) as ex: list(ex.map(one, jobs))
open(os.path.join(out, 'height.i16'), 'wb').write(height.tobytes())
shutil.copy(os.path.join(src, 'ortho.rgb'), os.path.join(out, 'ortho.rgb'))
m.update(nx=nx, ny=ny, step=S)
open(os.path.join(out, 'meta.txt'), 'w').write(''.join('%s %s\n' % kv for kv in m.items()))
print('height.i16 %dx%d at %d m, %d hole samples filled from the 5 m model' % (nx, ny, S, holes[0]))
