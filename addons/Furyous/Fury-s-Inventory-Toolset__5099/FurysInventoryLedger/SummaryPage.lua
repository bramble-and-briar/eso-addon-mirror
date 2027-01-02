-- The Summary window: what the page shows, from the tiles at the top to the characters. See Summary.lua.

local FIL = FurysInventoryLedger
local T = FIL.Theme
local I = FIL.summaryInner
local ROW_H, Day, ChangeColor, TopValues, Baseline = I.ROW_H, I.Day, I.ChangeColor, I.TopValues, I.Baseline
local ResetCanvas, NewLabel, NewRect, Section, Table, Tile = I.ResetCanvas, I.NewLabel, I.NewRect, I.Section, I.Table, I.Tile

local TOP_ITEMS     = 25

local LOCATION_ORDER = {
    "Character", "Companion", "Bank", "Craft Bag", "House Storage", "Furniture Vault", "Placed in House",
}

-- Numbers and dates
local function Num(n)
    return LibFury.Num(n or 0)
end

local function Signed(n)
    if n == nil then return "" end
    if n > 0 then return "+" .. Num(n) end
    if n < 0 then return "-" .. Num(-n) end
    return "0"
end

-- "yesterday" / "7 days" when the saved total is from exactly then, otherwise the month-day it is from.
local function SinceLabel(day, exactDay, exactText)
    if not day then return exactText end
    if day == exactDay then return exactText end
    return day:sub(6)
end

-- Gold amount with the game's own coin icon.
local function Gold(n)
    if LibFury:HidesGold() then return LibFury.MASK_TEXT end   -- Stealth mode (LibFury)
    return ZO_Currency_FormatKeyboard(CURT_MONEY, n or 0, ZO_CURRENCY_FORMAT_AMOUNT_ICON)
end

local function Pct(part, whole)
    if whole <= 0 then return "" end
    return T.Fmt("%.1f%%", part * 100 / whole)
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

