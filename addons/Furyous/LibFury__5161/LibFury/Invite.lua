-- Auto invite: invite by code, once, for every Fury addon.

local L = LibFury

local I = { hosts = {}, panels = {}, watchers = {} }
L.Invite = I

local INVITE_EVENT = "LibFury_Invite"
local KICK_EVENT = "LibFury_InviteKick"
local KICK_CHECK_MS = 30000
local MAX_GROUP = 12
local CODE_MAX_CHARS = 30
local AD_DEFAULT = GetString(SI_LIBFURY_WANT_IN_TYPE_CODE_IN_CHAT)
local AD_MAX_CHARS = 350   -- a chat line's limit
local AD_MAX_COUNT = 10    -- saved code ads
local FILL_SIZES = { ia = 2, group = 4, trial = 12 }
local GUILD_CHANNELS = {
    [CHAT_CHANNEL_GUILD_1] = 1, [CHAT_CHANNEL_GUILD_2] = 2, [CHAT_CHANNEL_GUILD_3] = 3,
    [CHAT_CHANNEL_GUILD_4] = 4, [CHAT_CHANNEL_GUILD_5] = 5,
    [CHAT_CHANNEL_OFFICER_1] = 1, [CHAT_CHANNEL_OFFICER_2] = 2, [CHAT_CHANNEL_OFFICER_3] = 3,
    [CHAT_CHANNEL_OFFICER_4] = 4, [CHAT_CHANNEL_OFFICER_5] = 5,
}
local PUBLIC_CHANNELS = {
    [CHAT_CHANNEL_SAY] = true, [CHAT_CHANNEL_YELL] = true, [CHAT_CHANNEL_ZONE] = true,
    [CHAT_CHANNEL_ZONE_LANGUAGE_1] = true, [CHAT_CHANNEL_ZONE_LANGUAGE_2] = true,
    [CHAT_CHANNEL_ZONE_LANGUAGE_3] = true, [CHAT_CHANNEL_ZONE_LANGUAGE_4] = true,
    [CHAT_CHANNEL_ZONE_LANGUAGE_5] = true, [CHAT_CHANNEL_ZONE_LANGUAGE_6] = true,
    [CHAT_CHANNEL_ZONE_LANGUAGE_7] = true,
}
local PUBLIC = "pub"   -- the Public chat pick in Listen in
local ALL = "all"

-- Saved settings: code, fill, kick, minutes, listen ("all" or a set of guildIds and "pub"),
-- warned (the one-time public chat note was shown), seeded (settings were set at least once).
local function S()
    L.sv = L.sv or LibFury_Saved or {}
    L.sv.invite = L.sv.invite or {}
    return L.sv.invite
end

