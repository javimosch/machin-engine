layout(location = 0) in vec4 a; layout(location = 2) in vec4 c; layout(location = 3) in vec4 w; layout(location = 4) in uvec4 k;
invariant gl_Position;
void where(out vec3 p) { p = round(a.xyz * 32767.0) * off.w + off.xyz; }
#ifdef DEEP
void main() { vec3 p; where(p); gl_Position = (tint.w > 0.5 ? lvn : lvp) * vec4(p, 1.0); }
#else
layout(location = 0) out vec3 p; layout(location = 1) out vec2 s; layout(location = 2) out vec4 col; layout(location = 3) out vec4 part;
void main() { where(p); s = vec2(k.x * 256u + k.y, k.z * 256u + k.w) / 65535.0 * 2.0 - 1.0; col = vec4(lin(c.rgb), c.a * 255.0); part = w; gl_Position = clip(p); }
#endif
