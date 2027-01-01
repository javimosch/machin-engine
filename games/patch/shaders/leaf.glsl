// what of a leaf card is there (plants.src): l.xy its place on the card, l.z its sort; `soft`: how much of the card one pixel covers
bool leaf(vec3 l, float soft) {
    vec2 q = l.xy * 2.0 - 1.0; float x = abs(q.x), more = clamp(soft * 5.0 - 0.28, 0.0, 0.6);      // from far the holes close, or a crown is all specks
    if (l.z > 0.40) return x < (1.0 - pow(l.y, 3.0)) * 0.98 && (x < 0.05 || fract(l.y * 22.0 - x * 2.2) < 0.60 + more * 0.5);
    if (l.z > 0.30) {                                         // a bough: twigs to both sides, needles on the twigs
        float w = (0.25 + 0.75 * l.y) * (1.0 - l.y * l.y * 0.85) * 1.15, t = l.y * 9.0 - x * 2.4, f = abs(fract(t) - 0.5);
        return x < w && (x < 0.03 || f < 0.07 + more * 0.5 || (f < 0.46 && fract(x * 24.0 + f * 5.0) < 0.50 + more * 0.6)); }
    if (dot(q, q) > 1.0) return false;
    vec2 c = l.xy * 8.0; c.x += 0.5 * mod(floor(c.y), 2.0); vec2 i = floor(c), f = fract(c) - 0.5; float h = fract(sin(dot(i, vec2(12.99, 78.23))) * 437.5), a = 6.2832 * h;
    f = vec2(cos(a) * f.x - sin(a) * f.y, sin(a) * f.x + cos(a) * f.y); return f.x * f.x * 3.0 + f.y * f.y * 8.0 < 0.80 * step(dot(q, q), 0.55 + 0.5 * h) + more * 3.0; }
