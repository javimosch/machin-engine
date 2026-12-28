#!/bin/sh
# tests/phone.sh: the phone check. Run it after touching tools/phone. Needs node, a Chrome and flock; no graphics card
# (it draws in software, which proves the chain, not the figures).
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; unset ENG_PHONE_CONFIG
fail(){ echo "phone: $1"; exit 1; }
./build-eng.sh "$T/eng" >/dev/null 2>&1 || fail build
export ENG_HOME=$PWD HOME=$T
EX=tools/phone/example; P=$EX/places.mjs
err(){ want=$1; shift; o=$("$T/eng" phone "$@" 2>/dev/null); rc=$?; [ $rc -eq $want ] && echo "$o" | grep -q "\"code\":$want," || fail "expected $want, got $rc: $* -> $o"; }
err 82
err 82 $EX
err 80 $EX --places $P --nope
err 92 /nonexistent --places $P
err 92 $EX --places /nonexistent
err 82 $EX --places $P --limit 33
err 85 $EX --places $P --judge both
err 85 $EX --places $P --factor zero
err 85 $EX --places $P --only nowhere
echo '{"host":"x"}' > "$T/bad.json"; err 85 $EX --places $P --config "$T/bad.json"
echo '{"colour":1}' > "$T/key.json"; err 85 $EX --places $P --config "$T/key.json"
mkdir "$T/empty"; err 85 "$T/empty" --places $P
o=$("$T/eng" phone $EX --places $P --allow-software --factor 10 --limit 1) || fail "software run: $o"
echo "$o" | grep -q '"verdict":"not_judged"' && echo "$o" | grep -q '"place":"busy"' && echo "$o" | grep -q '"phone_card_ms":null' || fail "a software run must not judge or claim a phone figure: $o"
# runs queue: with the lock held, a run waits and then says busy
echo '{"lock":"'"$T"'/lock"}' > "$T/c.json"
flock "$T/lock" sleep 20 & H=$!; sleep 0.5
err 95 $EX --places $P --config "$T/c.json" --wait 1 --allow-software
kill $H 2>/dev/null
# a take command that fails means the machine is not ours
echo '{"take":"false","lock":"'"$T"'/lock2"}' > "$T/t.json"; err 95 $EX --places $P --config "$T/t.json" --allow-software
# verdicts, with a stand-in for the measuring machine: an 'ssh' that answers with canned figures
mkdir "$T/bin"; cat > "$T/bin/ssh" <<'S'
#!/bin/sh
case "$2" in *measure.mjs*) echo "RESULT $(cat "$FAKE")";; *) cat >/dev/null;; esac
S
chmod +x "$T/bin/ssh"; export PATH="$T/bin:$PATH" FAKE="$T/result.json"
row(){ echo '{"place":"'$1'","mode":"smallest","here_ms":3,"code_ms":0.1,"card_ms":'$2',"queued_ms":'$3'}'; }
result(){ echo '{"chip":"test","yard_before_ms":'$1',"yard_after_ms":'$2',"sync_ms":0.5,"rows":['"$(row calm 1 0.5),$(row busy 2 1)"'],"page_errors":[]}' > "$FAKE"; }
echo '{"host":"fake","dir":"/tmp/x","shell":"posix","factor":20,"lock":"'"$T"'/lock3","release":"touch '"$T"'/released"}' > "$T/r.json"
run(){ "$T/eng" phone $EX --places $P --config "$T/r.json" "$@" 2>/dev/null; }
result 1.28 1.28
o=$(run --limit 50) && echo "$o" | grep -q '"verdict":"fits"' && echo "$o" | grep -q '"phone_card_ms":40.2' || fail "fits: $o"
[ -e "$T/released" ] || fail "release did not run"
o=$(run --limit 30); [ $? -eq 90 ] && echo "$o" | grep -q '"over":\["busy"\]' && echo "$o" | grep -q '"code":90' || fail "too slow by the card column: $o"
o=$(run --limit 30 --judge queued) && echo "$o" | grep -q '"verdict":"fits"' || fail "the queued column should decide: $o"
o=$(run) && echo "$o" | grep -q '"verdict":"not_judged"' || fail "no limit, no verdict: $o"
rm "$T/released"; result 1.28 1.9
o=$(run --limit 50); [ $? -eq 105 ] && echo "$o" | grep -q yardstick_moved && [ -e "$T/released" ] || fail "a moved yardstick must refuse the run and still release: $o"
echo ok
