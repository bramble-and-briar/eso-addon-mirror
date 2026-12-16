--[[
    Ability names: skills window (keyboard and gamepad), purchase and morph
    dialogs, skill advisor, companion abilities, tooltips.

    The whole skills UI gets names through
    ZO_SkillProgressionData_Base:GetName, so a single class-level hook is
    enough. Native keyboard tooltips are handled by temporarily overriding
    game strings.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE

local Abilities = RuESO:NewModule("abilities", {
    options = { OPTION.ABILITIES_MENU, OPTION.ABILITIES_TOOLTIP },
    requiresDatabase = true,
})

local data
local craftAbilities
local originalStrings = {}

-- Mode temporarily in effect inside gamepad tooltips.
local contextMode

-- English ability name or nil.
function Abilities.Lookup(abilityId, russianName)
    local key = Util.Key(russianName)
    local english = key and craftAbilities[key]
    if english then
        return english
    end
    return abilityId and data.Abilities[abilityId]
end

---------------------------------------------------------------------------
-- Skills menu
---------------------------------------------------------------------------

local function InstallMenuHooks()
    Hooks.Wrap(ZO_SkillProgressionData_Base, "GetName", function(original, self, ...)
        local name = original(self, ...)
        local mode = contextMode or RuESO:GetOption(OPTION.ABILITIES_MENU)
        if mode == MODE.RU or name == nil or name == "" then
            return name
        end
        local english = Abilities.Lookup(self:GetAbilityId(), name)
        if not english then
            return name
        end
        -- Raw names may carry grammar markers ("Name^Mn{1}"). They must be
        -- stripped before composing, or the caller's formatter cuts the
        -- combined string at the marker.
        return Util.Compose(mode, Util.Display(name, SI_ABILITY_NAME), english)
    end)
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------

local function BuildOverrides(abilityId)
    local mode = RuESO:GetOption(OPTION.ABILITIES_TOOLTIP)
    if mode == MODE.RU or not abilityId or abilityId == 0 then
        return nil
    end
    local russian = GetAbilityName(abilityId)
    local english = Abilities.Lookup(abilityId, russian)
    if not english then
        return nil
    end
    local text = Util.Compose(mode, ZO_CachedStrFormat(SI_ABILITY_NAME, russian), english)
    return {
        [SI_ABILITY_NAME_AND_RANK] = Util.InjectArgument(originalStrings[SI_ABILITY_NAME_AND_RANK], 1, text),
        [SI_ABILITY_TOOLTIP_NAME] = Util.InjectArgument(originalStrings[SI_ABILITY_TOOLTIP_NAME], 1, text),
    }
end

local ACTIVE_SKILL_OVERRIDE_ABILITY_ARG = 14

local ABILITY_RESOLVERS = {
    SetActiveSkill = function(...)
        local overrideAbilityId = select(ACTIVE_SKILL_OVERRIDE_ABILITY_ARG, ...)
        if overrideAbilityId and overrideAbilityId ~= 0 then
            return overrideAbilityId
        end
        local skillType, skillLineIndex, skillIndex, morphSlot = ...
        return GetSpecificSkillAbilityInfo(skillType, skillLineIndex, skillIndex, morphSlot, 1)
    end,
    SetPassiveSkill = function(skillType, skillLineIndex, skillIndex, rank)
        return GetSpecificSkillAbilityInfo(skillType, skillLineIndex, skillIndex, 0, rank)
    end,
    SetSkillAbility = function(skillType, skillLineIndex, skillIndex)
        return GetSpecificSkillAbilityInfo(skillType, skillLineIndex, skillIndex, 0, 1)
    end,
    SetCompanionSkill = function(abilityId)
        return abilityId
    end,
    SetAbilityId = function(abilityId)
        return abilityId
    end,
}

local function InstallTooltipHooks()
    for methodName, resolver in pairs(ABILITY_RESOLVERS) do
        Hooks.Wrap(SkillTooltip, methodName, function(original, self, ...)
            return Hooks.WithStrings(BuildOverrides(resolver(...)), original, self, ...)
        end)
    end

    -- Gamepad tooltips take the name from GetName: while they are being built,
    -- the tooltip mode applies instead of the menu mode.
    local function EnterTooltipMode()
        local previous = contextMode
        contextMode = RuESO:GetOption(OPTION.ABILITIES_TOOLTIP)
        return previous
    end
    local function LeaveTooltipMode(previous)
        contextMode = previous
    end
    -- These layouts title the tooltip with ZO_CachedStrFormat(..., GetAbilityName(id)),
    -- where a string override would be cached. GetAbilityName returns the
    -- composed name for that ability instead, other ids go to the previous one.
    local rawGetAbilityName = RuESO.Raw.GetAbilityName

    local function ComposeTitle(mode, abilityId)
        local russian = rawGetAbilityName(abilityId)
        local english = Abilities.Lookup(abilityId, russian)
        return english and Util.Compose(mode, Util.Display(russian, SI_ABILITY_NAME), english)
    end

    local function SwapAbilityName(abilityId)
        -- The title is composed before any state changes, so an error here
        -- leaves nothing to restore.
        local mode = RuESO:GetOption(OPTION.ABILITIES_TOOLTIP)
        local composed = mode ~= MODE.RU and abilityId and abilityId ~= 0 and ComposeTitle(mode, abilityId)
        local state = { mode = EnterTooltipMode() }
        if composed then
            local previous = GetAbilityName
            state.getAbilityName = previous
            GetAbilityName = function(id, ...)
                if id == abilityId then
                    return composed
                end
                return previous(id, ...)
            end
        end
        return state
    end
    local function EnterAbilityTooltip(_, abilityId)
        return SwapAbilityName(abilityId)
    end
    local function EnterCompanionTooltip(_, progressionData)
        return SwapAbilityName(progressionData:GetAbilityId())
    end
    local function LeaveAbilityTooltip(state)
        -- Restored only if swapped, so a replacement made by another add-on
        -- in the meantime is kept.
        if state.getAbilityName then
            GetAbilityName = state.getAbilityName
        end
        LeaveTooltipMode(state.mode)
    end

    -- The left dialog tooltip shows the morph choice dialog.
    for _, tooltipType in ipairs({ GAMEPAD_LEFT_TOOLTIP, GAMEPAD_RIGHT_TOOLTIP, GAMEPAD_MOVABLE_TOOLTIP, GAMEPAD_LEFT_DIALOG_TOOLTIP }) do
        local tooltip = GAMEPAD_TOOLTIPS:GetTooltip(tooltipType)
        Hooks.Around(tooltip, "LayoutSkillProgression", EnterTooltipMode, LeaveTooltipMode)
        Hooks.Around(tooltip, "LayoutAbilityWithSkillProgressionData", EnterAbilityTooltip, LeaveAbilityTooltip)
        Hooks.Around(tooltip, "LayoutSimpleAbility", EnterAbilityTooltip, LeaveAbilityTooltip)
        Hooks.Around(tooltip, "LayoutCompanionSkillProgression", EnterCompanionTooltip, LeaveAbilityTooltip)
    end
end

---------------------------------------------------------------------------
-- Module
---------------------------------------------------------------------------

local function RefreshUserInterface()
    -- Keyboard only.
    if SKILLS_WINDOW then
        SKILLS_WINDOW:RebuildSkillLineList()
    end
    -- As the game does: without an active companion there is nothing to build.
    if AreCompanionSkillsInitialized() then
        COMPANION_SKILLS_DATA_MANAGER:RebuildSkillsData()
    end
end

function Abilities:Install()
    data = RuESO.Database:GetData()
    craftAbilities = RuESO.Static.GetCraftAbilities()
    originalStrings[SI_ABILITY_NAME_AND_RANK] = GetString(SI_ABILITY_NAME_AND_RANK)
    originalStrings[SI_ABILITY_TOOLTIP_NAME] = GetString(SI_ABILITY_TOOLTIP_NAME)

    InstallMenuHooks()
    InstallTooltipHooks()
end

function Abilities:Refresh(key)
    data = RuESO.Database:GetData()
    if key == OPTION.ABILITIES_MENU then
        RefreshUserInterface()
    end
end
