local ME = AllinOne
local AutoConsume = {}
ME.AutoConsume = AutoConsume
AutoConsume.featureName = "AutoConsume"
AutoConsume.share = {}
local Shared = AutoConsume.share
AutoConsume.name = ME.name .. "_AutoConsume"
AutoConsume.savedVariables = nil
AutoConsume.ready = false

local AC = AutoConsume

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
}

local REMOVED_KEYS = { "hudEnabled", "hudPosX", "hudPosY", "hudIconSize", "hudHorizontal", "hudStretch" }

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

function Shared.GetItemChatTextByID(itemID)
    if not itemID then return "None" end
    for slotId = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemId(BAG_BACKPACK, slotId) == itemID then
            local link = GetItemLink(BAG_BACKPACK, slotId)
            if type(link) == "string" and link ~= "" then
                return ME:Icon(GetItemLinkIcon(link)) .. link
            end
        end
    end
    return Shared.GetItemNameByID(itemID)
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
    Shared.bagLoaded = true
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

function Shared.EnsureBag()
    if not Shared.bagLoaded then Shared.ScanBag() end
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

    if changeType ~= EFFECT_RESULT_FADED then return end

    local sv = AC.savedVariables
    if not sv then return end
    local wantXP = sv.autoXP and sv.xpItemID
    local wantAP = sv.autoAP and sv.apItemID

    if wantXP or wantAP then
        local lower = (effectName or ""):lower()

        if wantXP then
            for _, match in ipairs(Shared.XP_BUFF_NAMES) do
                if lower:find(match, 1, true) then
                    zo_callLater(function() AC:CheckXP() end, 1500)
                    return
                end
            end
        end

        if wantAP then
            for _, match in ipairs(Shared.AP_BUFF_NAMES) do
                if lower:find(match, 1, true) then
                    zo_callLater(function() AC:CheckAP() end, 1500)
                    return
                end
            end
        end
    end

    if sv.autoFood and sv.foodID then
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
    AC.characterVars.useCharacterSettings = value
    AC:LoadProfile()

    Shared.pending.foodID   = AC.savedVariables.foodID
    Shared.pending.xpItemID = AC.savedVariables.xpItemID
    Shared.pending.apItemID = AC.savedVariables.apItemID

    EVENT_MANAGER:UnregisterForUpdate(TIMER_FOOD)
    EVENT_MANAGER:UnregisterForUpdate(TIMER_XP)
    EVENT_MANAGER:UnregisterForUpdate(TIMER_AP)
    AC:CheckAll()
    AC:UpdateListening()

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

    for i = 1, #REMOVED_KEYS do
        AC.characterVars[REMOVED_KEYS[i]] = nil
        AC.accountVars[REMOVED_KEYS[i]] = nil
    end

    AC:LoadProfile()

    Shared.pending.foodID   = AC.savedVariables.foodID
    Shared.pending.xpItemID = AC.savedVariables.xpItemID
    Shared.pending.apItemID = AC.savedVariables.apItemID

    EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_PLAYER_ACTIVATED, function()
        AC.ready = true
        AC:CheckAll()
        AC:UpdateListening()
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

--------------------------------------------------
-- LISTENING
--------------------------------------------------

function AC:IsWanted()
    local sv = AC.savedVariables
    if not sv then return false end
    return sv.autoFood == true or sv.autoXP == true or sv.autoAP == true
end

function AC:UpdateListening()
    local sv = AC.savedVariables
    if not sv then return end
    local listen = AC:IsWanted()
    if listen ~= (AC.listening == true) then
        AC.listening = listen
        if listen then
            EVENT_MANAGER:RegisterForEvent(AC.name, EVENT_EFFECT_CHANGED, function(...) AC:OnEffectChanged(...) end)
            EVENT_MANAGER:AddFilterForEvent(AC.name, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
        else
            EVENT_MANAGER:UnregisterForEvent(AC.name, EVENT_EFFECT_CHANGED)
        end
    end
    if not sv.autoFood then EVENT_MANAGER:UnregisterForUpdate(TIMER_FOOD) end
    if not sv.autoXP then EVENT_MANAGER:UnregisterForUpdate(TIMER_XP) end
    if not sv.autoAP then EVENT_MANAGER:UnregisterForUpdate(TIMER_AP) end
end

function AC:OnReset()
    AC:ResetSettings()
end


--------------------------------------------------
-- RESET
--------------------------------------------------

function AC:ResetSettings()
    if not AC.savedVariables then return end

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

    EVENT_MANAGER:UnregisterForUpdate(TIMER_FOOD)
    EVENT_MANAGER:UnregisterForUpdate(TIMER_XP)
    EVENT_MANAGER:UnregisterForUpdate(TIMER_AP)
    AC:UpdateListening()
end
