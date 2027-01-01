#!/bin/sh
# procedural worlds checks (games/planet/worlds.src): pinned frames of the four kinds, same picture on 1 and 6 threads and in a bounds-checked
# build, and a server whose sessions keep switching worlds without growing. usage: tests/worlds.sh [--print] (about two minutes, 8 GB of memory; needs python3)
#   --print shows the current hashes in the form of the PINS list (after a deliberate change of the pictures)
cd "$(dirname "$0")/.."
D=$(mktemp -d "${TMPDIR:-/tmp}/worlds.XXXXXX"); srv=; trap '[ -n "$srv" ] && kill $srv 2>/dev/null; rm -rf "$D"' EXIT; trap 'exit 1' TERM INT
CORE="engine/06_util.src engine/10_png.src engine/20_soft.src engine/104_font.src engine/splat/00_base.src engine/splat/10_pool.src engine/splat/20_draw.src engine/splat/30_trace.src"
P=games/planet
machin encode $CORE $P/planet.src $P/chart.src $P/cube.src $P/trees.src $P/sun.src $P/worlds_hooks.src $P/worlds.src $P/rivers.src $P/walk.src $P/real.src $P/earth.src $P/seats.src $P/serve.src $P/patch.src $P/cli.src > "$D/w.mfl" || exit 1
ok()  { echo "ok   $1" >> "$D/log"; }
bad() { echo "FAIL $1" >> "$D/log"; }
# two files with a global of the same name share it without a word from the compiler, and the shorter array is written past its end
twice=$(cat $CORE $P/*.src engine/splatgl/*.src engine/winapp/*.src | grep -o '^var [A-Za-z0-9_]*' | sort | uniq -d | tr '\n' ' ')
[ -z "$twice" ] && ok "every global has one home" || bad "globals declared twice: $twice"
# ./planet is used as it is when it is newer than every source; the bounds-checked copy is always built
cp "$D/w.mfl" "$D/s.mfl"
if [ -x planet ] && [ -z "$(find $CORE $P/*.src -newer planet)" ]; then cp planet "$D/fast"
else timeout 200 machin build "$D/w.mfl" -o "$D/fast" > "$D/b1" 2>&1; fi
[ -x "$D/fast" ] || { echo "FAIL build"; cat "$D/b1"; exit 1; }
# one build at a time: each needs 5 to 6 GB of memory
timeout 200 machin build "$D/s.mfl" --safe -o "$D/safe" > "$D/b2" 2>&1 & sb=$!
PINS="earth-1-0-420=e2adfd5bdb5e7eb7 earth-7-3-260=daabd6082e5bda1b dry-1-0-420=1591bbe0f15aab8e ice-1-0-420=05b94b8df0f3b3e0 jungle-1-6-150=ce70172f451fc277 earth-1-0-9000000=9b4dfe0ecd014b9a"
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
# the sun: the hour a picture is taken at does not depend on how the sun got there
sun() { timeout 60 "$D/$1" orbit-view --threads 3 --world $2 --seed 1 --place $3 --alt $4 --pitch -9 --hour $5 $7 $8 -o "$D/$6.png" > "$D/$6" 2>&1; }
sun fast earth 0 420 17.6 u1 & sun fast earth 0 420 17.6 u2 --from-hour 9 & sun safe jungle 1 30 6.6 u3 --from-hour 23 & sun fast jungle 1 30 6.6 u4 & wait
[ -n "$(hash "$D/u1")" ] && [ "$(hash "$D/u1")" = "$(hash "$D/u2")" ] && ok "evening after a morning = evening" || bad "moved sun: $(hash "$D/u1") $(hash "$D/u2")"
[ -n "$(hash "$D/u3")" ] && [ "$(hash "$D/u3")" = "$(hash "$D/u4")" ] && ok "sunrise after a night, bounds-checked = sunrise" || bad "moved sun: $(tail -1 "$D/u3") $(hash "$D/u4")"
# the walker: every trunk that is drawn is solid, nobody ends inside one, water is waded and swum (eye 35 cm above it), 1.80 m again ashore
walk() { r=$(timeout 60 "$D/$1" walk-check --world $2 --seed 1 --threads 2 2>&1 | tail -1); case "$r" in
  "bark="[1-9]*" stray=0 touched="[1-9]*" inside=0 "*) [ "$(echo "$r" | grep -o 'in_water=35cm ashore=180cm' | wc -l)" = 3 ] && ok "$2 walker: $r" || bad "$2 walker, water: $r" ;; *) bad "$2 walker: $r" ;; esac; }
walk safe earth & walk fast jungle & walk fast ice & walk fast dry & wait
ldd "$D/fast" 2>/dev/null | grep -q crypto && bad "the program needs OpenSSL: it would not build for Windows" || ok "no OpenSSL in the program"
# a patch written as files (tests/patch.sh has the pinned one): a bounds-checked run on one thread writes the same, also where there is water
pat() { for b in safe fast; do t=1; [ $b = fast ] && t=5; timeout 60 "$D/$b" patch --world $1 --seed 2 --place $2 --size 128 --texture 256 --threads $t -o "$D/p$b$1" 2>&1 | cut -d' ' -f1-2 > "$D/pt$b$1"; done
  grep -q '^patch [0-9a-f]\{64\}$' "$D/ptsafe$1" && diff -r "$D/psafe$1" "$D/pfast$1" > /dev/null && ok "$1 patch: bounds-checked run writes the same" || bad "$1 patch: $(cat "$D/ptsafe$1" "$D/ptfast$1")"; }
pat dry 4 & pat earth 1 & wait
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
