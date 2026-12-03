-- See https://wiki.hypr.land/configuring/core/autostart/
-- Runs once when Hyprland starts (not on reload).

local theme = require("modules.theme")

hl.on("hyprland.start", function ()
    -- GTK/libadwaita apps follow the system color scheme; match the theme.
    -- (Shared with the GNOME session, which uses the same setting.)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme " .. theme.color_scheme)

    hl.exec_cmd("waybar")

    -- Wallpaper (hyprpaper), if chosen at install; SUPER+W switches it.
    -- Does nothing otherwise: the background stays the theme color.
    hl.exec_cmd("$HOME/.local/bin/hypr-wallpaper restore")

    -- Password prompts for apps (mounting drives, admin actions). Does nothing
    -- if hyprpolkitagent isn't installed.
    hl.exec_cmd("systemctl --user start hyprpolkitagent")

    -- Idle: dim, lock, screens off (hypridle.conf). Guard against a second
    -- copy in case its systemd unit is ever started too.
    hl.exec_cmd("pgrep -x hypridle >/dev/null || hypridle")

    -- Record clipboard history for SUPER+SHIFT+V (needs wl-clipboard + cliphist).
    hl.exec_cmd("command -v cliphist >/dev/null && wl-paste --type text  --watch cliphist store")
    hl.exec_cmd("command -v cliphist >/dev/null && wl-paste --type image --watch cliphist store")
end)
