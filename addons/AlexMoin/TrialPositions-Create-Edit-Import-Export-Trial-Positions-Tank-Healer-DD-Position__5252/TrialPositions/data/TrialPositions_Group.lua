-- TrialPositions_Group.lua
-- Cached group roster, role overrides and group-member queries.

local TP = TrialPositions

function TP.NormalizeName(name)
    return name and zo_strformat("<<1>>", name) or nil
end

local function readGroupMemberRole(unitTag)
    if type(unitTag) ~= "string" or unitTag == "" then return nil end

    local roleId = GetGroupMemberSelectedRole(unitTag)
    if roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL or roleId == LFG_ROLE_DPS then
        return roleId
    end
    return nil
end

function TP.IsGroupMemberDead(unitTag)
    if type(unitTag) ~= "string" or unitTag == "" then return false end
    return IsUnitDead(unitTag) == true
end

local groupSnapshot
local preferredPlayerRole
local preferredPlayerRoleKnown = false
local groupRoleOverrides = {}
local groupRoleOverridesByUnitTag = {}
local ROLE_KEY_BY_ID = {
    [LFG_ROLE_TANK] = "tank",
    [LFG_ROLE_HEAL] = "healer",
    [LFG_ROLE_DPS] = "dps",
}

function TP.InvalidateGroupSnapshot()
    groupSnapshot = nil
end

-- The local selected role remains authoritative, even when unset.

function TP.SetPreferredPlayerRole(roleId)
    local normalizedRole = (roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL
        or roleId == LFG_ROLE_DPS) and roleId or nil
    local changed = not preferredPlayerRoleKnown or preferredPlayerRole ~= normalizedRole
    preferredPlayerRole = normalizedRole
    preferredPlayerRoleKnown = true

    -- A direct local role update supersedes pending unit-tag overrides.

    local localCharacterName = TP.NormalizeName(GetUnitName("player"))
    for unitTag, fallback in pairs(groupRoleOverridesByUnitTag) do
        if unitTag == "player"
            or (localCharacterName and type(fallback) == "table"
                and fallback.characterName == localCharacterName) then
            groupRoleOverridesByUnitTag[unitTag] = nil
            changed = true
        end
    end

    if changed then TP.InvalidateGroupSnapshot() end
    return changed
end

-- Store event-provided roles by account name until the live API catches up.

function TP.SetGroupMemberRoleOverride(unitTag, roleId)
    if type(unitTag) ~= "string" or unitTag == "" then return nil end

    local normalizedRole = (roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL
        or roleId == LFG_ROLE_DPS) and roleId or false
    local displayName = GetUnitDisplayName(unitTag)

    -- Keep a temporary unit-tag fallback until the account name is available.
    if type(displayName) ~= "string" or displayName == "" then
        local characterName = TP.NormalizeName(GetUnitName(unitTag))
        local localCharacterName = TP.NormalizeName(GetUnitName("player"))
        if unitTag == "player"
            or (characterName and localCharacterName and characterName == localCharacterName) then
            return TP.SetPreferredPlayerRole(roleId)
        end
        local existing = groupRoleOverridesByUnitTag[unitTag]
        if existing and existing.role == normalizedRole
            and existing.characterName == characterName then
            return false
        end
        groupRoleOverridesByUnitTag[unitTag] = {
            role = normalizedRole,
            characterName = characterName,
        }
        TP.InvalidateGroupSnapshot()
        return true
    end

    local name = TP.NormalizeName(displayName)
    if type(name) ~= "string" or name == "" then return nil end

    local clearedPendingFallback = groupRoleOverridesByUnitTag[unitTag] ~= nil
    groupRoleOverridesByUnitTag[unitTag] = nil

    local playerDisplayName = TP.NormalizeName(GetDisplayName())
    if unitTag == "player" or name == playerDisplayName then
        -- Use the group-role event to update the local preferred role.

        return TP.SetPreferredPlayerRole(roleId)
    end

    if groupRoleOverrides[name] == normalizedRole then
        if clearedPendingFallback then TP.InvalidateGroupSnapshot() end
        return clearedPendingFallback
    end
    groupRoleOverrides[name] = normalizedRole
    TP.InvalidateGroupSnapshot()
    return true
end

function TP.ClearUnresolvedGroupRoleOverrides()
    local changed = false
    for unitTag, override in pairs(groupRoleOverridesByUnitTag) do

        if type(override) ~= "table" or not override.characterName then
            groupRoleOverridesByUnitTag[unitTag] = nil
            changed = true
        end
    end
    if changed then TP.InvalidateGroupSnapshot() end
end

