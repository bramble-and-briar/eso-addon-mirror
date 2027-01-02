-- Fury's Quality of Life - Chat windows, the tabs: a tab dragged off the main chat becomes a window and
-- leaves the main chat; dragged back, or put back from its menu, it is a tab again. The game keeps the
-- tab with its channels all the time, it is only hidden there. ChatWindows.lua draws the windows.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "ChatTabs"
local PRIMARY = 1              -- the main chat
local AWAY = 40                -- a tab is off the main chat this far outside it
local GRIP_X, GRIP_Y = 40, 12  -- where the mouse holds the new window: on its tab
local EVERY = 20               -- ms between two looks at the mouse while a tab is dragged

local S                        -- QOL.SV()
local held                     -- the tab under the pressed mouse: { name, slot, chat = where the main chat was }
local carried                  -- the window dragged by its tab: { left = it was outside the main chat }
local outline, glow            -- the frames shown while dragging
local wired = {}               -- [tab button] = true: it can be dragged off
local hidden = {}              -- [tab button] = true: hidden by us
local shifted = {}             -- [tab button] = { was = its anchor, now = ours }
local present = {}             -- [name] = true: the main chat's tabs at the last look
local watching = false
local busy = false             -- the whole row is being changed by us

local function Main() return CHAT_SYSTEM.primaryContainer end

local function NameOf(tab)
    return (GetChatContainerTabInfo(PRIMARY, tab.index))
end

