-- Keep pointer sampling inside the compositor. Socket2 carries only state changes.
local function emit(message)
    hl.dispatch(hl.dsp.event("hybrid:" .. message))
end
local switching, drag, native = false, nil, false
local function point()
    local p = hl.get_cursor_pos()
    return math.floor(p.x), math.floor(p.y)
end
local function track(x, y)
    if not drag or (x == drag.x and y == drag.y) then return end
    drag.x, drag.y = x, y
    if not drag.started then
        if (x-drag.startX)^2 + (y-drag.startY)^2 < 64 then return end
        drag.started = true
        emit("drag:" .. drag.startX .. ":" .. drag.startY)
    end
    emit("point:" .. x .. ":" .. y)
end
local function dragInterval(x,y)
    local monitor = hl.get_monitor_at(x,y)
    return math.max(1, math.floor(1000 / math.max(1, monitor and monitor.refresh_rate or 60)))
end
local timer
timer = hl.timer(function()
    if hl.is_key_down("Escape") then
        emit("cancel")
        switching, drag = false, nil
    elseif switching and not (hl.is_key_down("Alt_L") or hl.is_key_down("Alt_R")) then
        switching = false
        emit("commit")
    elseif drag then
        drag.elapsed = drag.elapsed + drag.interval
        if drag.elapsed >= 60000 then
            drag = nil
            emit("cancel")
        else
            local x,y = point()
            local interval = dragInterval(x,y)
            if interval ~= drag.interval then
                drag.interval = interval
                timer:set_timeout(interval)
            end
            track(x,y)
        end
    end
    if not switching and not drag then timer:set_enabled(false) end
end, {timeout=16, type="repeat"})
timer:set_enabled(false)

local function step(direction)
    if drag then return end
    if not switching then timer:set_timeout(16) end
    switching = true
    emit("step:" .. direction)
    timer:set_enabled(true)
end
hl.bind("ALT + Tab", function() step(1) end)
hl.bind("ALT + SHIFT + Tab", function() step(-1) end)

local move = hl.dsp.window.drag()
hl.bind("SUPER + mouse:272", function()
    -- The native dispatcher requests a second invocation on button release.
    if native then
        native = false
        return hl.dispatch(move)
    end
    local x, y = point()
    local win = hl.get_active_window()
    if win and win.fullscreen and win.fullscreen ~= 0 then return end
    -- Alt+Tab may have left keyboard focus on a different window.
    local floating = false
    for _, candidate in ipairs(hl.get_windows({floating=true})) do
        local pos, size = candidate.at, candidate.size
        if candidate.visible and x >= pos.x and y >= pos.y and
           x < pos.x + size.x and y < pos.y + size.y then
            floating = true
            break
        end
    end
    if not win or floating then
        native = true
        return hl.dispatch(move)
    end
    drag = {startX=x, startY=y, x=x, y=y, elapsed=0, interval=dragInterval(x,y)}
    timer:set_timeout(drag.interval)
    timer:set_enabled(true)
end)
hl.bind("SUPER + mouse:272", function()
    if not drag then return end
    track(point())
    if drag.started then emit("drop") end
    drag = nil
end, {release=true, ignore_mods=true, non_consuming=true})

-- Keep tiling auto-repeat, but perform a single snap per physical press.
for _, key in ipairs({"Left", "Right", "Up", "Down"}) do
    local pressed = false
    local command = hl.dsp.exec_cmd("$HOME/.local/bin/desk nudge "..key:lower())
    hl.bind("SUPER + "..key, function()
        local win = hl.get_active_window()
        if not win or (pressed and win.floating) then return end
        pressed = true
        hl.dispatch(command)
    end, {repeating=true})
    hl.bind("SUPER + "..key, function() pressed = false end,
        {release=true, ignore_mods=true, non_consuming=true})
end

-- A short chord maximizes on release. The deadline consumes the chord once.
local pending, restore = nil, {}
local function target()
    local win = hl.get_active_window()
    if not win or not win.workspace then return end
    return win
end
local function valid(press)
    local win = target()
    return win and win.address == press.address and win.workspace.id == press.workspace
        and not hl.is_key_down("Escape")
end
-- A native maximized window owns the workspace fullscreen slot. Floating
-- windows instead occupy the usable monitor rectangle independently.
local floatingRects = {}
hl.on("window.close", function(win)
    floatingRects[win.address] = nil
    restore[win.address] = nil
end)
local function toggleFloating(win)
    local monitor = win.monitor
    if not monitor then return end
    local r, size = monitor.reserved, monitor.mode
    local pos, dim = win.at, win.size
    local x, y = monitor.x + r.left + 2, monitor.y + r.top + 2
    local w, h = size.width - r.left - r.right - 4, size.height - r.top - r.bottom - 4
    if w <= 0 or h <= 0 then return end
    local saved = floatingRects[win.address]
    local function near(a,b) return math.abs(a-b) <= 4 end
    if near(pos.x,x) and near(pos.y,y) and near(dim.x,w) and near(dim.y,h) then
        if saved then
            x,y,w,h = saved.x,saved.y,saved.w,saved.h
        else
            -- Reloading the Lua config clears the previous rectangle.
            x,y = x + math.floor(w/8), y + math.floor(h/8)
            w,h = math.floor(w*0.75), math.floor(h*0.75)
        end
        floatingRects[win.address] = nil
    else
        floatingRects[win.address] = {x=pos.x,y=pos.y,w=dim.x,h=dim.y}
    end
    local selector = "address:" .. win.address
    hl.dispatch(hl.dsp.window.resize({window=selector,x=w,y=h,relative=false}))
    hl.dispatch(hl.dsp.window.move({window=selector,x=x,y=y,relative=false}))
    hl.dispatch(hl.dsp.window.alter_zorder({window=selector,mode="top"}))
    hl.dispatch(hl.dsp.focus({window=selector}))
end
local function finish(hold)
    local press = pending
    pending = nil
    if not press or not valid(press) then return end
    local win = target()
    local state = win.fullscreen
    local function change(mode, action)
        hl.dispatch(hl.dsp.window.fullscreen({mode=mode,action=action}))
    end
    if state == 2 then
        if hold then
            change("fullscreen", "unset")
            if restore[press.address] then change("maximized", "set") end
            restore[press.address] = nil
        end
    elseif hold then
        restore[press.address] = state == 1 or nil
        change("fullscreen", "set")
    elseif win.floating and state == 0 then
        toggleFloating(win)
    else
        change("maximized", "toggle")
    end
end
local guard
guard = hl.timer(function()
    if not pending then guard:set_enabled(false); return end
    if not valid(pending) then pending = nil
    elseif not (hl.is_key_down("Super_L") or hl.is_key_down("Super_R")) then finish(false) end
end, {timeout=16, type="repeat"})
guard:set_enabled(false)
hl.bind("SUPER + F", function()
    local win = target()
    if not win or pending then return end
    local press = {address=win.address, workspace=win.workspace.id}
    pending = press
    guard:set_enabled(true)
    press.deadline = hl.timer(function()
        if pending == press then
            guard:set_enabled(false)
            finish(hl.is_key_down("Super_L") or hl.is_key_down("Super_R"))
        end
    end, {timeout=1000, type="oneshot"})
end)
hl.bind("SUPER + F", function()
    guard:set_enabled(false)
    finish(false)
end, {release=true, ignore_mods=true, non_consuming=true})
