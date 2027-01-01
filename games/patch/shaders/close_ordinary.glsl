// the same ground the ordinary way, to compare with: each material's own pictures, put together by height (net/score.src gn_plain)
layout(set = 0, binding = 11) uniform sampler2DArray skin;     // 0..3 colour / 2 and height, 4..7 bend, horizon towards the sun, open sky
void ground(vec2 uv, vec2 X, vec2 Y, vec4 w, float dust, float low, out vec3 c, out vec2 bend, out float s, out float open) {
    vec4 t[4]; float m[4], top = -9.0, sum = 0.0, h = 0.0; vec4 a = vec4(0.0), b = vec4(0.0);
    for (int i = 0; i < 4; i++) { m[i] = -9.0; if (w[i] < 0.03) continue; t[i] = textureGrad(skin, vec3(uv, i), X, Y); t[i].a = (t[i].a - 0.5) / 8.0; m[i] = w[i] + 12.0 * t[i].a; top = max(top, m[i]); }
    for (int i = 0; i < 4; i++) { float k = m[i] - top + 0.16; if (k <= 0.0) continue; a += k * t[i]; b += k * textureGrad(skin, vec3(uv, i + 4), X, Y); sum += k; }
    a /= sum; b /= sum; float cover = 1.0 - smoothstep(-0.0015, 0.0025, a.a - (-0.022 + 0.034 * dust));
    c = mix(a.rgb * 2.0, vec3(1.16, 1.08, 0.96), cover); bend = (b.xy * 2.0 - 1.0) * (1.0 - cover); float z = b.z * (1.0 - cover); s = smoothstep(z - 0.05, z + 0.05, low); open = mix(b.w, 1.0, cover); }
