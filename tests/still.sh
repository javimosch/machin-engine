#!/bin/sh
# tests/still.sh: the Vulkan still host. Run it after touching tools/still or engine/vk/still.h.
# Needs the Vulkan headers, glslangValidator and a device (a software driver such as llvmpipe will do).
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "still: $1"; exit 1; }
./build-still.sh example "$T/still" >/dev/null 2>&1 || fail "build"
S=$T/still; SPV=tools/still/example/terrain.spv
err(){ want=$1; shift; o=$("$S" "$@" 2>/dev/null); rc=$?; [ $rc -eq $want ] && echo "$o" | grep -q "\"code\":$want," || fail "expected $want, got $rc: $* -> $o"; }
"$S" help-json | grep -q '"render"' || fail "help-json"
"$S" guide | grep -q '"ok":true' || fail "guide"
head -c 512 /dev/zero > "$T/blank"; head -c 100 /dev/zero > "$T/short"
err 82
err 80 bogus
err 82 render "$T/blank"
err 92 render /nonexistent $SPV "$T/a.png"
err 92 render "$T/blank" /nonexistent "$T/a.png"
err 85 render "$T/short" $SPV "$T/a.png"
err 85 render "$T/blank" README.md "$T/a.png"
err 85 render "$T/blank" $SPV "$T/a.png" --size 64
err 85 render "$T/blank" $SPV "$T/a.png" --spp nine
err 82 render "$T/blank" $SPV "$T/a.png" --size
# a snapshot of flat ground seen from above the water: camera, sun and an empty height grid
python3 -I - "$T" <<'PY'
import struct, sys
n = 64
head = [0, 500, 0, 0, -0.3, 1.4, 0.3, 0.5, 0.8, 10, n, 1] + [0]*4 + [-192, -192, 6, 0]
head += [0]*(64 - len(head))
snap = struct.pack('<64f', *head) + bytes(n*n*2)
open(sys.argv[1] + '/snap', 'wb').write(snap)
a = struct.pack('<6f', 0, 500, 0, 0, -0.3, 1.4); b = struct.pack('<6f', 0, 500, 0, 0.6, 0.2, 1.4)
open(sys.argv[1] + '/frames', 'wb').write(a + b)
PY
o=$("$S" render "$T/snap" $SPV "$T/a.png" --size 160x90 --spp 1) || fail "render: $o"
"$S" render "$T/snap" $SPV "$T/b.png" --size 160x90 --spp 1 >/dev/null && cmp -s "$T/a.png" "$T/b.png" || fail "the same still twice differs"
o=$("$S" render "$T/snap" $SPV "$T/f" --size 160x90 --spp 1 --frames "$T/frames") && echo "$o" | grep -q '"frames":2' || fail "frames: $o"
cmp -s "$T/a.png" "$T/f0000.png" || fail "record 0 should draw the snapshot's own camera"
cmp -s "$T/a.png" "$T/f0001.png" && fail "record 1 moves the camera, the picture should change"
err 85 render "$T/snap" $SPV "$T/f" --frames "$T/frames" --first 5
err 85 render "$T/snap" $SPV "$T/a.png" --size 162x90 --post
# a long sequence must not grow: the peak of 40 frames stays near the peak of 2
python3 -I -c 'import sys; a=open(sys.argv[1],"rb").read(); open(sys.argv[2],"wb").write(a*20)' "$T/frames" "$T/frames40"
peak(){ "$S" render "$T/snap" $SPV "$T/m" --size 640x360 --spp 1 --frames "$1" | grep -o '"peak_ram_bytes":[0-9]*' | cut -d: -f2; }
p2=$(peak "$T/frames"); p40=$(peak "$T/frames40")
[ -n "$p2" ] && [ -n "$p40" ] && [ $((p40 - p2)) -lt 30000000 ] || fail "memory grows with the sequence: 2 frames $p2, 40 frames $p40"
echo ok
