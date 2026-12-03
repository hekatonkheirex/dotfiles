#!/usr/bin/env bash
set -euo pipefail

script_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
projects_dir=${UI_THEME_PROJECTS_DIR:-$HOME/Projects}
github_owner=${UI_THEME_GITHUB_OWNER:-hekatonkheirex}
dry_run=0

usage() {
  cat <<'EOF'
Usage: install-ui-suite.sh [options]

Clone and install the palette-driven Matugen desktop companions without storing
their generated theme sources in yadm. Existing checkouts are reused only when
clean and at the pinned commit.

Options:
  --projects-dir PATH  Theme checkout directory (default: ~/Projects)
  --github-owner NAME  GitHub owner (default: hekatonkheirex)
  --dry-run            Print clones and commands without changing the system
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --projects-dir)
      [[ -n ${2:-} ]] || { printf '%s\n' 'Missing value for --projects-dir.' >&2; exit 2; }
      projects_dir=$2
      shift 2
      ;;
    --github-owner)
      [[ -n ${2:-} ]] || { printf '%s\n' 'Missing value for --github-owner.' >&2; exit 2; }
      github_owner=$2
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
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

repo_url() {
  printf 'https://github.com/%s/%s.git' "$github_owner" "$1"
}

die() {
  printf 'UI suite installation failed: %s\n' "$1" >&2
  exit 1
}

# Companion repositories are pinned to the commits in pinned_commit. A shallow
# fetch of the exact commit keeps generated themes reproducible while generate.py
# still runs from the checkout.
pinned_commit() {
  case "$1" in
    material3-expressive-shared) printf '%s' 'b60b828c9b6d746bc467c5859e959d0d4116cb53' ;;
    material3-expressive-theme) printf '%s' '60e0ca248eaf5b965ec45d37976be52d3f22b5cf' ;;
    material3-expressive-icons) printf '%s' 'c9254e63f8f7d230fde2489c5ad641301ad7ecd6' ;;
    material3-expressive-kvantum) printf '%s' '56464c507192ab9de17d0a4075bb7f21dcfaa1af' ;;
    *) return 1 ;;
  esac
}

clone_repo() {
  local name=$1
  local destination="$projects_dir/$name"
  local pin
  if ! pin=$(pinned_commit "$name"); then
    die "no pinned commit configured for $name"
  fi

  if [[ -e "$destination" || -L "$destination" ]]; then
    [[ -d "$destination/.git" || -f "$destination/.git" ]] ||
      die "$destination exists but is not a Git checkout"
    if (( dry_run )); then
      printf '[dry-run] require a clean checkout at %s in %s\n' "$pin" "$destination"
      return
    fi
    local head changes
    head=$(git -C "$destination" rev-parse --verify HEAD) ||
      die "could not resolve HEAD in $destination"
    [[ "$head" == "$pin" ]] ||
      die "$destination is at $head, expected pinned commit $pin. Checkout left untouched."
    changes=$(git --no-optional-locks -C "$destination" status --porcelain=v1 --untracked-files=all --ignore-submodules=none) ||
      die "could not check working tree in $destination"
    [[ -z "$changes" ]] ||
      die "$destination has local changes. Commit or move them before retrying. Checkout left untouched."
    printf 'Using clean checkout at pinned commit: %s\n' "$destination"
    return
  fi
  if (( dry_run )); then
    printf '[dry-run] git init %s; git remote add origin %s; git fetch --depth 1 origin %s; git checkout -q FETCH_HEAD\n' \
      "$destination" "$(repo_url "$name")" "$pin"
    return
  fi

  mkdir -p "$projects_dir" "$destination"
  git init -q "$destination"
  git -C "$destination" remote add origin "$(repo_url "$name")"
  if ! git -C "$destination" fetch --depth 1 origin "$pin"; then
    if [[ -n "$projects_dir" && "$destination" == "$projects_dir/$name" && -d "$destination" ]]; then
      rm -rf -- "$destination"
    fi
    die "could not fetch $name at $pin from $(repo_url "$name")"
  fi
  git -C "$destination" checkout -q FETCH_HEAD
}

run_step() {
  local label=$1
  local directory=$2
  shift 2

  if (( dry_run )); then
    printf '[dry-run] %s: (cd %s && ' "$label" "$directory"
    printf '%q ' "$@"
    printf ')\n'
    return
  fi

  printf '\n==> %s\n' "$label"
  (cd "$directory" && "$@")
}

if (( ! dry_run )); then
  command -v git >/dev/null 2>&1 || die 'git is required'
  command -v python3 >/dev/null 2>&1 || die 'python3 is required'
fi

repos=(
  material3-expressive-shared
  material3-expressive-theme
  material3-expressive-icons
  material3-expressive-kvantum
)

for repo in "${repos[@]}"; do
  clone_repo "$repo"
done

# Build the shared engine's palette-driven GTK, icon and Qt outputs.
run_step 'Material 3 GTK theme' "$projects_dir/material3-expressive-theme" python3 generate.py
run_step 'Material 3 icon themes' "$projects_dir/material3-expressive-icons" python3 generate.py
run_step 'Material 3 Kvantum themes' "$projects_dir/material3-expressive-kvantum" python3 generate.py


sync_script="$script_dir/sync-theme-mode-locked.sh"
if [[ -x "$sync_script" ]]; then
  if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} || -n ${WAYLAND_DISPLAY:-} ]]; then
    run_step 'Active theme synchronization' "$HOME" bash "$sync_script" auto --quiet
  else
    printf 'Warning: no graphical session detected; run %s after login.\n' "$sync_script"
  fi
else
  printf 'Warning: theme synchronizer not found: %s\n' "$sync_script" >&2
fi

if (( dry_run )); then
  printf '[dry-run] UI suite verification\n'
else
  run_step 'UI suite verification' "$script_dir" bash "$script_dir/verify-ui-suite.sh"
fi

printf '\nUI suite installation completed. Theme sources remain in %s and are not stored in yadm.\n' "$projects_dir"
