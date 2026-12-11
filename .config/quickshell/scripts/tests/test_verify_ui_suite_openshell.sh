#!/usr/bin/env bash
# Gate: verify-ui-suite.sh accepts the OpenShell palette outputs and fails when a
# retired Material 3 label returns.
set -euo pipefail

here="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../verify-ui-suite.sh"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

[[ -x "$script" ]] || fail "missing $script"

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
home="$tmp/home"

mkdir -p -- \
  "$home/.local/bin" \
  "$home/.config/kitty" \
  "$home/.config/starship" \
  "$home/.config/fzf" \
  "$home/.config/btop/themes" \
  "$home/.config/qt6ct" \
  "$home/.config/niri" \
  "$home/.config/gtk-3.0" \
  "$home/.local/share/icons" \
  "$home/.config/Kvantum"

cat >"$home/.local/bin/openshell-palette" <<'PALETTE'
#!/usr/bin/env bash
case "${1:-dark}" in
  dark)
    printf '%s\n' \
      'bg=#0a0a0a' 'surface=#141414' 'raised=#1c1c1c' 'selection=#292929' \
      'rule=#313131' 'rule_strong=#484848' 'text=#e6e5e0' 'muted=#a6a5a0' \
      'faint=#6b6a66' 'accent=#d1c7a0' 'on_accent=#363015' 'error=#e06c75' \
      'warning=#f5a742' 'success=#7fd88f'
    ;;
  light)
    printf '%s\n' \
      'bg=#fbfaf7' 'surface=#f4f3ef' 'raised=#ffffff' 'selection=#e2e0da' \
      'rule=#d4d2cc' 'rule_strong=#b5b3ad' 'text=#242422' 'muted=#5e5d59' \
      'faint=#8f8e89' 'accent=#665e3f' 'on_accent=#ffffff' 'error=#d1383d' \
      'warning=#b86e00' 'success=#2e8a49'
    ;;
  *)
    exit 2
    ;;
esac
PALETTE
chmod 755 -- "$home/.local/bin/openshell-palette"

for theme in OpenShell-Dark OpenShell-Light; do
  theme_dir="$home/.themes/$theme"
  mkdir -p -- "$theme_dir/gtk-3.0" "$theme_dir/gtk-4.0"
  printf '[Desktop Entry]\nName=%s\n' "$theme" >"$theme_dir/index.theme"
  printf '/* %s GTK3 */\n' "$theme" >"$theme_dir/gtk-3.0/gtk.css"
  printf '/* %s GTK4 */\n' "$theme" >"$theme_dir/gtk-4.0/gtk.css"
done

for theme in OpenShell-Dark-Icons OpenShell-Light-Icons; do
  icon_dir="$home/.local/share/icons/$theme"
  mkdir -p -- "$icon_dir"
  printf '[Icon Theme]\nName=%s\n' "$theme" >"$icon_dir/index.theme"
done

for theme in OpenShell-Dark OpenShell-Light; do
  kvantum_dir="$home/.config/Kvantum/$theme"
  mkdir -p -- "$kvantum_dir"
  printf '[General]\n' >"$kvantum_dir/$theme.kvconfig"
  printf '<svg xmlns="http://www.w3.org/2000/svg"/>\n' >"$kvantum_dir/$theme.svg"
done

for mode in dark light; do
  cat >"$home/.config/kitty/matugen-$mode.conf" <<EOF
# OpenShell $mode
foreground #e6e5e0
EOF

  cat >"$home/.config/starship/matugen-$mode.toml" <<EOF
# OpenShell Starship prompt
format = "$mode"
EOF

  cat >"$home/.config/fzf/matugen-$mode.sh" <<'EOF'
export FZF_DEFAULT_OPTS="--color=bg:#0a0a0a,bg+:#292929,fg:#e6e5e0,fg+:#e6e5e0,hl:#d1c7a0,hl+:#d1c7a0,info:#a6a5a0,prompt:#d1c7a0,pointer:#d1c7a0,marker:#f5a742,spinner:#d1c7a0,header:#a6a5a0,border:#313131,label:#a6a5a0,query:#e6e5e0,disabled:#6b6a66"
EOF

  cat >"$home/.config/btop/themes/openshell-$mode.theme" <<'EOF'
theme[main_bg]="#0a0a0a"
theme[main_fg]="#e6e5e0"
theme[hi_fg]="#d1c7a0"
EOF
done

cat >"$home/.config/btop/btop.conf" <<EOF
color_theme = "$home/.config/btop/themes/openshell-dark.theme"
EOF

cat >"$home/.config/qt6ct/qt6ct.conf" <<'EOF'
[Appearance]
custom_palette=false
icon_theme=OpenShell-Dark-Icons
style=kvantum-dark
EOF

cat >"$home/.config/niri/colors.kdl" <<'EOF'
layout {
    focus-ring {
        active-color "#d1c7a0"
        inactive-color "#484848"
    }
    border {
        inactive-color "#484848"
        urgent-color "#e06c75"
    }
}
EOF

printf '/* OpenShell palette is owned by the GTK3 theme. */\n' >"$home/.config/gtk-3.0/gtk.css"

run_verify() {
  env -i HOME="$home" PATH="$PATH" bash "$script" 2>&1
}

output="$(run_verify)" || fail "verify failed on the OpenShell fixture"
grep -q 'UI suite verification passed.' <<<"$output" || fail "missing pass summary"

for label in \
  'openshell-palette is executable' \
  'Kitty dark uses the OpenShell chrome' \
  'Starship light uses the OpenShell prompt' \
  'FZF dark is valid shell' \
  'btop dark main_bg matches openshell-palette' \
  'qt6ct disables the custom palette' \
  'niri urgent-color matches OpenShell error' \
  'GTK3 user stylesheet has no stale palette'; do
  grep -qF "OK   $label" <<<"$output" || fail "missing check: $label"
done

printf 'Material 3\n' >>"$home/.config/kitty/matugen-dark.conf"
set +e
output="$(run_verify)"
status=$?
set -e
[[ $status -eq 1 ]] || fail "verify returned $status after a Material 3 regression, expected 1"
grep -qF 'FAIL Kitty dark has no Material 3 text' <<<"$output" ||
  fail "verify did not report the Material 3 regression"

printf 'PASS verify-ui-suite-openshell\n'
