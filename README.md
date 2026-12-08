# Dotfiles

My Arch Linux desktop: the [Niri](https://github.com/YaLTeR/niri) compositor with a custom [Quickshell](https://quickshell.outfoxxed.me/) shell, managed with [yadm](https://yadm.io/).

![Desktop](.config/quickshell/docs/screenshots/desktop.jpg)

| | |
|---|---|
| ![Launcher](.config/quickshell/docs/screenshots/launcher.jpg) | ![Wallpaper filmstrip](.config/quickshell/docs/screenshots/wallpapers.jpg) |
| ![Home sidebar](.config/quickshell/docs/screenshots/sidebar-home.jpg) | ![Settings](.config/quickshell/docs/screenshots/settings.jpg) |
| ![Media sidebar](.config/quickshell/docs/screenshots/sidebar-media.jpg) | ![Power menu](.config/quickshell/docs/screenshots/powermenu.jpg) |

## What is here

| Path | Contents |
|---|---|
| `.config/quickshell/` | The shell: workspace strip, bottom bar and dock, sidebars, launcher, power menu, lock screen, notifications. See its [README](.config/quickshell/README.md). |
| `.config/niri/` | Compositor config split into `config.kdl`, `keybinds.kdl`, `windowrules.kdl`, `inputs.kdl`, `outputs.kdl`, `startup.kdl`, plus generated `colors.kdl`, `animations.kdl` (`scripts/build-animations.py`) and `style.kdl`. `decorations.kdl` and `environments.kdl` are partly generated: the theme pipeline rewrites their cursor theme, while layout, blur and shadow stay hand-written. |
| `.config/kitty/`, `starship/`, `btop/`, `fastfetch/` | Terminal and CLI configs; kitty, starship and btop colors follow the active palette. |
| `.config/gtk-3.0/`, `gtk-4.0/`, `Kvantum/`, `qt6ct/` | Desktop theme outputs generated from the palette. |
| `.config/nvim/` | LazyVim setup. |
| `.config/systemd/user/` | `quickshell`, GPU hang watchdog, memory monitor, clipboard history, package list refresh. |
| `.config/thinkpad/` | ThinkPad system files: TLP, PAM fingerprint rules, logind, journald, zram, SDDM, backlight rule. The bootstrap copies them to `/etc`. |
| `.local/bin/` | Theme pipeline and small helpers (below). |
| `.zshrc` | Zsh with zinit plugins and the Starship prompt. |
| `pkglist-official.txt`, `pkglist-aur.txt` | Package lists the bootstrap installs; `pkglist-refresh.timer` keeps them current. |

Tracked generated outputs (`niri/colors.kdl`, `style.kdl`, `decorations.kdl`, kitty's `theme.conf`, the GTK3 CSS) give Niri, kitty and GTK3 a fallback on a fresh clone, while the GTK4 symlinks still need `.config/quickshell/scripts/install-ui-suite.sh` to build `~/.themes` on a different HOME. Personal state (`settings.json`) and transient junk stay untracked.

## Theme pipeline

The palette comes from the wallpaper (Matugen) or from a fixed palette chosen in Settings.

1. `.config/quickshell/scripts/apply-wallpaper.sh` sets the wallpaper with `awww` and renders a new wallpaper palette through `.local/bin/matugen-and-cache.sh`.
2. `.config/quickshell/scripts/sync-active-palette.sh` activates the Live or Fixed cache, renders it with Matugen when needed, runs `.local/bin/generate-all-themes.sh` and `.local/bin/sync-theme-mode.sh`, and refreshes the terminal assets.
3. `.local/bin/generate-all-themes.sh` rebuilds GTK, icon and Kvantum outputs.
4. `.local/bin/sync-theme-mode.sh` applies light, dark or auto across GNOME, GTK, Kvantum, Qt, icons, kitty and niri.
5. `.local/bin/sync-terminal-theme.sh` refreshes kitty, foot, starship, fzf, btop, Neovim and Niri/Mango state. It reads `.config/quickshell/colorscheme` (`matugen` or `claude`).

`.local/bin/auto-detect-theme.sh` measures wallpaper brightness for auto mode.

`.local/bin/minimal-palette` is the shared color source for the terminal and desktop outputs. It reads `~/Projects/minimal-gtk/src/palette-{dark,light}.css` and emits 14 keys: `bg`, `surface`, `raised`, `selection`, `rule`, `rule_strong`, `text`, `muted`, `faint`, `accent`, `on_accent`, `error`, `warning` and `success`. The chrome is static. Only `accent` and `on_accent` follow the active Matugen `scheme-expressive.<mode>.primary/on_primary`; if the cache is missing or malformed, both keep the palette file values.

Strata's Minimal Dark and Light overrides keep their own neutral colors and use the same Matugen accent as the rest of Minimal. Both accents refresh with the wallpaper in Live mode or with the chosen palette in Fixed mode. Strata reloads them without a restart and still follows the system's light/dark mode.

With the `matugen` colorscheme, `sync-active-palette.sh` writes Kitty `matugen-{dark,light}.conf`, Starship `matugen-{dark,light}.toml`, btop `minimal-{dark,light}.theme` and FZF `matugen-{dark,light}.sh`. `sync-terminal-theme.sh` regenerates Foot from the same Kitty palettes, so Foot mirrors `matugen-{dark,light}`, and keeps Kitty's active scheme on `matugen`. The existing `claude-*` files remain the legacy scheme.

With `SCHEME=matugen`, btop uses the `minimal-*` themes and Neovim uses `matugen` or `matugen-light`. `SCHEME=claude` keeps the Claude terminal files and the Catppuccin btop theme. Niri and Mango receive `accent`, `rule_strong` and `error` for the active, inactive and urgent colors. Qt6ct sets `custom_palette=false` with Kvantum `Minimal-Dark`/`Minimal-Light`. `~/.config/gtk-3.0/gtk.css` no longer defines a palette; the GTK3 theme owns the colors.

FZF receives `FZF_DEFAULT_OPTS` colors for `bg`, `bg+`, `fg`, `fg+`, `hl`, `hl+`, `info`, `prompt`, `pointer`, `marker`, `spinner`, `header`, `border`, `label`, `query` and `disabled`. The generated file replaces the whole `FZF_DEFAULT_OPTS` value; it does not append options set by the user elsewhere.

## Install

On a fresh Arch install with `git`:

```bash
yadm clone git@github.com:hekatonkheirex/dotfiles.git
yadm bootstrap     # re-run any time
```

Already have a checkout? Because `.config/quickshell/settings.json` is now untracked local state, run `yadm rm --cached .config/quickshell/settings.json` (or move the file aside) before `yadm pull`; otherwise the pull can abort on local changes.

`bootstrap` offers to install an AUR helper and packages, adjusts paths for your home directory, and offers a user-level Material 3 theme build. It does not install ThinkPad system files.
If you opt into the theme build and it fails, bootstrap exits nonzero. Earlier steps are not rolled back.

On the intended ThinkPad, run `bash ~/.config/yadm/bootstrap --thinkpad-system` to opt into individual system changes. Each prompt defaults to No; copying GRUB settings does not regenerate the bootloader unless separately approved. Changed system files are backed up as `.bak`, with older backups kept.

Without yadm, clone the repo, run `./install.sh`, then copy `.config`, `.local` and `.zshrc` into `$HOME`.

## After changing things

| Changed | Do |
|---|---|
| Quickshell QML | nothing (live reload); `systemctl --user restart quickshell.service` after a long editing session |
| Niri config | nothing (niri reloads on save) |
| Systemd user units | `systemctl --user daemon-reload` |
| `.config/thinkpad` files | `bash ~/.config/yadm/bootstrap --thinkpad-system` (uses sudo for selected changes) |

## Known fixes

**OnlyOffice has a thick border under Niri.** OnlyOffice draws its own window frame with a transparent shadow margin of about 28px. Under XWayland, Niri fills that margin with the focus ring color. Launch it with `--system-title-bar` to drop the custom frame. The patched desktop entry is tracked at `.local/share/applications/onlyoffice-desktopeditors.desktop`, so a clone gets the fix. To rebuild it from the system entry (for example after an update adds new entries):

```bash
mkdir -p ~/.local/share/applications
sed 's#^Exec=/usr/bin/onlyoffice-desktopeditors#Exec=/usr/bin/onlyoffice-desktopeditors --system-title-bar#' \
  /usr/share/applications/onlyoffice-desktopeditors.desktop \
  > ~/.local/share/applications/onlyoffice-desktopeditors.desktop
```

Restart OnlyOffice for it to take effect.
