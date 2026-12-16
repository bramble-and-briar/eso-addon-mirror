--[[
  Taunt Bars - a ring over every taunted enemy's head: who has the taunt, and how long it lasts.

  Files
    Core.lua      names, defaults, helpers, the group roster (who is who, and their color)
    Taunts.lua    which enemy is taunted, by whom, until when
    Pins.lua      which target markers are in use, seen on the compass (with Compass.xml)
    Ring.lua      the ring over an enemy's head, drawn by the game
    Markers.lua   sees you cast a taunt, puts a target marker on that enemy, and ties markers to enemies
    Share.lua     optional group protocol (disabled in this build)
    Display.lua   the bar at the crosshair and the list
    Test.lua      live test, status
    Settings.lua  settings menu
    Main.lua      start-up and the two update loops
]]
TauntBars = {}
local TB = TauntBars

TB.name = "TauntBars"
TB.displayName = "Taunt Bars"
TB.version = "0.7.4"

TB.defaults = {
    enabled = true,
    -- ring
    ringLook = "disc",      -- "disc", "open" or "number": the folders in textures/
    ringOpacity = 100,      -- 100, 80, 60 or 40
    ringSize = 64,
    ringStep = 1,           -- seconds between two pictures
    hideSymbol = true,      -- switch the game's own marker symbol off
    symbolBefore = false,   -- ... and what that setting was before
    warnAt = 0,             -- retain the tank color throughout the countdown
    lostShow = 4,           -- seconds the "!" stays up after a taunt ran out
    -- bar at the crosshair, and the list
    crosshairBar = false,   -- optional fallback bar
    width = 130,
    height = 16,
    opacity = 1,
    showWho = true,
    nameStyle = "account",  -- "account" (@name) or "character"
    showTime = true,
    showMarker = true,      -- the enemy's target marker next to its bar
    -- colors
    useMyColor = true,
    myColor = { 0.2862745225, 1, 0.1921568662 },
    tankColors = {
        { 0.1294117719, 0.3372549117, 1 },
        { 1.00, 0.60, 0.15 },
        { 0.75, 0.45, 1.00 },
        { 0.20, 0.85, 0.80 },
        { 0.95, 0.88, 0.30 },
        { 1.00, 0.50, 0.75 },
    },
    otherColor = { 0.65, 0.65, 0.65 },
    -- marking
    autoMark = true,
    markRank = 1,           -- lowest rank of enemies that get a marker: 1 all, 2 elites, 3 strong elites
    compassSetting = true,  -- may turn on the game's "target markers on the compass" setting
    -- list
    list = "off",           -- "off", "missing" (only enemies without a ring), "always"
    listX = 400,
    listY = 300,
    listWidth = 260,
    -- sharing
    share = true,
    -- learned / remembered by the addon itself
    useMarker = { true, true, true, true, true, true, true, true }, -- markers the addon may place
    build = "",             -- version that counted the facts
    facts = {},             -- counters for /tauntbars status
    log = {},               -- my last taunts: how long they flew, how fast the ring came
    skills = {},            -- [abilityId] = points: is it a taunt? (see Markers.lua)
}

function TB.Now() return GetGameTimeMilliseconds() / 1000 end

function TB.Print(fmt, ...)
    local s = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    d("|c4FC3FF[Taunt Bars]|r " .. s)
end

function TB.Clamp(v, lo, hi) return v < lo and lo or (v > hi and hi or v) end

function TB.CleanName(raw)
    if not raw or raw == "" then return "" end
    return zo_strformat(SI_UNIT_NAME, raw)
end

-- counters that tell afterwards what this client really does (see /tauntbars status)
function TB.Fact(key, n)
    local f = TB.sv and TB.sv.facts
    if f then f[key] = (f[key] or 0) + (n or 1) end
end

--------------------------------------------------------------------------------
-- Roster: the group, in an order every member's client agrees on (tanks first,
-- then by account name), so a tank has the same color on everyone's screen.
--------------------------------------------------------------------------------
local Roster = { list = {}, byKey = {} }
TB.Roster = Roster

function Roster.Refresh()
    Roster.me = nil
    local list, byKey, byTag = {}, {}, {}
    local size = GetGroupSize() or 0
    if size > 0 then
        for i = 1, size do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) then
                list[#list + 1] = {
                    tag = tag,
                    key = GetUnitDisplayName(tag) or "",
                    name = TB.CleanName(GetUnitName(tag)),
                    tank = GetGroupMemberSelectedRole(tag) == LFG_ROLE_TANK,
                    me = AreUnitsEqual(tag, "player") == true,
                }
            end
        end
    else
        list[1] = {
            tag = "player", key = GetUnitDisplayName("player") or "",
            name = TB.CleanName(GetUnitName("player")), tank = true, me = true,
        }
    end
    table.sort(list, function(a, b)
        if a.tank ~= b.tank then return a.tank end
        return a.key:lower() < b.key:lower()
    end)
    local tanks = 0
    for i, m in ipairs(list) do
        m.index = i
        if m.tank then tanks = tanks + 1 end
        byKey[m.key] = m
        byTag[m.tag] = m
        if m.me then Roster.me = m end
    end
    Roster.list, Roster.byKey, Roster.byTag, Roster.tanks = list, byKey, byTag, tanks
end

function Roster.FromTag(tag)
    return Roster.byTag[tag]
end

-- the only tank this taunt can have come from, if there is just one candidate
function Roster.GuessTank(isSharer)
    local found, quiet, nFound, nQuiet = nil, nil, 0, 0
    for _, m in ipairs(Roster.list) do
        if m.tank and not m.me then
            found, nFound = m, nFound + 1
            -- members with the addon announce their taunts, so an unannounced one isn't theirs
            if not isSharer(m.key) then quiet, nQuiet = m, nQuiet + 1 end
        end
    end
    if nFound == 1 then return found end
    if nQuiet == 1 then return quiet end
end

function TB.ColorOf(unit)
    local sv = TB.sv
    if unit.who == "me" and sv.useMyColor then return sv.myColor end
    local m = unit.whoKey and Roster.byKey[unit.whoKey]
    if m then return sv.tankColors[(m.index - 1) % #sv.tankColors + 1] end
    return sv.otherColor
end

function TB.WhoText(unit)
    if unit.who == "me" then return "You" end
    local m = unit.whoKey and Roster.byKey[unit.whoKey]
    if m then
        local n = TB.sv.nameStyle == "character" and m.name or m.key:gsub("^@", "")
        return unit.guess and (n .. "?") or n
    end
    if unit.who == "companion" then return "Companion" end
    return "Other player"
end
