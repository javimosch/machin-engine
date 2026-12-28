#version 450
layout(set = 0, binding = 1) uniform sampler2D sky;
layout(location = 0) in vec3 d; layout(location = 0) out vec4 o;
void main() { vec3 n = normalize(d); vec2 uv = vec2(atan(n.x, n.z) / 6.2831853 + 0.5, sqrt(max(asin(n.y), 0.0) / 1.5707963)); o = vec4(textureLod(sky, uv, 0.0).rgb, 1.0); }
