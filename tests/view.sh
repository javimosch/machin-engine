#!/bin/sh
# tests/view.sh: the camera of engine/09_view.src, without graphics
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "view: $1"; exit 1; }
cat > "$T/t.src" <<'M'
func near(a, b) (ok) { ok = a - b < 0.001 && b - a < 0.001 }
func want(ok, what) { if !ok { println("FAIL " + what) exit(1) } }
func main() {
    f, bad := vw_parse("# a path\nspeed 2\ntilt shift\nkey 0 0 1 0 170 0 1.4\nkey 2 4 1 0 -170 0.5 1.4\n\nkey 6 4 3 8 -90 0 1.0 5\n")
    want(len(bad) == 0 && len(f.keys) == 3 && f.by_shift && near(f.speed, 2.0) && near(vw_end(f), 6.0), "parse: " + bad)
    a := vw_at(f, 0.0)
    b := vw_at(f, 2.0)
    want(near(a.x, 0.0) && near(a.heading, 170.0) && near(b.x, 4.0) && near(b.heading, 190.0) && near(b.shift, 0.5), "through the keys, turning the short way")
    want(near(vw_at(f, 0.0 - 1.0).x, 0.0) && near(vw_at(f, 99.0).z, 8.0) && near(vw_at(f, 99.0).pitch, 5.0), "outside the path")
    want(vw_at(f, 0.02).x < 0.01 && vw_at(f, 5.98).z > 7.99, "starts and ends at rest")
    for _, t := range []string{"key 0 1 2", "key 1 0 0 0 0 0 1\nkey 1 0 0 0 0 0 1", "speed 0", "tilt up", "key 0 a 0 0 0 0 1", "jump"} {
        g, why := vw_parse(t)
        want(len(why) > 0 && len(g.keys) == 0, "refuse: " + t)
    }
    s := ViewCam{0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0}
    m := vw_move(f, s, 1, 0, 0, 0.0, 0.0, false, 0.5)
    want(near(m.z, 1.0) && near(m.x, 0.0), "ahead")
    n := vw_move(f, s, 0, 1, 1, 90.0, 10.0, true, 0.5)
    want(near(n.x, 0.0) && near(n.z, 0.0 - 4.0) && near(n.y, 4.0) && near(n.shift, 0.0 - 0.2) && near(n.pitch, 0.0), "right of the new heading, fast, looking up by shift")
    k, again := vw_parse(vw_line(m, 3.0))
    want(len(again) == 0 && near(k.keys[0].z, 1.0) && near(k.times[0], 3.0), "a kept camera reads back")
    r, u, fw := view_basis(s)
    want(near(r[0], 1.0) && near(u[1], 1.0) && near(fw[2], 1.0), "basis")
    println("ok")
}
M
machin encode engine/08_draw.src engine/09_view.src "$T/t.src" > "$T/t.mfl" && machin build "$T/t.mfl" -o "$T/t" || fail build
o=$("$T/t"); [ "$o" = ok ] || fail "$o"
echo ok