function TP.ResolveGroupMemberRoleOverride(unitTag, accountName)
    if type(unitTag) ~= "string" or unitTag == ""
        or type(accountName) ~= "string" or accountName == "" then
        return false
    end

    local fallback = groupRoleOverridesByUnitTag[unitTag]
    if type(fallback) ~= "table" then return false end

    local currentCharacterName = TP.NormalizeName(GetUnitName(unitTag))
    if fallback.characterName then

        if not currentCharacterName then return false end
        if fallback.characterName ~= currentCharacterName then
            groupRoleOverridesByUnitTag[unitTag] = nil
            TP.InvalidateGroupSnapshot()
            return false
        end
    end

    local eventRole = fallback.role
    local normalizedName = TP.NormalizeName(accountName)
    if type(normalizedName) ~= "string" or normalizedName == "" then return false end

    local playerDisplayName = TP.NormalizeName(GetDisplayName())
    if unitTag == "player" or normalizedName == playerDisplayName then
        groupRoleOverridesByUnitTag[unitTag] = nil
        TP.SetPreferredPlayerRole(eventRole or nil)
    else
        groupRoleOverrides[normalizedName] = eventRole
        groupRoleOverridesByUnitTag[unitTag] = nil
        TP.InvalidateGroupSnapshot()
    end
    return true
end

function TP.ClearGroupMemberRoleOverride(displayName, characterName)
    local changed = false
    if type(displayName) == "string" and displayName ~= "" then
        local name = TP.NormalizeName(displayName)
        if groupRoleOverrides[name] ~= nil then
            groupRoleOverrides[name] = nil
            changed = true
        end
    end
    if type(characterName) == "string" and characterName ~= "" then
        local name = TP.NormalizeName(characterName)
        if groupRoleOverrides[name] ~= nil then
            groupRoleOverrides[name] = nil
            changed = true
        end
        for unitTag, fallback in pairs(groupRoleOverridesByUnitTag) do
            if type(fallback) == "table" and fallback.characterName == name then
                groupRoleOverridesByUnitTag[unitTag] = nil
                changed = true
            end
        end
    end
    if changed then TP.InvalidateGroupSnapshot() end
    return changed
end

function TP.ClearGroupRoleOverrides()
    groupRoleOverrides = {}
    groupRoleOverridesByUnitTag = {}
    TP.InvalidateGroupSnapshot()
end

