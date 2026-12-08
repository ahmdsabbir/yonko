-- See https://wiki.hypr.land/configuring/core/autostart/
-- Runs once when Hyprland starts (not on reload).
-- The bar, notifications, idle and password-prompt apps are the ones chosen
-- at install (modules/apps.lua): yonko's own, or yours if you kept them.

local theme = require("modules.theme")
local apps  = require("modules.apps")

-- Start a background app once: skip it if it's already running (e.g. started
-- by its own systemd unit), and skip jobs set to nothing.
local function start_once(job)
    local cmd, name = apps[job], apps.name(job)
    if cmd == "" or name == "" then return end
    -- pgrep -x only sees the first 15 characters of a process name.
    local check = #name <= 15 and ("pgrep -x " .. name) or ("pgrep -f " .. name)
    hl.exec_cmd(check .. " >/dev/null || " .. cmd)
end

hl.on("hyprland.start", function ()
    -- GTK/libadwaita apps follow the system color scheme; match the theme.
    -- (Shared with the GNOME session, which uses the same setting.)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme " .. theme.color_scheme)

    start_once("bar")

    -- Wallpaper (hyprpaper), if turned on (install.sh --wallpaper yes, or the
    -- settings menu); SUPER+W switches it. Otherwise does nothing: the
    -- background stays the plain theme color.
    hl.exec_cmd("$HOME/.local/bin/yonko-wallpaper restore")

    -- Started here rather than on first use, so it, and not another installed
    -- notification daemon, receives notifications.
    start_once("notifications")

    -- Password prompts for apps (mounting drives, admin actions).
    if apps.polkit == "hyprpolkitagent" then
        -- Say so if it isn't installed: without it, admin prompts just fail.
        hl.exec_cmd("systemctl --user start hyprpolkitagent || notify-send -u critical -a yonko"
            .. " 'No password prompt app' 'hyprpolkitagent is not installed: apps that need"
            .. " your password will fail. Re-run ./install.sh, or pick another in Settings, Apps.'")
    else
        start_once("polkit")
    end

    -- Idle: dim, lock, screens off (hypridle.conf).
    start_once("idle")

    -- "Dim screens" (opt-in): hyprsunset, to dim screens without a backlight
    -- when idle. Starts only if you said yes; neutral (hyprsunset.conf).
    hl.exec_cmd("$HOME/.local/bin/yonko-brightness screens start")

    -- Record clipboard history for SUPER+SHIFT+V (needs wl-clipboard + cliphist).
    -- exec: the watcher replaces the shell instead of keeping it around.
    hl.exec_cmd("command -v cliphist >/dev/null && exec wl-paste --type text  --watch cliphist store")
    hl.exec_cmd("command -v cliphist >/dev/null && exec wl-paste --type image --watch cliphist store")
end)
