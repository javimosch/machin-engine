// Ray tracing over a scene snapshot (../40_pack.src writes it), shared by the still (still.comp) and the window
// (view.frag). The includer defines SNAP as the binding of the snapshot buffer. No ray query: plain Vulkan 1.0.
layout(std430, binding = SNAP) readonly buffer Snap { uint s[]; };

#define PI 3.14159265
float F(uint i) { return uintBitsToFloat(s[i]); }
vec3 V(uint i) { return vec3(F(i), F(i + 1u), F(i + 2u)); }

vec3 g_eye;        // where the picture is taken from: copies with levels of detail are chosen by it

struct Hit {
    float t;
    vec3 n;          // towards the ray's side
    int mat;
    int flags;       // of the primitive
    vec3 local;      // where on the primitive, in its own axes (room surfaces: world)
    vec3 half_;      // its half sizes
    uint rgb;        // a mesh triangle's own colour (flags 8): the square root of each, a byte each
#ifdef TEXTURED
    uint prim;       // where the primitive is in s[]; 0 = a room's surface
    uint inst;       // and the copy of a shape it belongs to; 0 = it stands in the world itself
#endif
};

struct Surface {
    vec3 albedo;
    vec3 emit;
    float gloss;
    bool listed;     // its light is sampled as a light
    bool metal;
};

#ifdef TEXTURED
#include "textures.glsl"
// SHN: the normal to light with; FOOT: what a pixel covers there, before surface(); KEEP_N and SN: the shading normal
// held while another surface is looked up
#define SHN(h) g_sn
#define SN sn
#define KEEP_N vec3 sn = g_sn;
#define FOOT(w, rd, n) g_foot = (w) / sqrt(max(abs(dot(rd, n)), 0.08));
#else
#define SHN(h) h.n
#define SN h.n
#define KEEP_N
#define FOOT(w, rd, n)
#endif

// ---------- random numbers ----------
uint rng;
uint pcg(uint v) { uint x = v * 747796405u + 2891336453u; x = ((x >> ((x >> 28u) + 4u)) ^ x) * 277803737u; return (x >> 22u) ^ x; }
float rand() { rng = pcg(rng); return float(rng >> 8u) * (1.0 / 16777216.0); }

// ---------- primitives ----------
float boxT(vec3 ro, vec3 rd, vec3 h, float tmin, float tmax, out vec3 n) {
    vec3 m = 1.0 / rd, k = abs(m) * h, q = -m * ro;
    vec3 a = q - k, b = q + k;
    float tn = max(max(a.x, a.y), a.z), tf = min(min(b.x, b.y), b.z);
    n = vec3(0.0);
    if (tn > tf || tn < tmin || tn > tmax) return -1.0;
    n = step(vec3(tn), a) * -sign(rd);
    return tn;
}

// a box with rounded edges (after Inigo Quilez, MIT): size is the straight part, r the rounding
float roundT(vec3 ro, vec3 rd, vec3 size, float r, float tmin, float tmax, out vec3 n) {
    n = vec3(0.0);
    vec3 m = 1.0 / rd, o = m * ro, k = abs(m) * (size + r);
    vec3 t1 = -o - k, t2 = -o + k;
    float tN = max(max(t1.x, t1.y), t1.z), tF = min(min(t2.x, t2.y), t2.z);
    if (tN > tF || tF < 0.0) return -1.0;
    float t = tN;
    vec3 pos = ro + t * rd, sg = sign(pos);
    ro *= sg; rd *= sg; pos *= sg;
    pos -= size;
    pos = max(pos.xyz, pos.yzx);
    float best = 1e9;
    if (min(min(pos.x, pos.y), pos.z) < 0.0) {
        best = t;
    } else {
        vec3 oc = ro - size, dd = rd * rd, oo = oc * oc, od = oc * rd;
        float ra2 = r * r;
        float b = od.x + od.y + od.z, c = oo.x + oo.y + oo.z - ra2, h = b * b - c;
        if (h > 0.0) best = -b - sqrt(h);
        for (int i = 0; i < 3; i++) {                       // the three edges
            int u = (i + 1) % 3, w = (i + 2) % 3;
            float a2 = dd[u] + dd[w], b2 = od[u] + od[w], c2 = oo[u] + oo[w] - ra2, h2 = b2 * b2 - a2 * c2;
            if (h2 > 0.0) {
                float t3 = (-b2 - sqrt(h2)) / a2;
                if (t3 > 0.0 && t3 < best && abs(ro[i] + rd[i] * t3) < size[i]) best = t3;
            }
        }
    }
    if (best > 1e8 || best < tmin || best > tmax) return -1.0;
    vec3 p = ro + rd * best;                                 // in the mirrored space
    vec3 out_ = max(p - size, vec3(0.0));
    if (dot(out_, out_) < 1e-12) { vec3 e = p - size; out_ = step(vec3(max(max(e.x, e.y), e.z)), e) * r; }
    n = normalize(sg * out_);
    return best;
}

