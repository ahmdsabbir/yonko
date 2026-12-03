#!/usr/bin/env bash
# Install packages and symlink these dotfiles into $HOME with GNU Stow.
#
# Usage: ./install.sh [--dry-run] [--distro NAME] [--editor NAME] [--monitor NAME]
#                     [--wallpaper yes|no] [--no-packages] [package ...]
#
#   --dry-run       Show what would happen, change nothing.
#   --distro NAME   ubuntu | arch | fedora | none | auto (detected, else none).
#                   Skips the distro menu.
#   --editor NAME   gnome | nvim | keep: default app for text files. Asked on
#                   the first install, then remembered.
#   --monitor NAME  btop | htop: system monitor (Waybar CPU/RAM click). Asked
#                   on the first install, then remembered.
#   --wallpaper yes|no  Wallpapers with hyprpaper (SUPER+W: next image from
#                   ~/Pictures/Wallpapers), or the plain theme color. Asked
#                   on the first install, then remembered.
#   --no-packages   Same as --distro none: only link dotfiles.
#   package ...     Stow only these packages (default: every top-level folder).
#
# Safe to re-run. Existing files that would block a link are moved to
# <file>.bak.<timestamp>, never deleted. Every change is recorded in
# ~/.local/state/yonko/changes.log so ./uninstall.sh can undo it.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TS="$(date +%Y%m%d-%H%M%S)"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/yonko"
STATE_LOG="$STATE_DIR/changes.log"

# Distro menu: id, label. A distro is supported once it has
# packages.<id>.txt and an install_packages_<id> function below.
DISTRO_IDS=(ubuntu arch fedora)
DISTRO_LABELS=("Ubuntu" "Arch Linux" "Fedora")

DRY_RUN=0
DISTRO=""
EDITOR_CHOICE=""
EDITOR_FILE="$STATE_DIR/editor"   # the remembered --editor answer
MONITOR_CHOICE=""
MONITOR_FILE="$STATE_DIR/monitor" # the remembered --monitor answer (read by hypr-monitor, hypr-theme)
WALLPAPER_CHOICE=""
WALLPAPER_FILE="$STATE_DIR/hyprpaper" # the remembered --wallpaper answer (read by hypr-wallpaper)
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
EXTRA_PACKAGES=()                 # installed along with packages.<distro>.txt
STOW_PACKAGES=()
OMZ_DIR="$HOME/.oh-my-zsh"
ZSH_SKIPPED=0

# Text and icons in kitty, Waybar, rofi, mako, hyprlock and the prompt. No
# distro packages it, so it is downloaded (pinned release) unless fontconfig
# already knows the font.
NERD_FONT="JetBrainsMono Nerd Font"
NERD_FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/JetBrainsMono.tar.xz"

# Bluetooth manager (TUI). Not packaged by Ubuntu, so the pinned release
# binary is downloaded into ~/.local/bin unless bluetui is already installed.
BLUETUI_VERSION="v0.8.3"
BLUETUI_URL="https://github.com/pythops/bluetui/releases/download/$BLUETUI_VERSION/bluetui-%s-linux-musl"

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
#   ppa    <ppa>             apt repository added (Ubuntu)
#   apt    <package>         package installed (Ubuntu)
#   copr   <copr>            COPR repository enabled (Fedora)
#   dnf    <package>         package installed (Fedora)
#   font   <dir>             font folder downloaded
#   file   <path>            file written (e.g. the Neovim launcher)
#   mime   <type> <previous> default app changed (previous may be empty)
#   backup <target> <backup> existing file moved aside
#   mkdir  <dir>             directory created
#   link   <stow-package>    package symlinked
record() {
    (( DRY_RUN )) && return 0
    mkdir -p "$STATE_DIR"
    local IFS=$'\t'
    printf '%s\n' "$*" >> "$STATE_LOG"
}

