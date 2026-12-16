-- Fury's Quality of Life - Boss timer (2026.12.14.10)
-- Idea from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only). Our own code.
--
-- A small window lists the overland bosses you saw die in the zone you are in, and counts down to
-- when each one is back: most come back about 5 minutes 6 seconds after the kill. A warning
-- flashes (with a sound you pick) a little before one is back. A row drops off 2 minutes after its
-- boss is back up.
-- A death is seen when a boss's health bar at the top of the screen (unit "boss1" and so on) hits
-- zero. Bosses without that bar aren't seen. Never in group dungeons, trials, arenas, houses or PvP;
-- delve and public dungeon bosses only with their own tick. Times are for the copy of the zone you
-- were in, so after changing groups they may be off. Saved, so a reload keeps them.
-- Off means off: nothing is made or registered until the switch is on.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "BossTimer"
local PREFIX = "FurysQualityOfLife_BossTimer"
local RESPAWN_S = 306                -- about 5:06 after the kill
local KEEP_UP_S = 120                -- a row stays 2 minutes after its boss is back
local MAX_ROWS = 8
local W = 260
local ROW_H = 22
local HEAD_H = 26
local PAD = 8

local GOLD = ZO_ColorDef:New("E6C66E")
local GREEN = ZO_ColorDef:New("8FD88F")

local piece, title, zoneLabel
local rows = {}
local listening, ticking = false, false
local warned = {}                    -- [zoneId .. name] = the death time it warned for

local function Times()
    local sv = QOL.SV()
    sv.bossTimes = sv.bossTimes or {}
    return sv.bossTimes
end

local function ZoneId()
    return GetZoneId(GetUnitZoneIndex("player"))
end

