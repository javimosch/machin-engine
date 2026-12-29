#!/bin/sh
# journal: the example of engine/07_journal.src. usage: ./build-journal.sh [out]   (needs machin only)
set -e
cd "$(dirname "$0")"
machin encode engine/05_cli.src engine/06_util.src engine/07_journal.src tools/journal/50_main.src > journal.mfl
machin build journal.mfl -o "${1:-journal}"
