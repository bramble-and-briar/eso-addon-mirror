-- The inventory window: the rows on screen, filtered and sorted. See Browser.lua.

local FIL = FurysInventoryLedger
local I = FIL.browserInner
local TYPES, Picked, PickedNames, QUALITY_ID = I.TYPES, I.Picked, I.PickedNames, I.QUALITY_ID

local list

local ROW_HEIGHT = 46
local WHERE_MAX  = 4         -- places named on a row's second line before "+N more"

-- The list
local function WhereText(places)
    local parts = {}
    for i, p in ipairs(places) do
        if i > WHERE_MAX then
            parts[#parts + 1] = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_MORE), #places - WHERE_MAX)
            break
        end
        parts[#parts + 1] = p.label .. " " .. LibFury.Num(p.qty)
    end
    return table.concat(parts, ",  ")
end

local function SetupRow(row, data)
    local info = data.entry.info
    row:GetNamedChild("Icon"):SetTexture(info.icon or "")
    local name = row:GetNamedChild("Name")
    name:SetText(info.name)
    name:SetColor(GetItemQualityColor(info.quality or ITEM_DISPLAY_QUALITY_NORMAL):UnpackRGBA())
    -- The "where" text is made the first time a row is on screen, not for every item at open
    if not data.where then data.where = WhereText(data.places) end
    row:GetNamedChild("Where"):SetText(data.where)
    row:GetNamedChild("Count"):SetText(LibFury.Num(data.qty))
    -- Market value (blank when none of them can be sold: bound, stolen or a guild bank's)
    local worth = row:GetNamedChild("Worth")
    local T = FIL.Theme
    if data.worth == nil then
        worth:SetText(data.sell > 0 and "..." or "")
        worth:SetColor(T.MUTED:UnpackRGBA())
    elseif data.worth == false then
        worth:SetText(GetString(SI_FURYSINVENTORYLEDGER_NO_PRICE))
        worth:SetColor(T.WARN:UnpackRGBA())
    else
        worth:SetText(LibFury.Num(data.worth))
        worth:SetColor(T.TEXT:UnpackRGBA())
    end
    row.data = data
end

-- The Worth column and line (Inventory Toolset settings > Market value)
local rowControls = {}    -- the rows on screen, top to bottom (declared above LayOutWorth, which uses it)
local worthLaidOut = false   -- the rows and headings are placed for the Worth column

local function WorthWanted()
    local P = FIL.Price
    return P.On() and P.Source() ~= nil and not FIL.GetSettings().marketNoColumn
end

-- Places a row's labels with or without the Worth column.
local function LayOutRow(row, on)
    local count, worth = row:GetNamedChild("Count"), row:GetNamedChild("Worth")
    local name, where = row:GetNamedChild("Name"), row:GetNamedChild("Where")
    local right = on and -194 or -84
    count:ClearAnchors()
    count:SetAnchor(RIGHT, row, RIGHT, on and -116 or -8, 0)
    worth:SetHidden(not on)
    name:ClearAnchors()
    name:SetAnchor(TOPLEFT, row, TOPLEFT, 48, 2)
    name:SetAnchor(TOPRIGHT, row, TOPRIGHT, right, 2)
    where:ClearAnchors()
    where:SetAnchor(TOPLEFT, row, TOPLEFT, 48, 25)
    where:SetAnchor(TOPRIGHT, row, TOPRIGHT, right, 25)
end

local function LayOutWorth(on)
    if worthLaidOut == on then return end
    worthLaidOut = on
    for _, row in ipairs(rowControls) do LayOutRow(row, on) end
    local countB = I.win:GetNamedChild("SortCount")
    countB:ClearAnchors()
    countB:SetAnchor(TOPRIGHT, I.win, TOPRIGHT, on and -138 or -30, 252)
    countB:SetWidth(on and 100 or 140)
    I.win:GetNamedChild("SortWorth"):SetHidden(not on)
    I.win:GetNamedChild("Worth"):SetHidden(not on)
    list:ClearAnchors()
    list:SetAnchor(TOPLEFT, I.win, TOPLEFT, 12, 280)
    list:SetAnchor(BOTTOMRIGHT, I.win, BOTTOMRIGHT, -12, on and -80 or -38)
    if not on and I.sortKey == "worth" then I.sortKey, I.sortUp = "name", true end
end

function FIL.BrowserWorthTip(label)
    local P = FIL.Price
    FIL.Theme.ShowTip(label, { title = GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE),
        text = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_PRICE_SOURCE_ONLY_ITEMS_NOT_BOUND), P.HowText()) })
end

