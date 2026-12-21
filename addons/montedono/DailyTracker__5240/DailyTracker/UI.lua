-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- UI.lua: Window lifecycle, bounds persistence, LibExtendedJournal integration,
-- shared state/constants on UI._internal, and public XML/addon entrypoints.
-- Renders lazily only while visible; zero background tick overhead.

local DT = DailyTracker

local UI = {}
DT.UI = UI

local internal = {}
UI._internal = internal

local LABEL_COL_WIDTH = 162
local MIN_CHAR_COL_WIDTH = 74
local MAX_CHAR_COL_WIDTH = 112
local MIN_STICKERBOOK_COL_WIDTH = 104
local MAX_STICKERBOOK_COL_WIDTH = 132
local FRAC_LEFT_PAD = 4
local FRAC_RIGHT_PAD = 4
local FRAC_PCT_WIDTH = 34
local FRAC_DEN_PCT_GAP = 4
local FRAC_SLASH_WIDTH = 6
local ROW_HEIGHT = 24
local SECTION_HEIGHT = 20
local HEADER_ROW_HEIGHT_STANDARD = 34
local HEADER_CELL_HEIGHT_STANDARD = 30
local HEADER_ROW_HEIGHT_VANITY = 42
local HEADER_CELL_HEIGHT_VANITY = 38
local TAB_PAGER_BTN_WIDTH = 26
local TAB_PAGER_GAP = 4
local CELL_GAP = 2
local MIN_WINDOW_WIDTH = 640
local MIN_WINDOW_HEIGHT = 400
local SCREEN_CLAMP_MARGIN = 40
local RESIZE_DEBOUNCE_NAME = DT.name .. "_ResizeDebounce"
local RESIZE_DEBOUNCE_MS = 40
local LEJ_TAB_NAME = "DailyTracker"

local PLACEHOLDER_CELL = {
    text = "",
    fg = { 0.58, 0.58, 0.62, 1 },
    tooltip = "",
    isBlank = true,
}

local FALLBACK_COLORS = {
    NA = { 0.14, 0.15, 0.18, 0.85 },
    NEUTRAL = { 0.16, 0.18, 0.22, 0.85 },
    LOW_LEVEL = { 0.35, 0.14, 0.38, 0.90 },
    SECTION = { 0.14, 0.19, 0.28, 0.95 },
    DO_THIS = { 0.58, 0.18, 0.38, 0.95 },
}

local function GetRowColors()
    return (DT.RowBuilder and DT.RowBuilder.COLORS) or FALLBACK_COLORS
end

local NA_PLACEHOLDER_CELL = {
    text = "",
    bg = (DT.RowBuilder and DT.RowBuilder.COLORS and DT.RowBuilder.COLORS.NA) or FALLBACK_COLORS.NA,
    fg = { 0.58, 0.58, 0.62, 1 },
    tooltip = "",
    isBlank = true,
}

local DEFAULT_CELL_FG = { 0.95, 0.95, 0.95, 1 }
local HORIZ_HDR_BG = { 0.14, 0.19, 0.29, 0.95 }
local HORIZ_HDR_FG = { 0.90, 0.84, 0.62, 1.0 }
local HORIZ_HDR_EVAL = { text = "", bg = HORIZ_HDR_BG, fg = HORIZ_HDR_FG }

