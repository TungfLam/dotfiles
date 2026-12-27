-- Exercise the bundled module, its keyboard submap, and fallback after unload.
local binds, commands, rules = {}, {}, {}
local map = ""
local function noop() end
hl = {
    bind = function(key, action, opts)
        binds[map .. key .. (opts and opts.release and ":up" or "")] = action
    end,
    define_submap = function(name, init) map = name .. ":"; init(); map = "" end,
    dsp = {exec_cmd=function(s) return s end, focus=noop,
           window={close=noop, move=noop, resize=noop}},
    dispatch = function(cmd) commands[#commands+1] = cmd end,
    config = function(c) assert(c.plugin.hyprexpo.dynamic_grid == 1 and hl.plugin) end,
    workspace_rule = function(r) rules[r.workspace] = r.persistent end
}
package.loaded.gestures = true
dofile("config/hypr/keys.lua")
local shell = "$HOME/.local/bin/desk overview"
assert(not binds["SUPER + Q"])
assert(binds["SUPER + G"] == shell and rules["9"] and not rules["10"])
binds["Super_L:up"]()
assert(commands[1] == shell)
hl.plugin = {hyprexpo={expo=hl.dispatch}}
dofile("config/hypr/keys.lua")
for i=1,9 do assert(rules[tostring(i)]) end
binds["Super_R:up"]()
assert(commands[2] == "toggle" and #commands == 2)
hl.plugin.hyprexpo.expo = function() error("unavailable") end
binds["Super_L:up"]()
hl.plugin.hyprexpo = nil
binds["Super_L:up"]()
assert(commands[3] == shell and commands[4] == shell)
hl.plugin.hyprexpo = {expo=hl.dispatch, kb_focus=hl.dispatch, kb_confirm=function() hl.dispatch("confirm") end}
binds["hyprexpo:right"]()
binds["hyprexpo:Super_L:up"]()
binds["hyprexpo:Escape"]()
assert(commands[5]=="right" and commands[6]=="confirm" and commands[7]=="cancel")
