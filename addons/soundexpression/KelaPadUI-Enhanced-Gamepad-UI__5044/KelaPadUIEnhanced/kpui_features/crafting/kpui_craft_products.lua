local KelaPadUI = KelaPadUI

-- Products: every product the station's bags can make, as a screen of its own that
-- looks like the crafting lists: the search box in the header, the products down the
-- left with the highlighted one's tooltip on the right. It opens from a row directly
-- below Create on the station's root list. The rows come from kpui_craft_product_search.lua,
-- which saves its list, so opening the screen again shows the list at once; Refresh
-- builds it again from the bags as they are now.
--
--   A  fills the station's slots with the highlighted product's mix and opens Create. An
--      ingredient missing from the bags is an alert, and the screen stays.
--   X  saves or removes the highlighted product as a favorite (a star marks favorites).
--   Y  refreshes the list.
--   LB opens the filters (level, type, effect), a menu of its own.
--
-- The level filter starts on the character's own level: the band holding the highest
-- level (or champion point) requirement the character meets. The other filters are the
-- type, the aspect rune (glyphs), the good and bad effects (potions and poisons) or the
-- effect (glyphs), and "only what I can make now". A product passes when it passes every
-- group that has a check: within a group it matches any check, except for effects, where it
-- has all the checked effects. Each row says
-- how many the bags can make. Filters and search live for the session only.
local Favorites = KelaPadUI.CraftFavorites
local ProductSearch = KelaPadUI.CraftProductSearch
local CraftFavoriteList = KelaPadUI.CraftFavoriteList

local CraftProducts = {}
KelaPadUI.CraftProducts = CraftProducts

-- The root list row sits directly below Create, the first row on both stations.
local ROOT_ROW_INDEX = 2
local ROOT_ROW_ICON = "EsoUI/Art/Crafting/Gamepad/gp_crafting_menuIcon_recent.dds"
local FAVORITE_STAR = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
-- A band is ten levels (or ten champion points).
local BAND_SIZE = 10
local CHAMPION_BAND_OFFSET = 1000

local ProductsScreen = ZO_Gamepad_ParametricList_Screen:Subclass()

-- ---------------------------------------------------------------------------
-- Levels, types and effects
-- ---------------------------------------------------------------------------

