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
local timer
timer = hl.timer(function()
    if hl.is_key_down("Escape") then
        emit("cancel")
        switching, drag = false, nil
    elseif switching and not (hl.is_key_down("Alt_L") or hl.is_key_down("Alt_R")) then
        switching = false
        emit("commit")
    elseif drag then
        drag.ticks = drag.ticks + 1
        if drag.ticks > 3750 then
            drag = nil
            emit("cancel")
        else
            track(point())
        end
    end
    if not switching and not drag then timer:set_enabled(false) end
end, {timeout=16, type="repeat"})
timer:set_enabled(false)

local function step(direction)
    if drag then return end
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
    drag = {startX=x, startY=y, x=x, y=y, ticks=0}
    timer:set_enabled(true)
end)
hl.bind("SUPER + mouse:272", function()
    if not drag then return end
    track(point())
    if drag.started then emit("drop") end
    drag = nil
end, {release=true, ignore_mods=true, non_consuming=true})
