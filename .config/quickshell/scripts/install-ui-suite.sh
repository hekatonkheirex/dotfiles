#!/usr/bin/env bash
set -euo pipefail

script_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
projects_dir=${UI_THEME_PROJECTS_DIR:-$HOME/Projects}
github_owner=${UI_THEME_GITHUB_OWNER:-hekatonkheirex}
sddm_theme_root=/usr/share/sddm/themes
dry_run=0
skip_sddm=0

usage() {
  cat <<'EOF'
Usage: install-ui-suite.sh [options]

Clone and install the palette-driven Matugen desktop companions without storing
their generated theme sources in yadm. Existing checkouts are reused as-is.

Options:
  --projects-dir PATH  Theme checkout directory (default: ~/Projects)
  --github-owner NAME  GitHub owner (default: hekatonkheirex)
  --skip-sddm          Skip SDDM theme builds, bridge, and verification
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
    --skip-sddm)
      skip_sddm=1
      shift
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

# The companion repositories are cloned from their default branch (--depth 1)
# and generate.py runs directly from that checkout. There is no pinned commit,
# so a future upstream change can alter the generated themes.
clone_repo() {
  local name=$1
  local destination="$projects_dir/$name"

  if [[ -d "$destination/.git" ]]; then
    printf 'Using existing checkout: %s\n' "$destination"
    return
  fi
  if [[ -e "$destination" ]]; then
    die "$destination exists but is not a Git checkout"
  fi
  if (( dry_run )); then
    printf '[dry-run] git clone --depth 1 %s %s\n' "$(repo_url "$name")" "$destination"
    return
  fi

  mkdir -p "$projects_dir"
  git clone --depth 1 "$(repo_url "$name")" "$destination"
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

install_sddm_dist() {
  local name=$1
  local dist_dir="$projects_dir/$name/dist"
  local themes=()
  case "$name" in
    material3-expressive-sddm)
      themes=(Material3-Expressive-Dynamic-SDDM Material3-Expressive-Dynamic-Dark-SDDM) ;;
    *) die "unmanaged SDDM source project: $name" ;;
  esac
  [[ -d "$dist_dir" && ! -L "$dist_dir" ]] || die "missing or unsafe generated SDDM output: $dist_dir"
  local item base found=0
  while IFS= read -r -d '' item; do
    [[ ! -L "$item" && ( -d "$item" || -f "$item" ) ]] || die "unsafe file in generated SDDM output: $item"
    if [[ -d "$item" && "$item" == "$dist_dir/"* && ${item#"$dist_dir/"} != */* ]]; then
      base=${item##*/}
      local allowed=0 theme
      for theme in "${themes[@]}"; do [[ "$base" == "$theme" ]] && allowed=1; done
      (( allowed )) || die "unknown theme directory in generated output: $base"
      found=1
    fi
  done < <(find "$dist_dir" -mindepth 1 -print0)
  (( found )) || die "no known theme directories in generated output: $dist_dir"
  for theme in "${themes[@]}"; do
    [[ -d "$dist_dir/$theme" && ! -L "$dist_dir/$theme" ]] || die "missing managed SDDM theme: $dist_dir/$theme"
  done

  if (( dry_run )); then
    printf '[dry-run] safely replace managed themes from %s under %s\n' "$dist_dir" "$sddm_theme_root"
    return
  fi
  command -v sudo >/dev/null 2>&1 || die 'sudo is required for system-wide SDDM themes'
  sudo bash -s -- "$dist_dir" "$sddm_theme_root" "${themes[@]}" <<'ROOT_SCRIPT'
set -euo pipefail
src=$1 root=$2; shift 2
install -d -o root -g root -m 0755 "$root"
stage=$(mktemp -d "$root/.quickshell-stage.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
for theme in "$@"; do
  cp -a -- "$src/$theme" "$stage/$theme"
  chown -R root:root "$stage/$theme"
  chmod -R u=rwX,go=rX "$stage/$theme"
done
for theme in "$@"; do
  dest="$root/$theme"
  backup="$root/.quickshell-old.$$.$theme"
  if [[ -e "$dest" || -L "$dest" ]]; then mv -- "$dest" "$backup"; fi
  if ! mv -- "$stage/$theme" "$dest"; then
    if [[ -e "$backup" || -L "$backup" ]]; then mv -- "$backup" "$dest"; fi
    exit 1
  fi
  rm -rf -- "$backup"
done
ROOT_SCRIPT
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
if (( ! skip_sddm )); then
  repos+=(material3-expressive-sddm)
fi

for repo in "${repos[@]}"; do
  clone_repo "$repo"
done

# Build the shared engine's palette-driven GTK, icon and Qt outputs.
run_step 'Material 3 GTK theme' "$projects_dir/material3-expressive-theme" python3 generate.py
run_step 'Material 3 icon themes' "$projects_dir/material3-expressive-icons" python3 generate.py
run_step 'Material 3 Kvantum themes' "$projects_dir/material3-expressive-kvantum" python3 generate.py


if (( ! skip_sddm )); then
  run_step 'Material 3 SDDM themes' "$projects_dir/material3-expressive-sddm" python3 generate.py
  install_sddm_dist material3-expressive-sddm

  run_step 'Quickshell SDDM bridge' "$script_dir" bash "$script_dir/install-sddm-integration.sh"
  run_step 'SDDM integration verification' "$script_dir" bash "$script_dir/verify-sddm-integration.sh"
fi


sync_script="$script_dir/sync-theme-mode-locked.sh"
if [[ -x "$sync_script" ]]; then
  if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} || -n ${WAYLAND_DISPLAY:-} ]]; then
    if (( skip_sddm )); then
      run_step 'Active theme synchronization' "$HOME" bash "$sync_script" auto --quiet
    else
      run_step 'Active theme and SDDM synchronization' "$HOME" bash "$sync_script" auto --quiet --sync-sddm
    fi
  else
    printf 'Warning: no graphical session detected; run %s after login.\n' "$sync_script"
  fi
else
  printf 'Warning: theme synchronizer not found: %s\n' "$sync_script" >&2
fi

if (( dry_run )); then
  printf '[dry-run] UI suite verification\n'
else
  verification_args=()
  (( skip_sddm )) && verification_args+=(--skip-sddm)
  run_step 'UI suite verification' "$script_dir" bash "$script_dir/verify-ui-suite.sh" "${verification_args[@]}"
fi

printf '\nUI suite installation completed. Theme sources remain in %s and are not stored in yadm.\n' "$projects_dir"
