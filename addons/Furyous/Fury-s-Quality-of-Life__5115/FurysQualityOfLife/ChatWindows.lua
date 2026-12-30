-- Fury's Quality of Life - Chat windows (torn-off look, tab menu). Up to three extra windows, each
-- showing one of your chat tabs, that you can move and resize. A window COPIES its tab: it listens to
-- the finished chat lines the game hands out (the same lines the main chat gets, already formatted by
-- the game or by a chat addon) and adds the ones whose channel that tab shows.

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
local GAME_DARK = 0.57          -- how dark the game's background art is, measured on a screenshot

local S                        -- QOL.SV()
local wins = {}                -- [slot] = { top, frame, bg, tabButton, buffer, fade, shown }
local listening = false
local tucked = false            -- the main chat is minimized
local watching = false

-- The main chat's background, for the windows that match it (these and the loot history). Whatever drew
-- it is copied: the game or an addon. The game lets nobody hook a control's setters safely, so while a
-- window matches, the main chat is compared once a second.
local EDGE_FILE, EDGE_SIZE = 256, 32       -- the game's edge art; chat addons keep its measures
local function MainBg() return ZO_ChatWindow:GetNamedChild("Bg") end
local followers = {}                       -- [name] = what to run when the main chat's look changed
local LOOK_EVERY = 1000                    -- ms
local lastLook                             -- what the main chat looked like at the last compare

local function SetArt(bg, center, edge)
    bg:SetCenterTexture(center)
    bg:SetEdgeTexture(edge, EDGE_FILE, EDGE_FILE, EDGE_SIZE)
    bg:SetInsets(EDGE_SIZE, EDGE_SIZE, -EDGE_SIZE, -EDGE_SIZE)
end

function QOL.GameChatArt(bg)
    SetArt(bg, "EsoUI/Art/ChatWindow/chat_BG_center.dds", "EsoUI/Art/ChatWindow/chat_BG_edge.dds")
    bg:SetEdgeColor(1, 1, 1, 1)
end

-- The game hands out the colors of the main chat with its fade already in them, and our windows fade by
-- themselves: without this the fade counted twice while the main chat rested.
local function Unfaded(r, g, b, a)
    local fade = ZO_ChatWindow:GetAlpha()
    if fade < 0.01 then return r, g, b, 1 end
    return r, g, b, zo_min(zo_roundToNearest(a / fade, 0.01), 1)
end

-- Art of another shape is copied as an even background without its edge: a backdrop tells its files and
-- colors, but not how big its edge is.
function QOL.MainChatArt(bg)
    local main = MainBg()
    local center = main:GetCenterTextureFileName()
    if string.find(zo_strlower(center), "chat_bg_center", 1, true) then
        SetArt(bg, center, main:GetEdgeTextureFileName())
        bg:SetEdgeColor(Unfaded(main:GetEdgeColor()))
    else
        bg:SetCenterTexture(center)
        bg:SetEdgeTexture("", 1, 1, 1)
        bg:SetInsets(0, 0, 0, 0)
        bg:SetEdgeColor(0, 0, 0, 0)
    end
    bg:SetCenterColor(Unfaded(main:GetCenterColor()))
end

local function CompareMainChat()
    local main = MainBg()
    local r, g, b, a = Unfaded(main:GetCenterColor())
    local _, _, _, minAlpha, maxAlpha = GetChatContainerColors(1)   -- 1 = the main chat
    local look = table.concat({ main:GetCenterTextureFileName(), main:GetEdgeTextureFileName(),
        r, g, b, a, minAlpha, maxAlpha }, " ")
    if look == lastLook then return end
    lastLook = look
    for _, follow in pairs(followers) do follow() end
end

function QOL.FollowMainChat(name, follow)
    if not follow and not followers[name] then return end
    followers[name] = follow
    EVENT_MANAGER:UnregisterForUpdate(QOL.name .. "MainChatLook")
    if next(followers) then
        EVENT_MANAGER:RegisterForUpdate(QOL.name .. "MainChatLook", LOOK_EVERY, CompareMainChat)
    end
