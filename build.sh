#!/bin/sh
# eng-read: machin reader of decor plans (software renderer). needs machin >= 0.153
set -e
cd "$(dirname "$0")"
machin encode src/*.src > eng-read.mfl
machin build eng-read.mfl -o "${1:-eng-read}"
