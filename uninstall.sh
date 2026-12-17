#!/usr/bin/env bash
# Undo ./install.sh, back to how the system was before it: remove the
# symlinks, restore backed-up files, remove directories and fonts it created,
# turn your own apps it switched off back on, reinstall your packages it
# uninstalled, switch off the login screen it set up (back to the previous
# boot target), and remove the packages it installed.
#
# Usage: ./uninstall.sh [--dry-run] [--keep-packages] [--yes]
#
#   --dry-run         Show what would happen, change nothing.
#   --keep-packages   Leave the packages install.sh installed. (Your own
#                     packages it uninstalled are still reinstalled.)
#   --yes             Don't ask before removing packages.
#
# Only things recorded in ~/.local/state/yonko/changes.log are
# undone, so packages you already had before install.sh are never removed.
# Only symlinks pointing into this repo are deleted. Hyprland is never touched.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/yonko"
STATE_LOG="$STATE_DIR/changes.log"

DRY_RUN=0
KEEP_PACKAGES=0
ASSUME_YES=0

log()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

run() {
    if (( DRY_RUN )); then
        printf '   [dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

usage() { sed -n '2,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

while (( $# )); do
    case "$1" in
        --dry-run)       DRY_RUN=1 ;;
        --keep-packages) KEEP_PACKAGES=1 ;;
        --yes|-y)        ASSUME_YES=1 ;;
        -h|--help)       usage; exit 0 ;;
        *)               die "Unknown option: $1 (see --help)" ;;
    esac
    shift
done

(( EUID != 0 )) || die "Run as your normal user, not root. sudo is used where needed."

# Log lines of one type, newest first, as tab-separated fields.
entries() {
    [[ -f "$STATE_LOG" ]] || return 0
    tac "$STATE_LOG" | awk -F'\t' -v t="$1" '$1 == t'
}

# ---------------------------------------------------------------------------
# 1. Remove symlinks into this repo
# ---------------------------------------------------------------------------

# For each file a package provides, walk its target path from $HOME down and
# remove the first symlink that points into this repo. That handles both
# per-file links and folded directory links (e.g. ~/.config/hypr/modules).
declare -A UNLINKED=()

remove_links() {
    local pkg="$1" src rel cur part removed=0
    while IFS= read -r -d '' src; do
        rel="${src#"$REPO/$pkg/"}"
        cur="$HOME"
        IFS='/' read -r -a parts <<< "$rel"
        for part in "${parts[@]}"; do
            cur="$cur/$part"
            if [[ -L "$cur" ]]; then
                if [[ -n "${UNLINKED[$cur]:-}" ]]; then
                    removed=$((removed + 1))
                elif [[ "$(readlink -f "$cur")" == "$REPO/"* ]]; then
                    UNLINKED[$cur]=1
                    log "Unlinking ${cur/#$HOME/\~}"
                    run rm "$cur"
                    removed=$((removed + 1))
                fi
                break
            fi
            [[ -e "$cur" ]] || break
        done
    done < <(find "$REPO/$pkg" \( -type f -o -type l \) -print0)
    (( removed )) || log "Nothing linked for package: $pkg"
}

unlink_all() {
    local d
    for d in "$REPO"/*/; do
        [[ "$(basename "$d")" == distros ]] && continue   # package lists, not dotfiles
        remove_links "$(basename "$d")"
    done
}

# ---------------------------------------------------------------------------
# 2. Restore backups
# ---------------------------------------------------------------------------

# True if the path is (or sits under) a symlink into this repo, i.e. it is
# removed by step 1. Used so dry runs report what a real run would do.
is_repo_link() {
    [[ -L "$1" || -e "$1" ]] && [[ "$(readlink -f "$1")" == "$REPO/"* ]]
}

# True if something other than our own link occupies the path.
occupied() {
    [[ -e "$1" || -L "$1" ]] || return 1
    (( DRY_RUN )) && is_repo_link "$1" && return 1
    return 0
}

restore_backups() {
    local type target backup found=0
    while IFS=$'\t' read -r type target backup; do
        found=1
        if [[ ! -e "$backup" && ! -L "$backup" ]]; then
            warn "Backup missing, can't restore: $backup"
        elif occupied "$target"; then
            warn "Not restoring ${target/#$HOME/\~}: something is already there (backup kept at $backup)"
        else
            log "Restoring ${target/#$HOME/\~}"
            run mv "$backup" "$target"
        fi
    done < <(entries backup)
    (( found )) || log "No backed-up files to restore."
}

# Without a change log (e.g. linked by hand), fall back to the newest
# <file>.bak.* for any package file whose target is now empty.
restore_latest_backups() {
    local d src rel target latest
    for d in "$REPO"/*/; do
        [[ "$(basename "$d")" == distros ]] && continue   # package lists, not dotfiles
        while IFS= read -r -d '' src; do
            rel="${src#"$d"}"
            target="$HOME/$rel"
            occupied "$target" && continue
            latest="$(ls -1d "$target".bak.* 2>/dev/null | sort | tail -n1 || true)"
            [[ -n "$latest" ]] || continue
            log "Restoring ${target/#$HOME/\~} from $(basename "$latest")"
            run mv "$latest" "$target"
        done < <(find "$d" \( -type f -o -type l \) -print0)
    done
}

