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
    local classic = ADK.layout == "Classic"
    for _, t in ipairs(ADK.TEXTS) do
        local name = t.name
        if classic then name = name:gsub("^Radar", "Main panel"):gsub("^Corrosive card", "Corrosive popup") end
        local default = ADK.TextDefault(t.key)
        list[#list + 1] = {
            type = "editbox", name = name, isMultiline = false, width = "full",
            tooltip = (t.tooltip and (t.tooltip .. " ") or "") .. (default ~= "" and ("Default: " .. default) or ""),
            getFunc = function() return ADK.Text(t.key) end,
            setFunc = function(v)
                v = zo_strtrim(tostring(v or ""))
                ADK.savedVars[t.key] = (v ~= default) and v or nil
                ADK.ApplyText()
            end,
            default = default,
        }
    end
    list[#list + 1] = Button("Reset all text", nil, function()
        for _, t in ipairs(ADK.TEXTS) do ADK.savedVars[t.key] = nil end
        ADK.ApplyText()
    end)
    list[#list + 1] = Button("Preview", "Show your frames with sample data.", ADK.Preview)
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

    -- The panel is built for the layout that is loaded; changing the layout
    -- reloads the UI, so it can never describe the other one.
    local classic = ADK.layout == "Classic"
    local function Radar()     return ADK.UI.Radar end
    local function Corrosive() return ADK.UI.Corrosive end
    local function Alerts()    return ADK.UI.Alerts end
    local radarName     = classic and "Main panel" or "DK radar"
    local corrosiveName = classic and "Corrosive Armor popup" or "Corrosive Armor card"

    local function TestButton(winKey, test)
        return Button("Test", "Show this frame with sample data.", function()
            if not Kit().IsEnabled(winKey) then ADK.Msg("This frame is hidden. Turn it on under Frames first.") return end
            Kit().Hold(winKey, 16000)
            test()
        end)
    end

    local function FrameToggle(winKey, name, tooltip)
        local c = Checkbox(ADK.WINDOWS[winKey].show, name, tooltip, ADK.ApplyVisibility)
        c.disabled = function() return ADK.Get("hideAllFrames") end
        return c
    end

    -- turning a tracker off also removes what it already put on screen
    local function Tracker(key, name, tooltip)
        return Checkbox(key, name, tooltip, function(v) if not v then ADK.ClearFrames() end end)
    end

    local rows = Slider("radarMaxRows", classic and "Wing Buffet rows" or "Rows", 1, classic and 5 or 8, 1,
        classic and "Most Wing Buffet DKs listed at once." or "Most DKs listed at once.", function() Radar().Refresh() end)
    rows.getFunc = function() return math.min(ADK.Get("radarMaxRows"), classic and 5 or 8) end

    local options = {
        Desc("Counters Dragonknight pressure in PvP. Combat data comes from LibFights, ability data and history from LibESQL."),
        Desc("These settings are for the " .. ADK.Colorize(ADK.Theme().a1, ADK.layout) .. " layout you are using."),

        Header("Layout"),
        {
            type = "dropdown", name = "UI layout", choices = ADK.LAYOUTS,
            tooltip = "Clean: cards and a DK list.\nClassic: the old v1.5 look - plain floating text with Wing Buffet, whip and lash stacks.\nPositions, scale and custom text are shared. Also: /antidk layout",
            warning = "Reloads the UI right away.",
            getFunc = function() return ADK.Get("uiLayout") end,
            setFunc = function(v)
                ADK.savedVars.uiLayout = v
                if v == ADK.layout then return end
                -- a moment later, so "reset to defaults" can finish its other settings first
                zo_callLater(function()
                    if ADK.Get("uiLayout") ~= ADK.layout then ReloadUI("ingame") end
                end, 200)
            end,
            default = ADK.defaults.uiLayout,
        },
        Checkbox("unlocked", "Unlock frames", "Outline your frames so you can drag them. Hidden frames stay hidden. Locks itself again when the UI reloads.", ADK.SetUnlocked),
        Checkbox("playSounds", "Sound cues", "A short sound on AVOID, ROLL NOW and on death by a DK."),
        Button("Preview all", "Show your frames with sample data.", ADK.Preview),
        Button("Reset positions", "Move every frame back to its default spot.", function()
            for key, w in pairs(ADK.WINDOWS) do
                ADK.savedVars[w.x], ADK.savedVars[w.y], ADK.savedVars[w.scale] = ADK.defaults[w.x], ADK.defaults[w.y], ADK.defaults[w.scale]
                Kit().ApplyWindow(key)
            end
            ADK.Msg("Positions reset.")
        end),

        Header("Frames"),
        Checkbox("hideAllFrames", "Hide all frames", "Nothing is drawn at all. Tracking and history keep running. Also: /antidk hide and /antidk show", ADK.ApplyVisibility),
        FrameToggle("main", "Show " .. radarName, classic and "Wing Buffet counts, whip and lash stacks." or "The list of DKs on you."),
        FrameToggle("corrosive", "Show " .. corrosiveName, "Shown while Corrosive Armor is ticking on you."),
        FrameToggle("avoid", "Show AVOID alerts", "AVOID / ROLL NOW. Hiding them also silences their sounds."),
        FrameToggle("recap", "Show death recap", "When a DK kills you: who, how much, and their last hits."),
        Checkbox("hideOutOfCombat", "Hide out of combat", "Frames only show while you are in combat. Alerts and the death recap still finish their few seconds, and unlocking or previewing shows your frames anywhere.", ADK.ApplyVisibility),

        Header("Trackers"),
        Tracker("trackCorrosive",        "Corrosive Armor",   classic and "Time in the cloud and ticks per second." or "Time in the cloud, tick rate, damage taken and the predicted next tick."),
        Tracker("trackWings",            "Wing Buffet",       classic and "Counts buffets per DK; the bar drains over the stagger." or "Counts buffets per DK and highlights the stagger window."),
        Tracker("trackMoltenWhip",       "Molten Whip stacks", classic and "Highest Seething Fury stack on the DKs around you; EMPOWERED at 3." or "Seething Fury stacks on the DK you target; red at 3."),
        Tracker("trackPowerLash",        "Power Lash",        classic and "Highest Flame Lash count, down as they lash you; LASH READY at 5." or "Flame Lash empowerment on the DK you target, counted down as they lash you."),
        Tracker("trackPetrify",          "Petrify",           "AVOID, then ROLL NOW. Matched by name, so every rank counts."),
        Tracker("trackShatteringRocks",  "Shattering Rocks",  "AVOID, then ROLL NOW."),
        Tracker("trackFossilize",        "Fossilize",         "AVOID, then ROLL NOW."),
        Tracker("trackShiftingStandard", "Shifting Standard", "AVOID."),

        Submenu(radarName, {
            Checkbox("radarAlwaysShow", "Show when empty", "Keep this frame up even with no DKs around. \"Hide out of combat\" still applies.", function() Radar().Refresh() end),
            rows,
            Slider("radarTimeout", "Forget a DK after (s)", 4, 60, 1, "Seconds without a hit before a DK is dropped."),
            ScaleSlider("main"),
            TestButton("main", function() Radar().Test() end),
        }),
        Submenu(corrosiveName, {
            Slider("corrosiveFadeDelay", "Clear after (s)", 1, 8, 0.5, "Seconds after the last tick before it disappears.", nil, 1),
            ScaleSlider("corrosive"),
            FontDropdown("corrosive", Corrosive),
            TestButton("corrosive", function() Corrosive().Test() end),
        }),
        Submenu("AVOID alerts", {
            Slider("avoidFadeDelay", "Alert duration (s)", 1, 5, 0.5, nil, nil, 1),
            Slider("rollDelayMs", "Switch to ROLL NOW after (ms)", 200, 1500, 50, "How long AVOID shows before it turns into ROLL NOW."),
            ScaleSlider("avoid"),
            FontDropdown("avoid", Alerts),
            TestButton("avoid", function() Alerts().Test() end),
        }),
        Submenu("Death recap", {
            ScaleSlider("recap"),
            TestButton("recap", function() ADK.UI.Recap.Test() end),
        }),
        Submenu("Text", TextControls()),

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
    }

    -- Classic has one fixed palette and no backdrops, so these only exist in Clean
    if not classic then
        local at
        for i, o in ipairs(options) do if o.name == "Sound cues" then at = i end end
        table.insert(options, at, {
            type = "dropdown", name = "Theme", choices = ADK.THEME_NAMES, requiresReload = true,
            tooltip = "Accent colour used for stacks and bars.",
            getFunc = function() return ADK.Get("theme") end,
            setFunc = function(v) ADK.savedVars.theme = v end,
            default = ADK.defaults.theme,
        })
        table.insert(options, at + 1, {
            type = "slider", name = "Background opacity", min = 0, max = 100, step = 1, requiresReload = true,
            tooltip = "0 = transparent (no backdrop or border, text gets a heavier shadow).",
            getFunc = function() return ADK.Get("glassOpacity") end,
            setFunc = function(v) ADK.Set("glassOpacity", v) end,
            default = ADK.defaults.glassOpacity,
        })
    end
    LAM:RegisterOptionControls("AntiDK2_Panel", options)
end
