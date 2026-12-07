#!/usr/bin/env bash
# Runs every gate: node wiring/model tests, python tests, qmllint, render checks.
# Runs all groups, then exits nonzero if any group failed. Render checks open scratch qs windows.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0
run() { printf '== %s\n' "$1"; shift; "$@" >/tmp/qs-check.out 2>&1 || { fail=1; tail -15 /tmp/qs-check.out; }; }
for t in $(find tests -name '*.test.mjs' -o -name test.mjs | sort); do run "$t" node "$t"; done
run pytest python3 -m pytest -q -p no:cacheprovider scripts/tests scripts/niri_config
run qmllint bash scripts/qmllint-gate.sh
run glyphs bash scripts/bar-font-check.sh
for s in controls-render controls-behavior popovers-render top-bar-render powermenu-render \
         networks-render toast-render tag-strip-render settings-render; do
  run "$s" bash "scripts/$s.sh"
done
run config-dump bash scripts/config-dump.sh check
rm -f /tmp/qs-check.out
[ "$fail" = 0 ] && echo "ALL GATES PASS" || { echo "GATE FAILURES"; exit 1; }
