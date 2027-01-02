-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Bronze frame, dark stone panel, tabs and scrollbar for the chat box. Pictures are only
-- laid over the game's own: the chat's position, size, colours and settings are never
-- written, and as children of the chat window they move, stretch and fade with it.
-- Also here: a much larger size limit, and a chat that does not fade.
local HUD = BlackmoonHerald
local MEDIA = "BlackmoonHerald/media/"
-- Frame edges measured from the chat window. The game hangs the tabs above the window.
local LEFT_OUT, TOP_OUT, RIGHT_OUT, BOTTOM_OUT = 1, -41, -1, 5
local RAIL, RULE = 9, 6.5
local CORNER_W, CORNER_H, OVER = 45, 47.5, 2.5 -- the corners stand a little outside the frame
local GRIP_W, GRIP_H = 30, 31
local TOP_W, TOP_H, MID_W, MID_H = 138, 17.3, 50, 12.4
local KNOT_W, KNOT_H = 90, 59
local TAB_END, TAB_END_SHARE = 12, 26 / 128
HUD.CHAT_TOP_ROOM = 52 -- used to keep the fps and latency boxes above the frame

local styled, tabs = {}, {}

local function Piece(parent, name, file, width, height, coords, level, layer)
    local t = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    t:SetTexture(MEDIA .. file)
    BlackmoonHerald.Tone(t, file)
    t:SetDimensions(width, height)
    t:SetTextureCoords(coords[1], coords[2], coords[3], coords[4])
    t:SetMouseEnabled(false)
    t:SetDrawLayer(layer or DL_BACKGROUND)
    t:SetDrawLevel(level)
    return t
end

