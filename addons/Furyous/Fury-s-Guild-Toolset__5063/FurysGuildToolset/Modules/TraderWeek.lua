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
--   detailsFrom [guildId] = the first sale (event id) the regular reader counted with its details
--     while detailsDone wasn't set yet (2026.12.21.08), so the details pass leaves it and every later one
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
    data.detailsFrom = data.detailsFrom or {}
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
            data.detailsFrom[guildId] = nil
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
-- Sales the regular reader counted with their details are skipped (from data.detailsFrom on).
-- 2026.12.21.08: that place is saved. Before, only the sales of this session were skipped, so after
-- a /reloadui part way through the first read the sales of the session before were added twice.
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
    local skipFrom = self.data.detailsFrom[guildId]
    processor:SetAfterEventTime(from - 1)
    processor:SetNextEventCallback(function(event)
        local info = GT.History.CopyEventInfo(event)
        if info.isRedacted or (skipFrom and info.eventId >= skipFrom) or info.timestampS >= untilTs then return end
        if info.eventType ~= GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD then return end
        local start = self:WeekStart(info.timestampS)
        weeks[start] = weeks[start] or {}
        self:AddDetails(guildId, info, weeks[start], days)
    end)
    processor:SetRegisteredForFutureEventsCallback(function()
        processor:Stop()
        if self.data.detailsDone[guildId] then return end
        self.data.detailsDone[guildId] = true
        self.data.detailsFrom[guildId] = nil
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
    return GT.Theme.OsDate("%b %d", ts)
end

function TraderWeek:WeekLabel(start)
    local current = self:CurrentWeekStart()
    local range = ShortDate(start) .. " - " .. ShortDate(start + WEEK)
    if start == current then return string.format(GetString(SI_FURYSGUILDTOOLSET_THIS_WEEK_RANGE), range) end
    if start == current - WEEK then return string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_RANGE), range) end
    if start == current + WEEK then return string.format(GetString(SI_FURYSGUILDTOOLSET_NEXT_WEEK_RANGE), range) end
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
        if not self.data.detailsDone[guildId] and GT:IsAlertGuild(guildId) then
            local from = self.data.detailsFrom[guildId]
            if not from or info.eventId < from then self.data.detailsFrom[guildId] = info.eventId end
        end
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

-- Sorts out the bids placed for a week's trader. Returns:
--   { bids = { { k, a, who, ts, result = "won" | "lost" | "pending" | "unknown", raised } },
--     all = total bid, cost = what the trader really cost (the winning bid + traders hired
--     outright), won = name of the trader won or hired, pending = true while bidding is still open }
-- 2026.12.23.07 (full review E2): one line per trader.
--   * A raised bid is a second line in the bank history holding only the extra gold, so the
--     lines for one trader are added up.
--   * The refund gives the whole bid back as one line: a trader with a refund lost, and what
--     came back is what was bid.
--   * A guild wins one trader at most. Of the bids without a refund, the trader the guild had
--     that week (w.trader) won; when only one is left, that one won. When several are left and
--     the trader is not known, none is counted: they read "unknown" and the cost is not known.
-- Before, every line was its own bid: a raise counted as a second winning bid, and every bid
-- whose refund was not read yet counted as won and was added to the cost.
local function TraderKey(text)
    local TB = GT.TraderBids
    local key = TB and TB.Key(text)
    return key or zo_strlower(KioskName(text) or "?")
end

function TraderWeek:GetTraderOutcome(start, w)
    local pending = start > self:CurrentWeekStart()
    local byKey, list = {}, {}
    for _, b in ipairs(w.bidList) do
        local key = TraderKey(b.k)
        local e = byKey[key]
        if not e then
            e = { key = key, k = b.k, a = 0, who = b.who, ts = b.ts, parts = 0, refund = 0, refunds = 0 }
            byKey[key] = e
            list[#list + 1] = e
        end
        e.a, e.parts = e.a + b.a, e.parts + 1
    end
    local out = { bids = {}, all = w.bids, cost = w.hires, pending = pending }
    if not pending then
        for _, r in ipairs(w.refundList) do
            local e = byKey[TraderKey(r.k)]
            if e then e.refund, e.refunds = e.refund + r.a, e.refunds + 1 end
        end
    end
    local open = {}   -- bids with no refund: one of them won
    for _, e in ipairs(list) do
        if pending then
            e.result = "pending"
        elseif e.refunds > 0 then
            e.result = "lost"
            e.a = e.refund
        else
            open[#open + 1] = e
        end
    end
    local held = w.trader and TraderKey(w.trader)
    local winner
    if #open == 1 and (not held or held == open[1].key) then
        winner = open[1]
    elseif held then
        for _, e in ipairs(open) do
            if e.key == held then winner = e end
        end
    end
    local unsure = false
    for _, e in ipairs(open) do
        if e == winner then
            e.result = "won"
        elseif winner or #w.hireList > 0 then
            e.result = "lost"   -- no refund on record, but another trader was won or hired
        else
            e.result = "unknown"
            unsure = true
        end
    end
    if winner then
        out.cost = out.cost + winner.a
        out.won = KioskName(winner.k)
    end
    for _, e in ipairs(list) do
        out.bids[#out.bids + 1] = { k = e.k, a = e.a, who = e.who, ts = e.ts, result = e.result, raised = e.parts > 1 }
    end
    for _, h in ipairs(w.hireList) do out.won = out.won or KioskName(h.k) end
    out.won = out.won or w.trader
    -- No bid of ours recorded (placed before the addon could see it) but we know the trader.
    out.costKnown = (pending or #w.bidList > 0 or #w.hireList > 0 or not out.won) and not unsure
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
    return oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS_SINCE_DATE), ShortDate(oldest)) or GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS)
end

-- Rows: weeks view -------------------------------------------------------------------

local WEEK_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_WEEK), width = 215, tip = GetString(SI_FURYSGUILDTOOLSET_TRADER_WEEKS_START_WHEN_TRADERS_CHANGE) },
    { title = GetString(SI_GUILDHISTORYEVENTCATEGORY3), width = 150, tip = GetString(SI_FURYSGUILDTOOLSET_THE_TRADER_YOU_WON_OR_HIRED) },
    { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 70, tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_SOLD_IN_THE_GUILD_STORE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAX_EARNED), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_EACH) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_IN), width = 115, tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_MEMBERS_DEPOSITED_COUNTS_AS_GUILD) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TRADER_COST), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THIS_WEEK_S_TRADER_REALLY) },
    { title = GetString(SI_FURYSGUILDTOOLSET_REVENUE_COST), width = 130, tip = GetString(SI_FURYSGUILDTOOLSET_REVENUE_TAX_EARNED_PLUS_GOLD_MEMBERS) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_OUT), width = 115, tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THAT_LEFT_THE_BANK_FOR) },
}

