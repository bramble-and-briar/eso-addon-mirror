-- Recruiting: zone ads with a cooldown per zone, a zone tour that moves on when you post,
-- whisper leads, "Invite to" on player names in chat, join notices, and welcomes.
--
-- Written from the ESO API and the ZOS UI source. What the game lets an addon do here:
--   Chat: an addon can't send chat. Ads and welcomes are put into the chat box with
--   StartChatInput and you press Enter.
--   Travel: JumpToGuildMember, JumpToFriend and RequestJumpToHouse are normal API calls.
--   The tour only travels after you post the ad yourself (or press the Next zone key), so
--   every jump comes from a keypress of yours. There is no unattended loop.
--   Invites: GuildInvite only runs when you click Invite. Whispers never invite anyone
--   on their own.
--   Mail: the welcome mail opens filled in for you to send, unless you turn on
--   "Send automatically" (sent through GT.Actions.SendMailNow, like the demotion mail).
-- Every part starts turned off on a new install.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions

local Recruit = GT:RegisterModule("recruit", {})

local GUILD_MAX_MEMBERS = 500
local MAX_CHAT = 350
local LINK_TYPE = "furygmt"
local LEAD_KEEP_SECONDS = 24 * 3600
local INVITE_KEEP_SECONDS = 7 * 86400
local MAIL_KEEP_SECONDS = 3 * 86400
local TRAVEL_TIMEOUT_MS = 15000   -- no load screen by then: the jump failed or was cancelled

local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}


local MAX_ADS = 5                   -- 1.34.0: saved ads per guild (ad 1 is the old single ad)
local SCORE_KEEP_SECONDS = 90 * 86400

Recruit.defaults = {
    -- Every part starts turned off on a new install (Albert's rule).
    enabled = false,          -- zone ads, cooldowns and the zone tour
    guildId = 0,              -- guild you recruit for; 0 = your first guild
    ads = {},                 -- [guildId] = zone ad text ({guild} = guild name); saved ad 1
    moreAds = {},             -- 1.34.0: [guildId] = { [2] = text, ..., [5] = text }: saved ads 2 to 5
    adInUse = {},             -- 1.34.0: [guildId] = number of the saved ad that goes in chat
    adRotate = "off",         -- 1.34.0: "off", "post" (next saved ad after every post) or "tour" (next ad each tour)
    score = false,            -- 1.34.0: recruit scoreboard: which zones and ads bring in new members
    view = "zones",           -- 2026.12.17.01: last view picked on the Recruit tab ("zones", "score" or "apps"), kept between logins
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
    contactAt = {},           -- 1.34.80: ["guildId:@name"] = when they first whispered you or you invited them (scoreboard credit)
    mailWaiting = {},         -- ["guildId:@name"] = { guildId =, name =, at = }
}

-- Starting text when you turn welcomes on for a guild. Each guild keeps its own copy.
local WELCOME_TEXT = GetString(SI_FURYSGUILDTOOLSET_WELCOME_TO_GUILD_NEW_GLAD_TO)
local MAIL_SUBJECT = GetString(SI_FURYSGUILDTOOLSET_WELCOME_TO_GUILD)
local MAIL_BODY = GetString(SI_FURYSGUILDTOOLSET_HI_NEW_WELCOME_TO_GUILD_WE)

-- Settings -------------------------------------------------------------------

function Recruit:Initialize(sv)
    self.sv = sv
    self.lastWelcome = {}
    self.badTargets = {}   -- people (and houses) a jump failed on this session
    self.view = "zones"    -- 1.34.0: or "score" (the scoreboard)
    self:Prune()
    self:RegisterTab()
    self:SetView(sv.view or "zones")   -- 2026.12.17.01: open on the view you used last
    self:Listen()
    -- The chat links serve the raffle and member anniversaries too, and only run when you click one.
    LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, self.OnLink, self)
    LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_CLICKED_EVENT, self.OnLink, self)
    -- Accepting an application from the game's Applications list.
    self.acceptedAt = {}
    ZO_PreHook("AcceptGuildApplication", function(guildId) self.acceptedAt[guildId] = GetTimeStamp() end)
    self:SetUpBar()
end

-- 1.34.67: listen only for what is turned on. Chat: zone ads (your own posts) and whisper leads.
-- New members: the scoreboard, join notices and welcomes. The "Invite to" line on a name in
-- chat is added to the game's menu the first time that switch is on (a hook can't be taken off,
-- so it checks the switch each time). Called at login and whenever one of these switches changes.
function Recruit:Listen()
    local sv = self.sv
    if sv.enabled or sv.leads then
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Recruit", EVENT_CHAT_MESSAGE_CHANNEL, function(_, channel, _, text, _, fromDisplayName)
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
    self:ListenApps()   -- 2026.12.11.01: applications log (Modules/Applications.lua)
    if sv.playerMenu and not self.menuHooked then
        self.menuHooked = true
        ZO_PostHook(CHAT_SYSTEM, "ShowPlayerContextMenu", function(_, playerName, rawName)
            self:AddPlayerMenu(playerName, rawName)
        end)
    end
end

-- Status bar -------------------------------------------------------------------
-- One line on the HUD: zones posted out of the zones the tour can visit, pending guild
-- applications, and whether whisper leads are on. Hidden in menus like the rest of the HUD.
local BAR_UPDATE_MS = 2000