-- A coffer's saved key starts with "housebank_". By name.
local function Coffers(shared)
    local coffers = {}
    for key, cont in pairs(shared) do
        if key:sub(1, 10) == "housebank_" then coffers[#coffers + 1] = cont end
    end
    table.sort(coffers, function(a, b) return a.container < b.container end)
    return coffers
end

-- The page
local RIGHT, LEFT = TEXT_ALIGN_RIGHT, TEXT_ALIGN_LEFT

local FIND_ROWS = 150
I.findText = ""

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
    local list = FIL.Find(I.findText)
    local rows, total = {}, 0
    for _, e in ipairs(list) do total = total + e.qty end
    for i, e in ipairs(list) do
        if i > FIND_ROWS then break end
        rows[#rows + 1] = { cells = { e.name, e.kind, Num(e.qty), FIL.PlacesText(e, 8) }, colors = { [2] = T.SUB } }
    end
    local note = (#list > FIND_ROWS) and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_SHOWING_THE_FIRST_ADD_A_WORD), FIND_ROWS)
        or GetString(SI_FURYSINVENTORYLEDGER_CLEAR_THE_BOX_TO_GO_BACK)
    Section(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_MATCHES_ITEMS_FOR_2), Num(#list), Num(total), I.findText), note)
    if #rows == 0 then
        I.y = I.y + 10
        NewLabel(0, I.y, I.CONTENT_WIDTH, 24, GetString(SI_FURYSINVENTORYLEDGER_NOTHING_YOU_OWN_MATCHES_IT_SEARCHES), T.FONT_BODY, T.SUB)
        I.y = I.y + 30
        NewLabel(0, I.y, I.CONTENT_WIDTH, 24, GetString(SI_FURYSINVENTORYLEDGER_CLEAR_THE_BOX_TO_SEE_WHAT), T.FONT_BODY, T.MUTED)
        I.y = I.y + 24
    else
        Table({
            { GetString(SI_LIBFURY_W_ITEM), 280, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_TYPE_OR_SET), 190, LEFT },
                { GetString(SI_LIBFURY_W_COUNT), 80, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_WHERE), 370, LEFT },
        }, rows)
    end
    I.y = I.y + 24
    NewRect(0, I.y, I.CONTENT_WIDTH, 1, ZO_ColorDef:New(0, 0, 0, 0))
end

-- Gold over the saved days as a row of bars, oldest on the left.
local function GoldChart(history, goldName)
    local days = {}
    for day, snap in pairs(history) do
        if snap.cur and snap.cur[goldName] then days[#days + 1] = day end
    end
    table.sort(days)
    Section(GetString(SI_FURYSINVENTORYLEDGER_GOLD_OVER_TIME), (#days > 1)
        and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_SAVED_DAYS_TO), #days, days[1], days[#days]) or nil)
    if #days < 2 then
        NewLabel(0, I.y, I.CONTENT_WIDTH, ROW_H, GetString(SI_FURYSINVENTORYLEDGER_THE_CHART_STARTS_ON_YOUR_SECOND), T.FONT_BODY, T.SUB)
        I.y = I.y + ROW_H
        return
    end
    local low, high = math.huge, 0
    for _, day in ipairs(days) do
        local g = history[day].cur[goldName]
        if g < low then low = g end
        if g > high then high = g end
    end
    local CHART_H, LABEL_W = 90, 150
    local plotW = I.CONTENT_WIDTH - LABEL_W
    local barW = math.min(40, math.floor(plotW / #days))
    local span = high - low
    NewLabel(0, I.y, LABEL_W - 10, 20, Gold(high), LibFury.FONT_16, T.GOLD, RIGHT)
    NewLabel(0, I.y + CHART_H - 20, LABEL_W - 10, 20, Gold(low), LibFury.FONT_16, T.GOLD, RIGHT)
    NewRect(LABEL_W, I.y + CHART_H, plotW, 1, T.EDGE)
    for i, day in ipairs(days) do
        local g = history[day].cur[goldName]
        -- the lowest day still gets a short bar, so every saved day is visible
        local h = 8 + ((span > 0) and math.floor((g - low) * (CHART_H - 8) / span) or 0)
        NewRect(LABEL_W + (i - 1) * barW, I.y + CHART_H - h, math.max(barW - 2, 1), h, (day == Day(0)) and T.GOLD
            or (T.ESO and T.MUTED or T.VIOLET))   -- the ESO theme's accent is white; its bars are the game's grey-tan
    end
    I.y = I.y + CHART_H + 6
    NewLabel(LABEL_W, I.y, plotW, 18, GetString(SI_FURYSINVENTORYLEDGER_EACH_BAR_IS_ONE_SAVED_DAY), LibFury.FONT_16, T.MUTED)
    I.y = I.y + 18
end

local function DrawTiles(r, yesterday, yDay, valueBase, vDay, marketBase, mDay, P, charInfo)
    -- Tiles
    -- Returns the "+12 since yesterday" text and the change itself (for its color).
    local function vsYesterday(now, field, curName, base, baseDay)
        base, baseDay = base or yesterday, baseDay or yDay
        if not base then return "" end
        local before = curName and base.cur and base.cur[curName] or (not curName and base[field])
        if not before then return "" end
        return zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_CHANGE_SINCE), Signed(now - before),
                SinceLabel(baseDay, Day(1), GetString(SI_FURYSINVENTORYLEDGER_YESTERDAY))),
            now - before
    end
    local itemsText, itemsDelta = vsYesterday(r.qty, "items")
    local goldText,  goldDelta  = vsYesterday(r.gold, nil, r.goldName)
    if LibFury:HidesGold() then goldText, goldDelta = "", nil end   -- Stealth mode
    local valueText, valueDelta = vsYesterday(r.value, "value", nil, valueBase, vDay)
    I.tileCount = r.marketOn and 7 or 6
    Tile(1, Num(r.qty),    GetString(SI_INVENTORY_MODE_ITEMS),           itemsText, itemsDelta)
    Tile(2, Num(r.unique), GetString(SI_FURYSINVENTORYLEDGER_DIFFERENT_ITEMS), "")
    Tile(3, Num(r.stacks), GetString(SI_FURYSINVENTORYLEDGER_STACKS),          "")
    Tile(4, Gold(r.gold),  r.goldName,        goldText, goldDelta, T.GOLD)
    Tile(5, Num(r.value),  GetString(SI_FURYSINVENTORYLEDGER_VENDOR_VALUE),    valueText, valueDelta)
    -- Market value, with how old the prices are when they are out of date
    if r.marketOn then
        if r.reading then
            Tile(6, "...", GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE), GetString(SI_FURYSINVENTORYLEDGER_READING_PRICES), nil, nil,
                T.MUTED)
        elseif P.IsOld() then
            Tile(6, Num(r.market), GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE),
                zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_DAYS_OLD), P.AgeDays()), nil, nil, T.WARN)
        else
            local marketText, marketDelta = vsYesterday(r.market, "market", nil, marketBase, mDay)
            Tile(6, Num(r.market), GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE), marketText, marketDelta)
        end
    end
    Tile(I.tileCount, charInfo.count, GetString(SI_FURYSINVENTORYLEDGER_CHARACTERS_READ), charInfo.note)
    I.y = I.y + I.TILE_H
