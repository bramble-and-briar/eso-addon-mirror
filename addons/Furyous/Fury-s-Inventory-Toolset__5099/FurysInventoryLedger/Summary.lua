-- Fury's Inventory Toolset - summary page
-- Totals by location, item type and quality, currency running totals with day-over-day and
-- week-over-week changes, most-owned items and a line per character.

local FIL = FurysInventoryLedger

local T = FIL.Theme   -- Fury Night colors and fonts (LibFury)

local BASE_WIDTH = 920      -- the page in the smallest window (980 wide)
local CONTENT_WIDTH = 920   -- 1.8.14: the page follows the window; set each time it is drawn
local ROW_H         = 28   -- 1.8.10: the same row height as the other Fury windows
local TOP_ITEMS     = 25
local HISTORY_DAYS  = 120

local LOCATION_ORDER = {
    "Character", "Companion", "Bank", "Craft Bag", "House Storage", "Furniture Vault", "Placed in House",
}

------------------------------------------------------------------------------
-- Numbers and dates
------------------------------------------------------------------------------
local function Num(n)
    return LibFury.Num(n or 0)
end

local function Signed(n)
    if n == nil then return "" end
    if n > 0 then return "+" .. Num(n) end
    if n < 0 then return "-" .. Num(-n) end
    return "0"
end

local function Day(daysAgo)
    return os.date("%Y-%m-%d", GetTimeStamp() - (daysAgo or 0) * 86400)
end

-- "yesterday" / "7 days" when the saved total is from exactly then, otherwise the month-day it is from.
local function SinceLabel(day, exactDay, exactText)
    if not day then return exactText end
    if day == exactDay then return exactText end
    return day:sub(6)
end

-- Gold amount with the game's own coin icon.
local function Gold(n)
    if LibFury:HidesGold() then return LibFury.MASK_TEXT end   -- 1.8.20: Stealth mode (LibFury)
    return ZO_Currency_FormatKeyboard(CURT_MONEY, n or 0, ZO_CURRENCY_FORMAT_AMOUNT_ICON)
end

-- Color for a change: green up, rose down, muted when flat or unknown.
local function ChangeColor(n)
    if n and n > 0 then return T.GOOD end
    if n and n < 0 then return T.BAD end
    return T.MUTED
end

local function Pct(part, whole)
    if whole <= 0 then return "" end
    return string.format("%.1f%%", part * 100 / whole)
end

------------------------------------------------------------------------------
-- Aggregation
------------------------------------------------------------------------------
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

