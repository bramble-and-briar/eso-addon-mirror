-- Fury's Inventory Toolset - summary page.
-- Totals by location, item type and quality, currency running totals with day-over-day and
-- week-over-week changes, most-owned items and a line per character.

local FIL = FurysInventoryLedger
FIL.summaryInner = {}   -- what the Summary files share
local I = FIL.summaryInner
local T = FIL.Theme   -- Fury Night colors and fonts (LibFury)
I.CONTENT_WIDTH = 920   -- the page follows the window; set each time it is drawn
local ROW_H         = 28   -- the same row height as the other Fury windows
local HISTORY_DAYS  = 120

local function Day(daysAgo)
    return os.date("%Y-%m-%d", GetTimeStamp() - (daysAgo or 0) * 86400)
end

-- Color for a change: green up, rose down, muted when flat or unknown.
local function ChangeColor(n)
    if n and n > 0 then return T.GOOD end
    if n and n < 0 then return T.BAD end
    return T.MUTED
end

-- Aggregation
local function Bump(tbl, key, qty, value, market)
    local e = tbl[key]
    if not e then
        e = { name = key, qty = 0, stacks = 0, value = 0, market = 0 }
        tbl[key] = e
    end
    e.qty    = e.qty + qty
    e.stacks = e.stacks + 1
    e.value  = e.value + value
    e.market = e.market + market
    return e
end

-- The first `count` values in `less` order, without sorting the whole table.
local function TopValues(tbl, less, count)
    local top = {}
    for _, v in pairs(tbl) do
        if #top < count or less(v, top[#top]) then
            local i = #top + 1
            while i > 1 and less(v, top[i - 1]) do
                top[i] = top[i - 1]
                i = i - 1
            end
            top[i] = v
            if #top > count then top[#top] = nil end
        end
    end
    return top
end

-- What a stack would sell for. A price not looked up yet counts as 0 for now and sets r.reading.
local function MarketWorth(r, it, key)
    local P = FIL.Price
    if not P.Sellable(it) then return 0 end
    local worth = P.Worth(it.l, it.q)
    if worth == nil then
        P.Want(it.l)
        r.reading = true
        return 0
    end
    if P.Get(it.l) == false and not r.noPriceSeen[key] then
        r.noPriceSeen[key] = true
        r.noPrice = r.noPrice + 1
    end
    return worth
end

local function CharacterEntry(acctKey, id, ch)
    local pack = ch.containers.backpack
    return { id = id, acct = acctKey, name = ch.name or "?", carried = 0, equipped = 0, gold = 0, updated = ch.updated,
        size = pack and pack.size, used = pack and pack.used }
end

