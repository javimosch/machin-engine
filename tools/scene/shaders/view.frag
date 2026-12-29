#version 450
#extension GL_GOOGLE_include_directive : require
// The window: the same scene and materials as the still, lit more cheaply and without a sum over frames: a few
// shadow rays a light, short rays for the corners, and the still's mean bounced light instead of bounces.
layout(location = 0) in vec2 q;
layout(location = 0) out vec4 colour;
layout(std140, set = 0, binding = 0) uniform U { vec3 eye, cf, cr, cu, fov; } u;     // fov: tx, ty, shift
#define SNAP 8
#define TEXB 9
#include "trace.glsl"

vec2 noise;
vec2 spread(int i) { return fract(noise + float(i) * vec2(0.7548776662, 0.5698402910)); }

vec3 direct(vec3 p, vec3 n, int samples) {
    uint nl = min(s[3], 16u), lights = s[8];
    vec3 sum = vec3(0.0);
    for (int k = 0; k < samples; k += 2) sum += sun_light(p, n, spread(k)) * (2.0 / float(samples + samples % 2));
    if (nl == 0u) return sum;
    int each = nl <= 3u ? samples : nl <= 6u ? (samples + 1) / 2 : 1;
    for (uint i = 0u; i < nl; i++) {
        uint at = lights + i * 16u;
        if (nl > 6u && weigh(at, p, n) < 0.015) continue;
        for (int k = 0; k < each; k++) sum += sample_light(at, p, n, spread(k + int(i) * 3)) / float(each);
    }
    return sum;
}

// how open the point is: 1 nothing near, towards 0 in a corner
float open_(vec3 p, vec3 n) {
    float o = 0.0;
    for (int i = 0; i < 9; i++) {
        vec3 d = cosine_dir(n, spread(i + 11));
        Hit h;
        h.t = 0.7;
        bool a = room(p, d, 0.001, h);
        bool b = walk(p, d, 0.001, h, false);
        o += a || b ? h.t / 0.7 : 1.0;
    }
    return o / 9.0;
}

void main() {
    // the same dither at every point every frame: a still camera gives a still grain
    noise = vec2(fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))),
                 fract(52.9829189 * fract(dot(gl_FragCoord.yx + 17.0, vec2(0.06711056, 0.00583715)))));
    vec3 rd = normalize(u.cf + u.cr * q.x * u.fov.x + u.cu * (q.y + u.fov.z) * u.fov.y), ro = u.eye;
    Hit h;
    vec3 c;
    if (!trace(ro, rd, h)) c = sky(rd);
    else {
        vec3 p = ro + rd * h.t;
#ifdef TEXTURED
        float pix = fwidth(q.x) * u.fov.x;          // what a pixel spans at a metre
#endif
        FOOT(h.t * pix, rd, h.n)
        Surface sf = surface(h, p);
        KEEP_N
        p += h.n * 0.0007;
        float fr = sf.gloss > 0.0 ? (sf.metal ? 1.0 : fresnel(sf.gloss, clamp(-dot(rd, h.n), 0.0, 1.0))) : 0.0;
        c = sf.emit;
        if (!sf.metal) {
            vec3 amb = V(45u) * (0.35 + 0.85 * open_(p, h.n));
            c += sf.albedo * (1.0 - fr) * (direct(p, SN, 9) + amb);
        }
        if (fr > 0.02) {
            vec3 d = reflect(rd, SN);
#ifdef TEXTURED
            d += h.n * max(0.02 - dot(d, h.n), 0.0);
#endif
            Hit g;
            vec3 m;
            if (!trace(p, d, g)) m = sky(d);
            else {
                vec3 pp = p + d * g.t;
                FOOT((h.t + g.t) * pix * 3.0, d, g.n)
                Surface o = surface(g, pp);
                m = o.emit + o.albedo * (direct(pp + g.n * 0.0007, SHN(g), 1) + V(45u));
            }
            c += min(m, vec3(6.0)) * (sf.metal ? sf.albedo : vec3(fr));
        }
    }
    c *= F(23);
    c *= 1.0 - 0.07 * dot(q, q);
#ifdef LINEAR
    colour = vec4(c, 1.0);          // bloom: the layer blurs the linear light and runs the curve itself
#else
    colour = vec4(tonemap(c), 1.0);
#endif
}
