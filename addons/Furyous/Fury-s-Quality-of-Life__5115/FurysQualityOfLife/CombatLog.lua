-- Fury's Quality of Life - combat log
-- Idea from Easy Stalking by muh (credited in the README and on the ESOUI page). Our own code.
--
-- The game's own encounter log (the /encounterlog command) writes every hit, heal and buff of a
-- fight to Documents\Elder Scrolls Online\live\Logs\Encounter.log, for tools such as Combat
-- Metrics websites. Each zone change, this turns it on in the kinds of places you picked
-- (dungeons, trials, arenas, the Endless Archive, houses, battlegrounds, Cyrodiil, Imperial
-- City) and turns it off again when you leave, but only a log this addon started: a log you
-- started yourself is left alone. Dungeons, trials and arenas each have a normal/veteran
-- choice (both, veteran only, normal only). It turns on by itself, or asks each time.
-- Plus a key, /qol log, and a small "LOG" marker on screen while it records.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "CombatLog"
local MARKER_WATCH = QOL.name .. "LogMarkerWatch"   -- the game has no event for the log going on or off

-- Arenas by zone id: Dragonstar, Maelstrom, Blackrose Prison, Vateshran Hollows.
local ARENA_ZONES = { [635] = true, [677] = true, [1082] = true, [1227] = true }

-- Trials by zone id: Hel Ra, Aetherian Archive, Sanctum Ophidia, Maw of Lorkhaj, Halls of
-- Fabrication, Asylum Sanctorium, Cloudrest, Sunspire, Kyne's Aegis, Rockgrove, Dreadsail Reef,
-- Sanity's Edge, Lucent Citadel, Ossein Cage. A newer trial is still caught by the game's raid id.
local TRIAL_ZONES = {
    [636] = true, [638] = true, [639] = true, [725] = true, [975] = true, [1000] = true, [1051] = true,
    [1121] = true, [1196] = true, [1263] = true, [1344] = true, [1427] = true, [1478] = true, [1548] = true,
}

-- In a trial? The zone, not the group: a group of four or fewer isn't a "raid" group.
local function InTrial(zoneId)
    return TRIAL_ZONES[zoneId] or GetCurrentParticipatingRaidId() ~= 0
end

-- The kinds of places, in the order of the settings: { saved switch, words }.
QOL.LOG_PLACES = {
    { "logDungeons", GetString(SI_FURYSQUALITYOFLIFE_GROUP_DUNGEONS) },
    { "logTrials", GetString(SI_FURYSQUALITYOFLIFE_TRIALS) },
    { "logArenas", GetString(SI_FURYSQUALITYOFLIFE_ARENAS) },
    { "logEndless", GetString(SI_FURYSQUALITYOFLIFE_THE_ENDLESS_ARCHIVE) },
    { "logHouses", GetString(SI_FURYSQUALITYOFLIFE_HOUSES_TARGET_DUMMIES) },
    { "logBGs", GetString(SI_FURYSQUALITYOFLIFE_BATTLEGROUNDS) },
    { "logCyrodiil", zo_strformat("<<C:1>>", GetZoneNameById(181)) },
    { "logIC", zo_strformat("<<C:1>>", GetZoneNameById(584)) },
}

-- Places with a normal and a veteran mode: the saved choice "both", "vet" or "normal".
QOL.LOG_MODES = { logDungeons = "logDungeonsMode", logTrials = "logTrialsMode", logArenas = "logArenasMode" }

local marker, markerBody   -- marker follows the game screen; markerBody is our on/off
local markerBg, markerLabel, markerHud

-- Which kind of place the player is in: the saved switch that covers it, or nil.
local function PlaceSwitch()
    if GetCurrentZoneHouseId() ~= 0 then return "logHouses" end
    if IsActiveWorldBattleground() or GetCurrentBattlegroundId() ~= 0 then return "logBGs" end
    if IsInImperialCity() then return "logIC" end
    if IsInCyrodiil() then return "logCyrodiil" end
    if IsInstanceEndlessDungeon() then return "logEndless" end
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    if ARENA_ZONES[zoneId] then return "logArenas" end
    if InTrial(zoneId) then return "logTrials" end
    if GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE then return "logDungeons" end
    return nil