# ---------------------------------------------------------------------------
# 3. Remove directories install.sh created (only if empty)
# ---------------------------------------------------------------------------

remove_dirs() {
    local type dir
    while IFS=$'\t' read -r type dir; do
        [[ -d "$dir" ]] || continue
        if [[ -z "$(ls -A "$dir")" ]]; then
            log "Removing empty dir ${dir/#$HOME/\~}"
            run rmdir "$dir"
        elif (( DRY_RUN )); then
            printf '   [dry-run] rmdir %s (only if empty after the steps above)\n' "$dir"
        else
            warn "Keeping ${dir/#$HOME/\~}: not empty"
        fi
    done < <(entries mkdir)
}

# ---------------------------------------------------------------------------
# 3b. Restore default apps (text editor) and remove files install.sh wrote
# ---------------------------------------------------------------------------

MIMEAPPS="${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list"

restore_defaults() {
    local type mime prev
    while IFS=$'\t' read -r type mime prev; do
        if [[ -n "$prev" ]] && command -v xdg-mime >/dev/null; then
            log "Default app for $mime: back to $prev"
            run xdg-mime default "$prev" "$mime"
        elif [[ -f "$MIMEAPPS" ]]; then
            # There was no default before: drop the line install.sh added.
            log "Default app for $mime: back to the system default"
            if (( DRY_RUN )); then
                printf '   [dry-run] remove %s= from %s\n' "$mime" "$MIMEAPPS"
            else
                awk -v key="$mime=" '
                    /^\[/ { section = $0 }
                    !(section == "[Default Applications]" && index($0, key) == 1)
                ' "$MIMEAPPS" > "$MIMEAPPS.tmp" && mv "$MIMEAPPS.tmp" "$MIMEAPPS"
            fi
        fi
    done < <(entries mime)
    # Nothing but section headers left: the file was only ours.
    if [[ -f "$MIMEAPPS" ]] && (( !DRY_RUN )) && ! grep -qv '^\[.*\]$\|^[[:space:]]*$' "$MIMEAPPS"; then
        rm "$MIMEAPPS"
    fi

    local path
    while IFS=$'\t' read -r type path; do
        [[ -f "$path" ]] || continue
        log "Removing ${path/#$HOME/\~}"
        run rm "$path"
    done < <(entries file)

    # user.lua: removed only if it's still as created; your edits are kept.
    local sum
    while IFS=$'\t' read -r type path sum; do
        [[ -f "$path" ]] || continue
        if [[ "$(sha256sum "$path" | cut -d' ' -f1)" == "$sum" ]]; then
            log "Removing ${path/#$HOME/\~} (unchanged)"
            run rm "$path"
        else
            log "Keeping ${path/#$HOME/\~}: you edited it."
        fi
    done < <(entries userfile)
}

# ---------------------------------------------------------------------------
# 3b2. Login screen: switch greetd off, put its config and the boot target back
# ---------------------------------------------------------------------------

# The change log is a file you own, so anything running as you could edit it.
# Before acting on it with sudo, accept only the exact entries install.sh
# writes; anything else is skipped with a warning.
GREETD_CONF=/etc/greetd/config.toml
TUIGREET_CACHE=/var/cache/tuigreet

trusted() {  # $1 = entry type, $2.. = its fields
    case "$1" in
        sysunit)   [[ "$2" == greetd.service ]] ;;
        sysenable) [[ "$2" == bluetooth.service ]] ;;
        target)    [[ "$2" =~ ^[a-z][a-z0-9-]*\.target$ ]] ;;
        sysbackup) [[ "$2" == "$GREETD_CONF" && "$3" =~ ^${GREETD_CONF//./\\.}\.bak\.[0-9]{8}-[0-9]{6}$ ]] ;;
        sysdir)    [[ "$2" == "$TUIGREET_CACHE" ]] ;;
        *)         return 1 ;;
    esac || { warn "Skipping an unexpected change-log entry: $*"; return 1; }
}

