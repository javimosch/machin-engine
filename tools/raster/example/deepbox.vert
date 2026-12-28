#version 450
layout(std140, set = 0, binding = 0) uniform U_ { mat4 vp; mat4 lvp; vec3 sun; float sc; };
layout(location = 0) in vec4 at; layout(location = 1) in vec4 sz;      // a row: place of the foot, height; width, depth, shade, spare
const vec3 K[6] = vec3[](vec3(1, 0, 0), vec3(-1, 0, 0), vec3(0, 1, 0), vec3(0, -1, 0), vec3(0, 0, 1), vec3(0, 0, -1));
vec3 corner(out vec3 n) { int f = gl_VertexIndex / 6, i = gl_VertexIndex % 6; vec2 q = vec2((i == 1 || i == 2 || i == 4) ? 1.0 : -1.0, (i == 2 || i == 4 || i == 5) ? 1.0 : -1.0); n = K[f]; vec3 a = abs(n.y) > 0.5 ? vec3(1, 0, 0) : vec3(0, 1, 0), b = cross(n, a); vec3 c = n + a * q.x + b * q.y; return at.xyz + vec3(c.x * sz.x * 0.5, (c.y * 0.5 + 0.5) * at.w, c.z * sz.y * 0.5); }
void main() { vec3 n; gl_Position = lvp * vec4(corner(n), 1.0); }
