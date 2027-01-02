-- Fury's Quality of Life - the look of the main chat window while our own chat is on: how big it can be, how its text and
-- background fade, how dark the background is. Used by OwnChat.lua.

local QOL = FurysQualityOfLife
local Look = {}
QOL.ChatLook = Look

QOL.CHAT_STAY_MIN, QOL.CHAT_STAY_MAX, QOL.CHAT_FADE_MAX = 5, 600, 30     -- seconds, the ends of the sliders
QOL.GAME_CHAT_STAY, QOL.GAME_CHAT_FADE = 25, 2                          -- seconds, how the game fades a line
local MOST_OF_SCREEN = 0.95     -- the game stops the chat at a small size
local NEVER_MS = 24 * 3600 * 1000                                       -- a day: the background doesn't fade
local WAKE_MS, WAKE_TRIES = 500, 60
local FIT = { 3, 21, -4, -13 }  -- the game's background reaches behind the tabs and past the window: in by this much
local GAME_DARK = 0.57          -- how dark the game's background art is, as in ChatWindows.lua

local S                         -- QOL.SV()

-- Menus
-- The game tucks the chat away on some screens (the Esc menu, Settings, Champion Points) with one fragment they share.
-- With the switch on, that fragment comes and goes without touching the chat.
local hooked = false
function QOL.RefreshChatInMenus()
    if hooked or not S.chatInMenus or not S.ownChat then return end
    hooked = true
    ZO_PreHook(MINIMIZE_CHAT_FRAGMENT, "Show", function(fragment)
        if not S.chatInMenus or not S.ownChat then return false end
        fragment:OnShown()
        return true
    end)
end

-- How pChat faded its lines and how dark it made the background. Taken out of `later`, so it happens once.
function Look.TakeOver()
    local later = S.chatLook and S.chatLook.later
    if later and later.chatMinimizedInMenus ~= nil then
        S.chatInMenus = not later.chatMinimizedInMenus
        later.chatMinimizedInMenus = nil
    end
    if later and later.chatSyncConfig ~= nil then
        S.chatSame = later.chatSyncConfig
        later.chatSyncConfig = nil
    end
    if later and later.chatScrolledUpWarning ~= nil then
        S.chatNewLines = later.chatScrolledUpWarning
        later.chatScrolledUpWarning = nil
    end
    if later and later.windowDarkness then
        S.chatDark = zo_clamp((later.windowDarkness - 1) * 10, 0, 100)
        later.windowDarkness = nil
    end
    if not later or not later.chatTextFadeBegin then return end
    S.chatTextFade = not later.alwaysShowChat
    S.chatTextStay = zo_clamp(later.chatTextFadeBegin, QOL.CHAT_STAY_MIN, QOL.CHAT_STAY_MAX)
    S.chatTextFadeTime = zo_clamp(later.chatTextFadeDuration or S.chatTextFadeTime, 0, QOL.CHAT_FADE_MAX)
    later.alwaysShowChat, later.chatTextFadeBegin, later.chatTextFadeDuration = nil, nil, nil
end

-- The main chat's background. What was there before is kept, for when the slider goes back to 0. Above 0 it is as dark as
-- the slider says all the time: it takes no part in the fading of the window, which would let the world shine through.
local before

-- How solid it is, 0 to 1; nil while the slider is at 0. For the windows that match the main chat (ChatArt.lua) too.
function QOL.MainChatDark()
    return before and GAME_DARK + (1 - GAME_DARK) * S.chatDark / 100
end

local function Darken()
    local bg = ZO_ChatWindow:GetNamedChild("Bg")
    if S.chatDark == 0 or not S.ownChat then
        if not before then return end
        if before.gameArt then QOL.GameChatArt(bg) end
        bg:SetInheritAlpha(true)
        bg:SetCenterColor(before.r, before.g, before.b, before.a)
        before = nil
        return
    end
    if not before then
        local r, g, b, a = QOL.MainChatColor()
        local art = zo_strlower(bg:GetCenterTextureFileName())
        before = { r = r, g = g, b = b, a = a, gameArt = string.find(art, "chat_bg_center", 1, true) ~= nil }
        if before.gameArt then
            QOL.EvenChatArt(bg, "")
            bg:SetInsets(unpack(FIT))
        end
    end
    bg:SetInheritAlpha(false)
    bg:SetCenterColor(0, 0, 0, QOL.MainChatDark())
end

function QOL.RefreshChatDark()
    Darken()
    QOL.FollowMainChat("chatDark", before and Darken or nil)
