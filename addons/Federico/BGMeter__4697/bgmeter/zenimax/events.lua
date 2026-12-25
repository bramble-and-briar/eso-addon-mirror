
BGMeter = BGMeter or {}
local BGMeter = BGMeter
BGMeter.zenimax = BGMeter.zenimax or {}

local EM = EVENT_MANAGER
local M = {}

local SAID_CAP = 100
local said, order, nsaid = {}, {}, 0

local function report(what, name, err)
    local msg = string.format("%s '%s' failed: %s", what, tostring(name), tostring(err))
    local n = said[msg]
    if n then
        said[msg] = n + 1
    elseif nsaid < SAID_CAP then
        nsaid = nsaid + 1
        said[msg] = 1
        order[nsaid] = msg
        if BGMeter.Log then BGMeter.Log.error("%s", msg) end
    end
    if BGMeter.Validate then BGMeter.Validate.fail(what .. "." .. tostring(name), err) end
end

function M.protect(name, fn, ...)
    local ok, a, b = pcall(fn, ...)
    if ok then return true, a, b end
    report("step", name, a)
    return false
end

function M.failures()
    local out = {}
    for i = 1, nsaid do out[i] = string.format("%dx %s", said[order[i]], order[i]) end
    return out
end

function M.register_addon_loaded(addon_name, callback)
    local token = addon_name .. "_OnLoaded"
    EM:RegisterForEvent(token, EVENT_ADD_ON_LOADED, function(_, loaded_name)
        if loaded_name ~= addon_name then return end
        EM:UnregisterForEvent(token, EVENT_ADD_ON_LOADED)
        local ok, err = pcall(callback)
        if not ok then report("loading", addon_name, err) end
    end)
end

function M.register(name, event_code, handler)
    EM:RegisterForEvent(name, event_code, function(...)
        local ok, err = pcall(handler, ...)
        if not ok then report("handler", name, err) end
    end)
end

function M.unregister(name, event_code)
    EM:UnregisterForEvent(name, event_code)
end

function M.add_filter(name, event_code, ...)
    EM:AddFilterForEvent(name, event_code, ...)
end

function M.register_update(name, interval_ms, handler)
    EM:RegisterForUpdate(name, interval_ms, function(...)
        local ok, err = pcall(handler, ...)
        if not ok then report("update", name, err) end
    end)
end

function M.unregister_update(name)
    EM:UnregisterForUpdate(name)
end

BGMeter.zenimax.events = M
