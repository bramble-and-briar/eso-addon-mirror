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

local COLOR_OUT = "|c" .. GT.Theme.HEX.WARN
local COLOR_IN = "|c" .. GT.Theme.HEX.GOOD
local COLOR_BAD = "|c" .. GT.Theme.HEX.BAD
local COLOR_SUB = "|c" .. GT.Theme.HEX.SUB
local COLOR_DIM = "|c" .. GT.Theme.HEX.MUTED

-- Categories -------------------------------------------------------------------

-- 2026.12.11.08 (Albert): All first, then A to Z (was the game's order). One Category drop-down.
local CATS = {
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL),
      tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THE_TOOLSET_WATCHES_IN_ONE) },
    { id = "ava", label = GetString(SI_GUILDHISTORYEVENTCATEGORY6),
      tip = GetString(SI_FURYSGUILDTOOLSET_KEEPS_THE_GUILD_CLAIMED_AND_RELEASED) },
    -- 2026.12.11.05 (Albert): the Auto tab is this category now. Its rows, columns and buttons
    -- come from Modules/AutoLog.lua; the Type, When, Guild and View buttons don't apply to it.
    { id = "auto", label = GetString(SI_FURYSGUILDTOOLSET_AUTO),
      tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THE_TOOLSET_DID_BY_ITSELF) },
    { id = "gold", label = GetString(SI_FURYSGUILDTOOLSET_BANK_GOLD_2),
      tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITED_AND_WITHDRAWN_PLUS_HIRED) },
    { id = "items", label = GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS_2),
      tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_DEPOSITED_IN_AND_WITHDRAWN_FROM) },
    { id = "activity", label = GetString(SI_GUILDHISTORYEVENTCATEGORY5),
      tip = GetString(SI_FURYSGUILDTOOLSET_CHANGES_TO_THE_GUILD_ITSELF_LIKE) },
    { id = "roster", label = GetString(SI_GUILDHISTORYEVENTCATEGORY0),
      tip = GetString(SI_FURYSGUILDTOOLSET_JOINS_LEAVES_KICKS_INVITES_APPLICATIONS_PROMOTIO) },
    { id = "trader", label = GetString(SI_GUILDHISTORYEVENTCATEGORY3),
      tip = GetString(SI_FURYSGUILDTOOLSET_EVERY_SALE_AT_THE_GUILD_S) },
    { id = "milestone", label = GetString(SI_GUILDHISTORYEVENTCATEGORY4),
      tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THE_GUILD_HAS_UNLOCKED_AS) },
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
    all = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING) } },
    roster = {
        { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL_ROSTER_EVENTS) },
        { id = "join", label = GetString(SI_FURYSGUILDTOOLSET_JOINED), types = Set("join") },
        { id = "leave", label = GetString(SI_FURYSGUILDTOOLSET_LEFT_2), types = Set("leave") },
        { id = "kick", label = GetString(SI_FURYSGUILDTOOLSET_KICKED), types = Set("kick") },
        { id = "invite", label = GetString(SI_FURYSGUILDTOOLSET_INVITED), types = Set("invite") },
        { id = "apps", label = GetString(SI_GUILD_RECRUITMENT_CATEGORY_APPLICATIONS), types = Set("app_ok", "app_no") },
        { id = "ranks", label = GetString(SI_FURYSGUILDTOOLSET_PROMOTIONS_AND_DEMOTIONS), types = Set("promote", "demote") },
        { id = "promote", label = GetString(SI_FURYSGUILDTOOLSET_PROMOTED), types = Set("promote") },
        { id = "demote", label = GetString(SI_FURYSGUILDTOOLSET_DEMOTED), types = Set("demote") },
        { id = "kickbl", label = GetString(SI_FURYSGUILDTOOLSET_KICKS_AND_BLACKLIST), types = Set("kick", "bl_add", "bl_remove") },
        { id = "blacklist", label = GetString(SI_GUILD_RECRUITMENT_CATEGORY_BLACKLIST), types = Set("bl_add", "bl_remove") },
    },
    items = {
        { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_DEPOSITS_AND_WITHDRAWALS) },
        { id = "in", label = GetString(SI_GUILDHISTORYEVENTSUBCATEGORY1), types = Set("item_in") },
        { id = "out", label = GetString(SI_GUILDHISTORYEVENTSUBCATEGORY2), types = Set("item_out") },
        { id = "notback", label = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWALS_NOT_PUT_BACK), types = Set("item_out"),
          test = function(e, returns) return ReturnStateOf(e, returns) == "none" end },
        { id = "back", label = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWALS_PUT_BACK), types = Set("item_out"),
          test = function(e, returns) return ReturnStateOf(e, returns) ~= "none" end },
    },
    gold = {
        { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING) },
        { id = "in", label = GetString(SI_GUILDHISTORYEVENTSUBCATEGORY1), types = Set("gold_in") },
        { id = "out", label = GetString(SI_GUILDHISTORYEVENTSUBCATEGORY2), types = Set("gold_out") },
        { id = "trader", label = GetString(SI_FURYSGUILDTOOLSET_HIRED_TRADER_BIDS_HIRES_REFUNDS), types = Set("kiosk_bid", "kiosk_buy", "kiosk_refund") },
        { id = "heraldry", label = GetString(SI_WINDOW_TITLE_GUILD_HERALDRY), types = Set("heraldry") },
    },
    activity = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING) } },
    milestone = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING) } },
    trader = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL_SALES) } },
    ava = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING) } },
    auto = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING) } },
}

