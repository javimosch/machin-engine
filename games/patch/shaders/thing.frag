layout(location = 0) in vec3 p; layout(location = 1) in vec3 n; layout(location = 2) in vec4 col; layout(location = 3) in vec3 own; layout(location = 4) in vec3 ownn; layout(location = 0) out vec4 o;
void main() {
    vec3 g = normalize(n), c, e = g; float rough = 0.92, open = 1.0;
    if (col.a > 0.5) {                                        // wood, grey and split along its length; or a cactus (tint.x < 0)
        float f = fract(col.g * 7.0) - 0.5, q = textureLod(surf, vec3(col.g * 1.0, dot(own, vec3(0.3, 1.0, 0.2)) * 0.12, 1), 2.0).a;
        c = tint.x < 0.0 ? vec3(0.10, 0.14, 0.055) * (0.75 + 0.5 * abs(f * 2.0)) : mix(vec3(0.17, 0.115, 0.075), vec3(0.37, 0.30, 0.225), col.r) * (0.55 + 0.9 * q);
        open = 0.85;
    } else {                                                  // stone: the rock tile along three axes of its own
        vec3 b = pow(abs(ownn), vec3(4.0)); b /= b.x + b.y + b.z; vec3 s = vec3(0.0), m = vec3(0.0); vec4 q; vec2 k; const float z = 0.42;
        q = texture(surf, vec3(own.zy * vec2(z, -z), 1)); s += lin(q.rgb) * b.x; k = texture(surf, vec3(own.zy * vec2(z, -z), 5)).xy * 2.0 - 1.0; m += vec3(0.0, k.y, k.x) * b.x;
        q = texture(surf, vec3(own.xz * z, 1)); s += lin(q.rgb) * b.y; k = texture(surf, vec3(own.xz * z, 5)).xy * 2.0 - 1.0; m += vec3(k.x, 0.0, -k.y) * b.y;
        q = texture(surf, vec3(own.xy * vec2(z, -z), 1)); s += lin(q.rgb) * b.z; k = texture(surf, vec3(own.xy * vec2(z, -z), 5)).xy * 2.0 - 1.0; m += vec3(k.x, k.y, 0.0) * b.z;
        c = s * tint.rgb * (0.55 + 0.75 * col.r); e = normalize(g + m * 1.1);
        c = mix(c, vec3(0.50, 0.30, 0.155), 0.55 * smoothstep(0.55, 0.95, g.y)); }          // dust lies on top
    o = vec4(show(air(light(c, e, g, p, open, rough), p)), 1.0); }
