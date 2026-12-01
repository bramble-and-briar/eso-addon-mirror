-- Guild Weekly Report - "Trader Bids" window
-- Shows how much was bid on which traders and which bids were successful.

local GWR = GuildWeeklyReport
local L = GWR.L
local LGWS = LibGuildWeekStats
local WM = WINDOW_MANAGER

local WINDOW_WIDTH = 1060
local WINDOW_HEIGHT = 720
local PADDING = 16
local ROW_HEIGHT = 24
local GOLD_ICON = "|t14:14:EsoUI/Art/currency/currency_gold.dds|t"

local COLOR_HEADER = "|cc5a35a"
local COLOR_MUTED = "|c999999"

local VIEW_TRADERS = "traders"
local VIEW_WEEKS = "weeks"

local STATUS_TEXT = {}
local function SetupStatusTexts()
    if next(STATUS_TEXT) then return end
    STATUS_TEXT[LGWS.BID_STATUS_WON] = "|c66dd66" .. L.BID_STATUS_WON .. "|r"
    STATUS_TEXT[LGWS.BID_STATUS_LOST] = "|cff6666" .. L.BID_STATUS_LOST .. "|r"
    STATUS_TEXT[LGWS.BID_STATUS_NOT_EVALUATED] = "|c999999" .. L.BID_STATUS_SKIPPED .. "|r"
    STATUS_TEXT[LGWS.BID_STATUS_OPEN] = "|cffaa33" .. L.BID_STATUS_OPEN .. "|r"
    STATUS_TEXT[LGWS.BID_STATUS_PENDING] = "|cffaa33" .. L.BID_STATUS_PENDING .. "|r"
    STATUS_TEXT[LGWS.BID_STATUS_UNKNOWN] = "|c999999" .. L.BID_STATUS_UNKNOWN .. "|r"
end

local COLUMNS = {
    [VIEW_TRADERS] = {
        { title = L.COLUMN_TRADER, width = 150 },
        { title = L.COLUMN_LOCATION, width = 200 },
        { title = L.COLUMN_BIDS, width = 60, align = TEXT_ALIGN_RIGHT },
        { title = L.COLUMN_WON, width = 80, align = TEXT_ALIGN_RIGHT },
        { title = L.COLUMN_LOST, width = 80, align = TEXT_ALIGN_RIGHT },
        { title = L.COLUMN_SKIPPED, width = 95, align = TEXT_ALIGN_RIGHT },
        { title = L.COLUMN_MAX_LOST, width = 110, align = TEXT_ALIGN_RIGHT },
        { title = L.COLUMN_WON_FOR, width = 115, align = TEXT_ALIGN_RIGHT },
        { title = L.COLUMN_LAST_BID, width = 100, align = TEXT_ALIGN_RIGHT },
    },
    [VIEW_WEEKS] = {
        { title = L.COLUMN_RANK, width = 45, align = TEXT_ALIGN_RIGHT },
        { title = L.COLUMN_TRADER, width = 150 },
        { title = L.COLUMN_LOCATION, width = 210 },
        { title = L.COLUMN_BID, width = 125, align = TEXT_ALIGN_RIGHT },
        { title = L.COLUMN_BIDDER, width = 150 },
        { title = L.COLUMN_PLACED, width = 130 },
        { title = L.COLUMN_RESULT, width = 170 },
    },
}

local state = {
    guildId = nil,
    view = VIEW_TRADERS,
}

local controls = { rows = {}, headers = {} }

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function CreateLabel(name, parent, font, text)
    local label = WM:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or "ZoFontGame")
    label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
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

local function Gold(value)
    if value == nil then return COLOR_MUTED .. "-|r" end
    return GWR.Format.Number(value) .. " " .. GOLD_ICON
end

local function DateTime(timestamp)
    if not timestamp or timestamp == 0 then return "-" end
    return GWR.Format.Date(timestamp) .. os.date(" %H:%M", timestamp)
end

local function TraderNameAndPlace(kioskName)
    local npc, place = LGWS:SplitKioskName(kioskName)
    local location = LGWS:GetKioskLocation(kioskName) or place
    return npc or kioskName or "?", location or (COLOR_MUTED .. L.UNKNOWN .. "|r")
end

local function GetBidGuildId()
    return state.guildId or GWR.GetSelectedGuildId()
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

