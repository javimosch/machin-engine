layout(location = 0) in vec4 a; layout(location = 1) in vec4 b; layout(location = 2) in vec4 c;
// stands where the three rows say; tint.w: 1 = the sharp shadow map, 2 and more = small stones that sink away at that distance
void where(out vec3 p) { vec4 l = vec4(a.xyz * sc, 1.0); p = vec3(dot(r0, l), dot(r1, l), dot(r2, l)); if (tint.w > 1.5) p.y -= 0.16 * smoothstep(0.7, 1.0, distance(p, eye.xyz) / tint.w); }
#ifdef DEEP
void main() { vec3 p; where(p); gl_Position = (tint.w > 0.5 ? lvn : lvp) * vec4(p, 1.0); }
#else
layout(location = 0) out vec3 p; layout(location = 1) out vec3 n; layout(location = 2) out vec4 col; layout(location = 3) out vec3 own; layout(location = 4) out vec3 ownn;
void main() { where(p); n = vec3(dot(r0.xyz, b.xyz), dot(r1.xyz, b.xyz), dot(r2.xyz, b.xyz)); col = c; own = a.xyz * sc * length(r1.xyz); ownn = b.xyz; gl_Position = clip(p); }
#endif
