-- Fury's Quality of Life - crux on skills
-- Idea from Fancy Action Bar+ (credited in the settings, README and ESOUI page). Our own code.
--
-- The number of crux you have, bottom right on every slotted skill that uses crux, on the
-- game's action bar and on our Both bars. The crux row of the stack tracker is in Stacks.lua.

local QOL = FurysQualityOfLife

local CRUX = 184220                                   -- the crux buff on the player
local MAX = 3
local NAME = QOL.name .. "Crux"
local PREFIX = "FurysQualityOfLife_Crux"
local FIRST = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1  -- the first skill slot (3)
local NUMBER_SIZE = 18

local count = 0
local described = {}      -- abilityId -> its description, lower case
local isCrux = {}         -- abilityId -> true / false, worked out once
local cruxWord            -- "crux" in the game's language
local gameLabels = {}     -- our number on each of the game's buttons, by button name

local function Paint(control, color)
    control:SetColor(color:UnpackRGBA())
end

local function CruxWord()
    if not cruxWord then
        local name = GetAbilityName(CRUX)
        if name == nil or name == "" then name = "crux" end
        cruxWord = zo_strlower(name)
    end
    return cruxWord
end

local function Description(abilityId)
    local text = described[abilityId]
    if not text then
        text = zo_strlower(GetAbilityDescription(abilityId))
        described[abilityId] = text
    end
    return text
end

-- Does the skill's description name crux at all (builds it or spends it)?
function QOL.MentionsCrux(abilityId)
    if not abilityId or abilityId == 0 then return false end
    return string.find(Description(abilityId), CruxWord(), 1, true) ~= nil
end

-- A skill uses crux when its description names crux. On English clients it must also say it
-- consumes it, so the skills that only build crux are left out.
function QOL.IsCruxSkill(abilityId)
    if not abilityId or abilityId == 0 then return false end
    local known = isCrux[abilityId]
    if known ~= nil then return known end
    local hit = QOL.MentionsCrux(abilityId)
    if hit and GetCVar("Language.2") == "en" then
        hit = string.find(Description(abilityId), "consum", 1, true) ~= nil
    end
    isCrux[abilityId] = hit
    return hit
end

-- The skill in a slot, or 0 when it is empty or not a skill.
function QOL.SlotAbility(index, bar)
    if not IsSlotUsed(index, bar) then return 0 end
    if GetSlotType(index, bar) ~= ACTION_TYPE_ABILITY then return 0 end
    return GetSlotBoundId(index, bar)
end

-- Puts the crux count on `label` when the skill uses crux and you have some. Used by our
-- Both bars too. Returns true when it shows.
-- 1.0.10: the label is only touched when the number on it changes (this is asked ten times a
-- second for every slot of the Both bars).
local shownOn = {}        -- label -> the count it shows, 0 when hidden

function QOL.ShowCrux(label, abilityId)
    local show = 0
    if QOL.SV().cruxCounter and count > 0 and QOL.IsCruxSkill(abilityId) then show = count end
    if shownOn[label] ~= show then
        shownOn[label] = show
        if show > 0 then
            label:SetText(tostring(show))
            if show >= MAX then Paint(label, QOL.Theme.GOOD) else Paint(label, QOL.Theme.TEXT) end
        end
        label:SetHidden(show == 0)
    end
    return show > 0
end

local function GameLabel(button)
    local key = button.slot:GetName()
    local label = gameLabels[key]
    if not label then
        label = WINDOW_MANAGER:CreateControl(PREFIX .. "On" .. key, button.slot, CT_LABEL)
        label:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. NUMBER_SIZE .. "|thick-outline"))
        label:SetAnchor(BOTTOMRIGHT, button.slot, BOTTOMRIGHT, -3, 0)
        label:SetDrawLayer(DL_OVERLAY)
        label:SetDrawLevel(10)
        gameLabels[key] = label
    end
    return label
end

-- The game's own buttons show the bar you are on.
local function RefreshGameButtons()
    local sv = QOL.SV()
    local bar = GetActiveHotbarCategory()
    for index = FIRST, FIRST + 4 do
        local button = ZO_ActionBar_GetButton(index)
        if button and button.slot then
            if sv.cruxCounter then
                QOL.ShowCrux(GameLabel(button), QOL.SlotAbility(index, bar))
            elseif gameLabels[button.slot:GetName()] then
                QOL.ShowCrux(gameLabels[button.slot:GetName()], 0)
            end
        end
    end
end

local function Scan()
    count = 0
    for i = 1, GetNumBuffs("player") do
        local _, _, _, _, stacks, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if abilityId == CRUX then count = zo_min(stacks or 0, MAX) end
    end
end

local function OnCrux(_, changeType, _, _, _, _, _, stackCount)
    if changeType == EFFECT_RESULT_FADED then
        count = 0
    else
        count = zo_min(stackCount or 0, MAX)
    end
    RefreshGameButtons()
end

local registered = false

function QOL.RefreshCrux()
    local on = QOL.SV().cruxCounter
    if on and not registered then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_EFFECT_CHANGED, OnCrux)
        EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, CRUX,
            REGISTER_FILTER_UNIT_TAG, "player")
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, RefreshGameButtons)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, RefreshGameButtons)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_UPDATED, RefreshGameButtons)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
            Scan()
            RefreshGameButtons()
        end)
        registered = true
    elseif not on and registered then
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_EFFECT_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOT_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        registered = false
    end
    -- 1.0.28: with the switch off, no buff scan at login; the game's buttons are only gone
    -- through to take our numbers off them again.
    if on then
        Scan()
    else
        count = 0
    end
    if on or next(gameLabels) then RefreshGameButtons() end
end

function QOL.InitCrux()
    QOL.RefreshCrux()
end
