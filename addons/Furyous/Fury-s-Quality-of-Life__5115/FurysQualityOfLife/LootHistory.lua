-- Fury's Quality of Life - Loot history (.14: hover UI error fix). A small window that lists what you
-- get, like a chat tab: newest at the bottom, mouse wheel scrolls back, item names are links (hover
-- for the tooltip). It lists the same things the game's own loot list does: new items in your bag or
-- craft bag, quest items, gold and other currencies. Group members' loot is a separate switch. The
-- lines are kept (per account) through reloads and logouts.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "LootHist"
local TRIM_SLACK = 50           -- saved lines trim in steps of this many, not on every new line
local W, H = 320, 260
local MUTED = "8A86B0"
local QUEST_COLOR = ZO_ColorDef:New(GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_TOOLTIP, ITEM_TOOLTIP_COLOR_QUEST_ITEM_NAME))
local MONEY_COLOR = ZO_ColorDef:New("F2C94C")

local S                         -- QOL.SV()
local win                       -- { top, bg, title, clear, buffer, scroll, ... }
local listening = false
local fragment, inWorld = nil, false

-- Saved lines, per account: { n = count, [1..n] = text }
local function Log()
    S.lootHistLog = S.lootHistLog or {}
    local account = GetDisplayName()
    local log = S.lootHistLog[account]
    if not log then
        log = { n = 0 }
        S.lootHistLog[account] = log
    end
    return log
end

local function KeepNewestLines(log)
    local drop = log.n - S.lootHistLines
    if drop <= 0 then return end
    for i = 1, log.n - drop do log[i] = log[i + drop] end
    for i = log.n - drop + 1, log.n do log[i] = nil end
    log.n = log.n - drop
end

-- Scroll bar (the game's chat bar, from ChatWindows.xml; the bottom is the top value)
local function ButtonState(button, disabled)
    if disabled then return BSTATE_DISABLED, true end
    local state = button:GetState()
    if state == BSTATE_DISABLED or state == BSTATE_DISABLED_PRESSED then return BSTATE_NORMAL, false end
    return state, false
end

local function UpdateScrollButtons()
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

local function SyncScroll()
    local max = win.buffer:GetNumHistoryLines()
    win.scroll:SetMinMax(1, max)
    win.scroll:SetValue(max - win.buffer:GetScrollPosition())
    win.scroll:SetHidden(max < 2)
    UpdateScrollButtons()
end

local function SetScroll(value)
    local max = win.buffer:GetNumHistoryLines()
    value = zo_clamp(value, 1, zo_max(max, 1))
    win.scroll:SetValue(value)
    win.buffer:SetScrollPosition(zo_max(max - value, 0))
    UpdateScrollButtons()
end

-- Mouse wheel: one line, Shift a page, Ctrl all the way.
local function OnWheel(_, delta, ctrl, _, shift)
    local buffer = win.buffer
    if shift then
        delta = delta * buffer:GetNumVisibleLines()
    elseif ctrl then
        delta = delta * buffer:GetNumHistoryLines()
    end
    SetScroll(win.scroll:GetValue() - delta)
end

-- The window
local function Spot()
    local spot = S.lootHistSpot
    if not spot then
        spot = { x = GuiRoot:GetWidth() - W - 60, y = GuiRoot:GetHeight() - H - 260, w = W, h = H }
        S.lootHistSpot = spot
    end
    return spot
end

local function Save()
    local spot = Spot()
    spot.x, spot.y = zo_round(win.top:GetLeft()), zo_round(win.top:GetTop())
    spot.w, spot.h = zo_round(win.top:GetWidth()), zo_round(win.top:GetHeight())
end

local function Place()
    local spot = Spot()
    win.top:ClearAnchors()
    win.top:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    win.top:SetDimensions(spot.w, spot.h)
end

local function AskClear()
    QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_CLEAR_LOOT_HISTORY), GetString(SI_FURYSQUALITYOFLIFE_CLEAR_EVERY_LINE_IN_FURY_S),
        GetString(SI_LIBFURY_W_CLEAR), function()
        win.buffer:Clear()
        local log = Log()
        for i = 1, log.n do log[i] = nil end
        log.n = 0
        SyncScroll()
    end)
end

