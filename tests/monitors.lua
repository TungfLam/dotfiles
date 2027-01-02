local io_original = io
io = nil -- never read real EDID or persist test layouts
local outputs, applied, handlers, pending = {}, {}, {}
hl = {
    monitor=function(opts) applied[#applied+1]=opts end,
    on=function(name,fn) handlers[name]=fn end,
    get_monitors=function() return outputs end,
    timer=function(fn) pending=fn; return {} end
}
dofile("config/hypr/hosts/default.lua")
assert(applied[1].mode=="preferred")
local function update()
    handlers["monitor.layout_changed"]()
    pending()
end
for i,rate in ipairs({60,119.88,144,165,240}) do
    outputs[i]={enabled=true, name="DP-"..i, width=3840,height=2160,x=-2560,y=0,scale=1.5,transform=0,
        refresh_rate=60,available_modes={
            {preferred=true,width=3840,height=2160,refresh_rate=60},
            {width=1920,height=1080,refresh_rate=360},
            {width=3840,height=2160,refresh_rate=rate}}}
end
outputs[6]={name="mirror",enabled=true,is_mirror=true}
update()
assert(#applied==5 and applied[2].mode=="3840x2160@119.880")
assert(applied[5].mode=="3840x2160@240.000" and applied[5].scale==1.5 and applied[5].position=="-2560x0")
update()
assert(#applied==5)
outputs[2].refresh_rate=119.88
update()
outputs[2].refresh_rate=60
update()
assert(#applied==6 and applied[6].output=="DP-2")
-- Reload while already running at native maximum: register the rule before
-- the generic preferred mode can reset this display to 60 Hz.
outputs={outputs[2]}
outputs[1].refresh_rate=119.88
applied={}
dofile("config/hypr/hosts/default.lua")
assert(#applied==2 and applied[2].mode=="3840x2160@119.880")
handlers["config.reloaded"]()
pending()
assert(#applied==2)

io = io_original
-- Remember a dock layout across unplug/replug events, without real EDID.
outputs={
    {name="eDP-1",enabled=true,width=1920,height=1080,x=0,y=0,scale=1,transform=0,refresh_rate=60},
    {name="DP-2",enabled=true,width=1920,height=1080,x=-1920,y=0,scale=1,transform=0,refresh_rate=60}
}
local original_os = os
local cache = os.tmpname()
os = {getenv=function() return "/fixture" end}
io = {open=function(path,mode)
    if path:match("^/fixture/") then return io_original.open(cache,mode) end
end}
original_os.remove(cache)
dofile("config/hypr/hosts/default.lua")
update()
outputs[2].enabled=false
update()
outputs[2].enabled=true
outputs[2].x=1920
applied={}
update()
assert(#applied==2 and applied[1].position=="-1920x0")
original_os.remove(cache)
io, os = io_original, original_os
