-- Recruiting: zone ads with a cooldown per zone, a zone tour that moves on when you post,
-- whisper leads, "Invite to" on player names in chat, join notices, and welcomes.
-- Written from the ESO API and the ZOS UI source. What the game lets an addon do here:
--   Chat: an addon can't send chat. Ads and welcomes are put into the chat box with
--   StartChatInput and you press Enter.

local GT = FurysGuildToolset
local U = GT.Util
local Recruit = GT:RegisterModule("recruit", {})

GT.Recruit = Recruit
local GUILD_MAX_MEMBERS = 500
local MAX_CHAT = 350
local LINK_TYPE = "furygmt"
local LEAD_KEEP_SECONDS = 24 * 3600
local INVITE_KEEP_SECONDS = 7 * 86400
local MAIL_KEEP_SECONDS = 3 * 86400
local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}

local MAX_ADS = 5                   -- saved ads per guild (ad 1 is the old single ad)
local SCORE_KEEP_SECONDS = 90 * 86400

Recruit.defaults = {
    -- Every part starts turned off on a new install.
    enabled = false,          -- zone ads, cooldowns and the zone tour
    guildId = 0,              -- guild you recruit for; 0 = your first guild
    ads = {},                 -- [guildId] = zone ad text ({guild} = guild name); saved ad 1
    moreAds = {},             -- [guildId] = { [2] = text, ..., [5] = text }: saved ads 2 to 5
    adInUse = {},             -- [guildId] = number of the saved ad that goes in chat
    adRotate = "off",         -- "off", "post" (next saved ad after every post) or "tour" (next ad each tour)
    score = false,            -- recruit scoreboard: which zones and ads bring in new members
    view = "zones",           -- last view picked on the Recruit tab ("zones", "score" or "apps"), kept between logins
    scoreMinutes = 30,        -- a join counts for an ad posted in the new member's zone this many minutes before
    scoreDays = 30,           -- the scoreboard covers this many days
    adPosts = {},             -- packed "ts:zoneId:adKey", one per ad post, kept 90 days
    adJoins = {},             -- packed "ts:zoneId:adKey:how:@name", one per join the scoreboard counted, kept 90 days
    adNames = {},             -- [adKey] = the ad's words (so the scoreboard can show wordings you have since changed)
    cooldownMinutes = 15,     -- wait this long before posting in the same zone again
    useFriends = true,        -- travel through friends as well as guildmates
    useHouses = true,         -- travel to a house you own when nobody is in the zone
    statusBar = "off",        -- small on-screen bar: "off", "tour" (while the zone tour runs) or "always"
    -- barX, barY: where you dragged the bar (left/top); not set = top middle of the screen
    playerMenu = false,       -- "Invite to (guild)" when you right-click a name in chat
    leads = false,            -- whispers with a keyword become leads
    keywords = "inv, invite, join, guild",
    leadsAutoInvite = false,  -- a keyword whisper sends the guild invite right away, no click
    joinNotice = false,       -- chat line when someone joins
    nearlyFull = 10,          -- warn when this many slots or fewer are open (0 = never)
    traderWarning = true,     -- the join line also says when the guild has no trader
    welcomeChat = false,      -- put a welcome in the guild chat box when someone joins
    welcomeWho = "mine",      -- "mine" = people you invited or accepted, "all" = everyone
    welcomeCooldownMinutes = 5,
    welcomeMail = false,      -- welcome mail to new members who were offline when they joined
    welcomeMailAuto = false,  -- send it without opening the mail window
    welcomeMailOnline = false, -- also mail new members who join while online (not only offline ones)
    welcomes = {},            -- [guildId] = { on =, text =, subject =, body = }: each guild's own welcome; no entry = no welcome there
    posted = {},              -- [zoneId] = GetTimeStamp() of your last ad there
    skipZones = {},           -- [zoneId] = true: the tour never goes there
    leadList = {},            -- ["@name"] = { at =, text = }
    invited = {},             -- ["guildId:@name"] = when you invited them
    contactAt = {},           -- ["guildId:@name"] = when they first whispered you or you invited them (scoreboard credit)
    mailWaiting = {},         -- ["guildId:@name"] = { guildId =, name =, at = }
}

-- Starting text when you turn welcomes on for a guild. Each guild keeps its own copy.
local WELCOME_TEXT = GetString(SI_FURYSGUILDTOOLSET_WELCOME_TO_GUILD_NEW_GLAD_TO)
local MAIL_SUBJECT = GetString(SI_FURYSGUILDTOOLSET_WELCOME_TO_GUILD)
local MAIL_BODY = GetString(SI_FURYSGUILDTOOLSET_HI_NEW_WELCOME_TO_GUILD_WE)

