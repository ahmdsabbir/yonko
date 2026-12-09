#!/usr/bin/env bash
# Put the yonko look on an existing Hyprland setup: install the packages it
# needs, symlink these dotfiles into $HOME with GNU Stow, generate the theme.
#
# Usage: ./install.sh [options] [package ...]
#
#   --dry-run       Show the plan, change nothing.
#   --yes           Don't ask anything: accept the plan. Apps you already have
#                   are kept (next to ours where both can run, instead of ours
#                   where they can't).
#   --reconfigure   Ask again which apps to use (terminal, notifications, ...).
#   --distro NAME   ubuntu | arch | fedora | none | auto (detected, else none).
#                   Skips the distro menu.
#   --editor NAME   gnome | nvim | keep: default app for text files. Asked on
#                   the first install, then remembered.
#   --monitor NAME  btop | htop: system monitor (Waybar CPU/RAM click). Asked
#                   on the first install, then remembered.
#   --wallpaper yes|no  Wallpapers with hyprpaper (SUPER+W: next image from
#                   ~/Pictures/Wallpapers), or the plain theme color (no, the
#                   default). Asked on the first install, then remembered.
#   --dim-screens yes|no  Dim screens without a backlight (desktops, external
#                   monitors) when idle, through hyprsunset, which then runs in
#                   the background (~7 MB, idle). No is the default; laptop
#                   backlights dim either way. Asked on the first install, then
#                   remembered.
#   --no-packages   Same as --distro none: install nothing, only link dotfiles.
#   --no-login-screen  Don't set up yonko's login screen (greetd + tuigreet)
#                   on a machine without one. Remembered.
#   package ...     Stow only these packages (default: every top-level folder).
#
# Needs Hyprland 0.55 or newer, already installed: Hyprland itself is never
# installed or removed here. Without a login screen, sets up a minimal one
# (greetd + tuigreet); one you already have is kept. Before changing anything, the plan is shown
# (packages to install, apps to switch off or uninstall, files to move aside)
# and you confirm it.
#
# Safe to re-run. Existing files that would block a link are moved to
# <file>.bak.<timestamp>, never deleted. Every change is recorded in
# ~/.local/state/yonko/changes.log so ./uninstall.sh can undo it, back to how
# the system was before.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TS="$(date +%Y%m%d-%H%M%S)"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/yonko"
STATE_LOG="$STATE_DIR/changes.log"
APPS_FILE="$STATE_DIR/apps"       # app per job (read by modules/apps.lua, yonko-app)
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
USER_LUA="$CONFIG/hypr/user.lua"
GIT_XDG_CONFIG="$CONFIG/git/config"   # git's own XDG config, read before ~/.gitconfig

HYPRLAND_MIN=0.55   # first release with the Lua config
HYPRLAND_TESTED=0.57

# Distro menu: id, label. A distro is supported once it has
# distros/<id>.txt and the package functions below know its package manager.
DISTRO_IDS=(ubuntu arch fedora)
DISTRO_LABELS=("Ubuntu" "Arch Linux" "Fedora")

DRY_RUN=0
ASSUME_YES=0
RECONFIGURE=0
DISTRO=""
EDITOR_CHOICE=""
EDITOR_FILE="$STATE_DIR/editor"   # the remembered --editor answer
MONITOR_CHOICE=""
MONITOR_FILE="$STATE_DIR/monitor" # the remembered --monitor answer (read by yonko-monitor, yonko-theme)
WALLPAPER_CHOICE=""
WALLPAPER_FILE="$STATE_DIR/wallpaper"   # the remembered --wallpaper answer (read by yonko-wallpaper)
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
DIM_CHOICE=""
DIM_FILE="$STATE_DIR/dim-screens"       # the remembered --dim-screens answer (read by yonko-brightness)
LOGIN_CHOICE=""
LOGIN_FILE="$STATE_DIR/login"     # "none" after --no-login-screen
EXTRA_PACKAGES=()                 # installed along with distros/<distro>.txt
STOW_PACKAGES=()
OMZ_DIR="$HOME/.oh-my-zsh"
ZSH_SKIPPED=0

# Icons in Waybar, rofi, mako and the prompt. No distro packages it, so it is
# downloaded (pinned release) unless fontconfig already knows the font.
NERD_FONT="FantasqueSansM Nerd Font"
NERD_FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/FantasqueSansMono.tar.xz"
# From the release's SHA-256.txt; checked before anything is unpacked.
NERD_FONT_SHA256="e7e0d7bd558a4e1cc0b448b8dfc6ae0bb7977683aaab6ddab24761e274d0a3dc"

# Bluetooth manager (bluetui, a terminal app). Installed from the distro's
# repos when they have it (updated by apt / dnf); otherwise this pinned
# release is downloaded into ~/.local/bin, checked against its sha256, and
# replaced when the pin is newer (yonko-update re-runs this script).
# To move to a new release: set the version and both sums, from the release
# page (each file's sha256 digest) or: curl -sL <file url> | sha256sum
BLUETUI_VERSION="v0.8.3"
BLUETUI_URL="https://github.com/pythops/bluetui/releases/download/$BLUETUI_VERSION/bluetui-%s-linux-musl"
declare -A BLUETUI_SHA256=(
    [x86_64]=45df073c86b6e09fe5cb605532aa05e05632ff820ab48489001c5e758ec021a4
    [aarch64]=51b0f266f592a5cc6f21f7d0c28024e11968003d753f27f4f239f189fa7f9f91
)
BLUETUI_BIN="$HOME/.local/bin/bluetui"

log()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

# Run a command, or just print it in dry-run mode.
run() {
    if (( DRY_RUN )); then
        printf '   [dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

# Record a change for uninstall.sh: one tab-separated line per change.
#   apt     <package>           package installed (Ubuntu)
#   dnf     <package>           package installed (Fedora)
#   removed <apt|dnf> <package> one of your packages uninstalled (reinstalled on uninstall)
#   unit    <unit>              one of your systemd user units disabled (re-enabled)
#   font    <dir>               font folder downloaded
#   file    <path>              file written (e.g. the Neovim launcher)
#   userfile <path> <sha256>    user.lua created (removed on uninstall if unchanged)
#   mime    <type> <previous>   default app changed (previous may be empty)
#   backup  <target> <backup>   existing file moved aside
#   mkdir   <dir>               directory created
#   link    <stow-package>      package symlinked
#   sysbackup <target> <backup> system file (/etc) copied aside before we changed it
#   sysdir  <dir>               system directory created
#   sysenable <unit>            system service enabled (disabled again on uninstall)
#   sysunit <unit>              system service enabled (the login screen)
#   target  <previous>          default boot target changed (to graphical.target)
# (Older installs may also have: ppa, copr. uninstall.sh still handles them.)
record() {
    (( DRY_RUN )) && return 0
    mkdir -p "$STATE_DIR"
    local IFS=$'\t'
    printf '%s\n' "$*" >> "$STATE_LOG"
}

usage() { sed -n '2,40p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

while (( $# )); do
    case "$1" in
        --dry-run)     DRY_RUN=1 ;;
        --yes|-y)      ASSUME_YES=1 ;;
        --reconfigure) RECONFIGURE=1 ;;
        --distro)      [[ $# -ge 2 ]] || die "--distro needs a value"; DISTRO="$2"; shift ;;
        --distro=*)    DISTRO="${1#*=}" ;;
        --editor)      [[ $# -ge 2 ]] || die "--editor needs a value"; EDITOR_CHOICE="$2"; shift ;;
        --editor=*)    EDITOR_CHOICE="${1#*=}" ;;
        --monitor)     [[ $# -ge 2 ]] || die "--monitor needs a value"; MONITOR_CHOICE="$2"; shift ;;
        --monitor=*)   MONITOR_CHOICE="${1#*=}" ;;
        --wallpaper)   [[ $# -ge 2 ]] || die "--wallpaper needs a value"; WALLPAPER_CHOICE="$2"; shift ;;
        --wallpaper=*) WALLPAPER_CHOICE="${1#*=}" ;;
        --dim-screens)   [[ $# -ge 2 ]] || die "--dim-screens needs a value"; DIM_CHOICE="$2"; shift ;;
        --dim-screens=*) DIM_CHOICE="${1#*=}" ;;
        --no-packages) DISTRO="none" ;;
        --no-login-screen) LOGIN_CHOICE=none ;;
        -h|--help)     usage; exit 0 ;;
        -*)            die "Unknown option: $1 (see --help)" ;;
        *)             STOW_PACKAGES+=("${1%/}") ;;
    esac
    shift
done

(( EUID != 0 )) || die "Run as your normal user, not root. sudo is used where needed."

# Questions need a terminal, and --yes means "don't ask".
can_ask() { [[ -t 0 ]] && (( !ASSUME_YES )); }

# Numbered menu. Usage: pick DEFAULT "question" option... ; sets PICK (1-based).
PICK=0
pick() {
    local def="$1" question="$2" i choice; shift 2
    echo "$question"
    for (( i = 1; i <= $#; i++ )); do
        printf '  %d) %s\n' "$i" "${!i}"
    done
    while :; do
        read -r -p "Choose [$def]: " choice
        choice="${choice:-$def}"
        if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= $# )); then
            PICK="$choice"
            break
        fi
        echo "Enter a number from 1 to $#."
    done
    echo
}

# Yes/no question; default no.
yes_no() {
    local answer
    read -r -p "$1 [y/N] " answer
    [[ "$answer" == [yY]* ]]
}

# ---------------------------------------------------------------------------
# Hyprland (must already be installed)
# ---------------------------------------------------------------------------

version_lt() { [[ "$1" != "$2" && "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" == "$1" ]]; }

check_hyprland() {
    local version
    if ! command -v Hyprland >/dev/null; then
        local msg="Hyprland isn't installed. yonko themes an existing Hyprland setup: install Hyprland $HYPRLAND_MIN or newer first (Fedora: the sdegler/hyprland COPR; Ubuntu: ppa:cppiber/hyprland), then re-run."
        (( DRY_RUN )) && { warn "$msg"; return 0; }
        die "$msg"
    fi
    version="$(Hyprland --version 2>/dev/null | awk 'NR == 1 { print $2 }')"
    if [[ ! "$version" =~ ^[0-9]+\.[0-9]+ ]]; then
        warn "Couldn't read Hyprland's version; carrying on. (Needs $HYPRLAND_MIN or newer.)"
        return 0
    fi
    if version_lt "$version" "$HYPRLAND_MIN"; then
        die "Hyprland $version is too old: these dotfiles are a Lua config, which needs $HYPRLAND_MIN or newer. Update Hyprland, then re-run."
    fi
    if version_lt "$version" "$HYPRLAND_TESTED"; then
        warn "Hyprland $version: these dotfiles are tested on $HYPRLAND_TESTED; some settings may not load. Updating Hyprland is recommended."
    fi
    log "Hyprland $version"
}

# ---------------------------------------------------------------------------
# Distro selection
# ---------------------------------------------------------------------------

is_supported() { [[ "$1" == ubuntu || "$1" == fedora ]] && [[ -f "$REPO/distros/$1.txt" ]]; }

# True if packages can be installed / removed here.
managed() { [[ "$DISTRO" != none ]] && is_supported "$DISTRO"; }

# Best guess from /etc/os-release; empty if unknown.
detect_distro() {
    local id="" like=""
    if [[ -r /etc/os-release ]]; then
        id="$(. /etc/os-release; echo "${ID:-}")"
        like="$(. /etc/os-release; echo "${ID_LIKE:-}")"
    fi
    case " $id $like " in
        *" ubuntu "*) echo ubuntu ;;
        *" arch "*)   echo arch ;;
        *" fedora "*) echo fedora ;;
    esac
}