local WHEN = {
    { id = "today", label = GetString(SI_FURYSGUILDTOOLSET_TODAY) },
    { id = "1", label = GetString(SI_FURYSGUILDTOOLSET_LAST_24_HOURS), days = 1 },
    { id = "7", label = GetString(SI_FURYSGUILDTOOLSET_LAST_7_DAYS), days = 7 },
    { id = "30", label = GetString(SI_FURYSGUILDTOOLSET_LAST_30_DAYS), days = 30 },
    { id = "90", label = GetString(SI_FURYSGUILDTOOLSET_LAST_90_DAYS), days = 90 },
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_KEPT) },
    { id = "custom", label = GetString(SI_FURYSGUILDTOOLSET_PICK_DATES) },
}

local VIEWS = {
    { id = "events", label = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), tip = GetString(SI_FURYSGUILDTOOLSET_ONE_ROW_PER_EVENT_NEWEST_FIRST) },
    { id = "taken", label = GetString(SI_FURYSGUILDTOOLSET_TAKEN_PUT_BACK),
      tip = GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS_SUMMED_UP_PER_MEMBER) },
    { id = "members", label = GetString(SI_FURYSGUILDTOOLSET_BY_MEMBER), tip = GetString(SI_FURYSGUILDTOOLSET_TOTALS_PER_MEMBER_FOR_EVERYTHING_THE) },
    { id = "days", label = GetString(SI_FURYSGUILDTOOLSET_BY_DAY), tip = GetString(SI_FURYSGUILDTOOLSET_ONE_ROW_PER_DAY_EVENTS_ITEMS) },
}

VIEWS[#VIEWS + 1] = { id = "sellers", label = GetString(SI_FURYSGUILDTOOLSET_BY_SELLER), tip = GetString(SI_FURYSGUILDTOOLSET_TRADER_SALES_PER_SELLER_HOW_MANY) }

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
        return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_THE_HISTORY_LOG))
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
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_HISTORY_OF_YOUR_TICKED),
        title = function()
            local n = GT.AutoLog:CountNew()
            return n > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_HISTORY_NEW), n) or GetString(SI_FURYSGUILDTOOLSET_HISTORY)
        end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_HISTORY_OF_THE_GUILDS),
            GetString(SI_FURYSGUILDTOOLSET_THE_DROP_DOWNS_NEXT_TO_IT),
            GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS_MATCH_EVERY_WITHDRAWAL_WITH),
            GetString(SI_FURYSGUILDTOOLSET_EXPORT_COPY_GIVES_YOU_THE_SAME),
        },
        emptyText = function()
            if self:IsAuto() and #GT.AutoLog.sv.entries > 0 then return GetString(SI_FURYSGUILDTOOLSET_NOTHING_HERE_MATCHES_SHOW_GUILD_AND) end
            if self:IsAuto() then return GetString(SI_FURYSGUILDTOOLSET_NOTHING_HAS_BEEN_DONE_AUTOMATICALLY_AUTO) end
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
            return GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_SHOW_THE_AUTOMATIC_ACTIONS)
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
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_N1_AUTOMATIC_ACTION_TO_REVIEW), newest)
    else
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS_TO_REVIEW_NEWEST), n, newest)
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_NEW_TEXT_CLICK_HERE_TO_SHOW_IT), text)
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
    if f.when == "all" then return self:KeptSince(), now + 1, GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_KEPT_2) end
    if f.when == "custom" then
        local from, to = f.from or (now - 7 * 86400), f.to or now
        return from, to, string.format(GetString(SI_FURYSGUILDTOOLSET_TO_3), U.ShownDate(from), U.ShownDate(to))
    end
    local choice = FindChoice(WHEN, f.when)
    return now - choice.days * 86400, now + 1, zo_strlower(choice.label)
