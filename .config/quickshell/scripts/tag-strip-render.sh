#!/usr/bin/env bash
# Usage: tag-strip-render.sh [quickshell-root]
# Renders three workspace strips and checks focus, occupancy and hover states.
set -euo pipefail
root=$(realpath "${1:-$(dirname "$0")/..}")
real_home=$HOME
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.config/quickshell" "$home/.local/share/fonts" "$home/cfg"
ln -s "$real_home/.local/share/fonts/OpenMono" "$home/.local/share/fonts/OpenMono"
cp -r "$root/config" "$root/bar" "$home/cfg/"
cp "$root/tests/tag-strip/shell.qml" "$home/cfg/shell.qml"
printf '{"colorSource":"fixed","colorPalette":"openshell","colorVariant":"auto","themePreference":2}\n' \
  > "$home/.config/quickshell/settings.json"
HOME="$home" GOLDEN_OUT="$home/strip.png" QS_NO_RELOAD_POPUP=1 \
  timeout 30 qs -p "$home/cfg/shell.qml" >"$home/qs.log" 2>&1 || true
[ -s "$home/strip.png" ] || { echo "FAIL: no render"; tail -8 "$home/qs.log"; exit 1; }
grep -aF 'WORKSPACE INPUT OK' "$home/qs.log" || { tail -16 "$home/qs.log"; exit 1; }
grep -ao 'COLOR .*' "$home/qs.log" > "$home/colors.txt"
python3 -I - "$home/strip.png" "$home/colors.txt" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
assert im.size == (144, 90), f"size {im.size}"
C = {}
for line in open(sys.argv[2]):
    _, name, col = line.split()
    C[name] = tuple(int(col[i:i+2], 16) for i in (1, 3, 5))
surf, selection = C["surface"], C["selection"]
def mix(a, alpha, base=surf): return tuple(round(alpha * a[i] + (1 - alpha) * base[i]) for i in range(3))
focused, inactive = C["focused"], C["inactive"]
def px(x, y): return im.getpixel((x, y))
def near(a, b, t=3): return all(abs(a[i] - b[i]) <= t for i in range(3))
bad = 0
def check(name, got, want):
    global bad
    ok = near(got, want)
    bad += not ok
    print(("ok   " if ok else "FAIL ") + f"{name}: got {got} want {want}")
cx = lambda i: (i - 1) * 24 + 12
# Each workspace is a 10 px square centered in its 24 px cell: filled when
# focused (accent) or occupied, an outline when empty. Filled squares are read
# at the center, the empty outline on its left edge.
edge = lambda i: cx(i) - 5
check("A ws1 occupied square", px(cx(1), 15), mix(inactive, .6))
check("A ws2 focused square", px(cx(2), 15), focused)
check("A ws2 focused has no cell background", px(24, 1), surf)
check("A ws3 empty is hollow", px(cx(3), 15), surf)
check("A ws3 empty outline", px(edge(3), 15), mix(inactive, .35))
check("A ws4 occupied square", px(cx(4), 15), mix(inactive, .6))
check("A ws5 empty outline", px(edge(5), 15), mix(inactive, .35))
check("A ws6 focused even when empty", px(cx(6), 15), focused)
check("B ws3 hovered outline", px(edge(3), 45), mix(inactive, .7, selection))
check("B ws3 hovered cell", px(48, 31), selection)
check("B ws1 occupied unchanged", px(cx(1), 45), mix(inactive, .6))
check("C ws1 occupied hover", px(cx(1), 75), mix(inactive, 1, selection))
check("C ws3 empty hollow", px(cx(3), 75), surf)
sys.exit(1 if bad else 0)
PY
echo "tag-strip render: ok"
