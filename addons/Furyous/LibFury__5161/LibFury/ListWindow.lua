-- What a window with tabs and long lists needs, shared by the addons that have one: its tabs, its row cells and
-- row buttons, how wide a cell's text is, what a column header sorts by, and the text of Export / copy.

local L = LibFury

local List = {}
L.ListWindow = List

-- Tabs: a window table takes these over with zo_mixin(Window, LibFury.ListWindow.Tabs).
List.Tabs = {}

function List.Tabs:RegisterTab(def)
    table.insert(self.tabs, def)
end

function List.Tabs:GetTab(id)
    for _, tab in ipairs(self.tabs) do
        if tab.id == id then return tab end
    end
end

-- The room between the window's left and right margins.
function List.Tabs:ContentWidth()
    return self.control:GetWidth() - 40
end

function List.Tabs:Toggle()
    if self.control:IsHidden() then self:Show() else self:Hide() end
end

-- Every other row striped, the row that was right-clicked stays lit.
function List.Tabs:PaintRow(control, data)
    control:GetNamedChild("Stripe"):SetHidden(data.furyStripe ~= true)
    control:GetNamedChild("Selected"):SetHidden(data ~= self.selectedData)
end

-- The buttons along the bottom, hidden until a tab wants them. o = { name, parent, count, width, gap }
function List.FooterButtons(T, o)
    local buttons, previous = {}, nil
    for i = 1, o.count do
        local button = T.SkinButton(L.Make(o.name .. i, o.parent, "DefaultButton"))
        button:SetDimensions(o.width, 28)
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, o.gap, 0)
        else
            button:SetAnchor(LEFT, o.parent, LEFT, 0, 0)
        end
        button:SetHidden(true)
        buttons[i] = button
        previous = button
    end
    return buttons
end

-- Rows: a row's template has no cells and no buttons; each is made the first time a list needs it.
-- o = { cell = the cell's template, buttons = how many fit, width, height, gap, click = function(button) }
function List.Rows(T, o)
    local Rows = {}

    function Rows.Parts(row)
        if not row.furyCells then row.furyCells, row.furyButtons = {}, {} end
        return row.furyCells, row.furyButtons
    end

    function Rows.Cell(row, i)
        local cells = Rows.Parts(row)
        if not cells[i] then
            cells[i] = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Col" .. i, row, o.cell)
            cells[i]:SetFont(T.Font(L.FONT_18))
        end
        return cells[i]
    end

    -- Button i of a row; the last one sits at the row's right end.
    function Rows.Button(row, i)
        local _, buttons = Rows.Parts(row)
        if not buttons[i] then
            local button = T.Button("$(parent)Action" .. i, row, "", o.click)
            button:SetDimensions(o.width, o.height)
            button:SetAnchor(RIGHT, row, RIGHT, -4 - (o.buttons - i) * (o.width + o.gap), 0)
            buttons[i] = button
        end
        return buttons[i]
    end

    return Rows
end

-- A cell that reads as a number once icons and colors are left out: "2160", "1,234g", "3d 4h".
function List.LooksNumeric(text)
    local plain = tostring(text or ""):gsub("|t[^|]*|t", ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return plain:find("%d") ~= nil and plain:find("%a%a") == nil
end

-- How wide a cell's text is in the font of the label `measure`, its icons included.
function List.PlainWidth(measure, text)
    text = tostring(text or "")
    local icons = 0
    text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    -- GetStringWidth is in pixels, columns are in UI units
    return measure:GetStringWidth(text) / GetUIGlobalScale() + icons
end

-- What the header of column i does. A tab can sort its own columns (column.sort and tab.OnSort); every other
-- column with a title is sorted by the window (tab.furySort), if canSort says the rows allow it.
-- Answers: is the list sorted by it, downwards, can it be clicked, and the function for a click.
function List.HeaderSort(tab, column, i, canSort, refresh)
    local own = canSort and tab.furySort or nil   -- the window's own sort is on: it wins over the tab's
    local tabSorts = column.sort ~= nil and tab.OnSort ~= nil
    local windowSorts = canSort and not tabSorts and column.title ~= ""
    local sorted, down
    if own then
        sorted, down = own.index == i, own.desc
    else
        local key, descending = nil, false
        if tab.sortKey then key, descending = tab.sortKey() end
        sorted, down = column.sort ~= nil and column.sort == key, descending
    end
    local function Click()
        if tabSorts then
            tab.furySort = nil
            tab.OnSort(column.sort)
            refresh()
        elseif windowSorts then
            local now = tab.furySort
            tab.furySort = { index = i, desc = (now ~= nil and now.index == i) and not now.desc or false }
            refresh()
        end
    end
    return sorted, down, tabSorts or windowSorts, Click
end

-- Export / copy. Lines come in with tabs between the columns: they are copied that way, so a spreadsheet splits
-- them into columns, and shown with " | " instead, because the game's edit box drops tabs.
local SEP_SHOWN = " | "
local function ShownLine(line)
    return (tostring(line):gsub("\t", SEP_SHOWN))
end
List.ShownLine = ShownLine

-- The game's edit boxes hold a limited amount of text, so a long export is cut into parts of at most maxChars
-- between two lines. Each part starts with the first line, the header, so it can be pasted on its own.
-- Answers two lists of texts: the parts as shown and the parts as copied.
function List.ExportParts(lines, maxChars)
    local header, copyHeader = ShownLine(lines[1] or ""), lines[1] or ""
    local parts, copyParts = {}, {}
    local shown, copy, size = { header }, { copyHeader }, #header
    for i = 2, #lines do
        local line = ShownLine(lines[i])
        if size + #line + 1 > maxChars and #shown > 1 then
            parts[#parts + 1] = table.concat(shown, "\n")
            copyParts[#copyParts + 1] = table.concat(copy, "\n")
            shown, copy, size = { header }, { copyHeader }, #header
        end
        shown[#shown + 1] = line
        copy[#copy + 1] = lines[i]
        size = size + #line + 1
    end
    parts[#parts + 1] = table.concat(shown, "\n")
    copyParts[#copyParts + 1] = table.concat(copy, "\n")
    return parts, copyParts
end