end

-- The drop-down lists in the settings: "None", then your chat tabs A to Z. Filled in place when
-- you arrive in the world (the chat tabs are known by then), so the settings page sees them.
QOL.chatTabChoices = { GetString(SI_FURYSQUALITYOFLIFE_NONE) }
QOL.chatTabValues = { "" }

-- The chat tabs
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

-- History, per account and per tab: { t = time, m = text, r, g, b }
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
local function DropOldLines(list)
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

-- The saved history of every tab is tidied at login and when the windows change, not only for the tabs
-- on show: lines past the hours you keep go, and so does the history of a tab that no window copies
-- any more (a renamed or unpicked tab kept its lines for good before).
local function Prune()
    local all = S.chatHistory and S.chatHistory[GetDisplayName()]
    if not all then return end
    local used = {}
    for slot = 1, SLOTS do
        local tabName = S.chatWinTabs[slot]
        if tabName ~= "" then used[tabName] = true end
    end
    for tabName, list in pairs(all) do
        if used[tabName] then DropOldLines(list) end
        if not used[tabName] or #list == 0 then all[tabName] = nil end
    end
end

-- The game cuts a saved text at 1,999 bytes, in the middle of a color or a link. A line near that shows
-- in the window but is not kept.
local MOST_BYTES = 1900

local function Remember(tabName, text, r, g, b)
    if S.chatWinHours <= 0 or #text > MOST_BYTES then return end
    local list = History(tabName)
    list[#list + 1] = { t = GetTimeStamp(), m = text, r = zo_roundToNearest(r, 0.001), g = zo_roundToNearest(g, 0.001),
        b = zo_roundToNearest(b, 0.001) }
    if #list > MAX_LINES + TRIM_SLACK then DropOldLines(list) end
end

-- The windows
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
    if not S.chatWinMatch then win.bg:SetCenterColor(r, g, b, 1) end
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

-- Scroll bar (works like the main chat's: the bar runs 1 to the line count, the bottom is the top value)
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
    -- Shown from 2 lines on. Counting "fits" by lines missed long lines that wrap onto several rows;
    -- the arrows grey out when there is nothing to scroll.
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
    if shift then
        delta = delta * buffer:GetNumVisibleLines()
    elseif ctrl then
        delta = delta * buffer:GetNumHistoryLines()
    end
    SetScroll(win, win.scroll:GetValue() - delta)
end

-- The scroll bar's handlers (ChatWindows.xml); bar.furyWin is its window. The loot history window
-- uses the same bar with its own handlers and no furyWin, so a bar without one is left alone.
function QOL.ChatBarMoved(bar, value, eventReason)
    if bar.furyWin and eventReason == EVENT_REASON_HARDWARE then SetScroll(bar.furyWin, value) end
end

function QOL.ChatBarWheel(bar, delta, ctrl, shift)
    if bar.furyWin then OnWheel(bar.furyWin, delta, ctrl, shift) end
end

function QOL.ChatBarHover(bar, inside)
    local win = bar.furyWin
    if not win then return end
    if inside then FadeIn(win) else FadeOut(win) end
end

function QOL.ChatBarStep(bar, step)
    if bar.furyWin then SetScroll(bar.furyWin, bar:GetValue() + step) end
end

function QOL.ChatBarEnd(bar)
    if bar.furyWin then ScrollToBottom(bar.furyWin) end
end

local function MakeScrollbar(win, slot)
    local bar = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. slot .. "Scrollbar", win.frame, "FurysQualityOfLife_ChatWinScrollbar")
    bar.furyWin = win
    bar:SetAnchor(TOPRIGHT, win.top, TOPRIGHT, -12, 26)
    bar:SetAnchor(BOTTOMRIGHT, win.top, BOTTOMRIGHT, -12, -40)
    win.scroll = bar
    win.scrollUp = bar:GetNamedChild("ScrollUp")
    win.scrollDown = bar:GetNamedChild("ScrollDown")
    win.scrollEnd = bar:GetNamedChild("ScrollEnd")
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
    QOL.GameChatArt(bg)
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
    -- named, so the tip's own handlers below don't take their place
    tab:SetHandler("OnMouseEnter", function()
        ZO_TabButton_OnMouseEnter(tab)
        FadeIn(win)
    end, "FuryHover")
    tab:SetHandler("OnMouseExit", function()
        ZO_TabButton_OnMouseExit(tab)
        FadeOut(win)
    end, "FuryHover")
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

