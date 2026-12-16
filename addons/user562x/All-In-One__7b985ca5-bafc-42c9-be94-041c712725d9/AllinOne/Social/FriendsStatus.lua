local ME = AllinOne
local FS = {}
ME.FriendsStatus = FS
FS.featureName = "Friends' Status"

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON   = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_contacts.dds"
local UPDATE_NAME    = "AllinOne_FriendsStatus"
local CHECK_INTERVAL = 3000

local CHAT_FEATURE           = "Friends"
local ONLINE_TEXT            = "<<1>> is |c33DD33online|r."
local ONLINE_CHARACTER_TEXT  = "<<1>> (<<2>>) is |c33DD33online|r."
local OFFLINE_TEXT           = "<<1>> is |cFF4444offline|r."
local OFFLINE_CHARACTER_TEXT = "<<1>> (<<2>>) is |cFF4444offline|r."
local SWITCH_TEXT            = "<<1>> switched to <<2>>."
local ARRIVAL_TEXT           = "<<1>> arrived in your zone."
local ARRIVAL_CHARACTER_TEXT = "<<1>> (<<2>>) arrived in your zone."
local ONLINE_ZONE_TEXT       = "<<1>> is |c33DD33online|r in your zone."
local ONLINE_ZONE_CHARACTER_TEXT = "<<1>> (<<2>>) is |c33DD33online|r in your zone."
local IN_ZONE_TEXT           = "<<1>> is in your zone."
local IN_ZONE_CHARACTER_TEXT = "<<1>> (<<2>>) is in your zone."
local SWITCH_ZONE_TEXT       = "<<1>> switched to <<2>>, in your zone."
local HERE_TEXT              = "In your zone: <<1>>."

local SAMPLE_NAME      = "user562"
local SAMPLE_CHARACTER = "The Rōck"

local FAVORITE_ICON = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
local FAVORITE_TEXT = "Favorite"
local UNFAVORITE_TEXT = "Unfavorite"
local SHOW_ALL = "All"
local SHOW_FAVORITES = "Favorites"

local GUILD_EVENTS = {
    EVENT_GUILD_MEMBER_PLAYER_STATUS_CHANGED,
    EVENT_GUILD_MEMBER_CHARACTER_UPDATED,
}

local FRIEND_EVENTS = {
    EVENT_FRIEND_PLAYER_STATUS_CHANGED,
    EVENT_FRIEND_CHARACTER_UPDATED,
    EVENT_FRIEND_CHARACTER_ZONE_CHANGED,
    EVENT_FRIEND_ADDED,
    EVENT_FRIEND_REMOVED,
    EVENT_SOCIAL_DATA_LOADED,
}

FS.defaults = {
    friendsStatusEnabled   = false,
    friendsStatusShow      = SHOW_ALL,
    friendsStatusOnline    = true,
    friendsStatusOffline   = true,
    friendsStatusCharacter = true,
    friendsStatusArrival   = false,
}

local scope = ME:NewScope("friendsCharSettings")
scope:AddDefaults(FS.defaults, "friends")

FS.showChoices = {
    { name = "All Friends", value = SHOW_ALL       },
    { name = "Favorites",   value = SHOW_FAVORITES },
}

local gameFormatter = nil
local people        = {}
local watching      = false
local checkId       = 0
local hookedLists   = {}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return scope:Settings()
end

local function IsEnabled()
    local sv = SV()
    return sv ~= nil and sv.friendsStatusEnabled == true
end

local function ShowFavorites()
    return SV().friendsStatusShow == SHOW_FAVORITES
end

local function FriendFavorites()
    local sv = ME.savedVariables
    if type(sv.friendsFavorites) ~= "table" then sv.friendsFavorites = {} end
    return sv.friendsFavorites
end

local function GuildFavorites(guildId)
    local sv = ME.savedVariables
    if type(sv.guildFavorites) ~= "table" then sv.guildFavorites = {} end
    if guildId == nil then return sv.guildFavorites end
    local key = tostring(guildId)
    if type(sv.guildFavorites[key]) ~= "table" then sv.guildFavorites[key] = {} end
    return sv.guildFavorites[key]
