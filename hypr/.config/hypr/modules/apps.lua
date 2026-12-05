-- Which app does each job. install.sh asks when you already have an app for
-- a job (e.g. your own terminal or notification daemon) and writes the answers
-- to ~/.local/state/yonko/apps; jobs not listed there use yonko's own app.
-- Edit that file, then reload (SUPER+SHIFT+R). `yonko-app --list` shows it.
-- Usage: local apps = require("modules.apps")

local apps = {
    terminal      = "kitty",
    filemanager   = "nautilus",
    launcher      = "rofi -show drun",
    screenshot    = "swappy",
    lock          = "hyprlock",
    notifications = "mako",
    bar           = "waybar",
    idle          = "hypridle",
    polkit        = "hyprpolkitagent",
    bluetooth     = "bluetui",
}

local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
local f = io.open(state .. "/yonko/apps", "r")
if f then
    for line in f:lines() do
        local key, value = line:match("^%s*([a-z]+)%s*=%s*(.-)%s*$")
        if key and type(apps[key]) == "string" then
            apps[key] = value -- empty = nothing (e.g. a bar you start yourself)
        end
    end
    f:close()
end

-- Program name only ("swayidle -w" -> "swayidle", "/usr/libexec/x" -> "x").
function apps.name(job)
    local cmd = apps[job] or ""
    return (cmd:match("^(%S*)") or ""):match("([^/]*)$")
end

return apps
