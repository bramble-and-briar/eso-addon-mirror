-- Fury's Quality of Life - Chat windows (2026.12.11.05; 2026.12.11.07: torn-off look, tab menu)
-- Up to three extra windows, each showing one of your chat tabs, that you can move and resize.
-- A window COPIES its tab: it listens to the finished chat lines the game hands out (the same lines
-- the main chat gets, already formatted by the game or by a chat addon) and adds the ones whose
-- channel that tab shows. Nothing in the game's own chat is moved, hooked or changed, so the main
-- chat and any chat addon keep working as they are.
-- History: each tab's lines are kept for the hours you pick (1,000 lines at most per tab, per account)
-- and put back in the window after a reload or login.
-- 2026.12.14.02 (Albert: "add a scroll bar and a jump to bottom button"): the game's own chat scroll bar
-- (ChatWindows.xml, same art and sizes), with its jump to bottom arrow. Like the main chat, the tab turns
-- gold when lines come in while you are scrolled up, and the bar hides when every line fits.
-- 2026.12.11.07 (Albert: "look torn off the game's main window"): the game's own tab button on top,
-- the main chat's background color, opacity and font size, read again each time you hover a window.
-- Right-click the tab for the game's own tab menu (Create New Tab, Options...) for that tab.
-- Off means off: nothing is made or registered until the switch is first turned on.
-- 2026.12.12.09 (Albert: "make them stay in the background when other windows are opened like the
-- main chat window does"): the windows no longer belong to the game screen only. Like the main
-- chat they stay up behind menus (inventory, map, settings), and hide only while the main chat is
-- minimized. 2026.12.12.15: they followed the game's "minimize the chat" scenes (the Esc menu is
-- one), but Albert's main chat stays up there, so they now follow the main chat itself: hidden
-- while it is minimized, back when it comes back.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "ChatWin"
local SLOTS = 3
local MAX_LINES = 1000         -- per tab: the window's buffer and the saved history (1000 = the most a chat box holds)
local TRIM_SLACK = 50          -- saved history trims in steps of this many lines, not on every new line
local PRIMARY = 1              -- the main chat (the only chat container the game keeps)
local FADE_DELAY = 3000        -- the background fades this long after the mouse leaves
local FADE_TIME = 350
local LINE_FADE_BEGIN, LINE_FADE_TIME = 25, 2   -- the same as the game's chat
local TAB_ALERT_COLOR = ZO_SECOND_CONTRAST_TEXT  -- the main chat's "new lines below" tab color
local W, H = 420, 200

local S                        -- QOL.SV()
local wins = {}                -- [slot] = { top, frame, bg, tabButton, buffer, fade, shown }
local listening = false
local tucked = false            -- the main chat is minimized
local watching = false

-- The drop-down lists in the settings: "None", then your chat tabs A to Z. Filled in place when
-- you arrive in the world (the chat tabs are known by then), so the settings page sees them.
QOL.chatTabChoices = { GetString(SI_FURYSQUALITYOFLIFE_NONE) }
QOL.chatTabValues = { "" }

------------------------------------------------------------------------------
-- The chat tabs
------------------------------------------------------------------------------
local function TabIndex(name)
    for i = 1, GetNumChatContainerTabs(PRIMARY) do
        local tabName, _, _, isCombatLog = GetChatContainerTabInfo(PRIMARY, i)
        if tabName == name and not isCombatLog then return i end
    end
end

