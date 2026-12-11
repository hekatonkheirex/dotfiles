#!/usr/bin/env bash
# Usage: config-dump.sh check [quickshell-root]
# Load a retired palette and obsolete style settings in a scratch HOME.
set -euo pipefail
mode=${1:-}
root=$(realpath "${2:-$(dirname "$0")/..}")

[ "$mode" = check ] || { echo "usage: $0 check [root]" >&2; exit 2; }
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.config/quickshell" "$home/cfg"
cp -r "$root/config" "$home/cfg/"
cp "$root/tests/config-dump/shell.qml" "$home/cfg/shell.qml"
settings="$home/.config/quickshell/settings.json"
cp "$root/tests/config-dump/retired-settings.json" "$settings"
HOME="$home" XDG_CURRENT_DESKTOP=niri XDG_SESSION_DESKTOP=niri \
  timeout 10 qs -p "$home/cfg/shell.qml" >"$home/log" 2>&1
sed -n 's/^.*DUMP //p' "$home/log" | jq -es '
  length == 1 and .[0] == {palette:"openshell", dark:false, surface:"#fbfbfb", barHeight:30}' >/dev/null
jq -e '(.colorPalette == "openshell" and .colorSource == "fixed" and .themePreference == 1 and .schemaVersion == 11)
  and (has("themeStyle") or has("powerMenuQuote") or has("powerMenuQuoteAuthor") or has("dockEnabled") or has("dockPinned") or has("clock24h") or has("calendarWeekStartsMonday") or has("weatherRefreshIntervalMinutes") or has("weatherUnits") | not)' "$settings" >/dev/null
echo "config-dump: retired settings removed"
