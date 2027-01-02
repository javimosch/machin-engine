// the painting filter (world.filter, docs/WEBGPU-SPLATS.md (n)): one more pass over the finished picture, behind splats.wgsl in the same program, and
// fetched only when a filter is wanted. Every point looks for the brush stroke that lies on it. Strokes have their places on the ground and not in the picture, so
// they stand still when the eye moves; their length in metres doubles with the distance, and between two lengths the one fades out stroke by stroke
// while the other comes. A stroke takes its colour from three places along its middle, but not from across an edge: those stay sharp.
@group(1) @binding(10) var ink: texture_2d<f32>;              // the picture as it was
// F[0..2]: the frame of the strokes, east, up, north; w: strength, stroke (its length as a share of the picture's height), edges. F[3]: warmth, relief, meshes,
// shortest grid. F[4 + level]: the eye in that frame, modulo 1024 squares of the level's grid, and the size of the grid in metres
@group(1) @binding(11) var<uniform> F: array<vec4f, 28>;
const LEVELS = 24;

fn dice(c: vec2i, s: u32) -> vec4f {
  var v = (u32(c.x & 1023) | (u32(c.y & 1023) << 10u) | (s << 20u)) * 747796405u + 2891336453u;
  v = ((v >> ((v >> 28u) + 4u)) ^ v) * 277803737u;
  v = (v >> 22u) ^ v;
  var w = v * 1664525u + 1013904223u;
  w ^= w >> 16u;
  return vec4f(vec4u(v & 65535u, v >> 16u, w & 65535u, w >> 16u)) / 65535.0;
}
// a soft noise, 0..1, that comes again after `every` squares (a power of two)
fn waves(p: vec2f, every: i32, s: u32) -> f32 {
  let i = vec2i(floor(p));
  var t = p - floor(p);
  t = t * t * (3.0 - 2.0 * t);
  let m = vec2i(every - 1);
  return mix(mix(dice(i & m, s).x, dice((i + vec2i(1, 0)) & m, s).x, t.x), mix(dice((i + vec2i(0, 1)) & m, s).x, dice((i + 1) & m, s).x, t.x), t.y);
}
fn grey(c: vec3f) -> f32 { return dot(c, vec3f(0.30, 0.59, 0.11)); }
struct Stroke { on: f32, rank: f32, off: vec2f, way: vec2f, at: vec2f, die: vec4f, grid: f32 }
// the uppermost stroke of a level at the place q (in squares of its grid). share: how many of this level's strokes are there
fn find(q: vec2f, level: i32, plane: u32, share: f32, was: Stroke) -> Stroke {
  var best = was;
  // middles lie in the inner half of their square and no stroke reaches further than 0.75: the four nearest squares are enough
  let c = floor(q - 0.5);
  // they follow each other like corn in the wind; on upright things they run up and down
  let turn = (waves(q / 8.0, 128, 7u + plane) - 0.5) * 3.4 + select(1.5708, 0.35, plane == 0u);
  for (var i = 0; i < 8; i++) {
    let cell_ = c + vec2f(f32((i >> 1u) & 1), f32(i >> 2u));
    let h = dice(vec2i(cell_), u32(level) * 8u + plane * 2u + u32(i & 1));
    let on = saturate((share - h.w) * 5.0 + 0.5);
    if (on <= 0.0 || h.z <= best.rank) { continue; }
    let o = q - cell_ - 0.25 - 0.5 * h.xy;
    let a = turn + (h.w - 0.5) * 0.5;
    let w = vec2f(cos(a), sin(a));
    let u = vec2f(dot(o, w), dot(o, vec2f(-w.y, w.x))) / vec2f(0.55 + 0.2 * h.x, 0.10 + 0.07 * h.y);
    // thinner towards its ends, and torn there by the hairs of the brush
    if (abs(u.y) > 1.0 - 0.45 * u.x * u.x || abs(u.x) > 0.80 + 0.2 * waves(vec2f(u.y * 4.0 + h.x * 64.0, h.y * 64.0), 128, 3u)) { continue; }
    best = Stroke(on, h.z, -o, w * (0.55 + 0.2 * h.x), u, h, F[4 + level].w);
  }
  return best;
}
@fragment fn brush(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let res = vec2i(V.u[3].xy);
  let here = vec2i(at.xy);
  let own_ = textureLoad(ink, here, 0).rgb;
  let px = closed(here, res);
  let e = at.xy / vec2f(res);
  let ray = V.u[0].xyz + V.u[1].xyz * (e.x * 2.0 - 1.0) * V.u[0].w + V.u[2].xyz * (1.0 - e.y * 2.0) * V.u[1].w;
  let sky = px.z == 0;
  // the sky is a ball 1 km around the eye: its strokes go with the eye, not with the ground
  let z = select(0.05 / max(textureLoad(deep, px.xy, 0).x, 1.0e-12), 1000.0 / length(ray), sky);
  let p = ray * z;
  let id = textureLoad(ids, px.xy, 0).x;
  var n = -normalize(ray);
  var much = F[0].w;
  if (!sky) {
    if (id == 0u) { n = facing(textureLoad(things, px.xy, 0).y); much *= F[3].z; } else { n = facing(row(id - 1u).w); }
  }
  var c = own_;
  let axes = mat3x3f(F[0].xyz, F[1].xyz, F[2].xyz);
  let m = n * axes;                                            // in the frame: east, up, north
  let l = p * axes;
  let b = abs(m);
  // which of the frame's planes the surface lies along: 0 the ground, 1 and 2 upright
  let plane = select(select(2u, 1u, b.z > b.x), 0u, b.y >= 0.6 * max(b.x, b.z));
  let slant = max(abs(dot(n, normalize(ray))), 0.05);
  // how large a point is here, in metres; on ground seen flat strokes are as long as if it were halfway turned to the eye
  let point = z / V.u[2].w;
  let lod = clamp(log2(point * F[1].w * V.u[3].y / 1.25 / sqrt(sqrt(slant)) / F[3].w), 0.0, f32(LEVELS) - 1.01);
  let level = i32(lod);
  let part = lod - f32(level);
  var s = Stroke(0.0, -1.0, vec2f(0.0), vec2f(0.0), vec2f(0.0), vec4f(0.0), 1.0);
  if (much > 0.0) {
    for (var k = 0; k < 2; k++) {
      let A = F[4 + level + k];
      let q = (l + select(A.xyz, vec3f(0.0), sky)) / A.w;
      s = find(select(select(q.zy, q.xy, plane == 1u), q.xz, plane == 0u), level + k, plane, select(1.0 - part, part, k == 1), s);
    }
  }
  if (s.rank >= 0.0) {
    // its middle in the world: along the surface
    var sum = vec3f(0.0);
    var all = 0.0;
    let T = mix(0.9, 0.10, F[2].w);
    for (var k = -1; k <= 1; k++) {
      let o = (s.off + s.way * 0.6 * f32(k)) * s.grid;
      var w: vec3f;
      if (plane == 0u) { w = vec3f(o.x, -(m.x * o.x + m.z * o.y) / select(-max(b.y, 0.3), max(b.y, 0.3), m.y > 0.0), o.y); }
      else if (plane == 1u) { w = vec3f(o, -(m.x * o.x + m.y * o.y) / select(-max(b.z, 0.3), max(b.z, 0.3), m.z > 0.0)); }
      else { w = vec3f(-(m.z * o.x + m.y * o.y) / select(-max(b.x, 0.3), max(b.x, 0.3), m.x > 0.0), o.y, o.x); }
      let P = p + axes * w;
      let f = dot(P, V.u[0].xyz);
      if (f < 0.1) { continue; }
      let t = vec2i(floor((vec2f(dot(P, V.u[1].xyz) / V.u[0].w, -dot(P, V.u[2].xyz) / V.u[1].w) / f * 0.5 + 0.5) * vec2f(res)));
      if (any(t < vec2i(0)) || any(t >= res)) { continue; }
      let there = textureLoad(deep, t, 0).x;
      if (sky != (there <= 0.0)) { continue; }
      if (!sky && abs(0.05 / there - f) > 0.04 * f + 0.5 * s.grid) { continue; }
      let g_ = textureLoad(ink, t, 0).rgb;
      let d = abs(g_ - own_);
      let ok = 1.0 - smoothstep(0.5 * T, T, max(d.x, max(d.y, d.z)));
      sum += g_ * ok;
      all += ok;
    }
    let drawn = select(own_, sum / max(all, 1.0e-6), all > 0.01);
    // the paint itself: no two strokes of quite the same colour, hairs along it, a rim of thick paint on one side. Not where strokes are thinner than points
    let wide = 0.27 * s.grid / point * slant;
    let hairs = waves(vec2f(s.at.y * 3.5 + s.die.x * 256.0, s.at.x * 1.3 + s.die.y * 256.0), 512, 5u) - 0.5;
    let rim = smoothstep(0.55, 0.95, s.at.y) - smoothstep(0.55, 0.95, -s.at.y);
    let thick = F[3].y * saturate(wide - 0.7) * select(1.0, 0.45, sky);
    var t = drawn * (1.0 + thick * ((s.die.w - 0.5) * 0.30 + hairs * 0.34 + rim * 0.12));
    t += vec3f(0.5, 0.0, -0.5) * (s.die.x - 0.5) * 0.10 * thick * grey(drawn);
    c = mix(own_, t, much * s.on);
  }
  // the palette: light goes to ochre, shade to a cool dark, and colours grow fuller. Meshes too, they stand in the same light
  let v = grey(c);
  let w = F[3].x * F[0].w;
  var r = mix(vec3f(v), c, 1.0 + 0.22 * abs(w));
  let full_ = saturate((max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b))) / max(v, 0.05) * 2.5);
  r *= 1.0 + w * mix(vec3f(-0.03, 0.0, 0.04), vec3f(0.10, 0.02, -0.20) * (0.3 + 0.7 * full_), smoothstep(0.10, 0.55, v));
  return vec4f(saturate(r), 1.0);
}
