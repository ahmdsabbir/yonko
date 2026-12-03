-- Programs used by keybinds and autostart.
-- Usage: local programs = require("modules.programs")
-- Which app does each job comes from modules/apps.lua (chosen at install).

local apps = require("modules.apps")

return {
    terminal    = apps.terminal,
    fileManager = apps.filemanager,
    menu        = apps.launcher,
    mainMod     = "SUPER", -- "Windows" key
}
