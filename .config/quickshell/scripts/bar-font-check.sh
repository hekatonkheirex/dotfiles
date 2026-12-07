#!/usr/bin/env bash
# Checks that OpenMono and OpenMono Nerd resolve without fallback, and that
# the Nerd font covers every private-use codepoint in the shell's UI sources.
set -euo pipefail
root=$(realpath "${1:-$(dirname "$0")/..}")
python3 -I - "$root" <<'PY'
from pathlib import Path
import re
import subprocess
import sys

root = Path(sys.argv[1])
for name in ('OpenMono', 'OpenMono Nerd'):
    family, filename = subprocess.check_output(
        ['fc-match', '-f', '%{family}\n%{file}', name], text=True
    ).splitlines()
    if name not in family.split(','):
        sys.exit(f'{name} resolves to {family}')
charset = subprocess.check_output(['fc-query', '-f', '%{charset}', filename], text=True)
ranges = [tuple(int(h, 16) for h in part.split('-')) for part in charset.split()]
escapes = re.compile(r'\\u[0-9a-fA-F]{4}(?:\\u[dD][c-fC-F][0-9a-fA-F]{2})?|\\u\{[0-9a-fA-F]+\}')

def private(cp):
    return 0xe000 <= cp <= 0xf8ff or 0xf0000 <= cp <= 0xffffd or 0x100000 <= cp <= 0x10fffd

def unescape(match):
    s = match[0]
    if s.startswith(r'\u{'):
        return chr(int(s[3:-1], 16))
    return s.encode().decode('unicode_escape').encode('utf-16', 'surrogatepass').decode('utf-16', 'surrogatepass')

seen = set()
missing = []
for path in sorted([*(root / 'bar').rglob('*.qml'), root / 'config/TopBarModel.js']):
    codepoints = {ord(c) for c in escapes.sub(unescape, path.read_text()) if private(ord(c))}
    for cp in sorted(codepoints):
        if not any(r[0] <= cp <= r[-1] for r in ranges):
            missing.append(f'{path.relative_to(root)}: U+{cp:04X}')
    seen.update(codepoints)
if missing:
    sys.exit('OpenMono Nerd lacks:\n' + '\n'.join(missing))
if not seen:
    sys.exit('No UI glyphs found')
print(f'OpenMono and OpenMono Nerd resolve; {len(seen)} shell glyphs covered')
PY