usage() { sed -n '2,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

while (( $# )); do
    case "$1" in
        --dry-run)     DRY_RUN=1 ;;
        --distro)      [[ $# -ge 2 ]] || die "--distro needs a value"; DISTRO="$2"; shift ;;
        --distro=*)    DISTRO="${1#*=}" ;;
        --editor)      [[ $# -ge 2 ]] || die "--editor needs a value"; EDITOR_CHOICE="$2"; shift ;;
        --editor=*)    EDITOR_CHOICE="${1#*=}" ;;
        --monitor)     [[ $# -ge 2 ]] || die "--monitor needs a value"; MONITOR_CHOICE="$2"; shift ;;
        --monitor=*)   MONITOR_CHOICE="${1#*=}" ;;
        --wallpaper)   [[ $# -ge 2 ]] || die "--wallpaper needs a value"; WALLPAPER_CHOICE="$2"; shift ;;
        --wallpaper=*) WALLPAPER_CHOICE="${1#*=}" ;;
        --no-packages) DISTRO="none" ;;
        -h|--help)     usage; exit 0 ;;
        -*)            die "Unknown option: $1 (see --help)" ;;
        *)             STOW_PACKAGES+=("${1%/}") ;;
    esac
    shift
done

(( EUID != 0 )) || die "Run as your normal user, not root. sudo is used where needed."

# ---------------------------------------------------------------------------
# Distro selection
# ---------------------------------------------------------------------------

is_supported() { declare -F "install_packages_$1" >/dev/null && [[ -f "$REPO/packages.$1.txt" ]]; }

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
    elif [[ ! -t 0 ]]; then
        # No terminal to ask: use the detected distro, else skip packages.
        DISTRO="${detected:-none}"
        log "No terminal for the menu; using distro: $DISTRO"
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
}

# ---------------------------------------------------------------------------
# Text editor (default app for text files)
# ---------------------------------------------------------------------------

# Desktop entry per choice. Neovim runs in kitty through a launcher of our
# own: Neovim's own entry asks for "a terminal", which most apps can't find.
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
    elif [[ -z "$EDITOR_CHOICE" && ! -t 0 ]]; then
        EDITOR_CHOICE=keep   # no terminal to ask: change nothing
    elif [[ -z "$EDITOR_CHOICE" ]]; then
        echo "Which app should open text files (.txt, .md, logs)?"
        echo "  1) GNOME Text Editor: small, follows the light/dark theme"
        echo "  2) Neovim, in a kitty window"
        echo "  3) Keep the current one"
        while :; do
            read -r -p "Choose [1]: " choice
            case "${choice:-1}" in
                1) EDITOR_CHOICE=gnome; break ;;
                2) EDITOR_CHOICE=nvim;  break ;;
                3) EDITOR_CHOICE=keep;  break ;;
                *) echo "Enter 1, 2 or 3." ;;
            esac
        done
        echo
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
Name=Neovim (kitty)
GenericName=Text Editor
Comment=Edit text files in Neovim, in a kitty window
TryExec=nvim
Exec=kitty --class nvim -e nvim %F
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
    local list="${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list"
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
    log "Text files open in: $([[ "$EDITOR_CHOICE" == nvim ]] && echo "Neovim (kitty)" || echo "GNOME Text Editor")"
}

# ---------------------------------------------------------------------------
# System monitor (Waybar CPU / RAM click)
# ---------------------------------------------------------------------------

choose_monitor() {
    local saved="" choice
    [[ -r "$MONITOR_FILE" ]] && saved="$(<"$MONITOR_FILE")"

    if [[ -z "$MONITOR_CHOICE" && -n "$saved" ]]; then
        MONITOR_CHOICE="$saved"
    elif [[ -z "$MONITOR_CHOICE" && ! -t 0 ]]; then
        return 0   # no terminal to ask: install nothing; hypr-monitor uses what's there
    elif [[ -z "$MONITOR_CHOICE" ]]; then
        echo "Which system monitor should the Waybar CPU / RAM click open?"
        echo "  1) btop: graphs for CPU, memory, disks, network; follows the theme"
        echo "  2) htop: the classic process list"
        while :; do
            read -r -p "Choose [1]: " choice
            case "${choice:-1}" in
                1) MONITOR_CHOICE=btop; break ;;
                2) MONITOR_CHOICE=htop; break ;;
                *) echo "Enter 1 or 2." ;;
            esac
        done
        echo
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
# Wallpaper (hyprpaper, SUPER+W)
# ---------------------------------------------------------------------------

