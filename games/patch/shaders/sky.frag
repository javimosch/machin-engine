layout(location = 0) in vec3 d; layout(location = 0) out vec4 o;
void main() { vec3 v = normalize(d); vec3 c = sky(v); float s = dot(v, sun.xyz); c += vec3(9.0, 6.4, 3.8) * smoothstep(0.99995, 0.99998, s); o = vec4(show(c) + (grain(gl_FragCoord.xy) - 0.5) / 255.0, 1.0); }
