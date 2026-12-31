-- Pixel Cyro Log: shared state, defaults and small helpers
PixelCyroLog = { name = "PixelCyroLog", version = "3.12.0", log = {}, cards = {}, kills = {}, lowPop = {}, pop = {}, players = {}, fields = {}, preview = false }
local P = PixelCyroLog

P.defaults = {
    enabled = true,
    -- look
    x = 98, y = 14, lines = 5, width = 38,
    -- sizes in percent, 100 is normal
    scale = 100, sizeTitle = 100, sizeTop = 100, sizeFight = 100, sizeLog = 100, sizeAlert = 100,
    spacing = 0, barHeight = 12, siegeSize = 19,
    title = 1, showTitle = true, newestTop = true, showIcons = true, showAge = true, blink = true,
    fadeMinutes = 0, bgOpacity = 85, showBorder = true,
    colBg = { 0.09, 0.09, 0.14 }, colBorder = { 0.55, 0.5, 0.78 }, colCorner = { 1, 0.78, 0.42 },
    colBarFrame = { 1, 0.6, 0.85 },
    colTitle = { 1, 0.85, 0.35 }, colText = { 0.93, 0.93, 0.97 }, colValue = { 1, 0.97, 0.88 },
    colAge = { 0.6, 0.6, 0.7 }, colDef = { 0.45, 0.95, 0.5 }, colOff = { 1, 0.7, 0.25 },
    colAttack = { 1, 0.42, 0.55 }, colSiege = { 0.4, 0.9, 0.9 }, colHammer = { 0.75, 0.5, 1 },
    colLowPop = { 0.55, 0.95, 0.8 }, colScroll = { 1, 0.55, 0.8 }, colFlag = { 1, 0.85, 0.35 },
    -- top rows
    compact = false, compactWidth = 32, compactCards = 1, compactLines = 2, compactFields = 1,
    rowDef = true, rowOff = true, rowKills = true, rowLowPop = true, rowPop = true, rowActive = true, logPop = true, killFade = 60, logLowPop = true, rowHammer = true, hammerTimer = true, hammerLife = true, hammerEnergy = true, lifeMinutes = 30, hammerAlert = true, hammerHours = 5, alertDrop = true, alertTaken = true, alertEmperor = true, alertCrossings = true, logCrossings = true, alertPlaced = true, alertPlace = 1, alertSize = 5, alertX = 50, alertY = 22, hammerTimes = {}, rowScrolls = true, scrollNames = true, scrollAway = true,
    -- live fights
    cards = 2, showField = true, fieldCount = 3, fieldMin = 1, logField = true, alertField = true, logCamps = true, logCallouts = true, alertCallouts = false, showFlags = true, showPercent = true, showSiege = true, showPeople = true,
    showFights = true, showKills = true, showWords = true, showOnFlag = true, showResources = true,
    -- what gets logged
    showLog = true, logFight = true, logAD = true, logEP = true, logDC = true,
    logOutposts = true, logTowns = true, logScrollCaps = true,
    logDef = true, logOff = true, logKeeps = true, logResources = true, logAttack = true,
    logHeld = true, logSiege = false, siegeMin = 3, logScrolls = true, logHammer = true,
    logEmperor = true, logGates = false,
}
P.TITLES = { "CYRO LOG", "CYRODIIL", "WAR LOG", "AVA", "BATTLE LOG" }
P.ALERT_PLACES = { "TOP OF THE BOX", "BOTTOM OF THE BOX", "OUTSIDE THE BOX", "INSIDE AND OUTSIDE" }
P.TICK_GREEN = { 0.3, 0.95, 0.35 }      -- tick icons are always green

