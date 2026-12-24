-- Guild Crier (part of Fury's Guild Toolset; formerly the standalone Fury's Guild Crier 1.4)
-- A clickable menu of canned guild messages, plus an optional weighted
-- rotation key. ESO does not allow addons to send chat on their own, so
-- clicking a message loads it into the chat box and you press Enter.

local GT = FurysGuildToolset
GT.Crier = {}
local GC = GT.Crier
GC.name = "FurysGuildToolset_Crier"
GC.displayName = "Fury's GMT: Guild Crier"
GC.version = "1.5"
GC.newest = {}   -- guildId -> @name of the newest member seen this session


local MAX_CHAT = 350

-- Fury Night colors (LibFury): violet section heads, blue on hover. 2026.12.19: from the theme, so the
-- ESO theme gets the game's colors (Fury's theme: A08CFF, 5CC2FF, ECEAF8, B4B0D8, 0F0E1F as before).
local function RGBA(key) local c = GT.Theme.RGB[key] return { c[1], c[2], c[3], 1 } end
local GOLD      = RGBA("VIOLET")
local GOLD_HI   = RGBA("BLUE")
local TEXT      = RGBA("TEXT")
local DIM       = RGBA("SUB")
local BG        = RGBA("PANEL")

local WIN_W, WIN_H = 540, 600

local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}

local defaults = {
    guild = 1,
    round = nil,           -- your place in the rotation (State, kept between sessions)
    winX = nil,
    winY = nil,
    messages = nil,        -- your editable message list (seeded from Messages.lua)
    closeOnClick = false,  -- close the menu after clicking a message
    timerMinutes = 0,      -- rotation reminder interval, 0 = off
    timerAutoLoad = false, -- reminder loads the next rotation message into chat
    timerLastAt = nil,     -- GetTimeStamp() of the last reminder, kept between sessions
    collapsed = {},        -- section name -> true when closed in the menu
}

local ICON_OPEN   = "|t20:20:EsoUI/Art/Buttons/tree_open_up.dds|t "
local ICON_CLOSED = "|t20:20:EsoUI/Art/Buttons/tree_closed_up.dds|t "

local function Say(msg, feature, kind) FurysGuildToolset.Theme.ChatAs("Guild Crier", msg, feature, kind) end   -- 2026.12.11: + Chat messages levels
local function Messages()
    if GC.sv and GC.sv.messages then return GC.sv.messages end
    return GT.CrierMessages
end
GC.Messages = Messages
GC.Say = Say
GC.MAX_CHAT = MAX_CHAT

-- Copy of the default list in Messages.lua (so edits never touch the defaults)
function GC.CopyDefaults()
    local out = {}
    for i, m in ipairs(GT.CrierMessages) do
        out[i] = { cat = m.cat, chan = m.chan, weight = m.weight, text = m.text }
    end
    return out
end