local function StyleWindow(window)
    if not window or styled[window] then return end
    local ground = window:GetNamedChild("Bg")
    if not ground then return end
    styled[window] = true
    local function Add(suffix, ...) return Piece(window, window:GetName() .. "BlackmoonHerald" .. suffix, ...) end

    -- Darkens what shows through the stone, so the text stays readable over bright ground.
    local shade = Add("Shade", "fr_flat.dds", 10, 10, { 0, 1, 0, 1 }, 0)
    shade:SetColor(0.03, 0.028, 0.025, 0.72)
    shade:SetAnchor(TOPLEFT, window, TOPLEFT, LEFT_OUT + 4, TOP_OUT + 4)
    shade:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, RIGHT_OUT - 4, BOTTOM_OUT - 4)
    local panel = Add("Panel", "chat_panel.dds", 10, 10, { 0, 1, 0, 1 }, 1)
    panel:SetAnchor(TOPLEFT, window, TOPLEFT, LEFT_OUT + 3, TOP_OUT + 3)
    panel:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, RIGHT_OUT - 3, BOTTOM_OUT - 3)

    local inLeft, inRight, inBottom = LEFT_OUT + RAIL + 3, RIGHT_OUT - RAIL - 3, BOTTOM_OUT - RAIL - 3
    local kx, ky = 150 / 256, 98 / 128
    Add("Knot1", "chat_knot.dds", KNOT_W, KNOT_H, { kx, 0, ky, 0 }, 1):SetAnchor(TOPLEFT, window, TOPLEFT, inLeft, 47)
    Add("Knot2", "chat_knot.dds", KNOT_W, KNOT_H, { 0, kx, ky, 0 }, 1):SetAnchor(TOPRIGHT, window, TOPRIGHT, inRight - 18, 47)

    local wx, hy = 63 / 64, 66 / 128
    local C, w, h = "chat_corner.dds", CORNER_W, CORNER_H
    Add("Corner1", C, w, h, { 0, wx, 0, hy }, 4):SetAnchor(TOPLEFT, window, TOPLEFT, LEFT_OUT - OVER, TOP_OUT - OVER)
    Add("Corner2", C, w, h, { wx, 0, 0, hy }, 4):SetAnchor(TOPRIGHT, window, TOPRIGHT, RIGHT_OUT + OVER, TOP_OUT - OVER)
    Add("Corner3", C, w, h, { 0, wx, hy, 0 }, 4):SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, LEFT_OUT - OVER, BOTTOM_OUT + OVER)
    Add("Grip", "chat_grip.dds", GRIP_W, GRIP_H, { 0, 42 / 64, 0, 44 / 64 }, 4):SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, RIGHT_OUT, BOTTOM_OUT)

    local ex, ey = w - OVER - 2, h - OVER - 2 -- the rails start just under the corners
    local rail = 13 / 16
    local top = Add("Top", "chat_edge_h.dds", 10, RAIL, { 0, 1, 0, rail }, 2)
    top:SetAnchor(TOPLEFT, window, TOPLEFT, LEFT_OUT + ex, TOP_OUT)
    top:SetAnchor(TOPRIGHT, window, TOPRIGHT, RIGHT_OUT - ex, TOP_OUT)
    local bottom = Add("Bottom", "chat_edge_h.dds", 10, RAIL, { 0, 1, rail, 0 }, 2)
    bottom:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, LEFT_OUT + ex, BOTTOM_OUT)
    bottom:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, RIGHT_OUT - GRIP_W + 2, BOTTOM_OUT)
    local left = Add("Left", "chat_edge_v.dds", RAIL, 10, { 0, rail, 0, 1 }, 2)
    left:SetAnchor(TOPLEFT, window, TOPLEFT, LEFT_OUT, TOP_OUT + ey)
    left:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, LEFT_OUT, BOTTOM_OUT - ey)
    local right = Add("Right", "chat_edge_v.dds", RAIL, 10, { rail, 0, 0, 1 }, 2)
    right:SetAnchor(TOPRIGHT, window, TOPRIGHT, RIGHT_OUT, TOP_OUT + ey)
    right:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, RIGHT_OUT, BOTTOM_OUT - GRIP_H + 2)
    Add("Ornament1", "chat_top.dds", TOP_W, TOP_H, { 0, 192 / 256, 0, 24 / 32 }, 5):SetAnchor(BOTTOM, window, TOP, 0, TOP_OUT + RAIL)
    Add("Ornament2", "chat_top.dds", TOP_W, TOP_H, { 0, 192 / 256, 24 / 32, 0 }, 5):SetAnchor(TOP, window, BOTTOM, 0, BOTTOM_OUT - RAIL)

    local divider = window:GetNamedChild("Divider")
    if divider then divider:SetAlpha(0) end
    local rule = Add("Rule1", "chat_rule.dds", 10, RULE, { 0, 1, 0, 9 / 16 }, 1)
    rule:SetAnchor(TOPLEFT, window, TOPLEFT, LEFT_OUT + RAIL - 1, 38)
    rule:SetAnchor(TOPRIGHT, window, TOPRIGHT, RIGHT_OUT - RAIL + 1, 38)
    Add("Ornament3", "chat_mid.dds", MID_W, MID_H, { 0, 69 / 128, 0, 17 / 32 }, 2):SetAnchor(TOP, window, TOP, 0, 38)

    local entry = window:GetNamedChild("TextEntry")
    if entry then
        -- Fixed to the text entry, so it moves up when a long message needs more lines.
        local low = Add("Rule2", "chat_rule.dds", 10, RULE, { 0, 1, 0, 9 / 16 }, 1)
        low:SetAnchor(BOTTOMLEFT, entry, TOPLEFT, LEFT_OUT + RAIL - 27, 1)
        low:SetAnchor(BOTTOMRIGHT, entry, TOPRIGHT, RIGHT_OUT - RAIL + 24, 1)
        Add("Knot3", "chat_knot.dds", KNOT_W, KNOT_H, { kx, 0, 0, ky }, 1):SetAnchor(BOTTOMLEFT, entry, TOPLEFT, inLeft - 26, -RULE)
        Add("Knot4", "chat_knot.dds", KNOT_W, KNOT_H, { 0, kx, 0, ky }, 1):SetAnchor(BOTTOMRIGHT, entry, TOPRIGHT, inRight + 23 - 18, -RULE)
        local box = entry:GetNamedChild("Edit")
        if box and box.SetEdgeColor then
            box:SetEdgeColor(0.8, 0.62, 0.43, 0.35)
            box:SetCenterColor(0, 0, 0, 0.35)
        end
    end

    local bar = window:GetNamedChild("Scrollbar")
    if bar and bar.SetThumbTexture then
        local thumb = MEDIA .. "chat_thumb.dds"
        bar:SetThumbTexture(thumb, thumb, thumb, 8, 40, 0, 0, 1, 1)
    end

    ground:SetAlpha(0) -- only hidden: its colour is part of the chat settings
end

local function StyleTab(tab, active)
    local t = tabs[tab]
    if not t then
        t = {}
        tabs[tab] = t
        for i, suffix in ipairs({ "Left", "Center", "Right" }) do
            local stock = tab:GetNamedChild(suffix)
            if stock then stock:SetAlpha(0) end
            t[i] = Piece(tab, tab:GetName() .. "BlackmoonHerald" .. i, "chat_tab.dds", TAB_END, 10, { 0, 1, 0, 1 }, 3)
        end
        t[1]:SetAnchor(TOPLEFT, tab, TOPLEFT, 1, 2)
        t[1]:SetAnchor(BOTTOMLEFT, tab, BOTTOMLEFT, 1, -1)
        t[3]:SetAnchor(TOPRIGHT, tab, TOPRIGHT, -1, 2)
        t[3]:SetAnchor(BOTTOMRIGHT, tab, BOTTOMRIGHT, -1, -1)
        t[2]:SetAnchor(TOPLEFT, t[1], TOPRIGHT, 0, 0)
        t[2]:SetAnchor(BOTTOMRIGHT, t[3], BOTTOMLEFT, 0, 0)
    end
    if t.active == active then return end
    t.active = active
    local bottom = (active and 52 or 50) / 64
    local width = (active and 104 or 112) / 128
    for i = 1, 3 do t[i]:SetTexture(MEDIA .. (active and "chat_tab_on.dds" or "chat_tab.dds")) end
    t[1]:SetTextureCoords(0, TAB_END_SHARE, 0, bottom)
    t[2]:SetTextureCoords(TAB_END_SHARE, width - TAB_END_SHARE, 0, bottom)
    t[3]:SetTextureCoords(width - TAB_END_SHARE, width, 0, bottom)
