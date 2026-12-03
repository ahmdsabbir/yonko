# yonko

My Hyprland setup: minimal, monotone, easy on the eyes and light on the
machine. Built from scratch on top of the stock config, with a light and a dark
theme that switch everything at once.

> Work in progress.

- **Target:** Ubuntu 26.04 or Fedora 45, Hyprland 0.57 (Lua config, `hyprland.lua`)
- **Light on resources:** no blur on windows, opaque windows, no shadows, short
  animations, plain background color, event-driven bar modules, no
  always-running launcher daemon.

## Components

| Role            | Tool                                   |
| --------------- | -------------------------------------- |
| Compositor      | Hyprland                               |
| Bar             | Waybar                                 |
| Launcher, menus | rofi (+ qalc calculator, rofimoji)     |
| Terminal        | kitty                                  |
| Notifications   | mako                                   |
| Lock / idle     | hyprlock / hypridle                    |
| Screenshots     | grim + slurp, swappy (annotate), hyprpicker, tesseract (OCR) |
| Clipboard       | cliphist + wl-clipboard                |
| Shell prompt    | zsh + oh-my-zsh, custom `yonko-zsh` theme |
| File manager    | Nautilus                               |
| Themes          | `hypr-theme` (light / dark)            |

## Keybindings

`SUPER` is the Windows key. **SUPER + /** shows all of these in a searchable
cheat sheet, read live from Hyprland (`hypr-keys`; `hypr-keys --print` in a
terminal).

| Keys | Action |
| --- | --- |
| **Apps** | |
| SUPER + SPACE | app launcher |
| SUPER + Enter | terminal (kitty) |
| SUPER + SHIFT + Enter | drop-down terminal (toggle; keeps its session) |
| SUPER + E | file manager (Nautilus) |
| SUPER + = | calculator |
| SUPER + . | emoji / symbols |
| SUPER + SHIFT + V | clipboard history |
| SUPER + F | file search |
| SUPER + SHIFT + C | color picker (copies the hex code) |
| SUPER + / | keybinding cheat sheet |
| **Windows** | |
| SUPER + C | close window |
| SUPER + V | toggle floating |
| SUPER + P | pseudo-tile |
| SUPER + J | toggle split direction |
| SUPER + arrows | move focus |
| SUPER + SHIFT + arrows | swap the window with its neighbour (also across monitors) |
| SUPER + Tab | window switcher (all workspaces) |
| SUPER + drag left / right mouse | move (drop on another window to swap) / resize window |
| **Workspaces** | |
| SUPER + 1…0 | go to workspace |
| SUPER + SHIFT + 1…0 | move window to workspace |
| CTRL + ALT + ← / → | previous / next workspace on this monitor (wraps) |
| CTRL + ALT + SHIFT + ← / → | carry the focused window to the previous / next workspace |
| SUPER + scroll | next / previous workspace |
| SUPER + S | show / hide the scratchpad |
| SUPER + ALT + S | move window to the scratchpad |
| **Screenshots** | |
| SUPER + SHIFT + S, or Print | area (drag to select) |
| SHIFT + Print | current monitor |
| CTRL + Print | active window |
| SUPER + Print | screenshot menu (with 3 s / 5 s delays) |
| SUPER + SHIFT + X | copy the **text** in an area (OCR) |
| **Notifications** | |
| SUPER + N | dismiss newest |
| SUPER + SHIFT + N | dismiss all |
| SUPER + CTRL + N | bring back the last one |
| SUPER + ALT + N | do not disturb |
| **System** | |
| SUPER + L | lock screen |
| SUPER + Escape | power menu (lock, log out, restart, shut down) |
| SUPER + M | exit Hyprland |
| SUPER + SHIFT + T | switch light / dark theme |
| SUPER + W | next wallpaper from `~/Pictures/Wallpapers` (if hyprpaper was chosen at install) |
| SUPER + SHIFT + R | reload all configs |
| Media keys | volume, mic mute, brightness, play / pause / next / previous |

## Install

```sh
git clone https://github.com/ahmdsabbir/yonko.git ~/yonko
cd ~/yonko
./install.sh --dry-run   # preview
./install.sh
```

`install.sh`:

1. Asks which distro you're on (the detected one is preselected) and installs
   anything missing from `packages.<distro>.txt`.
2. Asks which app should open text files (first install only; the answer is
   remembered): GNOME Text Editor, Neovim in a kitty window, or keep the
   current one. It installs the editor and makes it the default. Then, the
   same way, which system monitor the Waybar CPU / RAM click opens: btop
   (graphs, follows the theme) or htop. Last, whether to manage wallpapers
   with hyprpaper: yes installs it and creates `~/Pictures/Wallpapers` (put
   images there; SUPER+W switches to the next one), no keeps the plain theme
   color.
3. Downloads the Nerd Font (JetBrainsMono, for text and icons) into
   `~/.local/share/fonts` if it isn't installed, and bluetui (Bluetooth
   manager, run `bluetui`) into `~/.local/bin`, and removes blueman, which
   it replaces.
4. Removes leftover links to files that were deleted from the repo.
5. Moves any existing file that would block a link to `<file>.bak.<timestamp>`.
6. Symlinks every package into `$HOME` with [GNU Stow](https://www.gnu.org/software/stow/).
7. Generates the active theme's color files (`hypr-theme apply`).
8. Reloads everything (`hypr-reload`) and reports config errors, or says how
   to start Hyprland if you aren't in it yet.

It is safe to re-run, and records every change in
`~/.local/state/yonko/changes.log` so `uninstall.sh` can undo it.

| Option          | Effect                                               |
| --------------- | ---------------------------------------------------- |
| `--dry-run`     | show what would happen, change nothing               |
| `--distro NAME` | `ubuntu`, `arch`, `fedora`, `none` or `auto` (detected); skips the menu |
| `--editor NAME` | `gnome`, `nvim` or `keep`: text editor; skips the question (and changes the remembered answer) |
| `--monitor NAME` | `btop` or `htop`: system monitor; skips the question (and changes the remembered answer) |
| `--wallpaper yes\|no` | wallpapers with hyprpaper, or the plain theme color; skips the question (and changes the remembered answer) |
| `--no-packages` | same as `--distro none`: only link dotfiles          |
| `<pkg> ...`     | link only these packages (e.g. `hypr`)               |

| Distro | Packages |
| ------ | -------- |
| Ubuntu | [`packages.ubuntu.txt`](packages.ubuntu.txt); adds `ppa:cppiber/hyprland` if missing |
| Fedora | [`packages.fedora.txt`](packages.fedora.txt); enables the [`sdegler/hyprland`](https://copr.fedorainfracloud.org/coprs/sdegler/hyprland/) COPR if missing |
| Arch   | not yet: install packages yourself, linking still works |

#### Fedora from a minimal install

The Fedora list works from a minimal install (no desktop): it also installs
graphics drivers, PipeWire audio, Wi-Fi, fonts, a cursor theme and XWayland.
Fedora has no `pulsemixer`, so the mixer is `wiremix`
([`hypr-mixer`](bin/.local/bin/hypr-mixer) picks whichever is installed).

```sh
sudo dnf install -y git           # to clone the repo
git clone https://github.com/ahmdsabbir/yonko.git ~/yonko
cd ~/yonko && ./install.sh        # choose Fedora
sudo reboot                       # starts PipeWire etc.
start-hyprland                    # after logging in on the text console
```

Without a login screen, start Hyprland from the console with `start-hyprland`.
To have it start on login, add this to `~/.zprofile` (zsh) or
`~/.bash_profile` (bash):

```sh
[ -z "$WAYLAND_DISPLAY" ] && [ "$(tty)" = /dev/tty1 ] && exec start-hyprland
```

To add a distro: create `packages.<id>.txt` and an `install_packages_<id>`
function in `install.sh` (and the matching removal in `uninstall.sh`).

The zsh prompt also needs oh-my-zsh, which `install.sh` doesn't install (zsh
itself is in the package lists).
The `zsh` package is only linked once oh-my-zsh is installed (linking it first
would create `~/.oh-my-zsh` and block the oh-my-zsh installer). If the prompt
isn't in use yet, `install.sh` ends by listing the steps to set it up.

### Re-linking

Configs are symlinks into the repo, so editing `~/.config/...` edits the repo.
New files inside a folder that is linked as a whole (e.g.
`~/.config/hypr/modules`, `~/.config/hypr/themes`) appear immediately. Run
`./install.sh --distro none` after adding:

- a new file or folder directly under `~/.config/<app>/`
- a new script in `bin/.local/bin/` (`~/.local/bin` holds other tools, so each
  script is linked individually)

## Updating

Configs are symlinks into this repo, so on every machine an update is just a
pull. `hypr-update` does the pull and everything around it:

```sh
hypr-update            # pull, then re-run install.sh (new packages, links, theme, reload)
hypr-update --check    # only list new commits
hypr-update --no-packages
```

It stops without changing anything if files were edited on that machine
(commit or stash them first) or if the machine has commits that aren't pushed.
Typical flow: change things on one machine, `git push`, then run `hypr-update`
on the others. Open terminals pick up prompt changes in a new shell.

## Uninstall

```sh
./uninstall.sh --dry-run   # preview
./uninstall.sh
```

Reverts exactly what `install.sh` recorded, newest first: removes the generated
theme files, removes symlinks that point into this repo (nothing else), moves
backed-up files back, removes folders it created (if empty) and the Nerd Font
it downloaded, puts back your previous default text editor, and removes the
packages it installed plus the PPA (Ubuntu) or
COPR (Fedora) it added (apt / dnf asks first). Packages you had before are
never touched.

| Option            | Effect                                   |
| ----------------- | ---------------------------------------- |
| `--dry-run`       | show what would happen, change nothing   |
| `--keep-packages` | leave packages and the PPA / COPR        |
| `--yes`           | don't ask before removing packages       |

Kept packages stay in the log so a later run can remove them. Without a log
(e.g. linked by hand) it only removes the repo symlinks and restores the newest
`<file>.bak.*`. Not reverted: the GTK color scheme (`gsettings`), which Hyprland
sets at login.

## Waybar

Text only: no pills or boxes, just spaced-out text and icons on a plain bar.
State shows through color: dim = off or muted, bright = needs a look, red =
critical. Hovering a clickable module brightens it. Modules react to events or
poll rarely; no custom scripts run in the background.

**Left:** workspace dots, then the tray.

- Workspaces are assigned automatically, **3 per monitor, numbered left to
  right** (one monitor: 1-3; two: 1-3 | 4-6; three: 1-3 | 4-6 | 7-9). Plugging
  a monitor in or out re-assigns them; each bar shows its own monitor's three.
- Dots: the active workspace is a big bright dot; workspaces with windows are
  small filled dots; empty ones are hollow rings.
- The tray shows app icons (Chrome, Slack, Solaar, ...) and hides when empty.

**Right:** grouped, with a faint pipe (`|`) between groups:
media │ brightness, volume, mic │ network, internet │ battery │ clipboard │
CPU, RAM │ bell, power.

| Module | Shows | Click | Scroll | Right-click |
| --- | --- | --- | --- | --- |
| Privacy | only while the mic or screen sharing is in use | — | — | — |
| CPU / RAM | `20% 󰻠  32% 󰍛`; a value turns bright above its warning level and red when critical | system monitor (btop or htop) | — | — |
| Media | `󰏤` / `󰐊` while something plays (hover: title); hidden otherwise | play / pause | — | next (middle-click: previous) |
| Volume | `60% 󰕾` | mute | ±5% | mixer (pulsemixer / wiremix) |
| Mic | `27% 󰍬` | mute | ±5% | mixer (pulsemixer / wiremix) |
| Brightness | `60% 󰃟` (laptops only) | — | ±5% | — |
| Network | Wi-Fi name + signal, or 󰈀 on Ethernet | Wi-Fi menu | — | network settings (nmtui) |
| Internet | `󰖟` online, else `limited` / `login` / `offline` (checked every 30 s) | re-check; opens the login page on captive portals | — | — |
| Battery | laptops only | — | — | — |
| Clock | `24/11 10:59` | — | — | — (hover: calendar) |
| Clipboard | `󰅌` | clipboard history | — | — |
| Notifications | `󰂚`, or `󰂛` in do-not-disturb | do not disturb | — | dismiss all (middle-click: show last) |
| Power | `󰐥` | power modal (see below) | — | — |

The Wi-Fi menu (`hypr-wifi`) lists nearby networks, strongest first: pick one
to connect (a password is asked only for new secured networks), or disconnect,
rescan, or turn Wi-Fi on/off. The mixer, nmtui and the system monitor open in kitty as
centered floating windows.

**Power modal** (power icon, or SUPER + Escape): four big buttons over the
blurred backdrop, with your user name and uptime on top. Click, use the arrows +
Enter, or press a letter: **L** lock, **E** log out, **R** restart, **S** shut
down. Log out / restart / shut down then ask in the same style, with Cancel
preselected: Enter on the action or **Y** confirms, **N** or Esc cancels
(`hypr-power`, `rofi/power.rasi`).

## Launcher and menus

rofi, styled after the "hyprink monotone" launcher: a centered 764 px panel
with 80 px rows, big icons, a solid selected row, over a lightly blurred
backdrop. It runs only while open.

- **Apps** (SUPER + SPACE): most-used first; terminal apps open in kitty.
- **Calculator** (SUPER + =, `hypr-calc`, qalc): type, Enter to calculate,
  Enter on the result to copy it. E.g. `2^10`, `15% * 80`, `5 km to mi`,
  `90 min to h`, `100 fahrenheit to celsius`, `50 USD to EUR` (offline rates),
  `now + 3 days`.
- **Emoji / symbols** (SUPER + .): Enter copies.
- **Window switcher** (SUPER + Tab, `hypr-windows`): every window, most recent
  first, with app icons.
- **Clipboard history** (SUPER + SHIFT + V or the Waybar icon,
  `hypr-clipboard`): Enter copies again, Shift + Delete removes an entry,
  `hypr-clipboard --clear` wipes it all.
- **File search** (SUPER + F, `hypr-files`): fuzzy-find any file or folder
  under `~` (skips hidden files, gitignored output and `node_modules`).
  Enter opens it, Alt + Enter shows it in its folder, Shift + Enter copies the
  path.
- **Power modal** (SUPER + Escape or the Waybar power icon, `hypr-power menu`):
  see Waybar above.

## Notifications

mako: top-right pop-ups in the theme's colors (small app name, bold title,
body, icon). Low urgency is faint and leaves after 3 s, normal after 5 s,
critical has a red border and stays. Repeats from the same app are grouped with
a count; at most 4 visible; the last 20 are kept.

Mouse: left-click runs the notification's action, right-click dismisses it,
middle-click dismisses all. Do-not-disturb hides everything except critical
ones. Try it: `notify-send "Hello" "This is a test"`.

## Screenshots

`hypr-screenshot` saves to `~/Pictures/Screenshots` **and** copies to the
clipboard. A notification shows a thumbnail: click it to annotate in swappy
(arrows, boxes, text, blur), or choose "Open". While selecting an area the
screen is frozen, so menus and tooltips stay put; Esc cancels.

**Copy text from the screen** (SUPER + SHIFT + X): drag over any text (an
image, a video, an error dialog, a PDF that won't let you select) and the
text lands in the clipboard; nothing is saved. Uses tesseract (English); only
runs while you use it (about 1 s).

From a terminal: `hypr-screenshot area|screen|window|all|text [--delay N]`.

## Lock screen and idle

hyprlock: flat background, large light-weight clock, date, and a password
field whose border shows what's happening (darker while checking, red on a
wrong password, amber with Caps Lock on). Nothing renders behind it.

hypridle, started with Hyprland:

| After  | Action                               |
| ------ | ------------------------------------ |
| 9 min  | dim backlight (laptops only)         |
| 10 min | lock                                 |
| 11 min | screens off (back on with any input) |

Video playback pauses the timer. Suspend is off by default (commented out in
`hypridle.conf`). `misc.allow_session_lock_restore` lets a new hyprlock take
over if one ever crashes.

## Themes

Two themes, switched as a whole:

| Theme | Look |
| --- | --- |
| **light** | monotone ink on grey paper (inspired by "hyprink monotone"): `#d9d9d9` desktop, `#cccccc` windows, `#3b3b3b` text |
| **dark** | Nord "Polar Night" blue-greys, soft contrast: `#3b4252` desktop, `#2e3440` windows, `#c5ccd8` text, Nord "Aurora" accents |

```sh
hypr-theme toggle      # or SUPER + SHIFT + T
hypr-theme dark        # / light
hypr-theme             # current theme
hypr-theme apply       # re-generate after editing a palette or template
```

All text and terminal colors are checked for contrast (4.5:1 or better), except
deliberately faint placeholders and shell hints.

**One palette per theme is the single source of truth**
(`hypr/.config/hypr/themes/`):

| File | What |
| --- | --- |
| `<name>.colors` | the palette: UI colors, status colors, 16 terminal colors, GTK color scheme |
| `<name>.lua` | look: gaps, rounding, blur, dim |
| `templates/*` | per-app color files with `{{key}}` slots |
| `light.kitty-extra` | light-only 256-color fixes for kitty |

Hyprland reads the palette directly. For everything else `hypr-theme` renders
the templates into the apps' config folders (outside the repo), which their
configs include:

| App | Generated file | Included by |
| --- | --- | --- |
| kitty | `~/.config/kitty/theme.conf` | `kitty.conf` |
| Waybar | `~/.config/waybar/theme.css` | `style.css` |
| rofi | `~/.config/rofi/theme.rasi` | `layout.rasi` |
| hyprlock | `~/.config/hypr/hyprlock-theme.conf` | `hyprlock.conf` |
| mako | `~/.config/mako/theme` | `config` (last line) |
| GTK 4 | `~/.config/gtk-4.0/gtk.css` | GTK (both themes, chosen by color scheme) |
| yonko-zsh | `~/.config/yonko-zsh/colors.zsh` | the prompt theme (only while `~/.zshrc` uses it) |
| btop | `~/.config/btop/themes/yonko.theme` | `btop.conf` (`color_theme = "yonko"`; only while btop is the chosen monitor) |

Switching saves the choice in `~/.local/state/yonko/theme`, sets the
GTK color scheme (GTK apps, browsers and Electron apps that follow the system
switch too; the GNOME session shares this setting), and reloads Hyprland,
Waybar, kitty and mako live. rofi and hyprlock pick it up next time they open;
open zsh prompts switch at their next prompt. Rendering is all-or-nothing: a
bad template changes nothing. GTK 3 apps use stock Adwaita (light or dark).

To add a theme: copy `light.colors` / `light.lua` to `<name>.*`, edit, then
`hypr-theme <name>`.

## Shell prompt

`zsh/.oh-my-zsh/custom/themes/yonko-zsh.zsh-theme`, selected by `ZSH_THEME="yonko-zsh"`
in `~/.zshrc` (`.zshrc` itself isn't managed here). Two lines framed by a thin
connector: info on top, what you type below.

```
╭─  Downloads
╰─❯

╭─  yonko/hypr   main ✚6 ●3 ?1 ⇡1
╰─❯

╭─  yonko   main ●1
╰─✗ 1 ❯                     took 3.2s   user@host

yonko ❯ git push            <- past prompts shrink to this
```

Icons come from the Nerd Font (a home icon replaces `~`). Colors follow the
desktop theme in monochrome: greys for the frame, folder and branch, and the
palette's status colors only for changes and errors. `hypr-theme` writes them
to `~/.config/yonko-zsh/colors.zsh` (from `themes/templates/yonko-zsh.zsh`),
only while `~/.zshrc` uses the theme; open shells switch at their next prompt.
Without that file (e.g. another machine), it uses the terminal's 16 colors. Git: `✚` staged, `●` modified, `?` untracked,
`✖` conflicts, `⇡`/`⇣` ahead/behind, `≡` stashes, `local` for a branch that was
never pushed, yellow while rebasing or merging. Also when relevant: the Python
virtualenv, background jobs `✦1`, `root`, and `took` for commands over 2 s.
On the right of the input line: `user@host` (yellow with an SSH icon over SSH,
red as root).

- **Never slow:** `git status` runs in the background, so the prompt appears at
  once even in big repos and the counts fill in a moment later.
- **Transient:** once you press Enter, the prompt shrinks to `folder ❯ command`,
  keeping scrollback compact.
- **Readable failures:** a killed command shows its signal (`✗ INT` after
  Ctrl+C) instead of a number like 130.

Settings, in `~/.zshrc` before oh-my-zsh is sourced:

| Variable | Default | Effect |
| --- | --- | --- |
| `YONKO_ZSH_TRANSIENT` | `1` | `0` keeps past prompts in full |
| `YONKO_ZSH_TOOK` | `2` | seconds a command must run before `took` shows |
| `YONKO_ZSH_COLORS` | | recolor parts, e.g. `(folder blue err '#ff5555')`; roles: `frame folder branch faint ok err ssh root staged modified untracked conflict sync op venv` |

## Repository layout

Each top-level folder is a Stow package that mirrors `$HOME`:

| Package  | Links to                       | Contents |
| -------- | ------------------------------ | -------- |
| `hypr`   | `~/.config/hypr/`              | Hyprland (Lua), themes, hyprlock, hypridle |
| `bin`    | `~/.local/bin/`                | `hypr-*` helper scripts |
| `waybar` | `~/.config/waybar/`            | bar layout and style |
| `kitty`  | `~/.config/kitty/`             | terminal |
| `rofi`   | `~/.config/rofi/`              | launcher layout, power modal |
| `mako`   | `~/.config/mako/`              | notifications |
| `zsh`    | `~/.oh-my-zsh/custom/themes/`  | prompt theme |

### Scripts (`bin/.local/bin/`)

| Script | Does |
| --- | --- |
| `hypr-reload` | verify + reload Hyprland, Waybar, kitty, mako, hypridle (`-q` quiet, `-n` notify) |
| `hypr-theme` | switch / re-generate themes |
| `hypr-power` | power modal (`menu`), or `lock` / `logout` / `reboot` / `shutdown` (`--yes` skips confirming) |
| `hypr-screenshot` | screenshots (area, screen, window, all, menu) and `text` (OCR) |
| `hypr-clipboard` | clipboard history menu |
| `hypr-files` | file search menu |
| `hypr-calc` | calculator menu |
| `hypr-windows` | window switcher |
| `hypr-wifi` | Wi-Fi menu |
| `hypr-internet` | internet status for Waybar |
| `hypr-notify` | notification controls (do-not-disturb, dismiss, restore) |
| `hypr-dropdown` | drop-down terminal toggle |
| `hypr-keys` | keybinding cheat sheet (`--print` for the terminal) |
| `hypr-brightness` | brightness for Waybar and the brightness keys (`up` / `down`) |
| `hypr-monitor` | system monitor: the one chosen at install (btop or htop) |
| `hypr-mixer` | audio mixer: pulsemixer, wiremix or pavucontrol, whichever is installed |
| `hypr-update` | pull this repo and re-run `install.sh` (`--check`, `--no-packages`) |

### Hyprland config

`hyprland.lua` is only an entry point that loads each module:

| Module | Contents |
| --- | --- |
| `programs.lua` | terminal, file manager, launcher, main modifier |
| `monitors.lua` | generic monitor fallback |
| `env.lua` | environment variables |
| `autostart.lua` | Waybar, hypridle, clipboard recorder, GTK color scheme |
| `looks.lua` | gaps, borders, decoration, blur, animations (from the theme) |
| `layouts.lua` | dwindle / master / scrolling |
| `workspaces.lua` | 3 workspaces per monitor, left to right |
| `misc.lua` | background, layers, permissions |
| `input.lua` | keyboard, mouse, touchpad, gestures |
| `keybinds.lua` | key and mouse bindings, each with a description ("Category: what it does") that the cheat sheet shows |
| `rules.lua` | window and layer rules (floating tools, launcher blur) |
| `theme.lua` | active theme: palette + look |
| `host.lua` | loads `hosts/<hostname>.lua` (last) |

Check the config without applying it:

```sh
Hyprland --verify-config -c ~/.config/hypr/hyprland.lua
```

### Per-machine settings

`hosts/<hostname>.lua` is loaded after every other module, so it can override
anything (monitors, input, gaps...). Machines without one use the generic
config. To add a machine, create `hypr/.config/hypr/hosts/$(hostname).lua`, e.g.:

```lua
hl.monitor({ output = "eDP-1", mode = "preferred", position = "0x0", scale = "1.25" })
```

| Host       | Notes |
| ---------- | ----- |
| `sabbirpc` | desktop, two 1080p monitors (Mi left, Redmi right) |

## Status

Done:

- [x] Hyprland config in Lua modules, per-machine overrides
- [x] Install / uninstall scripts (GNU Stow, change log, distro menu)
- [x] Waybar, rofi launcher + menus, kitty, mako, hyprlock / hypridle
- [x] Screenshots, clipboard history, color picker
- [x] GTK apps
- [x] Light and dark themes, `hypr-theme` switcher
- [x] zsh prompt

Not yet:

- [x] Package list for Fedora
- [ ] Package list for Arch
- [ ] Managing `~/.zshrc` (and installing oh-my-zsh + plugins)
