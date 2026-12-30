-- History tab, laid out like the game's own guild history window: categories above the footer,
-- drop-downs in the footer, sortable columns and a search box.

local GT = FurysGuildToolset
local U = GT.Util

local HT = {}
HT.inner = {}   -- what the History tab files share
local I = HT.inner

GT.HistoryTab = HT

local MAX_ROWS_SHOWN = 2000

local COLOR_OUT = "|c" .. GT.Theme.HEX.WARN
local COLOR_DIM = "|c" .. GT.Theme.HEX.MUTED

-- Categories

-- All first, then A to Z (was the game's order). One Category drop-down.
local CATS = {
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL),
      tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THE_TOOLSET_WATCHES_IN_ONE) },
    { id = "ava", label = GetString(SI_GUILDHISTORYEVENTCATEGORY6),
      tip = GetString(SI_FURYSGUILDTOOLSET_KEEPS_THE_GUILD_CLAIMED_AND_RELEASED) },
    -- The Auto tab is this category now. Its rows, columns and buttons come from Modules/AutoLog.lua;
    -- the Type, When, Guild and View buttons don't apply to it.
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

I.EventLog = nil   -- set in HT:Register
local function ReturnStateOf(e, returns)
    return I.EventLog.ReturnState(returns.byEntry[e])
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
        { id = "trader", label = GetString(SI_FURYSGUILDTOOLSET_HIRED_TRADER_BIDS_HIRES_REFUNDS),
            types = Set("kiosk_bid", "kiosk_buy", "kiosk_refund") },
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
    { id = "events", label = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2),
        tip = GetString(SI_FURYSGUILDTOOLSET_ONE_ROW_PER_EVENT_NEWEST_FIRST) },
    { id = "taken", label = GetString(SI_FURYSGUILDTOOLSET_TAKEN_PUT_BACK),
      tip = GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS_SUMMED_UP_PER_MEMBER) },
    { id = "members", label = GetString(SI_FURYSGUILDTOOLSET_BY_MEMBER),
        tip = GetString(SI_FURYSGUILDTOOLSET_TOTALS_PER_MEMBER_FOR_EVERYTHING_THE) },
    { id = "days", label = GetString(SI_FURYSGUILDTOOLSET_BY_DAY), tip = GetString(SI_FURYSGUILDTOOLSET_ONE_ROW_PER_DAY_EVENTS_ITEMS) },
}

VIEWS[#VIEWS + 1] = { id = "sellers", label = GetString(SI_FURYSGUILDTOOLSET_BY_SELLER),
    tip = GetString(SI_FURYSGUILDTOOLSET_TRADER_SALES_PER_SELLER_HOW_MANY) }

-- Each category only offers the views that mean something for it. Bank totals on Customization or
-- Trader were all zeros.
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

-- The first choice (All, Everything or Events) stays on top; the rest of each Type and View list goes
-- A to Z. When keeps its order.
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

-- Helpers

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

local function DayStart(ts)
    local t = os.date("*t", ts)
    t.hour, t.min, t.sec = 0, 0, 0
    return os.time(t)
end

-- Setup

function HT:Register(log)
    I.EventLog = log
    self.log = log
    self.sv = log.sv
    self.live = {}
    self:MigrateFilter()
    self.filter = self.sv.filter
    -- The tab's longer handlers are named local functions, not multi-line table fields (the checker
    -- reads `UpperCaseName = function(` lines as globals).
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
    -- A click on the top line, while it names new automatic actions, shows them.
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
            if self:IsAuto() and #GT.AutoLog.sv.entries > 0 then
                return GetString(SI_FURYSGUILDTOOLSET_NOTHING_HERE_MATCHES_SHOW_GUILD_AND)
            end
            if self:IsAuto() then
                return GetString(SI_FURYSGUILDTOOLSET_NOTHING_HAS_BEEN_DONE_AUTOMATICALLY_AUTO)
            end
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

-- The History tab's "(N new)" counts Auto entries not reviewed yet. On every other category the top
-- line says so first, and a click on it shows them.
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

-- Time range

function HT:KeptSince()
    return GetTimeStamp() - self.sv.keepDays * 86400
end

-- since, before (exclusive) and a few words for the top line.
function HT:TimeRange()
    local f, now = self.filter, GetTimeStamp()
    if f.when == "today" then return DayStart(now), now + 1, "today" end
    if f.when == "all" then
        return self:KeptSince(), now + 1, GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_KEPT_2)
    end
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

I.MAX_ROWS_SHOWN, I.COLOR_OUT, I.COLOR_DIM, I.CATS, I.CAT_BY_ID = MAX_ROWS_SHOWN, COLOR_OUT, COLOR_DIM, CATS, CAT_BY_ID
I.TYPE_CHOICES, I.WHEN, I.VIEWS, I.DEFAULT_SORT, I.FindChoice = TYPE_CHOICES, WHEN, VIEWS, DEFAULT_SORT, FindChoice
I.ItemName, I.Plain, I.DayStart = ItemName, Plain, DayStart