choose_distro() {
    local detected i choice default=$(( ${#DISTRO_IDS[@]} + 1 ))
    detected="$(detect_distro)"

    if [[ "$DISTRO" == auto ]]; then
        DISTRO="${detected:-none}"
        log "Distro: $DISTRO"
    elif [[ -n "$DISTRO" ]]; then
        [[ "$DISTRO" == none || " ${DISTRO_IDS[*]} " == *" $DISTRO "* ]] \
            || die "Unknown distro: $DISTRO (choose: ${DISTRO_IDS[*]} none)"
    elif ! can_ask; then
        # No terminal to ask: use the detected distro, else skip packages.
        DISTRO="${detected:-none}"
        log "Distro: $DISTRO"
    else
        echo
        echo "Which distro is this? (installs packages for it)"
        for i in "${!DISTRO_IDS[@]}"; do
            local id="${DISTRO_IDS[$i]}" note=""
            is_supported "$id" || note="  (not supported yet)"
            [[ "$id" == "$detected" ]] && { note="$note  <- detected"; default=$((i + 1)); }
            printf '  %d) %s%s\n' $((i + 1)) "${DISTRO_LABELS[$i]}" "$note"
        done
        printf '  %d) None: skip packages, only link dotfiles\n' $(( ${#DISTRO_IDS[@]} + 1 ))
        while :; do
            read -r -p "Choose [${default}]: " choice
            choice="${choice:-$default}"
            if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#DISTRO_IDS[@]} + 1 )); then
                break
            fi
            echo "Enter a number from 1 to $(( ${#DISTRO_IDS[@]} + 1 ))."
        done
        if (( choice <= ${#DISTRO_IDS[@]} )); then
            DISTRO="${DISTRO_IDS[$((choice - 1))]}"
        else
            DISTRO="none"
        fi
        echo
    fi

    if [[ "$DISTRO" != none && -n "$detected" && "$DISTRO" != "$detected" ]]; then
        warn "You chose $DISTRO, but this looks like $detected."
    fi
    if [[ "$DISTRO" != none ]] && ! is_supported "$DISTRO"; then
        warn "$DISTRO isn't supported yet: not installing packages."
        warn "Install the ones in distros/fedora.txt yourself (names may differ)."
    fi
    if managed; then
        case "$DISTRO" in
            ubuntu) command -v apt-get >/dev/null || die "apt-get not found. Is this really Ubuntu? Re-run with --distro none to skip packages." ;;
            fedora) command -v dnf >/dev/null && command -v rpm >/dev/null \
                        || die "dnf not found. Is this really Fedora? Re-run with --distro none to skip packages." ;;
        esac
    fi
    return 0
}

# ---------------------------------------------------------------------------
# Package manager helpers (Ubuntu: apt, Fedora: dnf)
# ---------------------------------------------------------------------------

pkg_installed() {
    case "$DISTRO" in
        ubuntu) dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed" ;;
        fedora) rpm -q "$1" >/dev/null 2>&1 ;;
        *)      return 1 ;;
    esac
}

# Of the given packages, print those the enabled repos offer.
pkg_available() {
    (( $# )) || return 0
    case "$DISTRO" in
        ubuntu)
            apt-cache policy "$@" 2>/dev/null | awk '
                /^[^ ].*:$/                     { name = substr($0, 1, length($0) - 1) }
                /^  Candidate:/ && $2 != "(none)" { print name }' ;;
        fedora)
            dnf -q repoquery --available --qf '%{name}\n' "$@" 2>/dev/null | sort -u ;;
    esac
}

# Every installed package name, sorted (to see what a removal took).
pkg_all() {
    case "$DISTRO" in
        ubuntu) dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' | awk '$1 ~ /^ii/ { print $2 }' | sort -u ;;
        fedora) rpm -qa --qf '%{NAME}\n' | sort -u ;;
    esac
}

# Package that owns a program (path), empty if it didn't come from one.
pkg_owner() {
    local path out
    path="$(readlink -f "$1")"
    case "$DISTRO" in
        ubuntu)
            out="$(dpkg -S "$path" 2>/dev/null || dpkg -S "${path#/usr}" 2>/dev/null)" || return 0
            out="${out%%$'\n'*}"; echo "${out%%:*}" ;;
        fedora)
            out="$(rpm -qf --qf '%{NAME}\n' "$path" 2>/dev/null)" || return 0
            echo "${out%%$'\n'*}" ;;
    esac
}

# Other packages that removing $1 would take with it (ones that depend on it).
pkg_dependents() {
    case "$DISTRO" in
        ubuntu)
            apt-get -s remove "$1" 2>/dev/null | awk -v p="$1" '/^Remv / && $2 != p { print $2 }' ;;
        fedora)
            rpm -e --test "$1" 2>&1 | sed -n 's/.* is needed by (installed) //p' \
                | xargs -r rpm -q --qf '%{NAME}\n' 2>/dev/null | sort -u ;;
    esac
}

# Of our packages (list + editor/monitor), print those that depend on $1.
# (E.g. Fedora's rofimoji needs wofi, so wofi can't go while we use rofimoji.)
needed_by_ours() {
    local users
    case "$DISTRO" in
        ubuntu)  # "|pkg" = either-or dependency: rofi satisfies it, so skip those
            users="$(apt-cache rdepends --no-recommends --no-suggests --no-conflicts --no-breaks \
                         --no-replaces --no-enhances "$1" 2>/dev/null | sed -n 's/^  \([^ |]\)/\1/p' | sort -u)" ;;
        fedora)
            users="$(dnf -q repoquery --whatrequires "$1" --qf '%{name}\n' 2>/dev/null | sort -u)" ;;
    esac
    local pkg
    for pkg in "${PKG_LIST[@]}" "${EXTRA_PACKAGES[@]}"; do
        grep -qxF "$pkg" <<< "$users" && echo "$pkg"
    done
    return 0
}

