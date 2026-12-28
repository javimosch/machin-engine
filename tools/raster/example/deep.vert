#version 450
layout(std140, set = 0, binding = 0) uniform U_ { mat4 vp; mat4 lvp; vec3 sun; float sc; };
layout(location = 0) in vec4 a;
void main() { gl_Position = lvp * vec4(a.xyz * sc, 1.0); }
