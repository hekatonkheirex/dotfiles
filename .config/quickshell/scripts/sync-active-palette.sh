#!/usr/bin/env bash
set -euo pipefail

script_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=theme-sync-lock.sh
source "$script_dir/theme-sync-lock.sh"

# Activate the selected semantic Matugen cache through the same pipeline used
# by wallpaper changes. Live and Fixed own separate inputs so changing source
# never destroys the wallpaper-generated palette.

skip_matugen=0
activate_only=0
terminal_only=0
mode=auto
palette_source=auto

usage() {
  cat <<'EOF'
Usage: sync-active-palette.sh [--source live|fixed|auto] [--skip-matugen] [--activate-only] [--terminal-only] [light|dark|auto]

Render the current Matugen cache, rebuild the installed theme outputs, and
refresh the active desktop, terminal, editor, monitor, and Niri theme state.

  --skip-matugen  Use a cache that was already rendered by matugen image.
  --source        Activate the Live or Fixed cache before rendering.
  --activate-only Select the cache without running the theme generators.
  --terminal-only Refresh the existing Matugen terminal paths from the active cache.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skip-matugen)
      skip_matugen=1
      shift
      ;;
    --activate-only)
      activate_only=1
      shift
      ;;
    --terminal-only)
      terminal_only=1
      shift
      ;;
    --source)
      if [[ $# -lt 2 ]]; then
        printf 'Missing value for --source.\n' >&2
        usage >&2
        exit 2
      fi
      palette_source=$2
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    light|dark|auto)
      mode=$1
      shift
      ;;
    *)
      printf 'Unknown argument: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ "$palette_source" != "auto" && "$palette_source" != "live" && "$palette_source" != "fixed" ]]; then
  printf 'Invalid palette source: %s\n' "$palette_source" >&2
  usage >&2
  exit 2
fi

cache_dir="$HOME/.cache/matugen"
cache_file="$HOME/.cache/matugen/current_palette.json"
live_cache_file="$cache_dir/live_palette.json"
fixed_cache_file="$cache_dir/fixed_palette.json"
matugen_bin="${MATUGEN_BIN:-/usr/bin/matugen}"
theme_generator="$HOME/.local/bin/generate-all-themes.sh"
# Route palette-triggered mode changes through the tracked desktop wrapper.
theme_sync="$HOME/.config/quickshell/scripts/sync-theme-mode-locked.sh"

mkdir -p "$cache_dir"

if [[ "$palette_source" == "auto" ]]; then
  palette_source=$(jq -r '.colorSource // "live"' "$HOME/.config/quickshell/settings.json" 2>/dev/null || printf 'live')
  [[ "$palette_source" == "fixed" ]] || palette_source=live
fi

# QML may serialize a color as an object with normalized r/g/b channels when
# it writes a fixed palette. Matugen's render data accepts that shape, but the
# shell generators consume the cache as hex strings. Normalize both old and
# new caches before handing them to the shared generator pipeline.
normalize_cache_file() {
  if ! command -v jq >/dev/null 2>&1; then
    printf 'jq is required to normalize the Matugen cache.\n' >&2
    return 1
  fi

  local cache_path=$1
  local normalized_cache
  normalized_cache=$(mktemp "${cache_path}.normalize.XXXXXX")
  if ! jq '
    def hex_byte:
      ((. * 255) | round) as $value
      | ($value / 16 | floor) as $high
      | ($value % 16) as $low
      | ("0123456789abcdef"[$high:($high + 1)]
        + "0123456789abcdef"[$low:($low + 1)]);
    walk(
      if type == "object"
        and (.r | type) == "number"
        and (.g | type) == "number"
        and (.b | type) == "number"
      then
        ("#" + (.r | hex_byte) + (.g | hex_byte) + (.b | hex_byte))
      else .
      end
    )
  ' "$cache_path" >"$normalized_cache"; then
    rm -f -- "$normalized_cache"
    printf 'Could not normalize Matugen cache: %s\n' "$cache_path" >&2
    return 1
  fi

  if ! cmp -s "$normalized_cache" "$cache_path"; then
    mv -f -- "$normalized_cache" "$cache_path"
  else
    rm -f -- "$normalized_cache"
  fi
}

