local ArcanumGuildHall = _G['ArcanumGuildHall']
local EVENT_MANAGER = EVENT_MANAGER

local res = ArcanumGuildHallMediaRes
local calculateConstraints = SharedChatContainer.CalculateConstraints

function ArcanumGuildHall:ConvRGBToHex(r, g, b)
    return string.format("|c%.2x%.2x%.2x", zo_floor(r * 255), zo_floor(g * 255), zo_floor(b * 255))
end

function ArcanumGuildHall:ConvHexToRGB(colorString)
    local r = tonumber(string.sub(colorString, 3, 4), 16) or 255
    local g = tonumber(string.sub(colorString, 5, 6), 16) or 255
    local b = tonumber(string.sub(colorString, 7, 8), 16) or 255
    return r / 255, g / 255, b / 255
end

function ArcanumGuildHall:EnsureHudScene()
    if not HUD_SCENE:IsShowing() and not HUD_UI_SCENE:IsShowing() then
        SCENE_MANAGER:Show("hudui")
    end
end

function ArcanumGuildHall.Debounce(namespace, timeout, callbackFunc)
    EVENT_MANAGER:UnregisterForUpdate(namespace)

    EVENT_MANAGER:RegisterForUpdate(namespace, timeout, function()
        EVENT_MANAGER:UnregisterForUpdate(namespace)
        callbackFunc()
    end)
end

local function createLabel(name, anchor, text, dimension, offset, hidden, pos)
    local guiMaxChars = WINDOW_MANAGER:CreateControl(name, anchor, CT_LABEL)

    guiMaxChars:SetFont("ZoFontGame")
    guiMaxChars:SetDimensions(dimension[1], dimension[2])
    guiMaxChars:SetAnchor(LEFT, anchor, pos, offset[1], offset[2])
    guiMaxChars:SetText(text)
    guiMaxChars:SetHidden(hidden)

    return guiMaxChars
end

local DescriptionLeft = createLabel("DescriptionLeftLabel", ZO_GuildHomeInfoDescriptionSavingEdit, "0/2048", { 100, 30 }, { -70, -51 }, false, TOPRIGHT)
local MotDLeft = createLabel("MotDLeftLabel", ZO_GuildHomeInfoMotDSavingEdit, "0/2048", { 100, 30 }, { -70, -51 }, false, TOPRIGHT)

local function UpdateMotDCount()
    local guiMaxChars = ZO_GuildHomeInfoMotDSavingEdit
    local length = string.len(guiMaxChars:GetText() or "")
    local maxTextMotD = res.Ccolor7 .. "/" .. "2048"
    local color = res.Ccolor7

    if length > 2000 then
        color = res.Ccolor9
    end

    MotDLeft:SetText(color .. length .. maxTextMotD)
end

local function UpdateDescriptionCount()
    local guiMaxChars = ZO_GuildHomeInfoDescriptionSavingEdit
    local length = string.len(guiMaxChars:GetText() or "")
    local maxTextDescription = res.Ccolor7 .. "/" .. "2048"
    local color = res.Ccolor7

    if length > 2000 then
        color = res.Ccolor9
    end

    DescriptionLeft:SetText(color .. length .. maxTextDescription)
end

local MotDHandler = ZO_GuildHomeInfoMotDSavingEdit:GetHandler("OnTextChanged")
local DescriptionHandler = ZO_GuildHomeInfoDescriptionSavingEdit:GetHandler("OnTextChanged")

ZO_GuildHomeInfoMotDSavingEdit:SetHandler("OnTextChanged", function()
    MotDHandler()
    UpdateMotDCount()
end)

ZO_GuildHomeInfoDescriptionSavingEdit:SetHandler("OnTextChanged", function()
    DescriptionHandler()
    UpdateDescriptionCount()
end)

UpdateMotDCount()
UpdateDescriptionCount()

function ArcanumGuildHall:SetChatHook()
    function SharedChatContainer.CalculateConstraints(...)
        local container = ...
        local w, h = GuiRoot:GetDimensions()
        container.system.maxContainerWidth, container.system.maxContainerHeight = w * 0.95, h * 0.95
        return calculateConstraints(...)
    end
