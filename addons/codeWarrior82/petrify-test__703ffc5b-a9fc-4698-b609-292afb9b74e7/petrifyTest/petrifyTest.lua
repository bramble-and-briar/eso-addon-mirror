local appName = "petrifyTest"
local alertBarContainer
local alertBarFill
local alertBarLabel
local alertEndTime = 0
local alertDuration = 1.0

local stunIds = {
    [29037] = "Petrify",
    [32685] = "Fossilize",
    [32678] = "Shattering Rocks",
}

--print message to chat box
local function printMessage(msg)
	if LibChatMessage then
        local chat = LibChatMessage(appName, "MA")
        chat:Print(msg)
    else
        CHAT_SYSTEM:AddMessage("[" .. appName .. "] " .. tostring(msg))
    end
end

--create the 1-second countdown bar UI
local function createAlertBar()
    local width, height = 260, 28

    alertBarContainer = WINDOW_MANAGER:CreateTopLevelWindow(appName .. "PetrifyAlert")
    alertBarContainer:SetDimensions(width, height)
    alertBarContainer:SetAnchor(CENTER, GuiRoot, CENTER, 0, -140)
    alertBarContainer:SetHidden(true)

    local bg = WINDOW_MANAGER:CreateControl(nil, alertBarContainer, CT_BACKDROP)
    bg:SetAnchorFill()
    bg:SetCenterColor(0.05, 0.05, 0.05, 0.85)
    bg:SetEdgeColor(0.8, 0.2, 0.1, 1)
    bg:SetEdgeTexture(nil, 2, 2, 1)

    alertBarFill = WINDOW_MANAGER:CreateControl(nil, alertBarContainer, CT_STATUSBAR)
    alertBarFill:SetAnchor(TOPLEFT, alertBarContainer, TOPLEFT, 2, 2)
    alertBarFill:SetAnchor(BOTTOMRIGHT, alertBarContainer, BOTTOMRIGHT, -2, -2)
    alertBarFill:SetMinMax(0, 1)
    alertBarFill:SetValue(1)
    alertBarFill:SetColor(0.9, 0.25, 0.1, 0.9)

    alertBarLabel = WINDOW_MANAGER:CreateControl(nil, alertBarContainer, CT_LABEL)
    alertBarLabel:SetAnchor(CENTER, alertBarContainer, CENTER, 0, 0)
    alertBarLabel:SetFont("ZoFontWinH3")
    alertBarLabel:SetColor(1, 1, 1, 1)
    alertBarLabel:SetDrawLayer(DL_OVERLAY)
    alertBarLabel:SetText("DODGE DK STUN! (1.0s)")
end

--hide bar and stop update loop
local function hideAlertBar()
    if alertBarContainer then
        alertBarContainer:SetHidden(true)
    end
    EVENT_MANAGER:UnregisterForUpdate(appName .. "BarUpdate")
end

--update bar fill every frame
local function onAlertBarUpdate()
    local remaining = alertEndTime - GetFrameTimeSeconds()
    if remaining <= 0 then
        hideAlertBar()
        return
    end

    alertBarFill:SetValue(remaining / alertDuration)
    alertBarLabel:SetText(string.format("DODGE DK STUN! (%.1fs)", remaining))--here for text
end

--check if player is stun immune
local function isStunImmune()
    local nowSeconds = GetFrameTimeSeconds()
    for buffIndex = 1, GetNumBuffs("player") do
        local _, _, endTime, _, _, _, _, _, abilityType, statusEffectType =
            GetUnitBuffInfo("player", buffIndex)
        if abilityType == ABILITY_TYPE_IMMUNITY
            and statusEffectType == STATUS_EFFECT_TYPE_STUN
            and (endTime == 0 or endTime > nowSeconds) then
            return true
        end
    end
    return false
end

--trigger the countdown bar
local function notifyFossilize(beginTime, endTime)
    if isStunImmune() then
        return
    end

    if not alertBarContainer then
        createAlertBar()
    end

    alertDuration = (endTime and beginTime and (endTime - beginTime) > 0) and (endTime - beginTime) or 1.0
    alertEndTime = (endTime and endTime > 0) and endTime or (GetFrameTimeSeconds() + 1.0)

    alertBarFill:SetValue(1)
    alertBarContainer:SetHidden(false)

    PlaySound(SOUNDS.DUEL_START)

    EVENT_MANAGER:UnregisterForUpdate(appName .. "BarUpdate")
    EVENT_MANAGER:RegisterForUpdate(appName .. "BarUpdate", 16, onAlertBarUpdate)

end

local function onPetrifyDebuff2(_, result, isError, abilityName , _, _, _, sourceType, _, _, _, _, _, _, _, _, abilityId, _)
    --[[
    29037 2240
    54918 2240
    54918 2025
    29037 2245
    54918 2245
    259090 2240
    259090 2020
    259090 2245
    29037 2250
    54918 2250
    259090 2250
    ]]

    --temporary debug line to verify exact result code on target client
    --printMessage("ID " .. tostring(abilityId) .. " | name = " .. tostring(abilityName) .. " | result = " .. tostring(result))
end

--handle debuff gained/faded
local function onPetrifyDebuff(_, result, isError, _, _, _, _, sourceType, _, _, hitValue, _, _, _, _, _, abilityId, _)
    --return if error or id doesn't match dk stun
    if isError or not stunIds[abilityId] then return end
    --ignore casts coming from the player or player's own pets
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then return end

    --temporary debug line to verify exact result code on target client
    --printMessage("Hit by " .. tostring(abilityId) .. " | result = " .. tostring(result))

    --actual cast or end of cast
    if result == ACTION_RESULT_EFFECT_GAINED_DURATION then --2245 
        local beginTime = GetFrameTimeSeconds()
        local durationSeconds = (hitValue and hitValue > 0) and (hitValue / 1000) or 1.0
        notifyFossilize(beginTime, beginTime + durationSeconds)
    elseif result == ACTION_RESULT_EFFECT_FADED or result == ACTION_RESULT_IMMUNE then
        hideAlertBar()
    end
end

--register for notifications
local function registerAlerts()
    for abilityId in pairs(stunIds) do
        local eventName = appName .. "_combat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_COMBAT_EVENT, onPetrifyDebuff)
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    end

    --EVENT_MANAGER:RegisterForEvent(eventName, EVENT_COMBAT_EVENT, onPetrifyDebuff2)
    --EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
end

--an addon has loaded
local function onAddOnLoaded(event, name)

    --if add-on loaded was not this add-on quit
    if name ~= appName then return end

    --unregister for notifications of add-on loaded
    EVENT_MANAGER:UnregisterForEvent(appName, EVENT_ADD_ON_LOADED)

	--notify that add-on has been loaded
	zo_callLater(function() printMessage("add-on loaded") end, 500)

	--register for dk stun events
	registerAlerts()

    --temp test visuals
    SLASH_COMMANDS["/testpetrify"] = function()
        notifyFossilize()
    end

end

--register for notification that an addon has been loaded
EVENT_MANAGER:RegisterForEvent(appName, EVENT_ADD_ON_LOADED, onAddOnLoaded)