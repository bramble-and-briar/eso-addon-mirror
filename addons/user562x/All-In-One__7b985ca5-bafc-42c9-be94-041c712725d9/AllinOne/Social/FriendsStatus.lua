local ME = AllinOne
local FS = {}
ME.FriendsStatus = FS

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
local SWITCH_TEXT            = "<<1>> is on <<2>>."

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
    local hasCharacter, characterName, _, _, alliance = GetFriendCharacterInfo(friendIndex)
    if not hasCharacter or type(characterName) ~= "string" then return "" end
    return characterName, alliance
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

local function PrintSwitch(displayName, characterName, tag, alliance)
    if not SV().friendsStatusCharacter then return end
    local name = NameText(displayName, alliance)
    Print(Line(zo_strformat(SWITCH_TEXT, name, AllianceText(characterName, alliance)), nil, tag), displayName)
end

local function Track(displayName, state, silent)
    local online, raw, report, tag, alliance = state.online, state.raw, state.report, state.tag, state.alliance
    local entry = people[displayName]
    if not entry then
        entry = { online = online, raw = nil, character = "", tag = tag, alliance = alliance }
        SetCharacter(entry, raw)
        people[displayName] = entry
    elseif entry.online ~= online then
        if online then
            entry.tag = tag
            SetCharacter(entry, raw)
            if alliance then entry.alliance = alliance end
            if report and not silent then PrintStatus(displayName, entry.character, true, entry.tag, entry.alliance) end
        else
            if report and not silent then PrintStatus(displayName, entry.character, false, entry.tag, entry.alliance) end
            SetCharacter(entry, "")
        end
        entry.online = online
    elseif online and raw ~= "" and raw ~= entry.raw then
        local hadCharacter = entry.character ~= ""
        SetCharacter(entry, raw)
        if alliance then entry.alliance = alliance end
        if hadCharacter and report and not silent then PrintSwitch(displayName, entry.character, entry.tag, entry.alliance) end
    elseif online and alliance and not entry.alliance then
        entry.alliance = alliance
    end
    entry.seen = checkId
end

--------------------------------------------------
-- Friends List
--------------------------------------------------
local function ReadFriends(states)
    if not (GetNumFriends and GetFriendInfo) then return end
    local showFavorites = ShowFavorites()
    for friendIndex = 1, GetNumFriends() do
        local displayName, _, status = GetFriendInfo(friendIndex)
        if type(displayName) == "string" and displayName ~= "" then
            local online = status ~= nil and status ~= PLAYER_STATUS_OFFLINE
            local raw, alliance = "", nil
            if online then raw, alliance = RawCharacter(friendIndex) end
            states[displayName] = {
                online   = online,
                raw      = raw or "",
                alliance = alliance,
                report   = not showFavorites or IsFavorite(displayName),
            }
        end
    end
end

function FS:Check(silent)
    checkId = checkId + 1
    local states = {}
    ReadFriends(states)
    self:ReadGuilds(states)

    for displayName, state in pairs(states) do
        Track(displayName, state, silent)
    end

    for displayName, entry in pairs(people) do
        if entry.seen ~= checkId then people[displayName] = nil end
    end
end

local function RawMemberCharacter(guildId, memberIndex)
    if not GetGuildMemberCharacterInfo then return "" end
    local hasCharacter, characterName, _, _, alliance = GetGuildMemberCharacterInfo(guildId, memberIndex)
    if not hasCharacter or type(characterName) ~= "string" then return "" end
    return characterName, alliance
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
                    local raw, alliance = "", nil
                    if online then raw, alliance = RawMemberCharacter(guildId, memberIndex) end
                    raw = raw or ""
                    local state = states[displayName]
                    if not state then
                        states[displayName] = { online = online, raw = raw, alliance = alliance, report = true, tag = tag }
                    else
                        state.report = true
                        if online and not state.online then
                            state.online = true
                            state.raw = raw
                            state.alliance = alliance
                            state.tag = tag
                        elseif online and state.raw == "" then
                            state.raw = raw
                            state.alliance = state.alliance or alliance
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
                EVENT_MANAGER:RegisterForEvent(UPDATE_NAME .. "Guild" .. i, GUILD_EVENTS[i], OnFriendEvent)
            end
        end
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, CHECK_INTERVAL, OnFriendEvent)
        self:Check(true)
    elseif watching then
        watching = false
        people = {}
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
                return "Tells you in chat when these people come online or go offline:\n"
                    .. ME:Bullets({ "Your friends", "People you've favorited in your guilds" })
                    .. "\n\n" .. ME:SavedTip(scope, "friends")
            end,
            options = {
                ME:CharacterOption(scope, "friends", function() FS:Refresh() end),
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = defaults.friendsStatusEnabled,
                    tooltip = "Shows a message in chat when a friend or guild favorite comes online or goes offline.\n\n"
                       .. "Highlight one in text chat and press Select to see that player's options.",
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
                    tooltip  = "Who you get messages about.\n\nTo favorite someone:\n" .. ME:Bullets({
                                "Highlight them in your Friends list or a Guild Roster",
                                "Press the left stick",
                            }) .. "\n\nFavorites show a star next to their name.",
                    details  = function()
                        if ShowFavorites() then
                            return "Only tells you about the people you've favorited in your Friends list and Guild Rosters."
                        end
                        return "Tells you about all your friends, plus anyone you've favorited in your Guild Rosters."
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
                    tooltip  = "Shows a message when someone comes online.",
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
                    tooltip  = "Shows a message when someone goes offline.",
                    sample   = function() return Sample(false) end,
                    disabled = IsOff,
                    getFunc  = function() return SV().friendsStatusOffline end,
                    setFunc  = function(val) SV().friendsStatusOffline = val end,
                },
                {
                    type     = "toggle",
                    name     = "Show Character Name",
                    preset   = "YES_NO",
                    default  = defaults.friendsStatusCharacter,
                    tooltip  = "Shows:\n" .. ME:Bullets({
                                "Which character someone is on, next to their name",
                                "When they switch characters",
                            }),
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

function FS:OnPlayerActivated()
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