function QOL.FillChatTabChoices()
    local names = {}
    for i = 1, GetNumChatContainerTabs(PRIMARY) do
        local tabName, _, _, isCombatLog = GetChatContainerTabInfo(PRIMARY, i)
        if not isCombatLog and tabName ~= "" then names[#names + 1] = tabName end
    end
    table.sort(names, function(a, b) return zo_strlower(a) < zo_strlower(b) end)
    local choices, values = QOL.chatTabChoices, QOL.chatTabValues
    for i = #choices, 2, -1 do choices[i] = nil; values[i] = nil end
    for _, tabName in ipairs(names) do
        choices[#choices + 1] = tabName
        values[#values + 1] = tabName
    end
end

------------------------------------------------------------------------------
-- History, per account and per tab: { t = time, m = text, r, g, b }
------------------------------------------------------------------------------
local function History(tabName)
    S.chatHistory = S.chatHistory or {}
    local account = GetDisplayName()
    S.chatHistory[account] = S.chatHistory[account] or {}
    local list = S.chatHistory[account][tabName]
    if not list then
        list = {}
        S.chatHistory[account][tabName] = list
    end
    return list
end

-- Drops what is older than the hours you keep, and anything past the line cap.
local function Trim(list)
    local oldest = GetTimeStamp() - S.chatWinHours * 3600
    local drop = 0
    for i = 1, #list do
        if list[i].t < oldest then drop = i else break end
    end
    drop = zo_max(drop, #list - MAX_LINES)
    if drop > 0 then
        local kept = {}
        for i = drop + 1, #list do kept[#kept + 1] = list[i] end
        for i = 1, #list do list[i] = kept[i] end
    end
end

-- 2026.12.21.05: the saved history of every tab is tidied at login and when the windows change, not
-- only for the tabs on show: lines past the hours you keep go, and so does the history of a tab that
-- no window copies any more (a renamed or unpicked tab kept its lines for good before).
local function Prune()
    local all = S.chatHistory and S.chatHistory[GetDisplayName()]
    if not all then return end
    local used = {}
    for slot = 1, SLOTS do
        local tabName = S.chatWinTabs[slot]
        if tabName ~= "" then used[tabName] = true end
    end
    for tabName, list in pairs(all) do
        if used[tabName] then Trim(list) end
        if not used[tabName] or #list == 0 then all[tabName] = nil end
    end
end

local function Remember(tabName, text, r, g, b)
    if S.chatWinHours <= 0 then return end
    local list = History(tabName)
    list[#list + 1] = { t = GetTimeStamp(), m = text, r = zo_roundToNearest(r, 0.001), g = zo_roundToNearest(g, 0.001), b = zo_roundToNearest(b, 0.001) }
    if #list > MAX_LINES + TRIM_SLACK then Trim(list) end
end

------------------------------------------------------------------------------
-- The windows
------------------------------------------------------------------------------
local function DefaultSpot(slot)
    return GuiRoot:GetWidth() - W - 40, 120 + (slot - 1) * (H + 40)
end

local function Spot(slot)
    S.chatWinSpots = S.chatWinSpots or {}
    local spot = S.chatWinSpots[slot]
    if not spot then
        local x, y = DefaultSpot(slot)
        spot = { x = x, y = y, w = W, h = H }
        S.chatWinSpots[slot] = spot
    end
    return spot
end

local function Save(slot)
    local win = wins[slot]
    local spot = Spot(slot)
    spot.x, spot.y = zo_round(win.top:GetLeft()), zo_round(win.top:GetTop())
    spot.w, spot.h = zo_round(win.top:GetWidth()), zo_round(win.top:GetHeight())
end

local function Place(slot)
    local win, spot = wins[slot], Spot(slot)
    win.top:ClearAnchors()
    win.top:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    win.top:SetDimensions(spot.w, spot.h)
end

-- The main chat's look: background color, faded and full opacity, font (the game's chat font size).
local function MatchMainChat(win)
    local r, g, b, minAlpha, maxAlpha = GetChatContainerColors(PRIMARY)
    win.bg:SetCenterColor(r, g, b, 1)
    win.minAlpha, win.maxAlpha = minAlpha, maxAlpha
    win.fade:SetMinMaxAlpha(minAlpha, maxAlpha)
    local font = CHAT_SYSTEM.primaryContainer:GetChatFontFormatString(GetChatFontSize())
    if font ~= win.font then
        win.font = font
        win.buffer:SetFont(font)
    end
end

local function FadeIn(win)
    MatchMainChat(win)
    win.fade:FadeIn(0, FADE_TIME)
    win.buffer:ShowFadedLines()
end

local function FadeOut(win)
    if S.chatWinFade and not MouseIsOver(win.top) then
        win.fade:FadeOut(FADE_DELAY, FADE_TIME)
    end
end

-- Right-click the tab: the game's own menu for that chat tab.
local function TabMenu(win)
    local index = TabIndex(win.tab)
    if index then CHAT_SYSTEM.primaryContainer:ShowContextMenu(index) end
end

------------------------------------------------------------------------------
-- Scroll bar (works like the main chat's: the bar runs 1 to the line count, the bottom is the top value)
------------------------------------------------------------------------------
local function ButtonState(button, disabled)
    if disabled then return BSTATE_DISABLED, true end
    local state = button:GetState()
    if state == BSTATE_DISABLED or state == BSTATE_DISABLED_PRESSED then return BSTATE_NORMAL, false end
    return state, false
end

local function IsScrolledUp(win)
    local _, max = win.scroll:GetMinMax()
    return win.scroll:GetValue() < max
end

local function UpdateScrollButtons(win)
    local bar = win.scroll
    local max = win.buffer:GetNumHistoryLines()
    local value = zo_round(bar:GetValue())
    local enabled = max > 1
    if not enabled then
        bar:SetMinMax(0, 1)
        bar:SetValue(1)
    end
    bar:SetEnabled(enabled)
    local downDisabled = not enabled or value == max
    win.scrollUp:SetState(ButtonState(win.scrollUp, not enabled or value == 1))
    win.scrollDown:SetState(ButtonState(win.scrollDown, downDisabled))
    win.scrollEnd:SetState(ButtonState(win.scrollEnd, downDisabled))
end

local function SyncScroll(win)
    local buffer = win.buffer
    local max = buffer:GetNumHistoryLines()
    win.scroll:SetMinMax(1, max)
    win.scroll:SetValue(max - buffer:GetScrollPosition())
    -- 2026.12.14.09: shown from 2 lines on. Counting "fits" by lines missed long lines that wrap onto
    -- several rows (Albert's Tells window had no bar); the arrows grey out when there is nothing to scroll.
    win.scroll:SetHidden(max < 2)
    UpdateScrollButtons(win)
end

local function SetScroll(win, value)
    local max = win.buffer:GetNumHistoryLines()
    value = zo_clamp(value, 1, zo_max(max, 1))
    win.scroll:SetValue(value)
    win.buffer:SetScrollPosition(zo_max(max - value, 0))
    UpdateScrollButtons(win)
    if not IsScrolledUp(win) then ZO_TabButton_Text_RestoreDefaultColors(win.tabButton) end
end

local function ScrollToBottom(win)
    SetScroll(win, win.buffer:GetNumHistoryLines())
end

-- Mouse wheel over the text or the bar: one line, Shift a page, Ctrl all the way.
local function OnWheel(win, delta, ctrl, shift)
    local buffer = win.buffer
    if shift then delta = delta * buffer:GetNumVisibleLines() elseif ctrl then delta = delta * buffer:GetNumHistoryLines() end
    SetScroll(win, win.scroll:GetValue() - delta)
end

local function MakeScrollbar(win, slot)
    local bar = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. slot .. "Scrollbar", win.frame, "FurysQualityOfLife_ChatWinScrollbar")
    bar:SetAnchor(TOPRIGHT, win.top, TOPRIGHT, -12, 26)
    bar:SetAnchor(BOTTOMRIGHT, win.top, BOTTOMRIGHT, -12, -40)
    bar:SetHandler("OnValueChanged", function(_, value, eventReason)
        if eventReason == EVENT_REASON_HARDWARE then SetScroll(win, value) end
    end)
    bar:SetHandler("OnMouseWheel", function(_, delta, ctrl, _, shift) OnWheel(win, delta, ctrl, shift) end)
    bar:SetHandler("OnMouseEnter", function() FadeIn(win) end)
    bar:SetHandler("OnMouseExit", function() FadeOut(win) end)
    win.scroll = bar
    win.scrollUp = bar:GetNamedChild("ScrollUp")
    win.scrollDown = bar:GetNamedChild("ScrollDown")
    win.scrollEnd = bar:GetNamedChild("ScrollEnd")
    win.scrollUp:SetHandler("OnMouseDown", function() SetScroll(win, bar:GetValue() - 1) end)
    win.scrollDown:SetHandler("OnMouseDown", function() SetScroll(win, bar:GetValue() + 1) end)
    win.scrollEnd:SetHandler("OnMouseDown", function() ScrollToBottom(win) end)
    for _, button in ipairs({ win.scrollUp, win.scrollDown, win.scrollEnd }) do
        button:SetHandler("OnMouseEnter", function() FadeIn(win) end)
        button:SetHandler("OnMouseExit", function() FadeOut(win) end)
    end
end

local function Make(slot)
    if wins[slot] then return wins[slot] end
    local T = QOL.Theme
    local win = {}
    wins[slot] = win
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. slot)
    win.top = top
    top:SetClampedToScreen(true)
    top:SetMouseEnabled(true)
    top:SetDrawTier(DT_LOW)            -- behind menus, like the main chat
    top:SetDrawLayer(DL_BACKGROUND)
    top:SetHidden(true)
    top:SetDimensionConstraints(200, 100, 1200, 900)
    top:SetHandler("OnResizeStop", function()
        Save(slot)
        SyncScroll(win)
    end)
    top:SetHandler("OnMoveStop", function() Save(slot) end)
    top:SetHandler("OnMouseEnter", function() FadeIn(win) end)
    top:SetHandler("OnMouseExit", function() FadeOut(win) end)

    -- The frame (background and tab) fades together, like the main chat.
    local frame = WINDOW_MANAGER:CreateControl(NAME .. slot .. "Frame", top, CT_CONTROL)
    frame:SetAnchorFill(top)
    local bg = WINDOW_MANAGER:CreateControl(NAME .. slot .. "Bg", frame, CT_BACKDROP)
    bg:SetAnchorFill(frame)
    bg:SetEdgeTexture("EsoUI/Art/ChatWindow/chat_BG_edge.dds", 256, 256, 32)
    bg:SetCenterTexture("EsoUI/Art/ChatWindow/chat_BG_center.dds")
    bg:SetInsets(32, 32, -32, -32)
    win.bg = bg
    win.fade = ZO_AlphaAnimation:New(frame)
    win.frame = frame

    -- The tab on top: the game's own tab button, so it looks torn off the main chat.
    -- Drag it to move the window; right-click it for the game's tab menu.
    local tab = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. slot .. "Tab", frame, "ZO_ResizableTextTabButton")
    ZO_TabButton_Text_Initialize(tab, "SimpleText", "")
    ZO_TabButton_Select(tab, "preventcall")
    tab:SetMouseEnabled(true)
    tab:SetAnchor(BOTTOMLEFT, top, TOPLEFT, 14, 4)
    tab:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not S.chatWinLock then
            top:SetMovable(true)
            top:StartMoving()
        end
    end)
    tab:SetHandler("OnMouseUp", function(_, button, upInside)
        top:StopMovingOrResizing()
        top:SetMovable(false)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then TabMenu(win) end
    end)
    tab:SetHandler("OnMouseEnter", function()
        ZO_TabButton_OnMouseEnter(tab)
        FadeIn(win)
    end)
    tab:SetHandler("OnMouseExit", function()
        ZO_TabButton_OnMouseExit(tab)
        FadeOut(win)
    end)
    T.Tip(tab, function()
        return S.chatWinLock and (GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_A))
            or GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_A_2)
    end)
    win.tabButton = tab

    -- The game's own chat text box: chat font, links (items, names, achievements), line fade.
    local buffer = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. slot .. "Buffer", top, "ZO_KeyboardChatBuffer")
    buffer:SetLinkEnabled(true)
    buffer:SetMaxHistoryLines(MAX_LINES)
    buffer:SetAnchor(TOPLEFT, top, TOPLEFT, 14, 8)
    buffer:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -30, -10)   -- room for the scroll bar
    buffer:SetHandler("OnMouseWheel", function(_, delta, ctrl, _, shift) OnWheel(win, delta, ctrl, shift) end)
    buffer:SetHandler("OnMouseEnter", function() FadeIn(win) end)
    buffer:SetHandler("OnMouseExit", function() FadeOut(win) end)
    win.buffer = buffer
    MakeScrollbar(win, slot)

    Place(slot)
    SyncScroll(win)
    return win
