// the close ground from a small net (net/train.src): four reads of a learned picture. close_net() is written by `ground-net glsl`
layout(set = 0, binding = 11) uniform sampler2DArray skin;
void ground(vec2 uv, vec2 X, vec2 Y, vec4 w, float dust, float low, out vec3 c, out vec2 bend, out float s, out float open) {
    vec4 a, b, x[4]; for (int i = 0; i < 4; i++) x[i] = textureGrad(skin, vec3(uv, i), X, Y) * 4.0 - 2.0;
    close_net(x[0], x[1], x[2], x[3], w * 2.0 - 1.0, vec4(vec2(dust, low) * 2.0 - 1.0, 0.0, 0.0), a, b);
    c = max(a.rgb, 0.0) * 2.0; bend = clamp(vec2(a.w, b.x), -0.99, 0.99); s = b.y; open = clamp(b.z, 0.0, 1.0); }
