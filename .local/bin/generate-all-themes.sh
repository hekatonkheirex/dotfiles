#!/bin/bash
set -euo pipefail

source "$HOME/.config/quickshell/scripts/theme-sync-lock.sh"
source "$HOME/.config/quickshell/scripts/theme-sources.sh"

for source_pin in "${theme_source_pins[@]}"; do
  theme_check_checkout "$theme_projects_dir/${source_pin%%:*}" "${source_pin#*:}"
done

echo "Regenerating all Material 3 Expressive themes from current matugen palette..."

notify-send -a "Theme Generator" "Initializing theme reloading..." "Regenerating from matugen palette"

# Run the 2 simple generators in parallel, then the theme generator separately
# (theme needs sassc/glib which may re-exec in nix-shell)
(
  cd -- "$theme_projects_dir/material3-expressive-icons" && python3 generate.py
) &
icons_pid=$!
(
  cd -- "$theme_projects_dir/material3-expressive-kvantum" && python3 generate.py
) &
kvantum_pid=$!
generation_failed=0
wait "$icons_pid" || generation_failed=1
wait "$kvantum_pid" || generation_failed=1
if (( generation_failed )); then
  printf 'Icon or Kvantum generation failed; theme regeneration incomplete.\n' >&2
  exit 1
fi

echo "Running theme generator (may take a while)..."
cd -- "$theme_projects_dir/material3-expressive-theme" && python3 generate.py

notify-send -a "Theme Generator" "Finished theme regeneration." "All theme outputs regenerated"

echo "All theme outputs regenerated successfully."
