local ADDON_NAME = "WhichStationMakesThis"
local IS_JP = (GetCVar("Language.2") == "jp")
local ROWS_PER_PAGE = 7
local MAX_MEMO = ROWS_PER_PAGE

local TEXT = IS_JP and {
    title = "Which Station Makes This?",
    guide1 = "習得済み家具をカテゴリや家具名から逆引きします。作成は各クラフト台で行います。",
    guide2 = "×ボタンで付箋に1件ずつメモ・解除できます。貼ったまま移動でき、行った先のクラフト台で剥がせます。",
    pageSlider = "ページ（左右で切替）",
    unpinPage = "|c9FA6B2[ 付箋を剥がす ]|r",
    stickyHeaderFmt = "作成メモ (%d/%d)",
    stickyUnpinHint = "クラフト台でR3で剥がせます",
    stickyFullHint = "メモは7件までです",
    unpinKeybind = "付箋を剥がす",
    allCategory = "すべて",
    empty = "習得済みの家具が見つかりませんでした。",
    rowFmt = "%s%s — %s",
    checkedPrefix = "|cE0C961*|r ",
    bigHeaderFmt = "|cFFFFFF%s  (%d / %d)|r",
    stations = {
        [CRAFTING_TYPE_BLACKSMITHING] = "鍛冶台",
        [CRAFTING_TYPE_CLOTHIER] = "仕立台",
        [CRAFTING_TYPE_ENCHANTING] = "付呪台",
        [CRAFTING_TYPE_ALCHEMY] = "錬金台",
        [CRAFTING_TYPE_PROVISIONING] = "調理台",
        [CRAFTING_TYPE_WOODWORKING] = "木工台",
        [CRAFTING_TYPE_JEWELRYCRAFTING] = "宝飾台",
    },
} or {
    title = "Which Station Makes This?",
    guide1 = "Look up known furnishings by category or name. Craft at each crafting station.",
    guide2 = "Confirm to add or remove items on the note. Move with it pinned and unpin at the crafting station.",
    pageSlider = "Page (Left/Right)",
    unpinPage = "|c9FA6B2[ Unpin Note ]|r",
    stickyHeaderFmt = "Craft Note (%d/%d)",
    stickyUnpinHint = "R3 at crafting station to unpin",
    stickyFullHint = "Max 7 items on note",
    unpinKeybind = "Unpin Note",
    allCategory = "All",
    empty = "No known furnishings found.",
    rowFmt = "%s%s - %s",
    checkedPrefix = "|cE0C961*|r ",
    bigHeaderFmt = "|cFFFFFF%s  (%d / %d)|r",
    stations = {
        [CRAFTING_TYPE_BLACKSMITHING] = "Blacksmithing",
        [CRAFTING_TYPE_CLOTHIER] = "Clothing",
        [CRAFTING_TYPE_ENCHANTING] = "Enchanting",
        [CRAFTING_TYPE_ALCHEMY] = "Alchemy",
        [CRAFTING_TYPE_PROVISIONING] = "Provisioning",
        [CRAFTING_TYPE_WOODWORKING] = "Woodworking",
        [CRAFTING_TYPE_JEWELRYCRAFTING] = "Jewelry",
    },
}

local STATION_COLORS = {
    [CRAFTING_TYPE_BLACKSMITHING] = { 0.04, 0.36, 0.42 },
    [CRAFTING_TYPE_CLOTHIER] = { 0.08, 0.24, 0.58 },
    [CRAFTING_TYPE_ENCHANTING] = { 0.34, 0.10, 0.50 },
    [CRAFTING_TYPE_ALCHEMY] = { 0.06, 0.38, 0.16 },
    [CRAFTING_TYPE_PROVISIONING] = { 0.48, 0.16, 0.15 },
    [CRAFTING_TYPE_WOODWORKING] = { 0.66, 0.30, 0.02 },
    [CRAFTING_TYPE_JEWELRYCRAFTING] = { 0.28, 0.31, 0.36 },
}