local function GoldCell(amount)
    -- 1.34.79: in Stealth mode every gold cell reads the same, zeros included, so a column
    -- does not show who has an amount and who has none
    if LibFury:HidesGold() then return LibFury.MASK_TEXT end
    if amount == 0 then return "|c" .. GT.Theme.HEX.MUTED .. "0|r" end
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
    if cost == 0 and tax == 0 then return "|c" .. GT.Theme.HEX.MUTED .. "0|r" end
    local pct = Percent(tax, cost)
    local text = (diff >= 0 and "+" or "-") .. U.FormatGold(math.abs(diff)) .. (pct and string.format(" (%d%%)", pct) or "")
    return (diff >= 0 and "|c" .. GT.Theme.HEX.GOOD or "|c" .. GT.Theme.HEX.BAD) .. text .. "|r"
end

local RESULT_LABEL = { won = GetString(SI_FURYSGUILDTOOLSET_WON_2), lost = GetString(SI_FURYSGUILDTOOLSET_LOST_REFUNDED), pending = GetString(SI_FURYSGUILDTOOLSET_BIDDING_OPEN),
    unknown = GetString(SI_FURYSGUILDTOOLSET_UNKNOWN) }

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
    lines[#lines + 1] = string.format(GetString(o.pending and SI_FURYSGUILDTOOLSET_TRADER_NAME_BIDDING_STILL_OPEN or SI_FURYSGUILDTOOLSET_TRADER_NAME), o.won or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN))
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_ITEMS_BY_SELLERS_SOLD_FOR), w.sales, w.qty, Sellers(w),
        U.FormatGold(w.value), U.FormatGold(w.tax))
    if #o.bids > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BIDS_FOR_THIS_WEEK_S_TRADER), U.FormatGold(o.all))
        for _, line in ipairs(BidLines(o)) do lines[#lines + 1] = line end
    end
    if #w.hireList > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_HIRED_OUTRIGHT_LIST), KioskList(w.hireList)) end
    if o.pending then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_TRADER_COST_KNOWN_AFTER_THE_TRADER)
    elseif o.costKnown then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TRADER_COST_REVENUE_COVERED_OF_IT), U.FormatGold(o.cost),
            Percent(Revenue(w), o.cost) and (Percent(Revenue(w), o.cost) .. "%") or "all")
    else
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_TRADER_COST_UNKNOWN_THE_BID_WAS)
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_REVENUE_TAX_MEMBER_DEPOSITS), U.FormatGold(Revenue(w)), U.FormatGold(w.tax),
        U.FormatGold(w.goldIn))
    if prev and not o.pending then
        local now, before = Revenue(w), Revenue(prev)
        local change = Percent(now - before, before)
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_REVENUE_VS_THE_WEEK_BEFORE), (now >= before) and "+" or "-",
            U.FormatGold(math.abs(now - before))) .. (change and string.format(" (%+d%%)", change) or "")
    end
    if w.heraldry > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_HERALDRY_GOLD), U.FormatGold(w.heraldry)) end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GOLD_IN_DEPOSITS_WITHDRAWN_BY_MEMBERS), U.FormatGold(w.goldIn), w.goldInN,
        U.FormatGold(w.goldOut), w.goldOutN)
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GOLD_OUT_IN_ALL_TRADER_HERALDRY), U.FormatGold(GoldOut(w, o)))
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ITEMS_STACKS_IN_ITEMS_STACKS_OUT), w.stacksIn, w.qtyIn, w.stacksOut, w.qtyOut)
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_NET_TAX_AND_DEPOSITS_MINUS_GOLD), U.FormatGold(NetGold(w, o)))
    if w.bankGold then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BANK_GOLD_COUNTED), U.FormatGold(w.bankGold), U.ShownDate(w.bankGoldTs)) end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ROSTER_JOINED_LEFT_KICKED), w.joined, w.left, w.kicked)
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
                    costCell, balanceCell = GetString(SI_FURYSGUILDTOOLSET_BIDDING), ""
                elseif not o.costKnown then
                    costCell, balanceCell = "|c" .. GT.Theme.HEX.SUB .. "?|r", ""
                else
                    costCell, balanceCell = GoldCell(o.cost), BalanceCell(Revenue(w), o.cost)
                end
                rows[#rows + 1] = {
                    cells = { label, o.won or "|c" .. GT.Theme.HEX.SUB .. "-|r", tostring(w.sales), GoldCell(w.tax), GoldCell(w.goldIn), costCell,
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
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 236, sort = "name" },
    { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 110, sort = "sales", tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_THIS_MEMBER_SOLD_IN_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 125, sort = "value", tip = GetString(SI_FURYSGUILDTOOLSET_TOTAL_PRICE_OF_WHAT_THEY_SOLD) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAX_MADE), width = 115, sort = "tax", tip = GetString(SI_FURYSGUILDTOOLSET_TAX_THE_GUILD_EARNED_FROM_THEIR) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_GIVEN), width = 120, sort = "goldIn", tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_THEY_DEPOSITED_IN_THE_GUILD) },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_GIVEN), width = 115, sort = "stacksIn", tip = GetString(SI_FURYSGUILDTOOLSET_STACKS_THEY_DEPOSITED_ITEMS_IN_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN), width = 115, sort = "goldOut", tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_THEY_WITHDREW) },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN), width = 110, sort = "stacksOut", tip = GetString(SI_FURYSGUILDTOOLSET_STACKS_THEY_WITHDREW) },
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
    if LibFury.LANG ~= "en" then return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_ORDINAL), n) end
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
    if offset < 0 then return GetString(SI_FURYSGUILDTOOLSET_OUT_PERIOD_ALL) end
    if offset == 0 then return GetString(SI_FURYSGUILDTOOLSET_OUT_PERIOD_THIS) end
    if offset == 1 then return GetString(SI_FURYSGUILDTOOLSET_OUT_PERIOD_LAST) end
    -- os.date only knows English month names: other languages get a number date.
    local day = LibFury.LANG == "en" and os.date("%b %d", self:SelectedWeekStart()) or os.date("%Y-%m-%d", self:SelectedWeekStart())
    return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_PERIOD_WEEK_OF), day)
end

