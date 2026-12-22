# yonko

My Hyprland setup: minimal, monotone, easy on the eyes and light on the
machine. Built from scratch on top of the stock config, with light and dark
monochrome themes (plus a Nord one) that switch everything at once.

It's a theme for an existing Hyprland install: it doesn't install Hyprland,
it adds the look on top. It shows you everything before changing anything, asks
before replacing apps you already have, and `uninstall.sh` puts the system
back the way it was.

> Work in progress. Version **0.0.1** ([what's new](CHANGELOG.md)).

| Light | Dark |
| --- | --- |
| ![The light theme: tiled terminals with the keybinding list, fastfetch and the config tree, a notification top right](.github/screenshots/overview-light.webp) | ![The dark theme, the same desktop](.github/screenshots/overview-dark.webp) |

More in [Screenshots](#screenshots).

- **Target:** Ubuntu 26.04 or Fedora 45, Hyprland 0.57 (Lua config, `hyprland.lua`)
- **Light on resources:** no blur on windows, opaque windows, no shadows, short
  animations, plain background color, event-driven bar modules, no
  always-running launcher daemon.

## Screenshots

Every menu is rofi, in the same style, over a blurred backdrop, and follows
the theme.

| | |
| --- | --- |
| ![Settings menu: theme, wallpaper, displays, Wi-Fi, sound, notifications, each with its current value](.github/screenshots/settings-dark.webp) | ![App launcher, searching "term"](.github/screenshots/launcher-light.webp) |
| **Settings** (SUPER + I): every setting, with its current value | **Launcher** (SUPER + Space) |
| ![Display menu: extend, mirror, only one screen, and each monitor with its mode and position](.github/screenshots/displays-dark.webp) | ![Power modal: lock, log out, restart, shut down](.github/screenshots/power-light.webp) |
| **Displays** (SUPER + SHIFT + P): layouts, resolution, scale, position | **Power** (SUPER + Escape) |
| ![Searchable keybinding cheat sheet](.github/screenshots/keys-dark.webp) | |
| **Cheat sheet** (SUPER + /): every shortcut, searchable | |

## Components

Apps marked * do a job you may already have an app for; the installer asks
whether to use ours, keep yours, or both ([Your own apps](#your-own-apps)).

| Role            | Tool                                   |
| --------------- | -------------------------------------- |
| Compositor      | Hyprland                               |
| Bar             | Waybar *                               |
| Launcher, menus | rofi * (+ qalc calculator, rofimoji)   |
| Terminal        | kitty *                                |
| Notifications   | mako *                                 |
| Login screen    | greetd + tuigreet (only if you have none) |
| Lock / idle     | hyprlock * / hypridle *; hyprsunset if you opt in (dims screens without a backlight) |
| Screenshots     | grim + slurp, swappy * (annotate), hyprpicker, tesseract (OCR) |
| Clipboard       | cliphist + wl-clipboard                |
| Shell prompt    | zsh + oh-my-zsh, custom `yonko-zsh` theme |
| File manager    | Nautilus *                             |
| Password prompts | hyprpolkitagent *                     |
| Bluetooth       | bluetui * (only with a Bluetooth adapter) |
| App theme / file dialogs | xdg-desktop-portal-gtk (apps follow light / dark) |
| Themes          | `yonko-theme` (light / dark / nord)     |

## Keybindings

`SUPER` is the Windows key. **SUPER + /** shows all of these in a searchable
cheat sheet, read live from Hyprland (`yonko-keys`; `yonko-keys --print` in a
terminal).

| Keys | Action |
| --- | --- |
| **Apps** | |
| SUPER + SPACE | app launcher |
| SUPER + Enter | terminal (kitty, or yours) |
| SUPER + SHIFT + Enter | drop-down terminal (toggle; keeps its session) |
| SUPER + E | file manager (Nautilus, or yours) |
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
| SUPER + T | toggle split direction |
| SUPER + H / J / K / L | move focus left / down / up / right (vim keys) |
| SUPER + SHIFT + H / J / K / L | swap the window with its neighbour (also across monitors) |
| SUPER + Tab | window switcher (all workspaces) |
| SUPER + drag left / right mouse | move (drop on another window to swap) / resize window |
| **Workspaces** | |
| SUPER + 1…0 | go to workspace |
| SUPER + SHIFT + 1…0 | move window to workspace |
| CTRL + ALT + H / L | previous / next workspace on this monitor (wraps) |
| CTRL + ALT + SHIFT + H / L | carry the focused window to the previous / next workspace |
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
| SUPER + ALT + L | lock screen |
| SUPER + Escape | power menu (lock, log out, restart, shut down) |
| SUPER + M | exit Hyprland |
| SUPER + SHIFT + T | switch light / dark theme (dark = dark or nord, the last used) |
| SUPER + W | next wallpaper (if wallpapers are on) |
| SUPER + I | settings: theme, displays, apps, updates... |
| SUPER + SHIFT + P | displays: layout, resolution, scale, rotation |
| SUPER + SHIFT + R | reload all configs |
| Media keys | volume, mic mute, brightness, play / pause / next / previous |

## Install

First install Hyprland 0.55 or newer (0.57 recommended) your usual way, e.g.
Fedora: the [`sdegler/hyprland`](https://copr.fedorainfracloud.org/coprs/sdegler/hyprland/)
COPR; Ubuntu: `ppa:cppiber/hyprland`. Then:

```sh
git clone https://github.com/ahmdsabbir/yonko.git ~/yonko
cd ~/yonko
./install.sh --dry-run   # show the plan only
./install.sh
```

`install.sh`:

1. Checks that Hyprland is installed and new enough (it never installs or
   removes Hyprland itself).
2. Asks which distro you're on (the detected one is preselected).
3. Asks which app should open text files (GNOME Text Editor, Neovim in a
   terminal window, or keep the current one) and which system monitor the
   Waybar CPU / RAM click opens (btop, which follows the theme, or htop).
   Then whether you want wallpapers: none (the plain theme color, as before;
   the default) or hyprpaper with your images ([Wallpaper](#wallpaper)).
   All asked once and remembered.
4. Looks for apps you already have for each job and asks what to do
   ([Your own apps](#your-own-apps)).
5. **Shows the plan and asks before changing anything**: packages to install,
   packages already there, your apps kept / switched off / uninstalled, config
   files to move aside, what gets linked.
6. Installs only the missing packages from `distros/<distro>.txt`, from
   whatever repos you have enabled. The `hypr*` tools (hyprlock, hypridle,
   hyprpicker, hyprpolkitagent) come from wherever your Hyprland came from;
   if no repo has one, the plan lists it as skipped.
7. Downloads the Nerd Font (FantasqueSansM, for icons) into
   `~/.local/share/fonts` if it isn't installed. On a machine with Bluetooth,
   downloads bluetui ([Bluetooth](#bluetooth)) into `~/.local/bin`, checked
   against its sha256, and turns the Bluetooth service on if it's off.
8. Moves any existing file that would block a link to `<file>.bak.<timestamp>`
   (your old `hyprland.lua` too), then symlinks the dotfiles into `$HOME` with
   [GNU Stow](https://www.gnu.org/software/stow/).
9. Creates `~/.config/hypr/user.lua` for your own settings
   ([below](#your-own-settings-userlua)).
   Sets up a login screen if the machine has none ([below](#login-screen)).
10. Switches off / uninstalls your apps as you chose, generates the theme
    colors (`yonko-theme apply`), and reloads everything (`yonko-reload`), or
    says how to start Hyprland if you aren't in it yet.

It is safe to re-run (answers are remembered; a run that changes nothing of
yours doesn't ask), and records every change in
`~/.local/state/yonko/changes.log` so `uninstall.sh` can undo it.

| Option          | Effect                                               |
| --------------- | ---------------------------------------------------- |
| `--dry-run`     | show the plan, change nothing                        |
| `--yes`         | ask nothing: accept the plan; your apps are kept (next to ours where both can run, instead of ours where they can't) |
| `--reconfigure` | ask the "your own apps" questions again              |
| `--distro NAME` | `ubuntu`, `arch`, `fedora`, `none` or `auto` (detected); skips the menu |
| `--editor NAME` | `gnome`, `nvim` or `keep`: text editor; skips the question (and changes the remembered answer) |
| `--monitor NAME` | `btop` or `htop`: system monitor; skips the question (and changes the remembered answer) |
| `--wallpaper yes\|no` | wallpapers with hyprpaper, or the plain theme color (`no`); skips the question (and changes the remembered answer) |
| `--dim-screens yes\|no` | dim screens without a backlight (desktops, external monitors) when idle, with hyprsunset running in the background (~7 MB, idle), or not (`no`, the default); skips the question (and changes the remembered answer) |
| `--no-packages` | same as `--distro none`: install nothing, only link dotfiles |
| `--no-login-screen` | don't set up the login screen on a machine without one (remembered) |
| `<pkg> ...`     | link only these packages (e.g. `hypr`)               |

| Distro | Packages |
| ------ | -------- |
| Ubuntu | [`distros/ubuntu.txt`](distros/ubuntu.txt) (apt) |
| Fedora | [`distros/fedora.txt`](distros/fedora.txt) (dnf). Fedora has no `pulsemixer`, so the mixer is `wiremix` |
| Arch   | not yet: install packages yourself, linking still works |

### Your own apps

For each job below, if you already have another app for it, `install.sh`
asks before touching it:

| Job | Ours | Yours, e.g. | Both at once? |
| --- | --- | --- | --- |
| Terminal | kitty | foot, alacritty, wezterm, ghostty, konsole, ptyxis... | yes |
| File manager | Nautilus | Thunar, Dolphin, Nemo, PCManFM... | yes |
| App launcher | rofi | fuzzel, wofi, tofi, walker, anyrun | yes |
| Screenshot editor | swappy | satty | yes |
| Lock screen | hyprlock | swaylock, gtklock | yes |
| Notifications | mako | dunst, swaync, fnott | no |
| Bar | Waybar | HyprPanel, ironbar, nwg-panel, eww, ags, quickshell | no |
| Idle | hypridle | swayidle | no |
| Password prompts | hyprpolkitagent | polkit-gnome, polkit-kde, lxpolkit... | no |
| Bluetooth manager | bluetui | blueman, Overskride | yes |

- **Both can run:** *use ours* (yours is uninstalled), *keep yours* (ours isn't
  installed; the shortcuts open yours), or *keep both* (shortcuts open ours).
  If you already have both, nothing is asked.
- **Only one can run:** *use ours* (yours is switched off: its systemd user
  service is disabled and its autostart entry hidden; you can also choose to
  uninstall it) or *keep yours* (ours isn't installed).
- rofi is always installed: every menu (power, Wi-Fi, clipboard, files,
  emoji, calculator) is built on it. Keeping your launcher only changes
  SUPER + SPACE.
- Before uninstalling one of your apps, the installer checks what depends
  on it. It won't remove anything yonko itself needs (e.g. Fedora's rofimoji
  requires wofi), and asks again if other packages would go with it.
- Keeping your Waybar / mako / kitty alternative also skips our config for
  it (and its theme colors). Hyprland starts the kept app at login; for one it
  can't start generically (eww), the installer tells you to start it from
  `user.lua`.

The answers live in `~/.local/state/yonko/apps` (`yonko-app --list` shows
them), read by Hyprland ([`modules/apps.lua`](hypr/.config/hypr/modules/apps.lua))
and the scripts. To switch later: **Settings → Apps** (SUPER + I), which
offers the installed apps for each job and restarts the bar / notifications /
idle app for you; or edit the file and press SUPER + SHIFT + R; or re-run
`./install.sh --reconfigure`. Everything is recorded, so `uninstall.sh`
reinstalls what was uninstalled and switches back on what was switched off.

### Your own settings (`user.lua`)

`~/.config/hypr/user.lua` is loaded last, after all of yonko's modules, so
anything in it wins: monitors, keyboard layout, extra apps and shortcuts. It
isn't part of the repo: `install.sh` creates it once (with commented
examples), never overwrites it, and `yonko-update` leaves it alone. If your
old `hyprland.lua` was moved aside, copy what you want to keep from it into
`user.lua`. `uninstall.sh` removes it only if you never edited it.

### Login screen

If the machine already has a login screen (GDM, SDDM, LightDM, ly, greetd...),
it's kept and the plan says so; pick Hyprland there. One that's installed but
not switched on is kept too, and the plan shows how to switch it on.

With none (e.g. a minimal install), `install.sh` sets up
[greetd](https://sr.ht/~kennylevinsen/greetd/) with
[tuigreet](https://github.com/apognu/tuigreet): a small text login on the
console, in greys, with the date and time on top. It remembers the last user
and session, and starts Hyprland (`start-hyprland`). F2 changes the command,
F3 picks another session, F12 opens the power menu. It writes
`/etc/greetd/config.toml` (the original is backed up), switches greetd on,
and makes the machine boot into it (graphical target). `uninstall.sh` reverts
all of that: back to the text console, original config, packages removed.
Skip it with `--no-login-screen`.

### Fedora from a minimal install

On a minimal install (no desktop), first install Hyprland. From the
`sdegler/hyprland` COPR it brings graphics drivers, Xwayland, PipeWire audio
and polkit along; add laptop sound firmware and Wi-Fi support. yonko then
adds its own apps and the login screen:

```sh
sudo dnf install -y dnf5-plugins git
sudo dnf copr enable -y sdegler/hyprland
sudo dnf install -y hyprland xdg-desktop-portal-hyprland alsa-sof-firmware NetworkManager-wifi
git clone https://github.com/ahmdsabbir/yonko.git ~/yonko
cd ~/yonko && ./install.sh        # choose Fedora; sets up the login screen
sudo reboot                       # log in on the login screen: Hyprland starts
```

With `--no-login-screen`, start Hyprland from the console with
`start-hyprland`. To have it start on login, add this to `~/.zprofile` (zsh) or
`~/.bash_profile` (bash):

```sh
[ -z "$WAYLAND_DISPLAY" ] && [ "$(tty)" = /dev/tty1 ] && exec start-hyprland
```

To add a distro: create `distros/<id>.txt` (`<id>` is `ID` from `/etc/os-release`) and teach the package helpers in
`install.sh` (`pkg_installed`, `pkg_available`, ...) and `uninstall.sh` its
package manager.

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
pull. `yonko-update` does the pull and everything around it:

```sh
yonko-update            # pull, then re-run install.sh (new packages, links, theme, reload)
yonko-update --check    # only show what's new: the new version (if any) and commits
yonko-update --no-packages
```

Versions are in [`VERSION`](VERSION) and [`CHANGELOG.md`](CHANGELOG.md):
`yonko-update` says when it brings a new one (`yonko 0.0.1 -> 0.0.2`), and
**Settings** (SUPER + I) shows the current one on top. Each version is also
a git tag (`v0.0.1`), so `git checkout v0.0.1` gets exactly that release.

It stops without changing anything if files were edited on that machine
(commit or stash them first) or if the machine has commits that aren't pushed.
Typical flow: change things on one machine, `git push`, then run `yonko-update`
on the others. Open terminals pick up prompt changes in a new shell.

The scripts used to be called `hypr-*` (they're yonko's, not Hyprland's). On a
machine that still has the old names, run `hypr-update` once: it pulls, and the
installer swaps the old links for the `yonko-*` ones. From then on it's
`yonko-update`.

## Uninstall

```sh
./uninstall.sh --dry-run   # preview
./uninstall.sh
```

Reverts exactly what `install.sh` recorded, newest first, back to how the
system was before: removes the generated theme files and saved display
settings, removes symlinks that
point into this repo (nothing else), moves backed-up files back (your old
Hyprland config included), removes `user.lua` if you never edited it, removes
folders it created (if empty) and the Nerd Font it downloaded, puts back your
previous default text editor, reinstalls your apps it uninstalled, switches
your apps it switched off back on, and removes the packages it installed
(apt / dnf asks first). Packages you had before, and Hyprland, are never
touched. (Installs from before this version also had a PPA / COPR recorded;
those are removed too.)

| Option            | Effect                                   |
| ----------------- | ---------------------------------------- |
| `--dry-run`       | show what would happen, change nothing   |
| `--keep-packages` | leave the packages it installed (your uninstalled apps still come back) |
| `--yes`           | don't ask before removing packages       |

Kept packages stay in the log so a later run can remove them. Without a log
(e.g. linked by hand) it only removes the repo symlinks and restores the newest
`<file>.bak.*`. Not reverted: the GTK color scheme (`gsettings`), which Hyprland
sets at login.

## Waybar

Text only: no pills, boxes or dividers, just icons and text on a plain bar,
grouped by spacing (12 px within a group, 24 px between groups). The bar is
the darkest surface in dark themes and the lightest in light.

![Waybar, light theme](.github/screenshots/bar-light.webp)
![Waybar, dark theme](.github/screenshots/bar-dark.webp)

One state system, by lightness and weight, never by hue alone:

| State | Looks |
| --- | --- |
| at rest | secondary text, regular |
| hover (clickable modules) | bright, on a soft box |
| off / muted / do not disturb | dim |
| needs a look | bright and bold |
| critical | strongest ink, bold, underlined |
| mic or screen in use | an inverted chip (solid pill, icons cut out) |

The clock is the only bold thing at rest. Some modules show only when they
matter: the internet check only when you're not online. Modules react to events or poll rarely; no custom scripts run in the
background.

**Left:** workspace dots, then the tray.

- Workspaces are assigned automatically, **3 per monitor, numbered left to
  right** (one monitor: 1-3; two: 1-3 | 4-6; three: 1-3 | 4-6 | 7-9). Plugging
  a monitor in or out re-assigns them; each bar shows its own monitor's three.
- Dots: the active workspace is a bright pill (on another monitor's bar, the
  workspace it shows is a softer pill); workspaces with windows are
  filled dots; empty ones are faint rings; an urgent one is a dot with a line
  under it.
- The tray shows app icons (Chrome, Slack, Solaar, ...) and hides when empty;
  an icon asking for attention is underlined.

**Center:** the date, then the time, bigger and bold (`Tue 08 Dec  05:47 PM`).
Hover for a calendar, today bold and underlined.

**Right,** in groups: privacy, media │ CPU, RAM, CPU temperature │
brightness, volume, mic │ Wi-Fi, Bluetooth, internet │ battery │ clipboard,
settings gear (in the corner; it also holds notifications and power).

| Module | Shows | Click | Scroll | Right-click |
| --- | --- | --- | --- | --- |
| Privacy | a solid chip, only while the mic or screen sharing is in use | — | — | — |
| Media | `󰏤` while something plays, a dim `󰐊` when paused (hover: title); hidden otherwise | play / pause | — | next (middle-click: previous) |
| CPU / RAM | `󰻠 41%` / `󰍛 79%`; bright and bold above the warning level (85% / 80%), underlined when critical (95% / 92%) | system monitor (btop or htop) | — | — |
| CPU temperature | `󰔏 55°` (Intel or AMD package sensor); bright and bold from 80°, underlined from 90° | system monitor | — | — |
| Brightness | `󰃟 60%` (laptops only) | — | ±5% | — |
| Volume | `󰕾 60%`, a dim `󰝟` when muted | mute | ±5% | mixer (pulsemixer / wiremix) |
| Mic | `󰍬 60%`, a dim `󰍭` when muted | mute | ±5% | mixer (pulsemixer / wiremix) |
| Network | Wi-Fi signal (hover: network name), or 󰈀 on Ethernet; dim when disconnected | Wi-Fi menu | — | network settings (nmtui) |
| Bluetooth | `󰂯` on, a dim `󰂲` off, `󰂱` connected (with the device's battery, e.g. `󰂱 80%`); hidden without Bluetooth (hover: connected devices) | Bluetooth manager | — | — |
| Internet | hidden while online; `limited` / `login` / `?` bold, `offline` underlined (checked every 5 min) | re-check; opens the login page on captive portals | — | — |
| Battery | laptops only: `󰁿 76%`, a bolt while charging, a plug on AC; bright and bold at 25%, underlined at 10%, with a notification at each (hover: time left, power draw, health) | — | — | — |
| Clock | `Tue 08 Dec  05:47 PM` | — | — | — (hover: calendar) |
| Clipboard | `󰅌` | clipboard history | — | — |
| Settings | `󰒓`, or a dim outline `󰢻` in do not disturb | settings menu (see Settings below) | — | do not disturb on / off (middle-click: power modal) |

The Wi-Fi menu (`yonko-wifi`) lists nearby networks, strongest first: pick one
to connect (a password is asked only for new secured networks), or disconnect,
rescan, or turn Wi-Fi on/off. The mixer, nmtui and the system monitor open in the terminal (kitty, or yours) as
centered floating windows.

**Power modal** (middle-click the gear, or SUPER + Escape): four big buttons over the
blurred backdrop, with your user name and uptime on top. Click, use the arrows +
Enter, or press a letter: **L** lock, **E** log out, **R** restart, **S** shut
down. Log out / restart / shut down then ask in the same style, with Cancel
preselected: Enter on the action or **Y** confirms, **N** or Esc cancels
(`yonko-power`, `rofi/power.rasi`).

## Launcher and menus

rofi, styled after the "hyprink monotone" launcher: a centered 764 px panel
with text rows (no app icons: they come in color), a solid selected row, over
a lightly blurred and darkened backdrop. It runs only while open.

- **Apps** (SUPER + SPACE): most-used first, each with the app's own one-line
  description a size smaller (e.g. "Google Chrome   Access the Internet");
  terminal apps open in the terminal (kitty, or yours).
- **Calculator** (SUPER + =, `yonko-calc`, qalc): type, Enter to calculate,
  Enter on the result to copy it. E.g. `2^10`, `15% * 80`, `5 km to mi`,
  `90 min to h`, `100 fahrenheit to celsius`, `50 USD to EUR` (offline rates),
  `now + 3 days`.
- **Emoji / symbols** (SUPER + .): Enter copies.
- **Window switcher** (SUPER + Tab, `yonko-windows`): every window, most recent
  first.
- **Clipboard history** (SUPER + SHIFT + V or the Waybar icon,
  `yonko-clipboard`): Enter copies again, Alt + P pins or unpins, Delete
  removes an entry. Pinned entries come first, never expire and survive
  `yonko-clipboard --clear`, which wipes the rest; Delete on one only unpins
  it. Like the history, they're stored unencrypted
  (`~/.local/state/yonko/clipboard-pins`, readable only by you).
- **File search** (SUPER + F, `yonko-files`): fuzzy-find any file or folder
  under `~` (skips hidden files, gitignored output and `node_modules`).
  Enter opens it, Alt + Enter shows it in its folder, Shift + Enter copies the
  path.
- **Power modal** (SUPER + Escape or middle-click the Waybar gear, `yonko-power menu`):
  see Waybar above.
- **Settings** (SUPER + I or the Waybar gear, `yonko-settings`): see below.
- **Displays** (SUPER + SHIFT + P, `yonko-displays`): see below.

### Settings

`yonko-settings` gathers every yonko setting in one menu, each row with its
current value, with notifications first and the session (power) last:

| Row | Does |
| --- | --- |
| Power | the uptime; opens **Lock** (SUPER + ALT + L), **Log out**, **Restart**, **Shut down**, in the power modal's order; the last three ask first, in its style |
| Notifications | on / do not disturb: turn do not disturb on or off, dismiss all, show the last one (swaync: open its panel); shown when yonko can drive your notification app (mako, dunst, swaync) |
| Theme | light / dark / nord |
| Wallpaper | off (the plain theme color), next / previous, choose an image, open the folder; offers to install hyprpaper if it's missing |
| Displays | opens the display menu (below) |
| Dim screens | on / off: dim screens without a backlight when idle (hyprsunset runs in the background while on); offers to install hyprsunset if it's missing |
| Wi-Fi | opens the Wi-Fi menu (shown with NetworkManager) |
| Bluetooth | off / on / the connected devices; opens the Bluetooth manager (shown with a Bluetooth adapter) |
| Sound | opens the mixer |
| Text editor | the app that opens text files: GNOME Text Editor or Neovim |
| System monitor | btop or htop (Waybar CPU / RAM click) |
| Apps | the app for each job (terminal, file manager, launcher, lock screen, bar...): only installed ones are offered |
| Keyboard shortcuts | the cheat sheet |
| Your own settings | opens `user.lua` in your text editor |
| Update yonko | runs `yonko-update` in a terminal |
| Reload everything | `yonko-reload` |

Choices open as a short list with the current one ticked; Esc or Back goes
up a level. Changes apply at once and are saved where `install.sh` saves its
answers (`~/.local/state/yonko`), never in the repo, so `yonko-update` keeps
working, and `uninstall.sh` still undoes them.

The same from a terminal:

```sh
yonko-settings show                     # every setting and its value
yonko-settings get theme
yonko-settings set app.terminal foot    # keys: yonko-settings --help
```

### Bluetooth

[bluetui](https://github.com/pythops/bluetui), a small terminal app, opens
in a floating window from the Waybar Bluetooth icon or **Settings →
Bluetooth**: your devices, connect / disconnect, scan (`s`) and pair new
ones, forget (`u`), Bluetooth on / off (`o`).

Ubuntu and Fedora don't package bluetui (yet), so `install.sh` downloads a
pinned release into `~/.local/bin` and checks it against its sha256 before
installing it. Updates come with `yonko-update`: when yonko moves to a newer
bluetui, the downloaded copy is replaced (sha256-checked again); if your
distro starts packaging bluetui, the package is installed instead (then kept
up to date by apt / dnf) and the download removed. A bluetui you installed
yourself is never touched. That only happens on machines with a Bluetooth adapter; on the first install it
also turns the Bluetooth service on if it's off (a later run never turns it
back on if you switch it off). If you already use blueman or Overskride, the
installer asks as for other apps ([Your own apps](#your-own-apps)), and
**Settings → Apps → Bluetooth manager** switches later. `uninstall.sh`
removes bluetui and turns the service back off if it turned it on.

### Displays

`yonko-displays` sets up your monitors without editing config. On top: quick
layouts (with more than one screen): **Extend** (side by side), **Mirror**
(the laptop screen, or the focused one, on every screen) and **Only** one screen.
Below them, one row per screen: pick it to change its resolution and refresh
rate, scale, rotation, position (left of / right of / above / below another
screen), mirror another screen, or turn it off or on.

Every change applies at once, then asks **Keep these settings?**. With no
answer it reverts after 10 seconds, so a mode your screen can't show, or a
layout you can't see, fixes itself.

Kept settings are saved per screen model, so a monitor gets them back on any
port or dock, and are loaded at login from `~/.config/hypr/yonko-displays.lua`
(generated, outside the repo; loaded after `hosts/<hostname>.lua`, before
`user.lua`). Turning a screen off and mirroring last until the next login or
replug, so a laptop never boots with its only screen off. **Forget saved
settings** in the menu (or `yonko-displays reset`) goes back to the config's.

```sh
yonko-displays status              # screens, settings, positions
yonko-displays layout extend       # or: mirror, only "Laptop screen"
```

## Notifications

mako: top-right pop-ups in the theme's colors (small app name, bold title,
body; no app icons, they come in color). Low urgency is faint and leaves
after 3 s, normal after 5 s, critical has a thick border in the strongest ink
and stays. Repeats from the same app are grouped with
a count; at most 4 visible; the last 20 are kept.

Mouse: left-click runs the notification's action, right-click dismisses it,
middle-click dismisses all. Do-not-disturb hides everything except critical
ones: right-click the Waybar gear (it turns to an outline), SUPER + ALT + N, or
**Settings → Notifications**, which also dismisses all or shows the last one. Try it: `notify-send "Hello" "This is a test"`.

## Screenshots

`yonko-screenshot` saves to `~/Pictures/Screenshots` **and** copies to the
clipboard. A notification shows a thumbnail: click it to annotate in swappy
(arrows, boxes, text, blur), or choose "Open". While selecting an area the
screen is frozen, so menus and tooltips stay put; Esc cancels.

**Copy text from the screen** (SUPER + SHIFT + X): drag over any text (an
image, a video, an error dialog, a PDF that won't let you select) and the
text lands in the clipboard; nothing is saved. Uses tesseract (English); only
runs while you use it (about 1 s).

From a terminal: `yonko-screenshot area|screen|window|all|text [--delay N]`.

## Lock screen and idle

hyprlock: flat background, large clock, date, and a password field whose
border shows what's happening (a different shade while checking, the
strongest ink plus a message on a wrong password, another shade with Caps Lock
on). Nothing renders behind it.

hypridle, started with Hyprland:

| After  | Action                               |
| ------ | ------------------------------------ |
| 9 min  | dim the backlight (laptops); screens without one too, if "dim screens" is on |
| 10 min | lock                                 |
| 11 min | screens off (back on with any input) |

Video playback pauses the timer. Suspend is off by default (commented out in
`hypridle.conf`). `misc.allow_session_lock_restore` lets a new hyprlock take
over if one ever crashes.

**Dim screens** is off by default: dimming a screen without a backlight needs
hyprsunset running in the background (~7 MB, idle), so the installer asks
first (`--dim-screens yes|no`); Settings turns it on or off later. It's kept
neutral (`hyprsunset.conf`: no color tint; it would otherwise start slightly
warm). A commented night profile is in the file if you want one. Turning it
off (or uninstalling) stops only the hyprsunset yonko started.

## Wallpaper

Off by default: the desktop is the plain theme color, and nothing extra runs.
Wallpapers are optional, with [hyprpaper](https://github.com/hyprwm/hyprpaper):
say yes at install (`./install.sh --wallpaper yes`, which installs it), or
in **Settings → Wallpaper** (SUPER + I), which offers to install it.

Images come from `~/Pictures/Wallpapers` (jpg, png, webp); the same image
shows on every screen. SUPER + W shows the next one; Settings → Wallpaper
also has previous, a list to choose from, and **Turn off**, back to the plain
color. The image you last picked comes back at login.

```sh
yonko-wallpaper next              # or SUPER + W; also: prev
yonko-wallpaper set ~/Pictures/Wallpapers/forest.jpg
yonko-wallpaper off               # the plain theme color again (on: back)
```

hyprpaper's config is generated in `~/.local/state/yonko/hyprpaper.conf`,
not in the repo or `~/.config/hypr`. `uninstall.sh` stops it and removes
hyprpaper if the installer installed it.

## Themes

Three themes, switched as a whole. light and dark are strictly monochrome:
neutral greys only, states shown by lightness, weight and underlines, and even
the terminal's 16 colors are greys. nord is the one with hue.

| Theme | Look |
| --- | --- |
| **light** | monotone ink on grey paper (inspired by "hyprink monotone"): `#d9d9d9` desktop, `#cccccc` windows, `#262626` text |
| **dark** | neutral greys, soft contrast: `#424242` desktop, `#343434` windows, `#e0e0e0` text |
| **nord** | Nord "Polar Night" blue-greys: `#3b4252` desktop, `#2e3440` windows, `#c5ccd8` text, Nord "Aurora" accents and terminal colors |

```sh
yonko-theme toggle      # or SUPER + SHIFT + T: light <-> dark (or nord, if that was the last dark one)
yonko-theme nord        # / dark / light
yonko-theme             # current theme
yonko-theme apply       # re-generate after editing a palette or template
```

All text and terminal colors are checked for contrast (4.5:1 or better), except
deliberately faint placeholders and shell hints. Each palette also has a `dim`
key: the faintest text that still reads 4.5:1 on the bar (`bar_bg`), used by
Waybar for anything off, muted or empty.

**git in the terminal:** with greys for "colors", git's states are told apart
by shade and type style. In `git status`: staged files in a soft grey, files
not staged in the strongest ink and **bold**, untracked files *italic*,
conflicts inverted. In diffs, added lines are soft and bold, removed lines
strong and italic. `install.sh` sets this up as `~/.config/git/config` (an
include of `themes/git-colors.gitconfig`), only if you have no such file; git
reads it before `~/.gitconfig`, so your own color settings still win. Delete
the file to get git's own colors back.

**One palette per theme is the single source of truth**
(`hypr/.config/hypr/themes/`):

| File | What |
| --- | --- |
| `<name>.colors` | the palette: UI colors, status colors, 16 terminal colors, GTK color scheme |
| `<name>.lua` | look: gaps, rounding, blur, dim |
| `templates/*` | per-app color files with `{{key}}` slots |
| `light.kitty-extra` | light-only 256-color fixes for kitty |
| `git-colors.gitconfig` | git colors for the grey terminal (below) |

Hyprland reads the palette directly. For everything else `yonko-theme` renders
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
switch too, through xdg-desktop-portal-gtk; the GNOME session shares this setting), and reloads Hyprland,
Waybar, kitty and mako live. rofi and hyprlock pick it up next time they open;
open zsh prompts switch at their next prompt. Rendering is all-or-nothing: a
bad template changes nothing. GTK 3 apps use stock Adwaita (light or dark).

To add a theme: copy `light.colors` / `light.lua` to `<name>.*`, edit, then
`yonko-theme <name>`.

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
palette's status colors only for changes and errors. `yonko-theme` writes them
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
| `bin`    | `~/.local/bin/`                | `yonko-*` helper scripts |
| `waybar` | `~/.config/waybar/`            | bar layout and style |
| `kitty`  | `~/.config/kitty/`             | terminal |
| `rofi`   | `~/.config/rofi/`              | launcher layout, power modal |
| `mako`   | `~/.config/mako/`              | notifications |
| `zsh`    | `~/.oh-my-zsh/custom/themes/`  | prompt theme |

### Scripts (`bin/.local/bin/`)

| Script | Does |
| --- | --- |
| `yonko-reload` | verify + reload Hyprland, Waybar, kitty, mako, hypridle (`-q` quiet, `-n` notify) |
| `yonko-theme` | switch / re-generate themes |
| `yonko-wallpaper` | optional wallpapers with hyprpaper: `next`, `prev`, `set FILE`, `on`, `off` |
| `yonko-power` | power modal (`menu`), or `lock` / `logout` / `reboot` / `shutdown` (`--yes` skips confirming) |
| `yonko-screenshot` | screenshots (area, screen, window, all, menu) and `text` (OCR) |
| `yonko-clipboard` | clipboard history menu: copy, pin, delete (`--clear` wipes all but pins) |
| `yonko-files` | file search menu |
| `yonko-calc` | calculator menu |
| `yonko-windows` | window switcher |
| `yonko-wifi` | Wi-Fi menu |
| `yonko-bluetooth` | Bluetooth manager: bluetui in a floating terminal, or yours (`status` for scripts) |
| `yonko-settings` | settings menu: every yonko setting in one place (`show`, `get`, `set`) |
| `yonko-displays` | display menu: layouts, resolution, scale, rotation, position (`status`, `layout`, `reset`) |
| `yonko-internet` | internet status for Waybar |
| `yonko-notify` | notification controls (do-not-disturb, dismiss, restore) for mako, dunst or swaync |
| `yonko-dropdown` | drop-down terminal toggle |
| `yonko-keys` | keybinding cheat sheet (`--print` for the terminal) |
| `yonko-brightness` | brightness for Waybar and the brightness keys (`up` / `down`), idle dimming (`dim` / `undim`), "dim screens" (`screens on\|off\|status`) |
| `yonko-monitor` | system monitor: the one chosen at install (btop or htop) |
| `yonko-mixer` | audio mixer: pulsemixer, wiremix or pavucontrol, whichever is installed |
| `yonko-update` | pull this repo and re-run `install.sh` (`--check`, `--no-packages`) |
| `yonko-app` | which app does a job (`yonko-app terminal`, `--list`): your install answers |
| `yonko-term` | open the chosen terminal, optionally running a command with a window class |

### Hyprland config

`hyprland.lua` is only an entry point that loads each module:

| Module | Contents |
| --- | --- |
| `programs.lua` | terminal, file manager, launcher, main modifier |
| `monitors.lua` | generic monitor fallback |
| `env.lua` | environment variables |
| `autostart.lua` | Waybar, hypridle, hyprsunset (if on), clipboard recorder, GTK color scheme |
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
anything (monitors, input, gaps...). For monitors, the display menu
(SUPER + SHIFT + P) is easier, and its saved settings win over the host file. Machines without one use the generic
config. To add a machine, create `hypr/.config/hypr/hosts/$(hostname).lua`, e.g.:

```lua
hl.monitor({ output = "eDP-1", mode = "preferred", position = "0x0", scale = "1.25" })
```

See `hosts/example.lua`. Host files are part of the repo, so a public fork
shows that machine's hostname; for private settings use
`~/.config/hypr/user.lua` instead (outside the repo, loaded last).

## Status

Done:

- [x] Hyprland config in Lua modules, per-machine overrides
- [x] Install / uninstall scripts (GNU Stow, change log, distro menu)
- [x] Waybar, rofi launcher + menus, kitty, mako, hyprlock / hypridle
- [x] Screenshots, clipboard history, color picker
- [x] GTK apps
- [x] Light and dark themes, `yonko-theme` switcher
- [x] zsh prompt

Not yet:

- [x] Package list for Fedora
- [ ] Package list for Arch
- [ ] Managing `~/.zshrc` (and installing oh-my-zsh + plugins)

## Contributing

PRs are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first: the rules a PR
has to follow to be merged (one change per PR, ask before touching the
user's apps, every change undone by `uninstall.sh`, extras opt-in).
