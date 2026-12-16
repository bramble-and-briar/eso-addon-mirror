--[[
    Bilingual item names in item lists.

    Keyboard (inventory, banks, crafting stations, stores, quickslots, companion
    equipment): the row name label keeps a single line, and a second, smaller
    line with the other language is added below it. Both lines are truncated
    with an ellipsis. Rows are pooled and reused, so every setup restores the
    original layout first.

    Gamepad (every parametric list with bag slot items): a smaller second label
    is added below the entry label and included in the entry height.

    Lists sort by the English name when English is the primary (top) name.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE

local ItemListNames = RuESO:NewModule("itemListNames", {
    options = { OPTION.ITEM_NAMES_LIST },
    requiresDatabase = true,
})

local PRIMARY_FONT = "$(BOLD_FONT)|$(KB_18)|soft-shadow-thin"
local SECONDARY_FONT = "$(BOLD_FONT)|$(KB_14)|soft-shadow-thin"
local LINE_OFFSET_Y = -8

local function GetOriginalLayout(nameLabel)
    local layout = nameLabel.ruesoOriginalLayout
    if not layout then
        local isValid, point, relativeTo, relativePoint, offsetX, offsetY = nameLabel:GetAnchor(0)
        if not isValid then
            return nil
        end
        layout = {
            font = nameLabel:GetFont(),
            anchor = { point, relativeTo, relativePoint, offsetX, offsetY },
        }
        nameLabel.ruesoOriginalLayout = layout
    end
    return layout
end

local function GetSecondaryLabel(rowControl, nameLabel)
    local label = rowControl.ruesoSecondaryName
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, rowControl, CT_LABEL)
        label:SetFont(SECONDARY_FONT)
        -- Standard game text color (the same as stat names in the character sheet).
        label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(1)
        label:SetAnchor(TOPLEFT, nameLabel, BOTTOMLEFT, 0, 0)
        rowControl.ruesoSecondaryName = label
    end
    label:SetWidth(nameLabel:GetWidth())
    return label
end

-- Rows are pooled: a row laid out in two lines may be reused for any item.
-- Layout changes are tracked with a flag, so untouched rows cost nothing.
local function RestoreLayout(rowControl, nameLabel)
    if not nameLabel.ruesoTwoLine then
        return
    end
    local layout = nameLabel.ruesoOriginalLayout
    nameLabel:SetFont(layout.font)
    nameLabel:SetMaxLineCount(2)
    nameLabel:ClearAnchors()
    local anchor = layout.anchor
    nameLabel:SetAnchor(anchor[1], anchor[2], anchor[3], anchor[4], anchor[5])
    if rowControl.ruesoSecondaryName then
        rowControl.ruesoSecondaryName:SetHidden(true)
    end
    nameLabel.ruesoTwoLine = false
end

local function ApplyTwoLineLayout(rowControl, nameLabel, layout, primary, secondary)
    nameLabel:SetText(primary)
    if not nameLabel.ruesoTwoLine then
        nameLabel:SetFont(PRIMARY_FONT)
        nameLabel:SetMaxLineCount(1)
        nameLabel:ClearAnchors()
        local anchor = layout.anchor
        nameLabel:SetAnchor(anchor[1], anchor[2], anchor[3], anchor[4], anchor[5] + LINE_OFFSET_Y)
        nameLabel.ruesoTwoLine = true
    end

    local label = GetSecondaryLabel(rowControl, nameLabel)
    label:SetText(secondary)
    label:SetHidden(false)
end

-- Store and buyback rows carry no bag slot; their slot type (set by the game
-- before the row is filled) tells how to resolve the link from the index.
local LINK_BY_SLOT_TYPE = {
    [SLOT_TYPE_STORE_BUY] = GetStoreItemLink,
    [SLOT_TYPE_STORE_BUYBACK] = GetBuybackItemLink,
}

-- Item link behind list data: bag slots resolve directly, other lists (store,
-- buyback) store the link in ruesoItemLink before setup and sorting, or it is
-- derived from the row's slot type. Provisioner recipe entries (gamepad
-- cooking and furnishing lists) resolve to the recipe result; their label is
-- the recipe name, which IsPlainItemName checks against the result name.
local function GetDataLink(data, rowControl)
    if type(data) ~= "table" then
        return nil
    end
    if data.ruesoItemLink then
        return data.ruesoItemLink
    end
    if data.bagId and data.slotIndex then
        return GetItemLink(data.bagId, data.slotIndex)
    end
    if data.recipeListIndex and data.recipeIndex then
        data.ruesoItemLink = GetRecipeResultItemLink(data.recipeListIndex, data.recipeIndex)
        return data.ruesoItemLink
    end
    -- Loot window entries (loot_shared.lua): keyboard data keeps the loot type
    -- in itemType, gamepad entries in lootType. Only plain items are resolved;
    -- quest items, collectibles, leads and tribute cards are left alone.
    if data.lootId then
        if (data.lootType or data.itemType) ~= LOOT_TYPE_ITEM or data.isQuest then
            return nil
        end
        data.ruesoItemLink = GetLootItemLink(data.lootId)
        return data.ruesoItemLink
    end
    -- Gamepad store and buyback entries carry a ready link next to their index.
    -- Other lists may hold a related item link (a recipe result), so the index
    -- is required as well.
    if data.slotIndex and type(data.itemLink) == "string" and data.itemLink ~= "" then
        return data.itemLink
    end
    local getLink = rowControl and rowControl.slotType and LINK_BY_SLOT_TYPE[rowControl.slotType]
    if getLink and data.slotIndex then
        data.ruesoItemLink = getLink(data.slotIndex)
        return data.ruesoItemLink
    end
    return nil
