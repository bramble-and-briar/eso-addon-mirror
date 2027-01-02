-- Guild Crier (part of Fury's Guild Toolset; formerly the standalone Fury's Guild Crier 1.4)
-- A clickable menu of canned guild messages, plus an optional weighted
-- rotation key. ESO does not allow addons to send chat on their own, so
-- clicking a message loads it into the chat box and you press Enter.

local GT = FurysGuildToolset
GT.Crier = {}
local GC = GT.Crier
GC.inner = {}   -- what the Crier files share
local I = GC.inner

GC.name = "FurysGuildToolset_Crier"
GC.displayName = "Fury's GMT: " .. GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES)
GC.version = "1.5"
GC.newest = {}   -- guildId -> @name of the newest member seen this session

local MAX_CHAT = 350

local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}

local NAME = GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES)   -- what a player sees as this part's name
local function Say(msg, feature, kind) FurysGuildToolset.Theme.ChatAs(NAME, msg, feature, kind) end   -- + Chat messages levels
local function Messages()
    if GC.sv and GC.sv.messages then return GC.sv.messages end
    return GT.CrierMessages
end
GC.Messages = Messages
GC.Say = Say
GC.MAX_CHAT = MAX_CHAT
GC.WHISPER_CHARS = 40   -- the "Whisper to" boxes, here and on the Saved messages page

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

-- placeholders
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

-- sending
local function SendToChat(m)
    local chan = (m.chan or ""):lower()
    local zone = chan == "zone"
    local whisper = chan == "whisper"
    local target
    if whisper then
        target = zo_strtrim(GC.whisperName or "")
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
GC.SendToChat = SendToChat

-- rotation
-- Every message has a gap: all weights added up / its own weight. It is due again that many posts
-- after its last one, and the message that is due first is the next one.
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
-- message with weight w sits at (k + phase) / w of the way.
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
        -- Left over from before the rounds.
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

-- slash commands
local function ShowList()
    local msgs = Messages()
    local total = 0
    for _, m in ipairs(msgs) do total = total + math.max(Weight(m), 0) end
    Say(string.format(GetString(SI_FURYSGUILDTOOLSET_N_MESSAGES_POSTING_TO), #msgs,
        GuildLabel(GC.sv.guild) or string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_N), GC.sv.guild)))
    for i, m in ipairs(msgs) do
        local w = Weight(m)
        local share = (total > 0 and w > 0) and string.format(GetString(SI_FURYSGUILDTOOLSET_ROTATION), math.floor(w / total * 100 + 0.5))
            or GetString(SI_FURYSGUILDTOOLSET_MENU_ONLY)
        local len = #(m.text or "")
        local flag = len > MAX_CHAT and (" |c" .. GT.Theme.HEX.BAD .. string.format(GetString(SI_FURYSGUILDTOOLSET_N_CHARS_TOO_LONG), len))
            or ""
        local preview = (m.text or ""):sub(1, 50)
        if len > 50 then preview = preview .. "..." end
        CHAT_ROUTER:AddSystemMessage(string.format("  %d. [%s] %s%s  %s", i, m.cat or "Messages", share, flag, preview))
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
            Say(string.format(GetString(SI_FURYSGUILDTOOLSET_NOW_POSTING_TO_GUILD), GuildLabel(n)
                or string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_N_YOU_RE_NOT_IN_ONE_THERE), n)))
            GC.RefreshHeader()
        else
            for i = 1, GetNumGuilds() do
                CHAT_ROUTER:AddSystemMessage(string.format("  %d. %s", i, GuildLabel(i) or "?"))
            end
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

-- Keybinds call these; they do nothing while paused.
function GC.KeyToggleMenu() if GC.active then GC.ToggleMenu() end end
function GC.KeyPost() if GC.active then GC.Post() end end

I.NAME, I.Say, I.Messages, I.Weight, I.GuildLabel, I.SendToChat = NAME, Say, Messages, Weight, GuildLabel, SendToChat
I.Slash = Slash
