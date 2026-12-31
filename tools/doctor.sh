#!/bin/sh
# doctor: what this computer has and what it lacks to build the engine. usage: tools/doctor.sh
# Reads only, changes nothing. One line per check: ok / MISSING (nothing builds without it) / lacks (only the named part needs it) and how to fix it.
# Exit status: 0 the starter builds here, 92 something it needs is missing.
case "$1" in "") ;; -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; *) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;; esac
cd "$(dirname "$0")/.." || exit 110
WANT=0.153
miss=0; lack=0
ok(){ echo "ok       $1"; }
missing(){ miss=$((miss+1)); echo "MISSING  $1"; echo "         fix: $2"; }
lacks(){ lack=$((lack+1)); echo "lacks    $1"; echo "         fix: $2"; }
have(){ command -v "$1" >/dev/null 2>&1; }
T=$(mktemp -d) || exit 110; trap 'rm -rf "$T"' EXIT

# --- needed by everything
if have machin; then
  V=$(machin guide 2>/dev/null | sed -n 's/^ *"version": "\([0-9.]*\)".*/\1/p' | head -1)
  if [ -z "$V" ]; then missing "machin does not answer 'machin guide'" "install it again: https://github.com/javimosch/machin"
  elif echo "$V" | awk -F. -v w=$WANT '{split(w,q,"."); exit !($1>q[1] || ($1==q[1] && $2>=q[2]))}'; then ok "machin $V"
  else missing "machin $V is too old, $WANT or newer is needed" "curl -fsSL https://raw.githubusercontent.com/javimosch/machin/main/install.sh | sh"; fi
else
  if [ -x "$HOME/.local/bin/machin" ]; then missing "machin is installed but not on PATH" 'export PATH="$HOME/.local/bin:$PATH"'
  else missing "machin" 'curl -fsSL https://raw.githubusercontent.com/javimosch/machin/main/install.sh | sh; export PATH="$HOME/.local/bin:$PATH"'; fi
fi
CC=${CC:-cc}
printf '#include <stdio.h>\n#include <math.h>\nint main(int c,char**v){return (int)sin((double)(c-1));}\n' > "$T/a.c"
if ! have "$CC"; then missing "a C compiler ($CC)" "Debian, Ubuntu: sudo apt install build-essential"
elif "$CC" "$T/a.c" -o "$T/a" -lm -lpthread 2>"$T/e" && "$T/a"; then ok "C compiler: $("$CC" --version 2>/dev/null | head -1)"
else missing "a C compiler that works: $CC cannot build a small program: $(head -1 "$T/e")" "Debian, Ubuntu: sudo apt install build-essential"; fi

# --- memory: the compiler is what needs it
MB=""
if [ -r /proc/meminfo ]; then MB=$(awk '/^MemAvailable/{print int($2/1024)}' /proc/meminfo)
  # a container may allow less than the computer has
  for f in /sys/fs/cgroup/memory.max; do [ -r $f ] && L=$(cat $f) && [ "$L" != max ] && L=$((L/1048576 - $(cat /sys/fs/cgroup/memory.current)/1048576)) && [ "$L" -lt "$MB" ] && MB=$L; done
elif have sysctl; then MB=$(sysctl -n hw.memsize 2>/dev/null | awk '{print int($1/1048576/2)}'); fi
mem(){ # MB, what
  if [ -z "$MB" ]; then return; elif [ "$MB" -ge "$1" ]; then ok "memory for $2 (about $1 MB)"
  else lacks "memory for $2: about $1 MB at the peak, $MB MB are free" "close other programs, and run one build at a time"; fi; }
[ -n "$MB" ] || lacks "a way to read the free memory here" "check it yourself: starter 300 MB, eng-read 1900 MB, planet 4800 MB"
if [ -n "$MB" ] && [ "$MB" -lt 300 ]; then missing "memory: the starter needs about 300 MB, $MB MB are free" "close other programs"; else mem 300 "starter/build.sh"; fi

# --- parts of the engine
mem 1900 "build.sh (eng-read)"
mem 4800 "build-planet.sh"
hdr(){ printf '#include <%s>\n' "$1" > "$T/h.c"; "$CC" -E "$T/h.c" >/dev/null 2>&1; }
if have "$CC"; then
  hdr zlib.h && ok "zlib headers" || lacks "zlib headers: eng-read, planet" "Debian, Ubuntu: sudo apt install zlib1g-dev"
  hdr openssl/evp.h && ok "OpenSSL headers" || lacks "OpenSSL headers: eng-read" "Debian, Ubuntu: sudo apt install libssl-dev"
fi
JB=${JOLT_BUILD:-../jolt-build}
if [ -f "$JB/libJolt.a" ]; then ok "Jolt physics ($JB/libJolt.a)"
else
  for t in git cmake make c++; do have $t || lacks "$t: to build Jolt, for eng-read" "Debian, Ubuntu: sudo apt install build-essential cmake git"; done
  lacks "Jolt physics: eng-read, eng-sim" "sh jolt/build-jolt.sh      (once; or set JOLT_SRC and JOLT_BUILD)"
fi
have curl && ok "curl" || lacks "curl: the server checks of starter/test.sh and tests/run.sh" "Debian, Ubuntu: sudo apt install curl"
have python3 && ok "python3" || lacks "python3: some checks of tests/run.sh" "Debian, Ubuntu: sudo apt install python3"
have zig && ok "zig $(zig version 2>/dev/null)" || lacks "zig: web pages without a server, and Windows programs built on another system" "https://ziglang.org/download/, then put it on PATH"

echo
if [ $miss -gt 0 ]; then echo "not ready: $miss missing. Fix those first, then run this again."; exit 92; fi
echo "ready: cd starter && ./build.sh && ./starter serve"
[ $lack -eq 0 ] || echo "$lack optional thing(s) lacking, see above: only the parts named there need them."