end

local function UpdateRow(rowControl, slotData)
    local nameLabel = rowControl:GetNamedChild("Name")
    if not nameLabel then
        return
    end
    -- The row may be updated twice during one setup (status icons hook and the
    -- window's own setup hook): recover the game's text if ours is still there.
    if nameLabel.ruesoAppliedText and nameLabel:GetText() == nameLabel.ruesoAppliedText then
        nameLabel:SetText(nameLabel.ruesoSourceText)
    end
    nameLabel.ruesoAppliedText = nil
    -- Always reset first, even for rows that get no translation.
    RestoreLayout(rowControl, nameLabel)

    local mode = RuESO:GetOption(OPTION.ITEM_NAMES_LIST)
    if mode == MODE.RU then
        return
    end
    local link = GetDataLink(slotData, rowControl)
    if not link or link == "" then
        return
    end
    local layout = GetOriginalLayout(nameLabel)
    if not layout then
        return
    end
    local english = RuESO.modules.items.GetEnglishName(link)
    if not english then
        return
    end
    local russian = nameLabel:GetText()
    -- Same name in both languages: nothing to add.
    if english == russian then
        return
    end

    if mode == MODE.EN then
        nameLabel:SetText(english)
    elseif mode == MODE.RUEN then
        ApplyTwoLineLayout(rowControl, nameLabel, layout, russian, english)
    elseif mode == MODE.ENRU then
        ApplyTwoLineLayout(rowControl, nameLabel, layout, english, russian)
    end
    nameLabel.ruesoSourceText = russian
    nameLabel.ruesoAppliedText = nameLabel:GetText()
end

---------------------------------------------------------------------------
-- Sorting
---------------------------------------------------------------------------

-- Sort keys that hold an item name: keyboard lists use "name", gamepad
-- crafting lists use the entry "text". Each gets an extra key holding the
-- English name, with the same ordering rules.
local ENGLISH_SORT_KEYS = {
    name = "ruesoEnglishName",
    text = "ruesoEnglishText",
}
-- Field that remembers which Russian name the English one was built for.
local ENGLISH_SOURCE_KEYS = {
    name = "ruesoEnglishNameSource",
    text = "ruesoEnglishTextSource",
}

-- English becomes the primary (top) name in these modes, so lists sort by it.
local function SortsByEnglish()
    local mode = RuESO:GetOption(OPTION.ITEM_NAMES_LIST)
    return mode == MODE.EN or mode == MODE.ENRU
end

-- Fills the English sort name on demand. The Russian name is stored alongside
-- to detect slot data reused for a different item.
local function FillEnglishSortName(entry, nameKey)
    local russian = entry[nameKey]
    local sourceKey = ENGLISH_SOURCE_KEYS[nameKey]
    if entry[sourceKey] ~= russian then
        local link = GetDataLink(entry)
        local english = link and RuESO.modules.items.GetEnglishName(link)
        entry[ENGLISH_SORT_KEYS[nameKey]] = english or russian
        entry[sourceKey] = russian
    end
end

-- Item lists keep their own (often file-local) sort key tables, so name
-- comparisons are redirected in ZO_TableOrderingFunction, only while one of
-- the game's item lists is sorting (SORT_SCOPES). Other add-ons keep their order.
local sortScopeDepth = 0
-- Read once when the outermost scope starts: the ordering function runs for
-- every comparison (tens of thousands per sort), so in Russian-first modes it
-- must exit on a single upvalue check.
local sortByEnglish = false

local function EnterSortScope()
    if sortScopeDepth == 0 then
        sortByEnglish = SortsByEnglish()
    end
    sortScopeDepth = sortScopeDepth + 1
end

local function LeaveSortScope()
    sortScopeDepth = sortScopeDepth - 1
end

-- Whether list data refers to an item (bag slot, store/buyback entry).
local function HasItemSource(entry)
    return entry.bagId ~= nil or entry.ruesoItemLink ~= nil
        or (entry.slotIndex ~= nil and entry.itemLink ~= nil)
end

local function IsItemSortCall(entry1, entry2, sortKey, sortKeys)
    return ENGLISH_SORT_KEYS[sortKey] ~= nil
        and type(sortKeys) == "table" and sortKeys[sortKey] ~= nil
        and type(entry1) == "table" and type(entry2) == "table"
        and (HasItemSource(entry1) or HasItemSource(entry2))
end

-- English key definitions, one per "name" definition. Some lists (the store)
-- copy their sort key table on every comparison, so the definition is reused
-- instead of being copied again each time.
local englishKeyDefinitions = setmetatable({}, { __mode = "k" })

local function GetEnglishKeyDefinition(nameDefinition)
    local definition = englishKeyDefinitions[nameDefinition]
    if not definition then
        definition = ZO_ShallowTableCopy(nameDefinition)
        englishKeyDefinitions[nameDefinition] = definition
    end
    return definition
end

local function InstallSortHook()
    -- The function recurses through the global name for tiebreakers, so "name"
    -- used as a tiebreaker (price, quality, ...) is redirected as well.
    Hooks.WrapGlobal("ZO_TableOrderingFunction", function(original, entry1, entry2, sortKey, sortKeys, sortOrder, ...)
        if sortByEnglish and sortScopeDepth > 0 and IsItemSortCall(entry1, entry2, sortKey, sortKeys) then
            local englishKey = ENGLISH_SORT_KEYS[sortKey]
            if not sortKeys[englishKey] then
                sortKeys[englishKey] = GetEnglishKeyDefinition(sortKeys[sortKey])
            end
            FillEnglishSortName(entry1, sortKey)
            FillEnglishSortName(entry2, sortKey)
            sortKey = englishKey
        end
        return original(entry1, entry2, sortKey, sortKeys, sortOrder, ...)
    end)

    -- Methods that sort the game's item lists. Each is wrapped so that the
    -- ordering function above knows it is sorting one of them.
    local SORT_SCOPES = {
        -- Keyboard
        { ZO_InventoryManager, "ApplySort" },
        { ZO_Quickslot_Keyboard, "SortData" },
        { ZO_CompanionEquipment_Keyboard, "SortData" },
        -- Sorts on its own after each item change, without SortData.
        { ZO_CompanionEquipment_Keyboard, "UpdateList" },
        { ZO_CraftingInventory, "SortData" },
        { ZO_Repair, "ApplySort" },
        { BUY_BACK_WINDOW, "ApplySort" },
        { STORE_WINDOW, "SortData" },
        -- Gamepad
        { ZO_GamepadInventoryList, "GenerateSlotTable" },
        { ZO_GamepadInventory, "RefreshActiveItemList" },
        { ZO_GamepadCraftingInventory, "AddFilteredDataToList" },
        { ZO_CompanionEquipment_Gamepad, "RefreshItemList" },
        { ZO_GamepadStoreList, "UpdateList" },
    }
    for _, scope in ipairs(SORT_SCOPES) do
        local target, methodName = scope[1], scope[2]
        if target then
            Hooks.Around(target, methodName, EnterSortScope, LeaveSortScope)
        end
    end
    -- Gamepad store lists copy ZO_GamepadStoreList.UpdateList into their own
    -- fields when they are created (at UI load, before this add-on).
    for _, component in pairs(STORE_WINDOW_GAMEPAD.components) do
        Hooks.Around(component.list, "UpdateList", EnterSortScope, LeaveSortScope)
        Hooks.Around(component.list, "RefreshList", EnterSortScope, LeaveSortScope)
    end
end

---------------------------------------------------------------------------
-- Store windows
---------------------------------------------------------------------------

-- Stores the item link in every entry of a list (data only has a store or
-- buyback index, not a bag slot).
local function AnnotateList(list, getLink)
    for _, entry in ipairs(ZO_ScrollList_GetDataList(list)) do
        local data = entry.data
        if data and data.slotIndex then
            data.ruesoItemLink = getLink(data.slotIndex)
        end
    end
end

-- Sets the link before setup and sorting; refreshes the row after setup when
-- the window does not call ZO_UpdateStatusControlIcons itself.
local function HookListWindow(target, setupMethod, sortMethod, getLink, updateAfterSetup)
    if not target then
        return
    end
    Hooks.Wrap(target, setupMethod, function(original, window, control, data, ...)
        if getLink and data and data.slotIndex then
            data.ruesoItemLink = getLink(data.slotIndex)
        end
        original(window, control, data, ...)
        if updateAfterSetup then
            UpdateRow(control, data)
        end
    end)
    if getLink and sortMethod then
        Hooks.Wrap(target, sortMethod, function(original, window, ...)
            if window.list then
                AnnotateList(window.list, getLink)
            end
            return original(window, ...)
        end)
    end
end

local function InstallStoreHooks()
    -- Buy tab: calls ZO_UpdateStatusControlIcons during setup, but the row is
    -- also updated after setup in case that path is bypassed.
    HookListWindow(STORE_WINDOW, "SetUpBuySlot", "SortData", GetStoreItemLink, true)
    -- Buyback tab: a file-local class, hooked on its instance.
    HookListWindow(BUY_BACK_WINDOW, "SetupBuyBackSlot", "ApplySort", GetBuybackItemLink, true)
    -- Repair tab: bag slot data, only the row setup is needed.
    HookListWindow(ZO_Repair, "SetupRepairItem", nil, nil, true)
    -- Keyboard loot window: the list calls self:SetUpLootItem through a
    -- closure, so the method is looked up on every row setup.
    HookListWindow(LOOT_WINDOW, "SetUpLootItem", nil, nil, true)
end

---------------------------------------------------------------------------
-- Gamepad
---------------------------------------------------------------------------

local GAMEPAD_SECONDARY_FONT = "ZoFontGamepad27"
local GAMEPAD_SECONDARY_MAX_LINES = 3

-- Parametric lists position entries by control:GetHeight(), which gamepad
-- templates compute from label text heights. The secondary label is added to
-- that height once per entry control.
local function GetEntryHeightWithSecondary(control)
    local height = control.ruesoOriginalGetHeight(control)
    local secondary = control.ruesoSecondaryName
    if secondary and not secondary:IsControlHidden() then
        height = height + secondary:GetTextHeight()
    end
    return height
end

local function GetGamepadSecondaryLabel(control)
    local label = control.ruesoSecondaryName
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, control, CT_LABEL)
        label:SetFont(GAMEPAD_SECONDARY_FONT)
        label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
        -- Wraps like the entry label (narrow lists such as the store put the
        -- price beside the name); the entry height follows the text height.
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(GAMEPAD_SECONDARY_MAX_LINES)
        control.ruesoSecondaryName = label

        control.ruesoOriginalGetHeight = control.GetHeight
        control.GetHeight = GetEntryHeightWithSecondary
    end
    -- Some entries (enchanting runes, glyphs) stack sub-labels under the entry
    -- label. Sub-labels are set up before this point and change with
    -- selection, so the line goes below the last visible one.
    local anchorTo = control.label
    if control.numSubLabels then
        for i = 1, control.numSubLabels do
            local subLabel = control:GetNamedChild("SubLabel" .. i)
            if not subLabel or subLabel:IsControlHidden() then
                break
            end
            anchorTo = subLabel
        end
    end
    label:ClearAnchors()
    label:SetAnchor(TOPLEFT, anchorTo, BOTTOMLEFT, 0, 0)
    label:SetWidth(control.label:GetWidth())
    return label