-- Section names in the order they first appear
function GC.Categories()
    local order, seen = {}, {}
    for _, m in ipairs(Messages()) do
        local cat = m.cat or "Messages"
        if not seen[cat] then
            seen[cat] = true
            order[#order + 1] = cat
        end
    end
    return order
end
local function Weight(m) return tonumber(m.weight) or 0 end

local function GuildLabel(index)
    local id = GetGuildId(index)
    if id and id ~= 0 then return GetGuildName(id) end
    return nil
end

-- ---------- placeholders ----------
local function Fill(text)
    local id = GetGuildId(GC.sv.guild)
    local gname = GuildLabel(GC.sv.guild) or ""
    local newest = (id and GC.newest[id]) or ""
    if text:find("{new}", 1, true) and newest == "" then
        Say(GetString(SI_FURYSGUILDTOOLSET_NO_NEW_MEMBER_HAS_JOINED_THIS))
    end
    text = text:gsub("{guild}", function() return gname end)
    text = text:gsub("{new}", function() return newest end)
    return text
end

-- ---------- sending ----------
local function SendToChat(m)
    local chan = (m.chan or ""):lower()
    local zone = chan == "zone"
    local whisper = chan == "whisper"
    local target
    if whisper then
        target = GC.whisperBox and zo_strtrim(GC.whisperBox:GetText()) or ""
        if target == "" then
            Say(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_PLAYER_S_NAME_IN))
            return
        end
        if target:sub(1, 1) ~= "@" then target = "@" .. target end
    elseif not zone and not GuildLabel(GC.sv.guild) then
        Say(string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_GUILD_N_PICK_ANOTHER), GC.sv.guild))
        return
    end
    local text = Fill(m.text)
    if #text > MAX_CHAT then
        Say(string.format(GetString(SI_FURYSGUILDTOOLSET_WARNING_THIS_MESSAGE_IS_N_CHARACTERS), #text, MAX_CHAT))
    end
    local channel
    if whisper then
        channel = CHAT_CHANNEL_WHISPER
    elseif zone then
        channel = CHAT_CHANNEL_ZONE
    else
        channel = GUILD_CHANNELS[GC.sv.guild]
    end
    StartChatInput(text, channel, target)
    return text
end

-- ---------- rotation (by formula, 2026.12.23.08, Albert) ----------
-- Every message has a gap: all weights added up / its own weight. It is due again that many posts
-- after its last one, and the message that is due first is the next one. With weights adding up
-- to 47, weight 1 comes up every 47 posts and weight 2 about every 23.5.
--
-- Before, the rotation worked in rounds and counted turns. A message added late in a round had
-- missed its turns, and got them all close together. Now there is nothing to catch up on: a new
-- message comes up once soon, then waits its gap like the others.
--
-- sv.round keeps { posts = posts so far, last = { message text -> post number of its last one } },
-- so the place carries over between reloads, logins and characters. The name is from the rounds:
-- Account Sync leaves that key alone, because every account has its own place.
--
-- A message only counts as posted when it shows up in chat under your name (OnChatMessage).
-- One that a reminder loaded and you did not send stays next, so it comes back at the next
-- reminder instead of being skipped. The rotation key and /crier next move on from it.
local function Rotating()
    local list, total = {}, 0
    for _, m in ipairs(Messages()) do
        local w = Weight(m)
        if w > 0 and m.text and m.text ~= "" then
            list[#list + 1] = m
            total = total + w
        end
    end
    return list, total
end

-- The starting order: the turns of one trip through the list, spread evenly. The k-th turn of a
-- message with weight w sits at (k + phase) / w of the way. The phase is the message's place among
-- the messages with the SAME weight (2026.12.13.23), so heavier messages don't all start at once
-- and weight 1 messages follow the order of your list.
local function Sequence(list)
    local count, rank = {}, {}
    for i, m in ipairs(list) do
        local w = Weight(m)
        count[w] = (count[w] or 0) + 1
        rank[i] = count[w]
    end
    local slots = {}
    for i, m in ipairs(list) do
        local w = Weight(m)
        local phase = (rank[i] - 0.5) / count[w]
        for k = 0, w - 1 do
            slots[#slots + 1] = { text = m.text, at = (k + phase) / w, order = #slots }
        end
    end
    table.sort(slots, function(x, y)
        if x.at ~= y.at then return x.at < y.at end
        return x.order < y.order
    end)
    return slots
end

-- Sets the places from the starting order. done: message text -> turns already posted (the old
-- rounds, so nobody's rotation starts over with this version); empty for a fresh start.
local function StartState(done)
    local list, total = Rotating()
    local posts = 0
    for _, m in ipairs(list) do posts = posts + zo_min(done[m.text] or 0, Weight(m)) end
    local state = { posts = posts, last = {} }
    local slots, seen, due = Sequence(list), {}, {}
    for i, slot in ipairs(slots) do
        local text = slot.text
        seen[text] = (seen[text] or 0) + 1
        if not due[text] and seen[text] > (done[text] or 0) then due[text] = i end
    end
    for i, slot in ipairs(slots) do   -- all turns posted: its first turn of the next trip
        if not due[slot.text] then due[slot.text] = #slots + i end
    end
    for _, m in ipairs(list) do state.last[m.text] = due[m.text] - total / Weight(m) end
    return state
end

local function State()
    local sv = GC.sv
    if not sv.round or type(sv.round.last) ~= "table" then
        sv.round = StartState(sv.round or {})
        -- Left over from before the rounds (1.32.1).
        sv.rotation, sv.current, sv.signature = nil, nil, nil
    end
    return sv.round
end

function GC.SyncState()
    local state = State()
    local list, total = Rotating()
    local live = {}
    for _, m in ipairs(list) do
        live[m.text] = true
        -- New in the rotation: due now, once.
        if not state.last[m.text] then state.last[m.text] = state.posts - total / Weight(m) end
    end
    -- Forget messages that are gone or no longer in the rotation.
    for text in pairs(state.last) do
        if not live[text] then state.last[text] = nil end
    end
    if GC.offered and not live[GC.offered.text] then GC.offered = nil end
end

function GC.ResetRotation()
    GC.sv.round = nil
    GC.sv.lastPosted = nil
    GC.offered = nil
    State()
end

-- A message's text changed (edited, or a prefix was added): it keeps its place.
function GC.TextChanged(oldText, newText)
    local last = State().last
    if oldText and newText and oldText ~= newText and last[oldText] then
        last[newText] = last[oldText]
        last[oldText] = nil
    end
    if GC.offered and GC.offered.text == oldText then GC.offered.text = newText end
    if GC.sv.lastPosted == oldText then GC.sv.lastPosted = newText end
end

-- The message that is due first (your list's order when two are due together). The message posted
-- last is passed over while there is another one. Nil when the list has no weighted message.
-- Call GC.SyncState first: it gives new messages their place.
local function PickNext()
    local last = State().last
    local list, total = Rotating()
    local best, bestDue, fallback
    for _, m in ipairs(list) do
        if m.text == GC.sv.lastPosted then
            fallback = m
        else
            local due = last[m.text] + total / Weight(m)
            if not best or due < bestDue then best, bestDue = m, due end
        end
    end
    return best or fallback
end

-- Counts a message as posted.
local function Commit(text)
    local state = State()
    state.posts = state.posts + 1
    state.last[text] = state.posts
    GC.sv.lastPosted = text
    -- Ask the game to write the saved variables soon, so a crash doesn't lose the place.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
end

-- Your own chat lines: a rotation message counts as posted once it shows up in chat, whether a
-- reminder, the rotation key or a click in the menu loaded it. The start of the line is
-- compared, so filling in a name or fixing a word by hand still counts.
local MATCH_CHARS, MATCH_MIN = 24, 8
local function StartsWith(line, head)
    return #head > 0 and string.sub(line, 1, #head) == head
end
local function OnChatMessage(_, _, _, text, _, fromDisplayName)
    if fromDisplayName ~= GetDisplayName() then return end
    text = text or ""
    local offered = GC.offered
    if offered and StartsWith(text, string.sub(offered.filled, 1, MATCH_CHARS)) then
        GC.offered = nil
        Commit(offered.text)
        return
    end
    -- Sent from the menu: compare the part before the first placeholder.
    for _, m in ipairs(Messages()) do
        if Weight(m) > 0 and m.text then
            local head = string.sub(m.text, 1, MATCH_CHARS)
            local brace = string.find(head, "{", 1, true)
            if brace then head = string.sub(head, 1, brace - 1) end
            if #head >= MATCH_MIN and StartsWith(text, head) then
                Commit(m.text)
                return
            end
        end
    end
end
GC.OnChatMessage = OnChatMessage

-- fromReminder: a message that was loaded before and never sent is loaded again.
-- Otherwise (rotation key, /crier next, the menu) an unsent one counts as skipped.
function GC.Post(fromReminder)
    if not GC.sv then return end
    GC.SyncState()
    if GC.offered and not fromReminder then
        Commit(GC.offered.text)
        GC.offered = nil
    end
    local m = PickNext()
    if not m then
        Say(GetString(SI_FURYSGUILDTOOLSET_NO_MESSAGES_HAVE_A_WEIGHT_SO))
        return
    end
    local filled = SendToChat(m)
    if filled then GC.offered = { text = m.text, filled = filled } end
end

-- ---------- menu window ----------
local function Color(ctrl, c) ctrl:SetColor(c[1], c[2], c[3], c[4]) end

local function MakeLabel(name, parent, font, color, text)
    local l = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    l:SetFont(GT.Theme.Font(font))
    Color(l, color)
    l:SetText(text or "")
    return l
end

local function MakeClickable(label, normal, hover, onClick, tip)
    label:SetMouseEnabled(true)
    label:SetHandler("OnMouseEnter", function(self)
        Color(self, hover)
        GT.Report.ShowTip(self, tip)
    end)
    label:SetHandler("OnMouseExit", function(self)
        Color(self, normal)
        GT.Report.HideTip()
    end)
    label:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then onClick(self) end
    end)
end

function GC.RefreshHeader()
    if not GC.guildCombo then return end
    local combo = GC.guildCombo
    combo:ClearItems()
    local selected
    for i = 1, GetNumGuilds() do
        local name = GuildLabel(i)
        if name then
            local index = i
            combo:AddItem(combo:CreateItemEntry(name, function()
                GC.sv.guild = index
            end), ZO_COMBOBOX_SUPPRESS_UPDATE)
            if i == GC.sv.guild then selected = name end
        end
    end
    combo:UpdateItems()
    combo:SetSelectedItemText(selected or GetString(SI_FURYSGUILDTOOLSET_PICK_A_GUILD))
end

-- Puts the menu contents back in the Crier's own window.
function GC.DockHome()
    local content, win = GC.content, GC.window or FurysGuildToolset_CrierWindow
    if not content or not win then return end
    content:SetParent(win)
    content:ClearAnchors()
    content:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 58)
    content:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -10, -12)
    content:SetHidden(false)
    GC.docked = false
end

-- Shows the menu contents inside another control (the /gt window's Crier tab).
function GC.DockInto(area)
    if not GC.content then return end
    if GC.window and not GC.window:IsHidden() then SCENE_MANAGER:HideTopLevel(GC.window) end
    local content = GC.content
    content:SetParent(area:GetParent())
    content:ClearAnchors()
    content:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 0)
    content:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    content:SetHidden(false)
    GC.docked = true
    GC.RefreshHeader()
    GC.RefreshRows()
end

function GC.Undock()
    if GC.docked then
        GC.content:SetHidden(true)
        GC.DockHome()
    end
end

local function BuildWindow()
    local win = WINDOW_MANAGER:CreateTopLevelWindow("FurysGuildToolset_CrierWindow")
    win:SetDimensions(WIN_W, WIN_H)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    if GC.sv.winX and GC.sv.winY then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, GC.sv.winX, GC.sv.winY)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    win:SetHandler("OnMoveStop", function(self)
        GC.sv.winX, GC.sv.winY = self:GetLeft(), self:GetTop()
    end)

    local bg = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CrierWindowBG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(BG[1], BG[2], BG[3], BG[4])
    bg:SetEdgeColor(GT.Theme.EDGE:UnpackRGBA())   -- 4A3D99 in Fury's theme
    bg:SetEdgeTexture("", 2, 2, 2)

    local title = MakeLabel("FurysGuildToolset_CrierWindowTitle", win, LibFury.FONT_20_THICK, TEXT, "Fury's Guild Crier")
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 10)

    local close = MakeLabel("FurysGuildToolset_CrierClose", win, LibFury.FONT_20_THICK, DIM, "X")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 10)
    MakeClickable(close, DIM, GOLD_HI, function() SCENE_MANAGER:HideTopLevel(win) end, GetString(SI_FURYSGUILDTOOLSET_CLOSE_ESC))
    GT.Theme.Window(win, { bg = "BG" })

    -- Everything below the title lives in one container, so the same menu can also
    -- be shown inside the Crier tab of the /gt window (see GC.DockInto).
    local content = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CrierContent", win, CT_CONTROL)
    GC.content = content
    GC.DockHome()

    -- Guild picker
    local glabel = MakeLabel("FurysGuildToolset_CrierGuildLabel", content, LibFury.FONT_18, DIM, GetString(SI_FURYSGUILDTOOLSET_POST_GUILD_MESSAGES_TO))
    glabel:SetAnchor(TOPLEFT, content, TOPLEFT, 0, 0)
    local cbCtrl = WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_CrierGuildCombo", content, "ZO_ComboBox")
    cbCtrl:SetDimensions(260, 28)
    cbCtrl:SetAnchor(LEFT, glabel, RIGHT, 10, 0)
    GC.guildCombo = ZO_ComboBox_ObjectFromContainer(cbCtrl)
    GC.guildCombo:SetSortsItems(false)

    local hint = MakeLabel("FurysGuildToolset_CrierHint", content, LibFury.FONT_16, DIM,
        GetString(SI_FURYSGUILDTOOLSET_CLICK_A_SECTION_TO_OPEN_OR))
    hint:SetAnchor(TOPLEFT, glabel, BOTTOMLEFT, 0, 14)

    local scroll = WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_CrierScroll", content, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, hint, BOTTOMLEFT, 0, 10)
    scroll:SetAnchor(BOTTOMRIGHT, content, BOTTOMRIGHT, 0, 0)

    GC.scrollChild = GetControl(scroll, "ScrollChild")
    GC.headPool, GC.rowPool = {}, {}

    -- "Whisper to" box: lives inside the list, right under the section
    -- that holds the whisper messages, so the pairing is obvious.
    local wrow = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CrierWhisperRow", GC.scrollChild, CT_CONTROL)
    wrow:SetHeight(30)
    local wlabel = MakeLabel("FurysGuildToolset_CrierWhisperLabel", wrow, LibFury.FONT_18, DIM, GetString(SI_FURYSGUILDTOOLSET_WHISPER_TO))
    wlabel:SetAnchor(LEFT, wrow, LEFT, 12, 0)
    local wbd = WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_CrierWhisperBG", wrow, "ZO_EditBackdrop")
    wbd:SetDimensions(220, 26)
    wbd:SetAnchor(LEFT, wlabel, RIGHT, 8, 0)
    GC.whisperBox = WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_CrierWhisperBox", wbd, "ZO_DefaultEditForBackdrop")
    GC.whisperBox:SetMaxInputChars(40)
    GT.Theme.SkinEdit(wbd, GC.whisperBox)
    GC.whisperBox:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    local wclear = MakeLabel("FurysGuildToolset_CrierWhisperClear", wrow, LibFury.FONT_18, DIM, "clear")
    wclear:SetAnchor(LEFT, wbd, RIGHT, 8, 0)
    MakeClickable(wclear, DIM, GOLD_HI, function() GC.whisperBox:SetText("") end, GetString(SI_FURYSGUILDTOOLSET_CLEARS_THE_WHISPER_NAME))
    wrow:SetHidden(true)
    GC.whisperRow = wrow

    GC.window = win
    -- Registering with the scene manager makes Esc close the window
    -- and handles the mouse cursor for us.
    SCENE_MANAGER:RegisterTopLevel(win, false)
    GC.RefreshHeader()
    GC.RefreshRows()
