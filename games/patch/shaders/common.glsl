#version 450
// the patch viewer's numbers, light and air; build-patch.sh puts this in front of every shader. Colours are linear light until show()
layout(std140, set = 0, binding = 0) uniform U_ { mat4 vp; mat4 lvp; mat4 lvn; vec4 sun; vec4 eye; vec4 off; vec4 spare; vec4 r0; vec4 r1; vec4 r2; vec4 tint; float sc;
    vec4 day; vec4 low; vec4 glow; vec4 high; vec4 halo; vec4 under; vec4 over; vec4 stain; vec4 dust; vec4 mist; };      // the world's look (docs/WORLDS.md); stain.w: how much of the dust lies on leaves
layout(set = 0, binding = 2) uniform sampler2DShadow shade_near;
layout(set = 0, binding = 3) uniform sampler2DShadow shade_all;
layout(set = 0, binding = 7) uniform sampler2DArray surf;      // 0 soil 1 rock 2 scree 3 sand: colour and height; 4..7 their normals, roughness, open sky
#define SUN day.rgb
vec4 clip(vec3 p) { vec4 c = vp * vec4(p, 1.0); c.z = (c.z + c.w) * 0.5; c.y = -c.y; return c; }
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
vec3 show(vec3 c) { return pow(1.0 - exp(-mist.z * c), vec3(1.0 / 2.2)); }
// a pale dusty sky, warm round a low sun
vec3 sky(vec3 d) {
    float h = max(d.y, 0.0), s = max(dot(d, sun.xyz), 0.0);
    vec3 c = mix(mix(low.rgb, glow.rgb, pow(s, 4.0)), high.rgb, 1.0 - exp(-3.4 * h));
    return c + halo.rgb * (0.35 * pow(s, 24.0) + 0.9 * pow(s, 400.0));
}
vec3 air(vec3 c, vec3 p) {
    vec3 v = p - eye.xyz; float l = length(v); vec3 d = v / max(l, 1e-4);
    float k = 1.0 - exp(-l / mist.x * exp(-max(p.y + eye.y, 0.0) / mist.y)); d.y = max(d.y, 0.0) * 0.4 + 0.02;
    return mix(c, sky(normalize(d)) * 0.92, k);
}
float grain(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.547); }
#ifdef FRAG
float selfsun = 1.0;                                                // sun that a surface's own small shapes let through
// how much of the sun arrives: a sharp map round the walker, a coarse one over the whole square, none beyond, also not behind the map's far end (a low sun: a dark strip 1 km out)
float lit(vec3 p, vec3 n) {
    vec3 q = (lvn * vec4(p + n * 0.035, 1.0)).xyz, w = (lvp * vec4(p + n * 0.45, 1.0)).xyz;
    float a = 6.2832 * grain(gl_FragCoord.xy), e = max(abs(q.x), abs(q.y)), f = max(abs(w.x), abs(w.y)), s = 1.0, t = 1.0; mat2 m = mat2(cos(a), sin(a), -sin(a), cos(a));
    const vec2 o[5] = vec2[5](vec2(0.0), vec2(0.9, 0.3), vec2(-0.4, 0.8), vec2(-0.8, -0.5), vec2(0.4, -0.9));
    if (e < 0.98) { s = 0.0; for (int i = 0; i < 5; i++) s += textureLod(shade_near, vec3(q.xy * 0.5 + 0.5 + m * o[i] * 1.3 / 1024.0, q.z - 0.0004), 0.0); s *= 0.2; }
    if (e > 0.88 && f < 0.99 && w.z < 0.999) { t = 0.0; for (int i = 0; i < 5; i++) t += textureLod(shade_all, vec3(w.xy * 0.5 + 0.5 + m * o[i] * 1.2 / 2048.0, w.z - 0.0010), 0.0); t *= 0.2; }
    return mix(s, t, smoothstep(0.88, 0.98, e));
}
// a matt thing under the sun, the sky and the light the ground throws back
vec3 light(vec3 base, vec3 n, vec3 flat_, vec3 p, float open, float rough) {
    float s = lit(p, flat_) * selfsun, d = max(dot(n, sun.xyz), 0.0) * smoothstep(-0.02, 0.10, dot(flat_, sun.xyz));
    vec3 v = normalize(eye.xyz - p), h = normalize(v + sun.xyz);
    vec3 round_ = mix(under.rgb, over.rgb, 0.5 + 0.5 * n.y) * open;
    float shine = (1.0 - rough) * 0.35 * pow(max(dot(n, h), 0.0), 18.0);
    return base * (SUN * d * s + round_) + SUN * shine * d * s * 0.25;
}
#endif
