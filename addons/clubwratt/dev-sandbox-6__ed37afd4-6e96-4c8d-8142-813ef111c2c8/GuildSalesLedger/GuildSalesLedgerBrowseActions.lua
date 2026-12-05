-- GuildSalesLedgerBrowseActions.lua: the ledger screen.
--
-- A stock gamepad list screen (ZO_Gamepad_ParametricList_Screen): one list in quadrant 1, the
-- search box above it, the figures of the row the cursor is on in the tooltip on the right.
-- Three lists, one at a time:
--   items       one row per item sold: what sold, how often, for how much
--   sales       one row per sale, across all items
--   item sales  one row per sale of the item an items or sales row was opened on
-- Each is ordered by a figure the row starts with, cut to a stretch of days and to one guild or
-- all, and (the first two) to the names holding the words in the search box. A list shows its
-- best MAX_ROWS rows; the header says how many matched.
--
-- Rows are read from the ledger's text by a job (QueryActions), a few milliseconds a frame, and
-- only while the screen is open. No row asks the game about its item: name and quality come
-- from the ledger, so browsing costs none of the memory a first item lookup takes for good.
-- Everything here is created on the first opening.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local QueryUtils = GSL.QueryUtils
local Query = GSL.Query
local TooltipUtils = GSL.TooltipUtils
local BrowseUtils = GSL.BrowseUtils

local Browse = {}
Browse.SCENE_NAME = "GuildSalesLedgerScene"
Browse.CONTROL_NAME = "GuildSalesLedger_GamepadTopLevel"

local ROW_TEMPLATE = "ZO_GamepadItemSubEntryTemplate"
local NO_ICON = nil
local MAX_GUILD_LABEL = 20

local READING_TEXT = "Reading the ledger."
local NO_MATCH_TEXT = "No sale matches."

local screen = nil
local creationError = nil

---@param guildId integer|nil
---@return string
local function GuildName(guildId)
    if not guildId then
        return "All"
    end
    local record = Store.Record(guildId)
    local name = record and record.name or ""
    if name == "" then
        name = "Guild " .. tostring(guildId)
    end
    return name
end

local function Shortened(text, maxLength)
    if #text > maxLength then
        return string.sub(text, 1, maxLength - 2) .. ".."
    end
    return text
end

local Screen = ZO_Gamepad_ParametricList_Screen:Subclass()

function Screen:Initialize(control, scene)
    local ACTIVATE_ON_SHOW = true
    ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, ACTIVATE_ON_SHOW, scene)

    self.list = self:GetMainList()

    -- The base class gives the header and each list a sliding fragment, whose end-of-animation
    -- closure would be born here, on this add-on's stack, and could be the one that completes
    -- this scene's hiding and so starts the next scene's showing. Instant fragments have no
    -- closure: the game's own fragments finish the transition.
    self.headerContainer:SetHidden(true)
    self.headerFragment = ZO_SimpleSceneFragment:New(self.headerContainer)
    for _, list in pairs(self.lists) do
        local container = list:GetControl():GetParent()
        container:SetHidden(true)
        list._fragment = ZO_SimpleSceneFragment:New(container)
    end

    -- The stock search box in the header: moving up from the first row enters it.
    self:AddSearch(self.textSearchKeybindStripDescriptor, GSL.Guard("OnSearchTextChanged", function()
        self:OnSearchTextChanged()
    end))

    self.headerData = { titleText = GSL.displayName }
    self.options = BrowseUtils.Normalize(GSL.state.savedVars.browse)
    GSL.state.savedVars.browse = self.options
    self.item = nil          -- the item whose sales are listed; nil on the two root lists
    self.searchText = nil    -- the search in effect, its words joined
    self.allowed = nil       -- the items whose name holds every word; nil without a search
    self.job = nil           -- the reading under way
    self.progressText = ""
    self.result = nil        -- what the list shows: { kind = "items", totals, positions, sales } or { kind = "sales", rows, total }
    self.rootResult = nil    -- the root list's result while one item's sales are listed
    self.rootAnchor = nil    -- the item the root list's cursor was last on
    self.rebuilding = false  -- the list is being filled: its target changes are not the player's
end