-- e: a Member sales entry with rank (by Sold for, within its guild) and sellers (how many sold).
-- The mail is only filled in; nothing is sent until you press Send.
function TraderWeek:CongratsMail(e)
    local m, rank, guild = e.m, e.rank, U.GuildName(e.g)
    local period = self:SelectedPeriodText()
    local subject = rank == 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SUBJ_1), period) or string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SUBJ_N), rank, period)
    local where = (rank == 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WHERE_1), period, guild) or string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WHERE_N), Ordinal(rank), period, guild))
        .. (e.sellers > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OUT_OF), e.sellers) or "")
    local opener
    if rank == 1 then
        opener = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OPEN_1), where)
    elseif rank <= 3 then
        opener = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OPEN_3), where)
    elseif rank <= 10 then
        opener = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OPEN_10), where)
    else
        opener = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OPEN_ELSE), where)
    end
    local listings = string.format(m.s == 1 and GetString(SI_FURYSGUILDTOOLSET_OUT_LISTINGS_1) or GetString(SI_FURYSGUILDTOOLSET_OUT_LISTINGS_N), LibFury.Num(m.s))
    local body = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_CONGRATS_BODY),
        e.name, opener, listings, U.FormatGold(m.v), U.FormatGold(m.x),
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
        U.Print(GetString(SI_FURYSGUILDTOOLSET_PART_OF_IS_IN_THE_GUILD), post.total - #post.parts, post.total,
            #post.parts > 0 and (GetString(SI_FURYSGUILDTOOLSET_AND_THE_NEXT_PART_FOLLOWS)) or "")
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_POST_IS_IN_THE_GUILD))
    end
end

function TraderWeek:PostToGuild(guildId, parts)
    if CHAT_SYSTEM:IsTextEntryOpen() then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_TYPING_IN_CHAT_SEND))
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
    local sales = string.format(m.s == 1 and GetString(SI_FURYSGUILDTOOLSET_OUT_SALES_1) or GetString(SI_FURYSGUILDTOOLSET_OUT_SALES_N), LibFury.Num(m.s))
    if e.rank == 1 then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SHOUT_1), e.name, period, sales, U.FormatGold(m.v), U.FormatGold(m.x))
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SHOUT_N), e.name, e.rank, period, sales, U.FormatGold(m.v), U.FormatGold(m.x))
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
    local header = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_TOP_HEADER), self:SelectedPeriodText()) .. " "
    local closing = " " .. GetString(SI_FURYSGUILDTOOLSET_OUT_TOP_CLOSING)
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
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_IN_SOLD_ANYTHING), U.GuildName(guildId), self:SelectedPeriodText())
        return
    end
    self:PostToGuild(guildId, parts)
end

-- Right-click menu on a member: start a whisper or a mail to them. A member who sold gets
-- a congratulations mail filled in. Nothing is sent until you press Enter or Send.
function TraderWeek:ContactMenu(control, e)
    ClearMenu()
    AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPER_NAME), e.name), function() GT.Actions.Warn(e.name, "", "", "whisper") end)
    AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), e.name), function()
        if e.rank then
            local subject, body = self:CongratsMail(e)
            GT.Actions.Warn(e.name, subject, body, "mail")
        else
            GT.Actions.Warn(e.name, "", "", "mail")
        end
    end)
    AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_TEXT), e.name), function() GT.Report:ShowCopy(e.name) end)
    for _, item in ipairs({ GT.Report.TravelItem(e.name), GT.Report.HouseItem(e.name) }) do
        AddCustomMenuItem(item.label, function() GT.Report.HideTip(); item.fn() end, nil, nil, nil, nil, nil, nil, nil,
            function(itemControl) GT.Report.ShowMenuTip(itemControl, item.tip) end, GT.Report.HideTip)
    end
    if e.rank then
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_SHOUT_OUT_NAME_IN_GUILD_CHAT), e.name), function()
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
            cells = { showGuild and (e.name .. "  |c" .. GT.Theme.HEX.SUB .. U.GuildName(e.g) .. "|r") or e.name, tostring(m.s), GoldCell(m.v),
                      GoldCell(m.x), GoldCell(m.gi), tostring(m.si), GoldCell(m.go), tostring(m.so) },
            tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_LISTINGS_FOR_TAX_GAVE_AND),
                e.name, U.GuildName(e.g), m.s, U.FormatGold(m.v), U.FormatGold(m.x), U.FormatGold(m.gi), m.si, m.qi,
                U.FormatGold(m.go), m.so, m.qo,
                e.rank and string.format(GetString(SI_FURYSGUILDTOOLSET_SELLER_N_RIGHT_CLICK_TO_WHISPER_MAIL), e.rank, e.name)
                    or string.format(GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_TO_WHISPER_OR_MAIL_NAME), e.name)),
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
    { title = GetString(SI_GUILDHISTORYEVENTCATEGORY3), width = 200, tip = GetString(SI_FURYSGUILDTOOLSET_THE_TRADER_YOU_WON_OR_HIRED_2) },
    { title = GetString(SI_FURYSGUILDTOOLSET_WEEKS), width = 175, tip = GetString(SI_FURYSGUILDTOOLSET_THE_TRADER_WEEKS_YOU_HELD_IT) },
    { title = GetString(SI_FURYSGUILDTOOLSET_COST), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THOSE_WEEKS_COST_THE_WINNING) },
    { title = GetString(SI_FURYSGUILDTOOLSET_REVENUE), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_SALES_TAX_PLUS_GOLD_MEMBERS_DEPOSITED) },
    { title = GetString(SI_FURYSGUILDTOOLSET_REVENUE_COST), width = 140, tip = GetString(SI_FURYSGUILDTOOLSET_REVENUE_MINUS_COST_AND_HOW_MUCH) },
    { title = GetString(SI_FURYSGUILDTOOLSET_SALES_WEEK), width = 95, tip = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_ITEMS_SOLD_PER_WEEK) },
    { title = GetString(SI_FURYSGUILDTOOLSET_REVENUE_WK), width = 110, tip = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_REVENUE_TAX_PLUS_MEMBER_DEPOSITS) },
    { title = GetString(SI_FURYSGUILDTOOLSET_VS_BEFORE), width = 100, tip = GetString(SI_FURYSGUILDTOOLSET_REVENUE_PER_WEEK_COMPARED_WITH_THE) },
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
            local name = o.won or GetString(SI_FURYSGUILDTOOLSET_NO_TRADER)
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
                vs = pct and string.format("%s%+d%%|r", pct >= 0 and "|c" .. GT.Theme.HEX.GOOD or "|c" .. GT.Theme.HEX.BAD, pct) or ""
            end
            local range = ShortDate(st.first) .. " - " .. ShortDate(st.last + WEEK)
            local tip = { string.format(GetString(st.weeks == 1 and SI_FURYSGUILDTOOLSET_GUILD_TRADER_1_WEEK or SI_FURYSGUILDTOOLSET_GUILD_TRADER_N_WEEKS), U.GuildName(guildId), st.name, st.weeks),
                string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_ITEMS_FOR_TAX), st.sales, U.FormatGold(st.value), U.FormatGold(st.tax)),
                string.format(GetString(SI_FURYSGUILDTOOLSET_REVENUE_TAX_MEMBER_DEPOSITS_2), U.FormatGold(st.rev), U.FormatGold(st.tax), U.FormatGold(st.goldIn)),
                st.costKnown and string.format(GetString(SI_FURYSGUILDTOOLSET_COST_2), U.FormatGold(st.cost)) or GetString(SI_FURYSGUILDTOOLSET_COST_SOME_WEEKS_BIDS_WERE_PLACED) }
            if st.prev then
                tip[#tip + 1] = string.format(GetString(st.prev.weeks == 1 and SI_FURYSGUILDTOOLSET_BEFORE_REVENUE_PER_WEEK_OVER_1_WEEK or SI_FURYSGUILDTOOLSET_BEFORE_REVENUE_PER_WEEK_OVER_N_WEEKS), st.prev.name,
                    U.FormatGold(math.floor(st.prev.rev / st.prev.weeks)), st.prev.weeks)
            end
            rows[#rows + 1] = {
                cells = { showGuild and (st.name .. "  |c" .. GT.Theme.HEX.SUB .. U.GuildName(guildId) .. "|r") or st.name,
                          string.format("%s (%d)", range, st.weeks), st.costKnown and GoldCell(st.cost) or "|c" .. GT.Theme.HEX.SUB .. "?|r",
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
    local flip = string.format(GetString(SI_FURYSGUILDTOOLSET_NEXT_TRADER_CHANGE_IN), GT.Theme.OsDate("%a %b %d %H:%M", nextFlip), U.FormatDuration(nextFlip - GetTimeStamp()))
    -- 1.34.41: today's trader sales (since midnight on your PC's clock)
    local todaySales, todayTax, reading = 0, 0, false
    for _, id in ipairs(guildId and { guildId } or U.GetGuildIds()) do
        if guildId or GT:IsAlertGuild(id) then
            local n, tax, read = self:Today(id)
            todaySales, todayTax = todaySales + n, todayTax + tax
            if read ~= true and read ~= "failed" then reading = true end
        end
    end
    local today = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_TODAY_SINCE_MIDNIGHT_TAX), todaySales, U.FormatGold(todayTax), reading and (GetString(SI_FURYSGUILDTOOLSET_STILL_READING)) or "")
    local note = self:ViewNote(self.sv.filter.view)
    if note ~= "" then
        return string.format("%s.%s %s", guildId and U.GuildName(guildId) or GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS), today, note)
    end
    if not guildId then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS_TODAY_PICK_A_GUILD), today, flip)
    end
    local trader = GetGuildOwnedKioskInfo(guildId)
    local gold = self.sv.bankGold[guildId]
    local view = self.sv.filter.view == "traders" and (GetString(SI_FURYSGUILDTOOLSET_EACH_TRADER_YOU_HELD_AND_WHETHER)) or ""
    return string.format(GetString(SI_FURYSGUILDTOOLSET_TRADER_BANK_GOLD), U.GuildName(guildId),
        trader and zo_strformat("<<1>>", trader) or GetString(SI_FURYSGUILDTOOLSET_NONE_THIS_WEEK), today,
        gold and string.format(GetString(SI_FURYSGUILDTOOLSET_COUNTED), U.FormatGold(gold.amount), U.FormatAgo(gold.ts)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_UNTIL_YOU_OPEN_THIS_GUILD),
        view, flip)
