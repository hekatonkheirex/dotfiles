#!/bin/bash
set -euo pipefail

source "$HOME/.config/quickshell/scripts/theme-sync-lock.sh"
source "$HOME/.config/quickshell/scripts/theme-sources.sh"

theme_require_sources

echo "Regenerating minimal GTK, icon and Kvantum themes from the current Matugen palette..."

notify-send -a "Theme Generator" "Initializing theme reloading..." "Regenerating from matugen palette"

generation_failed=0
for name in "${theme_projects[@]}"; do
  if ! (cd -- "$theme_projects_dir/$name" && bin/build); then
    generation_failed=1
  fi
done
if ! "$HOME/.local/bin/sync-strata-accent.sh"; then
  generation_failed=1
fi
if (( generation_failed )); then
  printf 'Minimal theme regeneration failed.\n' >&2
  exit 1
fi

notify-send -a "Theme Generator" "Finished theme regeneration." "Minimal theme outputs regenerated"
echo "Minimal theme outputs regenerated successfully."
