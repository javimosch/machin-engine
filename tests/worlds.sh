#!/bin/sh
# procedural worlds checks (games/planet/worlds.src): pinned frames of the four kinds, same picture on 1 and 6 threads and in a bounds-checked
# build, and a server whose sessions keep switching worlds without growing. usage: tests/worlds.sh [--print] (under a minute; needs python3)
#   --print shows the current hashes in the form of the PINS list (after a deliberate change of the pictures)
cd "$(dirname "$0")/.."
D=$(mktemp -d "${TMPDIR:-/tmp}/worlds.XXXXXX"); srv=; trap '[ -n "$srv" ] && kill $srv 2>/dev/null; rm -rf "$D"' EXIT; trap 'exit 1' TERM INT
CORE="engine/06_util.src engine/10_png.src engine/20_soft.src engine/104_font.src engine/splat/00_base.src engine/splat/10_pool.src engine/splat/20_draw.src engine/splat/30_trace.src"
P=games/planet
machin encode $CORE $P/planet.src $P/chart.src $P/cube.src $P/trees.src $P/worlds_hooks.src $P/worlds.src $P/rivers.src $P/real.src $P/earth.src $P/serve.src $P/cli.src > "$D/w.mfl" || exit 1
# ./planet is used as it is when it is newer than every source; the bounds-checked copy is always built
cp "$D/w.mfl" "$D/s.mfl"
if [ -x planet ] && [ -z "$(find $CORE $P/*.src -newer planet)" ]; then cp planet "$D/fast"
else (timeout 200 machin build "$D/w.mfl" -o "$D/f" > "$D/b1" 2>&1 && mv "$D/f" "$D/fast") & fi
timeout 200 machin build "$D/s.mfl" --safe -o "$D/safe" > "$D/b2" 2>&1 & sb=$!
i=0; while [ ! -x "$D/fast" ] && [ $i -lt 400 ]; do sleep 0.5; i=$((i+1)); done; sleep 0.5
[ -x "$D/fast" ] || { echo "FAIL build"; cat "$D"/b?; exit 1; }
ok()  { echo "ok   $1" >> "$D/log"; }
bad() { echo "FAIL $1" >> "$D/log"; }
PINS="earth-1-0-420=b3d2e16570a0cf72 earth-7-3-260=4214a8d8a2364325 dry-1-0-420=ae9f0099f7ba94d9 ice-1-0-420=c6baf8e863b920cb jungle-1-6-150=6cc91ed179027c4d earth-1-0-9000000=3807975360075213"
hash() { grep -o 'hash=[0-9a-f]*' "$1" | cut -d= -f2; }
shot() { pt=-9; [ "$6" = 9000000 ] && pt=-88; timeout 60 "$D/$1" orbit-view --threads $2 --world $3 --seed $4 --place $5 --alt $6 --pitch $pt -o "$D/$7.png" > "$D/$7" 2>&1; }
one() { # kind seed place height pinned-hash
  n="$1-$2-$3-$4"; shot fast 1 $1 $2 $3 $4 "$n-a"; shot fast 6 $1 $2 $3 $4 "$n-b"
  a=$(hash "$D/$n-a"); b=$(hash "$D/$n-b")
  [ -n "$a" ] && [ "$a" = "$b" ] && ok "$n: same picture on 1 and 6 threads" || bad "$n threads: $a / $b"
  [ "$a" = "$5" ] && ok "$n: pinned" || bad "$n: got $a, pinned $5"
  echo "$n=$a" >> "$D/now"
}
# (the bounds-checked copy is still compiling meanwhile)
w=; i=0; for p in $PINS; do i=$((i+1)); k=${p%%=*}; one $(echo $k | tr - ' ') ${p#*=} & w="$w $!"; [ $((i%3)) = 0 ] && { wait $w; w=; }; done; wait $w
[ "$1" = "--print" ] && { sort "$D/now"; exit 0; }
wait $sb; [ -x "$D/safe" ] || { bad "bounds-checked build"; cat "$D/b2"; }
# bounds-checked: an eye-level forest (every plant level, shadows, grass) and a coast
safe() { shot safe 3 $1 $2 $3 $4 s$1; shot fast 3 $1 $2 $3 $4 f$1; [ -n "$(hash "$D/s$1")" ] && [ "$(hash "$D/s$1")" = "$(hash "$D/f$1")" ] && ok "$1 eye level: bounds-checked run draws the same" || bad "$1 bounds-checked: $(tail -2 "$D/s$1")"; }
safe jungle 1 1 1.8 & safe earth 1 2 1.8 & wait
# rivers: water only falls, joins without a step, reaches the sea
for k in earth dry ice jungle; do (r=$("$D/$([ $k = earth ] && echo safe || echo fast)" world-check --world $k --seed 3 2>&1); case "$r" in *" mouths="[1-9]*" rises=0 steps=0") ok "$k rivers: $r" ;; *) bad "$k rivers: $r" ;; esac) & done; wait $!; sleep 0.1; wait
# two sessions of a server walk through ten worlds (more than the eight slots)
port=$((20000 + $$ % 20000))
"$D/fast" planet-serve --worlds 1 --port $port --threads 4 > "$D/srv" 2>&1 & srv=$!
timeout 60 python3 - $port $srv > "$D/mem" 2>&1 <<'PY'
import sys,time,urllib.request
port,pid=sys.argv[1:]
def rss(): return int([l for l in open('/proc/%s/status'%pid) if l.startswith('VmRSS')][0].split()[1])//1024
def f(s,kind,seed,**k):
    q=dict(s=s,kind=kind,seed=seed,fw=100,sd=0,up=0,yw=100,pt=0,run=1,fade=1,go=0,gnd=0); q.update(k)
    r=urllib.request.urlopen('http://127.0.0.1:%s/f?'%port+'&'.join('%s=%s'%x for x in q.items()),timeout=20); r.read(); return r.headers['X-Info']
for i in range(100):
    try: f('a',1,1); break
    except OSError: time.sleep(.1)
def lap():
    for w in range(10):
        for n in range(12): f('a',w%4+1,w+1,go=w%7+1 if n==0 else 0); f('b',1,1)
lap(); a=rss(); lap(); b=rss(); print('rss',a,b,f('a',2,2))
PY
kill $srv 2>/dev/null; srv=; set -- $(grep '^rss' "$D/mem")
[ -n "$3" ] && [ $(($3 - $2)) -lt 40 ] && ok "server: memory flat while two sessions switch between ten worlds ($2 MB -> $3 MB)" || bad "server memory: $(tail -3 "$D/mem")"
cat "$D/log"; f=$(grep -c '^FAIL' "$D/log"); echo "$(grep -c '^ok' "$D/log") passed, $f failed"; [ "$f" -eq 0 ]
