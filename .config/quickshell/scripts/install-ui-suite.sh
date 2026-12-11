#!/usr/bin/env bash
set -euo pipefail

script_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/theme-sources.sh"
dry_run=0

usage() {
  cat <<'EOF'
Usage: install-ui-suite.sh [options]

Build and install the local OpenShell GTK, icon and Kvantum themes. The sources
stay in the projects directory and are not stored in yadm.

Options:
  --projects-dir PATH  Theme source directory (default: $UI_THEME_PROJECTS_DIR or ~/Projects)
  --dry-run            Print commands without changing the system
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --projects-dir)
      [[ -n ${2:-} ]] || { printf '%s\n' 'Missing value for --projects-dir.' >&2; exit 2; }
      theme_projects_dir=$2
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

die() {
  printf 'UI suite installation failed: %s\n' "$1" >&2
  exit 1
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
  command -v python3 >/dev/null 2>&1 || die 'python3 is required'
  theme_require_sources
fi

for name in "${theme_projects[@]}"; do
  run_step "OpenShell ${name#openshell-}" "$theme_projects_dir/$name" bin/install
done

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

printf '\nUI suite installation completed. Theme sources remain in %s and are not stored in yadm.\n' "$theme_projects_dir"