-- The base class's hook for the main list's row templates.
function Screen:SetupList(list)
    ZO_Gamepad_ParametricList_Screen.SetupList(self, list)
    list:AddDataTemplate(ROW_TEMPLATE, ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
end

function Screen:InitializeKeybindStripDescriptors()
    local function Visible(fn)
        return function()
            local ok, result = pcall(fn)
            if not ok then
                GSL.Count("keybindVisibleErrors")
                return false
            end
            return result == true
        end
    end
    local function Named(fn)
        return function()
            local ok, result = pcall(fn)
            return ok and tostring(result) or ""
        end
    end

    local function SortButton()
        return {
            name = Named(function()
                if self:Kind() == "items" then
                    return "Order: " .. BrowseUtils.ITEM_SORT_LABELS[self.options.itemSort]
                end
                return "Order: " .. BrowseUtils.SALE_SORT_LABELS[self.options.saleSort]
            end),
            keybind = "UI_SHORTCUT_SECONDARY",
            callback = GSL.Guard("CycleSort", function() self:CycleSort() end),
        }
    end
    local function PeriodButton()
        return {
            name = Named(function() return BrowseUtils.DaysLabel(self.options.days) end),
            keybind = "UI_SHORTCUT_TERTIARY",
            callback = GSL.Guard("CyclePeriod", function() self:CyclePeriod() end),
        }
    end
    local function GuildButton()
        return {
            name = Named(function()
                return self.options.guildId and Shortened(GuildName(self.options.guildId), MAX_GUILD_LABEL) or "All Guilds"
            end),
            keybind = "UI_SHORTCUT_RIGHT_STICK",
            callback = GSL.Guard("CycleGuild", function() self:CycleGuild() end),
        }
    end

    -- The two root lists. Back is the game's own button: leaving the screen runs on the game's stack.
    self.rootKeybinds =
    {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "Its Sales",
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = Visible(function() return self:TargetItem() ~= nil end),
            callback = GSL.Guard("OpenItem", function() self:OpenItem() end),
        },
        SortButton(),
        PeriodButton(),
        GuildButton(),
        {
            name = Named(function() return self.options.view == "items" and "Show: Items" or "Show: Sales" end),
            keybind = "UI_SHORTCUT_LEFT_STICK",
            callback = GSL.Guard("ToggleView", function() self:ToggleView() end),
        },
        KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
    }

    -- One item's sales: Back returns to the root list.
    self.itemKeybinds =
    {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        SortButton(),
        PeriodButton(),
        GuildButton(),
    }
    ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.itemKeybinds, GAME_NAVIGATION_TYPE_BUTTON, GSL.Guard("CloseItem", function() self:CloseItem() end))

    -- Shown instead of the list's buttons while the search box in the header is selected.
    self.textSearchKeybindStripDescriptor =
    {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = GetString(SI_GAMEPAD_SELECT_OPTION),
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = GSL.Guard("FocusSearch", function() self:SetTextSearchFocused(true) end),
        },
        {
            name = "Clear",
            keybind = "UI_SHORTCUT_SECONDARY",
            visible = Visible(function()
                return self.textSearchHeaderFocus ~= nil and self.textSearchHeaderFocus:GetText() ~= ""
            end),
            callback = GSL.Guard("ClearSearch", function() self:ClearSearchText() end),
        },
        KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
    }

    self.keybindStripDescriptor = self.rootKeybinds
end

---Swap the list's buttons: the base class adds and removes whichever group is in keybindStripDescriptor.
---@param group table
function Screen:SetListKeybinds(group)
    if self.keybindStripDescriptor == group then
        return
    end
    if self:IsHeaderActive() then
        self:ExitHeader()
    end
    self:RemoveListKeybinds()
    self.keybindStripDescriptor = group
    self:AddListKeybinds()
end

---@return string "items", "sales" or "itemSales"
function Screen:Kind()
    if self.item then
        return "itemSales"
    end
    return self.options.view
end

---@return integer|nil the item of the row the cursor is on
function Screen:TargetItem()
    local data = self.list:GetTargetData()
    return data and data.item or nil
end

---Fill the list under a flag, so the target changes it fires are not taken for the player's.
function Screen:Rebuild(fill)
    self.rebuilding = true
    local ok, err = pcall(fill)
    self.rebuilding = false
    if not ok then
        error(err, 0)
    end
end

---@return string what an empty list says
function Screen:EmptyText()
    if self.job then
        return READING_TEXT
    end
    local sales = Store.Totals()
    if sales == 0 then
        return "No sales in the ledger yet. It fills from your guilds' trader history: " .. GSL.Capture.StateText() .. "."
    end
    return NO_MATCH_TEXT
end