-- The title, Clear and the line under them.
local function AddTitle(T, top)
    -- Title: drag it to move the window.
    local title = WINDOW_MANAGER:CreateControl(NAME .. "Title", top, CT_LABEL)
    title:SetFont(QOL.Theme.Font(LibFury.FONT_14))
    title:SetColor(T.SUB:UnpackRGBA())
    title:SetText("Fury's Loot History")
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 12, 6)
    title:SetMouseEnabled(true)
    title:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not S.lootHistLock then
            top:SetMovable(true)
            top:StartMoving()
        end
    end)
    title:SetHandler("OnMouseUp", function()
        top:StopMovingOrResizing()
        top:SetMovable(false)
    end)
    T.Tip(title, function()
        return S.lootHistLock and (GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_WHAT))
            or GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_WHAT_2)
    end)
    win.title = title

    local clear = WINDOW_MANAGER:CreateControl(NAME .. "Clear", top, CT_LABEL)
    clear:SetFont(QOL.Theme.Font(LibFury.FONT_13))
    clear:SetColor(T.MUTED:UnpackRGBA())
    clear:SetText(GetString(SI_LIBFURY_W_CLEAR))
    clear:SetAnchor(TOPRIGHT, top, TOPRIGHT, -14, 6)
    clear:SetMouseEnabled(true)
    clear:SetHandler("OnMouseEnter", function() clear:SetColor(T.TEXT:UnpackRGBA()) end, "FuryHover")
    clear:SetHandler("OnMouseExit", function() clear:SetColor(T.MUTED:UnpackRGBA()) end, "FuryHover")
    clear:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then AskClear() end
    end)
    T.Tip(clear, GetString(SI_FURYSQUALITYOFLIFE_CLEARS_EVERY_LINE_ASKS_FIRST))

    local line = WINDOW_MANAGER:CreateControl(NAME .. "Line", top, CT_TEXTURE)
    line:SetHeight(1)
    line:SetAnchor(TOPLEFT, top, TOPLEFT, 10, 24)
    line:SetAnchor(TOPRIGHT, top, TOPRIGHT, -10, 24)
    line:SetGradientColors(ORIENTATION_HORIZONTAL, 0.63, 0.55, 1, 0.9, 0.29, 0.24, 0.6, 0)
end

-- The text and its scroll bar.
local function AddText(top)
    -- The game's chat text box: links (hover for the tooltip, click to link in chat), no line fade.
    local buffer = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Buffer", top, "ZO_KeyboardChatBuffer")
    buffer:SetLinkEnabled(true)
    buffer:SetLineFade(0, 0)
    buffer:SetAnchor(TOPLEFT, top, TOPLEFT, 12, 28)
    buffer:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -26, -8)   -- room for the scroll bar
    buffer:SetHandler("OnMouseWheel", OnWheel)
    -- The game's template calls ZO_ChatSystem_OnMouseEnter on its great-grandparent (a chat window);
    -- ours has none, so hovering the text gave a UI error. Our window needs no hover handler.
    buffer:SetHandler("OnMouseEnter", nil)
    win.buffer = buffer

    local bar = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Scrollbar", top, "FurysQualityOfLife_ChatWinScrollbar")
    bar:SetAnchor(TOPRIGHT, top, TOPRIGHT, -10, 44)
    bar:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -10, -36)
    bar:SetHandler("OnValueChanged", function(_, value, eventReason)
        if eventReason == EVENT_REASON_HARDWARE then SetScroll(value) end
    end)
    bar:SetHandler("OnMouseWheel", OnWheel)
    win.scroll = bar
    win.scrollUp = bar:GetNamedChild("ScrollUp")
    win.scrollDown = bar:GetNamedChild("ScrollDown")
    win.scrollEnd = bar:GetNamedChild("ScrollEnd")
    win.scrollUp:SetHandler("OnMouseDown", function() SetScroll(bar:GetValue() - 1) end)
    win.scrollDown:SetHandler("OnMouseDown", function() SetScroll(bar:GetValue() + 1) end)
    win.scrollEnd:SetHandler("OnMouseDown", function() SetScroll(win.buffer:GetNumHistoryLines()) end)
end

