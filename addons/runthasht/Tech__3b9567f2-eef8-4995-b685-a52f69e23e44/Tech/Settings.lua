--[[
    Tech - Settings.lua
    ------------------------------------------------------------------
    Gamepad-friendly settings built with LibHarvensAddonSettings, the
    settings library that works on PS5 / Xbox (LibAddonMenu-2.0 on console
    only converts its panels into this library anyway). Three entries
    appear under Settings > Add-ons:

      "Tech"                    toggles, preview, positions, colours,
                                sizes, gear sets, Major debuffs, siege,
                                FPS / ping, group sync
      "Tech: Alert Text"        edit the on-screen text per alert
      "Tech: Synergy Priority"  the order synergies are offered in

    Two ways to place the six frames (danger alert, burst timers, set
    icons, Major debuffs, siege icons, Riposte, FPS / ping). Both write the same SavedVariables values
    (TechSavedVars: <frame>.offsetX / offsetY / scale), so they always agree:
      * "Reposition with controller": move the frames with the left stick
        (push lightly for fine moves), scale with the right stick, then Done.
      * Each frame's Position X / Y and Scale sliders. Turn on "Test Bars &
        Alerts (preview)" first to see the frames over this menu.
]]

local Tech = Tech
Tech.Settings = Tech.Settings or {}
local Settings = Tech.Settings

local POSITION_STEP = 10

local function RoundTo(value, step)
    return math.floor(value / step + 0.5) * step
end

local function Refresh()
    Tech.UI.ApplyLayout()
end

-- Re-reads the visible settings rows (after the joystick moved a frame).
function Settings.Refresh()
    local LHAS = LibHarvensAddonSettings
    if LHAS and LHAS.list and LHAS.list.RefreshVisible then
        LHAS.list:RefreshVisible()
    end
end

-- Every function the settings menu calls into Tech runs guarded. The
-- menu calls labels, tooltips and getters again each time it redraws
-- (scrolling, refresh), so one failing row would otherwise pop up a UI
-- error over and over on console. On an error the row shows a safe value
-- (empty text, the default value) and the error is reported once in chat.
local ERROR_TAG = "Tech settings"
local TEXT_FIELDS = { "label", "tooltip", "buttonText" }
local ACTION_FIELDS = { "setFunction", "clickHandler" }

local function SafeText(fn)
    return function(...)
        local ok, text = pcall(fn, ...)
        if not ok then
            Tech.ReportError(ERROR_TAG, text)
        elseif text ~= nil then
            return text
        end
        return ""
    end
end

local function SafeGetter(fn, default)
    return function(...)
        local ok, value = pcall(fn, ...)
        if not ok then
            Tech.ReportError(ERROR_TAG, value)
        elseif value ~= nil then
            return value
        end
        return default
    end
end

local function SafeDisable(fn)
    return function(...)
        local ok, value = pcall(fn, ...)
        if not ok then
            Tech.ReportError(ERROR_TAG, value)
            return false
        end
        return value
    end
end

local function GuardSettings(settings)
    for i = 1, #settings do
        local entry = settings[i]
        for f = 1, #TEXT_FIELDS do
            local field = TEXT_FIELDS[f]
            if type(entry[field]) == "function" then
                entry[field] = SafeText(entry[field])
            end
        end
        if type(entry.getFunction) == "function" then
            entry.getFunction = SafeGetter(entry.getFunction, entry.default)
        end
        if type(entry.disable) == "function" then
            entry.disable = SafeDisable(entry.disable)
        end
        for f = 1, #ACTION_FIELDS do
            local field = ACTION_FIELDS[f]
            if type(entry[field]) == "function" then
                entry[field] = Tech.Guard(ERROR_TAG, entry[field])
            end
        end
    end
    return settings
end

-- Dropdown helper: the shown name for a saved value.
local function ChoiceName(choices, value)
    for i = 1, #choices do
        if choices[i].data == value then
            return choices[i].name
        end
    end
    return choices[1].name
end

