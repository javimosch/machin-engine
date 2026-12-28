#version 450
layout(std140, set = 0, binding = 0) uniform U_ { mat4 vp; mat4 lvp; vec3 sun; float sc; };
vec4 clip(vec3 p) { vec4 c = vp * vec4(p, 1.0); c.z = (c.z + c.w) * 0.5; c.y = -c.y; return c; }
layout(location = 0) in vec4 a; layout(location = 1) in vec4 b; layout(location = 2) in vec4 c;
layout(location = 0) out vec3 p; layout(location = 1) out vec3 n; layout(location = 2) out vec3 col;
void main() { p = a.xyz * sc; n = b.xyz; col = c.rgb; gl_Position = clip(p); }
