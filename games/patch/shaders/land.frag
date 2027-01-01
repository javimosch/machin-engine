layout(location = 0) in vec3 p; layout(location = 1) in vec2 s; layout(location = 2) in vec4 col; layout(location = 3) in vec4 part; layout(location = 0) out vec4 o;
// one tile seen along an axis: colour against its own mean, its height, and how it bends the surface
struct T { vec3 c; float h; vec3 n; float rough, open; };
T tile(int l, vec2 uv, vec2 gx, vec2 gy, vec3 along, vec3 up) {
    T t; vec4 c = textureGrad(surf, vec3(uv, l), gx, gy), n = textureGrad(surf, vec3(uv, l + 4), gx, gy); vec2 b = n.xy * 2.0 - 1.0;
    t.c = lin(c.rgb); t.h = c.a; t.n = along * b.x + up * b.y; t.rough = n.z; t.open = n.w; return t; }
vec3 mean(int l) { return lin(textureLod(surf, vec3(0.5, 0.5, l), 20.0).rgb); }
void main() {
    vec3 n = normalize(vec3(s.x, sqrt(max(1.0 - dot(s, s), 0.0001)), s.y)); float far = length(p - eye.xyz);
    if (col.a > 0.5 && abs(col.a - 2.0) > 0.4) {            // water: the sky in it
        vec3 v = normalize(p - eye.xyz), r = reflect(v, vec3(0.0, 1.0, 0.0)); float f = 0.04 + 0.9 * pow(1.0 - max(-v.y, 0.0), 5.0);
        o = vec4(show(air(mix(vec3(0.05, 0.07, 0.06), sky(r), f), p)), 1.0); return; }
    // less blur than the picture's own size asks for: the ground is seen flat
    vec2 X = dFdx(p.xz) * 0.55, Y = dFdy(p.xz) * 0.55; vec3 PX = dFdx(p) * 0.55, PY = dFdy(p) * 0.55;
    // large soft patches move the borders, so they do not follow the grid of one metre
    float big = textureGrad(surf, vec3(p.xz * 0.031, 0), X * 0.031, Y * 0.031).a - 0.4, mid = textureGrad(surf, vec3(p.zx * 0.13, 3), X.yx * 0.13, Y.yx * 0.13).a - 0.3;
    vec4 w = part; w = max(w + vec4(-0.5, 1.0, 0.8, 0.9) * (big + mid) * 0.35 * step(0.04, w), 0.0);
#ifdef CLOSE
    // the ground within a few metres; what is steep or further away is drawn as ever
    float close_ = (1.0 - smoothstep(9.0, 16.0, far)) * smoothstep(0.55, 0.75, n.y); vec3 cc, cb; float co, cs;
    if (close_ > 0.0) { vec4 q = w / (w.x + w.y + w.z + w.w); q *= step(0.03, q); q /= q.x + q.y + q.z + q.w;
        vec2 A = normalize(sun.xz), P = vec2(-A.y, A.x); mat2 M = mat2(A.x, P.x, A.y, P.y) * 0.5; vec2 b;      // the tile lies along the sun
        ground(M * p.xz, M * X, M * Y, q, clamp(0.35 + 1.3 * mid + 0.6 * big, 0.0, 1.0), clamp(dot(n, sun.xyz), 0.05, 0.95), cc, b, cs, co);
        cb = normalize(n * sqrt(max(1.0 - dot(b, b), 0.02)) + vec3(A.x, 0.0, A.y) * b.x + vec3(P.x, 0.0, P.y) * b.y);
        cc *= mix(mean(0) * 1.25, col.rgb, 0.7) * q.x + mix(mean(1) * 1.25, col.rgb, 0.35) * q.y + mix(mean(2) * 1.25, col.rgb, 0.45) * q.z + mix(mean(3) * 1.25, col.rgb, 0.7) * q.w;
        cc *= mix(vec3(1.0), stain.rgb, smoothstep(0.02, 0.22, big)); cc *= 1.0 + 0.55 * mid; }
    if (close_ >= 1.0) { selfsun = clamp(cs, 0.0, 1.0); o = vec4(show(air(light(cc * mix(1.0, co, 0.6), cb, n, p, co, 0.95), p)), 1.0); return; }
#endif
    const float size[4] = float[4](2.0, 4.0, 1.7, 2.6); T t[4]; float m[4], top = 0.0;
    for (int i = 0; i < 4; i++) {
        m[i] = -1.0; if (w[i] < 0.03) continue; float z = 1.0 / size[i];
        if (i == 1) {                                         // rock: seen along the three axes
            vec3 b = pow(abs(n), vec3(4.0)); b /= b.x + b.y + b.z; t[1] = T(vec3(0.0), 0.0, vec3(0.0), 0.0, 0.0);
            for (int k = 0; k < 3; k++) { if (b[k] < 0.05) continue;
                vec3 al = k == 0 ? vec3(0, 0, 1) : vec3(1, 0, 0), up = k == 1 ? vec3(0, 0, -1) : vec3(0, 1, 0);
                T q = tile(1, vec2(dot(p, al), -dot(p, up)) * z, vec2(dot(PX, al), -dot(PX, up)) * z, vec2(dot(PY, al), -dot(PY, up)) * z, al, up);
                t[1].c += q.c * b[k]; t[1].h += q.h * b[k]; t[1].n += q.n * b[k]; t[1].rough += q.rough * b[k]; t[1].open += q.open * b[k]; }
        } else t[i] = tile(i, p.xz * z, X * z, Y * z, vec3(1, 0, 0), vec3(0, 0, -1));
        m[i] = w[i] + 0.55 * t[i].h; top = max(top, m[i]); }
    vec3 c = vec3(0.0), bend = vec3(0.0); float calm = smoothstep(60.0, 420.0, far), sum = 0.0, rough = 0.0, open = 0.0;
    const float force[4] = float[4](1.0, 1.5, 1.9, 0.8);
    for (int i = 0; i < 4; i++) { float k = m[i] - top + 0.16; if (m[i] < 0.0 || k <= 0.0) continue;
        c += k * mix(t[i].c / mean(i), vec3(1.0), calm) * mix(mean(i) * 1.25, col.rgb, i == 1 ? 0.35 : i == 2 ? 0.45 : 0.7); bend += k * t[i].n * force[i]; rough += k * t[i].rough; open += k * t[i].open; sum += k; }
    c /= sum; bend /= sum; rough /= sum; open /= sum;
    // iron stains and pale dust, metres wide, hide that a tile comes again
    c *= mix(vec3(1.0), stain.rgb, smoothstep(0.02, 0.22, big)); c *= 1.0 + 0.55 * mid;
    vec3 b = normalize(n + bend * mix(1.0, 0.55, smoothstep(20.0, 120.0, far)) * (1.0 - calm));
#ifdef CLOSE
    if (close_ > 0.0) { c = mix(c, cc, close_); b = normalize(mix(b, cb, close_)); open = mix(open, co, close_); rough = mix(rough, 0.95, close_); selfsun = mix(1.0, clamp(cs, 0.0, 1.0), close_); }
#endif
    o = vec4(show(air(light(c * mix(1.0, open, 0.6), b, n, p, open, rough), p)), 1.0); }
