-- General helpers with no game-state dependencies (safe to call from anywhere, including tests).

local DT = DebuffTracker
local U = DT.Util

------------------------------------------------------------------------------
-- Tables
------------------------------------------------------------------------------

function U.Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[U.Copy(k)] = U.Copy(v) end
    return out
end

-- Fills keys missing from `t` with (copies of) `defaults`, recursively. Never overwrites a value the
-- user has, never deletes unknown keys. Lists in defaults are only copied when missing entirely.
function U.ApplyDefaults(t, defaults)
    for k, dv in pairs(defaults) do
        local tv = t[k]
        if tv == nil then
            t[k] = U.Copy(dv)
        elseif type(tv) == "table" and type(dv) == "table" and not U.IsList(dv) then
            U.ApplyDefaults(tv, dv)
        end
    end
    return t
end

function U.IsList(t)
    if type(t) ~= "table" then return false end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n == #t
end

function U.Count(t)
    local n = 0
    if t then for _ in pairs(t) do n = n + 1 end end
    return n
end

function U.SortedKeys(t, cmp)
    local keys = {}
    for k in pairs(t or {}) do keys[#keys + 1] = k end
    table.sort(keys, cmp or function(a, b) return tostring(a) < tostring(b) end)
    return keys
end

function U.Set(list)
    local s = {}
    for _, v in ipairs(list or {}) do s[v] = true end
    return s
end

function U.Contains(list, value)
    for _, v in ipairs(list or {}) do if v == value then return true end end
    return false
end

function U.RemoveValue(list, value)
    for i = #list, 1, -1 do if list[i] == value then table.remove(list, i) end end
end

function U.IndexOf(list, value)
    for i, v in ipairs(list or {}) do if v == value then return i end end
    return nil
end

------------------------------------------------------------------------------
-- Strings / numbers
------------------------------------------------------------------------------

function U.Trim(s)
    return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- a lookup set of the arguments: Set(a, b) = { [a] = true, [b] = true }. Built at load time from game constants, so a
-- nil (a constant this game version doesn't have) is left out rather than stopping the addon from loading.
function U.Set(...)
    local s = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v ~= nil then s[v] = true end
    end
    return s
end

-- 24500 -> "24.5k", 1250000 -> "1.25M" (the game's frames abbreviate the same way)
function U.ShortNumber(v)
    v = math.floor((v or 0) + 0.5)
    if v >= 1000000 then return (string.format("%.2fM", v / 1000000):gsub("%.?0+M$", "M")) end
    if v >= 10000 then return (string.format("%.1fk", v / 1000):gsub("%.0k$", "k")) end
    if v >= 1000 then return (string.format("%.2fk", v / 1000):gsub("%.?0+k$", "k")) end
    return tostring(v)
end

-- 4420463 -> "4 420 463" (sep: the separator between groups of three digits)
function U.GroupNumber(v, sep)
    local s = tostring(math.floor(math.abs(v or 0) + 0.5))
    local out = s:reverse():gsub("(%d%d%d)", "%1" .. (sep or " ")):reverse()
    if out:sub(1, #(sep or " ")) == (sep or " ") then out = out:sub(#(sep or " ") + 1) end
    return ((v or 0) < 0 and "-" or "") .. out
end

-- a value the way the tracker's "Big numbers" says: "short" (4.42M), "full" (4420463), "grouped" (4 420 463);
-- "auto": short on resources and group members (like the game's bars), every digit elsewhere (stats)
function U.NumberText(v, fmt, autoShort)
    if fmt == "grouped" then return U.GroupNumber(v, " ") end
    if fmt == "short" or ((fmt == nil or fmt == "auto") and autoShort) then return U.ShortNumber(v) end
    return tostring(math.floor((v or 0) + 0.5))
end

function U.Lower(s)
    return zo_strlower(tostring(s or ""))
end

function U.Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function U.Round(v, step)
    step = step or 1
    return math.floor(v / step + 0.5) * step
end

-- "12, 34;56 abc 78" -> {12, 34, 56, 78} (unique, in order)
function U.ParseIds(text)
    local ids, seen = {}, {}
    for d in tostring(text or ""):gmatch("%d+") do
        local n = tonumber(d)
        if n and n > 0 and not seen[n] then seen[n] = true; ids[#ids + 1] = n end
    end
    return ids
end

-- "Major Breach, Off Balance" -> {"major breach", "off balance"}
function U.ParseNames(text)
    local names, seen = {}, {}
    for part in tostring(text or ""):gmatch("[^,;\n]+") do
        local n = U.Lower(U.Trim(part))
        if n ~= "" and not n:match("^%d+$") and not seen[n] then seen[n] = true; names[#names + 1] = n end
    end
    return names
end

function U.JoinList(list, sep)
    local parts = {}
    for i, v in ipairs(list or {}) do parts[i] = tostring(v) end
    return table.concat(parts, sep or ", ")
end

-- A player's or NPC's name as the game shows it: the grammar markup ("^Mx") gone, the letters as they are
-- ("Witch of Markarth", not "Witch Of Markarth").
function U.UnitName(name)
    return zo_strformat("<<1>>", tostring(name or ""))
end

-- Clean an effect/unit name from the game (strips gender/grammar markup like "^M" / "^n").
function U.CleanName(name)
    return zo_strformat("<<C:1>>", tostring(name or ""))
end

------------------------------------------------------------------------------
-- Time
------------------------------------------------------------------------------

-- fmt: "auto" (tenths under 10s), "tenths", "seconds", "mmss"
function U.FormatTime(seconds, fmt)
    if not seconds then return "" end
    if seconds < 0 then seconds = 0 end
    fmt = fmt or "auto"
    if fmt == "tenths" or (fmt == "auto" and seconds < 10) then
        return string.format("%.1f", seconds)
    elseif fmt == "seconds" or (fmt == "auto" and seconds < 60) then
        return string.format("%d", math.floor(seconds + 0.5))
    else
        local s = math.floor(seconds + 0.5)
        return string.format("%d:%02d", math.floor(s / 60), s % 60)
    end
end

function U.Now()
    return GetGameTimeSeconds()
end

------------------------------------------------------------------------------
-- Colors: {r, g, b, a} tables in 0..1
------------------------------------------------------------------------------

function U.ColorToHex(c)
    c = c or { 1, 1, 1, 1 }
    local function h(v) return string.format("%02X", U.Clamp(math.floor((v or 0) * 255 + 0.5), 0, 255)) end
    return h(c[1]) .. h(c[2]) .. h(c[3]) .. h(c[4] or 1)
end

function U.HexToColor(hex)
    hex = tostring(hex or ""):gsub("#", "")
    if not hex:match("^%x%x%x%x%x%x$") and not hex:match("^%x%x%x%x%x%x%x%x$") then return nil end
    local function c(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
    return { c(1), c(3), c(5), #hex == 8 and c(7) or 1 }
end

function U.LerpColor(a, b, t)
    return {
        a[1] + (b[1] - a[1]) * t,
        a[2] + (b[2] - a[2]) * t,
        a[3] + (b[3] - a[3]) * t,
        (a[4] or 1) + ((b[4] or 1) - (a[4] or 1)) * t,
    }
end

------------------------------------------------------------------------------
-- Text templates: "{name} on {unit} - {time}"
------------------------------------------------------------------------------

U.ROLE_ICONS = {
    dps = "/esoui/art/lfg/lfg_icon_dps.dds",
    tank = "/esoui/art/lfg/lfg_icon_tank.dds",
    healer = "/esoui/art/lfg/lfg_icon_healer.dds",
}

local TOKEN_FUNCS = {
    name = function(s) return s.name or "" end,
    unit = function(s) return s.unitName or "" end,
    stacks = function(s) return (s.stacks and (s.stacks > 1 or s.allStacks)) and tostring(s.stacks) or "" end,
    source = function(s) return s.sourceName or "" end,
    -- resources and group members read like the game's bars ("24.5k"); stats keep every digit ("17400")
    value = function(s) return s.value and U.NumberText(s.value, U.numFmt, s.short) or "" end,
    max = function(s) return s.max and U.NumberText(s.max, U.numFmt, s.short) or "" end,
    pct = function(s) return s.pct and string.format("%d%%", math.floor(s.pct + 0.5)) or "" end,
    -- health bars: the damage shield and the trauma on the unit, empty when there's none
    shield = function(s) return (s.shield or 0) > 0 and U.NumberText(s.shield, U.numFmt, true) or "" end,
    -- weaving: this skill's delay in ms, the fight's average in seconds ("0.15"), the light attack's letter
    delay = function(s) return s.weaveDelay and tostring(math.floor(s.weaveDelay + 0.5)) or "" end,
    avgdelay = function(s) return s.weaveAvg and string.format("%.2f", s.weaveAvg / 1000) or "" end,
    weave = function(s) return s.weaveLetter or "" end,
    trauma = function(s) return (s.trauma or 0) > 0 and U.NumberText(s.trauma, U.numFmt, true) or "" end,
    id = function(s) return s.abilityId and tostring(s.abilityId) or "" end,
    calc = function(s) return s.calcText or "" end,
    info = function(s) return s.info and string.format(s.info < 100 and "%.1f" or "%d", s.info) or "" end,
    allies = function(s) return (s.allies and s.allies > 0) and tostring(s.allies) or "" end,
    -- an ally's account name (@name) -- BuffTheGroup lists the group by account
    account = function(s)
        if not s.unitTag then return "" end
        local n = GetUnitDisplayName(s.unitTag)
        if n == nil or n == "" then return s.unitName or "" end
        return n
    end,
    -- the group finder role icon of an ally (tank / healer / damage), as inline text
    roleicon = function(s)
        local role = s.unitTag and DT.Conditions.UnitRole(s) or ""
        local tex = U.ROLE_ICONS[role]
        return tex and ("|t20:20:" .. tex .. "|t") or ""
    end,
    -- the stat trackers' breakdown ("Major Breach 5948, Crusher 2108")
    detail = function(s) return s.detail or "" end,
    -- resource ticks: "+amount" for a moment after a tick (Miat's pop-up), the fill to the next tick
    gain = function(s)
        if s.gain and s.gainAt and U.Now() - s.gainAt < DT.Ticks.GAIN_SHOWN then
            return "+" .. tostring(math.floor(s.gain + 0.5))
        end
        return ""
    end,
    fill = function(s)
        if s.fillUp and (s.duration or 0) > 0 then
            return string.format("%d%%", math.floor(U.Clamp((U.Now() - s.start) / s.duration, 0, 1) * 100))
        end
        return ""
    end,
    phase = function(s)
        if s.cooldown then return DT.L("cooldown") end
        if s.ready then return DT.L("ready") end
        return ""
    end,
}

-- (no closure per call: the label of every entry is formatted at every update)
local fState, fNow, fFmt
local function Token(token)
    local state, now, timeFmt = fState, fNow, fFmt
    if token == "time" then
        if state.expire and state.expire > 0 and (state.duration or 0) > 0 then
            return U.FormatTime(state.expire - now, timeFmt)
        end
        return ""
    elseif token == "elapsed" then
        return state.start and U.FormatTime(now - state.start, timeFmt) or ""
    elseif token == "duration" then
        return state.duration and state.duration > 0 and U.FormatTime(state.duration, timeFmt) or ""
    end
    local f = TOKEN_FUNCS[token]
    return f and f(state) or ("{" .. token .. "}")
end
-- "[ ... ]": a part shown only when every token in it has something to say -- "{value}[ + ({shield})]" reads "22k"
-- without a shield and "22k + (75k)" with one. Brackets with no token in them are plain text.
local function OptionalPart(inner)
    if not inner:find("{%w+}") then return nil end
    for token in inner:gmatch("{(%w+)}") do
        local v = Token(token)
        if v == nil or v == "" then return "" end
    end
    return inner
end

-- a template that is one token and nothing else ("{name}", the default): that token's text directly
local single = {}
function U.FormatTemplate(template, state, now, timeFmt, numFmt)
    template = template or "{name}"
    local one = single[template]
    if one == nil then
        one = template:match("^{(%w+)}$") or false
        single[template] = one
    end
    fState, fNow, fFmt = state, now, timeFmt
    U.numFmt = numFmt
    if one then
        local r = Token(one)
        fState, U.numFmt = nil, nil
        return tostring(r)
    end
    local r = template
    if r:find("[", 1, true) then r = r:gsub("%[([^%[%]]-)%]", OptionalPart) end
    r = r:gsub("{(%w+)}", Token)
    fState, U.numFmt = nil, nil
    return r
end

------------------------------------------------------------------------------
-- Ids, logging, safety
------------------------------------------------------------------------------

local idCounter = 0
function U.NewId(prefix)
    idCounter = idCounter + 1
    local stamp = GetTimeStamp() or 0
    return string.format("%s%x%x", prefix or "t", stamp, idCounter)
end

function U.Print(message)
    d("|cF3D27ADebuffTracker|r " .. tostring(message))
end

-- Debug lines go to chat AND to a log kept in the saved variables (last LOG_MAX lines), so they can
-- be copied in game ("/dt log") or sent as the SavedVariables file after /reloadui.
local LOG_MAX = 3000
U.debugLog = nil        -- set to the saved-variables list at start-up
function U.Debug(fmt, ...)
    if DT.debug then
        local msg = string.format(fmt, ...)
        d("|c7FB2E5[DT debug]|r " .. msg)
        local log = U.debugLog
        if log then
            local t = GetTimeString() or ""
            log[#log + 1] = string.format("%s %.2f %s", t, U.Now(), msg)
            -- trimmed in chunks: table.remove(log, 1) moved all 3000 lines for EVERY new line (a trial
            -- logs hundreds a second while debugging)
            if #log > LOG_MAX + 500 then
                local n, drop = #log, #log - LOG_MAX
                for i = 1, n - drop do log[i] = log[i + drop] end
                for i = n, n - drop + 1, -1 do log[i] = nil end
            end
        end
    end
end

-- Runs fn; on error reports once per key (so a broken user template can't spam chat every tick).
local reported = {}
function U.SafeCall(key, fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if not ok then
        if not reported[key] then
            reported[key] = true
            U.Print("|cFF6060error|r in " .. tostring(key) .. ": " .. tostring(a))
        end
        return nil
    end
    return a, b, c
end
