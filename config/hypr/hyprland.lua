hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
require("hosts.default")
hl.env("XMODIFIERS", "@im=fcitx")
hl.config({
    general = { gaps_in = 5, gaps_out = 10, border_size = 2, resize_on_border = true, extend_border_grab_area = 12 },
    decoration = { rounding = 9, blur = { enabled = true, size = 3, passes = 1 } },
    input = { kb_layout = "us", touchpad = { natural_scroll = true } }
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
require("keys")
hl.on("hyprland.start", function()
    hl.exec_cmd("$HOME/.local/bin/desk start")
end)

hl.curve("hybridQuick", { type = "bezier", points = {{0.16,0.36},{0.48,1}} })
for leaf, duration in pairs({windowsIn=1.4,windowsOut=1.1,windowsMove=1.5,fadeIn=1.3,fadeOut=1.1,fadeSwitch=1.6}) do
    local anim = {leaf=leaf,enabled=true,speed=duration,bezier="hybridQuick"}
    if leaf == "windowsIn" or leaf == "windowsOut" then anim.style = "popin 96%" end
    hl.animation(anim)
end
