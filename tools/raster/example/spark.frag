#version 450
layout(location = 0) in vec2 q; layout(location = 1) flat in vec4 c_; layout(location = 0) out vec4 o;
void main() { float a = c_.a * smoothstep(1.0, 0.2, length(q)); if (a < 0.004) discard; 
#ifdef LINEAR
    o = vec4(pow(c_.rgb, vec3(2.2)) * 6.0 * a, a);       // a spark is a light: bloom picks it up
#else
    o = vec4(c_.rgb * a, a);
#endif
 }
