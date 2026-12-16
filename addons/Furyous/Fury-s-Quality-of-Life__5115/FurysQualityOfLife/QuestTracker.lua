-- Fury's Quality of Life - Quest tracker in trials (2026.12.14.10)
-- Idea from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only). Our own code.
--
-- The game's quest tracker (top right) is hidden while you are in a trial, and, with its own tick,
-- in group dungeons and arenas too. It comes back the moment you leave. It only hides it: your
-- tracked quest stays the same. Off means off: nothing is registered while the switch is off.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "QuestTracker"
local REASON = QOL.name .. "Trials"
local hidden, registered = false, false

local function Apply()
    local sv = QOL.SV()
    local place = sv.trackerHide and QOL.PlaceSwitch() or nil
    local hide = place == "logTrials"
        or (sv.trackerDungeons == true and (place == "logDungeons" or place == "logArenas"))
    if hide ~= hidden then
        hidden = hide
        FOCUSED_QUEST_TRACKER_FRAGMENT:SetHiddenForReason(REASON, hide)
    end
end

function QOL.RefreshQuestTracker()
    local on = QOL.SV().trackerHide
    if on and not registered then
        registered = true
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, Apply)
    elseif not on and registered then
        registered = false
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    end
    Apply()
end

function QOL.InitQuestTracker()
    if QOL.SV().trackerHide then QOL.RefreshQuestTracker() end
end