end

function TraderWeek:GetMemberSummary()
    local list = self:GetMemberList()
    return string.format(GetString(#list == 1 and SI_FURYSGUILDTOOLSET_SOLD_GAVE_OR_TOOK_SOMETHING_1_MEMBER or SI_FURYSGUILDTOOLSET_SOLD_GAVE_OR_TOOK_SOMETHING_N_MEMBERS),
        GT.Report.GuildsText(self.sv.memberFilter.guildId), self:SelectedWeekLabel(), #list)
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
    { id = "weeks", label = GetString(SI_FURYSGUILDTOOLSET_WEEKS), tip = GetString(SI_FURYSGUILDTOOLSET_TOTALS_PER_TRADER_WEEK_TRADER_SALES) },
    -- 2026.12.11.05 (Albert): the Member sales tab is this view now (its own filter, sort and buttons).
    { id = "members", label = GetString(SI_FURYSGUILDTOOLSET_MEMBER_SALES), tip = GetString(SI_FURYSGUILDTOOLSET_ONE_TRADER_WEEK_PER_MEMBER_WHAT) },
    { id = "traders", label = GetString(SI_FURYSGUILDTOOLSET_TRADERS), tip = GetString(SI_FURYSGUILDTOOLSET_EACH_TRADER_YOU_HELD_AND_WHETHER_2) },
    { id = "days", label = GetString(SI_FURYSGUILDTOOLSET_SALES_PER_DAY), tip = GetString(SI_FURYSGUILDTOOLSET_SALES_AND_TAX_PER_DAY_MIDNIGHT) },
    { id = "compare", label = GetString(SI_FURYSGUILDTOOLSET_THIS_WEEK_VS_LAST), tip = GetString(SI_FURYSGUILDTOOLSET_THIS_TRADER_WEEK_NEXT_TO_LAST) },
    { id = "projection", label = GetString(SI_FURYSGUILDTOOLSET_PROJECTED_WEEK), tip = GetString(SI_FURYSGUILDTOOLSET_WHERE_THIS_WEEK_S_SALES_AND) },
    { id = "stats", label = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE_AND_SELLERS), tip = GetString(SI_FURYSGUILDTOOLSET_PER_TRADER_WEEK_SALES_ITEMS_SELLERS) },
    { id = "sellers", label = GetString(SI_FURYSGUILDTOOLSET_TOP_SELLERS), tip = GetString(SI_FURYSGUILDTOOLSET_WHO_SOLD_THE_MOST_AT_YOUR) },
    { id = "items", label = GetString(SI_FURYSGUILDTOOLSET_TOP_ITEMS), tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_SELLS_AT_YOUR_TRADER_BY) },
    { id = "buyers", label = GetString(SI_FURYSGUILDTOOLSET_TOP_BUYERS), tip = GetString(SI_FURYSGUILDTOOLSET_WHO_BUYS_THE_MOST_AT_YOUR) },
    { id = "hours", label = GetString(SI_FURYSGUILDTOOLSET_SALES_BY_HOUR), tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_YOUR_TRADER_SELLS_BY_HOUR) },
    -- 2026.12.17.11 (Albert): trader bidding. Your own list next to the game's weekly bids, and
    -- your guild's own bid history. Bids also replaces the planned "This week's bids" view.
    { id = "bids", label = GetString(SI_FURYSGUILDTOOLSET_BIDS_2), tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_OWN_LIST_OF_TRADERS_TO_2) },
    { id = "history", label = GetString(SI_FURYSGUILDTOOLSET_BID_HISTORY), tip = GetString(SI_FURYSGUILDTOOLSET_EVERY_TRADER_YOUR_GUILD_BID_ON) },
}
-- 2026.12.11.08 (Albert: A to Z). 2026.12.17.12 (Albert): fully A to Z, Weeks included.
table.sort(VIEWS, function(a, b) return a.label < b.label end)
local VIEW_BY_ID = {}
for _, v in ipairs(VIEWS) do VIEW_BY_ID[v.id] = v end

