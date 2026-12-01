-- Guild Weekly Report - copy window for exports (bid history as CSV, guild message as Discord Markdown)
-- Addons cannot write files or reach other programs, so the text is shown in a window to copy (Ctrl+C)
-- and paste elsewhere. Long texts are split into pages.

local GWR = GuildWeeklyReport
local L = GWR.L
local LGWS = LibGuildWeekStats
local WM = WINDOW_MANAGER

local WINDOW_WIDTH = 760
local WINDOW_HEIGHT = 600
local PADDING = 16
-- characters per CSV page; edit boxes get slow and may cut text with very long contents
local MAX_PAGE_CHARS = 20000
-- Discord allows 2000 characters per message (without Nitro)
local DISCORD_MESSAGE_CHARS = 2000

local COLOR_MUTED = "|c999999"

local HEADER = {
    "guild", "bid_week_start", "trader_week_start", "type", "rank", "trader", "location",
    "amount", "bidder", "placed_at", "result", "trader_won_this_week",
}

local controls = {}
local state = { pages = {}, page = 1 }

--- Splits lines into pages of at most maxChars characters, each page starting with the header if given.
--- Lines are never split, so a page is only longer than maxChars if a single line is.
local function Paginate(lines, maxChars, header)
    local Length = ZoUTF8StringLength
    local pages = {}
    local current, length
    local function NewPage()
        current = { header }
        length = header and Length(header) or -1 -- -1: the first line needs no line break
    end
    NewPage()
    local base = #current
    for _, line in ipairs(lines) do
        local lineLength = Length(line) + 1
        if length + lineLength > maxChars and #current > base then
            pages[#pages + 1] = table.concat(current, "\n")
            NewPage()
        end
        current[#current + 1] = line
        length = length + lineLength
    end
    if #current > base then
        pages[#pages + 1] = table.concat(current, "\n")
    end
    return pages
end

---------------------------------------------------------------------------
-- CSV
---------------------------------------------------------------------------

local function GetDelimiter()
    return GWR.sv and GWR.sv.settings.csvDelimiter or L.DEFAULT_CSV_DELIMITER
end

local function Escape(value, delimiter)
    local text = tostring(value == nil and "" or value)
    if text:find(delimiter, 1, true) or text:find("[\"\r\n]") then
        text = "\"" .. text:gsub("\"", "\"\"") .. "\""
    end
    return text
end

local function CsvLine(fields, delimiter)
    local parts = {}
    for i = 1, #HEADER do
        parts[i] = Escape(fields[i], delimiter)
    end
    return table.concat(parts, delimiter)
end

local function IsoDate(timestamp)
    return timestamp and os.date("%Y-%m-%d", timestamp) or ""
end

local function IsoDateTime(timestamp)
    return timestamp and os.date("%Y-%m-%d %H:%M", timestamp) or ""
end

local function NpcName(kioskName)
    if not kioskName then return "" end
    return (LGWS:SplitKioskName(kioskName)) or kioskName
end

local function Location(kioskName)
    if not kioskName then return "" end
    local _, place = LGWS:SplitKioskName(kioskName)
    return LGWS:GetKioskLocation(kioskName) or place or ""
end

--- All recorded bids and direct hires of a guild as CSV lines (without header), oldest week first.
--- Amounts are plain numbers and dates are ISO formatted, so spreadsheets can read them in any language.
--- "result" uses the language independent bid status keys: won, lost, skipped, open, pending, unknown.
function GWR.BuildBidCsvLines(guildId)
    local delimiter = GetDelimiter()
    local guildName = GetGuildName(guildId)
    local analysis = LGWS:GetBidAnalysis(guildId)
    local lines = {}

    for w = #analysis.weeks, 1, -1 do
        local week = analysis.weeks[w]
        local wonTrader = NpcName(week.wonKiosk)
        for _, bid in ipairs(week.bids) do
            lines[#lines + 1] = CsvLine({
                guildName, IsoDate(week.startTime), IsoDate(week.endTime), "bid", bid.rank,
                NpcName(bid.kiosk), Location(bid.kiosk), bid.amount, bid.bidder,
                IsoDateTime(bid.time), bid.status, wonTrader,
            }, delimiter)
        end
        for _, purchase in ipairs(week.purchases) do
            lines[#lines + 1] = CsvLine({
                guildName, IsoDate(week.startTime), IsoDate(week.endTime), "direct_hire", "",
                NpcName(purchase.kiosk), Location(purchase.kiosk), purchase.amount, purchase.bidder,
                IsoDateTime(purchase.time), "", wonTrader,
            }, delimiter)
        end
    end
    return lines
end

---------------------------------------------------------------------------
-- Discord Markdown
---------------------------------------------------------------------------

-- removes ESO markup: colors, textures, links (keeps the link text)
local function StripEsoMarkup(text)
    text = text:gsub("|H.-|h(.-)|h", "%1")
    text = text:gsub("|t.-|t", "")
    text = text:gsub("|c%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    text = text:gsub("||", "|")
    return text
end

-- escapes characters that Discord reads as formatting (e.g. "_" in @account_names)
local function EscapeMarkdown(text)
    text = text:gsub("([\\*_~`])", "\\%1")
    text = text:gsub("||", "\\|\\|")
    return text
end

local MAX_LABEL_CHARS = 40

--- Converts a guild message to Discord Markdown lines:
--- "=== Title ===" becomes a heading, "Label: value" gets a bold label, "- item" stays a list item.
--- Only the structure of the lines is used, so it works for every language and custom template.
function GWR.ToDiscordMarkdown(text)
    local lines = {}
    text = StripEsoMarkup((text or ""):gsub("\r", ""))
    for line in (text .. "\n"):gmatch("(.-)\n") do
        local title = line:match("^%s*=+%s*(.-)%s*=+%s*$")
        local bullet = line:match("^%s*[-*]%s+(.+)$")
        local label, separator, value = line:match("^([^:]-)(%s*:)%s+(.+)$")
        if title and title ~= "" then
            line = "## " .. EscapeMarkdown(title)
        elseif bullet then
            line = "- " .. EscapeMarkdown(bullet)
        elseif label and label:find("%S") and ZoUTF8StringLength(label) <= MAX_LABEL_CHARS
            and not label:find("//", 1, true) then
            -- the separator keeps the French " :"
            line = "**" .. EscapeMarkdown(label) .. separator .. "** " .. EscapeMarkdown(value)
        else
            line = EscapeMarkdown(line)
        end
        lines[#lines + 1] = line
    end
    while #lines > 0 and not lines[#lines]:find("%S") do
        lines[#lines] = nil
    end
    return lines
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local function CreateLabel(name, parent, font, text)
    local label = WM:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or "ZoFontGame")
    label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    if text then label:SetText(text) end
    return label
end

local function CreateButton(name, parent, text, width, onClick)
    local button = WM:CreateControlFromVirtual(name, parent, "ZO_DefaultButton")
    button:SetDimensions(width or 150, 28)
    button:SetText(text)
    button:SetHandler("OnClicked", onClick)
    return button
end

local function ShowPage(page)
    state.page = zo_clamp(page, 1, #state.pages)
    controls.edit:SetText(state.pages[state.page] or "")
    controls.pageLabel:SetText(string.format(L.EXPORT_PAGE, state.page, #state.pages))
    controls.prevButton:SetEnabled(state.page > 1)
    controls.nextButton:SetEnabled(state.page < #state.pages)
end

local function SelectAll()
    controls.edit:TakeFocus()
    controls.edit:SelectAll()
end

local function CreateExportWindow()
    local window = WM:CreateTopLevelWindow("GuildWeeklyReportExportWindow")
    controls.window = window
    window:SetDimensions(WINDOW_WIDTH, WINDOW_HEIGHT)
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:SetHidden(true)

    local bg = WM:CreateControlFromVirtual("$(parent)BG", window, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(window)

    local title = CreateLabel("$(parent)Title", window, "ZoFontWinH2")
    title:SetAnchor(TOPLEFT, window, TOPLEFT, PADDING, 10)
    controls.title = title

    local close = WM:CreateControlFromVirtual("$(parent)Close", window, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, window, TOPRIGHT, -8, 8)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:HideTopLevel(window) end)

    local info = CreateLabel("$(parent)Info", window, "ZoFontGameSmall")
    info:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 6)
    info:SetWidth(WINDOW_WIDTH - 2 * PADDING)
    controls.info = info

    local editBackdrop = WM:CreateControlFromVirtual("$(parent)EditBG", window, "ZO_EditBackdrop")
    editBackdrop:SetAnchor(TOPLEFT, info, BOTTOMLEFT, 0, 8)
    editBackdrop:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -PADDING, -56)
    local edit = WM:CreateControlFromVirtual("$(parent)Edit", editBackdrop, "ZO_DefaultEditMultiLineForBackdrop")
    edit:SetMaxInputChars(MAX_PAGE_CHARS + 1000)
    controls.edit = edit

    local selectAll = CreateButton("$(parent)SelectAll", window, L.BUTTON_SELECT_ALL, 150, SelectAll)
    selectAll:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, PADDING, -PADDING)

    controls.prevButton = CreateButton("$(parent)Prev", window, "<", 40, function() ShowPage(state.page - 1) end)
    controls.prevButton:SetAnchor(LEFT, selectAll, RIGHT, 24, 0)

    local pageLabel = CreateLabel("$(parent)Page", window, "ZoFontGame")
    pageLabel:SetAnchor(LEFT, controls.prevButton, RIGHT, 8, 0)
    pageLabel:SetDimensions(140, 28)
    pageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    pageLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    controls.pageLabel = pageLabel

    controls.nextButton = CreateButton("$(parent)Next", window, ">", 40, function() ShowPage(state.page + 1) end)
    controls.nextButton:SetAnchor(LEFT, pageLabel, RIGHT, 8, 0)

    SCENE_MANAGER:RegisterTopLevel(window, false)
end

local function ShowCopyWindow(title, hint, pages)
    if not controls.window then CreateExportWindow() end
    state.pages = pages
    controls.title:SetText(title)
    controls.info:SetText(COLOR_MUTED .. hint .. "|r")
    if controls.window:IsHidden() then
        SCENE_MANAGER:ShowTopLevel(controls.window)
    end
    ShowPage(1)
    SelectAll()
end

--- Opens the copy window with the bid history of a guild as CSV.
function GWR.ShowBidExport(guildId)
    if not guildId then return end
    local lines = GWR.BuildBidCsvLines(guildId)
    if #lines == 0 then
        GWR.Print(L.EXPORT_NO_BIDS)
        return
    end
    local header = table.concat(HEADER, GetDelimiter())
    ShowCopyWindow(string.format(L.EXPORT_TITLE, GetGuildName(guildId)), L.EXPORT_HINT,
        Paginate(lines, MAX_PAGE_CHARS, header))
end

--- Opens the copy window with a guild message as Discord Markdown, one page per Discord message.
function GWR.ShowDiscordExport(guildId, text)
    if not guildId or not text or not text:find("%S") then return end
    local pages = Paginate(GWR.ToDiscordMarkdown(text), DISCORD_MESSAGE_CHARS)
    if #pages == 0 then return end
    local hint = L.DISCORD_HINT
    if #pages > 1 then hint = hint .. " " .. L.DISCORD_SPLIT end
    ShowCopyWindow(string.format(L.DISCORD_TITLE, GetGuildName(guildId)), hint, pages)
end