activate_palette_cache() {
  local source_file
  case "$palette_source" in
    fixed)
      source_file=$fixed_cache_file
      if [[ ! -f "$source_file" && -f "$cache_file" ]]; then
        local seed
        seed=$(jq -r '._seed // ""' "$cache_file" 2>/dev/null || true)
        if [[ "$seed" == fixed:* ]]; then
          cp -- "$cache_file" "$source_file"
        fi
      fi
      ;;
    live)
      source_file=$live_cache_file
      if [[ ! -f "$source_file" && -f "$cache_file" ]]; then
        local seed
        seed=$(jq -r '._seed // ""' "$cache_file" 2>/dev/null || true)
        if [[ -z "$seed" || "$seed" != fixed:* ]]; then
          cp -- "$cache_file" "$source_file"
        fi
      fi
      ;;
  esac

  if [[ ! -f "$source_file" ]]; then
    printf '%s palette cache not found: %s\n' "$palette_source" "$source_file" >&2
    return 1
  fi

  normalize_cache_file "$source_file"

  local active_cache
  active_cache=$(mktemp "${cache_file}.activate.XXXXXX")
  if ! cp -- "$source_file" "$active_cache"; then
    rm -f -- "$active_cache"
    printf 'Could not activate palette cache: %s\n' "$source_file" >&2
    return 1
  fi
  mv -f -- "$active_cache" "$cache_file"
}

# Matugen's JSON command is the render step for the fixed and live caches. The
# cache already uses Matugen's two-mode render-data shape, so keep Matugen's
# normalized output as the one source consumed by Quickshell and every theme
# generator. This also updates the cache atomically, which makes FileView's
# reload deterministic while a palette is changing.
render_matugen_cache() {
  if [[ ! -x "$matugen_bin" ]]; then
    printf 'Matugen executable not found: %s\n' "$matugen_bin" >&2
    return 1
  fi

  local rendered_cache
  rendered_cache=$(mktemp "${cache_file}.render.XXXXXX")
  if ! "$matugen_bin" --quiet --type scheme-expressive --json hex json "$cache_file" >"$rendered_cache"; then
    rm -f -- "$rendered_cache"
    printf 'Matugen could not render the active cache: %s\n' "$cache_file" >&2
    return 1
  fi

  if ! jq -e '
    ."scheme-expressive".light
    and ."scheme-expressive".dark
    and (."scheme-expressive".light.primary | type == "string")
    and (."scheme-expressive".dark.primary | type == "string")
  ' "$rendered_cache" >/dev/null 2>&1; then
    rm -f -- "$rendered_cache"
    printf 'Matugen returned an invalid two-mode palette.\n' >&2
    return 1
  fi

  mv -f -- "$rendered_cache" "$cache_file"
}