// capped cone along y: radius ra at -hh, rb at +hh
float coneT(vec3 ro, vec3 rd, float ra, float hh, float rb, float tmin, float tmax, out vec3 n) {
    n = vec3(0.0, 1.0, 0.0);
    float best = -1.0;
    // the two ends, seen from outside
    if (rd.y != 0.0) {
        float side = rd.y < 0.0 ? 1.0 : -1.0;
        float t = (side * hh - ro.y) / rd.y;
        float r = side > 0.0 ? rb : ra;
        vec2 q = ro.xz + rd.xz * t;
        if (t > tmin && t < tmax && dot(q, q) <= r * r) { best = t; tmax = t; n = vec3(0.0, side, 0.0); }
    }
    float k = (rb - ra) / (2.0 * hh), rm = (ra + rb) * 0.5;   // radius = rm + k * y
    float ry = rm + k * ro.y;
    float a = dot(rd.xz, rd.xz) - k * k * rd.y * rd.y;
    float b = dot(ro.xz, rd.xz) - ry * k * rd.y;
    float c = dot(ro.xz, ro.xz) - ry * ry;
    float h = b * b - a * c;
    if (h >= 0.0 && abs(a) > 1e-9) {
        float t = (-b - sign(a) * sqrt(h)) / a;
        if (a < 0.0) t = (-b + sqrt(h)) / a;
        float y = ro.y + rd.y * t;
        if (t > tmin && t < tmax && abs(y) <= hh) {
            vec2 q = ro.xz + rd.xz * t;
            best = t;
            float len = max(length(q), 1e-6);
            n = normalize(vec3(q.x / len, -k, q.y / len));
        }
    }
    return best;
}

float ellT(vec3 ro, vec3 rd, vec3 r, float tmin, float tmax, out vec3 n) {
    vec3 o = ro / r, d = rd / r;
    float a = dot(d, d), b = dot(o, d), c = dot(o, o) - 1.0, h = b * b - a * c;
    n = vec3(0.0);
    if (h < 0.0) return -1.0;
    float t = (-b - sqrt(h)) / a;
    if (t < tmin || t > tmax) return -1.0;
    n = normalize((o + d * t) / r);
    return t;
}

// one primitive; true when it is hit nearer than h.t
bool prim(uint p, vec3 ro, vec3 rd, float tmin, inout Hit h) {
    uint w = s[p];
    uint kind = w & 255u;
    vec3 n;
    float t;
    if (kind == 3u) {
        vec3 v0 = vec3(F(p + 4u), F(p + 5u), F(p + 6u)), e1 = V(p + 8u), e2 = V(p + 12u);
        vec3 pv = cross(rd, e2);
        float det = dot(e1, pv);
        if (abs(det) < 1e-10) return false;
        float inv = 1.0 / det;
        vec3 tv = ro - v0;
        float u = dot(tv, pv) * inv;
        if (u < 0.0 || u > 1.0) return false;
        vec3 qv = cross(tv, e1);
        float v = dot(rd, qv) * inv;
        if (v < 0.0 || u + v > 1.0) return false;
        t = dot(e2, qv) * inv;
        if (t < tmin || t > h.t) return false;
        n = normalize(cross(e1, e2));
        if (dot(n, rd) > 0.0) n = -n;
        h.t = t; h.n = n; h.mat = int(w >> 16); h.flags = int((w >> 8) & 255u); h.local = ro + rd * t; h.half_ = vec3(1.0); h.rgb = s[p + 1u];
#ifdef TEXTURED
        h.prim = 0u; h.inst = 0u;
#endif
        return true;
    }
    float cy = F(p + 2u), sy = F(p + 3u), ct = F(p + 7u), st = F(p + 11u);
    vec3 o = ro - vec3(F(p + 4u), F(p + 5u), F(p + 6u)), d = rd;
    o = vec3(o.x * cy - o.z * sy, o.y, o.x * sy + o.z * cy);
    d = vec3(d.x * cy - d.z * sy, d.y, d.x * sy + d.z * cy);
    o = vec3(o.x, o.y * ct + o.z * st, -o.y * st + o.z * ct);
    d = vec3(d.x, d.y * ct + d.z * st, -d.y * st + d.z * ct);
    vec3 b = V(p + 8u);
    float r = F(p + 1u);
    if (kind == 0u) {
        t = r > 0.0 ? roundT(o, d, b - r, r, tmin, h.t, n) : boxT(o, d, b, tmin, h.t, n);
    } else if (kind == 1u) {
        t = coneT(o, d, b.x, b.y, b.z, tmin, h.t, n);
        b = vec3(max(b.x, b.z), b.y, max(b.x, b.z));
    } else {
        t = ellT(o, d, b, tmin, h.t, n);
    }
    if (t < 0.0) return false;
    h.t = t;
    h.local = o + d * t;
    h.half_ = b;
    n = vec3(n.x, n.y * ct - n.z * st, n.y * st + n.z * ct);
    h.n = vec3(n.x * cy + n.z * sy, n.y, -n.x * sy + n.z * cy);
    h.mat = int(w >> 16);
    h.flags = int((w >> 8) & 255u);
#ifdef TEXTURED
    h.prim = p; h.inst = 0u;
#endif
    return true;
}

