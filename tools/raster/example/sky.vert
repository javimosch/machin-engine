#version 450
layout(std140, set = 0, binding = 0) uniform U_ { vec3 cf; vec3 cr; vec3 cu; vec2 fov; };
layout(location = 0) out vec3 d;
void main() { vec2 q = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2) * 2.0 - 1.0; d = cf + cr * q.x * fov.x - cu * q.y * fov.y; gl_Position = vec4(q, 0.99999, 1.0); }