local state = {
    initialized = false,
    dirty = true,
    categories = {},
    itemsByCategory = {},
    categoryIndex = 1,
    pageIndex = 1,
    memoItems = {},
    noticeToken = 0,
    showingFullNotice = false,
    inStation = false,
    settings = nil,
    stickyKeybindGroup = nil,
}

local ui = {
    sticky = nil,
    stickyHeader = nil,
    stickyUnpin = nil,
    stickyRows = {},
}

local function MakeItemKey(item)
    return tostring(item.craftingType or "") .. ":" .. (item.name or "")
end

local function FindMemoIndex(item)
    local targetKey = MakeItemKey(item)
    for i, entry in ipairs(state.memoItems) do
        if entry.key == targetKey then
            return i
        end
    end
    return nil
end

local function FormatStationLabel(craftingType)
    if not craftingType then
        return ""
    end
    local label = TEXT.stations[craftingType] or tostring(craftingType)
    local c = STATION_COLORS[craftingType] or { 0.14, 0.16, 0.20 }
    local hex = string.format(
        "%02X%02X%02X",
        math.floor(c[1] * 255),
        math.floor(c[2] * 255),
        math.floor(c[3] * 255)
    )
    return string.format("|c%s%s|r", hex, label)
end

local function IsFurnishingResult(listIndex, recipeIndex)
    if GetRecipeResultItemLink and GetItemLinkItemType and ITEMTYPE_FURNISHING then
        local link = GetRecipeResultItemLink(listIndex, recipeIndex)
        if link and link ~= "" then
            return GetItemLinkItemType(link) == ITEMTYPE_FURNISHING
        end
    end
    return false
end

