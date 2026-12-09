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
--             Preview Anywhere installed: that add-on's preview scene, and Back to the row left;
--             inside a guild trader's scene, with the Preview at a trader setting on, the game's
--             own preview in that scene, no scene shown (Screen:PreviewAtTrader)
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
local HEAD_TYPE = 2             -- a heading over the Scans' small table Here and over the Scans below it: the cursor passes over it (gsl-scansview)
local NAME_KEY = "name"

local READING_TEXT = "Reading the ledger."
local READING_SCANS_TEXT = "Reading the trader scans."
local NO_MATCH_TEXT = "No sale matches."
local NO_DEAL_MATCH_TEXT = "No deal matches."
local NO_ITEM_MATCH_TEXT = "No item matches."
local NO_TRADER_MATCH_TEXT = "No trader matches."
-- A hiding this soon after Preview was pressed is the leaving for the preview: the rows are held.
local AWAY_MS = 2000
-- Why the preview at a trader is not offered, where a piece of the game it needs is missing:
-- written to the log once (Screen:PreviewAtTrader).
local previewMissing = nil

local screen = nil
local creationError = nil
local Screen = nil
-- While the table is up inside a guild trader's scene (Table.OpenAtTrader): { listed (the item it
-- was opened on; nil: the Market), cursor (the row of the trader's results the cursor was on),
-- hid (the trader's controls put out of sight: { control, fragment }), header (the trader's tab
-- bar was taken off the strip) }. nil anywhere else.
local atTrader = nil
local sceneWatched = false      -- the trader's scene is watched (Table.WatchTrader)
-- The table left with a trader's scene while it stood aside for a search at the trader's own screen (LeaveTrader): put
-- up again in the same visit by the way back, it keeps the words in its search box (Table.OpenAtTrader; gsl-ux, Y1).
local keepWords = false
-- Where he left the table (gsl-reopen): the page and the row under the cursor as it last closed for good, which the next
-- opening not on an item comes back to (Opening). The tab is also the saved `options.view`; the row is of the session
-- only. One table, made once and filled in place (Screen:Leave): { kind, key (the row's item), trader (a Scans row's),
-- here (a pinned Scans row) }; kind nil: nothing left yet this session.
local left = { kind = nil, key = nil, trader = nil, here = false }
local TAB_NAMES = { trade = "the Market", scans = "the Scans", trades = "Trades" }
local TRADER_UP_MS = 1000       -- after a trader's scene has shown: its state is written, a piece left out of sight is mended
local LeaveTrader       -- defined with the scene, below