end

function Look.LiftLimit(container)
    if not S.ownChat then return end
    local width, height = GuiRoot:GetDimensions()
    container.system.maxContainerWidth = width * MOST_OF_SCREEN
    container.system.maxContainerHeight = height * MOST_OF_SCREEN
end

-- The size the game saved may have been cut to its own limit as the chat was built.
local function SavedSize()
    local main = CHAT_SYSTEM.primaryContainer
    main:CalculateConstraints()
    local saved = main.settings
    if not saved or not saved.width or not saved.height or CHAT_SYSTEM:IsMinimized() then return end
    CHAT_SYSTEM.control:SetDimensions(saved.width, saved.height)
end

-- Seconds a line stays and seconds it takes to go; 0 and 0 = it never goes. Chat windows use it too.
function QOL.ChatTextFade()
    if not S.ownChat then return QOL.GAME_CHAT_STAY, QOL.GAME_CHAT_FADE end
    if not S.chatTextFade then return 0, 0 end
    return S.chatTextStay, S.chatTextFadeTime
end

function Look.FadeText()
    local stay, time = QOL.ChatTextFade()
    for _, window in ipairs(CHAT_SYSTEM.primaryContainer.windows) do
        window.buffer:SetLineFade(stay, time)
        window.buffer:ShowFadedLines()
    end
end

-- The background at full strength at once.
local function ShowBack()
    local _, _, _, _, full = GetChatContainerColors(CHAT_SYSTEM.primaryContainer.id)
    ZO_ChatWindow:SetAlpha(full)
end

-- The game fades the background a set time after the mouse left. Asked again with our time, it starts over. While it waits
-- it stays as it is, and at login that is clear: so it is shown in full first.
local asking, followed = false, false
local function FadeBack(container, delay)
    if asking or delay or not QOL.OwnChatSince() then return end
    asking = true
    ShowBack()
    container:FadeOut(S.chatBackFade and S.chatBackStay * 1000 or NEVER_MS)
    asking = false
end

function QOL.RefreshChatFade()
    QOL.RefreshChatWindows()
    if not QOL.OwnChatSince() then return end
    Look.FadeText()
    CHAT_SYSTEM.primaryContainer:FadeIn()
    CHAT_SYSTEM.primaryContainer:FadeOut()
end

-- The game's Minimum Transparency, 0 to 1.
function QOL.ChatRest()
    local _, _, _, rest = GetChatContainerColors(CHAT_SYSTEM.primaryContainer.id)
    return rest
end

function QOL.SetChatTextSize(size)
    SetChatFontSize(size)            -- the saved setting
    CHAT_SYSTEM:SetFontSize(size)    -- the open chat
    QOL.RefreshChatWindows()
end

-- At login the resting chat fades to nothing, whatever the game's Minimum Transparency says, until that is set again.
-- Setting it paints the background anew, so the color an addon gave it goes back on.
function QOL.SetChatRest(rest)
    local r, g, b, a = QOL.MainChatColor()
    CHAT_SYSTEM:SetMinAlpha(rest)
    ZO_ChatWindow:GetNamedChild("Bg"):SetCenterColor(r, g, b, a)
end

-- While the world loads the chat is not on the screen yet and a fade does nothing, so the background stayed clear until the
-- mouse came by. Once the chat is there, it gets what the mouse would give it.
local function MouseLeaves()
    if MouseIsOver(ZO_ChatWindow) then return end
    local Leave = ZO_ChatWindow:GetHandler("OnMouseExit")
    if Leave then Leave(ZO_ChatWindow) end
    CHAT_SYSTEM.primaryContainer:FadeOut()
end

local function MouseEnters()
    local Enter = ZO_ChatWindow:GetHandler("OnMouseEnter")
    if Enter then Enter(ZO_ChatWindow) end
    CHAT_SYSTEM.primaryContainer:FadeIn()
    QOL.RefreshChatDark()
    zo_callLater(MouseLeaves, 2 * WAKE_MS)
end

local function WakeUp()
    local name, tries = QOL.name .. "ChatWake", 0
    EVENT_MANAGER:RegisterForUpdate(name, WAKE_MS, function()
        tries = tries + 1
        local there = not ZO_ChatWindow:IsHidden()
        if there or tries >= WAKE_TRIES then EVENT_MANAGER:UnregisterForUpdate(name) end
        if there and QOL.OwnChatSince() then MouseEnters() end
    end)
end