local function ScanKnownFurnishings()
    local allItems = {}
    local byCat = {}
    local catSeen = {}
    local catNames = {}

    local numLists = GetNumRecipeLists()
    for listIndex = 1, numLists do
        local listName, numRecipes = GetRecipeListInfo(listIndex)
        for recipeIndex = 1, numRecipes do
            local known, recipeName, _, _, _, _, craftingType =
                GetRecipeInfo(listIndex, recipeIndex)
            if known and IsFurnishingResult(listIndex, recipeIndex) then
                local catName = (listName and listName ~= "") and listName or TEXT.allCategory
                local entry = {
                    name = recipeName or "",
                    category = catName,
                    craftingType = craftingType,
                }
                entry.key = MakeItemKey(entry)
                allItems[#allItems + 1] = entry
                if not catSeen[catName] then
                    catSeen[catName] = true
                    catNames[#catNames + 1] = catName
                    byCat[catName] = {}
                end
                local bucket = byCat[catName]
                bucket[#bucket + 1] = entry
            end
        end
    end

    local function SortByName(a, b)
        return a.name < b.name
    end

    table.sort(allItems, SortByName)
    table.sort(catNames)

    state.categories = { TEXT.allCategory }
    state.itemsByCategory = { [TEXT.allCategory] = allItems }

    for _, catName in ipairs(catNames) do
        table.sort(byCat[catName], SortByName)
        state.categories[#state.categories + 1] = catName
        state.itemsByCategory[catName] = byCat[catName]
    end

    if state.categoryIndex > #state.categories then
        state.categoryIndex = 1
    end
    state.dirty = (#allItems == 0)
end

local function GetCurrentCategoryData()
    if state.dirty then
        ScanKnownFurnishings()
    end
    local catName = state.categories[state.categoryIndex] or TEXT.allCategory
    local items = state.itemsByCategory[catName] or {}
    local totalPages = math.max(1, math.ceil(#items / ROWS_PER_PAGE))
    if state.pageIndex > totalPages then
        state.pageIndex = totalPages
    elseif state.pageIndex < 1 then
        state.pageIndex = 1
    end
    return catName, items, totalPages
end
local function IsCraftingSceneName(sceneName)
    if type(sceneName) ~= "string" then
        return false
    end
    local lower = string.lower(sceneName)
    return string.find(lower, "smithing", 1, true) ~= nil
        or string.find(lower, "provisioner", 1, true) ~= nil
        or string.find(lower, "enchanting", 1, true) ~= nil
        or string.find(lower, "alchemy", 1, true) ~= nil
        or string.find(lower, "crafting", 1, true) ~= nil
end

local function SyncStationKeybinds()
    if state.stickyKeybindGroup then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(state.stickyKeybindGroup)
        if state.inStation and #state.memoItems > 0 then
            KEYBIND_STRIP:AddKeybindButtonGroup(state.stickyKeybindGroup)
        end
    end
end

local function RenderSticky()
    if not ui.sticky then
        return
    end
    local count = #state.memoItems
    if count == 0 then
        ui.sticky:SetHidden(true)
        SyncStationKeybinds()
        return
    end

    ui.stickyHeader:SetText(string.format(TEXT.stickyHeaderFmt, count, MAX_MEMO))
    if ui.stickyUnpin then
        ui.stickyUnpin:SetText(state.showingFullNotice and TEXT.stickyFullHint or TEXT.stickyUnpinHint)
    end

    for i = 1, ROWS_PER_PAGE do
        local row = ui.stickyRows[i]
        local item = state.memoItems[i]
        if item then
            row.nameLabel:SetText(item.name)
            row.stationLabel:SetText(FormatStationLabel(item.craftingType))
            row.categoryLabel:SetText(item.category or "")
            row.container:SetHidden(false)
        else
            row.container:SetHidden(true)
        end
    end

    ui.sticky:SetHidden(false)
    SyncStationKeybinds()
end

local function ShowFullNotice()
    state.noticeToken = state.noticeToken + 1
    local token = state.noticeToken
    state.showingFullNotice = true
    RenderSticky()
    zo_callLater(function()
        if state.noticeToken == token then
            state.showingFullNotice = false
            RenderSticky()
        end
    end, 2500)
end

local function UnpinSticky()
    state.memoItems = {}
    state.showingFullNotice = false
    RenderSticky()
    if state.settings and state.settings.UpdateControls then
        state.settings:UpdateControls()
    end
end

local function ToggleMemoItem(item)
    local existingIdx = FindMemoIndex(item)
    if existingIdx then
        table.remove(state.memoItems, existingIdx)
        state.showingFullNotice = false
        RenderSticky()
        return
    end

    if #state.memoItems >= MAX_MEMO then
        ShowFullNotice()
        return
    end

    local entry = {
        key = item.key or MakeItemKey(item),
        name = item.name,
        category = item.category,
        craftingType = item.craftingType,
    }
    state.memoItems[#state.memoItems + 1] = entry
    state.showingFullNotice = false
    RenderSticky()
end

local function BuildStickyUI()
    local sticky = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "Sticky")
    sticky:SetDimensions(460, 412)
    sticky:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -24, 96)
    sticky:SetHidden(true)
    sticky:SetClampedToScreen(true)
    sticky:SetMouseEnabled(true)
    sticky:SetHandler("OnMouseUp", UnpinSticky)

    local paper = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "StickyBg", sticky, CT_BACKDROP)
    paper:SetAnchor(TOPLEFT, sticky, TOPLEFT, 0, 10)
    paper:SetAnchor(BOTTOMRIGHT, sticky, BOTTOMRIGHT, 0, 0)
    paper:SetCenterColor(0.78, 0.72, 0.56, 0.96)
    paper:SetEdgeColor(0.48, 0.42, 0.28, 0.95)
    paper:SetEdgeTexture("", 1, 1, 1)

    local fold = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "StickyFold", sticky, CT_BACKDROP)
    fold:SetDimensions(460, 38)
    fold:SetAnchor(TOPLEFT, sticky, TOPLEFT, 0, 10)
    fold:SetCenterColor(0.68, 0.62, 0.45, 0.96)
    fold:SetEdgeColor(0, 0, 0, 0)

    local tape = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "StickyTape", sticky, CT_BACKDROP)
    tape:SetDimensions(136, 20)
    tape:SetAnchor(TOP, sticky, TOP, 0, 0)
    tape:SetCenterColor(0.46, 0.56, 0.66, 0.78)
    tape:SetEdgeColor(0.82, 0.86, 0.90, 0.35)
    tape:SetEdgeTexture("", 1, 1, 1)

    local header = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "StickyHeader", fold, CT_LABEL)
    header:SetFont("ZoFontGamepad22")
    header:SetColor(0.08, 0.07, 0.05, 1)
    header:SetStyleColor(0, 0, 0, 0)
    header:SetAnchor(LEFT, fold, LEFT, 12, 0)
    header:SetAnchor(RIGHT, fold, RIGHT, -272, 0)
    header:SetMaxLineCount(1)
    header:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    ui.stickyHeader = header

    local unpinBadge = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "StickyUnpin", fold, CT_LABEL)
    unpinBadge:SetFont("ZoFontGamepad22")
    unpinBadge:SetColor(0.20, 0.11, 0.04, 1)
    unpinBadge:SetStyleColor(0, 0, 0, 0)
    unpinBadge:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    unpinBadge:SetAnchor(RIGHT, fold, RIGHT, -10, 0)
    unpinBadge:SetWidth(260)
    unpinBadge:SetMaxLineCount(1)
    unpinBadge:SetText(TEXT.stickyUnpinHint)
    ui.stickyUnpin = unpinBadge

    for i = 1, ROWS_PER_PAGE do
        local y = 52 + (i - 1) * 50
        local name = ADDON_NAME .. "StickyRow" .. i
        local container = WINDOW_MANAGER:CreateControl(name, sticky, CT_CONTROL)
        container:SetDimensions(440, 48)
        container:SetAnchor(TOPLEFT, sticky, TOPLEFT, 10, y)

        local rule = WINDOW_MANAGER:CreateControl(name .. "Rule", container, CT_BACKDROP)
        rule:SetDimensions(440, 1)
        rule:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
        rule:SetCenterColor(0.55, 0.49, 0.34, 0.55)
        rule:SetEdgeColor(0, 0, 0, 0)

        local nameLabel = WINDOW_MANAGER:CreateControl(name .. "Name", container, CT_LABEL)
        nameLabel:SetFont("ZoFontGamepad27")
        nameLabel:SetColor(0.06, 0.05, 0.03, 1)
        nameLabel:SetStyleColor(0, 0, 0, 0)
        nameLabel:SetAnchor(LEFT, container, LEFT, 6, 0)
        nameLabel:SetAnchor(RIGHT, container, RIGHT, -128, 0)
        nameLabel:SetMaxLineCount(2)
        nameLabel:SetLineSpacing(-6)
        nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

        local stationLabel = WINDOW_MANAGER:CreateControl(name .. "Station", container, CT_LABEL)
        stationLabel:SetFont("ZoFontGamepad22")
        stationLabel:SetStyleColor(0, 0, 0, 0)
        stationLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        stationLabel:SetAnchor(TOPRIGHT, container, TOPRIGHT, -6, 2)
        stationLabel:SetWidth(118)
        stationLabel:SetMaxLineCount(1)

        local categoryLabel = WINDOW_MANAGER:CreateControl(name .. "Category", container, CT_LABEL)
        categoryLabel:SetFont("ZoFontGamepad18")
        categoryLabel:SetColor(0.24, 0.19, 0.12, 1)
        categoryLabel:SetStyleColor(0, 0, 0, 0)
        categoryLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        categoryLabel:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, -6, -3)
        categoryLabel:SetWidth(118)
        categoryLabel:SetMaxLineCount(1)
        categoryLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

        ui.stickyRows[i] = {
            container = container,
            nameLabel = nameLabel,
            stationLabel = stationLabel,
            categoryLabel = categoryLabel,
        }
    end

    ui.sticky = sticky
