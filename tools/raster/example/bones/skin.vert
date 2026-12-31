#version 450
layout(std140, set = 0, binding = 0) uniform U_ { mat4 vp; mat4 lvp; vec3 sun; float sc;
#ifdef PART
    vec4 bone[48]; };            // sixteen bones among the program's own numbers
#else
}; layout(std140, set = 0, binding = 10) uniform B_ { vec4 bone[384]; };      // the word "bones": up to 128, three rows each
#endif
layout(location = 0) in vec4 a; layout(location = 1) in vec4 b; layout(location = 2) in vec4 c; layout(location = 3) in vec4 w; layout(location = 4) in uvec4 k;
invariant gl_Position;
#ifndef DEEP
layout(location = 0) out vec3 p; layout(location = 1) out vec3 n; layout(location = 2) out vec3 col;
#endif
void main() {
    vec4 r[3] = vec4[3](vec4(0.0), vec4(0.0), vec4(0.0));
    for (int i = 0; i < 4; i++) for (int j = 0; j < 3; j++) r[j] += bone[int(k[i]) * 3 + j] * w[i];
    vec4 l = vec4(a.xyz * sc, 1.0); vec3 q = vec3(dot(r[0], l), dot(r[1], l), dot(r[2], l));
#ifdef DEEP
    gl_Position = lvp * vec4(q, 1.0);
#else
    p = q; n = vec3(dot(r[0].xyz, b.xyz), dot(r[1].xyz, b.xyz), dot(r[2].xyz, b.xyz)); col = c.rgb;
    vec4 g = vp * vec4(q, 1.0); g.z = (g.z + g.w) * 0.5; g.y = -g.y; gl_Position = g;
#endif
}
