for _, prefix in ipairs({"XCURSOR", "HYPRCURSOR"}) do
    hl.env(prefix .. "_THEME", "HybridMist")
    hl.env(prefix .. "_SIZE", "24")
end
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
require("hosts.default")
hl.env("XMODIFIERS", "@im=fcitx")
hl.config({
    animations = { enabled = true },
    misc = { vrr = 0 },
    debug = { vfr = true },
    general = { gaps_in = 5, gaps_out = 10, border_size = 2, resize_on_border = true, extend_border_grab_area = 12 },
    decoration = { rounding = 9, blur = { enabled = true, size = 3, passes = 1, new_optimizations = true },
        shadow = { enabled = true, range = 4, render_power = 3 } },
    cursor = { no_warps = true, persistent_warps = false, warp_on_change_workspace = 0, warp_on_monitor_change = 0 },
    dwindle = { preserve_split = true, use_active_for_splits = true },
    input = { follow_mouse = 1, mouse_refocus = false, kb_layout = "us", touchpad = { natural_scroll = true } }
})
-- Read plain hex values only. The generated palette is not executable Lua.
if io and io.open and os and os.getenv then
    local file = io.open(os.getenv("HOME") .. "/.cache/hybrid/current", "r")
    if file then
        local line = file:read("*l") or ""
        file:close()
        local base, accent = line:match("^#(%x%x%x%x%x%x) #%x%x%x%x%x%x #(%x%x%x%x%x%x)$")
        if accent then
            hl.config({general = {col = {
                active_border = "rgb(" .. accent .. ")",
                inactive_border = "rgb(" .. base .. ")"
            }}})
        end
    end
end
hl.window_rule({
    name = "hybrid-thunar",
    match = { class = "^(org[.]xfce[.])?[Tt]hunar$" },
    opacity = "0.92 0.92"
})
require("keys")
hl.on("hyprland.start", function()
    hl.exec_cmd("$HOME/.local/bin/desk start")
end)

require("animations")