-- Everything on the given accounts, counted. r.per holds each account's own totals (for the saved days).
function FIL.SummaryAggregate(keys)
    local OWN      = FIL.ACCOUNT_OWNER
    local goldName = zo_strformat("<<1>>", GetCurrencyName(CURT_MONEY, false, false))
    local furnType = GetString("SI_ITEMTYPE", ITEMTYPE_FURNISHING)

    -- Market value (Price.lua), when it is turned on and a price addon is there. A price not looked up
    -- yet is noted (P.Want) and r.reading is set: the Summary draws again once the prices are in (Draw
    -- starts that).
    local P = FIL.Price
    local market = P.On() and P.Source() ~= nil
    if market then P.Begin() end
    local r = {
        qty = 0, stacks = 0, value = 0, unique = 0,
        market = 0, marketOn = market, reading = false, noPrice = 0, noPriceSeen = {},
        byLoc = {}, byType = {}, byQuality = {}, byItem = {}, cur = {}, chars = {}, per = {},
        goldName = goldName,
    }

    local mine   -- the totals of the account being counted
    local function addCurrency(name, where, qty)
        local c = r.cur[name]
        if not c then
            c = { name = name, chars = 0, bank = 0, account = 0 }
            r.cur[name] = c
        end
        c[where] = c[where] + qty
        mine.cur[name] = (mine.cur[name] or 0) + qty
    end

    local function addContainer(cont, charEntry)
        for _, it in ipairs(FIL.Items(cont)) do
            if it.cur then
                local where = "chars"
                if cont.owner == OWN then where = (cont.location == "Bank") and "bank" or "account" end
                addCurrency(it.n, where, it.q)
                if charEntry and it.n == goldName then charEntry.gold = charEntry.gold + it.q end
            else
                local info  = it.l and FIL.LinkInfo(it.l)
                local itype = info and info.itype or furnType
                if itype == "" then itype = GetString(SI_FURYSINVENTORYLEDGER_OTHER) end
                local value = (info and info.value or 0) * it.q
                local key = info and (itype .. ":" .. tostring(info.id)) or ("name:" .. tostring(it.n))
                local worth = r.marketOn and MarketWorth(r, it, key) or 0

                r.stacks = r.stacks + 1
                mine.items, mine.value, mine.market = mine.items + it.q, mine.value + value, mine.market + worth
                Bump(r.byLoc, cont.location, it.q, value, worth)
                Bump(r.byType, itype, it.q, value, worth)
                if info and info.qnum then
                    Bump(r.byQuality, info.quality, it.q, value, worth).order = info.qnum
                end

                local item = r.byItem[key]
                if not item then
                    item = { name = info and info.name or it.n or "?", itype = itype, qty = 0, stacks = 0, value = 0, places = {} }
                    r.byItem[key] = item
                    r.unique = r.unique + 1
                end
                item.qty, item.stacks, item.value = item.qty + it.q, item.stacks + 1, item.value + value
                item.places[cont.location] = true

                local held = cont.container == "Backpack" and "carried" or "equipped"
                if charEntry then charEntry[held] = charEntry[held] + it.q end
            end
        end
    end

    local function addAccount(key)
        local acct = FIL.GetAllAccounts()[key]
        mine = { items = 0, value = 0, market = 0, cur = {} }
        r.per[key] = mine
        for id, ch in pairs(acct.chars) do
            local entry = CharacterEntry(key, id, ch)
            r.chars[#r.chars + 1] = entry
            for _, cont in pairs(ch.containers) do addContainer(cont, entry) end
        end
        for _, cont in pairs(acct.shared) do addContainer(cont, nil) end
        r.qty, r.value, r.market = r.qty + mine.items, r.value + mine.value, r.market + mine.market
    end
    for _, key in ipairs(keys) do addAccount(key) end

    for _, c in pairs(r.cur) do c.total = c.chars + c.bank + c.account end
    r.gold = r.cur[goldName] and r.cur[goldName].total or 0
    return r
end

-- Daily snapshots for the change columns
local function SaveSnapshot(acct, snap)
    acct.history = acct.history or {}
    acct.history[Day(0)] = snap
    local cutoff = Day(HISTORY_DAYS)
    for day in pairs(acct.history) do
        if day < cutoff then acct.history[day] = nil end
    end
end

-- Today's totals of the account you are on, with the vendor value: from the Summary's own count, or
-- counted here when the Summary shows another account.
function FIL.RecordSnapshot(r)
    local acct = FIL.GetAccount()
    if not acct then return end
    if not r.per[FIL.accountKey] then r = FIL.SummaryAggregate({ FIL.accountKey }) end
    local own = r.per[FIL.accountKey]
    local snap = { items = own.items, value = own.value, cur = own.cur }
    -- The market value, once every price is in (a half-read total is not saved)
    local today = acct.history and acct.history[Day(0)]
    if r.marketOn and not r.reading then
        snap.market = own.market
    else
        snap.market = today and today.market
    end
    SaveSnapshot(acct, snap)
end

-- Today's totals on the way out of the game (logout, character switch, quit, reload): how many items
-- and how much of each currency, counted from the saved lists alone.
function FIL.RecordTotals()
    local acct = FIL.GetAccount()
    if not acct then return end
    local snap = { items = 0, cur = {} }
    local function add(cont)
        for _, it in ipairs(FIL.Items(cont)) do
            if it.cur then
                snap.cur[it.n] = (snap.cur[it.n] or 0) + it.q
            else
                snap.items = snap.items + it.q
            end
        end
    end
    for _, ch in pairs(acct.chars) do
        for _, cont in pairs(ch.containers) do add(cont) end
    end
    for _, cont in pairs(acct.shared) do add(cont) end
    local today = acct.history and acct.history[Day(0)]
    snap.value = today and today.value
    snap.market = today and today.market
    SaveSnapshot(acct, snap)
end

-- Latest snapshot dated on or before the given day. With `field`, the latest one that holds that total
-- (a day the Summary was not opened has no vendor value).
local function Baseline(history, onOrBefore, field)
    local best
    for day, snap in pairs(history) do
        if day <= onOrBefore and (not best or day > best) and (not field or snap[field] ~= nil) then
            best = day
        end
    end
    return best and history[best], best
end

-- Window
function FIL.OpenSummary()
    local win = FurysInventoryLedgerSummary
    local scroll = win:GetNamedChild("Body")
    I.child = scroll:GetNamedChild("ScrollChild")
    if FIL.summaryResize then FIL.summaryResize:Fit() end   -- saved size, inside the screen
    I.Draw()
    FIL.NotePool()
    -- Which characters open the Summary (WarmSummary makes rows ahead only for them)
    local sv = FIL.GetSV()
    sv.summaryUsed = sv.summaryUsed or {}
    sv.summaryUsed[GetCurrentCharacterId()] = GetTimeStamp()
    ZO_Scroll_ResetToTop(scroll)
    SCENE_MANAGER:Show(FIL.SUMMARY_SCENE)
    FIL.WalkthroughIfPending()   -- Start here, the first time on a new install
end

-- The Find box: redraw a moment after the last key, so typing stays smooth.
function FIL.OnFindChanged(edit)
    local text = zo_strtrim(edit:GetText() or "")
    if text == I.findText then return end
    I.findText = text
    EVENT_MANAGER:UnregisterForUpdate("FurysInventoryLedgerFind")
    EVENT_MANAGER:RegisterForUpdate("FurysInventoryLedgerFind", 300, function()
        EVENT_MANAGER:UnregisterForUpdate("FurysInventoryLedgerFind")
        if not SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then return end
        I.Draw()
        ZO_Scroll_ResetToTop(FurysInventoryLedgerSummary:GetNamedChild("Body"))
    end)
end

function FIL.ToggleSummary()
    if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then
        SCENE_MANAGER:Hide(FIL.SUMMARY_SCENE)
    else
        FIL.OpenSummary()
    end
end

function FIL.RefreshSummary()
    I.Draw()
    FIL.NotePool()
end

-- How many labels and fills the Summary needed, kept for the next session (at most POOL_CAP of each),
-- so WarmSummary knows how many to make ahead.
local POOL_CAP = 1500
function FIL.NotePool()
    local pool = FIL.GetSV().summaryPool or {}
    pool.labels = zo_min(POOL_CAP, zo_max(pool.labels or 0, #I.labels))
    pool.rects = zo_min(POOL_CAP, zo_max(pool.rects or 0, #I.textures))
    FIL.GetSV().summaryPool = pool
end

-- Makes the first screen of the Summary ahead, a few labels and fills each frame and never in combat, so
-- opening it doesn't freeze the game. The rest comes in small steps while it draws (MakeWaiting). Players
-- who never opened the Summary pay nothing.
local WARM_LABELS, WARM_RECTS = 200, 40
local warmTask = LibAsync:Create("FurysInventoryLedgerWarm")
local WARM_COMBAT_WAIT_MS = 1000
local WARM_USED_S = 7 * 86400
function FIL.WarmSummary()
    local pool = FIL.GetSV().summaryPool
    if not pool then return end
    -- Only on a character that opened the Summary in the last seven days
    local used = FIL.GetSV().summaryUsed
    local last = used and used[GetCurrentCharacterId()]
    if not last or GetTimeStamp() - last > WARM_USED_S then return end
    local wantLabels = zo_min(WARM_LABELS, pool.labels or 0)
    local wantRects = zo_min(WARM_RECTS, pool.rects or 0)
    if #I.labels >= wantLabels and #I.textures >= wantRects then return end
    I.child = FurysInventoryLedgerSummary:GetNamedChild("Body"):GetNamedChild("ScrollChild")
    local function Step(task)
        if IsUnitInCombat("player") then
            task:Delay(WARM_COMBAT_WAIT_MS, Step)
            return false
        end
        if #I.labels < wantLabels then
            I.MakeLabel(#I.labels + 1)
        elseif #I.textures < wantRects then
            I.MakeRect(#I.textures + 1)
        else
            return false
        end
        return true
    end
    warmTask:Call(Step)
end

function FIL.CloseSummary()
    if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then SCENE_MANAGER:Hide(FIL.SUMMARY_SCENE) end
end

function FIL.SummaryToCopy()
    FIL.OpenWindow()
end

-- Stealth mode turned on or off (LibFury): the open summary and list are drawn again.
T.OnStealth(function()
    if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then FIL.RefreshSummary() end
    if not FurysInventoryLedgerWindow:IsHidden() then FIL.OpenWindow() end
end)

I.ROW_H, I.Day, I.ChangeColor, I.TopValues, I.Baseline = ROW_H, Day, ChangeColor, TopValues, Baseline
