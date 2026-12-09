-- GuildSalesLedgerBrowseActions.lua: the ledger screen.
--
-- A stock gamepad list screen (ZO_Gamepad_ParametricList_Screen): one list in quadrant 1, the
-- search box above it, the figures of the row the cursor is on in the tooltip on the right.
-- Six lists, one at a time. What sold, from the ledger:
--   items       one row per item sold: what sold, how often, for how much
--   sales       one row per sale, across all items
--   item sales  one row per sale of the item a row of any other list was opened on
-- Each is ordered by a figure the row starts with, cut to a stretch of days and to one guild or
-- all, and (the first two) to the names holding the words in the search box. A list shows its
-- best MAX_ROWS rows; the header says how many matched.
-- What is for sale, from the trader scans kept (FinderActions reads them):
--   deals       one row per listing that would leave gold, bought and sold on at the average:
--               cut to a category, a trader and a name, ordered by the gold, the return or the price
--   listings    one row per listing of the names searched for, cheapest first: every scanned
--               store searched at once, with no trader's cooldown
--   market      one row per item over every scan, for the items whose listings average a price
--               for one inside a band: how many are listed and at which traders, the scarce first
-- The view button moves within a group (items and sales; deals, listings and market); which
-- group the screen opens on is the opener's choice (Browse.Open).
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
local READING_SCANS_TEXT = "Reading the trader scans."
local NO_MATCH_TEXT = "No sale matches."
local NO_DEAL_MATCH_TEXT = "No deal matches."
local NO_ITEM_MATCH_TEXT = "No item matches."

local screen = nil
local creationError = nil
local options = nil