local function Make()
    if win then return end
    local T = QOL.Theme
    win = {}
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win.top = top
    top:SetClampedToScreen(true)
    top:SetMouseEnabled(true)
    top:SetDrawTier(DT_LOW)            -- behind menus and pop-ups, like the chat
    top:SetDrawLayer(DL_BACKGROUND)
    top:SetHidden(true)
    top:SetDimensionConstraints(160, 80, 1200, 1000)
    top:SetHandler("OnResizeStop", function()
        Save()
        SyncScroll()
    end)
    top:SetHandler("OnMoveStop", Save)
    top:SetHandler("OnMouseWheel", OnWheel)

    -- The chat's own soft-edged background, in Fury Night navy.
    local bg = WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP)
    bg:SetAnchorFill(top)
    win.bg = bg
    AddTitle(T, top)
    AddText(top)

    fragment = ZO_HUDFadeSceneFragment:New(top)
    Place()
end

-- Fills the window from the saved lines.
local function Fill()
    win.buffer:Clear()
    win.buffer:SetMaxHistoryLines(S.lootHistLines)
    local log = Log()
    KeepNewestLines(log)
    for i = 1, log.n do win.buffer:AddMessage(log[i]) end
    SyncScroll()
end

local function ApplyBackground()
    if S.lootHistMatch then
        local _, _, _, resting = GetChatContainerColors(1)   -- 1 = the main chat
        QOL.MainChatArt(win.bg)
        win.bg:SetAlpha(QOL.MainChatDark() and 1 or resting)
        return
    end
    local r, g, b = QOL.Theme.PANEL:UnpackRGB()   -- the theme's panel color
    QOL.GameChatArt(win.bg)
    win.bg:SetCenterColor(r, g, b, S.lootHistAlpha / 100)
    win.bg:SetEdgeColor(r, g, b, S.lootHistAlpha / 100)
    win.bg:SetAlpha(1)
end

