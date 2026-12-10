--[[---------------------------------------------------------------------------
    AntiDK2 - Settings (LibAddonMenu-2.0)
-----------------------------------------------------------------------------]]

local ADK = AntiDK2
local M   = {}
ADK.Config.Settings = M

local C = ADK.COLORS

local function Kit() return ADK.UI.Kit end

local function Checkbox(key, name, tooltip, onChange, reload)
    return {
        type = "checkbox", name = name, tooltip = tooltip, requiresReload = reload,
        getFunc = function() return ADK.Get(key) end,
        setFunc = function(v) ADK.savedVars[key] = v; if onChange then onChange(v) end end,
        default = ADK.defaults[key],
    }
end

local function Slider(key, name, min, max, step, tooltip, onChange, decimals)
    return {
        type = "slider", name = name, tooltip = tooltip, min = min, max = max, step = step or 1,
        decimals = decimals,
        getFunc = function() return ADK.Get(key) end,
        setFunc = function(v) ADK.Set(key, v); if onChange then onChange(v) end end,
        default = ADK.defaults[key],
    }
end

local function ScaleSlider(winKey)
    local key = ADK.WINDOWS[winKey].scale
    return {
        type = "slider", name = "Scale", min = 50, max = 250, step = 5,
        tooltip = "Percent of normal size.",
        getFunc = function() return math.floor(ADK.Get(key) * 100 + 0.5) end,
        setFunc = function(v) ADK.savedVars[key] = (tonumber(v) or 100) / 100; Kit().ApplyWindow(winKey) end,
        default = math.floor(ADK.defaults[key] * 100 + 0.5),
    }
end

local function FontDropdown(winKey, module)
    local key = ADK.WINDOWS[winKey].font
    return {
        type = "dropdown", name = "Text size", choices = ADK.FONT_PRESETS,
        getFunc = function() return ADK.Get(key) end,
        setFunc = function(v) ADK.savedVars[key] = v; if module().ApplyFont then module().ApplyFont() end end,
        default = ADK.defaults[key],
    }
end

local function Button(name, tooltip, func, warning)
    return { type = "button", name = name, tooltip = tooltip, func = func, width = "half", warning = warning, isDangerous = warning ~= nil }
end

local function Header(text)
    return { type = "header", name = ADK.Colorize(ADK.Theme().a1, text) }
end

local function Desc(text)
    return { type = "description", text = ADK.Colorize(C.MUTED, text) }
end

local function Submenu(name, controls)
    return { type = "submenu", name = name, controls = controls }
end

local function TextControls()
    local list = { Desc("Rename anything the frames show. Leave a box empty to use the default.") }
    for _, t in ipairs(ADK.TEXTS) do
        list[#list + 1] = {
            type = "editbox", name = t.name, isMultiline = false, width = "full",
            tooltip = (t.tooltip and (t.tooltip .. " ") or "") .. (t.default ~= "" and ("Default: " .. t.default) or ""),
            getFunc = function() return ADK.Text(t.key) end,
            setFunc = function(v)
                v = zo_strtrim(tostring(v or ""))
                ADK.savedVars[t.key] = (v ~= t.default) and v or nil
                ADK.ApplyText()
            end,
            default = t.default,
        }
    end
    list[#list + 1] = Button("Reset all text", nil, function()
        for _, t in ipairs(ADK.TEXTS) do ADK.savedVars[t.key] = nil end
        ADK.ApplyText()
    end)
    list[#list + 1] = Button("Preview", "Show every frame with sample data.", function()
        Kit().Hold(nil, 16000)
        ADK.UI.Radar.Test(); ADK.UI.Corrosive.Test(); ADK.UI.Alerts.Test(); ADK.UI.Recap.Test()
    end)
    return list
end

