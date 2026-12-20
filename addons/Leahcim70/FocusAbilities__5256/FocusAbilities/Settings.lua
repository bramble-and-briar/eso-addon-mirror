local FA = FocusAbilities
local L = FA.L

local panel
local skillControls = {} -- { reference, barNumber, bar, slotIndex }

-- Verhalten pro Fertigkeit. Jeder Modus außer "Vor Ablauf erneuern" hat eine eigene Tabelle in den Einstellungen.
local MODE_BEFORE = "before"
local MODES =
{
    { key = MODE_BEFORE,    name = L.modeBefore },
    { key = "afterExpiry",  name = L.modeAfter },
    { key = "prebuff",      name = L.modePrebuff },
    { key = "alwaysOn",     name = L.modeAlways },
    { key = "atCrux",       name = L.modeCrux },
    { key = "atProc",       name = L.modeProc },
    { key = "atExecute",    name = L.modeExecute },
    { key = "situational",  name = L.modeSituational },
    { key = "hidden",       name = L.modeOff },
}

local function GetMode(abilityId)
    for _, mode in ipairs(MODES) do
        if mode.key ~= MODE_BEFORE and FA.sv[mode.key][abilityId] then
            return mode.key
        end
    end
    return MODE_BEFORE
end

local function SetMode(abilityId, value)
    for _, mode in ipairs(MODES) do
        if mode.key ~= MODE_BEFORE then
            FA.sv[mode.key][abilityId] = (mode.key == value) or nil
        end
    end
end

local function GetSkillLabel(barNumber, bar, slotIndex)
    local position = slotIndex == FA.ULT_SLOT and L.ultimate or string.format(L.slot, slotIndex - FA.FIRST_SLOT + 1)
    local abilityId = FA.GetSlotAbilityId(slotIndex, bar)
    local abilityName = abilityId ~= 0 and zo_strformat("<<C:1>>", GetAbilityName(abilityId)) or ("|c808080" .. L.empty .. "|r")
    return string.format(L.skillLabel, barNumber, position, abilityName)
end

local function RefreshSkillLabels()
    for _, entry in ipairs(skillControls) do
        local control = _G[entry.reference]
        if control and control.label then
            control.label:SetText(GetSkillLabel(entry.barNumber, entry.bar, entry.slotIndex))
        end
    end
end

-- Name und Tooltip kommen aus den Sprachtexten: L[key] und L[key .. "Tip"]
local function Slider(key, min, max, step)
    return
    {
        type = "slider",
        name = L[key],
        tooltip = L[key .. "Tip"],
        min = min,
        max = max,
        step = step or 1,
        getFunc = function() return FA.sv[key] end,
        setFunc = function(value)
            FA.sv[key] = value
            FA.Refresh()
        end,
        default = FA.defaults[key],
    }
end

local function Checkbox(key)
    return
    {
        type = "checkbox",
        name = L[key],
        tooltip = L[key .. "Tip"],
        getFunc = function() return FA.sv[key] end,
        setFunc = function(value)
            FA.sv[key] = value
            FA.Refresh()
        end,
        default = FA.defaults[key],
    }
end

-- Eine Einstellung je Slot: das Verhalten der dort liegenden Fertigkeit
local function AddSkillOptions(options, barNumber, bar, slotIndex)
    local reference = string.format("FocusAbilitiesSkillMode_%d_%d", barNumber, slotIndex)
    skillControls[#skillControls + 1] =
    {
        reference = reference,
        barNumber = barNumber,
        bar = bar,
        slotIndex = slotIndex,
    }

    local function GetId()
        return FA.GetSlotAbilityId(slotIndex, bar)
    end

    local choices, choicesValues = {}, {}
    for i, mode in ipairs(MODES) do
        choices[i], choicesValues[i] = mode.name, mode.key
    end

    options[#options + 1] =
    {
        type = "dropdown",
        name = GetSkillLabel(barNumber, bar, slotIndex),
        reference = reference,
        choices = choices,
        choicesValues = choicesValues,
        getFunc = function()
            local abilityId = GetId()
            return abilityId ~= 0 and GetMode(abilityId) or "hidden"
        end,
        setFunc = function(value)
            local abilityId = GetId()
            if abilityId == 0 then return end
            SetMode(abilityId, value)
            FA.Refresh()
        end,
        disabled = function() return GetId() == 0 end,
        default = MODE_BEFORE,
    }
end

function FA.OpenSettings()
    if panel then
        LibAddonMenu2:OpenToPanel(panel)
    end
end

function FA.InitSettings()
    local LAM = LibAddonMenu2

    panel = LAM:RegisterAddonPanel("FocusAbilitiesOptions",
    {
        type = "panel",
        name = "FocusAbilities",
        displayName = "FocusAbilities",
        author = "@leahciM70",
        version = FA.version,
        slashCommand = "/focusabilitiessettings",
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local options =
    {
        { type = "description", text = L.intro },

        { type = "header", name = L.headerPosition },
        {
            type = "checkbox",
            name = L.unlock,
            tooltip = L.unlockTip,
            getFunc = function() return FA.IsUnlocked() end,
            setFunc = function(value) FA.SetUnlocked(value) end,
        },
        {
            type = "button",
            name = L.resetPosition,
            func = function() FA.ResetPosition() end,
            width = "half",
        },
        Slider("iconSize", 32, 128),
        Slider("arcAngle", 30, 180, 5),
        Checkbox("follow3d"),
        Slider("radius3d", 0.5, 6, 0.1),
        Slider("height3d", 0, 3, 0.1),
        Slider("radius", 100, 600, 10),
        Slider("tilt", 0, 100, 5),
        Slider("dotSize", 10, 40),

        { type = "header", name = L.headerDisplay },
        Slider("iconAlpha", 0, 100, 5),
        Slider("iconAlphaCombat", 0, 100, 5),
        Slider("shadowStrength", 0, 100, 5),
        Checkbox("showBackBar"),
        Checkbox("backBarIcons"),
        Checkbox("showUltimate"),
        Checkbox("showUltReady"),
        Checkbox("showPotion"),
        Checkbox("hideOutOfCombat"),
        Checkbox("hideActionBar"),

        { type = "header", name = L.headerHints },
        Checkbox("showDot"),
        Checkbox("dotCombatOnly"),
        Checkbox("highlightNext"),
        Checkbox("pulse"),
        Slider("leadActive", 0, 6, 0.5),
        Slider("leadOther", 0, 6, 0.5),
        Slider("executeThreshold", 5, 60, 5),
        Checkbox("showNumbers"),
        Checkbox("showDecimals"),
        Checkbox("useFallback"),

        { type = "header", name = L.headerSkills },
        { type = "description", text = L.skillsIntro },
    }

    for barNumber, bar in ipairs(FA.BARS) do
        for slotIndex = FA.FIRST_SLOT, FA.ULT_SLOT do
            AddSkillOptions(options, barNumber, bar, slotIndex)
        end
    end

    LAM:RegisterOptionControls("FocusAbilitiesOptions", options)

    local function OnPanelEvent(eventPanel)
        if eventPanel == panel then
            RefreshSkillLabels()
        end
    end
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", OnPanelEvent)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", OnPanelEvent)
end