-- Export shared constants and control pools to sub-modules
internal.LABEL_COL_WIDTH = LABEL_COL_WIDTH
internal.MIN_CHAR_COL_WIDTH = MIN_CHAR_COL_WIDTH
internal.MAX_CHAR_COL_WIDTH = MAX_CHAR_COL_WIDTH
internal.MIN_STICKERBOOK_COL_WIDTH = MIN_STICKERBOOK_COL_WIDTH
internal.MAX_STICKERBOOK_COL_WIDTH = MAX_STICKERBOOK_COL_WIDTH
internal.FRAC_LEFT_PAD = FRAC_LEFT_PAD
internal.FRAC_RIGHT_PAD = FRAC_RIGHT_PAD
internal.FRAC_PCT_WIDTH = FRAC_PCT_WIDTH
internal.FRAC_DEN_PCT_GAP = FRAC_DEN_PCT_GAP
internal.FRAC_SLASH_WIDTH = FRAC_SLASH_WIDTH
internal.ROW_HEIGHT = ROW_HEIGHT
internal.SECTION_HEIGHT = SECTION_HEIGHT
internal.HEADER_ROW_HEIGHT_STANDARD = HEADER_ROW_HEIGHT_STANDARD
internal.HEADER_CELL_HEIGHT_STANDARD = HEADER_CELL_HEIGHT_STANDARD
internal.HEADER_ROW_HEIGHT_VANITY = HEADER_ROW_HEIGHT_VANITY
internal.HEADER_CELL_HEIGHT_VANITY = HEADER_CELL_HEIGHT_VANITY
internal.TAB_PAGER_BTN_WIDTH = TAB_PAGER_BTN_WIDTH
internal.TAB_PAGER_GAP = TAB_PAGER_GAP
internal.CELL_GAP = CELL_GAP
internal.PLACEHOLDER_CELL = PLACEHOLDER_CELL
internal.FALLBACK_COLORS = FALLBACK_COLORS
internal.NA_PLACEHOLDER_CELL = NA_PLACEHOLDER_CELL
internal.DEFAULT_CELL_FG = DEFAULT_CELL_FG
internal.HORIZ_HDR_EVAL = HORIZ_HDR_EVAL
internal.GetRowColors = GetRowColors

-- Pooled UI controls so refreshes reuse existing controls without leaking memory
internal.tabButtonPool = {}
internal.headerCellPool = {}
internal.rowPool = {}

UI.selectedTabId = nil
UI.colOffset = 0
UI.tabOffset = 0
UI.ensureSelectedTabVisible = true
UI.currentMount = nil -- "standalone" or "lej"
UI.lejRegistered = false
UI.lastColsWidth = 0
UI.lastColWidth = MIN_CHAR_COL_WIDTH
UI.lastNumVis = 0
UI.lastTotalChars = 0
UI.lastMaxVisibleCols = 1
UI.lastMaxOffset = 0
UI.lastHeaderRowHeight = HEADER_ROW_HEIGHT_STANDARD
UI.lastRenderedTabs = {}
UI.lastTotalTabs = 0
UI.lastNeedsTabScroll = false
UI.lastMaxTabOffset = 0
UI.lastSelectedTab = nil
UI.expandedStickerbookSections = {}
UI.lastStickerbookSectionKeys = {}
UI.expandedSetStationSections = {}
UI.lastVanityColMeta = {}
UI.lastVanityGroups = {}
UI.didInitialRevealActiveChar = false
UI.pendingInitialRevealActiveChar = false
UI.initialRevealAppliedWidth = 0

local windowShowGen = 0

local function CompleteInitialActiveCharReveal()
    if UI.pendingInitialRevealActiveChar then
        UI.pendingInitialRevealActiveChar = false
        UI.didInitialRevealActiveChar = true
    end
end

local function RequestInitialActiveCharReveal()
    if not UI.didInitialRevealActiveChar then
        UI.pendingInitialRevealActiveChar = true
        UI.initialRevealAppliedWidth = 0
    end
end

local function FindActiveCharColIndex(allChars, selectedTab)
    if not selectedTab or selectedTab.isSetStationsTab or selectedTab.isStickerbookTab then
        return nil
    end
    if not DT.charId or DT.charId == "" then return nil end
    local curAcctLower = (DT.account or ""):lower()
    for idx, rec in ipairs(allChars) do
        if not rec.isPlaceholder and not rec.isSetStationCol and not rec.isStickerbookCol
            and rec.charId == DT.charId
            and (rec.account or ""):lower() == curAcctLower
            and (rec.server or selectedTab.server) == DT.server
        then
            return idx
        end
    end
    return nil
end

internal.CompleteInitialActiveCharReveal = CompleteInitialActiveCharReveal
internal.RequestInitialActiveCharReveal = RequestInitialActiveCharReveal
internal.FindActiveCharColIndex = FindActiveCharColIndex

local function IsLEJTabShowing()
    return LibExtendedJournal
        and LibExtendedJournal.IsTabActive
        and LibExtendedJournal.IsTabActive(LEJ_TAB_NAME)
        and DailyTrackerLEJFrame
        and not DailyTrackerLEJFrame:IsHidden()