-- Builds the main panel.
local function BuildMainPanel(LHAS)
    local sv = Tech.sv
    local def = Tech.defaults
    local data = Tech.Data

    -- Slider ranges cover the whole screen (UI units), measured once at load.
    local halfW = RoundTo(math.floor(GuiRoot:GetWidth() / 2), POSITION_STEP)
    local halfH = RoundTo(math.floor(GuiRoot:GetHeight() / 2), POSITION_STEP)

    local panel = LHAS:AddAddon(Tech.displayName, {
        allowDefaults = true,
        allowRefresh  = true,
        defaultsFunction = Tech.Guard(ERROR_TAG, function()
            Tech.RefreshActivation()
            Tech.Sets.RefreshRegistrations()
            Tech.Debuffs.RefreshRegistrations()
            Tech.colorVersion = Tech.colorVersion + 1
            Refresh()
        end),
    })

    local settings = {}
    local function Add(entry)
        settings[#settings + 1] = entry
    end

    -- Slider helper for a numeric SavedVariables field.
    local function AddSlider(label, tooltip, tbl, defTbl, field, min, max, step, format, unit, onChange)
        Add({
            type = LHAS.ST_SLIDER,
            label = label,
            tooltip = tooltip,
            min = min, max = max, step = step, format = format, unit = unit,
            default = defTbl[field],
            getFunction = function() return tbl[field] end,
            setFunction = function(value)
                tbl[field] = tonumber(value) or defTbl[field]
                if onChange then
                    onChange()
                end
            end,
        })
    end

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "General" })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Enable add-on",
        tooltip = "Master switch for alerts and timers.",
        default = def.enabled,
        getFunction = function() return sv.enabled end,
        setFunction = function(value)
            sv.enabled = value
            Tech.RefreshActivation()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Only active in PvP zones",
        tooltip = "Listen for combat only in Cyrodiil, Imperial City, battlegrounds and duels (anywhere). Saves performance in PvE.",
        default = def.pvpOnly,
        getFunction = function() return sv.pvpOnly end,
        setFunction = function(value)
            sv.pvpOnly = value
            Tech.RefreshActivation()
        end,
    })

    Add({
        type = LHAS.ST_BUTTON,
        label = "Reposition with controller",
        tooltip = "Unlocks every Tech frame on screen. Left stick: move (push lightly for fine moves). Right stick up / down: scale. Next frame / Reset frame on the face buttons. Done locks them; Cancel puts them back. With keyboard and mouse this unlocks the frames for dragging instead.",
        buttonText = "Move frames",
        clickHandler = function() Tech.Reposition.Start() end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Test Bars & Alerts (preview)",
        tooltip = "Shows a looping sample alert, one sample bar per skill and sample set, debuff, siege and Riposte icons, on top of this menu, so you can position and scale every frame with the sliders below. Turns itself off when you enter combat or change zone.",
        default = false,
        getFunction = function() return Tech.state.preview end,
        setFunction = function(value) Tech.SetPreview(value) end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Unlock frames (show outlines / mouse drag on PC)",
        tooltip = "Draws an outline around every frame and lets a mouse drag them on PC. On console use \"Reposition with controller\" or the X / Y sliders.",
        default = false,
        getFunction = function() return Tech.state.unlocked end,
        setFunction = function(value) Tech.SetUnlocked(value) end,
    })

    Add({
        type = LHAS.ST_BUTTON,
        label = "Reset positions and scale",
        buttonText = "Reset",
        clickHandler = function() Tech.ResetPositions() end,
    })

    Add({
        type = LHAS.ST_BUTTON,
        label = "Log hostile abilities for 10 s (/techdebug)",
        tooltip = "For 10 seconds, prints the ID and name of every hostile ability that hits or debuffs you, and whether Tech tracks it. Use it when an alert did not fire: stand in the enemy ability, then read chat.",
        buttonText = "Start",
        clickHandler = function() Tech.StartHostileLog() end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Debug / ID finder",
        tooltip = "Adds broad combat listeners that match abilities by English name and print unknown IDs in chat, so you can add them to AbilityData.lua. Costs more CPU: leave it off in normal play.",
        default = def.debug,
        getFunction = function() return sv.debug end,
        setFunction = function(value)
            sv.debug = value
            Tech.RefreshActivation()
        end,
    })

    Add({
        type = LHAS.ST_LABEL,
        label = function() return Tech.GetMemoryText() end,
    })

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Danger Alert Frame" })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show danger alerts",
        default = def.alerts.enabled,
        getFunction = function() return sv.alerts.enabled end,
        setFunction = function(value)
            sv.alerts.enabled = value
            if not value then
                Tech.UI.ForceHideAlert()
            end
            Tech.RefreshActivation()
        end,
    })

    AddSlider("Alert position X", "Left / right offset from the screen centre.",
        sv.alerts, def.alerts, "offsetX", -halfW, halfW, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Alert position Y", "Up / down offset from the screen centre (negative is up).",
        sv.alerts, def.alerts, "offsetY", -halfH, halfH, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Alert scale", "Makes the whole alert bigger or smaller.",
        sv.alerts, def.alerts, "scale", 0.5, 2, 0.05, "%.2f", "x", Refresh)
    AddSlider("Alert text size", "Base text size before scale.",
        sv.alerts, def.alerts, "fontSize", 24, 80, 2, "%.0f", nil, Refresh)
    AddSlider("Alert time on screen", nil,
        sv.alerts, def.alerts, "holdTime", 0.5, 5, 0.1, "%.1f", " s")
    AddSlider("Alert fade-out", nil,
        sv.alerts, def.alerts, "fadeTime", 0, 2, 0.1, "%.1f", " s")
    AddSlider("Repeat cooldown per alert type",
        "The same alert will not show again until this many seconds pass. Stops spam from fast damage ticks in a zerg.",
        sv.alerts, def.alerts, "throttle", 0.5, 10, 0.5, "%.1f", " s")

    Add({
        type = LHAS.ST_DROPDOWN,
        label = "Alert sound",
        items = Tech.SOUND_CHOICES,
        default = ChoiceName(Tech.SOUND_CHOICES, def.alerts.sound),
        getFunction = function() return ChoiceName(Tech.SOUND_CHOICES, sv.alerts.sound) end,
        setFunction = function(control, itemName, itemData)
            sv.alerts.sound = (itemData and itemData.data) or "NONE"
        end,
    })

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Alert Types" })

    for i = 1, #data.DANGER_ORDER do
        local key = data.DANGER_ORDER[i]
        local entry = data.DANGER[key]
        Add({
            type = LHAS.ST_CHECKBOX,
            label = entry.label,
            tooltip = "Default text: " .. entry.text,
            default = true,
            getFunction = function() return sv.alerts.categories[key].enabled end,
            setFunction = function(value) sv.alerts.categories[key].enabled = value end,
        })
    end

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Burst Timer Frame" })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show burst timers",
        default = def.bars.enabled,
        getFunction = function() return sv.bars.enabled end,
        setFunction = function(value)
            sv.bars.enabled = value
            Tech.RefreshActivation()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show my own casts",
        default = def.bars.showSelf,
        getFunction = function() return sv.bars.showSelf end,
        setFunction = function(value) sv.bars.showSelf = value end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show group members' casts",
        default = def.bars.showGroup,
        getFunction = function() return sv.bars.showGroup end,
        setFunction = function(value) sv.bars.showGroup = value end,
    })

    Add({
        type = LHAS.ST_DROPDOWN,
        label = "Bar label",
        tooltip = "Bars are colour coded by skill. Show only the countdown, or add the caster's initial or name.",
        items = Tech.LABEL_CHOICES,
        default = ChoiceName(Tech.LABEL_CHOICES, def.bars.labelMode),
        getFunction = function() return ChoiceName(Tech.LABEL_CHOICES, sv.bars.labelMode) end,
        setFunction = function(control, itemName, itemData)
            sv.bars.labelMode = (itemData and itemData.data) or "NONE"
            Refresh()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Use account names for the caster label",
        default = def.bars.useDisplayNames,
        getFunction = function() return sv.bars.useDisplayNames end,
        setFunction = function(value)
            sv.bars.useDisplayNames = value
            Refresh()
        end,
    })

    AddSlider("Timers position X", "Left / right offset from the screen centre.",
        sv.bars, def.bars, "offsetX", -halfW, halfW, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Timers position Y", "Up / down offset from the screen centre (negative is up).",
        sv.bars, def.bars, "offsetY", -halfH, halfH, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Timers scale", "Makes the whole bar stack bigger or smaller (width, height, spacing and text).",
        sv.bars, def.bars, "scale", 0.5, 2, 0.05, "%.2f", "x", Refresh)
    AddSlider("Bar width", "Base width before scale (default 160).",
        sv.bars, def.bars, "width", 100, 400, 5, "%.0f", nil, Refresh)
    AddSlider("Bar height", "Base height before scale (default 14).",
        sv.bars, def.bars, "height", 8, 32, 1, "%.0f", nil, Refresh)
    AddSlider("Gap between bars", "Base gap before scale (default 2).",
        sv.bars, def.bars, "spacing", 0, 10, 1, "%.0f", nil, Refresh)
    AddSlider("Bar text size", "Base countdown text size before scale (default 11).",
        sv.bars, def.bars, "fontSize", 8, 24, 1, "%.0f", nil, Refresh)
    AddSlider("Maximum bars shown", nil,
        sv.bars, def.bars, "maxBars", 1, 12, 1, "%.0f", nil, Refresh)

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Stack bars upward",
        default = def.bars.growUp,
        getFunction = function() return sv.bars.growUp end,
        setFunction = function(value)
            sv.bars.growUp = value
            Refresh()
        end,
    })

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Tracked Skills" })

    for i = 1, #data.BURST_ORDER do
        local key = data.BURST_ORDER[i]
        local entry = data.BURST[key]
        Add({
            type = LHAS.ST_CHECKBOX,
            label = function()
                -- Label drawn in the bar's current colour.
                local r, g, b = Tech.GetSkillColor(key)
                return ZO_ColorDef:New(r, g, b, 1):Colorize(entry.label)
            end,
            tooltip = entry.followUp
                and string.format("%.1f s to the first hit, then %.1f s to the second. Default colour %s.", entry.duration, entry.followUp.delay, entry.color)
                or string.format("One %.1f s bar from the cast. Default colour %s.", entry.duration, entry.color),
            default = true,
            getFunction = function() return sv.bars.skills[key].enabled end,
            setFunction = function(value)
                sv.bars.skills[key].enabled = value
                if not value then
                    Tech.RemoveSkillBursts(key)
                end
            end,
        })
        Add({
            type = LHAS.ST_COLOR,
            label = "     Bar colour",
            tooltip = "Any colour and transparency for " .. entry.label .. " bars. Default " .. entry.color .. ". Reset to defaults restores it.",
            default = Tech.GetDefaultSkillColor(key),
            getFunction = function() return Tech.GetSkillColor(key) end,
            setFunction = function(r, g, b, a)
                Tech.SetSkillColor(key, r, g, b, a)
            end,
        })
    end

    Add({
        type = LHAS.ST_BUTTON,
        label = "Reset all bar colours",
        buttonText = "Reset",
        clickHandler = function()
            for i = 1, #data.BURST_ORDER do
                local key = data.BURST_ORDER[i]
                local c = Tech.GetDefaultSkillColor(key)
                Tech.SetSkillColor(key, c[1], c[2], c[3], c[4])
            end
            Settings.Refresh()
        end,
    })

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Gear Set Procs (your own)" })

    Add({
        type = LHAS.ST_LABEL,
        label = "Your own set procs as set icons with the buff time on top (cooldown small in the corner, grey icon while only the cooldown runs). The border fades from green to orange to red as the buff runs out. When a set's cooldown ends while its buff is still running (Rallying Cry: the last 5 s), the icon glows green: proc it again. Works in every zone.",
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show set proc tracker",
        default = def.sets.enabled,
        getFunction = function() return sv.sets.enabled end,
        setFunction = function(value)
            sv.sets.enabled = value
            Tech.RefreshActivation()
        end,
    })

    for i = 1, #data.SET_ORDER do
        local key = data.SET_ORDER[i]
        local set = data.SETS[key]
        local colorTag = set.color:gsub("#", "")
        local tip
        if set.cooldown > 0 then
            tip = string.format("%.0f s window, %.0f s cooldown.", set.duration, set.cooldown)
        elseif set.fullText then
            tip = string.format("Your stacks (up to %d) and the %.0f s timer. At %d stacks the icon pulses gold and says %s.",
                set.maxStacks, set.duration, set.maxStacks, set.fullText)
        else
            tip = string.format("%.0f s window, no cooldown (refreshes on every proc).", set.duration)
        end
        Add({
            type = LHAS.ST_CHECKBOX,
            label = "|c" .. colorTag .. set.label .. "|r",
            tooltip = tip,
            default = true,
            getFunction = function() return sv.sets.items[key].enabled end,
            setFunction = function(value)
                sv.sets.items[key].enabled = value
                Tech.Sets.RefreshRegistrations()
            end,
        })
    end

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Re-proc: also show centre-screen text",
        tooltip = "Shows \"RE-PROC: <set>\" in the alert frame when a re-proc window opens. Danger alerts always take priority.",
        default = def.sets.reprocAlert,
        getFunction = function() return sv.sets.reprocAlert end,
        setFunction = function(value) sv.sets.reprocAlert = value end,
    })

    Add({
        type = LHAS.ST_DROPDOWN,
        label = "Re-proc sound",
        items = Tech.SOUND_CHOICES,
        default = ChoiceName(Tech.SOUND_CHOICES, def.sets.reprocSound),
        getFunction = function() return ChoiceName(Tech.SOUND_CHOICES, sv.sets.reprocSound) end,
        setFunction = function(control, itemName, itemData)
            sv.sets.reprocSound = (itemData and itemData.data) or "NONE"
        end,
    })

    AddSlider("Sets position X", "Left / right offset from the screen centre.",
        sv.sets, def.sets, "offsetX", -halfW, halfW, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Sets position Y", "Up / down offset from the screen centre (negative is up).",
        sv.sets, def.sets, "offsetY", -halfH, halfH, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Sets scale", nil,
        sv.sets, def.sets, "scale", 0.5, 2, 0.05, "%.2f", "x", Refresh)
    AddSlider("Set icon size", "Base icon size before scale (default 40).",
        sv.sets, def.sets, "iconSize", 20, 80, 1, "%.0f", nil, Refresh)
    AddSlider("Gap between set icons", "Base gap before scale (default 4).",
        sv.sets, def.sets, "spacing", 0, 20, 1, "%.0f", nil, Refresh)
    AddSlider("Set timer text size", "Size of the countdown on the icons, before scale (default 18).",
        sv.sets, def.sets, "fontSize", 8, 40, 1, "%.0f", nil, Refresh)

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Border shows time left",
        tooltip = "On: the border is green while the buff is fresh, orange at half time and red as it is about to run out. Off: the border is the set's own colour.",
        default = def.sets.timeColors,
        getFunction = function() return sv.sets.timeColors end,
        setFunction = function(value)
            sv.sets.timeColors = value
            Tech.UI.RequestUpdate()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Stack set icons in a column",
        tooltip = "Off: icons side by side. On: icons top to bottom.",
        default = def.sets.vertical,
        getFunction = function() return sv.sets.vertical end,
        setFunction = function(value)
            sv.sets.vertical = value
            Refresh()
        end,
    })

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Major Debuffs" })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show Major debuff tracker",
        tooltip = "Icons with timers for Major debuffs on your current target and on you. Works in every zone.",
        default = def.debuffs.enabled,
        getFunction = function() return sv.debuffs.enabled end,
        setFunction = function(value)
            sv.debuffs.enabled = value
            Tech.RefreshActivation()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show on my target",
        default = def.debuffs.showTarget,
        getFunction = function() return sv.debuffs.showTarget end,
        setFunction = function(value)
            sv.debuffs.showTarget = value
            Tech.Debuffs.RefreshRegistrations()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show on me",
        default = def.debuffs.showSelf,
        getFunction = function() return sv.debuffs.showSelf end,
        setFunction = function(value)
            sv.debuffs.showSelf = value
            Tech.Debuffs.RefreshRegistrations()
        end,
    })

    for i = 1, #data.DEBUFF_ORDER do
        local key = data.DEBUFF_ORDER[i]
        local debuff = data.MAJOR_DEBUFFS[key]
        local colorTag = debuff.color:gsub("#", "")
        Add({
            type = LHAS.ST_CHECKBOX,
            label = "|c" .. colorTag .. debuff.label .. "|r",
            default = true,
            getFunction = function() return sv.debuffs.items[key].enabled end,
            setFunction = function(value)
                sv.debuffs.items[key].enabled = value
                Tech.UI.RequestUpdate()
            end,
        })
    end

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Debuff border shows time left",
        tooltip = "On: the border is green while the debuff is fresh, orange at half time and red as it is about to run out (a refresh turns it green again). Off: the border is the debuff's own colour.",
        default = def.debuffs.timeColors,
        getFunction = function() return sv.debuffs.timeColors end,
        setFunction = function(value)
            sv.debuffs.timeColors = value
            Tech.UI.RequestUpdate()
        end,
    })

    AddSlider("Debuffs position X", "Left / right offset from the screen centre.",
        sv.debuffs, def.debuffs, "offsetX", -halfW, halfW, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Debuffs position Y", "Up / down offset from the screen centre (negative is up).",
        sv.debuffs, def.debuffs, "offsetY", -halfH, halfH, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Debuffs scale", nil,
        sv.debuffs, def.debuffs, "scale", 0.5, 2, 0.05, "%.2f", "x", Refresh)
    AddSlider("Debuff icon size", "Base icon size before scale (default 34).",
        sv.debuffs, def.debuffs, "iconSize", 16, 64, 1, "%.0f", nil, Refresh)
    AddSlider("Debuff text size", "Size of the countdown on the icons and the row labels, before scale (default 15).",
        sv.debuffs, def.debuffs, "fontSize", 8, 32, 1, "%.0f", nil, Refresh)

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Siege Icons" })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show siege icons",
        tooltip = "While enemy siege hits you, its icon shows with a countdown: fire, cold-fire (blue), oil and meatbag. Works where Tech listens (PvP zones by default), also with danger alerts switched off.",
        default = def.siege.enabled,
        getFunction = function() return sv.siege.enabled end,
        setFunction = function(value)
            sv.siege.enabled = value
            if not value then
                Tech.Siege.Reset()
            end
            Tech.RefreshActivation()
        end,
    })

    for i = 1, #data.SIEGE_ORDER do
        local key = data.SIEGE_ORDER[i]
        local entry = data.DANGER[key]
        local colorTag = entry.color:gsub("#", "")
        Add({
            type = LHAS.ST_CHECKBOX,
            label = "|c" .. colorTag .. entry.label .. "|r",
            tooltip = string.format("Shows %.0f s after a hit, or the exact burn time when the game reports one.", entry.tile.duration),
            default = true,
            getFunction = function() return sv.siege.items[key].enabled end,
            setFunction = function(value)
                sv.siege.items[key].enabled = value
                Tech.UI.RequestUpdate()
            end,
        })
    end

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Siege border shows time left",
        tooltip = "On: the border is green when siege hits you, orange at half time and red as the countdown runs out (a new hit turns it green again). Off: the border is the siege type's own colour.",
        default = def.siege.timeColors,
        getFunction = function() return sv.siege.timeColors end,
        setFunction = function(value)
            sv.siege.timeColors = value
            Tech.UI.RequestUpdate()
        end,
    })

    AddSlider("Siege position X", "Left / right offset from the screen centre.",
        sv.siege, def.siege, "offsetX", -halfW, halfW, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Siege position Y", "Up / down offset from the screen centre (negative is up).",
        sv.siege, def.siege, "offsetY", -halfH, halfH, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Siege scale", nil,
        sv.siege, def.siege, "scale", 0.5, 2, 0.05, "%.2f", "x", Refresh)
    AddSlider("Siege icon size", "Base icon size before scale (default 44).",
        sv.siege, def.siege, "iconSize", 20, 80, 1, "%.0f", nil, Refresh)
    AddSlider("Siege timer text size", "Size of the countdown on the icons, before scale (default 20).",
        sv.siege, def.siege, "fontSize", 8, 40, 1, "%.0f", nil, Refresh)

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Riposte (Champion star)" })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show Riposte",
        tooltip = "Only while Riposte is slotted on your Champion bar. A block arms it: the icon pulses gold and says HIT until your next direct damage uses it. Then it turns grey and counts the rest of the 5 s cooldown down.",
        default = def.riposte.enabled,
        getFunction = function() return sv.riposte.enabled end,
        setFunction = function(value)
            sv.riposte.enabled = value
            Tech.RefreshActivation()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show Riposte while ready",
        tooltip = "On: the icon stays up and says READY while Riposte is off cooldown. Off: it only shows during the 5 s after a block.",
        default = def.riposte.showReady,
        getFunction = function() return sv.riposte.showReady end,
        setFunction = function(value)
            sv.riposte.showReady = value
            Tech.UI.RequestUpdate()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Riposte border shows time left",
        tooltip = "On: while your hit is armed the border fades from green to orange to red. Off: the border stays gold.",
        default = def.riposte.timeColors,
        getFunction = function() return sv.riposte.timeColors end,
        setFunction = function(value)
            sv.riposte.timeColors = value
            Tech.UI.RequestUpdate()
        end,
    })

    AddSlider("Riposte position X", "Left / right offset from the screen centre.",
        sv.riposte, def.riposte, "offsetX", -halfW, halfW, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Riposte position Y", "Up / down offset from the screen centre (negative is up).",
        sv.riposte, def.riposte, "offsetY", -halfH, halfH, POSITION_STEP, "%.0f", nil, Refresh)
    AddSlider("Riposte scale", nil,
        sv.riposte, def.riposte, "scale", 0.5, 2, 0.05, "%.2f", "x", Refresh)
    AddSlider("Riposte icon size", "Base icon size before scale (default 40).",
        sv.riposte, def.riposte, "iconSize", 20, 80, 1, "%.0f", nil, Refresh)
    AddSlider("Riposte timer text size", "Size of the countdown on the icon, before scale (default 18).",
        sv.riposte, def.riposte, "fontSize", 8, 40, 1, "%.0f", nil, Refresh)

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "FPS & Ping" })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show FPS and ping",
        tooltip = "Your framerate and ping in the bottom-left corner of the screen. The numbers turn yellow, then red, as FPS drops or ping climbs. Updates twice a second.",
        default = def.perf.enabled,
        getFunction = function() return sv.perf.enabled end,
        setFunction = function(value)
            sv.perf.enabled = value
            Tech.Perf.Refresh()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show FPS",
        default = def.perf.showFps,
        getFunction = function() return sv.perf.showFps end,
        setFunction = function(value)
            sv.perf.showFps = value
            Tech.Perf.Refresh()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Show ping",
        default = def.perf.showPing,
        getFunction = function() return sv.perf.showPing end,
        setFunction = function(value)
            sv.perf.showPing = value
            Tech.Perf.Refresh()
        end,
    })

    AddSlider("FPS / ping position X", "Right offset from the bottom-left corner of the screen.",
        sv.perf, def.perf, "offsetX", 0, halfW * 2, POSITION_STEP / 2, "%.0f", nil, Refresh)
    AddSlider("FPS / ping position Y", "Up offset from the bottom-left corner (negative is up).",
        sv.perf, def.perf, "offsetY", -halfH * 2, 0, POSITION_STEP / 2, "%.0f", nil, Refresh)
    AddSlider("FPS / ping scale", nil,
        sv.perf, def.perf, "scale", 0.5, 2, 0.05, "%.2f", "x", Refresh)
    AddSlider("FPS / ping text size", "Base text size before scale (default 18).",
        sv.perf, def.perf, "fontSize", 10, 36, 1, "%.0f", nil, Refresh)

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Group Sync (LibGroupBroadcast)" })

    Add({
        type = LHAS.ST_LABEL,
        label = function() return Tech.Sync.GetStatusText() end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Share my casts with my group",
        tooltip = "Sends the exact timing of your own Deep Fissure, Proximity Detonation, Incinerate, Soul of Flame and Heart of Flame to group members who also run Tech. Needs LibGroupBroadcast.",
        default = def.sync.send,
        getFunction = function() return sv.sync.send end,
        setFunction = function(value) sv.sync.send = value end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Use casts shared by my group",
        tooltip = "Shows exact bars for group members who run Tech, even when the game does not send you their cast. Needs LibGroupBroadcast.",
        default = def.sync.receive,
        getFunction = function() return sv.sync.receive end,
        setFunction = function(value) sv.sync.receive = value end,
    })

    panel:AddSettings(GuardSettings(settings))