end

-- True when the entry label shows just the item name. Some lists put more
-- into it (enchanting runes: "Name (translation)"); those are left alone.
-- Row setup runs on every scroll step, so results are memoized per link and
-- label text (bounded; no allocations on a hit).
local plainNameChecks = Util.NewMemo(2000)
local PLAIN_CHECK = 1

local function IsPlainItemName(text, link)
    if not text or text == "" then
        return false
    end
    local cached = plainNameChecks:Get(link, text, PLAIN_CHECK)
    if cached == nil then
        cached = zo_strformat("<<z:1>>", text) == zo_strformat("<<z:1>>", GetItemLinkName(link))
        plainNameChecks:Set(link, text, PLAIN_CHECK, cached)
    end
    return cached
end

local function UpdateGamepadEntry(control, data)
    local label = control.label
    if not label or type(data) ~= "table" then
        return
    end
    -- Entry controls are pooled: hide the line left from a previous item.
    if control.ruesoSecondaryName then
        control.ruesoSecondaryName:SetHidden(true)
    end

    local mode = RuESO:GetOption(OPTION.ITEM_NAMES_LIST)
    if mode == MODE.RU then
        return
    end
    local link = GetDataLink(data)
    if not link or link == "" then
        return
    end
    local english = RuESO.modules.items.GetEnglishName(link)
    if not english then
        return
    end

    -- The game sets the label text on every setup, so it is always Russian here.
    local russian = label:GetText()
    if english == russian or not IsPlainItemName(russian, link) then
        return
    end
    if mode == MODE.EN then
        label:SetText(english)
        return
    end
    local primary, secondary = russian, english
    if mode == MODE.ENRU then
        primary, secondary = english, russian
    end
    label:SetText(primary)
    local secondaryLabel = GetGamepadSecondaryLabel(control)
    secondaryLabel:SetText(secondary)
    secondaryLabel:SetHidden(false)