float nodeT(uint at, vec3 ro, vec3 inv, float tmax) {
    vec3 a = (V(at) - ro) * inv, b = (V(at + 4u) - ro) * inv;
    vec3 lo = min(a, b), hi = max(a, b);
    float tn = max(max(lo.x, lo.y), max(lo.z, 0.0)), tf = min(min(hi.x, hi.y), min(hi.z, tmax));
    return tn <= tf ? tn : 1e30;
}

#ifdef COPIES
// walk the trees. any: stop at the first thing that casts a shadow.
// The build gives this to the outdoor shaders and to the ones for rooms that have copies (-DCOPIES); a room without
// any is walked by the plain loop below, which costs less.
// A copy of a shape (kind 4) is one primitive of the first tree: its record turns the world into the shape's own
// coordinates (words 4..15, three rows of four) and names the root of the shape's tree (word 1). The ray is turned
// there, walks that tree on the same stack, and what it hit is turned back
bool walk(vec3 ro, vec3 rd, float tmin, inout Hit h, bool any) {
    if (s[1] == 0u) return false;
    uint nodes = s[5], prims = s[6];
    vec3 o = ro, d = rd, inv = 1.0 / rd;
    float tm = tmin, len = 1.0, keep = 0.0;
    uint rec = 0u, hitp = 0u;            // the copy walked now, and what was hit in it
    int base = 0;                        // where its part of the stack begins
    uint stack[48];              // the builder keeps both trees shallow enough (40_pack.src)
    int sp = 0;
    uint at = nodes;
    bool found = false;
    if (nodeT(at, o, inv, h.t) > 1e29) return false;
    while (true) {
        uint count = s[at + 7u], first = s[at + 3u];
        if (count > 0u) {
            for (uint i = 0u; i < count; i++) {
                uint p = prims + (first + i) * 16u;
                uint w = s[p];
                if (any && (w & 256u) != 0u) continue;        // casts no shadow
                if ((w & 255u) == 4u) { if (sp < 26) stack[sp++] = p | 0x80000000u; continue; }
                if (prim(p, o, d, tm, h)) { found = true; hitp = p; if (any) return true; }
            }
        } else {
            uint l = nodes + first * 8u, r = l + 8u;
            float tl = nodeT(l, o, inv, h.t), tr = nodeT(r, o, inv, h.t);
            if (tl < 1e29 && tr < 1e29) {
                if (tr < tl) { uint x = l; l = r; r = x; }
                if (sp < 48) stack[sp++] = r;
                at = l;
                continue;
            }
            if (tl < 1e29) { at = l; continue; }
            if (tr < 1e29) { at = r; continue; }
        }
        bool next = false;
        while (!next) {
            if (rec != 0u && sp == base) {                    // out of the copy
                if (hitp == 0u) h.t = keep;
                else {
                    vec3 a = V(rec + 4u), b = V(rec + 8u), c = V(rec + 12u);
                    h.t /= len;
                    h.n = normalize(a * h.n.x + b * h.n.y + c * h.n.z);
                    if ((s[hitp] & 255u) == 3u) h.local = ro + rd * h.t;
                    else { float size = 1.0 / length(a); h.local *= size; h.half_ *= size; }
#ifdef TEXTURED
                    if (h.prim != 0u) h.inst = rec;
#endif
                }
                rec = 0u; o = ro; d = rd; inv = 1.0 / rd; tm = tmin;
            }
            if (sp == 0) break;
            uint e = stack[--sp];
            if ((e & 0x80000000u) == 0u) { at = e; next = true; }
            else {                                            // into a copy
                rec = e & 0x7fffffffu;
                vec3 a = V(rec + 4u), b = V(rec + 8u), c = V(rec + 12u);
                o = vec3(dot(a, ro) + F(rec + 7u), dot(b, ro) + F(rec + 11u), dot(c, ro) + F(rec + 15u));
                d = vec3(dot(a, rd), dot(b, rd), dot(c, rd));
                len = length(d);
                d /= len;
                inv = 1.0 / d;
                keep = h.t; h.t *= len; tm = tmin * len;
                base = sp; hitp = 0u;
                // trees and rocks: which shape, by how far off along the ground the copy stands (words 1..3)
                uint shapes = s[rec + 1u], far_ = s[rec + 3u];
                uint root = shapes & 0xffffu;
                if (far_ != 0u) {
                    float off = length(vec2((dot(a, g_eye) + F(rec + 7u)) / length(a), (dot(c, g_eye) + F(rec + 15u)) / length(c)));
                    if (off < float(far_ & 0xffffu) * 0.25) root = shapes >> 16;
                    if (off < float(far_ >> 16) * 0.25) root = s[rec + 2u];
                }
                at = nodes + root * 8u;
                next = nodeT(at, o, inv, h.t) < 1e29;
            }
        }
        if (!next) break;
    }
    return found;
}
#else
// walk the tree. any: stop at the first thing that casts a shadow
bool walk(vec3 ro, vec3 rd, float tmin, inout Hit h, bool any) {
    if (s[1] == 0u) return false;
    uint nodes = s[5], prims = s[6];
    vec3 inv = 1.0 / rd;
    uint stack[32];
    int sp = 0;
    uint at = nodes;
    bool found = false;
    if (nodeT(at, ro, inv, h.t) > 1e29) return false;
    while (true) {
        uint count = s[at + 7u], first = s[at + 3u];
        if (count > 0u) {
            for (uint i = 0u; i < count; i++) {
                uint p = prims + (first + i) * 16u;
                if (any && (s[p] & 256u) != 0u) continue;     // casts no shadow
                if (prim(p, ro, rd, tmin, h)) { found = true; if (any) return true; }
            }
        } else {
            uint l = nodes + first * 8u, r = l + 8u;
            float tl = nodeT(l, ro, inv, h.t), tr = nodeT(r, ro, inv, h.t);
            if (tl < 1e29 && tr < 1e29) {
                if (tr < tl) { uint x = l; l = r; r = x; }
                stack[sp++] = r;
                at = l;
                continue;
            }
            if (tl < 1e29) { at = l; continue; }
            if (tr < 1e29) { at = r; continue; }
        }
        if (sp == 0) break;
        at = stack[--sp];
    }
    return found;
}
#endif

