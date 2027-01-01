// the teacher itself (net/train.src gn_teach), nine times a point: what the other two are measured against, far too slow to walk with
layout(set = 0, binding = 11) uniform sampler2DArray skin;     // 0..3 colour / 2, 4..7 height in two bytes
vec4 W; float D;
float tap(int i, vec2 uv) { vec2 x = fract(uv) * 2048.0 - 0.5; ivec2 a = ivec2(floor(x)); vec2 f = x - vec2(a); vec4 r;
    for (int k = 0; k < 4; k++) { vec2 q = texelFetch(skin, ivec3((a + ivec2(k & 1, k >> 1)) & 2047, i + 4), 0).rg; r[k] = q.r * 255.0 * 256.0 + q.g * 255.0; }
    return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y) / 65535.0 * 0.125 - 0.0625; }
float high(vec2 uv, out vec4 k, out float raw) { vec4 h = vec4(0.0), m = vec4(-9.0); for (int i = 0; i < 4; i++) if (W[i] >= 0.03) { h[i] = tap(i, uv); m[i] = W[i] + 12.0 * h[i]; }
    k = max(m - max(max(m.x, m.y), max(m.z, m.w)) + 0.16, 0.0); k /= k.x + k.y + k.z + k.w; raw = dot(k, h); return max(raw, D); }
float high(vec2 uv) { vec4 k; float r; return high(uv, k, r); }
void ground(vec2 at, vec2 X, vec2 Y, vec4 w, float dust, float low, out vec3 c, out vec2 bend, out float s, out float open) {
    W = w; D = -0.022 + 0.034 * dust; c = vec3(0.0); bend = vec2(0.0); s = open = 0.0;
    for (int n = 0; n < 9; n++) { vec2 uv = at + X * (float(n % 3) - 1.0) / 3.0 + Y * (float(n / 3) - 1.0) / 3.0; vec4 k; float raw, h = high(uv, k, raw), cover = 1.0 - smoothstep(-0.0015, 0.0025, raw - D); vec3 a = vec3(0.0);
        for (int i = 0; i < 4; i++) if (k[i] > 0.0) a += k[i] * textureLod(skin, vec3(uv, i), 0.0).rgb * 2.0;
        c += mix(a, vec3(1.16, 1.08, 0.96), cover); const vec2 e = vec2(0.00075, 0.0); vec2 g = vec2(high(uv - e) - high(uv + e), high(uv - e.yx) - high(uv + e.yx)) / 0.003; bend += g / sqrt(1.0 + dot(g, g));
        float t = 0.0, d = 0.0015; for (int i = 0; i < 20; i++) { t = max(t, (high(uv + vec2(d * 0.5, 0.0)) - h) / d); d *= 1.27; } t /= sqrt(1.0 + t * t); s += smoothstep(t - 0.05, t + 0.05, low);
        for (int i = 0; i < 8; i++) { vec2 q = vec2(cos(float(i) * 0.7853982), sin(float(i) * 0.7853982)); float v = max(max((high(uv + q * 0.004) - h) / 0.008, (high(uv + q * 0.014) - h) / 0.028), 0.0); open += (1.0 - v / sqrt(1.0 + v * v)) / 8.0; } }
    c /= 9.0; bend /= 9.0; s /= 9.0; open /= 9.0; }
