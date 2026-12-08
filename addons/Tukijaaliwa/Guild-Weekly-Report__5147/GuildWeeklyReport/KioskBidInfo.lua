-- Guild Weekly Report - bid history at the game's trader bid dialog
-- When you bid on a guild trader, a small panel below the game's bid dialog shows the selected guild's
-- earlier bids on this trader: the last bid with a known result and the known prices.
-- Only the keyboard UI is supported; the gamepad UI uses a different dialog.

local GWR = GuildWeeklyReport
local L = GWR.L
local LGWS = LibGuildWeekStats
local WM = WINDOW_MANAGER

local PADDING = 12
local GOLD_ICON = "|t16:16:EsoUI/Art/currency/currency_gold.dds|t"

local COLOR_HEADER = "|cc5a35a"
local COLOR_MUTED = "|c999999"
local STATUS_COLORS = {}

local panel, label
local traderName -- NPC the player is talking to

local function Gold(value)
    return GWR.Format.Number(value) .. " " .. GOLD_ICON
end

local function StatusText(status)
    if not STATUS_COLORS.won then
        STATUS_COLORS[LGWS.BID_STATUS_WON] = "|c66dd66" .. L.BID_STATUS_WON .. "|r"
        STATUS_COLORS[LGWS.BID_STATUS_LOST] = "|cff6666" .. L.BID_STATUS_LOST .. "|r"
        STATUS_COLORS[LGWS.BID_STATUS_NOT_EVALUATED] = COLOR_MUTED .. L.BID_STATUS_SKIPPED .. "|r"
    end
    return STATUS_COLORS[status] or ""
end

local function BuildText(guildId)
    local lines = { COLOR_HEADER .. string.format(L.KIOSK_INFO_TITLE, traderName) .. "|r" }
    if not LGWS:IsGuildEnabled(guildId) then
        lines[#lines + 1] = COLOR_MUTED .. L.KIOSK_INFO_NOT_COLLECTED .. "|r"
        return table.concat(lines, "\n")
    end
    local stats = LGWS:GetTraderBidStats(guildId, traderName)
    if not stats then
        lines[#lines + 1] = COLOR_MUTED .. L.KIOSK_INFO_NONE .. "|r"
        return table.concat(lines, "\n")
    end
    local last = stats.lastResult
    if last then
        lines[#lines + 1] = string.format(L.KIOSK_INFO_LAST, Gold(last.amount), GWR.Format.Date(last.time), StatusText(last.status))
    end
    if stats.maxLost then
        lines[#lines + 1] = string.format(L.KIOSK_INFO_MAX_LOST, Gold(stats.maxLost))
    end
    if stats.minWon then
        local range = stats.minWon == stats.maxWon and Gold(stats.minWon)
            or (GWR.Format.Number(stats.minWon) .. " - " .. Gold(stats.maxWon))
        lines[#lines + 1] = string.format(L.KIOSK_INFO_WON_FOR, range)
    end
    lines[#lines + 1] = COLOR_MUTED .. string.format(L.KIOSK_INFO_COUNTS, stats.bids, stats.won, stats.lost, stats.notEvaluated) .. "|r"
    return table.concat(lines, "\n")
end

-- The panel is a window of its own that is only placed below the dialog. As a child of the dialog it
-- would be part of the dialog's size, and the dialog resizes to fit its children: anchoring a child
-- below the dialog's bottom edge makes that endless ("Too many anchors processed").
local function CreatePanel(dialogControl)
    panel = WM:CreateTopLevelWindow("GuildWeeklyReportKioskBidInfo")
    panel:SetDrawLayer(DL_OVERLAY)
    panel:SetDrawTier(DT_HIGH)
    panel:SetHidden(true)
    panel:SetAnchor(TOPLEFT, dialogControl, BOTTOMLEFT, 0, 6)
    panel:SetAnchor(TOPRIGHT, dialogControl, BOTTOMRIGHT, 0, 6)

    -- close together with the dialog
    dialogControl:SetHandler("OnHide", function() panel:SetHidden(true) end, GWR.name)

    local bg = WM:CreateControlFromVirtual("$(parent)BG", panel, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(panel)

    label = WM:CreateControl("$(parent)Text", panel, CT_LABEL)
    label:SetFont("ZoFontGame")
    label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    label:SetAnchor(TOPLEFT, panel, TOPLEFT, PADDING, PADDING)
    label:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -PADDING, PADDING)
end

local function Update(dialog, guildId)
    if not panel then CreatePanel(dialog.control) end
    if not guildId or not traderName then
        panel:SetHidden(true)
        return
    end
    label:SetText(BuildText(guildId))
    panel:SetHeight(label:GetTextHeight() + 2 * PADDING)
    panel:SetHidden(false)
end

local function RememberTrader()
    local name = GetUnitName("interact")
    if name and name ~= "" then traderName = zo_strformat("<<1>>", name) end
end

--- Hooks into the game's keyboard bid dialog (call once the UI is loaded).
function GWR.InitializeKioskBidInfo()
    local dialog = BID_ON_KIOSK_DIALOG
    if not dialog or not dialog.OnGuildSelected then return end

    -- The NPC is the interaction target while the player talks to the trader. The name is not cleared
    -- when the conversation ends, because the bid dialog only opens after it.
    EVENT_MANAGER:RegisterForEvent(GWR.name .. "KioskChatter", EVENT_CHATTER_BEGIN, RememberTrader)
    EVENT_MANAGER:RegisterForEvent(GWR.name .. "KioskBid", EVENT_GUILD_KIOSK_CONSIDER_BID_START, RememberTrader)
    EVENT_MANAGER:RegisterForEvent(GWR.name .. "KioskBidStop", EVENT_GUILD_KIOSK_CONSIDER_BID_STOP, function()
        if panel then panel:SetHidden(true) end
    end)

    SecurePostHook(dialog, "OnGuildSelected", Update)
end