local function SortedValues(tbl, less)
    local list = {}
    for _, v in pairs(tbl) do list[#list + 1] = v end
    table.sort(list, less)
    return list
end

local function ByQtyDesc(a, b)
    if a.qty ~= b.qty then return a.qty > b.qty end
    return a.name < b.name
end

-- 2026.12.21.03 (ESO Profiler: sorting every item you own to show the top ones took most of a
-- redraw): the first `count` values in `less` order, without sorting the whole table.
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

function FIL.SummaryAggregate()
    local acct     = FIL.GetAccount()
    local OWN      = FIL.ACCOUNT_OWNER
    local goldName = zo_strformat("<<1>>", GetCurrencyName(CURT_MONEY, false, false))
    local furnType = GetString("SI_ITEMTYPE", ITEMTYPE_FURNISHING)

    -- 2026.12.16.01: market value (Price.lua), when it is turned on and a price addon is there.
    -- A price not looked up yet is noted (P.Want) and r.reading is set: the Summary draws again
    -- once the prices are in (Draw starts that).
    local P = FIL.Price
    local market = P.On() and P.Source() ~= nil
    if market then P.Begin() end
    local r = {
        qty = 0, stacks = 0, value = 0, unique = 0,
        market = 0, marketOn = market, reading = false, noPrice = 0, noPriceSeen = {},
        byLoc = {}, byType = {}, byQuality = {}, byItem = {}, cur = {}, chars = {},
        goldName = goldName,
    }

    local function addCurrency(name, where, qty)
        local c = r.cur[name]
        if not c then
            c = { name = name, chars = 0, bank = 0, account = 0 }
            r.cur[name] = c
        end
        c[where] = c[where] + qty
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
                local worth = 0
                if market and P.Sellable(it) then
                    worth = P.Worth(it.l, it.q)
                    if worth == nil then
                        P.Want(it.l)
                        r.reading, worth = true, 0
                    elseif P.Get(it.l) == false and not r.noPriceSeen[key] then
                        r.noPriceSeen[key] = true
                        r.noPrice = r.noPrice + 1
                    end
                end

                r.qty, r.stacks, r.value, r.market = r.qty + it.q, r.stacks + 1, r.value + value, r.market + worth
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

                if charEntry then
                    if cont.container == "Backpack" then
                        charEntry.carried = charEntry.carried + it.q
                    else
                        charEntry.equipped = charEntry.equipped + it.q
                    end
                end
            end
        end
    end

    for id, ch in pairs(acct.chars) do
        local pack = ch.containers.backpack
        local entry = { id = id, name = ch.name or "?", carried = 0, equipped = 0, gold = 0, updated = ch.updated,
            size = pack and pack.size, used = pack and pack.used }
        r.chars[#r.chars + 1] = entry
        for _, cont in pairs(ch.containers) do addContainer(cont, entry) end
    end
    for _, cont in pairs(acct.shared) do addContainer(cont, nil) end

    for _, c in pairs(r.cur) do c.total = c.chars + c.bank + c.account end
    r.gold = r.cur[goldName] and r.cur[goldName].total or 0
    return r
end

------------------------------------------------------------------------------
-- Daily snapshots for the change columns
------------------------------------------------------------------------------
local function SaveSnapshot(acct, snap)
    acct.history = acct.history or {}
    acct.history[Day(0)] = snap
    local cutoff = Day(HISTORY_DAYS)
    for day in pairs(acct.history) do
        if day < cutoff then acct.history[day] = nil end
    end
end

-- Today's totals with the vendor value, from the Summary's own count (it has it all anyway).
function FIL.RecordSnapshot(r)
    local acct = FIL.GetAccount()
    if not acct then return end
    r = r or FIL.SummaryAggregate()
    local snap = { items = r.qty, value = r.value, cur = {} }
    for name, c in pairs(r.cur) do snap.cur[name] = c.total end
    -- 2026.12.16.01: the market value, once every price is in (a half-read total is not saved)
    local today = acct.history and acct.history[Day(0)]
    if r.marketOn and not r.reading then
        snap.market = r.market
    else
        snap.market = today and today.market
    end
    SaveSnapshot(acct, snap)
end

-- 2026.12.13.04: today's totals on the way out of the game (logout, character switch, quit,
-- reload): how many items and how much of each currency, counted from the saved lists alone.
-- The vendor value is left to the Summary (FIL.RecordSnapshot, each time it is drawn): adding it
-- up means asking the game about every different item you own, and that was done here, in one
-- frame, at every logout. A value the Summary saved earlier today is kept.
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
    snap.market = today and today.market   -- 2026.12.16.01
    SaveSnapshot(acct, snap)
end

-- Latest snapshot dated on or before the given day. With `field`, the latest one that holds
-- that total (2026.12.13.04: a day the Summary was not opened has no vendor value).
local function Baseline(history, onOrBefore, field)
    local best
    for day, snap in pairs(history) do
        if day <= onOrBefore and (not best or day > best) and (not field or snap[field] ~= nil) then best = day end
    end
    return best and history[best], best
end

------------------------------------------------------------------------------
-- Drawing: a pool of labels and textures inside the scroll child
------------------------------------------------------------------------------
local child
local labels, textures = {}, {}
local usedLabels, usedTextures = 0, 0
local y = 0

function FIL.ShowCutText(label)
    if not label:WasTruncated() then return end
    FIL.Theme.ShowTip(label, label:GetText())
end

function FIL.HideCutText()
    FIL.Theme.HideTip()
end

local function ResetCanvas()
    CONTENT_WIDTH = zo_max(BASE_WIDTH, zo_floor(FurysInventoryLedgerSummary:GetWidth()) - 60)
    -- 2026.12.13.02: a place can be counted before its control is made (see "in chunks" below)
    for i = 1, zo_min(usedLabels, #labels) do labels[i]:SetHidden(true) end
    for i = 1, zo_min(usedTextures, #textures) do textures[i]:SetHidden(true) end
    usedLabels, usedTextures, y = 0, 0, 0
    FIL.SummaryNewDraw()
end

-- 1.8.18: the labels and fills are made by these two, either while drawing or ahead of time
-- (WarmSummary below). Making about 900 of them in one go was most of the freeze the first
-- time the Summary opened.
local function MakeLabel(i)
    local l = WINDOW_MANAGER:CreateControl("FurysInventoryLedgerSummaryLabel" .. i, child, CT_LABEL)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    -- A cell that is cut short shows its full text on hover.
    l:SetMouseEnabled(true)
    l:SetHandler("OnMouseEnter", FIL.ShowCutText)
    l:SetHandler("OnMouseExit", FIL.HideCutText)
    l:SetHidden(true)
    labels[i] = l
    return l
end

local function MakeRect(i)
    local t = WINDOW_MANAGER:CreateControl("FurysInventoryLedgerSummaryRect" .. i, child, CT_TEXTURE)
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetHidden(true)
    textures[i] = t
    return t
end

-- 2026.12.13.02: in chunks. On a character where the rows were not made ahead, drawing the
-- Summary had to make about a thousand controls in one frame (a freeze of a second or more).
-- Now one drawing makes at most MAKE_FIRST new controls. Every row past that is noted and made
-- over the next frames, top to bottom. Controls that already exist are used at once, as before,
-- so a later drawing is complete in one go.
-- 2026.12.13.12: the noted rows are made through LibAsync, one control per step, as many each
-- frame as this computer's frame time has room for. It was 20 a frame on every computer.
local MAKE_FIRST = 40
local chunkTask = LibAsync:Create("FurysInventoryLedgerSummaryChunks")
local waiting, nextWaiting = {}, 1
local mayMake = MAKE_FIRST
local SetLabel, SetRect

-- Answers true while it wants to be called again (LibAsync's rule for a task function).
local function MakeWaiting()
    local w = waiting[nextWaiting]
    if not w then
        waiting, nextWaiting = {}, 1
        FIL.NotePool()
        return false
    end
    nextWaiting = nextWaiting + 1
    if w.label then
        SetLabel(labels[w.i] or MakeLabel(w.i), w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8])
    else
        SetRect(textures[w.i] or MakeRect(w.i), w[1], w[2], w[3], w[4], w[5])
    end
    return true
end

-- A new drawing starts: what the last one still had waiting is dropped.
function FIL.SummaryNewDraw()
    chunkTask:Cancel()
    waiting, nextWaiting = {}, 1
    mayMake = MAKE_FIRST
end

local function Wait(w)
    if #waiting == 0 then chunkTask:Call(MakeWaiting) end
    waiting[#waiting + 1] = w
end

function SetLabel(l, x, top, width, height, text, font, color, align)
    l:ClearAnchors()
    l:SetAnchor(TOPLEFT, child, TOPLEFT, x, top)
    l:SetDimensions(width, height)
    l:SetFont(FIL.Theme.Font(font or LibFury.FONT_18))
    l:SetColor((color or T.TEXT):UnpackRGBA())
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetText(text or "")
    l:SetHidden(false)
end

local function NewLabel(x, top, width, height, text, font, color, align)
    usedLabels = usedLabels + 1
    local l = labels[usedLabels]
    if not l then
        if mayMake <= 0 or #waiting > 0 then
            Wait({ label = true, i = usedLabels, x, top, width, height, text, font, color, align })
            return
        end
        mayMake = mayMake - 1
        l = MakeLabel(usedLabels)
    end
    SetLabel(l, x, top, width, height, text, font, color, align)
end

function SetRect(t, x, top, width, height, color)
    t:ClearAnchors()
    t:SetAnchor(TOPLEFT, child, TOPLEFT, x, top)
    t:SetDimensions(width, height)
    t:SetColor(color:UnpackRGBA())
    t:SetHidden(false)
end

local function NewRect(x, top, width, height, color)
    usedTextures = usedTextures + 1
    local t = textures[usedTextures]
    if not t then
        if mayMake <= 0 or #waiting > 0 then
            Wait({ i = usedTextures, x, top, width, height, color })
            return
        end
        mayMake = mayMake - 1
        t = MakeRect(usedTextures)
    end
    SetRect(t, x, top, width, height, color)
end

local function Section(title, note)
    y = y + 18
    NewLabel(0, y, CONTENT_WIDTH, 30, title, T.FONT_SECTION, T.TEXT)
    if note then
        NewLabel(0, y, CONTENT_WIDTH, 30, note, LibFury.FONT_16, T.MUTED, TEXT_ALIGN_RIGHT)
    end
    y = y + 30
    NewRect(0, y, CONTENT_WIDTH, 2, T.VIOLET)
    y = y + 6
end

-- 1.8.13 (Albert: "numbers are wider" in the header font): text widths, measured with a
-- hidden label, so number columns and tiles can make room for their digits.
local measure
local function TextWidth(font, text)
    if not measure then
        measure = WINDOW_MANAGER:CreateControl("FurysInventoryLedgerSummaryMeasure", child, CT_LABEL)
        measure:SetHidden(true)
    end
    measure:SetFont(FIL.Theme.Font(font))
    text = tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local icons = 0
    text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
    -- 2026.12.23.01 (full review E7): GetStringWidth is in pixels, columns are in UI units
    return measure:GetStringWidth(text) / GetUIGlobalScale() + icons
end

local function LooksNumeric(text)
    local plain = tostring(text or ""):gsub("|t[^|]*|t", ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return plain:find("%d") ~= nil and plain:find("%a%a") == nil
end

-- A number column too narrow for its widest cell borrows room from columns with room to
-- spare, so the table keeps its width. Text columns may stay cut (they show it on hover).
local function FitCols(cols, rows)
    local need, grows, short, spare = {}, {}, 0, 0
    for ci, c in ipairs(cols) do
        need[ci] = TextWidth(T.FONT_HEADER, c[1]) + 14
        grows[ci] = true
        for _, row in ipairs(rows) do
            local cell = row.cells[ci]
            if cell and cell ~= "" and cell ~= "-" then
                if not LooksNumeric(cell) then grows[ci] = false end
                local width = TextWidth(T.FONT_BODY, cell) + 14
                if width > need[ci] then need[ci] = width end
            end
        end
        if need[ci] > c[2] then
            if grows[ci] then short = short + need[ci] - c[2] end
        else
            spare = spare + c[2] - need[ci]
        end
    end
    if short == 0 or spare == 0 then return cols end
    local give = zo_min(short, spare)
    local fitted = {}
    for ci, c in ipairs(cols) do
        local width = c[2]
        if need[ci] > c[2] then
            if grows[ci] then width = c[2] + math.floor((need[ci] - c[2]) * give / short) end
        else
            width = c[2] - math.floor((c[2] - need[ci]) * give / spare)
        end
        fitted[ci] = { c[1], width, c[3] }
    end
    return fitted
end

-- cols: { { title, width, align }, ... }
-- rows: list of { cells = {...}, dim = bool, colors = { [column] = color } }
local function Table(cols, rows)
    -- 1.8.14: in a wider window the extra room is shared out over the columns.
    local extra = CONTENT_WIDTH - BASE_WIDTH
    if extra > 0 then
        local total, spread = 0, {}
        for _, c in ipairs(cols) do total = total + c[2] end
        for i, c in ipairs(cols) do spread[i] = { c[1], c[2] + zo_floor(extra * c[2] / total), c[3] } end
        cols = spread
    end
    cols = FitCols(cols, rows)
    local x = 0
    for _, c in ipairs(cols) do
        NewLabel(x + 6, y, c[2] - 12, ROW_H, c[1], T.FONT_HEADER, T.BLUE, c[3])
        x = x + c[2]
    end
    y = y + ROW_H
    NewRect(0, y - 1, CONTENT_WIDTH, 1, T.EDGE)
    for i, row in ipairs(rows) do
        if i % 2 == 0 then NewRect(0, y, CONTENT_WIDTH, ROW_H, T.STRIPE) end
        x = 0
        for ci, c in ipairs(cols) do
            local color = row.dim and T.MUTED or (row.colors and row.colors[ci]) or T.TEXT
            NewLabel(x + 6, y, c[2] - 12, ROW_H, row.cells[ci], T.FONT_BODY, color, c[3])
            x = x + c[2]
        end
        y = y + ROW_H
    end
end

-- 2026.12.16.01: seven tiles with Market value on; they get narrower to fit the page.
local tileCount = 6
local function Tile(index, value, caption, change, delta, valueColor, changeColor)
    local gap = 10
    local width = zo_min(145, zo_floor((CONTENT_WIDTH - (tileCount - 1) * gap) / tileCount))
    local x = (index - 1) * (width + gap)
    NewRect(x, y, width, 86, T.STRIPE)
    NewRect(x, y, width, 2, T.VIOLET)
    -- A big number that is too wide for its tile steps down a size or two.
    local font = T.FONT_NUMBER
    if TextWidth(font, value) > width - 16 then font = LibFury.FONT_20_THICK end
    if TextWidth(font, value) > width - 16 then font = LibFury.FONT_17_THICK end
    NewLabel(x + 8, y + 8, width - 16, 34, value, font, valueColor or T.TEXT, TEXT_ALIGN_CENTER)
    NewLabel(x + 8, y + 42, width - 16, 20, caption, LibFury.FONT_16, T.SUB, TEXT_ALIGN_CENTER)
    NewLabel(x + 8, y + 60, width - 16, 20, change or "", LibFury.FONT_16, changeColor or ChangeColor(delta), TEXT_ALIGN_CENTER)
end

------------------------------------------------------------------------------
-- The page
------------------------------------------------------------------------------
local RIGHT, LEFT = TEXT_ALIGN_RIGHT, TEXT_ALIGN_LEFT

local FIND_ROWS = 150
local findText = ""

-- "37 free of 210", or a hint when the place was last read by a version that did not save sizes.
local function FreeText(size, used)
    if not size or not used then return GetString(SI_FURYSINVENTORYLEDGER_LOG_IN_TO_FILL) end
    return zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_FREE_OF_2), Num(size - used), Num(size))
end

-- Free space colors: rose when full, amber when nearly full.
local function FreeColor(size, used)
    if not size or not used then return T.MUTED end
    local free = size - used
    if free <= 0 then return T.BAD end
    if free * 10 <= size then return T.WARN end
    return T.TEXT
end

-- The page while the Find box holds words: one row per matching item, every account.
local function DrawFind()
    local list = FIL.Find(findText)
    local rows, total = {}, 0
    for _, e in ipairs(list) do total = total + e.qty end
    for i, e in ipairs(list) do
        if i > FIND_ROWS then break end
        rows[#rows + 1] = { cells = { e.name, e.kind, Num(e.qty), FIL.PlacesText(e, 8) }, colors = { [2] = T.SUB } }
    end
    local note = (#list > FIND_ROWS) and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_SHOWING_THE_FIRST_ADD_A_WORD), FIND_ROWS)
        or GetString(SI_FURYSINVENTORYLEDGER_CLEAR_THE_BOX_TO_GO_BACK)
    Section(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_MATCHES_ITEMS_FOR_2), Num(#list), Num(total), findText), note)
    if #rows == 0 then
        y = y + 10
        NewLabel(0, y, CONTENT_WIDTH, 24, GetString(SI_FURYSINVENTORYLEDGER_NOTHING_YOU_OWN_MATCHES_IT_SEARCHES), T.FONT_BODY, T.SUB)
        y = y + 30
        NewLabel(0, y, CONTENT_WIDTH, 24, GetString(SI_FURYSINVENTORYLEDGER_CLEAR_THE_BOX_TO_SEE_WHAT), T.FONT_BODY, T.MUTED)
        y = y + 24
    else
        Table({
            { GetString(SI_LIBFURY_W_ITEM), 280, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_TYPE_OR_SET), 190, LEFT }, { GetString(SI_LIBFURY_W_COUNT), 80, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_WHERE), 370, LEFT },
        }, rows)
    end
    y = y + 24
    NewRect(0, y, CONTENT_WIDTH, 1, ZO_ColorDef:New(0, 0, 0, 0))
end

-- Gold over the saved days as a row of bars, oldest on the left.
local function GoldChart(history, goldName)
    local days = {}
    for day, snap in pairs(history) do
        if snap.cur and snap.cur[goldName] then days[#days + 1] = day end
    end
    table.sort(days)
    Section(GetString(SI_FURYSINVENTORYLEDGER_GOLD_OVER_TIME), (#days > 1) and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_SAVED_DAYS_TO), #days, days[1], days[#days]) or nil)
    if #days < 2 then
        NewLabel(0, y, CONTENT_WIDTH, ROW_H, GetString(SI_FURYSINVENTORYLEDGER_THE_CHART_STARTS_ON_YOUR_SECOND), T.FONT_BODY, T.SUB)
        y = y + ROW_H
        return
    end
    local low, high = math.huge, 0
    for _, day in ipairs(days) do
        local g = history[day].cur[goldName]
        if g < low then low = g end
        if g > high then high = g end
    end
    local CHART_H, LABEL_W = 90, 150
    local plotW = CONTENT_WIDTH - LABEL_W
    local barW = math.min(40, math.floor(plotW / #days))
    local span = high - low
    NewLabel(0, y, LABEL_W - 10, 20, Gold(high), LibFury.FONT_16, T.GOLD, RIGHT)
    NewLabel(0, y + CHART_H - 20, LABEL_W - 10, 20, Gold(low), LibFury.FONT_16, T.GOLD, RIGHT)
    NewRect(LABEL_W, y + CHART_H, plotW, 1, T.EDGE)
    for i, day in ipairs(days) do
        local g = history[day].cur[goldName]
        -- the lowest day still gets a short bar, so every saved day is visible
        local h = 8 + ((span > 0) and math.floor((g - low) * (CHART_H - 8) / span) or 0)
        NewRect(LABEL_W + (i - 1) * barW, y + CHART_H - h, math.max(barW - 2, 1), h, (i == #days) and T.GOLD or (T.ESO and T.MUTED or T.VIOLET))   -- 2026.12.19.04: the ESO theme's accent is white; its bars are the game's grey-tan
    end
    y = y + CHART_H + 6
    NewLabel(LABEL_W, y, plotW, 18, GetString(SI_FURYSINVENTORYLEDGER_EACH_BAR_IS_ONE_SAVED_DAY), LibFury.FONT_16, T.MUTED)
    y = y + 18
end

local function Draw()
    FIL.FlushPending()
    local acct = FIL.GetAccount()
    local r = FIL.SummaryAggregate()
    FIL.RecordSnapshot(r)
    -- 2026.12.16.01: prices still to look up are looked up in steps; then the page is drawn again
    if r.reading then
        FIL.Price.Warm("summary", function()
            if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then FIL.RefreshSummary() end
        end)
    end

    local history = acct.history or {}
    local yesterday, yDay = Baseline(history, Day(1))
    local lastWeek, wDay  = Baseline(history, Day(7))
    -- 2026.12.13.04: the vendor value is only saved on days the Summary is opened, so its change
    -- is counted from the last such day (the tile names the day when it is not yesterday).
    local valueBase, vDay = Baseline(history, Day(1), "value")
    local marketBase, mDay = Baseline(history, Day(1), "market")   -- 2026.12.16.01
    local P = FIL.Price

    -- Characters on this account right now, to tell scanned, missing and deleted ones apart.
    -- 2026.12.22.01: from the one list every Fury addon reads (LibFury.Chars)
    local onAccount, mine = {}, LibFury.Chars.List()
    local numOnAccount = #mine
    for _, entry in ipairs(mine) do onAccount[entry.id] = entry.name end
    local scanned, seen = 0, {}
    for _, c in ipairs(r.chars) do
        seen[c.id] = true
        c.gone = (onAccount[c.id] == nil)
        if not c.gone then scanned = scanned + 1 end
    end
    local missingChars = {}
    for _, entry in ipairs(mine) do
        if not seen[entry.id] then missingChars[#missingChars + 1] = entry.name end
    end

    local win = FurysInventoryLedgerSummary
    win:GetNamedChild("Sub"):SetText(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_OF_CHARACTERS_READ),
        FIL.accountKey, scanned, numOnAccount))

    ResetCanvas()

    if findText ~= "" then
        DrawFind()
        return
    end

    -- Tiles
    -- Returns the "+12 since yesterday" text and the change itself (for its color).
    local function vsYesterday(now, field, curName, base, baseDay)
        base, baseDay = base or yesterday, baseDay or yDay
        if not base then return "" end
        local before = curName and base.cur and base.cur[curName] or (not curName and base[field])
        if not before then return "" end
        return zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_CHANGE_SINCE), Signed(now - before), SinceLabel(baseDay, Day(1), GetString(SI_FURYSINVENTORYLEDGER_YESTERDAY))), now - before
    end
    local itemsText, itemsDelta = vsYesterday(r.qty, "items")
    local goldText,  goldDelta  = vsYesterday(r.gold, nil, r.goldName)
    if LibFury:HidesGold() then goldText, goldDelta = "", nil end   -- 1.8.20: Stealth mode
    local valueText, valueDelta = vsYesterday(r.value, "value", nil, valueBase, vDay)
    tileCount = r.marketOn and 7 or 6
    Tile(1, Num(r.qty),    GetString(SI_INVENTORY_MODE_ITEMS),           itemsText, itemsDelta)
    Tile(2, Num(r.unique), GetString(SI_FURYSINVENTORYLEDGER_DIFFERENT_ITEMS), "")
    Tile(3, Num(r.stacks), GetString(SI_FURYSINVENTORYLEDGER_STACKS),          "")
    Tile(4, Gold(r.gold),  r.goldName,        goldText, goldDelta, T.GOLD)
    Tile(5, Num(r.value),  GetString(SI_FURYSINVENTORYLEDGER_VENDOR_VALUE),    valueText, valueDelta)
    -- 2026.12.16.01: Market value, with how old the prices are when they are out of date
    if r.marketOn then
        if r.reading then
            Tile(6, "...", GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE), GetString(SI_FURYSINVENTORYLEDGER_READING_PRICES), nil, nil, T.MUTED)
        elseif P.IsOld() then
            Tile(6, Num(r.market), GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE), zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_DAYS_OLD), P.AgeDays()), nil, nil, T.WARN)
        else
            local marketText, marketDelta = vsYesterday(r.market, "market", nil, marketBase, mDay)
            Tile(6, Num(r.market), GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE), marketText, marketDelta)
        end
    end
    Tile(tileCount, zo_strformat("<<1>>/<<2>>", scanned, numOnAccount), GetString(SI_FURYSINVENTORYLEDGER_CHARACTERS_READ),
        (scanned < numOnAccount) and (GetString(SI_FURYSINVENTORYLEDGER_LOG_IN_ON_THE_REST)) or GetString(SI_FURYSINVENTORYLEDGER_ALL_READ))
    y = y + 86

    -- 2026.12.16.01: where the market value comes from, and what to know about it
    if P.On() then
        local small = LibFury.FONT_16
        y = y + 6
        if not r.marketOn then
            NewLabel(0, y, CONTENT_WIDTH, 20, P.NEED_TEXT, small, T.WARN)
            y = y + 22
        else
            local old = P.OldText()
            if old then
                NewLabel(0, y, CONTENT_WIDTH, 20, old, small, T.WARN)
                y = y + 22
            end
            NewLabel(0, y, CONTENT_WIDTH, 20, zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE_SOURCE_ONLY_UNBOUND), P.HowText()), small, T.MUTED)
            y = y + 22
            if r.noPrice > 0 and not r.reading then
                NewLabel(0, y, CONTENT_WIDTH, 20, zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_KINDS_OF_ITEM_HAVE_NO_PRICE), Num(r.noPrice)), small, T.WARN)
                y = y + 22
            end
        end
    end

    -- Still to read: only drawn while something is missing, so a new player sees what to do next.
    local todo = {}
    if #missingChars > 0 then
        todo[#todo + 1] = { cells = { zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_CHARACTERS), #missingChars),
            string.format(GetString(SI_FURYSINVENTORYLEDGER_LOG_IN_ONCE_ON_EACH_NAMES), table.concat(missingChars, ", ")) } }
    end
    local coffers = {}
    for _, bag in ipairs(FIL.HouseBankBags()) do
        local collectibleId = GetCollectibleForBag(bag)
        if not acct.shared["housebank_" .. bag] and collectibleId ~= 0 and IsCollectibleUnlocked(collectibleId) then
            coffers[#coffers + 1] = FIL.CollectibleLabel(collectibleId)
        end
    end
    if #coffers > 0 then
        todo[#todo + 1] = { cells = { zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_STORAGE_COFFERS), #coffers),
            string.format(GetString(SI_FURYSINVENTORYLEDGER_OPEN_EACH_ONE_ONCE_IN_YOUR_HOUSE_NAMES), table.concat(coffers, ", ")) } }
    end
    if not acct.shared.vault and GetBagSize(BAG_FURNITURE_VAULT) > 0 then
        todo[#todo + 1] = { cells = { GetString(SI_FURYSINVENTORYLEDGER_FURNITURE_VAULT), GetString(SI_FURYSINVENTORYLEDGER_OPEN_IT_ONCE_IN_ANY_HOUSE) } }
    end
    local housesRead = 0
    for key in pairs(acct.shared) do
        if key:sub(1, 6) == "house_" then housesRead = housesRead + 1 end
    end
    local housesOwned = GetTotalUnlockedCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE)
    if housesRead < housesOwned then
        todo[#todo + 1] = { cells = { GetString(SI_FURYSINVENTORYLEDGER_PLACED_FURNITURE),
            zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_OF_YOUR_HOUSES_READ_VISIT_THE), housesRead, housesOwned) } }
    end
    if #todo > 0 then
        Section(GetString(SI_FURYSINVENTORYLEDGER_STILL_TO_READ), GetString(SI_FURYSINVENTORYLEDGER_THIS_LIST_GETS_SHORTER_AS_YOU))
        Table({ { GetString(SI_FURYSINVENTORYLEDGER_WHAT), 220, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_HOW_TO_ADD_IT), 700, LEFT } }, todo)
    end

    -- Currencies
    local curRows = {}
    local curList = SortedValues(r.cur, function(a, b)
        if (a.name == r.goldName) ~= (b.name == r.goldName) then return a.name == r.goldName end
        return a.name < b.name
    end)
    for _, c in ipairs(curList) do
        local dY = yesterday and yesterday.cur and yesterday.cur[c.name]
        local dW = lastWeek and lastWeek.cur and lastWeek.cur[c.name]
        local isGold = (c.name == r.goldName)
        local amount = isGold and T.GOLD or T.TEXT
        local changeY = dY and (c.total - dY)
        local changeW = dW and (c.total - dW)
        -- 1.8.21: in Stealth mode the whole gold row reads ••• (characters, bank, total, both changes)
        local secret = isGold and LibFury:HidesGold()
        local mask = LibFury.MASK_TEXT
        if secret then changeY, changeW = nil, nil end
        curRows[#curRows + 1] = {
            cells = {
                c.name,
                secret and mask or (c.chars > 0 and Num(c.chars) or ""),
                secret and mask or ((c.bank + c.account) > 0 and Num(c.bank + c.account) or ""),
                isGold and Gold(c.total) or Num(c.total),
                secret and mask or (changeY and Signed(changeY) or ""),
                secret and mask or (changeW and Signed(changeW) or ""),
            },
            colors = { [2] = amount, [3] = amount, [4] = amount, [5] = ChangeColor(changeY), [6] = ChangeColor(changeW) },
        }
    end
    local note = (yDay or wDay) and (GetString(SI_FURYSINVENTORYLEDGER_CHANGE_NOW_MINUS_YOUR_SAVED_TOTAL))
        or GetString(SI_FURYSINVENTORYLEDGER_CHANGE_COLUMNS_FILL_IN_FROM_TOMORROW)
    Section(GetString(SI_INVENTORY_CURRENCIES), note)
    Table({
        { GetString(SI_INVENTORY_MODE_CURRENCY), 260, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_ON_CHARACTERS), 140, RIGHT }, { GetString(SI_BAG2), 160, RIGHT },
        { GetString(SI_FURYSINVENTORYLEDGER_TOTAL), 140, RIGHT },
        { zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_VS_DAY), SinceLabel(yDay, Day(1), GetString(SI_FURYSINVENTORYLEDGER_YESTERDAY))), 110, RIGHT }, { zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_VS_DAY), SinceLabel(wDay, Day(7), GetString(SI_FURYSINVENTORYLEDGER_N7_DAYS))), 110, RIGHT },
    }, curRows)

    GoldChart(history, r.goldName)

    -- 2026.12.16.01: the Market value column, when it is on
    local function MarketCell(e)
        if r.reading then return "..." end
        return Num(e.market)
    end
    local function Cols(first)
        if r.marketOn then
            return {
                { first, 250, LEFT }, { GetString(SI_INVENTORY_MODE_ITEMS), 120, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_STACKS), 110, RIGHT },
                { GetString(SI_FURYSINVENTORYLEDGER_VENDOR_VALUE), 150, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE), 160, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_SHARE_OF_ITEMS), 130, RIGHT },
            }
        end
        return {
            { first, 300, LEFT }, { GetString(SI_INVENTORY_MODE_ITEMS), 150, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_STACKS), 150, RIGHT },
            { GetString(SI_FURYSINVENTORYLEDGER_VENDOR_VALUE), 170, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_SHARE_OF_ITEMS), 150, RIGHT },
        }
    end
    local function Cells(name, e)
        if r.marketOn then
            return { name, Num(e.qty), Num(e.stacks), Num(e.value), MarketCell(e), Pct(e.qty, r.qty) }
        end
        return { name, Num(e.qty), Num(e.stacks), Num(e.value), Pct(e.qty, r.qty) }
    end

    -- Where it is
    local locRows = {}
    for _, name in ipairs(LOCATION_ORDER) do
        local e = r.byLoc[name]
        if e then
            locRows[#locRows + 1] = { cells = Cells(FIL.PlaceText(name), e) }
        end
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_WHERE_IT_IS))
    Table(Cols(GetString(SI_HOUSING_LOCATION_HEADER)), locRows)

    -- Space left: the bank and storage here, each character's bag in the Characters table.
    local spaceRows = {}
    local function addSpace(name, cont)
        if cont and (cont.size or 0) > 0 then
            spaceRows[#spaceRows + 1] = {
                cells = { name, Num(cont.used), Num(cont.size), Num(cont.size - cont.used) },
                colors = { [4] = FreeColor(cont.size, cont.used) },
            }
        end
    end
    addSpace(GetString(SI_BAG2), acct.shared.bank)
    local cofferSpace = {}
    for key, cont in pairs(acct.shared) do
        if key:sub(1, 10) == "housebank_" then cofferSpace[#cofferSpace + 1] = cont end
    end
    table.sort(cofferSpace, function(a, b) return a.container < b.container end)
    for _, cont in ipairs(cofferSpace) do addSpace(cont.container, cont) end
    addSpace(GetString(SI_FURYSINVENTORYLEDGER_FURNITURE_VAULT), acct.shared.vault)
    Section(GetString(SI_FURYSINVENTORYLEDGER_SPACE_LEFT), GetString(SI_FURYSINVENTORYLEDGER_COFFERS_AND_THE_FURNITURE_VAULT_UPDATE))
    if #spaceRows == 0 then
        NewLabel(0, y, CONTENT_WIDTH, ROW_H, GetString(SI_FURYSINVENTORYLEDGER_FILLS_IN_THE_NEXT_TIME_EACH), T.FONT_BODY, T.SUB)
        y = y + ROW_H
    else
        Table({
            { GetString(SI_FURYSINVENTORYLEDGER_PLACE), 400, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_USED), 170, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_SLOTS), 170, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_FREE), 180, RIGHT },
        }, spaceRows)
    end

    -- By item type
    local typeRows = {}
    for _, e in ipairs(SortedValues(r.byType, ByQtyDesc)) do
        typeRows[#typeRows + 1] = { cells = Cells(e.name, e) }
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_BY_ITEM_TYPE), zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_TYPES), #typeRows))
    Table(Cols(GetString(SI_FURYSINVENTORYLEDGER_ITEM_TYPE)), typeRows)

    -- By quality
    local qualRows = {}
    for _, e in ipairs(SortedValues(r.byQuality, function(a, b) return a.order < b.order end)) do
        qualRows[#qualRows + 1] = { cells = Cells(e.name, e) }
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_BY_QUALITY))
    Table(Cols(GetString(SI_FURYSINVENTORYLEDGER_QUALITY_2)), qualRows)

    -- Most owned
    local itemRows = {}
    for _, e in ipairs(TopValues(r.byItem, ByQtyDesc, TOP_ITEMS)) do
        local places = {}
        for _, name in ipairs(LOCATION_ORDER) do
            if e.places[name] then places[#places + 1] = FIL.PlaceText(name) end
        end
        itemRows[#itemRows + 1] = { cells = { e.name, e.itype, Num(e.qty), table.concat(places, ", ") } }
    end
    Section(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_MOST_OWNED_TOP), TOP_ITEMS))
    Table({
        { GetString(SI_LIBFURY_W_ITEM), 300, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_TYPE_2), 190, LEFT }, { GetString(SI_LIBFURY_W_COUNT), 110, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_KEPT_IN), 320, LEFT },
    }, itemRows)

    -- Split stacks
    local SPLIT_ROWS = 25
    local split = FIL.SplitStacks()
    local splitRows = {}
    for i, e in ipairs(split) do
        if i > SPLIT_ROWS then break end
        splitRows[#splitRows + 1] = { cells = { e.name, Num(#e.places), Num(e.qty), FIL.PlacesText(e, 8) } }
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_SPLIT_STACKS), (#split > SPLIT_ROWS) and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_OF_MOST_PLACES_FIRST), SPLIT_ROWS, #split)
        or GetString(SI_FURYSINVENTORYLEDGER_THE_SAME_STACKABLE_ITEM_KEPT_IN))
    if #splitRows == 0 then
        NewLabel(0, y, CONTENT_WIDTH, ROW_H, GetString(SI_FURYSINVENTORYLEDGER_NOTHING_IS_SPLIT_ACROSS_PLACES_EVERY), T.FONT_BODY, T.SUB)
        y = y + ROW_H
    else
        Table({
            { GetString(SI_LIBFURY_W_ITEM), 280, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_PLACES), 80, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_TOTAL), 90, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_WHERE), 470, LEFT },
        }, splitRows)
    end

    -- Gear by set
    local SET_ROWS = 25
    local sets = FIL.Sets()
    local setRows = {}
    for i, e in ipairs(sets) do
        if i > SET_ROWS then break end
        setRows[#setRows + 1] = { cells = { e.name, Num(e.qty), FIL.PlacesText(e, 8) } }
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_GEAR_BY_SET), (#sets > SET_ROWS) and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_OF_SETS_TYPE_A_SET_NAME), SET_ROWS, #sets)
        or GetString(SI_FURYSINVENTORYLEDGER_TYPE_A_SET_NAME_IN_FIND))
    if #setRows == 0 then
        NewLabel(0, y, CONTENT_WIDTH, ROW_H, GetString(SI_FURYSINVENTORYLEDGER_NO_SET_PIECES_READ_YET), T.FONT_BODY, T.SUB)
        y = y + ROW_H
    else
        Table({
            { GetString(SI_FURYSINVENTORYLEDGER_SET_2), 300, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_PIECES), 90, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_WHO_HOLDS_THEM), 530, LEFT },
        }, setRows)
    end

    -- Characters
    table.sort(r.chars, function(a, b) return a.name < b.name end)
    local charRows = {}
    for _, c in ipairs(r.chars) do
        if c.gone then
            -- Still counted in the totals until the player drops it.
            charRows[#charRows + 1] = { dim = true,
                cells = { c.name, Num(c.carried), "", Num(c.equipped), Gold(c.gold), string.format(GetString(SI_FURYSINVENTORYLEDGER_DELETED_FLEDGER_FORGET_NAME), c.name) } }
        else
            charRows[#charRows + 1] = {
                cells  = { c.name, Num(c.carried), FreeText(c.size, c.used), Num(c.equipped), Gold(c.gold), FIL.ShowTime(c.updated) },
                colors = { [3] = FreeColor(c.size, c.used), [5] = T.GOLD, [6] = T.SUB },
            }
        end
    end
    for _, name in ipairs(missingChars) do
        charRows[#charRows + 1] = { dim = true, cells = { name, "", "", "", "", GetString(SI_FURYSINVENTORYLEDGER_NOT_READ_YET_LOG_IN_ONCE) } }
    end
    Section(GetString(SI_LIBFURY_W_CHARACTERS))
    Table({
        { GetString(SI_CURRENCYLOCATION0), 230, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_CARRIED), 90, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_BAG_SPACE), 150, RIGHT }, { GetString(SI_CHARACTER_EQUIP_TITLE), 90, RIGHT },
        { r.goldName, 140, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_LAST_READ), 220, RIGHT },
    }, charRows)

    y = y + 20
    NewLabel(0, y, CONTENT_WIDTH, 20,
        GetString(SI_FURYSINVENTORYLEDGER_OTHER_CHARACTERS_SHOW_WHAT_THEY_HELD),
        LibFury.FONT_16, T.MUTED)
    y = y + 24
    NewRect(0, y, CONTENT_WIDTH, 1, ZO_ColorDef:New(0, 0, 0, 0))   -- sets the scroll extent