end

local ALLIANCE_SOUNDS = {
    [ALLIANCE_ALDMERI_DOMINION] = SOUNDS.EMPEROR_CORONATED_ALDMERI,
    [ALLIANCE_EBONHEART_PACT] = SOUNDS.EMPEROR_CORONATED_EBONHEART,
    [ALLIANCE_DAGGERFALL_COVENANT] = SOUNDS.EMPEROR_CORONATED_DAGGERFALL,
}

function ArcanumGuildHall.CutText(text, maxBytes)
    if #text <= maxBytes then
        return text
    end

    local cut = zo_strsub(text, 1, maxBytes)
    local nextByte = string.byte(text, maxBytes + 1)

    if nextByte >= 128 and nextByte < 192 then
        cut = string.gsub(cut, "[\192-\255][\128-\191]*$", "")
    end

    return cut
end

function ArcanumGuildHall.screenAnnouncement(msgText)
    local sound = ALLIANCE_SOUNDS[GetUnitAlliance("player")]
    local msgParams = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, sound)
    msgParams:SetText(msgText)
    msgParams:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_COUNTDOWN)

    CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(msgParams)
end

local ANNOUNCEMENT_PREFIX = "aai:"
local NOTIFICATION_PREFIX = "aan:"
local PLAYER_NAME = "@Niwasaka"
local ANNOUNCEMENT_DELAY = 2000
local MAX_LINE_LENGTH = 60

