local ME = AllinOne
local AutoConsume = {}
ME.AutoConsume = AutoConsume
AutoConsume.share = {}
local Shared = AutoConsume.share
AutoConsume.name = ME.name .. "_AutoConsume"
AutoConsume.savedVariables = nil
AutoConsume.ready = false

local AC = AutoConsume

Shared.AC_HUD = {
    panel  = nil,
    rows   = {},
    active = {},
}

--------------------------------------------------
-- DEFAULTS
--------------------------------------------------

Shared.DEFAULTS = {
    autoFood    = false,
    foodID      = nil,
    foodMinutes = 10,

    autoXP   = false,
    xpItemID = nil,

    autoAP   = false,
    apItemID = nil,

    bagScanned      = false,

    hudEnabled    = false,
    hudPosX       = 900,
    hudPosY       = 500,
    hudIconSize   = 40,
    hudHorizontal = false,
    hudStretch    = 100,
}

local SAVED_NAME     = "AllinOne_AutoConsume"
local OLD_SAVED_NAME = "AutoConsume_SavedVars"

Shared.OLD_ADDON_TIP = "Still have the AutoConsume add-on installed?\n" .. ME:Bullets({
    "Log in once with this version so your settings copy over",
    "Then uninstall it",
}) .. "\n\n" .. ME:TipWarn("With both installed, it can use your food and boosts twice.")

--------------------------------------------------
-- KNOWN BUFF NAMES
--------------------------------------------------
Shared.XP_BUFF_NAMES = {
    "increased experience",
}

Shared.AP_BUFF_NAMES = {
    "alliance skill gain",
}

local XP_ITEM_NAMES = {
    ["psijic ambrosia"]                    = true,
    ["mythic aetherial ambrosia"]          = true,
    ["aetherial ambrosia"]                 = true,
    ["crown experience scroll"]            = true,
    ["major gold coast experience scroll"] = true,
    ["grand gold coast experience scroll"] = true,
    ["experience scroll"]                  = true,
    ["anniversary experience scroll"]      = true,
    ["minor experience scroll"]            = true,
    ["standard experience scroll"]         = true,
    ["major experience scroll"]            = true,
}

local AP_ITEM_NAMES = {
    ["colovian war torte"]                   = true,
    ["molten war torte"]                     = true,
    ["white-gold war torte"]                 = true,
    ["alliance war skill line scroll"]        = true,
    ["alliance war skill line scroll, major"] = true,
    ["alliance war skill line scroll, grand"] = true,
}

--------------------------------------------------
-- TIMER NAMES
--------------------------------------------------
local TIMER_FOOD = "AllinOne_AutoConsumeFoodTimer"
local TIMER_XP   = "AllinOne_AutoConsumeXPTimer"
local TIMER_AP   = "AllinOne_AutoConsumeAPTimer"

--------------------------------------------------
-- HELPERS
--------------------------------------------------

local function IsPlayerBusy()
    return IsUnitDeadOrReincarnating("player")
        or IsUnitSwimming("player")
        or IsUnitInCombat("player")
end

function Shared.FindItemSlot(itemID)
    if not itemID then return nil end
    for slotId = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemId(BAG_BACKPACK, slotId) == itemID then
            if CanInteractWithItem(BAG_BACKPACK, slotId) then
                return slotId
            end
        end
    end
    return nil
end

--------------------------------------------------
-- FOOD BUFF ABILITY IDs
--------------------------------------------------
Shared.FOOD_BUFF_ABILITY_IDS = {
    [17407]=true,[17577]=true,[17581]=true,[17608]=true,[17614]=true,
    [61218]=true,[61255]=true,[61257]=true,[61259]=true,[61260]=true,
    [61261]=true,[61294]=true,[61322]=true,[61325]=true,[61328]=true,
    [61335]=true,[61340]=true,[61345]=true,[61350]=true,[66125]=true,
    [66128]=true,[66130]=true,[66132]=true,[66137]=true,[66141]=true,
    [66551]=true,[66568]=true,[66576]=true,[66586]=true,[66590]=true,
    [66594]=true,[68411]=true,[68416]=true,[72816]=true,[72819]=true,
    [72822]=true,[72824]=true,[72956]=true,[72959]=true,[72961]=true,
    [72965]=true,[72968]=true,[72971]=true,[84678]=true,[84681]=true,
    [84700]=true,[84704]=true,[84709]=true,[84720]=true,[84725]=true,
    [84731]=true,[84732]=true,[84733]=true,[84735]=true,[84736]=true,
    [85484]=true,[85497]=true,[86559]=true,[86560]=true,[86673]=true,
    [86674]=true,[86677]=true,[86678]=true,[86746]=true,[86747]=true,
    [86749]=true,[86787]=true,[86789]=true,[86791]=true,[89955]=true,
    [89957]=true,[89971]=true,[92433]=true,[92435]=true,[92437]=true,
    [92474]=true,[92476]=true,[92477]=true,[100488]=true,[100498]=true,
    [100502]=true,[107748]=true,[107789]=true,[127531]=true,[127537]=true,
    [127572]=true,[127578]=true,[127596]=true,[127619]=true,[127736]=true,
    [148633]=true,[267468]=true,
}