-- A glyph's level comes in bands of ten: "l4" is the band of levels 31 to 40, "c14" the band
-- of champion points 141 to 150. A potion or poison has only a few levels (its solvent's),
-- so each one is its own entry: "L3" is level 3, "C150" champion points 150.
local function BandKey(isChampion, value, exact)
    if exact then
        return (isChampion and "C" or "L") .. value
    end
    local band = math.floor((zo_max(value, 1) - 1) / BAND_SIZE)
    return (isChampion and "c" or "l") .. band
end

local function ProductBand(product)
    if not product.band then
        local exact = product.shape ~= "enchanting"
        if product.championPoints > 0 then
            product.band = BandKey(true, product.championPoints, exact)
        else
            product.band = BandKey(false, product.level, exact)
        end
    end
    return product.band
end

-- Sorts champion point entries after level entries, each in order.
local function BandOrder(key)
    local kind, number = string.match(key, "^(%a)(%d+)$")
    return (string.lower(kind) == "c" and CHAMPION_BAND_OFFSET or 0) + (tonumber(number) or 0)
end

local function BandLabel(key)
    local kind, number = string.match(key, "^(%a)(%d+)$")
    local isChampion = string.lower(kind) == "c"
    if kind == "L" or kind == "C" then
        return zo_strformat(GetString(isChampion and KELA_CRAFT_REQUIREMENT_CP or KELA_CRAFT_REQUIREMENT_LEVEL), tonumber(number))
    end
    local first = (tonumber(number) or 0) * BAND_SIZE + 1
    local last = first + BAND_SIZE - 1
    return zo_strformat(GetString(isChampion and KELA_CRAFT_BAND_CP or KELA_CRAFT_BAND_LEVEL), first, last)
end

-- The requirement shown under the product name, or nil when the item has none.
local function RequirementText(product)
    if product.championPoints > 0 then
        return zo_strformat(GetString(KELA_CRAFT_REQUIREMENT_CP), product.championPoints)
    elseif product.level > 0 then
        return zo_strformat(GetString(KELA_CRAFT_REQUIREMENT_LEVEL), product.level)
    end
    return nil
end

-- The level filter a screen opens with: the band (or level) of the highest requirement the
-- character meets (champion points first, when the character has any), among the products
-- so far. `exact` is for potions and poisons, whose levels are not grouped.
local function DefaultLevels(products, exact)
    local championPoints = GetUnitChampionPoints("player")
    local level = GetUnitLevel("player")
    local bestChampion, bestLevel = 0, 0
    for _, product in ipairs(products) do
        local points = product.championPoints
        if points > bestChampion and points <= championPoints then
            bestChampion = points
        end
        if points == 0 and product.level > bestLevel and product.level <= level then
            bestLevel = product.level
        end
    end
    if bestChampion > 0 then
        return { [BandKey(true, bestChampion, exact)] = true }
    elseif bestLevel > 0 then
        return { [BandKey(false, bestLevel, exact)] = true }
    end
    return {}
end

local function HasChecks(set)
    return next(set) ~= nil
end

local function CountChecks(set)
    local count = 0
    for _ in pairs(set) do
        count = count + 1
    end
    return count
end

local function HasFilters(state)
    return HasChecks(state.levels) or HasChecks(state.types) or HasChecks(state.aspects)
        or HasChecks(state.effects) or HasChecks(state.bags)
end

-- Does the product pass the search text and every filter group that has a check?
-- `countOf(product)` is how many the bags can make.
local function Matches(state, needle, product, countOf)
    if HasChecks(state.levels) and not state.levels[ProductBand(product)] then
        return false
    end
    if HasChecks(state.types) and not state.types[product.itemType] then
        return false
    end
    if HasChecks(state.aspects) and not state.aspects[product.aspect] then
        return false
    end
    if HasChecks(state.bags) and countOf(product) == 0 then
        return false
    end
    if HasChecks(state.effects) then
        -- Every checked effect must be one of the product's effects.
        local have = 0
        for _, effect in ipairs(product.effects) do
            if state.effects[effect] then
                have = have + 1
            end
        end
        if have < CountChecks(state.effects) then
            return false
        end
    end
    if needle ~= "" then
        -- A plain, case-less match on the name or on the ingredients, so "(" or "%" is just text.
        -- zo_plainstrfind answers true or false (not a position), so it is tested as is.
        if zo_plainstrfind(product.sortKey, needle) then
            return true
        end
        return zo_plainstrfind(zo_strlower(ProductSearch.IngredientsText(product)), needle) and true or false
    end
    return true
end

-- ---------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------

-- The entry for a product, made once and reused for every redraw. The star and the sub
-- labels are set each time, because favorites and the bags change.
local function EntryData(product, isFavorite, count)
    local data = product.entry
    if not data then
        data = ZO_GamepadEntryData:New(product.name, GetItemLinkIcon(product.link))
        data:SetNameColors(data:GetColorsBasedOnQuality(product.quality))
        data:SetShowUnselectedSublabels(true)
        data.kelaProduct = product
        product.entry = data
    end
    data:ClearSubLabels()
    local countText = zo_strformat(GetString(KELA_CRAFT_PRODUCT_COUNT), KelaPadUI.LocalizedFormatNumber(count))
    local requirement = RequirementText(product)
    data:AddSubLabel(requirement and (requirement .. "  -  " .. countText) or countText)
    data:AddSubLabel(ProductSearch.IngredientsText(product))
    data:ClearIcons()
    if isFavorite then
        data:AddIcon(FAVORITE_STAR)
    end
    return data
end

local function ProductKey(product)
    if not product.key then
        product.key = Favorites.ComboKey(product.combo)
    end
    return product.key
end

-- The keys of the saved favorites, to star rows without searching the list for each one.
local function FavoriteKeys(station)
    local keys = {}
    for _, combo in ipairs(Favorites.GetCombos(station)) do
        keys[Favorites.ComboKey(combo)] = true
    end
    return keys
end

-- ---------------------------------------------------------------------------
-- The screen
-- ---------------------------------------------------------------------------

function ProductsScreen:New(options, state, name)
    local root = CreateTopLevelWindow(name .. "Root")
    root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
    root:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, 0, 0)
    local control = CreateControlFromVirtual(name, root, "ZO_Gamepad_ParametricList_Screen")
    local screen = ZO_Object.New(self)
    screen:Initialize(control, options, state, name)
    return screen