-- The list no longer uses the game's scroll list.
local BAR_W = 16
local WHEEL_ROWS = 3
I.shown = {}          -- the items to show, filtered and sorted
local topIndex = 0        -- how many items are scrolled away above the first row
local bar                 -- the scroll bar
local settingBar = false  -- true while this file moves the scroll bar itself
-- I.hovered: the row under the mouse
local painting = false

local function RowsThatFit()
    return zo_max(1, zo_floor(list:GetHeight() / ROW_HEIGHT))
end

local function PaintRows()
    if painting or not list then return end
    painting = true
    local hoveredData = I.hovered and I.hovered.data
    local fit = RowsThatFit()
    for i = #rowControls + 1, fit do
        local row = WINDOW_MANAGER:CreateControlFromVirtual(list:GetName() .. "Row" .. i, list, "FurysInventoryLedgerBrowserRow")
        FIL.ThemeRow(row, "FurysInventoryLedgerBrowserRow")
        row:SetAnchor(TOPLEFT, list, TOPLEFT, 0, (i - 1) * ROW_HEIGHT)
        row:SetAnchor(TOPRIGHT, list, TOPRIGHT, -BAR_W, (i - 1) * ROW_HEIGHT)
        row.highlight = WINDOW_MANAGER:CreateControlFromVirtual(row:GetName() .. "Highlight", row, "ZO_ThinListHighlight")
        rowControls[i] = row
        if worthLaidOut then LayOutRow(row, true) end
    end
    local maxTop = zo_max(0, #I.shown - fit)
    topIndex = zo_clamp(topIndex, 0, maxTop)
    for i, row in ipairs(rowControls) do
        local data = (i <= fit) and I.shown[topIndex + i] or nil
        row.data = data
        row:SetHidden(data == nil)
        if data then SetupRow(row, data) end
    end
    settingBar = true
    bar:SetHidden(maxTop == 0)
    bar:SetMinMax(0, zo_max(1, maxTop))
    bar:SetValue(topIndex)
    settingBar = false
    painting = false
    -- the row under the mouse may show another item now
    if I.hovered and I.hovered.data ~= hoveredData then
        local row = I.hovered
        FIL.BrowserRowExit(row)
        if not row:IsHidden() then FIL.BrowserRowEnter(row) end
    end
end

local function ScrollTo(index)
    local was = topIndex
    topIndex = zo_round(index)
    PaintRows()
    return topIndex ~= was
end

function FIL.BrowserWheel(delta)
    if delta ~= 0 then ScrollTo(topIndex - (delta > 0 and WHEEL_ROWS or -WHEEL_ROWS)) end
end

local function MakeList()
    list = I.win:GetNamedChild("List")
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", function(_, delta) FIL.BrowserWheel(delta) end)
    bar = WINDOW_MANAGER:CreateControl(list:GetName() .. "Bar", list, CT_SLIDER)
    bar:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, 0)
    bar:SetAnchor(BOTTOMRIGHT, list, BOTTOMRIGHT, 0, 0)
    bar:SetWidth(BAR_W)
    bar:SetMouseEnabled(true)
    bar:SetOrientation(ORIENTATION_VERTICAL)
    bar:SetThumbTexture("EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds", nil, BAR_W, 32)
    bar:SetValueStep(1)
    bar:SetMinMax(0, 1)
    bar:SetHandler("OnValueChanged", function(_, value)
        if not settingBar then ScrollTo(value) end
    end)
    bar:SetHandler("OnMouseWheel", function(_, delta) FIL.BrowserWheel(delta) end)
    -- the window was resized, or sits beside a game window of another height
    list:SetHandler("OnRectHeightChanged", function() PaintRows() end)
end

local function Matches(entry, f)
    local info = entry.info
    if f.types and not f.types[info.cat] then return false end
    if f.slot and not f.slot[info.equip] then return false end
    if f.weight and not f.weight[info.armor] then return false end
    if f.quality and not f.quality[info.quality + QUALITY_ID] then return false end
    if f.trait and not (info.traitName and f.trait[info.traitName]) then return false end
    if f.find then
        local inSet = info.lowSet ~= "" and info.lowSet:find(f.find, 1, true)
        if f.setOnly then
            if not inSet then return false end
        elseif not (inSet or info.lowName:find(f.find, 1, true)) then
            return false
        end
    end
    return true
end