end

-- Lists that have shown entries, so they can be redrawn when the mode changes.
-- Weak keys: lists are never kept alive by this table.
local seenGamepadLists = setmetatable({}, { __mode = "k" })

local function RefreshGamepadLists()
    for list in pairs(seenGamepadLists) do
        list:RefreshVisible()
    end
end

local function InstallGamepadHooks()
    -- Every parametric list runs entry setup through this method, including
    -- lists whose setup functions were registered before this add-on loaded.
    Hooks.Wrap(ZO_ParametricScrollList, "RunSetupOnControl", function(original, list, control, dataIndex, ...)
        original(list, control, dataIndex, ...)
        seenGamepadLists[list] = true
        UpdateGamepadEntry(control, list:GetDataForDataIndex(dataIndex))
    end)
end

-- Provisioner recipes are sorted by a file-local comparator when the recipe
-- data is built, and the data is kept until it changes. Recipe names are shown
-- in English only in the gamepad UI, so only it gets the English order.
local function CompareByName(left, right)
    return left.name < right.name
end

local function CompareByEnglishName(left, right)
    return left.ruesoEnglishName < right.ruesoEnglishName
end

local function FillRecipeEnglishName(recipe)
    if recipe.ruesoEnglishName then
        return
    end
    local link = GetRecipeResultItemLink(recipe.recipeListIndex, recipe.recipeIndex)
    local english = RuESO.modules.items.GetEnglishName(link)
    if english and IsPlainItemName(recipe.name, link) then
        recipe.ruesoEnglishName = english
    else
        recipe.ruesoEnglishName = recipe.name
    end
