local ADDON_NAME = "ShosCKResearchIcons"
local LCK = LibCharacterKnowledge
local LMAC = LibMultiAccountCollectibles

local RESEARCH_ICON_CHOICES = {
    "Research Anvil & Glass",
    "Magnifying Glass",
    "Reconstruct",
    "Knowledge Book",
    "Star",
    "Exclamation",
    "Diamond",
}

local LEARNABLE_ICON_CHOICES = {
    "Checkmark",
    "Knowledge Book",
    "Star",
    "Exclamation",
    "Plus Sign",
    "Diamond",
}

local ICON_PATHS = {
    ["Research Anvil & Glass"]       = "/esoui/art/crafting/gamepad/gp_crafting_menuicon_research.dds",
    ["Magnifying Glass"]             = "/esoui/art/inventory/gamepad/gp_inventory_trait_not_researched_icon.dds",
    ["Reconstruct"]                  = "/esoui/art/crafting/gamepad/gp_reconstruct_tabicon.dds",
    ["Knowledge Book"]               = "/esoui/art/icons/quest_book_001.dds",
    ["Star"]                         = "/esoui/art/tutorial/ava_rankicon64_general.dds",
    ["Exclamation"]                  = "/esoui/art/miscellaneous/gamepad/gp_icon_new_64.dds",
    ["Checkmark"]                    = "/esoui/art/miscellaneous/check_icon_64.dds",
    ["Plus Sign"]                    = "/esoui/art/buttons/gamepad/gp_plus_large.dds",
    ["Diamond"]                      = "/esoui/art/tutorial/ava_rankicon64_lieutenant.dds",
}

local ICON_INTRICATE = "/esoui/art/inventory/inventory_trait_intricate_icon.dds"
local ICON_ORNATE    = "/esoui/art/inventory/inventory_trait_ornate_icon.dds"

local DEFAULTS = {
    -- Research icon settings
    iconChoice          = "Research Anvil & Glass",
    researchSize        = 30,
    researchOffsetX     = -140,
    colorCurrent        = { r = 0.25, g = 0.90, b = 0.25, a = 1.0 }, -- Green: Current character can research
    colorAlt            = { r = 1.00, g = 0.65, b = 0.00, a = 1.0 }, -- Orange: Another character on account needs research

    -- Learnable motifs/recipes/plans/collectibles settings
    showLearnable       = true,
    learnableIconChoice = "Checkmark",
    learnableSize       = 26,
    learnableOffsetX    = -140,
    colorLearnCurrent   = { r = 0.25, g = 0.90, b = 0.25, a = 1.0 }, -- Green: Current character/account can learn
    colorLearnAlt       = { r = 1.00, g = 0.65, b = 0.00, a = 1.0 }, -- Orange: Another character/account can learn

    -- Intricate & Ornate trait settings
    showIntricate       = true,
    showOrnate          = true,
    traitSize           = 26,
    traitOffsetX        = -140,
    colorIntricate      = { r = 0.00, g = 1.00, b = 1.00, a = 1.0 }, -- Cyan/Blue: Intricate trait
    colorOrnate         = { r = 1.00, g = 1.00, b = 0.00, a = 1.0 }, -- Gold/Yellow: Ornate trait
}

local sv = DEFAULTS
local currentAccount = GetDisplayName()
local currentCharId = GetCurrentCharacterId()
local isLCKReady = false
local tradingHouseHooked = false

local STATE_NONE          = 0
local STATE_CURRENT       = 1
local STATE_ALT           = 2
local STATE_INTRICATE     = 3
local STATE_ORNATE        = 4
local STATE_LEARN_CURRENT = 5
local STATE_LEARN_ALT     = 6

local INTRICATE_TRAITS = {
    [ITEM_TRAIT_TYPE_ARMOR_INTRICATE]   = true,
    [ITEM_TRAIT_TYPE_WEAPON_INTRICATE]  = true,
    [ITEM_TRAIT_TYPE_JEWELRY_INTRICATE] = true,
}

