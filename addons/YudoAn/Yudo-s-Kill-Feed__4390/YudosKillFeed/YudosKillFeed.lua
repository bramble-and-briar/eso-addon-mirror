--[[
   Yudo's Kill Feed v1.3.6
--]]

-- Localized API functions for high-frequency event & chat hook handling
local GetUnitDisplayName        = GetUnitDisplayName
local GetGroupSize              = GetGroupSize
local GetGroupUnitTagByIndex    = GetGroupUnitTagByIndex
local AreUnitsEqual             = AreUnitsEqual
local GetNumGuilds              = GetNumGuilds
local GetGuildId                = GetGuildId
local GetGuildName              = GetGuildName
local GetNumGuildMembers        = GetNumGuildMembers
local GetGuildMemberInfo        = GetGuildMemberInfo
local IsPlayerInAvAWorld        = IsPlayerInAvAWorld
local IsActiveWorldBattleground = IsActiveWorldBattleground
local GetWorldName              = GetWorldName
local GetGameTimeMilliseconds   = GetGameTimeMilliseconds
local PlaySound                 = PlaySound
local zo_callLater              = zo_callLater
local zo_removeCallLater        = zo_removeCallLater
local ZO_ClearTable             = ZO_ClearTable

local pairs        = pairs
local table_insert = table.insert

-- Localized ESO constants
local EVENT_PVP_KILL_FEED_DEATH      = EVENT_PVP_KILL_FEED_DEATH
local DEATH_RECAP_KILLING_BLOW_SHOWN = SOUNDS and SOUNDS.DEATH_RECAP_KILLING_BLOW_SHOWN

-- Minimal global table; hot-path state stays in fast local upvalues
local YKF_addonName = "YudosKillFeed"
local YKF = {
    name = YKF_addonName,
    version = "1.3.6",
    isInitialized = false,
}
YudosKillFeed = YKF

-- Local caches, registration state & pending timer handles
local groupCache = {}
local guildCache = {}
local recentVictims = {}

local isPvPZone = false
local playerName = nil
local savedVars = nil

local groupEventsRegistered = false
local guildEventsRegistered = false
local groupUpdateHandle = nil
local guildUpdateHandle = nil
local lastPlaySoundTime = 0

local defaults = {
    filterMode = "Group", -- Player, Group, or Guild
    showKills = true,
    showDeaths = true,
    playSoundOnMyKills = false,
    enabledGuilds = {}, -- Stores guildId = boolean
}

local function PlayKillingBlowSound(victimName)
    local now = GetGameTimeMilliseconds()
    if (now - lastPlaySoundTime) < 200 then return end

    if victimName and victimName ~= "" then
        local lastVictimTime = recentVictims[victimName]
        if lastVictimTime and (now - lastVictimTime) < 2000 then
            return
        end
        -- Prune expired victim timestamps in place (zero per-kill closure/timer allocation)
        for name, timestamp in pairs(recentVictims) do
            if (now - timestamp) >= 2000 then
                recentVictims[name] = nil
            end
        end
        recentVictims[victimName] = now
    end

    lastPlaySoundTime = now
    if DEATH_RECAP_KILLING_BLOW_SHOWN then
        PlaySound(DEATH_RECAP_KILLING_BLOW_SHOWN)
    end
end

local function HasEnabledGuild(sv)
    local enabledGuilds = sv and sv.enabledGuilds
    if not enabledGuilds then return false end
    for _, isEnabled in pairs(enabledGuilds) do
        if isEnabled then
            return true
        end
    end
    return false
end

local function CancelPendingGroupUpdate()
    if groupUpdateHandle then
        zo_removeCallLater(groupUpdateHandle)
        groupUpdateHandle = nil
    end
end

local function CancelPendingGuildUpdate()
    if guildUpdateHandle then
        zo_removeCallLater(guildUpdateHandle)
        guildUpdateHandle = nil
    end
end

-----------------------------------------------------------
-- 1. CACHE & EVENT LIFECYCLE LOGIC
-----------------------------------------------------------

