-- Fury's DPS Toolset - settings page (Settings > Addons > Fury's DPS Toolset)
-- One box per feature; inside each, what it shows, then when it shows, then its look.

local DT = FurysDPSToolset

local panel
-- Every switch and slider by its saved field, so Start here (Walkthrough.lua) shows the same ones.
local walkOptions = {}
function DT.WalkOption(field) return walkOptions[field] end

local function Switch(field, name, tooltip, disabled)
    walkOptions[field] = { type = "checkbox", name = name, tooltip = tooltip,
             getFunc = function() return DT.SV()[field] end,
             setFunc = function(value)
                 DT.SV()[field] = value
                 DT.RefreshAll()
             end,
             default = DT.defaults[field], disabled = disabled }
    return walkOptions[field]
end

local function Slider(field, name, tooltip, low, high, step, disabled)
    walkOptions[field] = { type = "slider", name = name, tooltip = tooltip, min = low, max = high, step = step,
             getFunc = function() return DT.SV()[field] end,
             setFunc = function(value)
                 DT.SV()[field] = value
                 DT.RefreshAll()
             end,
             default = DT.defaults[field], disabled = disabled }
    return walkOptions[field]
end

local function Box(name, tip, groups, state)
    local controls = {}
    for _, group in ipairs(groups) do
        if group.heading then controls[#controls + 1] = { type = "header", name = group.heading } end
        for _, control in ipairs(group) do controls[#controls + 1] = control end
    end
    return { type = "submenu", name = name, controls = controls,
             state = state and function() return DT.SV()[state] == true end or nil,
             tooltip = string.format(GetString(SI_FURYSDPSTOOLSET_BOX_TIP), name, tip) }
end

local function Off(field) return function() return not DT.SV()[field] end end

-- The same four "when it shows" choices on every box (the same in Fury's other role toolsets).
local function When(key)
    local off = Off(key .. "On")
    return { heading = GetString(SI_FURYSDPSTOOLSET_WHEN_IT_SHOWS),
        Switch(key .. "CombatOnly", GetString(SI_LIBFURY_W_ONLY_IN_COMBAT), GetString(SI_FURYSDPSTOOLSET_COMBAT_ONLY_TIP), off),
        Switch(key .. "DpsOnly", GetString(SI_FURYSDPSTOOLSET_ONLY_DPS_ROLE), GetString(SI_FURYSDPSTOOLSET_ONLY_DPS_ROLE_TIP), off),
        Switch(key .. "Stay", GetString(SI_FURYSDPSTOOLSET_STAY), GetString(SI_FURYSDPSTOOLSET_STAY_TIP),
            function() return not DT.SV()[key .. "On"] or not DT.SV()[key .. "CombatOnly"] end) }
end

local function Look(key)
    return { heading = GetString(SI_LIBFURY_W_LOOK),
        Slider(key .. "Scale", GetString(SI_LIBFURY_W_SIZE), GetString(SI_FURYSDPSTOOLSET_SIZE_TIP), 50, 150, 5, Off(key .. "On")) }
end

function DT.InitSettings()
    local LAM = LibAddonMenu2
    panel = LAM:RegisterAddonPanel("FurysDPSToolset_Settings", {
        type = "panel",
        name = DT.title,
        displayName = "|c" .. DT.Theme.HEX.VIOLET .. DT.title .. "|r",
        author = "Furyous",
        version = DT.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })
    DT.settingsPanel = panel

    local alertsOff = Off("alertsOn")
    local options = {
        { type = "description", text = GetString(SI_FURYSDPSTOOLSET_SETTINGS_INTRO) },
        { type = "button", name = GetString(SI_FURYSDPSTOOLSET_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSDPSTOOLSET_START_HERE_TIP), func = function() DT.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSDPSTOOLSET_MOVE_BOXES), width = "half",
          tooltip = GetString(SI_FURYSDPSTOOLSET_MOVE_BOXES_TIP), func = function() DT.Theme.StartMoving(DT.OpenSettings) end },
        { type = "button", name = GetString(SI_FURYSDPSTOOLSET_FIGHTS), width = "half",
          tooltip = GetString(SI_FURYSDPSTOOLSET_FIGHTS_TIP), func = function() DT.ShowPage("fights") end },
        { type = "button", name = GetString(SI_FURYSDPSTOOLSET_DPS_TEST), width = "half",
          tooltip = GetString(SI_FURYSDPSTOOLSET_DPS_TEST_TIP), func = function() DT.ShowPage("test") end },

        Box(GetString(SI_FURYSDPSTOOLSET_WHERE_ARE_YOU), GetString(SI_FURYSDPSTOOLSET_WHERE_ARE_YOU_TIP), {
            { { type = "description", text = GetString(SI_FURYSDPSTOOLSET_STEPS_INTRO) },
              { type = "button", name = DT.STEPS[1].name, tooltip = DT.STEPS[1].text, width = "full", func = function() DT.PickStep(1) end },
              { type = "button", name = DT.STEPS[2].name, tooltip = DT.STEPS[2].text, width = "full", func = function() DT.PickStep(2) end },
              { type = "button", name = DT.STEPS[3].name, tooltip = DT.STEPS[3].text, width = "full", func = function() DT.PickStep(3) end },
              Switch("heavyBuild", GetString(SI_FURYSDPSTOOLSET_HEAVY_BUILD), GetString(SI_FURYSDPSTOOLSET_HEAVY_BUILD_TIP)) },
        }),

        Box(GetString(SI_FURYSDPSTOOLSET_ALERTS), GetString(SI_FURYSDPSTOOLSET_ALERTS_TIP), {
            { heading = GetString(SI_FURYSDPSTOOLSET_WHAT_IT_SHOWS),
              Switch("alertsOn", GetString(SI_FURYSDPSTOOLSET_SHOW_ALERTS), GetString(SI_FURYSDPSTOOLSET_ALERTS_TIP)),
              Switch("alertFinisher", GetString(SI_FURYSDPSTOOLSET_ALERT_FINISHER), GetString(SI_FURYSDPSTOOLSET_ALERT_FINISHER_TIP), alertsOff),
              Switch("alertOff", GetString(SI_FURYSDPSTOOLSET_ALERT_OFF), GetString(SI_FURYSDPSTOOLSET_ALERT_OFF_TIP), alertsOff),
              Switch("alertUlt", GetString(SI_LIBFURY_W_ULTIMATE_READY), GetString(SI_FURYSDPSTOOLSET_ALERT_ULT_TIP), alertsOff),
              Switch("alertDry", GetString(SI_FURYSDPSTOOLSET_ALERT_DRY), GetString(SI_FURYSDPSTOOLSET_ALERT_DRY_TIP), alertsOff),
              Slider("dryPct", GetString(SI_FURYSDPSTOOLSET_DRY_PCT), GetString(SI_FURYSDPSTOOLSET_DRY_PCT_TIP), 5, 50, 5, alertsOff),
              Switch("alertPotion", GetString(SI_FURYSDPSTOOLSET_ALERT_POTION), GetString(SI_FURYSDPSTOOLSET_ALERT_POTION_TIP), alertsOff) },
            When("alerts"), Look("alerts"),
        }, "alertsOn"),

        Box(GetString(SI_LIBFURY_W_CHARACTERS), GetString(SI_LIBFURY_CHAR_BOX_TIP), { DT.chars.Controls() }),

        Box(GetString(SI_LIBFURY_BOX_DEBUFFS), GetString(SI_FURYSDPSTOOLSET_DEB_TIP), {
            { heading = GetString(SI_FURYSDPSTOOLSET_WHAT_IT_SHOWS),
              Switch("debOn", GetString(SI_FURYSDPSTOOLSET_SHOW_DEB), GetString(SI_FURYSDPSTOOLSET_DEB_TIP)) },
            When("deb"), Look("deb"),
        }, "debOn"),

        Box(GetString(SI_FURYSDPSTOOLSET_FIGHTS), GetString(SI_FURYSDPSTOOLSET_FIGHTS_TIP), {
            { heading = GetString(SI_FURYSDPSTOOLSET_WHAT_IT_SHOWS),
              Switch("fightsOn", GetString(SI_FURYSDPSTOOLSET_KEEP_FIGHTS), GetString(SI_FURYSDPSTOOLSET_KEEP_FIGHTS_TIP)),
              Switch("fightsBossOnly", GetString(SI_FURYSDPSTOOLSET_BOSS_ONLY), GetString(SI_FURYSDPSTOOLSET_BOSS_ONLY_TIP), Off("fightsOn")),
              Switch("bossDmgOnly", GetString(SI_FURYSDPSTOOLSET_BOSS_DMG), GetString(SI_FURYSDPSTOOLSET_BOSS_DMG_TIP)),
              Switch("fightsDpsOnly", GetString(SI_FURYSDPSTOOLSET_ONLY_DPS_ROLE), GetString(SI_FURYSDPSTOOLSET_FIGHTS_DPS_ONLY_TIP), Off("fightsOn")),
              Slider("fightsMinSeconds", GetString(SI_FURYSDPSTOOLSET_MIN_SECONDS), GetString(SI_FURYSDPSTOOLSET_MIN_SECONDS_TIP), 5, 120, 5, Off("fightsOn")) },
            { heading = GetString(SI_FURYSDPSTOOLSET_WHEN_IT_SHOWS),
              Switch("fightsOpen", GetString(SI_FURYSDPSTOOLSET_OPEN_AFTER), GetString(SI_FURYSDPSTOOLSET_OPEN_AFTER_TIP), Off("fightsOn")),
              { type = "button", name = GetString(SI_LIBFURY_W_DELETE_ALL_FIGHTS), tooltip = GetString(SI_FURYSDPSTOOLSET_DELETE_FIGHTS_TIP),
                isDangerous = true, warning = GetString(SI_FURYSDPSTOOLSET_DELETE_FIGHTS_TIP),
                func = function() DT.SV().fights = {} DT.RefreshPage() end, width = "half" } },
        }, "fightsOn"),

        Box(GetString(SI_FURYSDPSTOOLSET_PLACES), GetString(SI_FURYSDPSTOOLSET_PLACES_TIP), {
            { { type = "button", name = GetString(SI_FURYSDPSTOOLSET_MOVE_BOXES), tooltip = GetString(SI_FURYSDPSTOOLSET_MOVE_BOXES_TIP),
                func = function() DT.Theme.StartMoving(DT.OpenSettings) end, width = "half" },
              { type = "button", name = GetString(SI_FURYSDPSTOOLSET_RESET_PLACES), tooltip = GetString(SI_FURYSDPSTOOLSET_RESET_PLACES_TIP),
                func = function() DT.ResetPlaces() end, width = "half" } },
        }),

        Box(GetString(SI_FURYSDPSTOOLSET_RHYTHM), GetString(SI_FURYSDPSTOOLSET_RHYTHM_TIP), {
            { heading = GetString(SI_FURYSDPSTOOLSET_WHAT_IT_SHOWS),
              Switch("rhythmOn", GetString(SI_FURYSDPSTOOLSET_SHOW_RHYTHM), GetString(SI_FURYSDPSTOOLSET_RHYTHM_TIP)) },
            When("rhythm"), Look("rhythm"),
        }, "rhythmOn"),

        Box(GetString(SI_LIBFURY_BOX_SETS), GetString(SI_FURYSDPSTOOLSET_SETS_TIP), {
            { heading = GetString(SI_FURYSDPSTOOLSET_WHAT_IT_SHOWS),
              Switch("setsOn", GetString(SI_FURYSDPSTOOLSET_SHOW_SETS), GetString(SI_FURYSDPSTOOLSET_SETS_TIP)) },
            When("sets"), Look("sets"),
        }, "setsOn"),

        Box(GetString(SI_FURYSDPSTOOLSET_KEEP_TITLE), GetString(SI_FURYSDPSTOOLSET_KEEP_TIP), {
            { heading = GetString(SI_FURYSDPSTOOLSET_WHAT_IT_SHOWS),
              Switch("keepOn", GetString(SI_FURYSDPSTOOLSET_SHOW_KEEP), GetString(SI_FURYSDPSTOOLSET_KEEP_TIP)) },
            When("keep"), Look("keep"),
        }, "keepOn"),
    }
    for _, o in ipairs(DT.Theme.ChatOptions()) do options[#options + 1] = o end
    for _, o in ipairs(DT.Theme.ThemeOptions()) do options[#options + 1] = o end
    options = DT.Theme.Boxes(options)
    DT.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysDPSToolset_Settings", options)
    DT.Theme.StylePanel(panel)
end

function DT.OpenSettings()
    DT.HideGuide()
    LibAddonMenu2:OpenToPanel(panel)
end

function DT.ToggleMove()
    if DT.Theme.IsMoving() then DT.Theme.StopMoving() else DT.Theme.StartMoving() end
end