# Keep Kitty, Starship, btop, and FZF on the OpenShell palette. Chrome is static;
# only the accent follows the active Matugen primary.
refresh_matugen_terminal_assets() {
  local scheme
  scheme=$(cat "$HOME/.config/quickshell/colorscheme" 2>/dev/null || printf 'matugen')
  [[ "$scheme" == "matugen" ]] || return 0

  if ! command -v jq >/dev/null 2>&1; then
    printf 'jq is required to refresh Matugen terminal assets.\n' >&2
    return 1
  fi

  local openshell_palette_bin="${OPENSHELL_PALETTE_BIN:-$HOME/.local/bin/openshell-palette}"
  if [[ ! -x "$openshell_palette_bin" ]]; then
    printf 'OpenShell palette executable not found: %s\n' "$openshell_palette_bin" >&2
    return 1
  fi

  local kitty_dir="$HOME/.config/kitty"
  local starship_dir="$HOME/.config/starship"
  local btop_dir="$HOME/.config/btop/themes"
  local fzf_dir="${FZF_THEME_DIR:-$HOME/.config/fzf}"
  mkdir -p -- "$kitty_dir" "$starship_dir" "$btop_dir" "$fzf_dir"

  write_kitty_theme() {
    local palette_mode=$1
    local palette
    palette=$("$openshell_palette_bin" "$palette_mode") || return 1
    eval "$palette"
    local output="$kitty_dir/matugen-$palette_mode.conf"
    local temporary
    temporary=$(mktemp "${output}.tmp.XXXXXX")
    if ! cat >"$temporary" <<EOF
# OpenShell $palette_mode; static chrome, accent from the active Matugen palette
# ANSI: red=error green=success yellow=warning blue=accent
foreground            $text
background            $bg
selection_foreground  $text
selection_background  $selection

cursor                $accent
cursor_text_color     $on_accent

url_color             $accent

active_tab_foreground   $on_accent
active_tab_background   $accent
inactive_tab_foreground $muted
inactive_tab_background $surface

background_opacity         1.0
dynamic_background_opacity yes

# ANSI — Normal (0-7)
color0  $raised
color1  $error
color2  $success
color3  $warning
color4  $accent
color5  $muted
color6  $faint
color7  $text

# ANSI — Bright (8-15)
color8  $rule_strong
color9  $error
color10 $success
color11 $warning
color12 $accent
color13 $muted
color14 $faint
color15 $text
EOF
    then
      rm -f -- "$temporary"
      return 1
    fi
    if ! mv -f -- "$temporary" "$output"; then
      rm -f -- "$temporary"
      return 1
    fi
  }

  write_starship_theme() {
    local palette_mode=$1
    local palette
    palette=$("$openshell_palette_bin" "$palette_mode") || return 1
    eval "$palette"
    local output="$starship_dir/matugen-$palette_mode.toml"
    local temporary
    temporary=$(mktemp "${output}.tmp.XXXXXX")
    if ! cat >"$temporary" <<EOF
# OpenShell Starship prompt; static chrome, accent from the active Matugen palette
format = """
\$username\\
\$hostname\\
\$directory\\
\$git_branch\\
\$git_state\\
\$git_status\\
\$fill\\
\$cmd_duration\\
\$line_break\\
\$python\\
\$lua\\
\$c\\
\$rust\\
\$perl\\
\$php\\
\$ruby\\
\$character"""

[fill]
symbol = ' '

[directory]
read_only = " 󰌾"
style = "$text"

[character]
success_symbol = "[❯]($accent)"
error_symbol = "[❯]($error)"
vimcmd_symbol = "[❮]($muted)"

[git_branch]
format = "[\$branch](\$style)"
style = "$accent"

[git_status]
format = "[[(*\$conflicted\$untracked\$modified\$staged\$renamed\$deleted)](218) (\$ahead_behind\$stashed)](\$style)"
style = "$muted"
conflicted = "​"
untracked = "​"
modified = "​"
staged = "​"
renamed = "​"
deleted = "​"
stashed = "≡"

[git_state]
format = '\\([\$state( \$progress_current/\$progress_total)](\$style)\\) '
style = "$warning"

[cmd_duration]
format = " [\$duration](\$style) "
style = "$faint"

[time]
disabled = false
time_format = "%T"
format = '\$time'

[c]
symbol = '󰙱 '
style = "$accent"

[lua]
symbol = "󰢱 "
style = "$accent"

[nodejs]
symbol = "⬢ "
style = "$accent"

[perl]
symbol = " "
style = "$accent"

[php]
symbol = " "
style = "$accent"

[python]
symbol = " "
style = "$accent"

[ruby]
symbol = " "
style = "$accent"

[rust]
symbol = " "
style = "$accent"
EOF
    then
      rm -f -- "$temporary"
      return 1
    fi
    if ! mv -f -- "$temporary" "$output"; then
      rm -f -- "$temporary"
      return 1
    fi
  }

  write_btop_theme() {
    local palette_mode=$1
    local palette
    palette=$("$openshell_palette_bin" "$palette_mode") || return 1
    eval "$palette"
    local output="$btop_dir/openshell-$palette_mode.theme"
    local temporary
    temporary=$(mktemp "${output}.tmp.XXXXXX")
    if ! cat >"$temporary" <<EOF
# OpenShell $palette_mode; static chrome, accent from the active Matugen palette
theme[main_bg]="$bg"
theme[main_fg]="$text"
theme[title]="$text"
theme[hi_fg]="$accent"
theme[selected_bg]="$selection"
theme[selected_fg]="$text"
theme[inactive_fg]="$muted"
theme[graph_text]="$accent"
theme[meter_bg]="$raised"
theme[proc_misc]="$muted"
theme[cpu_box]="$accent"
theme[mem_box]="$success"
theme[net_box]="$warning"
theme[proc_box]="$text"
theme[div_line]="$rule"
theme[temp_start]="$success"
theme[temp_mid]="$warning"
theme[temp_end]="$error"
theme[cpu_start]="$success"
theme[cpu_mid]="$warning"
theme[cpu_end]="$error"
theme[free_start]="$success"
theme[free_mid]="$warning"
theme[free_end]="$error"
theme[cached_start]="$success"
theme[cached_mid]="$warning"
theme[cached_end]="$error"
theme[available_start]="$success"
theme[available_mid]="$warning"
theme[available_end]="$error"
theme[used_start]="$success"
theme[used_mid]="$warning"
theme[used_end]="$error"
theme[download_start]="$success"
theme[download_mid]="$warning"
theme[download_end]="$error"
theme[upload_start]="$success"
theme[upload_mid]="$warning"
theme[upload_end]="$error"
EOF
    then
      rm -f -- "$temporary"
      return 1
    fi
    if ! mv -f -- "$temporary" "$output"; then
      rm -f -- "$temporary"
      return 1
    fi
  }

  write_fzf_theme() {
    local palette_mode=$1
    local palette
    palette=$("$openshell_palette_bin" "$palette_mode") || return 1
    eval "$palette"
    local output="$fzf_dir/matugen-$palette_mode.sh"
    local temporary
    temporary=$(mktemp "${output}.tmp.XXXXXX")
    if ! cat >"$temporary" <<EOF
export FZF_DEFAULT_OPTS="--color=bg:$bg,bg+:$selection,fg:$text,fg+:$text,hl:$accent,hl+:$accent,info:$muted,prompt:$accent,pointer:$accent,marker:$warning,spinner:$accent,header:$muted,border:$rule,label:$muted,query:$text,disabled:$faint"
EOF
    then
      rm -f -- "$temporary"
      return 1
    fi
    if ! mv -f -- "$temporary" "$output"; then
      rm -f -- "$temporary"
      return 1
    fi
  }

  local failed=0
  write_kitty_theme light || failed=1
  write_kitty_theme dark || failed=1
  write_starship_theme light || failed=1
  write_starship_theme dark || failed=1
  write_btop_theme light || failed=1
  write_btop_theme dark || failed=1
  write_fzf_theme light || failed=1
  write_fzf_theme dark || failed=1
  return "$failed"
}

