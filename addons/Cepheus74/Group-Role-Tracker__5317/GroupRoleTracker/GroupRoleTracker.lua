local ADDON_NAME = "GroupRoleTracker"

local ROLE_LABELS = {
    [LFG_ROLE_TANK]    = "|c4A90E2Tank|r",
    [LFG_ROLE_HEAL]    = "|c50E3C2Healer|r",
    [LFG_ROLE_DPS]     = "|cE35050DPS|r",
    [LFG_ROLE_INVALID] = "|c9B9B9BNone|r",
}

local playerRoles = {}

local function FormatName(unitTag, fallbackCharName, fallbackDisplayName)
    local charName = zo_strformat("<<1>>", GetUnitName(unitTag) ~= "" and GetUnitName(unitTag) or fallbackCharName or "Unknown")
    local displayName = GetUnitDisplayName(unitTag)
    if displayName == "" then displayName = fallbackDisplayName end
    if displayName and displayName ~= "" then
        return string.format("%s (%s)", charName, displayName)
    end
    return charName
end

local function SyncRoster()
    ZO_ClearTable(playerRoles)
    local size = GetGroupSize()
    for i = 1, size do
        local unitTag = GetGroupUnitTagByIndex(i)
        if unitTag and DoesUnitExist(unitTag) then
            local displayName = GetUnitDisplayName(unitTag)
            local key = (displayName ~= "" and displayName) or GetUnitName(unitTag)
            playerRoles[key] = GetGroupMemberSelectedRole(unitTag)
        end
    end
end

local function OnGroupMemberJoined(_, characterName, displayName, isLocalPlayer)
    -- Delay slightly so GetGroupMemberSelectedRole resolves for the newly joined unitTag
    zo_callLater(function()
        local size = GetGroupSize()
        for i = 1, size do
            local unitTag = GetGroupUnitTagByIndex(i)
            if unitTag and DoesUnitExist(unitTag) then
                local uDisplay = GetUnitDisplayName(unitTag)
                local uChar = GetUnitName(unitTag)
                if (displayName ~= "" and uDisplay == displayName) or (uChar == characterName) then
                    local role = GetGroupMemberSelectedRole(unitTag)
                    local key = (uDisplay ~= "" and uDisplay) or uChar
                    playerRoles[key] = role
                    local nameStr = FormatName(unitTag, characterName, displayName)
                    local roleStr = ROLE_LABELS[role] or ROLE_LABELS[LFG_ROLE_INVALID]
                    d(string.format("|cFFD700[Group]|r %s joined as %s", nameStr, roleStr))
                    return
                end
            end
        end
    end, 250)
end

local function OnGroupMemberLeft(_, characterName, reason, isLocalPlayer, wasLeader, displayName)
    local key = (displayName ~= "" and displayName) or characterName
    playerRoles[key] = nil
    local charFormatted = zo_strformat("<<1>>", characterName)
    local nameStr = (displayName and displayName ~= "") and string.format("%s (%s)", charFormatted, displayName) or charFormatted
    d(string.format("|cFFD700[Group]|r %s left the group.", nameStr))
end

local function OnGroupMemberRoleChanged(_, unitTag, newRole)
    if not unitTag or not DoesUnitExist(unitTag) then return end
    local displayName = GetUnitDisplayName(unitTag)
    local charName = GetUnitName(unitTag)
    local key = (displayName ~= "" and displayName) or charName

    local oldRole = playerRoles[key]
    if oldRole == newRole then return end
    playerRoles[key] = newRole

    local nameStr = FormatName(unitTag, charName, displayName)
    local newRoleStr = ROLE_LABELS[newRole] or ROLE_LABELS[LFG_ROLE_INVALID]

    if oldRole ~= nil then
        local oldRoleStr = ROLE_LABELS[oldRole] or ROLE_LABELS[LFG_ROLE_INVALID]
        d(string.format("|cFFD700[Group]|r %s changed role: %s -> %s", nameStr, oldRoleStr, newRoleStr))
    else
        d(string.format("|cFFD700[Group]|r %s set role to %s", nameStr, newRoleStr))
    end
end

local function OnPlayerActivated()
    SyncRoster()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_JOINED, OnGroupMemberJoined)
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_LEFT, OnGroupMemberLeft)
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_ROLE_CHANGED, OnGroupMemberRoleChanged)