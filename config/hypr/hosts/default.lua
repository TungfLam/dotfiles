-- Let the compositor negotiate an initial mode before the output reports EDID.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

local function fastest(m)
    local modes = m.available_modes or {}
    local native = m
    for _, mode in ipairs(modes) do
        if mode.preferred then native = mode; break end
    end
    local best
    for _, mode in ipairs(modes) do
        if mode.width == native.width and mode.height == native.height
            and mode.refresh_rate > 0 and (not best or mode.refresh_rate > best.refresh_rate) then
            best = mode
        end
    end
    return best, native.refresh_rate
end

-- A rejected modeset can emit another layout event. Retry only on a new
-- connection, a config reload or a real change of mode.
local attempted = {}
local function configure(loading)
    local connected = {}
    for _, m in ipairs(hl.get_monitors()) do
        connected[m.name] = true
        if m.enabled and not m.is_mirror then
            local best, preferredRate = fastest(m)
            if best and m.width == best.width and m.height == best.height
                and (m.refresh_rate + 0.01 < best.refresh_rate
                    or (loading and preferredRate + 0.01 < best.refresh_rate)) then
                local target = string.format("%dx%d@%.3f",best.width,best.height,best.refresh_rate)
                local key = target .. "/" .. tostring(m.refresh_rate)
                if attempted[m.name] ~= key then
                    attempted[m.name] = key
                    local position = m.x and m.y and string.format("%dx%d",m.x,m.y) or "auto"
                    hl.monitor({output=m.name,mode=target,position=position,
                        scale=m.scale,transform=m.transform})
                end
            else
                attempted[m.name] = nil
            end
        end
    end
    for name in pairs(attempted) do
        if not connected[name] then attempted[name] = nil end
    end
end
-- Register specific rules during a reload so an already-fast monitor
-- doesn't briefly switch back to a slower preferred refresh.
configure(true)
local deferred
local function schedule()
    if deferred then return end
    deferred = hl.timer(function()
        deferred = nil
        configure()
    end, {timeout=100,type="oneshot"})
end
hl.on("hyprland.start",schedule)
hl.on("config.reloaded",schedule)
hl.on("monitor.layout_changed",schedule)
hl.on("monitor.added",function(m) attempted[m.name]=nil; schedule() end)