end

local function ApplyLook(win)
    win.top:SetResizeHandleSize(S.chatWinLock and 0 or 8)
    MatchMainChat(win)
    if S.chatWinFade then
        win.buffer:SetLineFade(LINE_FADE_BEGIN, LINE_FADE_TIME)
        FadeOut(win)
    else
        win.buffer:SetLineFade(0, 0)
        win.buffer:ShowFadedLines()
        win.fade:Stop()
        win.frame:SetAlpha(win.maxAlpha)
    end
end

local function Apply(win)
    win.top:SetHidden(not win.shown or tucked)
end

-- Hidden while the main chat is minimized, shown again when it comes back.
local function Follow()
    tucked = CHAT_SYSTEM:IsMinimized() == true
    for _, win in pairs(wins) do Apply(win) end
end

local function Watch()
    if watching then return end
    watching = true
    SecurePostHook(CHAT_SYSTEM, "Minimize", Follow)
    SecurePostHook(CHAT_SYSTEM, "Maximize", Follow)
    tucked = CHAT_SYSTEM:IsMinimized() == true
end

local function Show(win, on)
    if on then Watch() end
    win.shown = on
    Apply(win)
    if on then SyncScroll(win) end
end

-- Fills a window with its tab's history.
local function Fill(slot)
    local win, tabName = wins[slot], S.chatWinTabs[slot]
    win.tab = tabName
    ZO_TabButton_Text_SetText(win.tabButton, tabName)
    win.buffer:Clear()
    if S.chatWinHours > 0 then
        local list = History(tabName)
        Trim(list)
        for _, line in ipairs(list) do win.buffer:AddMessage(line.m, line.r, line.g, line.b) end
    end
    ZO_TabButton_Text_RestoreDefaultColors(win.tabButton)
    SyncScroll(win)
