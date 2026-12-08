-- Window and layer rules.
-- See https://wiki.hypr.land/configuring/core/rules/

local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Blur is only for short-lived pop-ups, never windows: a window that is
-- partly transparent (menus, some apps) would cost GPU on every redraw.
hl.window_rule({
    name  = "no-blur-windows",
    match = { class = ".*" },

    no_blur = true,
})

-- Launcher: frosted backdrop. Rofi draws a full-screen, slightly tinted
-- transparent window (rofi/layout.rasi); Hyprland blurs what's behind it.
-- Costs GPU only while rofi is open, and the screen behind it is static.
hl.layer_rule({
    name  = "blur-behind-launcher",
    match = { namespace = "^rofi$" },

    blur         = true,
    ignore_alpha = 0,    -- blur behind every pixel, including the faint tint
    dim_around   = true, -- darken the screen behind (strength: dim_around in themes/*.lua)
})

-- Pop-up tools opened from Waybar (right-click volume / network): float, centered.
hl.window_rule({
    name  = "float-mixer",
    match = { class = "^yonko-mixer$" },

    float  = true,
    size   = "900 520",
    center = true,
})

hl.window_rule({
    name  = "float-nmtui",
    match = { class = "^yonko-nmtui$" },

    float  = true,
    size   = "820 600",
    center = true,
})

-- System monitor (btop or htop, yonko-monitor): roomy enough for btop's graphs.
hl.window_rule({
    name  = "float-system-monitor",
    match = { class = "^yonko-top$" },

    float  = true,
    size   = "1100 700",
    center = true,
})

-- Bluetooth manager (bluetui, yonko-bluetooth): Waybar Bluetooth icon, Settings.
hl.window_rule({
    name  = "float-bluetooth",
    match = { class = "^yonko-bluetui$" },

    float  = true,
    size   = "900 560",
    center = true,
})

-- yonko update, run from the settings menu (yonko-settings).
hl.window_rule({
    name  = "float-update",
    match = { class = "^yonko-update$" },

    float  = true,
    size   = "900 560",
    center = true,
})

-- Drop-down terminal (SUPER+SHIFT+Enter, yonko-dropdown): floating, top-center below the
-- bar, on the hidden special workspace "dropdown" until toggled in.
hl.window_rule({
    name  = "dropdown-terminal",
    match = { class = "^yonko-dropdown$" },

    float     = true,
    size      = "monitor_w*0.8 monitor_h*0.5",
    move      = "monitor_w*0.1 44",
    workspace = "special:dropdown silent",
})

-- Screenshot annotation editor (swappy, or satty if chosen at install)
hl.window_rule({
    name  = "float-swappy",
    match = { class = "^(swappy|com\\.gabm\\.satty)$" },

    float  = true,
    center = true,
})

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})

-- Picture-in-picture video (Chrome/Firefox): floating, on every workspace,
-- bottom-right corner. Resize with SUPER + right-drag; aspect ratio is kept.
hl.window_rule({
    name  = "picture-in-picture",
    match = { title = "^([Pp]icture[ -][Ii]n[ -][Pp]icture)$" },

    float             = true,
    pin               = true,
    keep_aspect_ratio = true,
    size              = "480 270",
    move              = "monitor_w-496 monitor_h-286",
})
