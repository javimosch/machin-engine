#version 450
#extension GL_GOOGLE_include_directive : require
// The window on an outdoor scene: the still's own look (outdoor.glsl), one ray a point, with shorter walks for
// shadows, clouds and grass, so that it is the same place at a rate one can fly at.
layout(location = 0) in vec2 q;
layout(location = 0) out vec4 colour;
layout(std140, set = 0, binding = 0) uniform U { vec3 eye, cf, cr, cu, fov; } u;     // fov: tx, ty, shift
#define SNAP 8
#define TEXB 9
#define COPIES             // trees and rocks stand as copies of a few shapes
#include "trace.glsl"
#define SHADOW_STEPS 48
#define CLOUD_STEPS 14
#define BLADE_CELLS 30
#define BLADE_REACH 0.8
#include "outdoor.glsl"

void main() {
    g_eye = u.eye;
    // the same dither at every point every frame: a still camera gives a still grain
    rng = pcg(uint(gl_FragCoord.x) + pcg(uint(gl_FragCoord.y)));
    vec3 rd = normalize(u.cf + u.cr * q.x * u.fov.x + u.cu * (q.y + u.fov.z) * u.fov.y);
    vec3 c = min(see(u.eye, rd, fwidth(q.x) * u.fov.x), vec3(20.0)) * F(15);
    c *= 1.0 - 0.07 * dot(q, q);
#ifdef LINEAR
    colour = vec4(c, 1.0);          // bloom: the layer blurs the linear light and runs the curve itself
#else
    colour = vec4(tonemap(c), 1.0);
#endif
}
