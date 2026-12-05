-- Hyprland entry point.
-- Wiki: https://wiki.hypr.land/configuring/
--
-- Each concern lives in ./modules/<name>.lua and is loaded below.
-- require() resolves relative to this file's directory.

-- Drop cached modules so `hyprctl reload` picks up edits to them.
for name in pairs(package.loaded) do
    if name:match("^modules%.") or name:match("^themes%.") or name:match("^hosts%.") then
        package.loaded[name] = nil
    end
end

require("modules.monitors")
require("modules.env")
require("modules.autostart")
require("modules.looks")
require("modules.layouts")
require("modules.workspaces")
require("modules.misc")
require("modules.input")
require("modules.keybinds")
require("modules.rules")

-- Machine-specific overrides: hosts/<hostname>.lua
require("modules.host")

-- Your own settings: ~/.config/hypr/user.lua (keep last, so it wins).
-- Not part of these dotfiles: install.sh creates it once and never
-- overwrites it, so `yonko-update` can't clash with your edits.
package.loaded["user"] = nil
if package.searchpath("user", package.path) then
    require("user")
end