end

------------------------------------------------------------------------------
-- Window
------------------------------------------------------------------------------
function FIL.OpenSummary()
    local win = FurysInventoryLedgerSummary
    local scroll = win:GetNamedChild("Body")
    child = scroll:GetNamedChild("ScrollChild")
    if FIL.summaryResize then FIL.summaryResize:Fit() end   -- 1.8.14: saved size, inside the screen
    Draw()
    FIL.NotePool()
    -- 2026.12.13.01: which characters open the Summary (WarmSummary makes rows ahead only for them)
    local sv = FIL.GetSV()
    sv.summaryUsed = sv.summaryUsed or {}
    sv.summaryUsed[GetCurrentCharacterId()] = GetTimeStamp()
    ZO_Scroll_ResetToTop(scroll)
    SCENE_MANAGER:Show(FIL.SUMMARY_SCENE)
    FIL.WalkthroughIfPending()   -- 1.8.22: Start here, the first time on a new install
end

-- The Find box: redraw a moment after the last key, so typing stays smooth.
function FIL.OnFindChanged(edit)
    local text = zo_strtrim(edit:GetText() or "")
    if text == findText then return end
    findText = text
    EVENT_MANAGER:UnregisterForUpdate("FurysInventoryLedgerFind")
    EVENT_MANAGER:RegisterForUpdate("FurysInventoryLedgerFind", 300, function()
        EVENT_MANAGER:UnregisterForUpdate("FurysInventoryLedgerFind")
        if not SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then return end
        Draw()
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
    Draw()
    FIL.NotePool()
end

-- 1.8.18: how many labels and fills the Summary needed, kept for the next session (at most
-- POOL_CAP of each), so WarmSummary knows how many to make ahead.
local POOL_CAP = 1500
function FIL.NotePool()
    local pool = FIL.GetSV().summaryPool or {}
    pool.labels = zo_min(POOL_CAP, zo_max(pool.labels or 0, #labels))
    pool.rects = zo_min(POOL_CAP, zo_max(pool.rects or 0, #textures))
    FIL.GetSV().summaryPool = pool
end

-- 1.8.18: makes the Summary's labels and fills ahead, a few each frame and never in combat,
-- so opening it later doesn't freeze the game while they are made. Only for players who have
-- opened the Summary before: for anyone else this makes nothing.
-- 2026.12.13.12: through LibAsync, one control per step (it was 8 a frame on every computer).
local warmTask = LibAsync:Create("FurysInventoryLedgerWarm")
local WARM_COMBAT_WAIT_MS = 1000
local WARM_USED_S = 7 * 86400
function FIL.WarmSummary()
    local pool = FIL.GetSV().summaryPool
    if not pool then return end
    -- 2026.12.13.01: only on a character that opened the Summary in the last seven days. It used
    -- to make about a thousand controls after every login of every character, also the ones
    -- that never open it.
    local used = FIL.GetSV().summaryUsed
    local last = used and used[GetCurrentCharacterId()]
    if not last or GetTimeStamp() - last > WARM_USED_S then return end
    local wantLabels, wantRects = pool.labels or 0, pool.rects or 0
    if #labels >= wantLabels and #textures >= wantRects then return end
    child = FurysInventoryLedgerSummary:GetNamedChild("Body"):GetNamedChild("ScrollChild")
    local function Step(task)
        if IsUnitInCombat("player") then
            task:Delay(WARM_COMBAT_WAIT_MS, Step)
            return false
        end
        if #labels < wantLabels then
            MakeLabel(#labels + 1)
        elseif #textures < wantRects then
            MakeRect(#textures + 1)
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

-- 1.8.20: Stealth mode turned on or off (LibFury): the open summary and list are drawn again.
T.OnStealth(function()
    if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then FIL.RefreshSummary() end
    if not FurysInventoryLedgerWindow:IsHidden() then FIL.OpenWindow() end
end)
