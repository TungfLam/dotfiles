-- Synthetic key states and compositor clock. No real binds are registered.
local binds, events, keys, tick, enabled = {}, {}, {}
local timers = {}
local cursor, active = {x=3,y=8}, {floating=false}
hl = {
    bind=function(k,cb,opts) binds[k..(opts and opts.release and ":up" or "")]=cb end,
    dsp={event=function(s) return s end,exec_cmd=function(cmd) return cmd end,window={fullscreen=function(opts) return opts.mode..":"..opts.action end,drag=function() return "native" end}},
    dispatch=function(event) table.insert(events,event) end,
    timer=function(cb,opts)
        timers[#timers+1]={call=cb,opts=opts}
        tick=tick or cb
        return {set_enabled=function(_,value) if tick==cb then enabled=value end end}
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
local arrow = binds["SUPER + Left"]
arrow(); arrow()
assert(#events==12)
binds["SUPER + Left:up"]()
active={floating=false,address="0xabc",workspace={id=1},fullscreen=0}
arrow(); arrow()
assert(#events==14)
keys.Super_L=true
local press,release=binds["SUPER + F"],binds["SUPER + F:up"]
press(); release()
assert(events[15]=="maximized:toggle" and timers[3].opts.timeout==1000)
active.fullscreen=1
press(); timers[3].call(); timers[4].call(); release()
assert(#events==16 and events[16]=="fullscreen:set")
active.fullscreen=2
press(); timers[5].call(); release()
assert(events[17]=="fullscreen:unset" and events[18]=="maximized:set")
active.fullscreen=0
press(); keys.Escape=true; timers[2].call(); keys.Escape=false; release()
press(); active.workspace.id=2; release()
press(); active.address="0xbb"; release()
assert(#events==18)
-- Fullscreen from ordinary tiling must not restore a previous maximization.
active.floating=false
press(); timers[#timers].call(); release()
active.fullscreen=2
press(); timers[#timers].call(); release()
assert(#events==20 and events[19]=="fullscreen:set" and events[20]=="fullscreen:unset")
active.fullscreen=0
press(); active=nil; timers[2].call(); release()
assert(#events==20)

-- Floating windows share the tap/hold deadline and restore maximized state.
active={floating=true,address="0xdef",workspace={id=2},fullscreen=0}
press(); release()
assert(events[21]=="maximized:toggle")
active.fullscreen=1
press()
assert(timers[#timers].opts.timeout==1000)
timers[#timers].call(); release()
assert(#events==22 and events[22]=="fullscreen:set")
active.fullscreen=2
press(); timers[#timers].call(); release()
assert(#events==24 and events[23]=="fullscreen:unset" and events[24]=="maximized:set")