local ORNATE_TRAITS = {
    [ITEM_TRAIT_TYPE_ARMOR_ORNATE]   = true,
    [ITEM_TRAIT_TYPE_WEAPON_ORNATE]  = true,
    [ITEM_TRAIT_TYPE_JEWELRY_ORNATE] = true,
}

-- Read ## AddOnVersion (e.g., 10000) and split into "1.0.0"
local function GetFormattedAddOnVersion()
    local addOnManager = GetAddOnManager()
    for i = 1, addOnManager:GetNumAddOns() do
        local name = addOnManager:GetAddOnInfo(i)
        if name == ADDON_NAME then
            local rawVersion = addOnManager:GetAddOnVersion(i) or 0
            local major = math.floor(rawVersion / 10000)
            local minor = math.floor((rawVersion % 10000) / 100)
            local patch = rawVersion % 100
            return string.format("%d.%d.%d", major, minor, patch)
        end
    end
    return "0.0.0"
end

-- Check if a specific character still needs (and is not currently researching) a trait
local function CharacterNeedsTrait(craftingSkillType, researchLineIndex, traitIndex, charId)
    local _, _, isKnown = LCK.GetSmithingResearchLineTraitInfoForCharacter(craftingSkillType, researchLineIndex, traitIndex, nil, charId)
    if isKnown then
        return false
    end
    local _, remaining = LCK.GetSmithingResearchLineTraitTimesForCharacter(craftingSkillType, researchLineIndex, traitIndex, nil, charId)
    if remaining and remaining > 0 then
        return false
    end
    return true
end

-- Check Style Pages, Runeboxes, and Collectibles across current & other accounts via LibMultiAccountCollectibles
local function GetCollectibleState(collectibleId)
    if LMAC then
        -- nil server & nil account defaults to active server and current account
        if not LMAC.IsCollectibleOwnedByAccount(nil, nil, collectibleId) then
            return STATE_LEARN_CURRENT
        end

        -- Check all other tracked accounts on the current server (results[1] is always current server, accounts[1] is current account)
        local serverList = LMAC.GetServerAndAccountList(true)
        local currentServerEntry = serverList and serverList[1]
        if currentServerEntry and currentServerEntry.accounts then
            for i = 2, #currentServerEntry.accounts do
                local altAccount = currentServerEntry.accounts[i]
                if not LMAC.IsCollectibleOwnedByAccount(currentServerEntry.server, altAccount, collectibleId) then
                    return STATE_LEARN_ALT
                end
            end
        end
    else
        -- Fallback when LibMultiAccountCollectibles is not installed
        if not IsCollectibleUnlocked(collectibleId) then
            return STATE_LEARN_CURRENT
        end
    end

    return STATE_NONE
end

