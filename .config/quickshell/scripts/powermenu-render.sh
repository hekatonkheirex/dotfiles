#!/usr/bin/env bash
# Usage: powermenu-render.sh [quickshell-root]   (env POWERMENU_RENDER_ROOT overrides it;
# KEEP_DIR=path keeps a copy of the renders, even when the check fails)
# Renders PowerMenuContent in a scratch HOME (tests/power-menu/shell.qml):
# unlocked, unlocked with reboot selected, locked at three prompt states, and
# the full lock surface (LockSurfaceContent) driven by typed keys. Fails on any
# QML error in the log, runs the hover, keyboard and mask checks in QML, and
# pixel-checks the panel, selected row, masked prompt and error status.
# The QML fixture logs palette colors and geometry.
set -euo pipefail
root=$(realpath "${POWERMENU_RENDER_ROOT:-${1:-$(dirname "$0")/..}}")
real_home=$HOME
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.config/quickshell" "$home/cfg" "$home/.local/share" "$home/run" "$home/out"
chmod 700 "$home/run"
# qs runtime files stay out of /run/user; the compositor socket is linked in.
ln -s "${XDG_RUNTIME_DIR:?}/${WAYLAND_DISPLAY:?}" "$home/run/$WAYLAND_DISPLAY"
cp -r "$root/config" "$root/bar" "$home/cfg/"
cp "$root/tests/power-menu/shell.qml" "$home/cfg/shell.qml"
ln -s "$real_home/.local/share/fonts" "$home/.local/share/fonts"
printf '{"colorSource":"fixed","colorPalette":"openshell","colorVariant":"auto","themePreference":2}\n' \
  > "$home/.config/quickshell/settings.json"
HOME="$home" XDG_RUNTIME_DIR="$home/run" RENDER_DIR="$home/out" QS_NO_RELOAD_POPUP=1 \
  timeout 40 qs -p "$home/cfg/shell.qml" >"$home/qs.log" 2>&1 || true
[ -z "${KEEP_DIR:-}" ] || { mkdir -p "$KEEP_DIR"; cp "$home"/out/*.png "$KEEP_DIR"/ 2>/dev/null || true; }
[ -s "$home/out/a.png" ] || { echo "FAIL: no render"; tail -8 "$home/qs.log"; exit 1; }
errpat='TypeError|ReferenceError|is not a type|is not installed|Cannot assign|Unable to assign|ERROR|Binding loop|Invalid property|Non-existent attached|Cannot anchor|WARN'
errs=$(grep -E "$errpat" "$home/qs.log" | grep -Ev 'got operation finished from dropped operation|QWaylandTextInputv3::(disableSurface|enableSurface)' | head -8 || true)
if [ -n "$errs" ]; then echo "FAIL: QML errors"; echo "$errs"; exit 1; fi
grep -E 'PASS ' "$home/qs.log" | sed 's/.*PASS /ok   /'
# QML-side failures are reported, then the pixel checks still run.
qml_ok=1
grep -q 'DONE powermenu 0 fail' "$home/qs.log" || { qml_ok=0; grep -E 'FAIL |DONE' "$home/qs.log" | sed 's/.*\(FAIL \|DONE\)/\1/' || tail -20 "$home/qs.log"; }
grep -o 'GEOM .*' "$home/qs.log" > "$home/geom.txt"
grep -o 'COLOR .*' "$home/qs.log" > "$home/colors.txt"
pix_ok=1
python3 -I - "$home/out" "$home/geom.txt" "$home/colors.txt" <<'PY' || pix_ok=0
import sys
from PIL import Image
out = sys.argv[1]
G = {}
for line in open(sys.argv[2]):
    _, img, name, x, y, w, h = line.split()
    G[(img, name)] = tuple(int(v) for v in (x, y, w, h))
def hx(s): return tuple(int(s[i:i+2], 16) for i in (1, 3, 5))
C = {}
for line in open(sys.argv[3]):
    _, name, value = line.split()
    C[name] = hx(value)
SURF, OUTV, SELECTION, ERROR = C["panelSurface"], C["outlineVariant"], C["selection"], C["error"]
BG = C["background"]
imgs = {}
def im(name):
    if name not in imgs:
        imgs[name] = Image.open(f"{out}/{name}.png").convert("RGB")
    return imgs[name]
def near(a, b, t=8): return all(abs(a[i] - b[i]) <= t for i in range(3))
def box(img, name):
    x, y, w, h = G[(img, name)]
    return (x, y, x + w, y + h)
def count(img, b, col, t=8):
    p = im(img)
    return sum(near(p.getpixel((x, y)), col, t) for x in range(b[0], b[2]) for y in range(b[1], b[3]))
def ink(img, b):
    p = im(img)
    return sum(not near(p.getpixel((x, y)), SURF, 3) for x in range(b[0], b[2]) for y in range(b[1], b[3]))
checks = []
def check(name, n, lo, hi=None):
    ok = n >= lo and (hi is None or n <= hi)
    print(f"{'ok  ' if ok else 'FAIL'} {name}: {n} (want {lo}..{hi if hi is not None else 'inf'})")
    checks.append(ok)

# (a) Flat panel: square corner, 1 px outline, surface inside.
x, y, w, h = G[("a", "menuPanel")]
check("a: panel corner is the outline", int(near(im("a").getpixel((x, y)), OUTV, 8)), 1, 1)
check("a: panel corner is not rounded", int(near(im("a").getpixel((x + 3, y + 3)), SURF, 3)), 1, 1)
# (b) Only the selected row carries the selection ink.
check("a: no row uses selection ink", count("a", box("a", "button_reboot"), SELECTION, 24), 0, 2)
check("b: selected reboot uses selection ink", count("b", box("b", "button_reboot"), SELECTION, 24), 10)
check("b: unselected poweroff has no selection ink", count("b", box("b", "button_poweroff"), SELECTION, 24), 0, 2)
# (d) Locked prompt: empty shows no mask; typed shows it; status turns red on failure.
check("lock_3: mask has ink", ink("lock_3", box("lock_3", "maskedInput")), 20)
check("lock_3: status not in error", count("lock_3", box("lock_3", "lockStatus"), ERROR), 0, 2)
check("lock_fail: status in error", count("lock_fail", box("lock_fail", "lockStatus"), ERROR), 10)
# (e) Lock surface: opaque surface backdrop at both corners.
W, H = im("s_3").size
check("s_3: backdrop is opaque background", sum(count("s_3", (cx - 2, cy - 2, cx + 3, cy + 3), BG, 3) for cx, cy in ((4, 4), (W - 5, H - 5))), 50, 50)

if not all(checks):
    print(f"FAIL: {checks.count(False)} of {len(checks)} checks")
    sys.exit(1)
print("powermenu render: ok")
PY
[ "$qml_ok" = 1 ] && [ "$pix_ok" = 1 ] || { echo "FAIL: powermenu render"; exit 1; }