end

function HT:PickDates()
    local now = GetTimeStamp()
    local f = self.filter
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_HISTORY_SHOW_EVENTS_FROM),
        what = GetString(SI_FURYSGUILDTOOLSET_FROM),
        value = f.from or DayStart(now - 7 * 86400),
        check = function(ts)
            if ts > now then return GetString(SI_FURYSGUILDTOOLSET_THAT_S_IN_THE_FUTURE_PICK) end
        end,
        okText = GetString(SI_FURYSGUILDTOOLSET_NEXT),
        okTip = GetString(SI_FURYSGUILDTOOLSET_EVENTS_FROM_THIS_DATE_AND_TIME),
        onPick = function(from)
            GT.DatePicker:Open({
                title = GetString(SI_FURYSGUILDTOOLSET_HISTORY_SHOW_EVENTS_UNTIL),
                what = GetString(SI_FURYSGUILDTOOLSET_UNTIL),
                value = math.max(f.to or now, from + 3600),
                min = from,
                check = function(ts)
                    if ts <= from then return GetString(SI_FURYSGUILDTOOLSET_THAT_S_BEFORE_THE_START_YOU) end
                end,
                okText = GetString(SI_FURYSGUILDTOOLSET_SHOW_2),
                okTip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_EVENTS_BETWEEN_THE_TWO),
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
            [GUILD_HISTORY_EVENT_CATEGORY_ACTIVITY] = GetString(SI_GUILDHISTORYEVENTCATEGORY5),
            [GUILD_HISTORY_EVENT_CATEGORY_MILESTONE] = GetString(SI_GUILDHISTORYEVENTCATEGORY4),
            [GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY] = GetString(SI_FURYSGUILDTOOLSET_HIRED_TRADER_AND_HERALDRY),
            [GUILD_HISTORY_EVENT_CATEGORY_TRADER] = GetString(SI_FURYSGUILDTOOLSET_TRADER_SALES_2),
            [GUILD_HISTORY_EVENT_CATEGORY_AVA_ACTIVITY] = GetString(SI_GUILDHISTORYEVENTCATEGORY6),
        }
    end
    return CATEGORY_NAME[category] or GetString(SI_FURYSGUILDTOOLSET_HISTORY_2)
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
        rec.loading, rec.note = false, GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_IS_STILL_STARTING)
        rec.loadedAt = now - LIVE_MAX_AGE + 10   -- try again soon
        return
    end
    if LibHistoire:IsGuildHistorySystemDisabled() then
        rec.loading, rec.note = false, GetString(SI_FURYSGUILDTOOLSET_THE_GAME_HAS_GUILD_HISTORY_TURNED)
        return
    end
    local processor = LibHistoire:CreateGuildHistoryProcessor(guildId, category, GT.name)
    if not processor then
        rec.loading, rec.note = false, GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_HAS_NOTHING_SAVED_YET)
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
        if not rec.complete then rec.note = GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_LOST_ITS_SAVED_RANGE_QUICK) end
        self:Changed()
    end)
    if not started then
        rec.loading, rec.note = false, GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_IS_BUSY_CLICK_RELOAD)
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
                missing[#missing + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_IN_4), CategoryName(category), U.GuildName(guildId), rec.note)
            end
        end
    end
    local parts = {}
    local names = {}
    for name in pairs(loading) do names[#names + 1] = name end
    table.sort(names)
    if #names > 0 then parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_READING_NAMES_FROM_LIBHISTOIRE), table.concat(names, ", ")) end
    if #missing > 0 then
        parts[#parts + 1] = COLOR_DIM .. missing[1] .. (#missing > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_HOVER_FOR_ALL), #missing - 1) or "") .. "|r"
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
    local list, live = {}, {}

    local function Consider(e, into)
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
        into[#into + 1] = e
    end

    -- 2026.12.22.01 (ESO Profiler: sorting the whole log on every redraw took a quarter of a
    -- second): the log comes newest first from EventLog:NewestFirst (sorted once per change),
    -- so only the events read live from the game are sorted, then the two lists are merged.
    for _, e in ipairs(self.log:NewestFirst()) do Consider(e, list) end
    local categories = self:LiveCategories()
    self:EnsureLive(guildIds, categories, since)
    for _, category in ipairs(categories) do
        for _, g in ipairs(guildIds) do
            local rec = self.live[g .. ":" .. category]
            if rec then
                for _, e in ipairs(rec.list) do Consider(e, live) end
            end
        end
    end
    if #live == 0 then return list end
    table.sort(live, EventLog.Newer)
    local merged, i, j = {}, 1, 1
    while i <= #list or j <= #live do
        local a, b = list[i], live[j]
        if b == nil or (a ~= nil and EventLog.Newer(a, b)) then
            merged[#merged + 1] = a
            i = i + 1
        else
            merged[#merged + 1] = b
            j = j + 1
        end
    end
    return merged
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
        return string.format(GetString(SI_FURYSGUILDTOOLSET_X_TO_FOR), e.qty or 1, ColoredItem(e.link), e.target or "?", U.FormatGold(e.amount))
    elseif t == "promote" or t == "demote" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_TO_5), e.target or "?", e.rank or "?")
    elseif e.text then
        return e.text
    elseif e.target and e.target ~= e.who then
        return e.target
    end
    return ""
end

-- Full sentence, for the hover text.
local function Sentence(e)
    local who = (e.who and e.who ~= "") and e.who or GetString(SI_FURYSGUILDTOOLSET_THE_GUILD)
    if e.text then return Plain(e.text) end
    local details = Plain(Details(e))
    if e.t == "sale" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_2), who, details)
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
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_4), COLOR_SUB, r.returnQty)
    elseif e.t == "sale" and e.tax then
        parts[#parts + 1] = COLOR_SUB .. string.format(GetString(SI_FURYSGUILDTOOLSET_TAX_AMOUNT), U.FormatGold(e.tax)) .. "|r"
    end
    return table.concat(parts, "  ")
end

function HT:Tooltip(e, returns)
    local lines = { Sentence(e), U.GuildName(e.g), U.ShownDate(e.ts) }
    local r = returns.byEntry[e]
    if e.t == "item_out" then
        local state = EventLog.ReturnState(r)
        if state == "whole" then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_WHOLE_BY), COLOR_IN, r.returned, U.ShownDate(r.lastTs))
        elseif state == "partial" then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_OF_BY_USED_OR), COLOR_OUT, r.returned, r.taken,
                U.ShownDate(r.lastTs), r.taken - r.returned)
        else
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_NOT_PUT_BACK_WITHIN_H), GT:GuildSettings(self.log, e.g).returnHours)
        end
    elseif e.t == "item_in" and r then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_OF_AN_EARLIER_WITHDRAWAL), r.returnQty)
    elseif e.t == "sale" then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SELLER_BUYER_TAX), e.who ~= "" and e.who or "?", e.target or "?", U.FormatGold(e.tax))
    end
    if e.live then lines[#lines + 1] = COLOR_DIM .. GetString(SI_FURYSGUILDTOOLSET_READ_FROM_LIBHISTOIRE_S_SAVED_HISTORY) end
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
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_SHOW_ALL_HISTORY_OF_NAME), name),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_SETS_THIS_TAB_TO_ALL_SEARCHING_FOR), name),
            fn = function() self:ShowMember(name) end }
        local hoppers = GT:GetModule("hoppers")
        if not hoppers:GetWatch(name) then
            items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_NAME_TO_THE_WATCHLIST), name),
                tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_THEM_ON_YOUR_WATCHLIST_SHOWN),
                fn = function()
                    hoppers:AddWatch(name, e.ts and (Plain(Sentence(e)) .. " (" .. U.FormatDate(e.ts) .. ")") or "")   -- summary rows have no single event to quote
                    U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ON_THE_WATCHLIST_NOW), name)
                end }
        end
    end
    if e.t == "item_out" or e.t == "item_in" or e.t == "gold_out" or e.t == "gold_in" then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_OPEN_BANK_TAB), tip = GetString(SI_FURYSGUILDTOOLSET_SWITCHES_TO_THE_BANK_TAB),
            fn = function() GT.Report:SelectTab("bank") end }
    end
    return items