// is (u, y) inside a window of this wall?
bool in_window(uint wall, float u, float y) {
    uint n = s[4], at = s[9];
    for (uint i = 0u; i < n; i++, at += 8u) {
        if (s[at] != wall) continue;
        if (abs(u - F(at + 1u)) < F(at + 3u) * 0.5 && y > F(at + 2u) && y < F(at + 2u) + F(at + 4u)) return true;
    }
    return false;
}

// where a ray from inside the room meets its walls, floor or ceiling; false through a window or without a room.
// Each surface is one-sided, so a camera outside sees in
bool room(vec3 ro, vec3 rd, float tmin, inout Hit h) {
    if ((s[10] & 1u) == 0u) {
        // no room: a floor without end
        if (rd.y < 0.0) {
            float t = -ro.y / rd.y;
            if (t > tmin && t < h.t) { h.t = t; h.n = vec3(0.0, 1.0, 0.0); h.mat = int(s[27]); h.flags = 0; h.local = ro + rd * t; h.half_ = vec3(1.0);
#ifdef TEXTURED
                h.prim = 0u; h.inst = 0u;
#endif
                return true; }
        }
        return false;
    }
    vec3 dim = vec3(F(12), F(13), F(14));                     // width, depth, height
    vec3 lo = vec3(-dim.x * 0.5, 0.0, -dim.y * 0.5), hi = vec3(dim.x * 0.5, dim.z, dim.y * 0.5);
    bool found = false;
    for (int a = 0; a < 3; a++) {
        if (rd[a] == 0.0) continue;
        bool up = rd[a] > 0.0;
        float t = ((up ? hi[a] : lo[a]) - ro[a]) / rd[a];
        if (t <= tmin || t >= h.t) continue;
        vec3 p = ro + rd * t;
        int u = (a + 1) % 3, v = (a + 2) % 3;
        if (p[u] < lo[u] - 1e-4 || p[u] > hi[u] + 1e-4 || p[v] < lo[v] - 1e-4 || p[v] > hi[v] + 1e-4) continue;
        int mat;
        if (a == 1) mat = int(s[up ? 31 : 27]);
        else {
            uint wall = a == 2 ? (up ? 0u : 1u) : (up ? 2u : 3u);
            if (in_window(wall, a == 2 ? p.x : p.z, p.y)) continue;
            mat = int(s[wall == 0u ? 35 : wall == 1u ? 39 : wall == 2u ? 43 : 44]);
        }
        h.t = t; h.mat = mat; h.flags = 0; h.local = p; h.half_ = vec3(1.0);
#ifdef TEXTURED
        h.prim = 0u; h.inst = 0u;
#endif
        h.n = vec3(0.0); h.n[a] = up ? -1.0 : 1.0;
        found = true;
    }
    return found;
}