function Recruit:SetUpBar()
    local bar = FurysGuildToolset_RecruitBar
    self.barText = bar:GetNamedChild("Text")
    self.barAd = bar:GetNamedChild("Ad")       -- 2026.12.11.15
    self.barApps = bar:GetNamedChild("Apps")   -- 2026.12.11.01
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
    -- 1.34.71: the shared floating-panel look (thin frame, violet top line, 85% fill) in place of
    -- the old solid box, like the other panels over the game world. Made the first time the bar
    -- shows (off means off).
    if not self.barHud then
        self.barHud = GT.Theme.Hud("FurysGuildToolset_RecruitBar", FurysGuildToolset_RecruitBar)
        self.barHud.Set(true, false)
    end
    -- No nested colors: each piece gets its own |c...|r.
    local function Gray(t) return "|c" .. GT.Theme.HEX.SUB .. t .. "|r" end
    local guildId = self:GuildId()
    local parts = { "|c" .. GT.Theme.HEX.VIOLET .. ((guildId and guildId ~= 0) and U.GuildName(guildId) or GetString(SI_FURYSGUILDTOOLSET_NO_GUILD_2)) .. "|r" }
    if self.touring then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_TOUR_ON) end
    if self.sv.enabled then
        local done, total = self:ZoneProgress()
        parts[#parts + 1] = Gray(GetString(SI_FURYSGUILDTOOLSET_ZONES)) .. string.format("%d/%d", done, total)
    end
    -- 2026.12.11.15 (Albert): "Ad N" is its own label; a click on it puts the next saved ad in use.
    local adText = ""
    if self.sv.enabled and guildId and guildId ~= 0 and self:CountAds(guildId) > 1 then
        adText = Gray(GetString(SI_FURYSGUILDTOOLSET_AD)) .. tostring(self:AdInUse(guildId))
    end
    -- 2026.12.11.01 (Albert): "Applications N" is its own label; a click on it opens the
    -- applications log. The rest of the bar still drags.
    local appsText = ""
    if guildId and guildId ~= 0 then
        local apps = GetGuildFinderNumGuildApplications(guildId)
        appsText = Gray(GetString(SI_FURYSGUILDTOOLSET_APPLICATIONS_3)) .. (apps > 0 and ("|c" .. GT.Theme.HEX.WARN .. apps .. "|r") or "0")
    end
    local rest = {}
    if self.sv.leads then
        local n = U.Count(self.sv.leadList)
        rest[#rest + 1] = Gray(GetString(SI_FURYSGUILDTOOLSET_WHISPERS)) .. GetString(SI_FURYSGUILDTOOLSET_LISTENING) .. (n > 0 and Gray(" (" .. string.format(GetString(n == 1 and SI_FURYSGUILDTOOLSET_N_LEAD_ONE or SI_FURYSGUILDTOOLSET_N_LEADS_MANY), n) .. ")") or "")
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
    FurysGuildToolset_RecruitBar:SetWidth(width + 16)   -- 8 each side (1.34.71)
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
    -- 1.34.67: the zone list is made the first time something needs it (Zones), not at every login.
    self:RefreshBar()
end

-- Every load screen while you travel (the tour waits for the one after a jump). 1.34.67: only
-- from your first trip on, not from login.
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

-- Roster history tells us who invited or accepted whom; only needed for welcomes, and (2026.12.11.01)
-- for who accepted or declined an application in the applications log.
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

-- Guild slots ----------------------------------------------------------------

-- Open slots, counting invites that haven't been answered yet (they hold a slot too).
function Recruit:OpenSlots(guildId)
    local numMembers, _, _, numInvitees = GetGuildInfo(guildId)
    return GUILD_MAX_MEMBERS - numMembers - numInvitees, numMembers
end

function Recruit:HasTrader(guildId)
    local kiosk = GetGuildOwnedKioskInfo(guildId)
    return kiosk ~= nil and kiosk ~= ""
end

-- Zones ----------------------------------------------------------------------

-- Every zone on the world map's zone list that you can travel to. 1.31.4: small zones the game
-- files under another zone (a city with its own map, such as Fargrave) are on the list too, and
-- every zone that is left out is kept with the reason, shown at the end of the Recruiting tab.
function Recruit:BuildZoneList()
    local zones, seen, ids, leftOut = {}, {}, {}, {}
    for i = 1, GetNumMaps() do
        local _, mapType, mapContentType, zoneIndex = GetMapInfoByIndex(i)
        local isZoneMap = mapType == MAPTYPE_ZONE or mapType == MAPTYPE_SUBZONE
        if isZoneMap and zoneIndex and zoneIndex > 0 then
            local zoneId = GetZoneId(zoneIndex)
            if zoneId ~= 0 and not seen[zoneId] then
                seen[zoneId] = true
                local name = zo_strformat("<<C:1>>", GetZoneNameById(zoneId))
                if mapContentType == MAP_CONTENT_AVA then
                    leftOut[#leftOut + 1] = { name = name, why = GetString(SI_FURYSGUILDTOOLSET_AN_ALLIANCE_WAR_ZONE_THE_GAME) }
                elseif mapContentType ~= MAP_CONTENT_NONE then
                    leftOut[#leftOut + 1] = { name = name, why = GetString(SI_FURYSGUILDTOOLSET_A_DUNGEON_OR_BATTLEGROUND_MAP_NOT) }
                elseif not CanJumpToPlayerInZone(zoneId) then
                    leftOut[#leftOut + 1] = { name = name, why = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DOESN_T_LET_YOU) }
                else
                    ids[zoneId] = true
                    zones[#zones + 1] = { id = zoneId, name = name }
                end
            end
        end
    end
    self.zones, self.zoneIds, self.leftOut = zones, ids, leftOut
end

-- 2026.12.13.19 (Albert's C1): an ad only counts out in a zone's open world, towns included.
-- A house, group dungeon, trial, arena, battleground, delve or public dungeon is not: zone chat
-- there stays in that place. Delves and public dungeons have "dungeon" maps (the check the
-- game's own map uses); the map is moved to where you stand first, unless the world map is open.
-- Returns what to call the place you're in when it isn't open world, or nil when it is.
function Recruit:NotTourZone()
    if GetCurrentZoneHouseId() ~= 0 then return GetString(SI_FURYSGUILDTOOLSET_A_HOUSE) end
    if IsActiveWorldBattleground() then return GetString(SI_FURYSGUILDTOOLSET_A_BATTLEGROUND) end
    if IsPlayerInRaid() then return GetString(SI_FURYSGUILDTOOLSET_A_TRIAL) end
    if IsActiveWorldGroupOwnable() or GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE then
        return GetString(SI_FURYSGUILDTOOLSET_A_GROUP_DUNGEON_OR_ARENA)
    end
    if not ZO_WorldMap_IsWorldMapShowing() and SetMapToPlayerLocation() == SET_MAP_RESULT_MAP_CHANGED then
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
    end
    if GetMapContentType() == MAP_CONTENT_DUNGEON then return GetString(SI_FURYSGUILDTOOLSET_A_DELVE_OR_PUBLIC_DUNGEON) end
    return nil
end

-- The zone you are standing in, as the tour counts it: the zone itself when it is on the tour
-- list, otherwise the zone it belongs to (a city inside a zone counts as that zone).
-- 0 when you aren't out in a zone's open world (see NotTourZone).
function Recruit:CurrentZoneId()
    if self:NotTourZone() then return 0 end
    self:Zones()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    if self.zoneIds and self.zoneIds[zoneId] then return zoneId end
    return GetParentZoneId(zoneId)
end

function Recruit:ZoneName(zoneId)
    return zo_strformat("<<C:1>>", GetZoneNameById(zoneId))
end

-- Seconds left on a zone's cooldown, 0 when it's ready.
function Recruit:CooldownLeft(zoneId)
    local at = self.sv.posted[zoneId]
    if not at then return 0 end
    return math.max(0, self.sv.cooldownMinutes * 60 - (GetTimeStamp() - at))
end

-- Houses you own, by the zone they're in: [zoneId] = { houseId =, name = }.
function Recruit:OwnedHouses()
    local houses = {}
    for i = 1, GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE) do
        local collectibleId = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, i)
        if IsCollectibleUnlocked(collectibleId) then
            local houseId = GetCollectibleReferenceId(collectibleId)
            local zoneId = GetParentZoneId(GetHouseFoundInZoneId(houseId))
            if not houses[zoneId] then
                houses[zoneId] = { houseId = houseId, name = zo_strformat("<<1>>", GetCollectibleName(collectibleId)) }
            end
        end
    end
    return houses
end

-- Everyone you could travel to in a zone's open world: guildmates, then friends, then a house
-- you own there. Only people standing in the zone itself count. Anyone inside a public
-- dungeon, delve, group dungeon, trial or any other instance has a different zone id (the
-- zone is only its parent), so they are skipped. People a jump already failed on this
-- session are left out too.
-- Returns a list of { kind =, name =, houseId = } (empty when there's no way in).
function Recruit:FindWaysInto(zoneId, houses)
    local me, bad = GetDisplayName(), self.badTargets
    local ways, seen = {}, {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        for i = 1, GetNumGuildMembers(guildId) do
            local name, _, _, status = GetGuildMemberInfo(guildId, i)
            if status ~= PLAYER_STATUS_OFFLINE and name ~= me and not bad[name] and not seen[name] then
                local _, _, _, _, _, _, _, memberZoneId = GetGuildMemberCharacterInfo(guildId, i)
                if memberZoneId == zoneId then
                    seen[name] = true
                    ways[#ways + 1] = { kind = "guild", name = name }
                end
            end
        end
    end
    if self.sv.useFriends then
        for i = 1, GetNumFriends() do
            local name, _, status = GetFriendInfo(i)
            if status ~= PLAYER_STATUS_OFFLINE and not bad[name] and not seen[name] then
                local _, _, _, _, _, _, _, friendZoneId = GetFriendCharacterInfo(i)
                if friendZoneId == zoneId then ways[#ways + 1] = { kind = "friend", name = name } end
            end
        end
    end
    if self.sv.useHouses and houses[zoneId] and not bad["house:" .. zoneId] then
        ways[#ways + 1] = { kind = "house", name = houses[zoneId].name, houseId = houses[zoneId].houseId }
    end
    return ways
end

-- The next zone in list order after the one you're in that's ready, not skipped, not in
-- exclude, and has a way in. Returns zone, ways.
function Recruit:NextReadyZone(exclude)
    local here = self:CurrentZoneId()
    local start = 0
    for i, zone in ipairs(self:Zones()) do
        if zone.id == here then start = i end
    end
    local houses = self.sv.useHouses and self:OwnedHouses() or {}
    local count = #self:Zones()
    for step = 1, count do
        local zone = self:Zones()[(start + step - 1) % count + 1]
        if zone.id ~= here and not self.sv.skipZones[zone.id] and not (exclude and exclude[zone.id]) and self:CooldownLeft(zone.id) == 0 then
            local ways = self:FindWaysInto(zone.id, houses)
            if #ways > 0 then return zone, ways end
        end
    end
    return nil
end

-- Zone ad --------------------------------------------------------------------

-- Saved ads (1.34.0) ----------------------------------------------------------
-- Each guild has up to five saved ads. Ad 1 is the one ad of earlier versions (sv.ads), so an
-- older version still finds it. One of them is "in use": that one goes in the chat box.

function Recruit:SavedAd(guildId, n)
    if n == 1 then return self.sv.ads[guildId] or "" end
    local more = self.sv.moreAds[guildId]
    return more and more[n] or ""
end

function Recruit:SetSavedAd(guildId, n, text)
    if n == 1 then
        self.sv.ads[guildId] = text
        return
    end
    self.sv.moreAds[guildId] = self.sv.moreAds[guildId] or {}
    self.sv.moreAds[guildId][n] = text
end

function Recruit:HasAd(guildId, n)
    return zo_strtrim(self:SavedAd(guildId, n)) ~= ""
end

-- The number of the ad in use: the one you picked, or the first saved ad when that one is empty.
function Recruit:AdInUse(guildId)
    guildId = guildId or self:GuildId()
    local n = self.sv.adInUse[guildId] or 1
    if self:HasAd(guildId, n) then return n end
    for i = 1, MAX_ADS do
        if self:HasAd(guildId, i) then return i end
    end
    return 1
end

-- The saved ad after the one in use, skipping empty ones (back to the first after the last).
function Recruit:NextAdNumber()
    local guildId = self:GuildId()
    local current = self:AdInUse(guildId)
    for step = 1, MAX_ADS do
        local n = (current + step - 1) % MAX_ADS + 1
        if self:HasAd(guildId, n) then return n end
    end
    return current
end

function Recruit:CountAds(guildId)
    local count = 0
    for n = 1, MAX_ADS do
        if self:HasAd(guildId, n) then count = count + 1 end
    end
    return count
end

-- First words of an ad, for chat lines and lists.
local function Short(text, size)
    size = size or 60
    text = zo_strtrim((tostring(text or ""):gsub("|H[^|]*|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")))
    if #text > size then text = text:sub(1, size - 3) .. "..." end
    return text
end

function Recruit:UseAd(n, quiet)
    local guildId = self:GuildId()
    if not self:HasAd(guildId, n) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_IS_EMPTY_WRITE_IT), n)
        return
    end
    self.sv.adInUse[guildId] = n
    if not quiet then U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_IS_NOW_IN_USE), n, Short(self:AdText(n))) end
    if self.barText then self:RefreshBar() end
    GT.Report:RefreshIfShown()
end

-- Keybind and footer: the next saved ad goes in use.
function Recruit:SwitchAd()
    local guildId = self:GuildId()
    if self:CountAds(guildId) < 2 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_HAVE_SAVED_AD_FOR_SAVE), self:CountAds(guildId), U.GuildName(guildId))
        return
    end
    self:UseAd(self:NextAdNumber())
end

-- Status bar: "Ad N" is its own label, so a click on it switches ads and a drag anywhere else
-- still moves the bar (2026.12.11.15). With one saved ad the click does nothing.
function Recruit:AdBarClick(button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT or self:CountAds(self:GuildId()) < 2 then return end
    self:UseAd(self:NextAdNumber())
end

function Recruit:AdBarTip()
    local guildId = self:GuildId()
    if self:CountAds(guildId) < 2 then
        return GetString(SI_FURYSGUILDTOOLSET_ONLY_ONE_SAVED_AD_SO_THERE)
    end
    -- 2026.12.12.02 (Albert): preview of the ad in use and the next one.
    local now, nextAd = self:AdInUse(guildId), self:NextAdNumber()
    return string.format(GetString(SI_FURYSGUILDTOOLSET_AD_IS_IN_USE_CLICK_TO), now, Short(self:AdText(now), 400), nextAd, Short(self:AdText(nextAd), 400))
end

-- n: a saved ad's number; the ad in use when left out.
function Recruit:AdText(n)
    local guildId = self:GuildId()
    return Fill(zo_strtrim(self:SavedAd(guildId, n or self:AdInUse(guildId))), guildId)
end

-- How long after the ad goes in the chat box your first post in that zone still counts as the ad.
local PASTE_WINDOW_SECONDS = 300

-- Puts the ad in the zone chat box. Asks first if you posted in this zone too recently.
function Recruit:PasteAd(skipCheck)
    if not self.sv.enabled then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_ARE_TURNED_OFF_TURN))
        return
    end
    local ad = self:AdText()
    if ad == "" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_HAVEN_T_WRITTEN_A_ZONE), U.GuildName(self:GuildId()))
        return
    end
    local place = self:NotTourZone()
    if place then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_IN_ZONE_CHAT_THERE), place)
        return
    end
    local zoneId = self:CurrentZoneId()
    local left = self:CooldownLeft(zoneId)
    if left > 0 and not skipCheck then
        A.Confirm(GetString(SI_FURYSGUILDTOOLSET_ZONE_AD), zo_strformat(GetString(SI_FURYSGUILDTOOLSET_YOU_POSTED_YOUR_AD_IN_ITS),
            self:ZoneName(zoneId), U.FormatAgo(self.sv.posted[zoneId]), U.FormatDuration(left)), function() self:PasteAd(true) end)
        return
    end
    if #ad > MAX_CHAT then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_AD_IS_CHARACTERS_ESO_CUTS), #ad, MAX_CHAT)
    end
    -- pasted.zoneId and pasted.at are read from outside this file: keep those names.
    self.pasted = { zoneId = zoneId, at = GetTimeStamp(), ad = self:AdInUse() }
    self:PutInChatBox(ad)
end

