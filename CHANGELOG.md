# Changelog

Notable changes to yonko, newest first. Versions follow
[semantic versioning](https://semver.org): while it's 0.x, a minor bump
(0.1.0) can change how things work, a patch bump (0.0.2) fixes or adds
without changing what you have. The version is in [`VERSION`](VERSION);
`yonko-update` shows it when it changes.

## Unreleased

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