bool trace(vec3 ro, vec3 rd, out Hit h) {
    h.t = 1e30;
    bool a = room(ro, rd, 0.0005, h);
    bool b = walk(ro, rd, 0.0005, h, false);
    return a || b;
}

// nothing between ro and ro + rd * dist
bool clear_to(vec3 ro, vec3 rd, float dist) {
    Hit h;
    h.t = dist;
    return !walk(ro, rd, 0.0005, h, true);
}

// ---------- outside ----------
float hash21(vec2 p) { return float(pcg(uint(int(p.x) + 32768) * 65521u + uint(int(p.y) + 32768)) >> 8u) / 16777216.0; }
float vnoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
vec3 sky(vec3 d) {
    vec3 zen = V(32u), hor = V(36u), gnd = V(40u);
    float y = d.y;
    vec3 c = mix(hor, zen, pow(clamp(y, 0.0, 1.0), 0.6));
    // far trees and roofs, then ground: something to see through a window
    float a = atan(d.x, d.z) * 14.0;
    float line = 0.015 + 0.075 * vnoise(vec2(a, 3.0)) + 0.025 * vnoise(vec2(a * 5.0, 9.0));
    if (y < line) {
        float tex = 0.7 + 0.6 * vnoise(vec2(a * 6.0, y * 90.0));
        c = mix(hor * vec3(0.16, 0.22, 0.14) * tex, hor * vec3(0.3, 0.36, 0.34), clamp(y / line, 0.0, 1.0) * 0.7);
    }
    if (y < -0.03) c = gnd * dot(hor, vec3(0.33)) * (0.14 + 0.05 * vnoise(d.xz / -y * 3.0));
    return c * 0.42;
}