end

-- (Re)draws the message list. Labels are pooled and reused, so the menu
-- can update right away when messages are edited in Settings.
local ROW_WIDTH = WIN_W - 60

function GC.RefreshRows()
    if not GC.window then return end
    local child = GC.scrollChild
    for _, c in ipairs(GC.headPool) do c:SetHidden(true) end
    for _, c in ipairs(GC.rowPool) do c:SetHidden(true) end
    GC.whisperRow:SetHidden(true)
    local whisperPlaced = false

    local prev, nh, nr = nil, 0, 0
    local function Place(ctrl, gap)
        ctrl:ClearAnchors()
        ctrl:SetWidth(ROW_WIDTH)
        if prev then
            ctrl:SetAnchor(TOPLEFT, prev, BOTTOMLEFT, 0, gap)
        else
            ctrl:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
        end
        ctrl:SetHidden(false)
        prev = ctrl
    end

    local groups = {}
    for _, m in ipairs(Messages()) do
        if m.text and m.text ~= "" then
            local cat = m.cat or "Messages"
            groups[cat] = groups[cat] or {}
            table.insert(groups[cat], m)
        end
    end

    for gi, cat in ipairs(GC.Categories()) do
        if groups[cat] then
            nh = nh + 1
            local head = GC.headPool[nh]
            if not head then
                head = MakeLabel("FurysGuildToolset_CrierHead" .. nh, child, LibFury.FONT_18_THICK, GOLD)
                MakeClickable(head, GOLD, GOLD_HI, function(self)
                    GC.sv.collapsed[self.cat] = not GC.sv.collapsed[self.cat]
                    GC.RefreshRows()
                end, GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_OR_CLOSE_THIS))
                GC.headPool[nh] = head
            end
            local closed = GC.sv.collapsed[cat]
            head.cat = cat
            head:SetText((closed and ICON_CLOSED or ICON_OPEN) .. cat .. string.format(" |c" .. GT.Theme.HEX.MUTED .. "(%d)|r", #groups[cat]))
            Place(head, gi == 1 and 0 or 12)

            local hasWhisper = false
            for _, m in ipairs(groups[cat]) do
                if (m.chan or ""):lower() == "whisper" then hasWhisper = true break end
            end
            if not closed and hasWhisper and not whisperPlaced then
                Place(GC.whisperRow, 6)
                whisperPlaced = true
            end

            for _, m in ipairs(closed and {} or groups[cat]) do
                nr = nr + 1
                local row = GC.rowPool[nr]
                if not row then
                    row = MakeLabel("FurysGuildToolset_CrierRow" .. nr, child, LibFury.FONT_18, TEXT)
                    MakeClickable(row, TEXT, GOLD_HI, function(self)
                        SendToChat(self.msg)
                        if GC.sv.closeOnClick then SCENE_MANAGER:HideTopLevel(GC.window) end
                    end, GetString(SI_FURYSGUILDTOOLSET_LOADS_THIS_MESSAGE_INTO_CHAT_PRESS))
                    GC.rowPool[nr] = row
                end
                local c = (m.chan or ""):lower()
                local tag = (c == "zone" and GetString(SI_FURYSGUILDTOOLSET_ZONE)) or ""
                row.msg = m
                row:SetText("- " .. tag .. m.text)
                Place(row, 6)
            end
        end
    end
end

-- Call after any change to the message list
function GC.MessagesChanged()
    GC.SyncState()
    GC.RefreshRows()
end

function GC.ToggleMenu()
    if not GC.sv then return end
    if not GC.window then BuildWindow() end
    if GC.window:IsHidden() then
        if GC.docked then
            GT.Report:Hide()
            GC.DockHome()
        end
        GC.RefreshHeader()
        SCENE_MANAGER:ShowTopLevel(GC.window)
    else
        SCENE_MANAGER:HideTopLevel(GC.window)
    end
end

-- ---------- slash commands ----------
local function ShowList()
    local msgs = Messages()
    local total = 0
    for _, m in ipairs(msgs) do total = total + math.max(Weight(m), 0) end
    Say(string.format(GetString(SI_FURYSGUILDTOOLSET_N_MESSAGES_POSTING_TO), #msgs,
        GuildLabel(GC.sv.guild) or string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_N), GC.sv.guild)))
    for i, m in ipairs(msgs) do
        local w = Weight(m)
        local share = (total > 0 and w > 0) and string.format(GetString(SI_FURYSGUILDTOOLSET_ROTATION), math.floor(w / total * 100 + 0.5)) or GetString(SI_FURYSGUILDTOOLSET_MENU_ONLY)
        local len = #(m.text or "")
        local flag = len > MAX_CHAT and (" |c" .. GT.Theme.HEX.BAD .. string.format(GetString(SI_FURYSGUILDTOOLSET_N_CHARS_TOO_LONG), len)) or ""
        local preview = (m.text or ""):sub(1, 50)
        if len > 50 then preview = preview .. "..." end
        d(string.format("  %d. [%s] %s%s  %s", i, m.cat or "Messages", share, flag, preview))
    end