local function GetRow(index)
    local row = controls.rows[index]
    if row then return row end

    local scrollChild = controls.scrollChild
    local control = WM:CreateControl("$(parent)Row" .. index, scrollChild, CT_CONTROL)
    control:SetDimensions(WINDOW_WIDTH - 2 * PADDING - 24, ROW_HEIGHT)
    control:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, (index - 1) * ROW_HEIGHT)

    local bg = WM:CreateControl("$(parent)BG", control, CT_BACKDROP)
    bg:SetAnchorFill(control)
    bg:SetEdgeColor(0, 0, 0, 0)
    bg:SetCenterColor(1, 1, 1, 0.04)

    row = { control = control, bg = bg, cols = {} }
    for c = 1, 9 do
        row.cols[c] = CreateLabel("$(parent)Col" .. c, control, "ZoFontGame")
    end
    -- full width line (week header)
    row.full = CreateLabel("$(parent)Full", control, "ZoFontGameBold")
    row.full:SetAnchor(TOPLEFT, control, TOPLEFT, 4, 0)
    row.full:SetDimensions(WINDOW_WIDTH - 2 * PADDING - 32, ROW_HEIGHT)

    controls.rows[index] = row
    return row
end

local function LayoutColumns(labels, columns, offsetX)
    local x = offsetX or 4
    for c, label in ipairs(labels) do
        local column = columns[c]
        if column then
            label:ClearAnchors()
            label:SetAnchor(TOPLEFT, label:GetParent(), TOPLEFT, x, 0)
            label:SetDimensions(column.width - 8, ROW_HEIGHT)
            label:SetHorizontalAlignment(column.align or TEXT_ALIGN_LEFT)
            label:SetHidden(false)
            x = x + column.width
        else
            label:SetHidden(true)
        end
    end
end

local function SetDataRow(index, values, striped)
    local row = GetRow(index)
    row.control:SetHidden(false)
    row.full:SetHidden(true)
    LayoutColumns(row.cols, COLUMNS[state.view])
    for c, label in ipairs(row.cols) do
        label:SetText(values[c] or "")
    end
    row.bg:SetCenterColor(1, 1, 1, striped and 0.05 or 0)
end

local function SetHeaderRow(index, text)
    local row = GetRow(index)
    row.control:SetHidden(false)
    for _, label in ipairs(row.cols) do label:SetHidden(true) end
    row.full:SetHidden(false)
    row.full:SetText(text)
    row.bg:SetCenterColor(0.77, 0.64, 0.35, 0.15)
end

local function HideRowsFrom(index)
    for i = index, #controls.rows do
        controls.rows[i].control:SetHidden(true)
    end
end

---------------------------------------------------------------------------
-- Views
---------------------------------------------------------------------------

local function FillTraderView(analysis)
    local index = 0
    for i, trader in ipairs(analysis.traders) do
        index = index + 1
        local wonText = "-"
        if trader.minWon then
            if trader.minWon == trader.maxWon then
                wonText = Gold(trader.minWon)
            else
                wonText = GWR.Format.Short(trader.minWon) .. " - " .. GWR.Format.Short(trader.maxWon)
            end
        end
        local name, place = TraderNameAndPlace(trader.fullName)
        SetDataRow(index, {
            name,
            place,
            tostring(trader.bids),
            trader.won > 0 and ("|c66dd66" .. trader.won .. "|r") or "0",
            tostring(trader.lost),
            tostring(trader.notEvaluated) .. (trader.open > 0 and (COLOR_MUTED .. string.format(L.OPEN_BIDS_SUFFIX, trader.open) .. "|r") or ""),
            Gold(trader.maxLost),
            wonText,
            GWR.Format.Date(trader.lastBidTime),
        }, i % 2 == 0)
    end
    return index
end

