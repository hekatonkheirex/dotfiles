#!/usr/bin/env bash
set -euo pipefail

script_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$script_dir/.."

qmllint shell.qml \
  config/*.qml \
  bar/*.qml \
  bar/settings/*.qml \
  bar/primitives/*.qml \
  bar/calendar/*.qml \
  bar/quicksettings/*.qml \
  bar/controls/*.qml \
  bar/topbar/*.qml \
  bar/powermenu/*.qml \
  bar/networks/*.qml