# Package list: "name [@job]" per line. Fills PKG_LIST (names) and JOB_PKG.
PKG_LIST=()
declare -A JOB_PKG=()
load_package_list() {
    managed || return 0
    local line name job
    while IFS= read -r line; do
        line="${line%%#*}"
        read -r name job _ <<< "$line" || true
        [[ -n "$name" ]] || continue
        PKG_LIST+=("$name")
        [[ "$job" == @* ]] && JOB_PKG[${job#@}]="$name"
    done < "$REPO/distros/$DISTRO.txt"
    return 0
}

# ---------------------------------------------------------------------------
# Apps per job: ours, yours, or both
# ---------------------------------------------------------------------------

# yonko-settings (Apps menu) has the same tables: keep them in sync.
JOBS=(terminal filemanager launcher screenshot lock notifications bar idle polkit bluetooth)
declare -A JOB_LABEL=(
    [terminal]="Terminal"
    [filemanager]="File manager"
    [launcher]="App launcher"
    [screenshot]="Screenshot editor"
    [lock]="Lock screen"
    [notifications]="Notifications"
    [bar]="Bar"
    [idle]="Idle (dim, lock, screens off)"
    [polkit]="Password prompts (polkit agent)"
    [bluetooth]="Bluetooth manager"
)
# Jobs only one app can do at a time (both would run and fight).
CLASH_JOBS=" notifications bar idle polkit "
# Our app per job: the command written to the apps file.
declare -A OURS=(
    [terminal]="kitty"
    [filemanager]="nautilus"
    [launcher]="rofi -show drun"
    [screenshot]="swappy"
    [lock]="hyprlock"
    [notifications]="mako"
    [bar]="waybar"
    [idle]="hypridle"
    [polkit]="hyprpolkitagent"
    [bluetooth]="bluetui"
)
# Other apps that do the job (program names, or paths for polkit agents).
declare -A ALTS=(
    [terminal]="foot alacritty wezterm ghostty konsole gnome-terminal ptyxis xfce4-terminal tilix terminator"
    [filemanager]="thunar dolphin nemo pcmanfm pcmanfm-qt caja"
    [launcher]="fuzzel wofi tofi walker anyrun"
    [screenshot]="satty"
    [lock]="swaylock gtklock"
    [notifications]="dunst swaync fnott"
    [bar]="hyprpanel ironbar nwg-panel eww ags quickshell"
    [idle]="swayidle"
    [bluetooth]="blueman-manager overskride"
    [polkit]="/usr/libexec/polkit-gnome-authentication-agent-1 /usr/lib/policykit-1-gnome/polkit-gnome-authentication-agent-1 /usr/libexec/polkit-kde-authentication-agent-1 /usr/lib/*/libexec/polkit-kde-authentication-agent-1 /usr/libexec/polkit-mate-authentication-agent-1 /usr/lib/*/polkit-mate/polkit-mate-authentication-agent-1 lxpolkit lxqt-policykit-agent"
)
# How to start / run another app, where its name alone isn't enough.
# Empty: it can't be started generically (start it from user.lua).
declare -A ALT_CMD=(
    [wofi]="wofi --show drun"
    [tofi]="tofi-drun --drun-launch=true"
    [swayidle]="swayidle -w"
    [ags]="ags run"
    [quickshell]="qs"
    [eww]=""
)
# Dotfiles that only make sense with our app.
declare -A JOB_STOW=( [terminal]=kitty [notifications]=mako [bar]=waybar )

declare -A CHOICE=()   # job -> ours | yours | both
declare -A APP=()      # job -> command (apps file)
REMOVE_PKGS=()         # your packages to uninstall (with what depends on them)
SWITCH_OFF=()          # your apps to switch off (paths)
SKIP_PKGS=()           # our packages not installed (you keep yours)
SKIP_STOW=()           # our dotfiles not linked
KEPT=()                # "job: app" lines for the summary
START_HINTS=()         # kept apps we can't start for you

is_clash() { [[ "$CLASH_JOBS" == *" $1 "* ]]; }
name_of() { local n="${1%% *}"; echo "${n##*/}"; }
have() { [[ "$1" == /* ]] && [[ -x "$1" ]] || command -v "$1" >/dev/null 2>&1; }
# Command to use for another app: a known one, its name if it's on PATH, else its path.
alt_cmd() {
    local n; n="$(name_of "$1")"
    if [[ -n "${ALT_CMD[$n]+x}" ]]; then
        echo "${ALT_CMD[$n]}"
    elif command -v "$n" >/dev/null; then
        echo "$n"
    else
        echo "$1"
    fi
}

ours_present() {
    local job="$1" pkg="${JOB_PKG[$1]:-}"
    if [[ -n "$pkg" ]] && managed; then
        pkg_installed "$pkg"
    elif [[ "$job" == polkit ]]; then
        [[ -x /usr/libexec/hyprpolkitagent || -x /usr/lib/hyprpolkitagent/hyprpolkitagent ]]
    else
        have "$(name_of "${OURS[$job]}")"
    fi
}

# Installed alternatives for a job, one path per line.
find_alts() {
    local alt
    # Unquoted on purpose: polkit entries are globs (/usr/lib/*/...).
    for alt in ${ALTS[$1]}; do
        if [[ "$alt" == /* ]]; then
            [[ -x "$alt" ]] && echo "$alt"
        else
            command -v "$alt" 2>/dev/null || true
        fi
    done | awk '!seen[$0]++'
}

# The app saved for a job by an earlier run (apps file); fails if none.
saved_app() {
    [[ -r "$APPS_FILE" ]] || return 1
    local line
    line="$(grep -E "^[[:space:]]*$1[[:space:]]*=" "$APPS_FILE" | tail -n1)" || return 1
    line="${line#*=}"
    line="${line#"${line%%[![:space:]]*}"}"
    printf '%s\n' "${line%"${line##*[![:space:]]}"}"
}

# Add your package to the uninstall list, after checking what goes with it.
# Returns 1 if it can't be (or shouldn't be) uninstalled.
plan_removal() {
    local path="$1" name pkg deps
    name="$(name_of "$path")"
    if ! managed; then
        warn "Can't uninstall $name here (packages are managed only on Ubuntu and Fedora)."
        return 1
    fi
    pkg="$(pkg_owner "$path")"
    if [[ -z "$pkg" ]]; then
        warn "$name didn't come from a package (built or copied by hand): not uninstalling it."
        return 1
    fi
    local needs
    needs="$(needed_by_ours "$pkg" | tr '\n' ' ')"
    if [[ -n "$needs" ]]; then
        warn "Not uninstalling $name: ${needs% } (part of yonko) needs it. It stays installed."
        return 1
    fi
    deps="$(pkg_dependents "$pkg" | tr '\n' ' ')"
    deps="${deps% }"
    if [[ -n "$deps" ]]; then
        warn "Uninstalling $pkg would also remove: $deps"
        if ! can_ask || ! yes_no "Uninstall all of these? (No: keep $name installed)"; then
            return 1
        fi
    fi
    REMOVE_PKGS+=("$pkg")
    [[ -n "$deps" ]] && REMOVE_PKGS+=($deps)
    return 0
}

decide_job() {
    local job="$1" ours="${OURS[$1]}" oname label="${JOB_LABEL[$1]}" saved path
    oname="$(name_of "$ours")"

    # Answered before: keep that answer (unless --reconfigure, or the app is gone).
    if (( !RECONFIGURE )) && saved="$(saved_app "$job")"; then
        if [[ "$saved" == "$ours" ]]; then
            CHOICE[$job]=ours; APP[$job]="$ours"; return
        elif [[ -z "$saved" ]] || have "${saved%% *}"; then
            CHOICE[$job]=yours; APP[$job]="$saved"
            KEPT+=("$label: ${saved:-(nothing: you start it yourself)}")
            return
        fi
    fi

    local alts=()
    mapfile -t alts < <(find_alts "$job")
    CHOICE[$job]=ours; APP[$job]="$ours"
    (( ${#alts[@]} )) || return 0

    local names=() p
    for p in "${alts[@]}"; do names+=("$(name_of "$p")"); done
    local yours="${names[*]}"; yours="${yours// / and }"

    # Side-by-side jobs where you already have ours too: nothing to decide.
    if ! is_clash "$job" && ours_present "$job"; then
        CHOICE[$job]=both
        return
    fi

    if ! can_ask; then
        # Never touch your apps without asking.
        if is_clash "$job"; then
            CHOICE[$job]=yours; APP[$job]="$(alt_cmd "${alts[0]}")"
            log "$label: keeping your ${names[0]} (only one can run; re-run in a terminal to choose)."
        else
            CHOICE[$job]=both
        fi
    elif is_clash "$job"; then
        local unused="$oname is not installed"
        ours_present "$job" && unused="$oname is not used"
        local options=("Use ours ($oname): your $yours is switched off (you can also uninstall it)")
        for p in "${names[@]}"; do options+=("Keep your $p: $unused"); done
        pick 1 "$label: you have $yours. Only one can run at a time." "${options[@]}"
        if (( PICK == 1 )); then
            CHOICE[$job]=ours
            for p in "${alts[@]}"; do
                SWITCH_OFF+=("$p")
                if managed && yes_no "Uninstall $(name_of "$p") too? (No: it stays installed, switched off)"; then
                    plan_removal "$p" || true
                fi
            done
            echo
        else
            CHOICE[$job]=yours; APP[$job]="$(alt_cmd "${alts[$((PICK - 2))]}")"
        fi
    else
        local keep_note="$oname is not installed"
        [[ "$job" == launcher ]] && keep_note="it opens on SUPER+Space; rofi is still installed for the menus"
        local options=("Use ours ($oname): uninstall your $yours")
        managed || options=("Use ours ($oname): your $yours stays installed, unused")
        for p in "${names[@]}"; do options+=("Keep your $p: $keep_note"); done
        options+=("Keep both: $oname is installed and used by the shortcuts; your $yours stays")
        pick "${#options[@]}" "$label: you have $yours." "${options[@]}"
        if (( PICK == 1 )); then
            CHOICE[$job]=ours
            if managed; then
                for p in "${alts[@]}"; do plan_removal "$p" || true; done
            fi
        elif (( PICK == ${#options[@]} )); then
            CHOICE[$job]=both
        else
            CHOICE[$job]=yours; APP[$job]="$(alt_cmd "${alts[$((PICK - 2))]}")"
        fi
    fi

    if [[ "${CHOICE[$job]}" == yours ]]; then
        KEPT+=("$label: ${APP[$job]:-$(name_of "${alts[0]}")}")
        if [[ -z "${APP[$job]}" ]]; then
            START_HINTS+=("$label: start your $(name_of "${alts[0]}") from ${USER_LUA/#$HOME/\~}")
        fi
    fi
}

decide_apps() {
    local job pkg
    for job in "${JOBS[@]}"; do
        # No Bluetooth adapter: nothing to decide (or download) yet; asked on
        # a later run once there is one.
        if [[ "$job" == bluetooth ]] && ! has_bt_adapter && ! saved_app bluetooth >/dev/null; then
            CHOICE[$job]=ours; APP[$job]="${OURS[$job]}"
            continue
        fi
        decide_job "$job"
    done
    for job in "${JOBS[@]}"; do
        [[ "${CHOICE[$job]}" == yours ]] || continue
        # rofi drives every menu, so it's installed even with your launcher.
        pkg="${JOB_PKG[$job]:-}"
        [[ -n "$pkg" && "$job" != launcher ]] && SKIP_PKGS+=("$pkg")
        [[ -n "${JOB_STOW[$job]:-}" ]] && SKIP_STOW+=("${JOB_STOW[$job]}")
    done
    # One package can be the answer to two jobs: list it once.
    if (( ${#REMOVE_PKGS[@]} )); then
        mapfile -t REMOVE_PKGS < <(printf '%s\n' "${REMOVE_PKGS[@]}" | awk '!seen[$0]++')
    fi
    return 0
}

write_apps_file() {
    local job content
    content="# Which app yonko uses for each job. Written by install.sh from your answers;
# read by Hyprland (modules/apps.lua) and the scripts (yonko-app).
# Edit a line to switch apps, then reload (SUPER+SHIFT+R). Empty = nothing.
"
    for job in "${JOBS[@]}"; do
        content+="$job=${APP[$job]}"$'\n'
    done
    (( DRY_RUN )) && return 0
    [[ -f "$APPS_FILE" && "$(<"$APPS_FILE")"$'\n' == "$content" ]] && return 0
    mkdir -p "$STATE_DIR"
    printf '%s' "$content" > "$APPS_FILE"
}

# Stop one of your apps from starting, without uninstalling it: disable its
# systemd user unit and hide its autostart entry (recorded, so uninstall turns
# it back on), and stop it if it's running now.
AUTOSTART_DIR="$CONFIG/autostart"
switch_off() {
    local path="$1" name unit f base mine
    name="$(name_of "$path")"
    unit="$name.service"
    if [[ "$(systemctl --user is-enabled "$unit" 2>/dev/null)" == enabled ]]; then
        log "Switching off $name: disabling $unit"
        run systemctl --user disable --now "$unit"
        record unit "$unit"
    fi
    for f in /etc/xdg/autostart/*.desktop "$AUTOSTART_DIR"/*.desktop; do
        [[ -f "$f" ]] || continue
        grep -qE "^Exec=(.*/)?$name( |$)" "$f" || continue
        base="${f##*/}"; mine="$AUTOSTART_DIR/$base"
        if [[ "$f" == "$AUTOSTART_DIR/"* ]]; then
            grep -qx 'Hidden=true' "$f" && continue
            log "Switching off $name: moving ${f/#$HOME/\~} aside"
            run mv "$f" "$f.bak.$TS"
            record backup "$f" "$f.bak.$TS"
        elif [[ ! -e "$mine" ]]; then
            log "Switching off $name: hiding its autostart entry"
            if (( !DRY_RUN )); then
                if [[ ! -d "$AUTOSTART_DIR" ]]; then
                    mkdir -p "$AUTOSTART_DIR"
                    record mkdir "$AUTOSTART_DIR"
                fi
                printf '[Desktop Entry]\nType=Application\nName=%s\nHidden=true\n' "$name" > "$mine"
                record file "$mine"
            fi
        fi
    done
    if (( ${#name} <= 15 )); then
        pgrep -x "$name" >/dev/null && run pkill -x "$name"
    else
        pgrep -f "$path" >/dev/null && run pkill -f "$path"
    fi
    return 0
}

switch_off_yours() {
    local p
    for p in "${SWITCH_OFF[@]}"; do switch_off "$p"; done
}

uninstall_yours() {
    (( ${#REMOVE_PKGS[@]} )) || return 0
    if (( DRY_RUN )); then
        printf '   [dry-run] uninstall %s\n' "${REMOVE_PKGS[*]}"
        return 0
    fi
    # Check again now that our packages are in: never take one of them (or
    # anything you didn't agree to) along.
    local pkg dep keep=() approved=" ${REMOVE_PKGS[*]} "
    for pkg in "${REMOVE_PKGS[@]}"; do
        pkg_installed "$pkg" || continue
        for dep in $(pkg_dependents "$pkg"); do
            if [[ "$approved" != *" $dep "* ]]; then
                warn "Not uninstalling $pkg: $dep depends on it."
                continue 2
            fi
        done
        keep+=("$pkg")
    done
    REMOVE_PKGS=("${keep[@]}")
    (( ${#REMOVE_PKGS[@]} )) || return 0

    local before after gone manager="$DISTRO" ok=1
    before="$(pkg_all)"
    log "Uninstalling: ${REMOVE_PKGS[*]}"
    case "$DISTRO" in
        ubuntu) sudo apt-get remove -y "${REMOVE_PKGS[@]}" || ok=0; manager=apt ;;
        # Keep their unused dependencies: removing only what was asked for
        # means uninstall.sh can bring back exactly that.
        fedora) sudo dnf remove -y --setopt=clean_requirements_on_remove=False "${REMOVE_PKGS[@]}" || ok=0; manager=dnf ;;
    esac
    after="$(pkg_all)"
    gone="$(comm -23 <(printf '%s\n' "$before") <(printf '%s\n' "$after"))"
    for pkg in $gone; do
        record removed "$manager" "$pkg"
    done
    (( ok )) || warn "Uninstalling failed; your apps stay installed (and switched off where chosen)."
    return 0
}

# Start our background apps now if Hyprland is running (it starts them itself
# from the next login on).
start_apps() {
    (( DRY_RUN )) && return 0
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || return 0
    local job name
    for job in bar notifications idle; do
        [[ "${CHOICE[$job]}" != yours ]] || continue
        name="$(name_of "${OURS[$job]}")"
        command -v "$name" >/dev/null || continue
        pgrep -x "$name" >/dev/null || { setsid -f "$name" >/dev/null 2>&1 && log "Started $name"; }
    done
    if [[ "${CHOICE[polkit]}" != yours ]]; then
        systemctl --user start hyprpolkitagent >/dev/null 2>&1 || true
    fi
    return 0
}

# ---------------------------------------------------------------------------
# Text editor (default app for text files)
# ---------------------------------------------------------------------------

# Desktop entry per choice. Neovim runs in the terminal through a launcher of
# our own: Neovim's own entry asks for "a terminal", which most apps can't find.
NVIM_DESKTOP="${XDG_DATA_HOME:-$HOME/.local/share}/applications/yonko-nvim.desktop"
EDITOR_MIME_TYPES=(text/plain text/markdown text/x-log)

editor_package() { case "$1" in gnome) echo gnome-text-editor ;; nvim) echo neovim ;; esac; }
editor_desktop() {
    case "$1" in
        gnome) echo org.gnome.TextEditor.desktop ;;
        nvim)  echo "${NVIM_DESKTOP##*/}" ;;
    esac
}

choose_editor() {
    local saved="" choice
    [[ -r "$EDITOR_FILE" ]] && saved="$(<"$EDITOR_FILE")"

    if [[ -z "$EDITOR_CHOICE" && -n "$saved" ]]; then
        EDITOR_CHOICE="$saved"
    elif [[ -z "$EDITOR_CHOICE" ]] && ! can_ask; then
        EDITOR_CHOICE=keep   # no one to ask: change nothing
    elif [[ -z "$EDITOR_CHOICE" ]]; then
        pick 1 "Which app should open text files (.txt, .md, logs)?" \
            "GNOME Text Editor: small, follows the light/dark theme" \
            "Neovim, in a terminal window" \
            "Keep the current one"
        case "$PICK" in 1) EDITOR_CHOICE=gnome ;; 2) EDITOR_CHOICE=nvim ;; 3) EDITOR_CHOICE=keep ;; esac
    fi

    case "$EDITOR_CHOICE" in
        gnome|nvim|keep) ;;
        *) die "Unknown editor: $EDITOR_CHOICE (choose: gnome nvim keep)" ;;
    esac
    if [[ "$EDITOR_CHOICE" != "$saved" ]] && (( !DRY_RUN )); then
        mkdir -p "$STATE_DIR"
        printf '%s\n' "$EDITOR_CHOICE" > "$EDITOR_FILE"
    fi
    [[ "$EDITOR_CHOICE" == keep ]] || EXTRA_PACKAGES+=("$(editor_package "$EDITOR_CHOICE")")
    return 0
}

write_nvim_launcher() {
    local content
    content="[Desktop Entry]
Type=Application
Name=Neovim
GenericName=Text Editor
Comment=Edit text files in Neovim, in a terminal window
TryExec=nvim
Exec=$HOME/.local/bin/yonko-term --class nvim -- nvim %F
Icon=nvim
Terminal=false
NoDisplay=true
MimeType=text/plain;text/markdown;text/x-log;
Categories=Utility;TextEditor;
"
    [[ -f "$NVIM_DESKTOP" && "$(<"$NVIM_DESKTOP")"$'\n' == "$content" ]] && return 0
    if (( DRY_RUN )); then
        printf '   [dry-run] write %s\n' "$NVIM_DESKTOP"
        return 0
    fi
    local dir="${NVIM_DESKTOP%/*}"
    if [[ ! -d "$dir" ]]; then
        mkdir -p "$dir"
        record mkdir "$dir"
    fi
    [[ -f "$NVIM_DESKTOP" ]] || record file "$NVIM_DESKTOP"
    printf '%s' "$content" > "$NVIM_DESKTOP"
}

# The user's own default for a type (from mimeapps.list), empty if they have
# none and the system default applies. That's what uninstall.sh restores.
user_default() {
    local list="$CONFIG/mimeapps.list"
    [[ -f "$list" ]] || return 0
    awk -v key="$1=" '
        /^\[/ { section = $0; next }
        section == "[Default Applications]" && index($0, key) == 1 { print substr($0, length(key) + 1); exit }
    ' "$list"
}

set_default_editor() {
    [[ "$EDITOR_CHOICE" == keep ]] && return 0
    local bin=gnome-text-editor desktop type current previous
    [[ "$EDITOR_CHOICE" == nvim ]] && bin=nvim
    if ! command -v "$bin" >/dev/null && (( !DRY_RUN )); then
        warn "$bin isn't installed: not making it the text editor (install it, then re-run)."
        return 0
    fi
    command -v xdg-mime >/dev/null || { warn "xdg-mime missing (package xdg-utils): can't set the text editor."; return 0; }

    [[ "$EDITOR_CHOICE" == nvim ]] && write_nvim_launcher
    desktop="$(editor_desktop "$EDITOR_CHOICE")"
    for type in "${EDITOR_MIME_TYPES[@]}"; do
        current="$(xdg-mime query default "$type" 2>/dev/null || true)"
        [[ "$current" == "$desktop" ]] && continue
        previous="$(user_default "$type")"
        run xdg-mime default "$desktop" "$type"
        record mime "$type" "$previous"
    done
    log "Text files open in: $([[ "$EDITOR_CHOICE" == nvim ]] && echo "Neovim" || echo "GNOME Text Editor")"
}

# ---------------------------------------------------------------------------
# System monitor (Waybar CPU / RAM click)
# ---------------------------------------------------------------------------

choose_monitor() {
    local saved=""
    [[ -r "$MONITOR_FILE" ]] && saved="$(<"$MONITOR_FILE")"

    if [[ -z "$MONITOR_CHOICE" && -n "$saved" ]]; then
        MONITOR_CHOICE="$saved"
    elif [[ -z "$MONITOR_CHOICE" ]] && ! can_ask; then
        return 0   # no one to ask: install nothing; yonko-monitor uses what's there
    elif [[ -z "$MONITOR_CHOICE" ]]; then
        pick 1 "Which system monitor should the Waybar CPU / RAM click open?" \
            "btop: graphs for CPU, memory, disks, network; follows the theme" \
            "htop: the classic process list"
        case "$PICK" in 1) MONITOR_CHOICE=btop ;; 2) MONITOR_CHOICE=htop ;; esac
    fi

    case "$MONITOR_CHOICE" in
        btop|htop) ;;
        *) die "Unknown monitor: $MONITOR_CHOICE (choose: btop htop)" ;;
    esac
    if [[ "$MONITOR_CHOICE" != "$saved" ]] && (( !DRY_RUN )); then
        mkdir -p "$STATE_DIR"
        printf '%s\n' "$MONITOR_CHOICE" > "$MONITOR_FILE"
    fi
    EXTRA_PACKAGES+=("$MONITOR_CHOICE")   # same package name on Ubuntu and Fedora
}

