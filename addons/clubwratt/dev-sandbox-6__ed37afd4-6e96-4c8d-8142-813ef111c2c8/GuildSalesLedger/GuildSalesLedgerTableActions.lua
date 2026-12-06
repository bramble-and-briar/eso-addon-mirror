-- GuildSalesLedgerTableActions.lua: the wide screen.
--
-- One table across quadrants 1 to 3, the item's own tooltip in the fourth: the game's sortable
-- gamepad list (ZO_GamepadInteractiveSortFilterList), the class its add-on browser and its guild
-- trader's results are, so moving, ordering and searching work as they do there.
--   rows      an icon, the name in its quality's colour, and up to seven figures (TableUtils.VIEW)
--   order     up from the first row to the column headers, sideways to one, the first button
--   source    up again to the dropdown (one guild or trader, or all) and the search box
--   views     the shoulders step through Items, Sales, Deals, Listings, Market and Scans (the
--             trader scans themselves, a row a trader: when, how much, whole or stopped early)
--   cut       the second button: the period, the deals' category, the market's price band
--   tooltip   the item as the game shows it, with the ledger's lines (TooltipActions) and, for a
--             listing or an item of the market, where it is listed and what it would leave
--   preview   L3 on a row the game can show in 3D (a furnishing, what a plan makes, gear), with
--             Preview Anywhere installed: that add-on's preview scene, and Back to the row left
-- The table has two places it shows in. Its own scene (Table.Open: from the settings page and
-- /gsl), and a guild trader's own scene (Table.OpenAtTrader: while a scan turns the trader's
-- pages, and on the item of a row of the trader's results), where it stands in for the trader's
-- screen without any scene being shown: see "inside a guild trader's scene" below.
-- What the views read is what the narrow list reads (BrowseActions, kept as the way back until
-- this one has been seen on the console): Query.Items / Sales and Finder.Deals / Listings /
-- Market, a few milliseconds a frame, held only while the screen is open. The options are shared.
--
-- The class is made on the first opening: where the base class or the controls are not there
-- (GuildSalesLedgerTable.xml did not load), Table.Open says no and Browse.Open shows the narrow list.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local QueryUtils = GSL.QueryUtils
local Query = GSL.Query
local BrowseUtils = GSL.BrowseUtils
local TableUtils = GSL.TableUtils

local Table = {}
Table.SCENE_NAME = "GuildSalesLedgerTableScene"
Table.CONTROL_NAME = "GuildSalesLedger_TableTopLevel"

local ROW_TEMPLATE = "GuildSalesLedger_TableRow"
local ROW_HEIGHT = 52           -- as the template's
local ROW_TYPE = 1
local NAME_KEY = "name"

local READING_TEXT = "Reading the ledger."
local READING_SCANS_TEXT = "Reading the trader scans."
local NO_MATCH_TEXT = "No sale matches."
local NO_DEAL_MATCH_TEXT = "No deal matches."
local NO_ITEM_MATCH_TEXT = "No item matches."
local NO_TRADER_MATCH_TEXT = "No trader matches."
-- A hiding this soon after Preview was pressed is the leaving for the preview: the rows are held.
local AWAY_MS = 2000

local screen = nil
local creationError = nil
local Screen = nil
-- While the table is up inside a guild trader's scene (Table.OpenAtTrader): { listed (the item it
-- was opened on; nil: the Market), cursor (the row of the trader's results the cursor was on),
-- hid (the trader's controls put out of sight: { control, fragment }), header (the trader's tab
-- bar was taken off the strip) }. nil anywhere else.
local atTrader = nil
local sceneWatched = false      -- the trader's scene is watched (Table.WatchTrader)
local TRADER_UP_MS = 1000       -- after a trader's scene has shown: its state is written, a piece left out of sight is mended
local LeaveTrader       -- defined with the scene, below

---@return boolean the Old views setting: Deals, Listings and the market by price band are stepped through, and not the one table
local function OldViews()
    return GSL.state.savedVars.oldViews == true
end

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

---@param column integer
---@return string the key of a column's header
local function KeyOf(column)
    return column == TableUtils.NAME and NAME_KEY or ("c" .. tostring(column))
end

---@param down boolean highest first
---@return boolean the game's word for it (its "down" is false, so no `and ... or` picks it)
local function OrderOf(down)
    if down then
        return ZO_SORT_ORDER_DOWN
    end
    return ZO_SORT_ORDER_UP
end

---@param key string
---@return integer|nil
local function ColumnOf(key)
    if key == NAME_KEY then
        return TableUtils.NAME
    end
    return tonumber(string.match(tostring(key), "^c(%d+)$"))
end

---The screen's options as saved. The Market's "seen within" was a slider of the settings page
---through 0.29.0 (hours); it is a dropdown of the table from 0.30.0, and a figure set there is
---taken over once, as the choice that holds it.
---@return table
local function SavedOptions()
    local options = GSL.Browse.Options()
    local saved = GSL.state.savedVars
    local hours = tonumber(saved.seenHours) or 0
    if hours > 0 then
        if not options.seenWithin then
            for _, choice in ipairs(GSL.FinderUtils.SEEN_CHOICES) do
                if not options.seenWithin and choice >= hours * 3600 then
                    options.seenWithin = choice
                end
            end
        end
        saved.seenHours = 0
    end
    return options
end

-- An accent as the table paints it: the game's own colour of the item quality it stands for
-- (TableUtils.ACCENT_QUALITY), asked once; its stand-in where the game does not answer.
local accents = {}
local function AccentColor(name)
    local color = accents[name]
    if not color then
        color = TableUtils.ACCENT_COLOR[name]
        local quality = TableUtils.ACCENT_QUALITY[name]
        if quality then
            local ok, r, g, b = pcall(GetInterfaceColor, INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, quality)
            if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
                color = { r, g, b }
            end
        end
        color = color or { 1, 1, 1 }    -- a name with no colour: white, the default
        accents[name] = color
    end
    return color[1], color[2], color[3], 1
end

local FILTER_GAP = 16           -- between two dropdowns of the Market's header
local FILTER_SEARCH_W = 330     -- the search box with its icon (zo_interactivesortfilterlist_gamepad.xml: 262 + 10 + 48), and a gap
local FILTER_W_MIN, FILTER_W_MAX, FILTER_W_UNKNOWN = 200, 350, 280

