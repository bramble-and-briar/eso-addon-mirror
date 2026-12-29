-- Recruiting, invites, whisper leads, join notices and welcomes.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Recruit = GT.Recruit
local GUILD_MAX_MEMBERS, MAX_CHAT, LINK_TYPE = Recruit.GUILD_MAX_MEMBERS, Recruit.MAX_CHAT, Recruit.LINK_TYPE
local INVITE_KEEP_SECONDS, GuildChannel = Recruit.INVITE_KEEP_SECONDS, Recruit.GuildChannel
local Fill, Link = Recruit.Fill, Recruit.Link

function Recruit:Invite(guildId, name, text)
    if not U.HasPermission(guildId, GUILD_PERMISSION_INVITE) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_INVITE), U.GuildName(guildId))
        return
    end
    if U.IsMember(guildId, name) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_IN), name, U.GuildName(guildId))
        return
    end
    GuildInvite(guildId, name)   -- the hook in Applications.lua logs it as a plain invite
    self.sv.invited[guildId .. ":" .. name] = GetTimeStamp()
    self:NoteContact(guildId, name)
    -- Invites to people who whispered a keyword go in the Applications log.
    local lead = self.sv.leadList[name]
    text = text or (lead and lead.text)
    if text then self:AppInvited(guildId, name, text) end
    self.sv.leadList[name] = nil
    U.Print(GetString(SI_FURYSGUILDTOOLSET_INVITED_TO), name, U.GuildName(guildId))
    GT.Report:RefreshIfShown()
end

-- Whole words only: both sides become " word word word " and the keyword's words must appear
-- in a row. (No %f frontier patterns: ESO's Lua doesn't match them, so the old version never
-- found a keyword in game.)
local function Words(text)
    local words = {}
    for word in text:gmatch("%w+") do words[#words + 1] = word end
    return " " .. table.concat(words, " ") .. " "
end

local function MatchesKeyword(text, keyword)
    if keyword:find("%w") then
        return Words(text):find(Words(keyword), 1, true) ~= nil
    end
    return zo_strtrim(text) == keyword   -- a keyword like "+" counts only on its own
end

local REINVITE_SECONDS = 10 * 60
function Recruit:CheckLead(name, text)
    local lower = zo_strlower(text)
    local hit
    for keyword in pairs(U.ParseList(self.sv.keywords)) do
        if MatchesKeyword(lower, keyword) then hit = keyword break end
    end
    if not hit then return end
    local guildId = self:GuildId()
    if U.IsMember(guildId, name) then return end
    self:NoteContact(guildId, name)
    if self.sv.leadsAutoInvite and U.HasPermission(guildId, GUILD_PERMISSION_INVITE) then
        -- One invite per person: a second whisper while the invite is still open does nothing.
        local sent = self.sv.invited[guildId .. ":" .. name]
        if sent and GetTimeStamp() - sent < REINVITE_SECONDS then return end
        U.Tell("recruit", "minor", GetString(SI_FURYSGUILDTOOLSET_WHISPERED), name, text)
        self:Invite(guildId, name, text)
        return
    end
    self.sv.leadList[name] = { at = GetTimeStamp(), text = text }
    U.Tell("recruit", "imp", GetString(SI_FURYSGUILDTOOLSET_LEAD_WHISPERED), name, text,
        Link(string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GUILD), U.GuildName(guildId)), "invite", guildId, name))
    GT.Report:RefreshIfShown()
end

-- "Invite to (guild)" on player names in chat, for each guild where you can invite.
function Recruit:AddPlayerMenu(playerName, rawName)
    if not self.sv.playerMenu then return end
    local name = (rawName and rawName:sub(1, 1) == "@") and rawName or playerName
    if not name or name == "" or name == GetDisplayName() then return end
    local added = false
    for _, guildId in ipairs(U.GetGuildIds()) do
        if U.HasPermission(guildId, GUILD_PERMISSION_INVITE) and not U.IsMember(guildId, name) then
            local gid = guildId
            AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GUILD), U.GuildName(gid)),
                function() self:Invite(gid, name) end)
            added = true
        end
    end
    if added then ShowMenu() end
end

-- Joins and welcomes

