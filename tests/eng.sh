#!/bin/sh
# tests/eng.sh PATH-TO-eng : the loop tool against a throwaway game
E=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; export HOME=$T/home; mkdir -p $T/g/games/demo $T/home
fail(){ echo "eng: $1"; exit 1; }
cat > $T/g/games/demo/game.json <<'J'
{"name":"demo","root":"../..","needs":["sh"],"loops":[
 {"name":"ok","steps":[{"name":"one","run":"echo a > out.txt"},{"name":"two","run":"echo b >> out.txt # trailing comment"}]},
 {"name":"bad","steps":[{"name":"boom","run":"echo why-it-broke; exit 3"},{"name":"never","run":"touch never"}]},
 {"name":"pc","env":["ENG_TEST_PC"],"steps":[{"name":"push","run":"echo to $ENG_TEST_PC > pushed"}]}]}
J
cd $T/g
o=$($E loop ok 2>/dev/null) && [ "$(cat out.txt)" = "$(printf 'a\nb')" ] && echo "$o" | grep -q '"name":"two","seconds":' || fail "loop: $o"
o=$($E loop bad 2>/dev/null); [ $? -eq 90 ] && [ ! -e never ] && echo "$o" | grep -q why-it-broke || fail "failed step: $o"
o=$($E loop pc 2>/dev/null); [ $? -eq 82 ] && [ ! -e pushed ] || fail "missing env: $o"
o=$(ENG_TEST_PC=box $E loop pc 2>/dev/null) && grep -q 'to box' pushed || fail "env: $o"
rm out.txt; o=$($E loop ok --dry-run) && [ ! -e out.txt ] || fail "dry run: $o"
$E doctor >/dev/null || fail doctor
$E loop nope >/dev/null; [ $? -eq 85 ] || fail "unknown loop"
$E loop ok --manifest /nonexistent >/dev/null; [ $? -eq 92 ] || fail "missing manifest"
echo '{"name":"x","loops":[{"name":"a","steps":[]}]}' > $T/bad.json; $E loops --manifest $T/bad.json >/dev/null; [ $? -eq 85 ] || fail "bad manifest"
$E loop >/dev/null; [ $? -eq 82 ] || fail "missing name"
$E bogus >/dev/null; [ $? -eq 80 ] || fail "unknown command"
# serving: nothing there, then a server that always gzips
cat > $T/srv.py <<'P'
import gzip,http.server,sys
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        b=gzip.compress(b"hello"*50); s.send_response(200); s.send_header("content-encoding","gzip"); s.send_header("content-length",str(len(b))); s.end_headers(); s.wfile.write(b)
    def log_message(s,*a): pass
h=http.server.HTTPServer(("127.0.0.1",0),H); open(sys.argv[1],"w").write(str(h.server_port)); h.serve_forever()
P
python3 -I $T/srv.py $T/port & SP=$!; n=0; while [ ! -s $T/port ] && [ $n -lt 50 ]; do sleep 0.1; n=$((n+1)); done
printf '{"name":"s","loops":[{"name":"p","url":"http://127.0.0.1:%s/","serve":"x","steps":[{"name":"a","run":"true"}]}]}' $(cat $T/port) > $T/s.json
o=$($E loop p --manifest $T/s.json 2>/dev/null); kill $SP; echo "$o" | grep -q '"serving":true' || fail "serving with a gzip server: $o"
o=$($E loop p --manifest $T/s.json 2>/dev/null); echo "$o" | grep -q '"serving":false,"serve_with":"x"' || fail "not serving: $o"