end

------------------------------------------------------------------------------
-- New chat lines
------------------------------------------------------------------------------
local function OnLine(message, category, _, _, _, _, overrideColorDef)
    if not category or not message or message == "" then return end   -- lines with no channel go nowhere
    local r, g, b
    if overrideColorDef then r, g, b = overrideColorDef:UnpackRGB() else r, g, b = GetChatCategoryColor(category) end
    local done = {}
    for slot = 1, SLOTS do
        local tabName = S.chatWinTabs[slot]
        if tabName ~= "" then
            local shows = done[tabName]
            if shows == nil then
                local index = TabIndex(tabName)
                shows = index ~= nil and IsChatContainerTabCategoryEnabled(PRIMARY, index, category)
                done[tabName] = shows
                if shows then Remember(tabName, message, r, g, b) end
            end
            if shows then
                local win = wins[slot]
                win.buffer:AddMessage(message, r, g, b)
                SyncScroll(win)
                if IsScrolledUp(win) then
                    ZO_TabButton_Text_SetTextColor(win.tabButton, TAB_ALERT_COLOR)
                    ZO_TabButton_Text_AllowColorChanges(win.tabButton, false)
                end
            end
        end
    end
end

local function Listen(on)
    if on == listening then return end
    listening = on
    if on then
        CHAT_ROUTER:RegisterCallback("FormattedChatMessage", OnLine)
    else
        CHAT_ROUTER:UnregisterCallback("FormattedChatMessage", OnLine)
    end