local function ApplyLook()
    win.top:SetResizeHandleSize(S.lootHistLock and 0 or 8)
    ApplyBackground()
    win.buffer:SetFont(QOL.Theme.Font(string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thin", S.lootHistFont)))
end

-- "Always": up all the time, behind menus. "Out in the world": only on the game screen.
local function Show(on)
    local world = on and S.lootHistWhere == "world"
    if world ~= inWorld then
        inWorld = world
        if world then
            HUD_SCENE:AddFragment(fragment)
            HUD_UI_SCENE:AddFragment(fragment)
        else
            HUD_SCENE:RemoveFragment(fragment)
            HUD_UI_SCENE:RemoveFragment(fragment)
        end
    end
    if not world then win.top:SetHidden(not on) end
end

-- New lines
local function Add(text)
    if S.lootHistTime then
        text = string.format("|c%s%s|r %s", MUTED, (ZO_FormatClockTime()), text)
    end
    local log = Log()
    log.n = log.n + 1
    log[log.n] = text
    if log.n > S.lootHistLines + TRIM_SLACK then KeepNewestLines(log) end
    win.buffer:AddMessage(text)
    SyncScroll()
end

local function Count(n)
    if n and n > 1 then return string.format(" x%s", LibFury.Num(n)) end
    return ""
end

-- An item link with brackets, in its quality color.
local function ItemText(link)
    local bracketed = string.gsub(link, "|H0:", "|H1:", 1)
    return GetItemQualityColor(GetItemLinkDisplayQuality(link)):Colorize(bracketed)
end

local function OnSlot(_, bagId, slotId, isNewItem, _, _, stackCountChange)
    if not isNewItem or not stackCountChange or stackCountChange <= 0 then return end
    local link = GetItemLink(bagId, slotId)
    if link == "" then return end
    Add(ItemText(link) .. Count(stackCountChange))
end

local function OnQuestItem(_, _, _, countDelta, _, _, questItemName)
    if countDelta > 0 then
        Add(QUEST_COLOR:Colorize(zo_strformat(SI_TOOLTIP_ITEM_NAME, questItemName)) .. Count(countDelta))
    end
end

local function OnCurrency(_, currencyType, location, newAmount, oldAmount, reason)
    if newAmount <= oldAmount or reason == CURRENCY_CHANGE_REASON_PLAYER_INIT then return end
    if location ~= CURRENCY_LOCATION_CHARACTER and location ~= CURRENCY_LOCATION_ACCOUNT then return end
    if not ShouldShowCurrencyInLootHistory(currencyType) then return end
    local gained = newAmount - oldAmount
    Add(MONEY_COLOR:Colorize(string.format("+%s %s", LibFury.Num(gained),
        GetCurrencyName(currencyType, IsCountSingularForm(gained), false))))
end

-- Who got it: their @name from the group, else their character name.
local function Who(receivedBy)
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and GetRawUnitName(tag) == receivedBy then return GetUnitDisplayName(tag) end
    end
    return zo_strformat(SI_UNIT_NAME, receivedBy)
end

local function OnGroupLoot(_, receivedBy, itemName, quantity, _, lootType, isSelf)
    if isSelf then return end
    local text
    if lootType == LOOT_TYPE_QUEST_ITEM then
        text = QUEST_COLOR:Colorize(zo_strformat(SI_TOOLTIP_ITEM_NAME, itemName))
    else
        text = ItemText(itemName)
    end
    Add(string.format("|c%s%s:|r %s%s", "5CC2FF", Who(receivedBy), text, Count(quantity)))
end

local function Listen()
    local on = S.lootHist
    local function Set(event, wanted, fn, filter)
        local key = NAME .. event
        EVENT_MANAGER:UnregisterForEvent(key, event)
        if on and wanted then
            EVENT_MANAGER:RegisterForEvent(key, event, fn)
            if filter then EVENT_MANAGER:AddFilterForEvent(key, event, filter, true) end
        end
    end
    Set(EVENT_INVENTORY_SINGLE_SLOT_UPDATE, S.lootHistMine, OnSlot, REGISTER_FILTER_IS_NEW_ITEM)
    Set(EVENT_QUEST_TOOL_UPDATED, S.lootHistMine, OnQuestItem)
    Set(EVENT_CURRENCY_UPDATE, S.lootHistMoney, OnCurrency)
    Set(EVENT_LOOT_RECEIVED, S.lootHistGroup, OnGroupLoot)
    listening = on
end

-- Switches and buttons
function QOL.RefreshLootHistory()
    if not S.lootHist and not win then return end   -- never turned on: nothing made
    if S.lootHist then
        local first = not win
        Make()
        if first then Fill() end
        ApplyLook()
    end
    Show(S.lootHist)
    QOL.FollowMainChat("lootHistory", S.lootHist and S.lootHistMatch and ApplyBackground or nil)
    if S.lootHist or listening then Listen() end
end

-- Lines to keep: trims the saved lines and refills the window.
function QOL.SetLootHistLines(value)
    S.lootHistLines = value
    if win then Fill() end
end

function QOL.ResetLootHistSpot()
    S.lootHistSpot = nil
    if win then Place() end
end

-- Where the chat windows and Loot History sit, for the profiles of Fury's Account Sync.
local function CopySpot(spot, name)
    return { name = name, x = spot.x, y = spot.y, w = spot.w, h = spot.h }
end

function QOL.WindowSpots()
    local spots = {}
    for slot, spot in pairs(S.chatWindows and S.chatWinSpots or {}) do
        local tabName = S.chatWinTabs[slot]
        if tabName and tabName ~= "" then spots["chat" .. slot] = CopySpot(spot, tabName) end
    end
    if S.lootHist then spots.loot = CopySpot(Spot(), GetString(SI_FURYSQUALITYOFLIFE_LOOT_HISTORY)) end
    return spots
end

-- Moves them at once. A window that isn't named in spots stays where it is.
function QOL.MoveWindows(spots)
    local now = {}
    for slot, spot in pairs(S.chatWinSpots or {}) do now["chat" .. slot] = spot end
    now.loot = S.lootHistSpot
    for id, to in pairs(spots) do
        local spot = now[id]
        if spot then spot.x, spot.y, spot.w, spot.h = to.x, to.y, to.w, to.h end
    end
    QOL.PlaceChatWindows()
    if win then Place() end
end

-- The game's own loot list (Settings > Gameplay > Items > Loot History).
function QOL.GameLootListHidden()
    return tonumber(GetSetting(SETTING_TYPE_LOOT, LOOT_SETTING_LOOT_HISTORY)) == 0
end

function QOL.HideGameLootList(hide)
    SetSetting(SETTING_TYPE_LOOT, LOOT_SETTING_LOOT_HISTORY, hide and "0" or "1")
    -- The game only sends a changed setting to the server when its own Settings menu closes.
    -- Without this the switch could quietly go back at the next login.
    SendAllCachedSettingMessages()
end

function QOL.InitLootHistory()
    S = QOL.SV()
    if S.lootHist then QOL.RefreshLootHistory() end
end