end

local function ShowHelp()
    Say(string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_CRIER_COMMANDS_PART_OF_FURY_S), GT.version))
    Say(GetString(SI_FURYSGUILDTOOLSET_FCRIER_OPEN_OR_CLOSE_THE_MESSAGE))
    Say(GetString(SI_FURYSGUILDTOOLSET_FCRIER_NEXT_LOAD_THE_NEXT_ROTATION))
    Say(GetString(SI_FURYSGUILDTOOLSET_FCRIER_GUILD_1_5_WHICH_GUILD))
    Say(GetString(SI_FURYSGUILDTOOLSET_FCRIER_LIST_SHOW_ALL_MESSAGES_CATEGORIES))
    Say(GetString(SI_FURYSGUILDTOOLSET_FCRIER_RESET_RESTART_THE_ROTATION))
    Say(GetString(SI_FURYSGUILDTOOLSET_FCRIER_SETTINGS_OPEN_THE_SETTINGS))
    Say(GetString(SI_FURYSGUILDTOOLSET_KEYS_CONTROLS_FURY_S_ADDONS_FURY))
end

local function Slash(args)
    args = zo_strtrim(args or ""):lower()
    local cmd, rest = args:match("^(%S*)%s*(.*)$")
    if cmd == "" or cmd == "menu" then
        GC.ToggleMenu()
    elseif cmd == "next" then
        GC.Post()
    elseif cmd == "guild" then
        local n = tonumber(rest)
        if n and n >= 1 and n <= 5 then
            GC.sv.guild = n
            Say(string.format(GetString(SI_FURYSGUILDTOOLSET_NOW_POSTING_TO_GUILD), GuildLabel(n) or string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_N_YOU_RE_NOT_IN_ONE_THERE), n)))
            GC.RefreshHeader()
        else
            for i = 1, GetNumGuilds() do d(string.format("  %d. %s", i, GuildLabel(i) or "?")) end
            Say(string.format(GetString(SI_FURYSGUILDTOOLSET_CURRENTLY_GUILD_N_USE_FCRIER_GUILD), GC.sv.guild))
        end
    elseif cmd == "list" then
        ShowList()
    elseif cmd == "reset" then
        GC.ResetRotation()
        Say(GetString(SI_FURYSGUILDTOOLSET_ROTATION_RESET))
    elseif cmd == "settings" or cmd == "options" then
        GC.OpenSettings()
    else
        ShowHelp()
    end
