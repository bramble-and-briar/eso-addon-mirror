-- The Summary window: the labels and boxes it draws with, and its tables and tiles. See Summary.lua.

local FIL = FurysInventoryLedger
local T = FIL.Theme
local I = FIL.summaryInner
local ROW_H, ChangeColor = I.ROW_H, I.ChangeColor

local BASE_WIDTH = 920      -- the page in the smallest window (980 wide)
-- Drawing: a pool of labels and textures inside the scroll child
-- I.child
local labels, textures = {}, {}
local usedLabels, usedTextures = 0, 0
I.y = 0

function FIL.ShowCutText(label)
    if not label:WasTruncated() then return end
    FIL.Theme.ShowTip(label, label:GetText())
end

function FIL.HideCutText()
    FIL.Theme.HideTip()
end

local function ResetCanvas()
    I.CONTENT_WIDTH = zo_max(BASE_WIDTH, zo_floor(FurysInventoryLedgerSummary:GetWidth()) - 60)
    -- A place can be counted before its control is made (see "in chunks" below)
    for i = 1, zo_min(usedLabels, #labels) do labels[i]:SetHidden(true) end
    for i = 1, zo_min(usedTextures, #textures) do textures[i]:SetHidden(true) end
    usedLabels, usedTextures, I.y = 0, 0, 0
    FIL.SummaryNewDraw()
end

-- The labels and fills are made by these two, either while drawing or ahead of time (WarmSummary
-- below). Making about 900 of them in one go was most of the freeze the first time the Summary opened.
local function MakeLabel(i)
    -- Summary.xml's template: centered, cut short with "...", full text on hover, hidden
    local l = WINDOW_MANAGER:CreateControlFromVirtual("FurysInventoryLedgerSummaryLabel" .. i, I.child,
        "FurysInventoryLedgerSummaryCell")
    labels[i] = l
    return l
end

local function MakeRect(i)
    local t = WINDOW_MANAGER:CreateControl("FurysInventoryLedgerSummaryRect" .. i, I.child, CT_TEXTURE)
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetHidden(true)
    textures[i] = t
    return t
end

-- In chunks. On a character where the rows were not made ahead, drawing the Summary had to make about
-- a thousand controls in one frame (a freeze of a second or more). Now one drawing makes at most
-- MAKE_FIRST new controls.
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
    l:SetAnchor(TOPLEFT, I.child, TOPLEFT, x, top)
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
    t:SetAnchor(TOPLEFT, I.child, TOPLEFT, x, top)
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
    I.y = I.y + 18
    NewLabel(0, I.y, I.CONTENT_WIDTH, 30, title, T.FONT_SECTION, T.TEXT)
    if note then
        NewLabel(0, I.y, I.CONTENT_WIDTH, 30, note, LibFury.FONT_16, T.MUTED, TEXT_ALIGN_RIGHT)
    end
    I.y = I.y + 30
    NewRect(0, I.y, I.CONTENT_WIDTH, 2, T.VIOLET)
    I.y = I.y + 6
end

-- Text widths, measured with a hidden label, so number columns and tiles can make room for their
-- digits.
local measure
local function TextWidth(font, text)
    if not measure then
        measure = WINDOW_MANAGER:CreateControl("FurysInventoryLedgerSummaryMeasure", I.child, CT_LABEL)
        measure:SetHidden(true)
    end
    measure:SetFont(FIL.Theme.Font(font))
    text = tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local icons = 0
    text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
    -- GetStringWidth is in pixels, columns are in UI units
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
            local filled = cell and cell ~= "" and cell ~= "-"
            if filled and not LooksNumeric(cell) then grows[ci] = false end
            local width = filled and TextWidth(T.FONT_BODY, cell) + 14 or 0
            if width > need[ci] then need[ci] = width end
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
    -- In a wider window the extra room is shared out over the columns.
    local extra = I.CONTENT_WIDTH - BASE_WIDTH
    if extra > 0 then
        local total, spread = 0, {}
        for _, c in ipairs(cols) do total = total + c[2] end
        for i, c in ipairs(cols) do spread[i] = { c[1], c[2] + zo_floor(extra * c[2] / total), c[3] } end
        cols = spread
    end
    cols = FitCols(cols, rows)
    local x = 0
    for _, c in ipairs(cols) do
        NewLabel(x + 6, I.y, c[2] - 12, ROW_H, c[1], T.FONT_HEADER, T.BLUE, c[3])
        x = x + c[2]
    end
    I.y = I.y + ROW_H
    NewRect(0, I.y - 1, I.CONTENT_WIDTH, 1, T.EDGE)
    for i, row in ipairs(rows) do
        if i % 2 == 0 then NewRect(0, I.y, I.CONTENT_WIDTH, ROW_H, T.STRIPE) end
        x = 0
        for ci, c in ipairs(cols) do
            local color = row.dim and T.MUTED or (row.colors and row.colors[ci]) or T.TEXT
            NewLabel(x + 6, I.y, c[2] - 12, ROW_H, row.cells[ci], T.FONT_BODY, color, c[3])
            x = x + c[2]
        end
        I.y = I.y + ROW_H
    end
end

-- Seven tiles with Market value on; they get narrower to fit the page.
I.tileCount = 6
-- The change line may take two lines: "+1,070,585 since yesterday" is wider than a tile.
local TILE_H, CHANGE_H = 106, 40
local function Tile(index, value, caption, change, delta, valueColor, changeColor)
    local gap = 10
    local width = zo_min(145, zo_floor((I.CONTENT_WIDTH - (I.tileCount - 1) * gap) / I.tileCount))
    local x = (index - 1) * (width + gap)
    NewRect(x, I.y, width, TILE_H, T.STRIPE)
    NewRect(x, I.y, width, 2, T.VIOLET)
    -- A big number that is too wide for its tile steps down a size or two.
    local font = T.FONT_NUMBER
    if TextWidth(font, value) > width - 16 then font = LibFury.FONT_20_THICK end
    if TextWidth(font, value) > width - 16 then font = LibFury.FONT_17_THICK end
    NewLabel(x + 8, I.y + 8, width - 16, 34, value, font, valueColor or T.TEXT, TEXT_ALIGN_CENTER)
    NewLabel(x + 8, I.y + 42, width - 16, 20, caption, LibFury.FONT_16, T.SUB, TEXT_ALIGN_CENTER)
    NewLabel(x + 4, I.y + 62, width - 8, CHANGE_H, change or "", LibFury.FONT_16, changeColor or ChangeColor(delta), TEXT_ALIGN_CENTER)
end

I.labels, I.textures, I.ResetCanvas, I.MakeLabel, I.MakeRect = labels, textures, ResetCanvas, MakeLabel, MakeRect
I.NewLabel, I.NewRect, I.Section, I.Table, I.Tile = NewLabel, NewRect, Section, Table, Tile
I.TILE_H = TILE_H
