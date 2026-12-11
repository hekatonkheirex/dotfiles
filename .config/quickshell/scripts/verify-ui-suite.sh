#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: verify-ui-suite.sh

Verify the palette-driven GTK, icon, Kvantum, terminal and desktop companions.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

failures=0
pass_check() {
  printf 'OK   %s\n' "$1"
}
fail_check() {
  printf 'FAIL %s\n' "$1" >&2
  failures=$((failures + 1))
}

check_file() {
  local path=$1
  local label=${2:-$path}
  if [[ -f "$path" ]]; then
    pass_check "$label"
  else
    fail_check "$label ($path)"
  fi
}

check_contains() {
  local path=$1
  local pattern=$2
  local label=$3
  if grep -qF -- "$pattern" "$path" 2>/dev/null; then
    pass_check "$label"
  else
    fail_check "$label ($path is missing '$pattern')"
  fi
}

check_absent() {
  local path=$1
  local pattern=$2
  local label=$3
  if grep -qF -- "$pattern" "$path" 2>/dev/null; then
    fail_check "$label ($path still contains '$pattern')"
  else
    pass_check "$label"
  fi
}

check_shell_syntax() {
  local path=$1
  local label=$2
  if bash -n "$path" 2>/dev/null; then
    pass_check "$label"
  else
    fail_check "$label ($path)"
  fi
}

check_gtk_theme() {
  local theme=$1
  local theme_dir="$HOME/.themes/$theme"
  check_file "$theme_dir/index.theme" "$theme GTK metadata"
  check_file "$theme_dir/gtk-3.0/gtk.css" "$theme GTK 3 stylesheet"
  check_file "$theme_dir/gtk-4.0/gtk.css" "$theme GTK 4 stylesheet"
}

check_icon_theme() {
  local theme=$1
  local theme_dir=""
  if [[ -f "$HOME/.local/share/icons/$theme/index.theme" ]]; then
    theme_dir="$HOME/.local/share/icons/$theme"
  elif [[ -f "$HOME/.icons/$theme/index.theme" ]]; then
    theme_dir="$HOME/.icons/$theme"
  fi
  if [[ -n "$theme_dir" ]]; then
    pass_check "$theme icon metadata"
  else
    fail_check "$theme icon metadata"
  fi
}

check_kvantum_theme() {
  local theme=$1
  check_file "$HOME/.config/Kvantum/$theme/$theme.kvconfig" "$theme Kvantum config"
  check_file "$HOME/.config/Kvantum/$theme/$theme.svg" "$theme Kvantum SVG"
}


for theme in OpenShell-Dark OpenShell-Light; do
  check_gtk_theme "$theme"
done

for theme in OpenShell-Dark-Icons OpenShell-Light-Icons; do
  check_icon_theme "$theme"
done

for theme in OpenShell-Dark OpenShell-Light; do
  check_kvantum_theme "$theme"
done


for file in \
  "$HOME/.config/kitty/matugen-light.conf" \
  "$HOME/.config/kitty/matugen-dark.conf"; do
  check_file "$file" "Kitty style asset $(basename "$file")"
done

for file in \
  "$HOME/.config/starship/matugen-light.toml" \
  "$HOME/.config/starship/matugen-dark.toml"; do
  check_file "$file" "Starship style asset $(basename "$file")"
done

openshell_palette_bin="$HOME/.local/bin/openshell-palette"
if [[ -x "$openshell_palette_bin" ]]; then
  pass_check "openshell-palette is executable"
else
  fail_check "openshell-palette is executable ($openshell_palette_bin)"
fi

# Kitty and Starship must show the OpenShell chrome, not the retired Material 3
# theme text.
for mode in dark light; do
  kitty_theme="$HOME/.config/kitty/matugen-$mode.conf"
  check_file "$kitty_theme" "Kitty matugen-$mode"
  if [[ -f "$kitty_theme" ]]; then
    check_contains "$kitty_theme" "OpenShell $mode" "Kitty $mode uses the OpenShell chrome"
    check_absent "$kitty_theme" 'Material 3' "Kitty $mode has no Material 3 text"
    check_absent "$kitty_theme" 'Material3' "Kitty $mode has no Material3 text"
  fi

  starship_theme="$HOME/.config/starship/matugen-$mode.toml"
  check_file "$starship_theme" "Starship matugen-$mode"
  if [[ -f "$starship_theme" ]]; then
    check_contains "$starship_theme" 'OpenShell Starship' "Starship $mode uses the OpenShell prompt"
    check_absent "$starship_theme" 'Material 3' "Starship $mode has no Material 3 text"
    check_absent "$starship_theme" 'Material3' "Starship $mode has no Material3 text"
  fi

  fzf_theme="$HOME/.config/fzf/matugen-$mode.sh"
  check_file "$fzf_theme" "FZF matugen-$mode"
  if [[ -f "$fzf_theme" ]]; then
    for token in FZF_DEFAULT_OPTS 'bg:' 'bg+:' 'hl:' 'marker:' 'border:'; do
      check_contains "$fzf_theme" "$token" "FZF $mode has $token"
    done
    check_shell_syntax "$fzf_theme" "FZF $mode is valid shell"
  fi

  btop_theme="$HOME/.config/btop/themes/openshell-$mode.theme"
  check_file "$btop_theme" "btop openshell-$mode"
  if [[ -f "$btop_theme" ]]; then
    for token in 'theme[main_bg]' 'theme[main_fg]' 'theme[hi_fg]'; do
      check_contains "$btop_theme" "$token" "btop $mode has $token"
    done
  fi
