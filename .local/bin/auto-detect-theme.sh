#!/bin/bash
# Analyzes current wallpaper brightness and outputs "light" or "dark"

# awww query prints the full path (cache parsing via strings breaks on non-ASCII names).
WALLPAPER=$(awww query 2>/dev/null | sed -n 's/.*currently displaying: image: //p' | head -1)

if [ -z "$WALLPAPER" ] || [ ! -f "$WALLPAPER" ]; then
  echo "auto"
  exit 0
fi

# Get mean pixel value via ImageMagick (0-65535)
MEAN=$(magick identify -format "%[mean]" "$WALLPAPER" 2>/dev/null)

if [ -z "$MEAN" ]; then
  echo "auto"
  exit 0
fi

# Threshold: > 30000 (~46% brightness) → light, else dark
if [ "${MEAN%.*}" -gt 30000 ] 2>/dev/null; then
  echo "light"
else
  echo "dark"
fi