local function CurrentFilters()
    local f = {}
    if next(I.pickedTypes) then f.types = I.pickedTypes end
    f.account = Picked("Account")
    f.place = Picked("Place")
    f.slot = Picked("Slot")
    f.weight = Picked("Weight")
    f.quality = Picked("Quality")
    f.trait = Picked("Trait")
    local text = zo_strtrim(I.win:GetNamedChild("FindBg"):GetNamedChild("Edit"):GetText() or "")
    if text ~= "" then f.find = zo_strlower(text) end
    f.setOnly = ZO_CheckButton_IsChecked(I.win:GetNamedChild("SetOnly"))
    return f
end

-- "Showing: Armor + Jewelry · Head, Shoulders · Heavy · Legendary (gold)"
local function ShowingText(f)
    local parts = {}
    if f.types then
        local names = {}
        for _, cat in ipairs(TYPES) do
            if f.types[cat] then names[#names + 1] = GetString("SI_ITEMTYPEDISPLAYCATEGORY", cat) end
        end
        parts[#parts + 1] = table.concat(names, " + ")
    end
    for _, name in ipairs({ "Account", "Place", "Slot", "Weight", "Quality", "Trait" }) do
        local names = PickedNames(name)
        if #names > 0 then parts[#parts + 1] = table.concat(names, ", ") end
    end
    if f.find then
        parts[#parts + 1] = f.setOnly and string.format(GetString(SI_FURYSINVENTORYLEDGER_SET_NAMED), f.find) or ("\"" .. f.find .. "\"")
    end
    if #parts == 0 then return GetString(SI_FURYSINVENTORYLEDGER_SHOWING_EVERYTHING_YOU_OWN) end
    return string.format(GetString(SI_FURYSINVENTORYLEDGER_SHOWING_FILTERS), table.concat(parts, " \194\183 "))
end

-- Rows i to j share a name: the one with the most comes first.
local function MostFirstInRun(rows, i, j)
    local run = {}
    for k = i, j do run[#run + 1] = rows[k] end
    table.sort(run, function(a, b) return a.qty > b.qty end)
    for k = i, j do rows[k] = run[k - i + 1] end
end

local function SortRows(rows)
    local up = I.sortUp
    if I.sortKey == "worth" then
        -- Most first; no price and nothing to sell at the end
        local function W(row) return row.worth or -1 end
        table.sort(rows, function(a, b)
            local x, y = W(a), W(b)
            if x ~= y then
                if up then return x > y end
                return x < y
            end
            return a.entry.info.lowName < b.entry.info.lowName
        end)
    elseif I.sortKey == "count" then
        table.sort(rows, function(a, b)
            if a.qty ~= b.qty then
                if up then return a.qty > b.qty end
                return a.qty < b.qty
            end
            return a.entry.info.lowName < b.entry.info.lowName
        end)
    else
        -- The rows arrive in name order already (FinishBuild), so by name only turns them around for Z
        -- to A and puts rows with the same name most first.
        local n = #rows
        if not up then
            for i = 1, math.floor(n / 2) do rows[i], rows[n + 1 - i] = rows[n + 1 - i], rows[i] end
        end
        local i = 1
        while i < n do
            local j = i
            local low = rows[i].entry.info.lowName
            while j < n and rows[j + 1].entry.info.lowName == low do j = j + 1 end
            if j > i then MostFirstInRun(rows, i, j) end
            i = j + 1
        end
    end
end

local function PaintSortHeads()
    local T = FIL.Theme
    local nameB, countB = I.win:GetNamedChild("SortName"), I.win:GetNamedChild("SortCount")
    -- The arrow every Fury list uses (down = Z to A, or most first)
    nameB:SetText(T.HeadText(GetString(SI_ADDON_MANAGER_NAME), I.sortKey == "name", not I.sortUp))
    countB:SetText(T.HeadText(GetString(SI_LIBFURY_W_COUNT), I.sortKey == "count", I.sortUp))
    nameB:SetNormalFontColor((I.sortKey == "name" and T.VIOLET or T.BLUE):UnpackRGBA())
    countB:SetNormalFontColor((I.sortKey == "count" and T.VIOLET or T.BLUE):UnpackRGBA())
    nameB:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    countB:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    local worthB = I.win:GetNamedChild("SortWorth")
    worthB:SetText(T.HeadText(GetString(SI_FURYSINVENTORYLEDGER_WORTH), I.sortKey == "worth", I.sortUp))
    worthB:SetNormalFontColor((I.sortKey == "worth" and T.VIOLET or T.BLUE):UnpackRGBA())
    worthB:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
end

I.WorthWanted, I.LayOutWorth, I.PaintRows, I.MakeList, I.Matches = WorthWanted, LayOutWorth, PaintRows, MakeList, Matches
I.CurrentFilters, I.ShowingText, I.SortRows, I.PaintSortHeads = CurrentFilters, ShowingText, SortRows, PaintSortHeads