-- Determine icon state (Research, Learnable Motif/Recipe/Plan/Collectible, Intricate, Ornate, or None)
local function GetItemDisplayState(itemLink)
    if not itemLink or itemLink == "" then return STATE_NONE end

    -- Skip companion-only gear
    if GetItemLinkActorCategory(itemLink) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then
        return STATE_NONE
    end

    -- 1. Check Learnable Motifs, Recipes, Furnishing Plans, Scribing Grimoires, Style Pages & Runeboxes
    if sv.showLearnable then
        -- 1a. Style Pages, Runeboxes & Collectible Containers
        if GetItemLinkContainerCollectibleId then
            local collectibleId = GetItemLinkContainerCollectibleId(itemLink)
            if collectibleId and collectibleId > 0 then
                return GetCollectibleState(collectibleId)
            end
        end

        -- 1b. Motifs, Recipes, Furnishing Plans & Scribing Grimoires via LCK
        if isLCKReady then
            local category = LCK.GetItemCategory(itemLink)
            if category and category ~= LCK.ITEM_CATEGORY_NONE then
                if LCK.GetItemKnowledgeForCharacter(itemLink, nil, currentCharId) == LCK.KNOWLEDGE_UNKNOWN then
                    return STATE_LEARN_CURRENT
                end

                local chars = LCK.GetCharacterList(nil)
                if chars then
                    for _, char in ipairs(chars) do
                        if char.account == currentAccount and char.id ~= currentCharId then
                            if LCK.GetItemKnowledgeForCharacter(itemLink, nil, char.id) == LCK.KNOWLEDGE_UNKNOWN then
                                return STATE_LEARN_ALT
                            end
                        end
                    end
                end

                return STATE_NONE
            end
        end
    end

    -- 2. Check Equipment Traits (Intricate, Ornate, or Researchable)
    local traitType = GetItemLinkTraitInfo(itemLink)
    if not traitType or traitType == ITEM_TRAIT_TYPE_NONE then
        return STATE_NONE
    end

    if INTRICATE_TRAITS[traitType] then
        return sv.showIntricate and STATE_INTRICATE or STATE_NONE
    end
    if ORNATE_TRAITS[traitType] then
        return sv.showOrnate and STATE_ORNATE or STATE_NONE
    end

    if not isLCKReady then return STATE_NONE end

    local craftingSkillType, researchLineIndex, traitIndex = LCK.GetSmithingResearchFromItemLink(itemLink)
    if not craftingSkillType or not researchLineIndex or not traitIndex then
        return STATE_NONE
    end

    -- Current character can research
    if CharacterNeedsTrait(craftingSkillType, researchLineIndex, traitIndex, currentCharId) then
        return STATE_CURRENT
    end

    -- Another character on current account needs research
    local chars = LCK.GetCharacterList(nil)
    if chars then
        for _, char in ipairs(chars) do
            if char.account == currentAccount and char.id ~= currentCharId then
                if CharacterNeedsTrait(craftingSkillType, researchLineIndex, traitIndex, char.id) then
                    return STATE_ALT
                end
            end
        end
    end

    return STATE_NONE
end

-- Create or update the icon texture on an inventory / guild store row control
local function UpdateRowIcon(targetControl, itemLink)
    if not targetControl or type(targetControl.GetName) ~= "function" then return end

    local parentRow = targetControl:GetParent()
    local rowControl = (parentRow and parentRow ~= GuiRoot and parentRow ~= TRADING_HOUSE.listContents) and parentRow or targetControl

    local rowName = rowControl:GetName()
    if not rowName or rowName == "" then return end

    -- Skip modal list dialogs (including Smithing "Research Trait from Item" popup)
    if rowName:find("ZO_ListDialog") or rowName:find("SmithingResearchSelect") then
        local existingIcon = _G[rowName .. "ShosCKResearchIcon"]
        if existingIcon then existingIcon:SetHidden(true) end
        return
    end

    local iconName = rowName .. "ShosCKResearchIcon"
    local icon = _G[iconName]

    local state = GetItemDisplayState(itemLink)
    if state == STATE_NONE then
        if icon then icon:SetHidden(true) end
        return
    end

    if not icon then
        icon = WINDOW_MANAGER:CreateControl(iconName, rowControl, CT_TEXTURE)
        icon:SetDrawLayer(DL_OVERLAY)
        icon:SetDrawTier(DT_HIGH)
        icon:SetDrawLevel(100)
    end

    local texturePath, c, size, offsetX
    if state == STATE_CURRENT then
        texturePath = ICON_PATHS[sv.iconChoice] or ICON_PATHS["Research Anvil & Glass"]
        c = sv.colorCurrent
        size = sv.researchSize or 30
        offsetX = sv.researchOffsetX or -140
    elseif state == STATE_ALT then
        texturePath = ICON_PATHS[sv.iconChoice] or ICON_PATHS["Research Anvil & Glass"]
        c = sv.colorAlt
        size = sv.researchSize or 30
        offsetX = sv.researchOffsetX or -140
    elseif state == STATE_LEARN_CURRENT then
        texturePath = ICON_PATHS[sv.learnableIconChoice] or ICON_PATHS["Checkmark"]
        c = sv.colorLearnCurrent
        size = sv.learnableSize or 26
        offsetX = sv.learnableOffsetX or -140
    elseif state == STATE_LEARN_ALT then
        texturePath = ICON_PATHS[sv.learnableIconChoice] or ICON_PATHS["Checkmark"]
        c = sv.colorLearnAlt
        size = sv.learnableSize or 26
        offsetX = sv.learnableOffsetX or -140
    elseif state == STATE_INTRICATE then
        texturePath = ICON_INTRICATE
        c = sv.colorIntricate
        size = sv.traitSize or 26
        offsetX = sv.traitOffsetX or -140
    elseif state == STATE_ORNATE then
        texturePath = ICON_ORNATE
        c = sv.colorOrnate
        size = sv.traitSize or 26
        offsetX = sv.traitOffsetX or -140
    end

    icon:SetDimensions(size, size)
    icon:SetTexture(texturePath)
    icon:ClearAnchors()
    icon:SetAnchor(RIGHT, rowControl, RIGHT, offsetX, 0)

    icon:SetColor(c.r, c.g, c.b, c.a)
    icon:SetAlpha(1)
    icon:SetHidden(false)
