GoldNation.Raffle = {}

local EVENT_NAMESPACE = "GoldNationRaffle"
local REQUIRED_PERMISSION_NAMES = {
    "GUILD_PERMISSION_BANK_DEPOSIT",
    "GUILD_PERMISSION_BANK_WITHDRAW",
    "GUILD_PERMISSION_BANK_VIEW_GOLD",
    "GUILD_PERMISSION_BANK_WITHDRAW_GOLD",
    "GUILD_PERMISSION_NOTE_EDIT",
    "GUILD_PERMISSION_SET_MOTD",
    "GUILD_PERMISSION_CHAT",
    "GUILD_PERMISSION_SEND_DELETE_GUILD_MAILER",
}

function GoldNation.Raffle.HasRequiredPermissions()
    local guild = GoldNation.Guild
    if not guild or type(guild.GetSelectedGuildId) ~= "function"
        or type(GetPlayerGuildMemberIndex) ~= "function"
        or type(GetGuildMemberInfo) ~= "function"
        or type(GetGuildRankCustomName) ~= "function"
        or type(DoesGuildRankHavePermission) ~= "function" then
        return false
    end

    local guildId = guild.GetSelectedGuildId()
    if not guildId then
        return false
    end

    local memberIndex = GetPlayerGuildMemberIndex(guildId)
    if type(memberIndex) ~= "number" or memberIndex < 1 then
        return false
    end

    local _, _, rankIndex = GetGuildMemberInfo(guildId, memberIndex)
    if type(rankIndex) ~= "number" then
        return false
    end

    local rankName = GetGuildRankCustomName(guildId, rankIndex)
    local hasRaffleRank = type(rankName) == "string" and string.lower(rankName) == "raffle"
    local isGuildMaster = type(IsGuildRankGuildMaster) == "function"
        and IsGuildRankGuildMaster(guildId, rankIndex)
    if not hasRaffleRank and not isGuildMaster then
        return false
    end

    for _, permissionName in ipairs(REQUIRED_PERMISSION_NAMES) do
        local permission = rawget(_G, permissionName)
        if type(permission) ~= "number"
            or not DoesGuildRankHavePermission(guildId, rankIndex, permission) then
            return false
        end
    end

    return true
end

function GoldNation.Raffle.Initialize()
    local refreshQueued = false
    local function RefreshStatus()
        if refreshQueued then
            return
        end

        refreshQueued = true
        zo_callLater(function()
            refreshQueued = false
            if GoldNation.Menu and GoldNation.Menu.RefreshRaffleStatus then
                GoldNation.Menu.RefreshRaffleStatus()
            end
        end, 0)
    end

    local rankEvents = {
        "EVENT_GUILD_RANKS_CHANGED",
        "EVENT_GUILD_RANK_CHANGED",
        "EVENT_GUILD_PLAYER_RANK_CHANGED",
    }

    for _, eventName in ipairs(rankEvents) do
        local eventId = rawget(_G, eventName)
        if eventId then
            EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, eventId, RefreshStatus)
        end
    end
end