-- Settings

function Recruit:Initialize(sv)
    self.sv = sv
    self.lastWelcome = {}
    self.badTargets = {}   -- people (and houses) a jump failed on this session
    self.view = "zones"    -- or "score" (the scoreboard)
    self:Prune()
    self:RegisterTab()
    self:SetView(sv.view or "zones")   -- open on the view you used last
    self:Listen()
    -- The chat links serve the raffle and member anniversaries too, and only run when you click one.
    LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, self.OnLink, self)
    LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_CLICKED_EVENT, self.OnLink, self)
    -- Accepting an application from the game's Applications list.
    self.acceptedAt = {}
    ZO_PreHook("AcceptGuildApplication", function(guildId) self.acceptedAt[guildId] = GetTimeStamp() end)
    self:SetUpBar()
end

-- Listen only for what is turned on. Chat: zone ads (your own posts) and whisper leads. New members:
-- the scoreboard, join notices and welcomes.
function Recruit:Listen()
    local sv = self.sv
    if sv.enabled or sv.leads then
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Recruit", EVENT_CHAT_MESSAGE_CHANNEL,
            function(_, channel, _, text, _, fromDisplayName)
            self:OnChat(channel, text, fromDisplayName)
        end)
    else
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_Recruit", EVENT_CHAT_MESSAGE_CHANNEL)
    end
    if sv.score or sv.joinNotice or sv.welcomeChat or sv.welcomeMail then
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Recruit", EVENT_GUILD_MEMBER_ADDED, function(_, guildId, displayName)
            self:OnMemberAdded(guildId, displayName)
        end)
    else
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_Recruit", EVENT_GUILD_MEMBER_ADDED)
    end
    self:ListenApps()   -- applications log (Modules/Applications.lua)
    if sv.playerMenu and not self.menuHooked then
        self.menuHooked = true
        ZO_PostHook(CHAT_SYSTEM, "ShowPlayerContextMenu", function(_, playerName, rawName)
            self:AddPlayerMenu(playerName, rawName)
        end)
    end
end

-- Status bar
-- One line on the HUD: zones posted out of the zones the tour can visit, pending guild
-- applications, and whether whisper leads are on. Hidden in menus like the rest of the HUD.
local BAR_UPDATE_MS = 2000

function Recruit:SetUpBar()
    local bar = FurysGuildToolset_RecruitBar
    self.barText = bar:GetNamedChild("Text")
    self.barAd = bar:GetNamedChild("Ad")
    self.barApps = bar:GetNamedChild("Apps")
    self.barRest = bar:GetNamedChild("Rest")
    if self.sv.barX and self.sv.barY then
        bar:ClearAnchors()
        bar:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.sv.barX, self.sv.barY)
    end
    self.barFragment = ZO_HUDFadeSceneFragment:New(bar)
    self.barFragment:SetConditional(function() return self:BarWanted() end)
    HUD_SCENE:AddFragment(self.barFragment)
    HUD_UI_SCENE:AddFragment(self.barFragment)
end

function Recruit:BarWanted()
    local mode = self.sv.statusBar
    return mode == "always" or (mode == "tour" and self.touring == true)
end

-- Call after anything the bar shows or depends on changes.
function Recruit:RefreshBar()
    self.barFragment:Refresh()
    if self:BarWanted() then
        self:UpdateBar()
        EVENT_MANAGER:RegisterForUpdate("FurysGuildToolset_RecruitBar", BAR_UPDATE_MS, function() self:UpdateBar() end)
    else
        EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_RecruitBar")
    end
end

-- Zones posted (on cooldown) and zones the tour can visit, leaving out zones you skip.
function Recruit:ZoneProgress()
    local done, total = 0, 0
    for _, zone in ipairs(self:Zones()) do
        if not self.sv.skipZones[zone.id] then
            total = total + 1
            if self:CooldownLeft(zone.id) > 0 then done = done + 1 end
        end
    end
    return done, total
end