end

-- ---------- module wiring ----------
-- Settings live in the toolset's saved variables (sv.modules.crier). The first
-- time this runs while the old standalone addon is still enabled, its messages
-- and settings are copied over. While the standalone addon is enabled, this
-- copy stays inactive so you never get two menus or two reminders.

local module = GT:RegisterModule("crier", {})
module.defaults = defaults

local IMPORT_KEYS = { "guild", "current", "signature", "winX", "winY", "messages", "closeOnClick",
    "timerMinutes", "timerAutoLoad", "collapsed" }

local function DeepCopy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = DeepCopy(x) end
    return out
end

-- The standalone addon defines a global FurysGuildCrier with its own saved variables.
local function StandaloneActive()
    return FurysGuildCrier ~= nil and FurysGuildCrier.sv ~= nil
end

local function OnMemberAdded(_, guildId, displayName)
    GC.newest[guildId] = displayName
end

function module:Initialize(sv)
    GC.sv = sv
    sv.collapsed = sv.collapsed or {}
    -- The "Reminders" section is called "Tips" now. Rename it once in saved lists,
    -- keeping the messages, weights and rotation position (the rotation ignores section names).
    if not sv.tipsRenamed then
        for _, m in ipairs(sv.messages or {}) do
            if m.cat == "Reminders" then m.cat = "Tips" end
        end
        if sv.collapsed["Reminders"] ~= nil then
            sv.collapsed["Tips"] = sv.collapsed["Reminders"]
            sv.collapsed["Reminders"] = nil
        end
        sv.tipsRenamed = true
    end
    self:RegisterTab()