-- The ad goes into the chat box's text first (zone channel), then the box opens.
-- If the game window isn't in front (alt-tabbed during the load screen), opening can't take
-- the keyboard, and the box can sit "open" without it, so Enter never reaches it. The text is
-- already in the box either way, and the watch below closes a box that has no keyboard, keeping
-- the text: pressing Enter then opens chat with the ad ready to post.
local AD_WATCH_MS = 1000
function Recruit:PutInChatBox(ad)
    local textEntry = CHAT_SYSTEM.textEntry
    CHAT_SYSTEM:SetChannel(CHAT_CHANNEL_ZONE)
    textEntry:SetText(ad)
    GT.Theme.ChatThenGame(ad, CHAT_CHANNEL_ZONE)   -- 2026.12.12.03: cursor away once sent or dropped
    local pasted = self.pasted
    EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_RecruitAdBox")
    EVENT_MANAGER:RegisterForUpdate("FurysGuildToolset_RecruitAdBox", AD_WATCH_MS, function()
        if self.pasted ~= pasted or GetTimeStamp() - pasted.at > PASTE_WINDOW_SECONDS then
            EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_RecruitAdBox")
        elseif CHAT_SYSTEM:IsTextEntryOpen() and not textEntry:GetEditControl():HasFocus() then
            local KEEP_TEXT = true
            CHAT_SYSTEM:CloseTextEntry(KEEP_TEXT)
        end
    end)
end

-- Your own zone message that matches the ad starts that zone's cooldown, and moves the tour on.
-- Compares chat text by what it says: links become their names, colors and extra spaces go,
-- case doesn't matter. The game can send a posted message back with links or spacing
-- written a little differently from how it was typed.
local function Plain(text)
    text = tostring(text or ""):gsub("|H[^|]*|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return zo_strlower(zo_strtrim((text:gsub("%s+", " "))))
end

-- A zone post counts as your ad when it reads the same as the ad, or when it's the first
-- thing you post in that zone within a few minutes of the addon putting the ad in your chat box.

-- 1.34.0: any saved ad counts, not only the one in use. Returns true and the ad's number.
function Recruit:IsAdPost(text, zoneId)
    local plain = Plain(text)
    local guildId = self:GuildId()
    for n = 1, MAX_ADS do
        if self:HasAd(guildId, n) and plain == Plain(self:AdText(n)) then return true, n end
    end
    local pasted = self.pasted
    if pasted ~= nil and pasted.zoneId == zoneId and GetTimeStamp() - pasted.at <= PASTE_WINDOW_SECONDS then
        return true, pasted.ad or self:AdInUse(guildId)
    end
    return false
end

function Recruit:OnChat(channel, text, fromDisplayName)
    local me = GetDisplayName()
    if channel == CHAT_CHANNEL_ZONE and fromDisplayName == me then
        if not self.sv.enabled then return end
        local zoneId = self:CurrentZoneId()
        if zoneId == 0 then return end   -- not out in a zone: the post doesn't count
        local isAd, adNumber = self:IsAdPost(text, zoneId)
        if not isAd then return end
        self.pasted = nil
        self.sv.posted[zoneId] = GetTimeStamp()
        self:RecordPost(zoneId, adNumber)
        U.Tell("recruit", "minor", GetString(SI_FURYSGUILDTOOLSET_AD_POSTED_IN_IT_S_ON), self:ZoneName(zoneId), self.sv.cooldownMinutes)
        if self.sv.adRotate == "post" and self:CountAds(self:GuildId()) > 1 then
            self:UseAd(self:NextAdNumber(), true)
            U.Tell("recruit", "minor", GetString(SI_FURYSGUILDTOOLSET_NEXT_POST_USES_AD), self:AdInUse())
        end
        self:RefreshBar()
        GT.Report:RefreshIfShown()
        -- Travel a moment later, once the chat box has closed.
        if self.touring then zo_callLater(function() if self.touring and not self.trip then self:TravelNext() end end, 1000) end
    elseif channel == CHAT_CHANNEL_WHISPER and fromDisplayName ~= me and self.sv.leads then
        self:CheckLead(fromDisplayName, text or "")
    end
end

-- Zone tour ------------------------------------------------------------------
-- Start: you get the ad in this zone's chat box (or travel on if this zone is on cooldown).
-- Each time you press Enter on the ad, you travel to the next ready zone, and on arrival the
-- ad is in the chat box again. Nothing happens until you press Enter.

function Recruit:ToggleTour()
    if self.touring then self:StopTour() else self:StartTour() end
end

function Recruit:StartTour()
    if not self.sv.enabled then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_ARE_TURNED_OFF_TURN))
        return
    end
    if self:AdText() == "" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_HAVEN_T_WRITTEN_A_ZONE), U.GuildName(self:GuildId()))
        return
    end
    if self.sv.adRotate == "tour" and self:CountAds(self:GuildId()) > 1 then
        self:UseAd(self:NextAdNumber(), true)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THIS_TOUR_USES_AD), self:AdInUse(), Short(self:AdText()))
    end
    self.touring = true
    self:RefreshBar()
    local waiting = {}
    for _, zone in ipairs(self:Zones()) do
        local left = self:CooldownLeft(zone.id)
        if left > 0 and not self.sv.skipZones[zone.id] then waiting[#waiting + 1] = zone.name .. " (" .. U.FormatDuration(left) .. ")" end
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_TOUR_STARTED_PRESS_ENTER_TO))
    if #waiting > 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT_WHILE_ON_COOLDOWN), table.concat(waiting, ", ")) end
    local here = self:CurrentZoneId()
    if here ~= 0 and self:CooldownLeft(here) == 0 and not self.sv.skipZones[here] then
        self:PasteAd(true)
    else
        self:TravelNext()
    end
    GT.Report:RefreshIfShown()
end

function Recruit:StopTour(reason)
    if not self.touring then return end
    self.touring = false
    self.trip = nil
    self:RefreshBar()
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR)
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE)
    U.Print(reason or GetString(SI_FURYSGUILDTOOLSET_ZONE_TOUR_STOPPED))
    GT.Report:RefreshIfShown()
end

-- One trip. Called by your ad post during a tour, the Next zone key, or a row's menu.
-- If a jump fails (the game says no, or the travel never starts), the same trip tries the
-- next person in that zone, then the next ready zone, up to MAX_TRIP_TRIES jumps. It never
-- goes on to a second trip by itself: after you arrive, the next trip waits for your post.
local MAX_TRIP_TRIES = 8

function Recruit:TravelNext()
    self:StartTrip({ exclude = {} })
end

function Recruit:StartTrip(trip, zoneId)
    local zone, ways
    if zoneId then
        zone = { id = zoneId, name = self:ZoneName(zoneId) }
        ways = self:FindWaysInto(zoneId, self.sv.useHouses and self:OwnedHouses() or {})
        if #ways == 0 then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_YOU_CAN_TRAVEL_TO_IS), zone.name)
            return
        end
    else
        zone, ways = self:NextReadyZone(trip.exclude)
    end
    if not zone then
        local soonest
        for _, z in ipairs(self:Zones()) do
            if not self.sv.skipZones[z.id] then
                local left = self:CooldownLeft(z.id)
                if left > 0 and (not soonest or left < soonest) then soonest = left end
            end
        end
        local msg = soonest and string.format(GetString(SI_FURYSGUILDTOOLSET_NO_OTHER_ZONE_IS_READY_NEXT_COOLDOWN), U.FormatDuration(soonest))
            or GetString(SI_FURYSGUILDTOOLSET_NO_OTHER_ZONE_IS_READY_WITH)
        if self.touring then self:StopTour(string.format(GetString(SI_FURYSGUILDTOOLSET_ZONE_TOUR_FINISHED_TEXT), msg)) else U.Print(msg) end
        return
    end
    trip.zone, trip.ways, trip.index, trip.tries, trip.oneZone = zone, ways, 1, trip.tries or 0, zoneId ~= nil
    self:WatchLoadScreens()
    self.trip = trip
    self:Jump(trip)
end

function Recruit:Jump(trip)
    local way, zone = trip.ways[trip.index], trip.zone
    -- The game refuses every jump while you're in combat (an aggressive mob near where you
    -- landed is enough), so don't spend a try on it: wait until combat clears.
    if IsUnitInCombat("player") then
        self:WaitThenJump(trip, true, true)
        return
    end
    trip.tries = trip.tries + 1
    trip.from = self:CurrentZoneId()
    trip.started = false
    local token = {}
    trip.token = token
    U.Print(GetString(SI_FURYSGUILDTOOLSET_TRAVELING_TO_IN), way.name, zone.name)
    if way.kind == "house" then
        RequestJumpToHouse(way.houseId, true)   -- true: arrive outside the house, in the zone
    elseif way.kind == "friend" then
        JumpToFriend(way.name)
    else
        JumpToGuildMember(way.name)
    end
    -- The game reports a refused jump ("not in same group", "can't travel there") as a social
    -- error; a jump that never starts (cancelled, they moved) just times out.
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR, function(_, result)
        if self.trip == trip and trip.token == token and not trip.started then self:JumpFailed(trip, GetString("SI_SOCIALACTIONRESULT", result)) end
    end)
    zo_callLater(function()
        if self.trip == trip and trip.token == token and not trip.started then self:JumpFailed(trip) end
    end, TRAVEL_TIMEOUT_MS)
end

-- reason: the game's own text for a refused jump, or nil when the travel never started.
-- The next try always waits a moment. Jumping again straight from the game's error event
-- would register the next attempt's listener while that same error is still being handed
-- out, so one refusal would count as a failure for every attempt in a row (1.5.5 bug).
-- A refusal that is about you, not the person (you're in combat, or the game gave the same
-- answer for two different people in a row): the trip waits a few seconds, or until combat
-- clears, and tries the same person again, up to MAX_TRIP_WAITS times. (Before 1.24.5 it
-- gave up and asked you to press the Next zone key.)
local RETRY_DELAY_MS = 2000
local SETTLE_MS = 4000        -- after combat ends (or a repeated refusal), wait this long before trying again
local MAX_TRIP_WAITS = 5

-- inCombat: true when you're in combat; false for another refusal about you.
-- beforeTry: true when the trip saw the combat before asking the game (nothing was refused yet).
function Recruit:WaitThenJump(trip, inCombat, beforeTry)
    trip.waits = (trip.waits or 0) + 1
    if trip.waits > MAX_TRIP_WAITS then
        self.trip = nil
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE)
        local msg = inCombat and (GetString(SI_FURYSGUILDTOOLSET_STILL_IN_COMBAT_AFTER_SEVERAL_TRIES)) or GetString(SI_FURYSGUILDTOOLSET_THE_GAME_KEPT_REFUSING_TRAVEL_SO)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_PRESS_THE_NEXT_ZONE_KEY_WHEN), msg)
        return
    end
    local token = {}
    trip.waitToken = token
    local function Go()
        if self.trip ~= trip or trip.waitToken ~= token then return end
        if IsUnitInCombat("player") then
            EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE)
            EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE, function(_, nowInCombat)
                if nowInCombat then return end
                EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitCombat", EVENT_PLAYER_COMBAT_STATE)
                zo_callLater(Go, SETTLE_MS)
            end)
            return
        end
        trip.waitToken = nil
        self:Jump(trip)
    end
    if inCombat and beforeTry then
        if trip.waits == 1 then U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_IN_COMBAT_TRAVEL_WAITS)) end
    elseif inCombat then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_THE_GAME_SAYS))
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_THE_GAME_REFUSED))
    end
    zo_callLater(Go, SETTLE_MS)
end

