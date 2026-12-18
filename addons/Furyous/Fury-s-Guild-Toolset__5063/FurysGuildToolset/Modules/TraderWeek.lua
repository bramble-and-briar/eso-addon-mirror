-- Trader week: weekly totals per guild for the guild store and the guild bank, lined up
-- with the guild trader week (it starts when traders change hands on Tuesday).
--
--   Sales:    items sold in the guild store, what they sold for and the tax the guild earned.
--   Trader:   what the week's trader cost: bids placed the week before (they buy this week's
--             trader), minus bids refunded at the trader change, plus traders hired outright.
--   Bank:     gold and items members put in or took out.
--   Members:  per member, what they sold, the tax that made, and what they gave or took.
--
-- All data comes from LibHistoire through its own reader ("weekly"), so on first use it reads
-- the whole look-back period without replaying old events to the alert modules. Only the
-- weekly totals are saved, not the single events.

local GT = FurysGuildToolset
local U = GT.Util

local TraderWeek = GT:RegisterModule("trader", {})
TraderWeek.historyReader = "weekly"

local WEEK = 7 * 86400
-- Used only until the game reports the trader cycle (it reports 0 while the guild system is
-- down): a Tuesday 14:00 UTC trader change.
local KNOWN_FLIP = 1794924000

TraderWeek.defaults = {
    enabled = false,     -- every feature starts turned off on a new install (Albert, 1.3.0)
    keepWeeks = 12,
    -- 2026.12.13.10: weeks, days and detailsDone live in TraderWeek.data, one copy for all your
    -- accounts (see SharedData below), no longer in each account's settings.
    bankGold = {},       -- [guildId] = { amount =, ts = } last count, taken when that guild bank is opened
    flipAnchor = nil,    -- end of a trader week as reported by the game
    filter = { guildId = 0, view = "weeks" },                                        -- Trader tab
    memberFilter = { guildId = 0, weekOffset = 0, sort = "value", desc = true },      -- Member sales tab
}

local WEEK_FIELDS = { "sales", "qty", "value", "tax", "goldIn", "goldInN", "goldOut", "goldOutN", "bids", "refunds",
    "hires", "heraldry", "stacksIn", "qtyIn", "stacksOut", "qtyOut", "joined", "left", "kicked" }

-- 1.34.42: how many trader weeks keep per-item and per-buyer totals (days and hours: every kept week)
local DETAIL_WEEKS = 4

-- 2026.12.13.10 (Albert: store each guild's trader weeks once): the totals of a guild were
-- saved again on every account in that guild, up to three copies of the same 1 MB. Now they
-- sit once per megaserver in FuryGMT_SV[world]["$Shared"].trader, for all your accounts:
--   weeks [guildId] = { [weekStart] = week totals }
--   days [guildId] = { [local midnight] = { n =, q =, v =, x = } }   (1.34.42 sale details)
--   detailsDone [guildId] = true once the sales already counted were read again for the details
--   cursors ["weekly:<LibHistoire key>"] = last event id read (Core/History.lua), so the totals
--   and the place reading got to always travel together.
local function SharedData()
    local world = FuryGMT_SV[GetWorldName()]
    world["$Shared"] = world["$Shared"] or {}
    local shared = world["$Shared"]
    shared.trader = shared.trader or {}
    local data = shared.trader
    data.weeks = data.weeks or {}
    data.days = data.days or {}
    data.detailsDone = data.detailsDone or {}
    data.cursors = data.cursors or {}
    return data
end

-- The guild id in a "weekly:" reader key ("weekly:NA Megaserver/927751/1").
local function CursorGuild(key)
    local id = key:match("^weekly:[^/]*/(%d+)/")
    return id and tonumber(id)
end

-- The newest event id read for a guild in a list of reader places (0 = none).
local function Newest(cursors, guildId)
    local newest = 0
    for key, eventId in pairs(cursors) do
        if type(eventId) == "number" and CursorGuild(key) == guildId and eventId > newest then newest = eventId end
    end
    return newest
end

-- Moves this account's old copy into the shared store. A guild's totals travel with the places
-- reading got to, so nothing is counted twice: the reader goes on from the place saved with the
-- totals that were kept. Of the copies your accounts hold, the one read furthest wins (event ids
-- only grow); an older copy is simply dropped.
local function MoveOldCopy(sv, data)
    local cursors = GT.sv.historyCursor or {}
    local guilds = {}
    for _, list in ipairs({ sv.weeks or {}, sv.days or {}, sv.detailsDone or {} }) do
        for guildId in pairs(list) do guilds[guildId] = true end
    end
    for key in pairs(cursors) do
        local guildId = CursorGuild(key)
        if guildId then guilds[guildId] = true end
    end
    for guildId in pairs(guilds) do
        local mine, theirs = Newest(cursors, guildId), Newest(data.cursors, guildId)
        local stored = theirs > 0 or data.weeks[guildId] ~= nil
        if not stored or mine > theirs then
            data.weeks[guildId] = sv.weeks and sv.weeks[guildId]
            data.days[guildId] = sv.days and sv.days[guildId]
            data.detailsDone[guildId] = sv.detailsDone and sv.detailsDone[guildId]
            for key in pairs(data.cursors) do
                if CursorGuild(key) == guildId then data.cursors[key] = nil end
            end
            for key, eventId in pairs(cursors) do
                if CursorGuild(key) == guildId then data.cursors[key] = eventId end
            end
        end
    end
    for key in pairs(cursors) do
        if key:sub(1, 7) == "weekly:" then cursors[key] = nil end
    end
    sv.weeks, sv.days, sv.detailsDone = nil, nil, nil
end

function TraderWeek:Initialize(sv)
    self.sv = sv
    self.data = SharedData()
    MoveOldCopy(sv, self.data)
    GT.readerCursors = GT.readerCursors or {}
    GT.readerCursors[self.historyReader] = self.data.cursors
    self:Prune()
    self:RegisterTab()
    -- 1.34.67: bank gold is counted only with trader totals turned on (the switch needs a reload).
    if sv.enabled then
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_TraderWeek", EVENT_GUILD_BANK_ITEMS_READY, function() self:CountBankGold() end)
    end
end

-- Midnight (your PC's clock) of the day a timestamp falls on.
function TraderWeek.DayStart(ts)
    local h, m, sec = tonumber(os.date("%H", ts)), tonumber(os.date("%M", ts)), tonumber(os.date("%S", ts))
    return ts - h * 3600 - m * 60 - sec
end

-- Today's sales in a guild (since midnight on your PC's clock): sales, tax, and true once the
-- trader history reader has caught up (false = still reading).
-- 1.34.77: read from the saved per-day totals (data.days, the Trader tab's "Sales per day"), which the
-- regular reader keeps across logins. Before, a separate login pass counted today's sales again,
-- kept them only in memory, and could miss the ones from earlier in the day (Command Center showed
-- "today 0" while guild history showed 8 sales).
function TraderWeek:Today(guildId)
    local d = self.data.days[guildId] and self.data.days[guildId][self.DayStart(GetTimeStamp())]
    return d and d.n or 0, d and d.x or 0, GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_TRADER, guildId, "weekly")
end

-- Sale details (1.34.42) ------------------------------------------------------------------
-- Per trader week: w.items [item name] = { n = sales, q = items, v = sold for, x = tax, l = a link },
-- w.buyers [@name] = { n, v, x }, w.hours [0-23, your PC's clock] = { n, v, x }; and per guild,
-- data.days [local midnight] = { n, q, v, x }. Only for guilds ticked in the guild settings.

TraderWeek.liveIds = {}    -- [guildId] = { [eventId] = true }: sales the regular reader counted this session

local function Add(t, key, info)
    local e = t[key]
    if not e then
        e = { n = 0, q = 0, v = 0, x = 0 }
        t[key] = e
    end
    e.n, e.q, e.v, e.x = e.n + 1, e.q + (info.quantity or 1), e.v + info.price, e.x + info.tax
    return e
end

local function ItemName(link)
    if not link or link == "" then return "?" end
    local name = GetItemLinkName(link)
    return (name and name ~= "") and zo_strformat("<<t:1>>", name) or link
end
TraderWeek.ItemName = ItemName

-- Adds one sale to the details of week w and to the day totals in `days` (both may be scratch
-- tables during the catch-up pass).
function TraderWeek:AddDetails(guildId, info, w, days)
    if not GT:IsAlertGuild(guildId) then return end
    days[guildId] = days[guildId] or {}
    Add(days[guildId], self.DayStart(info.timestampS), info)
    w.hours = w.hours or {}
    Add(w.hours, tonumber(os.date("%H", info.timestampS)), info)
    if self:WeekStart(info.timestampS) >= self:CurrentWeekStart() - (DETAIL_WEEKS - 1) * WEEK then
        w.items, w.buyers = w.items or {}, w.buyers or {}
        local item = Add(w.items, ItemName(info.itemLink), info)
        if not item.l and info.itemLink and info.itemLink ~= "" then item.l = info.itemLink end
        Add(w.buyers, info.buyerDisplayName or "?", info)
    end
end

-- One pass, once per guild, over the sales already counted before 1.34.42 (from LibHistoire's
-- saved history, no server requests), to fill in their details. It collects into scratch tables
-- and adds them only when the pass is complete, so a logout part way just means it runs again.
-- Sales the regular reader counted this session are skipped (they have their details already).
function TraderWeek:StartDetailPass()
    if self.detailStarted or not self.sv.enabled then return end
    self.detailStarted = true
    local lib = LibHistoire
    if lib:IsGuildHistorySystemDisabled() then return end
    for _, guildId in ipairs(U.GetGuildIds()) do
        if not self.data.detailsDone[guildId] and GT:IsAlertGuild(guildId) then self:ReadDetails(lib, guildId) end
    end
end

function TraderWeek:ReadDetails(lib, guildId)
    local processor = lib:CreateGuildHistoryProcessor(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, GT.name)
    if not processor then return end   -- no copy yet: the next login tries again
    local from = self:CurrentWeekStart() - (self.sv.keepWeeks - 1) * WEEK
    local untilTs = GetTimeStamp()
    local weeks, days = {}, {}
    local live = self.liveIds[guildId] or {}
    processor:SetAfterEventTime(from - 1)
    processor:SetNextEventCallback(function(event)
        local info = GT.History.CopyEventInfo(event)
        if info.isRedacted or live[info.eventId] or info.timestampS >= untilTs then return end
        if info.eventType ~= GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD then return end
        local start = self:WeekStart(info.timestampS)
        weeks[start] = weeks[start] or {}
        self:AddDetails(guildId, info, weeks[start], days)
    end)
    processor:SetRegisteredForFutureEventsCallback(function()
        processor:Stop()
        if self.data.detailsDone[guildId] then return end
        self.data.detailsDone[guildId] = true
        local function Merge(into, from)
            for key, e in pairs(from) do
                local t = into[key]
                if not t then
                    into[key] = e
                else
                    t.n, t.q, t.v, t.x = t.n + e.n, t.q + e.q, t.v + e.v, t.x + e.x
                    t.l = t.l or e.l
                end
            end
        end
        for start, found in pairs(weeks) do
            local w = self:GetWeek(guildId, start)
            if w then
                for _, field in ipairs({ "hours", "items", "buyers" }) do
                    if found[field] then
                        w[field] = w[field] or {}
                        Merge(w[field], found[field])
                    end
                end
            end
        end
        self.data.days[guildId] = self.data.days[guildId] or {}
        Merge(self.data.days[guildId], days[guildId] or {})
        GT.Report:RefreshIfShown()
    end)
    processor:Start()
end

function TraderWeek:OnPlayerActivated()
    self:GetFlipAnchor()
    self:NoteTraders()
end

-- Week boundaries ------------------------------------------------------------------

function TraderWeek:GetFlipAnchor()
    local _, endTime = GetGuildKioskCycleTimes()
    if endTime ~= 0 then self.sv.flipAnchor = endTime end
    return self.sv.flipAnchor or KNOWN_FLIP
end

function TraderWeek:WeekStart(ts)
    local anchor = self:GetFlipAnchor()
    return anchor + math.floor((ts - anchor) / WEEK) * WEEK
end

function TraderWeek:CurrentWeekStart()
    return self:WeekStart(GetTimeStamp())
end

local function ShortDate(ts)
    return os.date("%b %d", ts)
end

function TraderWeek:WeekLabel(start)
    local current = self:CurrentWeekStart()
    local range = ShortDate(start) .. " - " .. ShortDate(start + WEEK)
    if start == current then return "This week (" .. range .. ")" end
    if start == current - WEEK then return "Last week (" .. range .. ")" end
    if start == current + WEEK then return "Next week (" .. range .. ")" end
    return range
end

-- Data -------------------------------------------------------------------------------

function TraderWeek:Prune()
    local cutoff = self:CurrentWeekStart() - (self.sv.keepWeeks - 1) * WEEK
    local detailCutoff = self:CurrentWeekStart() - (DETAIL_WEEKS - 1) * WEEK
    for _, weeks in pairs(self.data.weeks) do
        for start, w in pairs(weeks) do
            if start < cutoff then
                weeks[start] = nil
            elseif start < detailCutoff then
                -- 1.34.42: items and buyers are kept for the last few weeks only (they are the big part)
                w.items, w.buyers = nil, nil
            end
        end
    end
    for _, days in pairs(self.data.days or {}) do
        for day in pairs(days) do
            if day < cutoff then days[day] = nil end
        end
    end
end

function TraderWeek:GetWeek(guildId, start, create)
    local weeks = self.data.weeks[guildId]
    if not weeks then
        if not create then return nil end
        weeks = {}
        self.data.weeks[guildId] = weeks
    end
    local w = weeks[start]
    if not w and create then
        w = { members = {}, bidList = {}, refundList = {}, hireList = {} }
        for _, field in ipairs(WEEK_FIELDS) do w[field] = 0 end
        weeks[start] = w
    end
    return w
end

local function Member(w, name)
    local m = w.members[name]
    if not m then
        m = { s = 0, v = 0, x = 0, gi = 0, go = 0, si = 0, qi = 0, so = 0, qo = 0 }
        w.members[name] = m
    end
    return m
end

function TraderWeek:GetHistoryCategories()
    if not self.sv.enabled then return {} end
    return { GUILD_HISTORY_EVENT_CATEGORY_TRADER, GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY,
             GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM, GUILD_HISTORY_EVENT_CATEGORY_ROSTER }
end

function TraderWeek:OnHistoryEvent(guildId, category, info)
    local start = self:WeekStart(info.timestampS)
    if start < self:CurrentWeekStart() - (self.sv.keepWeeks - 1) * WEEK then return end
    local t = info.eventType

    if category == GUILD_HISTORY_EVENT_CATEGORY_TRADER then
        if t ~= GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD then return end
        local w = self:GetWeek(guildId, start, true)
        w.sales = w.sales + 1
        w.qty = w.qty + info.quantity
        w.value = w.value + info.price
        w.tax = w.tax + info.tax
        local m = Member(w, info.sellerDisplayName)
        m.s, m.v, m.x = m.s + 1, m.v + info.price, m.x + info.tax
        self.liveIds[guildId] = self.liveIds[guildId] or {}
        self.liveIds[guildId][info.eventId] = true
        self:AddDetails(guildId, info, w, self.data.days)

    elseif category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then
        if info.currencyType ~= CURT_MONEY then return end
        -- A bid buys next week's trader, so it counts toward next week. Its refund (if the
        -- bid lost) arrives at the trader change, which is the start of that same week.
        local w = self:GetWeek(guildId, (t == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID) and (start + WEEK) or start, true)
        local amount = info.amount
        if t == GUILD_HISTORY_BANKED_CURRENCY_EVENT_DEPOSITED then
            w.goldIn, w.goldInN = w.goldIn + amount, w.goldInN + 1
            local m = Member(w, info.displayName)
            m.gi = m.gi + amount
        elseif t == GUILD_HISTORY_BANKED_CURRENCY_EVENT_WITHDRAWN then
            w.goldOut, w.goldOutN = w.goldOut + amount, w.goldOutN + 1
            local m = Member(w, info.displayName)
            m.go = m.go + amount
        elseif t == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID then
            w.bids = w.bids + amount
            table.insert(w.bidList, { k = info.kioskName, a = amount, who = info.displayName, ts = info.timestampS })
        elseif t == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID_REFUND then
            w.refunds = w.refunds + amount
            table.insert(w.refundList, { k = info.kioskName, a = amount, ts = info.timestampS })
        elseif t == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_PURCHASED then
            w.hires = w.hires + amount
            table.insert(w.hireList, { k = info.kioskName, a = amount, who = info.displayName, ts = info.timestampS })
        elseif t == GUILD_HISTORY_BANKED_CURRENCY_EVENT_HERALDRY_EDITED then
            w.heraldry = w.heraldry + amount
        end

    elseif category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM then
        local w = self:GetWeek(guildId, start, true)
        local m = Member(w, info.displayName)
        if t == GUILD_HISTORY_BANKED_ITEM_EVENT_REMOVED then
            w.stacksOut, w.qtyOut = w.stacksOut + 1, w.qtyOut + info.quantity
            m.so, m.qo = m.so + 1, m.qo + info.quantity
        else
            w.stacksIn, w.qtyIn = w.stacksIn + 1, w.qtyIn + info.quantity
            m.si, m.qi = m.si + 1, m.qi + info.quantity
        end

    elseif category == GUILD_HISTORY_EVENT_CATEGORY_ROSTER then
        local field = (t == GUILD_HISTORY_ROSTER_EVENT_JOIN and "joined") or (t == GUILD_HISTORY_ROSTER_EVENT_LEAVE and "left")
            or (t == GUILD_HISTORY_ROSTER_EVENT_KICKED and "kicked") or nil
        if not field then return end
        local w = self:GetWeek(guildId, start, true)
        w[field] = w[field] + 1
    end
    self.dirty = true
end

function TraderWeek:OnHistoryCaughtUp(category)
    if category == GUILD_HISTORY_EVENT_CATEGORY_TRADER then
        self:StartDetailPass()
    end
    if self.dirty then
        self.dirty = false
        GT.Report:RefreshIfShown()
    end
end

-- Remembers which trader each guild has this week (the game only tells us the current one).
function TraderWeek:NoteTraders()
    local start = self:CurrentWeekStart()
    for _, guildId in ipairs(U.GetGuildIds()) do
        local trader = GetGuildOwnedKioskInfo(guildId)
        if trader then
            self:GetWeek(guildId, start, true).trader = zo_strformat("<<1>>", trader)
        end
    end
end

-- The game only shows a guild bank's gold while that bank is open.
function TraderWeek:CountBankGold()
    local guildId = GetSelectedGuildBankId()
    if not guildId or guildId == 0 then return end
    local amount = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_GUILD_BANK)
    local now = GetTimeStamp()
    self.sv.bankGold[guildId] = { amount = amount, ts = now }
    local w = self:GetWeek(guildId, self:WeekStart(now), true)
    w.bankGold, w.bankGoldTs = amount, now
    GT.Report:RefreshIfShown()