local function WeekHeaderText(week)
    local F = GWR.Format
    local weekNumber = F.IsoWeek(week.startTime + 2 * 86400)
    local traderWeek = F.IsoWeek(week.endTime + 2 * 86400)
    local text = string.format(L.WEEK_HEADER, weekNumber, F.Date(week.startTime), F.Date(week.endTime), traderWeek)

    if week.status == LGWS.BID_STATUS_WON then
        local name, place = TraderNameAndPlace(week.wonKiosk)
        text = text .. string.format(L.WEEK_WON, "|c66dd66" .. name .. "|r", place, Gold(week.cost))
    elseif week.status == LGWS.BID_STATUS_LOST then
        text = text .. "|cff6666" .. L.WEEK_NO_BID_WON .. "|r"
    elseif week.status == LGWS.BID_STATUS_OPEN then
        text = text .. "|cffaa33" .. string.format(L.WEEK_BIDDING_OPEN, Gold(week.totalBid)) .. "|r"
    elseif week.status == LGWS.BID_STATUS_PENDING then
        text = text .. "|cffaa33" .. L.WEEK_REFUNDS_MISSING .. "|r"
    elseif week.status == LGWS.BID_STATUS_UNKNOWN then
        text = text .. COLOR_MUTED .. L.WEEK_UNCLEAR .. "|r"
    elseif #week.bids == 0 then
        text = text .. COLOR_MUTED .. L.WEEK_NO_BIDS .. "|r"
    end

    if week.purchasedKiosk then
        local name = LGWS:SplitKioskName(week.purchasedKiosk)
        text = text .. string.format(L.WEEK_DIRECT_HIRE, name or "?", Gold(week.purchaseCost))
    end
    return text
end

local function FillWeekView(analysis)
    SetupStatusTexts()
    local index = 0
    for _, week in ipairs(analysis.weeks) do
        index = index + 1
        SetHeaderRow(index, WeekHeaderText(week))
        for i, bid in ipairs(week.bids) do
            index = index + 1
            local name, place = TraderNameAndPlace(bid.kiosk)
            SetDataRow(index, {
                tostring(bid.rank),
                name,
                place,
                Gold(bid.amount),
                bid.bidder or "?",
                DateTime(bid.time),
                STATUS_TEXT[bid.status] or (COLOR_MUTED .. "?|r"),
            }, i % 2 == 0)
        end
    end
    return index
end

local function UpdateSummary(analysis)
    local t = analysis.totals
    local F = GWR.Format
    if t.bids == 0 then
        controls.summary:SetText(COLOR_MUTED .. L.NO_BIDS_FOUND .. "|r")
        return
    end
    local successRate = t.weeksWithBids > 0 and (t.weeksWon / t.weeksWithBids * 100) or 0
    controls.summary:SetText(string.format(L.BID_SUMMARY,
        F.Date(analysis.firstWeekStart), t.bids, t.weeksWithBids, t.weeksWon, F.Percent(successRate),
        t.won, t.lost, t.notEvaluated, Gold(t.totalCost)))
end

local function UpdateColumnHeaders()
    local columns = COLUMNS[state.view]
    for c, label in ipairs(controls.headers) do
        local column = columns[c]
        label:SetText(column and (COLOR_HEADER .. column.title .. "|r") or "")
    end
    LayoutColumns(controls.headers, columns)
    controls.tradersButton:SetEnabled(state.view ~= VIEW_TRADERS)
    controls.weeksButton:SetEnabled(state.view ~= VIEW_WEEKS)
end

function GWR.RefreshBidWindow()
    if not controls.window or controls.window:IsHidden() then return end
    UpdateColumnHeaders()
    local guildId = GetBidGuildId()
    if not guildId then
        controls.summary:SetText(COLOR_MUTED .. L.NO_GUILD .. "|r")
        HideRowsFrom(1)
        return
    end
    local analysis = LGWS:GetBidAnalysis(guildId)
    UpdateSummary(analysis)
    local count
    if state.view == VIEW_TRADERS then
        count = FillTraderView(analysis)
    else
        count = FillWeekView(analysis)
    end
    HideRowsFrom(count + 1)
end

local function RebuildGuildCombo()
    local combo = controls.guildCombo
    combo:ClearItems()
    combo:SetSortsItems(false)
    local selectedId = GetBidGuildId()
    local selectedEntry
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        local name = GetGuildName(guildId)
        if not LGWS:IsGuildEnabled(guildId) then
            name = COLOR_MUTED .. name .. "|r"
        end
        local entry = combo:CreateItemEntry(name, function()
            state.guildId = guildId
            GWR.RefreshBidWindow()
        end)
        combo:AddItem(entry, ZO_COMBOBOX_SUPPRESS_UPDATE)
        if guildId == selectedId then selectedEntry = entry end
    end
    if selectedEntry then combo:SelectItem(selectedEntry, true) end
    state.guildId = selectedId
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------

