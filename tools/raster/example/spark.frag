#version 450
layout(location = 0) in vec2 q; layout(location = 1) flat in vec4 c_; layout(location = 0) out vec4 o;
void main() { float a = c_.a * smoothstep(1.0, 0.2, length(q)); if (a < 0.004) discard; o = vec4(c_.rgb * a, a); }
