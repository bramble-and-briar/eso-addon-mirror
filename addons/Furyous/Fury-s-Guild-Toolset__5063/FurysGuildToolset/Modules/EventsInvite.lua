-- Events, group invites, Auto invite and the ads in guild chat.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events
local Invite = LibFury.Invite
local CHAT_EVENT_NAME, ROLE_OF_KIND, Fill = Events.CHAT_EVENT_NAME, Events.ROLE_OF_KIND, Events.Fill

local MAX_CHAT = 350
local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}
local CODE_HOURS_AFTER_START = 2   -- the invite code works until this long after the start time
local MAX_GROUP = 12

local function CanInvite()
    if IsUnitSoloOrGroupLeader("player") then return true end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_ONLY_THE_GROUP_LEADER_CAN_INVITE))
    return false
end

function Events:Invite(account)
    if not CanInvite() then return end
    GroupInviteByName(account)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_GROUP_INVITE_SENT_TO), account)
end

function Events:InviteOnline()
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    if not CanInvite() then return end
    -- Asks first, naming everyone, so a stray click on this button sends nothing.
    local sent = {}
    for _, info in ipairs(state.missing) do
        if info.account and info.status and info.status ~= PLAYER_STATUS_OFFLINE and info.account ~= GetDisplayName() then
            sent[#sent + 1] = info.account
        end
    end
    if #sent == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_WHO_SIGNED_UP_IS_ONLINE))
        return
    end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SEND_GROUP_INVITES),
        string.format(GetString(#sent == 1 and SI_FURYSGUILDTOOLSET_SEND_A_GROUP_INVITE_TO_1_SIGN_UP
                or SI_FURYSGUILDTOOLSET_SEND_A_GROUP_INVITE_TO_N_SIGN_UPS),
            #sent,
        Events.ShownName(state.ev.title) or GetString(SI_FURYSGUILDTOOLSET_THE_PASTED_SHEET), table.concat(sent, ", ")),
            GetString(SI_FURYSGUILDTOOLSET_INVITE_2), function()
        if not CanInvite() then return end
        for _, account in ipairs(sent) do GroupInviteByName(account) end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_GROUP_INVITES_SENT_TO), table.concat(sent, ", "))
    end)
end

-- When the code invites (it used to need a pasted event, so with none it silently did nothing):
--   No event pasted, or the pasted one started more than CODE_HOURS_AFTER_START ago: anyone who
--   types the code, up to a full group. Returns "open".
function Events:CodeWindow()
    local state = self:State()
    if not state then return "open" end
    if state.startTs and GetTimeStamp() > state.startTs + CODE_HOURS_AFTER_START * 3600 then return "open" end
    return "event", state
end

-- The group size the event needs: its role limits (Standby left out), or a full group.
local function GroupLimit(ev)
    local total = 0
    for _, section in ipairs(ev.sections) do
        if section.max and (ROLE_OF_KIND[section.kind] or section.kind == "any") then
            total = total + section.max
        end
    end
    return (total > 0 and total < MAX_GROUP) and total or MAX_GROUP
end

-- Auto invite

-- Auto invite (invite by code) moved to LibFury, so Fury's Quality of Life can show it too. This tab
-- shows LibFury's panel; the Toolset adds the pasted event (its size and CP), its chat lines and the
-- settings it had before (handed over once, the first time).
function Events:InitInvite()
    local sv = self.sv
    Invite:Seed({ code = sv.inviteCode, fill = sv.codeFill, kick = sv.kickOffline, minutes = sv.kickOfflineMinutes, guilds = sv.adGuilds })
    Invite:AddHost({
        name = "Guild Toolset",
        active = function() return self.sv.enabled == true end,
        chat = function(text, kind) U.Tell("events", kind, "%s", text) end,
        open = function() GT.Report:Show("group") end,
    })
    Invite:SetEventSource(function()
        if not self.sv.enabled then return nil end
        local kind, state = self:CodeWindow()
        if kind ~= "event" then return nil end
        return { title = Events.ShownName(state.ev.title), size = GroupLimit(state.ev), minCP = state.ev.minCP or 0 }
    end)
    Invite:OnChange(function() GT.Report:RefreshIfShown() end)
