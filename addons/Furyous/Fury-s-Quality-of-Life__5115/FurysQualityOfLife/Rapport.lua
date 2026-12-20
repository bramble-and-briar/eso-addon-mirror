-- Fury's Quality of Life - Companion rapport (2026.12.14.10)
-- Idea from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only). Our own code.
--
-- One chat line each time your companion's rapport changes, that is when it likes or dislikes
-- something you did: "Mirri liked that: rapport up 45 (1,250, Friendly)." The words "up" and
-- "down" carry the meaning; the color is only extra. Off means off: nothing is registered while
-- the switch is off.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Rapport"
local registered = false

local function OnRapport(_, companionId, previous, current)
    local change = current - previous
    if change == 0 then return end
    local name = zo_strformat("<<1>>", GetCompanionName(companionId))
    local text
    if change > 0 then
        text = string.format(GetString(FURYSQUALITYOFLIFE_LIKED_THAT_RAPPORT_UP), name, ZO_CommaDelimitNumber(change))
    else
        text = string.format(GetString(FURYSQUALITYOFLIFE_DIDN_T_LIKE_THAT_RAPPORT_DOWN), name, ZO_CommaDelimitNumber(-change))
    end
    if QOL.SV().rapportTotal then
        text = text .. string.format(" (%s, %s)", ZO_CommaDelimitNumber(current),
            GetString("SI_COMPANIONRAPPORTLEVEL", GetActiveCompanionRapportLevel()))
    end
    QOL.Msg(text .. ".", "rapport", "on")   -- shows at All and Important only (no pop-up), not at None
end

function QOL.RefreshRapport()
    local on = QOL.SV().rapportLines
    if on and not registered then
        registered = true
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_COMPANION_RAPPORT_UPDATE, OnRapport)
    elseif not on and registered then
        registered = false
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_COMPANION_RAPPORT_UPDATE)
    end
end

function QOL.InitRapport()
    QOL.RefreshRapport()
end
