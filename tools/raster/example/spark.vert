#version 450
layout(std140, set = 0, binding = 0) uniform U_ { mat4 vp; vec3 cr; vec3 cu; };
layout(location = 0) in vec4 at; layout(location = 1) in vec4 col;      // a row: place and size; colour and how thick
layout(location = 0) out vec2 q; layout(location = 1) flat out vec4 c_;
void main() { q = vec2(gl_VertexIndex & 1, gl_VertexIndex >> 1) * 2.0 - 1.0; c_ = col; vec4 c = vp * vec4(at.xyz + (cr * q.x + cu * q.y) * at.w, 1.0); c.z = (c.z + c.w) * 0.5; c.y = -c.y; gl_Position = c; }