end

local PAUSED_TEXT = GetString(SI_FURYSGUILDTOOLSET_PAUSED_THE_OLD_STANDALONE_FURY_S)

function module:TabRows()
    local rows = {}
    if not GC.active then
        rows[1] = { text = GetString(SI_FURYSGUILDTOOLSET_FURY_S_GUILD_CRIER_IS_PART) }
        return rows
    end
    for _, m in ipairs(Messages()) do
        if m.text and m.text ~= "" then
            local msg = m
            local tag = (m.cat or "Messages")
            if (m.chan or "") ~= "" then tag = tag .. ", " .. m.chan end
            if Weight(m) > 0 then tag = string.format(GetString(SI_FURYSGUILDTOOLSET_TAG_ROTATION_X), tag, Weight(m)) end
            rows[#rows + 1] = {
                text = "|c" .. GT.Theme.HEX.VIOLET .. "[" .. tag .. "]|r " .. m.text,
                tooltip = m.text,
                actions = { { label = GetString(SI_LIBFURY_W_POST), tip = GetString(SI_FURYSGUILDTOOLSET_LOADS_THIS_MESSAGE_INTO_CHAT_PRESS),
                    fn = function() SendToChat(msg) end } },
            }
        end
    end
    if #rows == 0 then rows[1] = { text = GetString(SI_FURYSGUILDTOOLSET_NO_MESSAGES_YET_ADD_SOME_IN) } end
    return rows
