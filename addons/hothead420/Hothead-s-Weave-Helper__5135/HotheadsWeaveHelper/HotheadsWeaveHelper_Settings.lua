-- HotheadsWeaveHelper : panneau de paramètres (LibAddonMenu-2.0)

local HWH = HotheadsWeaveHelper

-- Contrôle de sélection de couleur pour un message
local function ColorOption(name, key, previewText)
    return {
        type = "colorpicker",
        name = name,
        getFunc = function()
            local c = HWH.sv[key]
            return c[1], c[2], c[3]
        end,
        setFunc = function(r, g, b)
            HWH.sv[key] = { r, g, b }
            HWH.PreviewFeedback(previewText, HWH.sv[key])
        end,
        default = {
            r = HWH.DEFAULTS[key][1],
            g = HWH.DEFAULTS[key][2],
            b = HWH.DEFAULTS[key][3],
        },
    }
end

-- Liste des sons disponibles dans cette version du jeu
local function BuildSoundChoices()
    local labels, keys = {}, {}
    for _, key in ipairs(HWH.SOUND_OPTIONS) do
        if SOUNDS[key] then
            table.insert(keys, key)
            table.insert(labels, HWH.GetSoundLabel(key))
        end
    end
    return labels, keys
end

function HWH.CreateSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local d = HWH.DEFAULTS
    local L = HWH.L
    local soundLabels, soundKeys = BuildSoundChoices()

    local panelData = {
        type = "panel",
        name = "Hothead's Weave Helper",
        displayName = "Hothead's Weave Helper",
        author = "Hothead420",
        version = HWH.version,
        slashCommand = "/hwhsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    }

    local options = {
        -------------------------------------------------------------------
        { type = "header", name = L.HEADER_GENERAL },
        {
            type = "checkbox",
            name = L.OPT_ACCOUNT_WIDE,
            tooltip = L.OPT_ACCOUNT_WIDE_TT,
            getFunc = function() return HWH.charSV.useAccountWide end,
            setFunc = function(value) HWH.SetAccountWide(value) end,
            default = true,
        },
        {
            type = "checkbox",
            name = L.OPT_LOCK,
            tooltip = L.OPT_LOCK_TT,
            getFunc = function() return HWH.sv.locked end,
            setFunc = function(value)
                HWH.sv.locked = value
                HWH.ApplyLock()
            end,
            default = d.locked,
        },
        {
            type = "checkbox",
            name = L.OPT_COMBAT,
            tooltip = L.OPT_COMBAT_TT,
            getFunc = function() return HWH.sv.combatOnly end,
            setFunc = function(value)
                HWH.sv.combatOnly = value
                HWH.RefreshVisibility()
            end,
            default = d.combatOnly,
        },
        {
            type = "checkbox",
            name = L.OPT_DUMMY,
            tooltip = L.OPT_DUMMY_TT,
            getFunc = function() return HWH.sv.dummyOnly end,
            setFunc = function(value)
                HWH.sv.dummyOnly = value
                HWH.ApplyActivationMode()
                if value and not COMBAT_UNIT_TYPE_TARGET_DUMMY then
                    HWH.Print(L.CHAT_NO_DUMMY)
                end
            end,
            default = d.dummyOnly,
        },

        -------------------------------------------------------------------
        { type = "header", name = L.HEADER_MESSAGES },
        {
            type = "checkbox",
            name = L.OPT_POPUP,
            tooltip = L.OPT_POPUP_TT,
            getFunc = function() return HWH.sv.showPopup end,
            setFunc = function(value)
                HWH.sv.showPopup = value
                HWH.RefreshVisibility()
            end,
            default = d.showPopup,
        },
        {
            type = "checkbox",
            name = L.OPT_CHAT,
            getFunc = function() return HWH.sv.logToChat end,
            setFunc = function(value) HWH.sv.logToChat = value end,
            default = d.logToChat,
        },

        -------------------------------------------------------------------
        { type = "header", name = L.HEADER_BAR },
        {
            type = "checkbox",
            name = L.OPT_SHOW_BAR,
            tooltip = L.OPT_SHOW_BAR_TT,
            getFunc = function() return HWH.sv.showBar end,
            setFunc = function(value)
                HWH.sv.showBar = value
                HWH.RefreshVisibility()
            end,
            default = d.showBar,
        },
        {
            type = "dropdown",
            name = L.OPT_DIRECTION,
            disabled = function() return not HWH.sv.showBar end,
            choices = { L.DIR_LTR, L.DIR_RTL },
            choicesValues = { "ltr", "rtl" },
            getFunc = function() return HWH.sv.barReverse and "rtl" or "ltr" end,
            setFunc = function(value)
                HWH.sv.barReverse = (value == "rtl")
                HWH.ApplyLayout()
            end,
            default = d.barReverse and "rtl" or "ltr",
        },
        {
            type = "slider",
            name = L.OPT_WIDTH,
            disabled = function() return not HWH.sv.showBar end,
            min = 100, max = 600, step = 10,
            getFunc = function() return HWH.sv.barWidth end,
            setFunc = function(value)
                HWH.sv.barWidth = value
                HWH.ApplyLayout()
            end,
            default = d.barWidth,
        },
        {
            type = "slider",
            name = L.OPT_HEIGHT,
            disabled = function() return not HWH.sv.showBar end,
            min = 6, max = 50, step = 1,
            getFunc = function() return HWH.sv.barHeight end,
            setFunc = function(value)
                HWH.sv.barHeight = value
                HWH.ApplyLayout()
            end,
            default = d.barHeight,
        },
        {
            type = "slider",
            name = L.OPT_LINE_LEAD,
            tooltip = L.OPT_LINE_LEAD_TT,
            disabled = function() return not HWH.sv.showBar end,
            min = 0, max = 500, step = 10,
            getFunc = function() return HWH.sv.lineLead end,
            setFunc = function(value)
                HWH.sv.lineLead = value
                HWH.UpdateLinePosition()
            end,
            default = d.lineLead,
        },

        -------------------------------------------------------------------
        { type = "header", name = L.HEADER_THRESHOLDS },
        {
            type = "slider",
            name = L.OPT_PERFECT,
            tooltip = L.OPT_PERFECT_TT,
            min = 50, max = 600, step = 10,
            getFunc = function() return HWH.sv.perfectMax end,
            setFunc = function(value)
                HWH.sv.perfectMax = value
            end,
            default = d.perfectMax,
        },
        {
            type = "slider",
            name = L.OPT_LATE,
            tooltip = L.OPT_LATE_TT,
            min = 0, max = 1000, step = 10,
            getFunc = function() return HWH.sv.lateMargin end,
            setFunc = function(value) HWH.sv.lateMargin = value end,
            default = d.lateMargin,
        },
        {
            type = "slider",
            name = L.OPT_GRACE,
            tooltip = L.OPT_GRACE_TT,
            min = 0, max = 300, step = 10,
            getFunc = function() return HWH.sv.graceMs end,
            setFunc = function(value) HWH.sv.graceMs = value end,
            default = d.graceMs,
        },

        -------------------------------------------------------------------
        { type = "header", name = L.HEADER_COLORS },
        ColorOption(L.COLOR_PERFECT, "colorPerfect", string.format(L.PERFECT, 180)),
        ColorOption(L.COLOR_SLOW, "colorSlow", string.format(L.SLOW, 320)),
        ColorOption(L.COLOR_MISSED, "colorMissed", L.MISSED),
        ColorOption(L.COLOR_LATE, "colorLate", string.format(L.LATE, 450)),

        -------------------------------------------------------------------
        { type = "header", name = L.HEADER_AUDIO },
        {
            type = "checkbox",
            name = L.OPT_SOUND_ON,
            tooltip = L.OPT_SOUND_ON_TT,
            getFunc = function() return HWH.sv.soundEnabled end,
            setFunc = function(value) HWH.sv.soundEnabled = value end,
            default = d.soundEnabled,
        },
        {
            type = "dropdown",
            name = L.OPT_SOUND,
            choices = soundLabels,
            choicesValues = soundKeys,
            scrollable = true,
            getFunc = function() return HWH.sv.soundReady end,
            setFunc = function(value)
                HWH.sv.soundReady = value
                HWH.PlayCue(value) -- aperçu
            end,
            disabled = function() return not HWH.sv.soundEnabled end,
            default = d.soundReady,
        },

        -------------------------------------------------------------------
        { type = "header", name = L.HEADER_RESET },
        {
            type = "button",
            name = L.OPT_RESET_ALL,
            tooltip = L.OPT_RESET_ALL_TT,
            warning = L.OPT_RESET_ALL_WARN,
            isDangerous = true, -- demande une confirmation
            func = function()
                HWH.ResetSettings()
                CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", HWH.settingsPanel)
            end,
        },
    }

    HWH.settingsPanel = LAM:RegisterAddonPanel("HotheadsWeaveHelperOptions", panelData)
    LAM:RegisterOptionControls("HotheadsWeaveHelperOptions", options)
end