restore_login() {
    local type a b
    while IFS=$'\t' read -r type a; do
        trusted "$type" "$a" || continue
        log "Switching off the login screen ($a)"
        run sudo systemctl disable "$a" || warn "Couldn't disable $a; run: sudo systemctl disable $a"
    done < <(entries sysunit)
    while IFS=$'\t' read -r type a; do
        trusted "$type" "$a" || continue
        log "Boot target: back to $a"
        run sudo systemctl set-default "$a" || warn "Couldn't set the boot target; run: sudo systemctl set-default $a"
    done < <(entries target)
    while IFS=$'\t' read -r type a b; do
        trusted "$type" "$a" "$b" || continue
        if sudo test -e "$b"; then
            log "Restoring $a"
            run sudo mv "$b" "$a"
        else
            warn "Backup missing, can't restore: $b"
        fi
    done < <(entries sysbackup)
    while IFS=$'\t' read -r type a; do
        trusted "$type" "$a" || continue
        [[ -d "$a" ]] || continue
        log "Removing $a"
        run sudo rm -rf "$a"
    done < <(entries sysdir)
    return 0
}

# ---------------------------------------------------------------------------
# 3c. Turn your own apps back on (systemd user units install.sh disabled)
# ---------------------------------------------------------------------------

# System services install.sh turned on (the Bluetooth service): off again.
restore_sysenable() {
    local type unit
    while IFS=$'\t' read -r type unit; do
        trusted "$type" "$unit" || continue
        log "Turning off $unit (turned on by install.sh)"
        run sudo systemctl disable --now "$unit" || warn "Couldn't turn off $unit; run: sudo systemctl disable --now $unit"
    done < <(entries sysenable)
}

restore_units() {
    local type unit
    while IFS=$'\t' read -r type unit; do
        log "Turning $unit back on"
        run systemctl --user enable --now "$unit" || warn "Couldn't enable $unit; run: systemctl --user enable --now $unit"
    done < <(entries unit)
}

# ---------------------------------------------------------------------------
# 4. Remove fonts install.sh downloaded
# ---------------------------------------------------------------------------

remove_fonts() {
    local type dir removed=0
    while IFS=$'\t' read -r type dir; do
        # Only a font folder of its own, never the fonts folder itself.
        [[ -d "$dir" && "$dir" == */fonts/?* ]] || continue
        log "Removing font ${dir/#$HOME/\~}"
        run rm -rf "$dir"
        removed=1
    done < <(entries font)
    (( removed && !DRY_RUN )) && command -v fc-cache >/dev/null && fc-cache -f >/dev/null 2>&1
    return 0
}

# ---------------------------------------------------------------------------
# 5. Remove packages and the PPA / COPR install.sh added
# ---------------------------------------------------------------------------

PACKAGES_REMOVED=1
REINSTALLED=1

