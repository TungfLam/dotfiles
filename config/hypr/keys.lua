local d = hl.dsp
for key, cmd in pairs({
    ["SUPER + 1"]="open terminal", ["SUPER + 2"]="open browser",
    ["SUPER + 3"]="open editor", ["SUPER + E"]="open files",
    ["SUPER + A"]="control", ["SUPER + N"]="notifications",
    ["SUPER + V"]="clipboard", ["SUPER + D"]="launcher",
    ["SUPER + L"]="lock", ["SUPER + Escape"]="power",
    ["SUPER + SHIFT + S"]="capture", ["CTRL + SHIFT + Escape"]="open monitor"
}) do
    hl.bind(key, d.exec_cmd("$HOME/.local/bin/desk " .. cmd))
end
hl.bind("SUPER + Return", d.exec_cmd("alacritty"))
hl.bind("SUPER + Q", d.window.close())
for i = 1, 10 do
    local key = i % 10
    hl.bind("SUPER + CTRL + " .. key, d.focus({workspace=i}))
    hl.bind("SUPER + CTRL + SHIFT + " .. key, d.window.move({workspace=i}))
end
hl.bind("SUPER + mouse_down", d.focus({workspace="e+1"}))
hl.bind("SUPER + mouse_up", d.focus({workspace="e-1"}))
hl.bind("SUPER + mouse:272", d.window.drag(), {mouse=true})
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
hl.bind("ALT + Tab", d.focus({last=true}))