-- The game fires this twice for an invite: once when the invite goes out (they aren't on
-- the roster yet) and again when they accept. Only the second one is a join.
function Recruit:OnMemberAdded(guildId, name)
    if name == GetDisplayName() or not U.IsMember(guildId, name) then return end
    if self.sv.score and guildId == self:GuildId() then self:CountJoin(guildId, name) end
    -- Only the guild you recruit for and guilds you turned welcomes on for. Nothing for your other guilds.
    local welcome = self:WelcomeFor(guildId)
    if not welcome and guildId ~= self:GuildId() then return end
    if self.sv.joinNotice and U.HasPermission(guildId, GUILD_PERMISSION_INVITE) then
        self:JoinNotice(guildId, name)
    end
    if welcome and (self.sv.welcomeChat or self.sv.welcomeMail) then
        self:Welcome(guildId, name, self:IsMine(guildId, name))
    end
end

-- Did you bring them in? You invited them (from this addon, or the game's invite as roster
-- history shows it), or you accepted an application in that guild in the last minute.
local ACCEPT_WINDOW_SECONDS = 60
function Recruit:IsMine(guildId, name)
    local key = guildId .. ":" .. name
    local invited = self.sv.invited[key] ~= nil
    self.sv.invited[key] = nil
    local accepted = self.acceptedAt[guildId] and GetTimeStamp() - self.acceptedAt[guildId] <= ACCEPT_WINDOW_SECONDS
    return invited or accepted == true
end

function Recruit:JoinNotice(guildId, name)
    local open, numMembers = self:OpenSlots(guildId)
    local line = string.format(GetString(SI_FURYSGUILDTOOLSET_JOINED_MEMBERS_OPEN), name, U.GuildName(guildId), numMembers,
        GUILD_MAX_MEMBERS, open)
    -- A plain join is informational; it is important only with a warning
    local kind = "minor"
    if self.sv.nearlyFull > 0 and open <= self.sv.nearlyFull then
        line = line .. (open <= 0 and (GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_IS_FULL)) or GetString(SI_FURYSGUILDTOOLSET_NEARLY_FULL))
        kind = "imp"
    end
    if self.sv.traderWarning and not self:HasTrader(guildId) then
        line = line .. GetString(SI_FURYSGUILDTOOLSET_NO_TRADER_HIRED_THIS_WEEK)
        kind = "imp"
    end
    U.Tell("recruit", kind, line)
end

-- Roster history: invites you sent from the game's own menus, so "People I invited or
-- accepted" knows about them. Welcomes themselves come from the join (OnMemberAdded), which
-- arrives at once; history can arrive later.
function Recruit:OnHistoryEvent(guildId, category, info, isLive)
    if info.eventType == GUILD_HISTORY_ROSTER_EVENT_INVITE and info.actingDisplayName == GetDisplayName()
        and GetTimeStamp() - info.timestampS < INVITE_KEEP_SECONDS and not U.IsMember(guildId, info.targetDisplayName) then
        self.sv.invited[guildId .. ":" .. info.targetDisplayName] = info.timestampS
    end
    if self.sv.appLog then self:AppHistory(guildId, info) end
end

function Recruit:Welcome(guildId, name, mine)
    if name == GetDisplayName() then return end
    if self.sv.welcomeWho == "mine" and not mine then return end
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then return end
    local _, _, _, status = GetGuildMemberInfo(guildId, index)
    local online = status ~= PLAYER_STATUS_OFFLINE
    if online and self.sv.welcomeChat then self:WelcomeInChat(guildId, name) end
    if self.sv.welcomeMail and (not online or self.sv.welcomeMailOnline) then
        self:WelcomeMail(guildId, name, online)
    end
end