done

btop_conf="$HOME/.config/btop/btop.conf"
check_file "$btop_conf" "btop config"
if [[ -f "$btop_conf" ]]; then
  btop_color_theme=$(sed -nE 's/^[[:space:]]*color_theme[[:space:]]*=[[:space:]]*"?([^"[:space:]]+)"?.*$/\1/p' "$btop_conf" | tail -n 1)
  case "$btop_color_theme" in
    openshell-dark|openshell-light|"$HOME/.config/btop/themes/openshell-"*.theme)
      pass_check "btop color_theme uses an OpenShell theme"
      ;;
    *)
      fail_check "btop color_theme uses an OpenShell theme (got '${btop_color_theme:-unset}')"
      ;;
  esac

  if [[ -x "$openshell_palette_bin" ]] && [[ -f "$HOME/.config/btop/themes/openshell-dark.theme" ]]; then
    if dark_bg=$("$openshell_palette_bin" dark 2>/dev/null | sed -n 's/^bg=//p'); then
      if [[ -n "$dark_bg" ]]; then
        check_contains "$HOME/.config/btop/themes/openshell-dark.theme" \
          "theme[main_bg]=\"$dark_bg\"" "btop dark main_bg matches openshell-palette"
      else
        fail_check "btop dark main_bg matches openshell-palette (could not read bg)"
      fi
    else
      fail_check "btop dark main_bg matches openshell-palette (openshell-palette failed)"
    fi
  fi
fi

qt6ct_conf="$HOME/.config/qt6ct/qt6ct.conf"
check_file "$qt6ct_conf" "qt6ct config"
if [[ -f "$qt6ct_conf" ]]; then
  check_contains "$qt6ct_conf" 'custom_palette=false' 'qt6ct disables the custom palette'
  if grep -qE '^[[:space:]]*style[[:space:]]*=[[:space:]]*kvantum(-dark)?[[:space:]]*$' "$qt6ct_conf"; then
    pass_check "qt6ct uses the Kvantum style"
  else
    fail_check "qt6ct uses the Kvantum style"
  fi
  if grep -qE '^[[:space:]]*icon_theme[[:space:]]*=[[:space:]]*(OpenShell-Dark-Icons|OpenShell-Light-Icons)[[:space:]]*$' "$qt6ct_conf"; then
    pass_check "qt6ct uses an OpenShell icon theme"
  else
    fail_check "qt6ct uses an OpenShell icon theme"
  fi
fi

niri_colors="$HOME/.config/niri/colors.kdl"
check_file "$niri_colors" "niri colors.kdl"
niri_value() {
  local field=$1
  sed -nE "s/^[[:space:]]*$field[[:space:]]+\"(#[0-9A-Fa-f]{6})\".*/\\1/p" "$niri_colors" | head -n 1
}
openshell_value() {
  local mode=$1
  local key=$2
  "$openshell_palette_bin" "$mode" 2>/dev/null | sed -n "s/^$key=//p" | head -n 1 || true
}
check_niri_color() {
  local field=$1
  local key=$2
  local label=$3
  local actual dark light

  actual=$(niri_value "$field")
  if [[ -z "$actual" ]]; then
    fail_check "$label (missing $field)"
    return
  fi
  if [[ ! -x "$openshell_palette_bin" ]]; then
    pass_check "$label (openshell-palette unavailable)"
    return
  fi
  dark=$(openshell_value dark "$key")
  light=$(openshell_value light "$key")
  if [[ -n "$dark" && -n "$light" ]] && [[ "$actual" == "$dark" || "$actual" == "$light" ]]; then
    pass_check "$label"
  else
    fail_check "$label (got $actual, expected $dark dark or $light light)"
  fi
}
if [[ -f "$niri_colors" ]]; then
  check_niri_color active-color accent "niri active-color matches OpenShell accent"
  check_niri_color inactive-color rule_strong "niri inactive-color matches OpenShell rule_strong"
  check_niri_color urgent-color error "niri urgent-color matches OpenShell error"
fi

gtk3_css="$HOME/.config/gtk-3.0/gtk.css"
check_file "$gtk3_css" "GTK3 user stylesheet"
if [[ -f "$gtk3_css" ]]; then
  check_absent "$gtk3_css" '#333333' 'GTK3 user stylesheet has no stale #333333'
  check_absent "$gtk3_css" '#0088FF' 'GTK3 user stylesheet has no stale #0088FF'
  check_absent "$gtk3_css" '@define-color' 'GTK3 user stylesheet has no stale palette'
fi

if (( failures > 0 )); then
  printf '\nUI suite verification failed (%d check(s)).\n' "$failures" >&2
  exit 1
fi

printf '\nUI suite verification passed.\n'