---What the screens are set to: one table for the wide screen and the narrow list, saved as it is.
---@return GuildSalesLedgerBrowseOptions
function Browse.Options()
    local saved = GSL.state.savedVars.browse
    if options == nil or saved ~= options then
        options = BrowseUtils.Normalize(saved)
        GSL.FinderUtils.Normalize(options)
        GSL.TableUtils.Normalize(options)
        GSL.state.savedVars.browse = options
    end
    return options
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
    self.options = Browse.Options()
    -- The buttons were made before the options were read: the root list's are the saved view's.
    self.keybindStripDescriptor = self:RootKeybinds()
    self.item = nil          -- the item whose sales are listed; nil on the root lists
    self.searchText = nil    -- the search in effect, its words joined
    self.searchWords = nil   -- the same, word by word
    self.scanAnchor = nil    -- the listing the scan views' cursor was last on
    self.allowed = nil       -- the items whose name holds every word; nil without a search
    self.job = nil           -- the reading under way
    self.progressText = ""
    self.result = nil        -- what the list shows: { kind = "items", totals, positions, sales }, { kind = "sales", rows, total }
                             -- or { kind = "scan", view, rows, summary, shown, matched }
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
            name = "View Sales",
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = Visible(function() return self:TargetItem() ~= nil end),
            callback = GSL.Guard("OpenItem", function() self:OpenItem() end),
        },
        SortButton(),
        PeriodButton(),
        GuildButton(),
        {
            name = Named(function() return "Show: " .. BrowseUtils.VIEW_LABELS[self.options.view] end),
            keybind = "UI_SHORTCUT_LEFT_STICK",
            callback = GSL.Guard("ToggleView", function() self:ToggleView() end),
        },
        KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
    }

    -- The two lists read from the trader scans. View Sales opens what the ledger holds of the row's item.
    self.scanKeybinds =
    {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "View Sales",
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = Visible(function() return self:TargetItem() ~= nil end),
            callback = GSL.Guard("OpenItem", function() self:OpenItem() end),
        },
        {
            name = Named(function()
                if self.options.view == "deals" then
                    return "Order: " .. GSL.FinderUtils.DEAL_SORT_LABELS[self.options.dealSort]
                elseif self.options.view == "market" then
                    return "Order: " .. GSL.FinderUtils.MARKET_SORT_LABELS[self.options.marketSort]
                end
                return "Order: " .. GSL.FinderUtils.LISTING_SORT_LABELS[self.options.listingSort]
            end),
            keybind = "UI_SHORTCUT_SECONDARY",
            callback = GSL.Guard("CycleScanSort", function() self:CycleScanSort() end),
        },
        {
            -- The deals' category, the market's price band; the listings have neither.
            name = Named(function()
                if self.options.view == "market" then
                    return GSL.FinderUtils.BAND_LABELS[self.options.band]
                end
                return self.options.category == "all" and "All Categories" or GSL.FinderUtils.CATEGORY_LABELS[self.options.category]
            end),
            keybind = "UI_SHORTCUT_TERTIARY",
            visible = Visible(function() return self.options.view ~= "listings" end),
            callback = GSL.Guard("CycleCut", function()
                if self.options.view == "market" then
                    self:CycleBand()
                else
                    self:CycleCategory()
                end
            end),
        },
        {
            name = Named(function()
                return self.options.traderId and Shortened(GSL.Finder.TraderName(self.options.traderId), MAX_GUILD_LABEL) or "All Traders"
            end),
            keybind = "UI_SHORTCUT_RIGHT_STICK",
            callback = GSL.Guard("CycleTrader", function() self:CycleTrader() end),
        },
        {
            name = Named(function() return "Show: " .. BrowseUtils.VIEW_LABELS[self.options.view] end),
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

---@return table the buttons of the root list the options name
function Screen:RootKeybinds()
    if self.options and BrowseUtils.IsScanView(self.options.view) then
        return self.scanKeybinds
    end
    return self.rootKeybinds
end

---@return string "items", "sales", "deals", "listings" or "itemSales"
function Screen:Kind()
    if self.item then
        return "itemSales"
    end
    return self.options.view
end

---@return integer|nil the ledger's item of the row the cursor is on; a listing's where the ledger holds it
function Screen:TargetItem()
    local data = self.list:GetTargetData()
    if not data then
        return nil
    end
    local row = data.listing or data.market
    if row then
        -- Asked of the ledger once per row (the game is asked about the item: the cursor is on it).
        if row.ledgerItem == nil then
            row.ledgerItem = GSL.Finder.LedgerItem(row) or false
        end
        return row.ledgerItem or nil
    end
    return data.item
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
    local kind = self:Kind()
    if BrowseUtils.IsScanView(kind) then
        if self.job then
            return READING_SCANS_TEXT
        end
        -- An empty list of the scans also says where add-on memory keeps one from being made.
        local waiting = GSL.Scan.WaitText()
        local function With(text)
            return text .. (waiting and (" " .. waiting) or "")
        end
        local result = self.result
        if GSL.Finder.Summary(nil) == 0 then
            return With(GSL.FinderUtils.NO_SCANS_TEXT)
        end
        if kind == "deals" and result and result.kind == "scan" then
            if #result.rows == 0 then
                local summary = result.summary
                return With(GSL.FinderUtils.NoDealText(summary.scans, summary.listings, GSL.Deals.Threshold(), summary.tsc + summary.guild > 0))
            end
            return With(NO_DEAL_MATCH_TEXT)
        end
        if kind == "market" and result and result.kind == "scan" then
            if #result.rows == 0 then
                return With(GSL.FinderUtils.NoMarketText(self.options.band, result.summary.scans))
            end
            return With(NO_ITEM_MATCH_TEXT)
        end
        return With(GSL.FinderUtils.NO_LISTING_TEXT)
    end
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
        elseif result and result.kind == "scan" then
            local FinderUtils = GSL.FinderUtils
            local shown, matched = result.rows, result.summary.total
            if result.view == "deals" then
                -- The deals in hand hold every category, trader and order: no new reading.
                shown, matched = FinderUtils.ShowDeals(result.rows, options.category, options.traderId, self.searchWords, options.dealSort, BrowseUtils.MAX_ROWS)
            elseif result.view == "market" then
                -- Nor do the band's items, for a trader, a name or an order.
                shown, matched = FinderUtils.ShowMarket(result.rows, options.traderId, self.searchWords, options.marketSort, BrowseUtils.MAX_ROWS)
            end
            result.shown, result.matched = #shown, matched
            rows = #shown
            for index, row in ipairs(shown) do
                local label
                if result.view == "deals" then
                    label = FinderUtils.DealLabel(options.dealSort, row)
                elseif result.view == "market" then
                    label = FinderUtils.MarketLabel(options.marketSort, row)
                else
                    label = FinderUtils.ListingLabel(options.listingSort, row)
                end
                local entry = ZO_GamepadEntryData:New(label, NO_ICON)
                -- A row of the market is an item over every scan, a row of the other two one listing.
                if result.view == "market" then
                    entry.market = row
                else
                    entry.listing = row
                end
                entry.itemName = row.name
                entry:SetFontScaleOnSelection(false)
                entry:SetNameColors(entry:GetColorsBasedOnQuality(row.quality))
                list:AddEntry(ROW_TEMPLATE, entry)
                if row == self.scanAnchor then
                    selectIndex = index
                end
            end
        end
        if rows == 0 then
            -- Only an empty list shows the text, and working it out asks about the guilds' scans.
            list:SetNoItemText(self:EmptyText())
        end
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
    if kind == "deals" then
        self.job = GSL.Finder.Deals(GSL.Deals.Rule(), onProgress, GSL.Guard("DealsRead", function(rows, summary)
            self.job = nil
            self.result = { kind = "scan", view = "deals", rows = rows, summary = summary }
            self:BuildList()
        end))
    elseif kind == "market" then
        local range = GSL.FinderUtils.BAND_RANGES[options.band]
        self.job = GSL.Finder.Market({ lo = range[1], hi = range[2] }, onProgress, GSL.Guard("MarketRead", function(rows, summary)
            self.job = nil
            self.result = { kind = "scan", view = "market", rows = rows, summary = summary }
            self:BuildList()
        end))
    elseif kind == "listings" then
        local spec = { traderId = options.traderId, words = self.searchWords, sort = options.listingSort, limit = BrowseUtils.MAX_ROWS }
        self.job = GSL.Finder.Listings(spec, onProgress, GSL.Guard("ListingsRead", function(rows, summary)
            self.job = nil
            self.result = { kind = "scan", view = "listings", rows = rows, summary = summary }
            self:BuildList()
        end))
    elseif kind == "items" then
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
    self.searchWords = words
    self.allowed = nil
    if words then
        self.allowed = QueryUtils.MatchingItems(Store.Items(), words)
    end
    return true
end

---@return boolean the deals a reading found are in hand: another cut or order of them needs no reading
function Screen:HasDeals()
    return self.job == nil and self.result ~= nil and self.result.kind == "scan" and self.result.view == "deals" and self:Kind() == "deals"
end

---@return boolean the items of the market's band are in hand: a trader, a name or an order of them needs no reading
function Screen:HasMarket()
    return self.job == nil and self.result ~= nil and self.result.kind == "scan" and self.result.view == "market" and self:Kind() == "market"
end

function Screen:OnSearchTextChanged()
    if not self:ApplySearchText() then
        return
    end
    self.rootResult = nil
    if not self.item and self:IsShowing() then
        if self:HasDeals() or self:HasMarket() then
            self:BuildList()
        else
            self:Read()
        end
    end
end

---Open the sales of the item the cursor is on.
function Screen:OpenItem()
    local item = self:TargetItem()
    if not item or self.item then
        return
    end
    local data = self.list:GetTargetData()
    if data and (data.listing or data.market) then
        self.scanAnchor = data.listing or data.market
    else
        self.rootAnchor = item
    end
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
    self:SetListKeybinds(self:RootKeybinds())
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

---The root list kept for the way back is of another period or guild now, unless it is a list of
---the trader scans, which have neither.
function Screen:DropRootSales()
    if self.rootResult and self.rootResult.kind ~= "scan" then
        self.rootResult = nil
    end
end

function Screen:CyclePeriod()
    self.options.days = BrowseUtils.Next(BrowseUtils.DAYS, self.options.days)
    self:DropRootSales()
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
    self:DropRootSales()
    self:Read()
end

function Screen:ToggleView()
    if self.item then
        return
    end
    self.options.view = BrowseUtils.OtherView(self.options.view)
    self:Read()
end

function Screen:CycleScanSort()
    local options, FinderUtils = self.options, GSL.FinderUtils
    if options.view == "deals" then
        options.dealSort = BrowseUtils.Next(FinderUtils.DEAL_SORTS, options.dealSort)
        if self:HasDeals() then
            self:BuildList()
        else
            self:RefreshHeader()
            self:RefreshKeybinds()
        end
        return
    end
    if options.view == "market" then
        options.marketSort = BrowseUtils.Next(FinderUtils.MARKET_SORTS, options.marketSort)
        if self:HasMarket() then
            self:BuildList()
        else
            self:RefreshHeader()
            self:RefreshKeybinds()
        end
        return
    end
    options.listingSort = BrowseUtils.Next(FinderUtils.LISTING_SORTS, options.listingSort)
    self:Read()
end

---The market's next price band: other items, so a reading.
function Screen:CycleBand()
    self.options.band = BrowseUtils.Next(GSL.FinderUtils.BANDS, self.options.band)
    self.options.bands = { self.options.band }      -- the wide screen's ticks follow
    self.scanAnchor = nil
    self:Read()
end

---The next category that holds a deal.
function Screen:CycleCategory()
    local options, FinderUtils = self.options, GSL.FinderUtils
    local counts = self:HasDeals() and FinderUtils.CategoryCounts(self.result.rows, options.traderId) or {}
    options.category = FinderUtils.NextCategory(FinderUtils.CATEGORIES, counts, options.category)
    if self:HasDeals() then
        self:BuildList()
    else
        self:RefreshHeader()
        self:RefreshKeybinds()
    end
end

function Screen:CycleTrader()
    self.options.traderId = BrowseUtils.NextGuild(GSL.Finder.TraderIds(), self.options.traderId)
    if self:HasDeals() or self:HasMarket() then
        self:BuildList()
    else
        self:Read()
    end
end

---The figures of the row the cursor is on, in the tooltip beside the list.
function Screen:RefreshTarget()
    local data = self.list:GetTargetData()
    local result = self.result
    if not (data and result and (data.item or data.listing or data.market)) then
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
        return
    end
    local now = GetTimeStamp()
    local text
    if data.market then
        text = GSL.Finder.MarketDetails(data.market)
    elseif data.listing then
        text = GSL.Finder.Details(data.listing, now)
    elseif data.sale then
        text = TooltipUtils.SaleDetails(data.sale, GuildName(data.sale[6]), now)
    else
        local tscAverage, tscWide = nil, nil
        local key = Store.Item(data.item)
        local link = key and StoreUtils.LinkOfKey(key)
        if link and GSL.Tooltip then
            -- (tscWide: a companion's piece's item-wide figure, said "(mismatch)": gsl-tsc, the review's S2.)
            tscAverage, tscWide = GSL.Tooltip.TscShown(link)     -- (gsl-close, 2026-12-07, the values audit's V4: the figure every line headed TSC shows, as Tooltip.TscAverage read it since flowmkt; the merge had left Tooltip.TscPrice here, the link's own quality first)
        end
        text = TooltipUtils.ItemDetails(result.totals, data.item, now, tscAverage, tscWide and TooltipUtils.MISMATCH or nil)
    end
    GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(GAMEPAD_RIGHT_TOOLTIP, data.itemName, text)
end

function Screen:RefreshHeader()
    local headerData, options, result = self.headerData, self.options, self.result
    local kind = self:Kind()
    if BrowseUtils.IsScanView(kind) then
        local FinderUtils, Finder = GSL.FinderUtils, GSL.Finder
        local scans, _listings, newest, oldest = Finder.Summary(options.traderId)
        if kind == "deals" then
            headerData.titleText = options.category == "all" and "Trader Deals" or ("Deals: " .. FinderUtils.CATEGORY_LABELS[options.category])
        elseif kind == "market" then
            headerData.titleText = "Market: " .. FinderUtils.BAND_LABELS[options.band]
        else
            headerData.titleText = "Trader Listings"
        end
        headerData.data1HeaderText = "Trader"
        headerData.data1Text = options.traderId and Finder.TraderName(options.traderId) or GSL.Fmt("All (%d)", scans)
        headerData.data2HeaderText = "Scanned"
        headerData.data2Text = FinderUtils.ScannedText(scans, newest, oldest, GetTimeStamp())
        headerData.data3HeaderText = "Order"
        headerData.data3Text = kind == "deals" and FinderUtils.DEAL_SORT_LABELS[options.dealSort] or kind == "market" and FinderUtils.MARKET_SORT_LABELS[options.marketSort]
            or FinderUtils.LISTING_SORT_LABELS[options.listingSort]
        if self.job then
            headerData.data4HeaderText = "Reading"
            headerData.data4Text = self.progressText
        elseif result and result.kind == "scan" then
            headerData.data4HeaderText = "Found"
            if kind == "market" then
                -- A band with more items than a reading holds is cut, which the count says.
                headerData.data4Text = FinderUtils.MarketCount(result.shown or 0, result.matched or 0, result.summary.over or 0)
            else
                headerData.data4Text = BrowseUtils.CountText(result.shown or 0, result.matched or 0, kind == "deals" and "deal" or "listing")
            end
        else
            headerData.data4HeaderText = nil
            headerData.data4Text = nil
        end
        ZO_GamepadGenericHeader_Refresh(self.header, headerData)
        return
    end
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
        if self.options.traderId and not GSL.Scan.Record(self.options.traderId) then
            self.options.traderId = nil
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
        self.searchWords = nil
        self.scanAnchor = nil
        self.item = nil
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    end)
end

function Screen:OnHide()
    ZO_Gamepad_ParametricList_Screen.OnHide(self)
    -- The next opening starts on a root list and its buttons.
    self.keybindStripDescriptor = self:RootKeybinds()
end

function Screen:OnTargetChanged(list, targetData)
    if list ~= self.list then
        return
    end
    if not self.rebuilding and not self.item and targetData then
        if targetData.listing or targetData.market then
            self.scanAnchor = targetData.listing or targetData.market
        elseif targetData.item then
            self.rootAnchor = targetData.item
        end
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
---@param view string|nil a tab or list named by the opener; nil: the wide screen's tab and row left (TableActions, Landed), the narrow list's last list of what sold
---@return boolean opened
function Browse.Open(fromMenu, view)
    if not IsInGamepadPreferredMode() then
        GSL.Chat("the ledger is a gamepad screen; switch to gamepad mode to open it")
        return false
    end
    -- The wide table, unless the Wide screen setting is off or it could not be made: then this list.
    -- (Fixed on, GSL.Fixed: the lean pass, 2026-12-07, its hand-off 3, taken by gsl-same; through 0.39.0 the saved key was read here.)
    if GSL.Fixed.wideScreen and GSL.Table then
        if GSL.Table.Open(fromMenu, view) then
            return true
        end
        GSL.Chat(GSL.Fmt("the wide screen could not be made (%s): the narrow list instead", tostring(GSL.Table.GetCreationError())))
    end
    if not EnsureScreen() then
        GSL.Chat(GSL.Fmt("could not create the ledger screen: %s", tostring(creationError)))
        return false
    end
    if SCENE_MANAGER:IsShowing(Browse.SCENE_NAME) then
        return true
    end
    -- The scene is down, so its buttons are off the strip: the root list's can be chosen here.
    screen.options = Browse.Options()
    local options = screen.options
    if view == "deals" or view == "market" or view == "listings" then
        options.view = view
    elseif BrowseUtils.IsScanView(options.view) or BrowseUtils.WIDE_ONLY[options.view] then
        options.view = "items"      -- "scans" and the one Market table are views of the wide screen only
    end
    screen.keybindStripDescriptor = screen:RootKeybinds()
    if fromMenu then
        SCENE_MANAGER:Push(Browse.SCENE_NAME)
    else
        SCENE_MANAGER:Show(Browse.SCENE_NAME)
    end
    return true
end

---@return boolean the ledger screen is up, the wide one or the narrow
function Browse.IsShowing()
    return (screen ~= nil and SCENE_MANAGER:IsShowing(Browse.SCENE_NAME)) or (GSL.Table ~= nil and GSL.Table.IsShowing())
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

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("BrowseActions")
end
