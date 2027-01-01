/* vn() of games/planet/planet.src for a page: the eight corners four at a time (wasm's 128-bit vectors). The same numbers to the last bit: whole
   numbers are only ever used modulo 2^31, and the fractions go through the same steps in the same order (tests/planet-web.sh compares pictures).
   Two thirds of the time a world or a brick takes is spent here. build-planet-web.py puts it in the place of machin's own. */
#include <wasm_simd128.h>
static inline v128_t pv_mix(v128_t v) {
    const v128_t m = wasm_i32x4_const_splat(2147483647);
    v = wasm_v128_and(wasm_i32x4_add(v, wasm_i32x4_const_splat(1013904223)), m);
    v = wasm_v128_and(wasm_i32x4_mul(wasm_v128_xor(v, wasm_u32x4_shr(v, 15)), wasm_i32x4_const_splat(1597334677)), m);
    v = wasm_v128_and(wasm_i32x4_mul(wasm_v128_xor(v, wasm_u32x4_shr(v, 13)), wasm_i32x4_const_splat(1274126177)), m);
    return wasm_v128_and(wasm_v128_xor(v, wasm_u32x4_shr(v, 16)), wasm_i32x4_const_splat(16777215));
}
static inline v128_t pv_num(v128_t v) { return wasm_f64x2_sub(wasm_f64x2_mul(wasm_f64x2_convert_low_i32x4(v), wasm_f64x2_const_splat(1.0 / 8388608.0)), wasm_f64x2_const_splat(1.0)); }
static inline v128_t pv_to(v128_t a, v128_t b, v128_t t) { return wasm_f64x2_add(a, wasm_f64x2_mul(wasm_f64x2_sub(b, a), t)); }
static inline double pv_vn(double x, double y, double z) {
    double fx = __builtin_floor(x), fy = __builtin_floor(y), fz = __builtin_floor(z), tx = x - fx, ty = y - fy, tz = z - fz;
    double sx = tx * tx * (3.0 - 2.0 * tx), sy = ty * ty * (3.0 - 2.0 * ty), sz = tz * tz * (3.0 - 2.0 * tz);
    unsigned a = (unsigned)(long long)fx * 374761393u, b = (unsigned)(long long)fy * 668265263u, c = (unsigned)(long long)fz * 1274126177u;
    /* a b c d of vn(): the left ends of its four edges, then the right ends */
    v128_t l = wasm_i32x4_add(wasm_i32x4_splat((int)(a + b + c)), wasm_i32x4_const(0, 668265263, 1274126177, 1942391440));
    v128_t p = pv_mix(l), q = pv_mix(wasm_i32x4_add(l, wasm_i32x4_const_splat(374761393))), t = wasm_f64x2_splat(sx);
    v128_t ab = pv_to(pv_num(p), pv_num(q), t), cd = pv_to(pv_num(wasm_i64x2_shuffle(p, p, 1, 1)), pv_num(wasm_i64x2_shuffle(q, q, 1, 1)), t);
    v128_t e = pv_to(wasm_i64x2_shuffle(ab, cd, 0, 2), wasm_i64x2_shuffle(ab, cd, 1, 3), wasm_f64x2_splat(sy));
    double u = wasm_f64x2_extract_lane(e, 0), w = wasm_f64x2_extract_lane(e, 1);
    return u + (w - u) * sz;
}
