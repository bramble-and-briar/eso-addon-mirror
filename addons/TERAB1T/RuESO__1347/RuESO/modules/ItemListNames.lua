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

-- Item link behind list data: bag slots resolve directly, other lists by the
-- fields of their entries; the link is kept in ruesoItemLink. Provisioner recipe entries (gamepad
-- cooking and furnishing lists) resolve to the recipe result; their label is
-- the recipe name, which IsPlainItemName checks against the result name.
local function GetDataLink(data)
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
    if not data.slotIndex then
        return nil
    end
    -- Gamepad store and buyback entries carry a ready link next to their index.
    -- Other lists may hold a related item link (a recipe result), so the index
    -- is required as well.
    if type(data.itemLink) == "string" and data.itemLink ~= "" then
        return data.itemLink
    end
    -- Keyboard store entries (ZO_StoreManager_GetStoreItems) and buyback
    -- entries (buyback_keyboard.lua) hold only the entry index.
    if data.entryType then
        data.ruesoItemLink = GetStoreItemLink(data.slotIndex)
        return data.ruesoItemLink
    end
    if data.stackBuyPrice then
        data.ruesoItemLink = GetBuybackItemLink(data.slotIndex)
        return data.ruesoItemLink
    end
    return nil
end

local function UpdateRow(rowControl, slotData)
    local nameLabel = rowControl:GetNamedChild("Name")
    if not nameLabel then
        return
    end
    -- The game also updates status icons without a new row setup
    -- (ZO_ScrollList_RefreshVisible): recover its text if ours is still there.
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
    local link = GetDataLink(slotData)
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
-- comparisons of item data are redirected in ZO_TableOrderingFunction. The
-- sorting methods themselves cannot be wrapped (see Hooks.PostHook), so this
-- applies to any item list sorted by name, other add-ons included.
-- Updated on option changes: the ordering function runs for every comparison
-- (tens of thousands per sort), so in Russian-first modes it must exit on a
-- single upvalue check.
local sortByEnglish = false

-- Whether list data refers to an item (see GetDataLink).
local function HasItemSource(entry)
    return entry.bagId ~= nil or entry.ruesoItemLink ~= nil
        or (entry.slotIndex ~= nil and (entry.itemLink ~= nil or entry.entryType ~= nil or entry.stackBuyPrice ~= nil))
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
    sortByEnglish = SortsByEnglish()
    -- The function recurses through the global name for tiebreakers, so "name"
    -- used as a tiebreaker (price, quality, ...) is redirected as well.
    Hooks.WrapGlobal("ZO_TableOrderingFunction", function(original, entry1, entry2, sortKey, sortKeys, sortOrder, ...)
        if sortByEnglish and IsItemSortCall(entry1, entry2, sortKey, sortKeys) then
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
end

---------------------------------------------------------------------------
-- Store windows
---------------------------------------------------------------------------

-- Row setup of windows that do not call ZO_UpdateStatusControlIcons
-- themselves (or not on every path). Keyboard only.
local function InstallStoreHooks()
    local function UpdateAfterSetup(window, control, data)
        UpdateRow(control, data)
    end
    local function HookSetup(target, methodName)
        if target then
            Hooks.PostHook(target, methodName, UpdateAfterSetup)
        end
    end
    -- Buy tab.
    HookSetup(STORE_WINDOW, "SetUpBuySlot")
    -- Buyback tab: a file-local class, hooked on its instance.
    HookSetup(BUY_BACK_WINDOW, "SetupBuyBackSlot")
    -- Repair tab.
    HookSetup(ZO_Repair, "SetupRepairItem")
    -- Loot window: the list calls self:SetUpLootItem through a closure, so
    -- the method is looked up on every row setup.
    HookSetup(LOOT_WINDOW, "SetUpLootItem")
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
    Hooks.PostHook(ZO_ParametricScrollList, "RunSetupOnControl", function(list, control, dataIndex)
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
    Hooks.PostHook(PROVISIONER_MANAGER, "BuildRecipeListData", function()
        sortedByEnglish = false
    end)
    -- The caller gets the same tables, sorted in place before it uses them.
    Hooks.PostHook(PROVISIONER_MANAGER, "GetRecipeListData", function(manager)
        local wantEnglish = IsInGamepadPreferredMode() and SortsByEnglish()
        if wantEnglish ~= sortedByEnglish then
            for _, recipeList in pairs(manager.recipeLists) do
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
    end)
end

function ItemListNames:Install()
    -- Called at the end of row setup by the inventory, crafting stations and
    -- companion equipment lists.
    Hooks.PostHook(_G, "ZO_UpdateStatusControlIcons", UpdateRow)

    -- The quickslot window sets up item rows on its own (collectibles use a
    -- separate method and stay untouched). Keyboard only.
    if ZO_Quickslot_Keyboard then
        Hooks.PostHook(ZO_Quickslot_Keyboard, "SetUpQuickSlot", function(quickslot, control, data)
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
    sortByEnglish = SortsByEnglish()
    for _, inventoryType in ipairs({ INVENTORY_BACKPACK, INVENTORY_BANK, INVENTORY_CRAFT_BAG }) do
        PLAYER_INVENTORY:RefreshAllInventorySlots(inventoryType)
    end
    RefreshGamepadLists()
end
