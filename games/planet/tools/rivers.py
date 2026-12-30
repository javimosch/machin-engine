#!/usr/bin/env python3
# Rasterizes Natural Earth 10m rivers + lakes (public domain, naturalearthdata.com) into data/earth7/rivers.u8: an equirectangular W x W/2 byte grid
# (0 land, 1 river, 2 lake), row 0 = north, same layout as height.i16. Usage: rivers.py <dir with the unzipped shapefiles> <out dir> [W=16384]
import struct, sys, os
from PIL import Image, ImageDraw
src, out = sys.argv[1], sys.argv[2]
W = int(sys.argv[3]) if len(sys.argv) > 3 else 16384
H = W // 2
def shp(path):
    d = open(path, 'rb').read(); i = 100
    while i + 8 <= len(d):
        ln = struct.unpack('>i', d[i+4:i+8])[0] * 2; rec = d[i+8:i+8+ln]; i += 8 + ln
        t = struct.unpack('<i', rec[:4])[0]
        if t not in (3, 5): continue
        np_, npt = struct.unpack('<ii', rec[36:44])
        parts = list(struct.unpack('<%di' % np_, rec[44:44+4*np_])) + [npt]
        o = 44 + 4 * np_
        pts = [struct.unpack('<dd', rec[o+16*k:o+16*k+16]) for k in range(npt)]
        for a, b in zip(parts, parts[1:]): yield pts[a:b]
def px(p): return ((p[0] + 180.0) / 360.0 * W, (90.0 - p[1]) / 180.0 * H)
im = Image.new('L', (W, H), 0); dr = ImageDraw.Draw(im)
nl = nr = 0
for f in sorted(os.listdir(os.path.join(src, 'ne_10m_lakes'))):
    if f.endswith('.shp'):
        for ring in shp(os.path.join(src, 'ne_10m_lakes', f)):
            if len(ring) > 2: dr.polygon([px(p) for p in ring], fill=2); nl += 1
for d in ('ne_10m_rivers_lake_centerlines', 'ne_10m_rivers_europe'):
    for f in sorted(os.listdir(os.path.join(src, d))):
        if f.endswith('.shp'):
            for line in shp(os.path.join(src, d, f)):
                if len(line) > 1: dr.line([px(p) for p in line], fill=1, width=1); nr += 1
os.makedirs(out, exist_ok=True)
open(os.path.join(out, 'rivers.u8'), 'wb').write(im.tobytes())
print('rivers.u8 %dx%d: %d lake rings, %d river lines' % (W, H, nl, nr))