end

-- The small chat of gamepad mode: the same stone and bronze. The pieces hang on the game's own
-- background, so they come and go with it; only its colours are taken away, never its place.
local padStyled
local function StylePadChat()
    local ground = ZO_GamepadTextChatBg
    if not ground then return end
    ground:SetCenterColor(0, 0, 0, 0)
    ground:SetEdgeColor(0, 0, 0, 0)
    if padStyled then return end
    padStyled = true
    -- On a low screen it can come up over the end of the quest page: then it covers that part.
    ZO_GamepadTextChat:SetDrawTier(DT_HIGH)
    local function Add(suffix, ...) return Piece(ground, "BlackmoonHeraldPadChat" .. suffix, ...) end
    local shade = Add("Shade", "fr_flat.dds", 10, 10, { 0, 1, 0, 1 }, 0)
    shade:SetColor(0.03, 0.028, 0.025, 0.72)
    shade:SetAnchor(TOPLEFT, ground, TOPLEFT, 4, 4)
    shade:SetAnchor(BOTTOMRIGHT, ground, BOTTOMRIGHT, -4, -4)
    local panel = Add("Panel", "chat_panel.dds", 10, 10, { 0, 1, 0, 1 }, 1)
    panel:SetAnchor(TOPLEFT, ground, TOPLEFT, 3, 3)
    panel:SetAnchor(BOTTOMRIGHT, ground, BOTTOMRIGHT, -3, -3)
    local wx, hy, w, h, o = 63 / 64, 66 / 128, CORNER_W, CORNER_H, OVER
    for i, c in ipairs({ { TOPLEFT, -o, -o, 0, wx, 0, hy }, { TOPRIGHT, o, -o, wx, 0, 0, hy }, { BOTTOMLEFT, -o, o, 0, wx, hy, 0 }, { BOTTOMRIGHT, o, o, wx, 0, hy, 0 } }) do
        Add("Corner" .. i, "chat_corner.dds", w, h, { c[4], c[5], c[6], c[7] }, 4):SetAnchor(c[1], ground, c[1], c[2], c[3])
    end
    local ex, ey, rail = w - o - 2, h - o - 2, 13 / 16
    for i, r in ipairs({ { "chat_edge_h", TOPLEFT, TOPRIGHT, ex, 0, { 0, 1, 0, rail } }, { "chat_edge_h", BOTTOMLEFT, BOTTOMRIGHT, ex, 0, { 0, 1, rail, 0 } },
        { "chat_edge_v", TOPLEFT, BOTTOMLEFT, 0, ey, { 0, rail, 0, 1 } }, { "chat_edge_v", TOPRIGHT, BOTTOMRIGHT, 0, ey, { rail, 0, 0, 1 } } }) do
        local t = Add("Rail" .. i, r[1] .. ".dds", RAIL, RAIL, r[6], 2)
        t:SetAnchor(r[2], ground, r[2], r[4], r[5])
        t:SetAnchor(r[3], ground, r[3], -r[4], -r[5])
    end
    Add("Ornament1", "chat_top.dds", TOP_W, TOP_H, { 0, 192 / 256, 0, 24 / 32 }, 5):SetAnchor(BOTTOM, ground, TOP, 0, RAIL)
end

local function StyleChat()
    if not HUD.sv.chat then return end
    if not HUD.KeyboardChat() then return StylePadChat() end
    StyleWindow(ZO_ChatWindow)
    for _, container in pairs((KEYBOARD_CHAT_SYSTEM or CHAT_SYSTEM or {}).containers or {}) do
        StyleWindow(container.control) -- tabs pulled out into windows of their own
        local clicked = container.tabGroup and container.tabGroup:GetClickedButton()
        for _, window in pairs(container.windows or {}) do
            if window.tab then StyleTab(window.tab, window.tab == clicked) end
        end
    end
end

function HUD.StyleChat()
    local ok, message = pcall(StyleChat)
    if not ok then
        HUD.sv.chatError = tostring(message)
        EVENT_MANAGER:UnregisterForUpdate("BlackmoonHeraldChat")
    end
end

-- Size and fading ------------------------------------------------------------------------
-- The game allows 550 x 380. The new limit has to stand before the game loads the chat, at the
-- first EVENT_PLAYER_ACTIVATED, or it would cut a larger saved size back.
local MOST_WIDTH, MOST_HEIGHT = 2000, 1200
local NEVER = 10000000 -- seconds
local GAME_FADE_BEGIN, GAME_FADE_TIME = 25, 2
local watched, bufferFade = {}, {}