-- The tab buttons of the main chat from left to right, the "+" last.
local function Buttons()
    local list = {}
    for _, window in ipairs(Main().windows or {}) do list[#list + 1] = window.tab end
    return list
end

local function IsOff(name)
    return S.chatWindows and S.chatWinTorn ~= nil and S.chatWinTorn[name] == true
end

local function SlotOf(name)
    for slot, shown in ipairs(S.chatWinTabs) do
        if shown == name then return slot end
    end
end

-- The window that shows this tab already, or the first free one, or one more.
local function SlotFor(name)
    return SlotOf(name) or SlotOf("") or #S.chatWinTabs + 1
end

-- The main chat's row of tabs
local function AnchorOf(tab)
    local _, point, to, toPoint, x, y = tab:GetAnchor(0)
    return { point = point, to = to, toPoint = toPoint, x = x, y = y }
end

local function SetAnchorOf(tab, anchor)
    tab:ClearAnchors()
    tab:SetAnchor(anchor.point, anchor.to, anchor.toPoint, anchor.x, anchor.y)
end

local function Shift(tab, was, now)
    shifted[tab] = { was = was, now = now }
    SetAnchorOf(tab, now)
end

-- Back to how the game had the row. A tab the game has placed anew since then is left alone.
local function Restore()
    for tab, move in pairs(shifted) do
        local anchor = AnchorOf(tab)
        if anchor.to == move.now.to and anchor.x == move.now.x then SetAnchorOf(tab, move.was) end
    end
    for tab in pairs(hidden) do tab:SetHidden(false) end
    shifted, hidden = {}, {}
end

-- Closes the gaps of the hidden tabs. The game hangs a tab on the one before it, or all of them on the
-- chat window: in the first case the next tab takes the hidden one's place, in the second all move up.
local function CloseGaps(tabs)
    local before, beforeWas
    local gap = 0
    for _, tab in ipairs(tabs) do
        local was = AnchorOf(tab)
        local hangs = before and was.to == before
        local beside = before and was.to == beforeWas.to
        if hangs and hidden[before] then
            Shift(tab, was, AnchorOf(before))
        elseif beside then
            if hidden[before] then gap = gap + was.x - beforeWas.x end
            if gap > 0 then
                Shift(tab, was, { point = was.point, to = was.to, toPoint = was.toPoint, x = was.x - gap, y = was.y })
            end
        end
        before, beforeWas = tab, was
    end
end

local function HideTabs()
    Restore()
    local any = false
    local tabs = Buttons()
    for _, tab in ipairs(tabs) do
        if IsOff(NameOf(tab)) then
            any = true
            hidden[tab] = true
            tab:SetHidden(true)
        end
    end
    if not any then return end
    local more = Main().newWindowTab
    if more then tabs[#tabs + 1] = more end
    CloseGaps(tabs)
end

local function FirstTab()
    for _, tab in ipairs(Buttons()) do
        if not hidden[tab] then return tab end
    end
end

-- The main chat never stays on a tab that is off it.
local function LeaveHiddenTab()
    local buffer = Main().currentBuffer
    local tab = buffer and buffer:GetParent().tab
    if not tab or not hidden[tab] then return end
    local first = FirstTab()
    if first then Main():HandleTabClick(first) end
end

local function NoteTabs()
    present = {}
    for _, tab in ipairs(Buttons()) do present[NameOf(tab)] = true end
end

-- The frames
local function Frame(name)
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. name)
    top:SetClampedToScreen(true)
    top:SetDrawTier(DT_HIGH)
    top:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl(NAME .. name .. "Bg", top, CT_BACKDROP)
    bg:SetAnchorFill(top)
    bg:SetCenterColor(0, 0, 0, 0.35)
    bg:SetEdgeTexture("", 1, 1, 2)
    bg:SetEdgeColor(ZO_SELECTED_TEXT:UnpackRGB())
    return top
end

local function PlaceOf(chat)
    return { left = chat:GetLeft(), right = chat:GetRight(), top = chat:GetTop(), bottom = chat:GetBottom() }
end

local function OverMainChat(margin, place)
    local x, y = GetUIMousePosition()
    place = place or PlaceOf(ZO_ChatWindow)
    return x > place.left - margin and x < place.right + margin and y > place.top - margin and y < place.bottom + margin
end

-- The game moves the whole chat along with a dragged tab: it stays where it was.
local function KeepChat()
    local chat, was = ZO_ChatWindow, held.chat
    if zo_abs(chat:GetLeft() - was.left) < 1 and zo_abs(chat:GetTop() - was.top) < 1 then return end
    chat:StopMovingOrResizing()
    SetAnchorOf(chat, was.anchor)
    held.moved = true
end

-- The game saves the chat's spot when a move ends, so it gets the old one.
local function SaveChatSpot()
    local Save = ZO_ChatWindow:GetHandler("OnMoveStop")
    if Save then Save(ZO_ChatWindow) end
end

-- A tab dragged off
local function WhileHeld()
    KeepChat()
    local away = not OverMainChat(AWAY, held.chat)
    outline:SetHidden(not away)
    if not away then return end
    local x, y = GetUIMousePosition()
    outline:ClearAnchors()
    outline:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - GRIP_X, y + GRIP_Y)
end

local function TakeOff(tab, x, y)
    S.chatWinTabs[tab.slot] = tab.name
    S.chatWinTorn = S.chatWinTorn or {}
    S.chatWinTorn[tab.name] = true
    local spot = QOL.ChatWindowSpot(tab.slot)
    spot.x, spot.y = zo_round(x), zo_round(y)
    QOL.RefreshChatWindows()
    QOL.PlaceChatWindows()
end

local function LetGo(_, button)
    if not held or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    KeepChat()
    local tab = held
    held = nil
    if tab.moved then zo_callLater(SaveChatSpot, 0) end
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GLOBAL_MOUSE_UP)
    if outline:IsHidden() then return end
    outline:SetHidden(true)
    local x, y = outline:GetLeft(), outline:GetTop()
    -- after the game's own work on the released tab
    zo_callLater(function() TakeOff(tab, x, y) end, 0)
end

-- The first tab stays: dragging it moves the whole chat, the game's own way, and there is no other place to grab it by.
-- The game's combat log is no chat tab a window could copy.
local function CanTakeOff(tab, name)
    return tab ~= FirstTab() and QOL.ChatTabIndex(name) ~= nil
end