end

local function IsFavorite(displayName, guildId)
    if type(displayName) ~= "string" or displayName == "" then return false end
    if guildId then
        local all = GuildFavorites()
        local favorites = all[tostring(guildId)]
        return type(favorites) == "table" and favorites[displayName] == true
    end
    return FriendFavorites()[displayName] == true
end

local function SetFavorite(displayName, guildId, value)
    local favorites = guildId and GuildFavorites(guildId) or FriendFavorites()
    favorites[displayName] = value and true or nil
    if guildId and next(favorites) == nil then GuildFavorites()[tostring(guildId)] = nil end
end

local function RawCharacter(friendIndex)
    if not GetFriendCharacterInfo then return "" end
    local hasCharacter, characterName, zoneName, _, alliance, _, _, zoneId = GetFriendCharacterInfo(friendIndex)
    if not hasCharacter or type(characterName) ~= "string" then return "" end
    return characterName, alliance, zoneId, zoneName
end

local function ZoneKey(zoneId, zoneName)
    if type(zoneId) == "number" and zoneId > 0 then return zoneId end
    if type(zoneName) == "string" and zoneName ~= "" then return zo_strformat("<<1>>", zoneName) end
    return nil
end

local function IsMyZone(zoneKey)
    if zoneKey == nil then return false end
    if type(zoneKey) == "number" then
        return zoneKey == GetZoneId(GetUnitZoneIndex("player"))
    end
    return zoneKey == zo_strformat("<<1>>", GetUnitZone("player"))
end

local function AllianceText(text, alliance)
    if not alliance or alliance == ALLIANCE_NONE or not GetAllianceColor then return text end
    local color = GetAllianceColor(alliance)
    if not color then return text end
    return "|c" .. color:ToHex() .. text .. "|r"
end

local function NameText(displayName, alliance)
    local decorated = displayName
    if IsDecoratedDisplayName and not IsDecoratedDisplayName(displayName) then
        decorated = DecorateDisplayName(displayName)
    end
    local shown = ZO_FormatUserFacingDisplayName and ZO_FormatUserFacingDisplayName(decorated) or decorated
    return "[" .. AllianceText(shown, alliance) .. "]"
end

local function GuildTag(guildId)
    local name = GetGuildName(guildId)
    if not GetGuildAlliance then return name end
    return AllianceText(name, GetGuildAlliance(guildId))
end

local function SetCharacter(entry, raw)
    if entry.raw == raw then return end
    entry.raw = raw
    entry.character = raw ~= "" and zo_strformat("<<1>>", raw) or ""
end

local function StatusIcon(online)
    local status = online and PLAYER_STATUS_ONLINE or PLAYER_STATUS_OFFLINE
    local texture
    if IsInGamepadPreferredMode() and ZO_GetGamepadPlayerStatusIcon then
        texture = ZO_GetGamepadPlayerStatusIcon(status)
    elseif ZO_GetPlayerStatusIcon then
        texture = ZO_GetPlayerStatusIcon(status)
    end
    return ME:Icon(texture)
end

local function Line(text, online, tag)
    local icon = online ~= nil and StatusIcon(online) or ""
    return ME:ChatPrefix(tag or CHAT_FEATURE) .. icon .. text
end