---Fill the list from the result in hand (nothing while a reading is under way).
function Screen:BuildList()
    local list, result, options = self.list, self.result, self.options
    local now = GetTimeStamp()
    local selectIndex, rows = 1, 0
    self:Rebuild(function()
        list:Clear()
        if result and result.kind == "items" then
            rows = math.min(#result.positions, BrowseUtils.MAX_ROWS)
            for index = 1, rows do
                local item = result.positions[index]
                local _key, quality, name = Store.Item(item)
                local entry = ZO_GamepadEntryData:New(BrowseUtils.ItemLabel(options.itemSort, result.totals, item, name, now), NO_ICON)
                entry.item, entry.itemName = item, name
                entry:SetFontScaleOnSelection(false)
                entry:SetNameColors(entry:GetColorsBasedOnQuality(quality))
                list:AddEntry(ROW_TEMPLATE, entry)
                if item == self.rootAnchor then
                    selectIndex = index
                end
            end
        elseif result and result.kind == "sales" then
            rows = #result.rows
            for _, sale in ipairs(result.rows) do
                local _key, quality, name = Store.Item(sale[1])
                local entry = ZO_GamepadEntryData:New(BrowseUtils.SaleLabel(options.saleSort, sale, (not self.item) and name or nil, now), NO_ICON)
                entry.item, entry.itemName, entry.sale = sale[1], name, sale
                entry:SetFontScaleOnSelection(false)
                entry:SetNameColors(entry:GetColorsBasedOnQuality(quality))
                list:AddEntry(ROW_TEMPLATE, entry)
            end
        end
        list:SetNoItemText(self:EmptyText())
        if rows > 0 then
            local ALLOW_EVEN_IF_DISABLED = true
            list:SetSelectedIndexWithoutAnimation(selectIndex, ALLOW_EVEN_IF_DISABLED)
        end
        list:Commit()
    end)
    self:RefreshHeader()
    self:RefreshTarget()
    self:RefreshKeybinds()
end

---Put an items result in the chosen order and show it.
function Screen:ShowItems()
    local result = self.result
    QueryUtils.SortItems(result.positions, result.totals, self.options.itemSort, function(item)
        local _key, _quality, name = Store.Item(item)
        return string.lower(name)
    end)
    self:BuildList()
end

---Read the list afresh from the ledger.
function Screen:Read()
    Query.Cancel(self.job)
    local options = self.options
    local now = GetTimeStamp()
    local since = BrowseUtils.Since(now, options.days)
    local startedMs = GetGameTimeMilliseconds()
    self.result = nil
    self.progressText = "0%"
    local onProgress = GSL.Guard("ReadProgress", function(fraction)
        self.progressText = string.format("%d%%", math.floor(fraction * 100))
        self:RefreshHeader()
    end)
    local kind = self:Kind()
    if kind == "items" then
        self.job = Query.Items({ since = since, guildId = options.guildId, allowed = self.allowed }, onProgress, GSL.Guard("ItemsRead", function(totals)
            self.job = nil
            local positions, sales = QueryUtils.ItemsSold(totals)
            self.result = { kind = "items", totals = totals, positions = positions, sales = sales }
            GSL.Log("screen: %d item(s), %d sale(s) read in %d ms; %s", #positions, sales, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
            self:ShowItems()
        end))
    else
        local spec = { since = since, guildId = options.guildId, item = self.item, allowed = (not self.item) and self.allowed or nil, sort = options.saleSort,
            limit = BrowseUtils.MAX_ROWS }
        self.job = Query.Sales(spec, onProgress, GSL.Guard("SalesRead", function(rows, top)
            self.job = nil
            self.result = { kind = "sales", rows = rows, total = top.total }
            GSL.Log("screen: %d of %d sale(s) read in %d ms; %s", #rows, top.total, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
            self:BuildList()
        end))
    end
    -- Until the reading ends the list is empty and says so.
    self:BuildList()
end

---The words in the search box, put into effect.
---@return boolean changed
function Screen:ApplySearchText()
    local text = self.textSearchHeaderFocus and self.textSearchHeaderFocus:GetText() or ""
    local words = QueryUtils.SearchWords(text)
    local wanted = words and table.concat(words, " ") or nil
    if wanted == self.searchText then
        return false
    end
    self.searchText = wanted
    self.allowed = nil
    if words then
        self.allowed = QueryUtils.MatchingItems(Store.Items(), words)
    end
    return true
end

function Screen:OnSearchTextChanged()
    if not self:ApplySearchText() then
        return
    end
    self.rootResult = nil
    if not self.item and self:IsShowing() then
        self:Read()
    end
end

---Open the sales of the item the cursor is on.
function Screen:OpenItem()
    local item = self:TargetItem()
    if not item or self.item then
        return
    end
    self.rootAnchor = item
    self.rootResult = self.job == nil and self.result or nil
    self.item = item
    self:SetTextSearchEntryHidden(true)
    self:SetListKeybinds(self.itemKeybinds)
    self:Read()
end

---Back from one item's sales to the root list, the cursor on that item.
function Screen:CloseItem()
    if not self.item then
        return
    end
    self.item = nil
    self:SetTextSearchEntryHidden(false)
    self:SetListKeybinds(self.rootKeybinds)
    local rootResult = self.rootResult
    self.rootResult = nil
    if rootResult then
        Query.Cancel(self.job)
        self.job = nil
        self.result = rootResult
        if rootResult.kind == "items" then
            self:ShowItems()
        else
            self:BuildList()
        end
    else
        self:Read()
    end
end

function Screen:CycleSort()
    local options = self.options
    if self:Kind() == "items" then
        options.itemSort = BrowseUtils.Next(QueryUtils.ITEM_SORTS, options.itemSort)
        -- The totals in hand hold every order: no new reading.
        if self.result and self.result.kind == "items" then
            self:ShowItems()
        else
            self:RefreshHeader()
            self:RefreshKeybinds()
        end
        return
    end
    options.saleSort = BrowseUtils.Next(QueryUtils.SALE_SORTS, options.saleSort)
    -- A sales list kept for the way back is in the old order.
    if self.rootResult and self.rootResult.kind == "sales" then
        self.rootResult = nil
    end
    self:Read()
end

function Screen:CyclePeriod()
    self.options.days = BrowseUtils.Next(BrowseUtils.DAYS, self.options.days)
    self.rootResult = nil
    self:Read()
end

function Screen:CycleGuild()
    -- Only guilds with sales in the ledger are worth a stop.
    local guildIds = {}
    for _, guildId in ipairs(Store.GuildIds()) do
        local record = Store.Record(guildId)
        if record and #record.blocks > 0 then
            guildIds[#guildIds + 1] = guildId
        end
    end
    self.options.guildId = BrowseUtils.NextGuild(guildIds, self.options.guildId)
    self.rootResult = nil
    self:Read()
end

function Screen:ToggleView()
    if self.item then
        return
    end
    self.options.view = BrowseUtils.Next(BrowseUtils.VIEWS, self.options.view)
    self:Read()
end

---The figures of the row the cursor is on, in the tooltip beside the list.
function Screen:RefreshTarget()
    local data = self.list:GetTargetData()
    local result = self.result
    if not (data and result and data.item) then
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
        return
    end
    local now = GetTimeStamp()
    local text
    if data.sale then
        text = TooltipUtils.SaleDetails(data.sale, GuildName(data.sale[6]), now)
    else
        local tscAverage = nil
        local key = Store.Item(data.item)
        local link = key and StoreUtils.LinkOfKey(key)
        if link and GSL.Tooltip then
            tscAverage = GSL.Tooltip.TscAverage(link)
        end
        text = TooltipUtils.ItemDetails(result.totals, data.item, now, tscAverage)
    end
    GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(GAMEPAD_RIGHT_TOOLTIP, data.itemName, text)
end

function Screen:RefreshHeader()
    local headerData, options, result = self.headerData, self.options, self.result
    local kind = self:Kind()
    if self.item then
        local _key, _quality, name = Store.Item(self.item)
        headerData.titleText = name ~= "" and name or GSL.displayName
    else
        headerData.titleText = GSL.displayName
    end
    headerData.data1HeaderText = "Period"
    headerData.data1Text = BrowseUtils.DaysLabel(options.days)
    headerData.data2HeaderText = "Guild"
    headerData.data2Text = GuildName(options.guildId)
    headerData.data3HeaderText = "Order"
    headerData.data3Text = kind == "items" and BrowseUtils.ITEM_SORT_LABELS[options.itemSort] or BrowseUtils.SALE_SORT_LABELS[options.saleSort]
    if self.job then
        headerData.data4HeaderText = "Reading"
        headerData.data4Text = self.progressText
    elseif result and result.kind == "items" then
        headerData.data4HeaderText = "Found"
        headerData.data4Text = BrowseUtils.CountText(math.min(#result.positions, BrowseUtils.MAX_ROWS), #result.positions, "item")
    elseif result then
        headerData.data4HeaderText = "Found"
        headerData.data4Text = BrowseUtils.CountText(#result.rows, result.total, "sale")
    else
        headerData.data4HeaderText = nil
        headerData.data4Text = nil
    end
    ZO_GamepadGenericHeader_Refresh(self.header, headerData)
end

-- The list is filled as the screen shows, not through the dirty flag.
function Screen:PerformUpdate()
    self.dirty = false
end

function Screen:OnShowing()
    ZO_Gamepad_ParametricList_Screen.OnShowing(self)
    GSL.SafeCall("OnShowing", function()
        self.item = nil
        self.rootResult = nil
        if self.options.guildId and not Store.Record(self.options.guildId) then
            self.options.guildId = nil
        end
        self:SetTextSearchEntryHidden(false)
        self.searchText = false -- unlike any search: the words in the box are put into effect again
        self:ApplySearchText()
        GSL.Log("screen showing: %s", GSL.MemText())
        self:Read()
    end)
end

function Screen:OnHiding()
    GSL.SafeCall("OnHiding", function()
        Query.Cancel(self.job)
        self.job = nil
        -- Rows, totals and the search's item set are held only while the screen is open.
        self.result = nil
        self.rootResult = nil
        self.allowed = nil
        self.item = nil
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    end)
end

function Screen:OnHide()
    ZO_Gamepad_ParametricList_Screen.OnHide(self)
    -- The next opening starts on a root list and its buttons.
    self.keybindStripDescriptor = self.rootKeybinds
end

function Screen:OnTargetChanged(list, targetData)
    if list ~= self.list then
        return
    end
    if not self.rebuilding and not self.item and targetData and targetData.item then
        self.rootAnchor = targetData.item
    end
    GSL.SafeCall("RefreshTarget", self.RefreshTarget, self)
end

-- ---------------------------------------------------------------- scene

local function CreateScreen()
    GSL.Log("creating the ledger screen; %s", GSL.MemText())
    local control = rawget(_G, Browse.CONTROL_NAME)
    if not control then
        -- The XML did not load: the same control from the stock template.
        control = CreateControlFromVirtual(Browse.CONTROL_NAME, GuiRoot, "ZO_Gamepad_ParametricList_Screen")
    end
    control:SetHidden(true)

    local scene = ZO_Scene:New(Browse.SCENE_NAME, SCENE_MANAGER)
    local createdScreen = Screen:New(control, scene)

    -- A plain list screen's fragments, in the order of the game's own.
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD)
    scene:AddFragment(ZO_SimpleSceneFragment:New(control))
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)

    screen = createdScreen
end

---@return boolean created the screen exists
local function EnsureScreen()
    if screen then
        return true
    end
    if creationError then
        return false
    end
    if not (rawget(_G, "ZO_Gamepad_ParametricList_Screen") and rawget(_G, "SCENE_MANAGER") and rawget(_G, "GAMEPAD_TOOLTIPS")) then
        creationError = "gamepad UI not available"
        return false
    end
    local ok, err = pcall(CreateScreen)
    if not ok then
        creationError = tostring(err)
        table.insert(GSL.diagnostics.errors, "CreateScreen: " .. creationError)
        GSL.Log("ERROR CreateScreen: %s", creationError)
        return false
    end
    return true
end

---Open the ledger screen.
---@param fromMenu boolean|nil opened from a menu: Back returns to that menu
---@return boolean opened
function Browse.Open(fromMenu)
    if not IsInGamepadPreferredMode() then
        GSL.Chat("the ledger is a gamepad screen; switch to gamepad mode to open it")
        return false
    end
    if not EnsureScreen() then
        GSL.Chat(GSL.Fmt("could not create the ledger screen: %s", tostring(creationError)))
        return false
    end
    if SCENE_MANAGER:IsShowing(Browse.SCENE_NAME) then
        return true
    end
    if fromMenu then
        SCENE_MANAGER:Push(Browse.SCENE_NAME)
    else
        SCENE_MANAGER:Show(Browse.SCENE_NAME)
    end
    return true
end

---@return boolean the ledger screen is up
function Browse.IsShowing()
    return screen ~= nil and SCENE_MANAGER:IsShowing(Browse.SCENE_NAME)
end

---@return string|nil
function Browse.GetCreationError()
    return creationError
end

---@return table|nil the screen object (tests)
function Browse.GetScreen()
    return screen
end

GSL.Browse = Browse
