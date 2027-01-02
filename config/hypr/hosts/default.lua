-- Let the compositor negotiate an initial mode before the output reports EDID.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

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

-- Keep a private layout for each group of connected outputs. EDID data is
-- reduced to a local key. The cache contains numeric geometry, never Lua code.
local lastGroup
local function identity(name)
    if not name:match("^[%w_.%-]+$") then return name end
    for card = 0, 15 do
        local f = io.open("/sys/class/drm/card"..card.."-"..name.."/edid","rb")
        if f then
            local bytes = f:read(128)
            f:close()
            if bytes and #bytes == 128 then
                local hash = 0
                for i=1,128 do hash = (hash * 31 + bytes:byte(i)) % 4294967296 end
                return string.format("%08x",hash)
            end
        end
    end
    return name
end

local function layout(outputs)
    if not (io and io.open and os and os.getenv and os.getenv("HOME")) then return end
    local keys, displays = {}, {}
    for _,m in ipairs(outputs) do
        if m.enabled and not m.is_mirror and m.width > 0 and m.height > 0 then
            local id = identity(m.name)
            if displays[id] then id = id .. "-" .. m.name end
            displays[id] = m
            keys[#keys+1] = id
        end
    end
    if #keys < 2 then lastGroup = nil; return end
    table.sort(keys)
    local group = table.concat(keys,"_")
    if #group > 180 or group:find("[^%w_.%-]") then return end
    local path = os.getenv("HOME").."/.cache/hybrid/layout-"..group
    local previous = lastGroup
    lastGroup = group
    local f = previous ~= group and io.open(path,"r")
    if f then
        local rules = {}
        for _,key in ipairs(keys) do
            local m = displays[key]
            local line = f:read("*l") or ""
            local w,h,x,y,scale,t = line:match("^(%d+) (%d+) (%-?%d+) (%-?%d+) ([%d.]+) ([0-7])$")
            if tonumber(w) ~= m.width or tonumber(h) ~= m.height or not tonumber(scale)
                or tonumber(scale) < 0.5 or tonumber(scale) > 5 then f:close(); return end
            local mode = fastest(m)
            rules[#rules+1] = {output=m.name,position=x.."x"..y,scale=tonumber(scale),
                transform=tonumber(t),mode=mode and string.format("%dx%d@%.3f",mode.width,mode.height,mode.refresh_rate) or "preferred"}
        end
        f:close()
        for _,rule in ipairs(rules) do hl.monitor(rule) end
        return true
    end
    f = io.open(path,"w")
    if not f then return end
    for _,key in ipairs(keys) do
        local m = displays[key]
        f:write(string.format("%d %d %d %d %g %d\n",m.width,m.height,m.x,m.y,m.scale,m.transform))
    end
    f:close()
end

-- A rejected modeset can emit another layout event. Retry only on a new
-- connection, a config reload or a real change of mode.
local attempted = {}
local function configure(loading)
    local connected = {}
    local outputs = hl.get_monitors()
    if not loading and layout(outputs) then return end
    for _, m in ipairs(outputs) do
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