end
local catSetting = nil
local topPageSetting = nil
local bottomPageSetting = nil

local function SyncSliderBounds()
    local _, _, totalPages = GetCurrentCategoryData()
    local maxPage = math.max(1, totalPages)
    if catSetting then
        catSetting.max = math.max(1, #state.categories)
    end
    if topPageSetting then
        topPageSetting.max = maxPage
    end
    if bottomPageSetting then
        bottomPageSetting.max = maxPage
    end
end

local function RefreshSettings()
    SyncSliderBounds()
    if state.settings and state.settings.UpdateControls then
        state.settings:UpdateControls()
    end
end

local function OnPageSliderChanged(value)
    state.pageIndex = math.max(1, math.floor(value + 0.5))
    RefreshSettings()
end

local function RegisterSettingsMenu()
    if not LibHarvensAddonSettings then
        return
    end

    ScanKnownFurnishings()
    local _, _, initialPages = GetCurrentCategoryData()
    local maxInitialPage = math.max(1, initialPages)

    local settings = LibHarvensAddonSettings:AddAddon(TEXT.title, {
        allowDefaults = false,
    })
    state.settings = settings

    settings:AddSetting({
        type = LibHarvensAddonSettings.ST_LABEL,
        label = TEXT.guide1 .. "\n" .. TEXT.guide2,
    })

    catSetting = settings:AddSetting({
        type = LibHarvensAddonSettings.ST_SLIDER,
        label = function()
            local catName, _, totalPages = GetCurrentCategoryData()
            return string.format(TEXT.bigHeaderFmt, catName, state.pageIndex, totalPages)
        end,
        min = 1,
        max = math.max(1, #state.categories),
        step = 1,
        getFunction = function()
            return state.categoryIndex
        end,
        setFunction = function(value)
            state.categoryIndex = math.max(1, math.floor(value + 0.5))
            state.pageIndex = 1
            RefreshSettings()
        end,
    })

    topPageSetting = settings:AddSetting({
        type = LibHarvensAddonSettings.ST_SLIDER,
        label = TEXT.pageSlider,
        min = 1,
        max = maxInitialPage,
        step = 1,
        getFunction = function()
            return state.pageIndex
        end,
        setFunction = OnPageSliderChanged,
    })

    for i = 1, ROWS_PER_PAGE do
        local rowIndex = i
        settings:AddSetting({
            type = LibHarvensAddonSettings.ST_BUTTON,
            label = function()
                local _, items = GetCurrentCategoryData()
                local idx = (state.pageIndex - 1) * ROWS_PER_PAGE + rowIndex
                local item = items[idx]
                if item then
                    local prefix = FindMemoIndex(item) and TEXT.checkedPrefix or ""
                    return string.format(TEXT.rowFmt, prefix, item.name, FormatStationLabel(item.craftingType))
                end
                return (rowIndex == 1 and #items == 0) and TEXT.empty or "-"
            end,
            clickHandler = function()
                local _, items = GetCurrentCategoryData()
                local idx = (state.pageIndex - 1) * ROWS_PER_PAGE + rowIndex
                if items[idx] then
                    ToggleMemoItem(items[idx])
                    RefreshSettings()
                end
            end,
        })
    end

    bottomPageSetting = settings:AddSetting({
        type = LibHarvensAddonSettings.ST_SLIDER,
        label = TEXT.pageSlider,
        min = 1,
        max = maxInitialPage,
        step = 1,
        getFunction = function()
            return state.pageIndex
        end,
        setFunction = OnPageSliderChanged,
    })

    settings:AddSetting({
        type = LibHarvensAddonSettings.ST_BUTTON,
        label = TEXT.unpinPage,
        clickHandler = UnpinSticky,
    })
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME or state.initialized then
        return
    end
    state.initialized = true
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    BuildStickyUI()
    RegisterSettingsMenu()

    state.stickyKeybindGroup = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = TEXT.unpinKeybind,
            keybind = "UI_SHORTCUT_RIGHT_STICK",
            callback = UnpinSticky,
        },
    }

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CRAFTING_STATION_INTERACT, function()
        state.inStation = true
        zo_callLater(SyncStationKeybinds, 250)
    end)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_END_CRAFTING_STATION_INTERACT, function()
        state.inStation = false
        SyncStationKeybinds()
    end)

    if SCENE_MANAGER then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, _, newState)
            local sceneName = scene and scene.GetName and scene:GetName() or ""
            if newState == SCENE_SHOWN and IsCraftingSceneName(sceneName) then
                state.inStation = true
                zo_callLater(SyncStationKeybinds, 150)
            end
        end)
    end

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_RECIPE_LEARNED, function()
        state.dirty = true
    end)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
