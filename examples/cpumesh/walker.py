#!/usr/bin/env python3
"""Makes walker.glb, the small test figure: 12 bones, one picture, a walk of 32 steps. usage: walker.py OUT.glb"""
import json, math, struct, sys, zlib
# bone: parent, place from the parent, then its round limb: end from the bone, radius there and at the end (depth x 0.7), colour strip
B = [('hips', -1, (0, 0, 0), (0, .16, 0), .15, .13, 0), ('chest', 0, (0, .16, 0), (0, .34, 0), .14, .19, 1), ('neck', 1, (0, .34, 0), (0, .08, 0), .06, .055, 3), ('head', 2, (0, .08, 0), (0, .24, 0), .09, .10, 3),
     ('arm.l', 1, (.22, .30, 0), (.05, -.28, 0), .06, .05, 1), ('fore.l', 4, (.05, -.28, 0), (.02, -.27, 0), .05, .035, 3), ('arm.r', 1, (-.22, .30, 0), (-.05, -.28, 0), .06, .05, 1), ('fore.r', 6, (-.05, -.28, 0), (-.02, -.27, 0), .05, .035, 3),
     ('leg.l', 0, (.09, 0, 0), (0, -.42, 0), .09, .065, 2), ('shin.l', 8, (0, -.42, 0), (0, -.42, 0), .065, .05, 2), ('leg.r', 0, (-.09, 0, 0), (0, -.42, 0), .09, .065, 2), ('shin.r', 10, (0, -.42, 0), (0, -.42, 0), .065, .05, 2)]
K, N, R = 33, 12, 6                                        # frames, points round a limb, rings along it
at = []
for b in B: at.append(tuple(b[2][i] + (at[b[1]][i] if b[1] >= 0 else 0) for i in range(3)))
pos, nor, uv, jn, wt, ix = [], [], [], [], [], []
for j, (_, par, _, e, r0, r1, strip) in enumerate(B):
    first = len(pos)
    for r in range(-1, R + 2):                             # the first and last ring close the ends
        t = min(max(r / R, 0), 1); rad = (r0 + (r1 - r0) * t) * (0 if r in (-1, R + 1) else 1)
        for n in range(N + 1):
            a = 2 * math.pi * n / N; c, s = math.cos(a), math.sin(a)
            pos.append((at[j][0] + e[0] * t + c * rad, at[j][1] + e[1] * t, at[j][2] + e[2] * t + s * rad * .7)); nor.append((c, 0, s))
            uv.append((n / N, (strip + .04 + .92 * t) / 4))
            w = max(0, .5 - 1.5 * t) if par >= 0 else 0      # the joint's end bends with its parent
            jn.append((j, max(par, 0), 0, 0)); wt.append((1 - w, w, 0, 0))
    up = e[1] > 0
    for r in range(R + 2):
        for n in range(N):
            p = first + r * (N + 1) + n; q = p + N + 1
            for t in ((p, q, p + 1), (p + 1, q, q + 1)): ix += t if up else (t[0], t[2], t[1])
px = bytearray()
col = [(70, 74, 92), (176, 70, 52), (58, 66, 84), (214, 160, 124)]
for y in range(256):
    px.append(0)
    for x in range(256):
        c = col[y // 64]; k = .82 if (x // 16 + y // 16) % 2 else 1
        if y % 64 < 5 and y // 64 != 3: k *= .5
        px += bytes(int(v * k) for v in c)
chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 256, 256, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(bytes(px), 9)) + chunk(b'IEND', b'')
def swing(j, k):
    a = 2 * math.pi * k / (K - 1); s = math.sin(a); n = B[j][0]; side = 1 if n.endswith('.l') else -1
    return {'leg': .55 * s * side, 'shi': .45 - .45 * math.cos(a + (0 if side > 0 else math.pi) + .6), 'arm': -.5 * s * side, 'for': -.5, 'che': .06}.get(n[:3], 0)
bin_, views, accs = b'', [], []
def acc(rows, fmt, kind, comp, **more):
    global bin_
    d = b''.join(struct.pack('<' + fmt, *r) for r in rows); d += b'\0' * (-len(d) % 4)
    views.append(dict(buffer=0, byteOffset=len(bin_), byteLength=len(d))); accs.append(dict(bufferView=len(views) - 1, componentType=comp, count=len(rows), type=kind, **more)); bin_ += d
    return len(accs) - 1
F = 5126
box = dict(min=[min(p[i] for p in pos) for i in range(3)], max=[max(p[i] for p in pos) for i in range(3)])
prim = dict(attributes=dict(POSITION=acc(pos, '3f', 'VEC3', F, **box), NORMAL=acc(nor, '3f', 'VEC3', F), TEXCOORD_0=acc(uv, '2f', 'VEC2', F), JOINTS_0=acc(jn, '4B', 'VEC4', 5121), WEIGHTS_0=acc(wt, '4f', 'VEC4', F)),
            indices=acc([(i,) for i in ix], 'H', 'SCALAR', 5123), material=0)
ibm = acc([(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -a[0], -a[1], -a[2], 1) for a in at], '16f', 'MAT4', F)
time = acc([(k / 30,) for k in range(K)], 'f', 'SCALAR', F, min=[0], max=[(K - 1) / 30])
sam, cha = [], []
for j in range(len(B)):
    out = acc([(math.sin(swing(j, k) / 2), 0, 0, math.cos(swing(j, k) / 2)) for k in range(K)], '4f', 'VEC4', F)
    cha.append(dict(sampler=len(sam), target=dict(node=j, path='rotation'))); sam.append(dict(input=time, output=out))
out = acc([(0, -.03 * abs(math.sin(2 * math.pi * k / (K - 1))), 0) for k in range(K)], '3f', 'VEC3', F)
cha.append(dict(sampler=len(sam), target=dict(node=0, path='translation'))); sam.append(dict(input=time, output=out))
views.append(dict(buffer=0, byteOffset=len(bin_), byteLength=len(png))); bin_ += png + b'\0' * (-len(png) % 4)
nodes = []
for j, b in enumerate(B):
    n = dict(name=b[0], translation=list(b[2])); kids = [i for i, c in enumerate(B) if c[1] == j]
    if kids: n['children'] = kids
    nodes.append(n)
nodes.append(dict(name='walker', mesh=0, skin=0))
js = json.dumps(dict(asset=dict(version='2.0', generator='walker.py'), scene=0, scenes=[dict(nodes=[0, len(B)])], nodes=nodes, meshes=[dict(name='walker', primitives=[prim])],
    skins=[dict(joints=list(range(len(B))), inverseBindMatrices=ibm)], animations=[dict(name='walk', channels=cha, samplers=sam)], accessors=accs, bufferViews=views, buffers=[dict(byteLength=len(bin_))],
    images=[dict(bufferView=len(views) - 1, mimeType='image/png')], textures=[dict(source=0)], materials=[dict(name='walker', pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicFactor=0, roughnessFactor=1))]), separators=(',', ':')).encode()
js += b' ' * (-len(js) % 4)
open(sys.argv[1], 'wb').write(struct.pack('<4sIIII', b'glTF', 2, 28 + len(js) + len(bin_), len(js), 0x4E4F534A) + js + struct.pack('<II', len(bin_), 0x004E4942) + bin_)