// ---------- surfaces ----------
Surface surface(Hit h, vec3 p) {
    uint m = s[7] + uint(h.mat) * 8u;
    Surface o;
    o.albedo = V(m);
    if ((h.flags & 8) != 0) {
        vec3 c = vec3(uvec3(h.rgb, h.rgb >> 8u, h.rgb >> 16u) & 255u) / 255.0;
        o.albedo = c * c;
    }
    o.gloss = F(m + 3u);
    o.emit = V(m + 4u);
    uint pat = s[m + 7u];
    o.listed = (h.flags & 2) != 0 || pat == 12u;
    o.metal = (h.flags & 4) != 0;
#ifdef TEXTURED
    g_sn = h.n;
    if (pat == 64u) {                                         // a material: emit holds the texture, tile and flags
        uint tex = uint(o.emit.x + 0.5);
        float tile = o.emit.y;
        bool wood = (uint(o.emit.z + 0.5) & 1u) != 0u;
        o.emit = vec3(0.0);
        // by world metres; but a board's grain, and a turned or leaned part's courses, follow the part
        vec3 at_ = p, n = h.n, half_ = vec3(1.0);
        float cy = 1.0, sy = 0.0, ct = 1.0, st = 0.0;
        if (h.prim != 0u) {
            cy = F(h.prim + 2u); sy = F(h.prim + 3u); ct = F(h.prim + 7u); st = F(h.prim + 11u);
            vec3 mid = vec3(F(h.prim + 4u), F(h.prim + 5u), F(h.prim + 6u));
            if (h.inst != 0u) {                       // the copy's own turn on top of the part's
                vec3 row = V(h.inst + 4u);
                vec2 k = normalize(vec2(row.x, -row.z));
                vec2 both = vec2(cy * k.x - sy * k.y, sy * k.x + cy * k.y);
                cy = both.x; sy = both.y;
                mid += vec3(F(h.inst + 7u), F(h.inst + 11u), F(h.inst + 15u));
            }
            if (wood || cy < 0.9999 || ct < 0.9999) {
                at_ = h.local;
                half_ = h.half_;
                n = vec3(n.x * cy - n.z * sy, n.y, n.x * sy + n.z * cy);
                n = vec3(n.x, n.y * ct + n.z * st, -n.y * st + n.z * ct);
                // two boards of one size are not cut from one place
                if (wood) at_ += mid * vec3(3.7, 5.3, 2.9);
            } else { cy = 1.0; sy = 0.0; ct = 1.0; st = 0.0; }
        }
        Mapped mp = tx_project(tex, tile, at_, n, g_foot, wood, half_);
        // the floor without end: a second, much larger laying of the same picture breaks the repeats
        if (h.prim == 0u && (s[10] & 5u) == 0u) {                      // (not the meshes of an outdoor scene)
            vec3 big = tx_sample(tex, mat2(0.8, 0.6, -0.6, 0.8) * p.xz / (tile * 6.3), g_foot, tile * 6.3).a.rgb;
            mp.albedo *= mix(1.0, dot(big, vec3(0.3, 0.6, 0.1)) / max(dot(tx_mean(tex), vec3(0.3, 0.6, 0.1)), 1e-3), 0.6);
        }
        if ((h.flags & 8) != 0) o.albedo /= 0.16;             // a mesh's own colours shade the stone laid on it
        o.albedo *= mp.albedo * mix(1.0, mp.ao, 0.5);
        if (o.gloss < 0.0) o.gloss = clamp((0.8 - mp.rough) * 1.6, 0.0, 0.8);
        vec3 m2 = vec3(mp.n.x, mp.n.y * ct - mp.n.z * st, mp.n.y * st + mp.n.z * ct);
        g_sn = vec3(m2.x * cy + m2.z * sy, m2.y, -m2.x * sy + m2.z * cy);
        o.listed = (h.flags & 2) != 0;
        return o;
    }
#endif
    // the two world axes that lie along the surface
    vec3 an = abs(h.n);
    vec2 q = an.y > an.x && an.y > an.z ? p.xz : an.x > an.z ? p.zy : p.xy;
    if (pat == 1u) {                                          // planks
        float row = floor(q.y / 0.14);
        float along = q.x + hash21(vec2(row, 1.0)) * 3.0;
        float id = floor(along / 1.3);
        float tone = 0.72 + 0.5 * hash21(vec2(row, id));
        float grain = 0.88 + 0.24 * vnoise(vec2(along * 3.0, q.y * 90.0));
        float gap = min(fract(q.y / 0.14) * 0.14, fract(along / 1.3) * 1.3);
        o.albedo *= tone * grain * (gap < 0.004 ? 0.45 : 1.0);
    } else if (pat == 2u) {                                   // tiles
        vec2 f = fract(q / 0.45) * 0.45;
        float grout = min(f.x, f.y) < 0.006 ? 0.55 : 1.0;
        o.albedo *= grout * (0.93 + 0.14 * hash21(floor(q / 0.45))) * (0.95 + 0.1 * vnoise(q * 25.0));
        if (grout < 1.0) o.gloss = 0.0;
    } else if (pat == 3u) {                                   // carpet
        o.albedo *= 0.8 + 0.4 * vnoise(q * 160.0) * (0.6 + 0.8 * vnoise(q * 9.0));
    } else if (pat == 5u) {                                   // brick
        float row = floor(q.y / 0.075);
        float x = q.x / 0.23 + mod(row, 2.0) * 0.5;
        bool mortar = fract(q.y / 0.075) < 0.13 || fract(x) < 0.045;
        o.albedo = mortar ? vec3(0.55, 0.52, 0.48) : o.albedo * (0.7 + 0.6 * hash21(vec2(floor(x), row))) * (0.85 + 0.3 * vnoise(q * 60.0));
    } else if (pat == 6u) {                                   // wood, grain along the longer side
        vec3 l = h.local;
        float along = h.half_.x >= h.half_.z ? l.x : l.z, across = h.half_.x >= h.half_.z ? l.z : l.x;
        if (h.half_.y > max(h.half_.x, h.half_.z)) { along = l.y; across = l.x + l.z; }
        float g = vnoise(vec2(along * 2.5, (across + l.y) * 55.0));
        o.albedo *= 0.82 + 0.3 * g + 0.1 * vnoise(vec2(along * 9.0, (across + l.y) * 220.0));
    } else if (pat == 9u) {                                   // paint or plaster
        o.albedo *= 0.97 + 0.04 * vnoise(q * 7.0) + 0.02 * vnoise(q * 90.0);
    } else if (pat == 10u) {                                  // cloth
        o.albedo *= 0.86 + 0.18 * vnoise(q * 220.0) + 0.1 * vnoise(q * 30.0);
    } else if (pat == 4u) {                                   // a lit screen with windows of text on it
        vec2 u = h.local.xy / h.half_.xy * 0.5 + 0.5;
        if (h.local.x != 0.0) u.x = 1.0 - u.x;               // seen from the front (-z)
        vec3 base = o.emit;
        vec3 c = base * 0.09;
        if (u.y > 0.93) c = base * 0.35;
        else if (u.x > 0.06 && u.x < 0.66 && u.y > 0.08 && u.y < 0.87) {
            c = base * 0.035;
            float line = floor(u.y * 22.0);
            float ind = floor(hash21(vec2(line, 2.0)) * 3.0) * 0.04;
            float len = 0.1 + 0.4 * hash21(vec2(line, 5.0));
            if (fract(u.y * 22.0) > 0.45 && u.x > 0.09 + ind && u.x < 0.09 + ind + len && vnoise(vec2(u.x * 60.0, line)) > 0.28)
                c = mix(vec3(dot(base, vec3(0.33))) * vec3(1.1, 0.75, 0.3), base * 0.8, step(0.6, hash21(vec2(line, 8.0))));
        } else if (u.x > 0.7 && u.x < 0.94 && u.y > 0.45 && u.y < 0.87) c = base * (0.2 + 0.5 * step(u.y, 0.45 + 0.4 * hash21(vec2(floor(u.x * 25.0), 1.0))));
        else if (u.x > 0.7 && u.x < 0.94 && u.y > 0.08 && u.y < 0.4) c = base * 0.16;
        o.emit = c;
        o.albedo = vec3(0.02);
        o.gloss = 0.6;
    } else if (pat == 7u) {                                   // a painting: sky, land and a few shapes
        vec2 u = h.local.xy / h.half_.xy * 0.5 + 0.5;
        float seed = floor(dot(o.albedo, vec3(91.0, 57.0, 33.0)) * 10.0);
        float land = 0.3 + 0.22 * vnoise(vec2(u.x * 3.0 + seed, seed));
        vec3 c = mix(vec3(0.75, 0.55, 0.35), vec3(0.18, 0.3, 0.45), u.y);
        if (distance(u, vec2(0.25 + 0.5 * hash21(vec2(seed, 1.0)), 0.68)) < 0.12) c = vec3(0.85, 0.5, 0.2);
        if (u.y < land + 0.16 * vnoise(vec2(u.x * 7.0, seed + 4.0))) c = o.albedo * 0.7;
        if (u.y < land * 0.7) c = o.albedo * 0.3 + vec3(0.02, 0.05, 0.03);
        o.albedo = c * (0.9 + 0.2 * vnoise(u * 60.0));
    } else if (pat == 11u) {                                  // keys or a fine grid
        vec2 g = fract(h.local.xz / 0.018);
        o.albedo *= (g.x < 0.12 || g.y < 0.12) ? 0.5 : 1.0;
    }
    return o;
}