end

local function KioskName(name)
    if not name or name == "" then return nil end
    return zo_strformat("<<1>>", name)
end

-- Sorts out the bids placed for a week's trader. A bid that got a refund (same trader) lost;
-- the rest won, once the trader change has happened. Returns:
--   { bids = { { k, a, who, ts, result = "won" | "lost" | "pending" } }, all = total bid,
--     cost = what the trader really cost (winning bids + traders hired outright),
--     won = name of the trader won or hired, pending = true while bidding is still open }
function TraderWeek:GetTraderOutcome(start, w)
    local pending = start > self:CurrentWeekStart()
    local refunds = {}
    for _, r in ipairs(w.refundList) do refunds[#refunds + 1] = r end
    local out = { bids = {}, all = w.bids, cost = w.hires, pending = pending }
    for _, b in ipairs(w.bidList) do
        local result = pending and "pending" or "won"
        if not pending then
            for i, r in ipairs(refunds) do
                if KioskName(r.k) == KioskName(b.k) then
                    table.remove(refunds, i)
                    result = "lost"
                    break
                end
            end
        end
        if result == "won" then
            out.cost = out.cost + b.a
            out.won = out.won or KioskName(b.k)
        end
        out.bids[#out.bids + 1] = { k = b.k, a = b.a, who = b.who, ts = b.ts, result = result }
    end
    for _, h in ipairs(w.hireList) do out.won = out.won or KioskName(h.k) end
    out.won = out.won or w.trader
    -- No bid of ours recorded (placed before the addon could see it) but we know the trader.
    out.costKnown = pending or #w.bidList > 0 or #w.hireList > 0 or not out.won
    return out
end

-- Guild revenue for the week: sales tax plus the gold members deposited.
local function Revenue(w)
    return w.tax + w.goldIn
end

-- Gold that left the bank for this week: member withdrawals, the trader and heraldry.
local function GoldOut(w, o)
    return w.goldOut + o.cost + w.heraldry
end

-- Income (tax and deposits) minus costs (trader, withdrawals, heraldry) for the week.
local function NetGold(w, o)
    return w.goldIn + w.tax - GoldOut(w, o)
end

local function Sellers(w)
    local n = 0
    for _, m in pairs(w.members) do
        if m.s > 0 then n = n + 1 end
    end
    return n
end

local function KioskList(list)
    local parts = {}
    for _, e in ipairs(list) do
        parts[#parts + 1] = string.format("%s %s", (e.k and e.k ~= "") and zo_strformat("<<1>>", e.k) or "?", U.FormatGold(e.a))
    end
    return table.concat(parts, ", ")
end

-- Filters ----------------------------------------------------------------------------

-- 2026.12.11.09: the Guild drop-down takes several ticks. This is the one guild picked, or nil
-- for All guilds and for several; GetGuildsShown lists them.
function TraderWeek:GetGuildFilter(filter)
    return GT.Report.OneGuild((filter or self.sv.filter).guildId)
end

-- 1.34.42: "All guilds" means the guilds ticked in the guild settings (every guild while none is).
function TraderWeek:GetGuildsShown(filter)
    local value = (filter or self.sv.filter).guildId
    if GT.Report.GuildsText(value, "") ~= "" then return GT.Report.GuildsShown(value) end   -- one or several picked
    if not GT:AnyAlertGuild() then return U.GetGuildIds() end
    local list = {}
    for _, id in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(id) then list[#list + 1] = id end
    end
    return list
end

-- Newest first. withNext adds next week, which only holds bids placed for it so far.
function TraderWeek:GetWeekStarts(withNext)
    local current = self:CurrentWeekStart()
    local list = {}
    if withNext then list[1] = current + WEEK end
    for i = 0, self.sv.keepWeeks - 1 do list[#list + 1] = current - i * WEEK end
    return list
end

-- Member sales week: nil means all stored weeks (weekOffset -1).
function TraderWeek:SelectedWeekStart()
    if self.sv.memberFilter.weekOffset < 0 then return nil end
    local offset = zo_clamp(self.sv.memberFilter.weekOffset, 0, self.sv.keepWeeks - 1)
    return self:CurrentWeekStart() - offset * WEEK
end

-- Start of the oldest stored week with any data, for the guilds shown on Member sales.
function TraderWeek:OldestWeekStart()
    local oldest
    for _, guildId in ipairs(self:GetGuildsShown(self.sv.memberFilter)) do
        for start in pairs(self.data.weeks[guildId] or {}) do
            if not oldest or start < oldest then oldest = start end
        end
    end
    return oldest
end

-- "All weeks (since Oct 06)": everything the addon has stored, which is at most the
-- "Weeks to keep" setting and never earlier than the first-run look-back.
function TraderWeek:SelectedWeekLabel()
    local start = self:SelectedWeekStart()
    if start then return self:WeekLabel(start) end
    local oldest = self:OldestWeekStart()
    return oldest and ("All weeks (since " .. ShortDate(oldest) .. ")") or "All weeks"
end

-- Rows: weeks view -------------------------------------------------------------------

local WEEK_COLUMNS = {
    { title = "Week", width = 215, tip = "Trader weeks start when traders change hands on Tuesday." },
    { title = "Trader", width = 150, tip = "The trader you won or hired for this week." },
    { title = "Sales", width = 70, tip = "Items sold in the guild store." },
    { title = "Tax earned", width = 120, tip = "The guild's share of each sale, paid into the guild bank." },
    { title = "Gold in", width = 115, tip = "Gold members deposited. Counts as guild revenue along with the tax." },
    { title = "Trader cost", width = 120, tip = "What this week's trader really cost: the winning bid (bids that lost are refunded) plus any trader hired outright. Hover a week for every bid." },
    { title = "Revenue - cost", width = 130, tip = "Revenue (tax earned plus gold members deposited) minus the trader cost. Green when revenue paid for the trader, red when it didn't." },
    { title = "Gold out", width = 115, tip = "Everything that left the bank for this week: the trader cost, heraldry and gold members withdrew." },
}

local function GoldCell(amount)
    -- 1.34.79: in Stealth mode every gold cell reads the same, zeros included, so a column
    -- does not show who has an amount and who has none
    if LibFury:HidesGold() then return LibFury.MASK_TEXT end
    if amount == 0 then return "|c8A86B00|r" end
    return U.FormatGold(amount)
end

local function Percent(part, whole)
    if whole <= 0 then return nil end
    return math.floor(part * 100 / whole + 0.5)
end

-- Green when the tax covered the cost, red when it fell short.
local function BalanceCell(tax, cost)
    local diff = tax - cost
    if LibFury:HidesGold() then return LibFury.MASK_TEXT end   -- 1.34.79: no sign, color or percent either
    if cost == 0 and tax == 0 then return "|c8A86B00|r" end
    local pct = Percent(tax, cost)
    local text = (diff >= 0 and "+" or "-") .. U.FormatGold(math.abs(diff)) .. (pct and string.format(" (%d%%)", pct) or "")
    return (diff >= 0 and "|c5EE6A0" or "|cFF6B86") .. text .. "|r"
end

local RESULT_LABEL = { won = "won", lost = "lost, refunded", pending = "bidding open" }

local function BidLines(o)
    local parts = {}
    for _, b in ipairs(o.bids) do
        parts[#parts + 1] = string.format("  %s %s (%s%s)", KioskName(b.k) or "?", U.FormatGold(b.a), RESULT_LABEL[b.result],
            (b.who and b.who ~= "") and (", " .. b.who) or "")
    end
    return parts
end

function TraderWeek:WeekTooltip(guildId, start, w, o, prev)
    local lines = { U.GuildName(guildId) .. ", " .. self:WeekLabel(start) }
    lines[#lines + 1] = "Trader: " .. (o.won or "unknown") .. (o.pending and " (bidding still open)" or "")
    lines[#lines + 1] = string.format("Sales: %d (%d items) by %d sellers, sold for %s, tax %s", w.sales, w.qty, Sellers(w),
        U.FormatGold(w.value), U.FormatGold(w.tax))
    if #o.bids > 0 then
        lines[#lines + 1] = string.format("Bids for this week's trader, %s in all:", U.FormatGold(o.all))
        for _, line in ipairs(BidLines(o)) do lines[#lines + 1] = line end
    end
    if #w.hireList > 0 then lines[#lines + 1] = "Hired outright: " .. KioskList(w.hireList) end
    if o.pending then
        lines[#lines + 1] = "Trader cost: known after the trader change"
    elseif o.costKnown then
        lines[#lines + 1] = string.format("Trader cost: %s. Revenue covered %s of it.", U.FormatGold(o.cost),
            Percent(Revenue(w), o.cost) and (Percent(Revenue(w), o.cost) .. "%") or "all")
    else
        lines[#lines + 1] = "Trader cost: unknown (the bid was placed before the addon could see it)"
    end
    lines[#lines + 1] = string.format("Revenue: %s (tax %s + member deposits %s)", U.FormatGold(Revenue(w)), U.FormatGold(w.tax),
        U.FormatGold(w.goldIn))
    if prev and not o.pending then
        local now, before = Revenue(w), Revenue(prev)
        local change = Percent(now - before, before)
        lines[#lines + 1] = string.format("Revenue vs the week before: %s%s", (now >= before) and "+" or "-",
            U.FormatGold(math.abs(now - before))) .. (change and string.format(" (%+d%%)", change) or "")
    end
    if w.heraldry > 0 then lines[#lines + 1] = "Heraldry: " .. U.FormatGold(w.heraldry) end
    lines[#lines + 1] = string.format("Gold: %s in (%d deposits), %s withdrawn by members (%d withdrawals)", U.FormatGold(w.goldIn), w.goldInN,
        U.FormatGold(w.goldOut), w.goldOutN)
    lines[#lines + 1] = string.format("Gold out in all (trader, heraldry, withdrawals): %s", U.FormatGold(GoldOut(w, o)))
    lines[#lines + 1] = string.format("Items: %d stacks in (%d items), %d stacks out (%d items)", w.stacksIn, w.qtyIn, w.stacksOut, w.qtyOut)
    lines[#lines + 1] = string.format("Net (tax and deposits minus gold out): %s", U.FormatGold(NetGold(w, o)))
    if w.bankGold then lines[#lines + 1] = string.format("Bank gold: %s (counted %s)", U.FormatGold(w.bankGold), U.FormatDate(w.bankGoldTs)) end
    lines[#lines + 1] = string.format("Roster: %d joined, %d left, %d kicked", w.joined, w.left, w.kicked)
    return table.concat(lines, "\n")
end

function TraderWeek:GetWeekRows()
    local rows = {}
    local guilds = self:GetGuildsShown()
    local showGuild = #guilds > 1
    for _, guildId in ipairs(guilds) do
        for _, start in ipairs(self:GetWeekStarts(true)) do
            local w = self:GetWeek(guildId, start)
            if w then
                local o = self:GetTraderOutcome(start, w)
                local label = self:WeekLabel(start)
                if showGuild then label = U.GuildName(guildId) .. ": " .. label end
                local costCell, balanceCell
                if o.pending then
                    costCell, balanceCell = "|cB4B0D8bidding|r", ""
                elseif not o.costKnown then
                    costCell, balanceCell = "|cB4B0D8?|r", ""
                else
                    costCell, balanceCell = GoldCell(o.cost), BalanceCell(Revenue(w), o.cost)
                end
                rows[#rows + 1] = {
                    cells = { label, o.won or "|cB4B0D8-|r", tostring(w.sales), GoldCell(w.tax), GoldCell(w.goldIn), costCell,
                              balanceCell, GoldCell(GoldOut(w, o)) },
                    tooltip = self:WeekTooltip(guildId, start, w, o, self:GetWeek(guildId, start - WEEK)),
                }
            end
        end
    end
    return rows
end

-- Rows: members view -----------------------------------------------------------------

local MEMBER_COLUMNS = {
    { title = "Member", width = 236, sort = "name" },
    { title = "Sales", width = 110, sort = "sales", tip = "Items this member sold in the guild store." },
    { title = "Sold for", width = 125, sort = "value", tip = "Total price of what they sold." },
    { title = "Tax made", width = 115, sort = "tax", tip = "Tax the guild earned from their sales." },
    { title = "Gold given", width = 120, sort = "goldIn", tip = "Gold they deposited in the guild bank." },
    { title = "Items given", width = 115, sort = "stacksIn", tip = "Stacks they deposited (items in the hover text)." },
    { title = "Gold taken", width = 115, sort = "goldOut", tip = "Gold they withdrew." },
    { title = "Items taken", width = 110, sort = "stacksOut", tip = "Stacks they withdrew." },
}

local SORT_VALUE = {
    sales = function(m) return m.s end,
    value = function(m) return m.v end,
    tax = function(m) return m.x end,
    goldIn = function(m) return m.gi end,
    stacksIn = function(m) return m.si end,
    goldOut = function(m) return m.go end,
    stacksOut = function(m) return m.so end,
}

local MEMBER_FIELDS = { "s", "v", "x", "gi", "go", "si", "qi", "so", "qo" }

function TraderWeek:GetMemberList()
    local start = self:SelectedWeekStart()
    local list = {}
    local guilds = self:GetGuildsShown(self.sv.memberFilter)
    for _, guildId in ipairs(guilds) do
        if start then
            local w = self:GetWeek(guildId, start)
            if w then
                for name, m in pairs(w.members) do
                    list[#list + 1] = { g = guildId, name = name, m = m }
                end
            end
        else
            -- All weeks: add up each member's totals over every stored week.
            local byName = {}
            for _, w in pairs(self.data.weeks[guildId] or {}) do
                for name, m in pairs(w.members) do
                    local total = byName[name]
                    if not total then
                        total = {}
                        for _, field in ipairs(MEMBER_FIELDS) do total[field] = 0 end
                        byName[name] = total
                        list[#list + 1] = { g = guildId, name = name, m = total }
                    end
                    for _, field in ipairs(MEMBER_FIELDS) do total[field] = total[field] + m[field] end
                end
            end
        end
    end
    local f = self.sv.memberFilter
    local get = SORT_VALUE[f.sort]
    table.sort(list, function(a, b)
        if get then
            local va, vb = get(a.m), get(b.m)
            if va ~= vb then
                if f.desc then return va > vb end
                return va < vb
            end
        elseif a.name ~= b.name then
            if f.desc then return zo_strlower(a.name) > zo_strlower(b.name) end
            return zo_strlower(a.name) < zo_strlower(b.name)
        end
        if a.name ~= b.name then return a.name < b.name end
        return a.g < b.g
    end)
    return list, #guilds > 1
end

-- Sales rank by Sold for within each guild, counting only members who sold something.
local function RankSellers(list)
    local byGuild = {}
    for _, e in ipairs(list) do
        if e.m.v > 0 then
            local g = byGuild[e.g]
            if not g then g = {}; byGuild[e.g] = g end
            g[#g + 1] = e
        end
    end
    for _, g in pairs(byGuild) do
        table.sort(g, function(a, b) return a.m.v > b.m.v end)
        for i, e in ipairs(g) do
            e.rank = (i > 1 and g[i - 1].m.v == e.m.v) and g[i - 1].rank or i
            e.sellers = #g
        end
    end
end

-- Congratulations mail for a seller ------------------------------------------------

local function Ordinal(n)
    local tens = n % 100
    if tens >= 11 and tens <= 13 then return n .. "th" end
    local last = n % 10
    if last == 1 then return n .. "st" end
    if last == 2 then return n .. "nd" end
    if last == 3 then return n .. "rd" end
    return n .. "th"
end

-- "this week", "last week", "the week of Nov 10" or "of all time".
function TraderWeek:SelectedPeriodText()
    local offset = self.sv.memberFilter.weekOffset
    if offset < 0 then return "of all time" end
    if offset == 0 then return "this week" end
    if offset == 1 then return "last week" end
    return "the week of " .. ShortDate(self:SelectedWeekStart())
end

-- e: a Member sales entry with rank (by Sold for, within its guild) and sellers (how many sold).
-- The mail is only filled in; nothing is sent until you press Send.
function TraderWeek:CongratsMail(e)
    local m, rank, guild = e.m, e.rank, U.GuildName(e.g)
    local period = self:SelectedPeriodText()
    local place = rank == 1 and "top seller" or (Ordinal(rank) .. " best seller")
    local subject = rank == 1 and ("Congrats, our #1 seller " .. period .. "!")
        or ("Congrats, our #" .. rank .. " seller " .. period .. "!")
    local where = "our " .. place .. " " .. period .. " in " .. guild
        .. (e.sellers > 1 and (", out of " .. e.sellers .. " members who sold") or "")
    local opener
    if rank == 1 then
        opener = "Wow, what a run! You were " .. where .. "."
    elseif rank <= 3 then
        opener = "You made the podium! You were " .. where .. "."
    elseif rank <= 10 then
        opener = "Top ten! You were " .. where .. "."
    else
        opener = "You were " .. where .. ", and every one of those sales counts."
    end
    local body = string.format("Congratulations, %s!\n\n%s\n\nYou sold %s %s for %s, and that brought the guild %s in tax. That gold goes straight into keeping our trader up, so the whole guild wins with you.\n\nThank you for all the effort you put in. Members like you are what make %s great. Keep it up, we are cheering you on!\n\n%s",
        e.name, opener, ZO_CommaDelimitNumber(m.s), m.s == 1 and "listing" or "listings", U.FormatGold(m.v), U.FormatGold(m.x),
        guild, GetDisplayName())
    return subject, body
end

-- Guild chat shout-outs ------------------------------------------------------------
-- The addon can't send chat itself: it puts the text in the guild chat box and you press
-- Enter. A long top ten is split into parts; each part goes in the box after you send the one
-- before it.

local MAX_CHAT = 350
local CHAT_EVENT_NAME = "FurysGuildToolset_TraderWeekChat"

local function GuildChannel(guildId)
    for i = 1, GetNumGuilds() do
        if GetGuildId(i) == guildId then return _G["CHAT_CHANNEL_GUILD_" .. i] end
    end
end

function TraderWeek:NextChatPart()
    local post = self.chatPost
    local text = table.remove(post.parts, 1)
    if #post.parts == 0 then
        self.chatPost = nil
        EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    end
    StartChatInput(text, post.channel)
    if post.total > 1 then
        U.Print("Part %d of %d is in the guild chat box. Press Enter to send it%s.", post.total - #post.parts, post.total,
            #post.parts > 0 and ", and the next part follows" or "")
    else
        U.Print("Your post is in the guild chat box. Press Enter to send it.")
    end
end

function TraderWeek:PostToGuild(guildId, parts)
    if CHAT_SYSTEM:IsTextEntryOpen() then
        U.Print("You're typing in chat. Send or close that first, then try again.")
        return
    end
    self.chatPost = { channel = GuildChannel(guildId), parts = parts, total = #parts }
    EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    if #parts > 1 then
        local me = GetDisplayName()
        EVENT_MANAGER:RegisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL,
            function(_, channelType, _, _, _, fromDisplayName)
                local post = self.chatPost
                if post and channelType == post.channel and fromDisplayName == me then
                    zo_callLater(function()
                        if self.chatPost == post and not CHAT_SYSTEM:IsTextEntryOpen() then self:NextChatPart() end
                    end, 300)
                end
            end)
    end
    self:NextChatPart()
end

function TraderWeek:ShoutOutText(e)
    local m = e.m
    local period = self:SelectedPeriodText()
    local place = e.rank == 1 and "our #1 seller" or ("our #" .. e.rank .. " seller")
    return string.format("Big shout-out to %s, %s %s with %s %s worth %s, bringing the guild %s in tax! Thank you for keeping our trader thriving!",
        e.name, place, period, ZO_CommaDelimitNumber(m.s), m.s == 1 and "sale" or "sales", U.FormatGold(m.v), U.FormatGold(m.x))
end

-- Top ten sellers of one guild for the selected week (or all weeks), split into chat-sized parts.
function TraderWeek:TopTenParts(guildId)
    local list = self:GetMemberList()
    RankSellers(list)
    local top = {}
    for _, e in ipairs(list) do
        if e.g == guildId and e.rank and e.rank <= 10 then top[#top + 1] = e end
    end
    if #top == 0 then return nil end
    table.sort(top, function(a, b) return a.m.v > b.m.v end)
    local entries = {}
    for _, e in ipairs(top) do
        entries[#entries + 1] = string.format("#%d %s %s", e.rank, e.name, U.FormatGold(e.m.v))
    end
    local header = "Top sellers " .. self:SelectedPeriodText() .. ": "
    local closing = " Congratulations, and thank you all for keeping our trader busy!"
    local parts, line = {}, header
    for _, entry in ipairs(entries) do
        local sep = (line == header or line == "") and "" or ", "
        if #line + #sep + #entry > MAX_CHAT then
            parts[#parts + 1] = line .. ","
            line, sep = "", ""
        end
        line = line .. sep .. entry
    end
    if #line + #closing <= MAX_CHAT then
        parts[#parts + 1] = line .. "." .. closing
    else
        parts[#parts + 1] = line .. "."
        parts[#parts + 1] = zo_strtrim(closing)
    end
    return parts
end

function TraderWeek:PostTopTen(guildId)
    local parts = self:TopTenParts(guildId)
    if not parts then
        U.Print("Nobody in %s sold anything %s.", U.GuildName(guildId), self:SelectedPeriodText())
        return
    end
    self:PostToGuild(guildId, parts)
end

-- Right-click menu on a member: start a whisper or a mail to them. A member who sold gets
-- a congratulations mail filled in. Nothing is sent until you press Enter or Send.
function TraderWeek:ContactMenu(control, e)
    ClearMenu()
    AddCustomMenuItem("Whisper " .. e.name, function() GT.Actions.Warn(e.name, "", "", "whisper") end)
    AddCustomMenuItem("Mail " .. e.name, function()
        if e.rank then
            local subject, body = self:CongratsMail(e)
            GT.Actions.Warn(e.name, subject, body, "mail")
        else
            GT.Actions.Warn(e.name, "", "", "mail")
        end
    end)
    AddCustomMenuItem("Copy " .. e.name, function() GT.Report:ShowCopy(e.name) end)
    for _, item in ipairs({ GT.Report.TravelItem(e.name), GT.Report.HouseItem(e.name) }) do
        AddCustomMenuItem(item.label, function() GT.Report.HideTip(); item.fn() end, nil, nil, nil, nil, nil, nil, nil,
            function(itemControl) GT.Report.ShowMenuTip(itemControl, item.tip) end, GT.Report.HideTip)
    end
    if e.rank then
        AddCustomMenuItem("Shout out " .. e.name .. " in guild chat", function()
            self:PostToGuild(e.g, { self:ShoutOutText(e) })
        end)
    end
    -- 1.34.24 (Albert): Kick and Kick and blacklist, as on member names in every other tab.
    -- 1.34.76: under a line, apart from the everyday items.
    local removeItems = GT.Report.RemoveItems(e.name, { guildId = e.g })
    if #removeItems > 0 then AddCustomMenuItem("-") end
    for _, item in ipairs(removeItems) do
        AddCustomMenuItem(item.label, function() GT.Report.HideTip(); item.fn() end, nil, nil, nil, nil, nil, nil, nil,
            function(itemControl) GT.Report.ShowMenuTip(itemControl, item.tip) end, GT.Report.HideTip)
    end
    ShowMenu(control)
end

function TraderWeek:GetMemberRows()
    local rows = {}
    local list, showGuild = self:GetMemberList()
    RankSellers(list)
    for _, e in ipairs(list) do
        local m = e.m
        rows[#rows + 1] = {
            cells = { showGuild and (e.name .. "  |cB4B0D8" .. U.GuildName(e.g) .. "|r") or e.name, tostring(m.s), GoldCell(m.v),
                      GoldCell(m.x), GoldCell(m.gi), tostring(m.si), GoldCell(m.go), tostring(m.so) },
            tooltip = string.format("%s, %s\nSold %d listings for %s (tax %s)\nGave %s and %d stacks (%d items)\nTook %s and %d stacks (%d items)\n|cB4B0D8%s|r",
                e.name, U.GuildName(e.g), m.s, U.FormatGold(m.v), U.FormatGold(m.x), U.FormatGold(m.gi), m.si, m.qi,
                U.FormatGold(m.go), m.so, m.qo,
                e.rank and ("Seller #" .. e.rank .. ". Right-click to whisper, mail " .. e.name .. " a congratulations note, or shout them out in guild chat.")
                    or ("Right-click to whisper or mail " .. e.name .. ".")),
            OnRightClick = function(control) self:ContactMenu(control, e) end,
        }
    end
    return rows
end

-- Rows: traders view -----------------------------------------------------------------
-- One row per trader you held, for as many weeks in a row as you held it, so you can see
-- whether the revenue at each trader (tax plus member deposits) paid for it, and compare one
-- trader with the next.

local TRADER_COLUMNS = {
    { title = "Trader", width = 200, tip = "The trader you won or hired." },
    { title = "Weeks", width = 175, tip = "The trader weeks you held it, in a row." },
    { title = "Cost", width = 120, tip = "What those weeks cost: the winning bids plus traders hired outright." },
    { title = "Revenue", width = 120, tip = "Sales tax plus gold members deposited in those weeks." },
    { title = "Revenue - cost", width = 140, tip = "Revenue minus cost, and how much of the cost the revenue covered." },
    { title = "Sales / week", width = 95, tip = "Average items sold per week." },
    { title = "Revenue / wk", width = 110, tip = "Average revenue (tax plus member deposits) per week." },
    { title = "vs before", width = 100, tip = "Revenue per week compared with the trader before it." },
}

function TraderWeek:GetStints(guildId)
    local stints = {}
    local starts = self:GetWeekStarts()
    for i = #starts, 1, -1 do   -- oldest first
        local start = starts[i]
        local w = self:GetWeek(guildId, start)
        if w then
            local o = self:GetTraderOutcome(start, w)
            local last = stints[#stints]
            local name = o.won or "No trader"
            if not last or last.name ~= name or last.last ~= start - WEEK then
                last = { g = guildId, name = name, first = start, last = start, weeks = 0, cost = 0, tax = 0, goldIn = 0, sales = 0, value = 0, costKnown = true }
                stints[#stints + 1] = last
            end
            last.last = start
            last.weeks = last.weeks + 1
            last.cost = last.cost + o.cost
            last.tax = last.tax + w.tax
            last.goldIn = last.goldIn + w.goldIn
            last.rev = last.tax + last.goldIn
            last.sales = last.sales + w.sales
            last.value = last.value + w.value
            if not o.costKnown then last.costKnown = false end
        end
    end
    for i, st in ipairs(stints) do st.prev = stints[i - 1] end
    return stints
end

function TraderWeek:GetTraderRows()
    local rows = {}
    local guilds = self:GetGuildsShown()
    local showGuild = #guilds > 1
    for _, guildId in ipairs(guilds) do
        local stints = self:GetStints(guildId)
        for i = #stints, 1, -1 do   -- newest first
            local st = stints[i]
            local perWeek = math.floor(st.rev / st.weeks)
            local vs = ""
            if st.prev then
                local prevPerWeek = st.prev.rev / st.prev.weeks
                local pct = Percent(perWeek - prevPerWeek, prevPerWeek)
                vs = pct and string.format("%s%+d%%|r", pct >= 0 and "|c5EE6A0" or "|cFF6B86", pct) or ""
            end
            local range = ShortDate(st.first) .. " - " .. ShortDate(st.last + WEEK)
            local tip = { string.format("%s, %s: %d %s", U.GuildName(guildId), st.name, st.weeks, st.weeks == 1 and "week" or "weeks"),
                string.format("Sold %d items for %s, tax %s", st.sales, U.FormatGold(st.value), U.FormatGold(st.tax)),
                string.format("Revenue %s (tax %s + member deposits %s)", U.FormatGold(st.rev), U.FormatGold(st.tax), U.FormatGold(st.goldIn)),
                st.costKnown and string.format("Cost %s", U.FormatGold(st.cost)) or "Cost: some weeks' bids were placed before the addon could see them" }
            if st.prev then
                tip[#tip + 1] = string.format("Before: %s, %s revenue per week over %d %s", st.prev.name,
                    U.FormatGold(math.floor(st.prev.rev / st.prev.weeks)), st.prev.weeks, st.prev.weeks == 1 and "week" or "weeks")
            end
            rows[#rows + 1] = {
                cells = { showGuild and (st.name .. "  |cB4B0D8" .. U.GuildName(guildId) .. "|r") or st.name,
                          string.format("%s (%d)", range, st.weeks), st.costKnown and GoldCell(st.cost) or "|cB4B0D8?|r",
                          GoldCell(st.rev), st.costKnown and BalanceCell(st.rev, st.cost) or "",
                          tostring(math.floor(st.sales / st.weeks)), GoldCell(perWeek), vs },
                tooltip = table.concat(tip, "\n"),
            }
        end
    end
    return rows
end

-- Summary ----------------------------------------------------------------------------

function TraderWeek:GetSummary()
    self:NoteTraders()
    local guildId = self:GetGuildFilter()
    local nextFlip = self:CurrentWeekStart() + WEEK
    local flip = string.format("Next trader change %s (in %s).", os.date("%a %b %d %H:%M", nextFlip), U.FormatDuration(nextFlip - GetTimeStamp()))
    -- 1.34.41: today's trader sales (since midnight on your PC's clock)
    local todaySales, todayTax, reading = 0, 0, false
    for _, id in ipairs(guildId and { guildId } or U.GetGuildIds()) do
        if guildId or GT:IsAlertGuild(id) then
            local n, tax, read = self:Today(id)
            todaySales, todayTax = todaySales + n, todayTax + tax
            if read ~= true and read ~= "failed" then reading = true end
        end
    end
    local today = string.format(" Sales today (since midnight): %d, %s tax%s.", todaySales, U.FormatGold(todayTax), reading and " (still reading)" or "")
    local note = self:ViewNote(self.sv.filter.view)
    if note ~= "" then
        return string.format("%s.%s %s", guildId and U.GuildName(guildId) or "All guilds", today, note)
    end
    if not guildId then
        return "All guilds." .. today .. " " .. flip .. " Pick a guild below to see its trader and bank gold."
    end
    local trader = GetGuildOwnedKioskInfo(guildId)
    local gold = self.sv.bankGold[guildId]
    local view = self.sv.filter.view == "traders" and " Each trader you held, and whether its revenue (tax plus member deposits) paid for it." or ""
    return string.format("%s: trader %s.%s Bank gold %s.%s %s", U.GuildName(guildId),
        trader and zo_strformat("<<1>>", trader) or "none this week", today,
        gold and string.format("%s (counted %s)", U.FormatGold(gold.amount), U.FormatAgo(gold.ts)) or "unknown until you open this guild bank",
        view, flip)
end

function TraderWeek:GetMemberSummary()
    local list = self:GetMemberList()
    return string.format("%s, %s: %d %s sold, gave or took something. Click a column header to sort, right-click a member to whisper or mail them.",
        GT.Report.GuildsText(self.sv.memberFilter.guildId), self:SelectedWeekLabel(), #list, #list == 1 and "member" or "members")
end

-- Export -----------------------------------------------------------------------------

local function Clean(value)
    return (tostring(value or ""):gsub("[\t\n]", " "))
end

function TraderWeek:GetMemberExportLines()
    local lines = {}
    do
        local start = self:SelectedWeekStart()
        local weekText = start and U.FormatDate(start) or self:SelectedWeekLabel()
        lines[1] = "Guild\tWeek start\tMember\tSales\tSold for\tTax made\tGold given\tStacks given\tItems given\tGold taken\tStacks taken\tItems taken"
        for _, e in ipairs(self:GetMemberList()) do
            local m = e.m
            lines[#lines + 1] = table.concat({ Clean(U.GuildName(e.g)), weekText, Clean(e.name), m.s, m.v, m.x,
                m.gi, m.si, m.qi, m.go, m.so, m.qo }, "\t")
        end
        return lines
    end
end

function TraderWeek:GetExportLines()
    local lines = {}
    if self.views[self.sv.filter.view] then return self:ViewExportLines(self.sv.filter.view) end
    if self.sv.filter.view == "traders" then
        lines[1] = "Guild\tTrader\tFirst week\tLast week ends\tWeeks\tCost\tCost complete\tSales\tSold for\tTax earned\tGold deposited\tRevenue (tax + deposits)\tRevenue minus cost\tRevenue covered %\tRevenue per week\tPrevious trader\tPrevious revenue per week"
        for _, guildId in ipairs(self:GetGuildsShown()) do
            for _, st in ipairs(self:GetStints(guildId)) do
                lines[#lines + 1] = table.concat({ Clean(U.GuildName(guildId)), Clean(st.name), U.FormatDate(st.first), U.FormatDate(st.last + WEEK),
                    st.weeks, st.cost, st.costKnown and "yes" or "no", st.sales, st.value, st.tax, st.goldIn, st.rev, st.rev - st.cost,
                    Percent(st.rev, st.cost) or "", math.floor(st.rev / st.weeks), st.prev and Clean(st.prev.name) or "",
                    st.prev and math.floor(st.prev.rev / st.prev.weeks) or "" }, "\t")
            end
        end
        return lines
    end
    lines[1] = table.concat({ "Guild", "Week start", "Week end", "Trader", "Sales", "Items sold", "Sellers", "Sold for", "Tax earned",
        "All bids for this week", "Bids refunded", "Hired outright", "Trader cost (winning bid + hires)", "Cost complete",
        "Revenue (tax + deposits)", "Revenue minus trader cost", "Revenue covered %", "Bid details", "Heraldry", "Gold deposited",
        "Deposits", "Gold withdrawn by members", "Withdrawals", "Gold out in all", "Net (income minus gold out)", "Bank gold counted", "Stacks deposited",
        "Items deposited", "Stacks withdrawn", "Items withdrawn", "Joined", "Left", "Kicked", "Top sellers" }, "\t")
    for _, guildId in ipairs(self:GetGuildsShown()) do
        for _, start in ipairs(self:GetWeekStarts(true)) do
            local w = self:GetWeek(guildId, start)
            if w then
                local sellers = {}
                for name, m in pairs(w.members) do
                    if m.s > 0 then sellers[#sellers + 1] = { name = name, v = m.v } end
                end
                table.sort(sellers, function(a, b) return a.v > b.v end)
                local top = {}
                for i = 1, math.min(5, #sellers) do top[i] = sellers[i].name .. " " .. sellers[i].v end
                local o = self:GetTraderOutcome(start, w)
                local bidDetails = {}
                for _, b in ipairs(o.bids) do
                    bidDetails[#bidDetails + 1] = string.format("%s %d %s", KioskName(b.k) or "?", b.a, RESULT_LABEL[b.result])
                end
                if #w.hireList > 0 then bidDetails[#bidDetails + 1] = "hired: " .. KioskList(w.hireList) end
                local known = o.costKnown and not o.pending
                lines[#lines + 1] = table.concat({ Clean(U.GuildName(guildId)), U.FormatDate(start), U.FormatDate(start + WEEK),
                    Clean(o.won), w.sales, w.qty, Sellers(w), w.value, w.tax, w.bids, w.refunds, w.hires, o.pending and "" or o.cost,
                    o.pending and "bidding open" or (o.costKnown and "yes" or "no"), Revenue(w), known and (Revenue(w) - o.cost) or "",
                    known and (Percent(Revenue(w), o.cost) or "") or "",
                    Clean(table.concat(bidDetails, "; ")), w.heraldry, w.goldIn, w.goldInN, w.goldOut, w.goldOutN, GoldOut(w, o), NetGold(w, o),
                    w.bankGold or "", w.stacksIn, w.qtyIn, w.stacksOut, w.qtyOut, w.joined, w.left, w.kicked,
                    Clean(table.concat(top, ", ")) }, "\t")
            end
        end
    end
    return lines
end

-- Tab ----------------------------------------------------------------------------------

-- 1.34.42: the View button picks one of these; each is a sortable list (click a column header).
local VIEWS = {
    { id = "weeks", label = "Weeks", tip = "Totals per trader week: trader, sales, tax, deposits, what the trader cost and whether revenue paid for it." },
    -- 2026.12.11.05 (Albert): the Member sales tab is this view now (its own filter, sort and buttons).
    { id = "members", label = "Member sales", tip = "One trader week per member: what they sold, the tax that earned, and the gold and items they gave to or took from the bank. Right-click a member to whisper or mail them." },
    { id = "traders", label = "Traders", tip = "Each trader you held, and whether its revenue (tax plus member deposits) paid for it." },
    { id = "days", label = "Sales per day", tip = "Sales and tax per day (midnight to midnight on your PC's clock). The best day is marked. Tuesdays show the whole day, from both sides of the trader change." },
    { id = "compare", label = "This week vs last", tip = "This trader week next to last week, for each guild. This week is still running." },
    { id = "projection", label = "Projected week", tip = "Where this week's sales and tax end up at the pace so far, with what members deposited, against what the trader cost." },
    { id = "stats", label = "Average sale and sellers", tip = "Per trader week: sales, items, sellers, the average sale and the average tax per sale." },
    { id = "sellers", label = "Top sellers", tip = "Who sold the most at your trader. Right-click a seller to whisper or mail them." },
    { id = "items", label = "Top items", tip = "What sells at your trader, by sales, items and gold." },
    { id = "buyers", label = "Top buyers", tip = "Who buys the most at your trader." },
    { id = "hours", label = "Sales by hour", tip = "When your trader sells, by hour of the day on your PC's clock. Handy for timing listings." },
    -- 2026.12.17.11 (Albert): trader bidding. Your own list next to the game's weekly bids, and
    -- your guild's own bid history. Bids also replaces the planned "This week's bids" view.
    { id = "bids", label = "Bids", tip = "Your own list of traders to bid on, with your planned amounts, next to the bids the game says are in this week. You pick the traders and amounts; the list only checks that they went in as planned." },
    { id = "history", label = "Bid history", tip = "Every trader your guild bid on in the kept trader weeks: how often the bid won, lost (that trader went for more) or was never opened (a higher bid of yours won first)." },
}
-- 2026.12.11.08 (Albert: A to Z). 2026.12.17.12 (Albert): fully A to Z, Weeks included.
table.sort(VIEWS, function(a, b) return a.label < b.label end)
local VIEW_BY_ID = {}
for _, v in ipairs(VIEWS) do VIEW_BY_ID[v.id] = v end

-- Views that take the Period button, and its choices.
local USES_PERIOD = { days = true, stats = true, sellers = true, items = true, buyers = true, hours = true }
local PERIODS = {
    { id = "this", label = "This week" },
    { id = "last", label = "Last week" },
    { id = "4", label = "Last 4 weeks" },
    { id = "all", label = "All kept weeks" },
}

-- More views (1.34.42) ----------------------------------------------------------------------
-- Each view: columns (with sort keys), a default sort, build() -> entries, and per entry
-- cells / tip / sort values. All sorting and the search box are handled in ViewRows.

local DIM = "|cB4B0D8"
local GOOD, BAD = "|c5EE6A0", "|cFF6B86"

local function Plain(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Avg(total, n)
    if n <= 0 then return 0 end
    return math.floor(total / n + 0.5)
end

local function Share(part, whole)
    local pct = Percent(part, whole)
    return pct and (pct .. "%") or "-"
end

-- Trader week starts the Period button covers, newest first.
function TraderWeek:PeriodStarts()
    local cur = self:CurrentWeekStart()
    local period = self.sv.filter.period
    if period == "last" then return { cur - WEEK } end
    if period == "4" then return { cur, cur - WEEK, cur - 2 * WEEK, cur - 3 * WEEK } end
    if period == "all" then return self:GetWeekStarts() end
    return { cur }
end

function TraderWeek:PeriodText()
    local period = self.sv.filter.period
    for _, p in ipairs(PERIODS) do if p.id == period then return zo_strlower(p.label) end end
    return "this week"
end

-- Adds the { n, q, v, x } tables under field of every week in the period, per key.
-- Returns { key = { key, g, n, q, v, x, weeks, l } }.
function TraderWeek:SumDetails(field)
    local out = {}
    local showGuild = #self:GetGuildsShown() > 1
    for _, guildId in ipairs(self:GetGuildsShown()) do
        for _, start in ipairs(self:PeriodStarts()) do
            local w = self:GetWeek(guildId, start)
            for key, e in pairs(w and w[field] or {}) do
                local id = showGuild and (guildId .. "\t" .. key) or key
                local t = out[id]
                if not t then
                    t = { key = key, g = guildId, n = 0, q = 0, v = 0, x = 0, weeks = 0 }
                    out[id] = t
                end
                t.n, t.q, t.v, t.x, t.weeks = t.n + e.n, t.q + (e.q or 0), t.v + e.v, t.x + e.x, t.weeks + 1
                t.l = t.l or e.l
            end
        end
    end
    return out, showGuild
end

local function WithGuild(text, e, showGuild)
    if showGuild then return text .. "  " .. DIM .. U.GuildName(e.g) .. "|r" end
    return text
end

local function ToList(map)
    local list = {}
    for _, e in pairs(map) do list[#list + 1] = e end
    return list
end

local function Total(list, field)
    local total = 0
    for _, e in ipairs(list) do total = total + e[field] end
    return total
end

local NUM = function(field) return function(e) return e[field] end end
local LABEL = function(e) return zo_strlower(Plain(e.label)) end

TraderWeek.views = {}
local V = TraderWeek.views

-- 1: sales per day --------------------------------------------------------------------------
V.days = {
    sort = "label",
    columns = {
        { title = "Day", width = 200, sort = "label", tip = "Midnight to midnight on your PC's clock." },
        { title = "Sales", width = 80, sort = "n" },
        { title = "Items", width = 80, sort = "q", tip = "Items sold (a sale can be a stack)." },
        { title = "Sold for", width = 125, sort = "v" },
        { title = "Tax", width = 110, sort = "x", tip = "The guild's share of the sales." },
        { title = "Average sale", width = 120, sort = "avg" },
        { title = "Share", width = 80, sort = "x", tip = "This day's share of the tax in the list." },
    },
    values = { label = function(e) return e.day end, avg = function(e) return Avg(e.v, e.n) end },
    build = function(self)
        local starts = self:PeriodStarts()
        local from, to = starts[#starts], starts[1] + WEEK
        local list, guilds = {}, self:GetGuildsShown()
        local showGuild = #guilds > 1
        for _, guildId in ipairs(guilds) do
            for day, e in pairs(self.data.days[guildId] or {}) do
                if day + 86400 > from and day < to then
                    list[#list + 1] = { day = day, g = guildId, n = e.n, q = e.q, v = e.v, x = e.x,
                        label = WithGuild(os.date("%a %b %d", day), { g = guildId }, showGuild) }
                end
            end
        end
        local best
        for _, e in ipairs(list) do if not best or e.x > best.x then best = e end end
        if best and best.x > 0 then best.best = true end
        return list, Total(list, "x")
    end,
    cells = function(e, total)
        return { e.best and (GOOD .. e.label .. "  best day|r") or e.label, tostring(e.n), tostring(e.q), GoldCell(e.v),
            GoldCell(e.x), GoldCell(Avg(e.v, e.n)), Share(e.x, total) }
    end,
    tip = function(e) return string.format("%s: %d sales (%d items) for %s, %s tax.", Plain(e.label), e.n, e.q, U.FormatGold(e.v), U.FormatGold(e.x)) end,
}

-- 2: this week against last week ------------------------------------------------------------
local COMPARE = {
    { "Sales", function(w) return w.sales end },
    { "Items sold", function(w) return w.qty end },
    { "Sold for", function(w) return w.value end, true },
    { "Tax", function(w) return w.tax end, true },
    { "Sellers", function(w) return Sellers(w) end },
    { "Average sale", function(w) return Avg(w.value, w.sales) end, true },
    { "Member deposits", function(w) return w.goldIn end, true },
    { "Revenue (tax + deposits)", function(w) return Revenue(w) end, true },
}
V.compare = {
    sort = "order",
    columns = {
        { title = "What", width = 260, sort = "label" },
        { title = "This week", width = 140, sort = "now", tip = "Still running: it is not a whole week yet. See View: Projected week." },
        { title = "Last week", width = 140, sort = "before" },
        { title = "Change", width = 140, sort = "change" },
        { title = "Change %", width = 100, sort = "pct" },
    },
    values = { order = function(e) return -e.order end, pct = function(e) return e.pct or -math.huge end },
    build = function(self)
        local list, guilds = {}, self:GetGuildsShown()
        local showGuild = #guilds > 1
        local cur = self:CurrentWeekStart()
        local empty = { members = {}, sales = 0, qty = 0, value = 0, tax = 0, goldIn = 0 }
        for gi, guildId in ipairs(guilds) do
            local now = self:GetWeek(guildId, cur) or empty
            local before = self:GetWeek(guildId, cur - WEEK) or empty
            for i, m in ipairs(COMPARE) do
                local a, b = m[2](now), m[2](before)
                list[#list + 1] = { label = WithGuild(m[1], { g = guildId }, showGuild), now = a, before = b, change = a - b,
                    pct = Percent(a - b, b), gold = m[3], order = gi * 100 + i }
            end
        end
        return list
    end,
    cells = function(e)
        local fmt = e.gold and GoldCell or tostring
        local color = e.change >= 0 and GOOD or BAD
        local change = (e.change >= 0 and "+" or "-") .. (e.gold and U.FormatGold(math.abs(e.change)) or tostring(math.abs(e.change)))
        -- 1.34.79: a hidden gold line shows no sign, color or percent either
        if e.gold and LibFury:HidesGold() then return { e.label, fmt(e.now), fmt(e.before), LibFury.MASK_TEXT, LibFury.MASK_TEXT } end
        return { e.label, fmt(e.now), fmt(e.before), color .. change .. "|r", e.pct and string.format("%s%+d%%|r", color, e.pct) or "-" }
    end,
    tip = function(e) return Plain(e.label) .. ": this trader week so far against the whole of last week." end,
}

-- 3: projected week ---------------------------------------------------------------------------
V.projection = {
    sort = "label",
    columns = {
        { title = "Guild", width = 160, sort = "label" },
        { title = "Week done", width = 90, sort = "done", tip = "How much of this trader week has passed." },
        { title = "Sales so far", width = 100, sort = "n" },
        { title = "Tax so far", width = 115, sort = "x" },
        -- 2026.12.14.01 (Albert, A2): deposits get their own column and the tax-only result sits next
        -- to the result with deposits, so the row adds up on screen. Projected sales moved to the hover.
        -- 2026.12.14.02: narrower first columns so "With deposits" fits inside the window.
        { title = "Projected tax", width = 120, sort = "px", tip = "The tax so far, carried on at the same pace to the end of the week." },
        { title = "Deposits so far", width = 130, sort = "deposits", tip = "Gold members deposited this week so far. Not carried forward: deposits come in lumps." },
        { title = "Trader cost", width = 110, sort = "cost" },
        { title = "Tax - cost", width = 140, sort = "taxleft", tip = "Projected tax minus what the trader cost: whether sales alone pay for the trader." },
        { title = "With deposits", width = 160, sort = "left", tip = "Projected tax plus the deposits so far, minus what the trader cost." },
    },
    values = { left = function(e) return e.left or -math.huge end, taxleft = function(e) return e.cost and (e.px - e.cost) or -math.huge end,
        cost = function(e) return e.cost or -1 end },
    build = function(self)
        local list = {}
        local cur = self:CurrentWeekStart()
        local elapsed = math.max(GetTimeStamp() - cur, 3600)
        local scale = WEEK / elapsed
        for _, guildId in ipairs(self:GetGuildsShown()) do
            local w = self:GetWeek(guildId, cur)
            if w then
                local o = self:GetTraderOutcome(cur, w)
                local e = { label = U.GuildName(guildId), g = guildId, done = math.floor(elapsed * 100 / WEEK), n = w.sales, x = w.tax,
                    pn = math.floor(w.sales * scale + 0.5), px = math.floor(w.tax * scale + 0.5), deposits = w.goldIn }
                if o.costKnown and not o.pending then
                    e.cost = o.cost
                    e.left = e.px + w.goldIn - o.cost
                end
                list[#list + 1] = e
            end
        end
        return list
    end,
    cells = function(e)
        return { e.label, e.done .. "%", tostring(e.n), GoldCell(e.x), GoldCell(e.px), GoldCell(e.deposits),
            e.cost and GoldCell(e.cost) or (DIM .. "?|r"), e.cost and BalanceCell(e.px, e.cost) or "",
            e.left and BalanceCell(e.px + e.deposits, e.cost) or "" }
    end,
    tip = function(e)
        return string.format("%s: %d%% of the trader week has passed. At this pace the week ends near %d sales and %s tax.%s",
            e.label, e.done, e.pn, U.FormatGold(e.px), e.cost and string.format(" With %s in member deposits so far, that is %s against the trader's %s.",
                U.FormatGold(e.deposits), U.FormatGold(e.px + e.deposits), U.FormatGold(e.cost)) or " The trader cost isn't known for this week.")
    end,
}

-- 4: average sale and sellers per week --------------------------------------------------------
V.stats = {
    sort = "start",
    columns = {
        { title = "Week", width = 230, sort = "label" },
        { title = "Sales", width = 80, sort = "n" },
        { title = "Items", width = 80, sort = "q" },
        { title = "Sellers", width = 80, sort = "sellers", tip = "Members who sold at least once." },
        { title = "Sold for", width = 130, sort = "v" },
        { title = "Tax", width = 115, sort = "x" },
        { title = "Average sale", width = 115, sort = "avg" },
        { title = "Tax per sale", width = 105, sort = "avgx" },
    },
    values = { start = function(e) return e.start end, avg = function(e) return Avg(e.v, e.n) end, avgx = function(e) return Avg(e.x, e.n) end },
    build = function(self)
        local list, guilds = {}, self:GetGuildsShown()
        local showGuild = #guilds > 1
        for _, guildId in ipairs(guilds) do
            for _, start in ipairs(self:PeriodStarts()) do
                local w = self:GetWeek(guildId, start)
                if w and w.sales > 0 then
                    list[#list + 1] = { start = start, g = guildId, label = WithGuild(self:WeekLabel(start), { g = guildId }, showGuild),
                        n = w.sales, q = w.qty, v = w.value, x = w.tax, sellers = Sellers(w) }
                end
            end
        end
        return list
    end,
    cells = function(e)
        return { e.label, tostring(e.n), tostring(e.q), tostring(e.sellers), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.n)), GoldCell(Avg(e.x, e.n)) }
    end,
    tip = function(e)
        return string.format("%s: %d sales by %d sellers, %s on average (%s tax each).", Plain(e.label), e.n, e.sellers, U.FormatGold(Avg(e.v, e.n)), U.FormatGold(Avg(e.x, e.n)))
    end,
}

-- 5: top sellers ------------------------------------------------------------------------------
V.sellers = {
    sort = "x",
    columns = {
        { title = "Seller", width = 230, sort = "label" },
        { title = "Sales", width = 80, sort = "n" },
        { title = "Sold for", width = 130, sort = "v" },
        { title = "Tax made", width = 115, sort = "x" },
        { title = "Share of tax", width = 110, sort = "x" },
        { title = "Average sale", width = 115, sort = "avg" },
        { title = "Weeks sold", width = 100, sort = "weeks", tip = "Trader weeks in the period they sold in." },
    },
    values = { avg = function(e) return Avg(e.v, e.n) end },
    build = function(self)
        local out = {}
        local showGuild = #self:GetGuildsShown() > 1
        for _, guildId in ipairs(self:GetGuildsShown()) do
            for _, start in ipairs(self:PeriodStarts()) do
                local w = self:GetWeek(guildId, start)
                for name, m in pairs(w and w.members or {}) do
                    if m.s > 0 then
                        local id = guildId .. "\t" .. name
                        local t = out[id] or { name = name, g = guildId, n = 0, v = 0, x = 0, weeks = 0 }
                        t.n, t.v, t.x, t.weeks = t.n + m.s, t.v + m.v, t.x + m.x, t.weeks + 1
                        out[id] = t
                    end
                end
            end
        end
        local list = ToList(out)
        for _, e in ipairs(list) do e.label = WithGuild(e.name, e, showGuild) end
        return list, Total(list, "x")
    end,
    cells = function(e, total)
        return { e.label, tostring(e.n), GoldCell(e.v), GoldCell(e.x), Share(e.x, total), GoldCell(Avg(e.v, e.n)), tostring(e.weeks) }
    end,
    tip = function(e) return string.format("%s, %s: %d sales for %s, %s tax. Right-click to whisper, mail or copy the name.", e.name, U.GuildName(e.g), e.n, U.FormatGold(e.v), U.FormatGold(e.x)) end,
    menu = function(self, control, e) self:ContactMenu(control, { name = e.name, g = e.g }) end,
}

-- 6: top items --------------------------------------------------------------------------------
V.items = {
    sort = "v",
    detail = true,
    columns = {
        { title = "Item", width = 290, sort = "label" },
        { title = "Sales", width = 75, sort = "n" },
        { title = "Items", width = 75, sort = "q" },
        { title = "Sold for", width = 130, sort = "v" },
        { title = "Tax", width = 105, sort = "x" },
        { title = "Price each", width = 110, sort = "each", tip = "Average price per single item." },
        { title = "Share", width = 80, sort = "v", tip = "Share of everything sold in the list (by gold)." },
    },
    values = { each = function(e) return Avg(e.v, e.q) end },
    build = function(self)
        local map, showGuild = self:SumDetails("items")
        local list = ToList(map)
        for _, e in ipairs(list) do
            local name = e.key
            if e.l then
                local quality = GetItemLinkDisplayQuality(e.l)
                local color = GetItemQualityColor(quality)
                name = color:Colorize(name)
            end
            e.label = WithGuild(name, e, showGuild)
        end
        return list, Total(list, "v")
    end,
    cells = function(e, total)
        return { e.label, tostring(e.n), tostring(e.q), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.q)), Share(e.v, total) }
    end,
    tip = function(e) return string.format("%s: sold %d times (%d items) for %s, %s each on average.", e.key, e.n, e.q, U.FormatGold(e.v), U.FormatGold(Avg(e.v, e.q))) end,
}

-- 7: top buyers -------------------------------------------------------------------------------
V.buyers = {
    sort = "v",
    detail = true,
    columns = {
        { title = "Buyer", width = 250, sort = "label" },
        { title = "Purchases", width = 100, sort = "n" },
        { title = "Items", width = 80, sort = "q" },
        { title = "Spent", width = 130, sort = "v" },
        { title = "Tax it made", width = 115, sort = "x" },
        { title = "Average buy", width = 115, sort = "avg" },
        { title = "Member", width = 90, sort = "member", tip = "Whether they are in that guild now." },
    },
    values = { avg = function(e) return Avg(e.v, e.n) end, member = function(e) return e.member and 1 or 0 end },
    build = function(self)
        local map, showGuild = self:SumDetails("buyers")
        local list = ToList(map)
        for _, e in ipairs(list) do
            e.member = U.IsMember(e.g, e.key)
            e.label = WithGuild(e.key, e, showGuild)
        end
        return list
    end,
    cells = function(e)
        return { e.label, tostring(e.n), tostring(e.q), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.n)), e.member and "yes" or (DIM .. "no|r") }
    end,
    tip = function(e) return string.format("%s bought %d times at %s's trader for %s. Right-click to whisper or copy the name.", e.key, e.n, U.GuildName(e.g), U.FormatGold(e.v)) end,
    menu = function(self, control, e)
        ClearMenu()
        AddCustomMenuItem("Whisper " .. e.key, function() GT.Actions.Warn(e.key, "", "", "whisper") end)
        AddCustomMenuItem("Mail " .. e.key, function() GT.Actions.Warn(e.key, "", "", "mail") end)
        AddCustomMenuItem("Copy " .. e.key, function() GT.Report:ShowCopy(e.key) end)
        ShowMenu(control)
    end,
}

-- 8: sales by hour ----------------------------------------------------------------------------
V.hours = {
    sort = "hour",
    columns = {
        { title = "Hour", width = 200, sort = "hour", tip = "On your PC's clock." },
        { title = "Sales", width = 80, sort = "n" },
        { title = "Sold for", width = 130, sort = "v" },
        { title = "Tax", width = 110, sort = "x" },
        { title = "Average sale", width = 115, sort = "avg" },
        { title = "Share of sales", width = 120, sort = "n" },
        { title = "", width = 140, sort = "n", tip = "Busier hours have longer bars." },
    },
    values = { hour = function(e) return -e.hour end, avg = function(e) return Avg(e.v, e.n) end },
    build = function(self)
        local map = self:SumDetails("hours")
        local byHour = {}
        for _, e in pairs(map) do
            local h = tonumber(e.key)
            local t = byHour[h] or { hour = h, n = 0, q = 0, v = 0, x = 0 }
            t.n, t.q, t.v, t.x = t.n + e.n, t.q + e.q, t.v + e.v, t.x + e.x
            byHour[h] = t
        end
        local list = {}
        for h = 0, 23 do
            local e = byHour[h] or { hour = h, n = 0, q = 0, v = 0, x = 0 }
            e.label = string.format("%02d:00 - %02d:00", h, (h + 1) % 24)
            list[#list + 1] = e
        end
        local most = 0
        for _, e in ipairs(list) do most = math.max(most, e.n) end
        for _, e in ipairs(list) do e.most = most end
        return list, Total(list, "n")
    end,
    cells = function(e, total)
        local bar = e.most > 0 and string.rep("||", math.floor(e.n * 30 / e.most + 0.5))   -- "||" shows one bar or ""
        return { e.label, tostring(e.n), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.n)), Share(e.n, total), "|cA08CFF" .. bar .. "|r" }
    end,
    tip = function(e) return string.format("%s: %d sales for %s.", e.label, e.n, U.FormatGold(e.v)) end,
}

-- Trader bidding (2026.12.17.11) ------------------------------------------------------------
-- Bids: your list (Modules/TraderBids.lua) next to the game's weekly bids. Bid history: what your
-- guild's own bids did, from the bids and refunds the Weeks view already reads. Plain facts only.

local NOTE_COLOR = { ok = "|c5EE6A0", warn = "|cFFC857", wait = "|cB4B0D8" }

-- The one guild the Bids buttons act on: the one picked, else the only guild shown where you may bid.
function TraderWeek:BidGuild()
    local picked = self:GetGuildFilter()
    if picked then return picked end
    local found
    for _, guildId in ipairs(self:GetGuildsShown()) do
        if GT.TraderBids.CanBid(guildId) then
            if found then return nil end
            found = guildId
        end
    end
    return found
end

local function BidMenu(self, control, e)
    local TB = GT.TraderBids
    ClearMenu()
    local items = {}
    if e.rank then
        items[#items + 1] = { "Edit planned amount", function() TB:AskAmount(e.g, e.name) end }
        if e.rank < #TB:Plan(e.g) then items[#items + 1] = { "Move down", function() TB:MovePlan(e.g, e.name, 1) end } end
        if e.rank > 1 then items[#items + 1] = { "Move up", function() TB:MovePlan(e.g, e.name, -1) end } end
    else
        items[#items + 1] = { "Add to my list", function() TB:AddToPlan(e.g, e.name, e.placed) end }
    end
    items[#items + 1] = { "Port to trader", function() TB:Port(e.name) end }
    if e.rank then items[#items + 1] = { "Remove from my list", function() TB:RemoveFromPlan(e.g, e.name) end } end
    for _, item in ipairs(items) do AddCustomMenuItem(item[1], item[2]) end
    ShowMenu(control)
end

local function TraderTip(name, lines)
    local TB = GT.TraderBids
    local info = TB:Info(name)
    local head
    if info then
        head = string.format("%s: %s, %s.", name, info.spot, info.zone)
        if info.meters then head = head .. string.format(" About %d m from the wayshrine you arrived at.", info.meters) end
    else
        head = name .. ": where it stands isn't known yet. Talk to it once and it is remembered."
    end
    table.insert(lines, 1, head)
    return table.concat(lines, "\n")
end

V.bids = {
    sort = "rank",
    columns = {
        { title = "#", width = 40, sort = "rank", tip = "Its place on your list. Your list's order is yours: the game opens the highest bid first, so put your amounts in the order you want." },
        { title = "Trader", width = 210, sort = "label" },
        { title = "Zone", width = 150, sort = "zone" },
        { title = "Planned", width = 120, sort = "planned", tip = "Your own amount. Right-click a row to type it." },
        { title = "Placed", width = 120, sort = "placed", tip = "The bid that is in, from the game's weekly bids list (the same list as the game's View weekly bids)." },
        { title = "Placed by", width = 150, sort = "who" },
        { title = "When", width = 110, sort = "at" },
        { title = "Note", width = 220, sort = "state", tip = "Checks only that the bids went in as you planned: not in yet, under or over your plan, two bids at the same amount, a bid that's in but not on your list." },
    },
    values = {
        rank = function(e) return -(e.rank or 999) end,
        zone = function(e) return zo_strlower(e.key) end,
        planned = function(e) return e.planned end,
        placed = function(e) return e.placed or 0 end,
        who = function(e) return zo_strlower(e.who or "") end,
        at = function(e) return e.at or 0 end,
        state = function(e) return e.state end,
    },
    build = function(self)
        local TB = GT.TraderBids
        local list = {}
        local guilds = self:GetGuildsShown()
        local showGuild = #guilds > 1
        for _, guildId in ipairs(guilds) do
            if TB.CanBid(guildId) then
                TB:AskBids(guildId)
                if not TB:IsAsking(guildId) then
                    for _, row in ipairs((TB:Compare(guildId))) do
                        row.g = guildId
                        row.label = WithGuild(row.name, row, showGuild)
                        row.key = TB:Place(row.name)
                        list[#list + 1] = row
                    end
                end
            elseif #TB:Plan(guildId) > 0 then
                for i, p in ipairs(TB:Plan(guildId)) do
                    list[#list + 1] = { g = guildId, rank = i, name = p.n, label = WithGuild(p.n, { g = guildId }, showGuild),
                        key = TB:Place(p.n), planned = p.a, note = "your rank can't see bids here", state = "wait" }
                end
            end
        end
        return list
    end,
    cells = function(e)
        return { e.rank and tostring(e.rank) or "", e.label, e.key ~= "" and e.key or "|c8A86B0unknown|r",
            e.planned > 0 and GoldCell(e.planned) or "|c8A86B0-|r", e.placed and GoldCell(e.placed) or "|c8A86B0-|r",
            e.who or "", e.at and os.date("%a %H:%M", e.at) or "", (NOTE_COLOR[e.state] or "") .. e.note .. "|r" }
    end,
    tip = function(e)
        local lines = {}
        if e.rank then lines[#lines + 1] = string.format("#%d on your %s list.", e.rank, U.GuildName(e.g)) end
        if e.placed then lines[#lines + 1] = string.format("Bid in: %s by %s, %s.", U.FormatGold(e.placed), e.who or "?", U.FormatDate(e.at)) end
        local h = TraderWeek:TraderHistory(e.g, e.name)
        if h then lines[#lines + 1] = h.summary end
        lines[#lines + 1] = "|cB4B0D8Right-click for options.|r"
        return TraderTip(e.name, lines)
    end,
    menu = BidMenu,
    note = function(self)
        local TB = GT.TraderBids
        local parts = {}
        for _, guildId in ipairs(self:GetGuildsShown()) do
            if TB.CanBid(guildId) or #TB:Plan(guildId) > 0 then parts[#parts + 1] = TB:StatusText(guildId) end
        end
        if #parts == 0 then return "Your rank can't see trader bids in the guilds shown." end
        return table.concat(parts, " ")
    end,
}

-- Bid history -----------------------------------------------------------------------------------
-- Per trader week, a refunded bid either lost (it went for more) or was never opened: the game
-- opens the highest bid first, so every refunded bid under the one that won was never in play.

local HISTORY_SHOW = {
    { id = "all", label = "All" },
    { id = "lost", label = "Lost" },
    { id = "notopened", label = "Not opened" },
    { id = "won", label = "Won" },
}
local RESULT_WORD = { won = "won", lost = "lost (it went for more)", notopened = "not opened (a higher bid of yours won)", pending = "bidding open" }

-- { [trader key] = { name, g, bids, won, lost, notopened, wonAt, wonWhen, lostAt, last = { start, result }, weeks = { lines } } }
function TraderWeek:BidHistory(guildId)
    local out = {}
    local starts = {}
    for start in pairs(self.data.weeks[guildId] or {}) do starts[#starts + 1] = start end
    table.sort(starts, function(a, b) return a > b end)
    for _, start in ipairs(starts) do
        local w = self.data.weeks[guildId][start]
        if w.bidList and #w.bidList > 0 then
            local o = self:GetTraderOutcome(start, w)
            local top = 0
            for _, b in ipairs(o.bids) do
                if b.result == "won" and b.a > top then top = b.a end
            end
            for _, b in ipairs(o.bids) do
                local result = b.result
                if result == "lost" and top > 0 and b.a < top then result = "notopened" end
                local name = GT.TraderBids.Name(b.k) or "?"
                local key = zo_strlower(name)
                local h = out[key]
                if not h then
                    h = { name = name, g = guildId, bids = 0, won = 0, lost = 0, notopened = 0, pending = 0, weeks = {} }
                    out[key] = h
                end
                h.bids = h.bids + 1
                h[result] = h[result] + 1
                if result == "won" and not h.wonAt then h.wonAt, h.wonWhen = b.a, start end
                if result == "lost" and (not h.lostAt or b.a > h.lostAt) then h.lostAt, h.lostWhen = b.a, start end
                h.last = h.last or { start = start, result = result }
                h.weeks[#h.weeks + 1] = string.format("%s: %s, %s.", ShortDate(start), U.FormatGold(b.a), RESULT_WORD[result])
            end
        end
    end
    return out
end

-- A trader's history in one guild, with a one-line summary, or nil when the guild never bid there.
function TraderWeek:TraderHistory(guildId, name)
    if not guildId then return nil end
    local h = self:BidHistory(guildId)[zo_strlower(name or "")]
    if not h then return nil end
    local parts = {}
    if h.wonAt then parts[#parts + 1] = string.format("won here at %s (%s)", U.FormatGold(h.wonAt), ShortDate(h.wonWhen)) end
    if h.lostAt then parts[#parts + 1] = string.format("lost here at %s (%s)", U.FormatGold(h.lostAt), ShortDate(h.lostWhen)) end
    h.summary = #parts > 0 and ("Your guild's bids: " .. table.concat(parts, ", ") .. ".") or "Your guild's bids here were never opened."
    return h
end

V.history = {
    sort = "label",
    columns = {
        { title = "Trader", width = 210, sort = "label" },
        { title = "Zone", width = 150, sort = "zone" },
        { title = "Bids", width = 60, sort = "bids", tip = "Bids your guild placed there in the kept trader weeks." },
        { title = "Won", width = 60, sort = "won" },
        { title = "Lost", width = 60, sort = "lost", tip = "Opened and lost: that trader went for more than the bid." },
        { title = "Not opened", width = 100, sort = "notopened", tip = "Refunded without being opened: a higher bid of yours won first." },
        { title = "Won here at", width = 130, sort = "wonAt", tip = "The latest amount that won there." },
        { title = "Lost here at", width = 130, sort = "lostAt", tip = "The highest amount that lost there (it went for more)." },
        { title = "Last bid", width = 200, sort = "lastAt" },
    },
    values = {
        zone = function(e) return zo_strlower(e.key) end,
        wonAt = function(e) return e.wonAt or 0 end,
        lostAt = function(e) return e.lostAt or 0 end,
        lastAt = function(e) return e.last and e.last.start or 0 end,
    },
    build = function(self)
        local TB = GT.TraderBids
        local show = self.sv.filter.historyShow or "all"
        local list = {}
        local guilds = self:GetGuildsShown()
        local showGuild = #guilds > 1
        for _, guildId in ipairs(guilds) do
            for _, h in pairs(self:BidHistory(guildId)) do
                if show == "all" or h[show] > 0 then
                    h.label = WithGuild(h.name, h, showGuild)
                    h.key = TB:Place(h.name)
                    list[#list + 1] = h
                end
            end
        end
        return list
    end,
    cells = function(e)
        local function Dim(n) return n > 0 and tostring(n) or "|c8A86B00|r" end
        return { e.label, e.key ~= "" and e.key or "|c8A86B0unknown|r", tostring(e.bids), Dim(e.won), Dim(e.lost), Dim(e.notopened),
            e.wonAt and GoldCell(e.wonAt) or "|c8A86B0never|r", e.lostAt and GoldCell(e.lostAt) or "|c8A86B0-|r",
            e.last and string.format("%s, %s", ShortDate(e.last.start), e.last.result == "notopened" and "not opened" or e.last.result) or "" }
    end,
    tip = function(e)
        local lines = {}
        for i = 1, math.min(#e.weeks, 12) do lines[#lines + 1] = e.weeks[i] end
        lines[#lines + 1] = "|cB4B0D8Right-click for options.|r"
        return TraderTip(e.name, lines)
    end,
    menu = function(self, control, e)
        local TB = GT.TraderBids
        ClearMenu()
        if not TB:PlanIndex(e.g, e.name) then AddCustomMenuItem("Add to my list", function() TB:AddToPlan(e.g, e.name) end) end
        AddCustomMenuItem("Port to trader", function() TB:Port(e.name) end)
        ShowMenu(control)
    end,
}

-- Add trader: every trader the addon knows, in a menu per zone.
function TraderWeek:AddTraderMenu(button)
    local TB = GT.TraderBids
    local guildId = self:BidGuild()
    if not guildId then
        U.Print("Pick one guild in the Guild drop-down first, so Guild Toolset knows whose list to add to.")
        return
    end
    local zones, names = TB:ByZone()
    ClearMenu()
    for _, zone in ipairs(names) do
        local entries = {}
        for _, info in ipairs(zones[zone]) do
            local name = info.name
            local onList = TB:PlanIndex(guildId, name) ~= nil
            local text = string.format("%s, %s%s", name, info.spot, info.meters and string.format(" (%d m)", info.meters) or "")
            entries[#entries + 1] = { label = onList and (text .. " (on your list)") or text, disabled = onList,
                callback = function() TB:AddToPlan(guildId, name) end }
        end
        AddCustomSubMenuItem(zone, entries)
    end
    ShowMenu(button)
end

-- The rows of a view: built, filtered by the search box, sorted by the picked column.
function TraderWeek:ViewList(id)
    local view = self.views[id]
    local f = self.sv.filter
    local list, total = view.build(self)
    local search = zo_strlower(zo_strtrim(f.search or ""))
    if search ~= "" then
        local kept = {}
        for _, e in ipairs(list) do
            if zo_strlower(Plain(e.label or "")):find(search, 1, true) or (e.key and zo_strlower(tostring(e.key)):find(search, 1, true)) then
                kept[#kept + 1] = e
            end
        end
        list = kept
    end
    local sort = f.sorts[id] or { key = view.sort, desc = view.sort ~= "label" }
    local value = (view.values and view.values[sort.key]) or (sort.key == "label" and LABEL) or NUM(sort.key)
    table.sort(list, function(a, b)
        local va, vb = value(a), value(b)
        if va == vb then return LABEL(a) < LABEL(b) end
        if sort.desc then return va > vb end
        return va < vb
    end)
    return list, total
end

function TraderWeek:ViewRows(id)
    local view = self.views[id]
    local list, total = self:ViewList(id)
    local rows = {}
    for _, e in ipairs(list) do
        local row = { cells = view.cells(e, total), tooltip = view.tip(e) }
        if view.menu then row.OnRightClick = function(control) view.menu(self, control, e) end end
        rows[#rows + 1] = row
    end
    return rows
end

function TraderWeek:ViewExportLines(id)
    local view = self.views[id]
    local titles = {}
    for i, column in ipairs(view.columns) do titles[i] = column.title ~= "" and column.title or "Bar" end
    local lines = { table.concat(titles, "\t") }
    local list, total = self:ViewList(id)
    for _, e in ipairs(list) do
        local cells = {}
        for i, cell in ipairs(view.cells(e, total)) do cells[i] = Clean(Plain(cell)) end
        lines[#lines + 1] = table.concat(cells, "\t")
    end
    return lines
end

-- The words for the summary line about a view.
function TraderWeek:ViewNote(id)
    local view = self.views[id]
    local search = zo_strtrim(self.sv.filter.search or "")
    if not view then
        if search == "" then return "" end
        return string.format("%s |cFFC857Only rows matching \"%s\" (the search box).|r", VIEW_BY_ID[id].tip, search)
    end
    local parts = { VIEW_BY_ID[id].tip }
    if USES_PERIOD[id] then parts[#parts + 1] = "Period: " .. self:PeriodText() .. "." end
    if view.detail then
        parts[#parts + 1] = string.format("Kept for the last %d trader weeks, for the guilds ticked in the guild settings.", DETAIL_WEEKS)
    elseif id == "days" or id == "hours" then
        parts[#parts + 1] = "For the guilds ticked in the guild settings."
    end
    if view.note then
        local extra = view.note(self)
        if extra ~= "" then parts[#parts + 1] = extra end
    end
    if search ~= "" then parts[#parts + 1] = string.format("|cFFC857Only rows matching \"%s\" (the search box).|r", search) end
    return table.concat(parts, " ")
end


-- Guild drop-down for a tab's footer; the choice is kept in that tab's filter.
local function GuildButton(self, f)
    return GT.Report.GuildChoiceButton(f.guildId, "Pick which guilds to show.", function(value) f.guildId = value end, true)
end

function TraderWeek:TabRows()
    local view = self.sv.filter.view
    if self.views[view] then return self:ViewRows(view) end
    local rows = view == "traders" and self:GetTraderRows() or self:GetWeekRows()
    -- the search box matches the first two columns (week or trader, and guild names)
    local search = zo_strlower(zo_strtrim(self.sv.filter.search or ""))
    if search == "" then return rows end
    local kept = {}
    for _, row in ipairs(rows) do
        local text = zo_strlower(((row.cells[1] or "") .. " " .. (row.cells[2] or "")):gsub("|c%x%x%x%x%x%x", ""))
        if text:find(search, 1, true) then kept[#kept + 1] = row end
    end
    return kept
end

function TraderWeek:MemberTabSort(mf, key)
    if mf.sort == key then
        mf.desc = not mf.desc
    else
        mf.sort, mf.desc = key, key ~= "name"
    end
end

function TraderWeek:RegisterTab()
    local f = self.sv.filter
    if not VIEW_BY_ID[f.view] then f.view = "weeks" end
    local mf = self.sv.memberFilter
    local function Members() return f.view == "members" end
    f.weekOffset, f.sort, f.desc = nil, nil, nil
    f.period = f.period or "this"
    f.sorts = f.sorts or {}
    f.search = f.search or ""
    -- 2026.12.11.05: the buttons of the old Member sales tab, with the View button second.
    local function MemberButtons(viewButton)
        local selected = self:SelectedWeekStart()
        local list = {
            viewButton,
            GuildButton(self, mf),
            { label = "When: " .. (selected and ShortDate(selected) or "All weeks"), filter = true,
              tip = function()
                  return string.format("Pick which trader week to show, or All weeks for each member's totals over everything stored. The addon keeps %d weeks (\"Weeks to keep\" in settings) and the first time it could only read back as far as the first-run look-back.", self.sv.keepWeeks)
              end, fn = function(button)
                ClearMenu()
                local allLabel = self:SelectedWeekLabel()
                if selected then
                    local oldest = self:OldestWeekStart()
                    allLabel = oldest and ("All weeks (since " .. ShortDate(oldest) .. ")") or "All weeks"
                end
                AddCustomMenuItem(GT.Report.Pick(allLabel, not selected), function()
                    mf.weekOffset = -1
                    GT.Report:Refresh()
                end)
                for i, start in ipairs(self:GetWeekStarts()) do
                    local label = self:WeekLabel(start)
                    AddCustomMenuItem(GT.Report.Pick(label, start == selected), function()
                        mf.weekOffset = i - 1
                        GT.Report:Refresh()
                    end)
                end
                ShowMenu(button)
            end },
            { label = "Post top ten",
              tip = function()
                  return "Put the top ten sellers " .. self:SelectedPeriodText() .. " (by Sold for) in the guild chat box, ready for you to press Enter. A long list is split into parts: each part follows after you send the one before. With more than one guild shown, pick the guild."
              end, fn = function(button)
                local guilds = self:GetGuildsShown(mf)
                if #guilds == 1 then
                    self:PostTopTen(guilds[1])
                    return
                end
                ClearMenu()
                for _, guildId in ipairs(guilds) do
                    AddCustomMenuItem(U.GuildName(guildId), function() self:PostTopTen(guildId) end)
                end
                ShowMenu(button)
            end },
        }
        table.insert(list, 3, table.remove(list, 2))   -- View, When, Guild, then Post top ten
        return list
    end

    -- 2026.12.15 (ESOUI checker): the longer handlers are named local functions, not multi-line
    -- table fields (the checker reads `UpperCaseName = function(` lines as globals).
    local function TabSort(key)
        if Members() then self:MemberTabSort(mf, key) return end
        local view = self.views[f.view]
        if not view then return end
        local sort = f.sorts[f.view] or { key = view.sort, desc = view.sort ~= "label" }
        if sort.key == key then sort.desc = not sort.desc else sort.key, sort.desc = key, key ~= "label" end
        f.sorts[f.view] = sort
    end
    local function TabRows()
        if not Members() then return self:TabRows() end
        -- the search box matches the member's name
        local rows, search = self:GetMemberRows(), zo_strlower(zo_strtrim(f.search or ""))
        if search == "" then return rows end
        local kept = {}
        for _, row in ipairs(rows) do
            if zo_strlower(Plain(row.cells[1])):find(search, 1, true) then kept[#kept + 1] = row end
        end
        return kept
    end
    GT.Report:RegisterTab({
        id = "trader",
            GetOffText = function() return GT:FeatureOffText(self.sv.enabled, "Trader and sales tracking") end,
        title = "Trader",
        about = {
            "Shows what each week's guild trader cost, every bid, and whether sales tax and member deposits paid for it.",
            "View: Member sales shows one trader week per member: what they sold, the tax that earned, and the gold and items they gave or took.",
            "Totals are per trader week, from the guild history LibHistoire has saved. The first weeks fill in a little after you turn it on.",
        },
        emptyText = function()
            if Members() then return "No sales or bank activity for this week yet." end
            return "No trader weeks yet. They fill in as guild history loads."
        end,
        tip = "Trader management: what each week's trader cost, every bid, and whether revenue (tax plus member deposits) paid for it.",
        columns = function()
            if Members() then return MEMBER_COLUMNS end
            if self.views[f.view] then return self.views[f.view].columns end
            return f.view == "traders" and TRADER_COLUMNS or WEEK_COLUMNS
        end,
        sortKey = function()
            if Members() then return mf.sort, mf.desc end
            local sort = f.sorts[f.view]
            if sort then return sort.key, sort.desc end
            local view = self.views[f.view]
            if view then return view.sort, view.sort ~= "label" end
            return nil, false
        end,
        OnSort = TabSort,
        searchable = true,
        searchText = f.search,
        OnSearchChanged = function(text) f.search = text end,
        GetSummary = function() return Members() and self:GetMemberSummary() or self:GetSummary() end,
        GetRows = TabRows,
        footer = function()
            -- 2026.12.11.08: View, When, Guild (the same order as every tab), then actions.
            local buttons = {
                GuildButton(self, f),
                { label = "View: " .. VIEW_BY_ID[f.view].label, filter = true,
                  tip = "Pick what to show: weeks, member sales, traders, sales per day, this week against last, the projected week, average sale and sellers, top sellers, top items, top buyers, sales by hour, your bids or your bid history.",
                  fn = function(button)
                    ClearMenu()
                    for _, v in ipairs(VIEWS) do
                        AddCustomMenuItem(GT.Report.Pick(v.label, v.id == f.view), function()
                            f.view = v.id
                            GT.Report:Refresh()
                        end, nil, nil, nil, nil, nil, nil, nil,
                        function(itemControl) GT.Report.ShowMenuTip(itemControl, v.tip) end, GT.Report.HideTip)
                    end
                    ShowMenu(button)
                end },
            }
            if Members() then return MemberButtons(buttons[2]) end
            if USES_PERIOD[f.view] then
                local current = f.period
                local label = "This week"
                for _, p in ipairs(PERIODS) do if p.id == current then label = p.label end end
                buttons[#buttons + 1] = { label = "When: " .. label, tip = "Pick which trader weeks to count.", filter = true, fn = function(button)
                    ClearMenu()
                    for _, p in ipairs(PERIODS) do
                        AddCustomMenuItem(GT.Report.Pick(p.label, p.id == current), function()
                            f.period = p.id
                            GT.Report:Refresh()
                        end)
                    end
                    ShowMenu(button)
                end }
            end
            -- 2026.12.17.11: Bid history's Show drop-down (All first, then A to Z)
            if f.view == "history" then
                buttons[#buttons + 1] = GT.Report.ChoiceButton("Show: ", HISTORY_SHOW, f.historyShow or "all",
                    "Pick which bids to show: all, or only traders where a bid lost, was never opened, or won.",
                    function(value) f.historyShow = value end)
            end
            -- Guild goes last of the drop-downs.
            table.insert(buttons, table.remove(buttons, 1))
            -- 2026.12.17.11: the Bids view's actions, after the drop-downs (A to Z)
            if f.view == "bids" then
                buttons[#buttons + 1] = { label = "Add trader",
                    tip = "Adds a trader to your list, picked from every guild trader by zone. It goes to the bottom with no amount: right-click it to type yours. Needs one guild picked in the Guild drop-down.",
                    fn = function(button) self:AddTraderMenu(button) end }
                buttons[#buttons + 1] = { label = "Check bids",
                    tip = "Asks the game for this week's bids again and says in chat how they stand against your list.",
                    fn = function()
                        local guildId = self:BidGuild()
                        if not guildId then U.Print("Pick one guild in the Guild drop-down first.") return end
                        GT.TraderBids:CheckNow(guildId)
                    end }
                buttons[#buttons + 1] = { label = "Next trader",
                    tip = "Takes you to the first trader on your list with no bid in yet, or with a bid under your plan, top of the list first. You still walk to the trader and press Bid. Also on a key: Controls > Fury's Guild Toolset.",
                    fn = function() GT.TraderBids:NextTrader(self:BidGuild()) end }
            end
            return buttons
        end,
        GetExportLines = function() return Members() and self:GetMemberExportLines() or self:GetExportLines() end,
    })

end

-- Settings -----------------------------------------------------------------------------

function TraderWeek:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    options[#options + 1] = { type = "submenu", name = "Trader and sales", state = function() return sv.enabled end, controls = {
        { type = "checkbox", name = "Keep weekly trader and bank totals", getFunc = function() return sv.enabled end,
          tooltip = "Guild store sales and tax, trader bids, and bank gold and item donations per trader week, for every guild.",
          setFunc = function(v) sv.enabled = v end, default = defaults.enabled, requiresReload = true },
        { type = "slider", name = "Weeks to keep", min = 4, max = 52, step = 1,
          tooltip = "How many trader weeks to keep, including this one. The first time, the addon can only read as far back as the first-run look-back setting.",
          getFunc = function() return sv.keepWeeks end, setFunc = function(v) sv.keepWeeks = v; self:Prune() end, default = defaults.keepWeeks },
    } }
end