function Look.Apply()
    QOL.RefreshChatNewLines()
    local main = CHAT_SYSTEM.primaryContainer   -- the only one the game keeps
    if not followed then SecurePostHook(main, "FadeOut", FadeBack) end
    followed = true
    SavedSize()
    Look.FadeText()
    main:FadeIn()
    ShowBack()                                  -- the colors are read next, and a clear window tells no color
    QOL.SetChatRest(QOL.ChatRest())
    QOL.RefreshChatDark()
    main:FadeOut()
    WakeUp()
end

-- New lines below (chatNewLines): a sign at the bottom of the main chat when a line comes while you are scrolled up. It is
-- looked after only while it shows, and goes once you are at the bottom or on another tab.
local SIGN = QOL.name .. "ChatSign"
local SIGN_MS = 250
local sign, signFor, signing

local function HideSign()
    EVENT_MANAGER:UnregisterForUpdate(SIGN)
    sign:SetHidden(true)
    signFor = nil
end

local function WatchSign()
    local now = CHAT_SYSTEM.primaryContainer.currentBuffer
    local wanted = S.chatNewLines and S.ownChat
    if wanted and now == signFor and now:GetScrollPosition() >= 1 then return end
    HideSign()
end

local function ToBottom()
    local main = CHAT_SYSTEM.primaryContainer
    main.currentBuffer:SetScrollPosition(0)
    if main.SyncScrollToBuffer then main:SyncScrollToBuffer() end
    HideSign()
end

local function MakeSign()
    sign = WINDOW_MANAGER:CreateControl(SIGN, ZO_ChatWindow, CT_BUTTON)
    sign:SetFont("ZoFontGameSmall")
    sign:SetText(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_NEWLINES))
    sign:SetNormalFontColor(ZO_SELECTED_TEXT:UnpackRGBA())
    sign:SetMouseOverFontColor(ZO_HIGHLIGHT_TEXT:UnpackRGBA())
    sign:SetDimensions(sign:GetLabelControl():GetTextWidth() + 24, 22)
    sign:SetInheritAlpha(false)      -- seen while the rest of the chat has faded
    sign:SetDrawTier(DT_HIGH)
    sign:SetHandler("OnClicked", ToBottom)
    local bg = WINDOW_MANAGER:CreateControl(SIGN .. "Bg", sign, CT_BACKDROP)
    bg:SetAnchorFill(sign)
    bg:SetCenterColor(0, 0, 0, 0.9)
    bg:SetEdgeTexture("", 1, 1, 1)
    bg:SetEdgeColor(ZO_SELECTED_TEXT:UnpackRGB())
    bg:SetDrawLevel(0)
    sign:GetLabelControl():SetDrawLevel(1)
end

local function OnLine(_, category)
    if signFor or not S.chatNewLines or not category or not QOL.OwnChatSince() then return end
    local main = CHAT_SYSTEM.primaryContainer
    local buffer = main.currentBuffer
    if not buffer or buffer:GetScrollPosition() < 1 then return end
    local tab = buffer:GetParent().tab
    if not tab or not IsChatContainerTabCategoryEnabled(main.id, tab.index, category) then return end
    if not sign then MakeSign() end
    signFor = buffer
    sign:ClearAnchors()
    sign:SetAnchor(BOTTOM, buffer, BOTTOM, 0, -2)
    sign:SetHidden(false)
    EVENT_MANAGER:RegisterForUpdate(SIGN, SIGN_MS, WatchSign)
end

function QOL.RefreshChatNewLines()
    if signing or not S.chatNewLines or not S.ownChat then return end
    signing = true
    CHAT_ROUTER:RegisterCallback("FormattedChatMessage", OnLine)
end

-- The same chat on all characters (chatSame). The game keeps the chat's spot, size, tabs and colors per character. Here
-- they are kept once per account: written down as you leave the world, put in place as the next character comes in.
local RGB = "%02x%02x%02x"
local noting = false            -- this character has the shared chat by now, so what it changes counts

local function ShareKey() return GetWorldName() .. GetDisplayName() end

local function ColorCode(category)
    local r, g, b = GetChatCategoryColor(category)
    return r and string.format(RGB, zo_round(r * 255), zo_round(g * 255), zo_round(b * 255))
end

local function TabNow(main, index)
    local tab = { name = main:GetTabName(index), locked = main:IsLocked(index), clicks = main:IsInteractive(index),
        combat = main:IsCombatLog(index), shows = {} }
    for category = CHAT_CATEGORY_MIN_VALUE, CHAT_CATEGORY_MAX_VALUE do
        if IsChatContainerTabCategoryEnabled(main.id, index, category) then tab.shows[category] = true end
    end
    return tab
