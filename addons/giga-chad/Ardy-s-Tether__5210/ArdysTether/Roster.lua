ArdysTether = ArdysTether or {}
local AT = ArdysTether

-- Who's in the group right now, looked up by @account (tethers) or character name (Guard)
AT.roster = { byAccount = {}, byCharacter = {} }

local RESCAN_COOLDOWN_MS = 250
local lastScanMs = -RESCAN_COOLDOWN_MS

function AT.RebuildRoster()
    lastScanMs = GetFrameTimeMilliseconds()
    local byAccount, byCharacter = {}, {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") then
            local account = GetUnitDisplayName(tag)
            if account and account ~= "" then
                byAccount[account] = tag
            end
            byCharacter[GetRawUnitName(tag)] = tag
        end
    end
    AT.roster.byAccount = byAccount
    AT.roster.byCharacter = byCharacter
end

-- "" = no tether, "companion" = your companion, otherwise an @account name
function AT.ResolveTarget(target)
    if target == nil or target == "" then return nil end
    if target == "companion" then
        return DoesUnitExist("companion") and "companion" or nil
    end
    local tag = AT.roster.byAccount[target]

    -- Group slots can get reshuffled (zoning, reconnects) without the game saying so.
    -- If the slot we remembered no longer holds this person, look again.
    if not tag or GetUnitDisplayName(tag) ~= target then
        if GetFrameTimeMilliseconds() - lastScanMs >= RESCAN_COOLDOWN_MS then
            AT.RebuildRoster()
            tag = AT.roster.byAccount[target]
        end
    end

    if tag and DoesUnitExist(tag) and GetUnitDisplayName(tag) == target then
        return tag
    end
    return nil
end

local function OnGroupChanged()
    AT.RebuildRoster()
    AT.RefreshTargetLists()
    AT.RefreshLoop()
end

function AT.InitRoster()
    local name = AT.NAME .. "Roster"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUP_MEMBER_JOINED, OnGroupChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUP_MEMBER_LEFT, OnGroupChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUP_UPDATE, OnGroupChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, OnGroupChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUP_MEMBER_CONNECTED_STATUS, OnGroupChanged)

    -- A group member appearing or vanishing (coming into the instance, zoning out)
    EVENT_MANAGER:RegisterForEvent(name .. "Created", EVENT_UNIT_CREATED, OnGroupChanged)
    EVENT_MANAGER:AddFilterForEvent(name .. "Created", EVENT_UNIT_CREATED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    EVENT_MANAGER:RegisterForEvent(name .. "Destroyed", EVENT_UNIT_DESTROYED, OnGroupChanged)
    EVENT_MANAGER:AddFilterForEvent(name .. "Destroyed", EVENT_UNIT_DESTROYED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    AT.RebuildRoster()
end
