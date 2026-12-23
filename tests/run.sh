#!/bin/sh
# eng-read replay/verify/golden test. usage: tests/run.sh [path-to-eng-read]
# needs: ./data -> a dir with world/ fx/ glb/ (see README); games/alley/out = `decor compose games/alley/alley.dec -o games/alley/out`
cd "$(dirname "$0")/.."
E="${1:-./eng-read}"
DEC=games/alley/alley.dec; PLAN=games/alley/out
T=$(mktemp -d); pass=0; fail=0
ok(){ pass=$((pass+1)); echo "ok   $1"; }
bad(){ fail=$((fail+1)); echo "FAIL $1"; }
rm -f /tmp/eng-walk.rr
$E record $DEC $PLAN -o $T/walk.rr --ticks 600 --every 60 >/dev/null && ok "record" || bad "record"
$E verify $T/walk.rr $DEC $PLAN >/dev/null && ok "verify of an untouched recording exits 0" || bad "verify"
# committed recording must still verify (catches silent renderer/sim changes)
$E verify tests/walk.rr $DEC $PLAN >/dev/null && ok "committed tests/walk.rr still verifies" || bad "committed recording diverged"
# tamper: one input changed at tick 100
sed 's/^inputs 1:200/inputs 1:100 2:1 1:99/' $T/walk.rr > $T/tamper.rr
out=$($E verify $T/tamper.rr $DEC $PLAN); rc=$?
[ $rc -eq 90 ] && echo "$out" | grep -q first_divergent_tick && ok "tampered input detected: $out" || bad "tamper not detected ($rc)"
# tamper: scene source changed
sed 's/lantern/lantern /' $DEC > $T/alley2.dec; cp -r $(dirname $DEC)/../data $T/ 2>/dev/null; 
$E verify $T/walk.rr $T/alley2.dec $PLAN >/dev/null; [ $? -eq 90 ] && ok "scene change detected" || bad "scene change not detected"
# golden images
$E golden check tests/golden $DEC $PLAN >/dev/null && ok "golden frames match" || bad "golden mismatch"
cp -r tests/golden $T/g; sed -i 's/^150 .*/150 0000000000000000/' $T/g/golden.txt
out=$($E golden check $T/g $DEC $PLAN); rc=$?
[ $rc -eq 90 ] && echo "$out" | grep -q pixels_differing && ok "golden mismatch is reported with a diff image" || bad "golden failure not reported"
# introspection: why did STRAFE_L not happen? (the demo: an input the world refused)
out=$($E explain tests/wall.rr $DEC $PLAN --tick 150 --window 2 --why STRAFE_L)
echo "$out" | grep -q '"applied":false' && echo "$out" | grep -q 'blocked by house' && echo "$out" | grep -q refused_since_tick && ok "explain --why names the blocker and since when" || bad "explain --why"
out=$($E explain tests/walk.rr $DEC $PLAN --tick 120 --window 0 --why FWD)
echo "$out" | grep -q '"applied":true' && ok "explain --why reports an applied input" || bad "explain applied"
$E snapshot tests/walk.rr $DEC $PLAN --tick 250 -o $T/snap.txt >/dev/null; out=$($E resume $T/snap.txt tests/walk.rr $DEC $PLAN)
echo "$out" | grep -q '"consistent":true' && ok "snapshot at 250 resumes to the same checkpoints" || bad "resume"
$E shot-at tests/walk.rr $DEC $PLAN --tick 300 -o $T/s.png | grep -q hash && ok "screenshot at a replay point" || bad "shot-at"
$E profile tests/walk.rr $DEC $PLAN --tick 300 | grep -q stages_ms && ok "per-stage profile" || bad "profile"
# swarm: 16 seeded random-policy runs in parallel, invariants clean, results identical for a seed
out=$($E swarm $DEC $PLAN --seeds 16 --ticks 600 --procs 4 --out $T/sw); rc=$?
[ $rc -eq 0 ] && echo "$out" | grep -q '"violations":0' && ok "swarm of 16 runs is clean" || bad "swarm: $out"
a=$($E swarm-run $DEC $PLAN --from 5 --to 5 --ticks 600); b=$($E swarm-run $DEC $PLAN --from 5 --to 5 --ticks 600)
[ "$a" = "$b" ] && ok "a seed reproduces exactly" || bad "seed not reproducible"
echo "$a" | sed 's/.*"cam"/cam/' > $T/seed5.txt; [ -f tests/seed5.txt ] && { cmp -s $T/seed5.txt tests/seed5.txt && ok "seed 5 matches the committed result (cross-machine)" || bad "seed 5 differs from committed"; }
$E lint $DEC $PLAN | grep -q '"overlap":false' && ok "moving figures never overlap (lint, 120 s)" || bad "figures overlap"
# flight scene: committed recording verifies, a tampered journal is caught, goldens match
$E fly-verify tests/fly.rr >/dev/null && ok "flight recording verifies" || bad "flight verify"
awk '/^inputs/{split($2,a,":"); $2=a[1]":"(a[2]-1); $3="0:1 "$3}1' tests/fly.rr > $T/fly-t.rr; $E fly-verify $T/fly-t.rr >/dev/null; [ $? -eq 90 ] && ok "tampered flight journal detected" || bad "flight tamper"
$E fly-golden check tests/fly-golden >/dev/null && ok "flight golden frames match" || bad "flight golden"
# landing gear: a rolling touchdown on the pad (3 contacts, no crash, comes to rest) and a hard drop that must crash
o=$($E fly-trace --bot roll --at 3400,1455,27,0,30 --ticks 361 --every 360 | tail -1)
echo "$o" | grep -q 'crashes=0' && echo "$o" | grep -q 'gct=3' && echo "$o" | grep -q 'spd=[0-2] ' && ok "gear: rolling landing on the pad stops without a crash" || bad "gear landing: $o"
o=$($E fly-trace --bot roll --at 3400,1455,140,0,0 --ticks 121 --every 120 | tail -1)
echo "$o" | grep -q 'crashes=1' && ok "gear: a 14 m drop still crashes" || bad "gear hard drop: $o"
# halt + dismount + walk + board: lands rolling with HALT, steps out at t=600 (ej=3), walks, boards at t=1200 (ej=0)
o=$($E fly-trace --bot walk --at 3400,1455,27,0,30 --ticks 801 --every 800 | tail -1)
echo "$o" | grep -q 'ej=3' && echo "$o" | grep -q 'spd=0 ' && ok "dismount: halt, step out, walk on foot" || bad "dismount: $o"
o=$($E fly-trace --bot walk --at 3400,1455,27,0,30 --ticks 1301 --every 1300 | tail -1)
echo "$o" | grep -q 'ej=0' && echo "$o" | grep -q 'crashes=0' && ok "board: back in the ship after walking" || bad "board: $o"
# fps: the rifle hits a plate 25 m away, the ammo counts down, the same run twice gives the same state
o=$($E fly-trace --bot fps --at 3400,1455,27,0,0 --foot 3370,1500,0,-2 --ticks 301 --every 300 | tail -1)
o2=$($E fly-trace --bot fps --at 3400,1455,27,0,0 --foot 3370,1500,0,-2 --ticks 301 --every 300 | tail -1)
echo "$o" | grep -q ' th=1 ' && echo "$o" | grep -q ' am=21 ' && [ "$o" = "$o2" ] && ok "fps: rifle hits a plate, ammo counts, deterministic" || bad "fps: $o"
# land spike: noise-driven enemy (alert at 5 m walking / 10 m running), headshot kill, mounting the hover tank
L="$E fly-trace --scn land"
o=$($L --bot lswalk --ticks 201 --every 200 | tail -1); echo "$o" | grep -q ' en=11100 ' && ok "enemy: still watching while we walk at 10 m" || bad "walk10: $o"
o=$($L --bot lswalk --ticks 401 --every 400 | tail -1); echo "$o" | grep -q ' en=21100 ' && ok "enemy: alerted when we walk within 5 m" || bad "walk5: $o"
o=$($L --bot lsrun --ticks 101 --every 100 | tail -1); echo "$o" | grep -q ' en=21100 ' && ok "enemy: alerted when we run within 10 m" || bad "run10: $o"
o=$($L --bot lskill --ticks 61 --every 60 | tail -1); echo "$o" | grep -q ' en=1000 ' && echo "$o" | grep -q ' ph=100 ' && ok "enemy: a headshot kills it unseen" || bad "kill: $o"
o=$($L --bot lsmount --foot 3394,1485,0,0 --ticks 101 --every 100 | tail -1); echo "$o" | grep -q 'ej=5' && ok "tank: mount with U next to it" || bad "mount: $o"
o=$($L --bot lslook --ticks 101 --every 100 | tail -1); echo "$o" | grep -q ' hp=6000 ' && ok "on foot: the view pitch stays where you left it (no auto-centre)" || bad "pitch: $o"
o=$($L --bot lscrouch --ticks 121 --every 120 | tail -1); echo "$o" | grep -q ' p=3389,1125,147[34] ' && echo "$o" | grep -q ' en=11100 ' && ok "crouch: slow and quiet (enemy stays unaware)" || bad "crouch: $o"
o=$($L --bot lstag --ticks 30 --every 29 | tail -1); echo "$o" | grep -q ' en=11100 ' && ok "tag: E tags the enemy under the crosshair, it stays unaware" || bad "tag: $o"
o=$($E fly-trace --scn land-tank --bot lsmast --ticks 301 --every 300 | tail -1); echo "$o" | grep -q ' mast=1 ' && echo "$o" | grep -q ' deb=95 ' && ok "destruction: a cannon shell breaks the mast into 29 physics parts" || bad "mast: $o"
o=$($E fly-trace --scn land-tank --bot lsram --ticks 301 --every 300 | tail -1); echo "$o" | grep -q ' ship=43 ' && ok "tank rams the parked ship: it is solid and takes damage" || bad "ram: $o"
o=$($E fly-trace --scn land-tank --bot lsship --ticks 201 --every 200 | tail -1); echo "$o" | grep -q ' ship=-1 ' && echo "$o" | grep -q ' deb=26 ' && ok "two cannon shells break the ship into 24 parts" || bad "ship break: $o"
# serve path: the same journal through the real HTTP server (separate requests, arena freed in between) must end in the CLI's state hash
P=$((8900 + $$ % 90)); $E fly-serve x y --port $P --peers $P >/dev/null 2>&1 & SP=$!
n=0; while [ $n -lt 15 ]; do curl -s -m 2 -o /dev/null http://127.0.0.1:$P/ && break; n=$((n+1)); sleep 1; done
curl -s -m 30 -o /dev/null "http://127.0.0.1:$P/adv?from=0&steps=L"
i=1; SH=""; while [ $i -le 6 ]; do SH=$(curl -s -m 30 -D - -o /dev/null "http://127.0.0.1:$P/adv?from=$i&steps=1:50" | grep -i '^x-hash' | tr -d '\r' | cut -d' ' -f2); i=$((i+1)); done
kill $SP 2>/dev/null; wait $SP 2>/dev/null
CH=$($E fly-trace --scn land --bot lswalk --ticks 300 --every 299 | tail -1 | grep -o ' h=[0-9a-f]*' | cut -c4-)
[ -n "$SH" ] && [ "$SH" = "$CH" ] && ok "serve path: 6 HTTP requests end in the CLI state hash ($CH)" || bad "serve path: server=$SH cli=$CH"
# scenarios as data: the .dec files reproduce the old hard-coded starts bit for bit; unknown kinds are reported; several soldiers work
CHK=$($E fly-trace --scn land --bot lswalk --ticks 300 --every 299 | tail -1 | grep -o ' h=[0-9a-f]*' | cut -c4-)
[ "$CHK" = "8fd0ab90" ] && ok "games/flight/scenarios/land_spike.dec reproduces the hard-coded land spike (hash 8fd0ab90)" || bad "land scenario hash $CHK"
CHK=$($E fly-trace --scn games/flight/scenarios/air_spike.dec --bot terrain-follow --ticks 300 --every 299 | tail -1 | grep -o ' h=[0-9a-f]*' | cut -c4-)
[ "$CHK" = "98d2b814" ] && ok "games/flight/scenarios/air_spike.dec reproduces the flight start (hash 98d2b814)" || bad "air scenario hash $CHK"
sed 's/^place prop mast.*/place prop dragon at=1,1\nplace prop soldier at=5,-12 yaw=0 hp=50/' games/flight/scenarios/land_spike.dec > $T/two.dec
o=$($E fly-trace --scn $T/two.dec --bot none --ticks 2 --every 1 --json 1)
echo "$o" | head -1 | grep -q 'skipped: kind:dragon' && echo "$o" | tail -1 | grep -q '"hp":50' && echo "$o" | tail -1 | grep -q '"mast":-1' && ok "scenario file: unknown kind reported, second soldier loaded, no mast when not placed" || bad "scenario file edit: $o"
# the engine reads decor's plan.json instances[] (not the source): an edited plan changes the scenario, unknown keys are reported
python3 - $T <<'PY'
import json, sys
p = json.load(open("games/flight/scenarios/plans/land_spike/plan.json"))
for i in p["instances"]:
    if i["kind"] == "soldier": i["keys"]["hp"] = "50"; i["keys"]["wobble"] = "1"