local function LatestChatEntry()
    local entries = CHAT_MENU_GAMEPAD and CHAT_MENU_GAMEPAD.messageEntries
    if type(entries) ~= "table" then return nil end
    return entries[#entries]
end

local function Print(text, displayName)
    local before = LatestChatEntry()
    ME:Chat(text)
    if not displayName or displayName == "" then return end
    local entry = LatestChatEntry()
    if entry and entry ~= before and type(entry.data) == "table" and not entry.data.fromDisplayName then
        if IsDecoratedDisplayName and not IsDecoratedDisplayName(displayName) then
            displayName = DecorateDisplayName(displayName)
        end
        entry.data.fromDisplayName = displayName
    end
end

--------------------------------------------------
-- Messages
--------------------------------------------------
local function PrintInZone(displayName, characterName, tag, alliance)
    local sv = SV()
    local name = NameText(displayName, alliance)
    local showCharacter = sv.friendsStatusCharacter and characterName ~= ""
    local character = showCharacter and AllianceText(characterName, alliance) or nil
    if sv.friendsStatusOnline then
        if showCharacter then
            Print(Line(zo_strformat(ONLINE_ZONE_CHARACTER_TEXT, name, character), true, tag), displayName)
        else
            Print(Line(zo_strformat(ONLINE_ZONE_TEXT, name), true, tag), displayName)
        end
    elseif showCharacter then
        Print(Line(zo_strformat(IN_ZONE_CHARACTER_TEXT, name, character), nil, tag), displayName)
    else
        Print(Line(zo_strformat(IN_ZONE_TEXT, name), nil, tag), displayName)
    end
end

local function PrintStatus(displayName, characterName, online, tag, alliance)
    local sv = SV()
    if online and not sv.friendsStatusOnline then return end
    if not online and not sv.friendsStatusOffline then return end

    local name = NameText(displayName, alliance)
    if sv.friendsStatusCharacter and characterName ~= "" then
        local character = AllianceText(characterName, alliance)
        Print(Line(zo_strformat(online and ONLINE_CHARACTER_TEXT or OFFLINE_CHARACTER_TEXT, name, character), online, tag), displayName)
    else
        Print(Line(zo_strformat(online and ONLINE_TEXT or OFFLINE_TEXT, name), online, tag), displayName)
    end
end

local function PrintSwitch(displayName, characterName, tag, alliance, inZone)
    local sv = SV()
    local name = NameText(displayName, alliance)
    if not sv.friendsStatusCharacter then
        if inZone then Print(Line(zo_strformat(IN_ZONE_TEXT, name), nil, tag), displayName) end
        return
    end
    Print(Line(zo_strformat(inZone and SWITCH_ZONE_TEXT or SWITCH_TEXT, name, AllianceText(characterName, alliance)), nil, tag), displayName)
end

local function PrintArrival(displayName, characterName, tag, alliance)
    local sv = SV()
    if not sv.friendsStatusArrival then return end
    local name = NameText(displayName, alliance)
    if sv.friendsStatusCharacter and characterName ~= "" then
        Print(Line(zo_strformat(ARRIVAL_CHARACTER_TEXT, name, AllianceText(characterName, alliance)), nil, tag), displayName)
    else
        Print(Line(zo_strformat(ARRIVAL_TEXT, name), nil, tag), displayName)
    end
end

local function TrackZone(displayName, entry, state, silent)
    local zone = state.online and state.zone or nil
    local before = entry.zone
    entry.zone = zone
    if silent or not state.report or not state.online then return end
    if before == nil or zone == nil or before == zone then return end
    if IsMyZone(zone) then PrintArrival(displayName, entry.character, entry.tag, entry.alliance) end
end

local function Track(displayName, state, silent)
    local online, raw, report, tag, alliance = state.online, state.raw, state.report, state.tag, state.alliance
    local entry = people[displayName]
    if not entry then
        entry = { online = online, raw = nil, character = "", tag = tag, alliance = alliance, zone = online and state.zone or nil }
        SetCharacter(entry, raw)
        people[displayName] = entry
    elseif entry.online ~= online then
        if online then
            entry.tag = tag
            SetCharacter(entry, raw)
            if alliance then entry.alliance = alliance end
            if report and not silent then
                if SV().friendsStatusArrival and IsMyZone(state.zone) then
                    PrintInZone(displayName, entry.character, entry.tag, entry.alliance)
                else
                    PrintStatus(displayName, entry.character, true, entry.tag, entry.alliance)
                end
            end
        else
            if report and not silent then PrintStatus(displayName, entry.character, false, entry.tag, entry.alliance) end
            SetCharacter(entry, "")
        end
        entry.online = online
        entry.zone = online and state.zone or nil
        entry.report = report
        entry.seen = checkId
        return
    elseif online and raw ~= "" and raw ~= entry.raw then
        local hadCharacter = entry.character ~= ""
        local inZone = SV().friendsStatusArrival and IsMyZone(state.zone) and not IsMyZone(entry.zone)
        SetCharacter(entry, raw)
        if alliance then entry.alliance = alliance end
        if hadCharacter and report and not silent then PrintSwitch(displayName, entry.character, entry.tag, entry.alliance, inZone) end
        entry.zone = state.zone
    elseif online and alliance and not entry.alliance then
        entry.alliance = alliance
    end
    if online then TrackZone(displayName, entry, state, silent) end
    entry.report = report
    entry.seen = checkId
end

--------------------------------------------------
-- Friends List
--------------------------------------------------
local states    = {}
local statePool = {}

local function NewState(displayName)
    local state = statePool[displayName]
    if not state then
        state = {}
        statePool[displayName] = state
    end
    state.online, state.raw, state.alliance, state.zone, state.report, state.tag = false, "", nil, nil, false, nil
    states[displayName] = state
    return state
end

local function ReadFriends(states)
    if not (GetNumFriends and GetFriendInfo) then return end
    local showFavorites = ShowFavorites()
    for friendIndex = 1, GetNumFriends() do
        local displayName, _, status = GetFriendInfo(friendIndex)
        if type(displayName) == "string" and displayName ~= "" then
            local online = status ~= nil and status ~= PLAYER_STATUS_OFFLINE
            local raw, alliance, zoneId, zoneName = "", nil, nil, nil
            if online then raw, alliance, zoneId, zoneName = RawCharacter(friendIndex) end
            local state = NewState(displayName)
            state.online   = online
            state.raw      = raw or ""
            state.alliance = alliance
            state.zone     = ZoneKey(zoneId, zoneName)
            state.report   = not showFavorites or IsFavorite(displayName)
        end
    end
end

function FS:Check(silent)
    checkId = checkId + 1
    for displayName in pairs(states) do states[displayName] = nil end
    ReadFriends(states)
    self:ReadGuilds(states)

    for displayName, state in pairs(states) do
        Track(displayName, state, silent)
    end

    for displayName, entry in pairs(people) do
        if entry.seen ~= checkId then people[displayName] = nil end
    end

    for displayName in pairs(statePool) do
        if not states[displayName] then statePool[displayName] = nil end
    end
end

local function RawMemberCharacter(guildId, memberIndex)
    if not GetGuildMemberCharacterInfo then return "" end
    local hasCharacter, characterName, zoneName, _, alliance, _, _, zoneId = GetGuildMemberCharacterInfo(guildId, memberIndex)
    if not hasCharacter or type(characterName) ~= "string" then return "" end
    return characterName, alliance, zoneId, zoneName
end

function FS:ReadGuilds(states)
    if not (GetNumGuilds and GetGuildId and GetGuildMemberIndexFromDisplayName and GetGuildMemberInfo) then return end
    local all = GuildFavorites()
    for guildIndex = 1, GetNumGuilds() do
        local guildId = GetGuildId(guildIndex)
        local favorites = guildId and all[tostring(guildId)]
        if type(favorites) == "table" then
            local tag = GuildTag(guildId)
            for displayName in pairs(favorites) do
                local memberIndex = GetGuildMemberIndexFromDisplayName(guildId, displayName)
                if memberIndex then
                    local _, _, _, status = GetGuildMemberInfo(guildId, memberIndex)
                    local online = status ~= nil and status ~= PLAYER_STATUS_OFFLINE
                    local raw, alliance, zoneId, zoneName = "", nil, nil, nil
                    if online then raw, alliance, zoneId, zoneName = RawMemberCharacter(guildId, memberIndex) end
                    raw = raw or ""
                    local zone = ZoneKey(zoneId, zoneName)
                    local state = states[displayName]
                    if not state then
                        state = NewState(displayName)
                        state.online, state.raw, state.alliance, state.zone, state.report, state.tag = online, raw, alliance, zone, true, tag
                    else
                        state.report = true
                        if not online then
                            state.online = false
                            state.raw = ""
                            state.zone = nil
                        elseif state.online then
                            if state.raw == "" then state.raw = raw end
                            state.alliance = state.alliance or alliance
                            if state.zone == nil then state.zone = zone end
                        end
                    end
                end
            end
        end
    end
end

local function OnFriendEvent()
    FS:Check()
end

local function OnGuildEvent(_, guildId, displayName)
    if type(displayName) == "string" and not people[displayName] and not IsFavorite(displayName, guildId) then return end
    FS:Check()
end

function FS:Refresh()
    if IsEnabled() then
        if watching then return end
        watching = true
        people = {}
        for i = 1, #FRIEND_EVENTS do
            if FRIEND_EVENTS[i] then
                EVENT_MANAGER:RegisterForEvent(UPDATE_NAME .. i, FRIEND_EVENTS[i], OnFriendEvent)
            end
        end
        for i = 1, #GUILD_EVENTS do
            if GUILD_EVENTS[i] then
                EVENT_MANAGER:RegisterForEvent(UPDATE_NAME .. "Guild" .. i, GUILD_EVENTS[i], OnGuildEvent)
            end
        end
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, CHECK_INTERVAL, OnFriendEvent)
        self:Check(true)
    elseif watching then
        watching = false
        people = {}
        states = {}
        statePool = {}
        for i = 1, #FRIEND_EVENTS do
            if FRIEND_EVENTS[i] then
                EVENT_MANAGER:UnregisterForEvent(UPDATE_NAME .. i, FRIEND_EVENTS[i])
            end
        end
        for i = 1, #GUILD_EVENTS do
            if GUILD_EVENTS[i] then
                EVENT_MANAGER:UnregisterForEvent(UPDATE_NAME .. "Guild" .. i, GUILD_EVENTS[i])
            end
        end
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    end
end

