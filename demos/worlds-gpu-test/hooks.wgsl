// the fixed points of splats.wgsl: where a program puts its own code into the picture of the splats. It brings a file with functions of the same names
// (docs/WEBGPU-SPLATS.md, example.wgsl); each replaces the one here, the others stay. All functions of splats.wgsl are there for it: vn() noise, sun(),
// up0() the direction up at the eye, g(0) the eye's height over the sea, sst() a soft step; and own[0..127], the numbers of world.own.
// The ground or a mesh, before the light: change colour, side, shadow
fn at_ground(q: Point) -> Point { return q; }
// after the light, without the air: lit is the light that leaves it
fn at_light(q: Point, lit: vec3f) -> vec3f { return lit; }
// after air and clouds. far: metres, SKY (1e13) where nothing is
fn at_haze(c: vec3f, d: vec3f, far: f32) -> vec3f { return c; }
// the last touch, before the light becomes a colour of the screen. e: where in the picture, 0..1, from the upper left
fn at_last(c: vec3f, e: vec2f, d: vec3f) -> vec3f { return c; }
// in the first pass, so for every splat and not once a point: is this point outside of the splat? q: from its middle, r: its radius, in points. Having
// it makes large plants dearer: they are then cut out of triangles like the small ones
fn at_edge(q: vec2f, r: f32, id: u32, kind: u32) -> bool { return false; }
// the clouds of the planet: how much they cover, how light they are. tlim: how far one sees
fn clouds(d: vec3f, tlim: f32) -> vec2f {
  let ch = sph(d, 8000.0);
  if (ch.y < 0.0) { return vec2f(0.0); }
  let tc = select(ch.x, ch.y, g(0u) < 8000.0);
  if (tc <= 0.0 || tc >= tlim) { return vec2f(0.0); }
  let v = upat(d, tc);
  let w = v + vec3f(g(14u), g(15u), g(16u));
  let fo = tc * 0.003;
  var nz = vn(w * 9.0) * 0.55;
  if (fo < 150000.0) { nz += vn(w * 38.0 + vec3f(3.0, 0.0, -5.0)) * 0.28; }
  if (fo < 30000.0) { nz += vn(w * 160.0 + vec3f(0.0, 9.0, 0.0)) * 0.14; }
  if (fo < 6000.0) { nz += vn(w * 700.0 + vec3f(-4.0, 0.0, 2.0)) * 0.07; }
  nz += g(13u);
  let su = dot(v, sun());
  let s = 0.75 + 0.25 * saturate(su * 2.0) - nz * 0.25;
  return vec2f(sst(0.05, 0.50, nz) * 0.92, clamp(s, 0.25, 1.1) * (0.05 + 0.95 * sst(-0.10, 0.25, su)));
}
// clouds l before the colour c
fn over(c: vec3f, l: vec2f) -> vec3f { return c * (1.0 - l.x) + vec3f(l.y, l.y, l.y * 1.02) * l.x; }