end

-- A line of the market note. One too long for the page gets a second line, so it is not cut short.
local measure
local function NoteLine(text, font, color)
    measure = measure or WINDOW_MANAGER:CreateControl("FurysInventoryLedgerSummaryMeasure", I.child, CT_LABEL)
    measure:SetHidden(true)
    measure:SetFont(T.Font(font))
    -- GetStringWidth answers in pixels, the page is in UI units
    local lines = measure:GetStringWidth(text) / GetUIGlobalScale() > I.CONTENT_WIDTH and 2 or 1
    NewLabel(0, I.y, I.CONTENT_WIDTH, 20 * lines, text, font, color)
    I.y = I.y + 20 * lines + 2
end

local function DrawMarketNote(r, P)
    -- Where the market value comes from, and what to know about it
    if P.On() then
        local small = LibFury.FONT_16
        I.y = I.y + 6
        if not r.marketOn then
            NewLabel(0, I.y, I.CONTENT_WIDTH, 20, P.NEED_TEXT, small, T.WARN)
            I.y = I.y + 22
        else
            local old = P.OldText()
            if old then
                NewLabel(0, I.y, I.CONTENT_WIDTH, 20, old, small, T.WARN)
                I.y = I.y + 22
            end
            NoteLine(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE_SOURCE_ONLY_UNBOUND), P.HowText()), small, T.MUTED)
            if r.noPrice > 0 and not r.reading then
                NoteLine(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_KINDS_OF_ITEM_HAVE_NO_PRICE), Num(r.noPrice)), small, T.WARN)
            end
        end
    end
end

local function DrawStillToRead(View, view, missingChars)
    -- Still to read: only drawn while something is missing, so a new player sees what to do next.
    local todo = {}
    if #missingChars > 0 then
        todo[#todo + 1] = { cells = { zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_CHARACTERS), #missingChars),
            string.format(GetString(SI_FURYSINVENTORYLEDGER_LOG_IN_ONCE_ON_EACH_NAMES), table.concat(missingChars, ", ")) } }
    end
    if view.own then View.OwnStillToRead(todo) end
    if #todo > 0 then
        Section(GetString(SI_FURYSINVENTORYLEDGER_STILL_TO_READ), GetString(SI_FURYSINVENTORYLEDGER_THIS_LIST_GETS_SHORTER_AS_YOU))
        Table({ { GetString(SI_FURYSINVENTORYLEDGER_WHAT), 220, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_HOW_TO_ADD_IT), 700, LEFT } },
            todo)
    end
end

