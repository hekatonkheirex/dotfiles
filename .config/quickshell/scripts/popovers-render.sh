#!/usr/bin/env bash
# Usage: popovers-render.sh [quickshell-root]   (env POPOVERS_RENDER_ROOT overrides it;
# KEEP_PNG=path keeps a copy of the render, even when the check fails)
# Renders the calendar page and the quick settings with fixed inputs
# under the nord palette in a scratch HOME (tests/popovers/shell.qml), fails on
# any QML error in the log, runs the interaction checks, and
# pixel-checks the quick-settings tiles and sliders. Boxes come from the GEOM log lines
# and the palette values from the COLOR log lines, so the checks follow the palette.
set -euo pipefail
root=$(realpath "${POPOVERS_RENDER_ROOT:-${1:-$(dirname "$0")/..}}")
real_home=$HOME
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.config/quickshell" "$home/cfg" "$home/.local/share" "$home/run"
chmod 700 "$home/run"
# qs runtime files stay out of /run/user; the compositor socket is linked in.
ln -s "${XDG_RUNTIME_DIR:?}/${WAYLAND_DISPLAY:?}" "$home/run/$WAYLAND_DISPLAY"
cp -r "$root/config" "$root/bar" "$home/cfg/"
cp "$root/tests/popovers/shell.qml" "$home/cfg/shell.qml"
# OpenMono and OpenMono Nerd come from the user font dir, linked into the scratch HOME.
ln -s "$real_home/.local/share/fonts" "$home/.local/share/fonts"
printf '{"colorSource":"fixed","colorPalette":"nord","colorVariant":"auto","themePreference":2}\n' \
  > "$home/.config/quickshell/settings.json"
HOME="$home" XDG_RUNTIME_DIR="$home/run" GOLDEN_OUT="$home/popovers.png" QS_NO_RELOAD_POPUP=1 \
  timeout 30 qs -p "$home/cfg/shell.qml" >"$home/qs.log" 2>&1 || true
[ -s "$home/popovers.png" ] || { echo "FAIL: no render"; tail -8 "$home/qs.log"; exit 1; }
[ -z "${KEEP_PNG:-}" ] || cp "$home/popovers.png" "$KEEP_PNG"
# Excluded: WARNs that fire in every scratch
# run (FileView op finished after drop, wayland text-input enable/disableSurface).
errpat='TypeError|ReferenceError|is not a type|is not installed|Cannot assign|Unable to assign|ERROR|Binding loop|Invalid property|Non-existent attached|Cannot anchor|WARN'
errs=$(grep -E "$errpat" "$home/qs.log" | grep -Ev 'got operation finished from dropped operation|QWaylandTextInputv3::(disableSurface|enableSurface)' | head -8 || true)
if [ -n "$errs" ]; then echo "FAIL: QML errors"; echo "$errs"; exit 1; fi
grep -q 'DONE popovers 0 fail' "$home/qs.log" || { grep -E 'PASS |FAIL |DONE' "$home/qs.log" || tail -20 "$home/qs.log"; exit 1; }
grep -E 'PASS ' "$home/qs.log" | sed 's/.*PASS /ok   /'
grep -o 'GEOM .*' "$home/qs.log" > "$home/geom.txt"
grep -o 'COLOR .*' "$home/qs.log" > "$home/colors.txt"
python3 -I - "$home/popovers.png" "$home/geom.txt" "$home/colors.txt" <<'PY'
import re, sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
assert im.size == (1800, 831), f"size {im.size}"
G = {}
for line in open(sys.argv[2]):
    _, name, x, y, w, h = line.split()
    G[name] = tuple(int(v) for v in (x, y, w, h))
C = {}
for line in open(sys.argv[3]):
    m = re.match(r"COLOR (\w+) #([0-9a-fA-F]{6})", line.strip())
    if m: C[m.group(1)] = tuple(int(m.group(2)[i:i + 2], 16) for i in (0, 2, 4))
SURF, CONT, HIGH = C["surface"], C["surfaceContainer"], C["surfaceContainerHighest"]
FGS, FGV, OUT = C["fgSurface"], C["fgSurfaceVariant"], C["outline"]
PRI, FGP = C["primary"], C["fgPrimary"]
def mix(a, b, t): return tuple(round(a[i] * t + b[i] * (1 - t)) for i in range(3))
def near(a, b, t=8): return all(abs(a[i] - b[i]) <= t for i in range(3))
def count(box, col, t=8):
    x0, y0, x1, y1 = box
    return sum(near(im.getpixel((x, y)), col, t) for x in range(x0, x1) for y in range(y0, y1))
def ink(box):
    x0, y0, x1, y1 = box
    return sum(not near(im.getpixel((x, y)), SURF, 3) for x in range(x0, x1) for y in range(y0, y1))
def area(box): return (box[2] - box[0]) * (box[3] - box[1])
def dp(n): return int(n * 1.5 + 0.5)
def patch(cx, cy, r=1): return (cx - r, cy - r, cx + r + 1, cy + r + 1)
def runs(y, x0, x1, pred):
    out, start = [], None
    for x in range(x0, x1 + 1):
        on = x < x1 and pred(im.getpixel((x, y)))
        if on and start is None: start = x
        if not on and start is not None: out.append((start, x - start)); start = None
    return out
checks = []
def check(name, n, lo, hi=None):
    ok = n >= lo and (hi is None or n <= hi)
    print(f"{'ok  ' if ok else 'FAIL'} {name}: {n} (want {lo}..{hi if hi is not None else 'inf'})")
    checks.append(ok)

# 1. Calendar: weather block first.
x, y, w, h = G["weatherBlock"]
check("weather block ink px", ink((x, y, x + w, y + h)), 150)
# Today's filled square, dimmed leading day, empty-state ink.
x, y, w, h = G["todayCell"]
check("today fill is primary px", count((x, y, x + w, y + h), PRI), 900)
x, y, w, h = G["dayCell0"]
dim = mix(OUT, SURF, 0.5)
box = (x, y, x + w, y + h)
check("leading day 27 ink px", ink(box), 30)
top = max((im.getpixel((i, j)) for i in range(box[0], box[2]) for j in range(box[1], box[3])), key=sum)
check("leading day 27 brightest px is outline at 0.5", int(near(top, dim, 8)), 1, 1)
check("leading day 27 full outline px", count(box, OUT, 6), 0, 3)
x, y, w, h = G["taskList"]
check("empty task list ink px", ink((x, y, x + w, y + h)), 40)

# 2. Quick settings: a checked tile is accent-filled, an unchecked one is a flat container,
# and the volume bar is a flat track filled from the left (60 %).
x, y, w, h = G["tile_wifi"]
check("checked tile fill is primary px", count((x, y, x + w, y + h), PRI, 6), int(0.5 * w * h))
x, y, w, h = G["tile_vpn"]
check("unchecked tile fill is surfaceContainer px", count((x, y, x + w, y + h), CONT, 6), int(0.5 * w * h))
x, y, w, h = G["track_volume"]
cy = y + h // 2
check("volume track 30 % is fill (primary)", count(patch(x + 3 * w // 10, cy), PRI), 9, 9)
check("volume track 90 % is empty (highest)", count(patch(x + 9 * w // 10, cy), HIGH), 9, 9)
x, y, w, h = G["tile_wifi"]
x2, y2, w2, h2 = G["tile_vpn"]
check("tiles sit side by side on one row", abs(y - y2), 0, 1)
check("tiles are even halves", abs(w - w2), 0, 1)

if not all(checks):
    print(f"FAIL: {checks.count(False)} of {len(checks)} checks")
    sys.exit(1)
print("popovers render: ok")
PY
