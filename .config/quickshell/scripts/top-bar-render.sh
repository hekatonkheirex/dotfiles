#!/usr/bin/env bash
# Usage: top-bar-render.sh [quickshell-root]   (env TOP_BAR_RENDER_ROOT
# overrides it; KEEP_PNG=path keeps a copy of the render, even when the check fails)
# Renders idle, hover and narrow/overflow bars and checks the resulting pixels.
set -euo pipefail
root=$(realpath "${TOP_BAR_RENDER_ROOT:-${1:-$(dirname "$0")/..}}")
real_home=$HOME
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.config/quickshell" "$home/cfg" "$home/.local/share/fonts" "$home/run"
chmod 700 "$home/run"
# qs runtime files stay out of /run/user; the compositor socket is linked in.
ln -s "${XDG_RUNTIME_DIR:?}/${WAYLAND_DISPLAY:?}" "$home/run/$WAYLAND_DISPLAY"
cp -r "$root/config" "$root/bar" "$home/cfg/"
cp "$root/tests/top-bar/shell.qml" "$home/cfg/shell.qml"
ln -s "$real_home/.local/share/fonts/OpenMono Nerd" "$home/.local/share/fonts/OpenMono Nerd"
ln -s "$real_home/.local/share/fonts/OpenMono" "$home/.local/share/fonts/OpenMono"
case "${BAR_THEME:-dark}" in light) theme=1 ;; dark) theme=2 ;; *) exit 2 ;; esac
printf '{"colorSource":"fixed","colorPalette":"openshell","colorVariant":"auto","themePreference":%s}\n' "$theme" \
  > "$home/.config/quickshell/settings.json"
HOME="$home" XDG_RUNTIME_DIR="$home/run" GOLDEN_OUT="$home/bar.png" QS_NO_RELOAD_POPUP=1 \
  timeout 30 qs -p "$home/cfg/shell.qml" >"$home/qs.log" 2>&1 || true
[ -s "$home/bar.png" ] || { echo "FAIL: no render"; tail -8 "$home/qs.log"; exit 1; }
[ -z "${KEEP_PNG:-}" ] || cp "$home/bar.png" "$KEEP_PNG"
# Excluded: two WARNs that fire in every scratch
# run (FileView op finished after drop, wayland text-input disableSurface).
errpat='TypeError|ReferenceError|is not a type|is not installed|Cannot assign|Unable to assign|ERROR|Binding loop|Invalid property|Non-existent attached|Cannot anchor|WARN'
errs=$(grep -E "$errpat" "$home/qs.log" | grep -Ev 'got operation finished from dropped operation|QWaylandTextInputv3::disableSurface' | head -8 || true)
if [ -n "$errs" ]; then echo "FAIL: QML errors"; echo "$errs"; exit 1; fi
grep -q 'families=OpenMono/OpenMono Nerd' "$home/qs.log"
grep -q 'TRAY INPUT OK' "$home/qs.log" || { tail -20 "$home/qs.log"; exit 1; }
colors=$(sed -n 's/^.*colors=//p' "$home/qs.log" | head -1)
centers=$(sed -n 's/^.*centers=//p' "$home/qs.log" | head -1)
python3 -I - "$home/bar.png" "$colors" "$centers" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
assert im.size == (1100, 255), im.size
def rgb(s): return tuple(bytes.fromhex(s.removeprefix("#")))
surface, selection, text, muted, rule, error = map(rgb, sys.argv[2].split())
caffeine, tray, quick, clock, hover_clock = map(int, sys.argv[3].split())
assert abs(clock - 550) <= 1, "clock is centered"
assert clock < caffeine < tray < quick, "right cluster: caffeine, tray, then the status button last"

def count(box, color, tolerance=16):
    return sum(max(abs(a - b) for a, b in zip(pixel, color)) <= tolerance
               for pixel in im.crop(box).get_flattened_data())

assert count((tray - 6, 9, tray + 6, 21), rgb("#52d4ae"), 8) >= 100, "tray app icon is visible"
# Between the workspaces and the centered clock the bar is flat substrate.
assert count((120, 95, 480, 106), surface, 0) == 360 * 11, "flat span left of the clock"
assert count((0, 114, 1100, 115), rule, 0) == 1100, "continuous rule under the bar"
assert count((hover_clock - 18, 87, hover_clock + 18, 92), selection, 0) == 36 * 5, "clock hover fill"
assert count((clock - 18, 2, clock + 18, 7), surface, 0) == 36 * 5, "hover fill absent at rest"
# Small OpenMono glyphs use subpixel antialiasing, so measure contrast against
# the substrate rather than counting fully covered foreground pixels.
def ink(box):
    return sum(max(abs(a - b) for a, b in zip(pixel, surface)) > 60
               for pixel in im.crop(box).get_flattened_data())

assert ink((clock - 22, 7, clock + 22, 24)) > 100, "date and time are legible"
assert ink((caffeine - 10, 7, caffeine + 10, 23)) > 20, "the caffeine icon is drawn next to the tray"
assert ink((clock + 20, 7, clock + 70, 24)) > 40, "weather is part of the centered clock button"
assert count((715, 176, 770, 194), error, 40) > 8, "low battery warning on the status button"
# D: workspace 2 is selected inside the same status surface.
assert count((60, 227, 84, 232), surface, 0) == 24 * 5, "the focused workspace has no cell background"
assert ink((41, 233, 55, 248)) > 4, "the occupied workspace square is drawn"
assert ink((120, 233, 480, 248)) == 0, "only the workspace cluster remains on the left"
print("top bar render: ok")
PY
