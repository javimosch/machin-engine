#version 450
// d.w: 0 a letter (b: its place on the sheet; d.x weight, d.y softness), 1 a box (c.a left, d.x right), 2 a round box (b: width, height, radius, border)
layout(set = 0, binding = 6) uniform sampler2D font;
layout(location = 0) in vec2 q; layout(location = 1) flat in vec4 b_; layout(location = 2) flat in vec4 c_; layout(location = 3) flat in vec4 d_; layout(location = 0) out vec4 o;
void main() {
  float a;
  if (d_.w < 0.5) { vec2 uv = mix(b_.xy, b_.zw, q); float v = texture(font, uv).r, w = 0.5 * fwidth(uv.x) * 1024.0 * (128.0 / 9.0 / 255.0) + d_.y; a = c_.a * smoothstep(0.502 - d_.x - w, 0.502 - d_.x + w, v); }
  else if (d_.w < 1.5) a = mix(c_.a, d_.x, q.x);
  else { vec2 p = abs((q - 0.5) * b_.xy) - b_.xy * 0.5 + b_.z; float r = length(max(p, 0.0)) + min(max(p.x, p.y), 0.0) - b_.z; a = clamp(0.5 - r, 0.0, 1.0); if (b_.w > 0.0) a *= clamp(r + b_.w + 0.5, 0.0, 1.0); a *= c_.a; }
  o = vec4(c_.rgb * a, a);
}