-- The window fades as a whole and each line of text by itself: both are held.
local function HoldChat()
    local system = KEYBOARD_CHAT_SYSTEM
    if not system or not system.containers then return end
    local stay = not HUD.sv.chatFade
    for _, container in pairs(system.containers) do
        if watched[container] == nil then
            watched[container] = not stay
            ZO_PreHook(container, "FadeOut", function(self)
                if HUD.sv.chatFade then return false end
                if self.maxAlpha and self.control:GetAlpha() < self.maxAlpha - 0.01 then
                    SharedChatContainer.FadeIn(self, 0)
                end
                return true
            end)
        end
        if watched[container] ~= stay and container.maxAlpha then
            watched[container] = stay
            container:FadeOut(0)
        end
        for _, window in pairs(container.windows or {}) do
            local buffer = window.buffer
            if buffer and buffer.SetLineFade and (bufferFade[buffer] or false) ~= stay then
                bufferFade[buffer] = stay
                buffer:SetLineFade(stay and NEVER or GAME_FADE_BEGIN, GAME_FADE_TIME)
                buffer:ShowFadedLines()
            end
        end
    end
end

function HUD.OnChatFadeCommand()
    HUD.sv.chatFade = not HUD.sv.chatFade
    HoldChat()
end

local function InitChatSize()
    local system = KEYBOARD_CHAT_SYSTEM
    if system and system.SetContainerExtents then
        system:SetContainerExtents(system.minContainerWidth, zo_max(MOST_WIDTH, system.maxContainerWidth), system.minContainerHeight, zo_max(MOST_HEIGHT, system.maxContainerHeight))
    end
    EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldChatHold", 500, HUD.Guarded("chatHoldError", "BlackmoonHeraldChatHold", HoldChat))
end

function HUD.InitChat()
    HUD.sv.chatHoldError = nil
    HUD.Guarded("chatHoldError", nil, InitChatSize)()
    if HUD.sv.own then HUD.Guarded("messageError", nil, HUD.InitMessages)() end
    if HUD.sv.chat then EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldChat", 250, HUD.StyleChat) end
end

function HUD.OnChatCommand()
    HUD.sv.chat = not HUD.sv.chat
    BlackmoonHerald.Reload()
end

-- Messages about what happens to you: loot, gold, group, levels, quests and so on, written
-- from the game's own events. Things that come together share one line.
local KINDS = { "loot", "gold", "group", "level", "quests", "learned", "companion", "partyloot", "exp" }
HUD.MESSAGE_KINDS = KINDS
local BRONZE, PLAIN, FAINT = "|cD9A95B", "|cD8D0BF", "|c9C9485"
local WAIT, LONGEST, PER_LINE = 0.6, 2.5, 6 -- seconds to collect a line, and items on it

local function On(kind) return HUD.sv.messages and HUD.sv.messageKinds[kind] ~= false end
local function Icon(file) return file and file ~= "" and zo_iconFormat(file, 18, 18) .. " " or "" end
local function Clean(name) return zo_strformat("<<1>>", name or "") end

-- The tab "Progression": these lines go there, so that the other tabs hold what people write.
-- It is a normal tab of the game's chat, which keeps it for each character. It can be renamed,
-- moved and pulled out like any other. Closing it switches the option off.
local TAB = "Progression"
local tab                    -- its window in the chat
local broken = false         -- an error: everything goes to the chat
local gone, early = 0, {}    -- checks without it in a row, and lines from before the chat was ready

local function TabHome()
    for _, container in pairs(KEYBOARD_CHAT_SYSTEM.containers) do
        for index, window in ipairs(container.windows) do
            if window == tab then return container, index end
        end
    end
end

local function FindTab()
    local names = HUD.sv.progressTabNames
    local name = names and names[GetCurrentCharacterId()] or TAB
    for _, container in pairs(KEYBOARD_CHAT_SYSTEM.containers) do
        for index, window in ipairs(container.windows) do
            if not window.combatLog and container:GetTabName(index) == name then return window end
        end
    end
end

local function MakeTab()
    local container = KEYBOARD_CHAT_SYSTEM.primaryContainer
    local window = container:AddWindow(TAB)
    local index = window.tab.index
    for category = 1, GetNumChatCategories() do container:SetWindowFilterEnabled(index, category, false) end
    container:SetInteractivity(index, true) -- links can be clicked, the wheel scrolls
    HUD.sv.progressTabNames = HUD.sv.progressTabNames or {}
    HUD.sv.progressTabNames[GetCurrentCharacterId()] = TAB
    return window
end

local function InTab(container, text)
    local r, g, b = GetChatCategoryColor(CHAT_CATEGORY_SYSTEM)
    container:AddMessageToWindow(tab, text, r, g, b, CHAT_CATEGORY_SYSTEM)