function Recruit:JumpFailed(trip, reason)
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR)
    trip.token = nil
    local way, zone = trip.ways[trip.index], trip.zone
    local hasReason = reason ~= nil and reason ~= ""
    -- In combat (or the game's text says combat): not the person's fault, so wait and retry them.
    local combat = IsUnitInCombat("player") or (hasReason and zo_strlower(reason):find("combat", 1, true) ~= nil)
    local repeated = hasReason and reason == trip.lastReason
    if combat or repeated then
        trip.tries = trip.tries - 1   -- this try doesn't count against the person
        if repeated and trip.lastTarget then
            self.badTargets[trip.lastTarget] = nil   -- the earlier refusal wasn't their fault either
            trip.tries = trip.tries - 1
        end
        trip.lastReason, trip.lastTarget = nil, nil
        zo_callLater(function()
            if self.trip == trip then self:WaitThenJump(trip, combat) end
        end, RETRY_DELAY_MS)
        return
    end
    local why = hasReason and reason or GetString(SI_FURYSGUILDTOOLSET_THE_TRAVEL_DIDN_T_START)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_TO), way.name, why)
    trip.lastReason = reason
    trip.lastTarget = way.kind == "house" and ("house:" .. zone.id) or way.name
    self.badTargets[trip.lastTarget] = true
    if trip.tries >= MAX_TRIP_TRIES then
        self.trip = nil
        local msg = string.format(GetString(SI_FURYSGUILDTOOLSET_TRAVEL_DIDN_T_WORK_AFTER_TRIES), trip.tries)
        if self.touring then self:StopTour(string.format(GetString(SI_FURYSGUILDTOOLSET_TEXT_ZONE_TOUR_STOPPED_START_IT_AGAIN), msg)) else U.Print(msg) end
        return
    end
    zo_callLater(function()
        if self.trip ~= trip then return end
        if trip.index < #trip.ways then
            trip.index = trip.index + 1
            self:Jump(trip)
        elseif trip.oneZone then
            self.trip = nil
            U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_TO_ANYONE_IN), zone.name)
        else
            trip.exclude[zone.id] = true
            U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_ELSE_TO_TRY_IN_TRYING), zone.name)
            self:StartTrip(trip)
        end
    end, RETRY_DELAY_MS)
end

-- The load screen started: the jump worked.
function Recruit:OnLeaving()
    local trip = self.trip
    if trip and trip.token then
        trip.started = true
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_RecruitJump", EVENT_SOCIAL_ERROR)
    end
end

function Recruit:OnArrived()
    local trip = self.trip
    if not trip or not trip.started then return end
    -- Landed somewhere other than the open zone (they went into an instance during the cast):
    -- this jump counts as failed, and the trip goes on to the next way in.
    -- (Outside a house you may stand in a town that belongs to the zone, which is fine.)
    local actual = GetZoneId(GetUnitZoneIndex("player"))
    local way = trip.ways[trip.index]
    local ok = actual == trip.zone.id or (way.kind == "house" and GetParentZoneId(actual) == trip.zone.id)
    if not ok then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_PUT_YOU_IN_NOT_THE), zo_strformat("<<C:1>>", GetZoneNameById(actual)))
        self:JumpFailed(trip)
        return
    end
    self.trip = nil
    if self.touring then
        -- Give the chat window a moment after the load screen.
        zo_callLater(function() if self.touring then self:PasteAd() end end, 1500)
    end
    GT.Report:RefreshIfShown()
end

function Recruit:TravelToZone(zoneId)
    self:StartTrip({ exclude = {} }, zoneId)
end

-- Invites and leads ----------------------------------------------------------

function Recruit:Invite(guildId, name, text)
    if not U.HasPermission(guildId, GUILD_PERMISSION_INVITE) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_INVITE), U.GuildName(guildId))
        return
    end
    if U.IsMember(guildId, name) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_IN), name, U.GuildName(guildId))
        return
    end
    GuildInvite(guildId, name)   -- 2026.12.17.03: the hook in Applications.lua logs it as a plain invite
    self.sv.invited[guildId .. ":" .. name] = GetTimeStamp()
    self:NoteContact(guildId, name)
    -- 2026.12.14.06 (Albert): invites to people who whispered a keyword go in the Applications log.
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
    U.Tell("recruit", "imp", GetString(SI_FURYSGUILDTOOLSET_LEAD_WHISPERED), name, text, Link(string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GUILD), U.GuildName(guildId)), "invite", guildId, name))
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
            AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GUILD), U.GuildName(gid)), function() self:Invite(gid, name) end)
            added = true
        end
    end
    if added then ShowMenu() end
end

-- Joins and welcomes ---------------------------------------------------------

-- The game fires this twice for an invite: once when the invite goes out (they aren't on
-- the roster yet) and again when they accept. Only the second one is a join.
function Recruit:OnMemberAdded(guildId, name)
    if name == GetDisplayName() or not U.IsMember(guildId, name) then return end
    if self.sv.score and guildId == self:GuildId() then self:CountJoin(guildId, name) end
    -- Only the guild you recruit for and guilds you turned welcomes on for. Nothing for your other guilds.
    local welcome = self:WelcomeFor(guildId)
    if not welcome and guildId ~= self:GuildId() then return end
    if self.sv.joinNotice and U.HasPermission(guildId, GUILD_PERMISSION_INVITE) then self:JoinNotice(guildId, name) end
    if welcome and (self.sv.welcomeChat or self.sv.welcomeMail) then self:Welcome(guildId, name, self:IsMine(guildId, name)) end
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
    local line = string.format(GetString(SI_FURYSGUILDTOOLSET_JOINED_MEMBERS_OPEN), name, U.GuildName(guildId), numMembers, GUILD_MAX_MEMBERS, open)
    -- 2026.12.13.25 (Albert): a plain join is informational; it is important only with a warning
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
    if self.sv.welcomeMail and (not online or self.sv.welcomeMailOnline) then self:WelcomeMail(guildId, name, online) end
end

-- Puts the welcome in the guild's chat box, if you aren't typing and the cooldown is over.
-- Otherwise you get a chat line with a link that does it when you're ready.
--
-- 2026.12.14.03 (Albert): one welcome for everyone. While a welcome this put in the chat box is
-- still there unsent (Enter clears the box; clicking away closes it but keeps the text), the next
-- join in that guild is added to it: "Welcome @A, @B and @C". Too long for chat = a link instead.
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
        U.Tell("recruit", "imp", GetString(SI_FURYSGUILDTOOLSET_JOINED_4), name, U.GuildName(guildId), Link(GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME), "welcome", guildId, name))
        return
    end
    local text = Fill(welcome.text, guildId, name)
    local recent = self.lastWelcome[guildId] and (GetTimeStamp() - self.lastWelcome[guildId] < self.sv.welcomeCooldownMinutes * 60)
    if fromLink or (not recent and not fighting and not CHAT_SYSTEM:IsTextEntryOpen()) then
        self.lastWelcome[guildId] = GetTimeStamp()
        self.welcomeBatch = { guildId = guildId, names = { name }, has = { [name] = true }, text = text }
        GT.Theme.ChatThenGame(text, channel)   -- 2026.12.12.03: cursor away once sent or dropped
        if not fromLink then U.Print(GetString(SI_FURYSGUILDTOOLSET_WELCOME_FOR_IS_IN_THE_CHAT), name, U.GuildName(guildId)) end
    else
        U.Tell("recruit", "imp", GetString(SI_FURYSGUILDTOOLSET_JOINED_4), name, U.GuildName(guildId), Link(GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME), "welcome", guildId, name))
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
                U.Tell("recruit", "imp", GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_TO_FAILED), name, why or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN), Link(GetString(SI_FURYSGUILDTOOLSET_WRITE_IT), "mail", guildId, name))
                self.sv.mailWaiting[guildId .. ":" .. name] = { guildId = guildId, name = name, at = GetTimeStamp() }
                GT.Report:RefreshIfShown()
            end
        end)
        return
    end
    self.sv.mailWaiting[guildId .. ":" .. name] = { guildId = guildId, name = name, at = GetTimeStamp() }
    U.Tell("recruit", "imp", GetString(online and SI_FURYSGUILDTOOLSET_JOINED_4 or SI_FURYSGUILDTOOLSET_NAME_JOINED_GUILD_WHILE_OFFLINE_LINK), name, U.GuildName(guildId), Link(GetString(SI_FURYSGUILDTOOLSET_WRITE_WELCOME_MAIL), "mail", guildId, name))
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
        GT.Milestones:FromLink(guildId, name, extra)   -- 1.34.0: member anniversaries
    elseif action == "apps" then
        self:ShowApps()                                 -- 2026.12.11.01: applications log
    elseif action == "raffleconfirm" then
        GT.Raffle:FromLink(guildId, name)               -- 1.34.44: raffle id, buyer
    end
    return true
end

-- Recruit scoreboard (1.34.0) ------------------------------------------------------
-- Every ad you post is noted (when, which zone, which wording). When someone joins the guild
-- you recruit for, the join counts for an ad when:
--   * you posted an ad in the zone they are in, within the last scoreMinutes, or
--   * you invited them or accepted their application, and you posted an ad within the last
--     scoreMinutes (they may have moved on to another zone since).
-- The newest matching post gets the join. Other joins are counted as "not from an ad".
-- An ad is known by its words: change the words and it counts as a new ad, so the scoreboard
-- shows which wording works. Saved as short text lines to keep the saved file small.

local function AdKey(text)
    local plain = Plain(text)
    local h = 5381
    for i = 1, #plain do h = (h * 33 + plain:byte(i)) % 4294967296 end
    return string.format("%08x", h)
end

local function SplitPost(line)
    local ts, zoneId, key = line:match("^(%d+):(%d+):(%w*)$")
    return tonumber(ts), tonumber(zoneId), key
end

local function SplitJoin(line)
    local ts, zoneId, key, how, name = line:match("^(%d+):(%d+):(%w*):(%a+):(.*)$")
    return tonumber(ts), tonumber(zoneId), key, how, name
end

-- The zone as the tour counts it (a delve or city counts as the zone it is in).
function Recruit:TourZoneId(zoneId)
    self:Zones()
    if self.zoneIds and self.zoneIds[zoneId] then return zoneId end
    return GetParentZoneId(zoneId)
end

