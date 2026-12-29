#version 450
// one triangle over the whole picture; q is -1..1 both ways, y up
layout(location = 0) out vec2 q;
void main() {
    vec2 p = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2) * 2.0 - 1.0;
    gl_Position = vec4(p, 0.0, 1.0);
    q = vec2(p.x, -p.y);
}