end

local function SayLine(text)
    if not broken and HUD.sv.progressTab and HUD.sv.messages and KEYBOARD_CHAT_SYSTEM then
        local container = tab and TabHome()
        -- The chat of gamepad mode has no tabs. The lines wait in the tab, or are shown there as well.
        local small = not HUD.KeyboardChat()
        if small and HUD.sv.padLines and GAMEPAD_CHAT_SYSTEM and GAMEPAD_CHAT_SYSTEM.OnFormattedChatMessage then GAMEPAD_CHAT_SYSTEM:OnFormattedChatMessage(text, CHAT_CATEGORY_SYSTEM) end
        if container then return InTab(container, text) end
        if small and #early >= 60 then table.remove(early, 1) end
        if not tab and #early < 60 then
            early[#early + 1] = text
            return
        end
    end
    CHAT_ROUTER:AddSystemMessage(text)
end

local function WatchTab()
    local system, sv = KEYBOARD_CHAT_SYSTEM, HUD.sv
    if not system or not system.loaded or system.isTransferring then return end
    if not sv.progressTab or not sv.messages then return end
    if not tab then
        tab = FindTab() or HUD.KeyboardChat() and MakeTab() or nil
        if not tab then return end
        gone = 0
    end
    local container, index = TabHome()
    if not container then
        if not HUD.KeyboardChat() then return end
        gone = gone + 1
        if gone < 3 then return end
        tab, sv.progressTab = nil, false
        BlackmoonHerald.Print("Blackmoon Herald: the Progression tab was closed, so its lines are in the chat again. You can bring it back in the settings, under Chat messages.")
        return
    end
    gone = 0
    sv.progressTabNames = sv.progressTabNames or {}
    sv.progressTabNames[GetCurrentCharacterId()] = container:GetTabName(index) -- a new name stays ours
    if #early > 0 then
        local lines = early
        early = {}
        for _, text in ipairs(lines) do InTab(container, text) end
    end
end

-- An answer to a command goes to the tab that is open.
function HUD.PrintInTab(text)
    local container = tab and HUD.sv.progressTab and HUD.KeyboardChat() and TabHome()
    if not container or container.currentBuffer ~= tab.buffer then return false end
    InTab(container, text)
    return true
end

local function Flush()
    local lines = early
    early = {}
    for _, text in ipairs(lines) do CHAT_ROUTER:AddSystemMessage(text) end
end

function HUD.OnPadLinesCommand()
    HUD.sv.padLines = not HUD.sv.padLines
    BlackmoonHerald.Print("Blackmoon Herald: in the chat of gamepad mode the lines of the Progression tab are " .. (HUD.sv.padLines and "shown as well." or "not shown."))
end

function HUD.OnProgressTabCommand()
    local sv = HUD.sv
    sv.progressTab = not sv.progressTab
    if sv.progressTab then
        HUD.Guarded("progressTabError", nil, WatchTab)()
    elseif tab then
        local container, index = TabHome()
        tab = nil
        -- The last tab of the main window can't be taken away.
        if container and not (container:IsPrimary() and #container.windows == 1) then container:RemoveWindow(index) end
        if sv.progressTabNames then sv.progressTabNames[GetCurrentCharacterId()] = nil end
    end
    if not sv.progressTab then Flush() end
    BlackmoonHerald.Print("Blackmoon Herald: the Progression tab is " .. (sv.progressTab and "on." or "off, its lines are in the chat."))
end

local function Say(word, rest)
    SayLine(BRONZE .. word .. "|r" .. (rest and rest ~= "" and " " .. PLAIN .. rest .. "|r" or ""))
end
-- A link brings its own colour, so the plain colour starts again after it.
local function Link(link, icon) return "|r" .. Icon(icon) .. link .. PLAIN end

local batches, order = {}, {}
local function Batch(word)
    local now = GetFrameTimeSeconds()
    local batch = batches[word]
    if not batch then
        batch = { word = word, first = now, items = {}, counts = {}, money = {} }
        batches[word] = batch
        order[#order + 1] = batch
    end
    batch.last = now
    return batch
end

-- The game's own sign for a piece that is missing in your set collection.
local MISSING = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_locked_set_piece.dds"
local function AddItem(word, link, count, icon, missing)
    local batch = Batch(word)
    if not batch.counts[link] then
        batch.items[#batch.items + 1] = { link = link, icon = icon, missing = missing }
        batch.counts[link] = 0
    end
    batch.counts[link] = batch.counts[link] + count
end

local PRICED = { Sold = true, Bought = true }
local function Write(batch)
    local parts, money = {}, {}
    for _, item in ipairs(batch.items) do
        local count = batch.counts[item.link]
        parts[#parts + 1] = Link(item.link, item.icon) .. (count > 1 and " x" .. count or "") .. (item.missing and " " .. Icon(MISSING) .. "not collected" or "")
    end
    for currency, amount in pairs(batch.money) do
        amount = zo_abs(amount)
        if amount > 0 then
            money[#money + 1] = currency == "exp" and ZO_CommaDelimitNumber(amount) .. " experience"
                or ZO_CommaDelimitNumber(amount) .. " " .. Icon(GetCurrencyKeyboardIcon(currency)) .. Clean(GetCurrencyName(currency, amount == 1, true))
        end
    end
    local price = table.concat(money, ", ")
    if #parts == 0 then
        if price ~= "" then Say(batch.word, price) end
        return
    end
    for from = 1, #parts, PER_LINE do
        local to = zo_min(from + PER_LINE - 1, #parts)
        local text = table.concat(parts, ", ", from, to)
        if to == #parts and price ~= "" then text = text .. (PRICED[batch.word] and " for " or ", ") .. price end
        Say(batch.word, text)
    end
end

local function WriteReady()
    if #order == 0 then return end
    local now, left = GetFrameTimeSeconds(), {}
    for _, batch in ipairs(order) do
        if now - batch.last >= WAIT or now - batch.first >= LONGEST then
            batches[batch.word] = nil
            Write(batch)
        else
            left[#left + 1] = batch
        end
    end
    order = left
end

-- Where a new item comes from, told by what you are doing at that moment.
local rewardUntil, tradeUntil = 0, 0
local function Source()
    local now, doing = GetFrameTimeSeconds(), GetInteractionType()
    if GetCraftingInteractionType() ~= CRAFTING_TYPE_INVALID then return "Crafted" end
    if now < tradeUntil then return "From the trade" end
    if SCENE_MANAGER:IsShowing("mailInbox") or doing == INTERACTION_MAIL then return "From the mail" end
    if doing == INTERACTION_VENDOR or doing == INTERACTION_STORE then return "Bought" end
    if now < rewardUntil or doing == INTERACTION_QUEST or doing == INTERACTION_CONVERSATION then return "Reward" end
    return "Looted"
end

-- { word for more, word for less }
local MONEY_WORDS
local function MoneyWords()
    local words = {}
    local function Add(more, less, ...)
        for i = 1, select("#", ...) do
            local reason = select(i, ...)
            if reason then words[reason] = { more, less } end
        end
    end
    Add("Looted", "Lost", CURRENCY_CHANGE_REASON_LOOT, CURRENCY_CHANGE_REASON_LOOT_STOLEN, CURRENCY_CHANGE_REASON_LOOT_CURRENCY_CONTAINER, CURRENCY_CHANGE_REASON_KILL, CURRENCY_CHANGE_REASON_PICKPOCKET)
    Add("Reward", "Paid", CURRENCY_CHANGE_REASON_QUESTREWARD, CURRENCY_CHANGE_REASON_REWARD, CURRENCY_CHANGE_REASON_CONVERSATION)
    Add("Sold", "Bought", CURRENCY_CHANGE_REASON_VENDOR, CURRENCY_CHANGE_REASON_SELL_STOLEN, CURRENCY_CHANGE_REASON_BUYBACK)
    Add("From the mail", "Sent by mail", CURRENCY_CHANGE_REASON_MAIL, CURRENCY_CHANGE_REASON_CASH_ON_DELIVERY)
    Add("From the trade", "Given in the trade", CURRENCY_CHANGE_REASON_TRADE)
    Add("Taken from the bank", "Put in the bank", CURRENCY_CHANGE_REASON_BANK_DEPOSIT, CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL)
    Add("Taken from the guild bank", "Put in the guild bank", CURRENCY_CHANGE_REASON_GUILD_BANK_DEPOSIT, CURRENCY_CHANGE_REASON_GUILD_BANK_WITHDRAWAL)
    Add("Received", "Repairs cost", CURRENCY_CHANGE_REASON_VENDOR_REPAIR)
    Add("Received", "Laundering cost", CURRENCY_CHANGE_REASON_VENDOR_LAUNDER)
    Add("Received", "Travel cost", CURRENCY_CHANGE_REASON_TRAVEL_GRAVEYARD)
    Add("Received", "Riding lesson cost", CURRENCY_CHANGE_REASON_FEED_MOUNT)
    Add("Received", "Bounty paid", CURRENCY_CHANGE_REASON_BOUNTY_PAID_GUARD, CURRENCY_CHANGE_REASON_BOUNTY_PAID_FENCE, CURRENCY_CHANGE_REASON_BOUNTY_CONFISCATED)
    return words
end

local function SkillLine(skillType, index)
    local data = SKILLS_DATA_MANAGER:GetSkillLineDataByIndices(skillType, index)
    return data and data:GetFormattedName() or ""
end

local HEAR = {
    loot = {
        [EVENT_INVENTORY_SINGLE_SLOT_UPDATE] = function(bag, slot, isNew, _, _, count)
            if not isNew or (count or 0) <= 0 or bag ~= BAG_BACKPACK and bag ~= BAG_VIRTUAL then return end
            local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
            if link ~= "" then AddItem(Source(), link, count, GetItemLinkIcon(link), HUD.sv.setMark and bag == BAG_BACKPACK and IsItemLockedSetPiece(bag, slot)) end
        end,
        [EVENT_SELL_RECEIPT] = function(name, count)
            local isLink = name:find("|H", 1, true)
            AddItem("Sold", isLink and name or PLAIN .. Clean(name) .. "|r", count, isLink and GetItemLinkIcon(name))
        end,
        [EVENT_MAIL_SEND_SUCCESS] = function(name) Say("Mail sent", name and name ~= "" and "to " .. Clean(name) or "") end,
        [EVENT_TRADE_SUCCEEDED] = function() tradeUntil = GetFrameTimeSeconds() + 1.5 end,
    },
    gold = {
        [EVENT_CURRENCY_UPDATE] = function(currency, place, new, old, reason)
            if place ~= CURRENCY_LOCATION_CHARACTER and place ~= CURRENCY_LOCATION_ACCOUNT then return end
            if new == old or reason == CURRENCY_CHANGE_REASON_PLAYER_INIT then return end
            MONEY_WORDS = MONEY_WORDS or MoneyWords()
            local words = MONEY_WORDS[reason]
            local word = words and words[new > old and 1 or 2] or new > old and "Received" or "Spent"
            local batch = Batch(word)
            batch.money[currency] = (batch.money[currency] or 0) + new - old
        end,
    },
    group = {
        [EVENT_GROUP_MEMBER_JOINED] = function(name, display, isMe)
            if isMe then Say("You joined a group") else Say(Clean(name), "joined the group") end
        end,
        [EVENT_GROUP_MEMBER_LEFT] = function(name, reason, isMe, _, _, voted)
            if reason == GROUP_LEAVE_REASON_DISBAND or reason == GROUP_LEAVE_REASON_DESTROYED then
                if isMe then Say("The group was disbanded") end
            elseif reason == GROUP_LEAVE_REASON_KICKED then
                if not isMe then Say(Clean(name), "was removed from the group") elseif not voted then Say("You were removed from the group") end
            elseif isMe then
                Say("You left the group")
            else
                Say(Clean(name), "left the group")
            end
        end,
        [EVENT_LEADER_UPDATE] = function(tag)
            if not tag or tag == "" or not DoesUnitExist(tag) then return end
            if AreUnitsEqual(tag, "player") then Say("You lead the group") else Say(Clean(GetUnitName(tag)), "leads the group") end
        end,
    },
    level = {
        [EVENT_LEVEL_UPDATE] = function(unit, level) if unit == "player" then Say("Level " .. level, "reached") end end,
        [EVENT_CHAMPION_POINT_GAINED] = function(points) Say("Champion points", "+" .. points) end,
        [EVENT_SKILL_POINTS_CHANGED] = function(before, now) if now > before then Say("Skill points", "+" .. now - before) end end,
        [EVENT_SKILL_RANK_UPDATE] = function(skillType, index, rank)
            local name = SkillLine(skillType, index)
            if name ~= "" and (rank or 0) > 1 then Say(name, "reached rank " .. rank) end
        end,
        [EVENT_SKILL_LINE_ADDED] = function(skillType, index) Say("New skill line", SkillLine(skillType, index)) end,
        [EVENT_ABILITY_PROGRESSION_RANK_UPDATE] = function(index, rank, most, morph)
            if rank ~= most then return end
            local _, _, now = GetAbilityProgressionInfo(index)
            local name, icon = GetAbilityProgressionAbilityInfo(index, morph, now or rank)
            Say(Clean(name), morph == 0 and "can be morphed now" or "reached its last rank")
        end,
        [EVENT_DISCOVERY_EXPERIENCE] = function(area) if area and area ~= "" then Say("Discovered", Clean(area)) end end,
        [EVENT_ACHIEVEMENT_AWARDED] = function(_, points, id)
            local _, _, _, icon = GetAchievementInfo(id)
            Say("Achievement", Link(GetAchievementLink(id, LINK_STYLE_DEFAULT), icon) .. (points and points > 0 and " " .. FAINT .. "(" .. points .. " points)|r" or ""))
        end,
    },
    quests = {
        [EVENT_QUEST_ADDED] = function(_, name) Say("Quest accepted", Clean(name)) end,
        [EVENT_QUEST_REMOVED] = function(done, _, name)
            if done then rewardUntil = GetFrameTimeSeconds() + 1.5 end
            Say(done and "Quest finished" or "Quest abandoned", Clean(name))
        end,
        [EVENT_QUEST_CONDITION_COUNTER_CHANGED] = function(_, _, text, _, old, new, most, fail, override, _, _, done, stepHidden, changed)
            if fail or stepHidden or not done or not changed or new <= old then return end
            if override and override ~= "" then text = override end
            if text and text ~= "" then Say("Quest step done", Clean(text)) end
        end,
    },
    learned = {
        [EVENT_COLLECTIBLE_NOTIFICATION_NEW] = function(id)
            Say("New collectible", Link(GetCollectibleLink(id, LINK_STYLE_DEFAULT), GetCollectibleIcon(id)))
        end,
        [EVENT_LORE_BOOK_LEARNED] = function(category, collection, book)
            local title, icon = GetLoreBookInfo(category, collection, book)
            if title and title ~= "" then Say("Book found", Link(GetLoreBookLink(category, collection, book, LINK_STYLE_DEFAULT), icon)) end
        end,
        [EVENT_RECIPE_LEARNED] = function(list, recipe)
            local link = GetRecipeResultItemLink(list, recipe, LINK_STYLE_DEFAULT)
            if link and link ~= "" then Say("Recipe learned", Link(link, GetItemLinkIcon(link))) end
        end,
        [EVENT_STYLE_LEARNED] = function(style, _, racial) if not racial then Say("Style learned", Clean(GetItemStyleName(style))) end end,
        [EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED] = function(craft, line, trait)
            local name = GetSmithingResearchLineInfo(craft, line)
            local kind = GetSmithingResearchLineTraitInfo(craft, line, trait)
            Say("Research finished", Clean(name) .. ": " .. GetString("SI_ITEMTRAITTYPE", kind))
        end,
        [EVENT_ANTIQUITY_LEAD_ACQUIRED] = function(id) Say("Antiquity lead", Clean(GetAntiquityName(id))) end,
    },
    companion = {
        [EVENT_COMPANION_RAPPORT_UPDATE] = function(id, old, new)
            if new ~= old then Say(Clean(GetCompanionName(id)), new > old and "likes that (+" .. new - old .. ")" or "dislikes that (-" .. old - new .. ")") end
        end,
        [EVENT_COMPANION_SKILL_RANK_UPDATE] = function(line, rank)
            local name = GetSkillLineNameById(line)
            if name and name ~= "" and rank > 1 then Say("Companion", Clean(name) .. " reached rank " .. rank) end
        end,
    },
    partyloot = {
        [EVENT_LOOT_RECEIVED] = function(who, link, count, _, lootType, isMe)
            if isMe or lootType ~= LOOT_TYPE_ITEM or GetItemLinkDisplayQuality(link) < ITEM_DISPLAY_QUALITY_ARTIFACT then return end
            AddItem(Clean(who) .. " looted", link, count, GetItemLinkIcon(link))
        end,
    },
    exp = {
        [EVENT_EXPERIENCE_GAIN] = function(_, _, before, now)
            if now <= before then return end
            local batch = Batch("Gained")
            batch.money.exp = (batch.money.exp or 0) + now - before
        end,
    },
}

function HUD.InitMessages()
    HUD.sv.messageError = nil
    -- Quest items come only with the loot event.
    EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldSayQuestItem", EVENT_LOOT_RECEIVED, HUD.Guarded("messageError", nil, function(_, _, name, count, _, lootType, isMe, _, icon)
        if isMe and lootType == LOOT_TYPE_QUEST_ITEM and On("loot") and not HUD.luiTalks then AddItem("Quest item", PLAIN .. Clean(name) .. "|r", count, icon) end
    end))
    for kind, events in pairs(HEAR) do
        for event, func in pairs(events) do
            local Heard = HUD.Guarded("messageError", nil, func)
            local function Hear(_, ...)
                if On(kind) and not HUD.luiTalks then Heard(...) end
            end
            if event == EVENT_INVENTORY_SINGLE_SLOT_UPDATE then
                HUD.HearBags("BlackmoonHeraldSay" .. kind, Hear, BAG_BACKPACK, BAG_VIRTUAL)
            else
                EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldSay" .. kind, event, Hear)
            end
        end
    end
    EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldSay", 200, HUD.Guarded("messageError", nil, WriteReady))
    HUD.sv.progressTabError = nil
    EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldTab", 500, function()
        local ok, message = pcall(WatchTab)
        if ok then return end
        -- Another chat addon may have changed the chat: the lines go to it as before.
        EVENT_MANAGER:UnregisterForUpdate("BlackmoonHeraldTab")
        HUD.sv.progressTabError = tostring(message):sub(1, 1200)
        broken = true
        Flush()
    end)
end

function HUD.OnMessagesCommand(kind)
    local sv = HUD.sv
    if not kind then
        sv.messages = not sv.messages
        BlackmoonHerald.Print("Blackmoon Herald: chat messages are " .. (sv.messages and "on." or "off."))
        return
    end
    sv.messageKinds[kind] = sv.messageKinds[kind] == false
    BlackmoonHerald.Print(string.format("Blackmoon Herald: messages about %s are %s.", kind, sv.messageKinds[kind] and "on" or "off"))
end
