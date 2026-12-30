-- The PixelPullTimer page in the add-on settings menu.
PixelPullTimer = PixelPullTimer or {}
local PPT = PixelPullTimer

local SET_NAMES = { DC = "Dark Convergence", ROA = "Rush of Agony" }
local CUSTOM = "Custom"

PPT.presets = {
    { "Convergence Purple", 0.80, 0.21, 0.95 },
    { "Magenta",            0.78, 0.18, 0.66 },
    { "Violet",             0.55, 0.27, 0.80 },
    { "Indigo",             0.36, 0.30, 0.90 },
    { "Lavender",           0.72, 0.60, 1.00 },
    { "Navy",               0.16, 0.28, 0.70 },
    { "Royal Blue",         0.20, 0.42, 1.00 },
    { "Sky Blue",           0.20, 0.66, 0.96 },
    { "Ice",                0.65, 0.92, 1.00 },
    { "Cyan",               0.10, 0.90, 0.95 },
    { "Teal",               0.12, 0.62, 0.62 },
    { "Mint",               0.45, 0.97, 0.75 },
    { "Emerald",            0.08, 0.72, 0.40 },
    { "Green",              0.27, 0.85, 0.20 },
    { "Lime",               0.68, 0.96, 0.18 },
    { "Yellow",             1.00, 0.90, 0.16 },
    { "Gold",               0.95, 0.70, 0.20 },
    { "Orange",             1.00, 0.52, 0.12 },
    { "Ember",              1.00, 0.34, 0.12 },
    { "Red",                0.95, 0.15, 0.15 },
    { "Blood",              0.62, 0.06, 0.10 },
    { "Hot Pink",           1.00, 0.25, 0.60 },
    { "Pink",               1.00, 0.62, 0.80 },
    { "Bronze",             0.72, 0.45, 0.26 },
    { "White",              1.00, 1.00, 1.00 },
    { "Silver",             0.70, 0.74, 0.80 },
    { "Shadow",             0.34, 0.32, 0.40 },
}

local function PresetName(c)
    for _, p in ipairs(PPT.presets) do
        if math.abs(p[2] - c[1]) < 0.006 and math.abs(p[3] - c[2]) < 0.006
            and math.abs(p[4] - c[3]) < 0.006 then
            return p[1]
        end
    end
    return CUSTOM
end

