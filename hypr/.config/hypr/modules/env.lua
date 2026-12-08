-- See https://wiki.hypr.land/configuring/core/environment-variables/

-- Cursor: Adwaita (grey, packaged on every supported distro) at 24px, so it
-- looks the same everywhere instead of each distro's own default.
hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Adwaita")
hl.env("HYPRCURSOR_SIZE", "24")

-- Our scripts live in ~/.local/bin. Make sure apps started from Hyprland
-- (e.g. rofi running "yonko-term") find them, even if the login shell's
-- profile didn't add it.
local home = os.getenv("HOME")
local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin:/bin"
if home and not (":" .. path .. ":"):find(":" .. home .. "/.local/bin:", 1, true) then
    hl.env("PATH", home .. "/.local/bin:" .. path)
end