end

-- Views --------------------------------------------------------------------------------

local EVENT_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_DATE), width = 112, sort = "date", tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_LOCAL_TIME_HOVER_A_ROW) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "member", tip = GetString(SI_FURYSGUILDTOOLSET_WHO_DID_IT_THE_SELLER_FOR) },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHAT), width = 150, sort = "what" },
    { title = GetString(SI_FURYSGUILDTOOLSET_DETAILS), width = 380, sort = "item", tip = GetString(SI_FURYSGUILDTOOLSET_THE_ITEM_THE_GOLD_THE_MEMBER) },
    { title = GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_NOTES), width = 170, tip = GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS_WHETHER_A_WITHDRAWAL_WAS) },
}

local TAKEN_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_LIBFURY_W_ITEM), width = 290, sort = "item" },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAKEN), width = 90, sort = "taken", tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_WITHDRAWN_STACKS_IN_BRACKETS) },
    { title = GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), width = 90, sort = "back", tip = GetString(SI_FURYSGUILDTOOLSET_OF_THOSE_HOW_MANY_THE_SAME) },
    { title = GetString(SI_FURYSGUILDTOOLSET_KEPT), width = 90, sort = "kept", tip = GetString(SI_FURYSGUILDTOOLSET_TAKEN_MINUS_PUT_BACK_WHAT_THEY) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GAVE), width = 90, sort = "gave", tip = GetString(SI_FURYSGUILDTOOLSET_OTHER_DEPOSITS_OF_THIS_ITEM_BY) },
    { title = GetString(SI_FURYSGUILDTOOLSET_LAST), width = 112, sort = "date" },
}