end

-- 1. Hook ZO_Inventory_BindSlot
SecurePostHook("ZO_Inventory_BindSlot", function(slotControl, slotType, slotIndex, bagId)
    if not slotControl then return end
    if slotType == SLOT_TYPE_SMITHING_RESEARCH then
        UpdateRowIcon(slotControl, nil)
        return
    end

    local itemLink = nil
    if bagId and slotIndex then
        itemLink = GetItemLink(bagId, slotIndex)
    elseif slotType == SLOT_TYPE_TRADING_HOUSE_POST_ITEM and slotIndex then
        itemLink = GetTradingHouseListingItemLink(slotIndex)
    elseif slotType == SLOT_TYPE_TRADING_HOUSE_ITEM_RESULT and slotIndex then
        itemLink = GetTradingHouseSearchResultItemLink(slotIndex)
    end
    UpdateRowIcon(slotControl, itemLink)
end)

-- 2. Handle Loot, Mail, Store, Buyback, and Guild Store slots
SecurePostHook("ZO_InventorySlot_SetType", function(slotControl, slotType)
    if slotType == SLOT_TYPE_SMITHING_RESEARCH then
        UpdateRowIcon(slotControl, nil)
        return
    end
    if not slotControl or slotControl.bagId then return end

    local itemLink = nil
    if slotType == SLOT_TYPE_TRADING_HOUSE_ITEM_RESULT and slotControl.slotIndex then
        itemLink = GetTradingHouseSearchResultItemLink(slotControl.slotIndex)
    elseif slotControl.lootId then
        itemLink = GetLootItemLink(slotControl.lootId)
    elseif slotControl.itemLink then
        itemLink = slotControl.itemLink
    elseif slotControl.dataEntry and type(slotControl.dataEntry.data) == "table" then
        local d = slotControl.dataEntry.data
        if d.slotIndex and slotType == SLOT_TYPE_TRADING_HOUSE_ITEM_RESULT then
            itemLink = GetTradingHouseSearchResultItemLink(d.slotIndex)
        elseif d.lootId then
            itemLink = GetLootItemLink(d.lootId)
        elseif d.itemLink then
            itemLink = d.itemLink
        end
    end
    if itemLink then
        UpdateRowIcon(slotControl, itemLink)
    end
end)

-- 3. Hook Guild Store / Trader search result rows directly
local function HookTradingHouse()
    if tradingHouseHooked or not TRADING_HOUSE then return end
    if TRADING_HOUSE.SetupSearchResult then
        tradingHouseHooked = true
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_OPEN_TRADING_HOUSE)
        SecurePostHook(TRADING_HOUSE, "SetupSearchResult", function(_, rowControl, data)
            local link = data and data.slotIndex and GetTradingHouseSearchResultItemLink(data.slotIndex)
            UpdateRowIcon(rowControl, link)
        end)
    end
