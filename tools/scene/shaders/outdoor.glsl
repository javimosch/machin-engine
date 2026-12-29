// The look of the land, shared by the still (outdoor.comp) and the window (view_out.frag): the two height grids marched
// by every ray, grass blades near by, the parts and rocks in the tree of boxes, one sun, the light of the sky, a layer
// of clouds, water and haze. The includer includes trace.glsl first, defines SHADOW_STEPS CLOUD_STEPS BLADE_CELLS
// BLADE_REACH, sets g_eye, and then calls see().
// ---------- the settings (../40_pack.src, pack_land) ----------
uint LP() { return s[58]; }
vec3 sun_dir() { return V(24u); }
vec3 sun_col() { return V(28u) / PI; }
float shade_depth() { return F(LP() + 24u); }      // how deep the hollows, the roots of the grass and the feet of things are
float sky_fill() { return F(LP() + 25u); }         // how much the sky lights what the sun does not
float blade_h() { return F(LP() + 27u); }          // 0: no blades
float blade_range() { return F(LP() + 30u) * BLADE_REACH; }
vec3 g_eye;                                        // where the picture is taken from (each includer sets it)
vec3 zenith() { return V(32u); }
vec3 horizon() { return V(36u); }

// ---------- noise ----------
float fbm(vec2 p) { return 0.5 * vnoise(p) + 0.25 * vnoise(p * 2.03 + 17.1) + 0.15 * vnoise(p * 4.11 + 5.7) + 0.1 * vnoise(p * 8.23 + 31.3); }
float hash31(vec3 p) { uvec3 q = uvec3(ivec3(p) + 32768); return float(pcg(q.x + pcg(q.y + pcg(q.z))) >> 8u) / 16777216.0; }
float vnoise3(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// ---------- the ground ----------
// height and rockiness from one grid: word 48 near, 53 far (offset, side, x0, z0, cell)
vec2 grid(uint hdr, vec2 p) {
    uint off = s[hdr], n = s[hdr + 1u];
    vec2 u = clamp((p - vec2(F(hdr + 2u), F(hdr + 3u))) / F(hdr + 4u), vec2(0.0), vec2(float(n) - 1.001));
    uvec2 i = uvec2(u);
    vec2 f = u - vec2(i);
    uint at = off + i.y * n + i.x;
    uint a = s[at], b = s[at + 1u], c = s[at + n], d = s[at + n + 1u];
    vec4 hh = vec4(float(a >> 12u), float(b >> 12u), float(c >> 12u), float(d >> 12u)) / 128.0 - 2000.0;
    vec4 rr = vec4(float(a & 4095u), float(b & 4095u), float(c & 4095u), float(d & 4095u)) / 4095.0;
    return vec2(mix(mix(hh.x, hh.y, f.x), mix(hh.z, hh.w, f.x), f.y), mix(mix(rr.x, rr.y, f.x), mix(rr.z, rr.w, f.x), f.y));
}

vec2 ground(vec2 p) {
    vec2 u = (p - vec2(F(50), F(51))) / F(52);
    float n = float(s[49]) - 1.0;
    float edge = min(min(u.x, u.y), min(n - u.x, n - u.y));
    if (edge >= 60.0) return grid(48u, p);
    if (edge <= 0.0) return grid(53u, p);
    return mix(grid(53u, p), grid(48u, p), edge / 60.0);
}

// the height a ray meets, at a distance t from the eye: the grid, with tussocks near by and ledges of rock
float land(vec2 p, float t) {
    vec2 g = ground(p);
    float h = g.x, rock = g.y;
    if (rock > 0.02 && t < 900.0) {
        float fade = rock * (1.0 - smoothstep(500.0, 900.0, t));
        float sharp = 1.0 - abs(2.0 * vnoise(p * vec2(0.09, 0.2)) - 1.0);
        float crag = sharp * sharp * 2.3 + (1.0 - abs(2.0 * vnoise(p * vec2(0.3, 0.62) + 7.0) - 1.0)) * 0.45 - 1.0;
        if (t < 120.0) crag += (vnoise(p * 2.3) - 0.5) * 0.3;
        h += fade * crag;
        // ledges: the height pulled into steps that lean
        float lean = 0.12 * p.x + 0.07 * p.y + 3.2 * vnoise(p * 0.07) + 1.2 * vnoise(p * 0.31);
        float k = (h + lean) / 4.2;
        float step_ = (floor(k) + smoothstep(0.68, 0.92, fract(k))) * 4.2 - lean;
        h = mix(h, step_, clamp(fade, 0.0, 0.62) * smoothstep(0.25, 0.6, vnoise(p * 0.045 + 5.0)));
        if (t < 250.0) h += rock * (vnoise(p * 0.85 + 3.0) - 0.5) * 0.8 * (1.0 - smoothstep(150.0, 250.0, t));
    }
    if (t < 110.0) {
        float fade = 1.0 - smoothstep(60.0, 110.0, t);
        float d = (vnoise(p * 0.85) - 0.5) * 0.2 + (vnoise(p * 2.4) - 0.5) * 0.09 + max(vnoise(p * 2.6 + 19.0) - 0.5, 0.0) * 0.26 - 0.02;
        if (t < 30.0) d += (vnoise(p * 7.3) - 0.5) * 0.045 * (1.0 - smoothstep(20.0, 30.0, t));
#ifdef TEXTURED
        if (s[61] != 0u) d *= 0.4;          // a turf material gives the near ground its grain: less of the lumps
#endif
        h += d * fade * (1.0 - 0.7 * rock);
        if (blade_h() > 0.0) h += F(LP() + 29u) * 0.22 * max(vnoise(p * 0.9 + 3.0) - 0.42, 0.0) * fade * (1.0 - rock);
    }
    return h;
}

float top_() { return F(LP() + 19u) + 8.0; }

// where a ray meets the land before tmax
bool march(vec3 ro, vec3 rd, float t0, float tmax, int steps, out float t) {
    float top = top_();
    t = t0;
    if (ro.y > top) {
        if (rd.y >= 0.0) return false;
        t = max(t, (top - ro.y) / rd.y);
    }
    float prev = t;
    for (int i = 0; i < steps; i++) {
        if (t > tmax) return false;
        vec3 p = ro + rd * t;
        if (p.y > top && rd.y > 0.0) return false;
        float d = p.y - land(p.xz, t);
        if (d < 0.0006 * t) {
            if (d < 0.0) {
                float a = prev, b = t;
                for (int k = 0; k < 6; k++) {
                    float m = 0.5 * (a + b);
                    vec3 q = ro + rd * m;
                    if (q.y < land(q.xz, m)) b = m; else a = m;
                }
                t = a;
            }
            return true;
        }
        prev = t;
        t += max(d * 0.42, 0.03 + t * 0.0016);
    }
    return t < tmax;
}

vec3 land_normal(vec2 p, float t) {
    float e = max(0.09, t * 0.0012);
    return normalize(vec3(land(p - vec2(e, 0), t) - land(p + vec2(e, 0), t), 2.0 * e, land(p - vec2(0, e), t) - land(p + vec2(0, e), t)));
}

// how much of the sun the land lets through to p, seen from a distance tv
float land_shadow(vec3 p, float tv) {
    vec3 L = sun_dir();
    float res = 1.0, t = 0.25 + tv * 0.001, top = top_();
    for (int i = 0; i < SHADOW_STEPS; i++) {
        vec3 q = p + L * t;
        if (q.y > top) break;
        float d = q.y - land(q.xz, tv + t * 4.0);
        res = min(res, 0.5 + d * 45.0 / t);
        if (res <= 0.0) return 0.0;
        t += clamp(d * 0.55, 0.12 + t * 0.025, 250.0);
    }
    return smoothstep(0.0, 1.0, res);
}

// ---------- clouds: heaps with flat bottoms in a layer ----------
float cloud_top() { return F(LP() + 2u) * 0.5; }

float cloud_cover2(vec2 q) {
    float thresh = 0.70 - F(LP()) * 0.4 + (vnoise(q * 0.31 + 3.1) - 0.5) * 0.42 + (vnoise(q * 0.83 + 9.0) - 0.5) * 0.14;
    return (fbm(q) - thresh) * 7.0;
}

float cloud_density(vec3 p) {
    float base = F(LP() + 1u), thick = cloud_top(), size = F(LP() + 2u);
    float h = (p.y - base) / thick;
    if (h <= 0.0 || h >= 1.0) return 0.0;
    vec2 q = p.xz / size + F(LP() + 3u) * 13.37;
    float c = cloud_cover2(q);
    if (c < -1.2) return 0.0;
    vec3 r = p / (size * 0.2);
    float e = 0.65 * vnoise3(r) + 0.35 * vnoise3(r * 2.7);
    return clamp((c + (e - 0.5) * 3.2 - h * h * 2.2) * smoothstep(0.0, 0.08, h), 0.0, 1.0);
}

// the shade of the clouds on a point of the ground
float cloud_shadow(vec3 p) {
    if (F(LP()) <= 0.0) return 1.0;
    vec3 L = sun_dir();
    float t = (F(LP() + 1u) + cloud_top() * 0.3 - p.y) / max(L.y, 0.05);
    vec2 q = (p + L * t).xz / F(LP() + 2u) + F(LP() + 3u) * 13.37;
    return 1.0 - F(LP() + 26u) * clamp(cloud_cover2(q) * 1.3 + 0.12, 0.0, 1.0);
}

// ---------- sky and air ----------
vec3 haze_col(vec3 rd) {
    float m = max(dot(rd, sun_dir()), 0.0);
    return V(LP() + 4u) + sun_col() * 0.06 * pow(m, 6.0);
}

vec3 clear_sky(vec3 d) {
    float y = clamp(d.y, 0.0, 1.0);
    vec3 c = mix(horizon(), zenith(), pow(y, 0.5));
    float m = max(dot(d, sun_dir()), 0.0);
    c += sun_col() * (0.05 * pow(m, 8.0) + 0.25 * pow(m, 180.0) + 8.0 * smoothstep(0.99996, 0.99999, m));
    return c;
}

vec3 sky_full(vec3 ro, vec3 rd) {
    vec3 back = clear_sky(rd);
    if (F(LP()) <= 0.0 || rd.y < 0.004) return back;
    float base = F(LP() + 1u), thick = cloud_top();
    float t0 = max((base - ro.y) / rd.y, 0.0), t1 = (base + thick - ro.y) / rd.y;
    if (t1 <= 0.0 || t0 > 60000.0) return back;
    float ds = min((t1 - t0) / float(CLOUD_STEPS), thick * 0.3 * 20.0 / float(CLOUD_STEPS));
    float t = t0 + ds * rand();
    float sigma = 14.0 / thick;
    float tr = 1.0, first = -1.0;
    vec3 L = sun_dir(), sum = vec3(0.0);
    float m = max(dot(rd, L), 0.0);
    for (int i = 0; i < CLOUD_STEPS * 12 / 5 && t < t1; i++, t += ds) {
        vec3 p = ro + rd * t;
        float d = cloud_density(p);
        if (d <= 0.0) continue;
        if (first < 0.0) first = t;
        float step_ = thick * 0.16, tau = 0.0;
        for (int k = 1; k <= 3; k++) tau += cloud_density(p + L * step_ * (float(k) - 0.5));
        float lit = exp(-tau * step_ * sigma * 1.3);
        float h = clamp((p.y - base) / thick, 0.0, 1.0);
        vec3 c = sun_col() * lit * (0.55 + 1.6 * pow(m, 5.0)) + mix(zenith(), horizon(), 0.4) * (0.12 + 0.5 * h);
        float a = 1.0 - exp(-d * sigma * ds);
        sum += tr * a * c;
        tr *= 1.0 - a;
        if (tr < 0.02) break;
    }
    if (first < 0.0) return back;
    // far clouds sink into the air
    float air = 1.0 - exp(-first / (F(LP() + 7u) * 2.6));
    vec3 cl = mix(sum, haze_col(rd) * (1.0 - tr), air);
    return back * tr + cl;
}

vec3 hazed(vec3 c, vec3 ro, vec3 rd, float t) {
    float level = (s[10] & 8u) != 0u ? F(LP() + 15u) : 0.0;
    float y = max(ro.y + rd.y * t * 0.5 - level, 0.0);
    float f = 1.0 - exp(-pow(t / F(LP() + 7u), 1.15) * exp(-y / 1400.0));
    return mix(c, haze_col(rd), clamp(f, 0.0, 1.0));
}

// ---------- the look of the ground ----------
vec3 ambient(vec3 n, float ao) {
    vec3 up = mix(horizon(), zenith(), 0.55) * 0.95;
    vec3 bounce = vec3(0.12, 0.11, 0.05) * sun_col() * max(sun_dir().y, 0.1);
    return mix(bounce, up * sky_fill(), 0.5 + 0.5 * n.y) * ao;
}

#ifdef TEXTURED
// the material of the grass (word 61) or the rock (62) laid on the ground: its texture, tile and flags, and the
// colour between its two sizes of laying; slopes go into bend
vec3 ground_tex(uint word, vec3 p, vec3 n, float fp, float large, out vec3 bend, out float ao, out vec3 mean) {
    uint m = s[7] + (s[word] - 1u) * 8u;
    uint tex = uint(F(m + 4u) + 0.5);
    float tile = F(m + 5u);
    fp /= sqrt(max(abs(dot(normalize(p - g_eye), n)), 0.08));       // seen aslant, a pixel covers more
    Mapped a = tx_project(tex, tile, p, n, fp, false, vec3(1.0));
    // the same picture much larger and turned: its light and dark break the repeats
    mat3 turn = mat3(0.8, 0.0, 0.6, 0.0, 1.0, 0.0, -0.6, 0.0, 0.8);
    Mapped b = tx_project(tex, tile * large, turn * p, turn * n, fp, false, vec3(1.0));
    mean = tx_mean(tex);
    float lum = max(dot(mean, vec3(0.3, 0.6, 0.1)), 1e-3);
    ao = a.ao;
    // far off the slopes of a picture are below a pixel
    bend = (a.n - n) * (1.0 - smoothstep(0.02, 0.4, fp / tile));
    return a.albedo * mix(1.0, dot(b.albedo, vec3(0.3, 0.6, 0.1)) / lum, 0.55);
}
vec3 g_bend = vec3(0.0);      // the slopes of the grass's and the rock's pictures at the last look
float g_tao = 1.0;
vec3 g_rbend = vec3(0.0);
float g_rao = 1.0;
#endif

vec3 stone_col(vec3 p, vec3 n, float fp) {
#ifdef TEXTURED
    if (s[62] != 0u) {
        vec3 mean;
        vec3 col = ground_tex(62u, p, n, fp, 5.7, g_rbend, g_rao, mean);
        // big stains of iron and damp, and beds, as they are seen from far
        col *= mix(vec3(1.0), vec3(1.15, 0.9, 0.76), smoothstep(0.5, 0.66, fbm(vec2(p.x + p.z, p.y * 1.6) / 95.0)));
        col *= 0.65 + 0.7 * fbm(vec2(p.x - p.z + p.y * 0.3, p.y * 0.45) / 31.0);
        return col;
    }
#endif
    // beds of stone that lean, cracks down them, and lichen
    float lean = p.y + 0.16 * p.x + 0.09 * p.z + 2.2 * vnoise(p.xz * 0.07);
    float bed = mix(vnoise(vec2(lean * 1.3, p.x * 0.05)), 0.5, smoothstep(0.3, 2.0, fp));
    float crack = vnoise3(vec3(p.x * 0.9, p.y * 0.3, p.z * 0.9));
    float blot = fbm(vec2(p.x + p.y * 0.7, p.z - p.y * 0.4) * 0.19);
    vec3 c = vec3(0.120, 0.112, 0.103) * (0.45 + 1.1 * bed) * (0.45 + 1.1 * blot);
    // big stains of iron and damp, seen from far
    c *= mix(vec3(1.0), vec3(1.1, 0.9, 0.78), smoothstep(0.5, 0.66, fbm(vec2(p.x + p.z, p.y * 1.6) / 95.0)));
    c *= 0.65 + 0.7 * fbm(vec2(p.x - p.z + p.y * 0.3, p.y * 0.45) / 31.0);
    c *= 1.0 - 0.55 * (1.0 - smoothstep(0.02, 0.12, abs(crack - 0.5))) * (1.0 - smoothstep(0.2, 1.2, fp));
    c = mix(c, vec3(0.24, 0.25, 0.20), smoothstep(0.62, 0.75, fbm(p.xz * 0.9 + p.y)) * 0.6);
    return c;
}

vec3 grass_col(vec3 p, float fp) {
    vec3 a = V(LP() + 8u), b = V(LP() + 12u), c = V(LP() + 16u);
    float patch_ = F(LP() + 11u);
    vec2 q = p.xz;
    vec2 warp = vec2(vnoise(q * 0.045), vnoise(q * 0.045 + 31.0)) * 14.0;
    float big = fbm((q + warp) / 120.0), mid = fbm((q + warp) / 27.0 + 3.0);
#ifdef TEXTURED
    if (s[61] != 0u) {
        vec3 mean;
        vec3 tex = ground_tex(61u, p, vec3(0.0, 1.0, 0.0), fp, 7.3, g_bend, g_tao, mean);
        // the dry and the brown patches are the same turf in their colours
        float light = dot(tex, vec3(0.3, 0.6, 0.1)) / max(dot(mean, vec3(0.3, 0.6, 0.1)), 1e-3);
        float dry = smoothstep(0.40, 0.66, mid * 0.65 + big * 0.35 + (patch_ - 0.5) * 0.35);
        float rust = smoothstep(0.52, 0.66, fbm((q - warp) / 46.0 + 9.0) * 0.7 + big * 0.3);
        light = pow(light, 0.75);           // the pale blades less pale when recoloured
        vec3 tc = mix(tex, b * light, dry * 0.6);
        tc = mix(tc, c * light, rust * 0.8);
        float clump = smoothstep(0.6, 0.76, vnoise(q / 4.3) * 0.55 + vnoise(q / 1.6) * 0.3 + vnoise(q / 13.0) * 0.15);
        tc *= 1.0 - 0.35 * clump;
        tc *= 0.75 + 0.5 * mix(vnoise(q / 8.0 + 11.0), 0.5, smoothstep(2.0, 8.0, fp));
        // tussocks: the picture lies flat, so clumps and strokes that run away from the eye make it stand
        tc *= 0.7 + 0.6 * mix(vnoise(q * 2.3 + vnoise(q * 1.1) * 2.0), 0.5, smoothstep(0.1, 0.45, fp));
        vec2 away = q - g_eye.xz;
        float far = length(away);
        if (far < 60.0 && blade_h() <= 0.0) {
            float ang = atan(away.x, away.y), l = log(far + 1.0);
            float bend = (vnoise(q * 2.2) - 0.5) * 16.0 + (vnoise(q * 7.0) - 0.5) * 6.0;
            float hair = 0.6 * vnoise(vec2(ang * 420.0 + bend, l * 30.0)) + 0.4 * vnoise(vec2(ang * 900.0 + bend * 2.0 + 7.0, l * 62.0));
            tc *= mix(1.0, 0.62 + 0.76 * hair, 1.0 - smoothstep(15.0, 55.0, far));
        }
        return tc;
    }
#endif
    vec3 col = mix(a, b, smoothstep(0.40, 0.62, mid * 0.65 + big * 0.35 + (patch_ - 0.5) * 0.35));
    float rust = smoothstep(0.52, 0.64, fbm((q - warp) / 46.0 + 9.0) * 0.7 + big * 0.3);
    col = mix(col, c, rust * 0.85);
    // darker clumps of heath, and the dry tips of tussocks
    float clump = smoothstep(0.6, 0.74, vnoise(q / 4.3) * 0.55 + vnoise(q / 1.6) * 0.3 + vnoise(q / 13.0) * 0.15);
    col *= 1.0 - 0.45 * clump * (1.0 - 0.6 * smoothstep(1.0, 4.0, fp));
    col *= 0.72 + 0.56 * mix(vnoise(q / 8.0 + 11.0), 0.5, smoothstep(2.0, 8.0, fp));
    col *= 0.55 + 0.9 * mix(vnoise(q * 1.1), 0.5, smoothstep(0.25, 0.9, fp));
    float tuft = vnoise(q * 2.7 + vnoise(q * 1.3) * 2.0);
    col = mix(col * (0.45 + 1.1 * tuft), col, smoothstep(0.1, 0.4, fp));
    col *= 0.62 + 0.76 * mix(vnoise(vec2(q.x * 6.0, q.y * 4.0)), 0.5, smoothstep(0.05, 0.2, fp));
    float tip = vnoise(vec2(q.x * 26.0, q.y * 11.0) + vnoise(q * 3.0) * 4.0);
    col *= mix(0.65 + 0.7 * tip, 1.0, smoothstep(0.012, 0.07, fp));
    // no blades are modelled: strokes that run away from the eye read as standing grass in a still
    vec2 away = q - g_eye.xz;
    float far = length(away);
    if (far < 90.0 && (blade_h() <= 0.0 || far > blade_range() * 0.6)) {
        float a = atan(away.x, away.y), l = log(far + 1.0);
        // strokes bend this way and that, tuft by tuft
        float bend = (vnoise(q * 2.2) - 0.5) * 16.0 + (vnoise(q * 7.0) - 0.5) * 6.0;
        float hair = 0.6 * vnoise(vec2(a * 420.0 + bend, l * 30.0)) + 0.4 * vnoise(vec2(a * 900.0 + bend * 2.0 + 7.0, l * 62.0));
        col *= mix(1.0, 0.5 + 1.0 * hair, 1.0 - smoothstep(20.0, 75.0, far));
    }
    return col;
}

// ---------- grass blades: tufts in cells of ground, found by walking the cells a ray crosses ----------
// Nothing is stored: a cell's blades are numbers made from its place, so the same scene gives the same grass.
#define CELL 0.27
struct Blade { float t, h, tone; vec3 n; vec2 root; };

float tussock_at(vec2 p) { return F(LP() + 29u) * smoothstep(0.5, 0.78, vnoise(p * 0.9 + 3.0)); }

// the nearest blade between ta and tb along the ray; any: the first one will do (a shadow ray)
bool blades(vec3 ro, vec3 rd, float ta, float tb, float fp, float foot, bool any_, inout Blade best) {
    float H = blade_h(), R = blade_range();
    uint seed = uint(F(LP() + 31u)) * 7919u + 5u;
    int per = int(9.0 * F(LP() + 28u) + 0.5);
    vec2 o = ro.xz + rd.xz * ta, d = rd.xz;
    d = vec2(abs(d.x) < 1e-5 ? 1e-5 : d.x, abs(d.y) < 1e-5 ? 1e-5 : d.y);
    ivec2 c = ivec2(floor(o / CELL)), stp = ivec2(sign(d));
    vec2 next = ta + ((vec2(c) + step(vec2(0.0), d)) * CELL - o) / d, delta = CELL / abs(d);
    float tin = ta;
    best.t = tb;
    bool found = false;
    for (int i = 0; i < BLADE_CELLS && tin < best.t; i++) {
        float tout = min(next.x, next.y);
        uint k = pcg(uint(c.x + 100000) + pcg(uint(c.y + 100000) + seed));
        vec2 cc = (vec2(c) + 0.5 + (vec2(k & 255u, (k >> 8u) & 255u) / 255.0 - 0.5) * 0.7) * CELL;
        float far = length(cc - g_eye.xz), fade = 1.0 - smoothstep(0.6 * R, R, far);
        if (fade > 0.02) {
            vec2 g = ground(cc);
            // bare where it is stony, under water, and in small worn places
            fade *= 1.0 - smoothstep(0.12, 0.35, g.y);
            fade *= smoothstep(0.18, 0.34, vnoise(cc * 0.45 + 11.0) * 0.7 + vnoise(cc * 1.9) * 0.3);
            if ((s[10] & 8u) != 0u && g.x < F(LP() + 15u) + 0.2) fade = 0.0;
            float tus = tussock_at(cc);
            float tall = H * fade * (0.3 + 0.55 * float((k >> 16u) & 255u) / 255.0 * (0.4 + 1.2 * vnoise(cc * 0.33 + 7.0)) + tus * 1.6);
            float y0 = land(cc, far) - 0.02;
            float ya = ro.y + rd.y * tin, yb = ro.y + rd.y * tout;
            if (fade > 0.02 && min(ya, yb) < y0 + tall * 1.15 && max(ya, yb) > y0 - 0.12) {
                float wide = max(0.0042 + 0.0025 * tus, foot * 0.33 * max(far, 1.0));
                // the wind leans them one way, in waves
                vec2 wind = vec2(0.8, 0.35) * (0.12 + 0.5 * vnoise(cc * 0.21 + 40.0));
                for (int b = 0; b < per; b++) {
                    k = pcg(k);
                    vec4 u = unpackUnorm4x8(k);
                    float a = u.x * 2.0 * PI, out_ = u.y * u.y;
                    float len = tall * (0.55 + 0.6 * u.z);
                    vec2 dir = vec2(cos(a), sin(a));
                    vec2 root = cc + dir * (0.015 + 0.13 * u.w);
                    vec2 lean = (dir * (0.16 + 0.8 * out_ + 0.35 * tus) + wind) * len;
                    lean *= min(1.0, 0.75 * CELL / max(length(lean), 1e-4));
                    vec3 p0 = vec3(root.x, y0, root.y);
                    vec3 p1 = p0 + vec3(lean.x * 0.34, len * 0.72, lean.y * 0.34);
                    vec3 p2 = p0 + vec3(lean.x, len * (1.0 - 0.62 * out_ - 0.12 * tus), lean.y);
                    for (int q = 0; q < 2; q++) {
                        vec3 a0 = q == 0 ? p0 : p1, e = (q == 0 ? p1 : p2) - a0, w = ro - a0;
                        float ee = dot(e, e), re = dot(rd, e), rw = dot(rd, w), den = ee - re * re;
                        float sg = den > 1e-9 ? clamp((dot(e, w) - re * rw) / den, 0.0, 1.0) : 0.0;
                        float t = sg * re - rw;
                        if (t <= ta || t >= best.t) continue;
                        vec3 off = w + rd * t - e * sg;
                        float along = q == 0 ? sg * 0.65 : 0.65 + sg * 0.35;
                        float half_ = wide * (1.0 - 0.82 * along * along);
                        if (dot(off, off) > half_ * half_) continue;
                        best.t = t; best.h = along; best.tone = u.z * 0.6 + u.w * 0.4; best.root = root;
                        best.n = normalize(e * re / ee - rd + off / max(half_, 1e-5) * 0.55);
                        found = true;
                        if (any_) return true;
                    }
                }
            }
        }
        tin = tout;
        if (next.x < next.y) { next.x += delta.x; c.x += stp.x; }
        else { next.y += delta.y; c.y += stp.y; }
    }
    return found;
}

// ---------- what is seen, before the light ----------
struct Look {
    vec3 albedo, emit;
    vec3 n;          // to light with
    vec3 up;         // where the shadow rays start
    float ao;
    float wrap;      // sun kept where it grazes (turf, leaves)
    float through;   // and let through from behind
    float corners;   // short rays for the shade under things: how much
};

Look blade_look(Blade b, vec3 ro, vec3 rd, float t, float fp) {
    vec3 p = ro + rd * b.t;
    Look o;
    vec3 base = grass_col(vec3(b.root.x, p.y, b.root.y), max(fp, 0.22));
    // some blades are last year's straw, some fresher; the tips are paler
    vec3 straw = V(LP() + 12u);
    base = mix(base, straw * 1.5, smoothstep(0.62, 0.95, b.tone) * (0.35 + 0.55 * b.h));
    // whole tufts differ: bleached straw, rusty, or dark sedge; tussocks are the paler
    float kind = vnoise(b.root * 0.7 + 23.0);
    base = mix(base, straw * 1.35, smoothstep(0.55, 0.75, kind) * 0.7);
    base = mix(base, V(LP() + 16u) * 1.4, smoothstep(0.62, 0.78, vnoise(b.root * 0.43 + 61.0)) * 0.8);
    base *= 1.0 - 0.45 * smoothstep(0.42, 0.25, kind);
    base *= 1.0 + 0.5 * tussock_at(b.root) * b.h;
    base *= 0.72 + 0.5 * b.tone;
    o.albedo = base * (0.8 + 0.75 * b.h);
    o.emit = vec3(0.0);
    vec3 gn = land_normal(b.root, t);
    o.n = normalize(mix(b.n, gn, 0.45));
    o.up = p + vec3(0.0, 0.012, 0.0) + sun_dir() * 0.012;
    // deep in the tuft little light arrives
    o.ao = mix(1.0, 0.12 + 0.88 * pow(clamp(b.h, 0.0, 1.0), 0.75), shade_depth());
    o.wrap = 0.2 * smoothstep(-0.05, 0.2, dot(gn, sun_dir()));
    o.through = 0.55 * b.h * pow(max(dot(rd, sun_dir()), 0.0), 2.0);
    o.corners = 0.0;
    return o;
}

Look land_look(vec3 p, float t, float fp, out float steep) {
    vec3 n = land_normal(p.xz, t);
    vec2 g = ground(p.xz);
    float ragged = (vnoise(p.xz * 0.33) - 0.5) * 0.55 + (vnoise(p.xz * 1.3) - 0.5) * 0.3 * (1.0 - smoothstep(0.3, 1.0, fp));
    float rock = smoothstep(0.28, 0.52, g.y + ragged * smoothstep(0.02, 0.3, g.y));
    rock = max(rock, smoothstep(0.74, 0.56, n.y + ragged * 0.25));
    vec3 grass = grass_col(p, fp);
    vec3 albedo = mix(grass, stone_col(p, n, fp), rock);
    // far off, turf and heath hold on to ledges that run across the cliffs
    if (t > 500.0) {
        float ledge = smoothstep(0.53, 0.66, fbm(vec2((p.x + p.z * 0.6) / 150.0, (p.y + 0.08 * p.x + 14.0 * vnoise(p.xz / 70.0)) / 17.0)));
        albedo = mix(albedo, grass * 0.75, rock * ledge * smoothstep(500.0, 900.0, t));
    }
    // moss and grass lie on the flat of the ledges
    albedo = mix(albedo, grass * 0.8, rock * smoothstep(0.8, 0.95, n.y) * smoothstep(0.4, 0.6, vnoise(p.xz * 0.6)));
    if ((s[10] & 8u) != 0u) {
        float shore = 1.0 - smoothstep(0.3, 1.8, p.y - F(LP() + 15u) + (vnoise(p.xz * 0.2) - 0.5));
        albedo = mix(albedo, vec3(0.07, 0.062, 0.05) * (0.6 + 0.8 * vnoise(p.xz * 1.7)), shore);
    }
    // grass stands up: the shading normal is broken up where it can be seen
    vec3 ns = n;
    float near = (1.0 - smoothstep(0.02, 0.15, fp)) * (1.0 - rock);
    if (near > 0.0) ns = normalize(n + near * 1.3 * vec3(vnoise(p.xz * 9.0) - 0.5, 0.0, vnoise(p.xz * 9.0 + 41.0) - 0.5));
#ifdef TEXTURED
    if (s[61] != 0u) ns = normalize(n + g_bend * (1.0 - rock));
    if (s[62] != 0u) ns = normalize(mix(ns, normalize(n + g_rbend), rock));
#endif
    // hollows see less sky
    float ao = 1.0;
    for (float r = 3.0; r < 120.0; r *= 3.2) {
        float around = 0.25 * (ground(p.xz + vec2(r, 0)).x + ground(p.xz - vec2(r, 0)).x + ground(p.xz + vec2(0, r)).x + ground(p.xz - vec2(0, r)).x);
        ao *= 1.0 - clamp((around - g.x) / r * 1.1, 0.0, 0.45);
    }
    if (t < 60.0) ao *= 0.72 + 0.28 * smoothstep(-0.1, 0.08, land(p.xz, t) - g.x);
#ifdef TEXTURED
    // between the blades, and in the cracks, less sky is seen
    if (s[61] != 0u) ao *= mix(mix(1.0, g_tao, 0.7), 1.0, rock);
    if (s[62] != 0u) ao *= mix(1.0, mix(1.0, g_rao, 0.7), rock);
#endif
    // the ground between the tufts lies in their shade
    if (blade_h() > 0.0) {
        float under = (1.0 - smoothstep(0.6 * blade_range(), blade_range(), t)) * (1.0 - rock);
        ao *= 1.0 - 0.5 * shade_depth() * under;
        albedo *= 1.0 - 0.25 * under * shade_depth();
    }
    Look o;
    o.albedo = albedo;
    o.emit = vec3(0.0);
    o.n = ns;
    o.up = p + n * (0.04 + t * 0.0012);
    o.ao = ao;
    // grass keeps some of the sun even where it grazes
    o.wrap = 0.25 * smoothstep(-0.05, 0.2, dot(n, sun_dir())) * (1.0 - rock);
    o.through = 0.0;
    o.corners = t < 250.0 ? 1.0 : 0.0;
    steep = rock;
    return o;
}

// a part, a mesh, a rock, a wall of stone (flags 32) or leaves (flags 16)
Look thing_look(Hit h, vec3 p, float t, float fp) {
    FOOT(fp, normalize(p - g_eye), h.n)
    Surface sf = surface(h, p);
    KEEP_N
    vec3 albedo = sf.albedo, n = SN;
    float ao = 0.55 + 0.45 * max(h.n.y, 0.0), wrap = 0.0, through = 0.0, corners = 1.0;
    float low = p.y - land(p.xz, t);
    if ((h.flags & 16) != 0) {
        // leaves: broken light, never a flat face
        float near = 1.0 - smoothstep(0.03, 0.25, fp);
        float leaf = vnoise3(p * 11.0), clump = vnoise3(p * 2.3);
        albedo *= (0.65 + 0.7 * mix(0.5, clump, 1.0 - smoothstep(0.1, 0.8, fp))) * (1.0 + (leaf - 0.5) * 0.9 * near);
        n = normalize(mix(h.n, vec3(0, 1, 0), 0.3) + (vec3(vnoise3(p * 5.0), vnoise3(p * 5.0 + 17.0), vnoise3(p * 5.0 + 31.0)) - 0.5) * 1.5);
        ao = 0.3 + 0.7 * clamp(low / 3.0 + 0.25 * h.n.y, 0.0, 1.0);
        ao = mix(1.0, ao, shade_depth());
        wrap = 0.22;
        through = 0.5 * pow(max(dot(normalize(p - g_eye), sun_dir()), 0.0), 3.0);
        corners = 0.0;
    } else if ((h.flags & 32) != 0) {
        // coursed stone: courses of 0.3 m, each block its own tone, dark joints, damp at the foot, moss on the tops
        float u = dot(p.xz, normalize(vec2(-h.n.z, h.n.x) + 1e-5)) + (vnoise(vec2(p.y * 3.0, p.x)) - 0.5) * 0.18;
        float row = floor((p.y + (vnoise(p.xz * 1.6) - 0.5) * 0.12) / 0.31);
        float x = u / (0.55 + 0.3 * hash21(vec2(row, 3.0))) + hash21(vec2(row, 7.0));
        float tone = hash21(vec2(floor(x), row));
        float near = 1.0 - smoothstep(0.03, 0.14, fp);
        float fy = fract((p.y + (vnoise(p.xz * 1.6) - 0.5) * 0.12) / 0.31);
        float joint = max(1.0 - smoothstep(0.03, 0.14, min(fy, 1.0 - fy)), 1.0 - smoothstep(0.02, 0.08, min(fract(x), 1.0 - fract(x))));
        albedo = mix(albedo, vec3(dot(albedo, vec3(0.3, 0.6, 0.1))), 0.55);
        albedo *= mix(1.0, 0.72 + 0.56 * tone, 1.0 - smoothstep(0.1, 0.4, fp)) * (1.0 - 0.6 * joint * near);
        n = abs(n.y) < 0.6 ? normalize(vec3(n.x, n.y * 0.25, n.z)) : n;
        albedo *= 0.55 + 0.9 * fbm(vec2(u * 0.5, p.y * 0.33));
        albedo = mix(albedo, vec3(0.20, 0.21, 0.15), smoothstep(0.62, 0.74, fbm(vec2(u * 0.9 + 4.0, p.y * 0.9))) * 0.55);
        albedo *= 0.55 + 0.45 * smoothstep(0.0, 3.0, low + (vnoise(p.xz * 0.9) - 0.5) * 1.5);
        float moss = smoothstep(0.6, 0.9, h.n.y) * smoothstep(0.35, 0.65, vnoise(p.xz * 1.4));
        moss = max(moss, 1.0 - smoothstep(0.05, 0.6, low - (vnoise(p.xz * 2.0) - 0.4) * 0.6));
        albedo = mix(albedo, grass_col(p, fp) * 0.85, moss);
        n = normalize(n + near * 0.45 * (vec3(vnoise3(p * 4.0), vnoise3(p * 4.0 + 9.0), vnoise3(p * 4.0 + 23.0)) - 0.5));
        ao = mix(1.0, (0.6 + 0.4 * max(h.n.y, 0.0)) * (0.5 + 0.5 * smoothstep(0.0, 2.0, low)), shade_depth() + 0.2);
    } else if ((h.flags & 8) != 0) {
        albedo *= (0.4 + 0.7 * fbm(vec2(p.x + p.y, p.z - p.y) * 2.1)) * (0.75 + 0.5 * vnoise3(p * 9.0));
        albedo = mix(albedo, vec3(0.30, 0.31, 0.24), smoothstep(0.6, 0.75, fbm(p.xz * 1.7 + p.y * 2.0)) * 0.55);
        // turf creeps up the foot of a stone, moss over its top
        float turf = 1.0 - smoothstep(0.02, 0.3, low - (vnoise(p.xz * 3.0) - 0.4) * 0.35);
        turf = max(turf, smoothstep(0.75, 0.95, h.n.y) * smoothstep(0.55, 0.72, vnoise(p.xz * 1.1)));
        albedo = mix(albedo, grass_col(p, fp) * 0.9, turf);
        // the underside of a stone sees hardly any sky
        ao *= mix(1.0, smoothstep(-0.05, 0.6, low), shade_depth()) * mix(1.0, 0.55 + 0.45 * smoothstep(-0.5, 0.4, h.n.y), shade_depth());
    } else {
        albedo *= 0.72 + 0.56 * fbm(vec2(p.x + p.y * 0.6, p.z - p.y) * 3.0);
        ao *= 0.6 + 0.4 * smoothstep(0.0, 0.6, p.y - ground(p.xz).x);
    }
    Look o;
    o.albedo = albedo;
    o.emit = sf.emit;
    o.n = n;
    o.up = p + h.n * (0.004 + t * 0.0004);
    o.ao = ao;
    o.wrap = wrap;
    o.through = through;
    o.corners = 0.0 * corners;
    return o;
}

// the sun, past the clouds, the land, things and grass, and the sky over everything
vec3 light_look(Look o, float t) {
    vec3 L = sun_dir(), p = o.up;
    float cs = max(max(dot(o.n, L), 0.0), o.wrap) + o.through;
    float cloud = cloud_shadow(p);
    float lit = cs > 0.0 ? cs * cloud * land_shadow(p, t) : 0.0;
    float open_ = 1.0;
    // one ray to the sun past parts and rocks, two short ones up for the shade under and beside them
    if (s[1] != 0u && (lit > 0.0 || o.corners > 0.0)) {
        vec3 a = normalize(cross(abs(L.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0), L)), b = cross(L, a);
        float rr = sqrt(rand()) * 0.012, ph = rand() * 2.0 * PI;
        vec3 d = normalize(L + a * rr * cos(ph) + b * rr * sin(ph));
        float far = 3000.0;
        for (int k = 0; k < 3; k++) {
            if (k > 0) {
                if (o.corners <= 0.0) break;
                d = cosine_dir(vec3(0, 1, 0), vec2(rand(), rand()));
                far = 1.6;
            }
            if ((k > 0 || lit > 0.0) && !clear_to(p, d, far)) {
                if (k == 0) lit = 0.0;
                else open_ -= 0.4 * shade_depth();
            }
        }
    }
    if (lit > 0.0 && blade_h() > 0.0 && t < blade_range()) {
        Blade b;
        float reach = min(blade_h() * 2.6 / max(L.y, 0.12), 2.2);
        if (blades(p, L, 0.006, reach, 0.0, 0.0, true, b)) lit *= 1.0 - 0.8 * shade_depth();
    }
    // hollows and roots by the scene's depth of shade; a cloud over a place dims its sky a little too
    float ao = pow(clamp(o.ao * open_, 0.0, 1.0), 0.45 + 1.7 * shade_depth());
    return o.emit + o.albedo * (sun_col() * lit + ambient(o.n, ao) * (0.72 + 0.28 * cloud));
}

// what a ray sees of everything but the water
bool solid(vec3 ro, vec3 rd, float t0, float tmax, int steps, float fp, float seen, out vec3 c, out float t) {
    float tl;
    bool ground_hit = march(ro, rd, t0, tmax, steps, tl);
    Hit h;
    h.t = ground_hit ? tl : tmax;
    bool thing = walk(ro, rd, 0.002, h, false);
    Blade b;
    bool grass = false;
    if (blade_h() > 0.0 && (ground_hit || thing) && seen + h.t < blade_range() + 12.0) {
        // back from the ground as far as a ray at this slant can be among the blades
        vec3 q = ro + rd * (ground_hit ? tl : h.t);
        float slant = ground_hit ? max(-dot(rd, land_normal(q.xz, seen + tl)), 0.04) : 0.3;
        float back = min(blade_h() * 2.4 / slant, 9.0);
        grass = blades(ro, rd, max(t0, (ground_hit ? tl : h.t) - back), h.t, fp, fp, false, b);
    }
    if (!grass && !thing && !ground_hit) return false;
    t = grass ? b.t : h.t;
    vec3 p = ro + rd * t;
    Look o;
    float steep;
    if (grass) o = blade_look(b, ro, rd, seen + t, (seen + t) * fp);
    else if (thing) o = thing_look(h, p, seen + t, (seen + t) * fp);
    else o = land_look(p, seen + t, (seen + t) * fp, steep);
    c = light_look(o, seen + t);
    return true;
}

vec3 water_normal(vec2 p, float t) {
    float e = 0.35;
    vec2 g = vec2(0.0);
    for (float k = 0.22; k < 1.5; k *= 2.9) {
        vec2 q = p * vec2(k, k * 1.6);
        float a = 0.07 / k / (1.0 + t * k / 25.0);
        g += a * vec2(vnoise(q + vec2(e, 0)) - vnoise(q - vec2(e, 0)), vnoise(q + vec2(0, e)) - vnoise(q - vec2(0, e)));
    }
    // wind lanes: what stays of the ripples far off
    float lane = smoothstep(0.45, 0.65, vnoise(p * vec2(0.006, 0.022)));
    g += vec2(vnoise(p * vec2(0.02, 0.09)) - 0.5, vnoise(p * vec2(0.025, 0.11) + 3.0) - 0.5) * 0.022 * lane;
    return normalize(vec3(-g.x, 1.0, -g.y));
}

vec3 water(vec3 ro, vec3 rd, float tw, vec3 p, vec3 n, vec3 r, vec3 refl) {
    float cs = clamp(dot(-rd, n), 0.0, 1.0);
    refl = min(refl, vec3(1.5));       // the sun itself in rippled water would be a field of sparks
    float fr = clamp(0.04 + 0.96 * pow(1.0 - cs, 4.0), 0.0, 0.85);
    float depth = max(p.y - land(p.xz, tw), 0.0);
    vec3 light = ambient(vec3(0, 1, 0), 1.0) + sun_col() * max(sun_dir().y, 0.0) * cloud_shadow(p) * 0.6;
    vec3 bed = vec3(0.06, 0.05, 0.03) * light;
    vec3 deep = V(LP() + 20u) * light * 0.5;
    return hazed(mix(mix(bed, deep, 1.0 - exp(-depth * 0.9)), refl, fr), ro, rd, tw);
}

vec3 see(vec3 ro, vec3 rd, float fp) {
    float tw = 1e30;
    if ((s[10] & 8u) != 0u && rd.y < 0.0) {
        float t = (F(LP() + 15u) - ro.y) / rd.y;
        if (t > 0.0) tw = t;
    }
    // turn 0 looks at the ray; turn 1, only off water, at its reflection (one call, so the program stays small)
    vec3 o = ro, d = rd, p = ro, n = vec3(0.0), c = vec3(0.0);
    float t0 = 0.05, tmax = min(16000.0, tw), seen = 0.0;
    int steps = 1400;
    for (int turn = 0; turn < 2; turn++) {
        float t;
        bool hit = solid(o, d, t0, tmax, steps, fp, seen, c, t);
        if (hit) c = hazed(c, o, d, t);
        if (turn == 0) {
            if (hit) return c;
            if (tw > 1e29) break;
            p = ro + rd * tw;
            n = water_normal(p.xz, tw);
            d = reflect(rd, n);
            d.y = abs(d.y) + 0.002;
            o = p + vec3(0, 0.02, 0);
            t0 = 0.3; tmax = 6000.0; steps = 400; seen = tw;
        } else if (hit) return water(ro, rd, tw, p, n, d, c);
    }
    // water mirrors the sky a little above the horizon, as ripples do; it lessens, but does not end, the sparkle of
    // small far clouds in a distant lake
    vec3 sk = sky_full(o, tw < 1e29 ? normalize(vec3(d.x, max(d.y, 0.09), d.z)) : d);
    if (tw < 1e29) return water(ro, rd, tw, p, n, d, sk);
    // below the horizon beyond the far grid: air
    return rd.y < 0.01 ? mix(sk, haze_col(rd), 1.0 - smoothstep(-0.005, 0.01, rd.y)) : sk;
}

