#version 450
layout(std140, set = 0, binding = 0) uniform U_ { mat4 vp; mat4 lvp; vec3 sun; float sc; };
layout(set = 0, binding = 3) uniform sampler2DShadow shade;
vec3 lit(vec3 base, vec3 n, vec3 p) { vec4 l = lvp * vec4(p, 1.0); float s = texture(shade, vec3(l.xy * 0.5 + 0.5, l.z - 0.004)); vec3 c = base * (vec3(1.15, 1.02, 0.86) * max(dot(n, sun), 0.0) * s + vec3(0.30, 0.36, 0.46));
#ifdef LINEAR
    return c;                    // bloom: linear light out, the layer runs the curve
#else
    return pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2));
#endif
}
layout(set = 0, binding = 7) uniform sampler2DArray surf;
layout(location = 0) in vec3 p; layout(location = 0) out vec4 o;
void main() { float t = texture(surf, vec3(p.xz / 8.0, 0.0)).r; o = vec4(lit(vec3(0.42, 0.33, 0.22) * (0.6 + 0.8 * t), vec3(0, 1, 0), p), 1.0); }