# ---------------------------------------------------------------------------
# Wallpaper (optional: hyprpaper, SUPER+W)
# ---------------------------------------------------------------------------

choose_wallpaper() {
    local saved=""
    [[ -r "$WALLPAPER_FILE" ]] && saved="$(<"$WALLPAPER_FILE")"

    if [[ -z "$WALLPAPER_CHOICE" && -n "$saved" ]]; then
        WALLPAPER_CHOICE="$saved"
    elif [[ -z "$WALLPAPER_CHOICE" ]] && ! can_ask; then
        return 0   # no one to ask: no wallpaper (the plain theme color); asked next time
    elif [[ -z "$WALLPAPER_CHOICE" ]]; then
        pick 1 "Wallpaper?" \
            "None: the plain theme color (nothing extra runs)" \
            "Wallpapers with hyprpaper: images from ~/Pictures/Wallpapers, SUPER+W for the next"
        case "$PICK" in 1) WALLPAPER_CHOICE=no ;; 2) WALLPAPER_CHOICE=yes ;; esac
    fi

    case "$WALLPAPER_CHOICE" in
        yes|no) ;;
        *) die "Unknown --wallpaper value: $WALLPAPER_CHOICE (choose: yes no)" ;;
    esac
    if [[ "$WALLPAPER_CHOICE" != "$saved" ]] && (( !DRY_RUN )); then
        mkdir -p "$STATE_DIR"
        printf '%s\n' "$WALLPAPER_CHOICE" > "$WALLPAPER_FILE"
    fi
    [[ "$WALLPAPER_CHOICE" == yes ]] && EXTRA_PACKAGES+=(hyprpaper)   # same name on Ubuntu and Fedora
    return 0
}