local function DrawCurrencies(r, yesterday, yDay, lastWeek, wDay)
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
        -- In Stealth mode the whole gold row reads ••• (characters, bank, total, both changes)
        local secret = isGold and LibFury:HidesGold()
        local mask = LibFury.MASK_TEXT
        if secret then changeY, changeW = nil, nil end
        curRows[#curRows + 1] = {
            cells = {
                FIL.CurrencyIcon(c.name) .. c.name,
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
        { GetString(SI_INVENTORY_MODE_CURRENCY), 260, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_ON_CHARACTERS), 140, RIGHT },
            { GetString(SI_BAG2), 160, RIGHT },
        { GetString(SI_FURYSINVENTORYLEDGER_TOTAL), 140, RIGHT },
        { zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_VS_DAY), SinceLabel(yDay, Day(1), GetString(SI_FURYSINVENTORYLEDGER_YESTERDAY))),
                110, RIGHT },
            { zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_VS_DAY), SinceLabel(wDay, Day(7), GetString(SI_FURYSINVENTORYLEDGER_N7_DAYS))),
                110, RIGHT },
    }, curRows)
end

local function DrawPlaces(r, Cols, Cells)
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
end

local function DrawSpace(View, view)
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
    for _, key in ipairs(view.keys) do
        local shared, prefix = FIL.GetAllAccounts()[key].shared, View.Prefix(view, key)
        addSpace(prefix .. GetString(SI_BAG2), shared.bank)
        for _, cont in ipairs(Coffers(shared)) do addSpace(prefix .. cont.container, cont) end
        addSpace(prefix .. GetString(SI_FURYSINVENTORYLEDGER_FURNITURE_VAULT), shared.vault)
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_SPACE_LEFT), GetString(SI_FURYSINVENTORYLEDGER_COFFERS_AND_THE_FURNITURE_VAULT_UPDATE))
    if #spaceRows == 0 then
        NewLabel(0, I.y, I.CONTENT_WIDTH, ROW_H, GetString(SI_FURYSINVENTORYLEDGER_FILLS_IN_THE_NEXT_TIME_EACH), T.FONT_BODY, T.SUB)
        I.y = I.y + ROW_H
    else
        Table({
            { GetString(SI_FURYSINVENTORYLEDGER_PLACE), 400, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_USED), 170, RIGHT },
                { GetString(SI_FURYSINVENTORYLEDGER_SLOTS), 170, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_FREE), 180, RIGHT },
        }, spaceRows)
    end
end

local function DrawTypes(r, Cols, Cells)
    -- By item type
    local typeRows = {}
    for _, e in ipairs(SortedValues(r.byType, ByQtyDesc)) do
        typeRows[#typeRows + 1] = { cells = Cells(e.name, e) }
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_BY_ITEM_TYPE), zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_TYPES), #typeRows))
    Table(Cols(GetString(SI_FURYSINVENTORYLEDGER_ITEM_TYPE)), typeRows)
end

local function DrawQualities(r, Cols, Cells)
    -- By quality
    local qualRows = {}
    for _, e in ipairs(SortedValues(r.byQuality, function(a, b) return a.order < b.order end)) do
        qualRows[#qualRows + 1] = { cells = Cells(e.name, e) }
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_BY_QUALITY))
    Table(Cols(GetString(SI_FURYSINVENTORYLEDGER_QUALITY_2)), qualRows)
end

local function DrawMostOwned(r)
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
        { GetString(SI_LIBFURY_W_ITEM), 300, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_TYPE_2), 190, LEFT },
            { GetString(SI_LIBFURY_W_COUNT), 110, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_KEPT_IN), 320, LEFT },
    }, itemRows)
end