// how much of the light a glossy surface mirrors rather than scatters
float fresnel(float gloss, float cs) { return min(0.015 + 0.035 * gloss + 0.3 * gloss * pow(1.0 - cs, 5.0), 0.6); }

// ---------- light ----------
// how much light i could give at p, for choosing one
float weigh(uint at, vec3 p, vec3 n) {
    vec3 c = V(at + 4u), e = V(at + 1u);
    vec3 d = c - p;
    float d2 = dot(d, d);
    float lum = dot(e, vec3(0.3, 0.6, 0.1));
    if (s[at] == 0u) {
        vec3 u = V(at + 8u), v = V(at + 12u), x = cross(u, v);
        float area = 4.0 * length(x);
        if (dot(-d, x) <= 0.0) return 0.0;                    // behind the panel
        if (dot(d, n) + abs(dot(u, n)) + abs(dot(v, n)) <= 0.0) return 0.0;
        return lum * area / (d2 + area);
    }
    float r = F(at + 7u);
    return lum / (d2 + r * r + 0.05);
}

// one shadow ray to light at: what a white matte surface at p would send back
vec3 sample_light(uint at, vec3 p, vec3 n, vec2 u2) {
    vec3 c = V(at + 4u), e = V(at + 1u);
    if (s[at] == 0u) {
        vec3 u = V(at + 8u), v = V(at + 12u);
        vec3 q = c + u * (u2.x * 2.0 - 1.0) + v * (u2.y * 2.0 - 1.0);
        vec3 x = cross(u, v);
        float area = 4.0 * length(x);
        vec3 d = q - p;
        float d2 = dot(d, d), dist = sqrt(d2);
        vec3 w = d / dist;
        float cs = dot(n, w), cl = -dot(normalize(x), w);
        if (cs <= 0.0 || cl <= 0.0) return vec3(0.0);
        if (!clear_to(p, w, dist - 0.012)) return vec3(0.0);
        // solid angle over pi, held below the half sphere close to the panel
        return e * cs * min(cl * area / (PI * d2 + cl * area * 0.3), 1.6);
    }
    float r = F(at + 7u);
    vec3 d = c - p;
    float dist = length(d);
    vec3 w = d / dist;
    vec3 a = normalize(cross(abs(w.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0), w)), b = cross(w, a);
    float rr = sqrt(u2.x) * r, ph = u2.y * 2.0 * PI;
    vec3 q = c + a * rr * cos(ph) + b * rr * sin(ph);
    d = q - p;
    dist = length(d);
    w = d / dist;
    float cs = dot(n, w);
    if (cs <= 0.0 || !clear_to(p, w, dist - 0.01)) return vec3(0.0);
    return e * cs / (max(dist * dist, r * r * 4.0) * PI);
}