function Recruit:RecordPost(zoneId, adNumber)
    if not self.sv.score then return end
    local text = self:AdText(adNumber)
    local key = AdKey(text)
    self.sv.adNames[key] = Short(text, 120)
    self.sv.adPosts[#self.sv.adPosts + 1] = string.format("%d:%d:%s", GetTimeStamp(), zoneId, key)
end

-- Was this person invited by you, or did you accept their application just now? (Doesn't
-- clear anything: the welcome asks the same question right after.)
function Recruit:BroughtInByYou(guildId, name)
    if self.sv.invited[guildId .. ":" .. name] then return true end
    local at = self.acceptedAt[guildId]
    return at ~= nil and GetTimeStamp() - at <= 60
end

-- 1.34.80: when they first reached you (keyword whisper or your invite), kept for the
-- scoreboard. The first contact counts: a second whisper doesn't move it.
function Recruit:NoteContact(guildId, name)
    local key = guildId .. ":" .. name
    if not self.sv.contactAt[key] then self.sv.contactAt[key] = GetTimeStamp() end
end

-- Newest post at or before a moment, no older than the window. With zoneId, only posts there.
function Recruit:PostBefore(moment, zoneId)
    local window = self.sv.scoreMinutes * 60
    local posts = self.sv.adPosts
    for i = #posts, 1, -1 do
        local ts, postZone = SplitPost(posts[i])
        if ts and ts <= moment then
            if moment - ts > window then return nil end
            if not zoneId or postZone == zoneId then return posts[i] end
        end
    end
end

function Recruit:CountJoin(guildId, name)
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then return end
    local now = GetTimeStamp()
    local _, _, _, _, _, _, _, theirZone = GetGuildMemberCharacterInfo(guildId, index)
    if theirZone and theirZone ~= 0 then theirZone = self:TourZoneId(theirZone) else theirZone = nil end
    local key = guildId .. ":" .. name
    local found, how
    -- Zone match: your ad in the zone they are in, within the window before the join.
    if theirZone then
        found = self:PostBefore(now, theirZone)
        if found then how = "zone" end
    end
    -- By time (1.34.80): you brought them in, so your last post before they first whispered
    -- you or you invited them gets the join, even if they accept hours later. For an accepted
    -- application the game gives no arrival time, so the accept counts as the contact.
    if not found and self:BroughtInByYou(guildId, name) then
        local contact = self.sv.contactAt[key] or self.sv.invited[key] or now
        found = self:PostBefore(contact)
        if found then how = "time" end
    end
    self.sv.contactAt[key] = nil
    local line
    if found then
        local _, zoneId, adKey = SplitPost(found)
        line = string.format("%d:%d:%s:%s:%s", now, zoneId, adKey, how, name)
        U.Tell("recruit", "minor", GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD_S_JOIN_COUNTS_FOR_YOUR), name, self:ZoneName(zoneId),
            how == "zone" and (GetString(SI_FURYSGUILDTOOLSET_ZONE_MATCH)) or GetString(SI_FURYSGUILDTOOLSET_BY_TIME))
    else
        line = string.format("%d:%d::other:%s", now, theirZone or 0, name)
    end
    self.sv.adJoins[#self.sv.adJoins + 1] = line
    GT.Report:RefreshIfShown()
end

function Recruit:PruneScore(now)
    local sv = self.sv
    local function Keep(list, split)
        local kept = {}
        for _, line in ipairs(list) do
            local ts = split(line)
            if ts and now - ts <= SCORE_KEEP_SECONDS then kept[#kept + 1] = line end
        end
        return kept
    end
    sv.adPosts = Keep(sv.adPosts, SplitPost)
    sv.adJoins = Keep(sv.adJoins, SplitJoin)
    -- Wordings no post refers to any more.
    local used = {}
    for _, line in ipairs(sv.adPosts) do
        local _, _, key = SplitPost(line)
        used[key] = true
    end
    for key in pairs(sv.adNames) do
        if not used[key] then sv.adNames[key] = nil end
    end
end

-- Totals over the last scoreDays: by zone, by ad wording, and joins not from an ad.
function Recruit:Score()
    return GT.Report:Cached("recruit:score", function()
        local since = GetTimeStamp() - self.sv.scoreDays * 86400
        local zones, ads = {}, {}
        local function Zone(zoneId)
            zones[zoneId] = zones[zoneId] or { id = zoneId, posts = 0, joins = 0, zone = 0, time = 0, list = {} }
            return zones[zoneId]
        end
        local function Ad(key)
            ads[key] = ads[key] or { key = key, posts = 0, joins = 0, last = 0, zone = 0, time = 0, list = {} }
            return ads[key]
        end
        local total = { posts = 0, joins = 0, other = 0 }
        for _, line in ipairs(self.sv.adPosts) do
            local ts, zoneId, key = SplitPost(line)
            if ts and ts >= since then
                Zone(zoneId).posts = Zone(zoneId).posts + 1
                local ad = Ad(key)
                ad.posts = ad.posts + 1
                if ts > ad.last then ad.last = ts end
                total.posts = total.posts + 1
            end
        end
        for _, line in ipairs(self.sv.adJoins) do
            local ts, zoneId, key, how, name = SplitJoin(line)
            if ts and ts >= since then
                if how == "other" then
                    total.other = total.other + 1
                else
                    -- 1.34.80: how each join was credited ("invite" in older lines = by time).
                    local kind = how == "zone" and "zone" or "time"
                    local join = { ts = ts, name = name, kind = kind }
                    for _, s in ipairs({ Zone(zoneId), Ad(key) }) do
                        s.joins = s.joins + 1
                        s[kind] = s[kind] + 1
                        s.list[#s.list + 1] = join
                    end
                    total.joins = total.joins + 1
                end
            end
        end
        return { zones = zones, ads = ads, total = total }
    end)
end

-- 1.34.61: "4.0" posts for each join, or "-" with no joins yet.
local function PerJoin(posts, joins)
    if joins == 0 or posts == 0 then return "-" end
    return string.format("%.1f", posts / joins)
end

-- 1.34.80: "3 zone match, 1 by time", or "-" with no joins yet.
local function HowCredited(s)
    local parts = {}
    if s.zone > 0 then parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_N_ZONE_MATCH), s.zone) end
    if s.time > 0 then parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_N_BY_TIME), s.time) end
    return #parts > 0 and table.concat(parts, ", ") or "-"
end

-- 1.34.80: the joins behind a row, newest first, for its hover tip.
local function JoinList(s)
    if #s.list == 0 then return "" end
    table.sort(s.list, function(a, b) return a.ts > b.ts end)
    local lines = { GetString(SI_FURYSGUILDTOOLSET_JOINS) }
    for i, j in ipairs(s.list) do
        if i > 15 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE), #s.list - 15) break end
        lines[#lines + 1] = string.format("%s, %s, %s", j.name, j.kind == "zone" and (GetString(SI_FURYSGUILDTOOLSET_ZONE_MATCH)) or GetString(SI_FURYSGUILDTOOLSET_BY_TIME), U.FormatAgo(j.ts))
    end
    return table.concat(lines, "\n")
end

local HOW_TIP = GetString(SI_FURYSGUILDTOOLSET_ZONE_MATCH_YOU_POSTED_THE_AD)

-- Best first: more joins, then fewer posts for them, then more posts.
local function Better(a, b)
    if a.joins ~= b.joins then return a.joins > b.joins end
    local ra, rb = a.joins / math.max(a.posts, 1), b.joins / math.max(b.posts, 1)
    if ra ~= rb then return ra > rb end
    return a.posts > b.posts
end

function Recruit:ScoreSummary()
    local t = self:Score().total
    local function Count(n, one, many) return string.format(GetString(n == 1 and one or many), n) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD_LAST_DAYS), self.sv.scoreDays,
        Count(t.posts, SI_FURYSGUILDTOOLSET_N_AD_POST_ONE, SI_FURYSGUILDTOOLSET_N_AD_POSTS_MANY),
        Count(t.joins, SI_FURYSGUILDTOOLSET_N_JOIN_ONE, SI_FURYSGUILDTOOLSET_N_JOINS_MANY),
        Count(t.other, SI_FURYSGUILDTOOLSET_N_OTHER_JOIN_ONE, SI_FURYSGUILDTOOLSET_N_OTHER_JOINS_MANY))
end

function Recruit:ScoreRows()
    local rows = {}
    local score = self:Score()
    local guildId = self:GuildId()
    -- Saved ads first (even unposted ones), then older wordings that were posted.
    local inUse = self:AdInUse(guildId)
    local list, seen = {}, {}
    for n = 1, MAX_ADS do
        if self:HasAd(guildId, n) then
            local key = AdKey(self:AdText(n))
            seen[key] = true
            local s = score.ads[key] or { posts = 0, joins = 0, last = 0, zone = 0, time = 0, list = {} }
            list[#list + 1] = { n = n, key = key, posts = s.posts, joins = s.joins, last = s.last, text = self:AdText(n), s = s }
        end
    end
    for key, s in pairs(score.ads) do
        if not seen[key] then
            list[#list + 1] = { key = key, posts = s.posts, joins = s.joins, last = s.last, text = self.sv.adNames[key] or "?", s = s }
        end
    end
    table.sort(list, Better)
    for _, ad in ipairs(list) do
        -- 1.34.61 (Albert: the tabs should feel like Members): one row of columns.
        local label = ad.n and string.format(GetString(SI_FURYSGUILDTOOLSET_AD_2), ad.n) or GetString(SI_FURYSGUILDTOOLSET_OLD_WORDING)
        local state = ad.n == inUse and (GetString(SI_FURYSGUILDTOOLSET_IN_USE)) or (ad.n and (GetString(SI_FURYSGUILDTOOLSET_SAVED)) or GetString(SI_FURYSGUILDTOOLSET_NOT_SAVED_ANY_MORE))
        local joins = JoinList(ad.s)
        local row = { cells = { label, "\"" .. Short(ad.text, 60) .. "\"", tostring(ad.posts), tostring(ad.joins), HowCredited(ad.s), PerJoin(ad.posts, ad.joins),
                ad.last > 0 and U.FormatAgo(ad.last) or GetString(SI_FURYSGUILDTOOLSET_NEVER), state },
            sortKeys = { [6] = ad.joins > 0 and ad.posts / ad.joins or math.huge, [7] = ad.last > 0 and -ad.last or math.huge },
            tooltip = ad.text .. (ad.n and "" or GetString(SI_FURYSGUILDTOOLSET_THIS_WORDING_ISN_T_SAVED_ANY)) .. (joins ~= "" and "\n\n" .. joins or "") }
        if ad.n then
            rows[#rows + 1] = GT.Report.AddMenu(row, {
                { label = ad.n == inUse and (GetString(SI_FURYSGUILDTOOLSET_IN_USE_2)) or GetString(SI_FURYSGUILDTOOLSET_USE_THIS_AD), fn = function() self:UseAd(ad.n) end },
                { label = GetString(SI_FURYSGUILDTOOLSET_EDIT_SAVED_ADS), fn = function() self:OpenSettings() end },
            })
        else
            rows[#rows + 1] = row
        end
    end
    -- Zones with posts or joins.
    local zones = {}
    for _, z in pairs(score.zones) do zones[#zones + 1] = z end
    table.sort(zones, Better)
    for _, z in ipairs(zones) do
        local zoneId = z.id
        local joins = JoinList(z)
        local row = { cells = { GetString(SI_LIBFURY_W_ZONE), zoneId ~= 0 and self:ZoneName(zoneId) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_ZONE), tostring(z.posts), tostring(z.joins),
                HowCredited(z), PerJoin(z.posts, z.joins), "-", self.sv.skipZones[zoneId] and (GetString(SI_FURYSGUILDTOOLSET_SKIPPED_IN_THE_TOUR)) or GetString(SI_FURYSGUILDTOOLSET_IN_THE_TOUR) },
            sortKeys = { [6] = z.joins > 0 and z.posts / z.joins or math.huge },
            tooltip = joins ~= "" and joins or nil }
        local items = {}
        if zoneId ~= 0 then
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_TRAVEL_HERE), fn = function() self:TravelToZone(zoneId) end }
            if self.sv.skipZones[zoneId] then
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_INCLUDE_IN_THE_TOUR), fn = function() self.sv.skipZones[zoneId] = nil; GT.Report:RefreshIfShown() end }
            else
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SKIP_IN_THE_TOUR), fn = function() self.sv.skipZones[zoneId] = true; GT.Report:RefreshIfShown() end }
            end
        end
        rows[#rows + 1] = #items > 0 and GT.Report.AddMenu(row, items) or row
    end
    return rows
end

function Recruit:ScoreExportLines()
    local lines = { "Type\tName\tPosts\tJoins\tZone match\tBy time" }
    local score = self:Score()
    for key, s in pairs(score.ads) do
        lines[#lines + 1] = table.concat({ "Ad", self.sv.adNames[key] or key, s.posts, s.joins, s.zone, s.time }, "\t")
    end
    for zoneId, z in pairs(score.zones) do
        lines[#lines + 1] = table.concat({ "Zone", zoneId ~= 0 and self:ZoneName(zoneId) or "Unknown zone", z.posts, z.joins, z.zone, z.time }, "\t")
    end
    lines[#lines + 1] = table.concat({ "Other joins", "", "", score.total.other, "", "" }, "\t")
    return lines
end

function Recruit:ConfirmClearScore()
    A.Confirm(GetString(SI_FURYSGUILDTOOLSET_CLEAR_THE_SCOREBOARD), GetString(SI_FURYSGUILDTOOLSET_FORGET_EVERY_AD_POST_AND_JOIN), function()
        self.sv.adPosts, self.sv.adJoins, self.sv.adNames = {}, {}, {}
        U.Print(GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD_CLEARED))
        GT.Report:RefreshIfShown()
    end)
end

-- Number of the zone's joins over the scoreboard days, for the zone rows.
function Recruit:ZoneJoins(zoneId)
    local z = self:Score().zones[zoneId]
    return z and z.joins or 0
end

-- Recruit tab ----------------------------------------------------------------

function Recruit:TabTitle()
    local n = U.Count(self.sv.leadList) + U.Count(self.sv.mailWaiting)
    -- 2026.12.17.14 (Albert): pending guild applications count too, in every guild.
    for i = 1, GetNumGuilds() do n = n + GetGuildFinderNumGuildApplications(GetGuildId(i)) end
    return n > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_RECRUIT_2), n) or GetString(SI_FURYSGUILDTOOLSET_RECRUIT)
end

function Recruit:TabOffText()
    if self:AnyOn() then return nil end
    return GetString(SI_FURYSGUILDTOOLSET_RECRUITING_IS_TURNED_OFF_CLICK_SET)
end

function Recruit:TabSummary()
    if self.view == "apps" and self.sv.appLog then return self:AppSummary() end
    if self.view == "removed" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVED_SUMMARY), GT.Report.GuildsText(0), #GT:GetModule("members"):GetRemovedList("", true))
    end
    if self.view == "score" and self.sv.score then return self:ScoreSummary() end
    local guildId = self:GuildId()
    if not guildId or guildId == 0 then return GetString(SI_FURYSGUILDTOOLSET_YOU_AREN_T_IN_A_GUILD) end
    local open, numMembers = self:OpenSlots(guildId)
    local parts = { string.format(GetString(SI_FURYSGUILDTOOLSET_RECRUITING_FOR_MEMBERS_OPEN), U.GuildName(guildId), numMembers, GUILD_MAX_MEMBERS, open) }
    local pending = GetGuildFinderNumGuildApplications(guildId)
    parts[#parts + 1] = string.format(GetString(pending == 1 and SI_FURYSGUILDTOOLSET_N_PENDING_APPLICATION or SI_FURYSGUILDTOOLSET_N_PENDING_APPLICATIONS), pending)
    if not self:HasTrader(guildId) then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_NO_TRADER_THIS_WEEK) end
    local line = table.concat(parts, ", ") .. "."
    if self.sv.enabled then
        local ready, total = 0, 0
        for _, zone in ipairs(self:Zones()) do
            if not self.sv.skipZones[zone.id] then
                total = total + 1
                if self:CooldownLeft(zone.id) == 0 then ready = ready + 1 end
            end
        end
        line = line .. string.format(GetString(SI_FURYSGUILDTOOLSET_ZONES_READY_OF), ready, total, self.touring and (GetString(SI_FURYSGUILDTOOLSET_TOUR_ON_2)) or "")
    end
    return line
