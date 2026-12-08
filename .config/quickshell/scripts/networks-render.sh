#!/usr/bin/env bash
# Usage: networks-render.sh [quickshell-root]   (env NETWORKS_RENDER_ROOT overrides it;
# KEEP_DIR=path keeps a copy of the renders, even when the check fails)
# Renders NetworksContent under the nord palette in a scratch HOME
# (tests/networks/shell.qml): four fixture rows (a), passphrase row open with
# vpn on and scanning (b), forget confirmation (f) and an empty model (e).
# Runs the click/key checks and NetworkListService against fixture nmcli
# output (never the real nmcli), then pixel-checks the connected row's accent
# marker, the signal meter bars per bucket, button and toolbar ink, the empty
# state, bandwidth and toolbar glyphs. Boxes come from the GEOM log lines.
set -euo pipefail
root=$(realpath "${NETWORKS_RENDER_ROOT:-${1:-$(dirname "$0")/..}}")
real_home=$HOME
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.config/quickshell" "$home/cfg" "$home/.local/share" "$home/run" "$home/out" "$home/fx"
chmod 700 "$home/run"
ln -s "${XDG_RUNTIME_DIR:?}/${WAYLAND_DISPLAY:?}" "$home/run/$WAYLAND_DISPLAY"
cp -r "$root/config" "$root/bar" "$home/cfg/"
cp "$root/tests/networks/shell.qml" "$home/cfg/shell.qml"
mkdir -p "$home/.config/fontconfig"
ln -s "$real_home/.config/fontconfig/conf.d" "$home/.config/fontconfig/conf.d"
ln -s "$real_home/.local/share/fonts" "$home/.local/share/fonts"
printf '{"colorSource":"fixed","colorPalette":"nord","colorVariant":"auto","themePreference":2}\n' \
  > "$home/.config/quickshell/settings.json"
# Fixture nmcli output (terse, escaped) for the service checks.
printf '%s\n' 'yes:HomeNet:90:WPA2' 'no:Cafe\:Guest:60:' 'no:Weak:10:WPA2' 'no::40:WPA2' 'no:HomeNet:50:WPA2' > "$home/fx/list.txt"
printf '%s\n' 'HomeNet:802-11-wireless:yes:wlp3s0' 'Weak:802-11-wireless:yes:' 'Wired:802-3-ethernet:yes:enp4s0' > "$home/fx/saved.txt"
printf '%s\n' 'enp4s0:ethernet:connected' 'wlp3s0:wifi:connected' 'lo:loopback:unmanaged' > "$home/fx/device.txt"
printf '%s\n' 'PING 1.1.1.1 (1.1.1.1) 56(84) bytes of data.' '64 bytes from 1.1.1.1: icmp_seq=1 ttl=57 time=12.4 ms' \
  '--- 1.1.1.1 ping statistics ---' 'rtt min/avg/max/mdev = 11.0/12.6/14.2/1.0 ms' > "$home/fx/ping.txt"
printf '%s\n' 'ping: connect: Network is unreachable' > "$home/fx/ping-unreachable.txt"
HOME="$home" XDG_RUNTIME_DIR="$home/run" RENDER_DIR="$home/out" NETWORKS_FIXTURES="$home/fx" QS_NO_RELOAD_POPUP=1 \
  timeout 60 qs -p "$home/cfg/shell.qml" >"$home/qs.log" 2>&1 || true
