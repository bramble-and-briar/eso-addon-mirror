-- Trader week: weekly totals per guild for the guild store and the guild bank, lined up
-- with the guild trader week (it starts when traders change hands on Tuesday).
--   Sales:    items sold in the guild store, what they sold for and the tax the guild earned.
--   Trader:   what the week's trader cost: bids placed the week before (they buy this week's
--             trader), minus bids refunded at the trader change, plus traders hired outright.

local GT = FurysGuildToolset
local U = GT.Util

local TraderWeek = GT:RegisterModule("trader", {})
TraderWeek.historyReader = "weekly"

local WEEK = 7 * 86400
-- Used only until the game reports the trader cycle (it reports 0 while the guild system is
-- down): a Tuesday 14:00 UTC trader change.
local KNOWN_FLIP = 1794924000

TraderWeek.defaults = {
    enabled = false,     -- every feature starts turned off on a new install
    keepWeeks = 12,
    -- Weeks, days and detailsDone live in TraderWeek.data, one copy for all your accounts (see
    -- SharedData below), no longer in each account's settings.
    bankGold = {},       -- [guildId] = { amount =, ts = } last count, taken when that guild bank is opened
    flipAnchor = nil,    -- end of a trader week as reported by the game
    filter = { guildId = 0, view = "weeks" },                                        -- Trader tab
    memberFilter = { guildId = 0, weekOffset = 0, sort = "value", desc = true },      -- Member sales tab
}

local WEEK_FIELDS = { "sales", "qty", "value", "tax", "goldIn", "goldInN", "goldOut", "goldOutN", "bids", "refunds",
    "hires", "heraldry", "stacksIn", "qtyIn", "stacksOut", "qtyOut", "joined", "left", "kicked" }

-- How many trader weeks keep per-item and per-buyer totals (days and hours: every kept week)
local DETAIL_WEEKS = 4

-- The totals of a guild were saved again on every account in that guild, up to three copies of the
-- same 1 MB.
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
        if type(eventId) == "number" and CursorGuild(key) == guildId and eventId > newest then
            newest = eventId
        end
    end
    return newest
end

-- The per-account copy of one guild's weeks replaces the shared one, with its history cursors.
local function AdoptGuild(sv, data, cursors, guildId)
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

-- Moves this account's old copy into the shared store. A guild's totals travel with the places reading
-- got to, so nothing is counted twice: the reader goes on from the place saved with the totals that
-- were kept.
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
        if not stored or mine > theirs then AdoptGuild(sv, data, cursors, guildId) end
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
    -- Bank gold is counted only with trader totals turned on (the switch needs a reload).
    if sv.enabled then
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_TraderWeek", EVENT_GUILD_BANK_ITEMS_READY, function() self:CountBankGold() end)
    end
end

-- Midnight (your PC's clock) of the day a timestamp falls on.
function TraderWeek.DayStart(ts)
    local h, m, sec = tonumber(os.date("%H", ts)), tonumber(os.date("%M", ts)), tonumber(os.date("%S", ts))
    return ts - h * 3600 - m * 60 - sec
end

-- Today's sales in a guild (since midnight on your PC's clock): sales, tax, and true once the trader
-- history reader has caught up (false = still reading).
function TraderWeek:Today(guildId)
    local d = self.data.days[guildId] and self.data.days[guildId][self.DayStart(GetTimeStamp())]
    return d and d.n or 0, d and d.x or 0, GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_TRADER, guildId, "weekly")
end

-- Sale details per trader week (items, buyers, hours) and per guild per day. Only for guilds ticked
-- in the guild settings.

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

-- One pass, once per guild, over the sales already counted before 1.34.42 (from LibHistoire's saved
-- history, no server requests), to fill in their details. It collects into scratch tables and adds
-- them only when the pass is complete, so a logout part way just means it runs again.
function TraderWeek:StartDetailPass()
    if self.detailStarted or not self.sv.enabled then return end
    self.detailStarted = true
    local lib = LibHistoire
    if lib:IsGuildHistorySystemDisabled() then return end
    for _, guildId in ipairs(U.GetGuildIds()) do
        if not self.data.detailsDone[guildId] and GT:IsAlertGuild(guildId) then
            self:ReadDetails(lib, guildId)
        end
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
        if info.isRedacted or (skipFrom and info.eventId >= skipFrom) or info.timestampS >= untilTs then
            return
        end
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
            for _, field in ipairs(w and { "hours", "items", "buyers" } or {}) do
                if found[field] then
                    w[field] = w[field] or {}
                    Merge(w[field], found[field])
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

-- Week boundaries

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
    if start == current - WEEK then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_RANGE), range)
    end
    if start == current + WEEK then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_NEXT_WEEK_RANGE), range)
    end
    return range
end

-- Data

function TraderWeek:Prune()
    local cutoff = self:CurrentWeekStart() - (self.sv.keepWeeks - 1) * WEEK
    local detailCutoff = self:CurrentWeekStart() - (DETAIL_WEEKS - 1) * WEEK
    for _, weeks in pairs(self.data.weeks) do
        for start, w in pairs(weeks) do
            if start < cutoff then
                weeks[start] = nil
            elseif start < detailCutoff then
                -- Items and buyers are kept for the last few weeks only (they are the big part)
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

-- Sorts out the bids placed for a week's trader.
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

-- For the other trader week files.
TraderWeek.WEEK, TraderWeek.DETAIL_WEEKS, TraderWeek.ShortDate = WEEK, DETAIL_WEEKS, ShortDate
TraderWeek.KioskName, TraderWeek.Revenue, TraderWeek.GoldOut = KioskName, Revenue, GoldOut
TraderWeek.NetGold, TraderWeek.Sellers, TraderWeek.KioskList = NetGold, Sellers, KioskList