choose_wallpaper() {
    local saved="" choice
    [[ -r "$WALLPAPER_FILE" ]] && saved="$(<"$WALLPAPER_FILE")"

    if [[ -z "$WALLPAPER_CHOICE" && -n "$saved" ]]; then
        WALLPAPER_CHOICE="$saved"
    elif [[ -z "$WALLPAPER_CHOICE" && ! -t 0 ]]; then
        return 0   # no terminal to ask: no wallpaper, plain theme color
    elif [[ -z "$WALLPAPER_CHOICE" ]]; then
        echo "Manage wallpapers with hyprpaper?"
        echo "  Images go in ~/Pictures/Wallpapers; SUPER+W switches to the next one."
        echo "  No: the desktop stays the plain theme color."
        while :; do
            read -r -p "Install hyprpaper? [Y/n]: " choice
            case "${choice:-y}" in
                [Yy]|[Yy][Ee][Ss]) WALLPAPER_CHOICE=yes; break ;;
                [Nn]|[Nn][Oo])     WALLPAPER_CHOICE=no;  break ;;
                *) echo "Enter y or n." ;;
            esac
        done
        echo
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

# The folder SUPER+W cycles through. Created (and recorded) if missing.
setup_wallpaper() {
    [[ "$WALLPAPER_CHOICE" == yes ]] || return 0
    local d made=()
    for d in "$WALLPAPER_DIR" "${WALLPAPER_DIR%/*}"; do
        [[ -d "$d" ]] || made=("$d" "${made[@]}")
    done
    for d in "${made[@]}"; do
        run mkdir -p "$d"
        record mkdir "$d"
    done
    if [[ -z "$(find "$WALLPAPER_DIR" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | head -n1)" ]]; then
        log "Put wallpapers (jpg, png, webp) in ${WALLPAPER_DIR/#$HOME/\~}, then press SUPER+W."
    fi
    # Already in Hyprland: show it now instead of at the next login.
    if (( !DRY_RUN )) && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprpaper >/dev/null; then
        "$REPO/bin/.local/bin/hypr-wallpaper" restore || true
    fi
}

# ---------------------------------------------------------------------------
# Packages
# ---------------------------------------------------------------------------

# Read packages.<distro>.txt into the array named by $2.
read_package_list() {
    local -n _out="$2"
    local pkg
    while IFS= read -r pkg; do
        pkg="${pkg%%#*}"; pkg="${pkg//[[:space:]]/}"
        [[ -n "$pkg" ]] && _out+=("$pkg")
    done < "$REPO/packages.$1.txt"
}