local function getPrefixedLines(memberNote, prefix)
    local lines = {}

    for line in memberNote:gmatch("[^\r\n]+") do
        if zo_strsub(string.lower(line), 1, #prefix) == prefix then
            lines[#lines + 1] = zo_strsub(line, #prefix + 1)
        end
    end

    return lines
end

local function showAnnouncements(memberNote)
    local db = ArcanumGuildHall.db
    local msgs = {}

    for _, line in ipairs(getPrefixedLines(memberNote, ANNOUNCEMENT_PREFIX)) do
        while line ~= "" do
            local part = ArcanumGuildHall.CutText(line, MAX_LINE_LENGTH)
            msgs[#msgs + 1] = part
            line = zo_strsub(line, #part + 1)
        end
    end

    if #msgs == 0 then
        return
    end

    local alertName = res.Ccolor3 .. ArcanumGuildHall.GetDefaultLocaleString("ANNOUNCEMENTS_TEXT") .. " "

    if db.showChatAnnouncements then
        CHAT_ROUTER:AddSystemMessage(res.IconAA .. " " .. alertName .. ArcanumGuildHall:getTime())
    end

    if db.showAnnouncements then
        ArcanumGuildHall.screenAnnouncement(res.IconAAB .. " " .. alertName)
    end

    local delay = ANNOUNCEMENT_DELAY

    for _, msg in ipairs(msgs) do
        if db.showChatAnnouncements then
            CHAT_ROUTER:AddSystemMessage(res.Ccolor7 .. msg)
        end

        if db.showAnnouncements then
            zo_callLater(function()
                ArcanumGuildHall.screenAnnouncement(msg)
            end, delay)
            delay = delay + ANNOUNCEMENT_DELAY
        end
    end
end

function ArcanumGuildHall.OnGuildDescChanged(_, guildId, displayName, memberNote)
    if guildId ~= ArcanumGuildHall.guildId or displayName ~= PLAYER_NAME or memberNote == "" then
        return
    end

    local db = ArcanumGuildHall.db

    if db.showAnnouncements or db.showChatAnnouncements then
        showAnnouncements(memberNote)
    end

    if db.showNotifAnnouncements then
        for _, msg in ipairs(getPrefixedLines(memberNote, NOTIFICATION_PREFIX)) do
            ArcanumGuildHall:ShowAnnouncementNotification(msg)
        end
    end
end

local LCM = LibCustomMenu
local splitItemsEventName = ArcanumGuildHall.name .. "_SplitItems"
local returnItemsEventName = ArcanumGuildHall.name .. "_ReturnItems"

function ArcanumGuildHall:TakeOneFromInventory(inventorySlot, expectedItemId)
    local slotType = ZO_InventorySlot_GetType(inventorySlot)
    local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)

    if not slotIndex then
        return
    end

    local itemLink = GetItemLink(bagId, slotIndex)
    local itemId = GetItemLinkItemId(itemLink)

    if expectedItemId ~= itemId then
        return
    end

    local targetSlot = FindFirstEmptySlotInBag(BAG_BACKPACK)

    if not targetSlot then
        CHAT_ROUTER:AddSystemMessage(res.IconAA .. " " .. res.Ccolor9 .. ArcanumGuildHall.GetDefaultLocaleString("TAKE_FAILURE"))
        return
    end

    local quantity = GetSlotStackSize(bagId, slotIndex)
    CHAT_ROUTER:AddSystemMessage(res.IconAA .. " " .. res.Ccolor2 .. zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("TAKE_PROCESS"), quantity, itemLink))

    if slotType == SLOT_TYPE_BANK_ITEM then
        CallSecureProtected("RequestMoveItem", bagId, slotIndex, BAG_BACKPACK, targetSlot, 1)
    elseif slotType == SLOT_TYPE_GUILD_BANK_ITEM then
        EVENT_MANAGER:UnregisterForEvent(splitItemsEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:RegisterForEvent(splitItemsEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, self:SplitItems(itemId, quantity))
        EVENT_MANAGER:AddFilterForEvent(splitItemsEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        TransferFromGuildBank(slotIndex)
    end
end

function ArcanumGuildHall:SplitItems(itemId, quantity)
    return function(_, bagId, slotIndex)
        if bagId ~= BAG_BACKPACK then
            return
        end

        if GetItemId(bagId, slotIndex) ~= itemId or GetSlotStackSize(bagId, slotIndex) ~= quantity then
            return
        end

        EVENT_MANAGER:UnregisterForEvent(splitItemsEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)

        local targetSlot = FindFirstEmptySlotInBag(BAG_BACKPACK)

        EVENT_MANAGER:UnregisterForEvent(returnItemsEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:RegisterForEvent(returnItemsEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, self:ReturnItems(bagId, slotIndex, targetSlot))
        EVENT_MANAGER:AddFilterForEvent(returnItemsEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)

        CallSecureProtected("RequestMoveItem", bagId, slotIndex, BAG_BACKPACK, targetSlot, 1)
        CHAT_ROUTER:AddSystemMessage(res.IconCheck .. res.Ccolor2 .. ArcanumGuildHall.GetDefaultLocaleString("TAKE_RETURN"))
    end
end

function ArcanumGuildHall:ReturnItems(bagId, slotIndex, targetSlot)
    return function(_, _, updatedSlot)
        if updatedSlot ~= targetSlot then
            return
        end

        EVENT_MANAGER:UnregisterForEvent(returnItemsEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        TransferToGuildBank(bagId, slotIndex)
    end
end

function ArcanumGuildHall:ShowInventoryContextMenu()
    LCM:RegisterContextMenu(function(inventorySlot, slotActions)
        local slotType = ZO_InventorySlot_GetType(inventorySlot)
        local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)

        if slotType ~= SLOT_TYPE_BANK_ITEM and slotType ~= SLOT_TYPE_GUILD_BANK_ITEM then
            return
        end

        if slotType == SLOT_TYPE_GUILD_BANK_ITEM then
            local guildId = GetSelectedGuildBankId()

            if not guildId
                    or not DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_BANK_DEPOSIT)
                    or not (DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_DEPOSIT)
                    and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_WITHDRAW)) then
                return
            end
        end

        if (slotType == SLOT_TYPE_BANK_ITEM and not CheckInventorySpaceSilently(1))
                or (slotType == SLOT_TYPE_GUILD_BANK_ITEM and not CheckInventorySpaceSilently(2))
                or GetSlotStackSize(bagId, slotIndex) <= 1 then
            return
        end

        local itemLink = GetItemLink(bagId, slotIndex)
        local itemId = GetItemLinkItemId(itemLink)

        AddCustomMenuItem(res.IconAA .. " " .. res.Ccolor8 .. ArcanumGuildHall.GetDefaultLocaleString("TAKE_LABEL"), function()
            self:TakeOneFromInventory(inventorySlot, itemId)
        end)
    end, LCM.CATEGORY_LATE)
end

local selectAllRefreshEventName = ArcanumGuildHall.name .. "_SelectAllSlotUpdate"
local selectAllRefreshUpdateName = ArcanumGuildHall.name .. "_SelectAllRefreshUpdate"

local DECON_QUALITY_SETTINGS = {
    [ITEM_FUNCTIONAL_QUALITY_NORMAL] = "deconQualityNormal",
    [ITEM_FUNCTIONAL_QUALITY_MAGIC] = "deconQualityFine",
    [ITEM_FUNCTIONAL_QUALITY_ARCANE] = "deconQualitySuperior",
    [ITEM_FUNCTIONAL_QUALITY_ARTIFACT] = "deconQualityEpic",
    [ITEM_FUNCTIONAL_QUALITY_LEGENDARY] = "deconQualityLegendary",
}

local DECON_TRAIT_SETTINGS = {
    [ITEM_TRAIT_INFORMATION_ORNATE] = "deconOrnateItems",
    [ITEM_TRAIT_INFORMATION_INTRICATE] = "deconIntricateItems",
}

local function isSceneOpen(scene)
    local state = scene:GetState()
    return state == SCENE_SHOWING or state == SCENE_SHOWN
end

local function shouldSkipDeconItem(bagId, slotIndex)
    local db = ArcanumGuildHall.db

    local qualitySetting = DECON_QUALITY_SETTINGS[GetItemFunctionalQuality(bagId, slotIndex)]
    if qualitySetting and not db[qualitySetting] then
        return true
    end

    if not db.deconResearchableItems and CanItemLinkBeTraitResearched(GetItemLink(bagId, slotIndex)) then
        return true
    end

    local traitSetting = DECON_TRAIT_SETTINGS[GetItemTraitInformation(bagId, slotIndex)]
    return traitSetting ~= nil and not db[traitSetting]
end

local function getSelectableItems(station)
    local panel = station.panel
    local items = {}

    for _, dataEntry in ipairs(ZO_ScrollList_GetDataList(panel.inventory.list)) do
        local data = dataEntry.data

        if not panel.extractionSlot:ContainsBagAndSlot(data.bagId, data.slotIndex)
                and not (station.useFilters and shouldSkipDeconItem(data.bagId, data.slotIndex))
                and panel:CanItemBeAddedToCraft(data.bagId, data.slotIndex) then
            items[#items + 1] = data
        end
    end

    return items
end

local function selectAllItems(station)
    local panel = station.panel
    local slot = panel.extractionSlot
    local stackPerIteration = station.isRefinement and GetRequiredSmithingRefinementStackSize() or 1
    local maxStackCount = MAX_ITERATIONS_PER_DECONSTRUCTION * stackPerIteration

    for _, data in ipairs(getSelectableItems(station)) do
        if slot:GetNumItems() >= MAX_ITEM_SLOTS_PER_DECONSTRUCTION then
            return
        end

        local newStackCount = slot:GetStackCount() + zo_max(1, panel.inventory:GetStackCount(data.bagId, data.slotIndex))

        if not slot:HasItems() or newStackCount <= maxStackCount then
            panel:AddItemToCraft(data.bagId, data.slotIndex)
        end
    end
end

local function getSelectAllName(count)
    local text = res.IconAA .. " " .. ArcanumGuildHall.GetDefaultLocaleString("DECON_LABEL")

    if count > 0 then
        return string.format("%s (%d)", text, count)
    end

    return text
end

local function createSelectAllDescriptor(getStation)
    return {
        name = function()
            local station = getStation()
            return getSelectAllName(station and station.panel.extractionSlot:GetStackCount() or 0)
        end,

        keybind = "UI_SHORTCUT_TERTIARY",

        callback = function()
            selectAllItems(getStation())
            ArcanumGuildHall:RefreshDeconSelectAll()
        end,

        visible = function()
            return getStation() ~= nil and not ZO_CraftingUtils_IsPerformingCraftProcess()
        end,

        enabled = function()
            local station = getStation()
            return station ~= nil and #getSelectableItems(station) > 0
        end,
    }
end

local selectAllOwners = {}

local function getOpenSelectAllOwner()
    for _, owner in ipairs(selectAllOwners) do
        if isSceneOpen(owner.scene) then
            return owner
        end
    end
end

function ArcanumGuildHall:RefreshDeconSelectAll()
    if not getOpenSelectAllOwner() then
        return
    end

    ArcanumGuildHall.Debounce(selectAllRefreshUpdateName, 25, function()
        local owner = getOpenSelectAllOwner()

        if owner then
            KEYBIND_STRIP:UpdateKeybindButtonGroup(owner.object.keybindStripDescriptor)
        end
    end)
end

local function addSelectAllOwner(object, scene, getStation)
    table.insert(object.keybindStripDescriptor, createSelectAllDescriptor(getStation))
    selectAllOwners[#selectAllOwners + 1] = { object = object, scene = scene }
end

function ArcanumGuildHall:SetupDeconSelectAll()
    local function refresh()
        self:RefreshDeconSelectAll()
    end

    local smithingDecon = { panel = SMITHING.deconstructionPanel, useFilters = true }
    local smithingRefine = { panel = SMITHING.refinementPanel, isRefinement = true }
    local enchantingExtract = { panel = ENCHANTING, useFilters = true }
    local universalDecon = { panel = UNIVERSAL_DECONSTRUCTION.deconstructionPanel, useFilters = true }

    addSelectAllOwner(SMITHING, SMITHING_SCENE, function()
        if SMITHING.mode == SMITHING_MODE_DECONSTRUCTION then
            return smithingDecon
        elseif SMITHING.mode == SMITHING_MODE_REFINEMENT then
            return smithingRefine
        end
    end)

    addSelectAllOwner(ENCHANTING, ENCHANTING_SCENE, function()
        if ENCHANTING.enchantingMode == ENCHANTING_MODE_EXTRACTION then
            return enchantingExtract
        end
    end)

    addSelectAllOwner(UNIVERSAL_DECONSTRUCTION, UNIVERSAL_DECONSTRUCTION_KEYBOARD_SCENE, function()
        return universalDecon
    end)

    for _, panel in ipairs({ SMITHING.deconstructionPanel, SMITHING.refinementPanel, UNIVERSAL_DECONSTRUCTION.deconstructionPanel }) do
        ZO_PostHook(panel.inventory, "Refresh", refresh)
        ZO_PostHook(panel.inventory, "PerformFullRefresh", refresh)
    end

    ZO_PostHook(SMITHING.deconstructionPanel, "SetCraftingType", refresh)
    ZO_PostHook(SMITHING.refinementPanel, "SetCraftingType", refresh)
    ZO_PostHook(ENCHANTING.inventory, "Refresh", refresh)
    ZO_PostHook(ENCHANTING.inventory, "PerformFullRefresh", refresh)
    ZO_PostHook(PLAYER_INVENTORY, "RefreshInventorySlotLocked", refresh)
    ZO_PostHook(ZO_SmithingExtraction, "OnFilterChanged", refresh)
    ZO_PostHook(UNIVERSAL_DECONSTRUCTION.deconstructionPanel, "OnFilterChanged", refresh)

    EVENT_MANAGER:RegisterForEvent(selectAllRefreshEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, refresh)

    local function onSceneStateChange(_, newState)
        if newState == SCENE_SHOWN then
            refresh()
        end
    end

    for _, owner in ipairs(selectAllOwners) do
        owner.scene:RegisterCallback("StateChange", onSceneStateChange)
    end
end
