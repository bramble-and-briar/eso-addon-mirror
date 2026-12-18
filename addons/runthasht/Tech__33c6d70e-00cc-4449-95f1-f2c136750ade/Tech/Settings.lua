--[[
    Tech - Settings.lua
    ------------------------------------------------------------------
    Gamepad-friendly settings built with LibHarvensAddonSettings, the
    settings library that works on PS5 / Xbox (LibAddonMenu-2.0 on console
    only converts its panels into this library anyway). Two entries appear
    under Settings > Add-ons:

      "Tech"              toggles, preview, move / scale, sizes, group sync
      "Tech: Alert Text"  edit the on-screen text per alert

    Positioning both HUD frames with a controller:
      1. Turn on "Test Bars & Alerts (preview)". Both frames stay visible
         over this menu with a looping sample alert and sample bars.
      2. Change the Position X / Y and Scale sliders with left / right on
         the D-pad or stick. The frames move and resize live, and every
         value is saved to SavedVariables (TechSavedVars).
      3. Turn the preview off (it also turns itself off in combat).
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

local function SoundNameFor(soundKey)
    for i = 1, #Tech.SOUND_CHOICES do
        local choice = Tech.SOUND_CHOICES[i]
        if choice.data == soundKey then
            return choice.name
        end
    end
    return Tech.SOUND_CHOICES[1].name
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
        defaultsFunction = function()
            Tech.RefreshActivation()
            Refresh()
        end,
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
        tooltip = "Listen for combat only in Cyrodiil, Imperial City and battlegrounds. Saves performance in PvE.",
        default = def.pvpOnly,
        getFunction = function() return sv.pvpOnly end,
        setFunction = function(value)
            sv.pvpOnly = value
            Tech.RefreshActivation()
        end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Test Bars & Alerts (preview)",
        tooltip = "Shows a looping sample alert and one sample bar per skill, on top of this menu, so you can position and scale both frames with the sliders below. Turns itself off when you enter combat or change zone.",
        default = false,
        getFunction = function() return Tech.state.preview end,
        setFunction = function(value) Tech.SetPreview(value) end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Unlock frames (show outlines / mouse drag on PC)",
        tooltip = "Draws an outline around both frames and lets a mouse drag them on PC. On console use the X / Y sliders.",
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
        default = SoundNameFor(def.alerts.sound),
        getFunction = function() return SoundNameFor(sv.alerts.sound) end,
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
        type = LHAS.ST_CHECKBOX,
        label = "Show account names instead of characters",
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
    AddSlider("Bar width", "Base width before scale.",
        sv.bars, def.bars, "width", 150, 600, 10, "%.0f", nil, Refresh)
    AddSlider("Bar height", "Base height before scale.",
        sv.bars, def.bars, "height", 14, 48, 1, "%.0f", nil, Refresh)
    AddSlider("Bar text size", "Base text size before scale.",
        sv.bars, def.bars, "fontSize", 12, 32, 1, "%.0f", nil, Refresh)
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
        local colorTag = entry.color:gsub("#", "")
        Add({
            type = LHAS.ST_CHECKBOX,
            label = "|c" .. colorTag .. entry.label .. "|r",
            tooltip = string.format("Bar colour %s, timer %.1f s.", entry.color, entry.duration),
            default = true,
            getFunction = function() return sv.bars.skills[key].enabled end,
            setFunction = function(value)
                sv.bars.skills[key].enabled = value
                if not value then
                    Tech.RemoveSkillBursts(key)
                end
            end,
        })
    end

    --------------------------------------------------------------------
    Add({ type = LHAS.ST_SECTION, label = "Group Sync (LibGroupBroadcast)" })

    Add({
        type = LHAS.ST_LABEL,
        label = function() return Tech.Sync.GetStatusText() end,
    })

    Add({
        type = LHAS.ST_CHECKBOX,
        label = "Share my casts with my group",
        tooltip = "Sends the exact detonation time of your own Deep Fissure, Proximity Detonation, Incinerate and Deep Breath to group members who also run Tech. Needs LibGroupBroadcast.",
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

    panel:AddSettings(settings)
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
                if text == "" then
                    text = entry.text
                end
                sv.alerts.categories[key].text = text
            end,
        }
    end

    panel:AddSettings(settings)
end

function Settings.Initialize()
    local LHAS = LibHarvensAddonSettings
    if not LHAS or not LHAS.AddAddon then
        Tech.Print("LibHarvensAddonSettings is missing, so there is no settings menu. Install it from the add-on browser.")
        return
    end
    BuildMainPanel(LHAS)
    BuildTextPanel(LHAS)
end