local function DrawSplitStacks(view)
    -- Split stacks
    local SPLIT_ROWS = 25
    local split = FIL.SplitStacks(view)
    local splitRows = {}
    for i, e in ipairs(split) do
        if i > SPLIT_ROWS then break end
        splitRows[#splitRows + 1] = { cells = { e.name, Num(#e.places), Num(e.qty), FIL.PlacesText(e, 8) } }
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_SPLIT_STACKS), (#split > SPLIT_ROWS)
        and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_OF_MOST_PLACES_FIRST), SPLIT_ROWS, #split)
        or GetString(SI_FURYSINVENTORYLEDGER_THE_SAME_STACKABLE_ITEM_KEPT_IN))
    if #splitRows == 0 then
        NewLabel(0, I.y, I.CONTENT_WIDTH, ROW_H, GetString(SI_FURYSINVENTORYLEDGER_NOTHING_IS_SPLIT_ACROSS_PLACES_EVERY),
            T.FONT_BODY, T.SUB)
        I.y = I.y + ROW_H
    else
        Table({
            { GetString(SI_LIBFURY_W_ITEM), 280, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_PLACES), 80, RIGHT },
                { GetString(SI_FURYSINVENTORYLEDGER_TOTAL), 90, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_WHERE), 470, LEFT },
        }, splitRows)
    end
end

local function DrawSets(view)
    -- Gear by set
    local SET_ROWS = 25
    local sets = FIL.Sets(view)
    local setRows = {}
    for i, e in ipairs(sets) do
        if i > SET_ROWS then break end
        setRows[#setRows + 1] = { cells = { e.name, Num(e.qty), FIL.PlacesText(e, 8) } }
    end
    Section(GetString(SI_FURYSINVENTORYLEDGER_GEAR_BY_SET), (#sets > SET_ROWS)
        and zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_OF_SETS_TYPE_A_SET_NAME), SET_ROWS, #sets)
        or GetString(SI_FURYSINVENTORYLEDGER_TYPE_A_SET_NAME_IN_FIND))
    if #setRows == 0 then
        NewLabel(0, I.y, I.CONTENT_WIDTH, ROW_H, GetString(SI_FURYSINVENTORYLEDGER_NO_SET_PIECES_READ_YET), T.FONT_BODY, T.SUB)
        I.y = I.y + ROW_H
    else
        Table({
            { GetString(SI_FURYSINVENTORYLEDGER_SET_2), 300, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_PIECES), 90, RIGHT },
                { GetString(SI_FURYSINVENTORYLEDGER_WHO_HOLDS_THEM), 530, LEFT },
        }, setRows)
    end
end

local function DrawCharacters(View, view, r, missingChars)
    -- Characters
    -- Yours first, then the other accounts by name
    for _, c in ipairs(r.chars) do c.name = View.Prefix(view, c.acct) .. c.name end
    table.sort(r.chars, function(a, b)
        local ownA, ownB = a.acct == FIL.accountKey, b.acct == FIL.accountKey
        if ownA ~= ownB then return ownA end
        return a.name < b.name
    end)
    local charRows = {}
    for _, c in ipairs(r.chars) do
        if c.gone then
            -- Still counted in the totals until the player drops it.
            charRows[#charRows + 1] = { dim = true,
                cells = { c.name, Num(c.carried), "", Num(c.equipped), Gold(c.gold),
                    string.format(GetString(SI_FURYSINVENTORYLEDGER_DELETED_FLEDGER_FORGET_NAME), c.name) } }
        else
            charRows[#charRows + 1] = {
                cells  = { c.name, Num(c.carried), FreeText(c.size, c.used), Num(c.equipped), Gold(c.gold), FIL.ShowTime(c.updated) },
                colors = { [3] = FreeColor(c.size, c.used), [5] = T.GOLD, [6] = T.SUB },
            }
        end
    end
    for _, name in ipairs(missingChars) do
        charRows[#charRows + 1] = { dim = true,
            cells = { name, "", "", "", "", GetString(SI_FURYSINVENTORYLEDGER_NOT_READ_YET_LOG_IN_ONCE) } }
    end
    Section(GetString(SI_LIBFURY_W_CHARACTERS))
    Table({
        { GetString(SI_CURRENCYLOCATION0), 230, LEFT }, { GetString(SI_FURYSINVENTORYLEDGER_CARRIED), 90, RIGHT },
            { GetString(SI_FURYSINVENTORYLEDGER_BAG_SPACE), 150, RIGHT }, { GetString(SI_CHARACTER_EQUIP_TITLE), 90, RIGHT },
        { r.goldName, 140, RIGHT }, { GetString(SI_FURYSINVENTORYLEDGER_LAST_READ), 220, RIGHT },
    }, charRows)

    I.y = I.y + 20