vec3 sun_light(vec3 p, vec3 n, vec2 u2) {
    if ((s[10] & 2u) == 0u) return vec3(0.0);
    vec3 d = V(24u);
    vec3 a = normalize(cross(abs(d.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0), d)), b = cross(d, a);
    float rr = sqrt(u2.x) * 0.012, ph = u2.y * 2.0 * PI;
    d = normalize(d + a * rr * cos(ph) + b * rr * sin(ph));
    float cs = dot(n, d);
    if (cs <= 0.0) return vec3(0.0);
    if ((s[10] & 1u) != 0u) {
        // it has to leave the room through a window
        vec3 dim = vec3(F(12), F(13), F(14));
        vec3 lo = vec3(-dim.x * 0.5, 0.0, -dim.y * 0.5), hi = vec3(dim.x * 0.5, dim.z, dim.y * 0.5);
        vec3 t = (mix(lo, hi, step(vec3(0.0), d)) - p) / d;
        float tx = min(min(t.x, t.y), t.z);
        vec3 q = p + d * tx;
        if (tx == t.y) return vec3(0.0);
        uint wall = tx == t.z ? (d.z > 0.0 ? 0u : 1u) : (d.x > 0.0 ? 2u : 3u);
        if (!in_window(wall, tx == t.z ? q.x : q.z, q.y)) return vec3(0.0);
    }
    if (!clear_to(p, d, 1e4)) return vec3(0.0);
    return V(28u) * cs / PI;
}

vec3 cosine_dir(vec3 n, vec2 u) {
    float r = sqrt(u.x), a = u.y * 2.0 * PI;
    vec3 t = normalize(cross(abs(n.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0), n)), b = cross(n, t);
    return normalize(t * r * cos(a) + b * r * sin(a) + n * sqrt(max(0.0, 1.0 - u.x)));
}

// ---------- the picture ----------
vec3 tonemap(vec3 x) {
    // a filmic curve (Narkowicz's fit of ACES), then the screen's gamma
    x = max(x, vec3(0.0));
    vec3 c = (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14);
    return pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2));
}

// the ray through q (-1..1 both ways, y up)
void camera_ray(vec2 q, float aspect, vec3 eye, vec3 f, vec3 r, vec3 u, float tx, float shift, out vec3 ro, out vec3 rd) {
    ro = eye;
    float ty = tx / aspect;
    rd = normalize(f + r * q.x * tx + u * (q.y + shift) * ty);
}
