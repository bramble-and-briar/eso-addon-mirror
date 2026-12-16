--[[
    Champion system: star names in constellations and tooltips.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE

local Champion = RuESO:NewModule("champion", {
    options = { OPTION.CHAMPION },
    requiresDatabase = true,
})

local data
local originalTooltipName

local function Mode()
    return RuESO:GetOption(OPTION.CHAMPION)
end

local function Translate(russian, abilityId, mode)
    local english = abilityId and data.Abilities[abilityId]
    return Util.Compose(mode, russian, english)
end

local function BuildOverrides(abilityId, russian)
    local mode = Mode()
    if mode == MODE.RU or not abilityId or abilityId == 0 or not russian or russian == "" then
        return nil
    end
    if not data.Abilities[abilityId] then
        return nil
    end
    local text = Translate(ZO_CachedStrFormat(SI_CHAMPION_STAR_NAME, russian), abilityId, mode)
    return { [SI_ABILITY_TOOLTIP_NAME] = Util.InjectArgument(originalTooltipName, 1, text) }
end

local function HookTooltip(methodName, resolve)
    Hooks.Wrap(ChampionSkillTooltip, methodName, function(original, self, ...)
        return Hooks.WithStrings(BuildOverrides(resolve(...)), original, self, ...)
    end)
end

function Champion:Install()
    data = RuESO.Database:GetData()
    originalTooltipName = GetString(SI_ABILITY_TOOLTIP_NAME)

    -- Star names in the champion window and in gamepad tooltips.
    Hooks.Wrap(ZO_ChampionSkillData, "GetRawName", function(original, self, ...)
        local name = original(self, ...)
        local mode = Mode()
        if mode == MODE.RU or name == nil or name == "" then
            return name
        end
        return Translate(name, GetChampionAbilityId(self.championSkillId), mode)
    end)

    -- Keyboard tooltips.
    HookTooltip("SetChampionSkill", function(championSkillId)
        return GetChampionAbilityId(championSkillId), GetChampionSkillName(championSkillId)
    end)
    HookTooltip("SetAbilityId", function(abilityId)
        return abilityId, GetAbilityName(abilityId)
    end)
end

function Champion:Refresh()
    data = RuESO.Database:GetData()
end
