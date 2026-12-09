-- Shared core for the Trainer addons. This folder is copied into each addon at build time
-- (tools/build.py), so the same file runs once per addon. Each addon's Namespace.lua sets
-- TrainerCore_Target to its own table just before the core files load; every core file binds
-- that table at load time and attaches to it, so the two copies never share state.

local NS = TrainerCore_Target
assert(type(NS) == "table", "TrainerCore_Target must be set by the addon's Namespace.lua")

NS.Core = NS.Core or {}
local Core = NS.Core

-- Plain-Lua helpers (no game API) -------------------------------------------------------

function Core.FormatGold(amount)
    if amount == nil then return "?" end
    amount = math.floor(amount + 0.5)
    local s = tostring(math.abs(amount))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then out = out:sub(2) end
    if amount < 0 then out = "-" .. out end
    return out .. "g"
end

function Core.FormatNumber(n)
    if n == nil then return "?" end
    local s = tostring(math.floor(n + 0.5))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then out = out:sub(2) end
    return out
end

function Core.ShallowCopy(t)
    local c = {}
    for k, v in pairs(t) do c[k] = v end
    return c
end

-- Fills missing keys of target from defaults, recursing into tables.
function Core.ApplyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if target[k] == nil then
            if type(v) == "table" then
                target[k] = {}
                Core.ApplyDefaults(target[k], v)
            else
                target[k] = v
            end
        elseif type(v) == "table" and type(target[k]) == "table" then
            Core.ApplyDefaults(target[k], v)
        end
    end
    return target
end

function Core.SplitWords(text)
    local words = {}
    for w in tostring(text or ""):gmatch("%S+") do words[#words + 1] = w end
    return words
end

-- Game-facing helpers --------------------------------------------------------------------
-- Guarded so the file also loads in the offline test runtime.

-- Everything the addon prints or shows in its window is also logged to LibDebugLogger when it is
-- installed (optional), so the output can be read from its saved log after a /reloadui. Colour
-- codes are stripped; the text goes in as an argument, never as a format (it may contain "%").
local logger
function Core.Log(text)
    if logger == nil then
        logger = (LibDebugLogger and LibDebugLogger.Create and LibDebugLogger:Create(NS.name)) or false
    end
    if logger then
        local plain = tostring(text):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        logger:Info("%s", plain)
    end
end

function Core.Print(fmt, ...)
    local msg = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    Core.Log(msg)
    local line = string.format("|c88CC88[%s]|r %s", NS.shortTitle or NS.name or "Trainer", msg)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(line)
    elseif d then
        d(line)
    else
        print(line)
    end
end

function Core.ItemLink(itemId)
    return string.format("|H1:item:%d:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId)
end

function Core.ItemName(itemId)
    if GetItemLinkName then
        local name = GetItemLinkName(Core.ItemLink(itemId))
        if name and name ~= "" then
            return zo_strformat and zo_strformat("<<t:1>>", name) or name
        end
    end
    return "item " .. tostring(itemId)
end

-- The rank plans stop at: the target set for this session ("<command> 30", or "target 30"),
-- never above the skill line's cap. nil target = the cap.
function Core.TargetRank(progress)
    local cap = progress and progress.maxRank or 50
    local t = NS.targetRank
    if t and t < cap then return t end
    return cap
end

function Core.Now()
    if GetTimeStamp then return GetTimeStamp() end
    return os.time()
end