function M.Init()
    local LAM = LibAddonMenu2
    if not LAM then
        ADK.Msg("LibAddonMenu-2.0 not found; use " .. ADK.slashCommand .. " commands instead.")
        return
    end
    local th = ADK.THEMES.Pride

    M.panel = LAM:RegisterAddonPanel("AntiDK2_Panel", {
        type = "panel",
        name = ADK.displayName,
        displayName = ADK.Colorize(th.a1, "Anti ") .. ADK.Colorize(th.a2, "DK ") .. ADK.Colorize(C.WHITE, "2.0"),
        author = ADK.Colorize(th.a2, ADK.author),
        version = ADK.version,
        slashCommand = nil,          -- /antidk is handled in Init.lua
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local function Radar()     return ADK.UI.Radar end
    local function Corrosive() return ADK.UI.Corrosive end
    local function Alerts()    return ADK.UI.Alerts end

    LAM:RegisterOptionControls("AntiDK2_Panel", {
        Desc("Counters Dragonknight pressure in PvP. Combat data comes from LibFights, ability data and history from LibESQL."),

        Header("Layout"),
        Checkbox("unlocked", "Unlock frames", "Show every frame with an outline so you can drag it.", function(v)
            Kit().SetUnlocked(v)
            Kit().RefreshVisibility()
            if v then
                Radar().Test(); Corrosive().Test(); Alerts().Test(); ADK.UI.Recap.Test()
            end
            Radar().Refresh()
        end),
        {
            type = "dropdown", name = "Theme", choices = ADK.THEME_NAMES, requiresReload = true,
            tooltip = "Accent colour used for stacks and bars.",
            getFunc = function() return ADK.Get("theme") end,
            setFunc = function(v) ADK.savedVars.theme = v end,
            default = ADK.defaults.theme,
        },
        {
            type = "slider", name = "Background opacity", min = 0, max = 100, step = 1, requiresReload = true,
            tooltip = "0 = transparent (no backdrop or border, text gets a heavier shadow).",
            getFunc = function() return ADK.Get("glassOpacity") end,
            setFunc = function(v) ADK.Set("glassOpacity", v) end,
            default = ADK.defaults.glassOpacity,
        },
        Checkbox("hideOutOfCombat", "Hide out of combat", "Frames only show while you are in combat. Alerts and the death recap still show for their full duration, and everything shows while unlocked or previewing.", function()
            Kit().RefreshVisibility()
        end),
        Checkbox("playSounds", "Sound cues", "A short sound on AVOID, ROLL NOW and on death by a DK."),
        Button("Preview all", "Show every frame with sample data.", function()
            Kit().Hold(nil, 16000)
            Radar().Test(); Corrosive().Test(); Alerts().Test(); ADK.UI.Recap.Test()
        end),
        Button("Reset positions", "Move every frame back to its default spot.", function()
            for key, w in pairs(ADK.WINDOWS) do
                ADK.savedVars[w.x], ADK.savedVars[w.y], ADK.savedVars[w.scale] = ADK.defaults[w.x], ADK.defaults[w.y], ADK.defaults[w.scale]
                Kit().ApplyWindow(key)
            end
            ADK.Msg("Positions reset.")
        end),

        Header("Trackers"),
        Checkbox("trackCorrosive",        "Corrosive Armor",   "Card with time in the cloud, tick rate, damage taken and the predicted next tick."),
        Checkbox("trackWings",            "Wing Buffet",       "Counts buffets per DK and highlights the stagger window."),
        Checkbox("trackMoltenWhip",       "Molten Whip stacks","Seething Fury stacks on the DK you target; EMPOWERED at 3."),
        Checkbox("trackPowerLash",        "Power Lash",        "Flame Lash empowerment on the DK you target, counted down as they lash you."),
        Checkbox("trackPetrify",          "Petrify",           "AVOID, then ROLL NOW. Matched by name, so every rank counts."),
        Checkbox("trackShatteringRocks",  "Shattering Rocks",  "AVOID, then ROLL NOW."),
        Checkbox("trackFossilize",        "Fossilize",         "AVOID, then ROLL NOW."),
        Checkbox("trackShiftingStandard", "Shifting Standard", "AVOID."),
        Checkbox("trackDeathRecap",       "Death recap",       "When a DK kills you, show who, how much and their last hits."),

        Submenu("Radar", {
            Checkbox("radarAlwaysShow", "Always show", "Keep the radar up even with no DKs around.", function() Radar().Refresh() end),
            Slider("radarMaxRows", "Rows", 1, 8, 1, "Most DKs listed at once.", function() Radar().Refresh() end),
            Slider("radarTimeout", "Forget a DK after (s)", 4, 60, 1, "Seconds without a hit before a DK leaves the radar."),
            ScaleSlider("main"),
        }),
        Submenu("Corrosive Armor card", {
            Slider("corrosiveFadeDelay", "Clear after (s)", 1, 8, 0.5, "Seconds after the last tick before the card fades.", nil, 1),
            ScaleSlider("corrosive"),
            FontDropdown("corrosive", Corrosive),
            Button("Test", nil, function() Corrosive().Test() end),
        }),
        Submenu("AVOID alerts", {
            Slider("avoidFadeDelay", "Alert duration (s)", 1, 5, 0.5, nil, nil, 1),
            Slider("rollDelayMs", "Switch to ROLL NOW after (ms)", 200, 1500, 50, "How long AVOID shows before it turns into ROLL NOW."),
            ScaleSlider("avoid"),
            FontDropdown("avoid", Alerts),
            Button("Test", nil, function() Alerts().Test() end),
        }),
        Submenu("Text", TextControls()),
        Submenu("Death recap", {
            ScaleSlider("recap"),
            Button("Test", nil, function() ADK.UI.Recap.Test() end),
        }),

        Header("Data"),
        Checkbox("autoStartLibFights", "Start LibFights logging", "LibFights logs nothing until something starts it. AntiDK2 needs it running to see hits.", function(v)
            if v then ADK.Feed.EnsureLogging() end
        end),
        Checkbox("deepCatalog", "Recognise every DK skill rank", "Any ability named after a DK skill marks its caster as a DK, so every rank and morph counts. Checked only for abilities that actually hit you - no full ability scan, almost no memory.", function(v)
            if v then ADK.Data.BuildCatalog() end
        end),
        Checkbox("catalogPvPOnly", "Skill-name matches only in PvP", "Monsters share some DK skill names. Only trust name matches in Cyrodiil, Imperial City and battlegrounds."),
        Checkbox("saveHistory", "Save encounter history", "One row per DK per fight in the LibESQL table antidk_encounters. Query it in the ESQL window or with /antidk history."),
        Slider("historyDays", "Keep history for (days)", 1, 120, 1),
        Button("Print history", "Top DKs by damage dealt to you.", function() ADK.PrintHistory() end),
        Button("Clear history", nil, function() ADK.Msg(ADK.Data.ClearHistory() .. " rows deleted.") end, "Deletes every saved encounter."),
        Button("Clear DK skill cache", "Forget learned ability ids; they are learned again as they hit you.", function() ADK.Data.BuildCatalog(true) end),
    })
end