-- Puts the welcome in the guild's chat box, if you aren't typing and the cooldown is over. Otherwise
-- you get a chat line with a link that does it when you're ready. One welcome for everyone.
local function NameList(names)
    if #names == 1 then return names[1] end
    return table.concat(names, ", ", 1, #names - 1) .. GetString(SI_LIST_AND_SEPARATOR) .. names[#names]
end

function Recruit:WelcomeInChat(guildId, name, fromLink)
    local welcome = self:WelcomeFor(guildId)
    local channel = GuildChannel(guildId)
    if not (welcome and channel) or zo_strtrim(welcome.text or "") == "" then return end
    -- in a fight the chat box is never opened by itself (it would take your keys): the chat line
    -- with its [Say welcome] link comes instead
    local fighting = not fromLink and IsUnitInCombat("player")
    local b = self.welcomeBatch
    if not fighting and b and b.guildId == guildId and CHAT_SYSTEM.textEntry:GetText() == b.text then
        if b.has[name] then
            GT.Theme.ChatThenGame(b.text, channel)
            return
        end
        local names = { unpack(b.names) }
        names[#names + 1] = name
        local text = Fill(welcome.text, guildId, NameList(names))
        if #text <= MAX_CHAT then
            b.names, b.has[name], b.text = names, true, text
            self.lastWelcome[guildId] = GetTimeStamp()
            GT.Theme.ChatThenGame(text, channel)   -- no chat line each time: the box shows the names
            return
        end
        U.Tell("recruit", "imp", GetString(SI_FURYSGUILDTOOLSET_JOINED_4), name, U.GuildName(guildId),
            Link(GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME), "welcome", guildId, name))
        return
    end
    local text = Fill(welcome.text, guildId, name)
    local recent = self.lastWelcome[guildId] and (GetTimeStamp() - self.lastWelcome[guildId] < self.sv.welcomeCooldownMinutes * 60)
    if fromLink or (not recent and not fighting and not CHAT_SYSTEM:IsTextEntryOpen()) then
        self.lastWelcome[guildId] = GetTimeStamp()
        self.welcomeBatch = { guildId = guildId, names = { name }, has = { [name] = true }, text = text }
        GT.Theme.ChatThenGame(text, channel)   -- cursor away once sent or dropped
        if not fromLink then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_WELCOME_FOR_IS_IN_THE_CHAT), name, U.GuildName(guildId))
        end
    else
        U.Tell("recruit", "imp", GetString(SI_FURYSGUILDTOOLSET_JOINED_4), name, U.GuildName(guildId),
            Link(GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME), "welcome", guildId, name))
    end
end

function Recruit:MailText(guildId, name)
    local welcome = self:WelcomeFor(guildId)
    if not welcome or zo_strtrim(welcome.body or "") == "" then return end
    return Fill(welcome.subject or "", guildId, name), Fill(welcome.body, guildId, name)
end

function Recruit:WelcomeMail(guildId, name, online)
    if not self:MailText(guildId, name) then return end
    if self.sv.welcomeMailAuto then
        local subject, body = self:MailText(guildId, name)
        A.SendMailNow(name, subject, body, function(ok, why)
            if ok then
                U.Tell("recruit", "minor", GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_SENT_TO), name, U.GuildName(guildId))
            else
                U.Tell("recruit", "imp", GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_TO_FAILED), name, why
                    or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN), Link(GetString(SI_FURYSGUILDTOOLSET_WRITE_IT), "mail", guildId, name))
                self.sv.mailWaiting[guildId .. ":" .. name] = { guildId = guildId, name = name, at = GetTimeStamp() }
                GT.Report:RefreshIfShown()
            end
        end)
        return
    end
    self.sv.mailWaiting[guildId .. ":" .. name] = { guildId = guildId, name = name, at = GetTimeStamp() }
    U.Tell("recruit", "imp",
        GetString(online and SI_FURYSGUILDTOOLSET_JOINED_4 or SI_FURYSGUILDTOOLSET_NAME_JOINED_GUILD_WHILE_OFFLINE_LINK), name,
        U.GuildName(guildId), Link(GetString(SI_FURYSGUILDTOOLSET_WRITE_WELCOME_MAIL), "mail", guildId, name))
    GT.Report:RefreshIfShown()
end

function Recruit:OpenWelcomeMail(guildId, name)
    local subject, body = self:MailText(guildId, name)
    self.sv.mailWaiting[guildId .. ":" .. name] = nil
    if not body then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_WELCOMES_ARE_OFF_FOR_SO_THERE), U.GuildName(guildId))
        GT.Report:RefreshIfShown()
        return
    end
    A.Warn(name, subject, body, "mail")
    GT.Report:RefreshIfShown()
end

-- Chat links: [Invite to ...], [Say welcome], [Write welcome mail].
function Recruit:OnLink(link, button, text, color, linkType, action, guildId, name, extra)
    if linkType ~= LINK_TYPE then return end
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return true end
    -- The game can report one click as both a mouse-up and a click; act once.
    local now = GetGameTimeMilliseconds()
    if self.lastLink == link and now - (self.lastLinkAt or 0) < 500 then return true end
    self.lastLink, self.lastLinkAt = link, now
    guildId = tonumber(guildId)
    if action == "invite" then
        self:Invite(guildId, name)
    elseif action == "welcome" then
        self:WelcomeInChat(guildId, name, true)
    elseif action == "mail" then
        self:OpenWelcomeMail(guildId, name)
    elseif action == "congrats" then
        GT.Milestones:FromLink(guildId, name, extra)   -- member anniversaries
    elseif action == "apps" then
        self:ShowApps()                                 -- applications log
    elseif action == "raffleconfirm" then
        GT.Raffle:FromLink(guildId, name)               -- raffle id, buyer
    end
    return true
end