end

-- 1.34.61: the columns, the same look as the Members tab (click a heading to sort).
local function FillRow(columns)
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    return math.max(120, 1140 - used)
end

function Recruit:TabColumns()
    if self.view == "apps" and self.sv.appLog then return self:AppColumns() end
    if self.view == "removed" then return GT:GetModule("members"):RemovedColumns(#U.GetGuildIds() > 1) end
    if self.view == "score" and self.sv.score then
        local columns = {
            { title = GetString(SI_FURYSGUILDTOOLSET_KIND), width = 130, tip = GetString(SI_FURYSGUILDTOOLSET_A_SAVED_AD_AN_OLDER_WORDING) },
            { title = GetString(SI_FURYSGUILDTOOLSET_AD_OR_ZONE), width = 270 },
            { title = GetString(SI_FURYSGUILDTOOLSET_POSTS), width = 64, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TIMES_YOU_POSTED_IT) },
            { title = GetString(SI_FURYSGUILDTOOLSET_JOINS_2), width = 64, tip = GetString(SI_FURYSGUILDTOOLSET_NEW_MEMBERS_IT_BROUGHT_IN_OVER) },
            { title = GetString(SI_FURYSGUILDTOOLSET_HOW_CREDITED), width = 190, tip = HOW_TIP },
            { title = GetString(SI_FURYSGUILDTOOLSET_POSTS_PER_JOIN), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_POSTS_IT_TOOK_FOR) },
            { title = GetString(SI_FURYSGUILDTOOLSET_LAST_POSTED), width = 120 },
        }
        columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_STATE), width = FillRow(columns) }
        return columns
    end
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_TYPE_2), width = 140, tip = GetString(SI_FURYSGUILDTOOLSET_A_WHISPER_LEAD_A_WELCOME_MAIL) },
        { title = GetString(SI_FURYSGUILDTOOLSET_NAME), width = 230, tip = GetString(SI_FURYSGUILDTOOLSET_WHO_OR_WHICH_ZONE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_STATE), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_READY_ON_COOLDOWN_SKIPPED_A_LEAD) },
        { title = GetString(SI_FURYSGUILDTOOLSET_READY_IN), width = 90, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_UNTIL_THE_ZONE_IS) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST), width = 110, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_AGO_THE_WHISPER_THE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_JOINS_2), width = 60, tip = GetString(SI_FURYSGUILDTOOLSET_NEW_MEMBERS_FROM_YOUR_ADS_IN) },
    }
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_DETAILS), width = FillRow(columns) }
    return columns
end

function Recruit:TabRows()
    if self.view == "apps" and self.sv.appLog then return self:AppRows() end
    -- 2026.12.20.04 (Albert: the Removed list "needs to be in recruiting too"): same list as the
    -- Members tab's Show: Removed, for all your guilds (Modules/RemovedMembers.lua).
    if self.view == "removed" then return GT:GetModule("members"):RemovedRows("", true, #U.GetGuildIds() > 1) end
    if self.view == "score" and self.sv.score then return self:ScoreRows() end
    local rows = {}
    local guildId = self:GuildId()
    local leads = {}
    for name, lead in pairs(self.sv.leadList) do leads[#leads + 1] = { name = name, lead = lead } end
    table.sort(leads, function(a, b) return a.lead.at > b.lead.at end)
    for _, entry in ipairs(leads) do
        local name = entry.name
        -- 1.34.61 (Albert: the tabs should feel like Members): one row of columns.
        local row = { cells = { GetString(SI_FURYSGUILDTOOLSET_LEAD), name, GetString(SI_FURYSGUILDTOOLSET_WAITING), "-", U.FormatAgo(entry.lead.at), "-", string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPERED_TEXT), Short(entry.lead.text, 80)) },
            sortKeys = { [5] = -entry.lead.at },
            tooltip = GetString(SI_FURYSGUILDTOOLSET_SOMEONE_WHISPERED_ONE_OF_YOUR_KEYWORDS) .. entry.lead.text }
        local items = {
            { label = string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GUILD), U.GuildName(guildId)), fn = function() self:Invite(guildId, name) end },
        }
        for _, item in ipairs(GT.Report.ContactItems(name)) do items[#items + 1] = item end
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DISMISS), fn = function() self.sv.leadList[name] = nil; GT.Report:RefreshIfShown() end }
        rows[#rows + 1] = GT.Report.AddMenu(row, items)
    end
    for key, job in pairs(self.sv.mailWaiting) do
        local row = { cells = { GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL), job.name, GetString(SI_FURYSGUILDTOOLSET_TO_WRITE), "-", U.FormatAgo(job.at), "-", string.format(GetString(SI_FURYSGUILDTOOLSET_JOINED_GUILD), U.GuildName(job.guildId)) },
            sortKeys = { [5] = -job.at },
            tooltip = GetString(SI_FURYSGUILDTOOLSET_THEY_JOINED_WHILE_OFFLINE_WRITE_THEM) }
        rows[#rows + 1] = GT.Report.AddMenu(row, {
            { label = GetString(SI_FURYSGUILDTOOLSET_WRITE_WELCOME_MAIL), fn = function() self:OpenWelcomeMail(job.guildId, job.name) end },
            { label = GetString(SI_FURYSGUILDTOOLSET_DISMISS), fn = function() self.sv.mailWaiting[key] = nil; GT.Report:RefreshIfShown() end },
        })
    end
    if self.sv.enabled then
        local here = self:CurrentZoneId()
        for _, zone in ipairs(self:Zones()) do
            local zoneId = zone.id
            local status
            local left = self:CooldownLeft(zoneId)
            if self.sv.skipZones[zoneId] then
                status = GetString(SI_FURYSGUILDTOOLSET_SKIPPED)
            elseif left > 0 then
                status = GetString(SI_FURYSGUILDTOOLSET_ON_COOLDOWN)
            else
                status = GetString(SI_FURYSGUILDTOOLSET_READY_2)
            end
            local posted = self.sv.posted[zoneId]
            local row = { cells = { GetString(SI_LIBFURY_W_ZONE), zone.name .. (zoneId == here and (GetString(SI_FURYSGUILDTOOLSET_YOU_ARE_HERE)) or ""), status,
                    left > 0 and U.FormatDuration(left) or "-", posted and U.FormatAgo(posted) or GetString(SI_FURYSGUILDTOOLSET_NEVER),
                    self.sv.score and tostring(self:ZoneJoins(zoneId)) or "-", "" },
                sortKeys = { [4] = left > 0 and left or nil, [5] = posted and -posted or math.huge } }
            local items = {}
            if zoneId == here then
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_PUT_THE_AD_IN_CHAT), fn = function() self:PasteAd() end }
            else
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_TRAVEL_HERE), fn = function() self:TravelToZone(zoneId) end }
            end
            if self.sv.posted[zoneId] then
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_COOLDOWN), fn = function() self.sv.posted[zoneId] = nil; GT.Report:RefreshIfShown() end }
            end
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_RESET_ALL_ZONE_TIMERS), tip = GetString(SI_FURYSGUILDTOOLSET_CLEARS_THE_COOLDOWN_ON_EVERY_ZONE), fn = function() self:ConfirmResetTimers() end }
            if self.sv.skipZones[zoneId] then
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_INCLUDE_IN_THE_TOUR), fn = function() self.sv.skipZones[zoneId] = nil; GT.Report:RefreshIfShown() end }
            else
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SKIP_IN_THE_TOUR), fn = function() self.sv.skipZones[zoneId] = true; GT.Report:RefreshIfShown() end }
            end
            rows[#rows + 1] = GT.Report.AddMenu(row, items)
        end
        -- 1.31.4: zones on the world map that the tour leaves out, each with the reason.
        for _, zone in ipairs(self.leftOut or {}) do
            rows[#rows + 1] = { cells = { GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_TOUR), zone.name, GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT_2), "-", "-", "-", zone.why },
                faded = true,
                tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_TOUR_CAN_ONLY_GO_WHERE) }
        end
    end
    return rows