end

function ProductsScreen:Initialize(control, options, state, name)
    self.options = options
    self.state = state
    self.sceneName = name .. "Scene"

    -- The same interaction as the station's own scenes, so moving between them does not end it.
    local scene = ZO_InteractScene:New(self.sceneName, SCENE_MANAGER, options.interaction())
    scene:SetInputPreferredMode(INPUT_PREFERRED_MODE_ALWAYS_GAMEPAD)
    scene:AddFragment(ZO_FadeSceneFragment:New(control))
    for _, group in ipairs({ FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW, FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_RIGHT }) do
        for _, fragment in pairs(group) do
            scene:AddFragment(fragment)
        end
    end
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)

    local ACTIVATE_ON_SHOW = true
    ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, ACTIVATE_ON_SHOW, scene)
    -- L2 and R2 page through the list, as in the base game's menus.
    self:SetListsUseTriggerKeybinds(true)

    self.shownText = ""
    self.statusText = ""
    self.headerData =
    {
        titleText = GetString(KELA_CRAFT_PRODUCTS_TITLE),
        data1HeaderText = GetString(KELA_CRAFT_PRODUCTS_SHOWING_HEADER),
        data1Text = function()
            return self.shownText
        end,
        data2HeaderText = GetString(KELA_CRAFT_PRODUCTS_STATUS_HEADER),
        data2Text = function()
            return self.statusText
        end,
    }

    self:AddSearch(self.textSearchKeybindStripDescriptor, function(editBox)
        self.state.text = editBox:GetText()
        -- A new search starts at the top of its results.
        self.state.userMoved = false
        self:RefreshRows()
    end)
end

function ProductsScreen:GetTargetProduct()
    local data = self:GetMainList():GetTargetData()
    return data and data.kelaProduct or nil
end

-- The keys the list and the search box share: the filters and the refresh.
function ProductsScreen:ExtraKeybinds()
    local station = self.options.station
    return
    {
        {
            name = GetString(KELA_CRAFT_PRODUCTS_REFRESH),
            keybind = "UI_SHORTCUT_TERTIARY",
            visible = function()
                return not ProductSearch.IsBuilding(station)
            end,
            callback = function()
                self:RefreshList()
            end,
        },
        {
            name = function()
                local label = GetString(KELA_CRAFT_PRODUCT_FILTERS_TITLE)
                return HasFilters(self.state) and (label .. " *") or label
            end,
            keybind = KelaPadUI.Const.GamepadFilterKeybind,
            callback = function()
                self:ShowFilters()
            end,
        },
    }
end

function ProductsScreen:InitializeKeybindStripDescriptors()
    local station = self.options.station
    self.keybindStripDescriptor =
    {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = GetString(SI_GAMEPAD_SELECT_OPTION),
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = function()
                return self:GetTargetProduct() ~= nil and not ZO_CraftingUtils_IsPerformingCraftProcess()
            end,
            callback = function()
                self:SelectProduct(self:GetTargetProduct())
            end,
        },
        {
            name = function()
                local product = self:GetTargetProduct()
                local isFavorite = product ~= nil and Favorites.FindCombo(station, product.combo) ~= nil
                return GetString(isFavorite and KELA_CRAFT_FAVORITE_REMOVE or KELA_CRAFT_FAVORITE_ADD)
            end,
            keybind = "UI_SHORTCUT_SECONDARY",
            visible = function()
                return self:GetTargetProduct() ~= nil
            end,
            callback = function()
                self:ToggleFavorite(self:GetTargetProduct())
            end,
        },
    }
    for _, keybind in ipairs(self:ExtraKeybinds()) do
        table.insert(self.keybindStripDescriptor, keybind)
    end
    ZO_GamepadCraftingUtils_AddGenericCraftingBackKeybindsToDescriptor(self.keybindStripDescriptor)

    -- The search box has its own keys while it is highlighted: Select starts typing.
    self.textSearchKeybindStripDescriptor =
    {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = GetString(SI_GAMEPAD_SELECT_OPTION),
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = function()
                self:SetTextSearchFocused(true)
            end,
        },
    }
    for _, keybind in ipairs(self:ExtraKeybinds()) do
        table.insert(self.textSearchKeybindStripDescriptor, keybind)
    end
    ZO_GamepadCraftingUtils_AddGenericCraftingBackKeybindsToDescriptor(self.textSearchKeybindStripDescriptor)