--------------------------------------------------
-- Game Message
--------------------------------------------------
local function RouteStatus(...)
    if IsEnabled() then return nil end
    if gameFormatter then
        return gameFormatter(...)
    end
end

function FS:Hook()
    if self.hooked then return end
    if not (CHAT_ROUTER and CHAT_ROUTER.RegisterMessageFormatter and CHAT_ROUTER.GetRegisteredMessageFormatters) then
        return
    end
    local formatters = CHAT_ROUTER:GetRegisteredMessageFormatters()
    if type(formatters) ~= "table" then return end
    gameFormatter = formatters[EVENT_FRIEND_PLAYER_STATUS_CHANGED]
    CHAT_ROUTER:RegisterMessageFormatter(EVENT_FRIEND_PLAYER_STATUS_CHANGED, RouteStatus)
    self.hooked = true
end

--------------------------------------------------
-- Favorites
--------------------------------------------------
local function RosterGuildId()
    if GUILD_ROSTER_MANAGER and GUILD_ROSTER_MANAGER.GetGuildId then
        return GUILD_ROSTER_MANAGER:GetGuildId()
    end
    return nil
end

local function SelectedName(list)
    local data
    if list.list and ZO_ScrollList_GetSelectedData then
        data = ZO_ScrollList_GetSelectedData(list.list)
    end
    if not data and type(list.GetSelectedData) == "function" then
        data = list:GetSelectedData()
    end
    if type(data) == "table" and type(data.displayName) == "string" and data.displayName ~= "" then
        return data.displayName
    end
    return nil
