# Changelog

Notable changes to yonko, newest first. Versions follow
[semantic versioning](https://semver.org): while it's 0.x, a minor bump
(0.1.0) can change how things work, a patch bump (0.0.2) fixes or adds
without changing what you have. The version is in [`VERSION`](VERSION);
`yonko-update` shows it when it changes.

## 0.3.0 (2026-12-22)

More on the bar again: CPU, RAM and the mic level always show, plus the CPU
temperature.

- **Mic level is back on the bar** (`󰍬 60%`), like the speaker; icon only
  while muted.
- **CPU and RAM always show** again, now with the **CPU temperature**
  (`󰔏 55°`, Intel or AMD): bold from 80°, underlined from 90°.

## 0.2.4 (2026-12-19)

- **Fix:** switching the theme from Settings (the Waybar gear) now also
  switches open terminals and notifications. Settings ran as Waybar's
  child, and reloading Waybar could stop the switch partway; Settings'
  helpers now run on their own, and `yonko-reload` reloads Waybar last.

## 0.2.3 (2026-12-17)

- **Clipboard history:** pin entries with Alt + P. Pinned ones come first,
  never expire and survive `--clear`. Plain Delete now removes an entry
  (Shift + Delete still works), and the list stays where you were.

## 0.2.2 (2026-12-09)

- **git colors in shades:** `git status` tells staged (soft grey), not
  staged (strongest ink, bold), untracked (italic) and conflicts (inverted)
  apart; diffs show added lines bold, removed lines italic. Set up as
  `~/.config/git/config` only if you have none; your `~/.gitconfig` wins.

## 0.2.1 (2026-12-08)

- **Launcher:** each app shows its own one-line description (from its
  .desktop file) a size smaller, next to the name.

## 0.2.0 (2026-12-08)

A calmer, readable bar. Changes what you see: CPU / RAM and the internet
check only show when they need you, Wi-Fi and the mic are icons only.

- **Bar redesign:** the bar is the darkest surface in dark themes and the
  lightest in light, 32 px tall, with no `|` dividers: modules are grouped
  by spacing alone (privacy and media, CPU/RAM, audio, network, battery,
  then clipboard and the gear in the corner).
- **Clock:** the date, then the time in larger bold text: the one bold
  thing on the bar at rest. The calendar shows today bold and underlined.
- **Less on screen:** icons come before values (`󰕾 48%`); Wi-Fi and the mic
  show just an icon (name and level on hover); the internet check hides
  while you're online; CPU and RAM show only when high.
- **Workspaces** are drawn as shapes: a pill for the active one (a softer
  pill for the one shown on each other monitor), dots for
  ones with windows, rings for empty ones, a dot with a line for urgent.
- **One state system:** dim for off, muted and do not disturb (the gear
  dims too), bright and bold for warnings, underlined for critical,
  a soft box on hover. Mic or screen sharing shows as a solid chip; a tray
  icon asking for attention is underlined.
- **Themes:** new palette key `dim` (the faintest text that reads 4.5:1 on
  the bar); new `bar_bg` / `bar_border` in light, dark and nord. Nord's bar
  is now a darker night shade, so its off, normal, bright and critical
  text all read (4.9 / 7.6 / 9.0 / 5.5:1; critical was 3.6:1).

## 0.1.0 (2026-12-08)

Monochrome themes, a single gear on the bar, vim keys. Changes how things
work: keybindings (see below), the bar's right end and the dark theme.

- **Themes:** dark is now strictly monochrome (neutral greys); the old
  blue-grey look is a new **nord** theme. Light and dark use greys for
  status and terminal colors too, and show states by weight, underlines
  and borders instead of hue. Toggle (SUPER+SHIFT+T) goes to the last
  dark theme used.
- **Readability:** light theme text and secondary text are darker (all
  text 4.5:1 or better); faint hints in menus, the lock screen and the
  prompt use readable greys.
- **Consistency:** one font (Liberation Mono, also on the lock screen
  clock), 2 px borders and 6 px corners everywhere, same row padding in
  every menu. Launcher, window switcher and notifications show no app
  icons (they're in color). Cursor is Adwaita on every distro.
- **Fixes:** the launcher's backdrop is darkened as intended; suspend
  waits until the screen is locked; the Nerd Font download is checked
  against its sha256; uninstall checks the login-screen, service and
  backup entries in its change log before acting on them with sudo; a missing password-prompt app is reported; Ubuntu's
  package list has what the scripts need (NetworkManager, python3,
  xdg-utils, fonts...).
- **Lighter:** the internet module no longer sends its own connectivity
  check every 30 s (it reads NetworkManager's, every 5 min; click checks
  now); brightness updates on change instead of every 10 s; clipboard
  watchers use 2 fewer processes; no border color animation.
- **Package lists** moved to `distros/<id>.txt`.
- **Dim screens (opt-in):** screens without a backlight (desktops,
  external monitors) can dim when idle, through hyprsunset's gamma (kept
  neutral, no tint). It runs in the background, so it's off unless you say
  yes: `install.sh --dim-screens yes` or Settings, Dim screens.
- **Waybar: one gear instead of bell, gear and power.** The gear is an
  outline in do not disturb (same color, the shape tells). Click: Settings;
  right-click: do not disturb; middle-click: power modal. Settings starts
  with Power (uptime; opens lock, log out, restart, shut down, which ask
  first), then Notifications (do not disturb, dismiss all, show the last
  one).
- **Vim keys instead of arrows:** SUPER + H / J / K / L moves focus
  (with SHIFT: swaps windows), CTRL + ALT + H / L switches workspace (with
  SHIFT: carries the window). Lock moved to SUPER + ALT + L, toggle split
  to SUPER + T.
- **xdg-desktop-portal-gtk** is installed explicitly, so browsers, Electron
  and Flatpak apps follow the light/dark theme and get file dialogs.

## 0.0.1 (2026-12-05)

First versioned release.

- **Installer** for an existing Hyprland (0.55+, tested on 0.57) on Ubuntu
  26.04 and Fedora 45: shows the plan and asks before changing anything,
  installs only missing packages, asks before replacing apps you already
  have (keep ours / yours / both), records every change. `uninstall.sh`
  puts the system back; `yonko-update` pulls and re-runs it.
- **Look:** light and dark themes switched as a whole (SUPER+SHIFT+T),
  text-only Waybar, unfocused windows dimmed, rofi menus in one style,
  mako notifications, hyprlock lock screen, a zsh prompt theme.
- **Menus:** launcher, settings (SUPER+I: every setting with its current
  value), displays (layouts, resolution, scale, rotation, kept per
  monitor model), Wi-Fi, Bluetooth (bluetui), power, clipboard history,
  file search, calculator, window switcher, screenshots, keybinding cheat
  sheet.
- **Optional:** wallpapers with hyprpaper (SUPER+W), a login screen
  (greetd + tuigreet) on machines without one.
- **Laptops:** battery with time left and low-battery notifications,
  brightness keys.
- `user.lua` for your own settings, never overwritten.
