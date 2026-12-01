-- Guild Weekly Report - report window

local GWR = GuildWeeklyReport
local L = GWR.L
local LGWS = LibGuildWeekStats
local WM = WINDOW_MANAGER

local WINDOW_WIDTH = 880
local WINDOW_HEIGHT = 780
local PADDING = 16
local GOLD_ICON = "|t16:16:EsoUI/Art/currency/currency_gold.dds|t"

local COLOR_HEADER = "|cc5a35a"
local COLOR_MUTED = "|c999999"
local COLOR_GOOD = "|c66dd66"
local COLOR_WARN = "|cffaa33"

GWR.SUBCATEGORY_COUNT = 5 -- sub categories per item type in the window

local state = {
    guildId = nil,
    weekOffset = -1, -- default: last finished week
    report = nil,
    weekKey = nil,
    building = false,
    suppressDraft = false,
}
GWR.windowState = state

local controls = {}

---------------------------------------------------------------------------
-- Helpers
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

local function Gold(value)
    if value == nil then return COLOR_MUTED .. L.UNKNOWN .. "|r" end
    return GWR.Format.Number(value) .. " " .. GOLD_ICON
end

local function Line(lines, label, value)
    lines[#lines + 1] = string.format("%s: %s", label, value)
end

local function Header(lines, text)
    if #lines > 0 then lines[#lines + 1] = "" end
    lines[#lines + 1] = COLOR_HEADER .. text .. "|r"
end

local function TopList(lines, list, formatter)
    if not list or #list == 0 then
        lines[#lines + 1] = COLOR_MUTED .. "   -|r"
        return
    end
    for i, entry in ipairs(list) do
        lines[#lines + 1] = string.format("   %d. %s - %s", i, entry.name or entry.link, formatter(entry))
    end
end

function GWR.GetSelectedGuildId()
    if state.guildId then return state.guildId end
    local enabled = LGWS:GetEnabledGuilds()
    if #enabled > 0 then return enabled[1] end
    if GetNumGuilds() > 0 then return GetGuildId(1) end
    return nil
end

---------------------------------------------------------------------------
-- Statistics text
---------------------------------------------------------------------------

local function TraderText(trader, isNew)
    if not trader then return COLOR_MUTED .. L.UNKNOWN .. "|r" end
    local name = trader.name or (COLOR_MUTED .. L.UNKNOWN .. "|r")
    local location = trader.location or (COLOR_MUTED .. L.LOCATION_UNKNOWN_HINT .. "|r")
    local text = string.format("%s - %s", name, location)
    if isNew and trader.pending then
        text = text .. COLOR_WARN .. L.BIDDING_STILL_OPEN .. "|r"
    end
    return text
end

local function BuildStatsText(report)
    local lines = {}
    local F = GWR.Format

    if not report.hasData then
        lines[#lines + 1] = COLOR_WARN .. L.NO_DATA .. "|r"
        lines[#lines + 1] = COLOR_MUTED .. L.NO_DATA_HINT .. "|r"
    elseif not report.isComplete then
        lines[#lines + 1] = COLOR_WARN .. L.INCOMPLETE_WEEK .. "|r"
    end
    if report.isRunning then
        lines[#lines + 1] = COLOR_WARN .. L.WEEK_RUNNING .. "|r"
    end

    local sales = report.sales
    Header(lines, L.SECTION_SALES)
    Line(lines, L.SALES_VOLUME, Gold(sales.volume) .. "  " .. COLOR_MUTED .. "("
        .. string.format(L.CHANGE_VS_LAST_WEEK, F.Change(sales.volume, sales.previousVolume)) .. ")|r")
    Line(lines, L.SALES_COUNT, string.format(L.SALES_COUNT_DETAILS,
        F.Number(sales.count), F.Number(sales.items), F.Number(sales.sellerCount), F.Number(sales.buyerCount)))
    Line(lines, L.GUILD_TAX, Gold(sales.tax) .. "  " .. COLOR_MUTED .. "(" .. F.Change(sales.tax, sales.previousTax) .. ")|r")
    lines[#lines + 1] = L.TOP_SELLERS
    TopList(lines, sales.topSellers, function(e) return string.format(L.SELLER_DETAILS, Gold(e.value), e.count) end)
    lines[#lines + 1] = L.TOP_ITEMS
    TopList(lines, sales.topItems, function(e) return string.format("%s x%d", Gold(e.value), e.quantity) end)

    Header(lines, L.SECTION_CATEGORIES)
    local categories = sales.categories or {}
    if #categories == 0 then
        lines[#lines + 1] = COLOR_MUTED .. "   -|r"
    end
    for _, category in ipairs(categories) do
        local barLength = zo_floor(category.share / 5 + 0.5) -- 20 characters = 100 %
        -- "||" is a visible bar in ESO texts (a single "|" starts a color code)
        local bar = COLOR_HEADER .. string.rep("||", barLength) .. "|r" .. COLOR_MUTED .. string.rep("||", 20 - barLength) .. "|r"
        local details = string.format(L.CATEGORY_DETAILS,
            F.Percent(category.share), F.Number(category.quantity), F.Change(category.value, category.previousValue))
        lines[#lines + 1] = string.format("%s  %s: %s  %s(%s)|r", bar, category.label, Gold(category.value), COLOR_MUTED, details)
        local subParts = {}
        for i = 1, math.min(GWR.SUBCATEGORY_COUNT, #category.subCategories) do
            local sub = category.subCategories[i]
            subParts[i] = string.format("%s %s (%s)", sub.label, F.Short(sub.value), F.Percent(sub.share))
        end
        if #subParts > 0 then
            lines[#lines + 1] = COLOR_MUTED .. "        " .. table.concat(subParts, "  ·  ") .. "|r"
        end
    end

    local donations = report.donations
    Header(lines, L.SECTION_DONATIONS)
    Line(lines, L.GOLD_DONATIONS, string.format(L.DONATION_DETAILS, Gold(donations.total), donations.donorCount, donations.count))
    if donations.rawTotal ~= donations.total then
        lines[#lines + 1] = COLOR_MUTED .. "   " .. string.format(L.INCLUDING_EXCLUDED, F.Number(donations.rawTotal)) .. "|r"
    end
    Line(lines, L.GOLD_WITHDRAWALS, Gold(report.withdrawals.total))
    lines[#lines + 1] = L.TOP_DONORS
    TopList(lines, donations.topDonors, function(e) return Gold(e.value) end)

    Header(lines, L.SECTION_TRADER)
    Line(lines, L.TRADER_THIS_WEEK, TraderText(report.trader))
    Line(lines, L.COST_THIS_WEEK, Gold(report.trader.cost))
    Line(lines, report.newTrader.pending and L.BID_FOR_NEXT_WEEK or L.NEW_TRADER, TraderText(report.newTrader, true))
    Line(lines, report.newTrader.pending and L.BID_TOTAL or L.NEW_TRADER_COST, Gold(report.newTrader.cost))
    local balanceColor = (report.balance or 0) >= 0 and COLOR_GOOD or COLOR_WARN
    Line(lines, L.BALANCE, balanceColor .. F.Number(report.balance) .. "|r " .. GOLD_ICON)

    Header(lines, L.SECTION_BANK)
    local snapshot = report.bankSnapshot
    if snapshot then
        Line(lines, L.BANK_ITEM_VALUE, string.format(L.BANK_ITEM_DETAILS,
            Gold(snapshot.value), F.Number(snapshot.items), snapshot.stacks))
        if snapshot.gold then
            Line(lines, L.BANK_GOLD, Gold(snapshot.gold))
        end
        local sourceParts = {}
        for source, count in pairs(snapshot.sources or {}) do
            sourceParts[#sourceParts + 1] = string.format("%s: %d", source, count)
        end
        local scanTime = F.Date(snapshot.time) .. os.date(" %H:%M", snapshot.time)
        lines[#lines + 1] = COLOR_MUTED .. "   " .. string.format(L.BANK_SCAN_TIME, scanTime)
            .. (#sourceParts > 0 and string.format(L.PRICE_SOURCES, table.concat(sourceParts, ", ")) or "") .. "|r"
        if snapshot.unpriced and snapshot.unpriced > 0 then
            lines[#lines + 1] = COLOR_MUTED .. "   " .. string.format(L.UNPRICED_STACKS, snapshot.unpriced) .. "|r"
        end
    else
        lines[#lines + 1] = COLOR_MUTED .. L.NO_BANK_SCAN .. "|r"
    end
    if not report.priceSourceReady then
        lines[#lines + 1] = COLOR_WARN .. L.MM_NOT_READY .. "|r"
    end

    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

local function UpdateCharCount()
    local text = controls.edit:GetText() or ""
    local length = ZoUTF8StringLength(text)
    local maxLength = GWR.GetMotdMaxLength()
    local color = length > maxLength and "|cff3333" or COLOR_MUTED
    controls.charCount:SetText(color .. string.format(L.CHAR_COUNT, length, maxLength) .. "|r")
end

local function SetMessageText(text)
    state.suppressDraft = true
    controls.edit:SetText(text or "")
    state.suppressDraft = false
    UpdateCharCount()
end

local function UpdateWeekLabel()
    local weekStart = LGWS:GetWeekStartByOffset(state.weekOffset)
    local F = GWR.Format
    local week = F.IsoWeek(weekStart + 2 * 86400)
    local suffix = ""
    if state.weekOffset == 0 then suffix = L.WEEK_CURRENT
    elseif state.weekOffset == -1 then suffix = L.WEEK_LAST end
    controls.weekLabel:SetText(string.format(L.WEEK_LABEL, week, F.Date(weekStart), F.Date(weekStart + LGWS.SECONDS_PER_WEEK), suffix))
    controls.nextButton:SetEnabled(state.weekOffset < 0)
    controls.prevButton:SetEnabled(state.weekOffset > -(LGWS:GetRetentionWeeks() - 1))
end

--- Rebuilds statistics and message. regenerate = true overwrites a saved/edited message.
function GWR.RefreshWindow(regenerate)
    if not controls.window or controls.window:IsHidden() then return end
    local guildId = GWR.GetSelectedGuildId()
    UpdateWeekLabel()
    if not guildId then
        controls.stats:SetText(COLOR_WARN .. L.NO_GUILD .. "|r")
        return
    end
    if not LGWS:IsGuildEnabled(guildId) then
        controls.stats:SetText(COLOR_WARN .. L.GUILD_DISABLED .. "|r")
        SetMessageText("")
        return
    end

    local weekStart = LGWS:GetWeekStartByOffset(state.weekOffset)
    local weekKey = LGWS:GetWeekKey(weekStart)
    state.building = true
    controls.stats:SetText(COLOR_MUTED .. L.CALCULATING .. "|r")

    GWR.GenerateMessage(guildId, weekStart, function(report, motd, chat)
        state.building = false
        -- the selection changed in the meantime
        if guildId ~= GWR.GetSelectedGuildId() or weekKey ~= LGWS:GetWeekKey(LGWS:GetWeekStartByOffset(state.weekOffset)) then return end
        state.report = report
        state.weekKey = weekKey
        state.chatText = chat
        controls.stats:SetText(BuildStatsText(report))

        local saved = GWR.GetSavedMessage(guildId, weekKey)
        if saved and saved.text and not regenerate then
            SetMessageText(saved.text)
            local info = saved.posted and string.format(L.MESSAGE_POSTED, GWR.Format.Date(saved.posted)) or L.MESSAGE_EDITED
            controls.messageInfo:SetText(COLOR_MUTED .. string.format(L.MESSAGE_SAVED, info, L.BUTTON_REGENERATE) .. "|r")
        else
            if regenerate then GWR.ClearSavedMessage(guildId, weekKey) end
            SetMessageText(motd)
            controls.messageInfo:SetText(COLOR_MUTED .. L.MESSAGE_FROM_TEMPLATE .. "|r")
        end
    end)
end

local function RebuildGuildCombo()
    local combo = controls.guildCombo
    combo:ClearItems()
    combo:SetSortsItems(false)
    local selectedId = GWR.GetSelectedGuildId()
    local selectedEntry
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        local name = GetGuildName(guildId)
        if not LGWS:IsGuildEnabled(guildId) then
            name = COLOR_MUTED .. name .. "|r"
        end
        local entry = combo:CreateItemEntry(name, function()
            state.guildId = guildId
            GWR.RefreshWindow()
        end)
        combo:AddItem(entry, ZO_COMBOBOX_SUPPRESS_UPDATE)
        if guildId == selectedId then selectedEntry = entry end
    end
    if selectedEntry then
        combo:SelectItem(selectedEntry, true)
    end
    state.guildId = selectedId
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

local function OnSetMotd()
    local guildId = GWR.GetSelectedGuildId()
    local text = controls.edit:GetText()
    if not guildId or not text or text == "" then return end
    if GWR.sv.settings.confirmMotd then
        ZO_Dialogs_ShowDialog("GUILDWEEKLYREPORT_CONFIRM_MOTD", { guildId = guildId, text = text, weekKey = state.weekKey },
            { mainTextParams = { GetGuildName(guildId) } })
    else
        GWR.SetGuildMotd(guildId, text, state.weekKey)
    end
end

local function OnSelectAll()
    controls.edit:TakeFocus()
    controls.edit:SelectAll()
    GWR.Print(L.TEXT_SELECTED)
end

local function OnChat()
    local guildId = GWR.GetSelectedGuildId()
    if guildId and state.chatText then
        GWR.PrepareGuildChat(guildId, state.chatText)
    end
end

local function OnDiscord()
    GWR.ShowDiscordExport(GWR.GetSelectedGuildId(), controls.edit:GetText())
end

local function RegisterDialog()
    ESO_Dialogs["GUILDWEEKLYREPORT_CONFIRM_MOTD"] = {
        title = { text = L.DIALOG_MOTD_TITLE },
        mainText = { text = L.DIALOG_MOTD_TEXT },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    local data = dialog.data
                    if GWR.SetGuildMotd(data.guildId, data.text, data.weekKey) then
                        GWR.RefreshWindow()
                    end
                end,
            },
            { text = SI_DIALOG_CANCEL },
        },
    }
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------

function GWR.CreateWindow()
    RegisterDialog()

    local window = WM:CreateTopLevelWindow("GuildWeeklyReportWindow")
    controls.window = window
    window:SetDimensions(WINDOW_WIDTH, WINDOW_HEIGHT)
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:SetHidden(true)

    local pos = GWR.sv.window
    if pos.left and pos.top then
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.left, pos.top)
    else
        window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    window:SetHandler("OnMoveStop", function(control)
        GWR.sv.window.left = control:GetLeft()
        GWR.sv.window.top = control:GetTop()
    end)

    local bg = WM:CreateControlFromVirtual("$(parent)BG", window, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(window)

    local title = CreateLabel("$(parent)Title", window, "ZoFontWinH2", L.WINDOW_TITLE)
    title:SetAnchor(TOPLEFT, window, TOPLEFT, PADDING, 10)

    local close = WM:CreateControlFromVirtual("$(parent)Close", window, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, window, TOPRIGHT, -8, 8)
    close:SetHandler("OnClicked", function() GWR.ToggleWindow(false) end)

    -- guild selection
    local comboControl = WM:CreateControlFromVirtual("$(parent)Guild", window, "ZO_ComboBox")
    comboControl:SetDimensions(280, 30)
    comboControl:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 10)
    controls.guildCombo = ZO_ComboBox_ObjectFromContainer(comboControl)

    -- week selection
    local prevButton = CreateButton("$(parent)Prev", window, "<", 40, function()
        state.weekOffset = state.weekOffset - 1
        GWR.RefreshWindow()
    end)
    prevButton:SetAnchor(LEFT, comboControl, RIGHT, 16, 0)
    controls.prevButton = prevButton

    local weekLabel = CreateLabel("$(parent)Week", window, "ZoFontGameBold")
    weekLabel:SetAnchor(LEFT, prevButton, RIGHT, 8, 0)
    weekLabel:SetDimensions(320, 28)
    weekLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    weekLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    controls.weekLabel = weekLabel

    local nextButton = CreateButton("$(parent)Next", window, ">", 40, function()
        state.weekOffset = math.min(0, state.weekOffset + 1)
        GWR.RefreshWindow()
    end)
    nextButton:SetAnchor(LEFT, weekLabel, RIGHT, 8, 0)
    controls.nextButton = nextButton

    -- statistics (scrollable)
    local scroll = WM:CreateControlFromVirtual("$(parent)Stats", window, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, comboControl, BOTTOMLEFT, 0, 12)
    scroll:SetDimensions(WINDOW_WIDTH - 2 * PADDING, 330)
    local scrollChild = scroll:GetNamedChild("ScrollChild")
    local stats = CreateLabel("$(parent)Text", scrollChild, "ZoFontGame")
    stats:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, 0)
    stats:SetWidth(WINDOW_WIDTH - 2 * PADDING - 24)
    controls.stats = stats

    -- message
    local messageTitle = CreateLabel("$(parent)MessageTitle", window, "ZoFontWinH4", L.MESSAGE_TITLE)
    messageTitle:SetAnchor(TOPLEFT, scroll, BOTTOMLEFT, 0, 12)

    local messageInfo = CreateLabel("$(parent)MessageInfo", window, "ZoFontGameSmall")
    messageInfo:SetAnchor(LEFT, messageTitle, RIGHT, 12, 2)
    controls.messageInfo = messageInfo

    local editBackdrop = WM:CreateControlFromVirtual("$(parent)EditBG", window, "ZO_EditBackdrop")
    editBackdrop:SetAnchor(TOPLEFT, messageTitle, BOTTOMLEFT, 0, 6)
    editBackdrop:SetDimensions(WINDOW_WIDTH - 2 * PADDING, 220)
    local edit = WM:CreateControlFromVirtual("$(parent)Edit", editBackdrop, "ZO_DefaultEditMultiLineForBackdrop")
    edit:SetMaxInputChars(4000)
    edit:SetHandler("OnTextChanged", function(control)
        UpdateCharCount()
        if not state.suppressDraft and state.weekKey then
            local guildId = GWR.GetSelectedGuildId()
            if guildId then
                local saved = GWR.GetSavedMessage(guildId, state.weekKey)
                local posted = saved and saved.posted
                local entry = GWR.SaveMessage(guildId, state.weekKey, control:GetText())
                entry.posted = posted
            end
        end
    end)
    controls.edit = edit

    local charCount = CreateLabel("$(parent)CharCount", window, "ZoFontGameSmall")
    charCount:SetAnchor(TOPRIGHT, editBackdrop, BOTTOMRIGHT, 0, 4)
    controls.charCount = charCount

    -- buttons
    local BUTTON_COUNT = 7
    local buttonWidth = zo_floor((WINDOW_WIDTH - 2 * PADDING - (BUTTON_COUNT - 1) * 8) / BUTTON_COUNT)
    local regenerate = CreateButton("$(parent)Regenerate", window, L.BUTTON_REGENERATE, buttonWidth, function()
        LGWS:ClearPriceCache()
        GWR.RefreshWindow(true)
    end)
    regenerate:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, PADDING, -PADDING)

    local selectAll = CreateButton("$(parent)SelectAll", window, L.BUTTON_SELECT_ALL, buttonWidth, OnSelectAll)
    selectAll:SetAnchor(LEFT, regenerate, RIGHT, 8, 0)

    local setMotd = CreateButton("$(parent)SetMotd", window, L.BUTTON_SET_MOTD, buttonWidth, OnSetMotd)
    setMotd:SetAnchor(LEFT, selectAll, RIGHT, 8, 0)

    local chat = CreateButton("$(parent)Chat", window, L.BUTTON_CHAT, buttonWidth, OnChat)
    chat:SetAnchor(LEFT, setMotd, RIGHT, 8, 0)

    local discord = CreateButton("$(parent)Discord", window, L.BUTTON_DISCORD, buttonWidth, OnDiscord)
    discord:SetAnchor(LEFT, chat, RIGHT, 8, 0)

    local settings = CreateButton("$(parent)Settings", window, L.BUTTON_SETTINGS, buttonWidth, function()
        GWR.OpenSettings()
    end)
    local bids = CreateButton("$(parent)Bids", window, L.BUTTON_BIDS, buttonWidth, function()
        GWR.ToggleBidWindow(true)
    end)
    bids:SetAnchor(LEFT, discord, RIGHT, 8, 0)

    settings:SetAnchor(LEFT, bids, RIGHT, 8, 0)

    -- refresh automatically when new data arrives
    LGWS:RegisterCallback(LGWS.callback.DATA_UPDATED, function(guildId)
        if guildId == GWR.GetSelectedGuildId() and not state.building then
            GWR.RefreshWindow()
        end
    end)
    LGWS:RegisterCallback(LGWS.callback.BANK_SNAPSHOT, function(guildId)
        if guildId == GWR.GetSelectedGuildId() then
            GWR.RefreshWindow()
        end
    end)
    LGWS:RegisterCallback(LGWS.callback.GUILD_ENABLED_CHANGED, function()
        if not window:IsHidden() then
            RebuildGuildCombo()
            GWR.RefreshWindow()
        end
    end)

    SCENE_MANAGER:RegisterTopLevel(window, false)
end

function GWR.ToggleWindow(show)
    local window = controls.window
    if not window then return end
    if show == nil then show = window:IsHidden() end
    if show then
        if window:IsHidden() then
            SCENE_MANAGER:ShowTopLevel(window)
        end
        RebuildGuildCombo()
        GWR.RefreshWindow()
    elseif not window:IsHidden() then
        SCENE_MANAGER:HideTopLevel(window)
    end
end
