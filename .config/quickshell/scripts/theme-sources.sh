# Shared by the theme installer and palette regeneration.
theme_projects_dir=${UI_THEME_PROJECTS_DIR:-$HOME/Projects}
theme_projects=(
  openshell-gtk
  openshell-icons
  openshell-kvantum
)

theme_require_sources() {
  local name destination
  for name in "${theme_projects[@]}"; do
    destination="$theme_projects_dir/$name"
    if [[ ! -x "$destination/bin/build" || ! -x "$destination/bin/install" ]]; then
      printf 'Missing theme source: %s. Expected executable bin/build and bin/install.\n' "$destination" >&2
      return 1
    fi
  done
}