local function DefineScreen()
    Screen = ZO_GamepadInteractiveSortFilterList:Subclass()

    function Screen:Initialize(control)
        self.options = SavedOptions()
        self.sold = nil          -- the item whose sales are listed: { key, quality, name, gear, item }; nil on a view
        self.item = nil          -- that item in the ledger, where the ledger holds it (sold.item)
        self.listed = nil        -- the item whose listings over every scan are listed: { key, quality, name, item }; nil on a view. One of the two at most.
        self.listedSort = nil    -- the order of those listings: { column, down }
        self.searchText = nil    -- the search in effect, its words joined
        self.searchWords = nil
        self.allowed = nil       -- the ledger's items whose name holds every word
        self.job = nil           -- the reading under way
        self.progressText = ""
        self.progress = 0        -- how far it is, 0 to 1
        self.extras = nil        -- the tabs and the bar over the header (Screen:Extras)
        self.result = nil        -- what the reading brought: { kind, rows, total, totals, summary }
        self.entries = nil       -- its rows as the table holds them (TableUtils.Entry)
        self.kind = nil          -- the kind of rows in hand
        self.ctx = nil           -- what a cell's text is made with
        self.shown, self.matched = 0, 0
        self.root = nil          -- the view's rows, kept while one item's sales are listed
        self.pendingSource = nil -- the dropdown's choice, taken when the dropdown closes
        self.keepFocus = false   -- the reading under way was asked for from the headers
        self.jumped = false      -- the cursor came to the search box by D-pad right: it goes back to the rows after
        self.returnToRows = false
        ZO_GamepadInteractiveSortFilterList.Initialize(self, control)
        self.sourceDropdown = self.filterDropdown
        GSL.SafeCall("TableCategoryDropdown", function() self:MakeCategoryDropdown() end)
        self:SetMasterList({})
        self:SetEmptyText("")
        if self.searchEdit and self.searchEdit.SetDefaultText then
            self.searchEdit:SetDefaultText("Search names")
        end
        -- The base class's fragment fades, and the closure that ends its fade would be born here,
        -- on this add-on's stack, and could be the one that completes this scene's hiding and so
        -- starts the next scene's showing. An instant fragment has none: the game's own (the
        -- background's) finish the transition.
        local fragment = ZO_SimpleSceneFragment:New(control)
        fragment:RegisterCallback("StateChange", function(_oldState, newState)
            if newState == SCENE_FRAGMENT_SHOWING then
                self:OnShowing()
            elseif newState == SCENE_FRAGMENT_SHOWN then
                self:OnShown()
            elseif newState == SCENE_FRAGMENT_HIDING then
                self:OnHiding()
            elseif newState == SCENE_FRAGMENT_HIDDEN then
                self:OnHidden()
            end
        end)
        self.listFragment = fragment
    end

    function Screen:InitializeSortFilterList(...)
        ZO_GamepadInteractiveSortFilterList.InitializeSortFilterList(self, ...)
        ZO_ScrollList_AddDataType(self.list, ROW_TYPE, ROW_TEMPLATE, ROW_HEIGHT, function(control, entry)
            GSL.SafeCall("TableRow", self.SetupRow, self, control, entry)
        end)
    end

    ---The deals' dropdown: the game's dropdown of checkboxes, in the place of the one dropdown the
    ---list has. Both sit in the list's filter control; the view says which is seen and which the
    ---list's own code drives (it asks for `self.filterDropdown` at each use). Where it cannot be
    ---made, the deals keep the plain dropdown and pick one category.
    function Screen:MakeCategoryDropdown()
        local parent = self.filterControl
        local single = parent and parent:GetNamedChild("Dropdown")
        if not (single and rawget(_G, "ZO_MultiSelection_ComboBox_Data_Gamepad") and rawget(_G, "ZO_ComboBox_Base")) then
            return
        end
        local control = CreateControlFromVirtual("$(parent)Categories", parent, "ZO_MultiSelection_ComboBox_Gamepad")
        control:SetAnchorFill(parent)
        control:SetHidden(true)
        local dropdown = ZO_ComboBox_ObjectFromContainer(control)
        dropdown:SetSortsItems(false)
        dropdown:SetSelectedColor(ZO_DISABLED_TEXT)
        dropdown:SetNoSelectionText("All Categories")
        dropdown:SetMultiSelectionTextFormatter("<<1[$d Categories/$d Category/$d Categories]>>")
        -- As the list does for its own dropdown: closed, the cursor is on the filters again.
        dropdown:SetDeactivatedCallback(function()
            self.filterSwitcher:Activate()
            self:OnFilterDeactivated()
        end)
        self.sourceControl, self.categoryControl, self.categoryDropdown = single, control, dropdown
    end

    ---The Market's header has three dropdowns (0.30.0; the user, 2026-12-06: "you can make
    ---numerous dropdown filters at the top ... put the category of what it is in its own filter
    ---... make a filter for last seen"): the kinds (the list's own place), the categories and when
    ---last seen, then the search box. The two more are made here, as the list makes its own
    ---(the template of its dropdown, an entry of its filters' focus each), before the search box
    ---joins the focus, so left and right step through them in the order they stand in. They
    ---stand where the title did: the Market has none there (its name is in the tabs over it).
    ---From the game's source (zo_interactivesortfilterlist_gamepad.lua:205-260, its .xml:44-80);
    ---not seen on a console.
    function Screen:InitializeSearchFilter()
        GSL.SafeCall("TableMoreFilters", function() self:MakeMoreFilters() end)
        ZO_GamepadInteractiveSortFilterList.InitializeSearchFilter(self)
        self.searchIndex = 2 + #(self.more or {})   -- the search box's place among the filters (JumpToSearch)
    end

    function Screen:MakeMoreFilters()
        local header, first = self.contentHeader, self.filterControl
        if not (header and first and self.filterSwitcher and rawget(_G, "ZO_MultiSelection_ComboBox_Data_Gamepad") and rawget(_G, "ZO_ComboBox_Base")) then
            GSL.Log("table: the Market's two dropdowns more not made: the header is not as expected")
            return
        end
        self.more = {}
        local function Make(name, boxes, after)
            local control = CreateControlFromVirtual("GuildSalesLedger_Table" .. name, header, "ZO_GamepadInteractiveFilterDropdown")
            control:ClearAnchors()
            control:SetAnchor(BOTTOMLEFT, after, BOTTOMRIGHT, FILTER_GAP, 0)
            control:SetHidden(true)
            local single = control:GetNamedChild("Dropdown")
            local dropdown
            if boxes then
                local multi = CreateControlFromVirtual("$(parent)Boxes", control, "ZO_MultiSelection_ComboBox_Gamepad")
                multi:SetAnchorFill(control)
                single:SetHidden(true)
                dropdown = ZO_ComboBox_ObjectFromContainer(multi)
            else
                dropdown = ZO_ComboBox_ObjectFromContainer(single)
            end
            dropdown:SetSortsItems(false)
            dropdown:SetSelectedColor(ZO_DISABLED_TEXT)
            local filter = { name = name, control = control, dropdown = dropdown, pending = nil, data = nil }
            dropdown:SetDeactivatedCallback(function()
                self.filterSwitcher:Activate()
                self:OnMoreFilterClosed(filter)
            end)
            -- Joined to the focus only once whole: a dropdown half made is no place for the cursor.
            filter.entry = {
                callback = function()
                    if control:IsHidden() then
                        return      -- the view was left with the cursor on it: nothing to open
                    end
                    self.filterSwitcher:Deactivate()
                    dropdown:Activate()
                end,
                activate = function() dropdown:SetSelectedColor(ZO_SELECTED_TEXT) end,
                deactivate = function() dropdown:SetSelectedColor(ZO_DISABLED_TEXT) end,
                highlight = control:GetNamedChild("Highlight"),
                canFocus = function() return not control:IsHidden() end,
            }
            self.filterSwitcher:AddEntry(filter.entry)
            self.more[#self.more + 1] = filter
            return filter
        end
        self.categoryFilter = Make("CategoryFilter", true, first)
        self.seenFilter = Make("SeenFilter", false, self.categoryFilter.control)
        GSL.Log("table: the Market's two dropdowns more made")
    end

    ---The dropdowns' widths: three and the search box across the header in the Market; the
    ---list's own alone, as wide as the game makes it, in every other view.
    function Screen:LayoutFilters()
        local trade = self:Kind() == "trade" and self.seenFilter ~= nil
        local width = FILTER_W_MAX
        if trade then
            local across = self.contentHeader:GetWidth()
            width = type(across) == "number" and across > 0 and math.floor((across - FILTER_SEARCH_W - 2 * FILTER_GAP) / 3) or FILTER_W_UNKNOWN
            width = math.max(FILTER_W_MIN, math.min(FILTER_W_MAX, width))
        end
        for _, filter in ipairs(self.more or {}) do
            filter.control:SetHidden(not trade)
            -- The cursor left on one that is going out of sight (a shoulder pressed at the top) goes to the first.
            if not trade and self.filterSwitcher:GetFocusItem() == filter.entry then
                self.filterSwitcher:SetFocusByIndex(1)
            end
        end
        if width ~= self.filterWidth then
            self.filterWidth = width
            self.filterControl:SetWidth(width)
            for _, filter in ipairs(self.more or {}) do
                filter.control:SetWidth(width)
            end
        end
    end

    ---The categories' ticks and the choices of when last seen, as the options have them.
    function Screen:RefreshMoreFilters()
        self:LayoutFilters()
        if not (self:Kind() == "trade" and self.seenFilter) then
            return
        end
        local FinderUtils, options = GSL.FinderUtils, self.options
        -- The categories: boxes of three states, as the kinds' (RefreshDropdown).
        local filter = self.categoryFilter
        local data = ZO_MultiSelection_ComboBox_Data_Gamepad:New()
        for _, category in ipairs(FinderUtils.CATEGORIES) do
            if category ~= "all" then
                local label = FinderUtils.CATEGORY_LABELS[category]
                local state = FinderUtils.TickOf(options.categories, category)
                local entry
                entry = ZO_ComboBox_Base:CreateItemEntry(FinderUtils.TickLabel(label, state), function(comboBox)
                    filter.pending = true
                    entry.name = FinderUtils.TickLabel(label, entry.tick)
                    local control = type(comboBox) == "table" and type(comboBox.itemDataToControl) == "table" and comboBox.itemDataToControl[entry] or nil
                    if control and control.nameControl then
                        control.nameControl:SetText(entry.name)
                    end
                end)
                entry.category, entry.tick = category, state
                data:AddItem(entry)
                if state then
                    data:SetItemSelected(entry, true)
                end
            end
        end
        function data:ToggleItemSelected(item)
            item.tick = FinderUtils.NextTick(item.tick)
            self:SetItemSelected(item, item.tick ~= nil)
        end
        filter.data = data
        filter.dropdown:SetNoSelectionText("All Categories")
        filter.dropdown:SetMultiSelectionTextFormatter("<<1[$d Categories/$d Category/$d Categories]>>")
        filter.dropdown:LoadData(data)
        -- When last seen: one of them.
        local seen = self.seenFilter
        local IGNORE_CALLBACK = true
        seen.dropdown:ClearItems()
        seen.dropdown:AddItem(seen.dropdown:CreateItemEntry(FinderUtils.SeenLabel(nil), function()
            seen.pending = { within = nil }
        end))
        local selected = 1
        for index, choice in ipairs(FinderUtils.SEEN_CHOICES) do
            seen.dropdown:AddItem(seen.dropdown:CreateItemEntry(FinderUtils.SeenLabel(choice), function()
                seen.pending = { within = choice }
            end))
            if options.seenWithin == choice then
                selected = index + 1
            end
        end
        seen.dropdown:SelectItemByIndex(selected, IGNORE_CALLBACK)
    end

    ---One of the two dropdowns more closed: what was chosen in it is taken.
    ---@param filter table
    function Screen:OnMoreFilterClosed(filter)
        local pending = filter.pending
        filter.pending = nil
        if not pending or self:Kind() ~= "trade" then
            return
        end
        GSL.SafeCall("TableMoreFilter", function()
            local options = self.options
            if filter == self.seenFilter then
                if options.seenWithin ~= pending.within then
                    options.seenWithin = pending.within
                    GSL.Count("tableSeenFilterSet")
                    self:Read()
                end
                return
            end
            local ticked = {}
            for _, entry in ipairs(filter.data:GetAllItems()) do
                if filter.data:IsItemSelected(entry) then
                    ticked[#ticked + 1] = GSL.FinderUtils.TickText(entry.category, entry.tick or "in")
                end
            end
            self:SetTrade(options.kinds, {}, ticked)
        end)
    end

    ---Show the dropdown the view has: the categories' checkboxes on Deals, the guilds or traders elsewhere.
    ---@return boolean checkboxes the dropdown on show is the categories'
    function Screen:UseDropdown()
        GSL.SafeCall("TableMoreFiltersShown", function() self:RefreshMoreFilters() end)
        local dropdown = self.categoryDropdown
        if not dropdown then
            return false
        end
        local checkboxes = self:Kind() == "deals" or self:Kind() == "market" or self:Kind() == "trade"
        self.filterDropdown = checkboxes and dropdown or self.sourceDropdown
        self.categoryControl:SetHidden(not checkboxes)
        -- Not hidden: the list lets the cursor onto the filters only while its own dropdown is not.
        self.sourceControl:SetAlpha(checkboxes and 0 or 1)
        return checkboxes
    end

    ---D-pad right on a row: the cursor goes to the search box and the text entry opens; with the
    ---words set it is back on the rows. The press is a button of the rows' strip (the game's own
    ---"D-pad Right" binding), not a look at the pad: the game reads the pad with a private call.
    function Screen:JumpToSearch()
        if not (self.filtersFocalArea and self.filterSwitcher and self.searchEdit) or self:Drilled() then
            return
        end
        self:ActivateFocusArea(self.filtersFocalArea)
        self.filterSwitcher:SetFocusByIndex(self.searchIndex or 2)      -- the search box is the last of the filters
        self.jumped = true
        self.searchEdit:TakeFocus()
        GSL.Count("tableSearchJumps")
    end

    -- ------------------------------------------------------------ buttons

    function Screen:InitializeKeybinds()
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
        -- The left stick's click: the right one clears the filters, as at a guild trader (0.21.0;
        -- before that Preview was on the right, as Preview Anywhere has it in the bank).
        local function PreviewButton()
            return {
                name = "Preview",
                keybind = "UI_SHORTCUT_LEFT_STICK",
                -- Not inside a trader: a preview is a scene that is not the trader's, and going to it would end the visit (and a scan).
                visible = Visible(function() return self:PreviewLink() ~= nil and not Table.IsOverTrader() end),
                callback = GSL.Guard("TablePreview", function() self:Preview() end),
            }
        end
        local function CutButton()
            return {
                name = Named(function() return self:CutLabel() end),
                keybind = "UI_SHORTCUT_SECONDARY",
                visible = Visible(function() return self:CutLabel() ~= nil end),
                callback = GSL.Guard("TableCut", function() self:CycleCut() end),
            }
        end
        -- On a row, the second button is the row's item over every scan: how many listings of it
        -- there are and where (the user, 2026-12-05: "hold Square to search for that item in all
        -- of our market listings ... so that I can hold Square to see if it's actually a deal").
        -- A press, not a hold: the button has nothing else to do on a row.
        -- Held, as at a trader, where holding the same button searches for the row's item (the
        -- game's Search From Item is this shortcut; the user, 2026-12-05: "it should be holding
        -- Square because that's when you're using a guild trader").
        local function ListedButton()
            return {
                name = "Where Listed",
                keybind = "UI_SHORTCUT_QUATERNARY",
                visible = Visible(function() return self:TargetListed() ~= nil end),
                callback = GSL.Guard("TableOpenListed", function() self:OpenListed() end),
            }
        end

        -- A view's rows. Back is the game's own button: leaving the screen runs on the game's stack.
        self.rootKeybinds =
        {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = Named(function() return self.kind == "scans" and "Its Listings" or "View Sales" end),
                keybind = "UI_SHORTCUT_PRIMARY",
                visible = Visible(function() return self:TargetTrader() ~= nil or self:TargetSold() ~= nil end),
                callback = GSL.Guard("TableOpenItem", function()
                    if self:TargetTrader() then
                        self:OpenTrader()
                    else
                        self:OpenItem()
                    end
                end),
            },
            ListedButton(),
            PreviewButton(),
            -- D-pad right: to the search box (no button is drawn for it).
            {
                name = "Search",
                keybind = "UI_SHORTCUT_INPUT_RIGHT",
                ethereal = true,
                callback = GSL.Guard("TableJumpToSearch", function() self:JumpToSearch() end),
            },
            KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
        }
        -- One item's sales or its listings: the first button goes from the one to the other (the
        -- user, 2026-12-05: "that view can toggle between where it's listed and sales. I should
        -- be able to click X on it"), the shoulders to the views, Back returns to where it was
        -- opened from. The held button opens the listings from the sales as it does on a row.
        self.itemKeybinds =
        {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = Named(function() return self.listed and "View Sales" or "Where Listed" end),
                keybind = "UI_SHORTCUT_PRIMARY",
                visible = Visible(function() return self:Drilled() end),
                callback = GSL.Guard("TableToggleItem", function() self:ToggleItem() end),
            },
            ListedButton(),
            PreviewButton(),
        }
        ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.itemKeybinds, GAME_NAVIGATION_TYPE_BUTTON, GSL.Guard("TableCloseItem", function() self:CloseItem() end))

        -- Back alone, for a showing on which the game's list could not be made active (OnShowing).
        self.rescueKeybinds = { alignment = KEYBIND_STRIP_ALIGN_LEFT, KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor() }
        self.rescued = nil      -- the group on the strip, while it is

        self.keybindStripDescriptor = self.rootKeybinds
        local before = #self.rootKeybinds
        -- The base adds the triggers (first row, last row) to the rows' buttons and gives each of
        -- the three places the cursor can be (dropdown and search, headers, rows) its buttons.
        ZO_GamepadInteractiveSortFilterList.InitializeKeybinds(self)
        for index = before + 1, #self.rootKeybinds do
            self.itemKeybinds[#self.itemKeybinds + 1] = self.rootKeybinds[index]
        end


        -- At the top (the dropdown and the search box, the headers) the second button steps the
        -- view's cut: the period, the category, the price band. On a row it is the row's item.
        -- With one item open, the same button held goes from its sales to its listings and
        -- back: an empty table has no row for the first button (the cursor is up here).
        local function ToggleButton()
            return {
                name = Named(function() return self.listed and "View Sales" or "Where Listed" end),
                keybind = "UI_SHORTCUT_QUATERNARY",
                visible = Visible(function() return self:Drilled() end),
                callback = GSL.Guard("TableToggleItemFromTop", function() self:ToggleItem() end),
            }
        end
        if self.filtersFocalArea then
            self.filtersFocalArea:AppendKeybind(CutButton())
            self.filtersFocalArea:AppendKeybind(ToggleButton())
        end
        if self.headersFocalArea then
            self.headersFocalArea:AppendKeybind(CutButton())
            self.headersFocalArea:AppendKeybind(ToggleButton())
        end
        -- Wherever the cursor is: the shoulders through the views.
        -- From one item's sales or listings too (the user, 2026-12-05: "I should also be able to
        -- still switch to the full marketplace ... Those views should be interchangeable, pretty
        -- much no matter what view we're in"): there the right shoulder is the view the item was
        -- opened over (the Market, as a rule), the left one the view before it.
        -- With two views in the ring (the Market and the scans) both shoulders would name the
        -- same one: the left one is left out there.
        -- (0.30.0: the Market and the scans are two tabs, the left shoulder to the one on the
        -- left and the right to the one on the right, and a shoulder with nowhere to go is off
        -- the strip: TableUtils.StepTab. The old views are a ring still.)
        local function ViewButton(keybind, step)
            return {
                name = Named(function() return BrowseUtils.VIEW_LABELS[self:ViewAt(step)] or "" end),
                keybind = keybind,
                visible = Visible(function()
                    if not OldViews() then
                        return self:ViewAt(step) ~= nil
                    end
                    return step > 0 or self:ViewAt(-1) ~= self:ViewAt(1)
                end),
                callback = GSL.Guard("TableStepView", function() self:StepView(step) end),
            }
        end
        for _, button in ipairs({ ViewButton("UI_SHORTCUT_LEFT_SHOULDER", -1), ViewButton("UI_SHORTCUT_RIGHT_SHOULDER", 1) }) do
            self:AddUniversalKeybind(button)
            self.itemKeybinds[#self.itemKeybinds + 1] = button
        end
        -- Wherever the cursor is: the right stick's click clears every filter, the words typed
        -- too, as it does at a guild trader (the user, 2026-12-05: "if I press R3, it should
        -- clear all the filters ... That means it should also clear the filter text").
        -- On the strip whether or not a filter is set (the user, 2026-12-06: "R3 needs to be
        -- shown as a hotkey"): a button that shows only once it has work is not found.
        self:AddUniversalKeybind({
            name = "Clear Filters",
            keybind = "UI_SHORTCUT_RIGHT_STICK",
            visible = Visible(function() return not self:Drilled() end),
            callback = GSL.Guard("TableClearFilters", function() self:ClearFilters() end),
        })
        -- Inside a trader with a scan turning its pages: the third button stops the scan, as the
        -- same button does on the trader's own results (there Back stops it too; here Back
        -- leaves the table and the scan runs on). On one item's rows as well.
        local stopScan = {
            name = "Stop Scan",
            keybind = "UI_SHORTCUT_TERTIARY",
            visible = Visible(function() return Table.IsOverTrader() and GSL.Scan.IsScanning() end),
            callback = GSL.Guard("TableStopScan", function()
                GSL.Scan.Stop()
                self:RefreshStatus()
                self:UpdateKeybinds()
            end),
        }
        self:AddUniversalKeybind(stopScan)
        self.itemKeybinds[#self.itemKeybinds + 1] = stopScan

        -- Inside a guild trader's scene the game's Back would hide that scene, which is the visit
        -- itself: there Back takes the table off the trader's screen. The same buttons otherwise
        -- (made last: the buttons added wherever the cursor is are in the view's group by now).
        local leaveTrader = GSL.Guard("TableLeaveTrader", function() Table.CloseAtTrader() end)
        local gameBack = KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor()
        self.traderKeybinds = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
        for _, descriptor in ipairs(self.rootKeybinds) do
            if descriptor ~= gameBack then
                self.traderKeybinds[#self.traderKeybinds + 1] = descriptor
            end
        end
        ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.traderKeybinds, GAME_NAVIGATION_TYPE_BUTTON, leaveTrader)
        self.traderRescueKeybinds = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
        ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.traderRescueKeybinds, GAME_NAVIGATION_TYPE_BUTTON, leaveTrader)
    end

    ---@return table the rows' buttons of a view, as the place the table shows in has them
    function Screen:RootKeybinds()
        return atTrader and self.traderKeybinds or self.rootKeybinds
    end

    ---@return boolean a word is typed or a tick is set
    function Screen:HasFilters()
        local options = self.options
        if self.searchText ~= nil or (self.searchEdit and (self.searchEdit:GetText() or "") ~= "") then
            return true
        end
        return self:Kind() == "trade" and (#options.kinds + #options.categories > 0 or options.seenWithin ~= nil)
    end

    ---Every filter off: the words typed and, in the Market, the ticks.
    function Screen:ClearFilters()
        local options = self.options
        if self.searchEdit and (self.searchEdit:GetText() or "") ~= "" then
            self.searchEdit:SetText("")
        end
        local words = self:ApplySearchText()
        if words then
            self.root = nil
        end
        local kind = self:Kind()
        local ticks = kind == "trade" and (#options.kinds + #options.categories > 0 or options.seenWithin ~= nil)
        if ticks then
            options.kinds, options.prices, options.categories, options.seenWithin = {}, {}, {}, nil
            GSL.FinderUtils.Normalize(options)
        end
        GSL.Count("tableFiltersCleared")
        if not (words or ticks) then
            return
        end
        -- As when the search box is left: the deals, the old market and the scans are cut from
        -- the rows in hand, the others are read by the words.
        if not ticks and (kind == "deals" or kind == "market" or kind == "scans") then
            if self:InHand() then
                self:RefreshFilters()
            elseif not self.job then
                self:Read()
            end
        else
            self:Read()
        end
        self:RefreshDropdown()
        KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybindStripDescriptor)
    end

    -- Back from the headers or the search box: out of an item's sales first, then off the screen
    -- (inside a trader: off the trader's screen, which stays).
    function Screen:GetBackKeybindCallback()
        return GSL.Guard("TableBack", function()
            if self:Drilled() then
                self:CloseItem()
            elseif atTrader then
                Table.CloseAtTrader()
            else
                SCENE_MANAGER:HideCurrentScene()
            end
        end)
    end

    ---The rows' buttons: a view's, or one item's sales'.
    ---@param group table
    function Screen:SetRowKeybinds(group)
        if self.keybindStripDescriptor == group then
            return
        end
        self.keybindStripDescriptor = group
        self.panelFocalArea:SetKeybindDescriptor(group)
    end

    -- ------------------------------------------------------------ what is shown

    ---@return boolean one item's sales or its listings are on show, not a view
    function Screen:Drilled()
        return self.sold ~= nil or self.listed ~= nil
    end

    ---@return string "items", "sales", "deals", "listings", "market", "scans", "itemSales" or "itemListings"
    function Screen:Kind()
        if self.listed then
            return "itemListings"
        elseif self.sold then
            return "itemSales"
        end
        return self.options.view
    end

    ---@return integer column, boolean down the order of the view on show
    function Screen:Sort()
        local kind = self:Kind()
        if kind == "itemListings" then
            -- Not kept: one item's listings open cheapest for one first every time.
            local sort = self.listedSort or { TableUtils.DefaultSort(kind) }
            return sort[1], sort[2]
        end
        local sort = self.options.tableSort[kind == "itemSales" and "sales" or kind]
        return sort[1], sort[2]
    end

    ---@return table what the rows in hand are cut by
    function Screen:Cut()
        local options = self.options
        -- The deals and the market are cut by the categories ticked (the deals by Fast Sellers
        -- too): which trader has a thing is a column or the tooltip's, not a choice.
        local kind = self:Kind()
        if kind == "deals" or kind == "market" then
            local ticked, fast = GSL.FinderUtils.Ticks(options.categories, kind == "deals")
            return { categories = ticked, fast = fast, bands = kind == "market" and options.bands or nil, words = self.searchWords }
        end
        return { traderId = options.traderId, words = self.searchWords }
    end

    ---@return string|nil the second button's name at the top: the period, the category or the price band; nil where the view has no cut
    function Screen:CutLabel()
        local kind, options = self:Kind(), self.options
        if kind == "deals" then
            return GSL.FinderUtils.CategoriesLabel(options.categories, true)
        elseif kind == "market" then
            return GSL.FinderUtils.BandsLabel(options.bands)
        elseif kind == "trade" then
            return GSL.FinderUtils.KindsLabel(options.kinds)
        elseif kind == "listings" or kind == "scans" or kind == "itemListings" then
            return nil
        end
        return BrowseUtils.DaysLabel(options.days)
    end

    ---@return integer|nil the trader of the row the cursor is on, on the scans' table
    function Screen:TargetTrader()
        local entry = self:GetSelectedData()
        if entry and not self:Drilled() and self.kind == "scans" then
            return entry.row.guildId
        end
        return nil
    end

    ---@return table|nil the item whose listings the second button opens: the row's the cursor is on, or the one whose sales are on show; { key, quality, name, item }
    function Screen:TargetListed()
        if self.listed then
            return nil
        end
        local sold = self.sold
        if sold then
            return { key = sold.key, quality = sold.quality, name = sold.name, gear = sold.gear, item = sold.item }
        end
        local entry = self:GetSelectedData()
        if not (entry and entry.key) or self.kind == "scans" then
            return nil
        end
        -- Gear of one name is one row of the Market (FinderUtils.GearName): its listings are every kind's.
        return { key = entry.key, quality = entry.quality, name = entry.name, gear = type(entry.row) == "table" and entry.row.gear or nil }
    end

    ---Its Listings: what the scan of the row's trader holds.
    function Screen:OpenTrader()
        local traderId = self:TargetTrader()
        if not traderId then
            return
        end
        self.options.traderId = traderId
        self.options.view = "listings"
        self.root = nil
        self:ApplyView()
        self:Read()
    end

    ---@return boolean the rows of the view on show are in hand
    function Screen:InHand()
        return self.job == nil and self.entries ~= nil and self.kind == self:Kind()
    end

    ---The item whose sales the first button opens: the row's the cursor is on, or the one whose
    ---listings are on show. Any item has them: what the ledger holds of it (`item`, its place
    ---there, where it holds it) and its listings that went between scans (Finder.GoneSales).
    ---@return table|nil { key, quality, name, gear: string|nil, item: integer|nil }
    function Screen:TargetSold()
        if self.sold then
            return nil
        end
        local listed = self.listed
        if listed then
            if listed.item == nil then
                listed.item = GSL.Finder.LedgerItem(listed) or false
            end
            return { key = listed.key, quality = listed.quality, name = listed.name, gear = listed.gear, item = listed.item or nil }
        end
        local entry = self:GetSelectedData()
        if not (entry and entry.key) then
            return nil
        end
        local kind, row = self.kind, entry.row
        local item
        if kind == "scans" then
            return nil
        elseif kind == "items" then
            item = row
        elseif kind == "sales" then
            item = row[1] or nil
        else
            -- Asked of the ledger once per row (the game is asked about the item: the cursor is on it).
            if row.ledgerItem == nil then
                row.ledgerItem = GSL.Finder.LedgerItem(row) or false
            end
            item = row.ledgerItem or nil
        end
        return { key = entry.key, quality = entry.quality, name = entry.name, gear = type(row) == "table" and row.gear or nil, item = item }
    end

    ---@return table what a row's values and a cell's text are made with
    function Screen:Context()
        local result = self.result
        return {
            now = GetTimeStamp(),
            totals = result and result.totals or nil,
            item = Store.Item,
            guildName = GuildName,
            traderName = GSL.Finder.TraderName,
            traderLabel = GSL.Finder.TraderLabel,
            scannedAt = function(traderId)
                local record = GSL.Scan.Record(traderId)
                return record and record.at or nil
            end,
            sellerName = function(row)
                if row.sellerName then
                    return row.sellerName   -- a listing a scan under way has passed (Finder.LiveListings)
                end
                local record = GSL.Scan.Record(row.trader)
                return record and record.sellers[row.seller] or ""
            end,
        }
    end

    ---@return string what an empty table says
    function Screen:EmptyText()
        local kind = self:Kind()
        if kind == "itemListings" then
            if self.job then
                return READING_SCANS_TEXT
            end
            return GSL.Finder.Summary(nil) == 0 and GSL.FinderUtils.NO_SCANS_TEXT or "None of the scans kept lists this item."
        end
        if kind == "trade" then
            if self.job then
                return READING_SCANS_TEXT
            end
            if GSL.Finder.Summary(nil) == 0 then
                return GSL.FinderUtils.NO_SCANS_TEXT
            end
            local result = self:InHand() and self.result or nil
            if result and result.summary and result.summary.noRoom then
                return result.summary.noRoom
            end
            local options = self.options
            return #options.kinds + #options.prices + #options.categories > 0 and "No item listed matches the ticks at the top." or NO_ITEM_MATCH_TEXT
        end
        if kind == "scans" then
            if #GSL.Scan.GuildIds() > 0 then
                return NO_TRADER_MATCH_TEXT
            end
            local waiting = GSL.Scan.WaitText()
            return GSL.FinderUtils.NO_SCANS_TEXT .. (waiting and (" " .. waiting) or "")
        end
        if BrowseUtils.IsScanView(kind) then
            if self.job then
                return READING_SCANS_TEXT
            end
            -- An empty table of the scans also says where add-on memory keeps one from being made.
            local waiting = GSL.Scan.WaitText()
            local function With(text)
                return text .. (waiting and (" " .. waiting) or "")
            end
            local result = self:InHand() and self.result or nil
            if GSL.Finder.Summary(nil) == 0 then
                return With(GSL.FinderUtils.NO_SCANS_TEXT)
            end
            if kind == "deals" and result then
                if #result.rows == 0 then
                    local summary = result.summary
                    return With(GSL.FinderUtils.NoDealText(summary.scans, summary.listings, GSL.Deals.Threshold(), summary.tsc + summary.guild > 0))
                end
                return With(NO_DEAL_MATCH_TEXT)
            end
            if kind == "market" and result then
                if #result.rows == 0 then
                    return With(GSL.FinderUtils.NoMarketText(GSL.FinderUtils.BandsLabel(self.options.bands), result.summary.scans))
                end
                return With(NO_ITEM_MATCH_TEXT)
            end
            return With(GSL.FinderUtils.NO_LISTING_TEXT)
        end
        if self.job then
            return READING_TEXT
        end
        if kind == "itemSales" then
            return GSL.Fmt("No sale of it in your guilds and no listing of it gone between scans in %s.", string.lower(BrowseUtils.DaysLabel(self.options.days)))
        end
        local sales = Store.Totals()
        if sales == 0 then
            return "No sales in the ledger yet. It fills from your guilds' trader history: " .. GSL.Capture.StateText() .. "."
        end
        return NO_MATCH_TEXT
    end

    -- The base's hook: the rows of the table, from the entries in hand. They are put in order
    -- here, not in SortScrollList, since which rows a long list shows depends on the order.
    function Screen:FilterScrollList()
        local scrollData = ZO_ScrollList_GetDataList(self.list)
        ZO_ClearNumericallyIndexedTable(scrollData)
        self.shown, self.matched = 0, 0
        if self:InHand() then
            local column, down = self:Sort()
            local shown, matched = TableUtils.Show(self.kind, self.entries, self:Cut(), column, down, TableUtils.MAX_ROWS)
            for index, entry in ipairs(shown) do
                scrollData[index] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, entry)
            end
            self.shown, self.matched = #shown, matched
        end
        if #scrollData == 0 then
            -- Only an empty table shows the text, and working it out asks about the guilds' scans.
            self:SetEmptyText(self:EmptyText())
        end
        self:RefreshStatus()
    end

    function Screen:SortScrollList()
    end

    function Screen:CommitScrollList()
        ZO_GamepadInteractiveSortFilterList.CommitScrollList(self)
        -- The base words an empty filtered list itself: this table's words say why it is empty.
        if self.emptyRow and not self.emptyRow:IsHidden() and self.emptyRowMessage then
            self.emptyRowMessage:SetText(self.emptyText or "")
        end
        -- (Rows a scan gave were taken in around the cursor's row, which is as it was: Weave.)
        if not (self.tooltipKept and self.tooltipKept == self:GetSelectedData()) then
            self:UpdateTooltip()
        end
        self:UpdateKeybinds()
    end

    -- ------------------------------------------------------------ the tabs and the bar
    -- Two things of the ledger's own over the game's header (the user, 2026-12-06: "the tabs
    -- should be clear at the top somehow, and when scanning and rerendering the table there
    -- need to be progress bars somehow"): a line of tabs in the room over the title (the
    -- title's container is 96 high, the title and the boxes beside it stand on its floor),
    -- and a bar in the gap between the header and the column names: white as far as a
    -- reading is, gold as far as a scan under the table is. Children of the list's
    -- container, not of the header, which sizes itself by its children. From the game's
    -- source; not seen on a console.
    local BAR_HEIGHT = 8
    -- (A reading's bar is the blue of an item of that quality, 0.30.0; the user, 2026-12-06: "the
    -- default white loading bar should be a blue color, kind of like the blue that's used on
    -- items of a certain quality". The gold of a scan stands.)
    local BAR_SCAN, BAR_SCAN_NO_SIZE, BAR_TRACK = { 1, 0.84, 0.25, 1 }, { 1, 0.84, 0.25, 0.3 }, { 0, 0, 0, 0.6 }
    local KEY_NAMES = { UI_SHORTCUT_LEFT_SHOULDER = "LB", UI_SHORTCUT_RIGHT_SHOULDER = "RB", UI_SHORTCUT_PRIMARY = "A", UI_SHORTCUT_QUATERNARY = "Y" }
    local keyMarkup = {}

    ---@param action string a button of the strip
    ---@return string its picture as the game draws it in a text, or its name
    local function ButtonMark(action)
        if keyMarkup[action] == nil then
            local markup = nil
            local fromAction = rawget(_G, "ZO_Keybindings_GetHighestPriorityBindingStringFromAction")
            if type(fromAction) == "function" then
                -- (At 110 in a hundred of the line: the room over the title is 40 high.)
                local ok, text = pcall(fromAction, action, KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP, nil, nil, 110)
                markup = ok and type(text) == "string" and text ~= "" and text or nil
            end
            keyMarkup[action] = markup or KEY_NAMES[action] or false
        end
        return keyMarkup[action] or nil
    end

    ---@return table|boolean { tabs, track, fill }; false where they could not be made
    function Screen:Extras()
        if self.extras ~= nil then
            return self.extras
        end
        self.extras = false
        local manager, header, parent = rawget(_G, "WINDOW_MANAGER"), self.contentHeader, self.container
        local titleArea = header and header:GetNamedChild("TitleContainer")
        if not (manager and header and parent and titleArea) then
            GSL.Log("table: the tabs and the bar not made: the header is not as expected")
            return false
        end
        local tabs = manager:CreateControl("GuildSalesLedger_TableTabs", parent, CT_LABEL)
        tabs:SetFont("ZoFontGamepad27")
        tabs:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        tabs:SetExcludeFromResizeToFitExtents(true)
        tabs:SetAnchor(TOPLEFT, titleArea, TOPLEFT, 0, 0)
        tabs:SetAnchor(TOPRIGHT, titleArea, TOPRIGHT, 0, 0)
        local track = manager:CreateControl("GuildSalesLedger_TableBar", parent, CT_TEXTURE)
        track:SetExcludeFromResizeToFitExtents(true)
        track:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 1)
        track:SetAnchor(TOPRIGHT, header, BOTTOMRIGHT, 0, 1)
        track:SetHeight(BAR_HEIGHT)
        track:SetColor(unpack(BAR_TRACK))
        track:SetDrawLevel(1)
        local fill = manager:CreateControl("GuildSalesLedger_TableBarFill", parent, CT_TEXTURE)
        fill:SetExcludeFromResizeToFitExtents(true)
        fill:SetAnchor(TOPLEFT, track, TOPLEFT, 0, 0)
        fill:SetDimensions(0, BAR_HEIGHT)
        fill:SetDrawLevel(2)
        track:SetHidden(true)
        fill:SetHidden(true)
        self.extras = { tabs = tabs, track = track, fill = fill }
        GSL.Log("table: the tabs and the bar made")
        return self.extras
    end

    ---@return table[] the tabs of where the table is (TableUtils.TabsText)
    function Screen:Tabs()
        local labels = BrowseUtils.VIEW_LABELS
        local left, right = ButtonMark("UI_SHORTCUT_LEFT_SHOULDER"), ButtonMark("UI_SHORTCUT_RIGHT_SHOULDER")
        if not OldViews() then
            -- The two tabs, and nothing else: one item's listings or sales are a view over
            -- them, named by the title (RefreshStatus), with both tabs a shoulder away.
            return TableUtils.TwoTabs(self:TabUnder(), labels, { left = left, right = right })
        end
        if not self:Drilled() then
            return TableUtils.ViewTabs(self.options.view, OldViews(), labels, { left = left, right = right })
        end
        -- One item open: the views the shoulders step out to, then its two, the other one
        -- after the button that goes to it (the first on a row; the held one at the top of an
        -- empty table).
        local toggle = ButtonMark((self.shown or 0) > 0 and "UI_SHORTCUT_PRIMARY" or "UI_SHORTCUT_QUATERNARY")
        local tabs = {}
        local before, over = self:ViewAt(-1), self:ViewAt(1)
        if before ~= over then
            tabs[#tabs + 1] = { label = labels[before], key = left }
        end
        tabs[#tabs + 1] = { label = labels[over], key = right }
        tabs[#tabs + 1] = { label = "Where Listed", on = self.listed ~= nil, key = toggle }
        tabs[#tabs + 1] = { label = "View Sales", on = self.sold ~= nil, key = toggle }
        return tabs
    end

    ---The tabs' words and the bar, from where the table is and what runs.
    function Screen:RefreshExtras()
        local extras = self:Extras()
        if not extras then
            return
        end
        -- Made anew only where what it hangs on changed: a reading says how far it is a frame at
        -- a time, and each making is tables and strings to collect (found in review, 2026-12-06).
        local tabsOf = GSL.Fmt("%s/%s/%s/%s/%s", tostring(self.options.view), tostring(OldViews()), tostring(self.listed ~= nil), tostring(self.sold ~= nil), tostring((self.shown or 0) > 0))
        if tabsOf ~= self.tabsOf then
            self.tabsOf = tabsOf
            local text = TableUtils.TabsText(self:Tabs())
            if text ~= self.tabsText then
                self.tabsText = text
                extras.tabs:SetText(text)
            end
        end
        -- The bar: a reading first (it is the shorter), else a scan under the table.
        local fraction, color = nil, nil
        if self.job then
            if not self.barRead then
                self.barRead = { AccentColor("blue") }      -- made once: a reading says how far it is a frame at a time
            end
            fraction, color = self.progress or 0, self.barRead
        else
            local scan = GSL.Scan.Progress()
            if scan then
                fraction, color = scan.fraction or 1, scan.fraction and BAR_SCAN or BAR_SCAN_NO_SIZE
            end
        end
        self.bar = fraction and { fraction = fraction, reading = self.job ~= nil } or nil
        extras.track:SetHidden(fraction == nil)
        extras.fill:SetHidden(fraction == nil)
        if fraction then
            local width = extras.track:GetWidth()
            if type(width) ~= "number" or width <= 0 then
                width = self.contentHeader:GetWidth()
            end
            extras.fill:SetColor(unpack(color))
            extras.fill:SetDimensions(math.floor(width * math.max(0, math.min(1, fraction))), BAR_HEIGHT)
        end
    end

    ---The title and the line under it: how many rows, of what, read from what.
    function Screen:RefreshStatus()
        local data, options, result = self.contentHeaderData, self.options, self.result
        local kind = self:Kind()
        local spec = TableUtils.VIEW[kind]
        if (self.listed or self.sold) and not OldViews() then
            -- One item open over the tabs: the title says which of its two views this is (the
            -- user, 2026-12-06: "Those are both modal interstitial views. The title of the page
            -- should change, just showing sales or listings"). The item's name is on its rows.
            data.titleText = self.listed and "Listings" or "Sales"
        elseif self.listed then
            data.titleText = self.listed.name ~= "" and self.listed.name or GSL.displayName
        elseif self.sold then
            local name = self.sold.name
            data.titleText = name ~= "" and name or GSL.displayName
        elseif kind == "trade" and self.seenFilter then
            -- The Market's name is in the tabs over the header; where the title stood are its
            -- dropdowns (0.30.0; the user, 2026-12-06: "You could potentially remove market from
            -- the center of the screen and just keep that in the top bar").
            data.titleText = ""
        else
            data.titleText = BrowseUtils.VIEW_LABELS[kind]
        end
        if self.job then
            data.data1HeaderText, data.data1Text = "Reading", self.progressText
        elseif self:InHand() then
            data.data1HeaderText = "Found"
            -- A reading that holds only its best rows says how many there were.
            local total = math.max(self.matched, result.total or 0)
            if kind == "market" then
                data.data1Text = GSL.FinderUtils.MarketCount(self.shown, total, result.summary.over or 0)
            elseif kind == "itemListings" then
                data.data1Text = GSL.Fmt("%s at %d trader(s)", BrowseUtils.CountText(self.shown, total, spec.noun), result.summary.item.traders)
            else
                data.data1Text = BrowseUtils.CountText(self.shown, total, spec.noun)
            end
        else
            data.data1HeaderText, data.data1Text = nil, nil
        end
        local scanning = GSL.Scan.RunText()
        if scanning then
            -- A scan is turning pages under the table: how far it is. What is shown is of the
            -- scans kept before it, and the deals it has passed so far (Weave).
            local live = GSL.Scan.Live()
            local passed = live and (#live.listings + live.more) or 0
            data.data2HeaderText, data.data2Text = "Scanning", passed > 0 and GSL.Fmt("%d deal(s) so far; %s", passed, scanning) or scanning
        elseif BrowseUtils.IsScanView(kind) or kind == "scans" or kind == "itemListings" or kind == "trade" then
            local scans, _listings, newest, oldest = GSL.Finder.Summary(kind == "listings" and options.traderId or nil)
            data.data2HeaderText = "Scanned"
            data.data2Text = scans == 0 and "none" or GSL.Fmt("%d trader(s), %s", scans, GSL.FinderUtils.ScannedText(scans, newest, oldest, GetTimeStamp()))
        else
            data.data2HeaderText = "Period"
            data.data2Text = BrowseUtils.DaysLabel(options.days)
        end
        if kind == "deals" then
            data.data3HeaderText, data.data3Text = "Category", self:CutLabel()
            data.data4HeaderText, data.data4Text = "Deal From", QueryUtils.Number(GSL.Deals.Threshold())
        elseif kind == "trade" then
            local FinderUtils = GSL.FinderUtils
            data.data3HeaderText, data.data3Text = "Showing", FinderUtils.KindsLabel(options.kinds)
            data.data4HeaderText = "Of"
            data.data4Text = GSL.Fmt("%s, %s", FinderUtils.CategoriesLabel(options.categories, false), FinderUtils.SeenLabel(options.seenWithin))
        elseif kind == "market" then
            data.data3HeaderText, data.data3Text = "For One", GSL.FinderUtils.BandsLabel(options.bands)
            data.data4HeaderText, data.data4Text = "Category", GSL.FinderUtils.CategoriesLabel(options.categories, false)
        elseif kind == "itemListings" then
            -- What the item goes for and whose figure that is, and what the listings ask: is a row a deal.
            local item = self:InHand() and result.summary.item or nil
            data.data3HeaderText, data.data4HeaderText = "Goes For", "Listed"
            data.data3Text, data.data4Text = nil, nil
            if item then
                local whose = item.fromGuild and GSL.Fmt("guilds, %d sold%s", item.guildSales, item.fast and ", fast" or "") or "TSC"
                if item.fromListed then
                    -- The going price of its listings, under the average named after it.
                    whose = GSL.Fmt("listings; %s %s", whose, TableUtils.Gold(item.listedOver))
                end
                data.data3Text = item.average and GSL.Fmt("%s (%s)", TableUtils.Gold(item.average), whose) or "no average known"
                data.data4Text = item.lo and GSL.Fmt("from %s, median %s%s", TableUtils.Gold(item.lo), TableUtils.Gold(item.median),
                    item.deals > 0 and GSL.Fmt(", %d deal(s)", item.deals) or "") or "none"
            end
        elseif kind == "scans" then
            local _scans, _listings, bytes = GSL.Scan.Totals()
            data.data3HeaderText, data.data3Text = "Kept", GSL.Fmt("%.1f of %d MB", bytes / (1024 * 1024), GSL.ScanUtils.MAX_BYTES / (1024 * 1024))
            data.data4HeaderText, data.data4Text = nil, nil
        elseif kind == "itemSales" and self:InHand() and (result.gone or 0) > 0 then
            -- How many of the rows are no sale of the guilds' but a listing that went (Finder.GoneSales).
            data.data3HeaderText, data.data3Text = "Of Them", GSL.Fmt("%d listing(s) gone between scans, at other traders", result.gone)
            data.data4HeaderText, data.data4Text = nil, nil
        else
            data.data3HeaderText, data.data3Text = nil, nil
            data.data4HeaderText, data.data4Text = nil, nil
        end
        self:RefreshHeader()
        GSL.SafeCall("TableExtras", self.RefreshExtras, self)
    end

    ---The headers of the view on show: names, widths, which the table is ordered by.
    function Screen:ApplyView()
        local kind = self:Kind()
        local spec = TableUtils.VIEW[kind]
        local group = self.sortHeaderGroup
        local nameHeader = group:HeaderForKey(NAME_KEY)
        if nameHeader then
            nameHeader:SetWidth(spec.name)
            nameHeader.initialDirection = ZO_SORT_ORDER_UP
        end
        for number = 1, TableUtils.MAX_COLUMNS do
            local column, key = spec.columns[number], KeyOf(number)
            local header = group:HeaderForKey(key)
            if header and column then
                header:SetWidth(column.width)
                header.initialDirection = OrderOf(column.down)
                group:SetHeaderNameForKey(key, column.label)
            end
            group:SetHeaderHiddenForKey(key, column == nil)
        end
        local column, down = self:Sort()
        group:SelectHeaderByKey(KeyOf(column), ZO_SortHeaderGroup.SUPPRESS_CALLBACKS, ZO_SortHeaderGroup.FORCE_RESELECT, OrderOf(down))
        -- With the cursor on the headers, it goes to the one the view is ordered by: the header it
        -- was on may be one this view does not have.
        if self:IsHeaderFocused() then
            group:MakeSelectedSortHeaderSelectedIndex()
        end
        self:TakeReadSort(kind, column, down)
        self:RefreshDropdown()
    end

    ---The order a reading that holds only its best rows is asked for, where the table's order names one.
    ---@return boolean changed
    function Screen:TakeReadSort(kind, column, down)
        local mode = TableUtils.ReadSort(kind, column, down)
        if not mode then
            return false
        end
        local field = kind == "listings" and "listingSort" or "saleSort"
        if self.options[field] == mode then
            return false
        end
        self.options[field] = mode
        return true
    end

    -- The base's hook: a header was pressed.
    function Screen:OnSortHeaderClicked(key, order)
        local column = ColumnOf(key)
        if not column then
            return
        end
        local kind, down = self:Kind(), order == ZO_SORT_ORDER_DOWN
        if kind == "itemListings" then
            self.listedSort = { column, down }
        else
            self.options.tableSort[kind == "itemSales" and "sales" or kind] = { column, down }
        end
        local changed = self:TakeReadSort(kind, column, down) or kind == "trade"
        -- Rows that are not all in hand are read again in the new order, where the reading has it
        -- (the one table's reading has every column's).
        local result = self.result
        local partial = self.job ~= nil or not self:InHand() or (result.total or 0) > #result.rows
        if changed and partial then
            self.keepFocus = true
            self:Read()
            return
        end
        self:RefreshFilters()
    end

    -- ------------------------------------------------------------ the dropdown and the search

    ---The dropdown's choices: the deals' categories, the traders scanned, or the guilds with sales, and all of them.
    function Screen:RefreshDropdown()
        local dropdown = self.filterDropdown
        if not dropdown then
            return
        end
        local options = self.options
        local kind = self:Kind()
        local scan = BrowseUtils.IsScanView(kind)
        local checkboxes = self:UseDropdown()
        dropdown = self.filterDropdown
        if kind == "deals" or kind == "market" or kind == "trade" then
            -- The categories that hold a row, each with how many, and the ones ticked whatever
            -- they hold; before the rows are in hand, every category. On Deals, Fast Sellers first.
            -- The one table has every category (its rows are the best of many, and what they are
            -- is asked of the game only once a category is ticked), after the kinds and the prices.
            local FinderUtils = GSL.FinderUtils
            local rows = kind ~= "trade" and self:InHand() and self.result.rows or nil
            local counts = rows and FinderUtils.CategoryCounts(rows, nil) or nil
            local ticked = {}
            for _, category in ipairs(options.categories) do
                ticked[category] = true
            end
            local offered = {}
            -- On Market, the price bands first: ticked, the items that average a price for one
            -- inside them (none ticked: every price from the lowest band up).
            local bandTicked, kindTicked = {}, {}
            if kind == "trade" and checkboxes then
                for _, one in ipairs(options.kinds) do
                    kindTicked[one] = true
                end
                for _, one in ipairs(FinderUtils.KINDS) do
                    offered[#offered + 1] = { kind = one, label = FinderUtils.KIND_LABELS[one] }
                end
            end
            if kind == "market" and checkboxes then
                for _, band in ipairs(options.bands) do
                    bandTicked[band] = true
                end
                for _, band in ipairs(FinderUtils.BANDS) do
                    offered[#offered + 1] = { band = band, label = "Each " .. FinderUtils.BAND_LABELS[band] }
                end
            end
            if kind == "deals" and GSL.Deals.Rule().fastSales > 0 then
                local fast = 0
                for _, row in ipairs(rows or {}) do
                    if row.fast then
                        fast = fast + 1
                    end
                end
                offered[1] = { id = FinderUtils.FAST, label = rows and GSL.Fmt("%s (%d)", FinderUtils.FAST_LABEL, fast) or FinderUtils.FAST_LABEL }
            end
            -- (The Market's categories have a dropdown of their own: RefreshMoreFilters.)
            local ownCategories = kind == "trade" and checkboxes and self.categoryFilter ~= nil
            for _, category in ipairs(FinderUtils.CATEGORIES) do
                if not ownCategories and category ~= "all" and (not counts or ticked[category] or (counts[category] or 0) > 0) then
                    local label = FinderUtils.CATEGORY_LABELS[category]
                    offered[#offered + 1] = { id = category, label = counts and GSL.Fmt("%s (%d)", label, counts[category] or 0) or label }
                end
            end
            if checkboxes then
                -- Ticked: shown. None ticked: every category.
                -- The one table's boxes have three states (FinderUtils, ticks of three states): a
                -- press takes one from not set to in, to out ("Not Deals", in red, its box still
                -- checked), and back. The game's list of checkboxes knows checked and unchecked:
                -- the state is the entry's own (`tick`), the data object's toggle is replaced for
                -- this list, and the entry's callback, which the game calls after a toggle, sets
                -- the row's text. From the game's source (zo_combobox_gamepad.lua,
                -- ZO_MultiSelection_ComboBox_Gamepad:SelectItem); not seen on a console.
                local triState = kind == "trade"
                local data = ZO_MultiSelection_ComboBox_Data_Gamepad:New()
                for _, offer in ipairs(offered) do
                    local state = nil
                    if triState then
                        state = (offer.kind and FinderUtils.TickOf(options.kinds, offer.kind)) or (offer.band and FinderUtils.TickOf(options.prices, offer.band))
                            or (offer.id and FinderUtils.TickOf(options.categories, offer.id)) or nil
                    elseif (offer.id and ticked[offer.id]) or (offer.band and bandTicked[offer.band]) or (offer.kind and kindTicked[offer.kind]) then
                        state = "in"
                    end
                    local entry
                    entry = ZO_ComboBox_Base:CreateItemEntry(FinderUtils.TickLabel(offer.label, state), function(comboBox)
                        self.pendingSource = { ticks = true }
                        if triState then
                            entry.name = FinderUtils.TickLabel(offer.label, entry.tick)
                            local control = type(comboBox) == "table" and type(comboBox.itemDataToControl) == "table" and comboBox.itemDataToControl[entry] or nil
                            if control and control.nameControl then
                                control.nameControl:SetText(entry.name)
                            end
                        end
                    end)
                    entry.category, entry.band, entry.kind, entry.tick = offer.id, offer.band, offer.kind, state
                    data:AddItem(entry)
                    if state then
                        data:SetItemSelected(entry, true)
                    end
                end
                if triState then
                    function data:ToggleItemSelected(item)
                        item.tick = FinderUtils.NextTick(item.tick)
                        self:SetItemSelected(item, item.tick ~= nil)
                    end
                end
                self.categoryData = data
                -- Closed, the dropdown says how much is ticked: of categories on Deals, of both kinds on Market.
                if kind == "trade" then
                    dropdown:SetNoSelectionText(FinderUtils.EVERY_KIND_LABEL)
                    dropdown:SetMultiSelectionTextFormatter("<<1[$d Filters/$d Filter/$d Filters]>>")
                elseif kind == "market" then
                    dropdown:SetNoSelectionText("All Prices and Categories")
                    dropdown:SetMultiSelectionTextFormatter("<<1[$d Filters/$d Filter/$d Filters]>>")
                else
                    dropdown:SetNoSelectionText("All Categories")
                    dropdown:SetMultiSelectionTextFormatter("<<1[$d Categories/$d Category/$d Categories]>>")
                end
                dropdown:LoadData(data)
                return
            end
            -- The plain dropdown: one of them, or all.
            dropdown:ClearItems()
            local IGNORE_CALLBACK = true
            dropdown:AddItem(dropdown:CreateItemEntry(rows and GSL.Fmt("All Categories (%d)", #rows) or "All Categories", function()
                self.pendingSource = { category = "all" }
            end))
            local selected = 1
            for index, offer in ipairs(offered) do     -- categories only: the bands are offered with the checkboxes
                dropdown:AddItem(dropdown:CreateItemEntry(offer.label, function()
                    self.pendingSource = { category = offer.id }
                end))
                if #options.categories == 1 and options.categories[1] == offer.id then
                    selected = index + 1
                end
            end
            dropdown:SelectItemByIndex(selected, IGNORE_CALLBACK)
            return
        end
        local ids, current, allText, nameOf = {}, nil, nil, nil
        if kind == "scans" then
            -- Every trader is a row: there is nothing to pick.
            current, allText, nameOf = nil, "All Traders", GSL.Finder.TraderName
        elseif scan then
            for _, traderId in ipairs(GSL.Finder.TraderIds()) do
                ids[#ids + 1] = traderId
            end
            current, allText, nameOf = options.traderId, "All Traders", GSL.Finder.TraderLabel
        else
            -- Only guilds with sales in the ledger are worth a choice.
            for _, guildId in ipairs(Store.GuildIds()) do
                local record = Store.Record(guildId)
                if record and #record.blocks > 0 then
                    ids[#ids + 1] = guildId
                end
            end
            current, allText, nameOf = options.guildId, "All Guilds", GuildName
        end
        local names = {}
        for _, id in ipairs(ids) do
            names[id] = tostring(nameOf(id))
        end
        table.sort(ids, function(a, b)
            if names[a] ~= names[b] then
                return names[a] < names[b]
            end
            return a < b
        end)
        dropdown:ClearItems()
        local selected = 1
        local function Add(text, id)
            dropdown:AddItem(dropdown:CreateItemEntry(text, function()
                self.pendingSource = { id = id }
            end))
        end
        Add(allText, nil)
        for index, id in ipairs(ids) do
            Add(names[id], id)
            if id == current then
                selected = index + 1
            end
        end
        local IGNORE_CALLBACK = true
        dropdown:SelectItemByIndex(selected, IGNORE_CALLBACK)
    end

    -- The base's hook: the dropdown closed.
    function Screen:OnFilterDeactivated()
        local pending = self.pendingSource
        self.pendingSource = nil
        if not pending then
            return
        end
        GSL.SafeCall("TableSource", function()
            if self:Kind() == "scans" then
                return
            end
            local options = self.options
            if self:Kind() == "deals" or self:Kind() == "market" or self:Kind() == "trade" then
                local ticked, bands, kinds = {}, nil, {}
                if pending.ticks and self.categoryData then
                    bands = {}
                    for _, entry in ipairs(self.categoryData:GetAllItems()) do
                        if self.categoryData:IsItemSelected(entry) then
                            -- In, or (the one table's boxes) out; a box of two states is in.
                            local tick = GSL.FinderUtils.TickText(entry.kind or entry.band or entry.category, entry.tick or "in")
                            if entry.kind then
                                kinds[#kinds + 1] = tick
                            elseif entry.band then
                                bands[#bands + 1] = tick
                            else
                                ticked[#ticked + 1] = tick
                            end
                        end
                    end
                elseif pending.category and pending.category ~= "all" then
                    ticked[1] = pending.category
                end
                if self:Kind() == "trade" then
                    -- The plain dropdown (the checkboxes could not be made) picks a category alone.
                    -- (Its categories are another dropdown's where that one was made: they stand.)
                    self:SetTrade(pending.ticks and kinds or options.kinds, {}, self.categoryFilter and options.categories or ticked)
                    return
                end
                self:SetCategories(ticked)
                -- The bands are what the market is read by: other bands, another reading.
                if bands and self:Kind() == "market" then
                    self:SetBands(bands)
                end
                return
            end
            local field = BrowseUtils.IsScanView(self:Kind()) and "traderId" or "guildId"
            if options[field] == pending.id then
                return
            end
            options[field] = pending.id
            self:DropRootSales()
            local kind = self:Kind()
            if (kind == "deals" or kind == "market") and self:InHand() then
                self:RefreshFilters()
            else
                self:Read()
            end
        end)
    end

    ---The deals' categories: the ones ticked (none: every one).
    ---@param ticked string[]
    function Screen:SetCategories(ticked)
        local options = self.options
        if table.concat(ticked, ",") == table.concat(options.categories, ",") then
            return
        end
        options.categories = ticked
        -- The narrow list has one category or all, and knows no fast sellers.
        local names = {}
        for _, category in ipairs(ticked) do
            if category ~= GSL.FinderUtils.FAST then
                names[#names + 1] = category
            end
        end
        options.category = #names == 1 and names[1] or "all"
        if self:InHand() then
            self:RefreshFilters()
        else
            self:RefreshStatus()
            self:UpdateKeybinds()
        end
    end

    ---The words in the search box, put into effect. One box and one search for every view (the
    ---user, 2026-12-05: "when I changed the filter for the item I was looking for, the filter
    ---didn't trigger a rebuild or re-filter of everything"; until 0.16.0 the deals had words of
    ---their own, so a name typed on Listings cut nothing on Deals).
    ---@return boolean changed
    function Screen:ApplySearchText()
        local text = self.searchEdit and self.searchEdit:GetText() or ""
        local words = QueryUtils.SearchWords(text)
        local wanted = words and table.concat(words, " ") or nil
        if wanted == self.searchText then
            return false
        end
        self.searchText = wanted
        self.searchWords = words
        self.allowed = nil
        if words then
            self.allowed = QueryUtils.MatchingItems(Store.Items(), words)
        end
        return true
    end

    -- The base's hook: the search box was left.
    function Screen:OnSearchEditFocusLost()
        GSL.SafeCall("TableSearch", function()
            -- Come by D-pad right, the cursor goes back to the rows: now, or when the reading ends.
            local jumped = self.jumped
            self.jumped = false
            local function Back()
                if not (jumped and self:IsShowing()) then
                    return
                end
                if self.job then
                    self.returnToRows = true
                elseif self:HasEntries() and not self:IsPanelFocused() then
                    self:ActivatePanelFocus()
                end
            end
            if not self:ApplySearchText() or not self:IsShowing() then
                Back()
                return
            end
            self.root = nil
            if self:Drilled() then
                return      -- one item's sales or listings are not cut by a name
            end
            -- The deals, the market and the scans are cut by the words from the rows in hand; with
            -- their reading still under way it runs on (it is not begun again: the deals' takes
            -- ten seconds and more) and its rows are cut when they come. The others are read by the words.
            local kind = self:Kind()
            if kind == "deals" or kind == "market" or kind == "scans" then
                if self:InHand() then
                    self:RefreshFilters()
                elseif not self.job then
                    self:Read()
                end
            else
                self:Read()
            end
            Back()
        end)
    end

    -- ------------------------------------------------------------ reading

    ---Take what a reading brought: its rows become the table's.
    -- ------------------------------------------------------------ a scan's deals among the rows
    -- The user, 2026-12-06: "if it is possible, you can weave the new rows into the table ...
    -- every page, ultimately, if it has deals, should be feeding deals into that table". The
    -- scan keeps the deals its pages held (Scan.Live); the Market's rows in hand take them in
    -- (Finder.LiveRows): an item's row there is put right where it stands, an item with no row
    -- gets one. The table's own order then places them. When the scan ends the Market is read
    -- from the scans kept, and these rows go for what that reading holds.

    ---Take the scan's deals into the entries in hand; the list is not laid out.
    ---@param live table Scan.Live's
    ---@return table<table, boolean>|nil changed the entries put right or added; nil where there was nothing to take in
    function Screen:WeaveRows(live)
        if not (self.kind == "trade" and self.entries and self.tradeSpec) then
            return nil
        end
        local woven = self.woven
        if not woven or woven.live ~= live then
            -- The rows in hand by their item: once a reading.
            woven = { live = live, taken = 0, byItem = {} }
            for _, entry in ipairs(self.entries) do
                woven.byItem[entry.row.index or entry.row.id] = entry
            end
            self.woven = woven
        end
        if woven.taken >= #live.listings then
            return nil
        end
        local startedMs = GetGameTimeMilliseconds()
        -- (Only off the index these rows were read off: LiveRows. Else the deals wait: for the
        -- next page with any, or the reading at the scan's end.)
        local rows = GSL.Finder.LiveRows(self.tradeSpec, live, woven.taken, self.result and self.result.summary and self.result.summary.token or nil)
        if not rows then
            if not woven.waited then
                woven.waited = true
                GSL.Log("table: a scan's deals wait: the index is not the one the Market's rows were read off, or is being put right")
            end
            return nil
        end
        local changed = nil
        for _, row in ipairs(rows) do
            local entry = woven.byItem[row.id]
            local made = TableUtils.Entry("trade", row, entry and entry.index or (#self.entries + 1), self.ctx)
            if entry then
                -- The same entry, so the cursor on it stays on it (the list knows a row by its entry).
                for name, value in pairs(made) do
                    entry[name] = value
                end
                entry.icon, entry.previewLink = nil, nil    -- of the kind the row showed before; found again when asked for
            else
                entry = made
                self.entries[#self.entries + 1] = entry
                woven.byItem[row.id] = entry
            end
            changed = changed or {}
            changed[entry] = true
        end
        -- Said once a reading, and wherever it is long enough to be seen.
        local took = GetGameTimeMilliseconds() - startedMs
        if woven.taken == 0 or took >= 50 then
            GSL.Log("table: a scan's deals among the Market's rows: %d row(s) of %d deal(s) passed, the first %d taken in before; %d ms; %d row(s) in hand", #rows, #live.listings, woven.taken, took, #self.entries)
        end
        woven.taken = #live.listings
        return changed
    end

    ---A page of the scan under the table held deals: they are among the rows.
    function Screen:Weave()
        local live = GSL.Scan.Live()
        local changed = live and self:InHand() and self:WeaveRows(live) or nil
        if not changed then
            self:RefreshStatus()
            return
        end
        -- The tooltip beside the cursor's row is left as the player has it (scrolled, it would
        -- jump to its top) unless that row is one put right.
        local selected = self:GetSelectedData()
        self.tooltipKept = selected ~= nil and not changed[selected] and selected or nil
        self:RefreshFilters()
        self.tooltipKept = nil
        -- Rows that came in over the cursor's pushed it down: it is kept in sight.
        local at = selected and ZO_ScrollList_GetSelectedDataIndex(self.list) or nil
        local intoView = rawget(_G, "ZO_ScrollList_ScrollDataIntoView")
        if at and type(intoView) == "function" then
            local ANIMATE_INSTANTLY = true
            intoView(self.list, at, nil, ANIMATE_INSTANTLY)
        end
        GSL.Count("tableRowsWoven")
    end

    function Screen:TakeResult(result)
        local startedMs = GetGameTimeMilliseconds()
        self:TakeRows(result)
        -- One frame's work, with the table waited on: said where it is long enough to be seen.
        local took = GetGameTimeMilliseconds() - startedMs
        if took >= 50 then
            GSL.Log("table: %d row(s) of %s laid out in %d ms, in one frame", #result.rows, tostring(result.kind), took)
        end
    end

    function Screen:TakeRows(result)
        self.job = nil
        local live = GSL.Scan.Live()
        if live and result.kind == "itemListings" and self.listed then
            -- One item's listings, with those the scan under the table has passed of it.
            local rows, summary = GSL.Finder.LiveListings(self.listed, live, result.rows, result.summary)
            if rows then
                result = { kind = result.kind, rows = rows, summary = summary, total = summary.total }
            end
        end
        self.result = result
        self.kind = result.kind
        self.ctx = self:Context()
        local entries = {}
        for index, row in ipairs(result.rows) do
            entries[index] = TableUtils.Entry(result.kind, row, index, self.ctx)
        end
        self.entries = entries
        self.woven = nil
        if live and result.kind == "trade" then
            self:WeaveRows(live)    -- the Market's rows, with the deals the scan under the table has passed
        end
        if result.kind == "deals" or result.kind == "market" then
            self:RefreshDropdown()      -- the categories that hold a row, and how many
        end
        self:RefreshFilters()
        -- The rows are there: the cursor goes to them, unless the reading was asked for from the
        -- headers or the cursor is in the search box.
        if self.isActive and not self.keepFocus and self:HasEntries() and not self:IsPanelFocused() and (self.returnToRows or not self:AreFiltersFocused()) then
            self:ActivatePanelFocus()
        end
        self.keepFocus, self.returnToRows = false, false
    end

    ---Read the view on show afresh.
    function Screen:Read()
        Query.Cancel(self.job)
        local options = self.options
        local now = GetTimeStamp()
        local since = BrowseUtils.Since(now, options.days)
        local startedMs = GetGameTimeMilliseconds()
        self.result, self.entries, self.kind = nil, nil, nil
        self.progressText, self.progress = "0%", 0
        local onProgress = GSL.Guard("TableProgress", function(fraction)
            self.progress = fraction
            self.progressText = string.format("%d%%", math.floor(fraction * 100))
            self:RefreshStatus()
        end)
        local kind = self:Kind()
        if kind == "scans" then
            -- Nothing to read: the scans kept are in hand.
            self.job = nil
            self:TakeResult({ kind = kind, rows = GSL.Scan.Rows(now) })
            return
        end
        if kind == "trade" then
            -- Asked of the index (FinderActions), which is built where it is not held: a tick, a
            -- word or an order reads no scan.
            local column, down = self:Sort()
            local categories, _fast, notCategories = GSL.FinderUtils.Ticks(options.categories, false)
            local spec = { kinds = options.kinds, prices = {}, categories = categories, notCategories = notCategories, words = self.searchWords, seenWithin = options.seenWithin,
                sort = GSL.FinderUtils.TRADE_SORTS[column] or "count", down = down, limit = TableUtils.MAX_TRADE_ROWS }
            if column == TableUtils.NAME then
                spec.sort, spec.down = "count", false       -- by name: of the rows in hand
            end
            self.tradeSpec = spec       -- what the rows a scan under the table gives are let through by (Weave)
            self.job = GSL.Finder.Trade(spec, onProgress, GSL.Guard("TableTrade", function(rows, summary)
                self:TakeResult({ kind = kind, rows = rows, summary = summary, total = summary.total })
            end))
            self:RefreshFilters()
            return
        end
        if BrowseUtils.IsScanView(kind) or kind == "itemListings" then
            -- What was read from the scans is kept while they stand (FinderActions): opened again, nothing is read.
            local Finder = GSL.Finder
            local spec, read
            if kind == "itemListings" then
                -- Every listing of the one item (a reading holds the cheapest thousand).
                spec, read = { key = self.listed.key, gear = self.listed.gear, sort = "unitLow", limit = TableUtils.MAX_ROWS }, Finder.Listings
            elseif kind == "deals" then
                spec, read = GSL.Deals.Rule(), Finder.Deals
            elseif kind == "market" then
                -- The one range that spans the bands ticked; the rows are cut to the bands (Cut).
                local lo, hi = GSL.FinderUtils.BandRange(options.bands)
                spec, read = { lo = lo, hi = hi }, Finder.Market
            else
                spec, read = { traderId = options.traderId, words = self.searchWords, sort = options.listingSort, limit = TableUtils.MAX_ROWS }, Finder.Listings
            end
            -- One item's listings are kept as the listings' readings are.
            local rows, summary = Finder.Held(kind == "itemListings" and "listings" or kind, spec)
            if rows then
                self.job = nil
                self:TakeResult({ kind = kind, rows = rows, summary = summary, total = summary.total })
                return
            end
            self.job = read(spec, onProgress, GSL.Guard("TableScans", function(read_, summary_)
                self:TakeResult({ kind = kind, rows = read_, summary = summary_, total = summary_.total })
            end))
        elseif kind == "items" then
            self.job = Query.Items({ since = since, guildId = options.guildId, allowed = self.allowed }, onProgress, GSL.Guard("TableItems", function(totals)
                local positions, sales = QueryUtils.ItemsSold(totals)
                GSL.Log("table: %d item(s), %d sale(s) read in %d ms; %s", #positions, sales, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
                self:TakeResult({ kind = kind, rows = positions, totals = totals, sales = sales })
            end))
        else
            -- One item's sales: the guilds' own, where the ledger holds the item, and then its
            -- listings that went between scans (Finder.GoneSales), each a row among them.
            local sold = self.sold
            local function Take(rows, total)
                -- With one guild picked the rows are that guild's sales: a listing gone at another trader is none of them.
                if not sold or options.guildId then
                    self:TakeResult({ kind = kind, rows = rows, total = total })
                    return
                end
                self.job = GSL.Finder.GoneSales(sold, since, GSL.Guard("TableGoneSales", function(gone)
                    for _, row in ipairs(gone) do
                        rows[#rows + 1] = row
                    end
                    self:TakeResult({ kind = kind, rows = rows, total = total + #gone, gone = #gone })
                end))
            end
            if sold and not sold.item then
                Take({}, 0)     -- the guilds never sold it: nothing of the ledger's to read
            else
                local spec = { since = since, guildId = options.guildId, item = self.item, allowed = (not sold) and self.allowed or nil, sort = options.saleSort,
                    limit = TableUtils.MAX_ROWS }
                self.job = Query.Sales(spec, onProgress, GSL.Guard("TableSales", function(rows, top)
                    GSL.Log("table: %d of %d sale(s) read in %d ms; %s", #rows, top.total, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
                    Take(rows, top.total)
                end))
            end
        end
        -- Until the reading ends the table is empty and says so.
        self:RefreshFilters()
    end

    -- ------------------------------------------------------------ the buttons' work

    ---The next or the last view.
    function Screen:StepView(step)
        local view = self:ViewAt(step)
        if not view then
            return      -- that shoulder has nowhere to go
        end
        if self:Drilled() then
            -- Out of the one item: the table shows a view, also where it was opened on the item
            -- of a row of a trader's results (Back then leaves the table, as from any view there).
            self.sold, self.item, self.listed = nil, nil, nil
            if atTrader then
                atTrader.listed = nil
            end
            self:SetRowKeybinds(self:RootKeybinds())
            GSL.Count("tableViewsFromAnItem")
        end
        self.options.view = view
        self.root = nil
        self:ApplyView()
        self:Read()
    end

    ---@return string|nil the tab the table is on: the view on show, also under one item's listings or sales opened from a row of it; nil where the item was opened from a row of a trader's own results (Back leaves the table there)
    function Screen:TabUnder()
        if self:Drilled() and atTrader and atTrader.listed then
            return nil
        end
        return self.options.view
    end

    ---@param step integer 1 for the right shoulder, -1 for the left
    ---@return string|nil the view a shoulder goes to; nil where it goes nowhere (the two tabs do not join at their ends)
    function Screen:ViewAt(step)
        local view = self.options.view
        if not OldViews() then
            return TableUtils.StepTab(self:TabUnder(), step)
        end
        if self:Drilled() and step > 0 then
            return view
        end
        return TableUtils.StepView(view, step, OldViews())
    end

    ---The view's rows kept for the way back are of another period or guild now, unless they are
    ---of the trader scans, which have neither.
    function Screen:DropRootSales()
        if self.root and not BrowseUtils.IsScanView(self.root.kind) then
            self.root = nil
        end
    end

    ---The second button: the next period, category or price band.
    function Screen:CycleCut()
        local kind, options, FinderUtils = self:Kind(), self.options, GSL.FinderUtils
        if kind == "deals" then
            -- The next category that holds a deal; the deals in hand hold every category.
            -- One category at a time: the next that holds a deal, then all again. The dropdown ticks several.
            -- A tick on Fast Sellers stays as it is.
            local counts = self:InHand() and FinderUtils.CategoryCounts(self.result.rows, nil) or {}
            local names, ticks = {}, {}
            for _, category in ipairs(options.categories) do
                if category == FinderUtils.FAST then
                    ticks[1] = category
                else
                    names[#names + 1] = category
                end
            end
            local following = FinderUtils.NextCategory(FinderUtils.CATEGORIES, counts, #names == 1 and names[1] or "all")
            if following ~= "all" then
                ticks[#ticks + 1] = following
            end
            self:SetCategories(ticks)
            self:RefreshDropdown()
        elseif kind == "trade" then
            -- One kind at a time, then everything listed; the dropdown ticks several.
            local kinds = FinderUtils.KINDS
            local following = #options.kinds == 0 and kinds[1] or nil
            if #options.kinds == 1 then
                for index, one in ipairs(kinds) do
                    if one == options.kinds[1] then
                        following = kinds[index + 1]
                    end
                end
            end
            self.keepFocus = not self:IsPanelFocused()
            self:SetTrade({ following }, options.prices, options.categories)
            self:RefreshDropdown()
        elseif kind == "market" then
            -- One band at a time; the dropdown ticks several. Pressed at the top, the cursor stays there.
            self.keepFocus = not self:IsPanelFocused()
            self:SetBands({ BrowseUtils.Next(FinderUtils.BANDS, #options.bands == 1 and options.bands[1] or options.band) })
            self:RefreshDropdown()
        elseif kind ~= "listings" and kind ~= "scans" and kind ~= "itemListings" then
            options.days = BrowseUtils.Next(BrowseUtils.DAYS, options.days)
            self:DropRootSales()
            self.keepFocus = not self:IsPanelFocused()
            self:Read()
        end
    end

    ---Leaving a view for one item's sales or listings: its rows are kept for the way back. Going
    ---from the one to the other of an item, the view's rows stay kept.
    function Screen:KeepRoot()
        if self:Drilled() then
            return
        end
        if self:InHand() then
            self.root = { result = self.result, entries = self.entries, kind = self.kind, ctx = self.ctx, entry = self:GetSelectedData() }
        else
            self.root = nil
        end
    end

    ---From one item's listings to its sales, or back.
    function Screen:ToggleItem()
        if self.listed then
            self:OpenItem()
        elseif self.sold then
            self:OpenListed()
        end
    end

    ---Open the sales of the item the cursor is on, or of the item whose listings are on show.
    function Screen:OpenItem()
        local sold = self:TargetSold()
        if not sold then
            return
        end
        self:KeepRoot()
        self.sold, self.item, self.listed = sold, sold.item, nil
        self:SetRowKeybinds(self.itemKeybinds)
        self:ApplyView()
        self:Read()
    end

    ---Open every listing of the item the cursor is on, or of the item whose sales are on show.
    function Screen:OpenListed()
        local listed = self:TargetListed()
        if not listed then
            return
        end
        self:KeepRoot()
        self.sold, self.item, self.listed, self.listedSort = nil, nil, listed, nil
        GSL.Count("tableWhereListed")
        self:SetRowKeybinds(self.itemKeybinds)
        self:ApplyView()
        self:Read()
    end

    ---The one table's ticks: the kinds of item, the prices and the categories. The index is asked again.
    ---@param kinds string[]
    ---@param prices string[]
    ---@param categories string[]
    function Screen:SetTrade(kinds, prices, categories)
        local options = self.options
        local before = table.concat(options.kinds, ",") .. "/" .. table.concat(options.prices, ",") .. "/" .. table.concat(options.categories, ",")
        options.kinds, options.prices, options.categories = kinds, prices, categories
        GSL.FinderUtils.Normalize(options)      -- what is known, once, in its own order
        local after = table.concat(options.kinds, ",") .. "/" .. table.concat(options.prices, ",") .. "/" .. table.concat(options.categories, ",")
        if after ~= before then
            self:Read()
        end
    end

    ---The market's price bands: the ones ticked (none: every price from the lowest band up).
    ---@param ticked string[]
    function Screen:SetBands(ticked)
        local options = self.options
        local bands = {}
        for _, band in ipairs(GSL.FinderUtils.BANDS) do
            for _, one in ipairs(ticked) do
                if one == band then
                    bands[#bands + 1] = band
                    break
                end
            end
        end
        if table.concat(bands, ",") == table.concat(options.bands, ",") then
            return
        end
        options.bands = bands
        -- The narrow list has one band.
        options.band = bands[1] or options.band
        self:Read()
    end

    ---Back from one item's sales or listings to the view, the cursor on the row it left.
    function Screen:CloseItem()
        if not self:Drilled() then
            return
        end
        -- Opened on one item from a row of a trader's results: there is no view under it, and
        -- Back gives the trader's results back.
        if atTrader and atTrader.listed then
            Table.CloseAtTrader()
            return
        end
        self.sold, self.item, self.listed = nil, nil, nil
        self:SetRowKeybinds(self:RootKeybinds())
        self:ApplyView()
        local root = self.root
        self.root = nil
        if root and root.kind == self:Kind() then
            Query.Cancel(self.job)
            self.job = nil
            self.result, self.entries, self.kind, self.ctx = root.result, root.entries, root.kind, root.ctx
            -- (The deals a scan under the table passed while the item was looked at.)
            local live = GSL.Scan.Live()
            self.woven = nil
            if live then
                self:WeaveRows(live)
            end
            self:RefreshFilters()
            if root.entry and root.entry.dataEntry then
                local ANIMATE_INSTANTLY = true
                ZO_ScrollList_SelectDataAndScrollIntoView(self.list, root.entry, nil, ANIMATE_INSTANTLY)
            end
            if self.isActive and self:HasEntries() and not self:IsPanelFocused() then
                self:ActivatePanelFocus()
            end
        else
            self:Read()
        end
    end

    -- ------------------------------------------------------------ rows and the tooltip

    ---@param entry table
    ---@return string|nil the item's link
    local function LinkOf(entry)
        return entry.key and StoreUtils.LinkOfKey(entry.key) or nil
    end

    -- ------------------------------------------------------------ preview

    ---Preview Anywhere's preview of an item link, where that add-on is installed: a scene of its
    ---own with the game's 3D preview (a furnishing, or what a furnishing plan makes), from which
    ---Back returns here. It is that add-on's to keep right (the scene's fragments, the mount that
    ---a preview takes the player off): this screen hands it a link.
    ---@return (fun(links: string[], index: integer))|nil show
    ---@return (fun(link: string): boolean)|nil can
    local function Previewer()
        local addon = rawget(_G, "PreviewAnywhere")
        local preview = type(addon) == "table" and addon.LinkPreview or nil
        local probe = type(addon) == "table" and addon.ProbeUtils or nil
        if type(preview) == "table" and type(preview.Show) == "function" and type(probe) == "table" and type(probe.CanPreviewLink) == "function" then
            return preview.Show, probe.CanPreviewLink
        end
        return nil, nil
    end

    ---@return string|nil the link of the row under the cursor, where it can be previewed
    function Screen:PreviewLink()
        local entry = self:GetSelectedData()
        local show, can = Previewer()
        if not (entry and show and self:IsPanelFocused()) then
            return nil
        end
        -- The game is asked once per row the cursor comes to.
        if entry.previewLink == nil then
            local link = LinkOf(entry)
            local ok, result = pcall(can, link)
            entry.previewLink = (link and ok and result == true) and link or false
        end
        return entry.previewLink or nil
    end

    ---Preview: leave for the preview with the rows held, so Back finds the list as it was.
    function Screen:Preview()
        local link = self:PreviewLink()
        local show = Previewer()
        if not (link and show) then
            return
        end
        self.away, self.awayMs = self:GetSelectedData(), GetGameTimeMilliseconds()
        GSL.Count("tablePreviews")
        GSL.Log("table: preview of %s", link)
        show({ link }, 1)
    end

    ---A row comes into sight.
    function Screen:SetupRow(control, entry)
        ZO_GamepadInteractiveSortFilterList.SetupRow(self, control, entry)
        local kind, ctx = self.kind, self.ctx
        local spec = kind and TableUtils.VIEW[kind]
        if not (spec and ctx) then
            return
        end
        local cells = control.gslCells
        if not cells then
            cells = { icon = control:GetNamedChild("Icon"), name = control:GetNamedChild("Name") }
            for number = 1, TableUtils.MAX_COLUMNS do
                cells[number] = control:GetNamedChild("C" .. number)
            end
            control.gslCells = cells
        end
        -- The icon is asked of the game once per row seen: only the rows in sight cost a lookup.
        if entry.icon == nil then
            local link = LinkOf(entry)
            local ok, icon = pcall(function() return link and GetItemLinkIcon(link) or "" end)
            entry.icon = ok and type(icon) == "string" and icon or ""
        end
        cells.icon:SetHidden(entry.icon == "")
        if entry.icon ~= "" then
            cells.icon:SetTexture(entry.icon)
        end
        cells.name:SetWidth(spec.name)
        cells.name:SetText(entry.name)
        cells.name:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, entry.quality))
        for number = 1, TableUtils.MAX_COLUMNS do
            local label, column = cells[number], spec.columns[number]
            label:SetHidden(column == nil)
            if column then
                label:SetWidth(column.width)
                label:SetText(TableUtils.Cell(kind, entry, number, ctx))
                if column.gold or (column.goldIf and column.goldIf(entry.row)) then
                    label:SetColor(unpack(GSL.DealsUtils.DEAL_COLOR))
                elseif column.warn and column.warn(entry.row) then
                    label:SetColor(unpack(TableUtils.WARN_COLOR))
                else
                    local accent = column.accent and column.accent(entry.row, entry.v[number], ctx) or nil
                    if accent then
                        label:SetColor(AccentColor(accent))
                    else
                        label:SetColor(ZO_SELECTED_TEXT:UnpackRGBA())
                    end
                end
            end
        end
    end

    ---The item the cursor is on, in the tooltip beside the table: the game's own tooltip of it,
    ---which the ledger's lines are part of, and what the row's listing or market adds.
    function Screen:UpdateTooltip()
        local entry = self:GetSelectedData()
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
        if not (entry and self.kind and self:IsShowing()) then
            return
        end
        local kind, row = self.kind, entry.row
        -- The ledger's lines are in the item's tooltip where the Tooltips setting is on: the
        -- row's own words then leave them out.
        local bare = GSL.state.savedVars.tooltip == true
        local text
        local listing = kind == "deals" or kind == "listings" or kind == "itemListings"
        if listing then
            text = GSL.Finder.Details(row, GetTimeStamp(), bare)
        elseif kind == "market" then
            text = GSL.Finder.MarketDetails(row, bare)
        elseif kind == "trade" then
            text = GSL.Finder.TradeDetails(row, bare)
        elseif kind == "scans" then
            text = GSL.ScanUtils.Details(row, GetTimeStamp())
        elseif (kind == "itemSales" or kind == "sales") and type(row) == "table" and row.gone then
            -- A listing that went between scans, among an item's sales: what was seen of it.
            text = GSL.GoneUtils.RowWords(row, row.traderName or "a trader")
        end
        local link = LinkOf(entry)
        if not link then
            GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(GAMEPAD_RIGHT_TOOLTIP, entry.name, text or "")
            return
        end
        -- Undamaged and charged: a link made from a key says neither.
        link = GSL.Item.Whole(link)
        GSL.Tooltip.SetContext(link, text and TableUtils.Lines(text) or nil)
        local ok, err = pcall(function()
            if listing then
                local seller = self.ctx.sellerName(row)
                GAMEPAD_TOOLTIPS:LayoutGuildStoreSearchResult(GAMEPAD_RIGHT_TOOLTIP, link, row.stack, seller ~= "" and seller or nil)
            else
                GAMEPAD_TOOLTIPS:LayoutItem(GAMEPAD_RIGHT_TOOLTIP, link)
            end
        end)
        GSL.Tooltip.SetContext(nil)
        if not ok then
            error(err, 0)
        end
    end

    function Screen:OnSelectionChanged(oldData, newData)
        ZO_GamepadInteractiveSortFilterList.OnSelectionChanged(self, oldData, newData)
        GSL.SafeCall("TableTooltip", self.UpdateTooltip, self)
        self:UpdateKeybinds()
    end

    -- ------------------------------------------------------------ showing and hiding

    ---@return boolean
    function Screen:IsShowing()
        return self.listFragment ~= nil and self.listFragment:IsShowing()
    end

    function Screen:OnShowing()
        -- Back from a preview: the rows are as they were left, and the cursor goes to its row.
        local back = self.away
        self.away = nil
        if not (back and self.kind and self.entries) then
            back = nil
            -- A view; or, opened on the item of a row of a trader's results, that item's listings.
            self.sold, self.item, self.listed, self.listedSort = nil, nil, atTrader and atTrader.listed or nil, nil
            self:SetRowKeybinds(self.listed and self.itemKeybinds or self:RootKeybinds())
        end
        -- The buttons first, on their own: whatever goes wrong after, Back is there. Where the
        -- game's list cannot be made active, Back alone is put on the strip.
        local active = GSL.SafeCall("TableActivate", function() self:Activate() end)
        if not active and not self.rescued then
            self.rescued = atTrader and self.traderRescueKeybinds or self.rescueKeybinds
            KEYBIND_STRIP:AddKeybindButtonGroup(self.rescued)
        end
        if back then
            GSL.SafeCall("TableBackFromPreview", function()
                pcall(ZO_ScrollList_SelectDataAndScrollIntoView, self.list, back, nil, true)
                self:UpdateTooltip()
                self:UpdateKeybinds()
            end)
            return
        end
        GSL.SafeCall("TableShowing", function()
            local options = self.options
            self.root = nil
            if options.guildId and not Store.Record(options.guildId) then
                options.guildId = nil
            end
            if options.traderId and not GSL.Scan.Record(options.traderId) then
                options.traderId = nil
            end
            self.searchText = false -- unlike any search: the words in the box are put into effect again
            self:ApplySearchText()
            GSL.Log("table showing: %s", GSL.MemText())
            self:ApplyView()
            self:Read()
        end)
    end

    ---The game's, which closes the list's own dropdown where it is open; the two the Market has
    ---more are closed here first. Left open under a table that hid (the trader walked off, the
    ---player was attacked), a dropdown's list stayed drawn over the world, in no fragment, with
    ---its buttons' state pushed on the strip (zo_combobox_gamepad.lua:180-191; found in review,
    ---2026-12-06). Closed as the game closes its own: without its callback, what was half
    ---chosen let go.
    function Screen:Deactivate(...)
        for _, filter in ipairs(self.more or {}) do
            if filter.dropdown:IsActive() then
                filter.pending = nil
                filter.dropdown:Deactivate(true)
                GSL.Count("tableMoreFilterClosedUnder")
            end
        end
        return ZO_GamepadInteractiveSortFilterList.Deactivate(self, ...)
    end

    function Screen:OnHiding()
        GSL.SafeCall("TableDeactivate", function() ZO_GamepadInteractiveSortFilterList.OnHiding(self) end)
        -- A reading still under way is waited on by no screen: its share of a frame is the usual one again (QueryActions).
        if self.job then
            self.job.urgent = false
        end
        if self.rescued then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.rescued)
            self.rescued = nil
        end
        -- Left for a preview (Preview was pressed this moment): the rows are held for the way back.
        -- (Never inside a trader: there is no Preview there.)
        if self.away and not atTrader and GetGameTimeMilliseconds() - (self.awayMs or 0) <= AWAY_MS then
            GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
            return
        end
        self.away = nil
        GSL.SafeCall("TableHiding", function()
            Query.Cancel(self.job)
            self.job = nil
            -- Rows and the search's item set are held only while the screen is open. (And what
            -- a scan under the table gave: its rows by their item, the scan's deals and its
            -- record, which for a scan not kept nothing else holds. Found in review, 2026-12-06.)
            self.result, self.entries, self.kind, self.ctx = nil, nil, nil, nil
            self.woven, self.tradeSpec = nil, nil
            self.root = nil
            self.allowed = nil
            self.searchWords = nil
            self.sold, self.item, self.listed = nil, nil, nil
            self.pendingSource = nil
            ZO_ClearNumericallyIndexedTable(ZO_ScrollList_GetDataList(self.list))
            ZO_ScrollList_Commit(self.list)
            GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
        end)
        -- Inside a trader, however the table came to hide (Back, the trader's screen closing
        -- under it): the trader's own pieces are given back, last, with the table's buttons off
        -- the strip already.
        if atTrader then
            GSL.SafeCall("TableLeaveTrader", LeaveTrader)
        end
    end
end

-- ---------------------------------------------------------------- inside a guild trader's scene
--
-- The table shown at a guild trader, with the trader left open under it: for the minutes a scan
-- turns the trader's pages, and for the item of a row of the trader's results.
--
-- No scene is shown for it. On the console a scene shown over a trader ends the visit, whatever
-- kind of scene (0.18.0 pushed a scene of the trader's own interaction: three times the trader
-- closed under it and the UI was reloaded with add-ons off; the user's logs of 2026-12-05). So
-- the trader's scene stays the scene on show and the table is put into it as it stands:
--   seen      the table's own fragment and the background of quadrants 1 to 3 are added to the
--             scene on show (SCENE_MANAGER:AddFragment: a fragment for as long as that scene
--             shows, which the game takes off again when the scene hides), and the trader's own
--             controls under the table (its header and filters, its results list, the two
--             backgrounds it stands on) are put out of sight;
--   buttons   the trader's results list and its header's tab bar are made inactive, which takes
--             their buttons off the strip (both shoulders are the tab bar's), and the table is
--             made active as it is in its own scene;
--   pages     the trader's screen takes no lock while the table is up and does not make its
--             results active when a page comes (Deals.SetAway: both would take the strip from
--             the table), and a scan's pages turn on underneath.
-- Leaving puts each of those back, in LeaveTrader, which the table's hiding runs however it
-- comes about. A control is put back in sight only where its fragment still shows it: with the
-- trader's scene itself hiding, the game's fragments hide their controls themselves, and one
-- put back in sight after that would stay over the world.
--
-- From the game's source (tradinghouse_gamepad.lua, tradinghouse_browseresults_gamepad.lua,
-- zo_scenemanager_base.lua) and run offline only; not seen on a console.

---@return table|nil trader the trader's screen, @return table|nil results its results list, @return table|nil scene its scene
local function TraderParts()
    local trader, results, scene = rawget(_G, "TRADING_HOUSE_GAMEPAD"), rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS"), rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    if type(trader) ~= "table" or type(results) ~= "table" or type(scene) ~= "table" then
        return nil, nil, nil
    end
    return trader, results, scene
end

---The pieces of the trader's screen the table puts out of sight while it is up, each with the
---fragment of the game's that shows and hides it.
---@return table[] { name, control, fragment }
local function TraderPieces()
    local trader, results = TraderParts()
    if not trader then
        return {}
    end
    return {
        { name = "screen", control = trader.control, fragment = rawget(_G, "GAMEPAD_TRADING_HOUSE_FRAGMENT") },
        { name = "results", control = results.control, fragment = type(results.GetListFragment) == "function" and results:GetListFragment() or nil },
        { name = "quadrant 1", control = rawget(_G, "ZO_SharedGamepadNavQuadrant_1_Background"), fragment = rawget(_G, "GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT") },
        { name = "quadrants 2-3", control = rawget(_G, "ZO_SharedGamepadNavQuadrant_2_3_Background"), fragment = rawget(_G, "GAMEPAD_NAV_QUADRANT_2_3_BACKGROUND_FRAGMENT") },
    }
end

---The trader's screen as it stands, in a line for the log: its scene and the subscene of its
---tab, each piece's fragment and whether its control is in sight, what is active. Written
---where the table goes up and comes off, and each time a trader's screen has come up: a blank
---trader then shows in the export which piece was out of step, and since when.
---@return string
function Table.TraderState()
    local trader, results, scene = TraderParts()
    if not trader then
        return "no trader's screen"
    end
    local words = {}
    local function Add(text, ...)
        words[#words + 1] = GSL.Fmt(text, ...)
    end
    Add("scene %s", tostring(scene.GetState and scene:GetState()))
    local manager = rawget(_G, "TRADING_HOUSE_GAMEPAD_SUBSCENE_MANAGER")
    local subscene = type(manager) == "table" and type(manager.GetCurrentScene) == "function" and manager:GetCurrentScene() or nil
    if type(subscene) == "table" then
        Add("subscene %s %s", tostring(subscene.GetName and subscene:GetName()), tostring(subscene.GetState and subscene:GetState()))
    else
        Add("no subscene")
    end
    for _, piece in ipairs(TraderPieces()) do
        local control, fragment = piece.control, piece.fragment
        Add("%s %s/%s", piece.name, type(fragment) == "table" and type(fragment.GetState) == "function" and tostring(fragment:GetState()) or "?",
            control and (control:IsHidden() and "out of sight" or GSL.Fmt("in sight%s", (type(control.GetAlpha) == "function" and control:GetAlpha() < 1) and GSL.Fmt(" at %.1f", control:GetAlpha()) or "")) or "no control")
    end
    local tabBar = trader.header and trader.header.tabBar
    Add("results %s, tabs %s, %s", results:IsActive() and "active" or "not active", (type(tabBar) == "table" and tabBar.active) and "active" or "not active",
        trader.lockedForInput and "locked" or "not locked")
    Add("table %s", atTrader and "up" or "not up")
    return table.concat(words, "; ")
end

---A piece of the trader's screen that its own fragment shows and that is out of sight all the
---same is put back in sight: nothing of the game's leaves it so, and the table is not up.
---@param when string for the log
---@return integer pieces put back
local function MendTrader(when)
    if atTrader then
        return 0
    end
    local mended = {}
    for _, piece in ipairs(TraderPieces()) do
        local control, fragment = piece.control, piece.fragment
        if control and type(fragment) == "table" and type(fragment.GetState) == "function" and fragment:GetState() == SCENE_FRAGMENT_SHOWN and control:IsHidden() then
            control:SetHidden(false)
            mended[#mended + 1] = piece.name
        end
    end
    if #mended > 0 then
        GSL.Count("traderMended", #mended)
        GSL.Log("table: %s: put back in sight, shown by the game and out of sight all the same: %s", when, table.concat(mended, ", "))
    end
    return #mended
end

---@param trader table
---@return table|nil the tab bar of the trader's header (Browse, Sell, Listings), which holds both shoulders while active
local function TabBar(trader)
    local header = trader.header
    local tabBar = header and header.tabBar
    return type(tabBar) == "table" and tabBar or nil
end

---Give the trader's screen back as it was before the table went up in its scene. Once per going up.
LeaveTrader = function()
    local state = atTrader
    if not state then
        return
    end
    atTrader = nil
    local trader, results, scene = TraderParts()
    local showing = scene ~= nil and scene:IsShowing()
    -- The background the table stood on is taken off the scene again. With the trader's scene
    -- itself hiding, the game takes it off (a fragment added to a scene on show goes with that
    -- scene), and the scene's list of fragments is not touched while it is walked.
    local background = rawget(_G, "GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT")
    if background and showing then
        SCENE_MANAGER:RemoveFragment(background)
    end
    -- Each piece back in sight unless its own fragment has hidden it for good by now. One whose
    -- fragment is still hiding is given back too: the game's fragments hide at the end of an
    -- animation on the control, and one begun on a control this add-on had put out of sight
    -- did not end on the console. The Browse tab's fragments stood hiding, the tab could not be
    -- shown again, and the next trader's results were blank (the user, 2026-12-05, after
    -- leaving a scan by the button that closes every menu; his log: "0 of 4 of its pieces back").
    local back = 0
    for _, part in ipairs(state.hid) do
        local gone = not showing
        if part.fragment then
            gone = part.fragment:IsHidden()
        end
        if not gone then
            part.control:SetHidden(false)
            back = back + 1
        end
    end
    -- The trader's screen locks itself again, and its results are made active by a page as ever.
    GSL.Deals.SetAway(false)
    local restored = "the trader's scene is going: its input is its own to end"
    if trader and results and showing then
        local tabBar = TabBar(trader)
        if state.header and tabBar and not tabBar.active then
            ZO_GamepadGenericHeader_Activate(trader.header)
        end
        if not results:IsActive() then
            results:Activate()
        end
        -- The cursor on the row it was on, where the list still holds that row (a page turned since holds others).
        local cursor = state.cursor
        local held = cursor and type(results.searchResultItemDataList) == "table" and results.searchResultItemDataList[cursor.slotIndex] == cursor
        if held and results.list then
            local NO_CALLBACK, ANIMATE_INSTANTLY = nil, true
            pcall(ZO_ScrollList_SelectDataAndScrollIntoView, results.list, cursor, NO_CALLBACK, ANIMATE_INSTANTLY)
        end
        restored = GSL.Fmt("its results active again%s", held and ", the cursor on its row" or "")
    end
    GSL.Log("table: off the trader's screen: %d of %d of its pieces back in sight; %s; %s; %s", back, #state.hid, restored, Table.TraderState(), GSL.MemText())
end

-- ---------------------------------------------------------------- scene

local function CreateScreen()
    GSL.Log("creating the wide screen; %s", GSL.MemText())
    local control = rawget(_G, Table.CONTROL_NAME)
    if not control then
        error("its controls are not there (GuildSalesLedgerTable.xml did not load)", 0)
    end
    control:SetHidden(true)
    DefineScreen()
    local created = Screen:New(control)

    -- The fragments of the game's add-on browser, which is this layout: a list over quadrants 1 to
    -- 3 and a tooltip in the fourth.
    local scene = ZO_Scene:New(Table.SCENE_NAME, SCENE_MANAGER)
    scene:AddFragment(created:GetListFragment())
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_RIGHT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)

    -- The game ends the visit under the table (the trader walks off, the player is attacked):
    -- its own listener hides the trader's scene, and the table with it; this is for a client
    -- where that should not happen.
    if rawget(_G, "EVENT_CLOSE_TRADING_HOUSE") then
        EVENT_MANAGER:RegisterForEvent(GSL.name .. "_TableTrader", EVENT_CLOSE_TRADING_HOUSE, GSL.Guard("TableTraderClosed", function()
            if atTrader then
                GSL.Log("table: the trader closed under the table: leaving")
                Table.CloseAtTrader()
            end
        end))
    end

    screen = created
    -- A scan under the table: its progress in the line under the title; ended, the market is read anew.
    GSL.Scan.Listen(GSL.Guard("TableScan", function(event, data)
        if not (screen and screen:IsShowing()) then
            return
        end
        if event == "page" then
            -- The line under the title alone: the row's tooltip is left as the player has it
            -- (the trader's results do not touch it while the table is up: DealsActions). A
            -- page with deals on it: they are taken in among the Market's rows.
            if data and (data.deals or 0) > 0 and screen:Kind() == "trade" then
                screen:Weave()
            else
                screen:RefreshStatus()
            end
        elseif event == "scanned" then
            -- (Looking at one item: the Market under it is of the scans as they were, and is read anew on the way back.)
            screen.root = nil
            if screen:Kind() == "trade" then
                screen.keepFocus = not screen:IsPanelFocused()
                screen:Read()
            else
                screen:RefreshStatus()
            end
        end
    end))
end

---@return boolean created the screen exists
local function EnsureScreen()
    if screen then
        return true
    end
    if creationError then
        return false
    end
    if not (rawget(_G, "ZO_GamepadInteractiveSortFilterList") and rawget(_G, "SCENE_MANAGER") and rawget(_G, "GAMEPAD_TOOLTIPS")) then
        creationError = "the game's sortable gamepad list is not there"
        return false
    end
    local ok, err = pcall(CreateScreen)
    if not ok then
        creationError = tostring(err)
        table.insert(GSL.diagnostics.errors, "CreateTable: " .. creationError)
        GSL.Log("ERROR CreateTable: %s", creationError)
        return false
    end
    return true
end

---The words typed in the search box before a scan put its page up with the box empty, back in the
---box: for every opening of the table that is not such a page. What was typed on the scan's page
---goes, as its ticks do.
local function WordsBack()
    if screen and screen.wordsAway ~= nil then
        if screen.searchEdit and (screen.searchEdit:GetText() or "") ~= screen.wordsAway then
            screen.searchEdit:SetText(screen.wordsAway)
        end
        screen.wordsAway = nil
    end
end

---Open the wide screen.
---@param fromMenu boolean|nil opened from a menu: Back returns to that menu
---@param view string|nil "deals", "market", "listings" or "scans": on that view of the trader scans; nil: on what sold, the view last shown of it
---@return boolean opened false where the screen could not be made (Table.GetCreationError says why)
function Table.Open(fromMenu, view)
    if not EnsureScreen() then
        return false
    end
    if Table.IsShowing() then
        return true
    end
    screen.away = nil       -- opened, not come back to from a preview: read afresh
    WordsBack()
    screen.options = SavedOptions()
    local options = screen.options
    if view == "deals" or view == "market" or view == "listings" or view == "scans" or view == "trade" then
        options.view = view
    elseif not OldViews() then
        options.view = "trade"      -- opened with no view named: the Market
    elseif BrowseUtils.IsScanView(options.view) or options.view == "scans" or options.view == "trade" then
        options.view = "items"
    end
    -- The three views the one table took the place of open as it, with the ticks as they were
    -- left (the user, 2026-12-05: "every time I open the deals or the market ... the filters
    -- are not persisted ... the fast sellers one is always unchecked when I open it up": through
    -- 0.25.0 the Deals entry set the kinds to Deals alone and the others cleared them). The
    -- Deals entry ticks Deals in where it is not; everything else stands.
    if not OldViews() and TableUtils.OLD_VIEW[options.view] then
        if view == "deals" and GSL.FinderUtils.TickOf(options.kinds, "deal") ~= "in" then
            local kinds = { "deal" }
            for _, tick in ipairs(options.kinds or {}) do
                if tick ~= GSL.FinderUtils.NOT .. "deal" then
                    kinds[#kinds + 1] = tick
                end
            end
            options.kinds = kinds
            GSL.FinderUtils.Normalize(options)
        end
        options.view = "trade"
    end
    if not OldViews() and not TableUtils.NEW_VIEW[options.view] then
        options.view = "trade"      -- a view saved from before the Market and the scans were the two
    end
    if fromMenu then
        SCENE_MANAGER:Push(Table.SCENE_NAME)
    else
        SCENE_MANAGER:Show(Table.SCENE_NAME)
    end
    return true
end

---@return boolean the wide screen is up, in its own scene or inside a guild trader's
function Table.IsShowing()
    return screen ~= nil and (SCENE_MANAGER:IsShowing(Table.SCENE_NAME) or atTrader ~= nil)
end

---@return boolean the table is up inside a guild trader's scene
function Table.IsOverTrader()
    return atTrader ~= nil
end

---Show the table inside the guild trader's scene that is on show, the trader left open under it.
---@param listed table|nil the item whose listings over every scan it opens on: { key, quality, name }; nil: the Market
---@param dealsOnly boolean|nil put up by a scan of the trader: the Market with the deals ticked and nothing else (TableUtils.DealsOnly)
---@return boolean opened
---@return string|nil why not
function Table.OpenAtTrader(listed, dealsOnly)
    if not EnsureScreen() then
        return false, "the table could not be made: " .. tostring(creationError)
    end
    if Table.IsShowing() then
        return false, "the table is up already"
    end
    local trader, results, scene = TraderParts()
    if not (trader and results and scene) or type(SCENE_MANAGER.AddFragment) ~= "function" or type(SCENE_MANAGER.RemoveFragment) ~= "function" then
        return false, "the trader's screen is not as expected"
    end
    -- Only from the trader's results with the cursor in them: that is what is given back after.
    if not (scene:IsShowing() and SCENE_MANAGER:GetCurrentScene() == scene) then
        return false, "the trader's screen is not the one on show"
    end
    if not (results.control and not results.control:IsHidden() and results:IsActive() == true) then
        return false, "the trader's results are not up"
    end
    local state = { listed = listed, cursor = results:GetSelectedData(), hid = {}, header = false }
    local before = Table.TraderState()
    -- The trader's scene beginning to hide gives its screen back first, while every fragment of
    -- it still shows: what the game then hides, it hides as it left it. (The table's own
    -- fragment hides too late for that: after the scene's, and after the Browse tab's began.)
    -- First of the scene's callbacks, by a priority (zo_callbackobject.lua:22, 54-59): the
    -- Browse tab's results list and its background are a subscene's fragments, and the
    -- subscene's manager hides them from a callback on this scene that it registered as the
    -- trader's screen was made (zo_scenemanager_base.lua:33-58). Through 0.25.0 this one ran
    -- after that one: the two were told to hide while still out of sight, and the next trader's
    -- listing pages were blank (the user, 2026-12-05, on 0.25.0: "I'm still getting trader
    -- listing pages that are completely blank, so something is not being unhooked correctly").
    Table.WatchTrader()
    local ok, err = pcall(function()
        -- The lock first: one held is given back by the trader's own unlocking, with its results
        -- still active (so it does not hand the cursor to the Browse tab's filters), and from
        -- here on none is taken and the results' Deactivate is no leaving of them (DealsActions).
        GSL.Deals.SetAway(true)
        results:Deactivate()
        local tabBar = TabBar(trader)
        if tabBar and tabBar.active and rawget(_G, "ZO_GamepadGenericHeader_Deactivate") and rawget(_G, "ZO_GamepadGenericHeader_Activate") then
            ZO_GamepadGenericHeader_Deactivate(trader.header)
            state.header = true
        end
        local function Hide(control, fragment)
            if control and not control:IsHidden() then
                control:SetHidden(true)
                state.hid[#state.hid + 1] = { control = control, fragment = type(fragment) == "table" and fragment or nil }
            end
        end
        Hide(trader.control, rawget(_G, "GAMEPAD_TRADING_HOUSE_FRAGMENT"))
        Hide(results.control, type(results.GetListFragment) == "function" and results:GetListFragment() or nil)
        Hide(rawget(_G, "ZO_SharedGamepadNavQuadrant_1_Background"), rawget(_G, "GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT"))
        Hide(rawget(_G, "ZO_SharedGamepadNavQuadrant_2_3_Background"), rawget(_G, "GAMEPAD_NAV_QUADRANT_2_3_BACKGROUND_FRAGMENT"))
        atTrader = state
        screen.away = nil
        screen.options = SavedOptions()
        if dealsOnly and not listed and not OldViews() then
            -- A page of its own: the ticks the Market was left with elsewhere stand.
            screen.options = TableUtils.DealsOnly(screen.options)
            -- The words typed are a filter too, and the box is the one place they are kept:
            -- they are put by for the Market opened anywhere else (WordsBack; the user,
            -- 2026-12-06: "have it open with whatever filters you had last". Found in review).
            if screen.searchEdit then
                if screen.wordsAway == nil then
                    screen.wordsAway = screen.searchEdit:GetText() or ""
                end
                if (screen.searchEdit:GetText() or "") ~= "" then
                    screen.searchEdit:SetText("")
                end
            end
        else
            WordsBack()
        end
        screen.options.view = OldViews() and "deals" or "trade"
        GSL.Count("tableAtTrader")
        GSL.Log("table: into the trader's scene, on %s; a scan under it: %s; %d of the trader's pieces out of sight, its tabs %s; before: %s; %s", listed and tostring(listed.key) or "the Market",
            tostring(GSL.Scan.RunText()), #state.hid, state.header and "off the strip" or "left as they were", before, GSL.MemText())
        local background = rawget(_G, "GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT")
        if background then
            SCENE_MANAGER:AddFragment(background)
        end
        SCENE_MANAGER:AddFragment(screen.listFragment)
    end)
    if ok and screen:IsShowing() then
        return true, nil
    end
    -- It did not come up: whatever was done is undone, and the trader's screen is as it was.
    local why = ok and "the scene did not take the table" or tostring(err)
    GSL.Log("ERROR table: not shown inside the trader's scene: %s", why)
    atTrader = state
    SCENE_MANAGER:RemoveFragment(screen.listFragment)
    if atTrader then
        GSL.SafeCall("TableLeaveTrader", LeaveTrader)
    end
    return false, why
end

---Watch the trader's scene, once (at the UI's load, and again from OpenAtTrader should that
---have been too early). Its hiding under the table gives the trader's screen back first; its
---coming up writes how the screen stands, and mends a piece left out of sight.
function Table.WatchTrader()
    local _trader, _results, scene = TraderParts()
    if sceneWatched or not (scene and type(scene.RegisterCallback) == "function") then
        return
    end
    sceneWatched = true
    local NO_ARGUMENT, FIRST = nil, 1
    scene:RegisterCallback("StateChange", GSL.Guard("TableTraderScene", function(_oldState, newState)
        if newState == SCENE_HIDING and atTrader then
            GSL.Log("table: the trader's scene begins to hide under the table: its screen is given back first; %s", Table.TraderState())
            LeaveTrader()
        elseif newState == SCENE_SHOWN and not atTrader then
            -- A moment later: the subscene's fragments come up after the scene's.
            zo_callLater(GSL.Guard("TableTraderUp", function()
                if scene:GetState() == SCENE_SHOWN and not atTrader then
                    GSL.Log("table: a trader's screen is up: %s", Table.TraderState())
                    MendTrader("a trader's screen is up")
                end
            end), TRADER_UP_MS)
        end
    end), NO_ARGUMENT, FIRST)
end

---Take the table off the trader's screen, which is given back as it was.
---@return boolean closed false where it was not up there
function Table.CloseAtTrader()
    if not (screen and atTrader) then
        return false
    end
    -- The table's hiding gives the trader's pieces back (Screen:OnHiding).
    SCENE_MANAGER:RemoveFragment(screen.listFragment)
    if atTrader then
        GSL.SafeCall("TableLeaveTrader", LeaveTrader)      -- it was not on the scene to be taken off: given back all the same
    end
    return true
end

---@return string|nil
function Table.GetCreationError()
    return creationError
end

---@return table|nil the screen object (tests)
function Table.GetScreen()
    return screen
end

GSL.Table = Table
