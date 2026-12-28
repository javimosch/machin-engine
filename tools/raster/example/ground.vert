#version 450
layout(std140, set = 0, binding = 0) uniform U_ { mat4 vp; mat4 lvp; vec3 sun; float sc; };
vec4 clip(vec3 p) { vec4 c = vp * vec4(p, 1.0); c.z = (c.z + c.w) * 0.5; c.y = -c.y; return c; }
layout(location = 0) in vec2 g; layout(location = 0) out vec3 p;
void main() { p = vec3(g.x * 60.0, 0.0, g.y * 90.0 - 30.0); gl_Position = clip(p); }