function YKF.UpdateGroupCache()
    CancelPendingGroupUpdate()
    ZO_ClearTable(groupCache)

    local sv = savedVars
    if not sv or not isPvPZone or (not sv.showKills and not sv.showDeaths) then
        return
    end
    if sv.filterMode ~= "Group" and sv.filterMode ~= "Guild" then
        return
    end

    local size = GetGroupSize()
    if size <= 1 then return end

    for i = 1, size do
        local unitTag = GetGroupUnitTagByIndex(i)
        if not AreUnitsEqual("player", unitTag) then
            local name = GetUnitDisplayName(unitTag)
            if name and name ~= "" then
                groupCache[name] = true
            end
        end
    end
end

local function OnDelayedGroupUpdate()
    groupUpdateHandle = nil
    YKF.UpdateGroupCache()
end

-- Debounce wrapper for group updates
function YKF.QueueGroupCacheUpdate()
    local sv = savedVars
    if not isPvPZone or not sv or (not sv.showKills and not sv.showDeaths) or (sv.filterMode ~= "Group" and sv.filterMode ~= "Guild") then
        CancelPendingGroupUpdate()
        ZO_ClearTable(groupCache)
        return
    end

    CancelPendingGroupUpdate()
    groupUpdateHandle = zo_callLater(OnDelayedGroupUpdate, 1000)
end

-- Performance optimized update for guild member changes
function YKF.UpdateGuildCache()
    CancelPendingGuildUpdate()
    ZO_ClearTable(guildCache)

    local sv = savedVars
    if not sv or not isPvPZone or sv.filterMode ~= "Guild" or (not sv.showKills and not sv.showDeaths) then
        return
    end

    local enabledGuilds = sv.enabledGuilds
    if not enabledGuilds or not HasEnabledGuild(sv) then return end

    local numGuilds = GetNumGuilds()
    for i = 1, numGuilds do
        local guildId = GetGuildId(i)
        if enabledGuilds[guildId] then
            local numMembers = GetNumGuildMembers(guildId)
            for j = 1, numMembers do
                local name = GetGuildMemberInfo(guildId, j)
                if name and name ~= "" and name ~= playerName then
                    guildCache[name] = true
                end
            end
        end
    end
end

local function OnDelayedGuildUpdate()
    guildUpdateHandle = nil
    YKF.UpdateGuildCache()
end

-- Debounce wrapper to prevent micro-stutters during mass guild events
function YKF.QueueGuildCacheUpdate()
    local sv = savedVars
    if not isPvPZone or not sv or sv.filterMode ~= "Guild" or (not sv.showKills and not sv.showDeaths) or not HasEnabledGuild(sv) then
        CancelPendingGuildUpdate()
        ZO_ClearTable(guildCache)
        return
    end

    CancelPendingGuildUpdate()
    -- Wait 1 second after last event before rebuilding cache
    guildUpdateHandle = zo_callLater(OnDelayedGuildUpdate, 1000)
end

-- Named event handlers (zero per-event closure allocations)
local function OnGroupChanged()
    YKF.QueueGroupCacheUpdate()
end

local function OnGuildChanged()
    YKF.QueueGuildCacheUpdate()
end

local function OnGuildMemberChanged(_, guildId)
    local sv = savedVars
    if sv and sv.enabledGuilds and sv.enabledGuilds[guildId] then
        YKF.QueueGuildCacheUpdate()
    end
end