end

local function Draw()
    FIL.FlushPending()
    local View = FIL.SummaryView
    local view = View.Now()
    local r = FIL.SummaryAggregate(view.keys)
    FIL.RecordSnapshot(r)
    -- Prices still to look up are looked up in steps; then the page is drawn again
    if r.reading then
        FIL.Price.Warm("summary", function()
            if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then FIL.RefreshSummary() end
        end)
    end

    local history = View.History(view, r.per)
    local yesterday, yDay = Baseline(history, Day(1))
    local lastWeek, wDay  = Baseline(history, Day(7))
    -- The vendor value is only saved on days the Summary is opened, so its change is counted from the
    -- last such day (the tile names the day when it is not yesterday).
    local valueBase, vDay = Baseline(history, Day(1), "value")
    local marketBase, mDay = Baseline(history, Day(1), "market")
    local P = FIL.Price

    local charInfo = View.Characters(view, r.chars)
    local missingChars = charInfo.missing
    View.ShowDrop(view)
    FurysInventoryLedgerSummary:GetNamedChild("Sub"):SetText(View.HeadText(view, charInfo))

    ResetCanvas()

    if I.findText ~= "" then
        DrawFind()
        return
    end
    DrawTiles(r, yesterday, yDay, valueBase, vDay, marketBase, mDay, P, charInfo)
    DrawMarketNote(r, P)
    DrawStillToRead(View, view, missingChars)
    DrawCurrencies(r, yesterday, yDay, lastWeek, wDay)

    GoldChart(history, r.goldName)

    -- The Market value column, when it is on
    local function MarketCell(e)
        if r.reading then return "..." end
        return Num(e.market)
    end
    local function Cols(first)
        if r.marketOn then
            return {
                { first, 250, LEFT }, { GetString(SI_INVENTORY_MODE_ITEMS), 120, RIGHT },
                    { GetString(SI_FURYSINVENTORYLEDGER_STACKS), 110, RIGHT },
                { GetString(SI_FURYSINVENTORYLEDGER_VENDOR_VALUE), 150, RIGHT },
                    { GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE), 160, RIGHT },
                    { GetString(SI_FURYSINVENTORYLEDGER_SHARE_OF_ITEMS), 130, RIGHT },
            }
        end
        return {
            { first, 300, LEFT }, { GetString(SI_INVENTORY_MODE_ITEMS), 150, RIGHT },
                { GetString(SI_FURYSINVENTORYLEDGER_STACKS), 150, RIGHT },
            { GetString(SI_FURYSINVENTORYLEDGER_VENDOR_VALUE), 170, RIGHT },
                { GetString(SI_FURYSINVENTORYLEDGER_SHARE_OF_ITEMS), 150, RIGHT },
        }
    end
    local function Cells(name, e)
        if r.marketOn then
            return { name, Num(e.qty), Num(e.stacks), Num(e.value), MarketCell(e), Pct(e.qty, r.qty) }
        end
        return { name, Num(e.qty), Num(e.stacks), Num(e.value), Pct(e.qty, r.qty) }
    end
    DrawPlaces(r, Cols, Cells)
    DrawSpace(View, view)
    DrawTypes(r, Cols, Cells)
    DrawQualities(r, Cols, Cells)
    DrawMostOwned(r)
    DrawSplitStacks(view)
    DrawSets(view)
    DrawCharacters(View, view, r, missingChars)
    -- two lines high: the note takes a second line in the languages where it is long
    NewLabel(0, I.y, I.CONTENT_WIDTH, 40,
        GetString(SI_FURYSINVENTORYLEDGER_OTHER_CHARACTERS_SHOW_WHAT_THEY_HELD),
        LibFury.FONT_16, T.MUTED)
    I.y = I.y + 44
    NewRect(0, I.y, I.CONTENT_WIDTH, 1, ZO_ColorDef:New(0, 0, 0, 0))   -- sets the scroll extent
end

I.Draw = Draw
