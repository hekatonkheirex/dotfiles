#!/usr/bin/env bash
# Gate: sync-active-palette.sh --terminal-only renders the OpenShell FZF theme in
# both modes, uses the semantic cache accents, and keeps the other terminal
# writers running when one writer fails.
set -euo pipefail

here="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../sync-active-palette.sh"
source_home="$HOME"
source_bin="$source_home/.local/bin/openshell-palette"
source_palette_dir="$source_home/Projects/openshell-gtk/src"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

[[ -x "$source_bin" ]] || fail "missing $source_bin"
[[ -r "$source_palette_dir/palette-dark.css" ]] || fail "missing dark palette source"
[[ -r "$source_palette_dir/palette-light.css" ]] || fail "missing light palette source"
command -v jq >/dev/null 2>&1 || fail "jq is required"

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

create_home() {
  local home=$1
  local runtime=$2

  mkdir -p -- \
    "$home/Projects/openshell-gtk/src" \
    "$home/.cache/matugen" \
    "$home/.config/quickshell" \
    "$home/.local/bin" \
    "$home/.config/fzf" \
    "$runtime"

  cp -- "$source_palette_dir/palette-dark.css" "$source_palette_dir/palette-light.css" \
    "$home/Projects/openshell-gtk/src/"
  cp -- "$source_bin" "$home/.local/bin/openshell-palette"
  chmod 755 -- "$home/.local/bin/openshell-palette"

  printf 'matugen\n' >"$home/.config/quickshell/colorscheme"
  cat >"$home/.cache/matugen/current_palette.json" <<'JSON'
{
  "_seed": "openshell-fzf-test",
  "scheme-expressive": {
    "dark": {"primary": "#a1b2c3", "on_primary": "#010203"},
    "light": {"primary": "#bada55", "on_primary": "#111111"}
  }
}
JSON
  chmod 700 -- "$runtime"
}

# Extra arguments are env assignments. Later assignments win, so a caller can
# override PATH or OPENSHELL_PALETTE_BIN for a single run.
run_sync() {
  local home=$1
  local runtime=$2
  shift 2

  env -i \
    HOME="$home" \
    XDG_RUNTIME_DIR="$runtime" \
    PATH="$source_home/.local/bin:/usr/local/bin:/usr/bin:/bin" \
    MATUGEN_CACHE="$home/.cache/matugen/current_palette.json" \
    QS_THEME_SYNC_LOCK_HELD=1 \
    "$@" \
    bash "$script" --terminal-only dark
}

assert_fzf_opts() {
  local home=$1
  local mode=$2
  local expected=$3
  local theme="$home/.config/fzf/matugen-$mode.sh"
  local actual

  [[ -f "$theme" ]] || fail "missing $theme"
  bash -n "$theme" || fail "$theme is not valid shell"

  actual="$(bash -c 'source "$1"; printf "%s" "$FZF_DEFAULT_OPTS"' _ "$theme")"
  [[ "$actual" == "$expected" ]] || {
    printf 'expected: %s\nactual:   %s\n' "$expected" "$actual" >&2
    fail "$mode FZF options changed"
  }
}

DARK_OPTS='--color=bg:#0c0c0c,bg+:#242424,fg:#dbdbdb,fg+:#dbdbdb,hl:#a1b2c3,hl+:#a1b2c3,info:#8f8f8f,prompt:#a1b2c3,pointer:#a1b2c3,marker:#f5a742,spinner:#a1b2c3,header:#8f8f8f,border:#2e2e2e,label:#8f8f8f,query:#dbdbdb,disabled:#6a6a6a'
LIGHT_OPTS='--color=bg:#fbfbfb,bg+:#eeeeee,fg:#3a3a3a,fg+:#3a3a3a,hl:#bada55,hl+:#bada55,info:#6b6b6b,prompt:#bada55,pointer:#bada55,marker:#b86e00,spinner:#bada55,header:#6b6b6b,border:#e0e0e0,label:#6b6b6b,query:#3a3a3a,disabled:#888888'

# Render both modes from a valid cache and check exact FZF options.
home="$tmp/home"
runtime="$tmp/runtime"
create_home "$home" "$runtime"
run_sync "$home" "$runtime"

assert_fzf_opts "$home" dark "$DARK_OPTS"
assert_fzf_opts "$home" light "$LIGHT_OPTS"

# Atomic writes must not leave temporary files behind.
leftovers="$(find "$home/.config/fzf" -maxdepth 1 -name '*.tmp.*' -print -quit)"
[[ -z "$leftovers" ]] || fail "temporary FZF file left behind: $leftovers"