local function GetFoodBuffTimeLeft()
    if not AC.savedVariables then return 0 end
    if not AC.savedVariables.foodID then return 0 end
    local numBuffs = GetNumBuffs("player")
    for i = 1, numBuffs do
        local buffName, _, timeEnding, _, _, _, effectType, _, abilityType, _, abilityId = GetUnitBuffInfo("player", i)
        if timeEnding and timeEnding > 0 and effectType ~= BUFF_EFFECT_TYPE_DEBUFF then
            if Shared.FOOD_BUFF_ABILITY_IDS[abilityId] or abilityType == ABILITY_TYPE_INTERACTIVES then
                return math.max(0, timeEnding - GetGameTimeSeconds())
            end
        end
    end
    return 0
end

local function HasActiveBuff(nameList)
    local numBuffs = GetNumBuffs("player")
    for i = 1, numBuffs do
        local buffName, _, timeEnding = GetUnitBuffInfo("player", i)
        if buffName and timeEnding and timeEnding > 0 then
            local lower = buffName:lower()
            for _, match in ipairs(nameList) do
                if lower:find(match, 1, true) then
                    return true, timeEnding
                end
            end
        end
    end
    return false, 0
end

function Shared.Notify(msg)
    ME:Chat(ME:ChatPrefix("AutoConsume") .. msg)
end

function Shared.GetItemNameByID(itemID)
    if not itemID then return "None" end
    for slotId = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemId(BAG_BACKPACK, slotId) == itemID then
            local name = GetItemName(BAG_BACKPACK, slotId)
            if name and name ~= "" then return name end
        end
    end
    return "None"
end

--------------------------------------------------
-- BAG SCAN
--------------------------------------------------

Shared.cachedFoodChoices = { "None" }
Shared.cachedFoodVals    = { 0 }
Shared.cachedXPChoices   = { "None" }
Shared.cachedXPVals      = { 0 }
Shared.cachedAPChoices   = { "None" }
Shared.cachedAPVals      = { 0 }

