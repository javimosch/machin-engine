/* the planet's light, air, sky and clouds for engine/splatgl: the same formulas as lit_pixel (sun.src), splat_atmo (chart.src), sky_col and clouds
   (planet.src). 32-bit floats: heights are carried beside the radius, so nothing small is lost next to 6371 km.
   g[]: 0 eye height over the sphere, 1 its distance to the centre, 2-4 up at the eye, 5-7 sun, 8 world kind, 9 haze, 10-12 colour of the air,
   13 extra cloud, 14-16 cloud offset, 17 ground height under the eye */
#define PG_TEXT(...) #__VA_ARGS__
static const char *pg_glsl = PG_TEXT(
  const float PR = 6371000.0;
  float sst(float a, float b, float v) { float t = clamp((v - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
  float hmix(uint s) {
    uint v = (s + 1013904223u) & 2147483647u;
    v = ((v ^ (v >> 15)) * 1597334677u) & 2147483647u;
    v = ((v ^ (v >> 13)) * 1274126177u) & 2147483647u;
    v = v ^ (v >> 16);
    return float(v % 16777216u) / 8388608.0 - 1.0;
  }
  float vn(vec3 p) {
    vec3 f = floor(p);
    ivec3 i = ivec3(f);
    vec3 t = p - f;
    t = t * t * (3.0 - 2.0 * t);
    uint a = uint(i.x) * 374761393u;
    uint b = uint(i.y) * 668265263u;
    uint c = uint(i.z) * 1274126177u;
    uint a1 = a + 374761393u;
    uint b1 = b + 668265263u;
    uint c1 = c + 1274126177u;
    return mix(mix(mix(hmix(a + b + c), hmix(a1 + b + c), t.x), mix(hmix(a + b1 + c), hmix(a1 + b1 + c), t.x), t.y),
               mix(mix(hmix(a + b + c1), hmix(a1 + b + c1), t.x), mix(hmix(a + b1 + c1), hmix(a1 + b1 + c1), t.x), t.y), t.z);
  }
  vec3 up0() { return vec3(g[2], g[3], g[4]); }
  vec3 sun() { return vec3(g[5], g[6], g[7]); }
  vec3 upat(vec3 d, float t) { return normalize(up0() * g[1] + d * t); }
  /* distances to the sphere at height h; both -1 when missed */
  vec2 sph(vec3 d, float h) {
    float b = g[1] * dot(up0(), d);
    float c = (g[0] - h) * (g[1] + PR + h);
    float s = b * b - c;
    if (s < 0.0) return vec2(-1.0);
    float q = -(b + (b >= 0.0 ? sqrt(s) : -sqrt(s)));
    float r = q == 0.0 ? 0.0 : c / q;
    return vec2(min(q, r), max(q, r));
  }
  float hgt(float b, float t) { float x = 2.0 * b * t + t * t; return (g[0] * (g[1] + PR) + x) / (sqrt(g[1] * g[1] + x) + PR); }
  float tau(vec3 d, float ta, float tb) {
    if (tb <= ta) return 0.0;
    float b = g[1] * dot(up0(), d);
    float dt = (tb - ta) / 10.0;
    float k = 0.0;
    for (int j = 0; j < 10; j++) k += exp(-max(hgt(b, ta + dt * (float(j) + 0.5)), 0.0) / 8500.0) * dt;
    return k;
  }
  vec3 space(vec3 d) {
    ivec3 i = ivec3(floor(d * 260.0));
    float s = hmix(uint(i.x) * 374761393u + uint(i.y) * 668265263u + uint(i.z) * 1274126177u);
    vec3 c = vec3(0.0);
    if (s > 0.9965) c = (s - 0.9965) * 220.0 * vec3(1.0, 0.95, 0.9);
    if (dot(d, sun()) > 0.99985) c = vec3(3.0, 2.8, 2.4);
    return c;
  }
  /* the air along the ray up to tmax, and what is behind it when tmax is far; tr = what gets through */
  vec3 air(vec3 d, float tmax, out float tr) {
    vec3 sd = sun();
    vec2 ah = sph(d, 100000.0);
    tr = 1.0;
    if (ah.y <= 0.0) return tmax > 1.0e12 ? space(d) : vec3(0.0);
    float ta = max(ah.x, 0.0);
    float tb = min(ah.y, tmax);
    vec2 gh = sph(d, 0.0);
    float ts = tau(d, ta, tb);
    if (gh.x > 0.0 && gh.x < tb) tb = gh.x;
    float k = tau(d, ta, tb);
    tr = exp(-ts / g[9]);
    float e = 1.0 - exp(-k / g[9]);
    float su = dot(upat(d, (ta + tb) * 0.5), sd);
    float lit = sst(-0.18, 0.30, su);
    float glow = (1.0 - clamp(su * 3.0, 0.0, 1.0)) * sst(-0.3, 0.1, su);
    vec3 sc = mix(vec3(g[10], g[11], g[12]), vec3(1.0, 0.45, 0.18), glow * (1.0 - lit * 0.5));
    vec3 c = sc * e * (0.03 + 0.97 * lit) * 1.15 + vec3(1.0, 0.8, 0.5) * e * pow(clamp(dot(d, sd), 0.0, 1.0), 12.0) * 0.35 * lit;
    if (tmax > 1.0e12) {
      vec3 bg = space(d);
      if (g[8] > 0.0 && dot(d, sd) < 0.99) bg *= clamp(1.0 - 6.0 * e * lit, 0.0, 1.0);
      c += bg * exp(-k / g[9]);
    }
    return c;
  }
  vec2 clouds(vec3 d, float tlim) {
    vec2 ch = sph(d, 8000.0);
    if (ch.y < 0.0) return vec2(0.0);
    float tc = g[0] < 8000.0 ? ch.y : ch.x;
    if (tc <= 0.0 || tc >= tlim) return vec2(0.0);
    vec3 v = upat(d, tc);
    vec3 w = v + vec3(g[14], g[15], g[16]);
    float fo = tc * 0.003;
    float nz = vn(w * 9.0) * 0.55;
    if (fo < 150000.0) nz += vn(w * 38.0 + vec3(3.0, 0.0, -5.0)) * 0.28;
    if (fo < 30000.0) nz += vn(w * 160.0 + vec3(0.0, 9.0, 0.0)) * 0.14;
    if (fo < 6000.0) nz += vn(w * 700.0 + vec3(-4.0, 0.0, 2.0)) * 0.07;
    nz += g[13];
    float su = dot(v, sun());
    float s = 0.75 + 0.25 * clamp(su * 2.0, 0.0, 1.0) - nz * 0.25;
    return vec2(sst(0.05, 0.50, nz) * 0.92, clamp(s, 0.25, 1.1) * (0.05 + 0.95 * sst(-0.10, 0.25, su)));
  }
  vec3 over(vec3 c, vec2 cl) { return c * (1.0 - cl.x) + vec3(cl.y, cl.y, cl.y * 1.02) * cl.x; }
  vec3 sg_sky(vec3 d, vec4 back) {
    if (g[8] > 0.0 && back.a > 0.0 && dot(up0(), d) < 0.0 && sph(d, min(g[17], g[0] - 1.0)).x > 0.0) return back.rgb / back.a;
    float tr;
    return over(air(d, 1.0e13, tr), clouds(d, 1.0e13));
  }
  vec3 lit(vec3 al, int kind, vec3 n, float light, float ao, vec3 d, vec3 up) {
    vec3 sd = sun();
    float su = dot(up, sd);
    float term = sst(-0.12, 0.12, su);
    float w = 1.0 - sst(0.02, 0.34, su);
    vec3 ti = vec3(1.0, 1.0 - 0.42 * w, 1.0 - 0.72 * w);
    float ns = dot(n, sd);
    float l;
    vec3 am;
    if (kind == 2) { l = clamp(ns * 0.8 + 0.2, 0.0, 1.0) * term * 1.30 * light; am = vec3(0.8, 1.0, 1.35) * (0.05 + 0.17 * term) * ao; }
    else if (kind == 3) { l = 0.34 * clamp(ns + 0.25, 0.0, 1.0) * term * light; am = vec3(ao * (0.25 + 0.75 * term) * (0.45 + 0.55 * light)); }
    else if (kind == 4) { l = clamp(su, 0.0, 1.0) * 1.15 * light; am = vec3(1.0, 1.0, 1.2) * (0.03 + 0.09 * term); }
    else { l = clamp(ns, 0.0, 1.0) * term * 1.30 * light; am = vec3(0.11, 0.15, 0.23) * (0.24 + 0.60 * term) * ao; }
    vec3 r = al * (l * vec3(1.0, 0.95, 0.84) * ti + am);
    if (kind == 1) {
      float f = 1.0 - clamp(-dot(d, up), 0.0, 1.0);
      float fr = f * f * f * f * f * 0.9 + 0.04;
      float rs = clamp(dot(d - up * 2.0 * dot(d, up), sd), 0.0, 1.0);
      float gl = pow(rs, 220.0) * 6.0 * term * min(light * 1.5, 1.0);
      float m = (1.0 - sst(0.05, 0.30, su)) * (0.35 + 0.65 * rs);
      r = mix(r, mix(vec3(0.35, 0.55, 0.9), vec3(0.95, 0.50, 0.26), m) * (0.04 + 0.96 * term), fr) + gl * vec3(1.0, 0.95, 0.8) * ti;
    }
    return r;
  }
  vec3 sg_surface(vec3 d, float dist, uvec4 c) {
    vec3 al = vec3(float((c.y << 1) | (c.x >> 31)), float((c.x >> 17) & 16383u), float((c.x >> 3) & 16383u)) / 8191.0;
    int kind = int(c.x & 7u);
    vec3 up = upat(d, dist);
    vec3 s = al;
    if (kind < 5) {
      float a = float(c.w & 4095u) / 2047.5 - 1.0;
      float b = float(c.z >> 20) / 2047.5 - 1.0;
      float z = 1.0 - abs(a) - abs(b);
      if (z < 0.0) { float t = a; a = (1.0 - abs(b)) * (t < 0.0 ? -1.0 : 1.0); b = (1.0 - abs(t)) * (b < 0.0 ? -1.0 : 1.0); }
      s = lit(al, kind, normalize(vec3(a, b, z)), float((c.z >> 10) & 1023u) / 1023.0, float(c.z & 1023u) / 511.0, d, up);
    } else if (kind == 6) {
      vec3 sd = sun();
      float fr = pow(1.0 - clamp(-dot(d, up), 0.0, 1.0), 5.0) * 0.9 + 0.04;
      float gl = pow(clamp(dot(d - up * 2.0 * dot(d, up), sd), 0.0, 1.0), 220.0) * 6.0;
      float term = sst(-0.12, 0.12, dot(up, sd));
      s = mix(al, vec3(0.35, 0.55, 0.9) * (0.25 + 0.75 * term), fr) + gl * term * vec3(1.0, 0.95, 0.8);
    }
    float tr;
    vec3 a = air(d, dist, tr);
    return over(s * tr + a, clouds(d, dist));
  });
void *pg_text(void) { return (void *)pg_glsl; }
