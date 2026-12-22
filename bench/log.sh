#!/bin/sh
# bench/log.sh N "task name" TOOL_CALLS FAILED_BUILDS  -- measures HEAD vs HEAD~1 and appends a row to bench/results.tsv
cd "$(dirname "$0")/.."
n=$1; name=$2; calls=$3; fails=$4
git diff HEAD~1 HEAD -U0 -- src alley/gen_alley.py > /tmp/claude-0/diff.txt
ns=$(git diff HEAD~1 HEAD --numstat -- src alley/gen_alley.py tests/run.sh | awk '{a+=$1; d+=$2} END{print a"+/"d"-"}')
tok=$(/root/ai/mg-agent/bench-venv/bin/python -c "
import tiktoken,sys
e=tiktoken.get_encoding('o200k_base')
add=[l[1:] for l in open('/tmp/claude-0/diff.txt') if l.startswith('+') and not l.startswith('+++')]
print(len(e.encode(''.join(add))))")
[ -f bench/results.tsv ] || printf 'task\tname\tlines\tedit_tokens_o200k\ttool_calls\tfailed_builds\n' > bench/results.tsv
printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$n" "$name" "$ns" "$tok" "$calls" "$fails" >> bench/results.tsv
tail -1 bench/results.tsv