end

-- Refresh visible inventory/bank/crafting/guild store scroll lists live
local function RefreshVisibleInventoryLists()
    if PLAYER_INVENTORY and PLAYER_INVENTORY.inventories then
        for _, inv in pairs(PLAYER_INVENTORY.inventories) do
            if inv.list and not inv.list:IsHidden() then
                ZO_ScrollList_RefreshVisible(inv.list)
            end
        end
    end
    if SMITHING then
        local deconList = SMITHING.deconstructionPanel and SMITHING.deconstructionPanel.inventory and SMITHING.deconstructionPanel.inventory.list
        if deconList and not deconList:IsHidden() then ZO_ScrollList_RefreshVisible(deconList) end
        local impList = SMITHING.improvementPanel and SMITHING.improvementPanel.inventory and SMITHING.improvementPanel.inventory.list
        if impList and not impList:IsHidden() then ZO_ScrollList_RefreshVisible(impList) end
    end
    if UNIVERSAL_DECONSTRUCTION then
        local uList = UNIVERSAL_DECONSTRUCTION.deconstructionPanel and UNIVERSAL_DECONSTRUCTION.deconstructionPanel.inventory and UNIVERSAL_DECONSTRUCTION.deconstructionPanel.inventory.list
        if uList and not uList:IsHidden() then ZO_ScrollList_RefreshVisible(uList) end
    end
    if TRADING_HOUSE and TRADING_HOUSE.list and not TRADING_HOUSE.list:IsHidden() then
        ZO_ScrollList_RefreshVisible(TRADING_HOUSE.list)
    end
end

local function BuildIconChoices(choiceList)
    local displayChoices = {}
    for i, name in ipairs(choiceList) do
        local path = ICON_PATHS[name]
        if path then
            displayChoices[i] = string.format("%s  %s", zo_iconFormat(path, 22, 22), name)
        else
            displayChoices[i] = name
        end
    end
    return displayChoices
end

local function SetSinglePreview(refName, texturePath, size, color)
    local control = _G[refName]
    if control and control.texture then
        if texturePath then
            control.texture:SetTexture(texturePath)
        end
        if size then
            control.texture:SetDimensions(size, size)
        end
        if color then
            control.texture:SetColor(color.r, color.g, color.b, color.a or 1)
        end
    end
end

-- Hooks the dropdown's popup menu items so hovering/scrolling previews the icon live
local function HookDropdownHover(dropdownRef, previewRef, getSavedChoiceFn)
    local dropdownControl = _G[dropdownRef]
    if not dropdownControl or not dropdownControl.dropdown then return end

    local comboBox = dropdownControl.dropdown
    local origShowDropdown = comboBox.ShowDropdown
    comboBox.ShowDropdown = function(self, ...)
        origShowDropdown(self, ...)
        local menu = ZO_Menu
        if menu and menu.items then
            for _, menuItem in ipairs(menu.items) do
                local itemControl = menuItem.item
                if itemControl and not itemControl._shoPreviewHooked then
                    itemControl._shoPreviewHooked = true
                    ZO_PreHookHandler(itemControl, "OnMouseEnter", function()
                        local entryData = itemControl.m_data
                        local choiceKey = entryData and entryData.value
                        if choiceKey and ICON_PATHS[choiceKey] then
                            SetSinglePreview(previewRef, ICON_PATHS[choiceKey])
                        end
                    end)
                end
            end
        end
    end

    -- Revert preview to the actual saved choice if the menu closes without selecting
    ZO_PreHook(comboBox, "HideDropdown", function()
        local savedChoice = getSavedChoiceFn()
        if savedChoice and ICON_PATHS[savedChoice] then
            SetSinglePreview(previewRef, ICON_PATHS[savedChoice])
        end
    end)