function Shared.ScanBag()
    Shared.cachedFoodChoices = { "None" }
    Shared.cachedFoodVals    = { 0 }
    Shared.cachedXPChoices   = { "None" }
    Shared.cachedXPVals      = { 0 }
    Shared.cachedAPChoices   = { "None" }
    Shared.cachedAPVals      = { 0 }

    local seen = {}
    for slotId = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local id    = GetItemId(BAG_BACKPACK, slotId)
        local name  = GetItemName(BAG_BACKPACK, slotId)
        local itype = GetItemType(BAG_BACKPACK, slotId)
        if id and id ~= 0 and name and name ~= "" and not seen[id] then
            local lower = name:lower()
            if XP_ITEM_NAMES[lower] then
                Shared.cachedXPChoices[#Shared.cachedXPChoices + 1] = name
                Shared.cachedXPVals[#Shared.cachedXPVals + 1]       = id
                seen[id] = true
            elseif AP_ITEM_NAMES[lower] then
                Shared.cachedAPChoices[#Shared.cachedAPChoices + 1] = name
                Shared.cachedAPVals[#Shared.cachedAPVals + 1]       = id
                seen[id] = true
            elseif itype == ITEMTYPE_FOOD or itype == ITEMTYPE_DRINK then
                Shared.cachedFoodChoices[#Shared.cachedFoodChoices + 1] = name
                Shared.cachedFoodVals[#Shared.cachedFoodVals + 1]       = id
                seen[id] = true
            end
        end
    end
end

--------------------------------------------------
-- PENDING SELECTIONS
--------------------------------------------------
Shared.pending = {
    foodID   = nil,
    xpItemID = nil,
    apItemID = nil,
}

Shared.ICON_GENERIC  = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_buffsAndDebuffs.dds"


Shared.MOVE_SPEED  = 500
Shared.SCALE_SPEED = 30
Shared.SIZE_MIN    = 20
Shared.SIZE_MAX    = 100


function Shared.BuildChoices(names, values)
    local out = {}
    for i = 1, #names do
        out[i] = { name = names[i], value = values[i] }
    end
    return out
end

--------------------------------------------------
-- FOOD
--------------------------------------------------

function AC:ForceCheckFood()
    if not AC.savedVariables.autoFood then return end
    if not AC.savedVariables.foodID then return end
    if IsPlayerBusy() then
        zo_callLater(function() AC:ForceCheckFood() end, 3000)
        return
    end
    local slotId = Shared.FindItemSlot(AC.savedVariables.foodID)
    if slotId then
        CallSecureProtected("UseItem", BAG_BACKPACK, slotId)
    else
        local secsLeft = GetFoodBuffTimeLeft()
        local minsLeft = secsLeft / 60
        if minsLeft > AC.savedVariables.foodMinutes then
            local recheckMs = math.max(10000, (secsLeft - AC.savedVariables.foodMinutes * 60 - 5) * 1000)
            EVENT_MANAGER:UnregisterForUpdate(TIMER_FOOD)
            EVENT_MANAGER:RegisterForUpdate(TIMER_FOOD, recheckMs, function()
                AC:CheckFood()
            end)
        end
    end
end

function AC:CheckFood()
    if not AC.savedVariables.autoFood then return end
    if not AC.savedVariables.foodID then return end

    local secsLeft = GetFoodBuffTimeLeft()
    local minsLeft = secsLeft / 60

    if minsLeft > AC.savedVariables.foodMinutes then
        local recheckMs = math.max(10000, (secsLeft - AC.savedVariables.foodMinutes * 60 - 5) * 1000)
        EVENT_MANAGER:UnregisterForUpdate(TIMER_FOOD)
        EVENT_MANAGER:RegisterForUpdate(TIMER_FOOD, recheckMs, function()
            AC:CheckFood()
        end)
        return
    end

    if IsPlayerBusy() then
        zo_callLater(function() AC:CheckFood() end, 3000)
        return
    end

    local slotId = Shared.FindItemSlot(AC.savedVariables.foodID)
    if slotId then
        CallSecureProtected("UseItem", BAG_BACKPACK, slotId)
    end
end

--------------------------------------------------
-- XP SCROLL
--------------------------------------------------

function AC:CheckXP()
    if not AC.savedVariables.autoXP then return end
    if not AC.savedVariables.xpItemID then return end

    local active = HasActiveBuff(Shared.XP_BUFF_NAMES)
    if not active then
        if not IsPlayerBusy() then
            local slotId = Shared.FindItemSlot(AC.savedVariables.xpItemID)
            if slotId then
                CallSecureProtected("UseItem", BAG_BACKPACK, slotId)
            end
        end
    end

    EVENT_MANAGER:UnregisterForUpdate(TIMER_XP)
    EVENT_MANAGER:RegisterForUpdate(TIMER_XP, 3000, function()
        AC:CheckXP()
    end)
end

--------------------------------------------------
-- WAR TORTE (AP BOOST)
--------------------------------------------------

function AC:CheckAP()
    if not AC.savedVariables.autoAP then return end
    if not AC.savedVariables.apItemID then return end

    local active = HasActiveBuff(Shared.AP_BUFF_NAMES)
    if not active then
        if not IsPlayerBusy() then
            local slotId = Shared.FindItemSlot(AC.savedVariables.apItemID)
            if slotId then
                CallSecureProtected("UseItem", BAG_BACKPACK, slotId)
            end
        end
    end

    EVENT_MANAGER:UnregisterForUpdate(TIMER_AP)
    EVENT_MANAGER:RegisterForUpdate(TIMER_AP, 3000, function()
        AC:CheckAP()
    end)
end

--------------------------------------------------
-- CHECK ALL
--------------------------------------------------

function AC:CheckAll()
    if not AC.ready then return end
    zo_callLater(function()
        AC:CheckFood()
        AC:CheckXP()
        AC:CheckAP()
    end, 8000)
end

--------------------------------------------------
-- EVENT_EFFECT_CHANGED
--------------------------------------------------

function AC:OnEffectChanged(eventCode, changeType, effectSlot, effectName,
    unitTag, beginTime, endTime, stackCount, iconName, buffType,
    effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceUnitType)

    if unitTag ~= "player" then return end
    if not AC.ready then return end

    AC:HUDOnEffect(changeType, effectSlot, effectName, effectType, abilityType, iconName, endTime, beginTime, abilityId)

    if changeType ~= EFFECT_RESULT_FADED then return end

    local lower = (effectName or ""):lower()

    for _, match in ipairs(Shared.XP_BUFF_NAMES) do
        if lower:find(match, 1, true) then
            zo_callLater(function() AC:CheckXP() end, 1500)
            return
        end
    end

    for _, match in ipairs(Shared.AP_BUFF_NAMES) do
        if lower:find(match, 1, true) then
            zo_callLater(function() AC:CheckAP() end, 1500)
            return
        end
    end

    if AC.savedVariables and AC.savedVariables.foodID then
        if Shared.FOOD_BUFF_ABILITY_IDS[abilityId] or abilityType == ABILITY_TYPE_INTERACTIVES then
            zo_callLater(function() AC:ForceCheckFood() end, 1500)
            return
        end
    end
end

--------------------------------------------------
-- LOAD
--------------------------------------------------

local function CopyOldSettings()
    if rawget(_G, SAVED_NAME) ~= nil then return end
    local old = rawget(_G, OLD_SAVED_NAME)
    if type(old) == "table" then
        _G[SAVED_NAME] = LibUser562.DeepCopy(old)
    end
end

local function HadCharacterData()
    local raw = rawget(_G, SAVED_NAME)
    local profile = type(raw) == "table" and raw.Default
    local account = type(profile) == "table" and profile[GetDisplayName()]
    local character = type(account) == "table" and account[GetUnitName("player")]
    return type(character) == "table"
end

--------------------------------------------------
-- PROFILE
--------------------------------------------------

function AC:UsesCharacterSettings()
    return AC.characterVars ~= nil and AC.characterVars.useCharacterSettings == true
end

function AC:LayoutTip()
    if AC:UsesCharacterSettings() then return ME.SAVED_CHARACTER_TIP end
    return ME.SAVED_ACCOUNT_TIP
end

function AC:LoadProfile()
    local character = AC.characterVars
    if character.useCharacterSettings == nil then
        character.useCharacterSettings = AC.hadCharacterData == true
        if character.useCharacterSettings then character.seeded = true end
    end
    if character.useCharacterSettings then
        if not character.seeded then
            for key in pairs(Shared.DEFAULTS) do
                character[key] = AC.accountVars[key]
            end
            character.foodID   = AC.accountVars.foodID
            character.xpItemID = AC.accountVars.xpItemID
            character.apItemID = AC.accountVars.apItemID
            character.seeded = true
        end
        AC.savedVariables = character
    else
        AC.savedVariables = AC.accountVars
    end
end

function AC:SetUseCharacterSettings(value)
    value = value == true
    if AC:UsesCharacterSettings() == value then return end
    AC:EndPreview()
    AC.characterVars.useCharacterSettings = value
    AC:LoadProfile()

    Shared.pending.foodID   = AC.savedVariables.foodID
    Shared.pending.xpItemID = AC.savedVariables.xpItemID
    Shared.pending.apItemID = AC.savedVariables.apItemID

    EVENT_MANAGER:UnregisterForUpdate(TIMER_FOOD)
    EVENT_MANAGER:UnregisterForUpdate(TIMER_XP)
    EVENT_MANAGER:UnregisterForUpdate(TIMER_AP)
    AC:CheckAll()

    AC:ApplyHUDPosition()
    if Shared.AC_HUD.updateScenes then Shared.AC_HUD.updateScenes() end
    AC:HUDRefresh()

    local panel = ME.settingsPanel
    if panel and panel.Refresh then panel:Refresh() end
end

--------------------------------------------------
-- INIT
--------------------------------------------------

function AC:Init()
    CopyOldSettings()

    AC.hadCharacterData = HadCharacterData()

    AC.characterVars = ZO_SavedVars:New(
        SAVED_NAME,
        2,
        nil,
        Shared.DEFAULTS
    )

    AC.accountVars = ZO_SavedVars:NewAccountWide(
        SAVED_NAME,
        2,
        "Account",
        Shared.DEFAULTS
    )

    AC:LoadProfile()

    Shared.ScanBag()

    Shared.pending.foodID   = AC.savedVariables.foodID
    Shared.pending.xpItemID = AC.savedVariables.xpItemID
    Shared.pending.apItemID = AC.savedVariables.apItemID

    pcall(function() AC:HUDInit() end)

    EVENT_MANAGER:RegisterForEvent(
        AC.name,
        EVENT_EFFECT_CHANGED,
        function(...) AC:OnEffectChanged(...) end
    )

    EVENT_MANAGER:AddFilterForEvent(
        AC.name,
        EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_UNIT_TAG, "player"
    )

    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_PLAYER_ACTIVATED, function()
        AC.ready = true
        AC:CheckAll()
        pcall(function() AC:HUDInit() end)
        pcall(function() AC:HUDScan() end)
        EVENT_MANAGER:RegisterForUpdate("AllinOne_AutoConsumeHUDRefresh", 500, function()
            AC:HUDRefresh()
        end)
        if AC.savedVariables.bagScanned then
            AC.savedVariables.bagScanned = false
            Shared.Notify("Bag scanned.")
        end
    end)

    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_PLAYER_REINCARNATED, function()
        if not AC.ready then return end
        zo_callLater(function() AC:CheckAll() end, 3000)
    end)
end

function AC:OnSettingsState(newState)
    if newState == SCENE_HIDDEN then
        if AC.moving then return end
        AC:EndPreview()
    end
end

function AC:GetPreviewControls()
    if Shared.AC_HUD.panel then return { Shared.AC_HUD.panel } end
    return {}
end

function AC:OnReset()
    AC:ResetSettings()
end


--------------------------------------------------
-- RESET
--------------------------------------------------

function AC:ResetSettings()
    if not AC.savedVariables then return end

    AC:EndPreview()

    for key, value in pairs(Shared.DEFAULTS) do
        if type(value) == "table" then
            local copy = {}
            for k, v in pairs(value) do copy[k] = v end
            AC.savedVariables[key] = copy
        else
            AC.savedVariables[key] = value
        end
    end
    AC.savedVariables.foodID   = nil
    AC.savedVariables.xpItemID = nil
    AC.savedVariables.apItemID = nil

    Shared.pending.foodID   = nil
    Shared.pending.xpItemID = nil
    Shared.pending.apItemID = nil

    AC:ApplyHUDPosition()
    if Shared.AC_HUD.updateScenes then Shared.AC_HUD.updateScenes() end
    AC:HUDRefresh()
end

function AC:HUDScan()
    Shared.AC_HUD.active = {}
    if not AC.savedVariables.hudEnabled then return end
    local numBuffs = GetNumBuffs("player")
    for i = 1, numBuffs do
        local buffName, startTime, endTime, buffSlot, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, abilityId = GetUnitBuffInfo("player", i)
        if buffName and buffName ~= "" and endTime and endTime > 0 and effectType ~= BUFF_EFFECT_TYPE_DEBUFF then
            local bType = nil
            if AC.savedVariables.foodID and Shared.AcHudIsFood(abilityId, buffName) then
                bType = "food"
            elseif AC.savedVariables.xpItemID and Shared.AcHudIsXP(buffName) then
                bType = "xp"
            elseif AC.savedVariables.apItemID and Shared.AcHudIsAP(buffName) then
                bType = "ap"
            elseif Shared.AcHudIsDelve(abilityId) then
                bType = "delve"
            end
            if bType then
                Shared.AC_HUD.active[i] = {
                    icon      = iconName,
                    endTime   = endTime,
                    startTime = startTime,
                    buffType  = bType,
                }
            end
        end
    end
end

function AC:HUDOnEffect(changeType, effectSlot, buffName, effectType, abilityType, iconName, endTime, startTime, abilityId)
    if not AC.savedVariables.hudEnabled then return end
    if changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_UPDATED then
        if effectType == BUFF_EFFECT_TYPE_DEBUFF then return end
        local bType = nil
        if AC.savedVariables.foodID and Shared.AcHudIsFood(abilityId, buffName) then
            bType = "food"
        elseif AC.savedVariables.xpItemID and Shared.AcHudIsXP(buffName) then
            bType = "xp"
        elseif AC.savedVariables.apItemID and Shared.AcHudIsAP(buffName) then
            bType = "ap"
        elseif Shared.AcHudIsDelve(abilityId) then
            bType = "delve"
        end
        if bType then
            Shared.AC_HUD.active[effectSlot] = {
                icon      = iconName,
                endTime   = endTime,
                startTime = startTime,
                buffType  = bType,
            }
        end
    elseif changeType == EFFECT_RESULT_FADED then
        Shared.AC_HUD.active[effectSlot] = nil
    end
end

function AC:HUDRefresh()
    if not Shared.AC_HUD.panel then return end

    if not AC.previewing and not AC.savedVariables.hudEnabled then
        Shared.AC_HUD.panel:SetHidden(true)
        return
    end

    AC:HUDScan()

    local now        = GetGameTimeSeconds()
    local iconSize   = AC.savedVariables.hudIconSize
    local horizontal = AC.savedVariables.hudHorizontal

    local entries = {}
    if AC.previewing then
        local icons = AC.previewIcons or {}
        for i = 1, #icons do
            entries[i] = {
                icon      = icons[i],
                endTime   = now + 3600,
                startTime = now,
                buffType  = "preview" .. i,
            }
        end
    else
        local foodEntry, xpEntry, apEntry, delveEntry = nil, nil, nil, nil
        for slot, entry in pairs(Shared.AC_HUD.active) do
            if entry.buffType == "food"  and not foodEntry  then foodEntry  = entry end
            if entry.buffType == "xp"    and not xpEntry    then xpEntry    = entry end
            if entry.buffType == "ap"    and not apEntry    then apEntry    = entry end
            if entry.buffType == "delve" and not delveEntry then delveEntry = entry end
        end

        if foodEntry  then entries[#entries+1] = foodEntry  end
        if xpEntry    then entries[#entries+1] = xpEntry    end
        if apEntry    then entries[#entries+1] = apEntry    end
        if delveEntry then entries[#entries+1] = delveEntry end
    end

    local offset = 0
    for i = 1, 4 do
        local row   = Shared.AC_HUD.rows[i]
        local entry = entries[i]
        if entry then
            local remaining = math.max(0, entry.endTime - now)

            row:ClearAnchors()
            if horizontal then
                row:SetAnchor(TOPLEFT, Shared.AC_HUD.panel, TOPLEFT, offset, 0)
            else
                row:SetAnchor(TOPLEFT, Shared.AC_HUD.panel, TOPLEFT, 0, offset)
            end
            local frameSize = Shared.AcHudSizeRow(row, iconSize)
            row.icon:SetTexture(entry.icon)
            row.icon:SetHidden(false)

            Shared.AcHudUpdateRing(row, entry, now)

            if remaining <= 60 then
                local totalDur = entry.endTime - entry.startTime
                local tr, tg, tb = Shared.GetHUDTimerColor(remaining, totalDur)
                row.timer:SetText(string.format("%ds", math.ceil(remaining)))
                row.timer:SetColor(tr, tg, tb, 1)
                row.timer:SetHidden(false)
            else
                row.timer:SetHidden(true)
            end

            row:SetHidden(false)
            offset = offset + frameSize + Shared.HUD_SIDE_MARGIN
        else
            row.ringActive = false
            row.ringKey    = nil
            row.radial:SetHidden(true)
            row:SetHidden(true)
        end
    end

    if #entries > 0 then
        local frameSize = iconSize + Shared.HUD_FRAME_PAD
        if horizontal then
            Shared.AC_HUD.panel:SetDimensions(offset, frameSize)
        else
            Shared.AC_HUD.panel:SetDimensions(frameSize, offset)
        end
        if Shared.AC_HUD.hadEntries == false then
            Shared.AC_HUD.hadEntries = true
            if Shared.AC_HUD.updateScenes then Shared.AC_HUD.updateScenes() end
        end
        if AC.previewing then
            Shared.AC_HUD.panel:SetHidden(false)
        end
    else
        if Shared.AC_HUD.hadEntries ~= false then
            Shared.AC_HUD.hadEntries = false
        end
        Shared.AC_HUD.panel:SetHidden(true)
    end
end
