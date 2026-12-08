# Changelog

Notable changes to yonko, newest first. Versions follow
[semantic versioning](https://semver.org): while it's 0.x, a minor bump
(0.1.0) can change how things work, a patch bump (0.0.2) fixes or adds
without changing what you have. The version is in [`VERSION`](VERSION);
`yonko-update` shows it when it changes.

## Unreleased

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
  against its sha256; uninstall only acts with sudo on the exact entries
  install.sh records; a missing password-prompt app is reported; Ubuntu's
  package list has what the scripts need (NetworkManager, python3,
  xdg-utils, fonts...).
- **Lighter:** the internet module no longer sends its own connectivity
  check every 30 s (it reads NetworkManager's, every 5 min; click checks
  now); brightness updates on change instead of every 10 s; clipboard
  watchers use 2 fewer processes; no border color animation.
- **Package lists** moved to `distros/<id>.txt`.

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
