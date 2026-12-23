-- shared
-- Small helpers used everywhere.
local CT = FurysCharacterTracker
local U = {}
CT.Util = U

function U.Print(fmt, ...)
    local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    CHAT_ROUTER:AddSystemMessage("|c" .. CT.Theme.HEX.VIOLET .. "[Character Toolset]|r " .. text)
end

function U.FormatDate(timestamp)
    if not timestamp or timestamp == 0 then return "" end
    return os.date("%Y-%m-%d", timestamp)
end

-- "Sat 03:15 PM"
function U.DayTime(timestamp)
    -- 1.9.10: in the game, the clock picked in Fury's Command Center (12 or 24 hour). The offline
    -- viewer has no Theme and keeps the 12-hour form.
    if CT.Theme and CT.Theme.Time then return CT.Theme.OsDate("%a ", timestamp) .. CT.Theme.Time(timestamp) end
    return os.date("%a %I:%M %p", timestamp)
end

-- "03:15 PM" or "15:15": 2026.12.21.05, the clock picked in Fury's Command Center, like U.DayTime.
function U.Clock(timestamp)
    if CT.Theme and CT.Theme.Time then return CT.Theme.Time(timestamp) end
    return os.date("%I:%M %p", timestamp)
end

function U.Plain(text)
    -- Strip the game's grammar markers ("Infuryate^Mx" -> "Infuryate").
    return zo_strformat("<<1>>", text or "")
end

-- 1234567 -> "1,234,567". Whole numbers only.
function U.Comma(n)
    return LibFury.Num(math.floor((n or 0) + 0.5))
end

-- A whole number as text: "5", never "5.0" (the offline viewer's Lua writes whole decimals that way).
function U.Whole(n)
    return string.format("%d", math.floor((n or 0) + 0.5))
end

-- "12/50"
function U.Of(value, max)
    return U.Whole(value) .. "/" .. U.Whole(max)
end

-- A craft's name: the game's own in game, English in the offline viewer.
function U.CraftName(craft)
    if CT.live then return U.Plain(GetString("SI_TRADESKILLTYPE", craft)) end
    return CT.TEXT.CRAFTS[craft] or "?"
end

-- 2026.12.19.01: the short craft names ("Smith", "Cloth") are part of column keys ("research.Smith",
-- "writ.Smith"), so they stay English in the code. This gives the text for the screen.
local CRAFT_SHORT_IDS = { Smith = SI_FURYSCHARACTERTRACKER_SMITH, Cloth = SI_FURYSCHARACTERTRACKER_CLOTH, Wood = SI_FURYSCHARACTERTRACKER_WOOD,
                          Jewelry = SI_FURYSCHARACTERTRACKER_JEWELRY, Alchemy = SI_FURYSCHARACTERTRACKER_ALCHEMY, Enchant = SI_FURYSCHARACTERTRACKER_ENCHANT, Provis = SI_FURYSCHARACTERTRACKER_PROVIS }
function U.CraftShort(short)
    local id = CRAFT_SHORT_IDS[short]
    if id then return GetString(id) end
    return short
end

-- "+1,234", "-56", "0"
function U.Signed(n)
    n = math.floor((n or 0) + 0.5)
    if n > 0 then return "+" .. LibFury.Num(n) end
    if n < 0 then return "-" .. LibFury.Num(-n) end
    return "0"
end

-- 1234567 -> "1.2M", 45200 -> "45k", 950 -> "950": for cells too narrow for the whole number.
function U.Short(n)
    n = math.floor((n or 0) + 0.5)
    local sign = n < 0 and "-" or ""
    if n < 0 then n = -n end
    if n >= 1000000 then return string.format("%s%.1fM", sign, math.floor(n / 100000) / 10) end
    if n >= 10000 then return string.format("%s%dk", sign, math.floor(n / 1000)) end
    return sign .. LibFury.Num(n)
end

-- "1 character", "3 characters"
function U.Count(n, word, plural)
    return string.format("%d %s", n, n == 1 and word or (plural or (word .. "s")))
end

-- "2d 4h", "5h 12m", "12m"
function U.Duration(seconds)
    seconds = math.max(0, seconds)
    local days, hours, minutes = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
    if days > 0 then return string.format(GetString(SI_FURYSCHARACTERTRACKER_D_H), days, hours) end
    if hours > 0 then return string.format(GetString(SI_FURYSCHARACTERTRACKER_H_M), hours, minutes) end
    return string.format(GetString(SI_FURYSCHARACTERTRACKER_M), math.max(minutes, 1))
end

-- Noon of the calendar day a moment falls on, in your own time zone.
local function Noon(timestamp)
    local d = os.date("*t", timestamp)
    return os.time({ year = d.year, month = d.month, day = d.day, hour = 12 })
end

-- Whole calendar days from one moment to another.
function U.DaysBetween(from, to)
    return math.floor((Noon(to) - Noon(from)) / 86400 + 0.5)
end

-- "today", "yesterday", "3 days ago", by calendar day in your own time zone.
function U.Ago(timestamp)
    if not timestamp or timestamp == 0 then return GetString(SI_FURYSCHARACTERTRACKER_NEVER) end
    local days = U.DaysBetween(timestamp, GetTimeStamp())
    if days <= 0 then return GetString(SI_FURYSCHARACTERTRACKER_TODAY) end
    if days == 1 then return GetString(SI_FURYSCHARACTERTRACKER_YESTERDAY) end
    return string.format(GetString(SI_FURYSCHARACTERTRACKER_N_DAYS_AGO), days)
end

-- Splits "a|b|c" into { "a", "b", "c" } (empty parts kept).
function U.Split(text, separator)
    local parts, from = {}, 1
    while true do
        local at = string.find(text, separator, from, true)
        if not at then
            parts[#parts + 1] = string.sub(text, from)
            return parts
        end
        parts[#parts + 1] = string.sub(text, from, at - 1)
        from = at + #separator
    end
end

-- Text safe to put between "|" and ";" separators in saved lines.
function U.Clean(text)
    return (tostring(text or ""):gsub("[|;\n]", " "))
end

-- 1.9.9: one walk over the character's finished quests per login, shared by every tracker that
-- needs it (companion intro quests, writ certification). Before, each walked the whole list itself.
-- A tracker registers what it wants to see with CT.OnQuestWalk when its file loads, and calls
-- CT.WalkQuests() the first time it needs the answer.
local questVisitors, questsWalked = {}, false

function CT.OnQuestWalk(visit)
    questVisitors[#questVisitors + 1] = visit
end

function CT.WalkQuests()
    if questsWalked then return end
    questsWalked = true
    local questId = GetNextCompletedQuestId()
    while questId do
        local name, questType = GetCompletedQuestInfo(questId)
        for i = 1, #questVisitors do questVisitors[i](questId, name, questType) end
        questId = GetNextCompletedQuestId(questId)
    end
end

-- A game icon drawn inside text.
function U.Icon(path, size)
    if not path or path == "" then return "" end
    return string.format("|t%d:%d:%s|t", size or 20, size or 20, path)
end