end

--------------------------------------------------------------------------------
-- Tooltip & Basic Control Helpers
--------------------------------------------------------------------------------

local function ShowSimpleTooltip(control, text)
    if not text or text == "" then return end
    InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -4, TOP)
    SetTooltipText(InformationTooltip, text)
end

local function HideSimpleTooltip()
    ClearTooltip(InformationTooltip)
end

internal.ShowSimpleTooltip = ShowSimpleTooltip
internal.HideSimpleTooltip = HideSimpleTooltip

function UI.ShowControlTooltip(control, text)
    ShowSimpleTooltip(control, text)
end

function UI.HideTooltip()
    HideSimpleTooltip()
end

function internal.OnControlMouseEnter(ctrl)
    if internal.IsAnyDragActive and internal.IsAnyDragActive() then return end
    local tip = ctrl.tooltipFunc and ctrl.tooltipFunc() or ctrl.tooltipText
    ShowSimpleTooltip(ctrl, tip)
end

--------------------------------------------------------------------------------
-- Mount Management (Standalone Window vs. LibExtendedJournal Tab)
--------------------------------------------------------------------------------

local function MountGridHost(targetMode)
    local host = DailyTrackerGridHost
    if not host then return end

    local parentMount
    if targetMode == "lej" and DailyTrackerLEJFrameContentMount then
        parentMount = DailyTrackerLEJFrameContentMount
    else
        parentMount = DailyTrackerWindowContentMount
        targetMode = "standalone"
    end

    if UI.currentMount ~= targetMode then
        host:SetParent(parentMount)
        host:ClearAnchors()
        host:SetAnchorFill(parentMount)
        UI.currentMount = targetMode
    end
    host:SetHidden(false)
end

internal.MountGridHost = MountGridHost

--------------------------------------------------------------------------------
-- Window Lifecycle & Bounds Persistence
--------------------------------------------------------------------------------

local function CancelResizeDebounce()
    EVENT_MANAGER:UnregisterForUpdate(RESIZE_DEBOUNCE_NAME)
end

local function CleanupTransientUI()
    CompleteInitialActiveCharReveal()
    if internal.CancelAllDrags then
        internal.CancelAllDrags()
    end
    CancelResizeDebounce()
    HideSimpleTooltip()
    ClearMenu()
end

internal.CleanupTransientUI = CleanupTransientUI