end

function module:TabExportLines()
    local lines = { "Category\tChannel\tRotation weight\tMessage" }
    for _, m in ipairs(Messages()) do
        lines[#lines + 1] = table.concat({ m.cat or "Messages", m.chan or "guild", Weight(m), m.text or "" }, "\t")
    end
    return lines
end

function module:TabSummary()
    if not GC.active then return "|c" .. GT.Theme.HEX.WARN .. PAUSED_TEXT .. "|r" end
    if (GC.sv.timerMinutes or 0) > 0 then return string.format(GetString(SI_FURYSGUILDTOOLSET_SAME_AS_THE_CRIER_MENU_REMINDER_EVERY), GC.sv.timerMinutes) end
    return GetString(SI_FURYSGUILDTOOLSET_SAME_AS_THE_CRIER_MENU_REMINDER_OFF)
end

function module:TabSetPanelShown(shown, area)
    if not GC.active then return false end
    if shown then
        if not GC.window then BuildWindow() end
        GC.DockInto(area)
    else
        GC.Undock()
    end
    return true
end

-- 2026.12.13.10 (Albert: option C, "rename the tab Communications"): the Crier tab is now
-- Communications, with two sections picked by buttons under the tabs: Saved messages (the Crier
-- menu) and Guild mail (the weekly guild mail, GT.Events in EventsMail.lua).
local SECTIONS = {
    { id = "messages", label = GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES), width = 170, tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD_ZONE_AND_WHISPER_MESSAGES) },
    { id = "mail", label = GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL), width = 150, tip = GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_EVERY_MAIL_STILL_OUT) },
}

local function Section() return GT.sv.commSection == "mail" and "mail" or "messages" end
-- 2026.12.17.05: the Guild mail section has views (Modules/GuildMail.lua): Active mails, Any
-- message, Weekly events (the sesh calendar mail, EventsMail.lua).
local function MailView() return Section() == "mail" and GT.GuildMail:View() or nil end

