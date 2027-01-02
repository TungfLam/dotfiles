local d = hl.dsp
for key, cmd in pairs({
    ["SUPER + CTRL + Left"]="left", ["SUPER + CTRL + Right"]="right",
    ["SUPER + bracketleft"]="tile", ["SUPER + bracketright"]="float",
    ["SUPER + KP_Multiply"]="shutdown",
    ["SUPER + 1"]="open terminal", ["SUPER + 2"]="open browser",
    ["SUPER + 4"]="open editor", ["SUPER + E"]="open files",
    ["SUPER + A"]="control", ["SUPER + N"]="notifications",
    ["SUPER + V"]="clipboard", ["SUPER + D"]="launcher",
    ["SUPER + L"]="lock", ["SUPER + Escape"]="power",
    ["SUPER + SHIFT + S"]="capture", ["CTRL + SHIFT + Escape"]="open monitor"
}) do
    hl.bind(key, d.exec_cmd("$HOME/.local/bin/desk " .. cmd))
end
hl.bind("SUPER + Return", d.exec_cmd("alacritty"))
hl.bind("SUPER + W", d.window.close())
hl.bind("SUPER + space", d.exec_cmd("fcitx5-remote -t"))
-- The module can be loaded after startup or unloaded during a compositor update.
-- Never retain a plugin function across an unload.
local function expo()
    return hl.plugin and hl.plugin.hyprexpo and hl.plugin.hyprexpo.expo
end
for i = 1, 9 do
    hl.workspace_rule({workspace=tostring(i), persistent=true})
end
if expo() then
    hl.config({plugin={hyprexpo={
        dynamic_grid=1, skip_empty=0, fill_gaps=0, mru_sort=0,
        gaps_in=6, gaps_out=10, tile_rounding=8, border_width=2,
        wallpaper_bg=0, bg_col="rgb(000000)", animate_entry=0, drag_drop_enable=1, number_key_mode="workspace",
        label_text_mode="id", label_position="center", label_font_size=30, label_font_bold=1, label_bg_shape="circle",
        keynav_enable=1, gesture_fingers=3, gesture_direction="up"
    }}})
    hl.define_submap("hyprexpo", function()
        for _, direction in ipairs({"left", "right", "up", "down"}) do
            hl.bind(direction, function() hl.plugin.hyprexpo.kb_focus(direction) end)
        end
        local function confirm() hl.plugin.hyprexpo.kb_confirm() end
        hl.bind("Return", confirm)
        hl.bind("Escape", function() hl.plugin.hyprexpo.expo("cancel") end)
        for _, key in ipairs({"Super_L", "Super_R"}) do
            hl.bind(key, confirm, {release=true})
        end
    end)
end
local grid = d.exec_cmd("$HOME/.local/bin/desk overview")
local function overview()
    local toggle = expo()
    if toggle then
        local ok, result = pcall(toggle, "toggle")
        if ok and result ~= false then return end
    end
    hl.dispatch(grid)
end
for _, key in ipairs({"Super_L", "Super_R"}) do
    hl.bind(key, overview, {release=true})
end
-- The shell also knows about our private special:hidden-N workspaces.
hl.bind("SUPER + G", grid)
for i = 1, 10 do
    local key = i % 10
    hl.bind("SUPER + CTRL + " .. key, d.focus({workspace=i}))
    hl.bind("SUPER + CTRL + SHIFT + " .. key, d.window.move({workspace=i,follow=false}))
end
hl.bind("SUPER + mouse_down", d.focus({workspace="e+1"}))
hl.bind("SUPER + mouse_up", d.focus({workspace="e-1"}))
hl.bind("SUPER + mouse:273", d.window.resize(), {mouse=true})
for key, action in pairs({
    AudioRaiseVolume="up", AudioLowerVolume="down", AudioMute="mute"
}) do
    hl.bind("XF86"..key, d.exec_cmd("$HOME/.local/bin/desk volume "..action),
        {locked=true, repeating=action~="mute"})
end
for key, action in pairs({MonBrightnessUp="raise", MonBrightnessDown="lower"}) do
    hl.bind("XF86"..key, d.exec_cmd("$HOME/.local/bin/desk brightness "..action), {repeating=true})
end
require("gestures")