-- Views that take the Period button, and its choices.
local USES_PERIOD = { days = true, stats = true, sellers = true, items = true, buyers = true, hours = true }
local PERIODS = {
    { id = "this", label = GetString(SI_LIBFURY_W_THIS_WEEK) },
    { id = "last", label = GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_2) },
    { id = "4", label = GetString(SI_FURYSGUILDTOOLSET_LAST_4_WEEKS) },
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL_KEPT_WEEKS) },
}

-- More views (1.34.42) ----------------------------------------------------------------------
-- Each view: columns (with sort keys), a default sort, build() -> entries, and per entry
-- cells / tip / sort values. All sorting and the search box are handled in ViewRows.

local DIM = "|c" .. GT.Theme.HEX.SUB
local GOOD, BAD = "|c" .. GT.Theme.HEX.GOOD, "|c" .. GT.Theme.HEX.BAD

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
    return GetString(SI_FURYSGUILDTOOLSET_THIS_WEEK_3)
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
        { title = GetString(SI_FURYSGUILDTOOLSET_DAY_2), width = 200, sort = "label", tip = GetString(SI_FURYSGUILDTOOLSET_MIDNIGHT_TO_MIDNIGHT_ON_YOUR_PC) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 80, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_4), width = 80, sort = "q", tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_SOLD_A_SALE_CAN_BE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 125, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 110, sort = "x", tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_THE_2) },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), width = 120, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SHARE), width = 80, sort = "x", tip = GetString(SI_FURYSGUILDTOOLSET_THIS_DAY_S_SHARE_OF_THE) },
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
                        label = WithGuild(GT.Theme.OsDate("%a %b %d", day), { g = guildId }, showGuild) }
                end
            end
        end
        local best
        for _, e in ipairs(list) do if not best or e.x > best.x then best = e end end
        if best and best.x > 0 then best.best = true end
        return list, Total(list, "x")
    end,
    cells = function(e, total)
        return { e.best and (GOOD .. string.format(GetString(SI_FURYSGUILDTOOLSET_DAY_BEST_DAY), e.label)) or e.label, tostring(e.n), tostring(e.q), GoldCell(e.v),
            GoldCell(e.x), GoldCell(Avg(e.v, e.n)), Share(e.x, total) }
    end,
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_ITEMS_FOR_TAX), Plain(e.label), e.n, e.q, U.FormatGold(e.v), U.FormatGold(e.x)) end,
}

-- 2: this week against last week ------------------------------------------------------------
local COMPARE = {
    { GetString(SI_FURYSGUILDTOOLSET_SALES), function(w) return w.sales end },
    { GetString(SI_FURYSGUILDTOOLSET_ITEMS_SOLD), function(w) return w.qty end },
    { GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), function(w) return w.value end, true },
    { GetString(SI_FURYSGUILDTOOLSET_TAX_2), function(w) return w.tax end, true },
    { GetString(SI_FURYSGUILDTOOLSET_SELLERS_2), function(w) return Sellers(w) end },
    { GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), function(w) return Avg(w.value, w.sales) end, true },
    { GetString(SI_FURYSGUILDTOOLSET_MEMBER_DEPOSITS), function(w) return w.goldIn end, true },
    { GetString(SI_FURYSGUILDTOOLSET_REVENUE_TAX_DEPOSITS), function(w) return Revenue(w) end, true },
}
V.compare = {
    sort = "order",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_WHAT), width = 260, sort = "label" },
        { title = GetString(SI_LIBFURY_W_THIS_WEEK), width = 140, sort = "now", tip = GetString(SI_FURYSGUILDTOOLSET_STILL_RUNNING_IT_IS_NOT_A) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_2), width = 140, sort = "before" },
        { title = GetString(SI_FURYSGUILDTOOLSET_CHANGE), width = 140, sort = "change" },
        { title = GetString(SI_FURYSGUILDTOOLSET_CHANGE_2), width = 100, sort = "pct" },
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
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_LABEL_THIS_TRADER_WEEK_SO_FAR), Plain(e.label)) end,
}

-- 3: projected week ---------------------------------------------------------------------------
V.projection = {
    sort = "label",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 160, sort = "label" },
        { title = GetString(SI_FURYSGUILDTOOLSET_WEEK_DONE), width = 90, sort = "done", tip = GetString(SI_FURYSGUILDTOOLSET_HOW_MUCH_OF_THIS_TRADER_WEEK) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES_SO_FAR), width = 100, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_SO_FAR), width = 115, sort = "x" },
        -- 2026.12.14.01 (Albert, A2): deposits get their own column and the tax-only result sits next
        -- to the result with deposits, so the row adds up on screen. Projected sales moved to the hover.
        -- 2026.12.14.02: narrower first columns so "With deposits" fits inside the window.
        { title = GetString(SI_FURYSGUILDTOOLSET_PROJECTED_TAX), width = 120, sort = "px", tip = GetString(SI_FURYSGUILDTOOLSET_THE_TAX_SO_FAR_CARRIED_ON) },
        { title = GetString(SI_FURYSGUILDTOOLSET_DEPOSITS_SO_FAR), width = 130, sort = "deposits", tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_MEMBERS_DEPOSITED_THIS_WEEK_SO) },
        { title = GetString(SI_FURYSGUILDTOOLSET_TRADER_COST), width = 110, sort = "cost" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_COST), width = 140, sort = "taxleft", tip = GetString(SI_FURYSGUILDTOOLSET_PROJECTED_TAX_MINUS_WHAT_THE_TRADER) },
        { title = GetString(SI_FURYSGUILDTOOLSET_WITH_DEPOSITS), width = 160, sort = "left", tip = GetString(SI_FURYSGUILDTOOLSET_PROJECTED_TAX_PLUS_THE_DEPOSITS_SO) },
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
        return string.format(GetString(SI_FURYSGUILDTOOLSET_OF_THE_TRADER_WEEK_HAS_PASSED),
            e.label, e.done, e.pn, U.FormatGold(e.px), e.cost and string.format(GetString(SI_FURYSGUILDTOOLSET_WITH_IN_MEMBER_DEPOSITS_SO_FAR),
                U.FormatGold(e.deposits), U.FormatGold(e.px + e.deposits), U.FormatGold(e.cost)) or GetString(SI_FURYSGUILDTOOLSET_THE_TRADER_COST_ISN_T_KNOWN))
    end,
}