end

local function DecorateRow(control, data, guildId)
    if not IsEnabled() or type(data) ~= "table" or not control.GetNamedChild then return end
    if not IsFavorite(data.displayName, guildId) then return end
    local label = control:GetNamedChild("DisplayName")
    if not label then return end
    label:SetText(zo_iconFormat(FAVORITE_ICON, "100%", "100%") .. " " .. ZO_FormatUserFacingDisplayName(data.displayName))
end

local function ToggleSelected(list, isGuild)
    local displayName = SelectedName(list)
    if not displayName then return end
    local guildId = isGuild and RosterGuildId() or nil
    if isGuild and not guildId then return end
    SetFavorite(displayName, guildId, not IsFavorite(displayName, guildId))
    if list.list and ZO_ScrollList_RefreshVisible then ZO_ScrollList_RefreshVisible(list.list) end
    if type(list.UpdateKeybinds) == "function" then list:UpdateKeybinds() end
    if watching then FS:Check(true) end
end

local function HookList(list, isGuild)
    if not list or hookedLists[list] then return end
    local area = list.panelFocalArea
    if not (area and type(area.AppendKeybind) == "function" and type(list.SetupRow) == "function") then return end
    hookedLists[list] = true

    local setupRow = list.SetupRow
    list.SetupRow = function(self, control, data, ...)
        setupRow(self, control, data, ...)
        pcall(DecorateRow, control, data, isGuild and RosterGuildId() or nil)
    end

    area:AppendKeybind({
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        keybind   = "UI_SHORTCUT_LEFT_STICK",
        order     = 3000,
        name      = function()
            local displayName = SelectedName(list)
            if displayName and IsFavorite(displayName, isGuild and RosterGuildId() or nil) then
                return UNFAVORITE_TEXT
            end
            return FAVORITE_TEXT
        end,
        visible   = function()
            return IsEnabled() and SelectedName(list) ~= nil
        end,
        callback  = function()
            ToggleSelected(list, isGuild)
        end,
    })