---@return boolean the Old views setting: Deals, Listings and the market by price band are stepped through, and not the one table
local function OldViews()
    return GSL.Fixed.oldViews == true     -- (gsl-close, 2026-12-07: the constant, off; the saved key through 0.40.0, read by nothing now)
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
        local red = name == "red" and rawget(_G, "ZO_ERROR_COLOR")
        if type(red) == "table" and type(red.UnpackRGB) == "function" then
            color = { red:UnpackRGB() }       -- (the game's error red, defaultcolordefs.lua:306: an old scan, gsl-scansview)
        end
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
        self.own = nil           -- what is set on the pages of the one item open, gone with it (Screen:Own): { days, sort = { [kind] = { column, down } }, saleSort }
        self.searchText = nil    -- the search in effect, its words joined
        self.searchWords = nil
        self.allowed = nil       -- the ledger's items whose name holds every word
        self.job = nil           -- the reading under way
        self.quiet = nil         -- a reading under way with the rows in hand left on show (ReadQuietly)
        self.progress = 0        -- how far it is, 0 to 1
        self.extras = nil        -- the tabs and the bar over the header (Screen:Extras)
        self.result = nil        -- what the reading brought: { kind, rows, total, totals, summary }
        self.entries = nil       -- its rows as the table holds them (TableUtils.Entry)
        self.kind = nil          -- the kind of rows in hand
        self.ctx = nil           -- what a cell's text is made with
        self.shown, self.matched = 0, 0
        self.root = nil          -- the view's rows, kept while one item's sales are listed (Screen:Kept)
        self.tabs = nil          -- the tab's rows, kept while the other tab is shown: { trade, scans } (Screen:Kept; gsl-ux, U6)
        self.seek = nil          -- the row the cursor goes to when the reading under way ends: { kind, key | trader } (Screen:SeekRow)
        self.fromScans = nil     -- a trader's Listings opened from the Scans: { traderId }, the way Back goes (BackToScans)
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
        fragment:RegisterCallback("StateChange", GSL.Metered("TableFragment", function(_oldState, newState)
            if newState == SCENE_FRAGMENT_SHOWING then
                self:OnShowing()
            elseif newState == SCENE_FRAGMENT_SHOWN then
                GSL.SafeCall("TableFitShown", self.FitList, self)     -- laid out by now (FitList)
                self:OnShown()
            elseif newState == SCENE_FRAGMENT_HIDING then
                -- ONE RULE for every path that puts the table out of sight with its fragment left
                -- in a scene (standing aside for a search, a preview at a trader): the control is
                -- in sight again by the time its fragment begins to hide (the state changes before
                -- the fragment's Hide is called, zo_scenefragment.lua:168-170). The user, 2026-12-06
                -- about 23:08, on 0.33.8: "the market rendering is just totally blank", at the next
                -- trader after the game's preview from a Search Trader, the table then standing
                -- aside. 0.33.9 put the control in sight on that path (LeaveTrader), on the reading
                -- that a fade begun on a control out of sight never ends on a console. NOT
                -- ESTABLISHED: this fragment is a ZO_SimpleSceneFragment, which hides at once with
                -- no fade (zo_scenefragmenttemplates.lua:14-22; review-faults.md, finding 1), so
                -- how the control stayed out of sight is not known from the source. Hence three
                -- guards, each harmless: LeaveTrader's, this one, and OpenAtTrader's, which puts
                -- the control in sight as the table goes up and writes what it found.
                if self.control:IsHidden() then
                    self.control:SetHidden(false)
                    GSL.Count("tableInSightToHide")
                    GSL.Log("table: its control is put back in sight as its fragment begins to hide (it stood aside, or under a preview)")
                end
                self:OnHiding()
            elseif newState == SCENE_FRAGMENT_HIDDEN then
                self:OnHidden()
            end
        end))
        self.listFragment = fragment
    end

    function Screen:InitializeSortFilterList(...)
        ZO_GamepadInteractiveSortFilterList.InitializeSortFilterList(self, ...)
        ZO_ScrollList_AddDataType(self.list, ROW_TYPE, ROW_TEMPLATE, ROW_HEIGHT, function(control, entry)
            GSL.SafeCall("TableRow", self.SetupRow, self, control, entry)
        end)
        -- (gsl-scansview.) The headings of the Scans' two tables: rows of the same template, the cursor's list passing
        -- over them as the game's list passes over a type it is told is not selectable (scrolltemplates.lua:1201, and its
        -- CanSelectData in ZO_ScrollList_SelectNextData, SelectPreviousData, AtTopOfList, AutoSelectData).
        ZO_ScrollList_AddDataType(self.list, HEAD_TYPE, ROW_TEMPLATE, ROW_HEIGHT, function(control, heading)
            GSL.SafeCall("TableHeading", self.SetupHeading, self, control, heading)
        end)
        ZO_ScrollList_SetTypeSelectable(self.list, HEAD_TYPE, false)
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
        -- The Trades tab's one more, how far back (gsl-trades2, TableUtils.TRADES_WITHIN), beside its ticks: shown on
        -- Trades alone, as the two above on the Market alone, so left and right step list, how far back, search.
        self.tradesWhenFilter = Make("TradesWhenFilter", false, first)
        GSL.Log("table: the Market's two dropdowns more made, and Trades' one")
    end

    ---The dropdowns' widths: three and the search box across the header in the Market; the
    ---list's own alone, as wide as the game makes it, in every other view.
    function Screen:LayoutFilters()
        local trade = self:Kind() == "trade" and self.seenFilter ~= nil
        local trades = self.tradesWhenFilter ~= nil and self:OnTrades()
        local width = FILTER_W_MAX
        if trade or trades then
            local across = self.contentHeader:GetWidth()
            width = type(across) == "number" and across > 0 and math.floor((across - FILTER_SEARCH_W - 2 * FILTER_GAP) / 3) or FILTER_W_UNKNOWN
            width = math.max(FILTER_W_MIN, math.min(FILTER_W_MAX, width))
        end
        for _, filter in ipairs(self.more or {}) do
            local show = filter == self.tradesWhenFilter and trades or (filter ~= self.tradesWhenFilter and trade)
            filter.control:SetHidden(not show)
            -- The cursor left on one that is going out of sight (a shoulder pressed at the top) goes to the first.
            if not show and self.filterSwitcher:GetFocusItem() == filter.entry then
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
        if self.tradesWhenFilter and self:OnTrades() then
            self:RefreshTradesWhen()
            return
        end
        if not (self:Kind() == "trade" and self.seenFilter) then
            return
        end
        local FinderUtils, options = GSL.FinderUtils, self.options
        -- The categories: boxes of three states, as the kinds' were through 0.31.0 (RefreshDropdown; the kinds' have two from 0.32.0).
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
        if pending and filter == self.tradesWhenFilter then
            -- How far back on Trades (gsl-trades2): saved with the tab's options, the rows read again where it changed.
            if self:OnTrades() and self.options.tradesWithin ~= pending.within then
                GSL.SafeCall("TableTradesWithin", function()
                    self.options.tradesWithin = TableUtils.TradesWithin(pending.within)
                    GSL.Count("tableTradesWithin")
                    self:Read()
                end)
            end
            return
        end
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
        -- (And Trades' three ticks, Purchases, Sales and Flips: gsl-trades round 2, card B2.)
        local checkboxes = self:Kind() == "deals" or self:Kind() == "market" or self:Kind() == "trade" or self:OnTrades()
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
        if not self:FocusSearch() then
            return
        end
        self.jumped = true
        self.searchEdit:TakeFocus()
        GSL.Count("tableSearchJumps")
    end

    ---The cursor onto the search box: lit, the text entry not opened (the first button there opens it, as on the box
    ---at any time: zo_interactivesortfilterlist_gamepad.lua:270-275, 304-314). One way to the box for the three that
    ---go there: an opening with no item in hand (OnShowing; gsl-ux, U1), an empty Market with words typed (TakeRows;
    ---U2) and D-pad right on a row (JumpToSearch, which then opens the text entry).
    ---The owner, 2026-12-07: "look at the filters when I'm on different views in the market. I think the cursor
    ---should probably focus the search box if I just straight up open the market or whatever."
    ---The two calls are the ones D-pad right has made since 0.16.0, and the game's own way for a list of this class
    ---whose cursor starts on its filters: its Group Finder's results, a subclass of the same base, make their filters'
    ---focus area the active one as the list is made active in its fragment's showing, and from an empty list
    ---(ingame/groupfinder/gamepad/groupfinder_searchresults_gamepad.lua:1003-1010, 1022-1030, 943-946; 1087-1094).
    ---Which of the filters has the cursor is the filters' own focus, set by its place (libraries/zo_focus/gamepad/
    ---zo_gamepadfocus.lua:291-314: set on an active focus it is taken at once, the entry's highlight played; its
    ---focus-changed callback asks the box to lose a text entry it does not have, as every step between two filters
    ---does: zo_interactivesortfilterlist_gamepad.lua:208-211). No TakeFocus here: on a console that raises the
    ---virtual keyboard, which a press asks for and an opening does not. From the game's source and run offline
    ---against the game's own ZO_GamepadFocus (test/ux_world.lua); not seen on a console.
    ---@return boolean moved false where the page has no search box to go to, or the list is not active
    function Screen:FocusSearch()
        if not (self.isActive and self.filtersFocalArea and self.filterSwitcher and self.searchEdit) or not self:HasFilterRow() then
            return false
        end
        if not self:AreFiltersFocused() then
            self:ActivateFocusArea(self.filtersFocalArea)
        end
        self.filterSwitcher:SetFocusByIndex(self.searchIndex or 2)      -- the search box is the last of the filters
        return true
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
                -- Inside a trader only with the Preview at a trader setting on (2026-12-06), and
                -- then never Preview Anywhere's scene: a scene that is not the trader's would end
                -- the visit (and a scan). There the game's preview is switched on in the trader's
                -- own scene (Screen:PreviewAtTrader). Through 0.33.0 there was no Preview there.
                visible = Visible(function() return self:PreviewLink() ~= nil and (not atTrader or self:CanPreviewAtTrader()) end),
                callback = GSL.Guard("TablePreview", function()
                    if atTrader then
                        self:PreviewAtTrader()
                    else
                        self:Preview()
                    end
                end),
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
        -- Named View Listings on every page (0.32.0; the user, 2026-12-06: "X on all the pages
        -- should say "View Listings," not "Its Listings.""; one name for it everywhere, beside
        -- View Sales, was settled on his behalf). The old names, through 0.31.0: Its Listings
        -- on the scans' first button, Where Listed on this button, on the first button of one
        -- item's sales, on the trader's own results and in the settings.
        local function ListedButton()
            return {
                name = "View Listings",
                keybind = "UI_SHORTCUT_QUATERNARY",
                visible = Visible(function() return self:TargetListed() ~= nil end),
                callback = GSL.Guard("TableOpenListed", function() self:OpenListed() end),
            }
        end

        -- A view's rows. Back is the game's own button: leaving the screen runs on the game's stack.
        -- On a trader's Listings opened from the Scans, Back goes to the Scans first (BackToScans) (gsl-pages, 2026-12-07. The owner was asked, 2026-12-06: "On the Scans page, press X on a trader, then Circle. It
        -- closes the whole table. Tell me if you'd rather it went back to the Scans page." He was told on 2026-12-07 that it would
        -- go back to the Scans page, as Back from an item's Listings or Sales returns to the Market, and did not object.
        -- Through 0.37.2 Back there left the table, and stopped a scan under it at a trader.)
        -- Its descriptor is the game's default made with that callback (keybindstrip.lua:142-152, 230); the hiding of
        -- the scene does not sit behind the way back: where that throws, the scene is hidden as before. Where Back leaves
        -- the screen, the descriptor holds the game's own callback instead (PlaceBack).
        self.rowsBack = KEYBIND_STRIP:GenerateGamepadBackButtonDescriptor(function()
            local ok, went = GSL.SafeCall("TableBackToScans", self.BackToScans, self)
            if not (ok and went) then
                SCENE_MANAGER:HideCurrentScene()
            end
        end)
        self.rootKeybinds =
        {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = Named(function() return self.kind == "scans" and "View Listings" or "View Sales" end),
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
            -- (gsl-views, 2026-12-07.) On a row of the Scans: Your Guilds, and there Trader Scans (GuildsForm has the
            -- words and the lines of the game's source that leave the button free there). On no other view's rows.
            {
                name = Named(function() return self:CutLabel() end),
                keybind = "UI_SHORTCUT_SECONDARY",
                visible = Visible(function()
                    local kind = self:Kind()
                    -- (gsl-trades round 2, card B2, the plan's E10: none on Trades, whose two forms are one list with ticks;
                    -- from card 3 to card B it switched Sold and Bought there.)
                    return (kind == "scans" or kind == "guilds") and self:CutLabel() ~= nil
                end),
                callback = GSL.Guard("TableGuildsForm", function()
                    self:GuildsForm()
                end),
            },
            -- D-pad right: to the search box (no button is drawn for it).
            {
                name = "Search",
                keybind = "UI_SHORTCUT_INPUT_RIGHT",
                ethereal = true,
                callback = GSL.Guard("TableJumpToSearch", function() self:JumpToSearch() end),
            },
            self.rowsBack,
        }
        -- One item's sales or its listings: the first button goes from the one to the other (the
        -- user, 2026-12-05: "that view can toggle between where it's listed and sales. I should
        -- be able to click X on it"), the shoulders to the views, Back returns to where it was
        -- opened from. The held button opens the listings from the sales as it does on a row.
        -- (The way to the listings reads View Listings from 0.32.0, by his words of 2026-12-06
        -- at ListedButton above, which supersede the old name Where Listed, taken from "where
        -- it's listed" here.)
        self.itemKeybinds =
        {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = Named(function() return self.listed and "View Sales" or "View Listings" end),
                keybind = "UI_SHORTCUT_PRIMARY",
                visible = Visible(function() return self:Drilled() end),
                callback = GSL.Guard("TableToggleItem", function() self:ToggleItem() end),
            },
            ListedButton(),
            PreviewButton(),
            -- (gsl-views, 2026-12-07.) One item's Listings by price and back, on a row: ByPrice has the words and the
            -- lines of the game's source that leave the button free there. Off the strip on the item's Sales.
            {
                name = Named(function() return self:CutLabel() end),
                keybind = "UI_SHORTCUT_SECONDARY",
                visible = Visible(function() return self.listed ~= nil and self:CutLabel() ~= nil end),
                callback = GSL.Guard("TableByPrice", function() self:ByPrice() end),
            },
        }
        ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.itemKeybinds, GAME_NAVIGATION_TYPE_BUTTON, GSL.Guard("TableCloseItem", function() self:CloseItem() end))

        -- The buttons other parts of the add-on have on a row (2026-12-06: the shortlist, ShortlistActions; gsl-buy,
        -- 2026-12-07: Buy, the listing bought at the trader open, BuyActions; through 0.49.0 also Search Trader,
        -- HandoffActions' head): each part makes its own, says when they show, and does its own work. Among a view's
        -- rows and one item's.
        for _, part in ipairs({ "Shortlist", "Buy" }) do
            local module = GSL[part]
            local ok, made = pcall(function() return type(module) == "table" and type(module.RowButtons) == "function" and module.RowButtons(self) or nil end)
            for _, descriptor in ipairs(ok and type(made) == "table" and made or {}) do
                self.rootKeybinds[#self.rootKeybinds + 1] = descriptor
                self.itemKeybinds[#self.itemKeybinds + 1] = descriptor
            end
        end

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
        -- Every Back that can leave the screen, with the add-on's own step it holds where Back stays inside (PlaceBack):
        -- the rows' and the base's on the headers and the search box's row (zo_interactivesortfilterlist_gamepad.lua:317, 338).
        self.backs = { { self.rowsBack, self.rowsBack.callback } }
        for _, area in ipairs({ self.filtersFocalArea or false, self.headersFocalArea or false }) do
            for _, descriptor in ipairs(area and area.keybindDescriptor or {}) do
                if descriptor.keybind == "UI_SHORTCUT_NEGATIVE" then
                    self.backs[#self.backs + 1] = { descriptor, descriptor.callback }
                end
            end
        end
        self:PlaceBack()


        -- At the top (the dropdown and the search box, the headers) the second button steps the
        -- view's cut: the period, the category, the price band. On a row it is the row's item.
        -- With one item open, the same button held goes from its sales to its listings and
        -- back: an empty table has no row for the first button (the cursor is up here).
        local function ToggleButton()
            return {
                name = Named(function() return self.listed and "View Sales" or "View Listings" end),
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
        -- (0.30.0: the Market and the scans are two tabs, the left shoulder to the one on the left
        -- and the right to the one on the right, and a shoulder with nowhere to go does nothing:
        -- TableUtils.StepTab. The old views are a ring still.)
        -- The shoulders have no button drawn on the strip at the foot (gsl-tidy; James, 2026-12-07:
        -- "The tab UI at the top looks pretty good, and because of that, I think we should remove L1
        -- and R1 from the bottom strip on the bottom of the page ... It's redundant there and kind of
        -- out of order, so remove those L1 R1 from all those screens"): the strip of tabs over the
        -- table shows each shoulder's mark where it goes somewhere (RefreshStrip), and the Old views
        -- setting's line of tabs its own (TabsText). A descriptor marked ethereal is pressed as any
        -- other and draws no button (zo_keybindstrip.lua:312, 399-400), as the game's own tab bars'
        -- shoulders are. The game reads no `visible` of it, only its `enabled` (663-690): so a
        -- shoulder with nowhere to go is not enabled; `visible` says the same for whoever lists the
        -- buttons in hand (the offline harness). Through 0.46.0 each stood on the strip, last (0.32.0,
        -- gamepadOrder 1000 and 1010), named after the view it went to.
        local function ViewButton(keybind, step)
            local goes = Visible(function()
                if not OldViews() then
                    return self:ViewAt(step) ~= nil
                end
                return step > 0 or self:ViewAt(-1) ~= self:ViewAt(1)
            end)
            return {
                name = Named(function() return BrowseUtils.VIEW_LABELS[self:ViewAt(step)] or "" end),
                keybind = keybind,
                ethereal = true,
                enabled = goes,
                visible = goes,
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
            -- (On the Scans too, which have no filter row from gsl-ux, U4: pressed there it clears the words typed
            -- on the Market, as before. His words above ask for the button to be found, so it stays where it was.)
            visible = Visible(function() return not self:Drilled() end),
            callback = GSL.Guard("TableClearFilters", function() self:ClearFilters() end),
        })
        -- No Stop Scan on the table's strip (0.32.0; the user, 2026-12-06: "When our user goes
        -- back, it should automatically stop the scan on whatever page they're currently on,
        -- and it should remove the Stop Scan button"): Back out of the table stops a scan under
        -- it (Table.BackAtTrader). From 0.22.0 through 0.31.0 the third button here, on every
        -- page inside a trader, read Stop Scan and left the table up, while Back left the table
        -- and the scan ran on. The trader's own results keep their Scan Trader / Stop Scan
        -- button as it is (ScanActions).

        -- Inside a guild trader's scene the game's Back would hide that scene, which is the visit
        -- itself: there Back takes the table off the trader's screen, and stops a scan under it
        -- (Table.BackAtTrader, 0.32.0). The same buttons otherwise
        -- (made last: the buttons added wherever the cursor is are in the view's group by now).
        -- (On a trader's Listings opened from the Scans: back to the Scans, stopping nothing, as Back from an item's
        -- Listings returns to its view; gsl-pages, 2026-12-07, BackToScans.)
        local leaveTrader = GSL.Guard("TableBackAtTrader", function()
            local ok, went = GSL.SafeCall("TableBackToScans", self.BackToScans, self)
            if not (ok and went) then
                Table.BackAtTrader()
            end
        end)
        local gameBack = self.rowsBack
        self.traderKeybinds = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
        for _, descriptor in ipairs(self.rootKeybinds) do
            if descriptor ~= gameBack then
                self.traderKeybinds[#self.traderKeybinds + 1] = descriptor
            end
        end
        ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.traderKeybinds, GAME_NAVIGATION_TYPE_BUTTON, leaveTrader)
        self.traderRescueKeybinds = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
        ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.traderRescueKeybinds, GAME_NAVIGATION_TYPE_BUTTON, leaveTrader)
        -- The preview at a trader: Back alone, which ends the preview and not the visit. Nothing
        -- that buys, lists or cancels; the preview's own steps through an item's looks are the
        -- game's, on the layer its preview brings.
        self.previewKeybinds = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
        ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.previewKeybinds, GAME_NAVIGATION_TYPE_BUTTON,
            GSL.Guard("TablePreviewBack", function() self:EndPreviewAtTrader("Back") end))
    end

    ---@return table the rows' buttons of a view, as the place the table shows in has them
    function Screen:RootKeybinds()
        return atTrader and self.traderKeybinds or self.rootKeybinds
    end

    ---@return boolean a tick of the Market's is set: a kind, a category, or when last seen (what its reading is cut by, beside the words)
    function Screen:HasTicks()
        local options = self.options
        return #options.kinds + #options.categories > 0 or options.seenWithin ~= nil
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
        local ticks = kind == "trade" and self:HasTicks()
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
    -- (inside a trader: off the trader's screen, which stays; a scan under the table is stopped).
    function Screen:GetBackKeybindCallback()
        return GSL.Guard("TableBack", function()
            if self:Drilled() then
                self:CloseItem()
            elseif self:BackToScans() then
                return      -- a trader's Listings opened from the Scans: the Scans again (gsl-pages, 2026-12-07)
            elseif atTrader then
                Table.BackAtTrader()
            else
                SCENE_MANAGER:HideCurrentScene()
            end
        end)
    end

    ---Back that leaves the screen is the game's own: the callback of its default Back, made at the game's load
    ---(keybindstrip.lua:230-233), so the screen under is shown by the game's code and not under the add-on's (on a
    ---console that showing would run untrusted: reports/taint/report.md, B1). Back that stays inside the screen (an
    ---item's page, a trader's Listings opened from the Scans, the table at a trader) is the add-on's own step. Set on
    ---each change of those (SetRowKeybinds, ApplyView, OnShowing); the strip reads the callback as Back is pressed.
    function Screen:PlaceBack()
        local inside = self:Drilled() or atTrader ~= nil or (self.fromScans ~= nil and self.options ~= nil and self.options.view == "listings")
        local default = KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor()
        for _, back in ipairs(self.backs or {}) do
            back[1].callback = (inside or not default) and back[2] or default.callback
        end
    end

    ---The rows' buttons: a view's, or one item's sales'.
    ---@param group table
    function Screen:SetRowKeybinds(group)
        self:PlaceBack()
        -- One item's listings or sales opened (OpenListed, OpenItem, or View Listings at a trader):
        -- its account to the log (gsl-explain, part B; ExplainActions).
        if group == self.itemKeybinds and GSL.Explain then GSL.SafeCall("Explain", GSL.Explain.Opened, self.listed or self.sold) end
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

    ---@return string "items", "sales", "deals", "listings", "market", "scans", "itemSales", "itemListings" or "itemDepth" (one item's Listings by price)
    function Screen:Kind()
        if self.listed then
            -- (gsl-views, 2026-12-07: the item's Listings by price, where the second button set it: ByPrice below.)
            return self.own and self.own.byPrice and "itemDepth" or "itemListings"
        elseif self.sold then
            return "itemSales"
        end
        -- (gsl-views, 2026-12-07: the Scans tab's second form, Your Guilds, where the second button set it: GuildsForm.)
        if self.guildsForm and self.options.view == "scans" then
            return "guilds"
        end
        -- (The Trades tab is one list from gsl-trades round 2, card B2: kind "trades". From card 3 to card B it had two
        -- forms, Sold and Bought, kind "tradesBought" where the second button set it.)
        return self.options.view
    end

    ---@return boolean the Trades tab is on show
    function Screen:OnTrades()
        return TableUtils.TAB_OF[self:Kind()] == "trades"
    end

    -- ------------------------------------------------------------ one item's pages are its own (gsl-ux, U3)
    -- The owner, 2026-12-07: "If I'm looking at sales and stuff like that, I feel like it was a little bit weird:
    -- some settings were persisted in cases where it didn't really make sense." Through 0.37.3 an item's Sales
    -- page read the saved guild, the saved period (7 days unless changed) and the saved order of the old Sales
    -- view, so a guild picked or a period stepped on one item's Sales cut every later item's, in every session,
    -- while the same item's Listings opened cheapest first each time. The one rule (ARCHITECTURE.md, "The Market's
    -- views, one rule"): everything about one item is fresh each time that item is opened (every guild, every sale
    -- kept, each page's own order) and lasts only until he leaves the item; nothing set elsewhere cuts its pages.
    -- So what is set on an item's pages lives in `self.own`, made when first set and let go when the item is left
    -- (Back, a shoulder, the table hiding) or another is opened; going between the item's Listings and its Sales
    -- keeps it. Nothing of it is saved, and the saved period, guild and Sales order are neither read nor written
    -- by these pages (they stay for the Old views setting's Items and Sales, which are read by them; with that
    -- setting on, an item's Sales are a page of those views and keep them, as before).

    ---@return boolean one item's Sales as its own page under the two tabs: every guild, its own period and order
    function Screen:OwnSales()
        return self.sold ~= nil and not OldViews()
    end

    ---@return table what is set on the pages of the one item open: { days (the Sales' period; 0, everything kept, until stepped), sort = { itemListings, itemSales: { column, down } }, saleSort (the order its Sales are read in) }
    function Screen:Own()
        local own = self.own
        if not own then
            own = { days = 0, sort = {} }
            self.own = own
        end
        return own
    end

    ---@return integer the period the page on show is read by, in days (0: everything kept): one item's own on its Sales, the saved one elsewhere
    function Screen:Days()
        if self:OwnSales() then
            return self:Own().days
        end
        if self:OnTrades() then
            -- (Everything the journal keeps: the Trades tab has no period from gsl-trades round 2, card B2, the plan's
            -- E10; the owner, 2026-12-07: "that top filter, where it says 24 hours, 3 days, 7 days, 14 days, whatever,
            -- is kind of pointless". Its own period, never saved, from card 3 to card B.)
            return 0
        end
        return self.options.days
    end

    ---@return integer|nil the guild the page on show is read by; nil: every guild, as one item's Sales always are
    function Screen:GuildId()
        if self:OwnSales() then
            return nil
        end
        return self.options.guildId
    end

    ---@return boolean the page on show has the row of filters at its top: the dropdowns and the search box
    function Screen:HasFilterRow()
        -- The Scans' rows are traders: the search box searches item names, and their one dropdown had the one
        -- entry "All Traders" (gsl-ux, U4). The owner, 2026-12-07: "look at the filters when I'm on different
        -- views in the market." Through 0.37.3 every page had the row. One item's pages show all of the item
        -- (U3); with the Old views setting on they are pages of those views and keep the row.
        if self:Kind() == "scans" or self:Kind() == "guilds" then      -- (gsl-views: Your Guilds, whose rows are guilds, has none either)
            return false
        end
        return not self:Drilled() or OldViews()
    end

    ---The row of filters in sight or taken away, as the page on show has it (gsl-ux, U3 and U4). The game's own
    ---switch for a list of this class without filters is `areFiltersRemoved`, which its filters' focus area asks at
    ---every move (zo_interactivesortfilterlist_gamepad.lua:21-23), so up from the column headers goes nowhere; the
    ---two controls of the row are put out of sight as the game's RemoveFilters puts them (:602-609), and both are
    ---put back on a page that has the row. RemoveFilters itself is not called: it re-anchors the title for good.
    ---The cursor left on the filters of a page that has none (a shoulder pressed in the search box) goes to the
    ---column headers, as the game's Group Finder list moves it off filters that hide under it
    ---(ingame/groupfinder/gamepad/groupfinder_searchresults_gamepad.lua:902-905, 235-236); the rows that arrive take
    ---it from there (TakeRows). From the game's source; not seen on a console.
    function Screen:ApplyFilterRow()
        local removed = not self:HasFilterRow()
        self.areFiltersRemoved = removed
        if self.filterControl then
            self.filterControl:SetHidden(removed)
        end
        if self.searchControl then
            self.searchControl:SetHidden(removed)
        end
        if removed and self.isActive and self.headersFocalArea and self:AreFiltersFocused() then
            self:ActivateFocusArea(self.headersFocalArea)
        end
    end

    ---@return integer column, boolean down the order of the view on show
    function Screen:Sort()
        local kind = self:Kind()
        if kind == "itemListings" or kind == "itemDepth" or self:OwnSales() then
            -- The item's own, not kept: its Listings open cheapest for one first, its Sales newest first, every time.
            -- (gsl-views: by price, the cheapest step first.)
            local sort = self.own and self.own.sort[kind] or { TableUtils.DefaultSort(kind) }
            return sort[1], sort[2]
        end
        if kind == "guilds" then
            -- (gsl-views: Your Guilds' order is of the table's one showing, never saved: the most sold first each time.)
            local sort = self.guildsSort or { TableUtils.DefaultSort(kind) }
            return sort[1], sort[2]
        end
        if TableUtils.TAB_OF[kind] == "trades" then
            -- (gsl-trades: its order is of the table's one showing, never saved: the newest first each time.)
            local sort = self.tradesSort and self.tradesSort[kind] or { TableUtils.DefaultSort(kind) }
            return sort[1], sort[2]
        end
        local sort = self.options.tableSort[kind == "itemSales" and "sales" or kind]
        if kind == "scans" then
            -- (The gate's S2: saved by the column's label; one gone since opens on the page's own order.)
            local column, down = TableUtils.SortColumn(kind, sort)
            if not column then
                return TableUtils.VIEW.scans.column, TableUtils.VIEW.scans.down
            end
            return column, down
        end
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
        -- (gsl-ux, U4.) The search box searches item names: the Scans, whose rows are traders, are not cut by it.
        -- The owner, 2026-12-07: "look at the filters when I'm on different views in the market." Through 0.37.3
        -- a name typed on the Market emptied the Scans ("No trader matches.").
        return { traderId = options.traderId, words = kind ~= "scans" and self.searchWords or nil }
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
        elseif kind == "itemListings" then
            return "By Price"       -- (gsl-views, 2026-12-07: one item's Listings by price, ByPrice below; nil through 0.39.0)
        elseif kind == "itemDepth" then
            return "Each Listing"
        elseif kind == "scans" and not OldViews() then
            return "Your Guilds"    -- (gsl-views, 2026-12-07: the Scans tab's second form, GuildsForm below; nil through 0.39.0)
        elseif kind == "guilds" then
            return "Trader Scans"
        elseif TableUtils.TAB_OF[kind] == "trades" then
            return nil      -- (gsl-trades round 2, card B2: no second button on Trades; its forms Sold and Bought through card B)
        elseif kind == "listings" or kind == "scans" then
            return nil
        end
        return BrowseUtils.DaysLabel(self:Days())
    end

    ---@return integer|nil the trader of the row the cursor is on, on the scans' table
    function Screen:TargetTrader()
        local entry = self:GetSelectedData()
        -- (A row of the small table Here with no scan kept has no Listings to view: gsl-scansview.)
        if entry and not self:Drilled() and self.kind == "scans" and entry.row.record ~= nil then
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
        -- (A row of Trades opens its item's Listings as the Market's does, gsl-tradesdbg; through 0.46.0 none.)
        if not (entry and entry.key) or self.kind == "scans" then
            return nil
        end
        -- Gear of one name is one row of the Market (FinderUtils.GearName): its listings are every kind's.
        return { key = entry.key, quality = entry.quality, name = entry.name, gear = type(entry.row) == "table" and entry.row.gear or nil }
    end

    ---View Listings on a scan's row: what the scan of the row's trader holds.
    function Screen:OpenTrader()
        local traderId = self:TargetTrader()
        if not traderId then
            return
        end
        self.options.traderId = traderId
        self.options.view = "listings"
        -- Back returns to the Scans, on this row (BackToScans): of the small table Here or of the Scans below, as it was (gsl-scansview).
        local entry = self:GetSelectedData()
        self.fromScans = { traderId = traderId, here = entry ~= nil and entry.here == true }
        self.root = nil
        self:ApplyView()
        self:Read()
    end

    ---Back from a trader's Listings opened from the Scans (View Listings on a trader's row): the Scans again, the
    ---cursor on that trader's row, as Back from an item's Listings or Sales returns to the Market on the row it left
    ---(CloseItem). The Scans are in hand with no reading (Read), so the row is found at once.
    ---@return boolean true where it went back; false where the page on show was not opened from the Scans
    function Screen:BackToScans()
        -- (gsl-pages, 2026-12-07. The owner was asked, 2026-12-06: "On the Scans page, press X on a trader, then Circle. It
        -- closes the whole table. Tell me if you'd rather it went back to the Scans page." He was told on 2026-12-07 that it would
        -- go back to the Scans page, as Back from an item's Listings or Sales returns to the Market, and did not object.
        -- Through 0.37.2 Back there left the table, and stopped a scan under it at a trader.)
        local from = self.fromScans
        if not (from and self.options.view == "listings") or self:Drilled() then
            return false
        end
        self.fromScans = nil
        self.options.view = "scans"
        self.root = nil
        self:ApplyView()
        self:Read()
        self:SeekRow({ trader = from.traderId, here = from.here })     -- (its row in the table it was left in: gsl-scansview)
        GSL.Count("tableBackToScans")
        return true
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
        -- (A row of Trades opens its item's Sales as the Market's does, its item's account to the log with its trades:
        -- gsl-tradesdbg, 2026-12-07; James: "if I press X on an item, we show the sales of that item ... If I hold
        -- square, it searches current listings for that item ... the trade screen doesn't have that functionality yet".
        -- Through 0.46.0 a row of Trades opened nothing.)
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
            repExpiry = GSL.Finder.RepExpiry,     -- (the Market's Age: when a row's listing runs out; after 0.33.3)
            -- One item's Listings: the item's fair price for one, the one figure its Price cells are over, as the
            -- Market's are (gsl-cols, 2026-12-07; the owner: "Use the same formatting for the price"). One number a
            -- page, from the reading's summary (the header's Fair Price); nil on every other page.
            fair = result and result.kind == "itemListings" and result.summary and result.summary.item and result.summary.item.average or nil,
            scannedAt = function(traderId)
                local record = GSL.Scan.Record(traderId)
                return record and record.at or nil
            end,
            sellerName = function(row)
                if row.sellerName then
                    return row.sellerName   -- a listing a scan under way has passed (Finder.LiveListings)
                end
                local record = GSL.Scan.Record(row.trader)
                return record and GSL.ScanUtils.SellerName(record, row.seller) or ""
            end,
        }
    end

    ---@return string what an empty table says
    function Screen:EmptyText()
        local kind = self:Kind()
        if kind == "itemDepth" then
            -- (gsl-views: the page by price says why it has no row.)
            if self.depthAsk then
                return READING_SCANS_TEXT
            end
            return GSL.Views.DepthEmptyText((GSL.Finder.Summary(nil)), self:InHand() and self.result.summary.failed)
        end
        if kind == "guilds" and not self.job and self:InHand() and self.result.summary.failed then
            return "Your guilds' sales could not be added up (the error is in the log)."     -- (gsl-views: Views.GuildsRead's adding up threw)
        end
        if TableUtils.TAB_OF[kind] == "trades" then
            return self:TradesEmptyText(kind)
        end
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
            if result and result.summary and result.summary.unbuilt then
                return result.summary.unbuilt   -- (its reading threw twice in a row: FinderActions, Finder.BuildThrew)
            end
            return self:EmptyMarketText()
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
            -- ("sold or removed" for "gone", as beside a trader on its rows: GoneUtils.Word, gsl-pages, 2026-12-07.)
            local days = self:Days()
            if days <= 0 then
                -- (gsl-ux, U3: an item's Sales open on everything kept; "... between scans in all kept." it would have read.)
                return "No sale of it in your guilds and no listing of it sold or removed between scans, as far back as the ledger keeps."
            end
            return GSL.Fmt("No sale of it in your guilds and no listing of it sold or removed between scans in %s.", string.lower(BrowseUtils.DaysLabel(days)))
        end
        local sales = Store.Totals()
        if sales == 0 then
            return "No sales in the ledger yet. It fills from your guilds' trader history: " .. GSL.Capture.StateText() .. "."
        end
        return NO_MATCH_TEXT
    end

    ---What an empty Market says: which of its filters hide what was asked for (gsl-ux, U2). The owner, 2026-12-07:
    ---"look at the filters when I'm on different views in the market." The owner's log,
    ---2026-12-06 and 07: 21 of his 36 searches by name found nothing, every one of them under ticks ("torte", "eye
    ---bowl", "silk" ...), and twice he then unticked Deals by hand and found the item; the text was "No item listed
    ---matches the ticks at the top." whatever was typed, and "No item matches." where only a Seen choice was set. Now
    ---it names the words, the filters set (as their dropdowns name them, in the order they stand in at the top) and,
    ---once counted, how many items the words alone find (CountUnticked). His rule stands (2026-12-05: "the filters
    ---should be multiplicative"): the ticks still cut what is typed; the text says so.
    ---@return string
    function Screen:EmptyMarketText()
        local options, FinderUtils = self.options, GSL.FinderUtils
        local set = {}
        if #options.kinds > 0 then
            set[#set + 1] = FinderUtils.KindsLabel(options.kinds)
        end
        if #options.categories > 0 then
            set[#set + 1] = FinderUtils.CategoriesLabel(options.categories, false)
        end
        if options.seenWithin ~= nil then
            set[#set + 1] = FinderUtils.SeenLabel(options.seenWithin)
        end
        local words, filters = self.searchText, #set > 0 and table.concat(set, ", ") or nil
        if words and filters then
            local unticked = self.unticked
            local total = unticked and unticked.text == words and unticked.total or nil
            if total == 0 then
                return GSL.Fmt("No item listed is named \"%s\", with the filters on or off.", words)
            end
            local hidden = GSL.Fmt("No item named \"%s\" passes the filters at the top (%s).", words, filters)
            if total then
                hidden = hidden .. GSL.Fmt(total == 1 and " %d item is named so with the filters off." or " %d items are named so with the filters off.", total)
            end
            return hidden
        elseif words then
            return GSL.Fmt("No item listed is named \"%s\".", words)
        elseif filters then
            return GSL.Fmt("No item listed passes the filters at the top (%s).", filters)
        end
        return NO_ITEM_MATCH_TEXT
    end

    ---An empty Market with words typed under ticks: how many items the words alone find, for the empty table's text
    ---(EmptyMarketText; gsl-ux, U2). One more reading of the Market's index with the same words and no tick: a job in
    ---the queue like the Market's own (QueryActions), a few milliseconds a frame, that reads no scan and asks the game
    ---nothing (no category is ticked in it) and holds one row. Begun only where the ticked reading came back empty;
    ---dropped with it (Read, OnHiding).
    ---@param result table the Market's reading that just ended
    function Screen:CountUnticked(result)
        Query.Cancel(self.countJob)
        self.countJob, self.unticked = nil, nil
        local words, text, summary = self.searchWords, self.searchText, result.summary or {}
        if not (words and #result.rows == 0 and self:HasTicks()) or summary.noRoom or summary.unbuilt then
            return
        end
        local job
        job = GSL.Finder.Trade({ kinds = {}, prices = {}, words = words, sort = "count", down = true, limit = 1, count = true }, nil, GSL.Guard("TableUnticked", function(_rows, counted)
            if self.countJob ~= job then
                return
            end
            self.countJob = nil
            if counted.noRoom or counted.unbuilt or not (self:Kind() == "trade" and self:InHand() and self.searchText == text) then
                return
            end
            self.unticked = { text = text, total = counted.total or 0 }
            if (self.shown or 0) == 0 then
                self:RefreshFilters()       -- the empty table's text, made again with the count
            end
        end))
        self.countJob = job
        GSL.Count("tableUntickedCounts")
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
            if self.kind == "scans" then
                -- (gsl-livescan; James, 2026-12-07: "when I tab over to scans, the current guild is not at the top": the
                -- scan under way stands first whatever the order, ScanUtils.LiveFirst.)
                GSL.ScanUtils.LiveFirst(shown)
            end
            -- The small table Here above the Scans (gsl-scansview; James, 2026-12-08: "Potentially, above the table that we
            -- have now, it could just be a smaller table above that or something."): its heading, its rows in their own
            -- order, then the Scans' heading and the Scans' rows as ever. One list, so the cursor goes from the one table
            -- to the other; the headings are passed over (HEAD_TYPE). Not drawn where none is on record where he stands.
            -- (gsl-scans2, James, 2026-12-08 about 17:36: "if we have a scan in progress, that one is also at the very top":
            -- the scan under way's row above the heading; the pinned rows are made as the rows below are, TableUtils.Entry.)
            local here = self.kind == "scans" and self.result and self.result.hereEntries or nil
            local at = 0
            if here then
                if here.live then
                    at = at + 1
                    scrollData[at] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, here.live)
                end
                if here.heading then
                    at = at + 1
                    scrollData[at] = ZO_ScrollList_CreateDataEntry(HEAD_TYPE, here.heading)
                    for _, entry in ipairs(here.rows) do
                        at = at + 1
                        scrollData[at] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, entry)
                    end
                end
                if #shown > 0 then
                    at = at + 1
                    scrollData[at] = ZO_ScrollList_CreateDataEntry(HEAD_TYPE, here.below)
                end
            end
            for index, entry in ipairs(shown) do
                scrollData[at + index] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, entry)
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
    -- need to be progress bars somehow"): the strip of tabs in the room over the title (the
    -- title's container is 96 high, the title and the boxes beside it stand on its floor;
    -- the strip is the page's one title from gsl-trades round 2, the Old views setting's line of tabs in its place there),
    -- and a bar in the gap between the header and the column names: white as far as a
    -- reading is, gold as far as a scan under the table is. Children of the list's
    -- container, not of the header, which sizes itself by its children. From the game's
    -- source; not seen on a console.
    local BAR_HEIGHT = 8
    -- The strip of tabs (gsl-trades round 2, card A): the band over the title is 40 high (the title's container is 96,
    -- the title, the dropdowns and the search box stand on its floor). The names in the bold of the game's tab bar, at
    -- the size the band holds (the game's own is ZoFontGamepadBold48 over the whole 96: ZO_ThreeLineHeaderAdjusting-
    -- WrapLabel_Gamepad, labeltemplates_gamepad.xml:9). A slide takes 200 ms, a frame at a time, easing out.
    local STRIP_HEIGHT, STRIP_FONT, STRIP_SLIDE_MS = 40, "ZoFontGamepadBold34", 200
    local STRIP_UPDATE = "GuildSalesLedger_TableStrip"
    local STRIP_WIDTH = 1150        -- until the band is laid out: the table's row (TableUtils' columns) is as wide
    -- (A reading's bar is the blue of an item of that quality, 0.30.0; the user, 2026-12-06: "the
    -- default white loading bar should be a blue color, kind of like the blue that's used on
    -- items of a certain quality". The gold of a scan stands.)
    local BAR_SCAN, BAR_TRACK = { 1, 0.84, 0.25, 1 }, { 0, 0, 0, 0.6 }
    local BAR_NEW = { 0.3, 0.85, 0.35, 1 }      -- a scan's new listings, green over its gold (ProgressActions' NEW)
    local BAR_FOLLOW = "GuildSalesLedger_TableBarWork"      -- the update that follows the price list's work (FollowWork)
    local WORK_CREEP_S = 10     -- a piece of work that does not say how far it is creeps on over this, as the edge bar's (ProgressActions' BUSY_CREEP_S)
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

    ---The list stands above the strip of buttons at the screen's foot, in whole rows (after 0.33.4; the user,
    ---2026-12-06, about 21:44: "Also, it seems like, at least in the scans table, that the rows at the bottom
    ---are cut off. I guess just one row. There's one row that's below the bottom banner. If you can figure out
    ---a holistic fix for that, because the market page might have the same issue, or maybe it's intentional on
    ---the market page. I don't know."). The game's template ends the list at its container's foot
    ---(zo_interactivesortfilterlist_gamepad.xml:101-114), which is the foot of quadrants 1 to 3, 125 over the
    ---screen's (ZO_GAMEPAD_QUADRANT_BOTTOM_OFFSET; gamepadquadrants.xml:129-132, 272-292), while the strip's
    ---backdrop is 128 high (ZO_GAMEPAD_KEYBIND_STRIP_BACKGROUND_HEIGHT; keybindstrip.xml:50-53): the list ran
    ---3 under the strip, and at 699 high (from 256, under the header and the column names) it held 13 rows of
    ---52 and 23 of a 14th, cut by the list's edge and drawn into the strip. One list for every view, and for
    ---both ways the table shows (its own scene, and inside a trader's): so all of them, the Market too. Now its
    ---foot stands on the strip's top less what is left over a whole row, and the list scrolls by whole rows
    ---(3 rows from an edge: the game's 150, scrolltemplates.lua:11, to the nearest whole row), so a row is
    ---whole at the foot wherever the cursor is. Its top and sides are the template's. Made again on every
    ---showing (the header's height is known once laid out); left as it is where nothing is laid out yet. From
    ---the game's source; not seen on a console.
    ---@return boolean fitted
    function Screen:FitList()
        local list, headers, container = self.list, self.headersContainer, self.container
        local stripHeight, quadrantFoot = rawget(_G, "ZO_GAMEPAD_KEYBIND_STRIP_BACKGROUND_HEIGHT"), rawget(_G, "ZO_GAMEPAD_QUADRANT_BOTTOM_OFFSET")
        if not (list and headers and container and type(stripHeight) == "number" and type(quadrantFoot) == "number") then
            return false
        end
        local LIST_GAP, SCROLL_ROWS = 5, 3      -- under the column names, as the template (its .xml:112); rows from an edge
        local top, foot = headers:GetBottom() + LIST_GAP, container:GetBottom()
        if not (headers:GetBottom() > container:GetTop() and foot > top + ROW_HEIGHT) then
            return false
        end
        -- The strip's top against the container's foot: 128 over the screen's foot against 125 over it.
        local stripTop = foot - (stripHeight + quadrantFoot)
        local offsetY = stripTop - (stripTop - top) % ROW_HEIGHT - foot
        if offsetY ~= self.listFoot then
            self.listFoot = offsetY
            list:ClearAnchors()
            list:SetAnchor(TOPLEFT, headers, BOTTOMLEFT, 0, LIST_GAP)
            list:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, offsetY)
            ZO_ScrollList_SetYDistanceFromEdgeWhereSelectionCausesScroll(list, SCROLL_ROWS * ROW_HEIGHT)
            ZO_ScrollList_Commit(list)
        end
        return true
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
        -- The Old views setting's line of tabs (TabsText); out of sight unless that setting is on.
        local tabs = manager:CreateControl("GuildSalesLedger_TableTabs", parent, CT_LABEL)
        tabs:SetFont("ZoFontGamepad27")
        tabs:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        tabs:SetExcludeFromResizeToFitExtents(true)
        tabs:SetAnchor(TOPLEFT, titleArea, TOPLEFT, 0, 0)
        tabs:SetAnchor(TOPRIGHT, titleArea, TOPRIGHT, 0, 0)
        tabs:SetHidden(true)
        -- The strip of tabs (gsl-trades round 2, card A): a band as wide as the title's container across its top, a
        -- label a tab in it, anchored by its centre to the band's, and a shoulder's mark at each end. Made once, here;
        -- laid out by RefreshStrip, moved by StepStrip while it slides.
        local band = manager:CreateControl("GuildSalesLedger_TableStrip", parent, CT_CONTROL)
        band:SetExcludeFromResizeToFitExtents(true)
        band:SetAnchor(TOPLEFT, titleArea, TOPLEFT, 0, 0)
        band:SetAnchor(TOPRIGHT, titleArea, TOPRIGHT, 0, 0)
        band:SetHeight(STRIP_HEIGHT)
        local names = {}
        for index = 1, #TableUtils.NEW_VIEWS do
            local label = manager:CreateControl("GuildSalesLedger_TableStripTab" .. index, band, CT_LABEL)
            label:SetFont(STRIP_FONT)
            label:SetHidden(true)
            names[index] = label
        end
        local function Mark(name, point)
            local mark = manager:CreateControl(name, band, CT_LABEL)
            mark:SetFont("ZoFontGamepad27")
            mark:SetAnchor(point, band, point, 0, 0)
            mark:SetHidden(true)
            return mark
        end
        local strip = { band = band, area = titleArea, names = names, left = Mark("GuildSalesLedger_TableStripLeft", LEFT), right = Mark("GuildSalesLedger_TableStripRight", RIGHT) }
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
        local new = manager:CreateControl("GuildSalesLedger_TableBarNew", parent, CT_TEXTURE)
        new:SetExcludeFromResizeToFitExtents(true)
        new:SetAnchor(TOPLEFT, track, TOPLEFT, 0, 0)
        new:SetDimensions(0, BAR_HEIGHT)
        new:SetDrawLevel(3)
        new:SetColor(unpack(BAR_NEW))
        track:SetHidden(true)
        fill:SetHidden(true)
        new:SetHidden(true)
        self.extras = { tabs = tabs, track = track, fill = fill, new = new, strip = strip }
        self.stripState = {}
        self.stripStep = function()
            local ok = GSL.SafeCall("TableStrip", self.StepStrip, self)
            if not ok then
                EVENT_MANAGER:UnregisterForUpdate(STRIP_UPDATE)
            end
        end
        GSL.Log("table: the tabs and the bar made")
        return self.extras
    end

    ---@return table[] the Old views setting's tabs of where the table is (TableUtils.TabsText); the one table's tabs are the strip (RefreshStrip)
    function Screen:Tabs()
        local labels = BrowseUtils.VIEW_LABELS
        local left, right = ButtonMark("UI_SHORTCUT_LEFT_SHOULDER"), ButtonMark("UI_SHORTCUT_RIGHT_SHOULDER")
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
        tabs[#tabs + 1] = { label = "View Listings", on = self.listed ~= nil, key = toggle }
        tabs[#tabs + 1] = { label = "View Sales", on = self.sold ~= nil, key = toggle }
        return tabs
    end

    ---@return string|nil the tab the strip puts in its centre, lit: the tab under the page on show (Screen:TabUnder), and
    ---for a trader's Listings opened from the Scans the Scans, which Back returns to; nil on no tab (an item opened from
    ---a row of a trader's own results). Only what the strip shows: where each shoulder goes is TabUnder's (E8).
    function Screen:StripOver()
        local under = self:TabUnder()
        if under and TableUtils.NEW_VIEW[under] then
            return under
        end
        if self.fromScans and self.options.view == "listings" then
            return "scans"
        end
        return nil
    end

    ---@return number the strip's width: the band's once laid out, until then the title's container's, else the header's
    function Screen:StripWidth()
        local strip = self.extras.strip
        local width = strip.band:GetWidth()
        if not (type(width) == "number" and width > 0) then
            width = strip.area:GetWidth()
        end
        if not (type(width) == "number" and width > 0) then
            width = self.contentHeader:GetWidth()
        end
        return type(width) == "number" and width > 0 and width or STRIP_WIDTH
    end

    ---The strip of tabs laid out for where the table is, only where that changed (a reading calls this a frame at a time:
    ---nothing is made in the steady state). A step from one tab to another slides it: the new layout is put up moved
    ---by as much as puts the tab that was in the centre back there, and StepStrip eases that to nothing.
    function Screen:RefreshStrip()
        local strip, state = self.extras.strip, self.stripState
        local over, under, width = self:StripOver(), self:TabUnder(), self:StripWidth()
        if state.shown and state.over == over and state.under == under and state.width == width then
            return
        end
        local plan = TableUtils.Strip(over, under, BrowseUtils.VIEW_LABELS)
        local widths, marks = {}, {}
        for index, label in ipairs(strip.names) do
            local name = plan.names[index] or ""
            if label:GetText() ~= name then
                label:SetText(name)
            end
            label:SetColor(unpack(index == plan.lit and TableUtils.STRIP_LIT or TableUtils.STRIP_DIM))
            widths[index] = label:GetTextWidth()
        end
        if plan.left then
            local text = ButtonMark("UI_SHORTCUT_LEFT_SHOULDER") or ""
            if strip.left:GetText() ~= text then
                strip.left:SetText(text)
            end
            marks.left = strip.left:GetTextWidth()
        end
        if plan.right then
            local text = ButtonMark("UI_SHORTCUT_RIGHT_SHOULDER") or ""
            if strip.right:GetText() ~= text then
                strip.right:SetText(text)
            end
            marks.right = strip.right:GetTextWidth()
        end
        strip.left:SetHidden(not plan.left)
        strip.right:SetHidden(not plan.right)
        -- From where the tab that was in the centre stands in the new layout back to the middle, plus how far a slide
        -- under way had still to go: the strip moves on from where it is seen.
        local from = 0
        if state.shown and state.centre ~= plan.centre and state.width == width then
            local was = TableUtils.StripLayout(widths, plan.centre, width, marks, 0).tabs[state.centre]
            if was then
                from = width / 2 - (was.x + was.width / 2) + (state.offset or 0)
            end
        end
        state.shown, state.over, state.under, state.width = true, over, under, width
        state.centre, state.widths, state.marks = plan.centre, widths, marks
        if from ~= 0 then
            state.from, state.at = from, GetFrameTimeMilliseconds()
            self:PlaceStrip(from)
            -- (A step begun while a slide is still under way, two shoulders inside its 200 ms, slides on from where the
            -- strip is seen: the update is the same one, put up once. Found by test/trades_ticks.lua, card B2, where a
            -- second registration under the same name threw.)
            EVENT_MANAGER:UnregisterForUpdate(STRIP_UPDATE)
            EVENT_MANAGER:RegisterForUpdate(STRIP_UPDATE, 0, self.stripStep)
        else
            state.from = nil
            EVENT_MANAGER:UnregisterForUpdate(STRIP_UPDATE)
            self:PlaceStrip(0)
        end
    end

    ---Every name of the strip where the layout has it, moved right by `offset`; a name the layout leaves out is hidden.
    ---@param offset number
    function Screen:PlaceStrip(offset)
        local strip, state = self.extras.strip, self.stripState
        state.offset = offset
        local layout = TableUtils.StripLayout(state.widths, state.centre, state.width, state.marks, offset)
        for index, label in ipairs(strip.names) do
            local tab = layout.tabs[index]
            local shown = tab ~= nil and tab.shown
            label:SetHidden(not shown)
            if shown then
                label:ClearAnchors()
                label:SetAnchor(CENTER, strip.band, CENTER, tab.x + tab.width / 2 - state.width / 2, 0)
            end
        end
    end

    ---One frame of a slide (the update registered by RefreshStrip): the offset eased out over STRIP_SLIDE_MS, the strip
    ---at rest and the update gone at its end.
    function Screen:StepStrip()
        local state = self.stripState
        local done = state.from == nil or not state.shown
        local t = done and 1 or (GetFrameTimeMilliseconds() - state.at) / STRIP_SLIDE_MS
        if t >= 1 then
            EVENT_MANAGER:UnregisterForUpdate(STRIP_UPDATE)
            state.from = nil
            if state.shown then
                self:PlaceStrip(0)
            end
            return
        end
        local left = 1 - math.max(0, t)
        self:PlaceStrip(state.from * left * left * left)
    end

    ---The strip out of sight and still, and forgotten: the next showing lays it out anew, with no slide (OnHiding, and
    ---the Old views setting, whose own line of tabs stands there).
    function Screen:HideStrip()
        EVENT_MANAGER:UnregisterForUpdate(STRIP_UPDATE)
        local extras = self.extras
        if not extras then
            return
        end
        local strip = extras.strip
        for _, label in ipairs(strip.names) do
            label:SetHidden(true)
        end
        strip.left:SetHidden(true)
        strip.right:SetHidden(true)
        self.stripState = {}
    end

    ---The strip of tabs (or the Old views setting's line of tabs) and the bar, from where the table is and what runs.
    function Screen:RefreshExtras()
        local extras = self:Extras()
        if not extras then
            return
        end
        if OldViews() then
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
                extras.tabs:SetHidden(false)
                self:HideStrip()
            end
        else
            if self.tabsOf then
                self.tabsOf = nil
                extras.tabs:SetHidden(true)
            end
            self:RefreshStrip()
        end
        self:RefreshBar()
    end

    ---@return table|nil the job at the head of the queue (QueryActions) when it is the add-on's own background work, the
    ---work that names itself for the bar along the top edge (`busy`: the Market's price list built or put right,
    ---FinderActions' "Building prices", "Updating prices"), and not this table's own reading; nil otherwise
    function Screen:Work()
        -- (the Market's own reading tells how far it is, the store's making it waits on included: Finder.Trade's share of
        -- the bar for it; the round's own figure would run the bar past the reading's)
        if self.job and self:Kind() == "trade" then
            return nil
        end
        local head = GSL.Query.Running()
        if head and type(head.busy) == "string" and not head.cancelled and head ~= self.job and head ~= self.quiet then
            return head
        end
        return nil
    end

    ---The bar under the header, on every page, in one order: the view's own work first, blue, while the view on show is
    ---being derived: the Market's price list built or put right (on every tab), or a reading of the page on show; else a
    ---scan under the table, its gold and green; out of sight where none runs. (gsl-ux; James, 2026-12-08 about 00:40:
    ---"I know that at some point we prioritized the current scan progress bar over the blue progress bar for rederiving
    ---the current filtered view, but I think that order should be reversed again. The blue bar for deriving the current
    ---view has more relevant status in the beginning (if it does need to rederive)." Through 0.50.1 a scan under the
    ---table had the bar over both. The Scans, read again at each page of a scan, have no reading to show: their rows are
    ---the scans kept, taken in the same call, so the bar stays the scan's there.)
    ---The price list's work shows on every tab (gsl-tidy; James, 2026-12-07, on 0.46.0: "When I tabbed over to scans and
    ---trades, I think the progress bar was not being carried over. I know the market was building for the first time,
    ---but it'd be nice if that bar is there so I can see the progress of the loading. Even if it has to load multiple
    ---times for deriving different datasets or whatever, that's fine. Just show the bar repeatedly filling up."). His
    ---log of that session: "finder: the Market was closed while the index was built: it is built to its end meanwhile"
    ---as he stepped off the Market: the building went on as a job of its own (Finder.FinishBuilding), which this bar,
    ---showing only the page's own reading and a scan through 0.46.0, did not follow; Trades' own reading, waiting behind
    ---it, held the bar at nothing. Each piece of that work fills the bar from empty as far as it says it is
    ---(Query.Progress), or, saying nothing, creeps on over WORK_CREEP_S as the edge bar does (ProgressActions); blue, as
    ---the Market's own reading of its building. Followed a frame at a time while the table shows (FollowWork).
    function Screen:RefreshBar()
        local extras = self.extras
        if not extras then
            return
        end
        local fraction, color, green = nil, nil, 0
        local work = self:Work()
        self.working = work ~= nil
        local scan = GSL.Scan.Progress()
        local held = scan ~= nil and not self.job and GSL.Buy ~= nil and GSL.Buy.HoldsScanBar ~= nil and GSL.Buy.HoldsScanBar(work ~= nil or self.quiet ~= nil)     -- (a purchase's re-reading under a scan's bar: the scan's bar stands, gate S2)
        if self.job or ((work or self.quiet) and not held) then
            if not self.barRead then
                self.barRead = { AccentColor("blue") }      -- made once: a reading says how far it is a frame at a time
            end
            color = self.barRead
            if work then
                local ranMs = work.startedMs and (GetGameTimeMilliseconds() - work.startedMs) or 0
                fraction = type(work.fraction) == "number" and work.fraction or GSL.ScanUtils.Creep(ranMs / 1000, WORK_CREEP_S)
            else
                fraction = self.progress or 0
            end
        elseif scan then
            -- As far as the scan says it shows: its share of a store with a size, and with
            -- none a creep that grows with every page (ScanUtils.Creep). Through 0.31.0 a
            -- scan with no size was this gold see-through over the track, the whole width,
            -- and never moved; the user, 2026-12-06: "the progress bar is literally not even
            -- working right now. I can see the numbers updating, but the progress bar
            -- somehow got removed or broken. It's also a random brown-yellow color instead
            -- of the gold color that it's always been."
            -- Split: green over the listings new since the trader's last scan kept, the gold on from
            -- the first listing seen before (the owner, 2026-12-07: "The bar will ultimately be split").
            fraction, color, green = scan.shown, BAR_SCAN, scan.green or 0
        end
        if fraction then
            local bar = self.bar or {}      -- (one table while the bar shows: it is set a frame at a time)
            bar.fraction, bar.reading, bar.work = fraction, color ~= BAR_SCAN, work ~= nil
            self.bar = bar
        else
            self.bar = nil
        end
        extras.track:SetHidden(fraction == nil)
        extras.fill:SetHidden(fraction == nil)
        if fraction then
            local width = extras.track:GetWidth()
            if type(width) ~= "number" or width <= 0 then
                width = self.contentHeader:GetWidth()
            end
            extras.fill:SetColor(unpack(color))
            extras.fill:SetDimensions(math.floor(width * math.max(0, math.min(1, fraction))), BAR_HEIGHT)
            extras.new:SetDimensions(math.floor(width * math.max(0, math.min(1, green))), BAR_HEIGHT)
        end
        extras.new:SetHidden(not fraction or green <= 0)
    end

    ---Once a frame while the table shows (OnShowing to OnHiding): the bar again wherever the price list's work runs or
    ---has just ended; nothing else is done in a frame with none.
    function Screen:FollowWork()
        if self.working or self:Work() then
            self:RefreshBar()
        end
    end

    -- The header's fields under the strip of tabs: the title in the middle of the filters' row and the lines of details
    -- under it (genericheaders.lua: titleText, then data1 to data4, each a heading and its words).
    local HEADER_FIELDS = { "titleText", "data1HeaderText", "data1Text", "data2HeaderText", "data2Text", "data3HeaderText", "data3Text", "data4HeaderText", "data4Text" }

    ---The header as every page has it: the strip of tabs over the filters' row, the filters, and nothing more; then the
    ---bar (RefreshExtras). No title stands in the filters' row and no line of details under it, on any page (gsl-tidy;
    ---James, 2026-12-07, on 0.46.0: "On the trade screen, again, I don't think there should be anything under the
    ---title. We have found, we have covers, we have totals, and we have matching up there, but I don't really want to see
    ---any of that stuff on that page or any of the pages, honestly. ... No, honestly, just remove all of it, please";
    ---"Pretty much, the row that has filters on it should not have a title in the middle anywhere. The line that has more
    ---details, like "found this many listings, scanned 1 traders just now," that stuff is useless too. We could use the
    ---real estate better in the future."). The game hides a field given nothing (genericheaders.lua:464), so the header
    ---is as tall as its title's container and divider and the table begins higher. What a page's rows are is said by
    ---the strip's lit tab, its buttons (a cut's button names the cut), its rows, and an empty table's own text
    ---(EmptyText). Through 0.46.0 a view over a tab was named there (Listings, Sales: <item>, By Price: <item>, Your
    ---Guilds' Sales), and the lines said what was found, scanned, covered, kept, totalled and left unchecked, the
    ---Market's alone saying only when a trader scanned on arrival was last scanned (the trader's footer says it now:
    ---LAST SCANNED ..., scanning now).
    function Screen:RefreshStatus()
        local data = self.contentHeaderData
        for _, field in ipairs(HEADER_FIELDS) do
            data[field] = field == "titleText" and "" or nil
        end
        self:RefreshHeader()
        GSL.SafeCall("TableExtras", self.RefreshExtras, self)
    end

    ---The headers of the view on show: names, widths, which the table is ordered by.
    function Screen:ApplyView()
        self:PlaceBack()      -- (a trader's Listings opened from the Scans, or left: Back's way changes with the view)
        local kind = self:Kind()
        local spec = TableUtils.VIEW[kind]
        local group = self.sortHeaderGroup
        local nameHeader = group:HeaderForKey(NAME_KEY)
        if nameHeader then
            nameHeader:SetWidth(spec.name)
            nameHeader.initialDirection = ZO_SORT_ORDER_UP
            -- (gsl-views: the page by price heads its first column Price; every other page's is the template's "Item".
            -- The game's own call, the one the figure columns are named by below: any header with a Name child,
            -- which this one has from its initializer: libraries/zo_sortheadergroup/zo_sortheadergroup.lua:249-255, 292-306.)
            if type(group.SetHeaderNameForKey) == "function" then
                group:SetHeaderNameForKey(NAME_KEY, spec.nameLabel or "Item")
            end
        end
        for number = 1, TableUtils.MAX_COLUMNS do
            local column, key = spec.columns[number], KeyOf(number)
            local header = group:HeaderForKey(key)
            if header and column then
                -- The column's width and the 15 the game ends a right-aligned header's text short of
                -- its end for the arrow, so the text ends where the contents do (after 0.33.0:
                -- TableUtils.ARROW_ROOM; the column's width alone through 0.33.0).
                header:SetWidth(column.width + TableUtils.ARROW_ROOM)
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
        GSL.SafeCall("TableFilterRow", self.ApplyFilterRow, self)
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
        local held = self:OwnSales() and self:Own() or self.options      -- (one item's Sales are read in the item's own order: gsl-ux, U3)
        if held[field] == mode then
            return false
        end
        held[field] = mode
        return true
    end

    -- The base's hook: a header was pressed.
    function Screen:OnSortHeaderClicked(key, order)
        local column = ColumnOf(key)
        if not column then
            return
        end
        local kind, down = self:Kind(), order == ZO_SORT_ORDER_DOWN
        if kind == "itemListings" or kind == "itemDepth" or self:OwnSales() then
            self:Own().sort[kind] = { column, down }
        elseif kind == "guilds" then
            self.guildsSort = { column, down }
        elseif TableUtils.TAB_OF[kind] == "trades" then
            self.tradesSort = self.tradesSort or {}
            self.tradesSort[kind] = { column, down }        -- (gsl-trades: never saved)
        else
            self.options.tableSort[kind == "itemSales" and "sales" or kind] = { kind == "scans" and TableUtils.ScansLabel(column) or column, down }
        end
        local changed = self:TakeReadSort(kind, column, down) or kind == "trade"
        -- Rows that are not all in hand are read again in the new order, where the reading has it
        -- (the one table's reading has every column's).
        local result = self.result
        local partial = self.job ~= nil or not self:InHand() or (result.total or 0) > #result.rows or (result.summary and result.summary.unasked or 0) > 0
            -- (release (b): a reading by a kept order stops at its rows, and more may match further on)
            or (result.summary and result.summary.more == true)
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
                    offered[#offered + 1] = { kind = one, label = one == "buylist" and GSL.Fmt("Buy List (%d)", GSL.Shortlist.Count()) or FinderUtils.KIND_LABELS[one] }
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
                -- The one table's boxes had three states through 0.31.0, and a category's has them
                -- still (FinderUtils, ticks of three states): a press takes one from not set to in,
                -- to out ("Not Furnishings", in red, its box still checked), and back. A kind's box
                -- (Deals, Fast Sellers, Scalp Candidates) has two from 0.32.0, below. The game's
                -- list of checkboxes knows checked and unchecked:
                -- the state is the entry's own (`tick`), the data object's toggle is replaced for
                -- this list, and the entry's callback, which the game calls after a toggle, sets
                -- the row's text. From the game's source (zo_combobox_gamepad.lua,
                -- ZO_MultiSelection_ComboBox_Gamepad:SelectItem); not seen on a console.
                -- (0.32.0: a kind's box has two states, checked or not, as the game's list knows
                -- them; the user, 2026-12-06: "The first filter for deals, fast sellers, and scalp
                -- candidates can just be regular checkboxes. They don't need to invert." The three
                -- states stand for a category this dropdown offers where the categories' own
                -- could not be made, as for the categories' own.)
                local triState = kind == "trade"
                local data = ZO_MultiSelection_ComboBox_Data_Gamepad:New()
                for _, offer in ipairs(offered) do
                    local state = nil
                    if triState then
                        state = (offer.kind and FinderUtils.TickOf(options.kinds, offer.kind) == "in" and "in") or (offer.band and FinderUtils.TickOf(options.prices, offer.band))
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
                        if item.kind then
                            item.tick = FinderUtils.NextCheck(item.tick)
                        else
                            item.tick = FinderUtils.NextTick(item.tick)
                        end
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
        if TableUtils.TAB_OF[kind] == "trades" then
            -- (gsl-trades round 2, card B2, the plan's E10; the owner, 2026-12-07: "Maybe you could have that toggle
            -- between purchases, sales, and flips ... if all three are checked, then we would show all three of them in
            -- the same list.") The Trades tab's dropdown is three tick boxes, Purchases, Sales and Flips, the table's
            -- own as the Market's kinds are (boxes of two states, the game's list of checkboxes): ticked as saved
            -- (options.tradeKinds), all three at first; none ticked is every kind. From card 3 to card B it was the
            -- tab's period, a plain one-of list of BrowseUtils.DAYS.
            if not checkboxes then
                dropdown:ClearItems()       -- (the checkboxes could not be made: nothing to pick)
                return
            end
            local ticked = {}
            for _, one in ipairs(options.tradeKinds) do
                ticked[one] = true
            end
            local data = ZO_MultiSelection_ComboBox_Data_Gamepad:New()
            for _, one in ipairs(TableUtils.TRADE_KINDS) do
                local entry = ZO_ComboBox_Base:CreateItemEntry(TableUtils.TRADE_KIND_TICKS[one], function()
                    self.pendingSource = { ticks = true }
                end)
                entry.tradeKind = one
                data:AddItem(entry)
                if ticked[one] then
                    data:SetItemSelected(entry, true)
                end
            end
            self.categoryData = data
            dropdown:SetNoSelectionText("Every Kind")
            dropdown:SetMultiSelectionTextFormatter("<<1[$d Kinds/$d Kind/$d Kinds]>>")
            dropdown:LoadData(data)
            return
        end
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
            if self:OnTrades() then
                -- (gsl-trades round 2, card B2: the kinds ticked on the Trades tab's dropdown, saved as the Market's are.)
                if not (pending.ticks and self.categoryData) then
                    return
                end
                local ticked = {}
                for _, entry in ipairs(self.categoryData:GetAllItems()) do
                    if entry.tradeKind and self.categoryData:IsItemSelected(entry) then
                        ticked[#ticked + 1] = entry.tradeKind
                    end
                end
                self:SetTradeKinds(ticked)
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
            -- And wherever it came from, words typed take it to the rows they leave (gsl-ux, the builder's own,
            -- after U1; the owner, 2026-12-07: "I think the cursor should probably focus the search box if I just
            -- straight up open the market or whatever"): with the Market opening on its search box a search is
            -- open, the first button, type, and the rows that come are what was asked for. Through 0.37.3 only a
            -- cursor come by D-pad right went back; any other stayed in the box, two presses of D-pad down from
            -- the rows. Words that leave nothing keep it in the box (TakeRows, U2); a box opened and left with
            -- the words as they were moves nothing, unless it was come to by D-pad right. The same call the way
            -- back from D-pad right has made since 0.14.0 (ActivatePanelFocus, the game's own:
            -- zo_interactivesortfilterlist_gamepad.lua:486-490).
            local jumped = self.jumped
            self.jumped = false
            local changed = self:ApplySearchText()
            local function Back()
                if not ((jumped or changed) and self:IsShowing()) then
                    return
                end
                if self.job then
                    self.returnToRows = true
                elseif self:HasEntries() and not self:IsPanelFocused() then
                    self:ActivatePanelFocus()
                end
            end
            if not changed or not self:IsShowing() then
                Back()
                return
            end
            if self:Drilled() then
                -- One item's sales or listings are not cut by a name. (Reached only with the Old views setting
                -- on: under the two tabs an item's page has no search box.) The view's rows kept for the way back
                -- go only where the words read them; the ones cut from the rows in hand are cut as they come
                -- back (gsl-ux, U5; through 0.37.3 they were let go whatever the view, and Back read it anew
                -- with the cursor on its first row). The owner, 2026-12-07: "there should be a focus on
                -- consistency": Back returns to the row left, whatever was done on the item's page.
                local root = self.root
                if root and not (root.kind == "deals" or root.kind == "market" or root.kind == "scans") then
                    self.root = nil
                end
                return
            end
            self.root = nil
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
    ---@param had table<any, table>|nil the entries a quiet reading had, by their item (TakeQuietly): an item's row made of the deals alone is that entry again, so the cursor on it stays on it
    ---@return table<table, boolean>|nil changed the entries put right or added; nil where there was nothing to take in
    function Screen:WeaveRows(live, had)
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
                entry = had and had[row.id] or made
                if entry ~= made then
                    for name in pairs(entry) do
                        entry[name] = nil
                    end
                    for name, value in pairs(made) do
                        entry[name] = value
                    end
                end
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

    ---The Scans in hand, a page of the scan under way read: its one row put right in place (Scan.LiveRow), the rows on
    ---screen drawn again, its tooltip where the cursor is on it; nothing else is read. The row stays first (LiveFirst).
    ---@return boolean the row was in hand and is put right; false: the Scans are to be read whole
    function Screen:RefreshLiveRow()
        if not (self.kind == "scans" and self:InHand()) then
            return false
        end
        local entry = nil
        for _, one in ipairs(self.entries) do
            if type(one.row) == "table" and one.row.live then
                entry = one
                break
            end
        end
        local row = entry and GSL.Scan.LiveRow(GetTimeStamp())
        if not (row and row.guildId == entry.row.guildId) then
            return false
        end
        -- The same entry, so the cursor on it stays on it (the list knows a row by its entry).
        for name, value in pairs(TableUtils.Entry("scans", row, entry.index, self.ctx)) do
            entry[name] = value
        end
        -- (Its pinned row at the very top too, made the same way: gsl-scans2.)
        local pinned = self.result and self.result.hereEntries and self.result.hereEntries.live
        if pinned then
            for name, value in pairs(TableUtils.Entry("scans", row, pinned.index, self.ctx)) do
                pinned[name] = value
            end
            pinned.here = true
        end
        ZO_ScrollList_RefreshVisible(self.list)
        local selected = self:GetSelectedData()
        if selected == entry or (pinned and selected == pinned) then
            GSL.SafeCall("TableTooltip", self.UpdateTooltip, self)
        end
        GSL.SafeCall("TableBar", self.RefreshBar, self)
        return true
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
        if self.memRows then
            -- The first rows of a showing up: a memory line where the figures moved, and one about 2 s on (LookupActions'
            -- MemMark: a line only where the pool or the heap moved 0.5 MB or more from the reading before).
            self.memRows = nil
            GSL.Lookup.MemMark("the Market's first rows up")
            zo_callLater(GSL.Guard("TableMemAfter", function() GSL.Lookup.MemMark("2 s after the Market's first rows") end), 2000)
        end
        local startedMs = GetGameTimeMilliseconds()
        self:TakeRows(result)
        if result.kind == "trade" then
            self:WorkStore()
        end
        if GSL.Lookup and GSL.Lookup.RowsTaken then
            GSL.Lookup.RowsTaken()      -- (the lookup's seek: the held item's row, once the scene is on show too)
        end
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
        if result.kind == "listings" then
            -- A trader's Listings: each listing set against its own item's fair price and pace, the index's as the Market's
            -- rows have them (Finder.PriceAt, Finder.PaceOf: the index in hand, nothing asked of the game per row; nothing
            -- where the index is not held, and the cells then say the price and cost alone). (gsl-pages, 2026-12-07; the
            -- owner, 2026-12-07 02:35: "The columns should pretty much be the same as the market page ... Use the same
            -- formatting for the price and stuff like that.")
            local now = GetTimeStamp()
            GSL.SafeCall("TableJudgeListings", TableUtils.JudgeListings, result.rows, function(row)
                local record = GSL.Scan.Record(row.trader)
                local text = record and row.item and GSL.Scan.ItemsOf(record)[row.item]
                if not text then
                    return nil
                end
                -- (Its sales too: the deal floor the Market asks of them, a fast seller's the lower; merge-0373, fix 2, the
                -- owner, 2026-12-07: "Just try to make it more consistent.")
                local fair, how = GSL.Finder.PriceAt(text)
                return fair, how, GSL.DealsUtils.Tier((GSL.Finder.PaceOf(text)), now), GSL.Finder.SalesOf(text)
            end, GSL.Deals.Rule())
        end
        self.result = result
        self.kind = result.kind
        self.ctx = self:Context()
        local entries = {}
        for index, row in ipairs(result.rows) do
            entries[index] = TableUtils.Entry(result.kind, row, index, self.ctx)
        end
        if result.kind == "itemDepth" then
            -- (gsl-views.) The name column is a price: ordered as a number, not as its text ("150" before "37").
            for _, entry in ipairs(entries) do
                entry.lower = string.format("%015.3f", entry.row.low or 0)
            end
        end
        self.entries = entries
        if result.kind == "scans" and result.here and (#result.here.rows > 0 or result.here.live) then
            -- The pinned rows (gsl-scansview; gsl-scans2): each made as its row below is made, by TableUtils.Entry, one
            -- shape of row (James, 2026-12-08 about 17:36: "Pretty much, the rows should be identical to the regular scans
            -- that we have at the bottom."), marked `here` only for the cursor's way back to it (SeekRow). The scan under
            -- way first, then the traders of his city as a queue (Scan.ReadHere, ScanUtils.QueueOrder).
            local pinned = {}
            for index, row in ipairs(result.here.rows) do
                pinned[index] = TableUtils.Entry("scans", row, index, self.ctx)
                pinned[index].here = true
            end
            local liveEntry = nil
            if result.here.live then
                liveEntry = TableUtils.Entry("scans", result.here.live, 0, self.ctx)
                liveEntry.here = true
            end
            local heading = result.here.heading
            result.hereEntries = {
                live = liveEntry,
                rows = pinned,
                -- (What it counts, ScanActions' ReadHere: the traders of his city counted, his own guilds' left out unless scanned today.)
                heading = heading and { heading = true, name = heading, text = heading } or nil,
                below = { heading = true, name = "All traders", text = "All traders" },
            }
        end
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
        if result.kind == "trade" then
            -- (gsl-ux, U2.) A Market that came back empty with words typed: the cursor waits in the search box,
            -- where the words are changed, unless the player asked for the reading from the headers (an order);
            -- and what the words alone would find is counted for the empty table's text. Through 0.37.3 the
            -- cursor stood on the column headers there (the game's place for it when a list empties under the
            -- cursor: zo_interactivesortfilterlist_gamepad.lua:645-650), from where D-pad right walks the headers.
            -- The game's Group Finder list goes to its filters from an empty list (FocusSearch has the lines).
            if self.searchWords and self.isActive and not self.keepFocus and not self:HasEntries() and not self:AreFiltersFocused() then
                GSL.SafeCall("TableEmptyToSearch", self.FocusSearch, self)
            end
            GSL.SafeCall("TableCountUnticked", self.CountUnticked, self, result)
        end
        -- A page come back to that had to be read anew: the cursor to the row left, where the rows hold it (SeekRow).
        local seek = self.seek
        self.seek = nil
        if seek and seek.kind == result.kind and self:IsPanelFocused() then
            GSL.SafeCall("TableSeekRow", self.SeekRow, self, seek)
        end
        self.keepFocus, self.returnToRows = false, false
    end

    ---The Market's rows read anew with the rows in hand left on show meanwhile: a scan under the
    ---table ended (the user, 2026-12-06: "when a scan completes I'm not sure if you need to
    ---rerender the whole market"). Until 0.31.0 the table went empty for the seconds the index
    ---took to be put right, and came back with the cursor at its top. The bar under the header
    ---says how far the reading is; ended, its rows take the place of the ones in hand, each
    ---item's row the same row (TakeQuietly), so the cursor stays where it is.
    function Screen:ReadQuietly()
        local spec = self.tradeSpec
        if not (self:Kind() == "trade" and self:InHand() and spec) then
            self:Read()
            return
        end
        Query.Cancel(self.quiet)
        self.progress = 0
        local job
        job = GSL.Finder.Trade(spec, GSL.Guard("TableQuietProgress", function(fraction)
            if self.quiet == job then
                self.progress = fraction
                GSL.SafeCall("TableBar", self.RefreshBar, self)
            end
        end), GSL.Guard("TableQuietTrade", function(rows, summary)
            if self.quiet ~= job then
                return
            end
            self.quiet = nil
            if self.kind == "trade" and self:Kind() == "trade" and self:InHand() and self.tradeSpec == spec then
                self:TakeQuietly({ kind = "trade", rows = rows, summary = summary, total = summary.total })
            else
                -- One item is open over the Market, or it was read otherwise meanwhile: the rows
                -- kept for the way back are of the scans as they were.
                self:Stale()
                self:RefreshStatus()
            end
        end))
        self.quiet = job
        self.keepFocus = false
        GSL.Count("tableReadQuietly")
        self:RefreshStatus()
    end

    ---A quiet reading's rows in place of the ones in hand. An item that had a row keeps that
    ---row (the list knows a row by its entry), so the cursor on it stays on it.
    ---@param result table { kind = "trade", rows, summary, total }
    function Screen:TakeQuietly(result)
        local startedMs = GetGameTimeMilliseconds()
        -- A row is known by its item's place in the index, which means nothing in another
        -- building of it: where the index was built anew for this reading (records of
        -- listings gone were dropped, the deal rule changed) the rows are taken as any
        -- reading's. Reused by place then, the cursor's row became another item's (found in
        -- review, 2026-12-06).
        local was = self.result and self.result.summary and self.result.summary.token
        if was == nil or was ~= (result.summary and result.summary.token) then
            GSL.Log("table: the Market read anew under the rows on show: the index was built anew, so the rows are laid out afresh")
            self:TakeResult(result)
            return
        end
        local had = {}
        for _, entry in ipairs(self.entries) do
            local id = entry.row.index or entry.row.id
            if id ~= nil then
                had[id] = entry
            end
        end
        self.result = result
        self.ctx = self:Context()
        local entries, kept = {}, 0
        for index, row in ipairs(result.rows) do
            local made = TableUtils.Entry("trade", row, index, self.ctx)
            local entry = had[row.index]
            if entry then
                for name in pairs(entry) do
                    entry[name] = nil       -- what was found for the row as it was (its icon, its link to preview) is found again
                end
                for name, value in pairs(made) do
                    entry[name] = value
                end
                kept = kept + 1
            else
                entry = made
            end
            entries[index] = entry
        end
        self.entries = entries
        self.woven = nil
        local live = GSL.Scan.Live()
        if live then
            -- (A scan stopped early keeps its deals: their rows are the rows they were, the cursor on one stays on it.)
            self:WeaveRows(live, had)
        end
        local selected = self:GetSelectedData()
        self.tooltipKept = nil      -- the cursor's row has new figures: its tooltip is laid out again
        self:RefreshFilters()
        local at = selected and ZO_ScrollList_GetSelectedDataIndex(self.list) or nil
        local intoView = rawget(_G, "ZO_ScrollList_ScrollDataIntoView")
        if at and type(intoView) == "function" then
            local ANIMATE_INSTANTLY = true
            intoView(self.list, at, nil, ANIMATE_INSTANTLY)
        end
        GSL.Log("table: the Market read anew under the rows on show: %d row(s), %d of them the rows there were; %d ms", #entries, kept, GetGameTimeMilliseconds() - startedMs)
        self:WorkStore()
    end

    ---The Market on screen while groups of the store are marked (P3, release (b)): their round starts at once, and as it
    ---ends the Market is read again under its rows. The wait rides on `self.quiet` as a quiet reading's does (a job of its
    ---own behind the round on the queue: dropping it lets the round run on), so whatever ends a quiet reading ends it.
    function Screen:WorkStore()
        local MS = GSL.MarketStore
        if self.quiet or self.job or not (self.kind == "trade" and self:Kind() == "trade" and self:IsShowing()) then
            return
        end
        local before = MS and MS.Written and MS.Written()
        if not (before and MS.WorkShown()) then
            return
        end
        local job
        job = Query.Enqueue({
            label = "the Market's rows after the store's round",
            quiet = true,
            Step = function()
                return true
            end,
            Done = GSL.Guard("TableStoreWorked", function(_job, dropped)
                if self.quiet ~= job then
                    return
                end
                self.quiet = nil
                if not dropped and MS.Written() ~= before and self.kind == "trade" and self:Kind() == "trade" and self:IsShowing() and self:InHand() then
                    self.keepFocus = not self:IsPanelFocused()
                    self:ReadQuietly()
                end
            end),
        })
        self.quiet = job
    end

    ---Read the view on show afresh.
    function Screen:Read()
        Query.Cancel(self.job)
        Query.Cancel(self.quiet)
        Query.Cancel(self.countJob)     -- (what the words alone find, counted for an empty Market's text: CountUnticked)
        self.quiet, self.countJob, self.unticked = nil, nil, nil
        local wasKind = self.kind       -- (gsl-scansview: the Scans opened, not read again under themselves, write their line)
        self.depthAsk = nil     -- (gsl-views: an item's flow asked for the page by price answers to no other reading)
        self.guildsAsk = nil    -- (and Your Guilds' readings to none)
        self.tradesAsk = nil    -- (and the Trades tab's to none: gsl-trades)
        self.hereWait = nil     -- (and the Scans' wait for the traders here's memos to none: gsl-scansview)
        local options = self.options
        local now = GetTimeStamp()
        local since = BrowseUtils.Since(now, self:Days())     -- (one item's Sales: the item's own period, everything kept until stepped; gsl-ux, U3)
        local startedMs = GetGameTimeMilliseconds()
        self.result, self.entries, self.kind = nil, nil, nil
        self.progress = 0
        local onProgress = GSL.Guard("TableProgress", function(fraction)
            self.progress = fraction
            GSL.SafeCall("TableBar", self.RefreshBar, self)     -- (the bar alone says how far: nothing under the strip)
        end)
        local kind = self:Kind()
        if kind == "scans" then
            -- Nothing to read: the scans kept are in hand. And the traders here: where he stands, read from the game now
            -- (gsl-scansview: Scan.ReadHere, the small table above them), its line in the log as the Scans open.
            -- The first of a load waits a few frames for the memos the traders here are read by, made in steps on the
            -- queue (Place.Warm; the release gate's S1: made in this frame they cost about 20 ms on the console).
            self.job = nil
            local say = wasKind ~= "scans"
            local function Take()
                self.job = nil
                local at = GetTimeStamp()
                local rows = GSL.Scan.Rows(at)
                local ok, here = GSL.SafeCall("ScansHere", GSL.Scan.ReadHere, at, rows, say)
                -- (The list below: every scan kept and every trader on record this week, gsl-scans2; the scans kept
                -- alone where the reading of where he stands threw.)
                local result = { kind = kind, rows = ok and here and here.below or rows, here = ok and here or nil }
                -- The scans kept checked as the Scans open, a scan whose figures cannot be true together written out
                -- whole, in the add-on's steps after this frame (ScanCheckActions; gsl-scanfault).
                if say and GSL.ScanCheck then
                    GSL.SafeCall("ScanCheck", GSL.ScanCheck.Run, "the Scans opened")
                end
                if #result.rows <= TableUtils.SCANS_ONE_FRAME_ROWS then
                    self:TakeResult(result)
                    return
                end
                -- A long list (every trader on record this week, about 270: part 7) is laid out in the next frame: its
                -- rows read in this one, their entries made and ordered in that (scans2_bench: about 0.9 ms and 0.5 ms
                -- on the Mac, 12 and 7 console-ms; in one frame about 17).
                local token = {}
                self.hereWait, self.job = token, token
                zo_callLater(GSL.Guard("ScansLayOut", function()
                    if self.hereWait == token and not token.cancelled and self:Kind() == "scans" then
                        self.hereWait = nil
                        self:TakeResult(result)
                    end
                end), 0)
            end
            if GSL.Place.Warm() then
                Take()
                return
            end
            local token = {}
            self.hereWait = token
            local _, job = GSL.Place.Warm(GSL.Guard("ScansHereReady", function()
                if self.hereWait == token and self:Kind() == "scans" then
                    self.hereWait = nil
                    Take()
                end
            end))
            self.job = job      -- (the page's reading under way, as any other's, until Take)
            return
        end
        if kind == "trade" and GSL.FinderUtils.TickOf(options.kinds, "buylist") == "in" then
            local rows = GSL.Shortlist.Rows()       -- (the Buy List tick: the list's listings, ShortlistActions)
            self.job, self.tradeSpec = nil, nil
            self:TakeResult({ kind = kind, rows = rows, summary = { total = #rows }, total = #rows })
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
        if kind == "itemDepth" then
            self.job = nil
            self:ReadDepth()
            return
        end
        if kind == "guilds" then
            self.job = nil
            self:ReadGuilds(onProgress)
            return
        end
        if TableUtils.TAB_OF[kind] == "trades" then
            self:ReadTrades(kind, onProgress)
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
            self.job = Query.Items({ since = since, guildId = self:GuildId(), allowed = self.allowed }, onProgress, GSL.Guard("TableItems", function(totals)
                local positions, sales = QueryUtils.ItemsSold(totals)
                GSL.Log("table: %d item(s), %d sale(s) read in %d ms; %s", #positions, sales, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
                self:TakeResult({ kind = kind, rows = positions, totals = totals, sales = sales })
            end))
        else
            -- One item's sales: the guilds' own, where the ledger holds the item, and then its
            -- listings that went between scans (Finder.GoneSales), each a row among them.
            -- (gsl-ux, U3: under the two tabs every guild's, as far back as kept until the page's period is stepped,
            -- in the page's own order: Days, GuildId, Own. The saved guild, period and order are the old views'.)
            local sold = self.sold
            local guildId = self:GuildId()
            local function Take(rows, total)
                -- With one guild picked the rows are that guild's sales: a listing gone at another trader is none of them.
                if not sold or guildId then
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
                local spec = { since = since, guildId = guildId, item = self.item, allowed = (not sold) and self.allowed or nil,
                    sort = (self:OwnSales() and self:Own() or options).saleSort, limit = TableUtils.MAX_ROWS }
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
        -- (gsl-ux, U6.) A tab shown again is where he left it, as Back from an item returns to the row left
        -- (the owner, 2026-12-07: "there should be a focus on consistency"). The tab left is kept as a view is
        -- kept under an item (Kept): its rows in hand and the row under the cursor; from one item's page, the
        -- view kept under it. Through 0.37.3 a shoulder let the rows go and read the tab anew, the cursor on
        -- its first row. The two tabs only: the Old views setting's ring reads anew, as before.
        local from = self.options.view
        local kept = nil
        if self:Drilled() then
            -- Out of the one item: the table shows a view, also where it was opened on the item
            -- of a row of a trader's results (Back then leaves the table, as from any view there).
            kept = self.root
            self.sold, self.item, self.listed, self.own = nil, nil, nil, nil
            if atTrader then
                atTrader.listed = nil
            end
            self:SetRowKeybinds(self:RootKeybinds())
            GSL.Count("tableViewsFromAnItem")
        else
            kept = self:Kept()
        end
        local back = nil
        if not OldViews() then
            self.tabs = self.tabs or {}
            if kept and (kept.kind == from or TableUtils.TAB_OF[kept.kind] == from) and TableUtils.NEW_VIEW[from] then
                self.tabs[from] = kept      -- (gsl-trades: the Trades tab's Bought form is kept under the tab's name too)
            end
            back, self.tabs[view] = self.tabs[view], nil
        end
        self.options.view = view
        self.root = nil
        self.fromScans = nil      -- a tab now: Back leaves the table, as from any tab
        self:ApplyView()
        self:ComeBack(back)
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

    ---The view's rows kept for the way back are of another period or guild now, where they are of what sold
    ---(the old views' Items and Sales, read by both). The Market's and the Scans' are read by neither and stay,
    ---as those of the old views of the trader scans do (gsl-ux, U5: through 0.37.3 the Market's kept rows went
    ---too, the Market not being one of the scan views BrowseUtils knows, so Back from an item's Sales whose
    ---period had been stepped read the Market anew with the cursor on its first row). The owner, 2026-12-07:
    ---"there should be a focus on consistency": Back returns to the row left.
    function Screen:DropRootSales()
        local root = self.root
        if root and (root.kind == "items" or root.kind == "sales") then
            self.root = nil
        end
    end

    ---The second button: the next period, category or price band.
    function Screen:CycleCut()
        local kind, options, FinderUtils = self:Kind(), self.options, GSL.FinderUtils
        if kind == "itemListings" or kind == "itemDepth" then
            self:ByPrice()
        elseif kind == "guilds" or (kind == "scans" and not OldViews()) then
            self:GuildsForm()
        elseif TableUtils.TAB_OF[kind] == "trades" then
            return      -- (gsl-trades round 2, card B2: no second button on Trades; it switched Sold and Bought through card B)
        elseif kind == "deals" then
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
            -- (gsl-ux, U7: with several ticked, the first of them alone, then on as ever. The cycle starts from
            -- what is ticked: through 0.37.3 a press with Deals and Fast Sellers ticked went to everything listed.
            -- The owner, 2026-12-07: "look at the filters when I'm on different views in the market" and "there
            -- should be a focus on consistency".)
            local kinds = FinderUtils.KINDS
            local following = #options.kinds == 0 and kinds[1] or nil
            if #options.kinds == 1 then
                for index, one in ipairs(kinds) do
                    if one == options.kinds[1] then
                        following = kinds[index + 1] ~= "buylist" and kinds[index + 1] or nil      -- (the Buy List is the dropdown's tick alone)
                    end
                end
            elseif #options.kinds > 1 then
                following = options.kinds[1]        -- (the ticks are held in the kinds' own order: FinderUtils.Normalize)
            end
            self.keepFocus = not self:IsPanelFocused()
            self:SetTrade({ following }, options.prices, options.categories)
            self:RefreshDropdown()
        elseif kind == "market" then
            -- One band at a time; the dropdown ticks several. Pressed at the top, the cursor stays there.
            self.keepFocus = not self:IsPanelFocused()
            self:SetBands({ BrowseUtils.Next(FinderUtils.BANDS, #options.bands == 1 and options.bands[1] or options.band) })
            self:RefreshDropdown()
        elseif kind ~= "listings" and kind ~= "scans" then
            if self:OwnSales() then
                -- One item's Sales: the item's own period, gone with the item (gsl-ux, U3). The view's rows kept
                -- under it are untouched by it.
                local own = self:Own()
                own.days = BrowseUtils.Next(BrowseUtils.DAYS, own.days)
            else
                options.days = BrowseUtils.Next(BrowseUtils.DAYS, options.days)
                self:DropRootSales()
            end
            self.keepFocus = not self:IsPanelFocused()
            self:Read()
        end
    end

    -- ------------------------------------------------------------ one item's Listings by price (gsl-views, 2026-12-07)
    -- The owner, 2026-12-07: "Something else that might be interesting with the flow rates and stuff is having
    -- different metrics about the time of day or having a sort of market depth order book. Just different metrics
    -- that would be interesting, because, again, we have a ton of data." The views design's part P1
    -- (reports/views/design.md of the 2026-12-06 handoff), the router's calls on its open choices: on one item's
    -- Listings the second button (UI_SHORTCUT_SECONDARY, the button that steps a view's cut at the top of every
    -- other page) goes between Each Listing and By Price: the same listings, a row a price step, with how many
    -- stand ahead of a new listing there and how long it would wait (GuildSalesLedgerViewsActions.lua: the flow's
    -- own figures, in the Create Listing screen's own words).
    --   The button is free there: through 0.39.0 it had no name on one item's Listings (CutLabel nil), and on a
    --   row the game's list has only its Sort on the headers (UI_SHORTCUT_PRIMARY) and the two triggers
    --   (libraries/zo_sortfilterlist/gamepad/zo_interactivesortfilterlist_gamepad.lua:307, 327, 345, 358); the
    --   add-on's own row buttons are the first and fourth face buttons, the left stick, the handoff's third face
    --   button and the shortlist's D-pad. So it is on the rows too, not only at the top: one item's pages have no
    --   filter row to go up to (gsl-ux, U3).
    --   It is the item's own (gsl-ux's rule, U3: what is set on an item's pages lasts until he leaves the item):
    --   `self.own.byPrice`, kept from its Listings to its Sales and back, let go with `own` where the item is left
    --   (CloseItem, StepView, OnHiding). Nothing of it is saved, its order neither.
    --   Never a scene: the same table, the same rows' template, another set of columns (TableUtils.VIEW.itemDepth).
    --   ONE READ a showing: the item's flow, as its card asks it (Finder.FlowOfLink: the guilds' sales on the
    --   add-on's queue, then one walk of the scans kept; about 0.4 s for 91 listings in the owner's log). The rows
    --   are made once from it; nothing is read per row or per frame, and nothing is kept past the page.
    -- From the game's source and the offline stand-in; not seen on a console.

    ---The second button on one item's Listings: by price, or each listing again.
    function Screen:ByPrice()
        if not self.listed then
            return
        end
        local own = self:Own()
        own.byPrice = not own.byPrice or nil
        self.keepFocus = not self:IsPanelFocused()
        self:ApplyView()
        self:Read()
        GSL.Count("tableByPrice")
    end

    ---Read the item's rows by price: its flow asked once, the rows made of it (Views.DepthOfLink).
    function Screen:ReadDepth()
        local listed = self.listed
        local link = listed and listed.key and StoreUtils.LinkOfKey(listed.key) or nil
        local ask, answered = {}, false
        self.depthAsk = ask
        local function Take(depth)
            answered = true
            if self.depthAsk ~= ask then
                return      -- another reading began meanwhile, or the page was left
            end
            self.depthAsk = nil
            if self.listed ~= listed or self:Kind() ~= "itemDepth" then
                return
            end
            self:TakeResult({ kind = "itemDepth", rows = depth.rows, summary = depth, total = #depth.rows })
        end
        -- Every listing kept of the item, where the page of each listing's reading is held (it is, come from that
        -- page): no scan is read for it. The rows then say how many are listed in a step beside those that count.
        local okHeld, all, allSummary = pcall(GSL.Finder.Held, "listings", { key = listed and listed.key, gear = listed and listed.gear, sort = "unitLow", limit = TableUtils.MAX_ROWS })
        if not okHeld then
            all, allSummary = nil, nil
        end
        local asked = link ~= nil and GSL.Views.DepthOfLink(link, listed.key, listed.name, GSL.Guard("TableDepth", Take), all, all and type(allSummary) == "table" and allSummary.total or nil)
        if not asked then
            Take({ rows = {}, listings = 0, traders = 0 })
        end
        if not answered then
            -- Until the flow is read the page is empty and says so.
            self:RefreshFilters()
        end
    end

    -- ------------------------------------------------------------ Your Guilds (gsl-views, 2026-12-07)
    -- The owner, 2026-12-07: "Just different metrics that would be interesting, because, again, we have a ton of
    -- data. I know we're surfacing it a certain way right now, but the use cases for the data and the ways of
    -- visualizing it are pretty much endless." The views design's part P2a: what each of his own guilds' traders
    -- sold and took (GuildSalesLedgerViewsActions.lua, Views.GuildsRead), labelled as his guilds', feeding no rate.
    --   WHERE: the Scans tab's second form, on its second button (UI_SHORTCUT_SECONDARY: "Your Guilds", and there
    --   "Trader Scans"), as one item's Listings have By Price. The design proposed a third tab; the tabs stay two,
    --   by his words of 2026-12-06 ("there are only two screens: L1 and R1 to tab between scans and market"), a call
    --   made for him. The button is free on the Scans: it had no name there through 0.39.0 (CutLabel nil), and the
    --   game's list has only Sort and the triggers on it (zo_interactivesortfilterlist_gamepad.lua:307, 327, 345, 358).
    --   Under the two tabs only: the Old views setting's ring is as it was.
    --   `self.guildsForm`: kept while the table is up, so the tab shown again by a shoulder is as it was left
    --   (gsl-ux, U6), and let go when the table hides: the Scans opened again are the trader scans. Its order
    --   (`self.guildsSort`) likewise. Nothing is saved.
    --   Never a scene: the same table with VIEW.guilds' columns. It reads no scan and asks the game nothing.
    -- From the game's source and the offline stand-in; not seen on a console.

    ---The second button on the Scans: Your Guilds, or the trader scans again.
    function Screen:GuildsForm()
        if self:Drilled() or self.options.view ~= "scans" then
            return
        end
        self.guildsForm = not self.guildsForm or nil
        self.keepFocus = not self:IsPanelFocused()
        self:ApplyView()
        self:Read()
        GSL.Count("tableGuildsForm")
    end

    ---Read Your Guilds' rows: the ledger's totals of each guild, a job after a job (Views.GuildsRead).
    ---@param onProgress fun(fraction: number)
    function Screen:ReadGuilds(onProgress)
        local ask, answered = {}, false
        self.guildsAsk = ask
        GSL.Views.GuildsRead(function(job)
            if self.guildsAsk == ask then
                self.job = job      -- (the reading under way: Read cancels it, OnHiding too)
            else
                Query.Cancel(job)
            end
        end, onProgress, GSL.Guard("TableGuilds", function(rows, summary)
            answered = true
            if self.guildsAsk ~= ask then
                return
            end
            self.guildsAsk = nil
            if self:Kind() ~= "guilds" then
                return
            end
            self:TakeResult({ kind = "guilds", rows = rows, summary = summary, total = #rows })
        end))
        if not answered then
            self:RefreshFilters()       -- until the readings end the page is empty and says so
        end
    end

    -- ------------------------------------------------------------ Trades (gsl-trades, card 3, 2026-12-07)
    -- The owner, 2026-12-07: "I definitely agree that having a trades screen makes the most sense"; "It would just be
    -- good to start tracking our data and to have a trade screen so we can see the stuff that we've sold in the past."
    --   WHERE: the third tab, to the right of the Scans (TableUtils.NEW_VIEWS). One list (kind "trades") of his
    --   purchases, flips and sales (gsl-trades round 2, card B2, the plan's E10; the owner: "if all three are checked,
    --   then we would show all three of them in the same list").
    --   The filter row: three tick boxes on its dropdown, Purchases, Sales and Flips (RefreshDropdown), saved in the
    --   browse options as the Market's ticks are (options.tradeKinds: all three at first, none ticked is every kind),
    --   and the search box searching item names, both read into the rows (Views.TradesRead). No period: the list
    --   covers everything the journal keeps (Days answers 0). No second button (CutLabel nil). (Through 0.46.0 a line under
    --   the title said so, with the totals and that the matching is an estimate: gsl-tidy, RefreshStatus. Each row's
    --   words still say the matching is an estimate, Views.TradeWords.)
    --   HELD while the table is up, let go as it hides (OnHiding): the order (`self.tradesSort`, never saved) and the
    --   matching kept for the showing (`self.tradesHeld`). A shoulder away and back, the tab is as it was left, its rows
    --   in hand (StepView keeps a tab's page by TableUtils.TAB_OF).
    --   A row's buttons are the Market's: View Sales and, held, View Listings of its item (TargetSold, TargetListed;
    --   gsl-tradesdbg), Back returning to the row; the item's tooltip is beside it with the row's words under it.
    --   Never a scene. The reading is one job on the queue, behind its own ask token and guard, answering either way.
    -- Through card B: two forms on the second button, Sold and Bought (kind "tradesBought", `self.tradesForm`), and the
    -- tab's own period on its dropdown (`self.tradesDays`).
    -- Offline tests only (test/trades_tab.lua, test/trades_ticks.lua); not seen on a console.

    ---How far back on Trades, its choices as the options have it (TableUtils.TRADES_WITHIN), the one chosen saying how
    ---many rows are shown of how many of the kinds ticked and the words (Views.TradesRead's `total` and `all`): made
    ---again as a reading ends and as the filters are shown, never as the cursor moves.
    function Screen:RefreshTradesWhen()
        local filter = self.tradesWhenFilter
        if not (filter and self:OnTrades()) then
            return
        end
        local within = self.options.tradesWithin
        local result = self:InHand() and self.result or nil
        local summary = result and result.kind == "trades" and not self.tradesAsk and result.summary or nil
        local dropdown = filter.dropdown
        dropdown:ClearItems()
        local selected = 1
        local function Add(choice, index)
            local label = TableUtils.TradesWithinLabel(choice)
            if choice == within and summary and summary.all then
                label = GSL.Fmt("%s (%d of %d)", label, summary.total or 0, summary.all)
            end
            dropdown:AddItem(dropdown:CreateItemEntry(label, function()
                filter.pending = { within = choice }
            end))
            if choice == within then
                selected = index
            end
        end
        Add(nil, 1)
        for index, choice in ipairs(TableUtils.TRADES_WITHIN) do
            Add(choice, index + 1)
        end
        local IGNORE_CALLBACK = true
        dropdown:SelectItemByIndex(selected, IGNORE_CALLBACK)
    end

    ---The kinds ticked on Trades, saved: read again where they changed.
    ---@param ticked string[] of TableUtils.TRADE_KINDS
    function Screen:SetTradeKinds(ticked)
        local options = self.options
        ticked = TableUtils.TradeKinds(ticked)
        if table.concat(ticked, ",") == table.concat(options.tradeKinds, ",") then
            return
        end
        options.tradeKinds = ticked
        GSL.Count("tableTradeKinds")
        self:Read()
    end

    ---Read the Trades tab's rows of the kinds ticked (Views.TradesRead): one job, answered either way.
    ---@param kind string "trades"
    ---@param onProgress fun(fraction: number)
    function Screen:ReadTrades(kind, onProgress)
        local ask = {}
        self.tradesAsk = ask
        -- (The matching kept for the showing, `self.tradesHeld`: a tick or a word makes rows from it.)
        self.tradesHeld = self.tradesHeld or {}
        local within = self.options.tradesWithin
        local spec = { kinds = self.options.tradeKinds, words = self.searchWords, limit = TableUtils.MAX_ROWS, held = self.tradesHeld,
            since = within and GetTimeStamp() - within or nil }
        local job = GSL.Views.TradesRead(spec, onProgress, GSL.Guard("TableTrades", function(rows, summary)
            if self.tradesAsk ~= ask then
                return
            end
            self.tradesAsk = nil
            if self:Kind() ~= kind then
                self.job = nil
                return
            end
            -- (A throw while the rows are laid out is answered too, the page saying so: the review of card 3, SF1.)
            if not GSL.SafeCall("TableTradesRows", self.TakeResult, self, { kind = kind, rows = rows, summary = summary, total = summary.total }) then
                self:TakeResult({ kind = kind, rows = {}, summary = { total = 0, failed = true }, total = 0 })
            end
            GSL.SafeCall("TableTradesWhen", self.RefreshTradesWhen, self)       -- (its count: shown of all)
        end))
        self.job = self.tradesAsk == ask and job or nil       -- (the reading under way: Read cancels it, OnHiding too)
        self:RefreshFilters()       -- until the reading ends the page is empty and says so
    end

    ---@param _kind string "trades"
    ---@return string what the Trades tab says with no row
    function Screen:TradesEmptyText(_kind)
        if self.job or self.tradesAsk then
            return READING_TEXT
        end
        local result = self:InHand() and self.result or nil
        if result and result.summary and result.summary.failed then
            return "Your trades could not be read (the error is in the log)."
        end
        if result and result.summary and result.summary.noRoom then
            return result.summary.noRoom        -- (add-on memory near the 90 MB: not read, Views.TRADES_ROOM_MB)
        end
        local Trades = GSL.Trades
        if Trades.Count("bought") + Trades.Count("sold") == 0 then
            -- (The plan's section 6: what will appear, and since when purchases and sales are kept.)
            local began = Trades.Began()
            return GSL.Fmt("None yet. What you buy at any guild trader and what you sell in your guilds shows here as it happens, kept %d days. %s",
                GSL.TradesUtils.KEEP_DAYS, began and GSL.Fmt("Keeping began %s.", QueryUtils.Ago(math.max(0, GetTimeStamp() - began))) or "Keeping begins with this version.")
        end
        if self.searchWords then
            return "No trade of yours of the kinds ticked matches the words in the search box."
        end
        -- (Some kinds ticked and none of them kept: which.)
        local names = {}
        for _, one in ipairs(self.options.tradeKinds) do
            names[#names + 1] = string.lower(TableUtils.TRADE_KIND_TICKS[one])
        end
        return GSL.Fmt("None of your %s is kept yet: a flip is a sale of yours that a purchase of yours before it covers, a sale one that none covers.", table.concat(names, " or "))
    end

    ---Leaving a view for one item's sales or listings: its rows are kept for the way back. Going
    ---from the one to the other of an item, the view's rows stay kept.
    function Screen:KeepRoot()
        if self:Drilled() then
            return
        end
        self.root = self:Kept()
    end

    -- ------------------------------------------------------------ a page left is come back to as it was left
    -- One rule for the three ways back (gsl-ux, U6 and the builder's own; the owner, 2026-12-07: "there should be
    -- a focus on consistency"): Back from one item's page to the view it was opened from, a shoulder back to the
    -- tab left, and both where the page left has to be read anew.
    --   kept      Kept: the page's rows in hand and the row under the cursor, with what the rows were read by
    --   put back  ComeBack: the rows shown at once, with no reading, the cursor on the row left
    --   stale     the scans changed meanwhile (Stale: a scan's end, a listing bought or found gone): the rows are
    --             put back all the same and the Market is read anew under them, each item's row the same row
    --             (ReadQuietly), so the cursor stays. Through 0.37.3 the kept rows were let go there and the way
    --             back read the Market with the cursor on its first row.
    --   read      what the rows were read by changed meanwhile (the words cleared from the Scans), or nothing
    --             was in hand: the page is read, and the cursor goes to the row left once the rows hold it (SeekRow)
    -- Held only while the table is up (OnHiding), as the rows on show are: at most one tab's rows and one view's.

    ---@return string what the Market's rows in hand were read by: its ticks, the words and its order
    function Screen:ReadBy()
        local options = self.options
        local sort = options.tableSort.trade or {}
        return table.concat({ table.concat(options.kinds, ","), table.concat(options.categories, ","), tostring(options.seenWithin), tostring(self.searchText), tostring(sort[1]), tostring(sort[2]) }, "|")
    end

    ---The page on show, to come back to: the row under the cursor, and its rows where they are in hand.
    ---@return table { kind, entry, key (the row's item), trader (the row's trader, on the Scans), result, entries, ctx, spec, readBy, stale }
    function Screen:Kept()
        local kind, entry = self:Kind(), self:GetSelectedData()
        local row = entry and entry.row
        local kept = { kind = kind, entry = entry, key = entry and entry.key or nil, trader = kind == "scans" and type(row) == "table" and row.guildId or nil,
            here = entry ~= nil and entry.here == true }
        -- The Scans are in hand with no reading (Read): only the row is kept.
        if kind ~= "scans" and self:InHand() then
            kept.result, kept.entries, kept.ctx = self.result, self.entries, self.ctx
            if kind == "trade" then
                kept.spec, kept.readBy = self.tradeSpec, self:ReadBy()
            end
            -- (Being read anew under the rows on show, ReadQuietly: leaving lets that reading go, so the rows
            -- are of before the scan's end. Kept as stale: found in review, 2026-12-06, when they were kept as
            -- good and came back for good; let go from then through 0.37.3.)
            kept.stale = self.quiet ~= nil
        end
        return kept
    end

    ---The scans changed (a scan's end, a listing bought or found gone): what is kept for a way back is of the
    ---scans as they were. It is still put back, and read anew under the rows on show (ComeBack).
    function Screen:Stale()
        if self.root then
            self.root.stale = true
        end
        if self.tabs and self.tabs.trade then
            self.tabs.trade.stale = true
        end
    end

    ---The cursor to the row left, among the rows a reading brought: by the row's item, or its trader on the Scans.
    ---One pass over the rows on show (the Market's 300 at most, 1,000 on a page of listings or sales), once a
    ---reading, nothing asked of the game.
    ---@param seek table { kind, key | trader }
    ---@return boolean found
    function Screen:SeekRow(seek)
        -- A trader's row on the Scans: the one of the table it was left in, the small table Here or the Scans below
        -- (`seek.here`, gsl-scansview); where that table no longer holds it, its row in the other.
        for pass = 1, 2 do
            for _, dataEntry in ipairs(ZO_ScrollList_GetDataList(self.list)) do
                local data = dataEntry.data
                local row = data and data.row
                if data and ((seek.key ~= nil and data.key == seek.key)
                    or (seek.trader ~= nil and type(row) == "table" and row.guildId == seek.trader and (pass == 2 or (data.here == true) == (seek.here == true)))) then
                    local ANIMATE_INSTANTLY = true
                    ZO_ScrollList_SelectDataAndScrollIntoView(self.list, data, nil, ANIMATE_INSTANTLY)
                    return true
                end
            end
        end
        return false
    end

    ---Show the page on show as it was left (`kept`, a Kept of it), or read it and seek the row left.
    ---@param kept table|nil
    function Screen:ComeBack(kept)
        local kind = self:Kind()
        if not (kept and kept.kind == kind) then
            self:Read()
            return
        end
        -- (Stale rows are put back only where they can be read anew under the rows on show: the Market's. An old
        -- view's are read, as through 0.37.3, where its kept rows were let go when the scans changed.)
        if not (kept.entries and (kept.readBy == nil or kept.readBy == self:ReadBy()) and (kind == "trade" or not kept.stale)) then
            self.seek = (kept.key ~= nil or kept.trader ~= nil) and { kind = kind, key = kept.key, trader = kept.trader, here = kept.here } or nil
            self:Read()
            return
        end
        Query.Cancel(self.job)
        Query.Cancel(self.quiet)
        Query.Cancel(self.countJob)
        self.job, self.quiet, self.countJob, self.unticked, self.seek = nil, nil, nil, nil, nil
        self.result, self.entries, self.kind, self.ctx = kept.result, kept.entries, kept.kind, kept.ctx
        if kept.spec then
            self.tradeSpec = kept.spec
        end
        -- (The deals a scan under the table passed while the page was away.)
        local live = GSL.Scan.Live()
        self.woven = nil
        if live then
            self:WeaveRows(live)
        end
        self:RefreshFilters()
        if kept.entry and kept.entry.dataEntry then
            local ANIMATE_INSTANTLY = true
            ZO_ScrollList_SelectDataAndScrollIntoView(self.list, kept.entry, nil, ANIMATE_INSTANTLY)
        end
        if self.isActive and self:HasEntries() and not self:IsPanelFocused() then
            self:ActivatePanelFocus()
        end
        if kind == "trade" then
            -- An empty Market with words typed, put back: the cursor waits in the search box again, as it did
            -- when the Market came back empty (TakeRows, U2, which has the game's lines). Found in review,
            -- 2026-12-07: put back, it stood on the column headers.
            if self.searchWords and self.isActive and not self:HasEntries() and not self:AreFiltersFocused() then
                GSL.SafeCall("TableEmptyToSearch", self.FocusSearch, self)
            end
            GSL.SafeCall("TableCountUnticked", self.CountUnticked, self, kept.result)      -- (an empty Market's text: counted again)
            if kept.stale then
                self.keepFocus = false
                self:ReadQuietly()
            end
        end
        GSL.Count("tableCameBack")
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
        -- (Through 0.37.3 the Listings' order was let go here, at every opening of them, from the same item's Sales
        -- too; from gsl-ux, U3, it is the item's and lasts while the item is open, as its Sales' period and order
        -- do: `self.own`, let go where the item is left: CloseItem, StepView, OnHiding.)
        self:KeepRoot()
        self.sold, self.item, self.listed = nil, nil, listed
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
        -- Back gives the trader's results back. That Back leaves the table, so it stops a scan
        -- under it as Back from a view does (0.32.0); with a view under the item (below), Back
        -- returns to that view and stops nothing.
        -- (0.50.0) Opened from the item under the cursor on the Sell tab (CardActions' OfSellItem): Back from the item is
        -- the Market, to look around in, and Back from there the Sell tab (James, 2026-12-07: "from selling an item, I
        -- want to directly be able to open our market and search around and stuff.").
        if atTrader and atTrader.listed then
            if not Table.LOOKING_TABS[atTrader.tab] then
                Table.BackAtTrader()
                return
            end
            atTrader.listed = nil
        end
        self.sold, self.item, self.listed, self.own = nil, nil, nil, nil
        self:SetRowKeybinds(self:RootKeybinds())
        self:ApplyView()
        local root = self.root
        self.root = nil
        self:ComeBack(root)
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

    -- ------------------------------------------------------------ preview at a trader
    --
    -- Inside a guild trader's scene no scene may be shown: on the console a scene shown over a
    -- trader ends the visit, one of the trader's own interaction included (0.18.0, three times;
    -- "inside a guild trader's scene" below). So Preview Anywhere's scene is never used there.
    -- The game's own preview is switched on inside the trader's scene instead, as the game's
    -- vendor and keyboard trader do it inside theirs: ITEM_PREVIEW_GAMEPAD:
    -- SetInteractionCameraPreviewEnabled (itempreview_shared.lua:1001-1022) swaps the trader's
    -- camera for the preview's (SetInteractionUsingInteractCamera, the interaction going on) and
    -- adds its fragments to the scene on show as temporary ones, then takes them off again; with
    -- the three fragments the game's own trader preview passes it
    -- (tradinghouse_browseresults_gamepad.lua:500, 509). The table is a fragment of that scene
    -- the same way (Table.OpenAtTrader): for the preview it is put out of sight with its
    -- fragment left in the scene, so its hiding does not run and its rows stay for Back.
    -- The item goes to the game's preview list as Preview Anywhere's kind of preview (its
    -- Initialize registers it: PreviewAnywhereLinkPreviewActions.lua:258), whose Apply is
    -- PreviewItemLink; the list's own fragment is left out, since it only adds the triggers that
    -- step through a list of more than one (itempreviewlisthelper_gamepad.lua:13-37).
    -- The design of 2026-12-06 (the router's preview-design.md), behind the Preview at a trader
    -- setting, off by default. From the game's source and run offline only; not seen on a console.

    ---The game's pieces the preview at a trader stands on, looked for each time. Where one is
    ---missing the button is not offered, and the log says which, once.
    ---@return table|nil preview ITEM_PREVIEW_GAMEPAD
    ---@return table|nil helper ITEM_PREVIEW_LIST_HELPER_GAMEPAD
    ---@return string|nil previewType Preview Anywhere's kind of preview
    local function TraderPreviewParts()
        local preview, helper, addon = rawget(_G, "ITEM_PREVIEW_GAMEPAD"), rawget(_G, "ITEM_PREVIEW_LIST_HELPER_GAMEPAD"), rawget(_G, "PreviewAnywhere")
        local previewType = type(addon) == "table" and type(addon.LinkPreview) == "table" and addon.LinkPreview.PREVIEW_TYPE or nil
        local why = nil
        if type(preview) ~= "table" or type(preview.SetInteractionCameraPreviewEnabled) ~= "function" or type(preview.IsInteractionCameraPreviewEnabled) ~= "function" then
            why = "the game's item preview or its switch is not there"
        elseif type(helper) ~= "table" or type(helper.PreviewList) ~= "function" then
            why = "the game's preview list is not there"
        elseif previewType == nil or type(preview.previewTypeObjects) ~= "table" or preview.previewTypeObjects[previewType] == nil then
            why = "Preview Anywhere's kind of preview is not registered"
        elseif not (rawget(_G, "FRAME_TARGET_CENTERED_FRAGMENT") and rawget(_G, "FRAME_PLAYER_ON_SCENE_HIDDEN_FRAGMENT") and rawget(_G, "GAMEPAD_NAV_QUADRANT_2_3_FURNITURE_ITEM_PREVIEW_OPTIONS_FRAGMENT")) then
            why = "a fragment of the game's trader preview is not there"
        elseif type(SCENE_MANAGER.RemoveFragmentImmediately) ~= "function" or type(rawget(_G, "SetInteractionUsingInteractCamera")) ~= "function" or type(rawget(_G, "IsInteractionUsingInteractCamera")) ~= "function" then
            why = "the game's switch of the interaction's camera is not there"
        end
        -- The test for a preview at a trader is the game's own for its trader preview: the item
        -- can be previewed (CanItemLinkBePreviewed: tradinghouse_browseresults_gamepad.lua:561-564,
        -- asked for the row by PreviewLink), and nothing more. Through 0.33.9 the vendor's
        -- question was asked here too (IsCharacterPreviewingAvailable, storewindowbuy_gamepad.lua
        -- :254; review S1 of 2026-12-06): on the user's console it answers no at every trader,
        -- where the game's own preview of a listing works all the same (his log, 2026-12-06:
        -- "not offered: the game says no character preview can be shown now", three times, and
        -- his own use of the game's preview at the same trader), so the button was never there.
        -- The trader's preview does not ask it; what it answers is written when Preview is pressed.
        if why then
            if previewMissing ~= why then
                previewMissing = why
                GSL.Log("table: preview at the trader: not offered: %s", why)
            end
            return nil, nil, nil
        end
        return preview, helper, previewType
    end

    ---The trader's scene blurs the world around its NPC for as long as it shows (its fragment is
    ---one of the scene's own: gamepadingamescenes.lua:420); the game's own trader preview is a
    ---scene without it, and the vendor lifts its blur for its preview (storewindowbuy_gamepad.lua:
    ---214-224). Lifted off the scene's list while the preview shows and put back after. The
    ---fragment hides only at the scene's hiding (zo_scenefragment.lua:170): it is let hide now as
    ---the game's RemoveFragmentImmediately lets a temporary one (zo_scenemanager_base.lua:127-134).
    ---@param lifted boolean
    ---@return boolean done the blur was lifted, or put back
    local function TraderBlur(lifted)
        local blur, scene = rawget(_G, "FRAME_TARGET_BLUR_QUADRANT_4_GAMEPAD_FRAGMENT"), rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
        if not (type(blur) == "table" and type(blur.SetHideOnSceneHidden) == "function" and type(scene) == "table" and type(scene.HasFragment) == "function" and type(scene.RemoveFragment) == "function") then
            return false
        end
        if lifted then
            if not scene:HasFragment(blur) then
                return false
            end
            blur:SetHideOnSceneHidden(false)
            scene:RemoveFragment(blur)
            blur:SetHideOnSceneHidden(true)
        elseif not scene:HasFragment(blur) then
            scene:AddFragment(blur)
        end
        return true
    end

    ---@return boolean the button is offered at a trader: the setting on, no scan turning the
    ---trader's pages under the table, and every piece of the game's there (the row itself is
    ---Screen:PreviewLink's)
    function Screen:CanPreviewAtTrader()
        return GSL.state.savedVars.previewAtTrader == true and atTrader ~= nil and not GSL.Scan.IsScanning() and TraderPreviewParts() ~= nil
    end

    ---Preview, with the table up inside a trader's scene: the game's preview in that scene.
    ---What it holds while up: the row left (self.previewing) and whether the blur was lifted.
    function Screen:PreviewAtTrader()
        -- The setting first (CanPreviewAtTrader reads it before anything else), so with it off
        -- nothing more runs, not even the look for the game's pieces (review N2, 2026-12-06).
        if self.previewing or not self:CanPreviewAtTrader() then
            return
        end
        local link = self:PreviewLink()
        local preview, helper, previewType = TraderPreviewParts()
        if not (link and preview) then
            return
        end
        self.previewing = self:GetSelectedData()
        GSL.Count("tablePreviewsAtTrader")
        local available = rawget(_G, "IsCharacterPreviewingAvailable")
        GSL.Log("table: preview at the trader: pressed on %s; the game's vendor question (a character preview can be shown now) answers %s, which the trader's own preview does not ask", tostring(link),
            type(available) == "function" and tostring(available()) or "nothing (no such function)")
        -- The table's list inactive (its buttons off the strip); its fragment stays in the scene.
        GSL.SafeCall("TablePreviewDeactivate", self.Deactivate, self)
        -- A Back of rescue (an earlier Activate that failed) off the strip first, so the preview's is the only Back (review N4, 2026-12-06).
        if self.rescued and GSL.SafeCall("TablePreviewRescueOff", KEYBIND_STRIP.RemoveKeybindButtonGroup, KEYBIND_STRIP, self.rescued) then self.rescued = nil end
        -- Back on the strip before any step that can fail, so a player is never left in a
        -- half-made preview without it; a step that fails undoes the way in and returns to the
        -- table, the log saying so in one line (review N1, 2026-12-06).
        local lifted = nil
        local ready = GSL.SafeCall("TablePreviewBackOn", KEYBIND_STRIP.AddKeybindButtonGroup, KEYBIND_STRIP, self.previewKeybinds)
            and GSL.SafeCall("TablePreviewHideTable", self.HideTableForTraderPreview, self)
        if ready then
            lifted = select(2, GSL.SafeCall("TablePreviewBlur", TraderBlur, true))
        end
        self.blurLifted = lifted == true
        local on = ready and GSL.SafeCall("TablePreviewOn", preview.SetInteractionCameraPreviewEnabled, preview, true,
            FRAME_TARGET_CENTERED_FRAGMENT, FRAME_PLAYER_ON_SCENE_HIDDEN_FRAGMENT, GAMEPAD_NAV_QUADRANT_2_3_FURNITURE_ITEM_PREVIEW_OPTIONS_FRAGMENT)
        local listed = on and GSL.SafeCall("TablePreviewList", helper.PreviewList, helper, previewType, { link }, 1)
        if not listed then
            self:EndPreviewAtTrader("a step of the way in failed")
            return
        end
        GSL.Log("table: preview at the trader: on, %s; the game's preview %s, %s, the blur %s; %s", link,
            on and (preview:IsInteractionCameraPreviewEnabled() and "on" or "not on") or "failed", listed and "the link handed to it" or "no link handed to it",
            self.blurLifted and "lifted" or "left", Table.TraderState())
    end

    ---For the preview at a trader: the table out of sight, its fragment left in the scene, and
    ---the background it stands on and the item's tooltip gone too.
    function Screen:HideTableForTraderPreview()
        self.control:SetHidden(true)
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
        local background = rawget(_G, "GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT")
        if background then
            SCENE_MANAGER:RemoveFragment(background)
        end
    end

    ---The preview at a trader ends: Back (the table again, on the row left), the trader's scene
    ---hiding under it (Table.WatchTrader: before the trader's screen is given back), or the table
    ---leaving under it (Screen:OnHiding). Each step on its own, so none keeps the next from running.
    ---@param why string "Back", "a step of the way in failed" (both return to the table), "the trader's scene hid under it" or "the table left under it"
    ---@return boolean ended false where no preview was up
    function Screen:EndPreviewAtTrader(why)
        local row = self.previewing
        if not row then
            return false
        end
        self.previewing = nil
        -- The trader's blur back first, ahead of any step that could throw: the scene is the
        -- game's and serves every later visit, so a blur left off it would stay off until a
        -- reload (review S2, 2026-12-06). The game's vendor too puts its blur back before it
        -- switches its preview off (storewindowbuy_gamepad.lua:242-245).
        if self.blurLifted then
            self.blurLifted = nil
            GSL.SafeCall("TablePreviewBlur", TraderBlur, false)
        end
        GSL.SafeCall("TablePreviewBackOff", KEYBIND_STRIP.RemoveKeybindButtonGroup, KEYBIND_STRIP, self.previewKeybinds)
        local preview, helper = rawget(_G, "ITEM_PREVIEW_GAMEPAD"), rawget(_G, "ITEM_PREVIEW_LIST_HELPER_GAMEPAD")
        local off = type(preview) == "table" and GSL.SafeCall("TablePreviewOff", preview.SetInteractionCameraPreviewEnabled, preview, false,
            FRAME_TARGET_CENTERED_FRAGMENT, FRAME_PLAYER_ON_SCENE_HIDDEN_FRAGMENT, GAMEPAD_NAV_QUADRANT_2_3_FURNITURE_ITEM_PREVIEW_OPTIONS_FRAGMENT)
        if type(helper) == "table" and type(helper.ClearPreviewData) == "function" then
            GSL.SafeCall("TablePreviewLetGo", helper.ClearPreviewData, helper)
        end
        if why == "Back" or why == "a step of the way in failed" then
            GSL.SafeCall("TablePreviewBack", self.BackFromTraderPreview, self, row)
        end
        GSL.Log("table: preview at the trader: off, %s; the game's preview %s; %s", why, off and "switched off" or "not switched off", Table.TraderState())
        return true
    end

    ---Back from the preview at a trader: the table in sight again, active, the cursor on its row.
    ---@param row table the row the preview was of
    function Screen:BackFromTraderPreview(row)
        local background = rawget(_G, "GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT")
        if background then
            SCENE_MANAGER:AddFragment(background)
        end
        self.control:SetHidden(false)
        local active = GSL.SafeCall("TableActivate", self.Activate, self)
        if not active and not self.rescued then
            self.rescued = self.traderRescueKeybinds
            KEYBIND_STRIP:AddKeybindButtonGroup(self.rescued)
        end
        pcall(ZO_ScrollList_SelectDataAndScrollIntoView, self.list, row, nil, true)
        GSL.SafeCall("TableTooltip", self.UpdateTooltip, self)
        self:UpdateKeybinds()
    end

    ---A heading of the Scans' two tables comes into sight (gsl-scansview): its words across the row, nothing else. A control
    ---of its own type's pool in the game (ZO_ScrollList_AddDataType), so no row's setting is left on it; each is set anyway.
    ---@param control any
    ---@param heading table { heading = true, name, text }
    function Screen:SetupHeading(control, heading)
        local cells = control.gslCells
        if not cells then
            cells = { icon = control:GetNamedChild("Icon"), name = control:GetNamedChild("Name") }
            for number = 1, TableUtils.MAX_COLUMNS do
                cells[number] = control:GetNamedChild("C" .. number)
            end
            control.gslCells = cells
        end
        local frame = control:GetNamedChild("Deal")
        if frame then
            frame:SetHidden(true)
        end
        cells.icon:SetHidden(true)
        cells.name:SetWidth(TableUtils.ROW_WIDTH - 64)
        cells.name:SetText(heading.text or heading.name or "")
        cells.name:SetColor(unpack(TableUtils.STRIP_DIM))
        for number = 1, TableUtils.MAX_COLUMNS do
            cells[number]:SetHidden(true)
        end
    end

    ---A row comes into sight.
    function Screen:SetupRow(control, entry)
        ZO_GamepadInteractiveSortFilterList.SetupRow(self, control, entry)
        local kind, ctx = self.kind, self.ctx
        local spec = kind and TableUtils.VIEW[kind]
        -- A row of the Market that is a really good deal is framed in gold, as a deal is among a
        -- trader's own results (DealsUtils.GoldFrame; the user, 2026-12-06, about 21:25: "it should be
        -- a highlighted row (with a gold border on that row's item)"). Drawn or cleared on every setup,
        -- before anything can return, since the list reuses its row controls: a control that framed
        -- one row keeps no frame for the next. The frame is the row template's (Deal), its gold set once.
        local frame = control.gslFrame
        if frame == nil then
            frame = control:GetNamedChild("Deal") or false
            if frame and type(frame.SetEdgeColor) == "function" then
                frame:SetEdgeColor(GSL.DealsUtils.DEAL_COLOR[1], GSL.DealsUtils.DEAL_COLOR[2], GSL.DealsUtils.DEAL_COLOR[3], 1)
            end
            control.gslFrame = frame
        end
        if frame then
            frame:SetHidden(not (kind == "trade" and spec and ctx and type(entry.row) == "table" and GSL.DealsUtils.GoldFrame(entry.row)))
        end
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
        -- (A row marked to buy later has the shortlist's mark before its name: ShortlistActions.)
        local shortlist = GSL.Shortlist
        cells.name:SetText(shortlist and shortlist.RowName(kind, entry) or entry.name)
        -- A scan's row: its name in the colour of its whole scan's age (TableUtils.SCAN_TONES, made once a row: entry.tone;
        -- gsl-scansview); white for a scan of today, as any row's name of the first quality.
        local nameTint = kind == "scans" and entry.tone and TableUtils.SCAN_TONES[entry.tone] or nil
        if nameTint == "warn" then
            cells.name:SetColor(unpack(TableUtils.WARN_COLOR))
        elseif nameTint then
            cells.name:SetColor(AccentColor(nameTint))
        else
            cells.name:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, entry.quality))
        end
        for number = 1, TableUtils.MAX_COLUMNS do
            local label, column = cells[number], spec.columns[number]
            label:SetHidden(column == nil)
            if column then
                label:SetWidth(column.width)
                label:SetText(TableUtils.Cell(kind, entry, number, ctx))
                -- (The colour of the cell as a whole: TableUtils.CellTint, 2026-12-06, part E. A
                -- figure of its own colour inside the text carries that colour in its markup over it. A row of the small
                -- table Here: TableUtils.HereTint, its Scanned cell's age alone.)
                local tint = TableUtils.CellTint(column, entry.row, entry.v[number], ctx)
                if tint == "gold" then
                    label:SetColor(unpack(GSL.DealsUtils.DEAL_COLOR))
                elseif tint == "warn" then
                    label:SetColor(unpack(TableUtils.WARN_COLOR))
                elseif tint then
                    label:SetColor(AccentColor(tint))
                else
                    label:SetColor(ZO_SELECTED_TEXT:UnpackRGBA())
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
        if kind == "itemDepth" or kind == "guilds" then
            -- (gsl-views.) A price step is no item, nor is a guild: the row's own words beside it (Views.Depth's,
            -- Views.GuildsRead's), in the game's plain tooltip, as a trader's row of the Scans has them.
            GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(GAMEPAD_RIGHT_TOOLTIP, row.title or entry.name, row.words or "")
            return
        end
        -- The ledger's lines are in the item's tooltip where the Tooltips setting is on: the
        -- row's own words then leave them out.
        local bare = GSL.Fixed.tooltip == true     -- (gsl-close, 2026-12-07: the constant, on; the saved key through 0.40.0, read by nothing now)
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
            text = GSL.GoneUtils.RowWords(row, row.traderName or "a trader", GetTimeStamp())
        elseif TableUtils.TAB_OF[kind] == "trades" then
            -- (gsl-trades, card 3: the sale or purchase and the matching's figures, in words, under the item's own tooltip;
            -- round 2, E5: with the Fair Price now as the item's tooltip has it, the Market's index's alone, Tooltip.FairInHand.)
            local tipLink = LinkOf(entry)
            local fairNow = tipLink and GSL.Tooltip.FairInHand(GSL.Item.Whole(tipLink)) or nil
            text = GSL.Views.TradeWords(row.kind == "bought" and "bought" or "sold", row, GetTimeStamp(), fairNow)     -- (a flip's words are a sale's)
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
        self:PlaceBack()      -- (at a trader or not: set before this showing)
        -- The bar follows the price list's work a frame at a time while the table shows (FollowWork, RefreshBar).
        if not self.followWork then
            self.followWork = function()
                local ok = GSL.SafeCall("TableBarWork", self.FollowWork, self)
                if not ok then
                    EVENT_MANAGER:UnregisterForUpdate(BAR_FOLLOW)
                end
            end
        end
        EVENT_MANAGER:UnregisterForUpdate(BAR_FOLLOW)
        EVENT_MANAGER:RegisterForUpdate(BAR_FOLLOW, 0, self.followWork)
        -- Where the cursor lands on this showing, as the opening named it (Table.Open, OpenWith, OpenAtTrader): once.
        local landing = self.landing
        self.landing = nil
        -- Back from a preview: the rows are as they were left, and the cursor goes to its row.
        local back = self.away
        self.away = nil
        if not (back and self.kind and self.entries) then
            back = nil
            -- A view; or, opened on the item of a row of a trader's results, that item's listings.
            self.sold, self.item, self.listed, self.own = nil, nil, atTrader and atTrader.listed or nil, nil
            self:SetRowKeybinds(self.listed and self.itemKeybinds or self:RootKeybinds())
        end
        -- The list above the strip of buttons, in whole rows (FitList), on its own.
        GSL.SafeCall("TableFit", self.FitList, self)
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
            self.root, self.tabs, self.seek = nil, nil, nil
            -- (gsl-reopen) Come back to where he left: the cursor to the row left once the rows hold it (TakeRows), as
            -- the way back to a tab seeks it (ComeBack). `left` itself is the seek: nothing is made for it.
            if type(landing) == "table" then
                self.seek = landing
            end
            if options.guildId and not Store.Record(options.guildId) then
                options.guildId = nil
            end
            if options.traderId and not GSL.Scan.Record(options.traderId) then
                options.traderId = nil
            end
            self.searchText = false -- unlike any search: the words in the box are put into effect again
            self:ApplySearchText()
            GSL.Log("table showing: %s", GSL.MemText())
            -- (gsl-ux, 2026-12-08: the reading kept for the lookup's memory lines, LookupActions' MemMark; the first rows
            -- up and about 2 s after are read against it, TakeResult.)
            if GSL.Lookup and GSL.Lookup.MemMark then
                GSL.Lookup.MemMark("table showing", false, true)
                self.memRows = true
            end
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

    ---Where he left, for the next opening (gsl-reopen, Landed): the row under the cursor (under an item's page, the row it
    ---was opened from) into `left`; after an opening on an item, the tab before it put back instead.
    function Screen:Leave()
        local before, onItem = self.tabBefore, self.openedOnItem
        self.tabBefore, self.openedOnItem = nil, nil
        if onItem then
            if before then
                self.options.view = before
            end
            return
        end
        -- A trader's Listings opened from the Scans is a page of the Scans: the tab left is the Scans and the row that
        -- trader's, as Back from it goes (BackToScans). (The release gate of gsl-reopen, R1: the saved tab "listings" was
        -- read by the next opening as no tab left, the Market and "first opening".)
        local from = self.fromScans
        if from and self.options.view == "listings" then
            self.options.view = "scans"
            left.kind, left.key, left.trader, left.here = "scans", nil, from.traderId, from.here == true
            return
        end
        if self:Drilled() then
            local root = self.root
            left.kind, left.key, left.trader, left.here = root and root.kind or nil, root and root.key or nil, root and root.trader or nil, root ~= nil and root.here == true
            return
        end
        local kind, entry = self:Kind(), self:GetSelectedData()
        if entry == nil and self.seek == left then
            return      -- closed before the rows came: the row left before is still the one to come back to
        end
        local row = entry and entry.row
        left.kind, left.key = kind, entry and entry.key or nil
        left.trader = kind == "scans" and type(row) == "table" and row.guildId or nil
        left.here = entry ~= nil and entry.here == true
    end

    function Screen:OnHiding()
        -- A preview at a trader still up under a table that leaves (the trader closing by its
        -- own event): it goes first, its fragments with it.
        if self.previewing then
            GSL.SafeCall("TablePreviewTableLeft", self.EndPreviewAtTrader, self, "the table left under it")
        end
        -- Left for a preview (Preview was pressed this moment): the rows are held for the way back, below.
        -- (Never inside a trader: there is no Preview there.)
        local forPreview = self.away and not atTrader and GetGameTimeMilliseconds() - (self.awayMs or 0) <= AWAY_MS
        -- Left for good: where he left, kept for the next opening (gsl-reopen), before the list is made inactive (the
        -- game's OnHiding lets the cursor's row go) and on its own, so the letting go below runs whatever it does.
        if not forPreview then
            GSL.SafeCall("TableLeave", self.Leave, self)
        end
        GSL.SafeCall("TableDeactivate", function() ZO_GamepadInteractiveSortFilterList.OnHiding(self) end)
        -- The strip's slide stops with the table, and the next showing lays the strip out anew (gsl-trades round 2, A).
        if self.extras then
            GSL.SafeCall("TableStripHide", self.HideStrip, self)
        end
        -- And the bar no longer follows the price list's work (OnShowing).
        EVENT_MANAGER:UnregisterForUpdate(BAR_FOLLOW)
        self.working = nil
        -- A reading still under way is waited on by no screen: its share of a frame is the usual one again (QueryActions).
        if self.job then
            self.job.urgent = false
        end
        if self.rescued then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.rescued)
            self.rescued = nil
        end
        if forPreview then
            GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
            return
        end
        self.away = nil
        -- Left for good, not for a preview: the opening is over (DIAGNOSTIC, crash-0227: remove with the line).
        Query.marketOpenedMs, Query.marketPoolHighestMb = nil, nil
        GSL.SafeCall("TableHiding", function()
            Query.Cancel(self.job)
            Query.Cancel(self.quiet)
            Query.Cancel(self.countJob)
            self.job, self.quiet, self.countJob, self.unticked = nil, nil, nil, nil
            -- Rows and the search's item set are held only while the screen is open. (And what
            -- a scan under the table gave: its rows by their item, the scan's deals and its
            -- record, which for a scan not kept nothing else holds. Found in review, 2026-12-06.)
            self.result, self.entries, self.kind, self.ctx = nil, nil, nil, nil
            self.woven, self.tradeSpec = nil, nil
            self.root, self.tabs, self.seek = nil, nil, nil
            self.depthAsk, self.guildsAsk, self.guildsForm, self.guildsSort = nil, nil, nil, nil      -- (gsl-views: the pages by price and of his guilds are of one showing)
            self.tradesAsk, self.tradesSort = nil, nil      -- (gsl-trades: so is the Trades tab's reading and order; its ticks are saved)
            self.tradesHeld = nil       -- (and the matching kept for the showing)
            self.fromScans = nil
            self.allowed = nil
            self.searchWords = nil
            self.sold, self.item, self.listed, self.own = nil, nil, nil, nil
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

---The list of the trader's the table went up over where that was not its results (0.50.0): the Browse tab's own (its
---filters), with no search's results active, or the Sell tab's (the bag). The Browse tab: the scan on arrival puts the
---Market up before its search is made (James, 2026-12-07, of 0.49.0: "when I talked to a trader, it still performed the
---preliminary search while I was looking at the trader and not our market page."). The Sell tab: the Market from the
---item about to be listed (CardActions' OfSellItem). Both lists are inside the trader's own control, which the table
---puts out of sight whole (tradinghouse_gamepad.xml:18-22), and are made active and inactive the one plain way
---(ZO_GamepadTradingHouse_ItemList: its list and its buttons, tradinghouse_templates_gamepad.lua:203-211). The game
---keeps the one up as the screen's current list, and makes the Browse tab's inactive itself where a search's results
---come (ZO_GamepadTradingHouse:ActivateBrowseResults, tradinghouse_gamepad.lua:393-396).
---@param trader table
---@param results table
---@return table|nil list
---(gsl-ux2, 2026-12-08) And the Listings tab's (his own listings up for sale), as the Sell tab's: the Market from the
---listing under the cursor (CardActions' OfListingItem). Its list is a parametric list that follows the stick itself
---while active (tradinghouse_listings_gamepad.lua:22-39; the trader's screen follows it only in Sell mode,
---tradinghouse_gamepad.lua:370-380), so making it inactive is all it takes.
---@return string|nil tab "browse", "sell", "listings"
local function OwnList(trader, results)
    local list, mode = trader.currentListObject, type(trader.GetCurrentMode) == "function" and trader:GetCurrentMode() or nil
    local browse, sell, listings = rawget(_G, "ZO_TRADING_HOUSE_MODE_BROWSE"), rawget(_G, "ZO_TRADING_HOUSE_MODE_SELL"), rawget(_G, "ZO_TRADING_HOUSE_MODE_LISTINGS")
    if type(list) ~= "table" or type(list.Activate) ~= "function" or type(list.Deactivate) ~= "function" or list == results then
        return nil, nil
    end
    if mode == nil or trader.lockedForInput or results:IsActive() == true then
        return nil, nil
    end
    if mode == browse then
        return list, "browse"
    elseif mode == sell then
        return list, "sell"
    elseif listings ~= nil and mode == listings then
        return list, "listings"
    end
    return nil, nil
end

---The trader's own list made active again as the table gives its screen back: its results, where they are what the
---game itself would have active by now (the table went up over them, or a search's results came under it, which the
---game answers with ActivateBrowseResults: the Browse tab's list inactive, the results active); else the Browse tab's
---or the Sell tab's list the table went up over, as it was (no results came, or the search is still out: its answer then makes the
---results active the game's own way, the table being off). Results came where the game went to make them active
---(Deals.ResultsCame), not by the search's state now: a scan's next page may be out as the table leaves.
---Over the Sell tab the trader's screen itself follows the stick for that tab's list (the list takes no directional
---input of its own, tradinghouse_sell_gamepad.lua:122; ZO_GamepadTradingHouse:SetCurrentListObject registers the
---screen with DIRECTIONAL_INPUT in Sell mode, tradinghouse_gamepad.lua:370-380, and its UpdateDirectionalInput moves
---the list and, at its top, enters the header and puts the text search's buttons on the strip, :324-339, :245-259).
---Making the list inactive ends none of that, and the game asks every object registered whether or not its control is
---in sight (zo_directionalinput.lua:166-169): so the screen stops listening as the table goes up over the Sell tab and
---listens again as the list is given back (the gate review of 0.50.0, R1).
---@param state table the going up's
---@param results table
---@param trader table|nil the trader's screen
---@return string what was given back, for the log
local function GiveListBack(state, results, trader)
    if state.own and GSL.Deals.ResultsCame() then
        state.own, state.tab = nil, "results"       -- (for good: the trader's screen is on its results from here, whatever page is asked for next)
    end
    if state.own then
        state.own:Activate()
        if state.tab == "browse" then
            return "its Browse tab's list active again, no results having come under the table"
        end
        if state.stick then
            state.stick = nil
            if trader and trader.control and trader:GetCurrentMode() == rawget(_G, "ZO_TRADING_HOUSE_MODE_SELL") and not DIRECTIONAL_INPUT:IsListening(trader) then
                DIRECTIONAL_INPUT:Activate(trader, trader.control)
            end
        end
        -- The tooltip of the item under the cursor, taken down as the table went up (tradinghouse_sell_gamepad.lua:29-37;
        -- the Listings tab's, tradinghouse_listings_gamepad.lua:49-55).
        if type(state.own.UpdateItemSelectedTooltip) == "function" and type(state.own.itemList) == "table" then
            state.own:UpdateItemSelectedTooltip(state.own.itemList:GetTargetData())
        end
        return state.tab == "listings" and "its Listings tab's list active again" or "its Sell tab's list active again"
    end
    if not results:IsActive() then
        results:Activate()
    end
    return "its results active again"
end

---Give the trader's screen back as it was before the table went up in its scene. Once per going up.
LeaveTrader = function()
    local state = atTrader
    if not state then
        return
    end
    atTrader = nil
    if state.aside then
        keepWords = true        -- (gsl-ux, Y1: standing aside is no closing; put up again by the way back in this visit, the Market has its words)
        -- It stood aside for a search at the trader's own screen (Table.StepAside): the trader's
        -- pieces, its lock and its results were given back then, whole, and have been the
        -- trader's own since. Nothing is given back twice.
        -- But the table's own control comes back in sight before its fragment hides with the
        -- scene: standing aside put it out of sight with the fragment left in the scene, and a
        -- fragment's fade begun on a control put out of sight does not end on the console (as
        -- with the trader's pieces below). The fragment then stayed hiding and could not be shown
        -- again: the user, 2026-12-06, on 0.33.8, after the game's preview from a Search Trader:
        -- "the market rendering is just totally blank. I still see the tooltips on the right side".
        if screen and screen.control then
            screen.control:SetHidden(false)
        end
        GSL.Log("table: off the trader's screen, from standing aside for a search: the trader's screen was its own already, the table's control back in sight for its fragment's hiding; %s; %s", Table.TraderState(), GSL.MemText())
        GSL.SafeCall("TableHeld", GSL.Finder.LogHeld)
        return
    end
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
        restored = GiveListBack(state, results, trader)
        -- The cursor on the row it was on, where the list still holds that row (a page turned since holds others).
        local cursor = state.cursor
        local held = cursor and type(results.searchResultItemDataList) == "table" and results.searchResultItemDataList[cursor.slotIndex] == cursor
        if held and results.list then
            local NO_CALLBACK, ANIMATE_INSTANTLY = nil, true
            pcall(ZO_ScrollList_SelectDataAndScrollIntoView, results.list, cursor, NO_CALLBACK, ANIMATE_INSTANTLY)
        end
        restored = restored .. (held and ", the cursor on its row" or "")
        -- A search made under the table is still out (the scan on arrival's, Back before its answer): the trader's
        -- screen takes the lock now that it did not take while the table was up (Deals.SetAway), as after its own
        -- Search press (ZO_GamepadTradingHouse:OnSearchRequested, tradinghouse_gamepad.lua:588-590), and gives it back
        -- itself on the answer (:596-611). Unlocked, its tabs were live with the search out: a step to the Sell tab,
        -- and the answer made the Browse tab's results active out of sight (ActivateBrowseResults, :393-396), the Sell
        -- tab left without input (the gate review of 0.50.0, R2).
        -- Out, not merely waiting by its state: a search the trader refused or let time out leaves the state at
        -- waiting with no answer to come (ZO_TradingHouseSearch:OnResponseReceived, tradinghouse_shared.lua:250-265,
        -- and :245-248), and a lock taken for it would never be given back (round 2 of that review, RC1). One is out
        -- while it waits for its cooldown to be sent (waitingToSearch, :467-487: sent or cancelled, either unlocks) or
        -- for its answer, not timed out (:557-579).
        local search = rawget(_G, "TRADING_HOUSE_SEARCH")
        local out = type(search) == "table" and search:GetSearchState() == TRADING_HOUSE_SEARCH_STATE_WAITING
            and (search.waitingToSearch == true or (search:IsAwaitingResponse() and not search.awaitingResponseTimedOut))
        if state.own and state.tab == "browse" and out and not trader.lockedForInput and type(trader.LockForInput) == "function" then
            trader:LockForInput()
            restored = restored .. "; a search made under the table is still out: the trader's screen takes its lock for it, as after its own Search"
        end
    end
    GSL.Log("table: off the trader's screen: %d of %d of its pieces back in sight; %s; %s; %s", back, #state.hid, restored, Table.TraderState(), GSL.MemText())
    -- And a count of what the add-on holds as it goes (0.31.2, FinderActions): against the one after the scan's settling.
    GSL.SafeCall("TableHeld", GSL.Finder.LogHeld)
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
                GSL.SafeCall("TableTraderClosedLeave", Table.CloseAtTrader)
            end
            keepWords = false       -- the visit is over: words of a table that stood aside in it are not the next trader's (gsl-ux, Y1)
        end))
    end

    screen = created
    -- A scan under the table: its progress on the bar under the header; ended, the market is read anew.
    GSL.Scan.Listen(GSL.Guard("TableScan", function(event, data)
        if not (screen and screen:IsShowing()) then
            return
        end
        if screen:Kind() == "scans" and event == "page" and screen:RefreshLiveRow() then
            -- (A page puts right the scan under way's row alone, its words and its tooltip: livescan review S1, the whole
            -- Scans read again at every page cost a frame +58% with 74 traders kept.)
            return
        end
        if screen:Kind() == "scans" and (event == "begun" or event == "page" or event == "scanned") then
            -- (gsl-livescan, 2026-12-07.) The Scans on show follow the scan: its row first, what went so far page by page
            -- in its words; ended, the scan kept and its comparison. Read again with the cursor kept on its trader (SeekRow)
            -- as the scan begins and ends (and at a page where the row is not in hand yet).
            -- James: "By clicking on it, we might be able to see the inferred sales as they come in."
            if event == "scanned" then
                screen:Stale()
            end
            local entry = screen:GetSelectedData()
            local row = entry and entry.row
            -- (Its row in the table it is in, Here or below: SeekRow's `here`; gsl-scansview review R1.)
            screen.seek = type(row) == "table" and row.guildId and { kind = "scans", trader = row.guildId, here = entry.here == true } or nil
            screen.keepFocus = not screen:IsPanelFocused()
            screen:Read()
            return
        end
        if event == "page" then
            -- The bar alone (nothing under the strip says how far: gsl-tidy; through 0.46.0 a page's line under the title
            -- did, the Market's none from 0.31.1): the row's tooltip is left as the player has it (the trader's results do
            -- not touch it while the table is up: DealsActions). A page with deals on it: they are taken in among the
            -- Market's rows.
            if data and (data.deals or 0) > 0 and screen:Kind() == "trade" then
                screen:Weave()
            else
                GSL.SafeCall("TableBar", screen.RefreshBar, screen)
            end
        elseif event == "scanned" then
            -- (Looking at one item, or at the Scans: the Market kept under it is of the scans as they were, and is read anew
            -- under its rows on the way back: Screen:Stale, ComeBack. Through 0.37.3 the kept rows were let go here.)
            screen:Stale()
            if screen:Kind() == "trade" then
                screen.keepFocus = not screen:IsPanelFocused()
                screen:ReadQuietly()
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

---The words in the search box as an opening begins (gsl-ux, Y1): an opening is given its words, none or an item's
---name (Table.OpenWith), and what an earlier opening left in the box is not this one's. The owner, 2026-12-07: "If I'm
---looking at sales and stuff like that, I feel like it was a little bit weird: some settings were persisted in cases
---where it didn't really make sense." His log, 2026-12-07 01:28: the word "nowhere" typed at a menu opening cut the
---Market a scan put up at a trader minutes later to 1 of 14,738 items, and he cleared it by hand. The game's own trader
---clears its whole search as the trader closes (ingame/tradinghouse/gamepad/tradinghouse_gamepad.lua:502-510 and
---tradinghouse_shared.lua:229-234). His rules of 2026-12-05 and 2026-12-06 ("every time I open the deals or the market
---... the filters are not persisted"; "have it open with whatever filters you had last"; "When opening the market at a
---trader, show the same filters that were previously selected") stand for the ticks, the categories, Seen and the
---column orders, all saved and all kept; through 0.37.3 they were read to cover the word in the box too, which was
---kept from opening to opening within a UI load. That reading is superseded by the router's call on his words of
---2026-12-07 above (told to him; overruled in a word). Set as the opening begins and not as the Market hides: a
---hiding that is no closing (left for a preview and come back to, standing aside for a search at a trader) keeps the
---words, and the Market opened on an item reads the box after its showing to tell whether the player changed it
---(LookupActions, Restore). Only where the text differs, as Clear Filters sets it.
---@param text string
local function SetWords(text)
    local edit = screen and screen.searchEdit
    if edit and (edit:GetText() or "") ~= text then
        edit:SetText(text)
    end
end

---Which tab an opening shows and where its cursor goes (gsl-reopen; James, 2026-12-08 about 22:35: "When we reopen the
---market at any time, really, except for when we're directly looking up an item, it should open to the same page that it
---was at previously."): on an item, the Market on it, a detour Screen:Leave undoes; a tab named, that tab; else the tab
---left (the saved `options.view`) with the cursor sought on the row left. No opening lights the search box. One line.
---@param options table the screen's options, `view` set to the tab this opening shows
---@param why string "restored", "first opening", "named by the opener", "lookup" or "an item's listings"
---@param before string|nil the tab before this opening (put back after an opening on an item)
---@return table|string landing where the cursor goes as the rows come: `left` (the row left), or "row"
local function Landed(options, why, before)
    local onItem = why == "lookup" or why == "an item's listings"
    screen.openedOnItem = onItem or nil
    screen.tabBefore = onItem and before or nil
    local landing, said = "row", why
    if why == "restored" then
        if left.kind and (left.key ~= nil or left.trader ~= nil) then
            landing, said = left, "restored (the tab left; the cursor to the row left where it is still there)"
        else
            said = "restored (the tab left; no row left this session: the cursor where the rows put it)"
        end
    elseif onItem then
        said = GSL.Fmt("%s (on the item; the tab left, %s, stays the one a next opening shows)", why, TAB_NAMES[before] or "none yet")
    elseif why == "first opening" then
        said = "first opening (no tab left yet)"
    end
    GSL.Log("table: opened on %s: %s", TAB_NAMES[options.view] or tostring(options.view), said)
    return landing
end

---Open the wide screen in its own scene: the one way in for Table.Open and Table.OpenWith.
---@param fromMenu boolean|nil opened from a menu: Back returns to that menu
---@param view string|nil as Table.Open's
---@param words string|nil the words the Market opens with, on an item (Table.OpenWith); nil: none, a plain opening
---@return boolean opened
local function OpenScene(fromMenu, view, words)
    if not EnsureScreen() then
        return false
    end
    if Table.IsShowing() then
        return true
    end
    screen.away = nil       -- opened, not come back to from a preview: read afresh
    keepWords = false
    SetWords(words or "")
    screen.options = SavedOptions()
    local options = screen.options
    -- The tab is Landed's rule (below): the opener's where it names one; else the tab left (`options.view` as saved).
    local before = options.view
    if view == "deals" or view == "market" or view == "listings" or view == "scans" or view == "trade" or view == "trades" then
        options.view = view
    elseif OldViews() and (BrowseUtils.IsScanView(options.view) or options.view == "scans" or options.view == "trade" or options.view == "trades") then
        options.view = "items"
    end
    -- The three views the one table took the place of open as it, with the ticks as they were
    -- left (the user, 2026-12-05: "every time I open the deals or the market ... the filters
    -- are not persisted ... the fast sellers one is always unchecked when I open it up": through
    -- 0.25.0 the Deals entry set the kinds to Deals alone and the others cleared them). The
    -- Deals entry ticks Deals in where it is not; everything else stands.
    if not OldViews() and TableUtils.OLD_VIEW[options.view] then
        if view == "deals" and GSL.FinderUtils.TickOf(options.kinds, "deal") ~= "in" then
            -- (A kind has no tick out from 0.32.0: through 0.31.0 a "Not Deals" was dropped here first.)
            local kinds = { "deal" }
            for _, tick in ipairs(options.kinds or {}) do
                kinds[#kinds + 1] = tick
            end
            options.kinds = kinds
            GSL.FinderUtils.Normalize(options)
        end
        options.view = "trade"
    end
    if not OldViews() and not TableUtils.NEW_VIEW[options.view] then
        options.view = "trade"      -- a view saved from before the Market and the scans were the two, or none yet
    end
    local why = words and "lookup" or view and "named by the opener" or (not OldViews() and TableUtils.NEW_VIEW[before]) and "restored" or "first opening"
    screen.landing = Landed(options, why, before)
    -- DIAGNOSTIC (crash-0227), to remove once the cause is settled: a Market opening outside a
    -- trader begins here, for the line written as the UI goes (QueryActions, Query.marketOpenedMs;
    -- the user, 2026-12-07: "it looks like it crashed when I tried to open the market from the
    -- tooltip of the item. Hopefully that's in the logs too, but I don't know.").
    Query.marketOpenedMs, Query.marketPoolHighestMb = GetGameTimeMilliseconds(), nil
    if fromMenu then
        SCENE_MANAGER:Push(Table.SCENE_NAME)
    else
        SCENE_MANAGER:Show(Table.SCENE_NAME)
    end
    return true
end

---Open the wide screen, with no item in hand: the cursor on the Market's search box, the box empty (gsl-ux, U1 and Y1).
---@param fromMenu boolean|nil opened from a menu: Back returns to that menu
---@param view string|nil "deals", "market", "listings" or "scans": on that view of the trader scans; nil: on what sold, the view last shown of it
---@return boolean opened false where the screen could not be made (Table.GetCreationError says why)
function Table.Open(fromMenu, view)
    return OpenScene(fromMenu, view, nil)
end

---Open the Market in its own scene, pushed, with words in its search box (LookupActions: an
---item's name, from one of the game's own screens). The one way in (OpenScene), the box set as it begins;
---the cursor goes to the rows, where the item's row is sought (LookupActions, Seek).
---@param text string
---@return boolean opened false where the screen could not be made or is up already
---@return string|nil before the words the box held
function Table.OpenWith(text)
    if not EnsureScreen() or Table.IsShowing() or not screen.searchEdit then
        return false, nil
    end
    local before = screen.searchEdit:GetText() or ""
    if not OpenScene(true, "trade", tostring(text or "")) then
        SetWords(before)
        return false, nil
    end
    return true, before
end

---The rows read anew from the scans as they now are, the rows in hand left on show meanwhile:
---a listing among them was bought, or found gone, at the trader's own screen (HandoffActions).
---The reading a scan's end under the table already has (ReadQuietly), no second path.
---@return boolean begun
function Table.Reread()
    if not (screen and screen:IsShowing()) then
        return false
    end
    screen:Stale()      -- (what is kept for a way back is read anew under its rows when come back to: ComeBack)
    screen.keepFocus = not screen:IsPanelFocused()
    screen:ReadQuietly()
    return true
end

---@return boolean the wide screen is up, in its own scene or inside a guild trader's
function Table.IsShowing()
    return screen ~= nil and (SCENE_MANAGER:IsShowing(Table.SCENE_NAME) or atTrader ~= nil)
end

---The store's one-second look, with groups marked (MarketStore's Tick, P3): where the Market is on screen with its rows in
---hand, their round starts now and the Market is read again under them as it ends (Screen:WorkStore).
---@return boolean the Market on screen took it (its round under way, or its own reading still running)
function Table.WorkStoreShown()
    if not (screen and Table.IsShowing() and screen:IsShowing() and screen:Kind() == "trade") then
        return false
    end
    if not (screen.job or screen.quiet) then
        screen:WorkStore()
    end
    return (screen.job or screen.quiet) ~= nil
end

---@return boolean the table is up inside a guild trader's scene
-- The trader's tabs the Market goes up over for looking only: his bag (Sell) and his own listings (Listings). Over them
-- no Buy is offered and the trader is not searched (BuyActions, HandoffActions): a search would bring results up under
-- another tab (gsl-ux2: the Listings tab's join the Sell tab's of 0.50.0).
Table.LOOKING_TABS = { sell = "Sell", listings = "Listings" }

function Table.IsOverTrader()
    return atTrader ~= nil
end

---@return string|nil what of the trader's the table is over: "results", "browse" (its Browse tab, no results come yet),
---"sell" (its Sell tab), "listings" (its Listings tab: gsl-ux2): over either nothing searches the trader or buys from it
---(Table.LOOKING_TABS); nil where it is not over a trader
function Table.OverTab()
    return atTrader and atTrader.tab or nil
end

---Show the table inside the guild trader's scene that is on show, the trader left open under it.
---@param listed table|nil the item whose listings over every scan it opens on: { key, quality, name }; nil: the Market
---@return boolean opened
---@return string|nil why not
function Table.OpenAtTrader(listed)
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
    -- From the trader's results with the cursor in them, or (0.50.0) from the Browse tab before a search's results
    -- are up or from the Sell tab, the cursor in its list (OwnList): that is what is given back after (GiveListBack).
    if not (scene:IsShowing() and SCENE_MANAGER:GetCurrentScene() == scene) then
        return false, "the trader's screen is not the one on show"
    end
    local own, tab = nil, "results"
    if not (results.control and not results.control:IsHidden() and results:IsActive() == true) then
        own, tab = OwnList(trader, results)
        if not own then
            return false, "the trader's results are not up, nor its Browse tab with no search out, nor its Sell or Listings tab"
        end
    end
    local state = { listed = listed, cursor = results:GetSelectedData(), hid = {}, header = false, own = own, tab = tab }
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
        if own then
            own:Deactivate()
            -- The Sell and Listings tabs draw their item's tooltip beside their list, outside the pieces put out of sight below
            -- (tradinghouse_sell_gamepad.lua:29-37, tradinghouse_listings_gamepad.lua:49-55: the left tooltip).
            if Table.LOOKING_TABS[tab] then
                GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
            end
            if tab == "sell" then
                -- And the trader's screen stops following the stick for that list (GiveListBack's note).
                if DIRECTIONAL_INPUT:IsListening(trader) then
                    DIRECTIONAL_INPUT:Deactivate(trader)
                    state.stick = true
                end
            end
        else
            results:Deactivate()
        end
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
        -- The Market as it was left: its ticks, its categories, when seen and its order, also over a scan
        -- (0.31.0; TableUtils, where DealsOnly was). Through 0.37.3 the word typed was among them: it is of one
        -- opening now (gsl-ux, Y1; SetWords has the owner's words and what they supersede), so the box begins
        -- empty here too. But for one opening that is the same Market again: the way back from a search at the
        -- trader's own screen, after the table left with the trader's scene while it stood aside (the game's
        -- preview of a listing hides that scene; HandoffActions puts the Market up again and seeks the row left).
        -- Its words are kept, so the row sought is among the rows; never under a scan, which puts up its own.
        local sameMarket = keepWords and listed == nil and not GSL.Scan.IsScanning()
        keepWords = false
        if not sameMarket then
            SetWords("")
        end
        -- The tab left, or the Market on the item it was opened on (Landed's rule, as every opening's).
        screen.options = SavedOptions()
        local options = screen.options
        local before = options.view
        if OldViews() then
            options.view = "deals"
        elseif listed or not TableUtils.NEW_VIEW[before] then
            options.view = "trade"
        end
        screen.landing = Landed(options, listed and "an item's listings" or (not OldViews() and TableUtils.NEW_VIEW[before]) and "restored" or "first opening", before)
        GSL.Count("tableAtTrader")
        GSL.Log("table: into the trader's scene, on %s, over %s; a scan under it: %s; %d of the trader's pieces out of sight, its tabs %s; before: %s; %s", listed and tostring(listed.key) or "the Market",
            tab == "browse" and "its Browse tab, no search's results up" or tab == "sell" and "its Sell tab" or tab == "listings" and "its Listings tab" or "its results", tostring(GSL.Scan.RunText()), #state.hid, state.header and "off the strip" or "left as they were", before, GSL.MemText())
        local background = rawget(_G, "GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT")
        if background then
            SCENE_MANAGER:AddFragment(background)
        end
        SCENE_MANAGER:AddFragment(screen.listFragment)
        -- Up means in sight, whatever left the control otherwise (see the fragment's own
        -- callback, above): put in sight here, and what was found written, so one export of the
        -- log shows which it was should the Market ever come up blank again.
        local control, fragment = screen.control, screen.listFragment
        local wasHidden = control:IsHidden()
        if wasHidden then
            control:SetHidden(false)
            GSL.Count("tableUpOutOfSight")
        end
        GSL.Log("table: up at the trader: its control %s, alpha %s; its fragment's state %s", wasHidden and "was OUT OF SIGHT with its fragment added, and is put in sight" or "in sight",
            tostring(type(control.GetAlpha) == "function" and control:GetAlpha() or "not read"), tostring(type(fragment.GetState) == "function" and fragment:GetState() or "not read"))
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
        -- (Release (b): no index is held, so the trader-exit safeguard that let it go at 88 MB, and the visit it measured
        -- from here, are gone: the store is saved data, read where it lies.)
        -- The scene hiding under a preview at the trader: the preview is switched off first, as
        -- the game's own trader preview switches off as its scene goes (tradinghouse_
        -- browseresults_gamepad.lua:509), then the table leaves as ever.
        if newState == SCENE_HIDING and screen and screen.previewing then
            GSL.SafeCall("TablePreviewSceneHid", screen.EndPreviewAtTrader, screen, "the trader's scene hid under it")
        end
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

-- ---------------------------------------------------------------- aside, for a search at the trader's own screen
--
-- The handoff from a row of the Market to the trader's own listing of it (HandoffActions; the
-- user, 2026-12-06: "It searches the guild trader and shows me the guild trader listing so that
-- I can buy the item"): the trader's results have to be seen and used, and Back from them is to
-- return to the row. So the table steps aside as it does for the preview at a trader: its
-- control out of sight, its fragment left in the trader's scene, its rows held; and the
-- trader's own screen is given back whole meanwhile, as leaving gives it back. No scene is
-- shown for it either way. While aside, `atTrader.aside` is the row left (true where none).

---@return boolean the table stands aside inside a trader's scene
function Table.IsAside()
    return atTrader ~= nil and atTrader.aside ~= nil
end

---The table out of sight with its rows held, and the trader's own screen its own again.
---@return boolean aside
---@return string|nil why not
function Table.StepAside()
    local state = atTrader
    if not (screen and state) then
        return false, "the table is not up inside a trader's screen"
    end
    if state.aside ~= nil then
        return false, "it stands aside already"
    end
    if screen.previewing then
        return false, "a preview is up"
    end
    local trader, results, scene = TraderParts()
    if not (trader and results and scene and scene:IsShowing() and SCENE_MANAGER:GetCurrentScene() == scene) then
        return false, "the trader's screen is not the one on show"
    end
    state.aside = screen:GetSelectedData() or true
    -- The table's list inactive (its buttons off the strip) and out of sight, its fragment left in the scene.
    GSL.SafeCall("TableAsideDeactivate", screen.Deactivate, screen)
    if screen.rescued and GSL.SafeCall("TableAsideRescueOff", KEYBIND_STRIP.RemoveKeybindButtonGroup, KEYBIND_STRIP, screen.rescued) then
        screen.rescued = nil
    end
    GSL.SafeCall("TableAsideHide", screen.HideTableForTraderPreview, screen)
    -- The trader's own pieces, as leaving gives them back (LeaveTrader), each step on its own.
    local back = 0
    for _, part in ipairs(state.hid) do
        if not (part.fragment and part.fragment:IsHidden()) then
            part.control:SetHidden(false)
            back = back + 1
        end
    end
    local hid = #state.hid
    state.hid = {}
    GSL.Deals.SetAway(false)
    local tabBar = TabBar(trader)
    if state.header and tabBar and not tabBar.active then
        GSL.SafeCall("TableAsideTabs", ZO_GamepadGenericHeader_Activate, trader.header)
    end
    state.header = false
    GSL.SafeCall("TableAsideList", GiveListBack, state, results, trader)
    GSL.Count("tableAside")
    GSL.Log("table: aside for a search at the trader's own screen: its rows held, %d of %d of the trader's pieces back in sight; %s", back, hid, Table.TraderState())
    return true, nil
end

---Back from standing aside: the trader's pieces put away again as OpenAtTrader puts them, the
---table in sight and active, the cursor on the row it left.
---@return boolean back
---@return string|nil why not
function Table.StepBack()
    local state = atTrader
    if not (screen and state and state.aside ~= nil) then
        return false, "the table does not stand aside"
    end
    local trader, results, scene = TraderParts()
    if not (trader and results and scene and scene:IsShowing() and SCENE_MANAGER:GetCurrentScene() == scene) then
        return false, "the trader's screen is not the one on show"
    end
    local row = state.aside
    state.aside = nil
    local ok, err = pcall(function()
        -- The trader's results active the trader's own way first (after Back the cursor is with
        -- the Browse tab's filters: tradinghouse_gamepad.lua:393-406), then as OpenAtTrader has it.
        if not results:IsActive() and type(trader.ActivateBrowseResults) == "function" then
            trader:ActivateBrowseResults()
        end
        state.cursor = results:GetSelectedData()
        GSL.Deals.SetAway(true)
        results:Deactivate()
        local tabBar = TabBar(trader)
        if tabBar and tabBar.active and rawget(_G, "ZO_GamepadGenericHeader_Deactivate") and rawget(_G, "ZO_GamepadGenericHeader_Activate") then
            ZO_GamepadGenericHeader_Deactivate(trader.header)
            state.header = true
        end
        for _, piece in ipairs(TraderPieces()) do
            if piece.control and not piece.control:IsHidden() then
                piece.control:SetHidden(true)
                state.hid[#state.hid + 1] = { control = piece.control, fragment = type(piece.fragment) == "table" and piece.fragment or nil }
            end
        end
        screen:BackFromTraderPreview(type(row) == "table" and row or nil)
    end)
    if ok and screen:IsShowing() and not screen.control:IsHidden() then
        GSL.Log("table: back from standing aside, %s; %d of the trader's pieces out of sight again; %s", type(row) == "table" and "on the row it left" or "no row left",
            #state.hid, Table.TraderState())
        return true, nil
    end
    -- It did not come back: it leaves, and the trader's screen is given back as leaving gives it.
    GSL.Log("ERROR table: not back from standing aside: %s", tostring(ok and "the table is not in sight" or err))
    SCENE_MANAGER:RemoveFragment(screen.listFragment)
    if atTrader then
        GSL.SafeCall("TableLeaveTrader", LeaveTrader)
    end
    return false, tostring(ok and "the table is not in sight" or err)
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

---Back out of the table inside a trader's screen: the table is taken off it, and a scan turning
---pages under it is stopped at the page it has reached, what it read kept (0.32.0; the user,
---2026-12-06: "When our user goes back, it should automatically stop the scan on whatever page
---they're currently on, and it should remove the Stop Scan button"). Only a Back that leaves
---the table: one that returns to another page of it (from one item's listings or sales to the
---Market) stops nothing, and neither do the shoulders. Through 0.31.0 Back left the table and
---the scan ran on at the trader's own screen.
---The leaving comes first, and each of the two is called on its own: a failure in the stopping
---cannot keep the table up (an error on the console ends the call it is in, unseen), nor one in
---the leaving keep the scan running. Stopped once the table is off, the scan ends as one
---stopped at the trader's own results does: the page in hand is judged for its deals there, and
---the Market is not read anew under a table that is leaving.
---@return boolean closed false where the table was not up there
function Table.BackAtTrader()
    local left, closed = GSL.SafeCall("TableLeaveTrader", Table.CloseAtTrader)
    if left and not closed then
        return false        -- it was not up there: nothing was left, nothing is stopped
    end
    GSL.SafeCall("TableBackDropsArrival", GSL.Scan.DropArrival)
    GSL.SafeCall("TableBackStopsScan", function()
        if GSL.Scan.IsScanning() or (GSL.Scan.IsPaused and GSL.Scan.IsPaused()) then     -- (paused for a purchase too: gate S1)
            GSL.Count("tableBackStops")
            GSL.Log("table: Back out of the table at a trader: the scan under it is stopped where it stands")
            GSL.Scan.Stop()
        end
    end)
    return left and closed == true
end

---@return integer the rows the table has in hand (Finder.LogHeld)
function Table.RowsHeld()
    return screen and screen.entries and #screen.entries or 0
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

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("TableActions")
end
