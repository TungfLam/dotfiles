hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
require("hosts.default")
hl.env("XMODIFIERS", "@im=fcitx")
hl.config({
    general = { gaps_in = 5, gaps_out = 10, border_size = 2, resize_on_border = true, extend_border_grab_area = 12 },
    decoration = { rounding = 12, blur = { enabled = true, size = 3, passes = 1 } },
    input = { kb_layout = "us", touchpad = { natural_scroll = true } }
})
require("keys")
hl.on("hyprland.start", function()
    hl.exec_cmd("$HOME/.local/bin/desk start")
end)