end

-- Group content: dungeons, trials, arenas, the Endless Archive and battlegrounds. Used by the
-- food and repair features (Food.lua, Repair.lua) for "only in instances".
QOL.PlaceSwitch = PlaceSwitch   -- used by Pets.lua

local INSTANCE_PLACES = { logDungeons = true, logTrials = true, logArenas = true, logEndless = true, logBGs = true }
function QOL.InInstance()
    local switch = PlaceSwitch()
    return switch ~= nil and INSTANCE_PLACES[switch] == true
end

-- Does the normal/veteran choice of this place allow the log here?
local function ModeAllows(switch)
    local field = QOL.LOG_MODES[switch]
    if not field then return true end
    local mode = QOL.SV()[field]
    if mode == "vet" then return GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN end
    if mode == "normal" then return GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_NORMAL end
    return true
end

local function PlaceWords(switch)
    for _, place in ipairs(QOL.LOG_PLACES) do
        if place[1] == switch then return place[2] end
    end
    return GetString(SI_FURYSQUALITYOFLIFE_HERE)
end

local function AnyPlaceOn()
    local sv = QOL.SV()
    for _, place in ipairs(QOL.LOG_PLACES) do
        if sv[place[1]] then return true end
    end
    return false
end

------------------------------------------------------------------------------
-- The "LOG" marker
------------------------------------------------------------------------------
local shownState = nil   -- what the marker shows now, so the once-a-second check only redraws on a change

local function RefreshMarker()
    if not marker then return end
    local sv = QOL.SV()
    local logging = IsEncounterLogEnabled()
    local state = tostring(sv.logMarker) .. tostring(logging) .. tostring(sv.logMarkerMove)
    if state == shownState then return end
    shownState = state
    local show = sv.logMarker and (logging or sv.logMarkerMove)
    markerBody:SetHidden(not show)
    -- recording: the whole box lights up with dark text; only being moved: dark box, light text
    local T = QOL.Theme
    markerBg:SetColor((logging and T.BAD or T.PANEL):UnpackRGBA())
    markerBg:SetAlpha(logging and 1 or 0.75)
    markerLabel:SetColor((logging and T.VOID or T.MUTED):UnpackRGBA())
    markerLabel:SetText(logging and (GetString(SI_FURYSQUALITYOFLIFE_LOG)) or GetString(SI_FURYSQUALITYOFLIFE_LOG_OFF))
    marker:SetMovable(sv.logMarkerMove)
    marker:SetMouseEnabled(sv.logMarkerMove)
    markerHud.Set(false, show and sv.logMarkerMove)
end

local function OnMarkerMoved()
    local sv = QOL.SV()
    local x, y = marker:GetCenter()
    local cx, cy = GuiRoot:GetCenter()
    sv.logMarkerX, sv.logMarkerY = zo_round(x - cx), zo_round(y - cy)
end