function Recruit:UpdateBar()
    -- The shared floating-panel look (thin frame, violet top line, 85% fill) in place of the old solid
    -- box, like the other panels over the game world. Made the first time the bar shows (off means
    -- off).
    if not self.barHud then
        self.barHud = GT.Theme.Hud("FurysGuildToolset_RecruitBar", FurysGuildToolset_RecruitBar)
        self.barHud.Set(true, false)
    end
    -- No nested colors: each piece gets its own |c...|r.
    local function Gray(t) return "|c" .. GT.Theme.HEX.SUB .. t .. "|r" end
    local guildId = self:GuildId()
    local parts = { "|c" .. GT.Theme.HEX.VIOLET
        .. ((guildId and guildId ~= 0) and U.GuildName(guildId) or GetString(SI_FURYSGUILDTOOLSET_NO_GUILD_2)) .. "|r" }
    if self.touring then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_TOUR_ON) end
    if self.sv.enabled then
        local done, total = self:ZoneProgress()
        parts[#parts + 1] = Gray(GetString(SI_FURYSGUILDTOOLSET_ZONES)) .. string.format("%d/%d", done, total)
    end
    -- "Ad N" is its own label; a click on it puts the next saved ad in use.
    local adText = ""
    if self.sv.enabled and guildId and guildId ~= 0 and self:CountAds(guildId) > 1 then
        adText = Gray(GetString(SI_FURYSGUILDTOOLSET_AD)) .. tostring(self:AdInUse(guildId))
    end
    -- "Applications N" is its own label; a click on it opens the applications log. The rest of the bar
    -- still drags.
    local appsText = ""
    if guildId and guildId ~= 0 then
        local apps = GetGuildFinderNumGuildApplications(guildId)
        appsText = Gray(GetString(SI_FURYSGUILDTOOLSET_APPLICATIONS_3)) .. (apps > 0 and ("|c" .. GT.Theme.HEX.WARN .. apps .. "|r") or "0")
    end
    local rest = {}
    if self.sv.leads then
        local n = U.Count(self.sv.leadList)
        rest[#rest + 1] = Gray(GetString(SI_FURYSGUILDTOOLSET_WHISPERS)) .. GetString(SI_FURYSGUILDTOOLSET_LISTENING)
            .. (n > 0
                and Gray(" (" .. string.format(GetString(n == 1 and SI_FURYSGUILDTOOLSET_N_LEAD_ONE
                    or SI_FURYSGUILDTOOLSET_N_LEADS_MANY), n)
                    .. ")")
                or "")
    else
        rest[#rest + 1] = Gray(GetString(SI_FURYSGUILDTOOLSET_WHISPERS)) .. GetString(SI_FURYSGUILDTOOLSET_OFF_5)
    end
    local GAP = 18   -- about the width of the four spaces between the other parts
    self.barText:SetText(table.concat(parts, "    "))
    -- Each shown piece sits GAP to the right of the one before it.
    local width, last = self.barText:GetTextWidth(), self.barText
    for _, piece in ipairs({ { self.barAd, adText }, { self.barApps, appsText } }) do
        local label, text = piece[1], piece[2]
        label:SetText(text)
        label:SetHidden(text == "")
        if text ~= "" then
            label:ClearAnchors()
            label:SetAnchor(LEFT, last, RIGHT, GAP, 0)
            width, last = width + GAP + label:GetTextWidth(), label
        end
    end
    self.barRest:SetText(table.concat(rest, "    "))
    self.barRest:ClearAnchors()
    self.barRest:SetAnchor(LEFT, last, RIGHT, GAP, 0)
    width = width + GAP + self.barRest:GetTextWidth()
    FurysGuildToolset_RecruitBar:SetWidth(width + 16)   -- 8 each side
end

function Recruit:BarTip()
    return GetString(SI_FURYSGUILDTOOLSET_RECRUITING_STATUS_ZONES_ZONES_YOU_POSTED)
end

function Recruit:SaveBarPosition()
    self.sv.barX, self.sv.barY = FurysGuildToolset_RecruitBar:GetLeft(), FurysGuildToolset_RecruitBar:GetTop()
end

function Recruit:ResetBarPosition()
    self.sv.barX, self.sv.barY = nil, nil
    FurysGuildToolset_RecruitBar:ClearAnchors()
    FurysGuildToolset_RecruitBar:SetAnchor(TOP, GuiRoot, TOP, 0, 70)
end

function Recruit:OnPlayerActivated()
    self:MoveOldWelcome()
    -- The zone list is made the first time something needs it (Zones), not at every login.
    self:RefreshBar()
end

-- Every load screen while you travel (the tour waits for the one after a jump). Only from your first
-- trip on, not from login.
function Recruit:WatchLoadScreens()
    if self.watchingLoads then return end
    self.watchingLoads = true
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_RecruitArrive", EVENT_PLAYER_ACTIVATED, function() self:OnArrived() end)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_RecruitArrive", EVENT_PLAYER_DEACTIVATED, function() self:OnLeaving() end)
end

-- The zones the tour can visit, made the first time they are needed.
function Recruit:Zones()
    if not self.zones then self:BuildZoneList() end
    return self.zones
end

-- Roster history tells us who invited or accepted whom; only needed for welcomes, and for who accepted
-- or declined an application in the applications log.
function Recruit:GetHistoryCategories()
    if not (self.sv.welcomeChat or self.sv.welcomeMail or self.sv.appLog) then return {} end
    return { GUILD_HISTORY_EVENT_CATEGORY_ROSTER }
end

function Recruit:AnyOn()
    local sv = self.sv
    return sv.enabled or sv.leads or sv.playerMenu or sv.joinNotice or sv.welcomeChat or sv.welcomeMail or sv.appLog
end

function Recruit:Prune()
    local now = GetTimeStamp()
    for name, lead in pairs(self.sv.leadList) do
        if now - lead.at > LEAD_KEEP_SECONDS then self.sv.leadList[name] = nil end
    end
    for key, at in pairs(self.sv.invited) do
        if now - at > INVITE_KEEP_SECONDS then self.sv.invited[key] = nil end
    end
    for key, at in pairs(self.sv.contactAt) do
        if now - at > INVITE_KEEP_SECONDS then self.sv.contactAt[key] = nil end
    end
    for key, job in pairs(self.sv.mailWaiting) do
        if now - job.at > MAIL_KEEP_SECONDS then self.sv.mailWaiting[key] = nil end
    end
    self:PruneScore(now)
end

-- Up to 1.5.6 there was one welcome for every guild. It belongs to the guild you set
-- recruiting up for, so it moves there; no other guild gets a welcome until you turn it on.
function Recruit:MoveOldWelcome()
    local sv = self.sv
    if sv.welcomeText == nil and sv.mailSubject == nil and sv.mailBody == nil then return end
    local guildId = self:GuildId()
    if guildId and guildId ~= 0 and not sv.welcomes[guildId] then
        sv.welcomes[guildId] = { on = (sv.welcomeChat or sv.welcomeMail) == true,
            text = sv.welcomeText or WELCOME_TEXT, subject = sv.mailSubject or MAIL_SUBJECT, body = sv.mailBody or MAIL_BODY }
    end
    sv.welcomeText, sv.mailSubject, sv.mailBody = nil, nil, nil
end

-- This guild's welcome, or nil when welcomes are off for it.
function Recruit:WelcomeFor(guildId)
    local w = self.sv.welcomes[guildId]
    if w and w.on then return w end
end

-- The guild you recruit for: the one picked in settings, or your first guild.
function Recruit:GuildId()
    local wanted = self.sv.guildId
    if wanted ~= 0 and U.IsPlayerInGuild(wanted) then return wanted end
    return GetGuildId(1)
end

local function GuildChannel(guildId)
    for i = 1, GetNumGuilds() do
        if GetGuildId(i) == guildId then return GUILD_CHANNELS[i] end
    end
end

local function Fill(text, guildId, name)
    text = (text or ""):gsub("{guild}", function() return U.GuildName(guildId) end)
    return (text:gsub("{new}", function() return name or "" end))
end

local function Link(label, action, ...)
    local data = table.concat({ LINK_TYPE, action, ... }, ":")
    return string.format("|c" .. GT.Theme.HEX.BLUE .. "|H1:%s|h[%s]|h|r", data, label)
end

-- Guild slots

-- Open slots, counting invites that haven't been answered yet (they hold a slot too).
function Recruit:OpenSlots(guildId)
    local numMembers, _, _, numInvitees = GetGuildInfo(guildId)
    return GUILD_MAX_MEMBERS - numMembers - numInvitees, numMembers
end

function Recruit:HasTrader(guildId)
    local kiosk = GetGuildOwnedKioskInfo(guildId)
    return kiosk ~= nil and kiosk ~= ""
end

-- Keybinds
function Recruit.KeyAd() Recruit:PasteAd() end
function Recruit.KeyTour() Recruit:ToggleTour() end
function Recruit.KeyNextAd() Recruit:SwitchAd() end
function Recruit.KeyNext() if Recruit.sv.enabled then Recruit:TravelNext() else U.Print(
    GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_ARE_TURNED_OFF_TURN)) end end

-- For the other recruiting files.
Recruit.GUILD_MAX_MEMBERS, Recruit.MAX_CHAT, Recruit.LINK_TYPE = GUILD_MAX_MEMBERS, MAX_CHAT, LINK_TYPE
Recruit.INVITE_KEEP_SECONDS, Recruit.MAX_ADS = INVITE_KEEP_SECONDS, MAX_ADS
Recruit.SCORE_KEEP_SECONDS, Recruit.WELCOME_TEXT = SCORE_KEEP_SECONDS, WELCOME_TEXT
Recruit.MAIL_SUBJECT, Recruit.MAIL_BODY, Recruit.GuildChannel = MAIL_SUBJECT, MAIL_BODY, GuildChannel
Recruit.Fill, Recruit.Link = Fill, Link