local function Hold(tab, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT or not S.chatWindows then return end
    local name = NameOf(tab)
    if not CanTakeOff(tab, name) then return end
    outline = outline or Frame("Outline")
    outline:SetHidden(true)
    held = { name = name, slot = SlotFor(name), chat = PlaceOf(ZO_ChatWindow) }
    held.chat.anchor = AnchorOf(ZO_ChatWindow)
    local spot = QOL.ChatWindowSpot(held.slot)
    outline:SetDimensions(spot.w, spot.h)
    EVENT_MANAGER:RegisterForUpdate(NAME, EVERY, WhileHeld)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GLOBAL_MOUSE_UP, LetGo)
end

-- Once per button: the game uses its tab buttons again.
local function WireTab(tab)
    if wired[tab] then return end
    wired[tab] = true
    tab:SetHandler("OnMouseDown", Hold, "FuryTakeOff")
end

local function Wire()
    for _, tab in ipairs(Buttons()) do WireTab(tab) end
end

-- A window dragged back
local function WhileCarried()
    local over = OverMainChat(0)
    if not over then carried.left = true end
    glow:SetHidden(not over or not carried.left)
end

function QOL.CarryChatTab()
    if not glow then
        glow = Frame("Glow")
        glow:SetAnchorFill(ZO_ChatWindow)
    end
    carried = { left = false }
    WhileCarried()
    EVENT_MANAGER:RegisterForUpdate(NAME, EVERY, WhileCarried)
end

function QOL.PutChatTabBack(name)
    local slot = SlotOf(name)
    if slot then S.chatWinTabs[slot] = "" end
    if S.chatWinTorn then S.chatWinTorn[name] = nil end
    QOL.RefreshChatWindows()
    for _, tab in ipairs(Buttons()) do
        if NameOf(tab) == name then Main():HandleTabClick(tab) end
    end
end

function QOL.DropChatTab(name)
    if not carried then return end
    carried = nil
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    if glow:IsHidden() then return end
    glow:SetHidden(true)
    QOL.PutChatTabBack(name)
end

-- A tab renamed or removed in the game's menu: its window goes along.
local function Gone(slot)
    local name = S.chatWinTabs[slot]
    return present[name] and not QOL.ChatTabIndex(name)
end

local function OnRename(_, _, newName)
    if busy then return end
    for slot, name in ipairs(S.chatWinTabs) do
        if Gone(slot) then
            S.chatWinTabs[slot] = newName
            if IsOff(name) then S.chatWinTorn[newName] = true end
        end
    end
    QOL.RefreshChatWindows()
end

local function OnRemove()
    if busy then return end
    for slot, name in ipairs(S.chatWinTabs) do
        if Gone(slot) and IsOff(name) then S.chatWinTabs[slot] = "" end
    end
    shifted = {}               -- the row is another one now
    if Main().PerformLayout then Main():PerformLayout() end
    QOL.RefreshChatWindows()
end

local function Follow(method, After)
    if Main()[method] then SecurePostHook(Main(), method, After) end
end

local function Watch()
    if watching then return end
    watching = true
    Follow("PerformLayout", function()
        if busy then return end
        Wire()
        HideTabs()
    end)
    Follow("SetTabName", OnRename)
    Follow("RemoveWindow", OnRemove)
end

-- Runs Change, which renames, adds and removes tabs of the main chat; no window goes along with a tab meanwhile.
function QOL.ChangeChatTabs(Change)
    Restore()
    busy = true
    Change()
    busy = false
    if Main().PerformLayout then Main():PerformLayout() end
    QOL.RefreshChatWindows()
end

-- A tab is off the main chat only while a window shows it.
local function ForgetClosed()
    for name in pairs(S.chatWinTorn or {}) do
        if not SlotOf(name) then S.chatWinTorn[name] = nil end
    end
end

-- Run whenever the windows changed (ChatWindows.lua).
function QOL.ArrangeChatTabs()
    S = QOL.SV()
    ForgetClosed()
    if not S.chatWindows and not watching then return end
    Watch()
    Wire()
    if next(hidden) and Main().PerformLayout then
        Restore()
        Main():PerformLayout()
    end
    HideTabs()
    LeaveHiddenTab()
    NoteTabs()
    QOL.FillChatTabChoices()
end