end

local function InstallRecipeSortHook()
    -- Order the current recipe lists were last sorted in; reset on rebuild.
    local sortedByEnglish = false
    Hooks.Wrap(PROVISIONER_MANAGER, "BuildRecipeListData", function(original, ...)
        original(...)
        sortedByEnglish = false
    end)
    Hooks.Wrap(PROVISIONER_MANAGER, "GetRecipeListData", function(original, ...)
        local recipeLists = original(...)
        local wantEnglish = IsInGamepadPreferredMode() and SortsByEnglish()
        if wantEnglish ~= sortedByEnglish then
            for _, recipeList in pairs(recipeLists) do
                local recipes = recipeList.recipes
                if wantEnglish then
                    for _, recipe in ipairs(recipes) do
                        FillRecipeEnglishName(recipe)
                    end
                    table.sort(recipes, CompareByEnglishName)
                else
                    table.sort(recipes, CompareByName)
                end
            end
            sortedByEnglish = wantEnglish
        end
        return recipeLists
    end)
end

function ItemListNames:Install()
    -- Called at the end of row setup by the inventory, crafting stations,
    -- stores and companion equipment lists.
    Hooks.WrapGlobal("ZO_UpdateStatusControlIcons", function(original, rowControl, slotData, ...)
        original(rowControl, slotData, ...)
        UpdateRow(rowControl, slotData)
    end)

    -- The quickslot window sets up item rows on its own (collectibles use a
    -- separate method and stay untouched). Keyboard only.
    if ZO_Quickslot_Keyboard then
        Hooks.Wrap(ZO_Quickslot_Keyboard, "SetUpQuickSlot", function(original, quickslot, control, data, ...)
            original(quickslot, control, data, ...)
            UpdateRow(control, data)
        end)
    end

    InstallStoreHooks()
    InstallGamepadHooks()
    InstallSortHook()
    InstallRecipeSortHook()
end

-- The quickslot and loot windows rebuild their lists when shown, and they
-- cannot be open while the settings menu is.
function ItemListNames:Refresh()
    for _, inventoryType in ipairs({ INVENTORY_BACKPACK, INVENTORY_BANK, INVENTORY_CRAFT_BAG }) do
        PLAYER_INVENTORY:RefreshAllInventorySlots(inventoryType)
    end
    RefreshGamepadLists()
end