end

-- 2026.12.11.08 (Albert: one View drop-down instead of Applications / Scoreboard / Back to zones
-- buttons). A to Z; only the views that are turned on (Removed is always there, 2026.12.20.04).
function Recruit:ViewButton()
    local choices = {}
    if self.sv.appLog then choices[#choices + 1] = { id = "apps", label = GetString(SI_GUILD_RECRUITMENT_CATEGORY_APPLICATIONS) } end
    choices[#choices + 1] = { id = "removed", label = GetString(SI_FURYSGUILDTOOLSET_REMOVED) }   -- 2026.12.20.04
    if self.sv.score then choices[#choices + 1] = { id = "score", label = GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD) } end
    choices[#choices + 1] = { id = "zones", label = GetString(SI_FURYSGUILDTOOLSET_ZONES_2) }
    local current = self.view
    if (current == "apps" and not self.sv.appLog) or (current == "score" and not self.sv.score) then current = "zones" end
    local button = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_VIEW_2), choices, current,
        GetString(SI_FURYSGUILDTOOLSET_ZONES_ZONE_ADS_THE_TOUR_WHISPER),
        function(id) self:SetView(id) end)   -- SetView also sets up the search box for the view
    return button
end

-- 2026.12.17.04 (Albert: "add an invite button to the recruit tab"): opens the game's own
-- guild invite box (name box with friend / recent-name suggestions). Its OK calls GuildInvite,
-- which the Applications log hook records as Invited.
function Recruit:InviteButton(guildId)
    return { label = GetString(SI_FURYSGUILDTOOLSET_INVITE_2), tip = function()
            return string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_GUILD_INVITE), U.GuildName(guildId or self:GuildId()))
        end,
        fn = function()
            local g = guildId or self:GuildId()
            ZO_Dialogs_ShowDialog("GUILD_INVITE", g, { mainTextParams = { GetGuildName(g) } })
        end }
end

function Recruit:TabFooter()
    if self.view == "apps" and self.sv.appLog then return self:AppFooter() end
    local viewButton = self:ViewButton()
    if self.view == "removed" then return { viewButton, self:InviteButton() } end
    if self.view == "score" and self.sv.score then
        return {
            viewButton,
            self:InviteButton(),
            { label = GetString(SI_FURYSGUILDTOOLSET_SWITCH_AD), tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_THE_NEXT_SAVED_AD_IN),
              fn = function() self:SwitchAd() end },
            { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_SCOREBOARD), tip = GetString(SI_FURYSGUILDTOOLSET_FORGETS_EVERY_AD_POST_AND_JOIN), fn = function() self:ConfirmClearScore() end },
        }
    end
    if not self.sv.enabled then
        local footer = { self:InviteButton(), { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_LEADS), tip = GetString(SI_FURYSGUILDTOOLSET_REMOVES_EVERY_LEAD_FROM_THE_LIST), fn = function() self:ClearLeads() end } }
        if viewButton then table.insert(footer, 1, viewButton) end
        return footer
    end
    local footer = {
        self:InviteButton(),
        { label = self.touring and (GetString(SI_FURYSGUILDTOOLSET_STOP_TOUR)) or GetString(SI_FURYSGUILDTOOLSET_START_TOUR),
          tip = GetString(SI_FURYSGUILDTOOLSET_ZONE_TOUR_THE_AD_GOES_IN),
          fn = function() self:ToggleTour() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_PUT_AD_IN_CHAT), tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_YOUR_ZONE_AD_IN_THE),
          fn = function() self:PasteAd() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_NEXT_ZONE), tip = GetString(SI_FURYSGUILDTOOLSET_TRAVELS_ONCE_TO_THE_NEXT_READY),
          fn = function() self:TravelNext() end },
        { label = GetString(SI_FURYSGUILDTOOLSET_RESET_ZONE_TIMERS), tip = GetString(SI_FURYSGUILDTOOLSET_CLEARS_THE_COOLDOWN_ON_EVERY_ZONE_2),
          fn = function() self:ConfirmResetTimers() end },
    }
    -- 1.34.0: only while there are leads, to leave room for Switch ad and Scoreboard.
    if next(self.sv.leadList) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_LEADS), tip = GetString(SI_FURYSGUILDTOOLSET_REMOVES_EVERY_LEAD_FROM_THE_LIST), fn = function() self:ClearLeads() end }
    end
    if self:CountAds(self:GuildId()) > 1 then
        table.insert(footer, 4, { label = GetString(SI_FURYSGUILDTOOLSET_SWITCH_AD), tip = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_AD_IS_IN_USE_CLICK_TO_2), self:AdInUse()) end,
            fn = function() self:SwitchAd() end })
    end
    if viewButton then table.insert(footer, 1, viewButton) end
    -- Seven buttons plus Export / copy fit. With more, Reset zone timers moves to the zone rows'
    -- right-click menu (it is there too).
    if #footer > 7 then
        for i, button in ipairs(footer) do
            if button.label == GetString(SI_FURYSGUILDTOOLSET_RESET_ZONE_TIMERS) then table.remove(footer, i) break end
        end
    end
    -- Seven buttons (with Export / copy) only fit when they are a little narrower.
    if #footer >= 6 then
        for _, button in ipairs(footer) do button.width = 152 end
    end
    return footer
end

-- 1.33.5: clears every zone cooldown by hand, after a confirm.
function Recruit:ConfirmResetTimers()
    local count = 0
    for zoneId in pairs(self.sv.posted) do
        if self:CooldownLeft(zoneId) > 0 then count = count + 1 end
    end
    if count == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_ZONES_ARE_ON_COOLDOWN))
        return
    end
    A.Confirm(GetString(SI_FURYSGUILDTOOLSET_RESET_ZONE_TIMERS), string.format(GetString(count == 1 and SI_FURYSGUILDTOOLSET_CLEAR_THE_COOLDOWN_ON_1_ZONE or SI_FURYSGUILDTOOLSET_CLEAR_THE_COOLDOWN_ON_N_ZONES), count), function() self:ResetTimers() end)
end

function Recruit:ResetTimers()
    self.sv.posted = {}
    U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_TIMERS_RESET_EVERY_ZONE_IS))
    if self:BarWanted() then self:UpdateBar() end   -- 1.34.71: only while the bar shows
    GT.Report:RefreshIfShown()
end

function Recruit:ClearLeads()
    self.sv.leadList = {}
    GT.Report:RefreshIfShown()
end

function Recruit:TabExportLines()
    if self.view == "apps" and self.sv.appLog then return self:AppExportLines() end
    if self.view == "removed" then return GT:GetModule("members"):RemovedExportLines("", true) end
    if self.view == "score" and self.sv.score then return self:ScoreExportLines() end
    local lines = { "Type\tName\tDetail" }
    for name, lead in pairs(self.sv.leadList) do lines[#lines + 1] = table.concat({ "Lead", name, lead.text }, "\t") end
    for _, job in pairs(self.sv.mailWaiting) do lines[#lines + 1] = table.concat({ "Welcome mail", job.name, U.GuildName(job.guildId) }, "\t") end
    if self.sv.enabled then
        for _, zone in ipairs(self:Zones()) do
            local at = self.sv.posted[zone.id]
            lines[#lines + 1] = table.concat({ "Zone", zone.name, at and U.FormatDate(at) or "never posted" }, "\t")
        end
    end
    return lines
end

function Recruit:RegisterTab()
    self.tabDef = {
        id = "recruit",
        tip = GetString(SI_FURYSGUILDTOOLSET_RECRUITING_ZONE_AD_COOLDOWNS_THE_ZONE),
        title = function() return self:TabTitle() end,
        GetOffText = function() return self:TabOffText() end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_HELPS_YOU_ADVERTISE_IN_ZONE_CHAT),
            GetString(SI_FURYSGUILDTOOLSET_AN_AD_IS_PUT_IN_YOUR),
            GetString(SI_FURYSGUILDTOOLSET_SAVE_UP_TO_FIVE_ADS_AND),
            GetString(SI_FURYSGUILDTOOLSET_WELCOME_MESSAGES_WELCOME_MAILS_AND_WHISPER),
        },
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_WHISPER_LEADS_OR_WELCOME_MAILS),
        searchable = "rows",   -- 2026.12.11.08: search box on every view (Applications: its own search)
        GetSummary = function() return self:TabSummary() end,
        columns = function() return self:TabColumns() end,
        GetRows = function() return self:TabRows() end,
        footer = function() return self:TabFooter() end,
        GetExportLines = function() return self:TabExportLines() end,
    }
    GT.Report:RegisterTab(self.tabDef)
end

-- Settings panel -------------------------------------------------------------

