#!/bin/bash
# Gate test: ~/.config/gtk-3.0/gtk.css is a comment-only ownership pointer.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
css="$here/gtk.css"

[ -f "$css" ] || { echo "FAIL: missing $css"; exit 1; }

fail=0
check_absent() {
  if grep -qiE -- "$1" "$css"; then
    echo "FAIL: forbidden pattern present: $2"
    fail=1
  fi
}

check_absent '@define-color' '@define-color'
check_absent '#333333' '#333333'
check_absent '#0088ff' '#0088FF or #0088ff'
check_absent 'background' 'background declaration'

# Every non-empty line must be a single-line comment; no GTK rule may remain.
if grep -vE '^[[:space:]]*(/\*.*\*/)?[[:space:]]*$' "$css" | grep -q .; then
  echo "FAIL: non-comment content remains in $css"
  fail=1
fi

expected='/* OpenShell palette is owned by ~/.themes/OpenShell-{Light,Dark}/gtk-3.0/gtk.css. */'
grep -qxF -- "$expected" "$css" || {
  echo "FAIL: missing ownership comment"
  fail=1
}

[ "$fail" -eq 0 ] || exit 1
echo "PASS"
