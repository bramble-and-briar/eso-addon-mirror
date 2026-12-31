local ACUR = AntiquityCurator

-- Reads every antiquity lead the player holds out of the game and flattens it
-- into plain entries the list can sort and filter. Calls the antiquity API
-- directly rather than going through ANTIQUITY_DATA_MANAGER, so nothing here
-- depends on the journal having been opened or on its internals.
local Model = {}
ACUR.Model = Model

-- Parts of an antiquity that never change during a session (name, zone,
-- reward, set membership), read once per id.
local staticCache = {}

--------------------------------------------------------------------------------
-- Rewards
--------------------------------------------------------------------------------

local function DescribeItem(itemLink)
    local itemType = GetItemLinkItemType(itemLink)
    local itemKind = "other"
    if itemType == ITEMTYPE_FURNISHING then
        itemKind = "furnishing"
    elseif itemType == ITEMTYPE_TREASURE then
        itemKind = "treasure"
    elseif itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON then
        itemKind = "gear"
    elseif itemType == ITEMTYPE_RACIAL_STYLE_MOTIF then
        itemKind = "motif"
    elseif itemType == ITEMTYPE_RECIPE then
        itemKind = "recipe"
    end
    return {
        source   = "item",
        itemKind = itemKind,
        mythic   = GetItemLinkDisplayQuality(itemLink) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE,
        name     = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink)),
        link     = itemLink,
        value    = GetItemLinkValue(itemLink, false),
    }
end

-- Turns a reward id into what Classify.RewardKind and the row need.
function Model.DescribeReward(rewardId)
    if not rewardId or rewardId == 0 then
        return { source = "none" }
    end

    local rewardType = GetRewardType(rewardId)
    if rewardType == REWARD_ENTRY_TYPE_ITEM then
        return DescribeItem(GetItemRewardItemLink(rewardId, 1))
    elseif rewardType == REWARD_ENTRY_TYPE_COLLECTIBLE then
        local collectibleId = GetCollectibleRewardCollectibleId(rewardId)
        return {
            source = "collectible",
            name   = zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(collectibleId)),
            collectibleId = collectibleId,
        }
    elseif rewardType == REWARD_ENTRY_TYPE_ADD_CURRENCY then
        local currencyType = GetAddCurrencyRewardInfo(rewardId)
        return { source = "currency", name = GetCurrencyName(currencyType, true, false) }
    elseif rewardType == REWARD_ENTRY_TYPE_REWARD_LIST or rewardType == REWARD_ENTRY_TYPE_CHOICE then
        return { source = "list", name = GetString(SI_ACUR_REWARD_LIST) }
    end
    return { source = "other" }
end

--------------------------------------------------------------------------------
-- Sets
--------------------------------------------------------------------------------

-- The game's own rule (ZO_Antiquity:IsComplete): a fragment counts once it is
-- waiting to be combined, or once recovered if the set cannot be repeated.
local function IsFragmentDone(antiquityId)
    return DoesAntiquityNeedCombination(antiquityId)
        or (GetNumAntiquitiesRecovered(antiquityId) > 0 and not IsAntiquityRepeatable(antiquityId))
end

local function SetProgress(setId)
    local total = GetNumAntiquitySetAntiquities(setId)
    local found = 0
    for index = 1, total do
        if IsFragmentDone(GetAntiquitySetAntiquityId(setId, index)) then
            found = found + 1
        end
    end
    return found, total
end

--------------------------------------------------------------------------------
-- Entries
--------------------------------------------------------------------------------

local function ZoneName(zoneId)
    if zoneId == 0 then
        return GetString(SI_GROUP_FINDER_ENTRY_ANY_ZONE)
    end
    return zo_strformat(SI_ZONE_NAME, GetZoneNameById(zoneId))
end

local function GetStatic(antiquityId)
    local static = staticCache[antiquityId]
    if static then return static end

    local zoneId = GetAntiquityZoneId(antiquityId)
    local setId = GetAntiquitySetId(antiquityId) or 0
    local isFragment = setId ~= 0

    -- A fragment's own reward is empty; what it works towards is the set's.
    -- 0 when there is none.
    local rewardId = isFragment and GetAntiquitySetRewardId(setId) or GetAntiquityRewardId(antiquityId)
    local reward = Model.DescribeReward(rewardId)

    static = {
        antiquityId  = antiquityId,
        name         = zo_strformat(SI_ANTIQUITY_NAME_FORMATTER, GetAntiquityName(antiquityId)),
        icon         = GetAntiquityIcon(antiquityId),
        quality      = GetAntiquityQuality(antiquityId),
        zoneId       = zoneId,
        zoneName     = ZoneName(zoneId),
        requiresLead = DoesAntiquityRequireLead(antiquityId),
        repeatable   = IsAntiquityRepeatable(antiquityId),
        isFragment   = isFragment,
        setId        = setId,
        setName      = isFragment and zo_strformat(SI_ANTIQUITY_SET_NAME_FORMATTER, GetAntiquitySetName(setId)) or "",
        rewardId     = rewardId,
        reward       = reward,
        rewardKind   = ACUR.Classify.RewardKind(reward),
        rewardName   = reward.name or "",
        rewardValue  = reward.value or 0,
    }
    static.rewardOrder = ACUR.Classify.RewardOrder(static.rewardKind)
    staticCache[antiquityId] = static
    return static
end

-- One entry for a held lead: the cached static part plus the progress that
-- moves (time left, digs, times recovered).
local function BuildEntry(antiquityId, now)
    local entry = {}
    for key, value in pairs(GetStatic(antiquityId)) do
        entry[key] = value
    end

    entry.expiresAt, entry.noExpiry = ACUR.Classify.ExpiresAt(now, GetAntiquityLeadTimeRemainingSeconds(antiquityId))
    entry.numRecovered = GetNumAntiquitiesRecovered(antiquityId)
    entry.difficulty   = GetAntiquityDifficulty(antiquityId)
    entry.skillTooLow  = not MeetsAntiquitySkillRequirementsForScrying(antiquityId)
    entry.goalsDone    = GetNumGoalsAchievedForAntiquity(antiquityId)
    entry.goalsTotal   = GetTotalNumGoalsForAntiquity(antiquityId)
    entry.numDigSites  = GetNumAntiquityDigSites(antiquityId)
    entry.loreFound    = GetNumAntiquityLoreEntriesAcquired(antiquityId)
    entry.loreTotal    = GetNumAntiquityLoreEntries(antiquityId)

    if entry.isFragment then
        entry.setFound, entry.setTotal = SetProgress(entry.setId)
    end

    return entry
end

-- Every antiquity the player holds a lead for, unsorted.
function Model.BuildLeads()
    local now = GetTimeStamp()
    local leads = {}
    local antiquityId = GetNextAntiquityId()
    while antiquityId do
        if DoesAntiquityHaveLead(antiquityId) then
            table.insert(leads, BuildEntry(antiquityId, now))
        end
        antiquityId = GetNextAntiquityId(antiquityId)
    end
    return leads
end

function Model.CurrentZoneId()
    return ZO_ExplorationUtils_GetPlayerCurrentZoneId()
end