# ---------------------------------------------------------------------------
# Dim screens (optional: hyprsunset, for screens without a backlight)
# ---------------------------------------------------------------------------

choose_dim() {
    local saved=""
    [[ -r "$DIM_FILE" ]] && saved="$(<"$DIM_FILE")"

    if [[ -z "$DIM_CHOICE" && -n "$saved" ]]; then
        DIM_CHOICE="$saved"
    elif [[ -z "$DIM_CHOICE" ]] && ! can_ask; then
        return 0   # no one to ask: off (nothing extra runs); asked next time
    elif [[ -z "$DIM_CHOICE" ]]; then
        pick 1 "Dim screens without a backlight (desktops, external monitors) when you're away?" \
            "No: only laptop backlights dim (nothing extra runs)" \
            "Yes: with hyprsunset, which runs in the background (~7 MB, idle; no color tint)"
        case "$PICK" in 1) DIM_CHOICE=no ;; 2) DIM_CHOICE=yes ;; esac
    fi

    case "$DIM_CHOICE" in
        yes|no) ;;
        *) die "Unknown --dim-screens value: $DIM_CHOICE (choose: yes no)" ;;
    esac
    if [[ "$DIM_CHOICE" != "$saved" ]] && (( !DRY_RUN )); then
        mkdir -p "$STATE_DIR"
        printf '%s\n' "$DIM_CHOICE" > "$DIM_FILE"
    fi
    [[ "$DIM_CHOICE" == yes ]] && EXTRA_PACKAGES+=(hyprsunset)   # same name on Ubuntu and Fedora
    return 0
}

# Start (or stop) yonko's hyprsunset now, if Hyprland is running.
setup_dim() {
    [[ -n "$DIM_CHOICE" ]] && (( !DRY_RUN )) || return 0
    local brightness="$REPO/bin/.local/bin/yonko-brightness"
    if [[ "$DIM_CHOICE" == no ]]; then
        "$brightness" screens off
    elif ! command -v hyprsunset >/dev/null; then
        warn "hyprsunset isn't installed, so screens without a backlight won't dim (install it, then: yonko-brightness screens on)."
    else
        "$brightness" screens start
    fi
}

