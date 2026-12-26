local d = hl.dsp
for key, cmd in pairs({
    ["SUPER + Q"]="hide",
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
for _, key in ipairs({"Super_L", "Super_R"}) do
    hl.bind(key, d.exec_cmd("$HOME/.local/bin/desk overview"), {release=true})
end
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
    hl.bind("XF86"..key, d.exec_cmd("swayosd-client --brightness "..action), {repeating=true})
end
for _, key in ipairs({"Left", "Right", "Up", "Down"}) do
    hl.bind("SUPER + "..key, d.exec_cmd("$HOME/.local/bin/desk nudge "..key:lower()), {repeating=true})
end
require("gestures")