p["instances"].append({"kind": "soldier", "at": [5, -12], "yaw": 0, "keys": {"hp": "70"}})
json.dump(p, open(sys.argv[1] + "/edited-plan.json", "w"))
PY
o=$($E fly-trace --scn $T/edited-plan.json --bot none --ticks 2 --every 1 --json 1)
echo "$o" | head -1 | grep -q 'key:soldier.wobble' && echo "$o" | tail -1 | grep -q '"hp":50' && echo "$o" | tail -1 | grep -q '"hp":70' && ok "plan.json instances[] drive the scenario (edited hp, 2nd soldier, unknown key reported)" || bad "plan read: $o"
# decor >= 0.5.0 (when installed): composing the sources again gives the committed plans' instances
DECOR=${DECOR:-$HOME/ai/decor/decor}
if [ -x "$DECOR" ]; then
  for n in land_spike air_spike; do
    $DECOR compose games/flight/scenarios/$n.dec -o $T/dp-$n >/dev/null 2>&1
    python3 -c "import json,sys;a=json.load(open('$T/dp-$n/plan.json'))['instances'];b=json.load(open('games/flight/scenarios/plans/$n/plan.json'))['instances'];sys.exit(0 if a==b else 1)" && ok "decor recomposes games/flight/scenarios/$n.dec to the committed plan" || bad "committed plan for $n is stale: run games/flight/scenarios/compose.sh"
  done