function YKF.UpdateEvents()
    local sv = savedVars
    if not sv then return end

    local needsAnyFeed = sv.showKills or sv.showDeaths
    local filterMode = sv.filterMode
    local shouldRegisterGroup = isPvPZone and needsAnyFeed and (filterMode == "Group" or filterMode == "Guild")
    local shouldRegisterGuild = isPvPZone and needsAnyFeed and filterMode == "Guild" and HasEnabledGuild(sv)

    if shouldRegisterGroup and not groupEventsRegistered then
        groupEventsRegistered = true
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GROUP_MEMBER_JOINED, OnGroupChanged)
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GROUP_MEMBER_LEFT, OnGroupChanged)
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GROUP_UPDATE, OnGroupChanged)
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GROUP_MEMBER_CONNECTED_STATUS, OnGroupChanged)
    elseif not shouldRegisterGroup and groupEventsRegistered then
        groupEventsRegistered = false
        CancelPendingGroupUpdate()
        ZO_ClearTable(groupCache)

        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GROUP_MEMBER_JOINED)
        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GROUP_MEMBER_LEFT)
        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GROUP_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GROUP_MEMBER_CONNECTED_STATUS)
    end

    if shouldRegisterGuild and not guildEventsRegistered then
        guildEventsRegistered = true
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GUILD_DATA_LOADED, OnGuildChanged)
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GUILD_MEMBER_ADDED, OnGuildMemberChanged)
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GUILD_MEMBER_REMOVED, OnGuildMemberChanged)
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GUILD_SELF_JOINED_GUILD, OnGuildChanged)
        EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_GUILD_SELF_LEFT_GUILD, OnGuildChanged)
    elseif not shouldRegisterGuild and guildEventsRegistered then
        guildEventsRegistered = false
        CancelPendingGuildUpdate()
        ZO_ClearTable(guildCache)

        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GUILD_DATA_LOADED)
        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GUILD_MEMBER_ADDED)
        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GUILD_MEMBER_REMOVED)
        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GUILD_SELF_JOINED_GUILD)
        EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_GUILD_SELF_LEFT_GUILD)
    end
end

-----------------------------------------------------------
-- 2. INITIALIZATION LOGIC
-----------------------------------------------------------

function YKF.Initialize()
    playerName = GetUnitDisplayName("player")
    local worldName = GetWorldName()

    -- Load Saved Variables with server-specific profile
    savedVars = ZO_SavedVars:NewAccountWide("YudosKillFeedVars", 1, nil, defaults, worldName)

    -- Guarantee sub-table existence immediately after load
    savedVars.enabledGuilds = savedVars.enabledGuilds or {}

    -- Clean up stale guild IDs no longer in use
    for savedGuildId in pairs(savedVars.enabledGuilds) do
        -- GetGuildName returns an empty string if you aren't in that guild
        if GetGuildName(savedGuildId) == "" then
            savedVars.enabledGuilds[savedGuildId] = nil
        end
    end

    YKF.CreateSettingsMenu()
    YKF.HookNativeFeed()
end

function YKF.OnPlayerActivated()
    -- Update cached PvP status on every zone change
    isPvPZone = IsPlayerInAvAWorld() or IsActiveWorldBattleground()

    if not YKF.isInitialized then
        YKF.isInitialized = true
        YKF.Initialize()
    end

    -- Reconcile dynamic event registrations and caches for the new zone
    YKF.UpdateEvents()
    if isPvPZone then
        YKF.UpdateGroupCache()
        YKF.UpdateGuildCache()
    else
        ZO_ClearTable(recentVictims)
    end
end

