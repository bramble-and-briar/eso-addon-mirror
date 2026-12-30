-- How wide each column of the board is.
local CT = FurysCharacterTracker
local Board = CT.Board
local T = CT.Theme
local Columns = {}
CT.Columns = Columns

local GAP = 6
local ROW_WIDTH = 1368   -- in the smallest window (1420 wide); RowWidth() is the width now
local FONT_ON_TILE = LibFury.FONT_18_PLAIN   -- no shadow on the light tile
local function RowWidth()
    return FurysCharacterTracker_Window:GetWidth() - 52
end
Columns.GAP, Columns.RowWidth = GAP, RowWidth

-- The columns share out the row's room by what they hold.
local function SpreadColumns(columns)
    local total = 0
    for _, column in ipairs(columns) do total = total + column.width end
    if total == 0 then return columns end
    local gaps = 12 + (#columns - 1) * GAP
    local over = total > ROW_WIDTH - gaps
    local extra = RowWidth() - ROW_WIDTH
    if not over and extra <= 0 then return columns end
    local room = RowWidth() - gaps
    local spread = {}
    for i, column in ipairs(columns) do
        local copy = {}
        for k, v in pairs(column) do copy[k] = v end
        if over then
            copy.width = zo_floor(column.width * room / total)
        else
            copy.width = column.width + zo_floor(extra * column.width / total)
        end
        spread[i] = copy
    end
    return spread
end

-- A tab may give a column its own width (view.widths = { [column key] = width }).
local function ViewWidths(columns, view)
    if not view.widths then return columns end
    local own = {}
    for i, column in ipairs(columns) do
        local width = view.widths[column.key]
        if width then
            local copy = {}
            for k, v in pairs(column) do copy[k] = v end
            copy.width = width
            own[i] = copy
        else
            own[i] = column
        end
    end
    return own
end

-- Headers, numbers and the bottom row before names: a column still narrower than must gets the missing room from
-- columns wider than keep (their longest texts end in "..." a little earlier).
local function MakeRoom(columns, must, keep)
    local missing, surplus = 0, 0
    for i, column in ipairs(columns) do
        missing = missing + zo_max(0, math.ceil(must[i] - column.width))
        surplus = surplus + zo_max(0, zo_floor(column.width - keep[i]))
    end
    if missing == 0 or surplus == 0 then return columns end
    local share = zo_min(1, surplus / missing)
    local taken = zo_min(1, missing / surplus)
    local out = {}
    for i, column in ipairs(columns) do
        local copy = ZO_ShallowTableCopy(column)
        if column.width < must[i] then
            copy.width = column.width + zo_floor(math.ceil(must[i] - column.width) * share)
        elseif column.width > keep[i] then
            copy.width = column.width - math.ceil(zo_floor(column.width - keep[i]) * taken)
        end
        out[i] = copy
    end
    return out
end

-- totals = the texts of the bottom row. sorted = the key of the column that shows the sort arrow, which needs
-- room for it.
local function FitColumns(columns, entries, totals, sorted)
    local measure = Columns.measure
    if not measure then
        measure = WINDOW_MANAGER:CreateControl("FurysCharacterTracker_WindowMeasure", FurysCharacterTracker_Window, CT_LABEL)
        measure:SetHidden(true)
        Columns.measure = measure
    end
    local function Width(font, text)
        measure:SetFont(CT.Theme.Font(font))
        text = tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        local icons = 0
        text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
        return measure:GetStringWidth(text) / GetUIGlobalScale() + icons
    end
    -- want = what the column is given if there is room: always its header with the sort arrow, and what its cells
    -- hold when they are numbers.
    -- must = its header, its numbers and its text in the bottom row.
    local need, used, grows, want, must = {}, 12, {}, {}, {}
    for i, column in ipairs(columns) do
        need[i] = Width(T.FONT_HEADER, Board.Title(column)) + (column.key == sorted and 32 or 12)
        if totals[i] ~= "" then need[i] = math.max(need[i], Width(LibFury.FONT_18_THICK, totals[i]) + 14) end
        want[i], must[i] = need[i], need[i]
        grows[i] = true
        for n, e in ipairs(entries) do
            if n > 200 then break end
            local cell = Board.Cell(column, e)
            local font = cell.maxed and FONT_ON_TILE or LibFury.FONT_18
            local plain = tostring(cell.text or ""):gsub("|t[^|]*|t", ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
            if plain ~= "" and plain ~= "-" and (plain:find("%d") == nil or plain:find("%a%a") ~= nil) then
                grows[i] = false
            end
            local width = Width(font, cell.text) + 14
            if width > need[i] then need[i] = width end
        end
        if grows[i] then must[i] = need[i] end
        if grows[i] or column.fit or i == 1 then want[i] = need[i] end
        used = used + column.width + (i > 1 and GAP or 0)
    end
    local short, spare = 0, math.max(0, RowWidth() - used)
    for i, column in ipairs(columns) do
        if want[i] > column.width then short = short + want[i] - column.width
        elseif need[i] <= column.width then spare = spare + column.width - need[i] end
    end
    if short == 0 then return columns end
    if spare == 0 then return MakeRoom(MakeRoom(columns, must, want), must, must) end
    local free = math.max(0, RowWidth() - used)
    local borrow = math.max(0, math.min(short, spare) - free)
    local lend = spare - free
    local fitted = {}
    for i, column in ipairs(columns) do
        local copy = {}
        for k, v in pairs(column) do copy[k] = v end
        if want[i] > column.width then
            copy.width = column.width + math.floor((want[i] - column.width) * math.min(short, spare) / short)
        elseif need[i] <= column.width and lend > 0 then
            copy.width = column.width - math.ceil((column.width - need[i]) * borrow / lend)
        end
        fitted[i] = copy
    end
    return MakeRoom(MakeRoom(fitted, must, want), must, must)
end

function Columns.Fit(columns, view, entries, totals, sorted)
    return FitColumns(SpreadColumns(ViewWidths(columns, view)), entries, totals, sorted)
end
