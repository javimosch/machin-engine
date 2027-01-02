// an example of a program's own code in the picture of the splats (?demo=look): each function takes the place of the one in hooks.wgsl.
// own[0]: the box, from the eye, and how far the ring has come; own[1]: up there, 1 = it has begun (examples.js)
fn at_ground(q0: Point) -> Point {
  var q = q0;
  if (q.mesh == 1u || q.kind == 1u || q.kind == 7u) { return q; }
  let white = sst(0.55, 0.85, dot(q.n, up0())) * select(0.9, 0.5, q.kind == 2u);
  q.al = mix(q.al, vec3f(0.74, 0.77, 0.82), white);
  return q;
}
fn at_light(q: Point, lit: vec3f) -> vec3f {
  var c = lit;
  if (q.kind == 8u) {        // metal: the sky in it, and the sun
    let m = reflect(q.d, q.n);
    c += vec3f(0.42, 0.55, 0.72) * saturate(dot(m, up0()) * 0.7 + 0.3) * 0.4 + pow(saturate(dot(m, sun())), 60.0) * 2.0 * q.arrives;
  }
  let r = distance(q.p, own[0].xyz);
  return c + vec3f(0.10, 0.85, 0.75) * exp(-abs(r - own[0].w) * 4.0) * own[1].w;
}
fn at_haze(c: vec3f, d: vec3f, far: f32) -> vec3f {
  let most = min(far, 3000.0);
  return mix(vec3f(0.55, 0.62, 0.70) * saturate(dot(up0(), sun()) * 3.0 + 0.1), c, exp(-most * 0.0015 * exp(-max(dot(up0(), d), 0.0) * most / 60.0)));
}
fn at_last(c: vec3f, e: vec2f, d: vec3f) -> vec3f { return c * (1.0 - 0.5 * pow(length(e - 0.5) * 1.3, 3.0)); }
// leaves: the disc cut into lobes
fn at_edge(q: vec2f, r: f32, id: u32, kind: u32) -> bool {
  if (kind != 2u || r < 5.0) { return false; }
  return length(q) > r * (0.66 + 0.34 * abs(sin(atan2(q.y, q.x) * (2.5 + f32(id % 3u) * 0.5) + f32(id & 1023u))));
}