install_packages_ubuntu() {
    local ppa="ppa:cppiber/hyprland" ppa_match="cppiber/hyprland"
    command -v apt-get >/dev/null || die "apt-get not found. Is this really Ubuntu? Re-run with --distro none to skip packages."

    local wanted=() missing=() pkg
    read_package_list ubuntu wanted
    wanted+=("${EXTRA_PACKAGES[@]}")

    for pkg in "${wanted[@]}"; do
        dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "install ok installed" \
            || missing+=("$pkg")
    done

    if (( ${#missing[@]} == 0 )); then
        log "All ${#wanted[@]} packages already installed."
        return
    fi
    log "Missing packages: ${missing[*]}"

    # Hyprland on Ubuntu comes from a PPA.
    if ! grep -rqs "$ppa_match" /etc/apt/sources.list /etc/apt/sources.list.d/; then
        log "Adding $ppa"
        if ! command -v add-apt-repository >/dev/null; then
            run sudo apt-get install -y software-properties-common
            record apt software-properties-common
        fi
        run sudo add-apt-repository -y "$ppa"
        record ppa "$ppa"
    fi

    run sudo apt-get update
    run sudo apt-get install -y "${missing[@]}"
    for pkg in "${missing[@]}"; do
        record apt "$pkg"
    done
}

install_packages_fedora() {
    # Hyprland isn't in Fedora's own repos; this COPR tracks its releases.
    local copr="sdegler/hyprland"
    local copr_file="/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:${copr%%/*}:${copr#*/}.repo"
    command -v dnf >/dev/null || die "dnf not found. Is this really Fedora? Re-run with --distro none to skip packages."
    command -v rpm >/dev/null || die "rpm not found. Is this really Fedora? Re-run with --distro none to skip packages."

    local wanted=() missing=() pkg
    read_package_list fedora wanted
    wanted+=("${EXTRA_PACKAGES[@]}")

    for pkg in "${wanted[@]}"; do
        rpm -q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
    done

    if (( ${#missing[@]} == 0 )); then
        log "All ${#wanted[@]} packages already installed."
        return
    fi
    log "Missing packages: ${missing[*]}"

    if ! grep -qs '^enabled=1' "$copr_file"; then
        log "Enabling COPR $copr"
        # `dnf copr` is a plugin: dnf5-plugins on dnf5 (Fedora 41+), else dnf-plugins-core.
        if ! dnf copr --help >/dev/null 2>&1; then
            local plugins=dnf-plugins-core
            dnf --version 2>/dev/null | grep -qi dnf5 && plugins=dnf5-plugins
            if ! rpm -q "$plugins" >/dev/null 2>&1; then
                run sudo dnf install -y "$plugins"
                record dnf "$plugins"
            fi
        fi
        run sudo dnf copr enable -y "$copr"
        record copr "$copr"
    fi

    run sudo dnf install -y "${missing[@]}"
    for pkg in "${missing[@]}"; do
        record dnf "$pkg"
    done
}

install_packages() {
    [[ "$DISTRO" == none ]] && { log "Skipping packages."; return; }
    if ! is_supported "$DISTRO"; then
        warn "$DISTRO isn't supported yet: skipping packages."
        warn "Install the packages listed in packages.fedora.txt (names may differ) yourself."
        return
    fi
    log "Installing packages for: $DISTRO"
    "install_packages_$DISTRO"
}

# ---------------------------------------------------------------------------
# Fonts
# ---------------------------------------------------------------------------

install_fonts() {
    local dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/JetBrainsMono" tmp tool existed=0
    if command -v fc-list >/dev/null && [[ -n "$(fc-list "$NERD_FONT" family 2>/dev/null)" ]]; then
        return 0
    fi
    for tool in curl tar xz; do
        if ! command -v "$tool" >/dev/null; then
            warn "Can't download the Nerd Font ($tool is missing): icons will show as boxes."
            warn "Install $tool, then re-run ./install.sh (or install \"$NERD_FONT\" yourself)."
            return 0
        fi
    done
    if (( DRY_RUN )); then
        printf '   [dry-run] download %s into %s\n' "$NERD_FONT" "$dir"
        return 0
    fi

    log "Downloading $NERD_FONT (text and icons in the terminal, bar, menus and prompt)"
    [[ -d "$dir" ]] && existed=1
    # Record folders made on the way (e.g. ~/.local/share/fonts), so
    # uninstall.sh removes them again once they're empty.
    local d made=()
    for d in "${dir%/*}" "${dir%/*/*}"; do
        [[ -d "$d" ]] || made=("$d" "${made[@]}")
    done
    tmp="$(mktemp -d)"
    if curl -fsSL --retry 2 --connect-timeout 15 -o "$tmp/font.tar.xz" "$NERD_FONT_URL" \
        && mkdir -p "$dir" && tar -xJf "$tmp/font.tar.xz" -C "$dir"; then
        # Only a folder this script created is removed again by uninstall.sh.
        for d in "${made[@]}"; do record mkdir "$d"; done
        (( existed )) || record font "$dir"
        command -v fc-cache >/dev/null && fc-cache -f "$dir" >/dev/null 2>&1 || true
        log "Installed $NERD_FONT into ${dir/#$HOME/\~}"
    else
        warn "Downloading the Nerd Font failed: icons will show as boxes. Re-run ./install.sh later."
        (( existed )) || rm -rf "$dir"
    fi
    rm -rf "$tmp"
}

# ---------------------------------------------------------------------------
# Bluetooth manager (bluetui)
# ---------------------------------------------------------------------------

install_bluetui() {
    [[ "$DISTRO" == none ]] && return 0
    command -v bluetui >/dev/null && return 0
    local arch bin_dir="$HOME/.local/bin" target tmp
    case "$(uname -m)" in
        x86_64)        arch=x86_64 ;;
        aarch64|arm64) arch=aarch64 ;;
        *) warn "No bluetui download for $(uname -m): install bluetui yourself."; return 0 ;;
    esac
    command -v curl >/dev/null || { warn "Can't download bluetui (curl is missing)."; return 0; }
    target="$bin_dir/bluetui"
    if (( DRY_RUN )); then
        printf '   [dry-run] download bluetui %s into %s\n' "$BLUETUI_VERSION" "$target"
        return 0
    fi

    log "Downloading bluetui $BLUETUI_VERSION (Bluetooth manager)"
    local d made=()
    for d in "$bin_dir" "${bin_dir%/*}"; do
        [[ -d "$d" ]] || made=("$d" "${made[@]}")
    done
    tmp="$(mktemp)"
    # shellcheck disable=SC2059
    if curl -fsSL --retry 2 --connect-timeout 15 -o "$tmp" "$(printf "$BLUETUI_URL" "$arch")" \
        && mkdir -p "$bin_dir" && install -m 755 "$tmp" "$target"; then
        for d in "${made[@]}"; do record mkdir "$d"; done
        record file "$target"
        log "Installed bluetui into ${target/#$HOME/\~} (run: bluetui)"
    else
        warn "Downloading bluetui failed. Re-run ./install.sh later."
    fi
    rm -f "$tmp"
}

# bluetui replaces blueman: remove blueman once bluetui is there, so a single
# Bluetooth manager remains (no tray applet, no second pairing agent).
remove_blueman() {
    [[ "$DISTRO" == none ]] && return 0
    command -v bluetui >/dev/null || (( DRY_RUN )) || return 0
    case "$DISTRO" in
        ubuntu)
            dpkg-query -W -f='${Status}' blueman 2>/dev/null | grep -q "install ok installed" || return 0
            log "Removing blueman (replaced by bluetui)"
            run sudo apt-get remove -y blueman ;;
        fedora)
            rpm -q blueman >/dev/null 2>&1 || return 0
            log "Removing blueman (replaced by bluetui)"
            run sudo dnf remove -y blueman ;;
    esac
}

# ---------------------------------------------------------------------------
# Dotfiles
# ---------------------------------------------------------------------------

PENDING=0

# Move aside any real file (or foreign symlink) where a package wants a link.
backup_conflicts() {
    local pkg="$1" src rel target
    while IFS= read -r -d '' src; do
        rel="${src#"$REPO/$pkg/"}"
        target="$HOME/$rel"

        # Nothing there, or already resolves to this repo file: fine.
        [[ -e "$target" || -L "$target" ]] || continue
        [[ "$(readlink -f "$target")" == "$(readlink -f "$src")" ]] && continue

        warn "Backing up $target -> $target.bak.$TS"
        run mv "$target" "$target.bak.$TS"
        record backup "$target" "$target.bak.$TS"
        PENDING=$((PENDING + 1))
    done < <(find "$REPO/$pkg" \( -type f -o -type l \) -print0)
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

# Render the active theme's colors for kitty, Waybar, rofi, hyprlock, mako and
# GTK (files the linked configs include). Uses the repo copy of the themes, so
# it works on the first install too.
generate_theme() {
    local theme="$REPO/bin/.local/bin/hypr-theme"
    [[ -x "$theme" && -d "$REPO/hypr/.config/hypr/themes" ]] || return 0
    # GTK reads its colors from ~/.config/gtk-4.0/gtk.css; no package creates
    # that folder, so make it (recorded, so uninstall removes it again).
    local gtk_dir="$HOME/.config/gtk-4.0"
    if [[ ! -d "$gtk_dir" ]]; then
        run mkdir -p "$gtk_dir"
        record mkdir "$gtk_dir"
    fi
    if (( DRY_RUN )); then
        printf '   [dry-run] hypr-theme apply --no-reload (generate theme colors)\n'
        return 0
    fi
    HYPR_THEMES_DIR="$REPO/hypr/.config/hypr/themes" "$theme" apply --no-reload \
        && log "Theme: $("$theme")" || warn "Generating theme colors failed (run: hypr-theme apply)"
}

link_dotfiles() {
    local have_stow=1
    command -v stow >/dev/null || have_stow=0
    (( have_stow || DRY_RUN )) \
        || die "stow is not installed. Install it with your package manager, then re-run."

    if (( ${#STOW_PACKAGES[@]} == 0 )); then
        local d
        for d in "$REPO"/*/; do
            STOW_PACKAGES+=("$(basename "$d")")
        done
    fi

    # The prompt theme lives inside oh-my-zsh's folder. Linking it first would
    # create ~/.oh-my-zsh, and the oh-my-zsh installer refuses to run when that
    # folder exists. So skip it until oh-my-zsh is installed.
    if [[ " ${STOW_PACKAGES[*]} " == *" zsh "* && ! -f "$OMZ_DIR/oh-my-zsh.sh" ]]; then
        log "Not linking zsh yet: oh-my-zsh isn't installed (steps at the end)."
        local kept=() p
        for p in "${STOW_PACKAGES[@]}"; do
            [[ "$p" == zsh ]] || kept+=("$p")
        done
        STOW_PACKAGES=("${kept[@]}")
        ZSH_SKIPPED=1
        (( ${#STOW_PACKAGES[@]} )) || return 0
    fi

    prune_stale_links

    local pkg
    for pkg in "${STOW_PACKAGES[@]}"; do
        [[ -d "$REPO/$pkg" ]] || die "No such package: $pkg"
        backup_conflicts "$pkg"
        make_parent_dirs "$pkg"
    done

    log "Linking: ${STOW_PACKAGES[*]}"
    if (( DRY_RUN && (PENDING || !have_stow) )); then
        printf '   [dry-run] stow --restow --dir %s --target %s %s\n' "$REPO" "$HOME" "${STOW_PACKAGES[*]}"
        if (( have_stow )); then
            printf '   [dry-run] (link preview skipped: it needs the backups/folders above to exist first)\n'
        else
            printf '   [dry-run] (link preview skipped: stow is not installed yet)\n'
        fi
    elif (( DRY_RUN )); then
        stow --no --verbose --restow --dir "$REPO" --target "$HOME" "${STOW_PACKAGES[@]}" 2>&1 \
            | sed 's/^/   [dry-run] /' || true
    else
        stow --restow --dir "$REPO" --target "$HOME" "${STOW_PACKAGES[@]}"
        for pkg in "${STOW_PACKAGES[@]}"; do
            record link "$pkg"
        done
    fi
}

# ---------------------------------------------------------------------------
# Reload
# ---------------------------------------------------------------------------

reload_hyprland() {
    # Same script as the SUPER+SHIFT+R keybind; run from the repo so it works
    # even before bin/ is linked.
    local reload="$REPO/bin/.local/bin/hypr-reload"
    [[ -x "$reload" ]] || return 0
    log "Reloading configs:"
    "$reload" --quiet && log "All configs reloaded." \
        || warn "Reload reported errors (see above). Fix them, then run: hypr-reload"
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
    steps+=("Match the desktop theme's colors: hypr-theme apply")
    steps+=("Open a new terminal")

    echo
    log "Optional: use the $theme prompt theme:"
    for i in "${!steps[@]}"; do
        printf '   %d. %s\n' $((i + 1)) "${steps[$i]}"
    done
}

# ---------------------------------------------------------------------------
# First start
# ---------------------------------------------------------------------------

# On a minimal install (no login screen), say how to start Hyprland.
suggest_session() {
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && return 0
    command -v Hyprland >/dev/null || return 0
    echo
    if systemctl is-enabled display-manager.service >/dev/null 2>&1; then
        log "Log out, and pick Hyprland on the login screen."
    else
        local cmd=Hyprland
        command -v start-hyprland >/dev/null && cmd=start-hyprland
        log "Start Hyprland: reboot (or log out), log in on the text console, and run: $cmd"
    fi
}

(( DRY_RUN )) && log "Dry run: nothing will be changed."
choose_distro
choose_editor
choose_monitor
choose_wallpaper
install_packages
install_fonts
install_bluetui
remove_blueman
link_dotfiles
generate_theme
set_default_editor
setup_wallpaper
(( DRY_RUN )) || reload_hyprland
suggest_prompt
suggest_session
log "Done."
