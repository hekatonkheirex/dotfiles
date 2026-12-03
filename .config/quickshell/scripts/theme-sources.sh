# Shared by the theme installer and palette regeneration.
theme_projects_dir=${UI_THEME_PROJECTS_DIR:-$HOME/Projects}
theme_source_pins=(
  material3-expressive-shared:b60b828c9b6d746bc467c5859e959d0d4116cb53
  material3-expressive-theme:60e0ca248eaf5b965ec45d37976be52d3f22b5cf
  material3-expressive-icons:c9254e63f8f7d230fde2489c5ad641301ad7ecd6
  material3-expressive-kvantum:56464c507192ab9de17d0a4075bb7f21dcfaa1af
)

theme_check_checkout() {
  local destination=$1 pin=$2 dry_run=${3:-0}
  local head changes
  if [[ ! -e "$destination" && ! -L "$destination" ]]; then
    printf 'Missing theme source: %s. Restore it with install-ui-suite.sh.\n' "$destination" >&2
    return 1
  fi
  if [[ ! -d "$destination/.git" && ! -f "$destination/.git" ]]; then
    printf '%s exists but is not a Git checkout.\n' "$destination" >&2
    return 1
  fi
  if (( dry_run )); then
    printf '[dry-run] require a clean checkout at %s in %s\n' "$pin" "$destination"
    return 0
  fi
  if ! head=$(git -C "$destination" rev-parse --verify HEAD); then
    printf 'Could not resolve HEAD in %s.\n' "$destination" >&2
    return 1
  fi
  if [[ "$head" != "$pin" ]]; then
    printf '%s is at %s, expected pinned commit %s. Checkout left untouched.\n' "$destination" "$head" "$pin" >&2
    return 1
  fi
  if ! changes=$(git --no-optional-locks -C "$destination" status --porcelain=v1 --untracked-files=all --ignore-submodules=none); then
    printf 'Could not check working tree in %s.\n' "$destination" >&2
    return 1
  fi
  if [[ -n "$changes" ]]; then
    printf '%s has local changes. Commit or move them before retrying. Checkout left untouched.\n' "$destination" >&2
    return 1
  fi
}