if (( terminal_only )); then
  if [[ ! -f "$cache_file" ]]; then
    printf 'Active Matugen cache not found: %s\n' "$cache_file" >&2
    exit 1
  fi
  if ! refresh_matugen_terminal_assets; then
    printf 'Matugen terminal refresh failed.\n' >&2
    exit 2
  fi
  exit 0
fi

activate_palette_cache

if (( activate_only )); then
  exit 0
fi

if (( ! skip_matugen )); then
  render_matugen_cache
fi

generation_failed=0
if [[ -x "$theme_generator" ]]; then
  if ! "$theme_generator"; then
    generation_failed=1
    printf 'Theme regeneration failed; keeping the active Matugen cache.\n' >&2
  fi
else
  generation_failed=1
  printf 'Theme generator not found: %s\n' "$theme_generator" >&2
fi

terminal_generation_failed=0
if ! refresh_matugen_terminal_assets; then
  terminal_generation_failed=1
  printf 'Matugen terminal refresh failed; keeping the previous terminal assets.\n' >&2
fi

sync_failed=0
if [[ -x "$theme_sync" ]]; then
  if ! "$theme_sync" "$mode" --quiet; then
    sync_failed=1
    printf 'Theme mode synchronization incomplete; keeping the active palette.\n' >&2
  fi
else
  sync_failed=1
  printf 'Theme synchronizer not found: %s\n' "$theme_sync" >&2
fi

# Palette activation and Matugen rendering are the hard failures. Once the
# active cache is valid, Quickshell can use the new colors even if an external
# desktop/theme refresh is incomplete, so report both secondary failures with
# the same partial-success status.
if (( sync_failed || generation_failed || terminal_generation_failed )); then
  exit 2
fi