end

function FS:HookLists()
    HookList(rawget(_G, "ZO_FRIENDS_LIST_GAMEPAD"), false)
    HookList(rawget(_G, "GUILD_ROSTER_GAMEPAD"), true)
end

--------------------------------------------------
-- Cleanup
--------------------------------------------------
local function JoinedGuilds()
    local joined = {}
    if not (GetNumGuilds and GetGuildId) then return joined end
    for guildIndex = 1, GetNumGuilds() do
        local guildId = GetGuildId(guildIndex)
        if guildId then joined[tostring(guildId)] = guildId end
    end
    return joined
end

function FS:PruneGuilds(force)
    if not GetNumGuilds then return end
    if not force and GetNumGuilds() == 0 then return end
    local all = GuildFavorites()
    local joined = JoinedGuilds()
    for key, favorites in pairs(all) do
        local guildId = joined[key]
        if not guildId or type(favorites) ~= "table" then
            all[key] = nil
        elseif GetNumGuildMembers and GetNumGuildMembers(guildId) > 0 and GetGuildMemberIndexFromDisplayName then
            for displayName in pairs(favorites) do
                if not GetGuildMemberIndexFromDisplayName(guildId, displayName) then
                    favorites[displayName] = nil
                end
            end
            if next(favorites) == nil then all[key] = nil end
        end
    end
end

function FS:PruneFriends()
    if not (GetNumFriends and GetFriendInfo) or GetNumFriends() == 0 then return end
    local current = {}
    for friendIndex = 1, GetNumFriends() do
        local displayName = GetFriendInfo(friendIndex)
        if type(displayName) == "string" then current[displayName] = true end
    end
    local favorites = FriendFavorites()
    for displayName in pairs(favorites) do
        if not current[displayName] then favorites[displayName] = nil end
    end
end

local function OnLeftGuild()
    zo_callLater(function() FS:PruneGuilds(true) end, 500)
end

local function OnMemberRemoved(_, guildId, displayName)
    if guildId and displayName then SetFavorite(displayName, guildId, false) end
end

local function OnFriendRemoved(_, displayName)
    if displayName then FriendFavorites()[displayName] = nil end
end

