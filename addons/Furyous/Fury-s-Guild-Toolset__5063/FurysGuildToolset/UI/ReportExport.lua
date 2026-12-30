-- The report window: searching the rows, and the Export / copy window. See ReportWindow.lua.

local GT = FurysGuildToolset
local List = LibFury.ListWindow
local Report = GT.Report
local I = Report.inner
local EXPORT_PART_CHARS, Resolve = I.EXPORT_PART_CHARS, I.Resolve

-- The copy window's hint for exports; Copy for Discord sets its own (Report.exportHint).
local EXPORT_HINT = GetString(SI_FURYSGUILDTOOLSET_ONE_LINE_PER_ROW_THE_MARKS)

-- Export
-- The game's edit boxes hold a limited amount of text, so big exports are split into
-- parts on line boundaries. Each part keeps the header line so it pastes on its own.

-- Removes color codes and icons and turns item/guild links into their plain names. Icons (|t...|t) are
-- taken out too; the copy box showed their raw codes.
local function PlainText(text)
    text = tostring(text or "")
    text = text:gsub("|H[^|]*|h(.-)|h", "%1")
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t[^|]*|t", "")
    text = text:gsub("[\r\n\t]+", " ")
    return zo_strtrim(text)
end

-- One row's cells as tab-separated columns (shown with " | " in the box, copied with tabs). A cell
-- that held only an icon is left out, so no empty column is made for it.
local function PlainCells(cells)
    local out = {}
    for _, cell in ipairs(cells) do
        local text = PlainText(cell)
        if text ~= "" or tostring(cell) == "" then out[#out + 1] = text end
    end
    return table.concat(out, "\t")
end

-- For tabs with searchable = "rows", keeps the rows whose text or cells hold what was typed. Headings
-- drop out while searching.
function Report.SearchRows(rows, text)
    return GT.Theme.SearchRows(rows, text)   -- LibFury does the search
end

-- Exactly what the current tab shows: its name, the summary line, then one line per row.
function Report:GetVisibleLines(tab)
    local lines = { PlainText(Resolve(tab.title)) .. " - " .. os.date("%Y-%m-%d %H:%M") }
    -- A tab can leave its click hint out of the copy (History's "to review" line).
    local getSummary = tab.GetExportSummary or tab.GetSummary
    local summary = getSummary and PlainText(getSummary()) or ""
    if summary ~= "" then lines[#lines + 1] = summary end
    local rows = tab.GetRows() or {}
    if #rows == 0 then lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_REVIEW) end
    for _, row in ipairs(rows) do lines[#lines + 1] = row.text and PlainText(row.text) or PlainCells(row.cells or {}) end
    return lines
end

-- Tabs with GetExportLines export tab-separated columns (they list the same rows the tab shows);
-- the rest export the visible row text.
function Report:GetExportLines(tab)
    -- While Stealth mode hides gold, Export / copy gives what the tab shows (gold as •••), not the
    -- tab's own export with the plain numbers
    if tab.GetExportLines and not LibFury:HidesGold() then return tab.GetExportLines() end
    return self:GetVisibleLines(tab)
end

-- Shows lines whose columns are split by tabs; they are copied with the tabs, so a spreadsheet splits them.
function Report:ShowExport(tabLines)
    local parts, copyParts = List.ExportParts(tabLines, EXPORT_PART_CHARS)
    self.exportParts = parts
    -- Kept with the parts they belong to: other copy windows set exportParts alone.
    self.exportCopy = { parts = parts, copy = copyParts }
    self.exportIndex = 1
    self.exportTitle = nil
    self.exportTitles = nil
    self.exportHint = nil
    GT.Util.ShowOnTop(FurysGuildToolset_Export)
    self:ShowExportPart(0)
end

-- A copy window for text made elsewhere (the Bank report), already cut into parts. Each part is shown
-- with " | " where its text has tabs, and copied with the tabs.
function Report:ShowTextParts(copyParts, title, hint)
    local parts = {}
    for i, text in ipairs(copyParts) do parts[i] = List.ShownLine(text) end
    self.exportParts = parts
    self.exportCopy = { parts = parts, copy = copyParts }
    self.exportIndex = 1
    self.exportTitle = title
    self.exportTitles = nil
    self.exportHint = hint
    GT.Util.ShowOnTop(FurysGuildToolset_Export)
    self:ShowExportPart(0)
end

function Report:ShowExportPart(delta)
    local parts = self.exportParts or { "" }
    self.exportIndex = zo_clamp((self.exportIndex or 1) + delta, 1, #parts)
    FurysGuildToolset_ExportTextBox:SetText(GT.Theme.Scrub(parts[self.exportIndex]))
    -- A title per part when exportTitles is set (the Events sheet examples).
    FurysGuildToolset_ExportTitle:SetText(self.exportTitles and self.exportTitles[self.exportIndex] or self.exportTitle
        or GetString(SI_FURYSGUILDTOOLSET_EXPORT))
    FurysGuildToolset_ExportHint:SetText(self.exportHint or EXPORT_HINT)
    FurysGuildToolset_ExportPart:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_PART_OF), self.exportIndex, #parts))
    FurysGuildToolset_ExportPrev:SetHidden(#parts <= 1)
    FurysGuildToolset_ExportNext:SetHidden(#parts <= 1)
    FurysGuildToolset_ExportPart:SetHidden(#parts <= 1)
end

-- Addons can't write to the clipboard, so select the text and let the player press Ctrl+C.
function Report:CopyExport()
    local box = FurysGuildToolset_ExportTextBox
    local index = self.exportIndex or 1
    local kept = self.exportCopy
    if kept and kept.parts == self.exportParts and kept.copy[index] then
        self.copyBox = self.copyBox or GT.Theme.CopySource("FurysGuildToolset_ExportCopyBox", FurysGuildToolset_Export,
            FurysGuildToolset_ExportTextBox, EXPORT_PART_CHARS + 2000)
        box = self.copyBox
        box:SetText(GT.Theme.Scrub(kept.copy[index]))
    end
    box:TakeFocus()
    box:SelectAll()
    GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_PART_IS_SELECTED_PRESS_CTRL_C), self.exportIndex or 1)
end

function Report:HideExport()
    SCENE_MANAGER:HideTopLevel(FurysGuildToolset_Export)
end