function Recruit:BuildSettings(options)
    local sv, d = self.sv, self.defaults
    local names, ids = { GetString(SI_FURYSGUILDTOOLSET_YOUR_FIRST_GUILD) }, { 0 }
    for _, guildId in ipairs(U.GetGuildIds()) do
        names[#names + 1] = U.GuildName(guildId)
        ids[#ids + 1] = guildId
    end
    local refresh = function() self:Listen(); GT.Report:RefreshIfShown() end
    -- Which guild's welcome the boxes below edit (not saved; starts on the guild you recruit for).
    local welcomeNames, welcomeIds = {}, {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        welcomeNames[#welcomeNames + 1] = U.GuildName(guildId)
        welcomeIds[#welcomeIds + 1] = guildId
    end
    local editing = self:GuildId()
    local function W() return sv.welcomes[editing] end
    local function SetW(key, v)
        local w = sv.welcomes[editing]
        if not w then
            w = { on = false, text = WELCOME_TEXT, subject = MAIL_SUBJECT, body = MAIL_BODY }
            sv.welcomes[editing] = w
        end
        w[key] = v
    end
    local function NotOn() local w = W(); return not (w and w.on) end
    local controls = {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_HERE_STARTS_TURNED_OFF_CHAT) },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_AUTO_RECRUIT) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_AUTO_RECRUIT_ZONE_ADS),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_ADDS_ZONE_COOLDOWNS_AND_THE_ZONE),
          getFunc = function() return sv.enabled end, setFunc = function(v) sv.enabled = v; if not v then self:StopTour() end; refresh() end, default = d.enabled },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_RECRUIT_FOR), choices = names, choicesValues = ids,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_YOUR_ZONE_AD_WHISPER),
          getFunc = function() return sv.guildId end, setFunc = function(v) sv.guildId = v; refresh() end, default = d.guildId },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_SAVE_UP_TO_FIVE_ZONE_ADS) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_1), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_1_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 1) end, setFunc = function(v) self:SetSavedAd(self:GuildId(), 1, v); refresh() end, default = "" },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_2), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_2_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 2) end, setFunc = function(v) self:SetSavedAd(self:GuildId(), 2, v); refresh() end, default = "" },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_3), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_3_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 3) end, setFunc = function(v) self:SetSavedAd(self:GuildId(), 3, v); refresh() end, default = "" },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_4), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_4_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 4) end, setFunc = function(v) self:SetSavedAd(self:GuildId(), 4, v); refresh() end, default = "" },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_5), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_5_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 5) end, setFunc = function(v) self:SetSavedAd(self:GuildId(), 5, v); refresh() end, default = "" },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_AD_IN_USE), choices = { GetString(SI_FURYSGUILDTOOLSET_AD_1), GetString(SI_FURYSGUILDTOOLSET_AD_2_2), GetString(SI_FURYSGUILDTOOLSET_AD_3), GetString(SI_FURYSGUILDTOOLSET_AD_4), GetString(SI_FURYSGUILDTOOLSET_AD_5) }, choicesValues = { 1, 2, 3, 4, 5 },
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_SAVED_AD_THAT_GOES_IN),
          getFunc = function() return self:AdInUse() end, setFunc = function(v) self:UseAd(v, true) end, default = 1 },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_SWITCH_ADS_BY_THEMSELVES), choices = { GetString(SI_FURYSGUILDTOOLSET_OFF_ALWAYS_THE_AD_IN_USE), GetString(SI_FURYSGUILDTOOLSET_NEXT_AD_AFTER_EVERY_POST), GetString(SI_FURYSGUILDTOOLSET_NEXT_AD_EACH_TIME_YOU_START) },
          choicesValues = { "off", "post", "tour" },
          tooltip = GetString(SI_FURYSGUILDTOOLSET_ROTATES_THROUGH_YOUR_SAVED_ADS_SO),
          getFunc = LibFury.SvGet(sv, "adRotate"), setFunc = LibFury.SvSet(sv, "adRotate"), default = d.adRotate },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_COOLDOWN_MINUTES), min = 5, max = 240, step = 5,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_AFTER_YOU_POST_THE_AD_IN),
          getFunc = function() return sv.cooldownMinutes end, setFunc = function(v) sv.cooldownMinutes = v; refresh() end, default = d.cooldownMinutes },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TRAVEL_THROUGH_FRIENDS_TOO), tooltip = GetString(SI_FURYSGUILDTOOLSET_BESIDES_GUILDMATES_THE_TOUR_CAN_TRAVEL),
          getFunc = LibFury.SvGet(sv, "useFriends"), setFunc = LibFury.SvSet(sv, "useFriends"), default = d.useFriends },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_STATUS_BAR), choices = { GetString(SI_FURYSGUILDTOOLSET_OFF_3), GetString(SI_FURYSGUILDTOOLSET_WHILE_THE_ZONE_TOUR_RUNS), GetString(SI_LIBFURY_W_ALWAYS) }, choicesValues = { "off", "tour", "always" },
          tooltip = GetString(SI_FURYSGUILDTOOLSET_A_SMALL_BAR_ON_SCREEN_WITH),
          getFunc = function() return sv.statusBar end, setFunc = function(v) sv.statusBar = v; self:RefreshBar() end, default = d.statusBar },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_RESET_BAR_POSITION), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_MOVES_THE_STATUS_BAR_BACK_TO),
          func = function() self:ResetBarPosition() end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TRAVEL_TO_MY_HOUSES_WHEN_NOBODY), tooltip = GetString(SI_FURYSGUILDTOOLSET_IF_NO_GUILDMATE_OR_FRIEND_IS),
          getFunc = LibFury.SvGet(sv, "useHouses"), setFunc = LibFury.SvSet(sv, "useHouses"), default = d.useHouses },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_RECRUIT_SCOREBOARD) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_THE_RECRUIT_SCOREBOARD),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_COUNTS_YOUR_AD_POSTS_AND_WHICH),
          getFunc = function() return sv.score end, setFunc = function(v) sv.score = v; if not v and self.view == "score" then self.view = "zones" end; refresh() end, default = d.score },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_A_JOIN_COUNTS_FOR_AN_AD), min = 5, max = 120, step = 5,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_AFTER_AN_AD_POST),
          getFunc = LibFury.SvGet(sv, "scoreMinutes"), setFunc = LibFury.SvSet(sv, "scoreMinutes"), default = d.scoreMinutes,
          disabled = function() return not sv.score end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD_COVERS_THE_LAST_DAYS), min = 1, max = 90, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_SCOREBOARD_ADDS_UP_THIS_MANY),
          getFunc = function() return sv.scoreDays end, setFunc = function(v) sv.scoreDays = v; refresh() end, default = d.scoreDays,
          disabled = function() return not sv.score end },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_INVITES_2) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_INVITE_FROM_PLAYER_NAMES_IN_CHAT),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_PLAYER_S_NAME),
          getFunc = function() return sv.playerMenu end, setFunc = function(v) sv.playerMenu = v; refresh() end, default = d.playerMenu },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WHISPER_LEADS),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_SOMEONE_WHO_ISN_T_IN),
          getFunc = function() return sv.leads end, setFunc = function(v) sv.leads = v; refresh() end, default = d.leads },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_INVITE_AUTOMATICALLY),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_A_KEYWORD_WHISPER_SENDS_THE_GUILD),
          getFunc = LibFury.SvGet(sv, "leadsAutoInvite"), setFunc = LibFury.SvSet(sv, "leadsAutoInvite"), default = d.leadsAutoInvite,
          disabled = function() return not sv.leads end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_LEAD_KEYWORDS),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SEPARATED_BY_COMMAS_WHOLE_WORDS_ONLY),
          getFunc = LibFury.SvGet(sv, "keywords"), setFunc = LibFury.SvSet(sv, "keywords"), default = d.keywords },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_NEW_MEMBERS) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_JOIN_NOTICES),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_A_CHAT_LINE_WHEN_SOMEONE_JOINS),
          getFunc = function() return sv.joinNotice end, setFunc = function(v) sv.joinNotice = v; refresh() end, default = d.joinNotice },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_WARN_WHEN_OPEN_SLOTS_ARE_AT), min = 0, max = 50, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_JOIN_NOTICE_SAYS_THE_GUILD),
          getFunc = LibFury.SvGet(sv, "nearlyFull"), setFunc = LibFury.SvSet(sv, "nearlyFull"), default = d.nearlyFull },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_SAY_WHEN_THE_GUILD_HAS_NO), tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_JOIN_NOTICE_ALSO_SAYS_WHEN),
          getFunc = LibFury.SvGet(sv, "traderWarning"), setFunc = LibFury.SvSet(sv, "traderWarning"), default = d.traderWarning },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME), choices = { GetString(SI_FURYSGUILDTOOLSET_PEOPLE_I_INVITED_OR_ACCEPTED), GetString(SI_FURYSGUILDTOOLSET_EVERYONE_WHO_JOINS) }, choicesValues = { "mine", "all" },
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WHO_GETS_THE_WELCOME_MESSAGE_AND),
          getFunc = LibFury.SvGet(sv, "welcomeWho"), setFunc = LibFury.SvSet(sv, "welcomeWho"), default = d.welcomeWho },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MESSAGE_IN_GUILD_CHAT), requiresReload = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_NEW_MEMBER_JOINS_WHILE),
          getFunc = function() return sv.welcomeChat end, setFunc = function(v) sv.welcomeChat = v; refresh() end, default = d.welcomeChat },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_EACH_GUILD_HAS_ITS_OWN_WELCOME) },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_SETTINGS_FOR), choices = welcomeNames, choicesValues = welcomeIds,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_PICK_A_GUILD_TO_SEE_AND),
          getFunc = function() return editing end, setFunc = function(v) editing = v end, default = self:GuildId() },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_NEW_MEMBERS_IN_THIS_GUILD),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_TURNS_THE_WELCOME_MESSAGE_AND_WELCOME),
          getFunc = function() local w = W(); return w and w.on or false end, setFunc = function(v) SetW("on", v) end, default = false },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MESSAGE), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY),
          getFunc = function() local w = W(); return w and w.text or WELCOME_TEXT end, setFunc = function(v) SetW("text", v) end, default = WELCOME_TEXT,
          disabled = NotOn },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_COOLDOWN_MINUTES), min = 0, max = 60, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_AFTER_A_WELCOME_THE_NEXT_ONE),
          getFunc = LibFury.SvGet(sv, "welcomeCooldownMinutes"), setFunc = LibFury.SvSet(sv, "welcomeCooldownMinutes"), default = d.welcomeCooldownMinutes },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_2), requiresReload = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_NEW_MEMBER_JOINS_WHILE_2),
          getFunc = function() return sv.welcomeMail end, setFunc = function(v) sv.welcomeMail = v; refresh() end, default = d.welcomeMail },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_NEW_MEMBERS_WHO_JOIN_WHILE),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_NORMALLY_ONLY_MEMBERS_WHO_JOINED_WHILE),
          getFunc = LibFury.SvGet(sv, "welcomeMailOnline"), setFunc = LibFury.SvSet(sv, "welcomeMailOnline"), default = d.welcomeMailOnline,
          disabled = function() return not sv.welcomeMail end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_SEND_THE_WELCOME_MAIL_AUTOMATICALLY),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SENDS_THE_WELCOME_MAIL_IN_THE),
          getFunc = LibFury.SvGet(sv, "welcomeMailAuto"), setFunc = LibFury.SvSet(sv, "welcomeMailAuto"), default = d.welcomeMailAuto,
          disabled = function() return not sv.welcomeMail end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_SUBJECT), tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY_2),
          getFunc = function() local w = W(); return w and w.subject or MAIL_SUBJECT end, setFunc = function(v) SetW("subject", v) end, default = MAIL_SUBJECT,
          disabled = NotOn },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_TEXT), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY_3),
          getFunc = function() local w = W(); return w and w.body or MAIL_BODY end, setFunc = function(v) SetW("body", v) end, default = MAIL_BODY,
          disabled = NotOn },
    }
    self:AppSettings(controls)   -- 2026.12.11.01: Applications log box
    -- 1.10.0: on a page of its own, "Fury's Guild Toolset - Recruiting"; the main page points to it.
    self.panel = GT.Settings:AddPage("Recruit", GetString(SI_FURYSGUILDTOOLSET_RECRUITING), controls, true)
    GT.Settings:AddPointer(options, GetString(SI_FURYSGUILDTOOLSET_RECRUITING), GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_THE_ZONE_TOUR_WELCOMES),
        function() self:OpenSettings() end, function() return self.sv.enabled end)
end

function Recruit:OpenSettings()
    LibAddonMenu2:OpenToPanel(self.panel)
end

-- Keybinds
function Recruit.KeyAd() Recruit:PasteAd() end
function Recruit.KeyTour() Recruit:ToggleTour() end
function Recruit.KeyNextAd() Recruit:SwitchAd() end
function Recruit.KeyNext() if Recruit.sv.enabled then Recruit:TravelNext() else U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_ARE_TURNED_OFF_TURN)) end end
GT.Recruit = Recruit
Recruit.Link = Link     -- 2026.12.11.01: for Modules/Applications.lua
Recruit.Short = Short