local MEMBER_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_STACKS_TAKEN), width = 100, sort = "stacks" },
    { title = GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), width = 130, sort = "back", tip = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWALS_PUT_BACK_WHOLE_AND_PARTLY) },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN_GIVEN), width = 150, sort = "items" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_OUT), width = 120, sort = "goldOut" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_IN), width = 120, sort = "goldIn" },
    { title = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), width = 80, sort = "count", tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THEY_DID_THAT_THE_FILTERS) },
}

local DAY_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_DAY_2), width = 112, sort = "day" },
    { title = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), width = 80, sort = "count" },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN), width = 110, sort = "itemsOut" },
    { title = GetString(SI_FURYSGUILDTOOLSET_KEPT), width = 90, sort = "kept", tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN_THAT_DAY_AND_NOT) },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_GIVEN), width = 110, sort = "itemsIn" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_IN), width = 120, sort = "goldIn" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_OUT), width = 120, sort = "goldOut" },
    { title = GetString(SI_FURYSGUILDTOOLSET_JOINED_LEFT), width = 130, sort = "joined", tip = GetString(SI_FURYSGUILDTOOLSET_JOINS_AND_ACCEPTED_APPLICATIONS_LEAVES_AND) },
}

-- Trader sales and the text-only categories get columns of their own, like the game shows them.
local TEXT_CATS = { milestone = true, activity = true, ava = true }

local TRADER_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_DATE), width = 112, sort = "date" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_SELLER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_BUYER), width = 150, sort = "buyer" },
    { title = GetString(SI_LIBFURY_W_ITEM), width = 340, sort = "item" },
    { title = GetString(SI_FURYSGUILDTOOLSET_PRICE), width = 110, sort = "price" },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 90, sort = "tax", tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_THE) },
}

local TEXT_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_DATE), width = 112, sort = "date" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHAT_HAPPENED), width = 700, sort = "item", tip = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_S_OWN_WORDS_FOR) },
}