# Your packages install.sh uninstalled (in place of ours): put them back.
# Done first, so you're never left without, say, a terminal.
reinstall_yours() {
    local type manager pkg apt_pkgs=() dnf_pkgs=()
    while IFS=$'\t' read -r type manager pkg; do
        case "$manager" in
            apt) dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "install ok installed" \
                     || [[ " ${apt_pkgs[*]} " == *" $pkg "* ]] || apt_pkgs+=("$pkg") ;;
            dnf) rpm -q "$pkg" >/dev/null 2>&1 \
                     || [[ " ${dnf_pkgs[*]} " == *" $pkg "* ]] || dnf_pkgs+=("$pkg") ;;
        esac
    done < <(entries removed)
    (( ${#apt_pkgs[@]} + ${#dnf_pkgs[@]} )) || return 0

    log "Reinstalling your packages: ${apt_pkgs[*]} ${dnf_pkgs[*]}"
    if (( ${#apt_pkgs[@]} )); then
        run sudo apt-get install -y "${apt_pkgs[@]}" \
            || { warn "Reinstalling failed; run: sudo apt-get install ${apt_pkgs[*]}"; REINSTALLED=0; }
    fi
    if (( ${#dnf_pkgs[@]} )); then
        run sudo dnf install -y "${dnf_pkgs[@]}" \
            || { warn "Reinstalling failed; run: sudo dnf install ${dnf_pkgs[*]}"; REINSTALLED=0; }
    fi
    return 0
}

remove_packages() {
    reinstall_yours
    if command -v apt-get >/dev/null; then
        remove_packages_apt
    elif command -v dnf >/dev/null; then
        remove_packages_dnf
    fi
}

warn_if_hyprland() {
    if [[ " $* " == *" hyprland "* && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        warn "You are running Hyprland. It keeps running, but you won't be able to log back into it."
    fi
}

remove_packages_dnf() {
    local type pkg pkgs=() coprs=()
    while IFS=$'\t' read -r type pkg; do
        rpm -q "$pkg" >/dev/null 2>&1 \
            && [[ ! " ${pkgs[*]} " == *" $pkg "* ]] && pkgs+=("$pkg")
    done < <(entries dnf)
    while IFS=$'\t' read -r type pkg; do
        [[ ! " ${coprs[*]} " == *" $pkg "* ]] && coprs+=("$pkg")
    done < <(entries copr)

    if (( ${#pkgs[@]} == 0 && ${#coprs[@]} == 0 )); then
        log "No packages or COPRs to remove."
        return
    fi

    if (( KEEP_PACKAGES )); then
        log "Keeping packages (--keep-packages): ${pkgs[*]:-none} ${coprs[*]:-}"
        PACKAGES_REMOVED=0
        return
    fi

    if (( ${#pkgs[@]} )); then
        log "Packages installed by install.sh: ${pkgs[*]}"
        warn_if_hyprland "${pkgs[@]}"
        if (( DRY_RUN )); then
            printf '   [dry-run] sudo dnf remove %s\n' "${pkgs[*]}"
        else
            local yes=()
            (( ASSUME_YES )) && yes=(-y)
            # dnf shows the full list (plus unneeded dependencies) and asks first (unless --yes).
            if ! sudo dnf remove "${yes[@]}" "${pkgs[@]}"; then
                warn "Package removal cancelled or failed; keeping them recorded for next time."
                PACKAGES_REMOVED=0
                return
            fi
        fi
    fi

    for pkg in "${coprs[@]}"; do
        log "Removing COPR $pkg"
        # Needs the copr plugin, which may just have been removed with the packages above.
        if (( DRY_RUN )) || dnf copr --help >/dev/null 2>&1; then
            run sudo dnf copr remove -y "$pkg"
        else
            run sudo rm -f "/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:${pkg%%/*}:${pkg#*/}.repo"
        fi
    done
    return 0
}

remove_packages_apt() {
    local type pkg pkgs=() ppas=()
    while IFS=$'\t' read -r type pkg; do
        dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "install ok installed" \
            && [[ ! " ${pkgs[*]} " == *" $pkg "* ]] && pkgs+=("$pkg")
    done < <(entries apt)
    while IFS=$'\t' read -r type pkg; do
        [[ ! " ${ppas[*]} " == *" $pkg "* ]] && ppas+=("$pkg")
    done < <(entries ppa)

    if (( ${#pkgs[@]} == 0 && ${#ppas[@]} == 0 )); then
        log "No packages or PPAs to remove."
        return
    fi

    if (( KEEP_PACKAGES )); then
        log "Keeping packages (--keep-packages): ${pkgs[*]:-none} ${ppas[*]:-}"
        PACKAGES_REMOVED=0
        return
    fi

    if (( ${#pkgs[@]} )); then
        log "Packages installed by install.sh: ${pkgs[*]}"
        warn_if_hyprland "${pkgs[@]}"
        if (( DRY_RUN )); then
            apt-get -s purge --auto-remove "${pkgs[@]}" 2>/dev/null \
                | awk '/^Purg/{print "   [dry-run] purge " $2}'
        else
            local yes=()
            (( ASSUME_YES )) && yes=(-y)
            # apt shows the full list and asks for confirmation (unless --yes).
            if ! sudo apt-get purge --auto-remove "${yes[@]}" "${pkgs[@]}"; then
                warn "Package removal cancelled or failed; keeping them recorded for next time."
                PACKAGES_REMOVED=0
                return
            fi
        fi
    fi

    for pkg in "${ppas[@]}"; do
        log "Removing $pkg"
        run sudo add-apt-repository --remove -y "$pkg"
    done
    (( ${#ppas[@]} )) && run sudo apt-get update
    return 0
}

# ---------------------------------------------------------------------------
# 6. Finish
# ---------------------------------------------------------------------------

finish_log() {
    (( DRY_RUN )) && return 0
    [[ -f "$STATE_LOG" ]] || return 0
    if (( PACKAGES_REMOVED && REINSTALLED )); then
        # Fully reverted: nothing left to track (incl. remembered choices).
        rm "$STATE_LOG"
        rm -f "$STATE_DIR/editor" "$STATE_DIR/monitor" "$STATE_DIR/apps" "$STATE_DIR/login" "$STATE_DIR/displays.json" \
            "$STATE_DIR/wallpaper" "$STATE_DIR/wallpaper-current" "$STATE_DIR/hyprpaper.conf" \
            "$STATE_DIR/dim-screens"
        rmdir "$STATE_DIR/clipboard-pins" 2>/dev/null || true   # only if empty
        [[ -d "$STATE_DIR/clipboard-pins" ]] \
            && log "Kept your pinned clipboard entries: ${STATE_DIR/#$HOME/\~}/clipboard-pins (delete it if you don't need them)."
        rmdir "$STATE_DIR" 2>/dev/null || true
    else
        # Keep only the package lines so a later run can still finish the job.
        local tmp="$STATE_LOG.tmp" keep="apt ppa dnf copr"
        (( REINSTALLED )) || keep+=" removed"
        awk -F'\t' -v keep=" $keep " 'index(keep, " " $1 " ")' "$STATE_LOG" > "$tmp"
        mv "$tmp" "$STATE_LOG"
        rm -f "$STATE_DIR/apps"
    fi
}

reload_hyprland() {
    (( DRY_RUN )) && return 0
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" && -f "$HOME/.config/hypr/hyprland.lua" ]] || return 0
    command -v hyprctl >/dev/null || return 0
    hyprctl reload >/dev/null && log "Reloaded running Hyprland."
}

# Generated theme files (kitty/Waybar/rofi/hyprlock/mako/GTK colors) live in
# the apps' config folders, outside the repo: remove them first.
clean_theme() {
    local theme="$REPO/bin/.local/bin/yonko-theme"
    [[ -x "$theme" ]] || return 0
    if (( DRY_RUN )); then
        printf '   [dry-run] yonko-theme clean (remove generated theme files)\n'
    else
        "$theme" clean | sed 's/^/:: /'
    fi
}

# Wallpaper: stop the hyprpaper yonko started (only that one: its config is
# in yonko's state folder), so the plain background is back.
stop_wallpaper() {
    (( DRY_RUN )) && return 0
    pkill -f "hyprpaper -c $STATE_DIR/hyprpaper.conf" 2>/dev/null && log "Stopped the wallpaper (hyprpaper)."
    return 0
}

# Dim screens: stop the hyprsunset yonko started (only that one: its pid is
# in yonko's file), with the screens' gamma back to normal first.
stop_dim() {
    (( DRY_RUN )) && return 0
    local run="${XDG_RUNTIME_DIR:-/tmp}" g pid
    if [[ -f "$run/yonko-gamma" ]]; then
        read -r g < "$run/yonko-gamma"; rm -f "$run/yonko-gamma"
        [[ "$g" =~ ^[0-9]+$ ]] && hyprctl hyprsunset gamma "$g" >/dev/null 2>&1
    fi
    [[ -f "$run/yonko-hyprsunset.pid" ]] || return 0
    read -r pid < "$run/yonko-hyprsunset.pid"; rm -f "$run/yonko-hyprsunset.pid"
    if [[ "$pid" =~ ^[0-9]+$ && "$(cat "/proc/$pid/comm" 2>/dev/null)" == hyprsunset ]]; then
        kill "$pid" && log "Stopped screen dimming (hyprsunset)."
    fi
    return 0
}

# Display settings kept in the display menu (yonko-displays): a generated
# file next to the Hyprland config, outside the repo.
clean_displays() {
    local f="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/yonko-displays.lua"
    [[ -f "$f" ]] || return 0
    log "Removing ${f/#$HOME/\~} (saved display settings)"
    run rm "$f"
}

(( DRY_RUN )) && log "Dry run: nothing will be changed."
if [[ ! -f "$STATE_LOG" ]]; then
    warn "No change log at $STATE_LOG."
    warn "Removing repo symlinks and restoring the newest .bak files only; packages are left alone."
    clean_theme
    clean_displays
    stop_wallpaper
    stop_dim
    unlink_all
    restore_latest_backups
    reload_hyprland
    log "Done."
    exit 0
fi

clean_theme
clean_displays
stop_wallpaper
stop_dim
unlink_all
restore_backups
restore_defaults
restore_login
remove_fonts
remove_dirs
remove_packages
restore_sysenable
restore_units
finish_log
reload_hyprland
log "Done."