# Create the folder SUPER+W cycles through (recorded), and show the wallpaper
# now if Hyprland is running; or stop hyprpaper if wallpapers were turned off.
setup_wallpaper() {
    [[ -n "$WALLPAPER_CHOICE" ]] || return 0
    local wallpaper="$REPO/bin/.local/bin/yonko-wallpaper"
    if [[ "$WALLPAPER_CHOICE" == no ]]; then
        (( DRY_RUN )) || pkill -x hyprpaper 2>/dev/null || true
        return 0
    fi
    local d made=()
    for d in "$WALLPAPER_DIR" "${WALLPAPER_DIR%/*}"; do
        [[ -d "$d" ]] || made=("$d" "${made[@]}")
    done
    for d in "${made[@]}"; do
        run mkdir -p "$d"
        record mkdir "$d"
    done
    (( DRY_RUN )) && return 0
    if ! command -v hyprpaper >/dev/null; then
        warn "hyprpaper isn't installed, so no wallpaper yet (install it, then: yonko-wallpaper on)."
    elif [[ -z "$("$wallpaper" list | head -n1)" ]]; then
        log "Put wallpapers (jpg, png, webp) in ${WALLPAPER_DIR/#$HOME/\~}, then press SUPER+W."
    elif [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        "$wallpaper" restore || true
    fi
}

# ---------------------------------------------------------------------------
# Login screen (greetd + tuigreet), only where there is none
# ---------------------------------------------------------------------------

GREETD_CONF=/etc/greetd/config.toml
TUIGREET_CACHE=/var/cache/tuigreet   # where --remember keeps the last user
LOGIN_ACTION=""   # "" (nothing to do) | setup (install / update ours)
LOGIN_NOTE=""     # one line for the plan

# Display manager enabled now (gdm, sddm, ...), empty if none. Most claim
# display-manager.service; per-console ones (ly@tty2) are enabled into a target.
enabled_dm() {
    local link=/etc/systemd/system/display-manager.service dm
    if [[ -L "$link" ]]; then
        basename "$(readlink -f "$link")" .service
        return 0
    fi
    for dm in $(installed_dms); do
        if compgen -G "/etc/systemd/system/*.wants/$dm@*.service" >/dev/null \
            || compgen -G "/etc/systemd/system/*.wants/$dm.service" >/dev/null; then
            echo "$dm"
            return 0
        fi
    done
}

# How to switch one on (ly runs per console: ly@tty2).
enable_hint() {
    local dir
    for dir in /usr/lib/systemd/system /lib/systemd/system; do
        if [[ -e "$dir/$1.service" ]]; then
            echo "sudo systemctl enable $1.service"; return
        elif compgen -G "$dir/$1@*.service" >/dev/null; then
            echo "sudo systemctl enable $1@tty2.service (see its docs)"; return
        fi
    done
}

# Display managers installed (enabled or not).
installed_dms() {
    local dm dir
    for dm in gdm sddm lightdm lxdm ly greetd cosmic-greeter xdm slim; do
        for dir in /usr/lib/systemd/system /lib/systemd/system /etc/systemd/system; do
            if [[ -e "$dir/$dm.service" ]] || compgen -G "$dir/$dm@*.service" >/dev/null; then
                echo "$dm"; break
            fi
        done
    done | awk '!seen[$0]++'
}

# True if an earlier run set up the login screen (it's in the change log).
login_is_ours() { grep -q "^sysunit	greetd.service$" "$STATE_LOG" 2>/dev/null || grep -q "^sysbackup	$GREETD_CONF	" "$STATE_LOG" 2>/dev/null; }

decide_login() {
    local saved="" dm others
    [[ -r "$LOGIN_FILE" ]] && saved="$(<"$LOGIN_FILE")"
    if [[ "$LOGIN_CHOICE" == none ]] && (( !DRY_RUN )); then
        mkdir -p "$STATE_DIR"; echo none > "$LOGIN_FILE"
    fi
    [[ -z "$LOGIN_CHOICE" ]] && LOGIN_CHOICE="$saved"
    managed || return 0
    command -v systemctl >/dev/null || return 0

    dm="$(enabled_dm)"
    if login_is_ours; then
        LOGIN_ACTION=setup      # ours from an earlier run: keep its config current
        return 0
    fi
    if [[ "$LOGIN_CHOICE" == none ]]; then
        LOGIN_NOTE="not set up (--no-login-screen); log in on the console and run start-hyprland"
        return 0
    fi
    if [[ -n "$dm" ]]; then
        LOGIN_NOTE="you already have one ($dm): keeping it. Pick Hyprland there."
        return 0
    fi
    others="$(installed_dms | tr '\n' ' ')"; others="${others% }"
    if [[ -n "$others" ]]; then
        LOGIN_NOTE="you have $others installed (not switched on): keeping it. To use it: $(enable_hint "${others%% *}")"
        return 0
    fi
    LOGIN_ACTION=setup
    LOGIN_NOTE="none found: setting up greetd + tuigreet (a minimal text login), and booting into it"
    EXTRA_PACKAGES+=(greetd tuigreet)
    # Fedora: SELinux rules for greetd.
    [[ "$DISTRO" == fedora ]] && EXTRA_PACKAGES+=(greetd-selinux)
    return 0
}

# Our greetd config: tuigreet in greys, clock on top, remembers the last user
# and session, starts Hyprland.
greetd_config() {
    local user vt cmd
    user="$(sed -n 's/^[[:space:]]*user[[:space:]]*=[[:space:]]*"\(.*\)".*/\1/p' "$GREETD_CONF" 2>/dev/null | tail -n1)"
    vt="$(sed -n 's/^[[:space:]]*vt[[:space:]]*=[[:space:]]*\([0-9]*\).*/\1/p' "$GREETD_CONF" 2>/dev/null | head -n1)"
    [[ -n "$user" ]] || user="$( [[ "$DISTRO" == ubuntu ]] && echo _greetd || echo greetd )"
    [[ -n "$vt" ]] || vt=1
    cmd=Hyprland
    command -v start-hyprland >/dev/null && cmd=start-hyprland
    cat <<EOF
# Login screen: greetd + tuigreet, in yonko's greys.
# Written by yonko's install.sh; ./uninstall.sh puts the original back.
# Options: man tuigreet. F2 command, F3 session, F12 power.

[terminal]
vt = $vt

[default_session]
command = "tuigreet --time --time-format '%a %d %b   %H:%M' --width 48 --remember --remember-user-session --asterisks --window-padding 1 --container-padding 2 --cmd $cmd --theme 'border=darkgray;text=gray;prompt=gray;time=white;greet=white;action=darkgray;button=white;container=black;input=white'"
user = "$user"
EOF
}

setup_login() {
    [[ "$LOGIN_ACTION" == setup ]] || return 0
    if (( DRY_RUN )); then
        printf '   [dry-run] set up greetd + tuigreet (%s)\n' "$GREETD_CONF"
        return 0
    fi
    if ! command -v greetd >/dev/null && [[ ! -x /usr/sbin/greetd ]] || ! command -v tuigreet >/dev/null; then
        warn "greetd / tuigreet aren't installed: no login screen. Start Hyprland with start-hyprland."
        return 0
    fi

    local content user
    content="$(greetd_config)"
    if [[ ! -f "$GREETD_CONF" || "$(sudo cat "$GREETD_CONF")" != "$content" ]]; then
        if [[ -f "$GREETD_CONF" ]] && ! grep -q "^sysbackup	$GREETD_CONF	" "$STATE_LOG" 2>/dev/null; then
            sudo cp -p "$GREETD_CONF" "$GREETD_CONF.bak.$TS"
            record sysbackup "$GREETD_CONF" "$GREETD_CONF.bak.$TS"
        fi
        printf '%s\n' "$content" | sudo tee "$GREETD_CONF" >/dev/null
        log "Login screen: wrote $GREETD_CONF"
    fi

    # --remember keeps the last user here; Fedora doesn't create it.
    user="$(sed -n 's/^user = "\(.*\)"$/\1/p' <<< "$content")"
    if [[ ! -d "$TUIGREET_CACHE" ]]; then
        sudo mkdir -p "$TUIGREET_CACHE"
        sudo chown "$user:" "$TUIGREET_CACHE" 2>/dev/null || true
        command -v restorecon >/dev/null && sudo restorecon "$TUIGREET_CACHE" 2>/dev/null
        record sysdir "$TUIGREET_CACHE"
    fi

    if [[ "$(systemctl is-enabled greetd.service 2>/dev/null)" != enabled ]]; then
        sudo systemctl enable greetd.service
        record sysunit greetd.service
        log "Login screen: greetd switched on (from the next boot)"
    fi
    # A minimal install boots to the text console; the login screen needs the
    # graphical target.
    local target
    target="$(systemctl get-default 2>/dev/null || true)"
    if [[ -n "$target" && "$target" != graphical.target ]]; then
        sudo systemctl set-default graphical.target
        record target "$target"
    fi
    return 0
}

# ---------------------------------------------------------------------------
# Packages: the plan
# ---------------------------------------------------------------------------

INSTALL=()       # missing and available: will be installed
UNAVAILABLE=()   # missing, but no enabled repo has it
PRESENT=0        # already installed (count)

plan_packages() {
    managed || return 0
    local wanted=() missing=() pkg avail
    for pkg in "${PKG_LIST[@]}" "${EXTRA_PACKAGES[@]}"; do
        [[ " ${SKIP_PKGS[*]} " == *" $pkg "* ]] && continue
        [[ " ${wanted[*]} " == *" $pkg "* ]] && continue
        wanted+=("$pkg")
    done
    for pkg in "${wanted[@]}"; do
        if pkg_installed "$pkg"; then
            PRESENT=$((PRESENT + 1))
        else
            missing+=("$pkg")
        fi
    done
    (( ${#missing[@]} )) || return 0
    avail=" $(pkg_available "${missing[@]}" | tr '\n' ' ') "
    for pkg in "${missing[@]}"; do
        if [[ "$avail" == *" $pkg "* ]]; then
            INSTALL+=("$pkg")
        else
            UNAVAILABLE+=("$pkg")
        fi
    done
}

install_packages() {
    (( ${#INSTALL[@]} )) || return 0
    log "Installing: ${INSTALL[*]}"
    local pkg
    if (( DRY_RUN )); then
        printf '   [dry-run] install %s\n' "${INSTALL[*]}"
        return 0
    fi
    case "$DISTRO" in
        ubuntu) sudo apt-get install -y "${INSTALL[@]}" ;;
        fedora) sudo dnf install -y "${INSTALL[@]}" ;;
    esac
    for pkg in "${INSTALL[@]}"; do
        case "$DISTRO" in
            ubuntu) record apt "$pkg" ;;
            fedora) record dnf "$pkg" ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Fonts
# ---------------------------------------------------------------------------

font_missing() {
    ! { command -v fc-list >/dev/null && [[ -n "$(fc-list "$NERD_FONT" family 2>/dev/null)" ]]; }
}

install_fonts() {
    local dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/FantasqueSansMono" tmp tool existed=0
    font_missing || return 0
    for tool in curl tar xz; do
        if ! command -v "$tool" >/dev/null && (( !DRY_RUN )); then
            warn "Can't download the Nerd Font ($tool is missing): icons will show as boxes."
            warn "Install $tool, then re-run ./install.sh (or install \"$NERD_FONT\" yourself)."
            return 0
        fi
    done
    if (( DRY_RUN )); then
        printf '   [dry-run] download %s into %s\n' "$NERD_FONT" "$dir"
        return 0
    fi

    log "Downloading $NERD_FONT (icons in the bar, menus and prompt)"
    [[ -d "$dir" ]] && existed=1
    # Record folders made on the way (e.g. ~/.local/share/fonts), so
    # uninstall.sh removes them again once they're empty.
    local d made=()
    for d in "${dir%/*}" "${dir%/*/*}"; do
        [[ -d "$d" ]] || made=("$d" "${made[@]}")
    done
    tmp="$(mktemp -d)"
    if ! curl -fsSL --retry 2 --connect-timeout 15 -o "$tmp/font.tar.xz" "$NERD_FONT_URL"; then
        warn "Downloading the Nerd Font failed: icons will show as boxes. Re-run ./install.sh later."
    elif ! printf '%s  %s\n' "$NERD_FONT_SHA256" "$tmp/font.tar.xz" | sha256sum -c --status; then
        warn "The Nerd Font download doesn't match its checksum: not installed (icons will show as boxes)."
    elif mkdir -p "$dir" && tar -xJf "$tmp/font.tar.xz" -C "$dir"; then
        # Only a folder this script created is removed again by uninstall.sh.
        for d in "${made[@]}"; do record mkdir "$d"; done
        (( existed )) || record font "$dir"
        command -v fc-cache >/dev/null && fc-cache -f "$dir" >/dev/null 2>&1 || true
        log "Installed $NERD_FONT into ${dir/#$HOME/\~}"
    else
        warn "Unpacking the Nerd Font failed: icons will show as boxes. Re-run ./install.sh later."
        (( existed )) || rm -rf "$dir"
    fi
    rm -rf "$tmp"
}

# ---------------------------------------------------------------------------
# Bluetooth (bluetui), only on machines with an adapter
# ---------------------------------------------------------------------------

has_bt_adapter() { compgen -G '/sys/class/bluetooth/hci*' >/dev/null; }

BLUETUI_PLANNED=0     # bluetui gets downloaded this run (first install or update)
BLUETUI_OLD=""        # the version it replaces, when it's an update
BLUETUI_DROP=0        # our download gets replaced by the distro's package
BT_SERVICE_PLANNED=0  # the Bluetooth service gets turned on (first install only)

# The bluetui yonko downloaded (recorded in the change log), if it's there.
# A bluetui you installed yourself is never updated or removed.
bluetui_ours() { [[ -x "$BLUETUI_BIN" ]] && grep -qxF "file	$BLUETUI_BIN" "$STATE_LOG" 2>/dev/null; }
bluetui_version() { "$1" --version 2>/dev/null | awk '{ print $2 }'; }   # "bluetui 0.8.3"

# Only when bluetui is the Bluetooth app (yonko's, or next to yours) on a
# machine with an adapter:
# - the distro packages it: install the package like any other (apt / dnf
#   keep it updated), replacing our download if there is one;
# - else, no bluetui yet: download the pinned release;
# - else, ours is older than the pin: download the new one.
# The Bluetooth service is turned on only along with the first install, so a
# service you switch off later stays off.
plan_bluetooth() {
    [[ "${CHOICE[bluetooth]:-ours}" != yours ]] && has_bt_adapter || return 0
    local first=0 current
    have bluetui || first=1
    if managed && [[ -n "$(pkg_available bluetui)" ]]; then
        EXTRA_PACKAGES+=(bluetui)
        bluetui_ours && BLUETUI_DROP=1
    elif (( first )); then
        BLUETUI_PLANNED=1
    elif bluetui_ours; then
        current="$(bluetui_version "$BLUETUI_BIN")"
        if [[ -n "$current" ]] && version_lt "$current" "${BLUETUI_VERSION#v}"; then
            BLUETUI_PLANNED=1
            BLUETUI_OLD="$current"
        fi
    fi
    if (( first )) && [[ "$(systemctl is-enabled bluetooth.service 2>/dev/null)" != enabled ]]; then
        BT_SERVICE_PLANNED=1
    fi
    return 0
}

install_bluetui() {
    # The distro's package is installed now: our download goes.
    if (( BLUETUI_DROP )); then
        if (( DRY_RUN )); then
            printf '   [dry-run] rm %s (replaced by the bluetui package)\n' "$BLUETUI_BIN"
        elif [[ -x /usr/bin/bluetui ]]; then
            rm -f "$BLUETUI_BIN"
            log "Removed the downloaded bluetui: the bluetui package replaces it."
        fi
        return 0
    fi
    (( BLUETUI_PLANNED )) || return 0
    local arch sum tmp dir="${BLUETUI_BIN%/*}"
    arch="$(uname -m)"
    [[ "$arch" == arm64 ]] && arch=aarch64
    sum="${BLUETUI_SHA256[$arch]:-}"
    if [[ -z "$sum" ]]; then
        warn "No bluetui download for $arch: install bluetui yourself for the Bluetooth menu."
        return 0
    fi
    if (( DRY_RUN )); then
        printf '   [dry-run] download bluetui %s into %s (sha256 checked)\n' "$BLUETUI_VERSION" "$BLUETUI_BIN"
        return 0
    fi
    command -v curl >/dev/null || { warn "Can't download bluetui (curl is missing). Install curl, then re-run."; return 0; }
    if [[ -L "$dir" ]]; then
        warn "${dir/#$HOME/\~} is a symlink: not downloading bluetui into it."
        return 0
    fi

    if [[ -n "$BLUETUI_OLD" ]]; then
        log "Updating bluetui $BLUETUI_OLD -> ${BLUETUI_VERSION#v}"
    else
        log "Downloading bluetui $BLUETUI_VERSION (Bluetooth manager)"
    fi
    tmp="$(mktemp)"
    # shellcheck disable=SC2059
    if curl -fsSL --retry 2 --connect-timeout 15 -o "$tmp" "$(printf "$BLUETUI_URL" "$arch")" \
        && printf '%s  %s\n' "$sum" "$tmp" | sha256sum -c --status; then
        local d made=()
        for d in "$dir" "${dir%/*}"; do
            [[ -d "$d" ]] || made=("$d" "${made[@]}")
        done
        for d in "${made[@]}"; do
            mkdir -p "$d"
            record mkdir "$d"
        done
        install -m 755 "$tmp" "$BLUETUI_BIN"
        bluetui_ours || record file "$BLUETUI_BIN"
        log "Installed bluetui ${BLUETUI_VERSION#v} into ${BLUETUI_BIN/#$HOME/\~}"
    else
        warn "Downloading bluetui failed, or its checksum didn't match: not installed. Re-run ./install.sh later."
        BT_SERVICE_PLANNED=0
    fi
    rm -f "$tmp"
}

enable_bt_service() {
    (( BT_SERVICE_PLANNED )) || return 0
    if (( !DRY_RUN )) && ! systemctl cat bluetooth.service >/dev/null 2>&1; then
        warn "No bluetooth.service (is bluez installed?): Bluetooth stays off."
        return 0
    fi
    log "Turning on the Bluetooth service"
    if run sudo systemctl enable --now bluetooth.service; then
        record sysenable bluetooth.service
    else
        warn "Couldn't turn on Bluetooth; run: sudo systemctl enable --now bluetooth"
    fi
}

# ---------------------------------------------------------------------------
# Dotfiles
# ---------------------------------------------------------------------------

PENDING=0
UNSTOW=()   # our dotfiles linked by an earlier run that you now replace with yours

# Files (or foreign symlinks) sitting where a package wants a link.
conflicts() {
    local pkg="$1" src rel target
    while IFS= read -r -d '' src; do
        rel="${src#"$REPO/$pkg/"}"
        target="$HOME/$rel"
        # Nothing there, or already resolves to this repo file: fine.
        [[ -e "$target" || -L "$target" ]] || continue
        [[ "$(readlink -f "$target")" == "$(readlink -f "$src")" ]] && continue
        printf '%s\n' "$target"
    done < <(find "$REPO/$pkg" \( -type f -o -type l \) -print0)
}

# True if any file of the package is linked from $HOME (an earlier run).
is_linked() {
    local pkg="$1" src
    while IFS= read -r -d '' src; do
        [[ "$(readlink -f "$HOME/${src#"$REPO/$1/"}" 2>/dev/null)" == "$(readlink -f "$src")" ]] && return 0
    done < <(find "$REPO/$pkg" -type f -print0)
    return 1
}

plan_links() {
    if (( ${#STOW_PACKAGES[@]} == 0 )); then
        local d
        for d in "$REPO"/*/; do
            # distros/ holds the package lists, not dotfiles.
            [[ "$(basename "$d")" == distros ]] && continue
            STOW_PACKAGES+=("$(basename "$d")")
        done
    fi

    # Dotfiles for apps you keep yours for aren't linked (and unlinked if an
    # earlier run linked them).
    local kept=() p
    for p in "${STOW_PACKAGES[@]}"; do
        if [[ " ${SKIP_STOW[*]} " == *" $p "* ]]; then
            is_linked "$p" && UNSTOW+=("$p")
        else
            kept+=("$p")
        fi
    done
    STOW_PACKAGES=("${kept[@]}")

    # The prompt theme lives inside oh-my-zsh's folder. Linking it first would
    # create ~/.oh-my-zsh, and the oh-my-zsh installer refuses to run when that
    # folder exists. So skip it until oh-my-zsh is installed.
    if [[ " ${STOW_PACKAGES[*]} " == *" zsh "* && ! -f "$OMZ_DIR/oh-my-zsh.sh" ]]; then
        kept=()
        for p in "${STOW_PACKAGES[@]}"; do
            [[ "$p" == zsh ]] || kept+=("$p")
        done
        STOW_PACKAGES=("${kept[@]}")
        ZSH_SKIPPED=1
    fi

    for p in "${STOW_PACKAGES[@]}"; do
        [[ -d "$REPO/$p" && "$p" != distros && "$p" != .* ]] || die "No such package: $p"
    done
}

# Move aside any real file (or foreign symlink) where a package wants a link.
backup_conflicts() {
    local target
    while IFS= read -r target; do
        warn "Backing up $target -> $target.bak.$TS"
        run mv "$target" "$target.bak.$TS"
        record backup "$target" "$target.bak.$TS"
        PENDING=$((PENDING + 1))
    done < <(conflicts "$1")
}

# Create the first two directory levels (e.g. ~/.config and ~/.config/hypr) as
# real directories. Otherwise Stow may "fold" them into a single symlink, and
# on a fresh machine all of ~/.config would point into this repo.
# Deeper folders (e.g. hypr/modules) are still folded, so new files appear
# without re-running.
make_parent_dirs() {
    local pkg="$1" dir
    while IFS= read -r -d '' dir; do
        dir="$HOME/${dir#"$REPO/$pkg/"}"
        [[ -d "$dir" ]] && continue
        run mkdir -p "$dir"
        record mkdir "$dir"
        PENDING=$((PENDING + 1))
    done < <(find "$REPO/$pkg" -mindepth 1 -maxdepth 2 -type d -print0)
}

# Remove dangling symlinks that point into this repo (files deleted or moved
# in the repo since the last install), so they don't linger in $HOME.
prune_stale_links() {
    local repo_real link target
    repo_real="$(cd "$REPO" && pwd -P)"
    while IFS= read -r -d '' link; do
        target="$(readlink -m "$link")"
        [[ "$target" == "$repo_real/"* ]] || continue
        log "Removing stale link ${link/#$HOME/\~}"
        run rm "$link"
    done < <(find "$HOME/.config" -maxdepth 3 -xtype l -print0 2>/dev/null
             find "$HOME/.local/bin" -maxdepth 1 -xtype l -print0 2>/dev/null
             find "$HOME/.oh-my-zsh/custom" -maxdepth 2 -xtype l -print0 2>/dev/null)
}

link_dotfiles() {
    local have_stow=1 pkg
    command -v stow >/dev/null || have_stow=0
    (( have_stow || DRY_RUN )) \
        || die "stow is not installed. Install it with your package manager, then re-run."

    if (( ${#UNSTOW[@]} )); then
        log "Unlinking (you keep your own app): ${UNSTOW[*]}"
        run stow --delete --dir "$REPO" --target "$HOME" "${UNSTOW[@]}"
    fi

    (( ZSH_SKIPPED )) && log "Not linking zsh yet: oh-my-zsh isn't installed (steps at the end)."
    (( ${#STOW_PACKAGES[@]} )) || return 0

    prune_stale_links
    for pkg in "${STOW_PACKAGES[@]}"; do
        backup_conflicts "$pkg"
        make_parent_dirs "$pkg"
    done

    log "Linking: ${STOW_PACKAGES[*]}"
    if (( DRY_RUN )); then
        printf '   [dry-run] stow --restow --dir %s --target %s %s\n' "$REPO" "$HOME" "${STOW_PACKAGES[*]}"
    else
        stow --restow --dir "$REPO" --target "$HOME" "${STOW_PACKAGES[@]}"
        for pkg in "${STOW_PACKAGES[@]}"; do
            record link "$pkg"
        done
    fi
}

# Your own Hyprland settings: created once, never overwritten.
USER_LUA_CONTENT='-- Your own Hyprland settings. Loaded last, after all of yonko'"'"'s modules,
-- so anything here wins. install.sh created this file once and never
-- overwrites it, and yonko-update leaves it alone. ./uninstall.sh removes it
-- only if you never changed it.
--
-- Uncomment and edit; reload with SUPER+SHIFT+R. More: https://wiki.hypr.land
--
-- Monitors (`hyprctl monitors` lists their names):
-- hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = "1" })
--
-- Keyboard layouts (Alt+Shift switches):
-- hl.config({ input = { kb_layout = "us,de", kb_options = "grp:alt_shift_toggle" } })
--
-- Start an app with Hyprland:
-- hl.on("hyprland.start", function () hl.exec_cmd("nm-applet") end)
--
-- An extra shortcut:
-- hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"), { description = "Apps: Browser" })
'

create_user_lua() {
    [[ " ${STOW_PACKAGES[*]} " == *" hypr "* ]] || return 0
    [[ -e "$USER_LUA" || -L "$USER_LUA" ]] && return 0
    if (( DRY_RUN )); then
        printf '   [dry-run] create %s\n' "$USER_LUA"
        return 0
    fi
    printf '%s' "$USER_LUA_CONTENT" > "$USER_LUA"
    record userfile "$USER_LUA" "$(sha256sum "$USER_LUA" | cut -d' ' -f1)"
    log "Created ${USER_LUA/#$HOME/\~} for your own settings."
}

# git colors for the monochrome terminal (staged / not staged / untracked by
# shade and type style): a git config that includes themes/git-colors.gitconfig.
# Only if you have no ~/.config/git/config: git reads it before ~/.gitconfig,
# so your own settings still win. Removed by uninstall unless you edit it.
GIT_CONFIG_CONTENT='# Created by yonko'"'"'s install.sh: git colors that suit the monochrome
# terminal (see the included file). Delete this file to get git'"'"'s own colors
# back; settings in ~/.gitconfig override these.
[include]
	path = ~/.config/hypr/themes/git-colors.gitconfig
'

create_git_config() {
    [[ " ${STOW_PACKAGES[*]} " == *" hypr "* ]] || return 0
    [[ -e "$GIT_XDG_CONFIG" || -L "$GIT_XDG_CONFIG" ]] && return 0
    if (( DRY_RUN )); then
        printf '   [dry-run] create %s\n' "$GIT_XDG_CONFIG"
        return 0
    fi
    local dir="${GIT_XDG_CONFIG%/*}"
    if [[ ! -d "$dir" ]]; then
        mkdir -p "$dir"
        record mkdir "$dir"
    fi
    printf '%s' "$GIT_CONFIG_CONTENT" > "$GIT_XDG_CONFIG"
    record userfile "$GIT_XDG_CONFIG" "$(sha256sum "$GIT_XDG_CONFIG" | cut -d' ' -f1)"
    log "Created ${GIT_XDG_CONFIG/#$HOME/\~} (git colors for the monochrome terminal)."
}

# Render the active theme's colors for kitty, Waybar, rofi, hyprlock, mako and
# GTK (files the linked configs include). Uses the repo copy of the themes, so
# it works on the first install too.
generate_theme() {
    local theme="$REPO/bin/.local/bin/yonko-theme"
    [[ -x "$theme" && -d "$REPO/hypr/.config/hypr/themes" ]] || return 0
    # GTK reads its colors from ~/.config/gtk-4.0/gtk.css; no package creates
    # that folder, so make it (recorded, so uninstall removes it again).
    local gtk_dir="$CONFIG/gtk-4.0"
    if [[ ! -d "$gtk_dir" ]]; then
        run mkdir -p "$gtk_dir"
        record mkdir "$gtk_dir"
    fi
    if (( DRY_RUN )); then
        printf '   [dry-run] yonko-theme apply --no-reload (generate theme colors)\n'
        return 0
    fi
    HYPR_THEMES_DIR="$REPO/hypr/.config/hypr/themes" "$theme" apply --no-reload \
        && log "Theme: $("$theme")" || warn "Generating theme colors failed (run: yonko-theme apply)"
}

# ---------------------------------------------------------------------------
# The plan: show it, confirm it
# ---------------------------------------------------------------------------

# Print a labelled, wrapped list. Usage: section "Title" item...
section() {
    local title="$1"; shift
    (( $# )) || return 0
    printf '\n   \033[1m%s\033[0m\n' "$title"
    printf '%s\n' "$*" | fold -s -w 72 | sed 's/^/     /'
}

show_plan() {
    local backups=() p t changes=0
    for p in "${STOW_PACKAGES[@]}"; do
        while IFS= read -r t; do backups+=("${t/#$HOME/\~}"); done < <(conflicts "$p")
    done
    local offs=()
    for p in "${SWITCH_OFF[@]}"; do offs+=("$(name_of "$p")"); done

    echo
    log "The plan:"
    section "Install (${#INSTALL[@]}):" "${INSTALL[@]}"
    if (( ${#UNAVAILABLE[@]} )); then
        section "Not in your package repos, skipped (${#UNAVAILABLE[@]}); install these yourself:" "${UNAVAILABLE[@]}"
    fi
    (( PRESENT )) && section "Already installed:" "$PRESENT packages, left as they are"
    if (( ${#KEPT[@]} )); then
        printf '\n   \033[1m%s\033[0m\n' "Your apps, kept (ours skipped):"
        printf '     %s\n' "${KEPT[@]}"
    fi
    section "Switch off (stays installed; turned back on by ./uninstall.sh):" "${offs[@]}"
    section "Uninstall (reinstalled by ./uninstall.sh):" "${REMOVE_PKGS[@]}"
    (( ${#UNSTOW[@]} )) && section "Unlink (you now use your own app):" "${UNSTOW[@]}"
    if (( ${#backups[@]} )); then
        printf '\n   \033[1m%s\033[0m\n' "Move aside as <file>.bak.$TS (put back by ./uninstall.sh):"
        printf '     %s\n' "${backups[@]}"
    fi
    section "Link dotfiles:" "${STOW_PACKAGES[@]}"
    [[ -n "$LOGIN_NOTE" ]] && section "Login screen:" "$LOGIN_NOTE"
    local downloads=()
    font_missing && downloads+=("$NERD_FONT (icons)")
    if (( BLUETUI_PLANNED )) && [[ -n "$BLUETUI_OLD" ]]; then
        downloads+=("bluetui $BLUETUI_OLD -> ${BLUETUI_VERSION#v} (update, sha256 checked)")
    elif (( BLUETUI_PLANNED )); then
        downloads+=("bluetui $BLUETUI_VERSION (Bluetooth manager, sha256 checked)")
    fi
    (( BLUETUI_DROP )) && section "Replace:" "the downloaded bluetui, by the bluetui package"
    (( ${#downloads[@]} )) && section "Download:" "${downloads[@]}"
    (( BT_SERVICE_PLANNED )) && section "Turn on (turned off again by ./uninstall.sh):" "the Bluetooth service"
    [[ " ${STOW_PACKAGES[*]} " == *" hypr "* && ! -e "$USER_LUA" ]] \
        && section "Create:" "${USER_LUA/#$HOME/\~} (your own settings; never overwritten)"
    [[ " ${STOW_PACKAGES[*]} " == *" hypr "* && ! -e "$GIT_XDG_CONFIG" ]] \
        && section "Create:" "${GIT_XDG_CONFIG/#$HOME/\~} (git colors that suit the monochrome terminal; yours wins)"
    echo

    changes=$(( ${#INSTALL[@]} + ${#SWITCH_OFF[@]} + ${#REMOVE_PKGS[@]} + ${#backups[@]} + ${#UNSTOW[@]} + BT_SERVICE_PLANNED ))
    if [[ "$LOGIN_ACTION" == setup ]] && ! login_is_ours; then
        changes=$((changes + 1))
    fi
    if (( DRY_RUN )); then
        log "Dry run: nothing was changed."
        exit 0
    fi
    # Nothing that touches what you already have (e.g. a routine update): go ahead.
    (( changes )) || return 0
    if can_ask; then
        local answer
        read -r -p "Go ahead? [Y/n] " answer
        [[ -z "$answer" || "$answer" == [yY]* ]] || die "Cancelled: nothing was changed."
        echo
    fi
}

# ---------------------------------------------------------------------------
# Reload
# ---------------------------------------------------------------------------

reload_hyprland() {
    # Same script as the SUPER+SHIFT+R keybind; run from the repo so it works
    # even before bin/ is linked.
    local reload="$REPO/bin/.local/bin/yonko-reload"
    [[ -x "$reload" ]] || return 0
    log "Reloading configs:"
    "$reload" --quiet && log "All configs reloaded." \
        || warn "Reload reported errors (see above). Fix them, then run: yonko-reload"
}

# ---------------------------------------------------------------------------
# Prompt theme
# ---------------------------------------------------------------------------

# ~/.zshrc isn't managed here, so the prompt theme isn't switched on for you.
# If it isn't in use yet, list what's left to do. Only suggests; never edits.
suggest_prompt() {
    local theme="yonko-zsh" zshrc="${ZDOTDIR:-$HOME}/.zshrc" steps=() i
    (( ZSH_SKIPPED )) || [[ " ${STOW_PACKAGES[*]} " == *" zsh "* ]] || return 0
    if [[ -f "$zshrc" ]] && grep -qE "^[[:space:]]*ZSH_THEME=[\"']?$theme[\"']?[[:space:]]*(#.*)?$" "$zshrc"; then
        return 0
    fi

    command -v zsh >/dev/null \
        || steps+=("Install zsh and make it your shell: chsh -s \"\$(command -v zsh)\"")
    if (( ZSH_SKIPPED )); then
        steps+=("Install oh-my-zsh: https://ohmyz.sh")
        steps+=("Link the theme: ./install.sh --distro none zsh")
    fi
    steps+=("In ${zshrc/#$HOME/\~}, set: ZSH_THEME=\"$theme\"")
    steps+=("Match the desktop theme's colors: yonko-theme apply")
    steps+=("Open a new terminal")

    echo
    log "Optional: use the $theme prompt theme:"
    for i in "${!steps[@]}"; do
        printf '   %d. %s\n' $((i + 1)) "${steps[$i]}"
    done
}

# Kept apps that need starting by hand, and settings that were in the old config.
suggest_user_lua() {
    local hint
    for hint in "${START_HINTS[@]}"; do
        warn "$hint"
    done
    # This run moved your Hyprland config aside: point at it.
    local bak="$CONFIG/hypr/hyprland.lua.bak.$TS"
    [[ -e "$bak" ]] || return 0
    echo
    log "Your previous Hyprland config is saved as ${bak/#$HOME/\~}."
    log "Copy what you want to keep (monitors, keyboard layout, apps) into ${USER_LUA/#$HOME/\~}."
}

# ---------------------------------------------------------------------------
# First start
# ---------------------------------------------------------------------------

# On a minimal install (no login screen), say how to start Hyprland.
suggest_session() {
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && return 0
    command -v Hyprland >/dev/null || return 0
    echo
    if [[ "$LOGIN_ACTION" == setup ]] && login_is_ours; then
        log "Reboot: log in on the login screen, and Hyprland starts."
    elif systemctl is-enabled display-manager.service >/dev/null 2>&1; then
        log "Log out, and pick Hyprland on the login screen."
    else
        local cmd=Hyprland
        command -v start-hyprland >/dev/null && cmd=start-hyprland
        log "Start Hyprland: reboot (or log out), log in on the text console, and run: $cmd"
    fi
}

log "yonko $(cat "$REPO/VERSION" 2>/dev/null || echo "(no VERSION file)")"
(( DRY_RUN )) && log "Dry run: nothing will be changed."
check_hyprland
choose_distro
load_package_list
choose_editor
choose_monitor
choose_wallpaper
choose_dim
decide_login
decide_apps
plan_bluetooth
plan_packages
plan_links
show_plan

install_packages
setup_login
install_fonts
install_bluetui
enable_bt_service
link_dotfiles
create_user_lua
create_git_config
write_apps_file
switch_off_yours
uninstall_yours
generate_theme
set_default_editor
start_apps
setup_wallpaper
setup_dim
reload_hyprland
suggest_user_lua
suggest_prompt
suggest_session
log "Done."