local SELLER_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_SELLER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 90, sort = "count" },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_SOLD), width = 100, sort = "items" },
    { title = GetString(SI_LIBFURY_W_GOLD), width = 140, sort = "gold", tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_BUYERS_PAID_IN_TOTAL) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 110, sort = "tax", tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_SHARE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_LAST_SALE), width = 112, sort = "date" },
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
    -- 2026.12.23.05 (full review D2: the sort text was worked out again for every comparison,
    -- about 700,000 times for 20,000 events). Once per entry now; the list is dropped after.
    local keyOf = {}
    for _, entry in ipairs(list) do keyOf[entry] = get(entry) end
    table.sort(list, function(a, b)
        local va, vb = keyOf[a], keyOf[b]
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
    return LibFury.Num(n or 0)
end

-- 2026.12.22.01 (ESO Profiler): whether MenuItems(e) has anything, without building it. The
-- menus (and the events' tooltips) are worked out when you right-click or hover a row, not
-- for all 2,000 rows on every redraw.
local function HasMenu(e)
    return (e.who and e.who ~= "") or (e.target and e.target ~= "")
        or e.t == "item_out" or e.t == "item_in" or e.t == "gold_out" or e.t == "gold_in"
end

function HT:Rows()
    local view = self:View()
    local cat = self.filter.cat
    local rows = {}
    if view == "taken" then
        for _, m in ipairs(self:TakenList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            local keptColor = m.kept > 0 and COLOR_OUT or COLOR_IN
            rows[#rows + 1] = GT.Report.AddLazyMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", ColoredItem(m.link),
                    string.format("%s (%d)", Number(m.taken), m.stacks), Number(m.back), keptColor .. Number(m.kept) .. "|r",
                    Number(m.gave), COLOR_SUB .. ShortDate(m.last) .. "|r" },
                tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_TOOK_IN_STACKS_PUT_BACK_KEPT),
                    m.who, U.GuildName(m.g), ItemName(m.link), Number(m.taken), string.format(GetString(m.stacks == 1 and SI_FURYSGUILDTOOLSET_N_STACK_ONE or SI_FURYSGUILDTOOLSET_N_STACKS_MANY), m.stacks),
                    Number(m.back), Number(m.kept), Number(m.gave), U.ShownDate(m.last), GT:GuildSettings(self.log, m.g).returnHours),
            }, function() return self:MenuItems({ who = m.who, g = m.g, t = "item_out" }) end, HasMenu({ who = m.who, t = "item_out" }))
        end
    elseif view == "members" then
        for _, m in ipairs(self:MemberList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = GT.Report.AddLazyMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", Number(m.stacks),
                    (m.whole + m.part > 0) and string.format(GetString(SI_FURYSGUILDTOOLSET_WHOLE_PARTLY_2), COLOR_IN, m.whole, m.part) or "",
                    string.format("%s / %s", Number(m.itemsOut), Number(m.itemsIn)),
                    U.FormatGold(m.goldOut), U.FormatGold(m.goldIn), Number(m.count) },
                tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_STACKS_PUT_BACK_WHOLE_STACKS_PUT),
                    m.who, U.GuildName(m.g), m.whole, m.part, U.ShownDate(m.last)),
            }, function() return self:MenuItems({ who = m.who, g = m.g, t = "member" }) end, HasMenu({ who = m.who, t = "member" }))
        end
    elseif view == "days" then
        for _, d in ipairs(self:DayList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = {
                cells = { GT.Theme.OsDate("%Y-%m-%d %a", d.day), Number(d.count), Number(d.itemsOut),
                    (d.kept > 0 and COLOR_OUT or "") .. Number(d.kept) .. (d.kept > 0 and "|r" or ""),
                    Number(d.itemsIn), U.FormatGold(d.goldIn), U.FormatGold(d.goldOut),
                    string.format("%d / %d", d.joined, d.left) },
                tooltip = GT.Theme.OsDate("%A %Y-%m-%d", d.day),
            }
        end
    elseif view == "sellers" then
        for _, m in ipairs(self:SellerList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = GT.Report.AddLazyMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", Number(m.count), Number(m.items),
                    U.FormatGold(m.gold), U.FormatGold(m.tax), COLOR_SUB .. ShortDate(m.last) .. "|r" },
                tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_ITEMS_PAID_TAX_LAST_SALE), m.who, U.GuildName(m.g),
                    m.count, Number(m.items), U.FormatGold(m.gold), U.FormatGold(m.tax), U.ShownDate(m.last)),
            }, function() return self:MenuItems({ who = m.who, g = m.g, t = "sale" }) end, HasMenu({ who = m.who, t = "sale" }))
        end
    else
        local returns = self.log:GetReturns()
        for _, e in ipairs(self:EventList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            local date, guild = COLOR_SUB .. ShortDate(e.ts) .. "|r", COLOR_SUB .. U.GuildName(e.g) .. "|r"
            local who = (e.who and e.who ~= "") and e.who or (COLOR_DIM .. GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_2))
            local cells
            if cat == "trader" then
                cells = { date, guild, who, e.target or "", string.format("%dx %s", e.qty or 1, ColoredItem(e.link)),
                    U.FormatGold(e.amount), COLOR_SUB .. U.FormatGold(e.tax) .. "|r" }
            elseif TEXT_CATS[cat] then
                cells = { date, guild, who, e.text or Details(e) }
            else
                cells = { date, guild, who, ColoredWhat(e), Details(e), self:Notes(e, returns) }
            end
            rows[#rows + 1] = GT.Report.AddLazyMenu({
                cells = cells,
                tooltip = function() return self:Tooltip(e, returns) end,
            }, function() return self:MenuItems(e) end, HasMenu(e))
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
    return string.format("%s, %s, %s", what, when, GT.Report.GuildsText(self.filter.guildId, GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS_2)))
end