function FS:RegisterCleanup()
    if self.cleanupRegistered then return end
    self.cleanupRegistered = true
    local name = UPDATE_NAME .. "Cleanup"
    if EVENT_GUILD_SELF_LEFT_GUILD then
        EVENT_MANAGER:RegisterForEvent(name .. "Left", EVENT_GUILD_SELF_LEFT_GUILD, OnLeftGuild)
    end
    if EVENT_GUILD_MEMBER_REMOVED then
        EVENT_MANAGER:RegisterForEvent(name .. "Member", EVENT_GUILD_MEMBER_REMOVED, OnMemberRemoved)
    end
    if EVENT_FRIEND_REMOVED then
        EVENT_MANAGER:RegisterForEvent(name .. "Friend", EVENT_FRIEND_REMOVED, OnFriendRemoved)
    end
    if EVENT_GUILD_DATA_LOADED then
        EVENT_MANAGER:RegisterForEvent(name .. "Guilds", EVENT_GUILD_DATA_LOADED, function() FS:PruneGuilds(true) end)
    end
    if EVENT_SOCIAL_DATA_LOADED then
        EVENT_MANAGER:RegisterForEvent(name .. "Social", EVENT_SOCIAL_DATA_LOADED, function() FS:PruneFriends() end)
    end
end

--------------------------------------------------
-- Samples
--------------------------------------------------
local function SystemColor()
    if GetChatCategoryColor and CHAT_CATEGORY_SYSTEM then
        local r, g, b = GetChatCategoryColor(CHAT_CATEGORY_SYSTEM)
        if r and g and b then return r, g, b end
    end
    return 1, 1, 1
end

local function SampleText(online)
    local alliance = GetUnitAlliance and GetUnitAlliance("player")
    local name = NameText(SAMPLE_NAME, alliance)
    if SV().friendsStatusCharacter then
        local character = AllianceText(SAMPLE_CHARACTER, alliance)
        return Line(zo_strformat(online and ONLINE_CHARACTER_TEXT or OFFLINE_CHARACTER_TEXT, name, character), online)
    end
    return Line(zo_strformat(online and ONLINE_TEXT or OFFLINE_TEXT, name), online)
end

local function Sample(online)
    local r, g, b = SystemColor()
    return SampleText(online), nil, r, g, b
end

