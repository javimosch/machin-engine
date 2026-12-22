#!/bin/sh
# cold_diff.sh N BASE : tokens of lines added by a cold agent in ../cold/taskN relative to commit BASE (src + gen_alley.py)
cd "$(dirname "$0")/.."
n=$1; base=$2; T=$(mktemp -d); git archive $base src alley/gen_alley.py | tar x -C $T
for f in src/*.src alley/gen_alley.py; do diff -U0 $T/$f ../cold/task$n/$f; done | grep '^+[^+]' | sed 's/^+//' > $T/add.txt
/root/ai/mg-agent/bench-venv/bin/python -c "
import tiktoken
e=tiktoken.get_encoding('o200k_base'); t=open('$T/add.txt').read()
print('task$n', 'added_lines', t.count(chr(10)), 'edit_tokens', len(e.encode(t)))"
rm -rf $T