-- The oldest event in the History log, for "Log goes back to".
function HT:OldestLogged()
    return GT.Report:Cached("log:oldest", function()
        -- 2026.12.21.07 (profiler): ask GuildShown once per guild, not once per entry (was 0.6 s)
        local oldest, shown = nil, {}
        for _, e in ipairs(self.log.entries) do
            local s = shown[e.g]
            if s == nil then s = GT.Report.GuildShown(self.filter.guildId, e.g); shown[e.g] = s end
            if s and (not oldest or e.ts < oldest) then oldest = e.ts end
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
        count = string.format(GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN_PUT_BACK_KEPT_MEMBER),
            Number(taken), Number(back), COLOR_OUT, Number(taken - back), #self:TakenList())
    elseif view == "members" then
        count = string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_2), #self:MemberList())
    elseif view == "days" then
        count = string.format(GetString(SI_FURYSGUILDTOOLSET_DAYS), #self:DayList())
    elseif view == "sellers" then
        count = string.format(GetString(SI_FURYSGUILDTOOLSET_SELLERS), #self:SellerList())
    elseif f.cat == "trader" then
        local list, gold, tax = self:Filtered(), 0, 0
        for _, e in ipairs(list) do gold = gold + (e.amount or 0); tax = tax + (e.tax or 0) end
        count = string.format(GetString(#list == 1 and SI_FURYSGUILDTOOLSET_PAID_TAX_1_SALE or SI_FURYSGUILDTOOLSET_PAID_TAX_N_SALES), Number(#list), U.FormatGold(gold), U.FormatGold(tax))
    else
        local list = self:Filtered()
        count = string.format(GetString(#list == 1 and SI_FURYSGUILDTOOLSET_N_EVENT_ONE_NUM or SI_FURYSGUILDTOOLSET_N_EVENTS_NUM), Number(#list))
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
                count = string.format(GetString(SI_FURYSGUILDTOOLSET_STACKS_TAKEN_PUT_BACK_WHOLE_PARTLY), count, taken, whole, part, taken - whole - part)
            end
        end
        if #list > MAX_ROWS_SHOWN then count = count .. string.format(GetString(SI_FURYSGUILDTOOLSET_NEWEST_SHOWN), Number(MAX_ROWS_SHOWN)) end
    end
    local text = string.format("%s: %s.", self:FilterWords(), count)
    -- 1.34.41: a search left in the box filters every category, so say so up front.
    local search = zo_strtrim(f.search or "")
    if search ~= "" then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_ONLY_EVENTS_MATCHING_THE_SEARCH_BOX), COLOR_OUT, search, text)
    end
    local categories = self:LiveCategories()
    if #categories > 0 then
        local note = self:LiveNote(self:GuildIds(), categories)
        if note ~= "" then text = text .. "  " .. note end
    end
    if f.cat == "all" or f.cat == "roster" or f.cat == "items" or f.cat == "gold" then
        local oldest = self:OldestLogged()
        if oldest then text = text .. string.format(GetString(SI_FURYSGUILDTOOLSET_LOG_GOES_BACK_TO), COLOR_DIM, os.date("%Y-%m-%d", oldest)) end
    end
    return text
end

function HT:EmptyText()
    if not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM) then
        return GetString(SI_FURYSGUILDTOOLSET_GUILD_HISTORY_IS_STILL_LOADING_EVENTS)
    end
    local search = zo_strtrim(self.filter.search or "")
    if search ~= "" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_NOTHING_HERE_MATCHES_THE_SEARCH_CLICK), search)
    end
    return GetString(SI_FURYSGUILDTOOLSET_NO_EVENTS_MATCH_TRY_ANOTHER_CATEGORY)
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
        if cat.id == "auto" and n > 0 then c.label = string.format(GetString(SI_FURYSGUILDTOOLSET_AUTO_NEW), n) end
        choices[#choices + 1] = c
    end
    return GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_CATEGORY), choices, self.filter.cat,
        function()
            local lines = { GetString(SI_FURYSGUILDTOOLSET_WHICH_PART_OF_THE_GUILD_HISTORY) }
            for _, cat in ipairs(CATS) do lines[#lines + 1] = cat.label .. ": " .. cat.tip end
            return table.concat(lines, "\n\n")
        end,
        function(id) self:SetCategory(id) end)
end

-- Quick views: one click sets every filter for a common question.
local QUICK = {
    { label = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWALS_NOT_PUT_BACK_7_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS_TAKEN_AND_NEVER_PUT),
      set = { cat = "items", type = "notback", when = "7", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_TAKEN_PUT_BACK_SUMMARY_7_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_PER_MEMBER_AND_ITEM_TAKEN_PUT),
      set = { cat = "items", type = "all", when = "7", view = "taken" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_TAKEN_PUT_BACK_SUMMARY_30_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_THE_SAME_OVER_30_DAYS),
      set = { cat = "items", type = "all", when = "30", view = "taken" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITS_7_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_WHO_PUT_GOLD_IN_THE_BANK),
      set = { cat = "gold", type = "in", when = "7", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITS_PER_MEMBER_30_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_IN_AND_OUT_PER_MEMBER),
      set = { cat = "gold", type = "in", when = "30", view = "members" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_JOINED_7_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_EVERYONE_WHO_JOINED_IN_THE_LAST),
      set = { cat = "roster", type = "join", when = "7", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_LEFT_AND_KICKED_30_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_LEAVES_AND_KICKS_LAST_30_DAYS),
      set = { cat = "roster", type = "all", when = "30", view = "days" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_PROMOTIONS_AND_DEMOTIONS_30_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_RANK_CHANGES_LAST_30_DAYS),
      set = { cat = "roster", type = "ranks", when = "30", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_KICKS_AND_BLACKLIST_90_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_KICKS_AND_BLACKLIST_CHANGES_LAST_90),
      set = { cat = "roster", type = "kickbl", when = "90", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_TRADER_BIDS_AND_HIRES_90_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_HIRED_TRADER_BIDS),
      set = { cat = "gold", type = "trader", when = "90", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_TRADER_SALES_TODAY), tip = GetString(SI_FURYSGUILDTOOLSET_EVERY_SALE_AT_THE_GUILD_S_2),
      set = { cat = "trader", type = "all", when = "today", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_BANK_ACTIVITY_PER_DAY_30_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_AND_GOLD_IN_AND_OUT),
      set = { cat = "all", type = "all", when = "30", view = "days" } },
}