-- Overland, or (with its tick) a delve or public dungeon. Never instances, houses or PvP.
local function Watching()
    if QOL.PlaceSwitch() then return false end
    if IsInAvAZone() then return false end
    if IsUnitInDungeon("player") then return QOL.SV().bossDelves == true end
    return true
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local function Label(name, parent, size, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont("$(ANTIQUE_FONT)|" .. size .. "|soft-shadow-thick")
    label:SetDrawLevel(5)
    if align then label:SetHorizontalAlignment(align) end
    QOL.Theme.Paint(label, QOL.Theme.TEXT)
    return label
end

local function Make()
    local T = QOL.Theme
    piece = QOL.HudPiece(PREFIX, { x = "bossX", y = "bossY", move = "bossMove" }, { TOPRIGHT, TOPRIGHT, -40, 300 })
    local body = piece.body
    piece.DragFrom(body)
    local back = T.Rect(PREFIX .. "Back", body, T.PANEL, DL_BACKGROUND, 0)
    back:SetAnchorFill(body)
    back:SetAlpha(0.6)
    title = Label(PREFIX .. "Title", body, 18)
    title:SetAnchor(TOPLEFT, body, TOPLEFT, PAD, 4)
    title:SetText("Boss timer")
    T.Paint(title, ZO_ColorDef:New("5CC2FF"))
    zoneLabel = Label(PREFIX .. "Zone", body, 14, TEXT_ALIGN_RIGHT)
    zoneLabel:SetAnchor(TOPRIGHT, body, TOPRIGHT, -PAD, 7)
    T.Paint(zoneLabel, T.SUB)
    for i = 1, MAX_ROWS do
        local y = HEAD_H + (i - 1) * ROW_H
        local name = Label(PREFIX .. "Name" .. i, body, 16)
        name:SetAnchor(TOPLEFT, body, TOPLEFT, PAD, y)
        name:SetDimensions(W - 2 * PAD - 70, ROW_H)
        name:SetMaxLineCount(1)
        local time = Label(PREFIX .. "Time" .. i, body, 16, TEXT_ALIGN_RIGHT)
        time:SetAnchor(TOPRIGHT, body, TOPRIGHT, -PAD, y)
        time:SetDimensions(70, ROW_H)
        rows[i] = { name = name, time = time }
    end
end

-- This zone's timers, soonest first; the ones back up last. Old rows are dropped here.
local function Entries(now)
    local zone = Times()[ZoneId()]
    local list = {}
    if not zone then return list end
    for name, died in pairs(zone) do
        local left = died + RESPAWN_S - now
        if left <= -KEEP_UP_S then
            zone[name] = nil
        else
            list[#list + 1] = { name = name, left = left, died = died }
        end
    end
    if next(zone) == nil then Times()[ZoneId()] = nil end
    table.sort(list, function(a, b)
        local au, bu = a.left <= 0, b.left <= 0
        if au ~= bu then return bu end
        return a.left < b.left
    end)
    return list
end

local SAMPLE = {
    { name = "Nilthog the Unbroken", left = 24 }, { name = "Orator Salothan", left = 171 },
    { name = "Wuyuvus", left = 250 }, { name = "Mehz the Cozener", left = 0 },
}

local function Paint(list)
    local T = QOL.Theme
    local warnS = QOL.SV().bossWarnSec or 30
    for i, row in ipairs(rows) do
        local e = list[i]
        row.name:SetHidden(not e)
        row.time:SetHidden(not e)
        if e then
            row.name:SetText(e.name)
            local color = T.TEXT
            if e.left <= 0 then
                row.time:SetText("back up")
                color = GREEN
            else
                row.time:SetText(ZO_FormatTime(e.left, TIME_FORMAT_STYLE_COLONS, TIME_FORMAT_PRECISION_SECONDS))
                if e.left <= warnS then color = GOLD end
            end
            T.Paint(row.name, color)
            T.Paint(row.time, color)
        end
    end
    local n = zo_max(zo_min(#list, MAX_ROWS), 1)
    piece.win:SetDimensions(W, HEAD_H + n * ROW_H + PAD / 2)
    zoneLabel:SetText(zo_strformat("<<1>>", GetUnitZone("player")))
end

------------------------------------------------------------------------------
-- The clock
------------------------------------------------------------------------------
local function Warn(list)
    local sv = QOL.SV()
    local warnS = sv.bossWarnSec or 30
    if warnS <= 0 then return end
    local zone = ZoneId()
    for _, e in ipairs(list) do
        local key = zone .. e.name
        if e.left > 0 and e.left <= warnS and warned[key] ~= e.died then
            warned[key] = e.died
            QOL.Alert(string.format("%s: back in %d seconds", e.name, e.left), sv.bossSound or "NEW_NOTIFICATION", 2500)
        end
    end
end

local function Tick()
    if not piece then return end
    local moving = piece.Moving()
    local list = Entries(GetTimeStamp())
    if not moving then Warn(list) end
    local sv = QOL.SV()
    local show = moving or (Watching() and (#list > 0 or not sv.bossOnlyRunning))
    if show then Paint(moving and #list == 0 and SAMPLE or list) end
    piece.Show(show)
    -- the clock only runs while there is something to count down
    local want = moving or next(Times()) ~= nil
    if want and not ticking then
        ticking = true
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Tick", 1000, Tick)
    elseif not want and ticking then
        ticking = false
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Tick")
    end
end

------------------------------------------------------------------------------
-- Seeing a death
------------------------------------------------------------------------------
local function OnBossHealth(_, unitTag, _, _, value, max)
    if value > 0 or max <= 0 then return end
    if not Watching() then return end
    local name = zo_strformat("<<1>>", GetUnitName(unitTag))
    if name == "" then return end
    local times = Times()
    local zone = ZoneId()
    times[zone] = times[zone] or {}
    local now = GetTimeStamp()
    local before = times[zone][name]
    if before and now - before < 10 then return end   -- the same death, seen twice
    times[zone][name] = now
    Tick()
end

local function Listen(on)
    if on == listening then return end
    listening = on
    local E = EVENT_MANAGER
    if on then
        E:RegisterForEvent(NAME, EVENT_POWER_UPDATE, OnBossHealth)
        E:AddFilterForEvent(NAME, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss",
            REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
        E:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, Tick)
    else
        E:UnregisterForEvent(NAME, EVENT_POWER_UPDATE)
        E:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        E:UnregisterForUpdate(NAME .. "Tick")
        ticking = false
    end
end

function QOL.RefreshBossTimer()
    local sv = QOL.SV()
    Listen(sv.bossTimer)
    if not sv.bossTimer then
        if piece then piece.Show(false) end
        return
    end
    if not piece then Make() end
    piece.Place()
    piece.body:SetMouseEnabled(piece.Moving())
    Tick()
end

function QOL.InitBossTimer()
    if QOL.SV().bossTimer then QOL.RefreshBossTimer() end
end