function PPT.CreateSettings()
    -- LibVotans is the same library under a new name, so either one works.
    local LIB = LibHarvensAddonSettings or LibVotans
    if not LIB then return end

    local sv, defaults = PPT.sv, PPT.defaults
    local panel = LIB:AddAddon("PixelPullTimer", { allowDefaults = true, allowRefresh = true })
    if not panel then return end

    local function Section(label)
        panel:AddSetting({ type = LIB.ST_SECTION, label = label })
    end
    local function Check(key, label, tooltip, disable)
        panel:AddSetting({
            type = LIB.ST_CHECKBOX, label = label, tooltip = tooltip, disable = disable,
            default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value) sv[key] = value PPT.Apply() end,
        })
    end
    local function Slider(key, label, tooltip, min, max, step, unit)
        panel:AddSetting({
            type = LIB.ST_SLIDER, label = label, tooltip = tooltip,
            min = min, max = max, step = step, format = "%.0f", unit = unit or "",
            default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value) sv[key] = value PPT.Apply() end,
        })
    end
    local function Colour(key, label, tooltip, disable)
        local d = defaults[key]
        panel:AddSetting({
            type = LIB.ST_COLOR, label = label, tooltip = tooltip, disable = disable,
            default = { d[1], d[2], d[3], d[4] or 1 },
            getFunction = function()
                local c = sv[key]
                return c[1], c[2], c[3], c[4] or 1
            end,
            setFunction = function(r, g, b, a)
                sv[key] = { r, g, b, d[4] and a or nil }
                PPT.Apply()
            end,
        })
    end

    Section("Character")
    panel:AddSetting({
        type = LIB.ST_CHECKBOX, label = "Use on this character",
        tooltip = "Turn this on only for the characters that wear the set. The bar stays off on all your others.",
        default = false,
        getFunction = PPT.IsOnForCharacter,
        setFunction = PPT.SetOnForCharacter,
    })

    Section("Set")
    panel:AddSetting({
        type = LIB.ST_DROPDOWN, label = "Set you are using",
        tooltip = "The bar only times this set, and shows its name above the bar.",
        items = { { name = SET_NAMES.DC, data = "DC" }, { name = SET_NAMES.ROA, data = "ROA" } },
        default = SET_NAMES[defaults.set],
        getFunction = function() return SET_NAMES[sv.set] end,
        setFunction = function(_, name)
            local new = name == SET_NAMES.ROA and "ROA" or "DC"
            if new ~= sv.set then
                sv.set = new
                PPT.SetChanged()
            end
        end,
    })
    Check("pve", "Use in PvE", "Dungeons, trials, arenas and the open world.")
    Check("pvp", "Use in PvP", "Cyrodiil, Imperial City, battlegrounds and other Alliance War zones.")

    Section("Position")
    panel:AddSetting({
        type = LIB.ST_CHECKBOX, label = "Keep preview on",
        tooltip = "Shows a test countdown while you set the bar up. On PC you can also drag the bar while this is on. Turn it off when you are done.",
        default = false,
        getFunction = PPT.IsPreviewLocked,
        setFunction = PPT.SetPreviewLocked,
    })
    local halfW = math.floor(GuiRoot:GetWidth() / 2 / 5) * 5
    local halfH = math.floor(GuiRoot:GetHeight() / 2 / 5) * 5
    Slider("x", "Left / right", "0 is the middle of the screen.", -halfW, halfW, 5)
    Slider("y", "Up / down", "0 is the middle of the screen. Lower numbers move it up.", -halfH, halfH, 5)
    Slider("scale", "Size", nil, 40, 250, 5, "%")
    Slider("opacity", "Opacity", nil, 20, 100, 5, "%")

    Section("Bar colours")
    local items = {}
    for _, p in ipairs(PPT.presets) do items[#items + 1] = { name = p[1], data = p[1] } end
    items[#items + 1] = { name = CUSTOM, data = CUSTOM }
    panel:AddSetting({
        type = LIB.ST_DROPDOWN, label = "Bar colour",
        tooltip = "Pick a ready-made colour, or mix your own with the next setting.",
        items = items, default = PresetName(defaults.bar),
        getFunction = function() return PresetName(sv.bar) end,
        setFunction = function(_, name)
            for _, p in ipairs(PPT.presets) do
                if p[1] == name then sv.bar = { p[2], p[3], p[4] } end
            end
            PPT.Apply()
        end,
    })
    Colour("bar", "Mix your own bar colour")
    Check("ownStripe", "Choose the dark stripe", "Off: the dark stripe is a deeper shade of the bar colour.")
    Colour("stripe", "Dark stripe colour", nil, function() return not sv.ownStripe end)
    Colour("frame", "Frame colour")
    Colour("empty", "Empty bar colour", "The part of the bar that has run out.")

    Section("Text and icon")
    Check("showName", "Show set name")
    Check("ownText", "Choose the name colour", "Off: a lighter shade of the bar colour.")
    Colour("text", "Name colour", nil, function() return not sv.ownText end)
    Check("showNumber", "Show countdown number")
    Colour("number", "Number colour")
    Check("showIcon", "Show icon")
    Check("ownIcon", "Choose the icon colour", "Off: the icon border and glow match the bar.")
    Colour("icon", "Icon colour", nil, function() return not sv.ownIcon end)

    Section("Behaviour")
    Check("showReady", "Show READY when the set is up", "Off: the bar only appears while the set is on cooldown.")
    Check("drain", "Bar empties as time runs out", "Off: the bar fills up instead.")
    Check("movingStripes", "Moving stripes")

    Section("Advanced")
    Slider("cooldownDC", "Dark Convergence cooldown", "Only change this if a game update changes the set.", 1, 60, 1, " s")
    Slider("cooldownROA", "Rush of Agony cooldown", "Only change this if a game update changes the set.", 1, 60, 1, " s")
    Check("log", "Write procs to chat", "Shows why the timer started, or why something was ignored. For fixing problems.")
end
