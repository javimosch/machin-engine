layout(location = 0) out vec3 d;
void main() { vec2 c = vec2(gl_VertexIndex == 1 ? 3.0 : -1.0, gl_VertexIndex == 2 ? 3.0 : -1.0); gl_Position = vec4(c, 1.0, 1.0); d = r2.xyz + r0.xyz * c.x - r1.xyz * c.y; }