function YKF.OnAddOnLoaded(_, otherAddOnName)
    if otherAddOnName ~= YKF_addonName then return end
    EVENT_MANAGER:UnregisterForEvent(YKF_addonName, EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_PLAYER_ACTIVATED, YKF.OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(YKF_addonName, EVENT_ADD_ON_LOADED, YKF.OnAddOnLoaded)

-----------------------------------------------------------
-- 3. THE HOOK
-----------------------------------------------------------

function YKF.HookNativeFeed()
    -- Hook the chat router for PvP Kill Feed messages
    ZO_PreHook(CHAT_ROUTER, "FormatAndAddChatMessage", function(self, eventCode, ...)
        -- Dormant check: If not in PvP, exit immediately
        if not isPvPZone then return false end

        -- Filter check: Only handle Kill Feed events
        if eventCode ~= EVENT_PVP_KILL_FEED_DEATH then return false end

        local sv = savedVars
        if not sv then return false end

        local filterMode = sv.filterMode
        local playSoundOnMyKills = sv.playSoundOnMyKills

        -- Fast exit before unpacking varargs when unfiltered and sound is off
        if filterMode == "No Filter" and not playSoundOnMyKills then
            return false
        end

        local showKills = sv.showKills
        local showDeaths = sv.showDeaths

        -- Fast exit before unpacking varargs when all feed output and sound are off
        if not showKills and not showDeaths and not playSoundOnMyKills then
            return true
        end

        local _, killerDisplayName, _, _, _, victimDisplayName = ...

        local isMeKiller = (killerDisplayName == playerName)
        local isMeVictim = (victimDisplayName == playerName)

        -- Play sound on player kills if toggle is enabled
        if isMeKiller and playSoundOnMyKills then
            PlayKillingBlowSound(victimDisplayName)
        end

        -- Early exit for "No Filter" mode (Disables all filtering)
        if filterMode == "No Filter" then return false end

        -- Branch 1: Is user involved?
        if isMeKiller or isMeVictim then
            if (isMeKiller and showKills) or (isMeVictim and showDeaths) then
                return false -- Show message
            end
            return true -- Filter out
        end

        -- Branch 2: General Filter Logic
        if filterMode == "Player" then return true end

        if filterMode == "Group" then
            if (groupCache[killerDisplayName] and showKills) or (groupCache[victimDisplayName] and showDeaths) then
                return false -- Show message
            end
            return true -- Filter out
        end

        if filterMode == "Guild" then
            -- Note: Guild Mode includes Group tracking by default
            if (guildCache[killerDisplayName] and showKills) or (guildCache[victimDisplayName] and showDeaths) or
               (groupCache[killerDisplayName] and showKills) or (groupCache[victimDisplayName] and showDeaths) then
                return false -- Show message
            end
            return true -- Filter out
        end

        return true
    end)
end

-----------------------------------------------------------
-- 4. SETTINGS MENU
-----------------------------------------------------------

function YKF.CreateSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Yudo's Kill Feed",
        displayName = "Yudo's Kill Feed",
        author = "YudoAn",
        version = YKF.version,
        website = "https://www.esoui.com/downloads/info4390-YudosKillFeed.html",
        registerForRefresh = true,
    }
    LAM:RegisterAddonPanel("YudosKillFeedPanel", panelData)

    local guildControls = {}
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        local guildName = GetGuildName(guildId)

        table_insert(guildControls, {
            type = "checkbox",
            name = guildName,
            getFunc = function() return savedVars.enabledGuilds[guildId] end,
            setFunc = function(value)
                savedVars.enabledGuilds[guildId] = value
                YKF.UpdateEvents()
                YKF.UpdateGuildCache()
            end,
            disabled = function() return savedVars.filterMode ~= "Guild" end,
        })
    end

    table_insert(guildControls, {
        type = "description",
        text = "Requires UI reload to update guild list.",
    })

    local optionsData = {
        {
            type = "header",
            name = "General Settings",
        },
        {
            type = "description",
            text = "PvP Kill Feed option must be ON in your Settings -> Social -> Notifications.",
        },
        {
            type = "checkbox",
            name = "Show Kills",
            getFunc = function() return savedVars.showKills end,
            setFunc = function(value)
                savedVars.showKills = value
                YKF.UpdateEvents()
                YKF.UpdateGroupCache()
                YKF.UpdateGuildCache()
            end,
        },
        {
            type = "checkbox",
            name = "Show Deaths",
            getFunc = function() return savedVars.showDeaths end,
            setFunc = function(value)
                savedVars.showDeaths = value
                YKF.UpdateEvents()
                YKF.UpdateGroupCache()
                YKF.UpdateGuildCache()
            end,
        },
        {
            type = "dropdown",
            name = "Filter Mode",
            choices = {"Player", "Group", "Group & Guild", "No Filter"},
            choicesValues = {"Player", "Group", "Guild", "No Filter"},
            getFunc = function() return savedVars.filterMode end,
            setFunc = function(value)
                savedVars.filterMode = value
                -- Reconcile event registration and caches immediately
                YKF.UpdateEvents()
                YKF.UpdateGroupCache()
                YKF.UpdateGuildCache()
            end,
        },
        {
            type = "submenu",
            name = "Guild Selection",
            controls = guildControls,
        },
        {
            type = "header",
            name = "More Settings",
        },
        {
            type = "checkbox",
            name = "Player killing blow sound",
            getFunc = function() return savedVars.playSoundOnMyKills end,
            setFunc = function(value) savedVars.playSoundOnMyKills = value end,
        },
        {
            type = "button",
            name = "Preview Sound",
            func = function() PlayKillingBlowSound() end,
        },
    }

    LAM:RegisterOptionControls("YudosKillFeedPanel", optionsData)
end