-- Runtime only: on, size (a picked size), dynamic, event (The event's group picked), paused, pending, seen, offlineSince.
local run = {}

-- Hosts, the event and change notes
function I:AddHost(host)
    self.hosts[#self.hosts + 1] = host
    if not self.groupWait then
        self.groupWait = true
        EVENT_MANAGER:RegisterForEvent("LibFury_InviteGroupPage", EVENT_PLAYER_ACTIVATED, function()
            EVENT_MANAGER:UnregisterForEvent("LibFury_InviteGroupPage", EVENT_PLAYER_ACTIVATED)
            I:HookGroupPage()
        end)
    end
end

function I:ActiveHost()
    for _, host in ipairs(self.hosts) do
        if host.active() then return host end
    end
    return nil
end

function I:HostChanged()
    if run.on and not self:ActiveHost() then
        self:TurnOff(GetString(SI_LIBFURY_AUTO_INVITE_IS_OFF_TURNED_OFF))
    end
    self:Changed()
end

function I:SetEventSource(fn)
    self.eventSource = fn
end

function I:Event()
    return self.eventSource and self.eventSource() or nil
end

function I:OnChange(fn)
    self.watchers[#self.watchers + 1] = fn
end

function I:Changed()
    for _, panel in ipairs(self.panels) do
        if not panel.root:IsHidden() then panel:Update() end
    end
    for _, fn in ipairs(self.watchers) do fn() end
end

-- One chat line, from the first addon that has Auto invite turned on.
function I:Say(text, kind)
    local host = self:ActiveHost() or self.hosts[1]
    if host then host.chat(text, kind) end
end

-- Older settings, the first time only (Guild Toolset hands over its Events settings).
-- t = { code =, fill =, kick =, minutes =, guilds = { [guildId] = true } }
function I:Seed(t)
    local s = S()
    if s.seeded then return end
    s.seeded = true
    s.code = t.code
    s.fill = t.fill
    s.kick = t.kick
    s.minutes = t.minutes
    if t.guilds and next(t.guilds) ~= nil then
        local set = {}
        for guildId in pairs(t.guilds) do set[guildId] = true end
        s.listen = set
    end
end

-- Settings
function I:Code() return S().code or "X" end

-- Code ad: the line Copy code ad puts in the chat box. {code} is swapped for the code. More than one.
-- Saved in .ads (a list, in the order made) and .adPick (the one Copy code ad uses). The one older .ad
-- becomes Ad 1; .ad itself is left as it was.
local function Ads()
    local s = S()
    if type(s.ads) ~= "table" then s.ads = { s.ad or AD_DEFAULT } end
    return s.ads
end
function I:AdCount()
    local ads, n = Ads(), 0
    while ads[n + 1] ~= nil do n = n + 1 end
    return n
end
function I:AdPick()
    local pick = S().adPick
    if type(pick) ~= "number" or pick < 1 or pick > self:AdCount() then pick = 1 end
    return pick
end
function I:Ad(index) return Ads()[index or self:AdPick()] or AD_DEFAULT end
function I:AdText(template)
    if type(template) ~= "string" then template = self:Ad() end
    return (string.gsub(template, "{code}", function() return self:Code() end))
end
function I:SetAd(text, index)
    text = zo_strtrim(text or "")
    if text == "" then text = AD_DEFAULT end
    index = index or self:AdPick()
    local ads = Ads()
    if index < 1 or index > self:AdCount() or ads[index] == text then self:Changed() return end
    ads[index] = text
    S().seeded = true
    self:Changed()
end
function I:PickAd(index)
    if type(index) == "number" and index >= 1 and index <= self:AdCount() then S().adPick = index end
    self:Changed()
end
-- A new ad (the default line), picked. False when there are already AD_MAX_COUNT.
function I:AddAd()
    local n = self:AdCount()
    if n >= AD_MAX_COUNT then return false end
    Ads()[n + 1] = AD_DEFAULT
    S().adPick = n + 1
    S().seeded = true
    self:Changed()
    return true
end
-- Removes one ad; the last one left can't be removed.
function I:DeleteAd(index)
    local n, ads = self:AdCount(), Ads()
    if n <= 1 or type(index) ~= "number" or index < 1 or index > n then return end
    for i = index, n - 1 do ads[i] = ads[i + 1] end
    ads[n] = nil
    S().adPick = zo_max(1, index - 1)
    self:Changed()
end
-- "Ad 2: Vet dungeon run, need 2..." for the drop-down: the first words, cut at a space.
function I:AdLabel(index)
    local text = self:AdText(self:Ad(index))
    if #text > 36 then
        local cut = 36
        local space = string.find(string.sub(text, 1, 36), " [^ ]*$")
        if space and space > 12 then cut = space - 1 end
        while cut > 1 and string.byte(text, cut + 1) and string.byte(text, cut + 1) >= 128 and string.byte(text, cut + 1) < 192 do
            cut = cut - 1   -- never cut inside a letter (UTF-8)
        end
        text = string.sub(text, 1, cut) .. "..."
    end
    return string.format(GetString(SI_LIBFURY_AD), index, text)
end
function I:IsOn() return run.on == true end
function I:IsPaused() return run.on == true and run.paused == true end
function I:Kick() return S().kick == true end
function I:Minutes() return S().minutes or 10 end

-- "ON", "FULL (paused)" or "OFF".
function I:StateText()
    if run.on and run.paused then return GetString(SI_LIBFURY_FULL_PAUSED) end
    if run.on then return "ON" end
    return "OFF"
end

-- Fill to: saved; with none saved, Dynamic group. "event" with no event counts as Dynamic group. Only
-- "The event's group" uses the pasted event (its size and CP); every other pick ignores it, and with
-- nothing saved it starts on Dynamic group even with an event pasted.
function I:Fill()
    local fill = S().fill or "dynamic"
    if fill == "event" and not self:Event() then fill = "dynamic" end
    return fill
end

function I:SetFill(id)
    S().fill = id
    S().seeded = true
    if run.on then self:TurnOn() else self:Changed() end
end

function I:SetCode(text)
    local code = zo_strtrim(text or "")
    if code == "" or code == self:Code() then self:Changed() return end
    S().code = code
    S().seeded = true
    self:Say(string.format(GetString(SI_LIBFURY_THE_INVITE_CODE_IS_NOW), code))
    self:Changed()
end

function I:SetKick(on)
    S().kick = on
    S().seeded = true
    self:RegisterKick()
    if on then
        self:Say(string.format(GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_IS_ON_WHILE), self:Minutes()))
    else
        self:Say(GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_IS_OFF))
    end
    self:Changed()
end

function I:SetMinutes(text)
    local minutes = tonumber(text)
    if minutes then
        minutes = zo_clamp(math.floor(minutes), 1, 60)
        if minutes ~= self:Minutes() then
            S().minutes = minutes
            S().seeded = true
            self:Say(string.format(GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_AFTER_MINUTES_OFFLINE), minutes))
        end
    end
    self:Changed()
end

-- Listen in: "all" (every guild and public chat) or a set of guildIds and "pub". Nothing saved:
-- every guild, no public chat.
function I:Listen()
    local listen = S().listen
    if listen == ALL or type(listen) == "table" then return listen end
    local set = {}
    for i = 1, GetNumGuilds() do set[GetGuildId(i)] = true end
    return set
end

function I:ListensTo(key)
    local listen = self:Listen()
    return listen == ALL or listen[key] == true
end

function I:SetListen(value)
    local hadPublic = self:ListensTo(PUBLIC)
    S().listen = value
    S().seeded = true
    self:Changed()
    if not hadPublic and self:ListensTo(PUBLIC) then self:PublicNote() end
end

-- The one-time note when public chat is first ticked with a short code.
function I:PublicNote()
    local s = S()
    if s.warned or #self:Code() >= 3 or not self.noteT then return end
    s.warned = true
    local code = self:Code()
    self.noteT.Confirm(GetString(SI_LIBFURY_AUTO_INVITE_PUBLIC_CHAT),
        string.format(GetString(SI_LIBFURY_YOUR_CODE_IS_IN_ZONE_SAY), code, zo_strlower(code)),
        GetString(SI_LIBFURY_KEEP_IT), function() end,
        function()
            local listen = I:Listen()
            local set = {}
            if listen == ALL then
                for i = 1, GetNumGuilds() do set[GetGuildId(i)] = true end
            else
                for key in pairs(listen) do if key ~= PUBLIC then set[key] = true end end
            end
            S().listen = set
            I:Changed()
        end)
end

-- On and off
local function GroupCount()
    local count = GetGroupSize()
    if count < 1 then count = 1 end
    return count
end

-- How big the group may get: the picked size, the event's group (only with The event's group
-- picked), or a full group.
function I:Limit()
    if run.size then return run.size end
    local ev = run.event and self:Event()
    if ev and ev.size then return ev.size end
    return MAX_GROUP
end