-- 4: average sale and sellers per week --------------------------------------------------------
V.stats = {
    sort = "start",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_WEEK), width = 230, sort = "label" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 80, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_4), width = 80, sort = "q" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SELLERS_2), width = 80, sort = "sellers", tip = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_SOLD_AT_LEAST_ONCE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 115, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), width = 115, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_PER_SALE), width = 105, sort = "avgx" },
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
        return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_BY_SELLERS_ON_AVERAGE_TAX), Plain(e.label), e.n, e.sellers, U.FormatGold(Avg(e.v, e.n)), U.FormatGold(Avg(e.x, e.n)))
    end,
}

-- 5: top sellers ------------------------------------------------------------------------------
V.sellers = {
    sort = "x",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_SELLER), width = 230, sort = "label" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 80, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_MADE), width = 115, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SHARE_OF_TAX), width = 110, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), width = 115, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_WEEKS_SOLD), width = 100, sort = "weeks", tip = GetString(SI_FURYSGUILDTOOLSET_TRADER_WEEKS_IN_THE_PERIOD_THEY) },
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
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_FOR_TAX_RIGHT_CLICK_TO), e.name, U.GuildName(e.g), e.n, U.FormatGold(e.v), U.FormatGold(e.x)) end,
    menu = function(self, control, e) self:ContactMenu(control, { name = e.name, g = e.g }) end,
}

-- 6: top items --------------------------------------------------------------------------------
V.items = {
    sort = "v",
    detail = true,
    columns = {
        { title = GetString(SI_LIBFURY_W_ITEM), width = 290, sort = "label" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 75, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_4), width = 75, sort = "q" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 105, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_PRICE_EACH), width = 110, sort = "each", tip = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_PRICE_PER_SINGLE_ITEM) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SHARE), width = 80, sort = "v", tip = GetString(SI_FURYSGUILDTOOLSET_SHARE_OF_EVERYTHING_SOLD_IN_THE) },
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
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_TIMES_ITEMS_FOR_EACH_ON), e.key, e.n, e.q, U.FormatGold(e.v), U.FormatGold(Avg(e.v, e.q))) end,
}

-- 7: top buyers -------------------------------------------------------------------------------
V.buyers = {
    sort = "v",
    detail = true,
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_BUYER), width = 250, sort = "label" },
        { title = GetString(SI_GUILDHISTORYEVENTSUBCATEGORY4), width = 100, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_4), width = 80, sort = "q" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SPENT), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_IT_MADE), width = 115, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_BUY), width = 115, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 90, sort = "member", tip = GetString(SI_FURYSGUILDTOOLSET_WHETHER_THEY_ARE_IN_THAT_GUILD) },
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
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_BOUGHT_TIMES_AT_S_TRADER_FOR), e.key, e.n, U.GuildName(e.g), U.FormatGold(e.v)) end,
    menu = function(self, control, e)
        ClearMenu()
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPER_NAME), e.key), function() GT.Actions.Warn(e.key, "", "", "whisper") end)
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), e.key), function() GT.Actions.Warn(e.key, "", "", "mail") end)
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_TEXT), e.key), function() GT.Report:ShowCopy(e.key) end)
        ShowMenu(control)
    end,
}

-- 8: sales by hour ----------------------------------------------------------------------------
V.hours = {
    sort = "hour",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_HOUR_2), width = 200, sort = "hour", tip = GetString(SI_FURYSGUILDTOOLSET_ON_YOUR_PC_S_CLOCK) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 80, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 110, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), width = 115, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SHARE_OF_SALES), width = 120, sort = "n" },
        { title = "", width = 140, sort = "n", tip = GetString(SI_FURYSGUILDTOOLSET_BUSIER_HOURS_HAVE_LONGER_BARS) },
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
        local bar = e.most > 0 and string.rep("||", math.floor(e.n * 30 / e.most + 0.5)) or ""   -- no sales in the period: no bar. "||" shows one bar or ""
        return { e.label, tostring(e.n), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.n)), Share(e.n, total), "|c" .. GT.Theme.HEX.VIOLET .. bar .. "|r" }
    end,
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_FOR), e.label, e.n, U.FormatGold(e.v)) end,
}

-- Trader bidding (2026.12.17.11) ------------------------------------------------------------
-- Bids: your list (Modules/TraderBids.lua) next to the game's weekly bids. Bid history: what your
-- guild's own bids did, from the bids and refunds the Weeks view already reads. Plain facts only.

local NOTE_COLOR = { ok = "|c" .. GT.Theme.HEX.GOOD, warn = "|c" .. GT.Theme.HEX.WARN, wait = "|c" .. GT.Theme.HEX.SUB }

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
        items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_EDIT_PLANNED_AMOUNT), function() TB:AskAmount(e.g, e.name) end }
        if e.rank < #TB:Plan(e.g) then items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_MOVE_DOWN), function() TB:MovePlan(e.g, e.name, 1) end } end
        if e.rank > 1 then items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_MOVE_UP), function() TB:MovePlan(e.g, e.name, -1) end } end
    else
        items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_ADD_TO_MY_LIST), function() TB:AddToPlan(e.g, e.name, e.placed) end }
    end
    items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_PORT_TO_TRADER), function() TB:Port(e.name) end }
    if e.rank then items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_MY_LIST), function() TB:RemoveFromPlan(e.g, e.name) end } end
    for _, item in ipairs(items) do AddCustomMenuItem(item[1], item[2]) end
    ShowMenu(control)
end

local function TraderTip(name, lines)
    local TB = GT.TraderBids
    local info = TB:Info(name)
    local head
    if info then
        head = string.format("%s: %s, %s.", name, info.spot, info.zone)
        if info.meters then head = head .. string.format(GetString(SI_FURYSGUILDTOOLSET_ABOUT_M_FROM_THE_WAYSHRINE_YOU), info.meters) end
    else
        head = string.format(GetString(SI_FURYSGUILDTOOLSET_TRADER_WHERE_IT_STANDS_ISN_T_KNOWN), name)
    end
    table.insert(lines, 1, head)
    return table.concat(lines, "\n")
end

