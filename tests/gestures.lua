-- Synthetic key states and compositor clock. No real binds are registered.
local binds, events, keys, tick, enabled = {}, {}, {}
local cursor, active = {x=3,y=8}, {floating=false}
hl = {
    bind=function(k,cb,opts) binds[k..(opts and opts.release and ":up" or "")]=cb end,
    dsp={event=function(s) return s end,window={drag=function() return "native" end}},
    dispatch=function(event) table.insert(events,event) end,
    timer=function(cb)
        tick=cb
        return {set_enabled=function(_,value) enabled=value end}
    end,
    is_key_down=function(key) return keys[key] end,
    get_cursor_pos=function() return cursor end,
    get_windows=function()
        return active.floating and {{at={x=0,y=0},size={x=800,y=600},visible=true}} or {}
    end,
    get_active_window=function() return active end
}
dofile("config/hypr/gestures.lua")
keys.Alt_L=true
binds["ALT + Tab"]()
binds["ALT + SHIFT + Tab"]()
tick()
assert(enabled and #events==2)
keys.Alt_L=false
tick()
assert(not enabled and events[3]=="hybrid:commit")
local start,finish=binds["SUPER + mouse:272"], binds["SUPER + mouse:272:up"]
start()
cursor.x=10
tick()
assert(#events==3)
cursor.x=11
tick()
tick()
assert(events[4]=="hybrid:drag:3:8" and events[5]=="hybrid:point:11:8" and #events==5)
keys.Escape=true
tick()
finish()
assert(not enabled and events[6]=="hybrid:cancel" and #events==6)
keys.Escape=false
start()
cursor.y=300
finish()
tick()
assert(events[9]=="hybrid:drop" and not enabled)
active.floating=true
start()
start()
finish()
assert(events[10]=="native" and events[11]=="native")