end

-- LibAddonMenu-2.0 Settings Panel
local function InitSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Sho's CKResearch Icons",
        displayName = "|c2046e5Sho's CKResearch Icons|r",
        author = "|c2046e5sshogrin|r",
        version = GetFormattedAddOnVersion(),
    }
    LAM:RegisterAddonPanel(ADDON_NAME .. "Options", panelData)

    local optionsData = {
        {
            type = "header",
            name = "Trait Research Icons",
        },
        {
            type = "texture",
            image = ICON_PATHS[sv.iconChoice] or ICON_PATHS["Research Anvil & Glass"],
            imageWidth = sv.researchSize or 28,
            imageHeight = sv.researchSize or 28,
            color = sv.colorCurrent,
            tooltip = "Research Icon Preview",
            width = "half",
            reference = "ShoCKResearch_ResearchPreview",
        },
        {
            type = "dropdown",
            name = "",
            tooltip = "Choose which icon to display on researchable gear.",
            choices = BuildIconChoices(RESEARCH_ICON_CHOICES),
            choicesValues = RESEARCH_ICON_CHOICES,
            width = "half",
            reference = "ShoCKResearch_ResearchDropdown",
            getFunc = function() return sv.iconChoice end,
            setFunc = function(val)
                sv.iconChoice = val
                SetSinglePreview("ShoCKResearch_ResearchPreview", ICON_PATHS[val])
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "slider",
            name = "Research Icon Size",
            tooltip = "Adjust the width and height of the trait research icon.",
            min = 16,
            max = 42,
            step = 1,
            getFunc = function() return sv.researchSize end,
            setFunc = function(val)
                sv.researchSize = val
                SetSinglePreview("ShoCKResearch_ResearchPreview", nil, val)
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "slider",
            name = "Research Horizontal Position (X Offset)",
            tooltip = "Move the trait research icon left (negative) or right (positive).",
            min = -350,
            max = 0,
            step = 1,
            getFunc = function() return sv.researchOffsetX end,
            setFunc = function(val)
                sv.researchOffsetX = val
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "colorpicker",
            name = "Current Character Researchable Color",
            getFunc = function() return sv.colorCurrent.r, sv.colorCurrent.g, sv.colorCurrent.b, sv.colorCurrent.a end,
            setFunc = function(r, g, b, a)
                sv.colorCurrent = { r = r, g = g, b = b, a = a }
                SetSinglePreview("ShoCKResearch_ResearchPreview", nil, nil, sv.colorCurrent)
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "colorpicker",
            name = "Other Character Needs Research Color",
            getFunc = function() return sv.colorAlt.r, sv.colorAlt.g, sv.colorAlt.b, sv.colorAlt.a end,
            setFunc = function(r, g, b, a)
                sv.colorAlt = { r = r, g = g, b = b, a = a }
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "header",
            name = "Motifs, Recipes, Plans & Collectibles",
        },
        {
            type = "checkbox",
            name = "Show Learnable Item Icons",
            tooltip = "Show an icon for unlearned motifs, recipes, furnishing plans, grimoires, style pages, and runeboxes.",
            getFunc = function() return sv.showLearnable end,
            setFunc = function(val)
                sv.showLearnable = val
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "texture",
            image = ICON_PATHS[sv.learnableIconChoice] or ICON_PATHS["Checkmark"],
            imageWidth = sv.learnableSize or 28,
            imageHeight = sv.learnableSize or 28,
            color = sv.colorLearnCurrent,
            tooltip = "Learnable Icon Preview",
            width = "half",
            reference = "ShoCKResearch_LearnablePreview",
        },
        {
            type = "dropdown",
            name = "",
            tooltip = "Choose which icon to display on learnable motifs, recipes, plans, and collectibles.",
            choices = BuildIconChoices(LEARNABLE_ICON_CHOICES),
            choicesValues = LEARNABLE_ICON_CHOICES,
            disabled = function() return not sv.showLearnable end,
            width = "half",
            reference = "ShoCKResearch_LearnableDropdown",
            getFunc = function() return sv.learnableIconChoice end,
            setFunc = function(val)
                sv.learnableIconChoice = val
                SetSinglePreview("ShoCKResearch_LearnablePreview", ICON_PATHS[val])
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "slider",
            name = "Learnable Icon Size",
            tooltip = "Adjust the width and height of the motif/recipe/plan/collectible icon.",
            min = 16,
            max = 42,
            step = 1,
            disabled = function() return not sv.showLearnable end,
            getFunc = function() return sv.learnableSize end,
            setFunc = function(val)
                sv.learnableSize = val
                SetSinglePreview("ShoCKResearch_LearnablePreview", nil, val)
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "slider",
            name = "Learnable Horizontal Position (X Offset)",
            tooltip = "Move the motif/recipe/plan/collectible icon left (negative) or right (positive).",
            min = -350,
            max = 0,
            step = 1,
            disabled = function() return not sv.showLearnable end,
            getFunc = function() return sv.learnableOffsetX end,
            setFunc = function(val)
                sv.learnableOffsetX = val
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "colorpicker",
            name = "Current Character / Account Can Learn Color",
            disabled = function() return not sv.showLearnable end,
            getFunc = function() return sv.colorLearnCurrent.r, sv.colorLearnCurrent.g, sv.colorLearnCurrent.b, sv.colorLearnCurrent.a end,
            setFunc = function(r, g, b, a)
                sv.colorLearnCurrent = { r = r, g = g, b = b, a = a }
                SetSinglePreview("ShoCKResearch_LearnablePreview", nil, nil, sv.colorLearnCurrent)
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "colorpicker",
            name = "Other Character / Account Can Learn Color",
            disabled = function() return not sv.showLearnable end,
            getFunc = function() return sv.colorLearnAlt.r, sv.colorLearnAlt.g, sv.colorLearnAlt.b, sv.colorLearnAlt.a end,
            setFunc = function(r, g, b, a)
                sv.colorLearnAlt = { r = r, g = g, b = b, a = a }
                RefreshVisibleInventoryLists()
            end,
        },
            {
                type = "header",
                name = "Intricate & Ornate Traits",
            },
            {
                type = "slider",
                name = "Intricate / Ornate Icon Size",
                tooltip = "Adjust the width and height of Intricate and Ornate icons.",
                min = 16,
                max = 42,
                step = 1,
                disabled = function() return not sv.showIntricate and not sv.showOrnate end,
                getFunc = function() return sv.traitSize end,
                setFunc = function(val)
                    sv.traitSize = val
                    RefreshVisibleInventoryLists()
                end,
            },
        {
            type = "slider",
            name = "Intricate / Ornate Horizontal Position (X Offset)",
            tooltip = "Move Intricate and Ornate icons left (negative) or right (positive).",
            min = -350,
            max = 0,
            step = 1,
            disabled = function() return not sv.showIntricate and not sv.showOrnate end,
            getFunc = function() return sv.traitOffsetX end,
            setFunc = function(val)
                sv.traitOffsetX = val
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "checkbox",
            name = "Show Intricate Trait Icon",
            getFunc = function() return sv.showIntricate end,
            setFunc = function(val)
                sv.showIntricate = val
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "colorpicker",
            name = "Intricate Trait Color",
            disabled = function() return not sv.showIntricate end,
            getFunc = function() return sv.colorIntricate.r, sv.colorIntricate.g, sv.colorIntricate.b, sv.colorIntricate.a end,
            setFunc = function(r, g, b, a)
                sv.colorIntricate = { r = r, g = g, b = b, a = a }
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "checkbox",
            name = "Show Ornate Trait Icon",
            getFunc = function() return sv.showOrnate end,
            setFunc = function(val)
                sv.showOrnate = val
                RefreshVisibleInventoryLists()
            end,
        },
        {
            type = "colorpicker",
            name = "Ornate Trait Color",
            disabled = function() return not sv.showOrnate end,
            getFunc = function() return sv.colorOrnate.r, sv.colorOrnate.g, sv.colorOrnate.b, sv.colorOrnate.a end,
            setFunc = function(r, g, b, a)
                sv.colorOrnate = { r = r, g = g, b = b, a = a }
                RefreshVisibleInventoryLists()
            end,
        },
    }
    LAM:RegisterOptionControls(ADDON_NAME .. "Options", optionsData)