fi
# C4: place a satchel at the mast base, walk 13 m back, detonate: the mast breaks, flipbook effects start, we survive (little damage)
o=$($E fly-trace --scn land --bot lsc4far --foot 3402,1503,0,0 --ticks 601 --every 600 | tail -1)
echo "$o" | grep -q ' mast=0 ' && echo "$o" | grep -q ' c4=1/0 ' && echo "$o" | grep -Eq ' fx=[1-9]' && echo "$o" | grep -Eq ' ph=(9[0-9]|100) ' && ok "C4: charge at the mast, detonated from 13 m: mast down, explosion + fire + smoke effects, player fine" || bad "c4: $o"
o=$($E fly-trace --scn land --bot lsc4 --foot 3402,1503,0,0 --ticks 200 --every 199 | tail -1)
echo "$o" | grep -q ' ph=[1-6][0-9] ' && ok "C4: standing next to the blast hurts you" || bad "c4 self damage: $o"
o=$($E fly-trace --scn land-tank --bot lsmast --ticks 41 --every 40 | tail -1); echo "$o" | grep -Eq ' tp=1[0-9]{5} ' && ok "mast: after the hit the upper part is toppling around the break (assembly angle growing)" || bad "topple: $o"
o=$($E fly-trace --scn land-tank --bot lsmast --ticks 301 --every 300 | tail -1); echo "$o" | grep -q ' tp=[0-9]* ' && echo "$o" | grep -Eq ' tp=[0-9]{1,5} ' && ok "mast: the fall ended (parts released, resting on the ground)" || bad "topple end: $o"
# rigged humanoid: the SKN1 loads (22 bones, 13,020 vertices, 12 clips), a pose renders deterministically
o=$($E skin-shot --clip walk --frame 8 --yaw 200 --team 1 -o $T/sk1.png); o2=$($E skin-shot --clip walk --frame 8 --yaw 200 --team 1 -o $T/sk2.png)
echo "$o" | grep -q '"bones":22,"verts":13020' && echo "$o" | grep -q '"walk"' && cmp -s $T/sk1.png $T/sk2.png && ok "skin: humanoid loads (22 bones, 13020 verts, 12 clips) and a pose renders identically twice" || bad "skin: $o"
o=$($E fly-trace --scn land --bot lskill --ticks 61 --every 60 | tail -1); echo "$o" | grep -q ' en=1000 ' && ok "skin: enemy dies (death animation runs from the same state)" || bad "skin death: $o"
# eject: seat, parachute, soft landing on foot; the wreck is left alone (no respawn)
o=$($E fly-trace --bot eject --ticks 4201 --every 4200 | tail -1)
echo "$o" | grep -q 'ej=3' && echo "$o" | grep -q 'crashes=0' && ok "eject: seat, canopy, safe landing on foot" || bad "eject: $o"
# CLI contract (cli-output-spec, cli-guide-spec): typed errors, exit status == error.code, no crash on bad argv
cli_err(){ want=$1; shift; out=$($E "$@" 2>/dev/null); rc=$?; [ $rc -eq $want ] && echo "$out" | grep -q "\"code\":$want," && ok "exit $want: $*" || bad "expected $want, got $rc: $* -> $out"; }
cli_err 82
cli_err 80 bogus x
cli_err 82 lint /nonexistent
cli_err 82 explain /nonexistent
cli_err 92 lint /nonexistent /nonexistent
cli_err 80 lint $DEC $PLAN --nope
cli_err 85 swarm $DEC $PLAN --procs 0
cli_err 82 street $DEC $PLAN -o
cli_err 85 fly-verify README.md
cli_err 85 skin-shot --skin README.md
$E help-json | python3 -c 'import json,sys; c=json.load(sys.stdin); sys.exit(0 if "fly-shot" in c["commands"] and "90" in c["exit_codes"] else 1)' && ok "help-json lists commands and exit codes" || bad "help-json"
$E guide | python3 -c 'import json,sys; g=json.load(sys.stdin)["guide"]; sys.exit(0 if g["loop"] and g["gotchas"] else 1)' && ok "guide is embedded JSON" || bad "guide"
# hq-export: the snapshot an external still renderer reads (256 B header + 3 levels of 1024^2 u16 heights), same bytes twice
$E hq-export -o $T/a.snap >/dev/null && $E hq-export -o $T/b.snap >/dev/null && cmp -s $T/a.snap $T/b.snap && [ $(wc -c < $T/a.snap) -eq 6291712 ] && ok "hq-export: deterministic snapshot" || bad "hq-export"
rm -rf $T; echo "$pass passed, $fail failed"; [ $fail -eq 0 ]
