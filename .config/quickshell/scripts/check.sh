#!/usr/bin/env bash
# Runs every gate: python tests, qmllint, glyph check, config-dump.
# Runs all groups, then exits nonzero if any group failed.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0
run() { printf '== %s\n' "$1"; shift; "$@" >/tmp/qs-check.out 2>&1 || { fail=1; tail -15 /tmp/qs-check.out; }; }
run pytest python3 -m pytest -q -p no:cacheprovider scripts/tests scripts/niri_config
run qmllint bash scripts/qmllint-gate.sh
run glyphs bash scripts/bar-font-check.sh
run config-dump bash scripts/config-dump.sh check
rm -f /tmp/qs-check.out
[ "$fail" = 0 ] && echo "ALL GATES PASS" || { echo "GATE FAILURES"; exit 1; }
