// Materials (../25_material.src): textures from a second buffer (binding TEXB), laid on by world metres from three
// sides, with their smaller levels chosen by how much of the surface a pixel covers. Only in the textured shaders.
layout(std430, binding = TEXB) readonly buffer Tex { uint tx[]; };     // host.h, sc_textures: the layout

float g_foot = 0.0;      // metres a pixel covers at the hit
vec3 g_sn;               // the normal the surface is lit with

struct Tx { vec4 a; vec4 b; };      // a: colour (linear), roughness; b: normal x y, occlusion, height

// one level, between its four nearest points; the texture repeats
Tx tx_level(uint base, int size, int l, vec2 uv) {
    int s = size >> l;
    uint at = base + uint((size * size - s * s) / 3 * 8);      // the levels before it: 4/3 (size^2 - s^2) points, 2 words
    vec2 x = fract(uv) * float(s) - 0.5;
    ivec2 i = ivec2(floor(x));
    vec2 f = x - vec2(i);
    ivec2 i0 = i & (s - 1), i1 = (i + 1) & (s - 1);
    vec4 a[4], b[4];
    for (int k = 0; k < 4; k++) {
        ivec2 q = ivec2((k & 1) == 0 ? i0.x : i1.x, k < 2 ? i0.y : i1.y);
        uint w = at + uint(q.y * s + q.x) * 2u;
        vec4 c = unpackUnorm4x8(tx[w]), d = unpackUnorm4x8(tx[w + 1u]);
        a[k] = vec4(c.rgb * c.rgb, c.a);
        b[k] = vec4(d.xy * 2.0 - 1.0, d.zw);
    }
    return Tx(mix(mix(a[0], a[1], f.x), mix(a[2], a[3], f.x), f.y), mix(mix(b[0], b[1], f.x), mix(b[2], b[3], f.x), f.y));
}

// texture t at uv (in repeats; y down the picture), for a pixel that covers foot metres of a repeat of tile metres
Tx tx_sample(uint t, vec2 uv, float foot, float tile) {
    uint row = 4u + t * 8u;
    uint base = tx[row];
    int size = int(tx[row + 1u]), levels = int(tx[row + 2u]);
    float lod = clamp(log2(max(foot * float(size) / tile, 1e-6)) - 0.3, 0.0, float(levels - 1));
    int l = int(lod);
    float f = lod - float(l);
    Tx p = Tx(vec4(0.0), vec4(0.0));
    for (int k = 0; k < 2; k++) {             // one call of tx_level: the card's compiler copies it in at each
        float w = k == 0 ? 1.0 - f : f;
        if (w <= 0.0) continue;
        Tx q = tx_level(base, size, min(l + k, levels - 1), uv);
        p.a += w * q.a;
        p.b += w * q.b;
    }
    return p;
}

// the texture's mean colour
vec3 tx_mean(uint t) { uint row = 4u + t * 8u; return uintBitsToFloat(uvec3(tx[row + 5u], tx[row + 6u], tx[row + 7u])); }

struct Mapped {
    vec3 albedo;
    float rough;
    float ao;
    vec3 n;          // the normal with the texture's slopes on it
};

// texture t over the point q with normal n (both in the axes it is laid in), from the three sides that face it.
// wood: the grain (across the picture) runs along the longer of half_'s two sides on each face
Mapped tx_project(uint t, float tile, vec3 q, vec3 n, float foot, bool wood, vec3 half_) {
    vec3 w = abs(n);
    w *= w; w *= w; w *= w;
    w /= w.x + w.y + w.z;
    Mapped m = Mapped(vec3(0.0), 0.0, 0.0, vec3(0.0));
    vec3 bend = vec3(0.0);
    float total = 0.0;
    for (int a = 0; a < 3; a++) {
        if (w[a] < 0.02) continue;
        float side = n[a] < 0.0 ? -1.0 : 1.0;
        // the picture's right and up on this face, seen from outside
        vec3 T = a == 1 ? vec3(1, 0, 0) : a == 0 ? vec3(0, 0, side) : vec3(-side, 0, 0);
        vec3 B = a == 1 ? vec3(0, 0, 1) : vec3(0, 1, 0);
        if (wood && dot(abs(B), half_) > dot(abs(T), half_)) { vec3 k = T; T = B; B = -k; }
        Tx x = tx_sample(t, vec2(dot(q, T), -dot(q, B)) / tile, foot, tile);
        m.albedo += w[a] * x.a.rgb;
        m.rough += w[a] * x.a.a;
        m.ao += w[a] * x.b.z;
        bend += w[a] * (T * x.b.x + B * x.b.y);
        total += w[a];
    }
    m.albedo /= total; m.rough /= total; m.ao /= total;
    bend /= total;
    float z = sqrt(max(1.0 - dot(bend, bend), 0.09));
    m.n = normalize(n * z + bend);
    return m;
}
