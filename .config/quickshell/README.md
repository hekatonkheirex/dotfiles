# Quickshell desktop shell

A [Quickshell](https://quickshell.outfoxxed.me/) shell for **Niri** (Mango also works) in the "elena" look. One QML tree provides the workspace strip, bottom bar and dock, sidebars, launcher, power menu, lock screen, notifications and OSD.

## Screenshots

| | |
|---|---|
| ![Desktop](docs/screenshots/desktop.jpg) | ![Launcher](docs/screenshots/launcher.jpg) |
| ![Home sidebar](docs/screenshots/sidebar-home.jpg) | ![Agenda sidebar](docs/screenshots/sidebar-agenda.jpg) |
| ![Media sidebar](docs/screenshots/sidebar-media.jpg) | ![Settings](docs/screenshots/settings.jpg) |
| ![Power menu](docs/screenshots/powermenu.jpg) | ![Wallpaper filmstrip](docs/screenshots/wallpapers.jpg) |

Regenerate with `bash scripts/screenshots.sh` (needs an empty niri workspace and a running shell).

## What it does

| Surface | File | Notes |
|---|---|---|
| Workspace strip | `bar/Bar.qml`, `bar/TagStripBlocks.qml` | 4 px row at the top edge, one block per niri workspace. Click focuses, right click moves the focused window there, wheel steps. |
| Bottom bar and dock | `bar/BottomBar.qml`, `bar/bottombar/` | 30 px bar: page buttons, volume, dock, clock, battery, network, tray. |
| Left sidebar | `bar/Sidebar.qml`, `bar/sidebar/` | Home, Agenda, Media pages. Also opens from the left screen edge. |
| Settings sidebar | `bar/SettingsSidebar.qml`, `bar/settings/` | Right-edge sidebar, six pages: General, Appearance, Display & Input, Bluetooth, Lock & Power, Notifications. |
| Launcher | `bar/LauncherPopup.qml`, `config/launcher/` | Raycast-style root search: apps, calculator, quicklinks, snippets, windows, emoji (`:`), action panel (`Ctrl+K`). `>` shell actions, `;` clipboard history, `@` wallpapers. See [docs/launcher.md](docs/launcher.md). |
| Wallpaper filmstrip | `bar/WallpaperFilmstrip.qml` | Full-width picker, opened by `@` or `ipc wallpapers`. |
| Power menu | `bar/PowerMenu.qml`, `bar/powermenu/` | Full-screen menu with confirmation. |
| Lock screen | `bar/LockScreen.qml` | PAM and fingerprint, compositor session lock. |
| Notifications | `bar/NotificationToast.qml` | Toast stack, Do Not Disturb, quiet hours. No history store. |
| OSD | `bar/OsdOverlay.qml` | Toast-style card above the bottom bar: volume, brightness, mic, airplane, bluetooth, keyboard backlight. |
| Networks window | `bar/NetworksWindow.qml`, `bar/networks/` | Wi-Fi list, connect, forget, bandwidth, ping, DATASYSTEMS VPN control. |
| Mic tab, tray | `bar/MicIndicator.qml`, `bar/TrayWindow.qml` | |

Battery alerts (20% and 10%) live in `shell.qml`.

### DATASYSTEMS VPN

The networks window's VPN button uses `scripts/datasystems-vpn.py` to activate the local `DATASYSTEMS-VPN` FortiSSLVPN profile through NetworkManager. A masked YAD dialog requests the VPN password; no terminal or sudo is launched. The password is sent to `nmcli` through an anonymous stdin pipe, never a command-line argument or a temporary file. The helper sets the profile's `password-flags=2` (not saved) before activation. Gateway, username, certificate pin and routing remain owned by the existing NetworkManager profile. Only configure a certificate pin after verifying it with the administrator. Normal NetworkManager/polkit authorization still applies.

Clicking while the profile is connected opens a graphical disconnect confirmation. Canceling either dialog leaves the connection unchanged. Disconnect targets the profile UUID, never a process name or PID; manually launched OpenFortiVPN tunnels must be stopped in their original terminal. An operation lock prevents concurrent password dialogs. `vpn on` means NetworkManager reports the profile activated; `vpn...` indicates a pending dialog, activation or deactivation. The bottom bar detects other NetworkManager VPNs separately. Status refresh follows the existing network monitor and ten-second fallback. The old terminal-close setting has been removed (settings schema 4).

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
| `launcher`, `quickmenu`, `settings`, `lock` | toggle or activate |
| `popup <name>` | toggle `quickmenu`, `launcher`, `sidebar`, `settings`, `networks` or `tray`; `false` for an unknown name |
| `openSidebarPage <n>` | open page `n`, close it if already open, switch otherwise |
| `wallpapers`, `randomWallpaper` | filmstrip, random wallpaper |
| `reloadPalette` | re-read the Matugen cache |
| `dismissPopups`, `currentPopup`, `lockSecure` | state and helpers used by scripts |
| `settingsTab <n>`, `forgetPrompt <name>`, `bottomBarState` | dev and test probes |

## Theme pipeline

`apply-wallpaper.sh` sets the wallpaper (awww), then `sync-active-palette.sh` renders the Matugen cache and runs `~/.local/bin/generate-all-themes.sh` and `sync-theme-mode.sh` for GTK, Qt, Kvantum, kitty, btop and niri. Fixed palettes (Elenapan, Catppuccin, Gruvbox, TokyoNight, Nord, Dracula, Rosé Pine, Everforest, Kanagawa, Solarized, Vapourwave, Synthwave, Monokai, Oxocarbon, Claude) are exported through the same path. `sync-theme-mode-locked.sh` serializes concurrent syncs through `theme-sync-lock.sh`. The Settings Appearance tab starts the sync through `Colors.runPaletteSync()`, so the run survives closing the sidebar. `generate-all-themes.sh` rebuilds icons, Kvantum and GTK/Qt only.

Regeneration requires the four `~/Projects/material3-expressive-{shared,theme,icons,kvantum}` source checkouts, even when their generated themes are already installed. Restore missing sources and rebuild user-session companions with `scripts/install-ui-suite.sh`. `generate-all-themes.sh` checks these sources and reports a failed icon or Kvantum build instead of announcing success.

`install-ui-suite.sh` and `verify-ui-suite.sh` install and check the external Material 3 companions at user level. The installer stops before generation if an existing checkout is dirty or at the wrong commit. It leaves that checkout untouched; use `--projects-dir` with a separate directory if you want to keep your local work where it is.

## Checks

```
bash scripts/check.sh      # everything below
node tests/<area>/<name>.test.mjs
bash scripts/m3-qmllint-gate.sh
bash scripts/<surface>-render.sh        # scratch HOME, fails on QML errors or overflow
bash scripts/popup-ipc-check.sh         # against the live shell
python3 scripts/qs-rss-report.py        # MB/hour per PID from the rss log; exit 1 on growth
```

Memory: a fresh shell sits near 230 MB RSS (130 MB anonymous). Hot reload inflates the process by tens of MB, so restart before measuring. No per-open leak was found in popup open/close loops.

## Dependencies

Quickshell, Qt 6, Niri, Python 3 (`python-dbus`, `PyGObject` for MPRIS), WirePlumber (`wpctl`), `brightnessctl`, UPower, fprintd, NetworkManager (`nmcli`), `bluetoothctl`, Matugen, awww, ImageMagick, cava, swayidle, `inotify-tools`, cliphist, wl-clipboard, grim, slurp, libnotify. Optional: `playerctl` (media keys), `pavucontrol`, `jq`, `lm_sensors`.

## License

GPL-3.0, see `LICENSE`.