end

local function SpotNow(main)
    local saved = main.settings
    if not saved or not saved.point or not saved.width or CHAT_SYSTEM:IsMinimized() then return end
    return { point = saved.point, relPoint = saved.relPoint, x = saved.x, y = saved.y,
        width = saved.width, height = saved.height }
end

local function NoteChat()
    if not noting or not S.chatSame or not S.ownChat then return end
    S.chatShared = S.chatShared or {}
    local main, last = CHAT_SYSTEM.primaryContainer, S.chatShared[ShareKey()]
    local chat = { size = GetChatFontSize(), rest = QOL.ChatRest(), spot = SpotNow(main) or last and last.spot,
        tabs = {}, colors = {} }
    for index in ipairs(main.windows) do chat.tabs[index] = TabNow(main, index) end
    for category = CHAT_CATEGORY_MIN_VALUE, CHAT_CATEGORY_MAX_VALUE do chat.colors[category] = ColorCode(category) end
    S.chatShared[ShareKey()] = chat
end

local function KeepNoting()
    if noting then return end
    noting = true
    EVENT_MANAGER:RegisterForEvent(QOL.name .. "ChatSame", EVENT_PLAYER_DEACTIVATED, NoteChat)
end

local function TakeSpot(main, spot)
    if not spot or not main.settings then return end
    for key, value in pairs(spot) do main.settings[key] = value end     -- the game saves these
    CHAT_SYSTEM.control:ClearAnchors()
    CHAT_SYSTEM.control:SetAnchor(spot.point, GuiRoot, spot.relPoint, spot.x, spot.y)
end

local function TakeColors(chat)
    for category, code in pairs(chat.colors) do
        if ColorCode(category) ~= code then
            local r, g, b = string.match(code, "(%x%x)(%x%x)(%x%x)")
            SetChatCategoryColor(category, tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255)
        end
    end
    if GetChatFontSize() ~= chat.size then
        SetChatFontSize(chat.size)
        CHAT_SYSTEM:SetFontSize(chat.size)
    end
    local id = CHAT_SYSTEM.primaryContainer.id
    local r, g, b, rest, full = GetChatContainerColors(id)
    if rest ~= chat.rest then SetChatContainerColors(id, r, g, b, chat.rest, full) end
end

-- A combat log tab is another kind of window: where the two rows differ in one, the tabs are left alone.
local function SameKinds(main, tabs)
    for index, tab in ipairs(tabs) do
        local combat = main.windows[index] ~= nil and main:IsCombatLog(index)
        if (combat or false) ~= (tab.combat or false) then return false end
    end
    return #tabs > 0
end

local function TakeTab(main, index, tab)
    if not main.windows[index] then main:AddWindow(tab.name) end
    if main:GetTabName(index) ~= tab.name then main:SetTabName(index, tab.name) end
    if main:IsLocked(index) ~= tab.locked then main:SetLocked(index, tab.locked) end
    if main:IsInteractive(index) ~= tab.clicks then main:SetInteractivity(index, tab.clicks) end
    for category = CHAT_CATEGORY_MIN_VALUE, CHAT_CATEGORY_MAX_VALUE do
        local shows = tab.shows[category] or false
        if IsChatContainerTabCategoryEnabled(main.id, index, category) ~= shows then
            SetChatContainerTabCategoryEnabled(main.id, index, category, shows)
        end
    end
end

-- Before the old lines come back, so they go into the right tabs.
function Look.TakeShared()
    if not S.chatSame then return end
    KeepNoting()
    local chat = S.chatShared and S.chatShared[ShareKey()]
    if not chat then return end
    local main = CHAT_SYSTEM.primaryContainer
    TakeSpot(main, chat.spot)
    TakeColors(chat)
    if not SameKinds(main, chat.tabs) then return end
    QOL.ChangeChatTabs(function()
        for index, tab in ipairs(chat.tabs) do TakeTab(main, index, tab) end
        for index = #main.windows, #chat.tabs + 1, -1 do main:RemoveWindow(index) end
    end)
end

-- Turned on: the chat of this character is the one for all.
function QOL.RefreshChatSame()
    if not S.chatSame then
        S.chatShared = nil
        return
    end
    if not QOL.OwnChatSince() then return end
    KeepNoting()
    NoteChat()
end

function Look.Init()
    S = QOL.SV()
    Look.TakeOver()
end