-- One line on what it does right now (the panel's status line and the "on" line).
function I:Status()
    local fill, ev = self:Fill(), self:Event()
    if FILL_SIZES[fill] then
        return string.format(GetString(SI_LIBFURY_IT_INVITES_ANYONE_WHO_TYPES_IT), FILL_SIZES[fill])
    end
    if fill == "event" and ev then
        if (ev.minCP or 0) > 0 then
            return string.format(GetString(SI_LIBFURY_IT_INVITES_FOR_EVENT_CP), ev.title or GetString(SI_LIBFURY_THE_EVENT), ev.size
                or MAX_GROUP, ev.minCP)
        end
        return string.format(GetString(SI_LIBFURY_IT_INVITES_FOR_EVENT), ev.title or GetString(SI_LIBFURY_THE_EVENT), ev.size or MAX_GROUP)
    end
    return GetString(SI_LIBFURY_DYNAMIC_GROUP_IT_INVITES_ANYONE_WHO)
end

-- Turns it on as Fill to says (again, when it's already on).
function I:TurnOn()
    if not self:ActiveHost() then return end
    local fill = self:Fill()
    run.size, run.dynamic, run.event = nil, nil, nil
    if FILL_SIZES[fill] then
        local have = GroupCount()
        if have >= FILL_SIZES[fill] then
            self:Say(string.format(GetString(SI_LIBFURY_YOUR_GROUP_ALREADY_HAS_SO_THERE), have, FILL_SIZES[fill]))
            if run.on then self:TurnOff() end
            return
        end
        run.size = FILL_SIZES[fill]
    elseif fill == "event" then
        run.event = true
    else
        run.dynamic = true
    end
    run.on = true
    run.paused = nil
    run.seen = nil      -- a fresh start forgets who typed the code before
    run.pending = {}
    self:Register()
    self:Say(string.format(GetString(SI_LIBFURY_AUTO_INVITE_IS_ON_CODE), self:Code(), self:Status()))
    self:CheckSize()
    self:Changed()
end

function I:TurnOff(message)
    local was = run.on
    run.on, run.size, run.dynamic, run.event, run.paused, run.pending, run.seen = nil, nil, nil, nil, nil, nil, nil
    self:Register()
    if was or message then self:Say(message or GetString(SI_LIBFURY_AUTO_INVITE_IS_OFF)) end
    self:Changed()
end

function I:Toggle()
    if run.on then self:TurnOff() else self:TurnOn() end
end

-- Full group: pause (Dynamic group) or turn off (a picked size, the event's group).
function I:CheckSize()
    if not run.on then return end
    local have, limit = GroupCount(), self:Limit()
    if run.size and have >= run.size then
        self:TurnOff(string.format(GetString(SI_LIBFURY_YOUR_GROUP_HAS_NOW_THE_SIZE), have))
        return
    end
    if run.event and have >= limit then
        self:TurnOff(string.format(GetString(SI_LIBFURY_YOUR_GROUP_HAS_NOW_THE_EVENT), have))
        return
    end
    if have >= limit and not run.paused then
        run.paused = true
        self:Say(string.format(GetString(SI_LIBFURY_YOUR_GROUP_HAS_NOW_SO_IT), have), "minor")
        self:Changed()
    elseif have < limit and run.paused then
        run.paused = nil
        self:Say(string.format(GetString(SI_LIBFURY_A_SPOT_OPENED_OF_AUTO_INVITE), have, limit, self:Code()), "minor")
        self:Changed()
    end
end

-- Listening
local function Low(name) return zo_strlower(tostring(name or "")) end

local function InGroup()
    local group = {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then group[Low(GetUnitDisplayName(tag))] = true end
    end
    group[Low(GetDisplayName())] = true
    return group
end

-- Chat text without the game's markup (icons, colors, links), for comparing.
local function PlainChat(text)
    text = tostring(text or "")
    text = text:gsub("|t[^|]*|t", ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|H[^|]*|h(.-)|h", "%1")
    return zo_strtrim(text)
end

-- The CP someone shows in a guild you share, or nil when unknown.
local function GuildCP(name, guildId)
    for i = 1, GetNumGuilds() do
        local id = GetGuildId(i)
        if not guildId or id == guildId then
            local index = GetGuildMemberIndexFromDisplayName(id, name)
            if index then
                local _, _, _, _, _, _, championRank = GetGuildMemberCharacterInfo(id, index)
                return championRank
            end
        end
    end
    return nil
end

function I:OnMessage(channelType, text, from)
    if not run.on then return end
    local code = zo_strlower(zo_strtrim(self:Code()))
    if code == "" or zo_strlower(PlainChat(text)) ~= code then return end
    if not from or from == "" or Low(from) == Low(GetDisplayName()) then return end
    local guildId
    local index = GUILD_CHANNELS[channelType]
    if index then
        if index > GetNumGuilds() then return end
        guildId = GetGuildId(index)
        if not self:ListensTo(guildId) then return end
    elseif PUBLIC_CHANNELS[channelType] then
        if not self:ListensTo(PUBLIC) then return end
    elseif channelType ~= CHAT_CHANNEL_WHISPER then
        return
    end
    local group = InGroup()
    if group[Low(from)] then return end
    -- One answer per person a minute, whatever it is. A new run starts fresh.
    run.seen = run.seen or {}
    local now = GetTimeStamp()
    if run.seen[from] and now - run.seen[from] < 60 then return end
    run.seen[from] = now
    local link = ZO_LinkHandler_CreateDisplayNameLink(from)
    if not IsUnitSoloOrGroupLeader("player") then
        self:Say(string.format(GetString(SI_LIBFURY_TYPED_THE_INVITE_CODE_BUT_ONLY), link), "minor")
        return
    end
    -- Invites still waiting for an answer (up to a minute) count too, so a group of 4 doesn't get 5
    -- people when several type the code at once. Someone already in the group comes off the waiting
    -- list.
    local pending = 0
    run.pending = run.pending or {}
    for name, at in pairs(run.pending) do
        if now - at > 60 or group[Low(name)] then run.pending[name] = nil else pending = pending + 1 end
    end
    if run.paused or GroupCount() + pending >= self:Limit() then
        self:Say(string.format(GetString(pending > 0 and SI_LIBFURY_TYPED_THE_INVITE_CODE_GROUP_FULL_PENDING
                    or SI_LIBFURY_TYPED_THE_INVITE_CODE_GROUP_FULL),
                link),
            "minor")
        return
    end
    local ev = run.event and self:Event()   -- CP only for The event's group
    local minCP = ev and ev.minCP or 0
    local cp = GuildCP(from, guildId)
    if minCP > 0 and cp and cp < minCP then
        self:Say(string.format(GetString(SI_LIBFURY_TYPED_THE_INVITE_CODE_BUT_HAS), link, cp, minCP), "minor")
        return
    end
    GroupInviteByName(from)
    run.pending[from] = now
    if cp then
        self:Say(string.format(GetString(SI_LIBFURY_INVITED_TYPED_THE_CODE_CP), link, cp), "minor")
    else
        self:Say(string.format(GetString(SI_LIBFURY_INVITED_TYPED_THE_CODE), link), "minor")
    end
end

-- Listens only while it's on.
function I:Register()
    EVENT_MANAGER:UnregisterForEvent(INVITE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL)
    EVENT_MANAGER:UnregisterForEvent(INVITE_EVENT, EVENT_GROUP_MEMBER_JOINED)
    EVENT_MANAGER:UnregisterForEvent(INVITE_EVENT, EVENT_GROUP_MEMBER_LEFT)
    EVENT_MANAGER:UnregisterForEvent(INVITE_EVENT, EVENT_GROUP_INVITE_RESPONSE)
    if run.on then
        -- An invite that failed (in another group, declined, not found...) frees its spot at once.
        EVENT_MANAGER:RegisterForEvent(INVITE_EVENT, EVENT_GROUP_INVITE_RESPONSE, function(_, _, response, displayName)
            if not (run.pending and displayName) then return end
            if response == GROUP_INVITE_RESPONSE_ACCEPTED or response == GROUP_INVITE_RESPONSE_INVITED
                or response == GROUP_INVITE_RESPONSE_CONSIDERING_OTHER then return end
            for name in pairs(run.pending) do
                if Low(name) == Low(displayName) then run.pending[name] = nil end
            end
        end)
        EVENT_MANAGER:RegisterForEvent(INVITE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL, function(_, channelType, _, text, _, from)
            I:OnMessage(channelType, text, from)
        end)
        -- The group's size can lag the event a moment, so check a bit later.
        EVENT_MANAGER:RegisterForEvent(INVITE_EVENT, EVENT_GROUP_MEMBER_JOINED, function(_, _, displayName)
            if run.pending and displayName then run.pending[displayName] = nil end
            zo_callLater(function() I:CheckSize() end, 500)
        end)
        EVENT_MANAGER:RegisterForEvent(INVITE_EVENT, EVENT_GROUP_MEMBER_LEFT, function(_, _, _, isLocalPlayer, _, displayName)
            if isLocalPlayer and run.on then
                I:TurnOff(GetString(SI_LIBFURY_YOU_LEFT_THE_GROUP_OR_IT))
                return
            end
            if displayName and run.offlineSince then run.offlineSince[displayName] = nil end
            zo_callLater(function() I:CheckSize() end, 500)
        end)
    end
    self:RegisterKick()
end

-- Kick offline members: while it's on (or paused) and you lead the group, a member offline for the set
-- minutes is removed from the group. Checked every 30 seconds.
function I:RegisterKick()
    EVENT_MANAGER:UnregisterForUpdate(KICK_EVENT)
    if run.on and self:Kick() then
        run.offlineSince = run.offlineSince or {}
        EVENT_MANAGER:RegisterForUpdate(KICK_EVENT, KICK_CHECK_MS, function() I:CheckOffline() end)
        self:CheckOffline()
    else
        run.offlineSince = nil
    end
end

-- One group member: being online clears their clock; offline starts it, and past the limit removes them.
local function TrackOffline(self, tag, name, now, limit)
    if IsUnitOnline(tag) then
        run.offlineSince[name] = nil
        return
    end
    local since = run.offlineSince[name]
    if not since then
        run.offlineSince[name] = now
    elseif now - since >= limit then
        run.offlineSince[name] = nil
        GroupKick(tag)
        self:Say(string.format(GetString(SI_LIBFURY_REMOVED_FROM_THE_GROUP_OFFLINE_FOR),
            ZO_LinkHandler_CreateDisplayNameLink(name), math.floor((now - since) / 60)), "minor")
    end
end

function I:CheckOffline()
    if not (run.on and self:Kick() and run.offlineSince) then return end
    if not IsUnitGroupLeader("player") then return end
    local now = GetTimeStamp()
    local limit = self:Minutes() * 60
    local seen = {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        local name = tag and not AreUnitsEqual(tag, "player") and GetUnitDisplayName(tag)
        if name and name ~= "" then
            seen[name] = true
            TrackOffline(self, tag, name, now, limit)
        end
    end
    for name in pairs(run.offlineSince) do
        if not seen[name] then run.offlineSince[name] = nil end
    end
end

-- A line for the chat box telling people to type the code. You press Enter.
function I:CopyAd()
    if CHAT_SYSTEM:IsTextEntryOpen() then
        self:Say(GetString(SI_LIBFURY_YOU_RE_TYPING_IN_CHAT_SEND))
        return
    end
    StartChatInput(self:AdText())
end

-- The game's Group page: one button at the top right while Auto invite is turned on in an addon. Click
-- turns Auto invite on or off; the gear opens Auto invite.
local GEAR = "EsoUI/Art/ChatWindow/chat_options_%s.dds"

local function ListenText()
    local listen = I:Listen()
    if listen == ALL then return GetString(SI_BUFFS_OPTIONS_ALL_ENABLED) end
    local parts = {}
    if type(listen) == "table" then
        if listen[PUBLIC] then parts[#parts + 1] = GetString(SI_LIBFURY_PUBLIC_CHAT) end
        for i = 1, GetNumGuilds() do
            local id = GetGuildId(i)
            if listen[id] then parts[#parts + 1] = GetGuildName(id) end
        end
    end
    if #parts == 0 then return GetString(SI_LIBFURY_WHISPERS_ONLY) end
    return table.concat(parts, ", ")
end

local function GroupTip(control)
    InitializeTooltip(InformationTooltip, control, TOPRIGHT, 0, 6, BOTTOMRIGHT)
    SetTooltipText(InformationTooltip, string.format(GetString(SI_LIBFURY_AUTO_INVITE_CODE_LISTEN_IN_WHISPERS),
        I:Code(), ListenText(), I:Status(),
        run.on and (GetString(SI_LIBFURY_CLICK_TO_TURN_IT_OFF_THE)) or GetString(SI_LIBFURY_CLICK_TO_TURN_IT_ON_THE)))
end

local function BuildGroupBar()
    local bar = WINDOW_MANAGER:CreateTopLevelWindow("LibFury_InviteGroupBar")
    bar:SetDimensions(250, 46)
    bar:SetDrawTier(DT_MEDIUM)
    bar:SetAnchor(BOTTOMRIGHT, ZO_GroupList, TOPRIGHT, 0, -18)
    bar:SetHidden(true)
    -- The button and the gear share one small box (the game's own drop-down backdrop), so the gear
    -- reads as part of Auto invite.
    local box = WINDOW_MANAGER:CreateControlFromVirtual("LibFury_InviteGroupBarBox", bar, "ZO_DefaultBackdrop")
    box:ClearAnchors()
    box:SetAnchorFill(bar)
    box:SetDrawLayer(DL_BACKGROUND)
    local gear = WINDOW_MANAGER:CreateControl("LibFury_InviteGroupBarGear", bar, CT_BUTTON)
    gear:SetDimensions(28, 28)
    gear:SetAnchor(RIGHT, bar, RIGHT, -8, 0)
    gear:SetNormalTexture(string.format(GEAR, "up"))
    gear:SetPressedTexture(string.format(GEAR, "down"))
    gear:SetMouseOverTexture(string.format(GEAR, "over"))
    gear:SetHandler("OnClicked", function()
        local host = I:ActiveHost()
        if host then host.open() end
    end)
    gear:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, TOPRIGHT, 0, 6, BOTTOMRIGHT)
        SetTooltipText(InformationTooltip, GetString(SI_LIBFURY_OPEN_AUTO_INVITE_CODE_FILL_TO))
    end)
    gear:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    local button = WINDOW_MANAGER:CreateControlFromVirtual("LibFury_InviteGroupBarToggle", bar, "ZO_DefaultButton")
    button:SetDimensions(200, 30)
    button:SetAnchor(RIGHT, gear, LEFT, -6, 0)
    button:SetHandler("OnClicked", function(control)
        I:Toggle()
        GroupTip(control)
    end)
    button:SetHandler("OnMouseEnter", GroupTip)
    button:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    bar.button = button
    return bar
end

function I:UpdateGroupButton()
    local bar = self.groupBar
    if not bar then return end
    local state = self:StateText()
    bar.button:SetText((state == "ON" and GetString(SI_LIBFURY_AUTO_INVITE_BUTTON_ON))
        or (state == "OFF" and GetString(SI_LIBFURY_AUTO_INVITE_BUTTON_OFF)) or GetString(SI_LIBFURY_AUTO_INVITE_BUTTON_FULL))
end

function I:ShowGroupButton(show)
    if show and not self:ActiveHost() then show = false end
    if not show then
        if self.groupBar then self.groupBar:SetHidden(true) end
        return
    end
    self.groupBar = self.groupBar or BuildGroupBar()
    self:UpdateGroupButton()
    self.groupBar:SetHidden(false)
end

function I:HookGroupPage()
    if self.groupHooked then return end  -- GROUP_LIST_FRAGMENT is the game's own, always there by player activated
    self.groupHooked = true
    GROUP_LIST_FRAGMENT:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            I:ShowGroupButton(true)
        elseif newState == SCENE_FRAGMENT_HIDING then
            I:ShowGroupButton(false)
        end
    end)
    self.watchers[#self.watchers + 1] = function()
        if I.groupBar and not I.groupBar:IsHidden() then I:ShowGroupButton(true) end
    end
end

-- Fury's Command Center: one tile, registered by the first addon that asks.
function I:Tile(cc, addonName)
    if self.tiled then return end
    self.tiled = true
    cc:RegisterTile({
        id = "LibFury.autoInvite",
        addon = addonName,
        name = GetString(SI_LIBFURY_AUTO_INVITE_2),
        glyph = "EsoUI/Art/MainMenu/menuBar_group_up.dds",
        order = 30,
        count = function()
            if not run.on then return 0 end
            return 1, "good"
        end,
        line = function()
            if not run.on then return GetString(SI_LIBFURY_AUTO_INVITE_IS_OFF_2) end
            return string.format(GetString(SI_LIBFURY_AUTO_INVITE_OF_CODE), run.paused and (GetString(SI_LIBFURY_FULL_2))
                or GetString(SI_LIBFURY_ON_4), GroupCount(), I:Limit(), I:Code())
        end,
        tip = GetString(SI_LIBFURY_LIGHTS_WHILE_AUTO_INVITE_IS_ON),
        open = function()
            local host = I:ActiveHost() or I.hosts[1]
            if host then host.open() end
        end,
    })
end

-- Code ad pop-up: Add and Edit open it. A bigger text box, the letter count, Default, Cancel and Save.
-- Enter saves, Esc cancels. Made the first time it is needed, with the look of the addon whose panel
-- opened it.
local ED_W, ED_PAD, ED_BOX_H = 520, 20, 96
local editor

local function AdEditor(T)
    if editor then return editor end
    local name = "LibFury_InviteAdEditor"
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDrawTier(T.POPUP_TIER)
    win:SetDrawLevel(T.POPUP_LEVEL)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetWidth(ED_W)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -80)
    win:SetHidden(true)
    local edge = T.Rect(name .. "Edge", win, T.EDGE, DL_BACKGROUND, 0)
    edge:SetAnchorFill(win)
    local fill = T.Rect(name .. "Fill", win, T.PANEL, DL_BACKGROUND, 1)
    fill:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
    fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -1, -1)
    local line = T.Rect(name .. "Line", win, T.VIOLET, DL_BACKGROUND, 2)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
    line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -1, 1)
    line:SetHeight(2)

    local e = { win = win }
    e.title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    e.title:SetFont(T.FONT_SECTION)
    e.title:SetWidth(ED_W - 2 * ED_PAD)
    T.Paint(e.title, T.BLUE)
    e.title:SetAnchor(TOPLEFT, win, TOPLEFT, ED_PAD, 16)

    e.back = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Text", win, "ZO_MultiLineEditBackdrop_Keyboard")
    e.back:SetDimensions(ED_W - 2 * ED_PAD, ED_BOX_H)
    e.back:SetAnchor(TOPLEFT, e.title, BOTTOMLEFT, 0, 12)
    e.box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "TextBox", e.back, "ZO_DefaultEditMultiLineForBackdrop")
    e.box:SetMaxInputChars(AD_MAX_CHARS)
    T.SkinEdit(e.back, e.box)
    T.Tip(e.back, GetString(SI_LIBFURY_THE_LINE_COPY_PUTS_IN_THE))

    e.count = WINDOW_MANAGER:CreateControl(name .. "Count", win, CT_LABEL)
    e.count:SetFont(T.FONT_SMALL)
    T.Paint(e.count, T.MUTED)
    e.count:SetAnchor(TOPLEFT, e.back, BOTTOMLEFT, 0, 10)
    e.default = T.Button(name .. "Default", win, GetString(SI_LIBFURY_DEFAULT), function()
        e.box:SetText(AD_DEFAULT)
    end, string.format(GetString(SI_LIBFURY_PUTS_THE_FIRST_LINE_IN_THE_BOX), AD_DEFAULT))
    e.default:SetWidth(110)
    e.default:SetAnchor(TOPRIGHT, e.back, BOTTOMRIGHT, 0, 6)

    local function Close()
        e.index = nil
        e.box:LoseFocus()
        win:SetHidden(true)
        T.HideTip()
    end
    local function Save()
        if win:IsHidden() then return end
        local text = string.gsub(e.box:GetText() or "", "[\r\n]+", " ")
        local index = e.index
        if index == "new" then
            if not I:AddAd() then Close() return end
            index = I:AdPick()
        end
        I:SetAd(text, index)
        Close()
    end
    e.save = T.Button(name .. "Save", win, GetString(SI_SAVE), Save, GetString(SI_LIBFURY_SAVES_THIS_CODE_AD_ENTER), "main")
    e.save:SetDimensions(150, 30)
    e.save:SetAnchor(TOPRIGHT, e.default, BOTTOMRIGHT, 0, 16)
    e.cancel = T.Button(name .. "Cancel", win, GetString(SI_DIALOG_CANCEL), Close, GetString(SI_LIBFURY_CLOSES_THIS_AND_CHANGES_NOTHING_ESC))
    e.cancel:SetDimensions(120, 30)
    e.cancel:SetAnchor(RIGHT, e.save, LEFT, -10, 0)
    win:SetHeight(16 + 30 + 12 + ED_BOX_H + 6 + 30 + 16 + 30 + 16)

    e.box:SetHandler("OnTextChanged", function(control)
        e.count:SetText(string.format(GetString(SI_LIBFURY_CODE_IS_YOUR_CODE_OF_LETTERS), #I:AdText(control:GetText()), AD_MAX_CHARS))
    end)
    e.box:SetHandler("OnEnter", Save)
    e.box:SetHandler("OnEscape", Close)
    win:SetHandler("OnMouseUp", function() e.box:TakeFocus() end)
    T.FadeIn(win)

    -- index: a saved ad's number, or "new" for Add.
    function e:Open(index)
        self.index = index
        if index == "new" then
            self.title:SetText(GetString(SI_LIBFURY_NEW_CODE_AD))
            self.box:SetText(AD_DEFAULT)
        else
            self.title:SetText(string.format(GetString(SI_LIBFURY_EDIT_CODE_AD), index))
            self.box:SetText(I:Ad(index))
        end
        self.win:SetHidden(false)
        self.box:TakeFocus()
    end
    editor = e
    return e
end

-- The panel, the same in every addon. T is that addon's look (LibFury:New); name the first part of its control
-- names. opts.wide puts How it works beside the settings (else under them); opts.buttons adds Turn on at the
-- bottom (Copy code ad moved up into the Code ad row) (a window without a footer of its own).
local LEFT_W, ROW_LABEL = 540, 150

function I:Panel(T, parent, name, opts)
    opts = opts or {}
    self.noteT = self.noteT or T
    local root = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    local p = { root = root, T = T }
    local function Label(key, text, font, color)
        local label = WINDOW_MANAGER:CreateControl("$(parent)" .. key, root, CT_LABEL)
        label:SetFont(font or T.FONT_BODY)
        label:SetText(text or "")
        T.Paint(label, color or T.TEXT)
        return label
    end
    local function Box(key, width, maxChars, tip)
        local back = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)" .. key, root, "ZO_SingleLineEditBackdrop_Keyboard")
        back:SetDimensions(width, 28)
        local box = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Box", back, "ZO_DefaultEditForBackdrop")
        box:SetMaxInputChars(maxChars)
        box:SetHandler("OnEnter", function(control) control:LoseFocus() end)
        T.SkinEdit(back, box)
        T.Tip(back, tip)
        return back, box
    end
    local function Row(key, text, above, gap)
        local label = Label(key, text, nil, T.SUB)
        label:SetWidth(ROW_LABEL)
        label:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, gap)
        return label
    end

    p.head = Label("Head", GetString(SI_LIBFURY_INVITE_BY_CODE), T.FONT_HEADER, T.BLUE)
    p.head:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    p.state = Label("State", "")
    p.state:SetAnchor(LEFT, p.head, RIGHT, 14, 0)
    p.onOff = T.Button("$(parent)OnOff", root, GetString(SI_LIBFURY_TURN_ON), function() I:Toggle() end, function()
        return string.format(GetString(SI_LIBFURY_TURNS_AUTO_INVITE_ON_AS_FILL), I:Code())
    end)
    p.onOff:SetAnchor(LEFT, p.state, RIGHT, 14, 0)
    p.status = Label("Status", "", T.FONT_SMALL, T.MUTED)
    p.status:SetWidth(LEFT_W)
    p.status:SetAnchor(TOPLEFT, p.head, BOTTOMLEFT, 0, 8)

    local codeLabel = Row("CodeLabel", "Code", p.status, 16)
    p.codeBack, p.codeBox = Box("Code", 160, CODE_MAX_CHARS, GetString(SI_LIBFURY_THE_INVITE_CODE_THE_WHOLE_CHAT))
    p.codeBack:SetAnchor(LEFT, codeLabel, RIGHT, 0, 0)
    p.codeBox:SetHandler("OnEscape", function(control)
        control:SetText(I:Code())
        control:LoseFocus()
    end)
    p.codeBox:SetHandler("OnFocusLost", function(control) I:SetCode(control:GetText()) end)

    local fillLabel = Row("FillLabel", GetString(SI_LIBFURY_FILL_TO), codeLabel, 20)
    p.fill = T.DropDown("$(parent)Fill", root)
    p.fill:SetAnchor(LEFT, fillLabel, RIGHT, 0, 0)

    local listenLabel = Row("ListenLabel", GetString(SI_LIBFURY_LISTEN_IN), fillLabel, 20)
    p.listen = T.DropDown("$(parent)Listen", root)
    p.listen:SetAnchor(LEFT, listenLabel, RIGHT, 0, 0)

    local kickLabel = Row("KickLabel", GetString(SI_LIBFURY_OFFLINE_MEMBERS), listenLabel, 20)
    p.kick = T.Button("$(parent)Kick", root, "", function() I:SetKick(not I:Kick()) end,
        GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_WHILE_AUTO_INVITE))
    p.kick:SetWidth(170)
    p.kick:SetAnchor(LEFT, kickLabel, RIGHT, 0, 0)
    local after = Label("KickAfter", GetString(SI_LIBFURY_AFTER))
    after:SetAnchor(LEFT, p.kick, RIGHT, 10, 0)
    p.minutesBack, p.minutesBox = Box("Minutes", 50, 2, GetString(SI_LIBFURY_MINUTES_SOMEONE_HAS_TO_BE_OFFLINE))
    p.minutesBack:SetAnchor(LEFT, after, RIGHT, 8, 0)
    p.minutesBox:SetTextType(TEXT_TYPE_NUMERIC_UNSIGNED_INT)
    p.minutesBox:SetHandler("OnFocusLost", function(control) I:SetMinutes(control:GetText()) end)
    local minutes = Label("KickMinutes", GetString(SI_LIBFURY_MINUTES))
    minutes:SetAnchor(LEFT, p.minutesBack, RIGHT, 8, 0)

    local adLabel = Row("AdLabel", GetString(SI_LIBFURY_CODE_AD), kickLabel, 20)
    -- A drop-down of saved ads, and under it Add, Edit, Copy, Delete. Add and Edit open the Code ad
    -- pop-up. Copy moved here from the bottom of the window.
    p.adPick = T.DropDown("$(parent)AdPick", root)
    p.adPick:SetAnchor(LEFT, adLabel, RIGHT, 0, 0)
    local AD_BUTTON_W = 90
    p.adAdd = T.Button("$(parent)AdAdd", root, GetString(SI_GAMEPAD_TRADE_ADD), function() AdEditor(T):Open("new") end,
        string.format(GetString(SI_LIBFURY_ADDS_A_NEW_CODE_AD_UP), AD_MAX_COUNT))
    p.adAdd:SetWidth(AD_BUTTON_W)
    p.adEdit = T.Button("$(parent)AdEdit", root, GetString(SI_GROUP_FINDER_EDIT_GROUP), function() AdEditor(T):Open(I:AdPick()) end,
        GetString(SI_LIBFURY_CHANGES_THE_PICKED_CODE_AD_IN))
    p.adEdit:SetWidth(AD_BUTTON_W)
    p.adCopy = T.Button("$(parent)AdCopy", root, GetString(SI_UI_ERROR_COPY), function() I:CopyAd() end,
        GetString(SI_LIBFURY_PUTS_THE_PICKED_CODE_AD_IN))
    p.adCopy:SetWidth(AD_BUTTON_W)
    p.adDelete = T.Button("$(parent)AdDelete", root, GetString(SI_MAIL_READ_DELETE), function()
        local index = I:AdPick()
        T.Confirm(GetString(SI_LIBFURY_DELETE_THIS_CODE_AD), I:AdLabel(index), GetString(SI_MAIL_READ_DELETE),
            function() I:DeleteAd(index) end, nil, "danger")
    end, GetString(SI_LIBFURY_DELETES_THE_PICKED_CODE_AD_ASKS))
    p.adDelete:SetWidth(AD_BUTTON_W)
    p.adBar = WINDOW_MANAGER:CreateControl("$(parent)AdBar", root, CT_CONTROL)
    p.adBar:SetDimensions(LEFT_W - ROW_LABEL, 30)
    p.adBar:SetAnchor(TOPLEFT, p.adPick, BOTTOMLEFT, 0, 8)
    p.adNote = Label("AdNote", GetString(SI_LIBFURY_COPY_PUTS_THE_PICKED_AD_IN), T.FONT_SMALL, T.MUTED)
    p.adNote:SetAnchor(TOPLEFT, p.adBar, BOTTOMLEFT, 0, 6)

    p.how = Label("How", "", T.FONT_SMALL, T.MUTED)
    if opts.wide then
        p.how:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 40, 4)
        p.how:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 4)
    else
        p.how:SetAnchor(TOPLEFT, adLabel, BOTTOMLEFT, 0, 90)
        p.how:SetWidth(LEFT_W)
    end

    if opts.buttons then
        p.turn = T.Button("$(parent)Turn", root, GetString(SI_LIBFURY_TURN_ON), function() I:Toggle() end,
            GetString(SI_LIBFURY_TURNS_AUTO_INVITE_ON_AS_FILL_2), "main")
        p.turn:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 0, 0)
    end

    function p:Update()
        local state = I:StateText()
        local color = (state == "ON" and "5EE6A0") or (state == "OFF" and "FFA45C") or "FFC857"
        self.state:SetText(string.format("|c%s%s|r", color, state))
        self.status:SetText(run.on and I:Status() or string.format(GetString(SI_LIBFURY_OFF_TURN_ON_STATUS), I:Status()))
        self.onOff:SetText(run.on and (GetString(SI_LIBFURY_TURN_OFF)) or GetString(SI_LIBFURY_TURN_ON))
        if self.turn then
            self.turn:SetText(run.on and (GetString(SI_LIBFURY_TURN_OFF)) or GetString(SI_LIBFURY_TURN_ON))
        end
        if not self.codeBox:HasFocus() then self.codeBox:SetText(I:Code()) end
        local choices = {}
        local ev = I:Event()
        if ev then
            choices[#choices + 1] = { id = "event",
                label = string.format(GetString(SI_LIBFURY_THE_EVENT_S_GROUP_THEN_OFF), ev.size or MAX_GROUP),
                tip = string.format(GetString(SI_LIBFURY_FILLS_EVENT_S_GROUP), tostring(ev.title)) }
        end
        choices[#choices + 1] = { id = "dynamic", label = GetString(SI_LIBFURY_DYNAMIC_GROUP_KEEP_IT_FULL) }
        choices[#choices + 1] = { id = "ia", label = GetString(SI_LIBFURY_IA_2_THEN_OFF) }
        choices[#choices + 1] = { id = "group", label = GetString(SI_LIBFURY_GROUP_4_THEN_OFF) }
        choices[#choices + 1] = { id = "trial", label = GetString(SI_LIBFURY_TRIAL_12_THEN_OFF) }
        T.SetDrop(self.fill, { value = I:Fill(), choices = choices, allId = false, min = 280,
            tip = GetString(SI_LIBFURY_HOW_FAR_AUTO_INVITE_GOES_WHEN),
            onPick = function(id) I:SetFill(id) end })
        local guilds = {}
        for i = 1, GetNumGuilds() do
            local id = GetGuildId(i)
            guilds[#guilds + 1] = { id = id, label = GetGuildName(id) }
        end
        T.SortChoices(guilds)
        local listen = { { id = ALL, label = GetString(SI_BUFFS_OPTIONS_ALL_ENABLED) },
            { id = PUBLIC, label = GetString(SI_LIBFURY_PUBLIC_CHAT_SAY_YELL_ZONE) } }
        for _, c in ipairs(guilds) do listen[#listen + 1] = c end
        T.SetDrop(self.listen, { value = I:Listen(), choices = listen, allId = ALL, multi = true, min = 240,
            tip = GetString(SI_LIBFURY_THE_CHATS_WHERE_TYPING_THE_CODE),
            onPick = function(value) I:SetListen(value) end })
        self.kick:SetText(I:Kick() and (GetString(SI_LIBFURY_KICK_OFFLINE_ON)) or GetString(SI_LIBFURY_KICK_OFFLINE_OFF))
        if not self.minutesBox:HasFocus() then self.minutesBox:SetText(tostring(I:Minutes())) end
        local ads = {}
        for i = 1, I:AdCount() do ads[#ads + 1] = { id = i, label = I:AdLabel(i) } end
        T.SetDrop(self.adPick, { value = I:AdPick(), choices = ads, allId = false, min = LEFT_W - ROW_LABEL,
            tip = string.format(GetString(SI_LIBFURY_YOUR_SAVED_CODE_ADS_UP_TO), AD_MAX_COUNT),
            onPick = function(id) I:PickAd(id) end })
        self.adAdd:SetHidden(#ads >= AD_MAX_COUNT)
        self.adDelete:SetHidden(#ads <= 1)
        T.LayoutBar(self.adBar, { self.adAdd, self.adEdit, self.adCopy, self.adDelete }, {}, 8)
        self.how:SetText(GetString(ev and SI_LIBFURY_HOW_IT_WORKS_TEXT_EVENT or SI_LIBFURY_HOW_IT_WORKS_TEXT))
    end

    self.panels[#self.panels + 1] = p
    p:Update()
    return p
end