local function buildOnlineFirst(source)

    local first_offline
    for i, member in ipairs(source) do
        if member.isOnline == false then
            first_offline = first_offline or i
        elseif first_offline then

            local result = {}
            for j = 1, first_offline - 1 do result[j] = source[j] end
            for j = i, #source do
                if source[j].isOnline ~= false then result[#result + 1] = source[j] end
            end
            for j = first_offline, #source do
                if source[j].isOnline == false then result[#result + 1] = source[j] end
            end
            return result
        end
    end
    return source
end

-- Shared roster snapshot for assignment logic and UI rendering. Treat returned tables as read-only.
function TP.GetGroupSnapshot()
    if groupSnapshot then return groupSnapshot end

    local snapshot = {
        players = {},

        onlineFirstPlayers = nil,
        byName = {},
        byUnitTag = {},
        byRole = {
            [LFG_ROLE_TANK] = {},
            [LFG_ROLE_HEAL] = {},
            [LFG_ROLE_DPS] = {},
        },
        byRoleOnlineFirst = {},
    }

    local playerDisplayName = TP.NormalizeName(GetDisplayName())
    local groupSize = GetGroupSize()
    for groupIndex = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(groupIndex)
        -- Use roster membership rather than filtering by unit availability.

        if type(unitTag) == "string" and unitTag ~= "" then
            local displayName = GetUnitDisplayName(unitTag)
            local name = displayName and TP.NormalizeName(displayName) or nil
            if name and name ~= "" then
                local roleId = readGroupMemberRole(unitTag)

                local unitTagFallback = groupRoleOverridesByUnitTag[unitTag]
                if type(unitTagFallback) == "table" and unitTagFallback.characterName then
                    local currentCharacterName = TP.NormalizeName(GetUnitName(unitTag))
                    if not currentCharacterName then

                        unitTagFallback = nil
                    elseif currentCharacterName ~= unitTagFallback.characterName then
                        groupRoleOverridesByUnitTag[unitTag] = nil
                        unitTagFallback = nil
                    end
                end
                local eventRole
                if unitTagFallback ~= nil then
                    eventRole = unitTagFallback.role
                end
                local usedUnitTagFallback = unitTagFallback ~= nil
                if not usedUnitTagFallback then
                    eventRole = groupRoleOverrides[name]
                end
                if eventRole ~= nil then
                    local eventRoleId = eventRole or nil
                    if roleId == eventRoleId then

                        -- Discard the override once the live API agrees.
                        groupRoleOverrides[name] = nil
                        groupRoleOverridesByUnitTag[unitTag] = nil
                    else
                        roleId = eventRoleId
                        if usedUnitTagFallback then

                            groupRoleOverrides[name] = eventRole
                            groupRoleOverridesByUnitTag[unitTag] = nil
                        end
                    end
                end
                if preferredPlayerRoleKnown and name == playerDisplayName then
                    if usedUnitTagFallback and eventRole ~= nil then

                        -- Apply the pending event role to the local cache as well.
                        preferredPlayerRole = eventRole or nil
                    end
                    roleId = preferredPlayerRole
                end

                local isOnline = IsUnitOnline(unitTag)
                local player = {
                    name = name,
                    role = roleId and ROLE_KEY_BY_ID[roleId] or nil,
                    roleId = roleId,
                    unitTag = unitTag,
                    isOnline = isOnline,
                }
                snapshot.players[#snapshot.players + 1] = player
                snapshot.byName[name] = player
                snapshot.byUnitTag[unitTag] = player
                if roleId and snapshot.byRole[roleId] then
                    snapshot.byRole[roleId][#snapshot.byRole[roleId] + 1] = player
                end
            end
        end
    end

    snapshot.onlineFirstPlayers = buildOnlineFirst(snapshot.players)
    for roleId, members in pairs(snapshot.byRole) do
        snapshot.byRoleOnlineFirst[roleId] = buildOnlineFirst(members)
    end

    groupSnapshot = snapshot
    return snapshot
end

function TP.GetGroupMemberRole(unitTag)

    local player = TP.GetGroupSnapshot().byUnitTag[unitTag]
    if player then return player.roleId end
    return readGroupMemberRole(unitTag)
end

-- Assignment names from the roster are already normalized. Preserve the fallback
-- for older saved assignments and any caller supplying an unformatted name.
function TP.GetGroupMemberByName(name)
    if not name or name == "@Missing" then return nil end
    local byName = TP.GetGroupSnapshot().byName
    return byName[name] or byName[TP.NormalizeName(name)]
end

function TP.GetUnitTagByName(name)
    local player = TP.GetGroupMemberByName(name)
    return player and player.unitTag or nil
end

function TP.GetManualAssignmentCandidates(excludeName)
    local excluded = excludeName and TP.NormalizeName(excludeName) or nil
    local candidates = {}
    local snapshot = TP.GetGroupSnapshot()

    for _, member in ipairs(snapshot.players) do
        if member.name and member.name ~= excluded then
            candidates[#candidates + 1] = {
                name = member.name,
                roleId = member.roleId,
                roleLabel = TP.GetRoleLabelForRoleId(member.roleId) or "Role unknown",

                isDead = TP.IsGroupMemberDead(member.unitTag),
            }
        end
    end

    return candidates
end

local ROLE_LABEL_BY_KEY = { tank = "Tank", healer = "Healer", dps = "DD" }

local function savedRoleKey(savedRole)
    if type(savedRole) == "number" then return ROLE_KEY_BY_ID[savedRole] end
    if ROLE_LABEL_BY_KEY[savedRole] then return savedRole end
    return nil
end

function TP.GetActualRoleKey(playerName, savedRole, unitTag)
    if playerName and playerName ~= "@Missing" then
        unitTag = unitTag or TP.GetUnitTagByName(playerName)
        if unitTag then
            local roleId = TP.GetGroupMemberRole(unitTag)
            local liveRole = ROLE_KEY_BY_ID[roleId]
            if liveRole then return liveRole end
        end
    end
    return savedRoleKey(savedRole)
end

-- One cached lookup per rendered assignment; death is intentionally live.
function TP.GetAssignmentPlayerStatus(name, savedRole)
    if not name or name == "@Missing" then return nil, nil, false, false end
    local player = TP.GetGroupMemberByName(name)
    local role = player and player.role
    role = role or savedRoleKey(savedRole)
    local unitTag = player and player.unitTag
    return unitTag, role, player ~= nil and not player.isOnline,
        unitTag ~= nil and TP.IsGroupMemberDead(unitTag)
end

function TP.GetRoleLabel(roleKey)
    return ROLE_LABEL_BY_KEY[roleKey]
end

function TP.GetRoleLabelForRoleId(roleId)
    local roleKey = ROLE_KEY_BY_ID[roleId]
    return roleKey and ROLE_LABEL_BY_KEY[roleKey] or nil
end

function TP.IsUnitDPS(unitTag)
    return TP.GetGroupMemberRole(unitTag) == LFG_ROLE_DPS
end
