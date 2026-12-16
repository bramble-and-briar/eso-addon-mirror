ArdysTether = ArdysTether or {}
local AT = ArdysTether

local NO_ONE = "Nobody"
local COMPANION = "My companion"

-- Dropdown data for each tether slot, kept so the lists can be refreshed
local targetDropdowns = {}

local function TargetChoices(currentTarget)
    local labels, values = { NO_ONE }, { "" }
    local found = (currentTarget == "" or currentTarget == "companion")

    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") then
            local account = GetUnitDisplayName(tag)
            if account and account ~= "" then
                local character = zo_strformat(SI_UNIT_NAME, GetUnitName(tag))
                labels[#labels + 1] = account .. "  |c999999" .. character .. "|r"
                values[#values + 1] = account
                if account == currentTarget then found = true end
            end
        end
    end

    labels[#labels + 1] = COMPANION
    values[#values + 1] = "companion"

    -- Keep a saved pick visible while that person is out of the group
    if not found then
        labels[#labels + 1] = currentTarget .. "  |c999999(not grouped)|r"
        values[#values + 1] = currentTarget
    end

    return labels, values
end

function AT.RefreshTargetLists()
    if not AT.sv then return end
    for slot, data in pairs(targetDropdowns) do
        local labels, values = TargetChoices(AT.sv.tethers[slot].target)
        data.choices, data.choicesValues = labels, values
        local control = _G[data.reference]
        if control and control.UpdateChoices then
            control:UpdateChoices(labels, values)
            if control.UpdateValue then control:UpdateValue() end
        end
    end
end

local function ColourOption(name, tooltip, getTable, setTable, disabled, default)
    return {
        type = "colorpicker",
        name = name,
        tooltip = tooltip,
        getFunc = function() local c = getTable() return c[1], c[2], c[3] end,
        setFunc = function(r, g, b) setTable({ r, g, b }) end,
        disabled = disabled,
        default = { r = default[1], g = default[2], b = default[3] },
    }
end

local function TetherSubmenu(slot)
    local defaults = AT.DEFAULTS.tethers[slot]
    local function saved() return AT.sv.tethers[slot] end

    local dropdown = {
        type = "dropdown",
        name = "Tether to",
        tooltip = "Who this tether connects you to. The list updates as people join and leave the group.",
        choices = { NO_ONE },
        choicesValues = { "" },
        scrollable = true,
        getFunc = function() return saved().target end,
        setFunc = function(value)
            saved().target = value
            AT.RefreshLoop()
        end,
        default = "",
        reference = "ArdysTetherTargetSlot" .. slot,
    }
    targetDropdowns[slot] = dropdown

    return {
        type = "submenu",
        name = "Tether " .. slot,
        controls = {
            dropdown,
            ColourOption("Color", "Color of this tether",
                function() return saved().colour end,
                function(c) saved().colour = c end,
                function() return saved().rainbow end,
                defaults.colour),
            {
                type = "checkbox",
                name = "Rainbow",
                tooltip = "Cycle this tether through every color",
                getFunc = function() return saved().rainbow end,
                setFunc = function(value) saved().rainbow = value end,
                default = false,
            },
        },
    }
end

function AT.InitMenu()
    local LAM = LibAddonMenu2

    local d = AT.DEFAULTS
    local sv = function() return AT.sv end

    local options = {
        {
            type = "description",
            text = "Glowing beams from you to up to " .. AT.MAX_TETHERS .. " group members, each in its own color. Type |cFFFFFF/tether clear|r to drop them all.",
        },

        {
            type = "checkbox",
            name = "Use account-wide settings",
            tooltip = "On by default: every character on this account shares the same tethers, colors and options (kept separately for each server). Turn off to give this character its own settings.",
            getFunc = function() return AT.characterSV.useAccountWide end,
            setFunc = function(value) AT.SetAccountWide(value) end,
            default = true,
        },

        { type = "header", name = "Tethers" },
    }
    for slot = 1, AT.MAX_TETHERS do
        options[#options + 1] = TetherSubmenu(slot)
    end
    options[#options + 1] = {
        type = "button",
        name = "Clear all",
        tooltip = "Remove every tether",
        func = function() AT.ClearAllTethers() end,
        width = "half",
    }

    local look = {
        { type = "header", name = "Look" },
        {
            type = "slider",
            name = "Beam width (cm)",
            tooltip = "How wide the beam is, glow included",
            min = 5, max = 250, step = 5,
            getFunc = function() return sv().beamWidth end,
            setFunc = function(value) sv().beamWidth = value end,
            default = d.beamWidth,
        },
        {
            type = "slider",
            name = "Max tether length (m)",
            tooltip = "Tethers only draw to people within this distance. 150 m covers a whole keep fight without long beams crossing your screen; raise it if you want a pointer to groupmates across Cyrodiil.",
            min = 25, max = 1000, step = 25,
            getFunc = function() return sv().maxLength end,
            setFunc = function(value) sv().maxLength = value end,
            default = d.maxLength,
        },
        {
            type = "slider",
            name = "Height (m)",
            tooltip = "How high above the ground the tether runs",
            min = 0, max = 3, step = 0.1, decimals = 1,
            getFunc = function() return sv().height end,
            setFunc = function(value) sv().height = value end,
            default = d.height,
        },
        {
            type = "slider",
            name = "Opacity",
            min = 5, max = 100, step = 1,
            getFunc = function() return zo_round(sv().alpha * 100) end,
            setFunc = function(value) sv().alpha = value / 100 end,
            default = d.alpha * 100,
        },
        {
            type = "checkbox",
            name = "Hide behind walls",
            tooltip = "Tethers are hidden behind scenery and characters instead of always showing on top",
            warning = "Needs SubSampling set to High in your video settings",
            getFunc = function() return sv().depthBuffer end,
            setFunc = function(value) sv().depthBuffer = value end,
            default = d.depthBuffer,
        },

        { type = "header", name = "Guard" },
        {
            type = "checkbox",
            name = "Guard tether",
            tooltip = "On by default. While you're Guarding someone or someone is Guarding you, a tether in the Guard color links you to them (it replaces their regular tether if they have one) and disappears when Guard ends",
            getFunc = function() return sv().guard.enabled end,
            setFunc = function(value)
                sv().guard.enabled = value
                if not value then AT.EndGuard() end
                AT.RefreshLoop()
            end,
            default = d.guard.enabled,
        },
        ColourOption("Guard color", "Color of the Guard tether while you're in a safe range",
            function() return sv().guard.colour end,
            function(c) sv().guard.colour = c end,
            function() return not sv().guard.enabled end,
            d.guard.colour),
        {
            type = "checkbox",
            name = "Guard alerts",
            tooltip = "On-screen messages: \"Guard Initiated\" when you Guard someone or \"Guard Received\" when someone Guards you in green, and \"Guard Broken\" or \"Guard Out of Range\" in red when it drops",
            getFunc = function() return sv().guard.alert end,
            setFunc = function(value) sv().guard.alert = value end,
            disabled = function() return not sv().guard.enabled end,
            default = d.guard.alert,
        },
        {
            type = "checkbox",
            name = "Range warning",
            tooltip = "The Guard tether turns yellow at 9 m and red at 12 m, before Guard breaks at 15 m",
            getFunc = function() return sv().guard.fade end,
            setFunc = function(value) sv().guard.fade = value end,
            disabled = function() return not sv().guard.enabled end,
            default = d.guard.fade,
        },

        { type = "header", name = "Trials" },
        {
            type = "checkbox",
            name = "Hide in Lucent Citadel",
            tooltip = "On by default. Turns off every Ardy's Tether beam while you're inside Lucent Citadel, so they can't be mistaken for the trial's own deadly tether in the hard-mode Arcane Knot run, or compete with combat add-ons such as CrutchAlerts that highlight it. Your tethers come back as soon as you leave.",
            getFunc = function() return sv().hideInLucent end,
            setFunc = function(value)
                sv().hideInLucent = value
                AT.RefreshLoop()
            end,
            default = d.hideInLucent,
        },
    }
    for _, option in ipairs(look) do
        options[#options + 1] = option
    end

    AT.RefreshTargetLists()

    AT.panel = LAM:RegisterAddonPanel(AT.NAME .. "Menu", {
        type = "panel",
        name = AT.DISPLAY,
        displayName = AT.TITLE,
        author = AT.AUTHOR,
        version = AT.VERSION,
        slashCommand = "/tethers",
        registerForRefresh = true,
        registerForDefaults = true,
    })
    LAM:RegisterOptionControls(AT.NAME .. "Menu", options)

    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if panel == AT.panel then AT.RefreshTargetLists() end
    end)
end