local function ArrivalSample()
    local alliance = GetUnitAlliance and GetUnitAlliance("player")
    local name = NameText(SAMPLE_NAME, alliance)
    local text
    if SV().friendsStatusCharacter then
        text = zo_strformat(ARRIVAL_CHARACTER_TEXT, name, AllianceText(SAMPLE_CHARACTER, alliance))
    else
        text = zo_strformat(ARRIVAL_TEXT, name)
    end
    local r, g, b = SystemColor()
    return Line(text, nil), nil, r, g, b
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function FS:GetOptions()
    local defaults = self.defaults

    local function IsOff() return not IsEnabled() end

    return {
        {
            type    = "submenu",
            name    = "Friends' Status",
            icon    = SUBMENU_ICON,
            tooltip = function()
                return "Tells you in chat when these people log on or off:\n"
                    .. ME:Bullets({ "Your friends", ME:GameIcon("favorite") .. "People you've favorited in your guilds" })
                    .. "\n\n" .. ME:SavedTip(scope, "friends")
            end,
            options = {
                ME:CharacterOption(scope, "friends", function() FS:Refresh() end),
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = defaults.friendsStatusEnabled,
                    tooltip = "Shows a chat message when a friend or guild favorite logs on, logs off or arrives in your zone.\n\n"
                       .. "Highlight one in text chat and press " .. ME:ActionButton("UI_SHORTCUT_PRIMARY", "A") .. " Select to see that player's options.\n\n"
                       .. ME:DefaultTip("No"),
                    getFunc = function() return SV().friendsStatusEnabled end,
                    setFunc = function(val)
                        SV().friendsStatusEnabled = val
                        FS:Refresh()
                    end,
                },
                {
                    type     = "dropdown",
                    name     = "Show",
                    choices  = FS.showChoices,
                    default  = defaults.friendsStatusShow,
                    tooltip  = function()
                        return "Who you get messages about:\n" .. ME:Bullets({
                                "All Friends: all your friends, plus your guild favorites",
                                "Favorites: only people you've favorited",
                            }) .. "\n\nTo favorite someone, highlight them in your Friends list or a Guild Roster and press "
                            .. ME:ActionButton("UI_SHORTCUT_LEFT_STICK", "LS") .. ". Favorites get a " .. ME:GameIcon("favorite") .. "star.\n\n"
                            .. ME:DefaultTip("All Friends")
                    end,
                    disabled = IsOff,
                    getFunc  = function() return SV().friendsStatusShow end,
                    setFunc  = function(val)
                        SV().friendsStatusShow = val
                        if watching then FS:Check(true) end
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Show Online",
                    preset   = "YES_NO",
                    default  = defaults.friendsStatusOnline,
                    tooltip  = "Shows a message when someone logs on.\n\n" .. ME:DefaultTip("Yes"),
                    sample   = function() return Sample(true) end,
                    disabled = IsOff,
                    getFunc  = function() return SV().friendsStatusOnline end,
                    setFunc  = function(val) SV().friendsStatusOnline = val end,
                },
                {
                    type     = "toggle",
                    name     = "Show Offline",
                    preset   = "YES_NO",
                    default  = defaults.friendsStatusOffline,
                    tooltip  = "Shows a message when someone logs off.\n\n" .. ME:DefaultTip("Yes"),
                    sample   = function() return Sample(false) end,
                    disabled = IsOff,
                    getFunc  = function() return SV().friendsStatusOffline end,
                    setFunc  = function(val) SV().friendsStatusOffline = val end,
                },
                {
                    type     = "toggle",
                    name     = "Show Arrivals",
                    preset   = "YES_NO",
                    default  = defaults.friendsStatusArrival,
                    tooltip  = "Tells you when someone is in the same zone as you:\n" .. ME:Bullets({
                                "They arrive in your zone, like when they travel to you",
                                "They log on or switch characters in your zone",
                                "You arrive in a zone where they are, with one line listing everyone there",
                            }) .. "\n\nIt follows " .. ME:TipName("Show") .. ". The game only says the zone, so they might be in another copy of it.\n\n"
                            .. ME:DefaultTip("No"),
                    sample   = ArrivalSample,
                    disabled = IsOff,
                    getFunc  = function() return SV().friendsStatusArrival end,
                    setFunc  = function(val) SV().friendsStatusArrival = val end,
                },
                {
                    type     = "toggle",
                    name     = "Show Character Name",
                    preset   = "YES_NO",
                    default  = defaults.friendsStatusCharacter,
                    tooltip  = "Shows which character someone is on next to their name, and tells you when they switch characters.\n\n" .. ME:DefaultTip("Yes"),
                    sample   = function() return Sample(true) end,
                    disabled = IsOff,
                    getFunc  = function() return SV().friendsStatusCharacter end,
                    setFunc  = function(val) SV().friendsStatusCharacter = val end,
                },
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
local function Run(method, ...)
    pcall(FS[method], FS, ...)
end

function FS:Init()
    Run("Refresh")
    Run("Hook")
    Run("HookLists")
    Run("RegisterCleanup")
end

function FS:ListZone()
    local myZone = ZoneKey(GetZoneId(GetUnitZoneIndex("player")), nil)
    local previous = self.myZone
    self.myZone = myZone
    if not (watching and SV().friendsStatusArrival) or previous == nil or previous == myZone then return end
    self:Check(true)
    local names = {}
    for displayName, entry in pairs(people) do
        if entry.online and entry.report and IsMyZone(entry.zone) then
            names[#names + 1] = { sort = zo_strlower(displayName), text = NameText(displayName, entry.alliance) }
        end
    end
    if #names == 0 then return end
    table.sort(names, function(a, b) return a.sort < b.sort end)
    for i = 1, #names do names[i] = names[i].text end
    Print(Line(zo_strformat(HERE_TEXT, table.concat(names, ", ")), nil))
end

function FS:OnPlayerActivated()
    Run("ListZone")
    Run("Refresh")
    Run("Hook")
    Run("HookLists")
    Run("RegisterCleanup")
    Run("PruneGuilds", false)
end

function FS:ResetSkipKeys()
    return scope:ResetSkipKeys()
end

function FS:OnReset()
    scope:ResetCharacter()
    self:Refresh()
end

ME:RegisterFeature(FS)
