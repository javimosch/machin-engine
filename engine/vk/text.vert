#version 450
// letters and boxes over the picture: one row each, in pixels from the top left
layout(std140, set = 0, binding = 0) uniform U_ { vec2 px; };
layout(location = 0) in vec4 a; layout(location = 1) in vec4 b; layout(location = 2) in vec4 c; layout(location = 3) in vec4 d;
layout(location = 0) out vec2 q; layout(location = 1) flat out vec4 b_; layout(location = 2) flat out vec4 c_; layout(location = 3) flat out vec4 d_;
void main() { q = vec2(gl_VertexIndex & 1, gl_VertexIndex >> 1); b_ = b; c_ = c; d_ = d; gl_Position = vec4((a.xy + a.zw * q) / px * 2.0 - 1.0, 0.0, 1.0); }