function GWR.CreateBidWindow()
    local window = WM:CreateTopLevelWindow("GuildWeeklyReportBidWindow")
    controls.window = window
    window:SetDimensions(WINDOW_WIDTH, WINDOW_HEIGHT)
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:SetHidden(true)

    local pos = GWR.sv.bidWindow
    if pos.left and pos.top then
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.left, pos.top)
    else
        window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    window:SetHandler("OnMoveStop", function(control)
        GWR.sv.bidWindow.left = control:GetLeft()
        GWR.sv.bidWindow.top = control:GetTop()
    end)

    local bg = WM:CreateControlFromVirtual("$(parent)BG", window, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(window)

    local title = CreateLabel("$(parent)Title", window, "ZoFontWinH2", L.BID_WINDOW_TITLE)
    title:SetAnchor(TOPLEFT, window, TOPLEFT, PADDING, 10)
    title:SetDimensions(400, 32)

    local close = WM:CreateControlFromVirtual("$(parent)Close", window, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, window, TOPRIGHT, -8, 8)
    close:SetHandler("OnClicked", function() GWR.ToggleBidWindow(false) end)

    local comboControl = WM:CreateControlFromVirtual("$(parent)Guild", window, "ZO_ComboBox")
    comboControl:SetDimensions(280, 30)
    comboControl:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 10)
    controls.guildCombo = ZO_ComboBox_ObjectFromContainer(comboControl)

    controls.tradersButton = CreateButton("$(parent)ViewTraders", window, L.VIEW_BY_TRADER, 160, function()
        state.view = VIEW_TRADERS
        GWR.RefreshBidWindow()
    end)
    controls.tradersButton:SetAnchor(LEFT, comboControl, RIGHT, 16, 0)

    controls.weeksButton = CreateButton("$(parent)ViewWeeks", window, L.VIEW_BY_WEEK, 160, function()
        state.view = VIEW_WEEKS
        GWR.RefreshBidWindow()
    end)
    controls.weeksButton:SetAnchor(LEFT, controls.tradersButton, RIGHT, 8, 0)

    local exportButton = CreateButton("$(parent)Export", window, L.BUTTON_EXPORT_CSV, 160, function()
        GWR.ShowBidExport(GetBidGuildId())
    end)
    exportButton:SetAnchor(LEFT, controls.weeksButton, RIGHT, 24, 0)

    local summary = CreateLabel("$(parent)Summary", window, "ZoFontGameSmall")
    summary:SetAnchor(TOPLEFT, comboControl, BOTTOMLEFT, 0, 10)
    summary:SetDimensions(WINDOW_WIDTH - 2 * PADDING, 40)
    summary:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
    controls.summary = summary

    -- column headers
    local headerRow = WM:CreateControl("$(parent)Header", window, CT_CONTROL)
    headerRow:SetAnchor(TOPLEFT, summary, BOTTOMLEFT, 0, 6)
    headerRow:SetDimensions(WINDOW_WIDTH - 2 * PADDING, ROW_HEIGHT)
    for c = 1, 9 do
        controls.headers[c] = CreateLabel("$(parent)Col" .. c, headerRow, "ZoFontGameBold")
    end

    local divider = WM:CreateControl("$(parent)Divider", window, CT_TEXTURE)
    divider:SetTexture("EsoUI/Art/Miscellaneous/horizontalDivider.dds")
    divider:SetAnchor(TOPLEFT, headerRow, BOTTOMLEFT, 0, 0)
    divider:SetDimensions(WINDOW_WIDTH - 2 * PADDING, 4)

    local scroll = WM:CreateControlFromVirtual("$(parent)List", window, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, headerRow, BOTTOMLEFT, 0, 6)
    scroll:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -PADDING, -56)
    controls.scrollChild = scroll:GetNamedChild("ScrollChild")
    controls.scrollChild:SetResizeToFitDescendents(true)

    local rules = CreateLabel("$(parent)Rules", window, "ZoFontGameSmall", COLOR_MUTED .. L.BID_RULES .. "|r")
    rules:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, PADDING, -10)
    rules:SetDimensions(WINDOW_WIDTH - 2 * PADDING, 40)
    rules:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)

    LGWS:RegisterCallback(LGWS.callback.DATA_UPDATED, function(guildId)
        if guildId == GetBidGuildId() then GWR.RefreshBidWindow() end
    end)

    SCENE_MANAGER:RegisterTopLevel(window, false)
end

function GWR.ToggleBidWindow(show)
    local window = controls.window
    if not window then return end
    if show == nil then show = window:IsHidden() end
    if show then
        if window:IsHidden() then
            SCENE_MANAGER:ShowTopLevel(window)
        end
        RebuildGuildCombo()
        GWR.RefreshBidWindow()
    elseif not window:IsHidden() then
        SCENE_MANAGER:HideTopLevel(window)
    end
end
