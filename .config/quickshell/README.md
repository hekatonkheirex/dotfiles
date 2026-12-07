# Quickshell desktop shell

A [Quickshell](https://quickshell.outfoxxed.me/) shell for **Niri** (Mango also works), with a terminal-inspired look. One QML tree provides the top bar, quick settings, the calendar popover, settings, launcher, power menu, lock screen, notifications and OSD.

## Screenshots

Capture the current shell with `bash scripts/screenshots.sh` (needs an empty Niri workspace and a running shell).

## What it does

| Surface | File | Notes |
|---|---|---|
| Top bar | `bar/TopBar.qml`, `bar/topbar/` | One 30 px bar: a launcher button and the workspaces on the left, the clock (`Dec 07, 11:42`) centered with the weather beside it, and the tray and one status button (Wi-Fi name, volume, battery) on the right. Click a workspace to focus it, right click to move the focused window there, or scroll to step. OpenMono for text, OpenMono Nerd for glyphs. |
| Quick settings | `bar/QuickSettingsPopup.qml`, `bar/quicksettings/` | One panel under the status button: battery, settings, lock and power shortcuts, volume, microphone and brightness sliders, and toggle tiles for Wi-Fi (chevron opens the networks window), VPN, Bluetooth (chevron opens the Bluetooth window: connected devices, scan and pair), Airplane Mode, Dark Style and Do Not Disturb. Scroll the button for volume, middle click to mute, right click for the mixer. |
| Calendar popover | `bar/CalendarPopup.qml` | The calendar (month grid, day events from your Google or iCloud ICS links, and the weather) opens under the clock. |
| Settings | `bar/SettingsPopup.qml`, `bar/settings/` | One centered panel with every section (General, Appearance, Display & Input, Lock & Power, Notifications) on a single scrolling page. The list on the left jumps to a section and follows the scroll; Ctrl+PageUp/PageDown jump between sections. |
| Launcher | `bar/LauncherPopup.qml`, `config/launcher/` | Raycast-style root search: apps, calculator, quicklinks, snippets, windows, emoji (`:`), action panel (`Ctrl+K`). `>` shell actions, `;` clipboard history, `@` wallpapers. See [docs/launcher.md](docs/launcher.md). |
| Wallpaper filmstrip | `bar/WallpaperFilmstrip.qml` | Full-width picker, opened by `@` or `ipc wallpapers`. |
| Power menu | `bar/PowerMenu.qml`, `bar/powermenu/` | Command list with confirmation. |
| Lock screen | `bar/LockScreen.qml` | PAM and fingerprint, compositor session lock. |
| Notifications | `bar/NotificationToast.qml` | Toast stack, Do Not Disturb, quiet hours. No history store. |
| OSD | `bar/OsdOverlay.qml` | Bottom-centered overlay: volume, brightness, mic, airplane, bluetooth, keyboard backlight. |
| Networks window | `bar/NetworksWindow.qml`, `bar/networks/` | Wi-Fi list, connect, forget, bandwidth, ping, DATASYSTEMS VPN control. |
| Tray | `bar/topbar/TrayIcons.qml` | Tray apps show their icons directly on the top bar. Left and middle click invoke app actions; right click opens the app menu. |

Battery alerts (20% and 10%) live in `shell.qml`.

### DATASYSTEMS VPN

The networks window's VPN button uses `scripts/datasystems-vpn.py` to activate the local `DATASYSTEMS-VPN` FortiSSLVPN profile through NetworkManager. A masked YAD dialog requests the VPN password; no terminal or sudo is launched. The password is sent to `nmcli` through an anonymous stdin pipe, never a command-line argument or a temporary file. The helper sets the profile's `password-flags=2` (not saved) before activation. Gateway, username, certificate pin and routing remain owned by the existing NetworkManager profile. Only configure a certificate pin after verifying it with the administrator. Normal NetworkManager/polkit authorization still applies.

Clicking while the profile is connected opens a graphical disconnect confirmation. Canceling either dialog leaves the connection unchanged. Disconnect targets the profile UUID, never a process name or PID; manually launched OpenFortiVPN tunnels must be stopped in their original terminal. An operation lock prevents concurrent password dialogs. `vpn on` means NetworkManager reports the profile activated; `vpn...` indicates a pending dialog, activation or deactivation. The bar detects other NetworkManager VPNs separately. Status refresh follows the existing network monitor and ten-second fallback.

Requires `python3`, `yad`, `nmcli`, `networkmanager-fortisslvpn`, `openfortivpn` and `notify-send`, plus the configured local profile. Missing/invalid profile data produces an error rather than using a fallback account or server. Validate without changing the tunnel using `python3 scripts/datasystems-vpn.py status`; safety regressions are in `scripts/tests/test_datasystems_vpn.py` (`python3 -m pytest -q scripts/tests/test_datasystems_vpn.py`).

After a PPP upgrade, rebuild the AUR `networkmanager-fortisslvpn` package against the installed PPP version. A journal error such as “plugin is for pppd version 2.5.4, this is 2.5.5” means the plugin binary is incompatible; VPN credentials may authenticate successfully while tunnel setup still fails.


## Layout

```
shell.qml            entry point: ShellRoot, IPC, popup wiring, battery alert
settings.json        persisted preferences (JsonAdapter, config/Settings.qml; personal state, not tracked)
colorscheme          terminal palette selector read by ~/.local/bin/sync-terminal-theme.sh
config/              singletons (Config, Colors, Settings, *Service) and pure *.js models
config/launcher/     launcher providers and ranking (pure JS), see docs/launcher.md
bar/                 windows and their parts (one subdirectory per surface)
scripts/             triggers, theme/wallpaper sync, helpers, render checks
scripts/niri_config/ python CLI that reads and writes niri kdl (Display & Input tab)
bin/desktop-parser.py  .desktop entries to JSON for the launcher
tests/               node wiring/model tests and QML render harnesses
```

`config/Config.qml` holds fixed layout, type and motion tokens. `config/Settings.qml` holds values that survive a restart. `config/Colors.qml` resolves semantic roles from the Matugen cache (Live) or a fixed palette from `config/PaletteCatalog.js`.

`spacingScale`, `fontPixelSize`, `iconSize` and `reduceMotion` have no UI; edit them in `settings.json`.

## Running it

`~/.config/systemd/user/quickshell.service` starts `/usr/bin/quickshell`, which loads `~/.config/quickshell/shell.qml`. QML edits go live on save. Restart after editing: `systemctl --user restart quickshell.service`.

`quickshell-gpu-watchdog.service` restarts the shell when the i915 render context is lost. `qs-rss-monitor.service` logs memory to `~/.cache/qs-rss/progress.log`.

## Triggers and IPC

Niri binds call `scripts/launcher`, `quickmenu`, `settings`, `lock` and `emit-trigger`. These write a name into `$XDG_RUNTIME_DIR/quickshell` (mode 0700), which `bar/FileTrigger.qml` watches with one `inotifywait`.

| Trigger file | Action |
|---|---|
| `qslauncher-trigger` | toggle launcher |
| `qsquickmenu-trigger` | toggle power menu |
| `qssettings-trigger`, `qscommandcenter-trigger` | toggle Settings |
| `qslock-trigger` | lock |
| `qsosd-vol`, `-bright`, `-mic`, `-airplane`, `-bluetooth` | show that OSD |

`qs ipc call shell <function>`:

| Function | Effect |
|---|---|
| `launcher`, `quickmenu`, `quicksettings`, `settings`, `lock` | toggle or activate |
| `popup <name>` | toggle `quickmenu`, `quicksettings`, `bluetooth`, `launcher`, `calendar`, `settings`, or `networks`; `false` for an unknown name |
| `wallpapers`, `randomWallpaper` | filmstrip, random wallpaper |
| `reloadPalette` | re-read the Matugen cache |
| `dismissPopups`, `currentPopup`, `lockSecure` | state and helpers used by scripts |
| `settingsTab <n>` (scroll Settings to section n), `forgetPrompt <name>`, `barState` | dev and test probes |

## Theme pipeline

`apply-wallpaper.sh` sets the wallpaper (awww), then `sync-active-palette.sh` renders the Matugen cache and runs `~/.local/bin/generate-all-themes.sh` and `sync-theme-mode.sh` for GTK, Qt, Kvantum, kitty, btop and niri. Fixed palettes (Terminal, Catppuccin, Gruvbox, TokyoNight, Nord, Dracula, Rosé Pine, Everforest, Kanagawa, Solarized, Vapourwave, Synthwave, Monokai, Oxocarbon, Claude) are exported through the same path. `sync-theme-mode-locked.sh` serializes concurrent syncs through `theme-sync-lock.sh`. The Settings Appearance tab starts the sync through `Colors.runPaletteSync()`, so the run survives closing Settings. `generate-all-themes.sh` rebuilds icons, Kvantum and GTK/Qt only.

Regeneration requires the four `material3-expressive-{shared,theme,icons,kvantum}` source checkouts, even when their generated themes are already installed. Both the installer and regeneration use `UI_THEME_PROJECTS_DIR`, defaulting to `~/Projects`. Set it in the session environment if Quickshell should use a different directory for wallpaper-triggered rebuilds.

`install-ui-suite.sh` and `verify-ui-suite.sh` install and check the external Material 3 companions at user level. Both installation and regeneration stop before running generators if any checkout is dirty or at the wrong commit, without modifying it. The installer's `--projects-dir` option overrides the directory for that invocation only.

## Checks

```
bash scripts/check.sh      # everything below
node tests/<area>/<name>.test.mjs
bash scripts/qmllint-gate.sh
bash scripts/<surface>-render.sh        # scratch HOME, fails on QML errors or overflow
bash scripts/popup-ipc-check.sh         # against the live shell
python3 scripts/qs-rss-report.py        # MB/hour per PID from the rss log; exit 1 on growth
```

Memory: a fresh shell sits near 230 MB RSS (130 MB anonymous). Hot reload inflates the process by tens of MB, so restart before measuring. No per-open leak was found in popup open/close loops.

## Dependencies

Quickshell, Qt 6, Niri, Python 3, WirePlumber (`wpctl`), `brightnessctl`, UPower, fprintd, NetworkManager (`nmcli`), `bluetoothctl`, Matugen, awww, ImageMagick, cava, swayidle, `inotify-tools`, cliphist, wl-clipboard, grim, slurp, libnotify. Optional: `playerctl` (media keys), `pavucontrol`, `jq`, `lm_sensors`.

## License

GPL-3.0, see `LICENSE`.
