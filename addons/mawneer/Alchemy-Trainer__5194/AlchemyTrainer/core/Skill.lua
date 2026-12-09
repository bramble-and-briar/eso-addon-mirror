-- Skill line progress, passive breakpoints and skill-point spending, read from the game.
-- Nothing here is hard-coded per patch: the XP of every rank and the line rank that unlocks each
-- passive rank come from the API.

local NS = TrainerCore_Target
NS.Skill = NS.Skill or {}
local Skill = NS.Skill

local RANK_LIMIT = 60 -- safety bound when probing rank XP; crafting lines stop at 50

function Skill.IsReady()
    return SKILLS_DATA_MANAGER ~= nil and SKILLS_DATA_MANAGER:IsDataReady()
end

function Skill.LineData()
    if not Skill.IsReady() then return nil end
    return SKILLS_DATA_MANAGER:GetCraftingSkillLineData(NS.craftingType)
end

-- { rank, xp, maxRank, rankStartXP = { [r] = cumulative XP }, skillType, lineIndex, name }
function Skill.Progress()
    local line = Skill.LineData()
    if not line then return nil end
    local skillType, lineIndex = line:GetIndices()
    local _, _, currentXP = GetSkillLineXPInfo(skillType, lineIndex)
    local starts, maxRank = {}, 0
    -- The top rank has no extents of its own (there is no next rank): it starts where the rank
    -- below it ends, so read both values of every rank.
    for r = 1, RANK_LIMIT do
        local startXP, nextRankStartXP = GetSkillLineRankXPExtents(skillType, lineIndex, r)
        if startXP == nil then break end
        starts[r] = startXP
        maxRank = math.max(maxRank, r)
        if nextRankStartXP and nextRankStartXP > startXP then
            starts[r + 1] = nextRankStartXP
            maxRank = math.max(maxRank, r + 1)
        end
    end
    return {
        rank = line:GetCurrentRank(), xp = currentXP or 0, maxRank = maxRank, rankStartXP = starts,
        skillType = skillType, lineIndex = lineIndex, name = line:GetName(),
    }
end

function Skill.SkillDataForAbility(abilityId)
    if not (abilityId and abilityId ~= 0 and Skill.IsReady()) then return nil end
    local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
    return progression and progression:GetSkillData() or nil
end

-- Planner-ready description of a passive:
-- { key, name, purchased, level, ranks = { [k] = { lineRank, cost, abilityId } }, skillData }
-- bonusType: the NON_COMBAT_BONUS_* the passive raises (its effective level), or nil.
function Skill.Passive(key, skillData, bonusType)
    if not skillData then return nil end
    local purchased = skillData:IsPurchased() and skillData:GetCurrentRank() or 0
    local ranks = {}
    local cost = skillData:GetSkillPointCostMultiplier() or 1
    for r = 1, skillData:GetNumRanks() do
        local rd = skillData:GetRankData(r)
        if rd then
            ranks[r] = { lineRank = rd:GetLineRankNeededToUnlock(), cost = cost, abilityId = rd:GetAbilityId() }
        end
    end
    local level = purchased
    if bonusType then level = math.max(level, GetNonCombatBonus(bonusType) or 0) end
    local first = skillData:GetRankData(1)
    local name = first and first:GetFormattedName() or key
    if zo_strformat then name = zo_strformat("<<1>>", name) end
    return {
        key = key, name = name, purchased = purchased, level = level, ranks = ranks,
        skillData = skillData, numRanks = skillData:GetNumRanks(),
    }
end

-- Spends one point on the next rank of a passive through ZOS's own allocator. In the default
-- purchase-only mode ZOS sends the change to the server on the next frame. Returns ok, reason.
function Skill.BuyNextRank(skillData)
    local manager = SKILLS_AND_ACTION_BAR_MANAGER
    if not (manager and skillData) then return false, "skills are not loaded" end
    if manager:GetSkillPointAllocationMode() ~= SKILL_POINT_ALLOCATION_MODE_PURCHASE_ONLY then
        return false, "a skill respec is in progress"
    end
    if manager:HasAnyPendingChanges() then return false, "other skill changes are pending" end
    if IsUnitInCombat and IsUnitInCombat("player") then return false, "in combat" end
    local allocator = skillData:GetPointAllocator()
    if not allocator then return false, "no allocator" end
    if allocator:CanPurchase() then
        allocator:Purchase()
        return true
    elseif allocator:CanIncreaseRank() then
        allocator:IncreaseRank()
        return true
    end
    if GetAvailableSkillPoints() < (skillData:GetSkillPointCostMultiplier() or 1) then
        return false, "no skill points available"
    end
    return false, "the next rank is not unlocked yet"
end

-- Breakpoint table for /<cmd> dump.
function Skill.DescribePassive(p)
    local parts = {}
    for k = 1, p.numRanks or #p.ranks do
        local r = p.ranks[k]
        if r then parts[#parts + 1] = string.format("%d@%d", k, r.lineRank or -1) end
    end
    return string.format("%s: bought %d, level %d; rank@line rank %s", p.name, p.purchased, p.level, table.concat(parts, " "))
end