end

-- Called by the report window: the Auto invite tab shows its page instead of a list.
function Events:GroupPanelShown(shown, area)
    if not shown or not self.sv.enabled then
        if self.codeUI then self.codeUI.root:SetHidden(true) end
        return false
    end
    self.codeUI = self.codeUI or Invite:Panel(GT.Theme, area:GetParent(), "FurysGuildToolset_EventsGroupPanel", { wide = true })
    local root = self.codeUI.root
    root:ClearAnchors()
    root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    root:SetHidden(false)
    self.codeUI:Update()
    return true
end

function Events:GroupFooter()
    if not self.sv.enabled then return {} end
    return {
        { label = Invite:IsOn() and (GetString(SI_LIBFURY_TURN_OFF)) or GetString(SI_LIBFURY_TURN_ON), width = 130, main = true,
          tip = GetString(SI_FURYSGUILDTOOLSET_TURNS_AUTO_INVITE_ON_AS_FILL_2),
          fn = function() Invite:Toggle() end },
        -- Copy code ad moved into the panel's Code ad row (as "Copy").
    }
end

-- The ad without the invite code, for when Invite by code is off.
-- One sentence without its {code} part: "X or Y" keeps Y, else the text before the last comma
-- (nil when there is none).
local function CutCode(sentence, stop, at)
    local before = sentence:sub(1, at - 1)
    local wordStart = before:match("()%S+%s*$") or at
    local _, orEnd = sentence:find("%sor%s+", at)
    if orEnd then
        local head, tail = sentence:sub(1, wordStart - 1), sentence:sub(orEnd + 1)
        if not head:find("%S") then tail = zo_strupper(tail:sub(1, 1)) .. tail:sub(2) end
        return head .. tail .. stop
    end
    local comma = before:match(".*(),")
    return comma and sentence:sub(1, comma - 1) .. stop or nil
end

local function WithoutCode(template)
    if not template:find("{code}", 1, true) then return template end
    local out = {}
    for sentence, stop in template:gmatch("([^%.!%?]+)([%.!%?]*)") do
        local at = sentence:find("{code}", 1, true)
        out[#out + 1] = not at and sentence .. stop or CutCode(sentence, stop, at)
    end
    return table.concat(out)
end

-- Asks which kind of ad: sign-ups for the slots nobody has taken (before the group forms) or
-- replacements for what the group is missing now. The one that fits the time comes first.
-- The ad / Discord choices: sign-ups or join now (the one that fits first), plus Ping missing.
function Events:AdItems(state, missing)
    local signup, now = self:NeedText(state, state.openSignup), self:NeedText(state, state.openNow)
    local items
    if next(state.openNow) == nil then
        -- No section has a limit (a class with Attendees only): no counts to show.
        items = { { mode = "signup", label = GetString(SI_FURYSGUILDTOOLSET_ASK_FOR_SIGN_UPS) },
            { mode = "now", label = GetString(SI_FURYSGUILDTOOLSET_ASK_PEOPLE_TO_JOIN_NOW) } }
    else
        items = {
            { mode = "signup",
                label = string.format(GetString(SI_FURYSGUILDTOOLSET_ASK_FOR_SIGN_UPS_2), signup ~= "" and signup
                    or GetString(SI_FURYSGUILDTOOLSET_NO_OPEN_SIGN_UP_SLOTS)) },
            { mode = "now",
                label = string.format(GetString(SI_FURYSGUILDTOOLSET_ASK_FOR_REPLACEMENTS_JOIN_NOW), now ~= "" and now
                    or GetString(SI_FURYSGUILDTOOLSET_GROUP_IS_FULL)) },
        }
    end
    if state.mode == "now" then items[1], items[2] = items[2], items[1] end
    -- Copy for Discord also offers a ping for the missing sign-ups only.
    if missing then
        local n = #state.missing
        items[#items + 1] = { mode = "missing", label = n > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_PING_MISSING_SIGN_UPS), n)
            or GetString(SI_FURYSGUILDTOOLSET_PING_MISSING_SIGN_UPS_NOBODY_MISSING) }
    end
    return items
end

-- Find people: Advertise in guilds and Copy for Discord as submenus, Group Finder.
function Events:FindPeopleMenu(control)
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    local function Sub(missing, fn)
        local entries = {}
        for _, item in ipairs(self:AdItems(state, missing)) do
            local mode = item.mode
            entries[#entries + 1] = { label = item.label, callback = function() fn(mode) end }
        end
        return entries
    end
    ClearMenu()
    AddCustomSubMenuItem(GetString(SI_FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS), Sub(false, function(mode) self:Advertise(mode) end))
    AddCustomSubMenuItem(GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), Sub(true, function(mode) self:CopyForDiscord(mode) end))
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_GROUP_FINDER_LISTING), function() self:AskListing() end)
    ShowMenu(control)
