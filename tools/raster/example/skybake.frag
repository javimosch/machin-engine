#version 450
layout(std140, set = 0, binding = 0) uniform U_ { vec3 sun; };
layout(location = 0) in vec2 uv; layout(location = 0) out vec4 o;
vec3 skyc(vec3 d) { float h = clamp(d.y, 0.0, 1.0); return mix(vec3(0.78, 0.74, 0.68), vec3(0.20, 0.38, 0.70), pow(h, 0.55)); }
#ifdef LINEAR
// with bloom the light is linear, and the sun is far brighter than white
#define SKY(c) pow(c, vec3(2.2))
#define SUN 12.0
#else
#define SKY(c) (c)
#define SUN 1.0
#endif
void main() { float a = (uv.x - 0.5) * 6.2831853, e = uv.y * uv.y * 1.5707963; vec3 d = vec3(sin(a) * cos(e), sin(e), cos(a) * cos(e)); o = vec4(SKY(skyc(d)) + SUN * vec3(1.0, 0.85, 0.6) * pow(max(dot(d, sun), 0.0), 600.0), 1.0); }