end

local function CollapseDropdownLabel(dropdownRef)
    local control = _G[dropdownRef]
    if not control then return end

    if control.label then
        control.label:SetText("")
        control.label:SetHeight(0)
        control.label:SetHidden(true)
    end

    if control.combobox then
        control.combobox:ClearAnchors()
        control.combobox:SetAnchor(TOPRIGHT, control, TOPRIGHT, 0, 0)
        control:SetHeight(control.combobox:GetHeight())
    end

    if control.UpdateValue then
        control:UpdateValue()
    end
end

local function OnPanelControlsCreated(createdPanel)
    if createdPanel ~= _G[ADDON_NAME .. "Options"] then return end
    CALLBACK_MANAGER:UnregisterCallback("LAM-PanelControlsCreated", OnPanelControlsCreated)

    CollapseDropdownLabel("ShoCKResearch_ResearchDropdown")
    HookDropdownHover("ShoCKResearch_ResearchDropdown", "ShoCKResearch_ResearchPreview", function() return sv.iconChoice end)

    CollapseDropdownLabel("ShoCKResearch_LearnableDropdown")
    HookDropdownHover("ShoCKResearch_LearnableDropdown", "ShoCKResearch_LearnablePreview", function() return sv.learnableIconChoice end)
end

-- Inside your existing InitSettings() function:
-- CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", OnPanelControlsCreated)