end

-- Guild ads: one guild at a time. The next guild's ad goes in the chat box after you send
-- the one before it.
function Events:Advertise(mode)
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    if CHAT_SYSTEM:IsTextEntryOpen() then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_TYPING_IN_CHAT_SEND))
        return
    end
    local posts = {}
    mode = mode or state.mode
    local open = mode == "now" and state.openNow or state.openSignup
    if next(open) ~= nil and self:NeedText(state, open) == "" then
        U.Print(mode == "now" and (GetString(SI_FURYSGUILDTOOLSET_YOUR_GROUP_HAS_EVERY_SLOT_FILLED))
            or GetString(SI_FURYSGUILDTOOLSET_EVERY_SIGN_UP_SLOT_IS_TAKEN))
        return
    end
    local template = mode == "now" and self.sv.adText or (self.sv.signupAdText or Events.defaults.signupAdText)
    if not Invite:IsOn() then template = WithoutCode(template) end
    local text = Fill(template, self:Values(state, nil, open))
    if #text > MAX_CHAT then text = text:sub(1, MAX_CHAT) end
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        if self.sv.adGuilds[guildId] then
            posts[#posts + 1] = { channel = GUILD_CHANNELS[i], guildId = guildId, text = text }
        end
    end
    if #posts == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TICK_THE_GUILDS_TO_ADVERTISE_IN))
        return
    end
    self.adQueue = { posts = posts, total = #posts }
    EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    if #posts > 1 then
        local me = GetDisplayName()
        EVENT_MANAGER:RegisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL, function(_, channelType, _, _, _, fromDisplayName)
            local queue = self.adQueue
            if queue and queue.current and channelType == queue.current.channel and fromDisplayName == me then
                zo_callLater(function() if self.adQueue == queue and not CHAT_SYSTEM:IsTextEntryOpen() then self:NextAd() end end, 300)
            end
        end)
    end
    self:NextAd()
end

function Events:NextAd()
    local queue = self.adQueue
    local post = table.remove(queue.posts, 1)
    if not post then
        self.adQueue = nil
        EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
        return
    end
    queue.current = post
    if #queue.posts == 0 then
        self.adQueue = nil
        EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    end
    StartChatInput(post.text, post.channel)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_AD_FOR_IS_IN_THE_CHAT), U.GuildName(post.guildId),
        queue.total - #queue.posts, queue.total, #queue.posts > 0 and (GetString(SI_FURYSGUILDTOOLSET_THE_NEXT_GUILD_S_FOLLOWS)) or "")
end

-- Discord text: Discord takes headers, bold, emoji shortcodes, timestamps and up to 2000 characters.
-- The text stays plain ASCII so the game's text box keeps it.