-- alliance colours are fixed on purpose
P.ALLIANCE = {
    [ALLIANCE_ALDMERI_DOMINION] = { tag = "AD", color = { 1, 0.83, 0.29 } },
    [ALLIANCE_EBONHEART_PACT] = { tag = "EP", color = { 1, 0.35, 0.29 } },
    [ALLIANCE_DAGGERFALL_COVENANT] = { tag = "DC", color = { 0.38, 0.67, 1 } },
}
P.NEUTRAL = { tag = "NONE", color = { 0.7, 0.7, 0.7 } }
-- Every scroll belongs to one alliance for good, whoever is carrying it
P.SCROLL_HOME = {
    ["ALTADOON"] = ALLIANCE_ALDMERI_DOMINION, ["MNEM"] = ALLIANCE_ALDMERI_DOMINION,
    ["GHARTOK"] = ALLIANCE_EBONHEART_PACT, ["CHIM"] = ALLIANCE_EBONHEART_PACT,
    ["NI-MOHK"] = ALLIANCE_DAGGERFALL_COVENANT, ["ALMA RUMA"] = ALLIANCE_DAGGERFALL_COVENANT,
}
P.SIDE_SETTING = { [ALLIANCE_ALDMERI_DOMINION] = "logAD", [ALLIANCE_EBONHEART_PACT] = "logEP", [ALLIANCE_DAGGERFALL_COVENANT] = "logDC" }
P.ALLIANCE_ORDER = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }

function P.Alliance(alliance)
    return P.ALLIANCE[alliance] or P.NEUTRAL
end

-- Accented letters become plain ones, because the pixel font is A-Z, 0-9 and signs
local FOLD = {}
for plain, list in pairs({
    A = "ÀÁÂÃÄÅàáâãäå", C = "Çç", E = "ÈÉÊËèéêë", I = "ÌÍÎÏìíîï", N = "Ññ",
    O = "ÒÓÔÕÖØòóôõöø", U = "ÙÚÛÜùúûü", Y = "Ýýÿ", AE = "Ææ", OE = "Œœ", SS = "ß",
}) do
    for ch in list:gmatch("[\194-\244][\128-\191]*") do FOLD[ch] = plain end
end
FOLD["’"] = "'"

function P.Pixel(text)
    text = tostring(text or ""):gsub("%^.*$", ""):gsub("[\194-\244][\128-\191]*", function(ch) return FOLD[ch] or "?" end)
    return (text:upper())
end

function P.ShortNumber(n)
    if n >= 999950 then return string.format("%.1fM", n / 1000000) end
    if n >= 10000 then return string.format("%.1fK", n / 1000) end
    if n >= 1000 then return string.format("%d,%03d", math.floor(n / 1000), n % 1000) end
    return tostring(n)
end

-- "Castle Faregyl Lumbermill" -> "FAREGYL MILL"
local keepNames = {}
function P.KeepName(keepId)
    if not keepId or keepId == 0 then return "?" end
    if not keepNames[keepId] then
        local name = P.Pixel(GetKeepName(keepId))
        if name == "" then return "?" end
        name = name:gsub("^CASTLE ", ""):gsub("^FORT ", ""):gsub(" KEEP$", ""):gsub(" LUMBERMILL$", " MILL"):gsub(" OUTPOST$", "")
        keepNames[keepId] = name
    end
    return keepNames[keepId]
end

local function Short(seconds)
    local minutes = math.max(0, math.floor(seconds / 60 + 0.5))
    if minutes < 60 then return minutes .. "M" end
    return math.floor(minutes / 60) .. "H " .. (minutes % 60) .. "M"
end

-- What the hammer row says. "times" remembers when it spawned and when it left.
-- The game gives no countdown, so the return time is a guess and is marked with "ABOUT".
function P.HammerText(h, times)
    local sv, now = P.sv, GetTimeStamp()
    local up = sv.hammerTimer and times.spawned and now - times.spawned or nil
    if h and h.state == "held" then return h.who .. (up and " " .. Short(up) or ""), P.Alliance(h.alliance).color end
    if h and h.state == "ground" then return "FREE TO GRAB" .. (up and " " .. Short(up) or ""), sv.colFlag end
    if h and h.state == "hidden" then return "SPAWNED! FIND IT" .. (up and " " .. Short(up) or ""), sv.colFlag end
    if sv.hammerTimer and times.gone then
        local left = times.gone + sv.hammerHours * 3600 - now
        if left > 0 then return "BACK IN ABOUT " .. Short(left), sv.colValue end
        if left > -2 * 3600 then return "ANY TIME NOW", sv.colFlag end
    end
    return "NOT UP", sv.colAge