# A failure in the FZF writer must make the command fail without stopping the
# writers that already ran.
home_fzf_fail="$tmp/home-fzf-fail"
runtime_fzf_fail="$tmp/runtime-fzf-fail"
bin_fzf_fail="$tmp/bin-fzf-fail"
create_home "$home_fzf_fail" "$runtime_fzf_fail"
mkdir -p -- "$bin_fzf_fail"
real_mktemp="$(command -v mktemp)"
cat >"$bin_fzf_fail/mktemp" <<EOF
#!/usr/bin/env bash
case "\${1:-}" in
  */.config/fzf/*) exit 1 ;;
esac
exec "$real_mktemp" "\$@"
EOF
chmod 755 -- "$bin_fzf_fail/mktemp"

set +e
run_sync "$home_fzf_fail" "$runtime_fzf_fail" \
  "PATH=$bin_fzf_fail:$source_home/.local/bin:/usr/local/bin:/usr/bin:/bin" \
  >"$tmp/fzf-fail.out" 2>"$tmp/fzf-fail.err"
status=$?
set -e
[[ $status -eq 2 ]] || fail "FZF writer failure returned $status, expected 2"
[[ -f "$home_fzf_fail/.config/kitty/matugen-dark.conf" ]] || fail "kitty stopped after FZF failure"
[[ -f "$home_fzf_fail/.config/starship/matugen-dark.toml" ]] || fail "starship stopped after FZF failure"
[[ -f "$home_fzf_fail/.config/btop/themes/openshell-dark.theme" ]] || fail "btop stopped after FZF failure"
[[ ! -e "$home_fzf_fail/.config/fzf/matugen-dark.sh" ]] || fail "failed FZF writer left an output"
grep -q 'Matugen terminal refresh failed.' "$tmp/fzf-fail.err" || fail "missing refresh failure message"

# A failure in the first writer must not stop the later writers. This is the
# property the per-writer aggregation exists to guarantee.
home_kitty_fail="$tmp/home-kitty-fail"
runtime_kitty_fail="$tmp/runtime-kitty-fail"
bin_kitty_fail="$tmp/bin-kitty-fail"
create_home "$home_kitty_fail" "$runtime_kitty_fail"
mkdir -p -- "$bin_kitty_fail"
cat >"$bin_kitty_fail/mktemp" <<EOF
#!/usr/bin/env bash
case "\${1:-}" in
  */.config/kitty/*) exit 1 ;;
esac
exec "$real_mktemp" "\$@"
EOF
chmod 755 -- "$bin_kitty_fail/mktemp"

set +e
run_sync "$home_kitty_fail" "$runtime_kitty_fail" \
  "PATH=$bin_kitty_fail:$source_home/.local/bin:/usr/local/bin:/usr/bin:/bin" \
  >"$tmp/kitty-fail.out" 2>"$tmp/kitty-fail.err"
status=$?
set -e
[[ $status -eq 2 ]] || fail "kitty writer failure returned $status, expected 2"
[[ ! -e "$home_kitty_fail/.config/kitty/matugen-dark.conf" ]] || fail "failed kitty writer left an output"
[[ -f "$home_kitty_fail/.config/starship/matugen-dark.toml" ]] || fail "starship did not run after kitty failure"
[[ -f "$home_kitty_fail/.config/btop/themes/openshell-dark.theme" ]] || fail "btop did not run after kitty failure"
[[ -f "$home_kitty_fail/.config/fzf/matugen-dark.sh" ]] || fail "FZF did not run after kitty failure"

# A palette producer that fails for one mode must not trip set -u or stop the
# other mode. The light writers should fail, the dark writers should finish.
home_palette_fail="$tmp/home-palette-fail"
runtime_palette_fail="$tmp/runtime-palette-fail"
bin_palette_fail="$tmp/bin-palette-fail"
create_home "$home_palette_fail" "$runtime_palette_fail"
mkdir -p -- "$bin_palette_fail"
cat >"$bin_palette_fail/openshell-palette" <<EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == "light" ]]; then
  exit 1
fi
exec "$source_bin" "\$@"
EOF
chmod 755 -- "$bin_palette_fail/openshell-palette"

set +e
run_sync "$home_palette_fail" "$runtime_palette_fail" \
  "OPENSHELL_PALETTE_BIN=$bin_palette_fail/openshell-palette" \
  >"$tmp/palette-fail.out" 2>"$tmp/palette-fail.err"
status=$?
set -e
[[ $status -eq 2 ]] || fail "light palette producer failure returned $status, expected 2"
for light_output in \
  ".config/kitty/matugen-light.conf" \
  ".config/starship/matugen-light.toml" \
  ".config/btop/themes/openshell-light.theme" \
  ".config/fzf/matugen-light.sh"; do
  [[ ! -e "$home_palette_fail/$light_output" ]] || fail "failed light writer left $light_output"
done
for dark_output in \
  ".config/kitty/matugen-dark.conf" \
  ".config/starship/matugen-dark.toml" \
  ".config/btop/themes/openshell-dark.theme" \
  ".config/fzf/matugen-dark.sh"; do
  [[ -f "$home_palette_fail/$dark_output" ]] || fail "dark writer stopped after light palette failure: $dark_output"
done

# A failure at the atomic rename stage must not leave temporary outputs.
home_mv_fail="$tmp/home-mv-fail"
runtime_mv_fail="$tmp/runtime-mv-fail"
bin_mv_fail="$tmp/bin-mv-fail"
create_home "$home_mv_fail" "$runtime_mv_fail"
mkdir -p -- "$bin_mv_fail"
real_mv="$(command -v mv)"
cat >"$bin_mv_fail/mv" <<EOF
#!/usr/bin/env bash
case "\$*" in
  *.tmp.*) exit 1 ;;
esac
exec "$real_mv" "\$@"
EOF
chmod 755 -- "$bin_mv_fail/mv"

set +e
run_sync "$home_mv_fail" "$runtime_mv_fail" \
  "PATH=$bin_mv_fail:$source_home/.local/bin:/usr/local/bin:/usr/bin:/bin" \
  >"$tmp/mv-fail.out" 2>"$tmp/mv-fail.err"
status=$?
set -e
[[ $status -eq 2 ]] || fail "rename failure returned $status, expected 2"
leftovers="$(find "$home_mv_fail" -name '*.tmp.*' -print -quit)"
[[ -z "$leftovers" ]] || fail "temporary output left after rename failure: $leftovers"
grep -q 'Matugen terminal refresh failed.' "$tmp/mv-fail.err" || fail "missing rename failure message"

printf 'PASS openshell-fzf-theme\n'