local function ApplyKeyboardWindowBounds()
    local win = DailyTrackerWindow
    local settings = DT.DataStore.GetSettings()
    local cfg = settings and settings.window
    if win and cfg then
        local rootW = (GuiRoot and GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
        local rootH = (GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
        local maxW = math.max(MIN_WINDOW_WIDTH, math.floor(rootW - SCREEN_CLAMP_MARGIN))
        local maxH = math.max(MIN_WINDOW_HEIGHT, math.floor(rootH - SCREEN_CLAMP_MARGIN))
        local w = math.max(MIN_WINDOW_WIDTH, math.min(cfg.width or 1140, maxW))
        local h = math.max(MIN_WINDOW_HEIGHT, math.min(cfg.height or 700, maxH))
        local maxLeft = math.max(0, math.floor(rootW - w))
        local maxTop = math.max(0, math.floor(rootH - h))
        local left = math.max(0, math.min(cfg.left or 120, maxLeft))
        local top = math.max(0, math.min(cfg.top or 120, maxTop))
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
        win:SetDimensions(w, h)
    end
end

function internal.SetGamepadDockedLayout(enabled)
    local win = DailyTrackerWindow
    if not win then return end
    if enabled then
        local rootW = (GuiRoot and GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
        local rootH = (GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
        local left = 48
        local top = 48
        local tipLeft = nil
        if GAMEPAD_TOOLTIPS and GAMEPAD_RIGHT_TOOLTIP then
            local tipBg = (GAMEPAD_TOOLTIPS.GetTooltipBgControl and GAMEPAD_TOOLTIPS:GetTooltipBgControl(GAMEPAD_RIGHT_TOOLTIP))
                or _G["ZO_GamepadTooltipTopLevelRightBg"]
                or (GAMEPAD_TOOLTIPS.GetTooltip and GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_RIGHT_TOOLTIP))
            if tipBg and tipBg.GetLeft then
                local l = tipBg:GetLeft()
                if type(l) == "number" and l > (left + 400) then
                    tipLeft = l
                end
            end
        end
        local maxRight = tipLeft and math.floor(tipLeft - 24) or math.floor(rootW - 580)
        local w = math.max(520, math.min(math.floor(rootW - left - 48), maxRight - left))
        local h = math.max(500, math.floor(rootH - 160))
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
        win:SetDimensions(w, h)
        win:SetMovable(false)
        win:SetResizeHandleSize(0)
        if DailyTrackerWindowTitleBarClose then DailyTrackerWindowTitleBarClose:SetHidden(true) end
        if DailyTrackerWindowTitleBarSettings then DailyTrackerWindowTitleBarSettings:SetHidden(true) end
        if DailyTrackerWindowTitleBarRefresh then DailyTrackerWindowTitleBarRefresh:SetHidden(true) end
        if DailyTrackerWindowTitleBarServerDate and DailyTrackerWindowTitleBar then
            DailyTrackerWindowTitleBarServerDate:ClearAnchors()
            DailyTrackerWindowTitleBarServerDate:SetAnchor(RIGHT, DailyTrackerWindowTitleBar, RIGHT, -12, 0)
        end
        if DailyTrackerGridHostTabBarColPrev then DailyTrackerGridHostTabBarColPrev:SetHidden(true) end
        if DailyTrackerGridHostTabBarColNext then DailyTrackerGridHostTabBarColNext:SetHidden(true) end
        if DailyTrackerGridHostTabBarHiddenBtn then DailyTrackerGridHostTabBarHiddenBtn:SetHidden(true) end
        if DailyTrackerTabPrev then DailyTrackerTabPrev:SetHidden(true) end
        if DailyTrackerTabNext then DailyTrackerTabNext:SetHidden(true) end
    else
        ApplyKeyboardWindowBounds()
        win:SetMovable(true)
        win:SetResizeHandleSize(8)
        if DailyTrackerWindowTitleBarClose then DailyTrackerWindowTitleBarClose:SetHidden(false) end
        if DailyTrackerWindowTitleBarSettings then DailyTrackerWindowTitleBarSettings:SetHidden(false) end
        if DailyTrackerWindowTitleBarRefresh then DailyTrackerWindowTitleBarRefresh:SetHidden(false) end
        if DailyTrackerWindowTitleBarServerDate and DailyTrackerWindowTitleBarRefresh then
            DailyTrackerWindowTitleBarServerDate:ClearAnchors()
            DailyTrackerWindowTitleBarServerDate:SetAnchor(RIGHT, DailyTrackerWindowTitleBarRefresh, LEFT, -10, 0)
        end
    end
end

function internal.GetSelectedTab()
    return UI.lastSelectedTab
end

function internal.GetTabs()
    if internal.renderedGrid and internal.renderedGrid.tabs then
        return internal.renderedGrid.tabs
    end
    return (DT.DataStore and DT.DataStore.GetViewTabs and DT.DataStore.GetViewTabs()) or {}
end

function internal.SelectTabByDelta(delta)
    local tabs = (DT.DataStore and DT.DataStore.GetViewTabs and DT.DataStore.GetViewTabs()) or {}
    if #tabs <= 1 then return false end
    local curIdx = 1
    for i, t in ipairs(tabs) do
        if t.id == UI.selectedTabId then
            curIdx = i
            break
        end
    end
    local nextIdx = ((curIdx - 1 + delta) % #tabs) + 1
    if internal.CancelAllDrags then
        internal.CancelAllDrags()
    end
    CompleteInitialActiveCharReveal()
    UI.selectedTabId = tabs[nextIdx].id
    UI.colOffset = 0
    UI.ensureSelectedTabVisible = true
    UI.Refresh(true)
    return true
end

local function IsGamepadPreferred()
    return IsInGamepadPreferredMode and IsInGamepadPreferredMode() and UI.GamepadShow ~= nil
end

local TryRegisterLEJTab

local function ScheduleResizeRefresh()
    EVENT_MANAGER:UnregisterForUpdate(RESIZE_DEBOUNCE_NAME)
    EVENT_MANAGER:RegisterForUpdate(RESIZE_DEBOUNCE_NAME, RESIZE_DEBOUNCE_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(RESIZE_DEBOUNCE_NAME)
        if not UI.IsVisible() then return end
        local cols = DailyTrackerGridHostHeaderRowColumns
        local w = cols and math.floor(cols:GetWidth() or 0) or 0
        if w > 0 and w ~= UI.lastColsWidth then
            UI.Refresh(false)
        end
    end)
end

function UI.Initialize()
    local win = DailyTrackerWindow
    ApplyKeyboardWindowBounds()

    if win then
        if SCENE_MANAGER and SCENE_MANAGER.RegisterTopLevel then
            SCENE_MANAGER:RegisterTopLevel(win, false)
        end
        win:SetHandler("OnHide", CleanupTransientUI)
    end

    -- Disable auto resizeToFitDescendents on ScrollChild so explicit SetHeight + scrollbar stay consistent
    local scrollChild = DailyTrackerGridHostScroll and GetControl(DailyTrackerGridHostScroll, "ScrollChild")
    if scrollChild and scrollChild.SetResizeToFitDescendents then
        scrollChild:SetResizeToFitDescendents(false)
    end
    if scrollChild and DailyTrackerGamepadFocus then
        DailyTrackerGamepadFocus:SetParent(scrollChild)
        if DT_MEDIUM ~= nil and DailyTrackerGamepadFocus.SetDrawTier then
            DailyTrackerGamepadFocus:SetDrawTier(DT_MEDIUM)
        end
        DailyTrackerGamepadFocus:SetDrawLayer(DL_OVERLAY)
        DailyTrackerGamepadFocus:SetDrawLevel(50)
    end

    -- Close any open DailyTracker window/scene/dialogs cleanly when switching between Keyboard and Gamepad modes
    if EVENT_GAMEPAD_PREFERRED_MODE_CHANGED then
        EVENT_MANAGER:RegisterForEvent(DT.name .. "_GamepadMode", EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
            if internal.ReleaseGamepadDialogs then
                internal.ReleaseGamepadDialogs()
            end
            if UI.GamepadIsVisible and UI.GamepadIsVisible() and UI.GamepadHide then
                UI.GamepadHide()
            end
            if DailyTrackerWindow and not DailyTrackerWindow:IsControlHidden() then
                UI.HideWindow()
            end
            if IsLEJTabShowing() and SCENE_MANAGER then
                SCENE_MANAGER:ShowBaseScene()
            end
        end)
    end

    -- Re-layout columns once ESO resolves true rect width after first show, resize, or standalone<->LEJ switch
    local colsContainer = DailyTrackerGridHostHeaderRowColumns
    if colsContainer then
        colsContainer:SetHandler("OnRectWidthChanged", function(_, newWidth)
            local w = math.floor(newWidth or 0)
            if w > 0 and w ~= UI.lastColsWidth and UI.IsVisible() then
                ScheduleResizeRefresh()
            end
        end)
    end

    -- Static legend text + hover tooltip for narrow widths
    local legendLabel = DailyTrackerGridHostLegendText
    if legendLabel then
        legendLabel:SetText(
            "|c44DD55[DONE]|r  |cF08228[TURN IN]|r  |cEED044[Started Today]|r  |cCC88BB[Started Earlier]|r  " ..
            "|c33CCDD[MAX]|r  |c5C94A8[ENOUGH]|r  |cCC44CC[LOW LVL]|r  |cEE7777[DO THIS]|r  |cFF5555[Mail <=3d]|r"
        )
    end
    if DailyTrackerGridHostLegend then
        DailyTrackerGridHostLegend.tooltipText = table.concat({
            "Color Legend:",
            "|c44DD55[DONE]|r Completed today / clean mail / active research",
            "|cF08228[TURN IN]|r Objectives complete - ready to turn in for reward",
            "|cEED044[Started Today]|r Quest in progress (started today) / open research slot",
            "|cCC88BB[Started Earlier]|r Banked quest from an earlier day",
            "|c33CCDD[MAX]|r Maxed riding / skill line / class mastery / all sets",
            "|c5C94A8[ENOUGH]|r Trait research: all required traits done (only optional traits remain)",
            "|cCC44CC[LOW LVL]|r Below required level / skill line not maxed",
            "|cEE7777[DO THIS]|r Manually flagged priority",
            "|cFF5555[Mail <=3d]|r Mail expiring soon / expired",
            "|cAAAAAA(Right-click cells or row headers for options)|r",
        }, "\n")
    end

    -- Optional LibExtendedJournal tab registration (uses LEJ's public API without modifying LEJ)
    TryRegisterLEJTab()

    -- Dedicated Gamepad scene & MAIN_MENU_GAMEPAD Journal entry registration
    if UI.InitializeGamepad then
        UI.InitializeGamepad()
    end
end

local function ScheduleDeferredLayoutCheck()
    zo_callLater(function()
        if not UI.IsVisible() then
            CompleteInitialActiveCharReveal()
            return
        end
        local cols = DailyTrackerGridHostHeaderRowColumns
        local w = cols and math.floor(cols:GetWidth() or 0) or 0
        local needRevealRefresh = UI.pendingInitialRevealActiveChar and w > 0 and w ~= UI.initialRevealAppliedWidth
        if (w > 0 and w ~= UI.lastColsWidth) or needRevealRefresh then
            UI.Refresh(false)
        end
        CompleteInitialActiveCharReveal()
    end, 0)
end

local function OpenMountedGrid(targetMode, showStandalone)
    if DT.Trackers and DT.Trackers.SnapshotAll then
        DT.Trackers.SnapshotAll("ui_open")
    end
    if DT.RowBuilder and DT.RowBuilder.InvalidateStickerbookCache then
        DT.RowBuilder.InvalidateStickerbookCache(true)
    end
    MountGridHost(targetMode)
    if showStandalone and DailyTrackerWindow then
        if SCENE_MANAGER and SCENE_MANAGER.ShowTopLevel then
            SCENE_MANAGER:ShowTopLevel(DailyTrackerWindow)
        else
            DailyTrackerWindow:SetHidden(false)
        end
    end
    RequestInitialActiveCharReveal()
    UI.Refresh(false)
    ScheduleDeferredLayoutCheck()
end

TryRegisterLEJTab = function()
    if UI.lejRegistered then return end
    if not LibExtendedJournal or not LibExtendedJournal.RegisterTab then return end
    local settings = DT.DataStore.GetSettings()
    if not settings or not settings.enableLEJTab then return end
    if not DailyTrackerLEJFrame then return end

    UI.lejRegistered = true
    LibExtendedJournal.RegisterTab(LEJ_TAB_NAME, {
        title = "DailyTracker",
        order = 350,
        iconPrefix = "/esoui/art/journal/journal_tabicon_cadwell_",
        control = DailyTrackerLEJFrame,
        settingsPanel = DT.Settings and DT.Settings.panel,
        callbackShow = function()
            windowShowGen = windowShowGen + 1
            if DailyTrackerWindow and not DailyTrackerWindow:IsControlHidden() then
                if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel then
                    SCENE_MANAGER:HideTopLevel(DailyTrackerWindow)
                else
                    DailyTrackerWindow:SetHidden(true)
                end
            end
            OpenMountedGrid("lej", false)
        end,
        callbackHide = CleanupTransientUI,
    })
end

function UI.SaveWindowBounds()
    local win = DailyTrackerWindow
    if not win then return end
    local settings = DT.DataStore.GetSettings()
    if not settings or not settings.window then return end
    local cfg = settings.window
    cfg.left = math.floor(win:GetLeft())
    cfg.top = math.floor(win:GetTop())
    cfg.width = math.floor(win:GetWidth())
    cfg.height = math.floor(win:GetHeight())
end

function UI.OnWindowResized()
    CompleteInitialActiveCharReveal()
    CancelResizeDebounce()
    UI.SaveWindowBounds()
    if not UI.IsVisible() then return end
    local cols = DailyTrackerGridHostHeaderRowColumns
    local w = cols and math.floor(cols:GetWidth() or 0) or 0
    if w > 0 and w == UI.lastColsWidth then
        if ZO_Scroll_UpdateScrollBar and DailyTrackerGridHostScroll then
            ZO_Scroll_UpdateScrollBar(DailyTrackerGridHostScroll)
        end
    else
        UI.Refresh(false)
    end
end

function UI.IsVisible()
    if UI.GamepadIsVisible and UI.GamepadIsVisible() then
        return true
    end
    if DailyTrackerWindow and not DailyTrackerWindow:IsControlHidden() then
        return true
    end
    if IsLEJTabShowing() then
        return true
    end
    return false
end

function UI.ShowWindow()
    if IsGamepadPreferred() then
        UI.GamepadShow()
        return
    end
    if not DailyTrackerWindow then return end
    windowShowGen = windowShowGen + 1
    local showGen = windowShowGen
    local wasLEJShowing = IsLEJTabShowing()
    -- Close LEJ cleanly instead of stealing DailyTrackerGridHost out of a visible LEJ tab
    if wasLEJShowing and SCENE_MANAGER then
        SCENE_MANAGER:ShowBaseScene()
    end

    local function FinishShow()
        if showGen ~= windowShowGen or not DailyTrackerWindow or IsLEJTabShowing() then return end
        OpenMountedGrid("standalone", true)
    end

    if wasLEJShowing then
        zo_callLater(FinishShow, 0)
    else
        FinishShow()
    end
end

function UI.HideWindow()
    if UI.GamepadIsVisible and UI.GamepadIsVisible() and UI.GamepadHide then
        UI.GamepadHide()
        return
    end
    windowShowGen = windowShowGen + 1
    CleanupTransientUI()
    if DailyTrackerWindow then
        if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel then
            SCENE_MANAGER:HideTopLevel(DailyTrackerWindow)
        else
            DailyTrackerWindow:SetHidden(true)
        end
    end
    if IsLEJTabShowing() then
        MountGridHost("lej")
        UI.Refresh(false)
        ScheduleDeferredLayoutCheck()
    end
end

function UI.ToggleWindow()
    if IsGamepadPreferred() then
        if UI.GamepadIsVisible and UI.GamepadIsVisible() then
            UI.GamepadHide()
        else
            UI.GamepadShow()
        end
        return
    end
    -- If currently open inside LEJ, toggle closes LEJ cleanly
    if IsLEJTabShowing() then
        windowShowGen = windowShowGen + 1
        if SCENE_MANAGER then
            SCENE_MANAGER:ShowBaseScene()
        end
        return
    end
    if DailyTrackerWindow and not DailyTrackerWindow:IsControlHidden() then
        UI.HideWindow()
    else
        UI.ShowWindow()
    end
end

function UI.OnRefreshClicked()
    if DT.Trackers and DT.Trackers.SnapshotAll then
        DT.Trackers.SnapshotAll("manual")
    end
    if DT.RowBuilder and DT.RowBuilder.InvalidateStickerbookCache then
        DT.RowBuilder.InvalidateStickerbookCache(false)
    end
    UI.Refresh(false)
end

function UI.OnSettingsClicked()
    if internal.CancelAllDrags then
        internal.CancelAllDrags()
    end
    HideSimpleTooltip()
    ClearMenu()
    if UI.GamepadIsVisible and UI.GamepadIsVisible() and UI.GamepadHide then
        UI.GamepadHide()
    elseif DailyTrackerWindow and not DailyTrackerWindow:IsControlHidden() then
        UI.HideWindow()
    end
    if DT.Settings and DT.Settings.OpenPanel then
        return DT.Settings.OpenPanel() == true
    end
    if DT.Settings and DT.Settings.RefreshHiddenDropdowns then
        DT.Settings.RefreshHiddenDropdowns()
    end
    if LibAddonMenu2 and DT.Settings and DT.Settings.panel then
        LibAddonMenu2:OpenToPanel(DT.Settings.panel)
        return true
    end
    return false
end

function UI.RefreshIfVisible()
    if UI.IsVisible() then
        UI.Refresh(false)
    end
end

function UI.ScrollColumns(delta)
    CompleteInitialActiveCharReveal()
    UI.colOffset = math.max(0, (UI.colOffset or 0) + delta)
    UI.Refresh({ scrollOnly = true })
end

function UI.ScrollTabs(delta)
    UI.tabOffset = math.max(0, (UI.tabOffset or 0) + delta)
    UI.ensureSelectedTabVisible = false
    UI.Refresh(false)
end
