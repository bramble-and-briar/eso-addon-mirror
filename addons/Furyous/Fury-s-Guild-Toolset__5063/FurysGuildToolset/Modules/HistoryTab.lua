-- History tab (1.34.21, Albert: "all the options of the base game guild history with the added
-- features of the guild toolset"). Laid out like the game's own guild history window:
--
--   * a row of categories just above the footer (1.34.22: menus at the bottom, like every tab): All, Roster, Bank items, Bank gold, Trader, Unlocks,
--     Customization, Alliance War (the game's seven, in the game's order and words, plus All);
--   * drop-downs in the footer: Type (the game's subcategories and finer ones), When, Guild,
--     View, and Quick views (one-click setups for the questions officers ask most);
--   * sortable columns, and the search box in the title bar.
--
-- Where the events come from:
--   * Roster, Bank items, bank gold deposits and withdrawals: the Toolset's own History log
--     (Modules/EventLog.lua), kept for as many days as you set, in every ticked guild at once.
--   * Customization, Unlocks, Trader sales, Alliance War, hired trader bids and heraldry: read
--     from LibHistoire's saved guild history when you open them (a processor that iterates a
--     time range and stops), never copied into the saved file. Trader sales alone can be
--     thousands of lines a week.
--     1.34.47: Customization, Unlocks and Alliance War are read only when you pick that
--     category. Reading a category makes LibHistoire (request mode Automatic) download it for
--     the next 3 days, so "All" must not touch categories the Toolset doesn't otherwise use.
--
-- The Toolset's extras: the put back matching for bank items (EventLog:GetReturns), the
-- "Taken / put back" summary per member and item, and how far back the log goes.

local GT = FurysGuildToolset
local U = GT.Util

local HT = {}
GT.HistoryTab = HT

local MAX_ROWS_SHOWN = 2000
local LIVE_MAX_AGE = 120   -- seconds a category read from LibHistoire is reused before it's read again

local COLOR_OUT = "|cFFC857"
local COLOR_IN = "|c5EE6A0"
local COLOR_BAD = "|cFF6B86"
local COLOR_SUB = "|cB4B0D8"
local COLOR_DIM = "|c8A86B0"

-- Categories -------------------------------------------------------------------

-- 2026.12.11.08 (Albert): All first, then A to Z (was the game's order). One Category drop-down.
local CATS = {
    { id = "all", label = "All",
      tip = "Everything the Toolset watches in one list, newest first: roster, bank items and bank gold (with hired trader bids and heraldry).\nUnlocks, Customization, Alliance War and Trader have their own categories, so LibHistoire only downloads those when you ask for them." },
    { id = "ava", label = "Alliance War",
      tip = "Keeps the guild claimed and released in Cyrodiil (the game's Alliance War list).\nRead from LibHistoire's saved history when you open it." },
    -- 2026.12.11.05 (Albert): the Auto tab is this category now. Its rows, columns and buttons
    -- come from Modules/AutoLog.lua; the Type, When, Guild and View buttons don't apply to it.
    { id = "auto", label = "Auto",
      tip = "Everything the Toolset did by itself, with the reason: auto-demotes with the withdrawals behind them, whether the demotion mail was sent, and hoppers added to the watchlist.\nNEW = not reviewed yet." },
    { id = "gold", label = "Bank gold",
      tip = "Gold deposited and withdrawn, plus hired trader bids, hires and refunds and heraldry.\nDeposits and withdrawals come from the Toolset's History log; hired trader and heraldry are read from LibHistoire." },
    { id = "items", label = "Bank items",
      tip = "Items deposited in and withdrawn from the guild bank.\nEvery withdrawal is matched with what the same member put back, so you see what was really kept.\nFrom the Toolset's History log." },
    { id = "activity", label = "Customization",
      tip = "Changes to the guild itself, like heraldry, ranks and the guild's texts (the game's Customization list).\nRead from LibHistoire's saved history when you open it." },
    { id = "roster", label = "Roster",
      tip = "Joins, leaves, kicks, invites, applications, promotions, demotions and the blacklist.\nFrom the Toolset's History log, kept for as many days as you set." },
    { id = "trader", label = "Trader",
      tip = "Every sale at the guild's trader: seller, buyer, item, price and tax.\nRead from LibHistoire's saved history when you open it. Weekly totals are on the Trader tab." },
    { id = "milestone", label = "Unlocks",
      tip = "What the guild has unlocked as it grew (the game's Unlocks list).\nRead from LibHistoire's saved history when you open it." },
}
local CAT_BY_ID = {}
for _, cat in ipairs(CATS) do CAT_BY_ID[cat.id] = cat end

-- Types: the drop-down under the categories. types = the event codes it shows (nil = every
-- event of the category); test = an extra check (put back or not).
local function Set(...)
    local set = {}
    for _, t in ipairs({ ... }) do set[t] = true end
    return set
end

local EventLog = nil   -- set in HT:Register
local function ReturnStateOf(e, returns)
    return EventLog.ReturnState(returns.byEntry[e])
end

local TYPE_CHOICES = {
    all = { { id = "all", label = "Everything" } },
    roster = {
        { id = "all", label = "All roster events" },
        { id = "join", label = "Joined", types = Set("join") },
        { id = "leave", label = "Left", types = Set("leave") },
        { id = "kick", label = "Kicked", types = Set("kick") },
        { id = "invite", label = "Invited", types = Set("invite") },
        { id = "apps", label = "Applications", types = Set("app_ok", "app_no") },
        { id = "ranks", label = "Promotions and demotions", types = Set("promote", "demote") },
        { id = "promote", label = "Promoted", types = Set("promote") },
        { id = "demote", label = "Demoted", types = Set("demote") },
        { id = "kickbl", label = "Kicks and blacklist", types = Set("kick", "bl_add", "bl_remove") },
        { id = "blacklist", label = "Blacklist", types = Set("bl_add", "bl_remove") },
    },
    items = {
        { id = "all", label = "Deposits and withdrawals" },
        { id = "in", label = "Deposits", types = Set("item_in") },
        { id = "out", label = "Withdrawals", types = Set("item_out") },
        { id = "notback", label = "Withdrawals not put back", types = Set("item_out"),
          test = function(e, returns) return ReturnStateOf(e, returns) == "none" end },
        { id = "back", label = "Withdrawals put back", types = Set("item_out"),
          test = function(e, returns) return ReturnStateOf(e, returns) ~= "none" end },
    },
    gold = {
        { id = "all", label = "Everything" },
        { id = "in", label = "Deposits", types = Set("gold_in") },
        { id = "out", label = "Withdrawals", types = Set("gold_out") },
        { id = "trader", label = "Hired trader: bids, hires, refunds", types = Set("kiosk_bid", "kiosk_buy", "kiosk_refund") },
        { id = "heraldry", label = "Heraldry", types = Set("heraldry") },
    },
    activity = { { id = "all", label = "Everything" } },
    milestone = { { id = "all", label = "Everything" } },
    trader = { { id = "all", label = "All sales" } },
    ava = { { id = "all", label = "Everything" } },
    auto = { { id = "all", label = "Everything" } },
}

local WHEN = {
    { id = "today", label = "Today" },
    { id = "1", label = "Last 24 hours", days = 1 },
    { id = "7", label = "Last 7 days", days = 7 },
    { id = "30", label = "Last 30 days", days = 30 },
    { id = "90", label = "Last 90 days", days = 90 },
    { id = "all", label = "Everything kept" },
    { id = "custom", label = "Pick dates..." },
}

local VIEWS = {
    { id = "events", label = "Events", tip = "One row per event, newest first." },
    { id = "taken", label = "Taken / put back",
      tip = "Bank items summed up per member and item: how many they took, how many they put back, and how many they kept. The quickest way to see who really took what." },
    { id = "members", label = "By member", tip = "Totals per member for everything the filters show." },
    { id = "days", label = "By day", tip = "One row per day: events, items taken and given, gold in and out, joins and leaves." },
}

VIEWS[#VIEWS + 1] = { id = "sellers", label = "By seller", tip = "Trader sales per seller: how many sales, items, gold and tax." }

-- 1.34.23 (Albert): each category only offers the views that mean something for it. Bank totals
-- on Customization or Trader were all zeros.
local VIEWS_FOR = {
    all = { events = true, members = true, days = true },
    roster = { events = true, days = true },
    items = { events = true, taken = true, members = true, days = true },
    gold = { events = true, members = true, days = true },
    trader = { events = true, sellers = true },
    milestone = { events = true },
    activity = { events = true },
    ava = { events = true },
}

local DEFAULT_SORT = { events = "date", taken = "kept", members = "stacks", days = "day", sellers = "gold" }

-- 2026.12.11.08 (Albert: All first, then A to Z): the first choice (All, Everything or
-- Events) stays on top; the rest of each Type and View list goes A to Z. When keeps its order.
local function SortTail(list)
    local first = table.remove(list, 1)
    table.sort(list, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    table.insert(list, 1, first)
end
for _, list in pairs(TYPE_CHOICES) do SortTail(list) end
SortTail(VIEWS)

local function FindChoice(list, id)
    for _, choice in ipairs(list) do
        if choice.id == id then return choice end
    end
    return list[1]
end

-- Helpers ----------------------------------------------------------------------

local itemNameCache = {}
local function ItemName(link)
    if not link or link == "" then return "" end
    local name = itemNameCache[link]
    if not name then
        name = GetItemLinkName(link)
        name = (name and name ~= "") and zo_strformat("<<t:1>>", name) or link
        itemNameCache[link] = name
    end
    return name
end
HT.ItemName = ItemName

local function Plain(text)
    text = tostring(text or "")
    text = text:gsub("|H[^|]*|h(.-)|h", "%1")
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return (text:gsub("[\r\n\t]+", " "))
end

local function Clean(value)
    return (tostring(value or ""):gsub("[\t\n]", " "))
end

local function ShortDate(ts)
    return os.date("%m-%d %H:%M", ts)
end

local function DayStart(ts)
    local t = os.date("*t", ts)
    t.hour, t.min, t.sec = 0, 0, 0
    return os.time(t)
end

-- The item name in its quality color, like the game shows it.
local function ColoredItem(link)
    local name = ItemName(link)
    if not link or link == "" then return name end
    local quality = GetItemLinkFunctionalQuality(link)
    if not quality then return name end
    return GetItemQualityColor(quality):Colorize(name)
end

-- Setup --------------------------------------------------------------------------

function HT:Register(log)
    EventLog = log
    self.log = log
    self.sv = log.sv
    self.live = {}
    self:MigrateFilter()
    self.filter = self.sv.filter
    -- 2026.12.15 (ESOUI checker): the tab's longer handlers are named local functions, not
    -- multi-line table fields (the checker reads `UpperCaseName = function(` lines as globals).
    local function TabOffText()
        if self:IsAuto() then return nil end
        return GT:FeatureOffText(self.sv.enabled, "The history log")
    end
    local function TabSummary()
        if self:IsAuto() then return GT.AutoLog:TabSummary() end
        local hint, summary = self:NewHint(), self:Summary()
        if hint == "" then return summary end
        return summary ~= "" and (hint .. "\n" .. summary) or hint
    end
    -- 2026.12.13.26 (Albert, C1): a click on the top line, while it names new automatic
    -- actions, shows them.
    local function TabSummaryClicked()
        if not self:IsAuto() and GT.AutoLog:CountNew() > 0 then GT.AutoLog:ShowNew() end
    end
    GT.Report:RegisterTab({
        id = "log",
        GetOffText = TabOffText,
        tip = "The guild history of your ticked guilds in one place: roster, activity, milestones, bank items, bank gold, trader sales and Alliance War, like the game's guild history, with search, dates and the put back matching.",
        title = function()
            local n = GT.AutoLog:CountNew()
            return n > 0 and string.format("History (%d new)", n) or "History"
        end,
        about = {
            "The guild history of the guilds you ticked under Guilds to get alerts from, like the game's: pick a category with the Category drop-down at the bottom.",
            "The drop-downs next to it pick the type of event, when, which guild, and how to show it. Quick views has ready-made setups.",
            "Bank items match every withdrawal with what the same member put back. View: Taken / put back sums it up per member and item.",
            "Export / copy gives you the same rows as text for Excel, Google Sheets or Discord.",
        },
        emptyText = function()
            if self:IsAuto() and #GT.AutoLog.sv.entries > 0 then return "Nothing here matches Show, Guild and the search box." end
            if self:IsAuto() then return "Nothing has been done automatically. Auto-demote and the automatic watchlist are turned on for each guild on the Guild rules settings page." end
            return self:EmptyText()
        end,
        searchable = true,
        searchText = self.filter.search or "",
        OnSearchChanged = function(text) self.filter.search = text end,
        GetSummary = TabSummary,
        GetExportSummary = function() return self:IsAuto() and GT.AutoLog:TabSummary() or self:Summary() end,
        OnSummaryClicked = TabSummaryClicked,
        summaryClickTip = function()
            if self:IsAuto() or GT.AutoLog:CountNew() == 0 then return nil end
            return "Click to show the automatic actions you haven't reviewed yet (Category: Auto, Show: New)."
        end,
        GetRows = function() return self:IsAuto() and GT.AutoLog:TabRows() or self:Rows() end,
        columns = function() return self:IsAuto() and GT.AutoLog:TabColumns() or self:Columns() end,
        sortKey = function()
            if self:IsAuto() then return nil, false end
            return self.filter.sortKey or DEFAULT_SORT[self:View()], self.filter.sortDesc ~= false
        end,
        OnSort = function(key) if not self:IsAuto() then self:SortBy(key) end end,
        footer = function()
            local list = self:IsAuto() and GT.AutoLog:Footer() or self:Footer()
            table.insert(list, 1, self:CategoryButton())
            return list
        end,
        GetExportLines = function() return self:IsAuto() and GT.AutoLog:TabExportLines() or self:ExportLines() end,
    })
end

-- 2026.12.13.26 (Albert, C1): the History tab's "(N new)" counts Auto entries not reviewed yet.
-- On every other category the top line says so first, and a click on it shows them.
function HT:NewHint()
    local n = GT.AutoLog:CountNew()
    if n == 0 then return "" end
    local newest = GT.AutoLog:NewestNewText() or ""
    local text
    if n == 1 then
        text = string.format("1 automatic action to review: %s.", newest)
    else
        text = string.format("%d automatic actions to review, newest: %s.", n, newest)
    end
    return "|c5CC2FFNEW|r  " .. text .. "  |c9FDCFFClick here to show it.|r"
end

function HT:IsAuto()
    return self.filter.cat == "auto"
end

-- /gt auto and the automatic action alerts open the Auto category.
function HT:ShowAuto()
    local f = self.filter
    f.cat, f.type = "auto", "all"
    f.sortKey, f.sortDesc = nil, nil
end

-- Filters saved before 1.34.21 had group (all/items/gold/roster) and rangeIndex (1/7/30/90 days).
function HT:MigrateFilter()
    local f = self.sv.filter
    -- The saved file fills in new defaults (cat, when) by itself, so the old fields are what tell.
    if f.rangeIndex or f.group then
        local group = f.group
        f.cat = (group == "items" or group == "gold" or group == "roster") and group or "all"
        local old = { "1", "7", "30", "90" }
        f.when = old[f.rangeIndex or 2] or "7"
        f.type = "all"
        if f.view ~= "members" then f.view = "events" end
        f.group, f.rangeIndex = nil, nil
    end
    if not CAT_BY_ID[f.cat] then f.cat = "all" end
    if not TYPE_CHOICES[f.cat] then f.cat = "all" end
    f.type = FindChoice(TYPE_CHOICES[f.cat], f.type).id
    f.when = FindChoice(WHEN, f.when).id
    f.view = FindChoice(VIEWS, f.view).id
    f.guildId = f.guildId or 0
    f.search = f.search or ""
end

-- The view in use: the saved one, unless the category doesn't offer it (then Events).
function HT:View()
    local f = self.filter
    local allowed = VIEWS_FOR[f.cat] or VIEWS_FOR.all
    if allowed[f.view] then return f.view end
    return "events"
end

function HT:ViewChoices()
    local allowed = VIEWS_FOR[self.filter.cat] or VIEWS_FOR.all
    local list = {}
    for _, v in ipairs(VIEWS) do
        if allowed[v.id] then list[#list + 1] = v end
    end
    return list
end

function HT:Changed()
    GT.Report:RefreshIfShown()
end

function HT:Redraw()
    GT.Report:Refresh()
end

function HT:SetCategory(id)
    local f = self.filter
    if f.cat == id then return end
    f.cat = id
    f.type = "all"
    if not (VIEWS_FOR[id] or VIEWS_FOR.all)[f.view] then f.view = "events" end
    f.sortKey, f.sortDesc = nil, nil
    self:Redraw()
end

function HT:SetView(id)
    local f = self.filter
    f.view = id
    f.sortKey, f.sortDesc = nil, nil
    if id == "taken" then f.cat = "items"; f.type = "all" end
    self:Redraw()
end

function HT:SortBy(key)
    local f = self.filter
    local current = f.sortKey or DEFAULT_SORT[self:View()]
    if current == key then
        f.sortDesc = f.sortDesc == false
    else
        f.sortKey = key
        f.sortDesc = (key ~= "member" and key ~= "guild" and key ~= "what" and key ~= "item")
    end
end

function HT:ResetFilters()
    local f = self.filter
    f.cat, f.type, f.when, f.guildId, f.view, f.search = "all", "all", "7", 0, "events", ""
    f.sortKey, f.sortDesc, f.from, f.to = nil, nil, nil, nil
    local tab = GT.Report:GetTab("log")
    if tab then tab.searchText = "" end
end

-- Shows one member's whole history (right-click > Show all their history).
function HT:ShowMember(name)
    local f = self.filter
    f.cat, f.type, f.view, f.search = "all", "all", "events", name
    f.sortKey, f.sortDesc = nil, nil
    if f.when == "today" or f.when == "1" or f.when == "7" then f.when = "90" end
    local tab = GT.Report:GetTab("log")
    if tab then tab.searchText = name end
    GT.Report:Show("log")
    self:Redraw()
end

-- Time range -------------------------------------------------------------------

function HT:KeptSince()
    return GetTimeStamp() - self.sv.keepDays * 86400
end

-- since, before (exclusive) and a few words for the top line.
function HT:TimeRange()
    local f, now = self.filter, GetTimeStamp()
    if f.when == "today" then return DayStart(now), now + 1, "today" end
    if f.when == "all" then return self:KeptSince(), now + 1, "everything kept" end
    if f.when == "custom" then
        local from, to = f.from or (now - 7 * 86400), f.to or now
        return from, to, string.format("%s to %s", U.FormatDate(from), U.FormatDate(to))
    end
    local choice = FindChoice(WHEN, f.when)
    return now - choice.days * 86400, now + 1, zo_strlower(choice.label)
end

function HT:PickDates()
    local now = GetTimeStamp()
    local f = self.filter
    GT.DatePicker:Open({
        title = "History: show events from",
        what = "From",
        value = f.from or DayStart(now - 7 * 86400),
        check = function(ts)
            if ts > now then return "That's in the future. Pick an earlier start." end
        end,
        okText = "Next",
        okTip = "Events from this date and time on. Next you pick where the list ends.",
        onPick = function(from)
            GT.DatePicker:Open({
                title = "History: show events until",
                what = "Until",
                value = math.max(f.to or now, from + 3600),
                min = from,
                check = function(ts)
                    if ts <= from then return "That's before the start you picked. Pick a later time." end
                end,
                okText = "Show",
                okTip = "Shows the events between the two times you picked (your local time).",
                onPick = function(to)
                    f.from, f.to, f.when = from, to, "custom"
                    GT.Report:Show("log")
                    self:Redraw()
                end,
            })
        end,
    })
end

-- Reading from LibHistoire ------------------------------------------------------------

local KIOSK_TYPES
local function KioskTypes()
    if not KIOSK_TYPES then
        KIOSK_TYPES = {
            [GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID] = "kiosk_bid",
            [GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_PURCHASED] = "kiosk_buy",
            [GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID_REFUND] = "kiosk_refund",
            [GUILD_HISTORY_BANKED_CURRENCY_EVENT_HERALDRY_EDITED] = "heraldry",
        }
    end
    return KIOSK_TYPES
end

local CATEGORY_NAME
local function CategoryName(category)
    if not CATEGORY_NAME then
        CATEGORY_NAME = {
            [GUILD_HISTORY_EVENT_CATEGORY_ACTIVITY] = "Customization",
            [GUILD_HISTORY_EVENT_CATEGORY_MILESTONE] = "Unlocks",
            [GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY] = "hired trader and heraldry",
            [GUILD_HISTORY_EVENT_CATEGORY_TRADER] = "Trader sales",
            [GUILD_HISTORY_EVENT_CATEGORY_AVA_ACTIVITY] = "Alliance War",
        }
    end
    return CATEGORY_NAME[category] or "history"
end

-- The categories this filter reads from LibHistoire (the rest come from the History log).
function HT:LiveCategories()
    local f = self.filter
    if f.cat == "activity" then return { GUILD_HISTORY_EVENT_CATEGORY_ACTIVITY } end
    if f.cat == "milestone" then return { GUILD_HISTORY_EVENT_CATEGORY_MILESTONE } end
    if f.cat == "trader" then return { GUILD_HISTORY_EVENT_CATEGORY_TRADER } end
    if f.cat == "ava" then return { GUILD_HISTORY_EVENT_CATEGORY_AVA_ACTIVITY } end
    if f.cat == "gold" then
        if f.type == "all" or f.type == "trader" or f.type == "heraldry" then
            return { GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }
        end
        return {}
    end
    -- 1.34.47: "All" reads only bank gold (hired trader bids, heraldry), which the Toolset's
    -- own readers use anyway. Customization, Unlocks and Alliance War are read when picked.
    if f.cat == "all" then return { GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY } end
    return {}
end

-- One LibHistoire event as a plain table (the event object itself must not be kept).
function HT.FromLibHistoire(guildId, category, event)
    local info = GT.History.CopyEventInfo(event)
    if info.isRedacted or not info.eventId or not info.timestampS then return nil end
    local e = { g = guildId, id = info.eventId, ts = info.timestampS, live = true, who = "" }
    if category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then
        -- Deposits and withdrawals are already in the History log.
        if info.currencyType ~= CURT_MONEY then return nil end
        e.t = KioskTypes()[info.eventType]
        if not e.t then return nil end
        e.who, e.amount, e.kiosk = info.displayName or "", info.amount, info.kioskName
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_TRADER then
        e.t = "sale"
        e.who, e.target = info.sellerDisplayName or "", info.buyerDisplayName
        e.link, e.qty, e.amount, e.tax = info.itemLink, info.quantity, info.price, info.tax
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_ACTIVITY then
        e.t, e.who, e.text = "activity", info.displayName or "", event:GetText(false)
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_MILESTONE then
        e.t, e.text = "milestone", event:GetText(false)
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_AVA_ACTIVITY then
        e.t, e.who, e.text = "ava", info.displayName or "", event:GetText(false)
    else
        return nil
    end
    return e
end

-- Starts reading what isn't read yet (or was read over LIVE_MAX_AGE seconds ago). Rows come in
-- as LibHistoire hands them over; the tab redraws when each guild and category is done.
function HT:EnsureLive(guildIds, categories, since)
    if #categories == 0 then return end
    local now = GetTimeStamp()
    for _, guildId in ipairs(guildIds) do
        for _, category in ipairs(categories) do
            local rec = self.live[guildId .. ":" .. category]
            -- 1.34.47: only ticked guilds. Reading a guild makes LibHistoire download it.
            if not GT:IsAlertGuild(guildId) then
                -- nothing read for this guild
            elseif not rec or (not rec.loading and (since < rec.since or now - rec.loadedAt > LIVE_MAX_AGE)) then
                self:LoadLive(guildId, category, since, rec)
            end
        end
    end
end

function HT:LoadLive(guildId, category, since, old)
    local now = GetTimeStamp()
    local rec = { since = since, loading = true, loadedAt = now, list = old and old.list or {} }
    self.live[guildId .. ":" .. category] = rec
    if not LibHistoire:IsReady() then
        rec.loading, rec.note = false, "LibHistoire is still starting"
        rec.loadedAt = now - LIVE_MAX_AGE + 10   -- try again soon
        return
    end
    if LibHistoire:IsGuildHistorySystemDisabled() then
        rec.loading, rec.note = false, "the game has guild history turned off right now"
        return
    end
    local processor = LibHistoire:CreateGuildHistoryProcessor(guildId, category, GT.name)
    if not processor then
        rec.loading, rec.note = false, "LibHistoire has nothing saved yet"
        return
    end
    local found = {}
    local started = processor:StartIteratingTimeRange(since, now + 1, function(event)
        local e = HT.FromLibHistoire(guildId, category, event)
        if e then found[#found + 1] = e end
    end, function(reason)
        rec.list, rec.loading, rec.loadedAt = found, false, GetTimeStamp()
        -- Reaching the newest saved event is the normal end of the range (it ends at "now").
        rec.complete = (reason == LibHistoire.StopReason.ITERATION_COMPLETED or reason == LibHistoire.StopReason.LAST_CACHED_EVENT_REACHED)
        if not rec.complete then rec.note = "LibHistoire lost its saved range; Quick views > Reload" end
        self:Changed()
    end)
    if not started then
        rec.loading, rec.note = false, "LibHistoire is busy; click Reload"
    end
end

function HT:ReloadLive()
    self.live = {}
    self:Redraw()
end

-- Notes for the top line on what LibHistoire is still reading or doesn't have.
function HT:LiveNote(guildIds, categories)
    local loading, missing = {}, {}
    for _, category in ipairs(categories) do
        for _, guildId in ipairs(guildIds) do
            local rec = self.live[guildId .. ":" .. category]
            if rec and rec.loading then
                loading[CategoryName(category)] = true
            elseif rec and rec.note then
                missing[#missing + 1] = string.format("%s in %s: %s", CategoryName(category), U.GuildName(guildId), rec.note)
            end
        end
    end
    local parts = {}
    local names = {}
    for name in pairs(loading) do names[#names + 1] = name end
    table.sort(names)
    if #names > 0 then parts[#parts + 1] = "|cFFC857Reading " .. table.concat(names, ", ") .. " from LibHistoire...|r" end
    if #missing > 0 then
        parts[#parts + 1] = COLOR_DIM .. missing[1] .. (#missing > 1 and string.format(" (and %d more, hover for all)", #missing - 1) or "") .. "|r"
    end
    return table.concat(parts, "  "), missing
end

-- Filtering ------------------------------------------------------------------------

-- 2026.12.11.09: the Guild drop-down takes several ticks. This is the one guild picked, or nil
-- for All guilds and for several; GuildIds lists the guilds shown.
function HT:GuildFilter()
    return GT.Report.OneGuild(self.filter.guildId)
end

function HT:GuildIds()
    return GT.Report.GuildsShown(self.filter.guildId)
end

local function InCategory(cat, e)
    local info = EventLog.TYPES[e.t]
    if not info then return false end
    if cat == "all" then return info.group ~= "trader" end
    return info.group == cat
end

function HT:Filtered()
    return GT.Report:Cached("log:filtered", function() return self:BuildFiltered() end)
end

function HT:BuildFiltered()
    local f = self.filter
    local guildIds = self:GuildIds()
    local shown = {}
    for _, id in ipairs(guildIds) do shown[id] = true end
    local since, before = self:TimeRange()
    local choice = FindChoice(TYPE_CHOICES[f.cat], f.type)
    local tab = GT.Report:GetTab("log")
    local search = zo_strlower(zo_strtrim(tab and tab.searchText or ""))
    local returns = self.log:GetReturns()
    local list = {}

    local function Consider(e)
        if e.ts < since or e.ts >= before then return end
        if not shown[e.g] then return end
        if not InCategory(f.cat, e) then return end
        if choice.types and not choice.types[e.t] then return end
        if choice.test and not choice.test(e, returns) then return end
        if search ~= "" then
            local hit = zo_strlower(e.who or ""):find(search, 1, true)
                or zo_strlower(e.target or ""):find(search, 1, true)
                or (e.link and zo_strlower(ItemName(e.link)):find(search, 1, true))
                or (e.rank and zo_strlower(e.rank):find(search, 1, true))
                or (e.kiosk and zo_strlower(e.kiosk):find(search, 1, true))
                or (e.text and zo_strlower(Plain(e.text)):find(search, 1, true))
            if not hit then return end
        end
        list[#list + 1] = e
    end

    for _, e in ipairs(self.log.entries) do Consider(e) end
    local categories = self:LiveCategories()
    self:EnsureLive(guildIds, categories, since)
    for _, category in ipairs(categories) do
        for _, g in ipairs(guildIds) do
            local rec = self.live[g .. ":" .. category]
            if rec then
                for _, e in ipairs(rec.list) do Consider(e) end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.ts ~= b.ts then return a.ts > b.ts end
        return a.id > b.id
    end)
    return list
end

-- Describing one event -------------------------------------------------------------

local function TypeLabel(e)
    local info = EventLog.TYPES[e.t]
    return info and info.label or e.t
end

local function ColoredWhat(e)
    local label = TypeLabel(e)
    if e.t == "item_out" or e.t == "gold_out" or e.t == "kiosk_bid" or e.t == "kiosk_buy" or e.t == "heraldry" then
        return COLOR_OUT .. label .. "|r"
    elseif e.t == "item_in" or e.t == "gold_in" or e.t == "kiosk_refund" or e.t == "join" or e.t == "app_ok" or e.t == "sale" then
        return COLOR_IN .. label .. "|r"
    elseif e.t == "kick" or e.t == "leave" or e.t == "bl_add" or e.t == "demote" or e.t == "app_no" then
        return COLOR_BAD .. label .. "|r"
    end
    return label
end

local function Details(e)
    local t = e.t
    if t == "item_out" or t == "item_in" then
        return string.format("%dx %s", e.qty or 1, ColoredItem(e.link))
    elseif t == "gold_out" or t == "gold_in" or t == "heraldry" then
        return U.FormatGold(e.amount)
    elseif t == "kiosk_bid" or t == "kiosk_buy" or t == "kiosk_refund" then
        if e.kiosk and e.kiosk ~= "" then return string.format("%s, %s", U.FormatGold(e.amount), e.kiosk) end
        return U.FormatGold(e.amount)
    elseif t == "sale" then
        return string.format("%dx %s to %s for %s", e.qty or 1, ColoredItem(e.link), e.target or "?", U.FormatGold(e.amount))
    elseif t == "promote" or t == "demote" then
        return string.format("%s to %s|r", e.target or "?", e.rank or "?")
    elseif e.text then
        return e.text
    elseif e.target and e.target ~= e.who then
        return e.target
    end
    return ""
end

-- Full sentence, for the hover text.
local function Sentence(e)
    local who = (e.who and e.who ~= "") and e.who or "The guild"
    if e.text then return Plain(e.text) end
    local details = Plain(Details(e))
    if e.t == "sale" then
        return string.format("%s sold %s", who, details)
    end
    if details ~= "" then return string.format("%s: %s %s", who, zo_strlower(TypeLabel(e)), details) end
    return string.format("%s: %s", who, zo_strlower(TypeLabel(e)))
end

-- The Put back / notes column.
function HT:Notes(e, returns)
    local parts = {}
    local r = returns.byEntry[e]
    if e.t == "item_out" then
        local note = EventLog.ReturnNote(r, e.ts, self.filter.cat == "items")
        if note then parts[#parts + 1] = note end
    elseif e.t == "item_in" and r then
        parts[#parts + 1] = string.format("%sput back %d|r", COLOR_SUB, r.returnQty)
    elseif e.t == "sale" and e.tax then
        parts[#parts + 1] = COLOR_SUB .. "tax " .. U.FormatGold(e.tax) .. "|r"
    end
    return table.concat(parts, "  ")
end

function HT:Tooltip(e, returns)
    local lines = { Sentence(e), U.GuildName(e.g), U.FormatDate(e.ts) }
    local r = returns.byEntry[e]
    if e.t == "item_out" then
        local state = EventLog.ReturnState(r)
        if state == "whole" then
            lines[#lines + 1] = string.format("%sPut back whole (%d) by %s|r", COLOR_IN, r.returned, U.FormatDate(r.lastTs))
        elseif state == "partial" then
            lines[#lines + 1] = string.format("%sPut back %d of %d by %s, %d used or kept|r", COLOR_OUT, r.returned, r.taken,
                U.FormatDate(r.lastTs), r.taken - r.returned)
        else
            lines[#lines + 1] = string.format("Not put back within %dh", GT:GuildSettings(self.log, e.g).returnHours)
        end
    elseif e.t == "item_in" and r then
        lines[#lines + 1] = string.format("Put back %d of an earlier withdrawal", r.returnQty)
    elseif e.t == "sale" then
        lines[#lines + 1] = string.format("Seller %s, buyer %s, tax %s", e.who ~= "" and e.who or "?", e.target or "?", U.FormatGold(e.tax))
    end
    if e.live then lines[#lines + 1] = COLOR_DIM .. "Read from LibHistoire's saved history.|r" end
    return table.concat(lines, "\n")
end

-- Right-click menu: contact them, see all their history, watchlist, bank alerts.
function HT:MenuItems(e)
    local items = {}
    local names = {}
    if e.who and e.who ~= "" then names[#names + 1] = e.who end
    if e.target and e.target ~= "" and e.target ~= e.who then names[#names + 1] = e.target end
    for _, name in ipairs(names) do
        for _, item in ipairs(GT.Report.ContactItems(name, { guildId = e.g })) do items[#items + 1] = item end
        items[#items + 1] = { label = "Show all history of " .. name,
            tip = "Sets this tab to All, last 90 days (or longer if you picked longer), searching for " .. name .. ".",
            fn = function() self:ShowMember(name) end }
        local hoppers = GT:GetModule("hoppers")
        if not hoppers:GetWatch(name) then
            items[#items + 1] = { label = "Add " .. name .. " to the watchlist",
                tip = "Puts them on your watchlist (shown on the Bad Guys tab), with this event as the note.",
                fn = function()
                    hoppers:AddWatch(name, Plain(Sentence(e)) .. " (" .. U.FormatDate(e.ts) .. ")")
                    U.Print("%s is on the watchlist now.", name)
                end }
        end
    end
    if e.t == "item_out" or e.t == "item_in" or e.t == "gold_out" or e.t == "gold_in" then
        items[#items + 1] = { label = "Open Bank tab", tip = "Switches to the Bank tab.",
            fn = function() GT.Report:SelectTab("bank") end }
    end
    return items
end

-- Views --------------------------------------------------------------------------------

local EVENT_COLUMNS = {
    { title = "Date", width = 112, sort = "date", tip = "Your local time. Hover a row for the full date." },
    { title = "Guild", width = 128, sort = "guild" },
    { title = "Member", width = 150, sort = "member", tip = "Who did it (the seller, for trader sales)." },
    { title = "What", width = 150, sort = "what" },
    { title = "Details", width = 380, sort = "item", tip = "The item, the gold, the member it was done to, or the game's own text." },
    { title = "Put back / notes", width = 170, tip = "Bank items: whether a withdrawal was put back, whole or partly, within the guild's put back time." },
}

local TAKEN_COLUMNS = {
    { title = "Member", width = 150, sort = "member" },
    { title = "Guild", width = 128, sort = "guild" },
    { title = "Item", width = 290, sort = "item" },
    { title = "Taken", width = 90, sort = "taken", tip = "Items withdrawn (stacks in brackets)." },
    { title = "Put back", width = 90, sort = "back", tip = "Of those, how many the same member deposited again within the guild's put back time." },
    { title = "Kept", width = 90, sort = "kept", tip = "Taken minus put back: what they really took out of the bank." },
    { title = "Gave", width = 90, sort = "gave", tip = "Other deposits of this item by them (not counted as putting something back)." },
    { title = "Last", width = 112, sort = "date" },
}

local MEMBER_COLUMNS = {
    { title = "Member", width = 150, sort = "member" },
    { title = "Guild", width = 128, sort = "guild" },
    { title = "Stacks taken", width = 100, sort = "stacks" },
    { title = "Put back", width = 130, sort = "back", tip = "Withdrawals put back whole, and partly." },
    { title = "Items taken / given", width = 150, sort = "items" },
    { title = "Gold out", width = 120, sort = "goldOut" },
    { title = "Gold in", width = 120, sort = "goldIn" },
    { title = "Events", width = 80, sort = "count", tip = "Everything they did that the filters show. Hover a row for the last time." },
}

local DAY_COLUMNS = {
    { title = "Day", width = 112, sort = "day" },
    { title = "Events", width = 80, sort = "count" },
    { title = "Items taken", width = 110, sort = "itemsOut" },
    { title = "Kept", width = 90, sort = "kept", tip = "Items taken that day and not put back." },
    { title = "Items given", width = 110, sort = "itemsIn" },
    { title = "Gold in", width = 120, sort = "goldIn" },
    { title = "Gold out", width = 120, sort = "goldOut" },
    { title = "Joined / left", width = 130, sort = "joined", tip = "Joins (and accepted applications) / leaves and kicks." },
}

-- Trader sales and the text-only categories get columns of their own, like the game shows them.
local TEXT_CATS = { milestone = true, activity = true, ava = true }

local TRADER_COLUMNS = {
    { title = "Date", width = 112, sort = "date" },
    { title = "Guild", width = 128, sort = "guild" },
    { title = "Seller", width = 150, sort = "member" },
    { title = "Buyer", width = 150, sort = "buyer" },
    { title = "Item", width = 340, sort = "item" },
    { title = "Price", width = 110, sort = "price" },
    { title = "Tax", width = 90, sort = "tax", tip = "The guild's share of the sale." },
}

local TEXT_COLUMNS = {
    { title = "Date", width = 112, sort = "date" },
    { title = "Guild", width = 128, sort = "guild" },
    { title = "Member", width = 150, sort = "member" },
    { title = "What happened", width = 700, sort = "item", tip = "The game's own words for it." },
}

local SELLER_COLUMNS = {
    { title = "Seller", width = 150, sort = "member" },
    { title = "Guild", width = 128, sort = "guild" },
    { title = "Sales", width = 90, sort = "count" },
    { title = "Items sold", width = 100, sort = "items" },
    { title = "Gold", width = 140, sort = "gold", tip = "What buyers paid in total." },
    { title = "Tax", width = 110, sort = "tax", tip = "The guild's share." },
    { title = "Last sale", width = 112, sort = "date" },
}

function HT:Columns()
    local view = self:View()
    if view == "sellers" then return SELLER_COLUMNS end
    if view == "events" and self.filter.cat == "trader" then return TRADER_COLUMNS end
    if view == "events" and TEXT_CATS[self.filter.cat] then return TEXT_COLUMNS end
    if view == "taken" then return TAKEN_COLUMNS end
    if view == "members" then return MEMBER_COLUMNS end
    if view == "days" then return DAY_COLUMNS end
    return EVENT_COLUMNS
end

local function Compare(a, b, desc)
    if desc then return a > b end
    return a < b
end

function HT:SortList(list, values)
    local f = self.filter
    local key = f.sortKey or DEFAULT_SORT[self:View()]
    local desc = f.sortDesc ~= false
    local get = values[key] or values[DEFAULT_SORT[self:View()]]
    table.sort(list, function(a, b)
        local va, vb = get(a), get(b)
        if va ~= vb then return Compare(va, vb, desc) end
        return (a.ts or a.last or a.day or 0) > (b.ts or b.last or b.day or 0)
    end)
end

-- Events view.
function HT:EventList()
    return GT.Report:Cached("log:events", function()
        local list = {}
        for i, e in ipairs(self:Filtered()) do list[i] = e end
        local f = self.filter
        if (f.sortKey or "date") ~= "date" or f.sortDesc == false then
            self:SortList(list, {
                date = function(e) return e.ts end,
                guild = function(e) return zo_strlower(U.GuildName(e.g)) end,
                member = function(e) return zo_strlower(e.who or "") end,
                what = function(e) return TypeLabel(e) end,
                item = function(e)
                    if e.t == "sale" then return zo_strlower(ItemName(e.link)) end
                    return zo_strlower(Plain(Details(e)))
                end,
                buyer = function(e) return zo_strlower(e.target or "") end,
                price = function(e) return e.amount or 0 end,
                tax = function(e) return e.tax or 0 end,
            })
        end
        return list
    end)
end

-- Taken / put back: bank items per member and item (Albert's "consolidation").
function HT:TakenList()
    return GT.Report:Cached("log:taken", function()
        local returns = self.log:GetReturns()
        local byKey, out = {}, {}
        for _, e in ipairs(self:Filtered()) do
            if (e.t == "item_out" or e.t == "item_in") and e.link and e.who and e.who ~= "" then
                local key = tostring(e.g) .. "\t" .. e.who .. "\t" .. U.ItemKey(e.link)
                local m = byKey[key]
                if not m then
                    m = { g = e.g, who = e.who, link = e.link, taken = 0, stacks = 0, back = 0, gave = 0, last = 0 }
                    byKey[key] = m
                    out[#out + 1] = m
                end
                local r = returns.byEntry[e]
                if e.t == "item_out" then
                    m.taken = m.taken + (e.qty or 1)
                    m.stacks = m.stacks + 1
                    if r then m.back = m.back + r.returned end
                else
                    m.gave = m.gave + (e.qty or 1) - (r and r.returnQty or 0)
                end
                m.last = math.max(m.last, e.ts)
            end
        end
        for _, m in ipairs(out) do m.kept = m.taken - m.back end
        self:SortList(out, {
            member = function(m) return zo_strlower(m.who) end,
            guild = function(m) return zo_strlower(U.GuildName(m.g)) end,
            item = function(m) return zo_strlower(ItemName(m.link)) end,
            taken = function(m) return m.taken end,
            back = function(m) return m.back end,
            kept = function(m) return m.kept end,
            gave = function(m) return m.gave end,
            date = function(m) return m.last end,
        })
        return out
    end)
end

function HT:SellerList()
    return GT.Report:Cached("log:sellers", function()
        local byKey, out = {}, {}
        for _, e in ipairs(self:Filtered()) do
            if e.t == "sale" then
                local key = tostring(e.g) .. "\t" .. (e.who or "")
                local m = byKey[key]
                if not m then
                    m = { g = e.g, who = e.who or "", count = 0, items = 0, gold = 0, tax = 0, last = 0 }
                    byKey[key] = m
                    out[#out + 1] = m
                end
                m.count = m.count + 1
                m.items = m.items + (e.qty or 1)
                m.gold = m.gold + (e.amount or 0)
                m.tax = m.tax + (e.tax or 0)
                m.last = math.max(m.last, e.ts)
            end
        end
        self:SortList(out, {
            member = function(m) return zo_strlower(m.who) end,
            guild = function(m) return zo_strlower(U.GuildName(m.g)) end,
            count = function(m) return m.count end,
            items = function(m) return m.items end,
            gold = function(m) return m.gold end,
            tax = function(m) return m.tax end,
            date = function(m) return m.last end,
        })
        return out
    end)
end

function HT:MemberList()
    return GT.Report:Cached("log:members", function()
        local returns = self.log:GetReturns()
        local byKey, out = {}, {}
        for _, e in ipairs(self:Filtered()) do
            if e.who and e.who ~= "" then
                local key = tostring(e.g) .. "\t" .. e.who
                local m = byKey[key]
                if not m then
                    m = { g = e.g, who = e.who, stacks = 0, itemsOut = 0, itemsIn = 0, goldOut = 0, goldIn = 0, whole = 0, part = 0, count = 0, last = 0 }
                    byKey[key] = m
                    out[#out + 1] = m
                end
                if e.t == "item_out" then
                    m.stacks = m.stacks + 1
                    m.itemsOut = m.itemsOut + (e.qty or 1)
                    local state = EventLog.ReturnState(returns.byEntry[e])
                    if state == "whole" then m.whole = m.whole + 1 elseif state == "partial" then m.part = m.part + 1 end
                elseif e.t == "item_in" then m.itemsIn = m.itemsIn + (e.qty or 1)
                elseif e.t == "gold_out" then m.goldOut = m.goldOut + (e.amount or 0)
                elseif e.t == "gold_in" then m.goldIn = m.goldIn + (e.amount or 0)
                end
                m.count = m.count + 1
                m.last = math.max(m.last, e.ts)
            end
        end
        self:SortList(out, {
            member = function(m) return zo_strlower(m.who) end,
            guild = function(m) return zo_strlower(U.GuildName(m.g)) end,
            stacks = function(m) return m.stacks end,
            back = function(m) return m.whole + m.part end,
            items = function(m) return m.itemsOut end,
            goldOut = function(m) return m.goldOut end,
            goldIn = function(m) return m.goldIn end,
            count = function(m) return m.count end,
        })
        return out
    end)
end

function HT:DayList()
    return GT.Report:Cached("log:days", function()
        local returns = self.log:GetReturns()
        local byDay, out = {}, {}
        for _, e in ipairs(self:Filtered()) do
            local day = DayStart(e.ts)
            local d = byDay[day]
            if not d then
                d = { day = day, count = 0, itemsOut = 0, kept = 0, itemsIn = 0, goldIn = 0, goldOut = 0, joined = 0, left = 0 }
                byDay[day] = d
                out[#out + 1] = d
            end
            d.count = d.count + 1
            if e.t == "item_out" then
                local r = returns.byEntry[e]
                d.itemsOut = d.itemsOut + (e.qty or 1)
                d.kept = d.kept + (e.qty or 1) - (r and r.returned or 0)
            elseif e.t == "item_in" then d.itemsIn = d.itemsIn + (e.qty or 1)
            elseif e.t == "gold_in" then d.goldIn = d.goldIn + (e.amount or 0)
            elseif e.t == "gold_out" then d.goldOut = d.goldOut + (e.amount or 0)
            elseif e.t == "join" or e.t == "app_ok" then d.joined = d.joined + 1
            elseif e.t == "leave" or e.t == "kick" then d.left = d.left + 1
            end
        end
        self:SortList(out, {
            day = function(d) return d.day end,
            count = function(d) return d.count end,
            itemsOut = function(d) return d.itemsOut end,
            kept = function(d) return d.kept end,
            itemsIn = function(d) return d.itemsIn end,
            goldIn = function(d) return d.goldIn end,
            goldOut = function(d) return d.goldOut end,
            joined = function(d) return d.joined end,
        })
        return out
    end)
end

local function Number(n)
    return ZO_CommaDelimitNumber(n or 0)
end

function HT:Rows()
    local view = self:View()
    local cat = self.filter.cat
    local rows = {}
    if view == "taken" then
        for _, m in ipairs(self:TakenList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            local keptColor = m.kept > 0 and COLOR_OUT or COLOR_IN
            rows[#rows + 1] = GT.Report.AddMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", ColoredItem(m.link),
                    string.format("%s (%d)", Number(m.taken), m.stacks), Number(m.back), keptColor .. Number(m.kept) .. "|r",
                    Number(m.gave), COLOR_SUB .. ShortDate(m.last) .. "|r" },
                tooltip = string.format("%s, %s\n%s\nTook %s in %d %s, put back %s, kept %s.\nOther deposits of it: %s\nLast: %s\nPut back counts within %dh of the withdrawal.",
                    m.who, U.GuildName(m.g), ItemName(m.link), Number(m.taken), m.stacks, m.stacks == 1 and "stack" or "stacks",
                    Number(m.back), Number(m.kept), Number(m.gave), U.FormatDate(m.last), GT:GuildSettings(self.log, m.g).returnHours),
            }, self:MenuItems({ who = m.who, g = m.g, t = "item_out" }))
        end
    elseif view == "members" then
        for _, m in ipairs(self:MemberList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = GT.Report.AddMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", Number(m.stacks),
                    (m.whole + m.part > 0) and string.format("%s%d whole|r, %d partly", COLOR_IN, m.whole, m.part) or "",
                    string.format("%s / %s", Number(m.itemsOut), Number(m.itemsIn)),
                    U.FormatGold(m.goldOut), U.FormatGold(m.goldIn), Number(m.count) },
                tooltip = string.format("%s, %s\nStacks put back whole: %d\nStacks put back partly used: %d\nLast activity: %s",
                    m.who, U.GuildName(m.g), m.whole, m.part, U.FormatDate(m.last)),
            }, self:MenuItems({ who = m.who, g = m.g, t = "member" }))
        end
    elseif view == "days" then
        for _, d in ipairs(self:DayList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = {
                cells = { os.date("%Y-%m-%d %a", d.day), Number(d.count), Number(d.itemsOut),
                    (d.kept > 0 and COLOR_OUT or "") .. Number(d.kept) .. (d.kept > 0 and "|r" or ""),
                    Number(d.itemsIn), U.FormatGold(d.goldIn), U.FormatGold(d.goldOut),
                    string.format("%d / %d", d.joined, d.left) },
                tooltip = os.date("%A %Y-%m-%d", d.day),
            }
        end
    elseif view == "sellers" then
        for _, m in ipairs(self:SellerList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = GT.Report.AddMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", Number(m.count), Number(m.items),
                    U.FormatGold(m.gold), U.FormatGold(m.tax), COLOR_SUB .. ShortDate(m.last) .. "|r" },
                tooltip = string.format("%s, %s\n%d sales, %s items, %s paid, %s tax\nLast sale: %s", m.who, U.GuildName(m.g),
                    m.count, Number(m.items), U.FormatGold(m.gold), U.FormatGold(m.tax), U.FormatDate(m.last)),
            }, self:MenuItems({ who = m.who, g = m.g, t = "sale" }))
        end
    else
        local returns = self.log:GetReturns()
        for _, e in ipairs(self:EventList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            local date, guild = COLOR_SUB .. ShortDate(e.ts) .. "|r", COLOR_SUB .. U.GuildName(e.g) .. "|r"
            local who = (e.who and e.who ~= "") and e.who or (COLOR_DIM .. "the guild|r")
            local cells
            if cat == "trader" then
                cells = { date, guild, who, e.target or "", string.format("%dx %s", e.qty or 1, ColoredItem(e.link)),
                    U.FormatGold(e.amount), COLOR_SUB .. U.FormatGold(e.tax) .. "|r" }
            elseif TEXT_CATS[cat] then
                cells = { date, guild, who, e.text or Details(e) }
            else
                cells = { date, guild, who, ColoredWhat(e), Details(e), self:Notes(e, returns) }
            end
            rows[#rows + 1] = GT.Report.AddMenu({
                cells = cells,
                tooltip = self:Tooltip(e, returns),
            }, self:MenuItems(e))
        end
    end
    return rows
end

-- Top line --------------------------------------------------------------------------------

function HT:FilterWords()
    local f = self.filter
    local cat = CAT_BY_ID[f.cat]
    local choice = FindChoice(TYPE_CHOICES[f.cat], f.type)
    local _, _, when = self:TimeRange()
    local what = cat.label
    if choice.id ~= "all" then what = what .. ": " .. choice.label end
    return string.format("%s, %s, %s", what, when, GT.Report.GuildsText(self.filter.guildId, "all guilds"))
end

-- The oldest event in the History log, for "Log goes back to".
function HT:OldestLogged()
    return GT.Report:Cached("log:oldest", function()
        local oldest
        for _, e in ipairs(self.log.entries) do
            if GT.Report.GuildShown(self.filter.guildId, e.g) and (not oldest or e.ts < oldest) then oldest = e.ts end
        end
        return oldest
    end)
end

function HT:Summary()
    local f = self.filter
    local view = self:View()
    local count
    if view == "taken" then
        local taken, back = 0, 0
        for _, m in ipairs(self:TakenList()) do taken = taken + m.taken; back = back + m.back end
        count = string.format("%s items taken, %s put back, %s%s kept|r (%d member and item pairs)",
            Number(taken), Number(back), COLOR_OUT, Number(taken - back), #self:TakenList())
    elseif view == "members" then
        count = string.format("%d members", #self:MemberList())
    elseif view == "days" then
        count = string.format("%d days", #self:DayList())
    elseif view == "sellers" then
        count = string.format("%d sellers", #self:SellerList())
    elseif f.cat == "trader" then
        local list, gold, tax = self:Filtered(), 0, 0
        for _, e in ipairs(list) do gold = gold + (e.amount or 0); tax = tax + (e.tax or 0) end
        count = string.format("%s %s, %s paid, %s tax", Number(#list), #list == 1 and "sale" or "sales", U.FormatGold(gold), U.FormatGold(tax))
    else
        local list = self:Filtered()
        count = string.format("%s %s", Number(#list), #list == 1 and "event" or "events")
        if f.cat == "items" and f.type ~= "notback" and f.type ~= "back" then
            local returns, taken, whole, part = self.log:GetReturns(), 0, 0, 0
            for _, e in ipairs(list) do
                if e.t == "item_out" then
                    taken = taken + 1
                    local state = EventLog.ReturnState(returns.byEntry[e])
                    if state == "whole" then whole = whole + 1 elseif state == "partial" then part = part + 1 end
                end
            end
            if taken > 0 then
                count = string.format("%s (%d stacks taken: %d put back whole, %d partly, %d not)", count, taken, whole, part, taken - whole - part)
            end
        end
        if #list > MAX_ROWS_SHOWN then count = count .. string.format(", newest %s shown", Number(MAX_ROWS_SHOWN)) end
    end
    local text = string.format("%s: %s.", self:FilterWords(), count)
    -- 1.34.41: a search left in the box filters every category, so say so up front.
    local search = zo_strtrim(f.search or "")
    if search ~= "" then
        text = string.format("%sOnly events matching \"%s\" (the search box; its X clears it).|r  %s", COLOR_OUT, search, text)
    end
    local categories = self:LiveCategories()
    if #categories > 0 then
        local note = self:LiveNote(self:GuildIds(), categories)
        if note ~= "" then text = text .. "  " .. note end
    end
    if f.cat == "all" or f.cat == "roster" or f.cat == "items" or f.cat == "gold" then
        local oldest = self:OldestLogged()
        if oldest then text = text .. string.format("  %sLog goes back to %s.|r", COLOR_DIM, os.date("%Y-%m-%d", oldest)) end
    end
    return text
end

function HT:EmptyText()
    if not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM) then
        return "Guild history is still loading. Events appear here as LibHistoire delivers them."
    end
    local search = zo_strtrim(self.filter.search or "")
    if search ~= "" then
        return string.format("Nothing here matches the search \"%s\". Click the X in the search box at the top to see everything.", search)
    end
    return "No events match. Try another category, a longer time, another guild, or clear the search."
end

-- Category row and drop-downs ---------------------------------------------------------------

local function Menu(button, entries, current, onPick)
    ClearMenu()
    for _, entry in ipairs(entries) do
        AddCustomMenuItem(GT.Report.Pick(entry.label, entry.id == current), function() onPick(entry) end)
    end
    ShowMenu(button)
end

-- 2026.12.11.08 (Albert: "the mini tabs just clutter up the place"): the category row is one
-- drop-down now, first in the footer. Auto shows its count of new entries.
function HT:CategoryButton()
    local n = GT.AutoLog:CountNew()
    local choices = {}
    for _, cat in ipairs(CATS) do
        local c = { id = cat.id, label = cat.label }
        if cat.id == "auto" and n > 0 then c.label = string.format("Auto (%d new)", n) end
        choices[#choices + 1] = c
    end
    return GT.Report.ChoiceButton("Category: ", choices, self.filter.cat,
        function()
            local lines = { "Which part of the guild history to show. Click to pick:" }
            for _, cat in ipairs(CATS) do lines[#lines + 1] = cat.label .. ": " .. cat.tip end
            return table.concat(lines, "\n\n")
        end,
        function(id) self:SetCategory(id) end)
end

-- Quick views: one click sets every filter for a common question.
local QUICK = {
    { label = "Withdrawals not put back (7 days)", tip = "Bank items taken and never put back, last 7 days.",
      set = { cat = "items", type = "notback", when = "7", view = "events" } },
    { label = "Taken / put back summary (7 days)", tip = "Per member and item: taken, put back, kept. Biggest keepers first.",
      set = { cat = "items", type = "all", when = "7", view = "taken" } },
    { label = "Taken / put back summary (30 days)", tip = "The same over 30 days.",
      set = { cat = "items", type = "all", when = "30", view = "taken" } },
    { label = "Gold deposits (7 days)", tip = "Who put gold in the bank this week (dues, raffle tickets, donations).",
      set = { cat = "gold", type = "in", when = "7", view = "events" } },
    { label = "Gold deposits per member (30 days)", tip = "Gold in and out per member over 30 days.",
      set = { cat = "gold", type = "in", when = "30", view = "members" } },
    { label = "Joined (7 days)", tip = "Everyone who joined in the last 7 days.",
      set = { cat = "roster", type = "join", when = "7", view = "events" } },
    { label = "Left and kicked (30 days)", tip = "Leaves and kicks, last 30 days.",
      set = { cat = "roster", type = "all", when = "30", view = "days" } },
    { label = "Promotions and demotions (30 days)", tip = "Rank changes, last 30 days.",
      set = { cat = "roster", type = "ranks", when = "30", view = "events" } },
    { label = "Kicks and blacklist (90 days)", tip = "Kicks and blacklist changes, last 90 days.",
      set = { cat = "roster", type = "kickbl", when = "90", view = "events" } },
    { label = "Trader bids and hires (90 days)", tip = "The guild's hired trader bids, hires and refunds.",
      set = { cat = "gold", type = "trader", when = "90", view = "events" } },
    { label = "Trader sales today", tip = "Every sale at the guild's trader today.",
      set = { cat = "trader", type = "all", when = "today", view = "events" } },
    { label = "Bank activity per day (30 days)", tip = "Items and gold in and out, day by day.",
      set = { cat = "all", type = "all", when = "30", view = "days" } },
}

function HT:QuickTip()
    local lines = { "Ready-made setups for common questions. Click to pick one:" }
    for i, q in ipairs(QUICK) do lines[#lines + 1] = string.format("%d. %s", i, q.label) end
    lines[#lines + 1] = "At the bottom: Clear filters (back to All, last 7 days) and Reload from LibHistoire."
    return table.concat(lines, "\n")
end

function HT:ShowQuickViews(button)
    ClearMenu()
    for _, q in ipairs(QUICK) do
        AddCustomMenuItem(q.label, function() self:ApplyQuick(q) end)
    end
    -- 2026.12.11.08: what the More button had, so the footer keeps room for the drop-downs.
    AddCustomMenuItem("-", function() end)
    AddCustomMenuItem("Clear filters", function()
        self:ResetFilters()
        self:Redraw()
    end)
    if #self:LiveCategories() > 0 then
        AddCustomMenuItem("Reload from LibHistoire", function() self:ReloadLive() end)
    end
    ShowMenu(button)
end

function HT:ApplyQuick(q)
    local f = self.filter
    for k, v in pairs(q.set) do f[k] = v end
    f.sortKey, f.sortDesc = nil, nil
    self:Redraw()
end

-- Footer and export ----------------------------------------------------------------------

function HT:WhenLabel()
    local f = self.filter
    if f.when == "custom" then
        local from, to = self:TimeRange()
        return os.date("%m-%d", from) .. " to " .. os.date("%m-%d", to)
    end
    return FindChoice(WHEN, f.when).label
end

function HT:Footer()
    local f = self.filter
    return {
        { label = "Type: " .. FindChoice(TYPE_CHOICES[f.cat], f.type).label, width = 250,
          filter = true,
          tip = "Which events of " .. CAT_BY_ID[f.cat].label .. " to show. Click to pick.\nThese are the game's own subcategories, plus finer ones (like Withdrawals not put back).",
          fn = function(button)
              Menu(button, TYPE_CHOICES[f.cat], f.type, function(choice)
                  f.type = choice.id
                  self:Redraw()
              end)
          end },
        { label = "When: " .. self:WhenLabel(), width = 180, filter = true,
          tip = "How far back to look. Click to pick, or Pick dates... for exact dates on a calendar.\nEverything kept = as many days as the History log keeps (settings).",
          fn = function(button)
              Menu(button, WHEN, f.when, function(choice)
                  if choice.id == "custom" then
                      self:PickDates()
                  else
                      f.when = choice.id
                      self:Redraw()
                  end
              end)
          end },
        GT.Report.GuildChoiceButton(f.guildId, "Which guilds to show.", function(value) f.guildId = value end, true),
        { label = "View: " .. FindChoice(VIEWS, self:View()).label, width = 180, filter = true,
          tip = function()
              local lines = { "How to show " .. CAT_BY_ID[f.cat].label .. ". Click to pick:" }
              for _, v in ipairs(self:ViewChoices()) do lines[#lines + 1] = v.label .. ": " .. v.tip end
              return table.concat(lines, "\n")
          end,
          fn = function(button) Menu(button, self:ViewChoices(), self:View(), function(v) self:SetView(v.id) end) end },
        { label = "Quick views", width = 130, menu = true, tip = function() return self:QuickTip() end,
          fn = function(button) self:ShowQuickViews(button) end },
    }
end

function HT:ExportLines()
    local view = self:View()
    local cat = self.filter.cat
    local lines = {}
    if view == "taken" then
        lines[1] = "Member\tGuild\tItem\tTaken\tStacks\tPut back\tKept\tOther deposits\tLast"
        for _, m in ipairs(self:TakenList()) do
            lines[#lines + 1] = table.concat({ Clean(m.who), Clean(U.GuildName(m.g)), Clean(ItemName(m.link)), m.taken, m.stacks,
                m.back, m.kept, m.gave, U.FormatDate(m.last) }, "\t")
        end
    elseif view == "members" then
        lines[1] = "Guild\tMember\tStacks withdrawn\tStacks put back whole\tStacks put back partly\tItems withdrawn\tItems deposited\tGold withdrawn\tGold deposited\tEvents\tLast activity"
        for _, m in ipairs(self:MemberList()) do
            lines[#lines + 1] = table.concat({ Clean(U.GuildName(m.g)), Clean(m.who), m.stacks, m.whole, m.part, m.itemsOut, m.itemsIn,
                m.goldOut, m.goldIn, m.count, U.FormatDate(m.last) }, "\t")
        end
    elseif view == "days" then
        lines[1] = "Day\tEvents\tItems taken\tItems kept\tItems given\tGold in\tGold out\tJoined\tLeft or kicked"
        for _, d in ipairs(self:DayList()) do
            lines[#lines + 1] = table.concat({ os.date("%Y-%m-%d", d.day), d.count, d.itemsOut, d.kept, d.itemsIn, d.goldIn, d.goldOut, d.joined, d.left }, "\t")
        end
    elseif view == "sellers" then
        lines[1] = "Seller\tGuild\tSales\tItems sold\tGold\tTax\tLast sale"
        for _, m in ipairs(self:SellerList()) do
            lines[#lines + 1] = table.concat({ Clean(m.who), Clean(U.GuildName(m.g)), m.count, m.items, m.gold, m.tax, U.FormatDate(m.last) }, "\t")
        end
    elseif cat == "trader" then
        lines[1] = "Date\tGuild\tSeller\tBuyer\tItem\tQuantity\tPrice\tTax"
        for _, e in ipairs(self:EventList()) do
            lines[#lines + 1] = table.concat({ U.FormatDate(e.ts), Clean(U.GuildName(e.g)), Clean(e.who), Clean(e.target),
                Clean(ItemName(e.link)), e.qty or "", e.amount or "", e.tax or "" }, "\t")
        end
    elseif TEXT_CATS[cat] then
        lines[1] = "Date\tGuild\tMember\tWhat happened"
        for _, e in ipairs(self:EventList()) do
            lines[#lines + 1] = table.concat({ U.FormatDate(e.ts), Clean(U.GuildName(e.g)), Clean(e.who), Clean(Plain(e.text or Details(e))) }, "\t")
        end
    else
        lines[1] = "Date\tGuild\tEvent\tMember\tTarget\tItem\tQuantity\tGold\tRank\tReturned\tReturned by\tDetails"
        local returns = self.log:GetReturns()
        for _, e in ipairs(self:EventList()) do
            local r, returned, returnedBy = returns.byEntry[e], "", ""
            if e.t == "item_out" then
                returned = r and r.returned or 0
                if r and r.lastTs then returnedBy = U.FormatDate(r.lastTs) end
            elseif e.t == "item_in" and r then
                returned = "put back " .. r.returnQty
            end
            local details = e.text and Plain(e.text) or (e.kiosk or (e.t == "sale" and e.tax and ("tax " .. e.tax)) or "")
            lines[#lines + 1] = table.concat({ U.FormatDate(e.ts), Clean(U.GuildName(e.g)), TypeLabel(e),
                Clean(e.who), Clean(e.target), Clean(e.link and ItemName(e.link) or ""),
                e.qty or "", e.amount or "", Clean(e.rank), returned, returnedBy, Clean(details) }, "\t")
        end
    end
    return lines
end