V.bids = {
    sort = "rank",
    columns = {
        { title = "#", width = 40, sort = "rank", tip = GetString(SI_FURYSGUILDTOOLSET_ITS_PLACE_ON_YOUR_LIST_YOUR) },
        { title = GetString(SI_GUILDHISTORYEVENTCATEGORY3), width = 210, sort = "label" },
        { title = GetString(SI_LIBFURY_W_ZONE), width = 150, sort = "zone" },
        { title = GetString(SI_FURYSGUILDTOOLSET_PLANNED), width = 120, sort = "planned", tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_OWN_AMOUNT_RIGHT_CLICK_A) },
        { title = GetString(SI_FURYSGUILDTOOLSET_PLACED), width = 120, sort = "placed", tip = GetString(SI_FURYSGUILDTOOLSET_THE_BID_THAT_IS_IN_FROM) },
        { title = GetString(SI_FURYSGUILDTOOLSET_PLACED_BY), width = 150, sort = "who" },
        { title = GetString(SI_FURYSGUILDTOOLSET_WHEN), width = 110, sort = "at" },
        { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = 220, sort = "state", tip = GetString(SI_FURYSGUILDTOOLSET_CHECKS_ONLY_THAT_THE_BIDS_WENT) },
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
                        key = TB:Place(p.n), planned = p.a, note = GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_SEE_BIDS), state = "wait" }
                end
            end
        end
        return list
    end,
    cells = function(e)
        return { e.rank and tostring(e.rank) or "", e.label, e.key ~= "" and e.key or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_2),
            e.planned > 0 and GoldCell(e.planned) or "|c" .. GT.Theme.HEX.MUTED .. "-|r", e.placed and GoldCell(e.placed) or "|c" .. GT.Theme.HEX.MUTED .. "-|r",
            e.who or "", e.at and GT.Theme.OsDate("%a %H:%M", e.at) or "", (NOTE_COLOR[e.state] or "") .. e.note .. "|r" }
    end,
    tip = function(e)
        local lines = {}
        if e.rank then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ON_YOUR_LIST), e.rank, U.GuildName(e.g)) end
        if e.placed then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BID_IN_BY), U.FormatGold(e.placed), e.who or "?", U.ShownDate(e.at)) end
        local h = TraderWeek:TraderHistory(e.g, e.name)
        if h then lines[#lines + 1] = h.summary end
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_FOR_OPTIONS)
        return TraderTip(e.name, lines)
    end,
    menu = BidMenu,
    note = function(self)
        local TB = GT.TraderBids
        local parts = {}
        for _, guildId in ipairs(self:GetGuildsShown()) do
            if TB.CanBid(guildId) or #TB:Plan(guildId) > 0 then parts[#parts + 1] = TB:StatusText(guildId) end
        end
        if #parts == 0 then return GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_SEE_TRADER) end
        return table.concat(parts, " ")
    end,
}

-- Bid history -----------------------------------------------------------------------------------
-- Per trader week, a refunded bid either lost (it went for more) or was never opened: the game
-- opens the highest bid first, so every refunded bid under the one that won was never in play.

local HISTORY_SHOW = {
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL) },
    { id = "lost", label = GetString(SI_FURYSGUILDTOOLSET_LOST) },
    { id = "notopened", label = GetString(SI_FURYSGUILDTOOLSET_NOT_OPENED) },
    { id = "won", label = GetString(SI_FURYSGUILDTOOLSET_WON_3) },
}
local RESULT_WORD_SHORT = { unknown = GetString(SI_FURYSGUILDTOOLSET_UNKNOWN) }
local RESULT_WORD = { won = GetString(SI_FURYSGUILDTOOLSET_WON_2), lost = GetString(SI_FURYSGUILDTOOLSET_LOST_IT_WENT_FOR_MORE), notopened = GetString(SI_FURYSGUILDTOOLSET_NOT_OPENED_A_HIGHER_BID_OF), pending = GetString(SI_FURYSGUILDTOOLSET_BIDDING_OPEN),
    unknown = GetString(SI_FURYSGUILDTOOLSET_UNKNOWN) }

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
                    h = { name = name, g = guildId, bids = 0, won = 0, lost = 0, notopened = 0, pending = 0, unknown = 0, weeks = {} }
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
    if h.wonAt then parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_WON_HERE_AT), U.FormatGold(h.wonAt), ShortDate(h.wonWhen)) end
    if h.lostAt then parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_LOST_HERE_AT), U.FormatGold(h.lostAt), ShortDate(h.lostWhen)) end
    h.summary = #parts > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD_S_BIDS_LIST), table.concat(parts, ", ")) or GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD_S_BIDS_HERE_WERE)
    return h
end

V.history = {
    sort = "label",
    columns = {
        { title = GetString(SI_GUILDHISTORYEVENTCATEGORY3), width = 210, sort = "label" },
        { title = GetString(SI_LIBFURY_W_ZONE), width = 150, sort = "zone" },
        { title = GetString(SI_FURYSGUILDTOOLSET_BIDS_2), width = 60, sort = "bids", tip = GetString(SI_FURYSGUILDTOOLSET_BIDS_YOUR_GUILD_PLACED_THERE_IN) },
        { title = GetString(SI_FURYSGUILDTOOLSET_WON_3), width = 60, sort = "won" },
        { title = GetString(SI_FURYSGUILDTOOLSET_LOST), width = 60, sort = "lost", tip = GetString(SI_FURYSGUILDTOOLSET_OPENED_AND_LOST_THAT_TRADER_WENT) },
        { title = GetString(SI_FURYSGUILDTOOLSET_NOT_OPENED), width = 100, sort = "notopened", tip = GetString(SI_FURYSGUILDTOOLSET_REFUNDED_WITHOUT_BEING_OPENED_A_HIGHER) },
        { title = GetString(SI_FURYSGUILDTOOLSET_WON_HERE_AT_2), width = 130, sort = "wonAt", tip = GetString(SI_FURYSGUILDTOOLSET_THE_LATEST_AMOUNT_THAT_WON_THERE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LOST_HERE_AT_2), width = 130, sort = "lostAt", tip = GetString(SI_FURYSGUILDTOOLSET_THE_HIGHEST_AMOUNT_THAT_LOST_THERE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST_BID), width = 200, sort = "lastAt" },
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
        local function Dim(n) return n > 0 and tostring(n) or "|c" .. GT.Theme.HEX.MUTED .. "0|r" end
        return { e.label, e.key ~= "" and e.key or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_2), tostring(e.bids), Dim(e.won), Dim(e.lost), Dim(e.notopened),
            e.wonAt and GoldCell(e.wonAt) or GetString(SI_FURYSGUILDTOOLSET_NEVER_2), e.lostAt and GoldCell(e.lostAt) or "|c" .. GT.Theme.HEX.MUTED .. "-|r",
            e.last and string.format("%s, %s", ShortDate(e.last.start), e.last.result == "notopened" and (GetString(SI_FURYSGUILDTOOLSET_NOT_OPENED_2)) or RESULT_WORD_SHORT[e.last.result] or e.last.result) or "" }
    end,
    tip = function(e)
        local lines = {}
        for i = 1, math.min(#e.weeks, 12) do lines[#lines + 1] = e.weeks[i] end
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_FOR_OPTIONS)
        return TraderTip(e.name, lines)
    end,
    menu = function(self, control, e)
        local TB = GT.TraderBids
        ClearMenu()
        if not TB:PlanIndex(e.g, e.name) then AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_MY_LIST), function() TB:AddToPlan(e.g, e.name) end) end
        AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_PORT_TO_TRADER), function() TB:Port(e.name) end)
        ShowMenu(control)
    end,
}

