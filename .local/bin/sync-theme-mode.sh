#!/bin/bash
set -euo pipefail

# Keep direct invocations serialized with Quickshell's palette pipeline. When
# this script is called from an already locked refresh, the sourced helper
# reuses that lock instead of deadlocking nested generator calls.
source "$HOME/.config/quickshell/scripts/theme-sync-lock.sh"

theme_state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell"
umask 077
mkdir -p -- "$theme_state_dir"

MODE="${1:-auto}"
NOTIFY_MODE="${2:-}"
# $3 (UI style) is accepted for old callers and ignored: the shell has one style.

{
  echo "=== $(date) START MODE=$MODE ==="
  
  if [[ "$NOTIFY_MODE" != "--quiet" ]]; then
    notify-send -a "Theme Sync" "Setting mode: $MODE"
  fi

  apply_theme() {
    local gtk_theme="$1"
    local icon_theme="$2"
    local qt_theme="$3"
    local gtk_font="$4"
    local qt_fixed_font="$5"
    local qt_general_font="$6"
    local qt_style="kvantum"
    if [[ "$qt_theme" == *"-Dark" ]]; then
      qt_style="kvantum-dark"
    fi
    
    echo "Applying GTK theme: $gtk_theme (icon: $icon_theme, Qt: $qt_theme)"
    
    gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme"
    gsettings set org.gnome.desktop.interface icon-theme "$icon_theme"
    gsettings set org.gnome.desktop.interface font-name "$gtk_font"
    
    for ini in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
      if [ -f "$ini" ]; then
        sed -i "s/^gtk-theme-name=.*/gtk-theme-name=$gtk_theme/" "$ini"
        sed -i "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$icon_theme/" "$ini"
        sed -i "s/^gtk-font-name=.*/gtk-font-name=$gtk_font/" "$ini"
        echo "Updated $ini"
      fi
    done
    
    local gtk4_theme_dir="$HOME/.themes/$gtk_theme/gtk-4.0"
    # Minimal themes ship libadwaita.css (overrides only); others link gtk.css.
    local gtk4_light_src="gtk.css"
    local gtk4_dark_src="gtk-dark.css"
    if [ -e "$gtk4_theme_dir/libadwaita.css" ]; then
      gtk4_light_src="libadwaita.css"
      gtk4_dark_src="libadwaita.css"
    fi
    local gtk4_missing=0
    for gtk4_target in "$gtk4_light_src" "$gtk4_dark_src"; do
      [ -e "$gtk4_theme_dir/$gtk4_target" ] || gtk4_missing=1
    done
    if [ "$gtk4_missing" -ne 0 ]; then
      echo "Warning: $gtk4_theme_dir is missing $gtk4_light_src or $gtk4_dark_src; keeping existing GTK4 files. Run $HOME/.config/quickshell/scripts/install-ui-suite.sh to rebuild the theme."
    else
      mkdir -p "$HOME/.config/gtk-4.0"
      rm -f "$HOME/.config/gtk-4.0/gtk.css" "$HOME/.config/gtk-4.0/gtk-dark.css"
      rm -rf "$HOME/.config/gtk-4.0/assets"

      ln -s "$gtk4_theme_dir/$gtk4_light_src" "$HOME/.config/gtk-4.0/gtk.css"
      ln -s "$gtk4_theme_dir/$gtk4_dark_src" "$HOME/.config/gtk-4.0/gtk-dark.css"
      if [ -e "$gtk4_theme_dir/assets" ]; then
        ln -s "$gtk4_theme_dir/assets" "$HOME/.config/gtk-4.0/assets"
      fi
      echo "Created GTK4/Libadwaita symlinks to ~/.themes/$gtk_theme/gtk-4.0"
    fi
    
    if command -v kvantummanager &>/dev/null; then
      echo "Running kvantummanager --set $qt_theme..."
      kvantummanager --set "$qt_theme" && echo "kvantummanager OK" || echo "kvantummanager FAILED"
    fi

    local qt6conf="$HOME/.config/qt6ct/qt6ct.conf"
    if [ -f "$qt6conf" ]; then
      sed -i "s/^icon_theme=.*/icon_theme=$icon_theme/" "$qt6conf"
      sed -i "s/^style=.*/style=$qt_style/" "$qt6conf"
      sed -i "s|^fixed=.*|fixed=\"$qt_fixed_font\"|" "$qt6conf"
      sed -i "s|^general=.*|general=\"$qt_general_font\"|" "$qt6conf"
      # Minimal themes carry their own palette; never let a stale custom
      # palette override it, and add the key when the file predates it.
      if grep -q '^custom_palette=' "$qt6conf"; then
        sed -i "s/^custom_palette=.*/custom_palette=false/" "$qt6conf"
      elif grep -q '^\[Appearance\]' "$qt6conf"; then
        sed -i '/^\[Appearance\]/a custom_palette=false' "$qt6conf"
      else
        printf '\n[Appearance]\ncustom_palette=false\n' >>"$qt6conf"
      fi
      echo "Updated $qt6conf: icon_theme=$icon_theme, style=$qt_style, custom_palette=false, fonts=$qt_general_font / $qt_fixed_font"
    fi
    
    killall nautilus 2>/dev/null && echo "killed nautilus" || echo "no nautilus"
    
    echo "Verifying: color-scheme=$(gsettings get org.gnome.desktop.interface color-scheme) gtk-theme=$(gsettings get org.gnome.desktop.interface gtk-theme)"
  }

  sync_mode() {
    local mode="$1"
    local gtk_theme="Minimal-Light"
    local icon_theme="Minimal-Light-Icons"
    local qt_theme="Minimal-Light"
    local gtk_font="Roboto Flex 13"
    local qt_fixed_font="Google Sans Code,14,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular,0,0"
    local qt_general_font="Roboto Flex,13,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular,0,0"

    if [ "$mode" = "dark" ]; then
      gtk_theme="Minimal-Dark"
      icon_theme="Minimal-Dark-Icons"
      qt_theme="Minimal-Dark"
    fi

    # Minimal themes: re-render accent from the active Matugen primary.
    # A failed build keeps the previous theme files.
    "$HOME/Projects/minimal-gtk/bin/build" || echo "Warning: Minimal GTK build failed; keeping existing theme files."
    "$HOME/Projects/minimal-icons/bin/build" || echo "Warning: Minimal icons build failed; keeping existing theme files."
    "$HOME/Projects/minimal-kvantum/bin/build" || echo "Warning: Minimal Kvantum build failed; keeping existing theme files."

    apply_theme "$gtk_theme" "$icon_theme" "$qt_theme" "$gtk_font" "$qt_fixed_font" "$qt_general_font"
    "$HOME/.local/bin/sync-terminal-theme.sh" "$mode" ""
  }

  if [ "$MODE" = "auto" ]; then
    echo "Auto-detecting from wallpaper..."
    DETECTED=$("$HOME/.local/bin/auto-detect-theme.sh")
    echo "Detected: $DETECTED"
    if [ "$DETECTED" = "light" ]; then
      gsettings set org.gnome.desktop.interface color-scheme "'prefer-light'"
      sync_mode "light"
    elif [ "$DETECTED" = "dark" ]; then
      gsettings set org.gnome.desktop.interface color-scheme "'prefer-dark'"
      sync_mode "dark"
    else
      gsettings set org.gnome.desktop.interface color-scheme 'default'
      echo "Could not detect wallpaper, set color-scheme=default"
    fi
  elif [ "$MODE" = "light" ]; then
    gsettings set org.gnome.desktop.interface color-scheme "'prefer-light'"
    sync_mode "light"
  elif [ "$MODE" = "dark" ]; then
    gsettings set org.gnome.desktop.interface color-scheme "'prefer-dark'"
    sync_mode "dark"
  fi
  
  echo "=== $(date) DONE ==="
} >>"$theme_state_dir/sync-theme-mode.log" 2>&1
