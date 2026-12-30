-- Inactive tab: who has been away longer than their rank may be. See Members.lua.

local GT = FurysGuildToolset
local U = GT.Util
local Members = GT:GetModule("members")
local I = Members.inner
local DAY, RULE_OFFICER, RULE_MEMBER, RULE_RECRUIT, RULE_OFF = I.DAY, I.RULE_OFFICER, I.RULE_MEMBER, I.RULE_RECRUIT, I.RULE_OFF
local RosterRow = I.RosterRow

-- Inactive

-- Default rule for a rank: the Guild Master isn't checked; ranks named "officer" (or rank 2 if
-- none is) use the officer limit; ranks named "recruit" (or the lowest rank if none is) use the
-- recruit limit; everyone else the member limit.
function Members:GetDefaultRule(guildId, rankIndex)
    if rankIndex == 1 then return RULE_OFF end
    local numRanks = GetNumGuildRanks(guildId)
    local anyRecruit, anyOfficer = false, false
    for i = 1, numRanks do
        local n = zo_strlower(GetFinalGuildRankName(guildId, i))
        if n:find("recruit", 1, true) then anyRecruit = true end
        if n:find("officer", 1, true) then anyOfficer = true end
    end
    local name = zo_strlower(GetFinalGuildRankName(guildId, rankIndex))
    if (anyOfficer and name:find("officer", 1, true)) or (not anyOfficer and rankIndex == 2 and numRanks > 2) then
        return RULE_OFFICER
    end
    if (anyRecruit and name:find("recruit", 1, true)) or (not anyRecruit and rankIndex == numRanks) then
        return RULE_RECRUIT
    end
    return RULE_MEMBER
end

function Members:GetRule(guildId, rankIndex)
    local rules = self.sv.rankRules[guildId]
    return (rules and rules[rankIndex]) or self:GetDefaultRule(guildId, rankIndex)
end

function Members:SetRule(guildId, rankIndex, rule)
    self.sv.rankRules[guildId] = self.sv.rankRules[guildId] or {}
    self.sv.rankRules[guildId][rankIndex] = rule
end

function Members:GetLimitDays(rule, guildId)
    local g = self:G(guildId)
    if rule == RULE_OFFICER then return g.officerDays end
    if rule == RULE_RECRUIT then return g.recruitDays end
    if rule == RULE_MEMBER then return g.memberDays end
    return nil
end

local function DismissKey(guildId, name)
    return tostring(guildId) .. ":" .. name
end

-- Members over their limit, in the guilds you get alerts from. A dismissed member comes back
-- once they have logged in again and gone over the limit again.
-- ESO guilds hold at most 500 members.
local GUILD_MAX_MEMBERS = 500

-- "Thieves Bane 487/500 (13 open)" for each guild the Inactive tab checks.
function Members:GetSlotSummary()
    local parts = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            local used = GetNumGuildMembers(guildId)
            local open = GUILD_MAX_MEMBERS - used
            local color = open <= 10 and "FF6666" or "9FD49F"
            parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_C_OPEN), U.GuildName(guildId), used, GUILD_MAX_MEMBERS, color,
                open)
        end
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_SLOTS_LIST), table.concat(parts, ", "))
end

function Members:GetInactive()
    return GT.Report:Cached("members:inactive", function() return self:BuildInactive() end)
end

-- The day limit is worked out once per rank, not once per member, and the full row is only
-- read for members over their limit. That cut about 100,000 game calls to under 8,000.
local function InactiveIn(self, guildId, list, me, now)
    local limit = {}   -- [rankIndex] = days, or false for a rank that is not checked
    for i = 1, GetNumGuildMembers(guildId) do
        local name, note, rankIndex, status, secsSinceLogoff = GetGuildMemberInfo(guildId, i)
        local days = limit[rankIndex]
        if days == nil then
            days = self:GetLimitDays(self:GetRule(guildId, rankIndex), guildId) or false
            limit[rankIndex] = days
        end
        if days and name ~= me and status == PLAYER_STATUS_OFFLINE and secsSinceLogoff > days * DAY then
            local dismissedAt = self.sv.dismissed[DismissKey(guildId, name)]
            if not dismissedAt or now - secsSinceLogoff > dismissedAt + 3600 then
                local m = RosterRow(guildId, i, now, name, note, rankIndex, status, secsSinceLogoff)
                m.limitDays = days
                list[#list + 1] = m
            end
        end
    end
end

function Members:BuildInactive()
    local list = {}
    local me = GetDisplayName()
    local now = GetTimeStamp()
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) and self:G(guildId).inactiveEnabled then
            InactiveIn(self, guildId, list, me, now)
        end
    end
    table.sort(list, function(a, b)
        if a.offlineSecs ~= b.offlineSecs then return a.offlineSecs > b.offlineSecs end
        return a.name < b.name
    end)
    return list
end

-- What the Inactive tab shows: rank filter, then sorted (grouped by rank if chosen).
-- True when at least one ticked guild has inactivity alerts on.
function Members:AnyInactiveOn()
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) and self:G(guildId).inactiveEnabled then return true end
    end
    return false
end

function Members:GetVisibleInactive()
    local list = {}
    for _, m in ipairs(self:GetInactive()) do
        if self:RankMatches(self.sv.inactiveFilter, m) then list[#list + 1] = m end
    end
    self:SortList(list, self.sv.inactiveFilter, true)
    return list
end

function Members:GetInactiveColumns()
    return {
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 160, sort = "name" },
        { title = GetString(SI_FURYSGUILDTOOLSET_RANK), width = 115, sort = "rank" },
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 115, sort = "guild" },
        { title = GetString(SI_PLAYERSTATUS4), width = 70, sort = "offline",
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_BEEN_OFFLINE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST_ONLINE), width = 95, sort = "lastonline" },
        { title = GetString(SI_FURYSGUILDTOOLSET_LIMIT), width = 45, sort = "limit",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_INACTIVITY_LIMIT_FOR_THEIR_RANK) },
        { title = GetString(SI_FURYSGUILDTOOLSET_IN_GUILD_2), width = 150, sort = "inguild",
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_BEEN_IN) },
        { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = 312, sort = "note" },
    }
end

function Members:Dismiss(m)
    self.sv.dismissed[DismissKey(m.guildId, m.name)] = m.lastOnline
    GT.Report:RefreshIfShown()
end

I.DismissKey = DismissKey