function module:SectionBar()
    if self.sectionBar then return self.sectionBar end
    local bar = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CommSections", FurysGuildToolset_Report, CT_CONTROL)
    bar:SetDimensions(330, 30)
    bar:SetHidden(true)
    local buttons, previous = {}, nil
    for _, section in ipairs(SECTIONS) do
        local id = section.id
        -- Drawn like the tabs above (words with a violet line under the one you're on).
        local button = GT.Theme.Tab("FurysGuildToolset_CommSection_" .. id, bar)
        button:SetDimensions(section.width, 28)
        if previous then button:SetAnchor(LEFT, previous, RIGHT, 4, 0) else button:SetAnchor(LEFT, bar, LEFT, 0, 0) end
        button:SetText(section.label)
        button:SetHandler("OnClicked", function()
            GT.sv.commSection = id
            GT.Report:Refresh()
        end)
        GT.Report.SetTip(button, section.tip)
        buttons[id] = button
        previous = button
    end
    self.sectionBar, self.sectionButtons = bar, buttons
    return bar
end

function module:UpdateSectionBar()
    local current = Section()
    for id, button in pairs(self.sectionButtons or {}) do GT.Theme.TabActive(button, id == current) end
end

function module:CommPanelShown(shown, area)
    local view = shown and MailView() or nil
    if view then
        if GC.active and GC.window then GC.Undock() end
        -- 2026.12.21.03 (Albert: typing in Notes at the top kept stopping): only hide the panel
        -- that is NOT shown. Hiding the shown one for a moment at every redraw took the cursor
        -- out of its text box half a second after each key.
        if view ~= "weekly" then GT.Events:MailPanelShown(false) end
        if view ~= "any" then GT.GuildMail:PanelShown(false) end
        if view == "weekly" then return GT.Events:MailPanelShown(true, area) end
        if view == "any" then return GT.GuildMail:PanelShown(true, area) end
        return false   -- Active mails: the window's own list
    end
    GT.Events:MailPanelShown(false)
    GT.GuildMail:PanelShown(false)
    return self:TabSetPanelShown(shown, area)
end

function module:RegisterTab()
    -- 2026.12.17.05: named local functions (the ESOUI checker reads `UpperCaseName = function(` lines as globals).
    local function CommGetSummary()
        local view = MailView()
        if view == "active" then return GT.GuildMail:ActiveSummary() end
        if view == "any" then return GT.GuildMail:AnySummary() end
        if view then return GT.Events:MailSummary() end
        return self:TabSummary()
    end
    local function CommGetRows()
        local view = MailView()
        if view == "active" then return GT.GuildMail:ActiveRows() end
        if view then return {} end
        return self:TabRows()
    end
    local function CommGetExportLines()
        local view = MailView()
        if view == "active" then return GT.GuildMail:ActiveExportLines() end
        if view == "any" then return GT.GuildMail:AnyExportLines() end
        if view then return GT.Events:MailExportLines() end
        return self:TabExportLines()
    end
    GT.Report:RegisterTab({
        id = "crier",
        title = GetString(SI_FURYSGUILDTOOLSET_COMMUNICATIONS),
        tip = GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES_YOUR_GUILD_ZONE_AND),
        GetSummary = CommGetSummary,
        -- Saved messages shows the Crier menu itself instead of a list; Guild mail its own page.
        SetPanelShown = function(shown, area) return self:CommPanelShown(shown, area) end,
        GetRows = CommGetRows,
        columns = function() if MailView() == "active" then return GT.GuildMail.COLUMNS end return nil end,
        emptyText = function() if MailView() == "active" then return GetString(SI_FURYSGUILDTOOLSET_NO_GUILD_MAIL_OUT_IN_THIS) end return nil end,
        sectionBar = function() return self:SectionBar() end,
        UpdateSectionBar = function() self:UpdateSectionBar() end,
        footer = function()
            local view = MailView()
            if view == "active" then return GT.GuildMail:ActiveFooter() end
            if view == "any" then return GT.GuildMail:AnyFooter() end
            if view then
                local footer = GT.Events:MailFooter()
                table.insert(footer, 1, GT.GuildMail:ViewButton())
                return footer
            end
            if not GC.active then return {} end
            return {
                { label = GetString(SI_FURYSGUILDTOOLSET_POP_OUT_MENU), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_CRIER_MENU_IN_ITS),
                  fn = function() GC.ToggleMenu() end },
                { label = GetString(SI_FURYSGUILDTOOLSET_POST_NEXT_ROTATION), tip = GetString(SI_FURYSGUILDTOOLSET_LOADS_THE_NEXT_MESSAGE_IN_THE),
                  fn = function() GC.Post() end },
                { label = GetString(SI_FURYSGUILDTOOLSET_CRIER_SETTINGS), tip = GetString(SI_FURYSGUILDTOOLSET_EDIT_THE_MESSAGES_ROTATION_AND_REMINDER),
                  fn = function() GC.OpenSettings() end },
            }
        end,
        GetExportLines = CommGetExportLines,
    })
end

-- A "Guild Crier" section in the main toolset settings that points to the crier's own panel.
function module:BuildSettings(options)
    options[#options + 1] = { type = "submenu", name = "Guild Crier", controls = {
        { type = "description", text = function()
            if not GC.active then return PAUSED_TEXT end
            return GetString(SI_FURYSGUILDTOOLSET_THE_CRIER_S_MESSAGES_ROTATION_AND)
        end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_CRIER_SETTINGS), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_CRIER_S_OWN_SETTINGS),
          disabled = function() return not GC.active end,
          func = function() GC.OpenSettings() end },
    } }
end

function module:OnPlayerActivated()
    local sv = GC.sv
    if StandaloneActive() then
        if not sv.importedFromStandalone then
            local old = FurysGuildCrier.sv
            for _, key in ipairs(IMPORT_KEYS) do
                if old[key] ~= nil then sv[key] = DeepCopy(old[key]) end
            end
            sv.importedFromStandalone = GetTimeStamp()
            Say(GetString(SI_FURYSGUILDTOOLSET_COPIED_YOUR_MESSAGES_AND_SETTINGS_FROM))
        end
        Say(GetString(SI_FURYSGUILDTOOLSET_THE_STANDALONE_FURY_S_GUILD_CRIER))
        return
    end
    sv.messages = sv.messages or GC.CopyDefaults()
    GC.active = true
    EVENT_MANAGER:RegisterForEvent(GC.name, EVENT_GUILD_MEMBER_ADDED, OnMemberAdded)
    EVENT_MANAGER:RegisterForEvent(GC.name, EVENT_CHAT_MESSAGE_CHANNEL, GC.OnChatMessage)
    GT.Theme.Slash(Slash, "/furycrier", "/fcrier", "/crier")   -- 2026.12.08.01: /crier only when it is free
    GC.InitSettings()
    GC.StartTimer()
end

-- Keybinds call these; they do nothing while paused.
function GC.KeyToggleMenu() if GC.active then GC.ToggleMenu() end end
function GC.KeyPost() if GC.active then GC.Post() end end
