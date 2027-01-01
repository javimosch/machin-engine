layout(location = 0) in vec3 l;
void main() { if (l.z > 0.2 && l.z < 0.5 && !leaf(l, 0.1)) discard; }
