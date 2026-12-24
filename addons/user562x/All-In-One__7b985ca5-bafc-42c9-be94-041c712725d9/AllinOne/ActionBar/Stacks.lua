local ME = AllinOne
local AB = ME.ActionBar
local Shared = AB.share

--------------------------------------------------
-- Stacks
--------------------------------------------------
local GRIM_FOCUS      = 61902
local MERCILESS       = 61919
local RELENTLESS      = 61927
local LEECHING        = 36908
local BOUND_ARMAMENTS = 24165
local MOLTEN_WHIP     = 20805
local FLAME_SKULL     = 114108
local VENOM_SKULL     = 117624
local RICOCHET_SKULL  = 117637

local STACK_BUFFS = {
    [122585] = GRIM_FOCUS,
    [122586] = MERCILESS,
    [122587] = RELENTLESS,
    [215672] = LEECHING,
    [203447] = BOUND_ARMAMENTS,
    [122658] = MOLTEN_WHIP,
    [114131] = FLAME_SKULL,
    [117625] = VENOM_SKULL,
    [117638] = RICOCHET_SKULL,
}

local PROC_SKILLS = {
    [61907]  = GRIM_FOCUS,
    [61930]  = MERCILESS,
    [61932]  = RELENTLESS,
    [123683] = FLAME_SKULL,
    [123685] = FLAME_SKULL,
    [123699] = VENOM_SKULL,
    [123704] = VENOM_SKULL,
    [123718] = RICOCHET_SKULL,
    [123719] = RICOCHET_SKULL,
}

local STACK_SKILLS = {}
for _, skill in pairs(STACK_BUFFS) do STACK_SKILLS[skill] = skill end
for proc, skill in pairs(PROC_SKILLS) do STACK_SKILLS[proc] = skill end

local counts = {}

local function BaseSkill(abilityId)
    local skillType, lineIndex, skillIndex, morph = GetSpecificSkillAbilityKeysByAbilityId(abilityId)
    if not skillType or skillType == 0 or not morph then return nil end
    local progressionId = GetProgressionSkillProgressionId(skillType, lineIndex, skillIndex)
    if not progressionId or progressionId == 0 then return nil end
    return GetProgressionSkillMorphSlotAbilityId(progressionId, morph)
end

function Shared.StackSkill(slotIndex, hotbar)
    if GetSlotType(slotIndex, hotbar) ~= ACTION_TYPE_ABILITY then return nil end
    local abilityId = GetSlotBoundId(slotIndex, hotbar)
    if not abilityId or abilityId == 0 then return nil end
    local skill = STACK_SKILLS[abilityId]
    if skill then return skill end
    local base = BaseSkill(abilityId)
    return base and STACK_SKILLS[base] or nil
end

function Shared.StackCount(skill)
    return skill and counts[skill] or 0
end

function AB:ScanStacks()
    for skill in pairs(counts) do counts[skill] = nil end
    for i = 1, GetNumBuffs("player") do
        local _, _, _, _, stackCount, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        local skill = STACK_BUFFS[abilityId]
        if skill then counts[skill] = zo_max(counts[skill] or 0, stackCount or 0) end
    end
end

function AB:OnStacksChanged(changeType, stackCount, abilityId)
    local skill = STACK_BUFFS[abilityId]
    if not skill then return end
    if changeType == EFFECT_RESULT_FADED then
        self:ScanStacks()
    else
        counts[skill] = stackCount or 0
    end
end