function HT:QuickTip()
    local lines = { GetString(SI_FURYSGUILDTOOLSET_READY_MADE_SETUPS_FOR_COMMON_QUESTIONS) }
    for i, q in ipairs(QUICK) do lines[#lines + 1] = string.format("%d. %s", i, q.label) end
    lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_AT_THE_BOTTOM_CLEAR_FILTERS_BACK)
    return table.concat(lines, "\n")
end

function HT:ShowQuickViews(button)
    ClearMenu()
    for _, q in ipairs(QUICK) do
        AddCustomMenuItem(q.label, function() self:ApplyQuick(q) end)
    end
    -- 2026.12.11.08: what the More button had, so the footer keeps room for the drop-downs.
    AddCustomMenuItem("-", function() end)
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_CLEAR_FILTERS), function()
        self:ResetFilters()
        self:Redraw()
    end)
    if #self:LiveCategories() > 0 then
        AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_RELOAD_FROM_LIBHISTOIRE), function() self:ReloadLive() end)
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
        return string.format(GetString(SI_FURYSGUILDTOOLSET_TO_3), os.date("%m-%d", from), os.date("%m-%d", to))
    end
    return FindChoice(WHEN, f.when).label
end

function HT:Footer()
    local f = self.filter
    return {
        { label = string.format(GetString(SI_FURYSGUILDTOOLSET_TYPE_CHOICE), FindChoice(TYPE_CHOICES[f.cat], f.type).label), width = 250,
          filter = true,
          tip = string.format(GetString(SI_FURYSGUILDTOOLSET_WHICH_EVENTS_OF_TO_SHOW), CAT_BY_ID[f.cat].label),
          fn = function(button)
              Menu(button, TYPE_CHOICES[f.cat], f.type, function(choice)
                  f.type = choice.id
                  self:Redraw()
              end)
          end },
        { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_CHOICE), self:WhenLabel()), width = 180, filter = true,
          tip = GetString(SI_FURYSGUILDTOOLSET_HOW_FAR_BACK_TO_LOOK_CLICK),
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
        GT.Report.GuildChoiceButton(f.guildId, GetString(SI_FURYSGUILDTOOLSET_WHICH_GUILDS_TO_SHOW), function(value) f.guildId = value end, true),
        { label = GetString(SI_FURYSGUILDTOOLSET_VIEW_2) .. FindChoice(VIEWS, self:View()).label, width = 180, filter = true,
          tip = function()
              local lines = { string.format(GetString(SI_FURYSGUILDTOOLSET_HOW_TO_SHOW_CATEGORY_CLICK_TO_PICK), CAT_BY_ID[f.cat].label) }
              for _, v in ipairs(self:ViewChoices()) do lines[#lines + 1] = v.label .. ": " .. v.tip end
              return table.concat(lines, "\n")
          end,
          fn = function(button) Menu(button, self:ViewChoices(), self:View(), function(v) self:SetView(v.id) end) end },
        { label = GetString(SI_FURYSGUILDTOOLSET_QUICK_VIEWS), width = 130, menu = true, tip = function() return self:QuickTip() end,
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