LCK.RegisterForCallback(ADDON_NAME, LCK.EVENT_INITIALIZED, function()
    isLCKReady = true
    RefreshVisibleInventoryLists()
end)

LCK.RegisterForCallback(ADDON_NAME, LCK.EVENT_UPDATE_REFRESH, function()
    if isLCKReady then
        RefreshVisibleInventoryLists()
    end
end)

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    if ZO_SavedVars then
        sv = ZO_SavedVars:NewAccountWide("ShosCKResearchIconsVars", 3, nil, DEFAULTS)
    end

    HookTradingHouse()
    if not tradingHouseHooked then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_OPEN_TRADING_HOUSE, HookTradingHouse)
    end

    InitSettings()
end)

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_OPEN_TRADING_HOUSE, HookTradingHouse)

--[[ Diagnostic slash command (kept commented out for release)
SLASH_COMMANDS["/cktest"] = function()
    local foundCurrent, foundAlt, foundLearnCur, foundLearnAlt, foundInt, foundOrn = 0, 0, 0, 0, 0, 0
    local bags = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
    for _, bagId in ipairs(bags) do
        for slotIndex = 0, GetBagSize(bagId) - 1 do
            local link = GetItemLink(bagId, slotIndex)
            local state = GetItemDisplayState(link)
            if state == STATE_CURRENT then foundCurrent = foundCurrent + 1
            elseif state == STATE_ALT then foundAlt = foundAlt + 1
            elseif state == STATE_LEARN_CURRENT then foundLearnCur = foundLearnCur + 1
            elseif state == STATE_LEARN_ALT then foundLearnAlt = foundLearnAlt + 1
            elseif state == STATE_INTRICATE then foundInt = foundInt + 1
            elseif state == STATE_ORNATE then foundOrn = foundOrn + 1
            end
        end
    end
    d(string.format("[CKIcons] Research: %d/%d | Learn: %d/%d | Int: %d | Orn: %d",
        foundCurrent, foundAlt, foundLearnCur, foundLearnAlt, foundInt, foundOrn))
end
--]]
