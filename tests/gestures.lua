-- Synthetic key states and compositor clock. No real binds are registered.
local binds, events, keys, tick, enabled = {}, {}, {}
local timers = {}
local cursor, active = {x=3,y=8}, {floating=false}
hl = {
    on=function(name,cb) assert(name=="window.close") end,
    bind=function(k,cb,opts) binds[k..(opts and opts.release and ":up" or "")]=cb end,
    dsp={event=function(s) return s end,exec_cmd=function(cmd) return cmd end,window={fullscreen=function(opts) return opts.mode..":"..opts.action end,drag=function() return "native" end}},
    dispatch=function(event) table.insert(events,event) end,
    timer=function(cb,opts)
        timers[#timers+1]={call=cb,opts=opts}
        tick=tick or cb
        return {set_timeout=function(_,ms) opts.timeout=ms end, set_enabled=function(_,value) if tick==cb then enabled=value end end}
    end,
    is_key_down=function(key) return keys[key] end,
    get_monitor_at=function(x,y) return {refresh_rate=x<11 and 120 or 240} end,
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
assert(timers[1].opts.timeout==8)
cursor.x=10
tick()
assert(#events==3)
cursor.x=11
tick()
tick()
assert(timers[1].opts.timeout==4)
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

-- Two independent floating rectangles, with a reserved panel on a secondary display.
local monitor={x=-1280,y=0,mode={width=1280,height=720},reserved={left=0,right=0,top=42,bottom=0}}
local function floating(id,x)
    return {address=id,workspace={id=2},floating=true,fullscreen=0,monitor=monitor,
        at={x=x,y=60},size={x=600,y=540}}
end
local a,b=floating("0xdef",-1260),floating("0x123",-640)
hl.dsp.window.resize=function(o) active.size={x=o.x,y=o.y}; return "resize" end
hl.dsp.window.move=function(o) active.at={x=o.x,y=o.y}; return "move" end
hl.dsp.window.alter_zorder=function(o) assert(o.mode=="top"); return "raise" end
hl.dsp.focus=function(o) assert(o.window=="address:"..active.address); return "focus" end
active=a; press(); release()
active=b; press(); release()
assert(a.size.x==1276 and b.size.x==1276 and b.at.y==44 and b.size.y==674)
press(); timers[#timers].call(); release()
assert(events[#events]=="fullscreen:set")
b.fullscreen=2
press(); timers[#timers].call(); release()
assert(events[#events]=="fullscreen:unset")
b.fullscreen=0
press(); release()
assert(b.at.x==-640 and b.size.x==600 and a.size.x==1276)
active=a; press(); release()
assert(a.at.x==-1260 and a.size.y==540)
-- An expanded window surviving a config reload still has a way to shrink.
active=floating("0x987",-1278)
active.at.y=44
active.size={x=1276,y=674}
press(); release()
assert(active.size.x==957 and active.size.y==505)