end

------------------------------------------------------------------------------
-- Switches and buttons
------------------------------------------------------------------------------
function QOL.RefreshChatWindows()
    local any = false
    for slot = 1, SLOTS do
        local tabName = S.chatWinTabs[slot]
        local on = S.chatWindows and tabName ~= ""
        if on then
            any = true
            local win = Make(slot)
            if win.tab ~= tabName then Fill(slot) end
            ApplyLook(win)
            Show(win, true)
        elseif wins[slot] then
            Show(wins[slot], false)
        end
    end
    Listen(any)
    if S.chatWinHours <= 0 and S.chatHistory then S.chatHistory[GetDisplayName()] = nil end
    Prune()
end

-- The hours slider: trims at once, and a window that just got history back is filled again.
function QOL.SetChatWinHours(value)
    S.chatWinHours = value
    for slot = 1, SLOTS do
        if wins[slot] then wins[slot].tab = nil end
    end
    QOL.RefreshChatWindows()
end

function QOL.ResetChatWindowSpots()
    S.chatWinSpots = {}
    for slot = 1, SLOTS do
        if wins[slot] then Place(slot) end
    end
end

function QOL.InitChatWindows()
    S = QOL.SV()
    -- The tab names are read when you arrive, for the settings lists and the windows.
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        QOL.FillChatTabChoices()
        if S.chatWindows then QOL.RefreshChatWindows() else Prune() end
    end)
end