end

-- The same in very few letters, for compact mode
function P.HammerShort(h, times)
    local sv, now = P.sv, GetTimeStamp()
    local up = sv.hammerTimer and times.spawned and " " .. Short(now - times.spawned) or ""
    if h and h.state == "held" then return h.who, up, P.Alliance(h.alliance).color end
    if h and h.state == "ground" then return "FREE!", up, sv.colFlag end
    if h and h.state == "hidden" then return "SPAWNED!", up, sv.colFlag end
    if sv.hammerTimer and times.gone then
        local left = times.gone + sv.hammerHours * 3600 - now
        if left > 0 then return "IN " .. Short(left), "", sv.colValue end
        if left > -2 * 3600 then return "ANY TIME", "", sv.colFlag end
    end
    return "NOT UP", "", sv.colAge
end

function P.ScrollName(name)
    name = P.Pixel(name)
    return name:match("SCROLLS? OF (.+)$") or name
end

function P.PlayerName(displayName, characterName)
    local name = displayName
    if not name or name == "" then name = characterName end
    if not name or name == "" then return "?" end
    return P.Pixel(name)
end

-- Log --------------------------------------------------------------------
-- "kind" is the name of the setting that shows or hides the line. Lines are kept even
-- while hidden, so turning something back on brings its recent lines back too.
local MAX_LOG = 80

function P.IsShown(entry)
    local sv = P.sv
    if entry.kind and not sv[entry.kind] then return false end
    local side = P.SIDE_SETTING[entry.side]
    return not side or sv[side]
end

-- "note" is a second, quieter line under it
function P.Add(kind, icon, color, parts, key, side, note)
    local entry = { kind = kind, side = side, icon = icon, color = color, parts = parts, key = key, note = note, time = GetFrameTimeSeconds() }
    table.insert(P.log, 1, entry)
    P.log[MAX_LOG + 1] = nil
    if P.IsShown(entry) then
        P.newest = entry
        P.Redraw(true)
    end
    return entry
end

-- Changes a line that is already in the log, so one fight does not fill the panel
function P.Update(key, parts)
    for _, entry in ipairs(P.log) do
        if entry.key == key then
            entry.parts = parts
            P.Redraw(false)
            return true
        end
    end
    return false
end

function P.Clear()
    P.log = {}
    P.newest = nil
    P.ClearKills()
    P.ticks = { def = 0, defCount = 0, off = 0, offCount = 0 }
    P.Redraw(false)
end

EVENT_MANAGER:RegisterForEvent(P.name, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= P.name then return end
    EVENT_MANAGER:UnregisterForEvent(P.name, EVENT_ADD_ON_LOADED)
    P.sv = ZO_SavedVars:NewAccountWide("PixelCyroLogSV", 2, nil, P.defaults)
    if P.sv.size then P.sv.scale, P.sv.size = math.floor(P.sv.size * 50 + 0.5), nil end        -- from 2.3
    if P.sv.rowTicks == false then P.sv.rowDef, P.sv.rowOff, P.sv.rowTicks = false, false, nil end   -- from 2.0
    -- before 3.6 there were three fight sizes: 2 was big and 3 was huge
    if not P.sv.fiveSizes then P.sv.fieldMin, P.sv.fiveSizes = ({ 1, 3, 4 })[P.sv.fieldMin] or 1, true end
    if not P.sv.allFields then P.sv.fieldCount, P.sv.allFields = P.sv.fieldCount == 2 and 3 or P.sv.fieldCount, true end     -- 2 was the old default
    P.ticks = { def = 0, defCount = 0, off = 0, offCount = 0 }
    P.status = { scrolls = {} }
    P.InitDraw()
    P.InitEvents()
    P.InitSettings()
    SLASH_COMMANDS["/pixellog"] = function(arg)
        arg = tostring(arg or ""):lower()
        if arg == "clear" then
            P.Clear()
        elseif arg == "compact" then
            P.sv.compact = not P.sv.compact
            P.UpdateVisible()
        else
            P.SetPreview(not P.preview)
        end
    end
end)