local function MakeMarker()
    local T = QOL.Theme
    local sv = QOL.SV()
    marker = WINDOW_MANAGER:CreateTopLevelWindow("FurysQualityOfLife_LogMarker")
    marker:SetDimensions(84, 28)
    marker:SetClampedToScreen(true)
    marker:ClearAnchors()
    marker:SetAnchor(CENTER, GuiRoot, CENTER, sv.logMarkerX, sv.logMarkerY)
    marker:SetHandler("OnMoveStop", OnMarkerMoved)
    markerBody = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_LogMarkerBody", marker, CT_CONTROL)
    markerBody:SetAnchorFill(marker)
    markerBg = T.Rect("FurysQualityOfLife_LogMarkerBg", markerBody, T.PANEL, DL_BACKGROUND, 1)
    markerBg:SetAnchorFill(markerBody)
    markerLabel = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_LogMarkerLabel", markerBody, CT_LABEL)
    markerLabel:SetFont(QOL.Theme.Font(LibFury.FONT_18_PLAIN))
    markerLabel:SetAnchor(CENTER, markerBody, CENTER, 0, 0)
    markerLabel:SetText(GetString(SI_FURYSQUALITYOFLIFE_LOG))
    -- 1.0.19: while it is unlocked, the shared "Unlocked: drag to move" frame (LibFury, T.Hud)
    local moveBox = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_LogMarker" .. "MoveBox", markerBody, CT_CONTROL)
    moveBox:SetAnchor(TOPLEFT, markerBody, TOPLEFT, -4, -4)
    moveBox:SetAnchor(BOTTOMRIGHT, markerBody, BOTTOMRIGHT, 4, 4)
    markerHud = T.Hud("FurysQualityOfLife_LogMarker", moveBox)
    T.Tip(marker, GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_THE_2))
    local fragment = ZO_HUDFadeSceneFragment:New(marker)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    markerBody:SetHidden(true)
end

------------------------------------------------------------------------------
-- Turning the log on and off
------------------------------------------------------------------------------
local function SetLog(on, byUs)
    if IsEncounterLogEnabled() ~= on then
        SetEncounterLogEnabled(on)
        QOL.Msg(on and (GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG_TURNED_ON)) or GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG_TURNED_OFF))
    end
    QOL.SV().logStartedByUs = on and byUs
    RefreshMarker()
end

-- The key and /qol log: switch it by hand. A log started this way is yours, so leaving the
-- place doesn't turn it off.
function QOL.ToggleCombatLog()
    SetLog(not IsEncounterLogEnabled(), false)
end

local function OnPlayerActivated()
    local sv = QOL.SV()
    local switch = PlaceSwitch()
    if switch and sv[switch] and ModeAllows(switch) then
        if IsEncounterLogEnabled() then
            RefreshMarker()
        elseif sv.logAsk then
            QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG), zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_START_THE_COMBAT_LOG_IN_PLACE), PlaceWords(switch)), GetString(SI_FURYSQUALITYOFLIFE_START_IT),
                function() SetLog(true, true) end, nil)
        else
            SetLog(true, true)
        end
    elseif sv.logStartedByUs and IsEncounterLogEnabled() then
        SetLog(false, false)
    else
        RefreshMarker()
    end
end

function QOL.RefreshCombatLog()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    local sv = QOL.SV()
    if sv.logMarker and not marker then MakeMarker() end
    -- the marker follows the game's own log, whatever turned it on (this addon, /encounterlog
    -- or another addon): checked once a second while the marker is on
    EVENT_MANAGER:UnregisterForUpdate(MARKER_WATCH)
    if sv.logMarker then EVENT_MANAGER:RegisterForUpdate(MARKER_WATCH, 1000, RefreshMarker) end
    shownState = nil
    if marker then   -- 2026.12.12.09: also after Reset places
        marker:ClearAnchors()
        marker:SetAnchor(CENTER, GuiRoot, CENTER, sv.logMarkerX, sv.logMarkerY)
    end
    if AnyPlaceOn() or sv.logStartedByUs then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    end
    RefreshMarker()
end

function QOL.InitCombatLog()
    QOL.RefreshCombatLog()
end

-- Settings: the game's own "Appear anonymous in the encounter log" (Settings > Combat).
function QOL.GetLogAnonymous()
    return GetSetting_Bool(SETTING_TYPE_COMBAT, COMBAT_SETTING_ENCOUNTER_LOG_APPEAR_ANONYMOUS)
end

function QOL.SetLogAnonymous(value)
    SetSetting(SETTING_TYPE_COMBAT, COMBAT_SETTING_ENCOUNTER_LOG_APPEAR_ANONYMOUS, value and "1" or "0")
    -- The game only sends a changed setting to the server when its own Settings menu closes.
    -- Without this the switch could quietly go back at the next login.
    SendAllCachedSettingMessages()
end