end

-- Second panel: alert text per alert type (edit boxes open the on-screen keyboard).
local function BuildTextPanel(LHAS)
    local sv = Tech.sv
    local data = Tech.Data

    local panel = LHAS:AddAddon(Tech.displayName .. ": Alert Text", {
        allowDefaults = true,
        allowRefresh  = true,
    })

    local settings = {
        {
            type = LHAS.ST_LABEL,
            label = "Change the text shown for each alert. Leave a box empty to go back to the default.",
        },
    }

    for i = 1, #data.DANGER_ORDER do
        local key = data.DANGER_ORDER[i]
        local entry = data.DANGER[key]
        settings[#settings + 1] = {
            type = LHAS.ST_EDIT,
            label = entry.label,
            tooltip = "Default: " .. entry.text,
            maxChars = 40,
            default = entry.text,
            getFunction = function() return Tech.GetAlertText(key) end,
            setFunction = function(value)
                local text = zo_strtrim(tostring(value or ""))
                -- Empty or the default: store nothing, so future default
                -- texts from updates apply automatically.
                if text == "" or text == entry.text then
                    text = nil
                end
                sv.alerts.categories[key].text = text
            end,
        }
    end

    panel:AddSettings(GuardSettings(settings))
end

-- Third panel: synergy priority. Pick-and-place, so it works with a
-- controller: press a synergy to pick it up, then press the row it should
-- move to (or press it again to put it back).
local function BuildSynergyPanel(LHAS)
    local Syn = Tech.Synergy
    local picked              -- list position picked up, or nil
    local panel

    local function RefreshPanel()
        if panel and panel.UpdateControls then
            panel:UpdateControls()
        else
            Settings.Refresh()
        end
    end

    panel = LHAS:AddAddon(Tech.displayName .. ": Synergy Priority", {
        allowDefaults = true,
        allowRefresh  = true,
        defaultsFunction = Tech.Guard(ERROR_TAG, function()
            picked = nil
            Syn.ResetOrder()
            Syn.SetEnabled(Tech.defaults.synergy.enabled)
        end),
    })

    local settings = {
        {
            type = LHAS.ST_CHECKBOX,
            label = "Use my synergy priority",
            tooltip = "On: when several synergies are in range, the one highest in the list below is offered first. Off: the game's own order (Tech removes only its own changes).",
            default = Tech.defaults.synergy.enabled,
            getFunction = function() return Tech.sv.synergy.enabled end,
            setFunction = function(value)
                Syn.SetEnabled(value)
                RefreshPanel()
            end,
        },
        {
            type = LHAS.ST_LABEL,
            label = function() return Syn.GetStatusText() end,
        },
        {
            type = LHAS.ST_LABEL,
            label = "Top = offered first. Press a synergy to pick it up, then press the place it should move to. Press it again to put it back.",
        },
    }

    for i = 1, #Tech.Data.SYNERGY_ORDER do
        settings[#settings + 1] = {
            type = LHAS.ST_BUTTON,
            label = function()
                local name, source = Syn.GetNames(Syn.GetOrder()[i])
                if picked == i then
                    return string.format("|cFFD54A> %d. %s%s|r", i, name, source and ("  (" .. source .. ")") or "")
                end
                return string.format("%d. %s%s", i, name, source and ("  |c9CA3AF(" .. source .. ")|r") or "")
            end,
            tooltip = function()
                if not picked then
                    return "Press to pick this synergy up and move it."
                elseif picked == i then
                    return "Press again to put it back where it was."
                end
                local name = Syn.GetNames(Syn.GetOrder()[picked])
                return string.format("Press to move %s to place %d.", name, i)
            end,
            buttonText = function()
                if not picked then
                    return "Move"
                elseif picked == i then
                    return "Put back"
                end
                return "Place here"
            end,
            clickHandler = function()
                if not picked then
                    picked = i
                elseif picked == i then
                    picked = nil
                else
                    Syn.Move(picked, i)
                    picked = nil
                end
                RefreshPanel()
            end,
        }
    end

    settings[#settings + 1] = {
        type = LHAS.ST_BUTTON,
        label = "Reset to the default order",
        tooltip = "Nova (Supernova, Gravity Crush) and Fulminating Rune (Runebreak) on top, teleport synergies last.",
        buttonText = "Reset",
        clickHandler = function()
            picked = nil
            Syn.ResetOrder()
            RefreshPanel()
        end,
    }
    settings[#settings + 1] = {
        type = LHAS.ST_BUTTON,
        label = "List synergies in range (chat)",
        tooltip = "Prints every synergy you can use right now, with its ID and priority (/tech synergies). Use it to report a synergy that does not follow your order.",
        buttonText = "List",
        clickHandler = function() Syn.PrintAvailable() end,
    }

    panel:AddSettings(GuardSettings(settings))
end

function Settings.Initialize()
    local LHAS = LibHarvensAddonSettings
    if not LHAS or not LHAS.AddAddon then
        Tech.Print("LibHarvensAddonSettings is missing, so there is no settings menu. Install it from the add-on browser.")
        return
    end
    -- Each page is built on its own, so a problem in one never removes
    -- the others.
    Tech.RunGuarded("Tech settings", BuildMainPanel, LHAS)
    Tech.RunGuarded("Tech settings", BuildTextPanel, LHAS)
    Tech.RunGuarded("Tech settings", BuildSynergyPanel, LHAS)
end