-- Add trader: every trader the addon knows, in a menu per zone.
function TraderWeek:AddTraderMenu(button)
    local TB = GT.TraderBids
    local guildId = self:BidGuild()
    if not guildId then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_PICK_ONE_GUILD_IN_THE_GUILD))
        return
    end
    local zones, names = TB:ByZone()
    ClearMenu()
    for _, zone in ipairs(names) do
        local entries = {}
        for _, info in ipairs(zones[zone]) do
            local name = info.name
            local onList = TB:PlanIndex(guildId, name) ~= nil
            local text = string.format("%s, %s%s", name, info.spot, info.meters and string.format(GetString(SI_FURYSGUILDTOOLSET_M), info.meters) or "")
            entries[#entries + 1] = { label = onList and string.format(GetString(SI_FURYSGUILDTOOLSET_TRADER_ON_YOUR_LIST), text) or text, disabled = onList,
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
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ONLY_ROWS_MATCHING_THE_SEARCH_BOX), VIEW_BY_ID[id].tip, search)
    end
    local parts = { VIEW_BY_ID[id].tip }
    if USES_PERIOD[id] then parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PERIOD_TEXT), self:PeriodText()) end
    if view.detail then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_KEPT_FOR_THE_LAST_TRADER_WEEKS), DETAIL_WEEKS)
    elseif id == "days" or id == "hours" then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_GUILDS_TICKED_IN_THE)
    end
    if view.note then
        local extra = view.note(self)
        if extra ~= "" then parts[#parts + 1] = extra end
    end
    if search ~= "" then parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ONLY_ROWS_MATCHING_THE_SEARCH_BOX_2), search) end
    return table.concat(parts, " ")
end


-- Guild drop-down for a tab's footer; the choice is kept in that tab's filter.
local function GuildButton(self, f)
    return GT.Report.GuildChoiceButton(f.guildId, GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_GUILDS_TO_SHOW), function(value) f.guildId = value end, true)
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
            { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_CHOICE), selected and ShortDate(selected) or GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS)), filter = true,
              tip = function()
                  return string.format(GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_TRADER_WEEK_TO_SHOW), self.sv.keepWeeks)
              end, fn = function(button)
                ClearMenu()
                local allLabel = self:SelectedWeekLabel()
                if selected then
                    local oldest = self:OldestWeekStart()
                    allLabel = oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS_SINCE_DATE), ShortDate(oldest)) or GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS)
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
            { label = GetString(SI_FURYSGUILDTOOLSET_POST_TOP_TEN),
              tip = function()
                  return string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_THE_TOP_TEN_SELLERS_IN_CHAT), self:SelectedPeriodText())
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
            GetOffText = function() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_TRADER_AND_SALES_TRACKING)) end,
        title = GetString(SI_GUILDHISTORYEVENTCATEGORY3),
        about = {
            GetString(SI_FURYSGUILDTOOLSET_SHOWS_WHAT_EACH_WEEK_S_GUILD),
            GetString(SI_FURYSGUILDTOOLSET_VIEW_MEMBER_SALES_SHOWS_ONE_TRADER),
            GetString(SI_FURYSGUILDTOOLSET_TOTALS_ARE_PER_TRADER_WEEK_FROM),
        },
        emptyText = function()
            if Members() then return GetString(SI_FURYSGUILDTOOLSET_NO_SALES_OR_BANK_ACTIVITY_FOR) end
            return GetString(SI_FURYSGUILDTOOLSET_NO_TRADER_WEEKS_YET_THEY_FILL)
        end,
        tip = GetString(SI_FURYSGUILDTOOLSET_TRADER_MANAGEMENT_WHAT_EACH_WEEK_S),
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
                { label = GetString(SI_FURYSGUILDTOOLSET_VIEW_2) .. VIEW_BY_ID[f.view].label, filter = true,
                  tip = GetString(SI_FURYSGUILDTOOLSET_PICK_WHAT_TO_SHOW_WEEKS_MEMBER),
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
                local label = GetString(SI_LIBFURY_W_THIS_WEEK)
                for _, p in ipairs(PERIODS) do if p.id == current then label = p.label end end
                buttons[#buttons + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_CHOICE), label), tip = GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_TRADER_WEEKS_TO_COUNT), filter = true, fn = function(button)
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
                buttons[#buttons + 1] = GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), HISTORY_SHOW, f.historyShow or "all",
                    GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_BIDS_TO_SHOW_ALL),
                    function(value) f.historyShow = value end)
            end
            -- Guild goes last of the drop-downs.
            table.insert(buttons, table.remove(buttons, 1))
            -- 2026.12.17.11: the Bids view's actions, after the drop-downs (A to Z)
            if f.view == "bids" then
                buttons[#buttons + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ADD_TRADER),
                    tip = GetString(SI_FURYSGUILDTOOLSET_ADDS_A_TRADER_TO_YOUR_LIST),
                    fn = function(button) self:AddTraderMenu(button) end }
                buttons[#buttons + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CHECK_BIDS),
                    tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_THE_GAME_FOR_THIS_WEEK),
                    fn = function()
                        local guildId = self:BidGuild()
                        if not guildId then U.Print(GetString(SI_FURYSGUILDTOOLSET_PICK_ONE_GUILD_IN_THE_GUILD_2)) return end
                        GT.TraderBids:CheckNow(guildId)
                    end }
                buttons[#buttons + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_NEXT_TRADER),
                    tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_YOU_TO_THE_FIRST_TRADER),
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
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_TRADER_AND_SALES), state = function() return sv.enabled end, controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_WEEKLY_TRADER_AND_BANK_TOTALS), getFunc = function() return sv.enabled end,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_GUILD_STORE_SALES_AND_TAX_TRADER),
          setFunc = function(v) sv.enabled = v end, default = defaults.enabled, requiresReload = true },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_WEEKS_TO_KEEP), min = 4, max = 52, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TRADER_WEEKS_TO_KEEP),
          getFunc = function() return sv.keepWeeks end, setFunc = function(v) sv.keepWeeks = v; self:Prune() end, default = defaults.keepWeeks },
    } }
end