-- Its opacity comes from the frame, which fades like the main chat. With the fade off the frame stays
-- at the main chat's full opacity, so the background itself takes the resting one.
local function ApplyMatch(win)
    if S.chatWinMatch then
        QOL.MainChatArt(win.bg)
        win.matched = true
    elseif win.matched then
        QOL.GameChatArt(win.bg)
        win.matched = false
    end
    local resting = S.chatWinMatch and not S.chatWinFade
    win.bg:SetAlpha(resting and win.minAlpha / zo_max(win.maxAlpha, 0.01) or 1)
end

-- The game's art fades out at the top and stays see-through, so a darker background is an even black one
-- in its place. It hangs on the window, not on the frame that fades. Made only once it is wanted.
local function ApplyDarkness(win)
    local on = S.chatWinDark > 0 and not S.chatWinMatch
    win.bg:SetHidden(on)
    if not win.dark then
        if not on then return end
        win.dark = WINDOW_MANAGER:CreateControl(win.top:GetName() .. "Dark", win.top, CT_TEXTURE)
        win.dark:SetDrawLayer(DL_BACKGROUND)
        win.dark:SetAnchorFill(win.top)
    end
    win.dark:SetHidden(not on)
    win.dark:SetColor(0, 0, 0, GAME_DARK + (1 - GAME_DARK) * S.chatWinDark / 100)
end

local function ApplyLook(win)
    win.top:SetResizeHandleSize(S.chatWinLock and 0 or 8)
    MatchMainChat(win)
    ApplyMatch(win)
    ApplyDarkness(win)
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
        DropOldLines(list)
        for _, line in ipairs(list) do win.buffer:AddMessage(line.m, line.r, line.g, line.b) end
    end
    ZO_TabButton_Text_RestoreDefaultColors(win.tabButton)
    SyncScroll(win)
end

-- New chat lines
-- Whether a chat tab shows this category, asked once per line. The first ask also keeps the line
-- for that tab.
local function TabShows(done, tabName, category, message, r, g, b)
    local shows = done[tabName]
    if shows ~= nil then return shows end
    local index = TabIndex(tabName)
    shows = index ~= nil and IsChatContainerTabCategoryEnabled(PRIMARY, index, category)
    done[tabName] = shows
    if shows then Remember(tabName, message, r, g, b) end
    return shows
end

local function OnLine(message, category, _, _, _, _, overrideColorDef)
    if not category or not message or message == "" then return end   -- lines with no channel go nowhere
    local r, g, b
    if overrideColorDef then
        r, g, b = overrideColorDef:UnpackRGB()
    else
        r, g, b = GetChatCategoryColor(category)
    end
    local done = {}
    for slot = 1, SLOTS do
        local tabName = S.chatWinTabs[slot]
        if tabName ~= "" and TabShows(done, tabName, category, message, r, g, b) then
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

local function Listen(on)
    if on == listening then return end
    listening = on
    if on then
        CHAT_ROUTER:RegisterCallback("FormattedChatMessage", OnLine)
    else
        CHAT_ROUTER:UnregisterCallback("FormattedChatMessage", OnLine)
    end
end

local function ApplyLooks()
    for _, win in pairs(wins) do
        if win.shown then ApplyLook(win) end
    end
end

-- Switches and buttons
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
    QOL.FollowMainChat("chatWindows", any and S.chatWinMatch and ApplyLooks or nil)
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