end

function ProductsScreen:PerformUpdate()
    self.dirty = false
end

-- Draws the rows that pass the search and the filters, in order, keeping the highlighted
-- product (or the one last opened) highlighted. Cheap enough to run on every keystroke and
-- on every progress report of a build.
function ProductsScreen:RefreshRows()
    if not self:IsShowing() then
        return
    end
    local state = self.state
    local station = self.options.station
    local result = ProductSearch.Result(station)
    local products = result and result.products or {}
    if state.levelsAuto then
        state.levels = DefaultLevels(products, self.options.shape ~= "enchanting")
    end

    local list = self:GetMainList()
    local target = list:GetTargetData()
    -- The highlight stays on the same product only once the player has moved it. Until then
    -- it stays at the top, instead of following one product down the list as the rows of a
    -- build are added above it.
    local keepId = state.userMoved and state.lastItemId or nil

    -- How many the bags can make is worked out from one read of the bags per redraw.
    local index = Favorites.IndexIngredientBags()
    local counts = {}
    local cap = self.options.countCap
    local function CountOf(product)
        local count = counts[product]
        if not count then
            count = Favorites.CraftableCount(product, index, cap)
            counts[product] = count
        end
        return count
    end

    local needle = zo_strlower(state.text)
    local rows = {}
    for _, product in ipairs(products) do
        if Matches(state, needle, product, CountOf) then
            rows[#rows + 1] = product
        end
    end
    table.sort(rows, ProductSearch.Less)

    local favorites = FavoriteKeys(station)
    list:Clear()
    local keepIndex = nil
    for position, product in ipairs(rows) do
        list:AddEntry("ZO_GamepadMenuEntryTemplate", EntryData(product, favorites[ProductKey(product)] == true, CountOf(product)))
        if product.uid == keepId then
            keepIndex = position
        end
    end
    local building = result == nil or result.building
    if #rows == 0 then
        list:SetNoItemText(GetString(building and KELA_CRAFT_PRODUCTS_BUILDING_EMPTY or (#products == 0 and KELA_CRAFT_PRODUCTS_NONE or KELA_CRAFT_PRODUCTS_NO_MATCH)))
    end
    list:Commit()
    if #rows > 0 then
        self.expectedIndex = keepIndex or 1
        list:SetSelectedIndexWithoutAnimation(self.expectedIndex)
    else
        self.expectedIndex = nil
    end

    self.shownText = zo_strformat(GetString(KELA_CRAFT_PRODUCTS_SHOWN_FORMAT), KelaPadUI.LocalizedFormatNumber(#rows), KelaPadUI.LocalizedFormatNumber(#products))
    if building then
        local percent = (result and result.total > 0) and math.floor(result.checked * 100 / result.total) or 0
        self.statusText = zo_strformat(GetString(KELA_CRAFT_PRODUCTS_PROGRESS), percent)
    elseif result.builtAt and result.builtAt > 0 then
        self.statusText = zo_strformat(GetString(KELA_CRAFT_PRODUCTS_UPDATED), GetDateStringFromTimestamp(result.builtAt))
    else
        self.statusText = ""
    end
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
    self:RefreshKeybinds()
    self:UpdateTooltip()
end

-- Shows the product's tooltip on the right. The list's own target is not reliable while
-- it reports a change, so that report passes the product itself.
function ProductsScreen:UpdateTooltip(product)
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    if not self:IsShowing() then
        return
    end
    if product == nil then
        product = self:GetTargetProduct()
    end
    if product then
        GAMEPAD_TOOLTIPS:LayoutItem(GAMEPAD_RIGHT_TOOLTIP, product.link)
    end
end

function ProductsScreen:OnTargetChanged(list, targetData)
    local product = targetData and targetData.kelaProduct or nil
    -- A highlight that is not where the last redraw put it was moved by the player.
    local index = list:GetSelectedIndex()
    if self.expectedIndex ~= nil and index ~= self.expectedIndex then
        self.state.userMoved = true
        self.expectedIndex = index
    end
    if self.state.userMoved and product then
        self.state.lastItemId = product.uid
    end
    self:UpdateTooltip(product or false)
    self:RefreshKeybinds()
end

-- Reports from a running build: redraw while the screen is up.
function ProductsScreen:OnProgress()
    if self:IsShowing() then
        self:RefreshRows()
    end
end

-- Throws the list away and builds it again from the bags as they are now.
function ProductsScreen:RefreshList()
    self.state.userMoved = false
    ProductSearch.Refresh(self.options, function()
        self:OnProgress()
    end)
    self:RefreshRows()
end

function ProductsScreen:OnShowing()
    ZO_Gamepad_ParametricList_Screen.OnShowing(self)
    local state = self.state
    KEYBIND_STRIP:RemoveDefaultExit()
    if state.fresh then
        -- The first time the screen opens in a session the level filter starts on the
        -- character's level and on what the bags can make. After that the filters stay as
        -- the player left them until the UI reloads.
        state.fresh = false
        state.levelsAuto = true
        state.bags = { craftable = true }
    end
    self:SetTextSearchEntryHidden(false)
    self.textSearchHeaderFocus:GetEditBox():SetText(state.text, true)
    ProductSearch.Open(self.options, function()
        self:OnProgress()
    end)
    self:RefreshRows()
end

-- With no rows the list cannot be entered, so the search box (which can still be changed)
-- takes the highlight.
function ProductsScreen:OnShow()
    if self:GetMainList():GetNumItems() == 0 then
        self:RequestEnterHeader()
    end
end

function ProductsScreen:OnHiding()
    ProductSearch.Pause(self.options.station)
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    self:SetTextSearchFocused(false)
    KEYBIND_STRIP:RestoreDefaultExit()
end

-- Select: check the mix against the bags, push Create, and fill the slots once Create is
-- showing (its own handler has set up the creation mode by then). A missing or unusable
-- ingredient shows the alert and changes nothing.
function ProductsScreen:SelectProduct(product)
    if not product then
        return
    end
    local options = self.options
    local mix = product.combo
    local result = CraftFavoriteList.CheckMix(options, mix)
    if not result then
        return
    end
    self.state.lastItemId = product.uid
    self.state.userMoved = true
    local creation = options.creationScene()
    local expiresMs = GetGameTimeMilliseconds() + 3000
    local function OnCreationStateChange(_, newState)
        if newState == SCENE_SHOWING then
            creation:UnregisterCallback("StateChange", OnCreationStateChange)
            -- Create that did not open in time is not filled later, when it opens for another reason.
            if GetGameTimeMilliseconds() <= expiresMs then
                CraftFavoriteList.FillMix(options, mix, result)
                ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, GetString(KELA_CRAFT_FAVORITE_LOADED))
            end
        end
    end
    creation:RegisterCallback("StateChange", OnCreationStateChange)
    SCENE_MANAGER:Push(options.creationSceneName)
end

function ProductsScreen:ToggleFavorite(product)
    if not product then
        return
    end
    local station = self.options.station
    if Favorites.FindCombo(station, product.combo) then
        Favorites.RemoveCombo(station, product.combo)
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, GetString(KELA_CRAFT_FAVORITE_REMOVED))
    elseif Favorites.AddCombo(station, product.combo, product.link) then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, GetString(KELA_CRAFT_FAVORITE_SAVED))
    end
    self:RefreshRows()
end

-- ---------------------------------------------------------------------------
-- The filter menu
-- ---------------------------------------------------------------------------

function ProductsScreen:ShowFilters()
    ZO_Dialogs_ShowGamepadDialog(self.options.filterDialogName)
end

local function CheckboxEntry(text, header, isChecked, setChecked)
    return
    {
        template = "ZO_CheckBoxTemplate_WithoutIndent_Gamepad",
        text = text,
        header = header,
        templateData =
        {
            checked = isChecked,
            setChecked = function(_, checked)
                setChecked(checked == true)
            end,
            setup = ZO_GamepadCheckBoxTemplate_Setup,
            callback = function(dialog)
                local control = dialog.entryList:GetTargetControl()
                if control then
                    ZO_GamepadCheckBoxTemplate_OnClicked(control)
                end
            end,
            narrationText = function(data)
                return ZO_FormatToggleNarrationText(data.text, data.checked(data))
            end,
        },
    }
end

-- One group of checkboxes, each flipping `set[key]`. The first row carries the header.
local function AddGroup(entries, header, choices, set, onChanged)
    for position, choice in ipairs(choices) do
        local key = choice.key
        table.insert(entries, CheckboxEntry(choice.label, position == 1 and header or nil,
            function()
                return set[key] == true
            end,
            function(checked)
                set[key] = checked and true or nil
                onChanged()
            end))
    end
end

local function ByLabel(a, b)
    if a.label ~= b.label then
        return a.label < b.label
    end
    return tostring(a.key) < tostring(b.key)
end

-- The levels, types, aspect runes and effects the product list has, each as a list of
-- { key, label }. Effects come in three lists: good ("+"), bad ("-") and a glyph's ("=").
local function GatherChoices(products)
    local bands, types, aspects, effects = {}, {}, {}, {}
    for _, product in ipairs(products) do
        bands[ProductBand(product)] = true
        types[product.itemType] = true
        if product.aspect then
            aspects[product.aspect] = true
        end
        for _, effect in ipairs(product.effects) do
            effects[effect] = true
        end
    end
    local choices = { levels = {}, types = {}, aspects = {}, good = {}, bad = {}, other = {} }
    for key in pairs(bands) do
        choices.levels[#choices.levels + 1] = { key = key, label = BandLabel(key), order = BandOrder(key) }
    end
    table.sort(choices.levels, function(a, b)
        return a.order < b.order
    end)
    for itemType in pairs(types) do
        choices.types[#choices.types + 1] = { key = itemType, label = GetString("SI_ITEMTYPE", itemType) }
    end
    for aspectId in pairs(aspects) do
        local quality = GetItemLinkDisplayQuality(Favorites.LinkForItemId(aspectId))
        choices.aspects[#choices.aspects + 1] = { key = aspectId, label = Favorites.ItemName(aspectId), order = quality }
    end
    table.sort(choices.aspects, function(a, b)
        if a.order ~= b.order then
            return a.order < b.order
        end
        return ByLabel(a, b)
    end)
    for key in pairs(effects) do
        local sign = string.sub(key, 1, 1)
        local list = sign == "+" and choices.good or sign == "-" and choices.bad or choices.other
        list[#list + 1] = { key = key, label = string.sub(key, 2) }
    end
    table.sort(choices.types, ByLabel)
    table.sort(choices.good, ByLabel)
    table.sort(choices.bad, ByLabel)
    table.sort(choices.other, ByLabel)
    return choices
end

local function RegisterFilterDialog(screen)
    local options = screen.options
    local dialogName = options.filterDialogName
    local state = screen.state

    local function OnChanged()
        -- Redraw once the checkbox has finished its own click, not inside it. The list
        -- starts at the top of the new result.
        state.userMoved = false
        zo_callLater(function()
            screen:RefreshRows()
        end, 0)
    end

    KelaPadUI.RegisterGamepadDialog(dialogName,
    {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = KELA_CRAFT_PRODUCT_FILTERS_TITLE },
        setup = function(dialog)
            local entries = dialog.info.parametricList
            ZO_ClearNumericallyIndexedTable(entries)
            local result = ProductSearch.Result(options.station)
            local choices = GatherChoices(result and result.products or {})
            AddGroup(entries, GetString(KELA_CRAFT_FILTER_BAGS_HEADER),
                { { key = "craftable", label = GetString(KELA_CRAFT_FILTER_CAN_MAKE) } }, state.bags, OnChanged)
            AddGroup(entries, GetString(KELA_CRAFT_FILTER_LEVEL_HEADER), choices.levels, state.levels, function()
                -- A level the player picked replaces the character's own level.
                state.levelsAuto = false
                OnChanged()
            end)
            AddGroup(entries, GetString(KELA_CRAFT_FILTER_TYPE_HEADER), choices.types, state.types, OnChanged)
            AddGroup(entries, GetString(KELA_CRAFT_FILTER_ASPECT_HEADER), choices.aspects, state.aspects, OnChanged)
            AddGroup(entries, GetString(KELA_CRAFT_FILTER_EFFECT_HEADER), choices.other, state.effects, OnChanged)
            AddGroup(entries, GetString(KELA_CRAFT_FILTER_POSITIVE_HEADER), choices.good, state.effects, OnChanged)
            AddGroup(entries, GetString(KELA_CRAFT_FILTER_NEGATIVE_HEADER), choices.bad, state.effects, OnChanged)
            table.insert(entries,
            {
                template = "ZO_GamepadMenuEntryTemplate",
                templateData =
                {
                    text = GetString(KELA_RECIPE_FILTER_CLEAR),
                    setup = ZO_SharedGamepadEntry_OnSetup,
                    callback = function(activeDialog)
                        state.levelsAuto = false
                        ZO_ClearTable(state.levels)
                        ZO_ClearTable(state.types)
                        ZO_ClearTable(state.aspects)
                        ZO_ClearTable(state.effects)
                        ZO_ClearTable(state.bags)
                        OnChanged()
                        activeDialog:setupFunc()
                    end,
                },
            })
            dialog:setupFunc()
        end,
        parametricList = {},
        blockDialogReleaseOnPress = true,
        buttons = KelaPadUI.ParametricSelectBackButtons(dialogName),
    })

    -- Generic dialogs restore their saved keybind state after their own hidden callbacks,
    -- so the screen's keys are put back once that has happened.
    CALLBACK_MANAGER:RegisterCallback("OnGamepadDialogHidden", function(name)
        if name ~= dialogName then
            return
        end
        zo_callLater(function()
            if screen:IsShowing() and not ZO_GenericGamepadDialog_IsShowing() then
                local strip = screen:IsHeaderActive() and screen.textSearchKeybindStripDescriptor or screen.keybindStripDescriptor
                if KEYBIND_STRIP:HasKeybindButtonGroup(strip) then
                    KEYBIND_STRIP:UpdateKeybindButtonGroup(strip)
                else
                    KEYBIND_STRIP:AddKeybindButtonGroup(strip)
                end
            end
        end, 0)
    end)
end

-- ---------------------------------------------------------------------------
-- The root list row
-- ---------------------------------------------------------------------------

-- The row on the station's root list. It carries no `mode`, so the station's own
-- SelectMode does nothing for it, and the post-hook below opens the screen.
local function AddRootRow(options)
    local list = options.modeList()
    local data = ZO_GamepadEntryData:New(GetString(KELA_CRAFT_PRODUCTS_TITLE), ROOT_ROW_ICON)
    data.kelaProducts = true
    list:AddEntryAtIndex(ROOT_ROW_INDEX, "ZO_GamepadItemEntryTemplate", data)
    list:Commit()
end

-- Registers the screen for one station: the scene, the filter menu, the root row, and the
-- root's select hook. Called once per station from kpui_craft_favorite_list.lua, after its
-- ready check.
function CraftProducts.Setup(options)
    local state =
    {
        text = "",
        levels = {},
        types = {},
        aspects = {},
        effects = {},
        bags = {},
        levelsAuto = true,
        fresh = true,
    }
    local screen = ProductsScreen:New(options, state, "KPUI_CraftProducts_" .. options.station)
    -- The build runs only while the screen is up.
    options.isStationOpen = function()
        return screen:IsShowing()
    end
    RegisterFilterDialog(screen)
    AddRootRow(options)

    -- A post-hook on the class (a global) rather than the station object. Only the
    -- root row's select opens the screen; other rows keep the station's own behavior.
    SecurePostHook(options.modeClass, "SelectMode", function()
        local data = options.modeList():GetTargetData()
        if data and data.kelaProducts then
            -- Pushed from a timer, not from inside the hook.
            zo_callLater(function()
                SCENE_MANAGER:Push(screen.sceneName)
            end, 0)
        end
    end)
end
