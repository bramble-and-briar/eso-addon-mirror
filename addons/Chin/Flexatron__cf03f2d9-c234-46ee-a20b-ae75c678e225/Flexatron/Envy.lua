local FT = Flexatron
local L = FT.L
local Envy = {}
FT.Envy = Envy
local GAP_MS = 10000
local STABLE_MS = 500
local told = {}
local lastAt
local token = 0
function Envy.Check()
    if not FT.sv.active or not FT.sv.titleEnvy or IsUnitInCombat("player") or not IsUnitPlayer("reticleover") then
        return
    end
    local title = GetUnitTitle("reticleover")
    if not title or title == "" or told[title] then
        return
    end
    local now = GetGameTimeMilliseconds()
    if lastAt and now - lastAt < GAP_MS then
        return
    end
    local ids = FT.TitleIndex.Lookup(title)
    if not ids or FT.TitleIndex.Owns(ids) then
        return
    end
    told[title] = true
    lastAt = now
    CHAT_ROUTER:AddSystemMessage(string.format(L.ENVY, title, GetAchievementLink(ids[1], LINK_STYLE_BRACKETS)))
end
local function OnTitleUpdate(_, unitTag)
    if unitTag ~= "reticleover" then
        return
    end
    token = token + 1
    local mine = token
    zo_callLater(function()
        if mine == token then
            Envy.Check()
        end
    end, STABLE_MS)
end
function Envy.Init()
    local name = FT.name .. "Envy"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_RETICLE_TARGET_CHANGED, function() Envy.Check() end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_TITLE_UPDATE, OnTitleUpdate)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_TITLE_UPDATE, REGISTER_FILTER_UNIT_TAG, "reticleover")
end
