#!/bin/sh
# journal: the example of engine/07_journal.src. usage: ./build-journal.sh [out]   (needs machin only)
set -e
case "$1" in      # an option is not an output name
  -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;;
esac
cd "$(dirname "$0")"
machin encode engine/05_cli.src engine/06_util.src engine/07_journal.src tools/journal/50_main.src > journal.mfl
machin build journal.mfl -o "${1:-journal}"