[ -z "${KEEP_DIR:-}" ] || { mkdir -p "$KEEP_DIR"; cp "$home"/out/*.png "$KEEP_DIR"/ 2>/dev/null || true; }
[ -s "$home/out/a.png" ] || { echo "FAIL: no render"; tail -8 "$home/qs.log"; exit 1; }
errpat='TypeError|ReferenceError|is not a type|is not installed|Cannot assign|Unable to assign|ERROR|Binding loop|Invalid property|Non-existent attached|Cannot anchor|WARN'
errs=$(grep -E "$errpat" "$home/qs.log" | grep -Ev 'got operation finished from dropped operation|QWaylandTextInputv3::(disableSurface|enableSurface)' | head -8 || true)
if [ -n "$errs" ]; then echo "FAIL: QML errors"; echo "$errs"; exit 1; fi
grep -E 'PASS ' "$home/qs.log" | sed 's/.*PASS /ok   /'
qml_ok=1
grep -q 'DONE networks 0 fail' "$home/qs.log" || { qml_ok=0; grep -E 'FAIL |DONE' "$home/qs.log" | sed 's/.*\(FAIL \|DONE\)/\1/' || tail -20 "$home/qs.log"; }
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
    _, name, col = line.split()
    C[name] = hx(col)
PRI, ERR, ACCENT = C["primary"], C["error"], C["focusAccent"]
FG, FGV = C["fgSurface"], C["fgSurfaceVariant"]
SURF, CONT = C["panelSurface"], C["surfaceContainer"]
imgs = {}
def im(name):
    if name not in imgs: imgs[name] = Image.open(f"{out}/{name}.png").convert("RGB")
    return imgs[name]
def near(a, b, t=8): return all(abs(a[i] - b[i]) <= t for i in range(3))
def box(img, name):
    x, y, w, h = G[(img, name)]
    return (x, y, x + w, y + h)
def count(img, b, col, t=8):
    p = im(img)
    return sum(near(p.getpixel((x, y)), col, t) for x in range(b[0], b[2]) for y in range(b[1], b[3]))
def ink(img, b, bg):
    p = im(img)
    return sum(not near(p.getpixel((x, y)), bg, 3) for x in range(b[0], b[2]) for y in range(b[1], b[3]))
checks = []
def check(name, n, lo, hi=None):
    ok = n >= lo and (hi is None or n <= hi)
    print(f"{'ok  ' if ok else 'FAIL'} {name}: {n} (want {lo}..{hi if hi is not None else 'inf'})")
    checks.append(ok)

# (a) Connected row: solid accent bar; the other rows carry none.
b = box("a", "activeMark_0")
area = (b[2] - b[0]) * (b[3] - b[1])
check("a: connected row has a solid accent marker (% of box)", round(100 * count("a", b, ACCENT) / area), 90)
for i in (1, 2, 3):
    check(f"a: row {i} has no accent marker", count("a", box("a", f"activeMark_{i}"), ACCENT), 0, 3)
# Signal meter: fixture signals 90, 60, 30, 10 fill 4, 3, 2, 1 bars. Bars are
# 3 px wide at heights 6, 9, 12, 15 (cumulative ink 18, 45, 81, 126 px).
for i, want in enumerate((126, 81, 45, 18)):
    check(f"a: row {i} signal meter ink px", ink("a", box("a", f"meter_{i}"), SURF), int(0.8 * want), int(1.2 * want) + 4)
# Buttons: connect x2 (rows 1,2,3), disconnect x1 (row 0), forget x2 (rows 0,3).
BTN = {"connect": [1, 2, 3], "disconnect": [0], "forget": [0, 3]}
for kind, rows in BTN.items():
    found = sorted(int(k[1].split("_")[1]) for k in G if k[0] == "a" and k[1].startswith(kind + "_"))
    check(f"a: {kind} buttons on rows {rows}", int(found == rows), 1, 1)
    for r in found:
        check(f"a: {kind} button row {r} ink px", ink("a", box("a", f"{kind}_{r}"), SURF), 10)
        if kind != "forget":
            check(f"a: {kind} button row {r} primary px", count("a", box("a", f"{kind}_{r}"), PRI), 10)
# Bandwidth: arrows and text ink.
for t in ("bandDownSymbol", "bandUpSymbol"):
    check(f"a: {t} ink px", ink("a", box("a", t), SURF), 20)
for t in ("bandDownText", "bandUpText"):
    check(f"a: {t} ink px", ink("a", box("a", t), SURF), 80)
# Toolbar: vpn off is neutral; scan is the primary accent; labels inked.
check("a: tool_vpn (off) has no primary px", count("a", box("a", "tool_vpn_symbol"), PRI), 0, 3)
check("a: tool_scan uses primary ink", count("a", box("a", "tool_scan_symbol"), PRI, 48), 1)
for tool in ("tool_vpn", "tool_scan", "tool_speed", "tool_ping"):
    check(f"a: {tool} glyph ink px", ink("a", box("a", tool + "_symbol"), SURF), 15)
    check(f"a: {tool} label ink px", ink("a", box("a", tool + "_label"), SURF), 30)
# (b) vpn on: primary glyph; scanning: glyph inked, not primary.
check("b: vpn on glyph primary px", count("b", box("b", "tool_vpn_symbol"), PRI), 15)
check("b: scanning glyph not primary px", count("b", box("b", "tool_scan_symbol"), PRI, 4), 0, 3)
check("b: scanning glyph ink px", ink("b", box("b", "tool_scan_symbol"), SURF), 15)
check("b: masked passphrase ink px", ink("b", box("b", "passInput"), CONT), 20)
# (f) Forget confirmation: yes in error, no neutral.
check("f: yes label error px", count("f", box("f", "forgetYes"), ERR), 10)
check("f: no label ink px", ink("f", box("f", "forgetNo"), CONT), 10)
# (e) Empty state.
check("e: empty text ink px", ink("e", box("e", "emptyText"), SURF), 60)
check("e: empty symbol ink px", ink("e", box("e", "emptySymbol"), SURF), 40)

if not all(checks):
    print(f"FAIL: {checks.count(False)} of {len(checks)} checks")
    sys.exit(1)
print("networks render: ok")
PY
[ "$qml_ok" = 1 ] && [ "$pix_ok" = 1 ] || { echo "FAIL: networks render"; exit 1; }
