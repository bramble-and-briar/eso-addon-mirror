local PS = PixelSquad

local function Color(key)
    local d = PS.defaults.colors[key]
    return { d[1], d[2], d[3], d[4], r = d[1], g = d[2], b = d[3], a = d[4] }
end

function PS.BuildSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local sv, d = PS.sv, PS.defaults

    LAM:RegisterAddonPanel("PixelSquadPanel", {
        type = "panel",
        name = "Pixel Squad",
        displayName = "|cB04FD0Pixel Squad|r",
        author = "xxjuggyxx",
        version = PS.version,
        slashCommand = "/pixelsquad",
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local function Check(name, key, tooltip)
        return { type = "checkbox", name = name, tooltip = tooltip, default = d[key],
            getFunc = function() return sv[key] end,
            setFunc = function(value) sv[key] = value PS.Rebuild() end }
    end
    local function Slider(name, key, min, max, step, tooltip)
        return { type = "slider", name = name, tooltip = tooltip, min = min, max = max, step = step,
            decimals = step < 1 and 1 or 0, default = d[key],
            getFunc = function() return sv[key] end,
            setFunc = function(value) sv[key] = value PS.Rebuild() end }
    end
    local function Choice(name, key, choices, values)
        return { type = "dropdown", name = name, choices = choices, choicesValues = values, default = d[key],
            getFunc = function() return sv[key] end,
            setFunc = function(value) sv[key] = value PS.Rebuild() end }
    end

    -- Saved as a multiplier, shown as a percentage. "whole" is the saved value that means 100%.
    local function Percent(name, key, min, max, whole, tooltip)
        return { type = "slider", name = name, tooltip = tooltip, min = min, max = max, step = 1, decimals = 0,
            default = zo_round(d[key] / whole * 100),
            getFunc = function() return zo_round(sv[key] / whole * 100) end,
            setFunc = function(value) sv[key] = value * whole / 100 PS.Rebuild() end }
    end
    local function Words(name, key, longest)
        return { type = "editbox", name = name, default = d[key], maxChars = longest or 14,
            getFunc = function() return sv[key] end,
            setFunc = function(value) sv[key] = value ~= "" and value or d[key] PS.Rebuild() end }
    end
    local function Status(found) return found and "|c4FDC54found|r" or "|cE62933missing|r" end
    local options = {
        { type = "description", text = "Ult sharing (LibGroupCombatStats): " .. Status(PS.ultStats)
            .. "\nMagicka and stamina sharing (LibGroupResources): " .. Status(PS.resources)
            .. "\nWorks with anyone using the same libraries, including Artaeum Group Tool users." },
        { type = "checkbox", name = "Preview with a pretend group", default = false,
            tooltip = "Shows the frames so you can move and colour them while solo. Turns itself off when a fight starts.",
            getFunc = function() return PS.preview end,
            setFunc = function(value) PS.SetPreview(value) end },
        { type = "slider", name = "Preview players", min = 1, max = PS.MAX_MEMBERS, step = 1, default = 4,
            getFunc = function() return PS.previewCount end,
            setFunc = function(value) PS.previewCount = value PS.Rebuild() end },

        { type = "header", name = "Position and size" },
        { type = "checkbox", name = "Unlock to drag with the mouse", default = false, isPCOnly = true,
            getFunc = function() return not sv.locked end,
            setFunc = function(value) sv.locked = not value PS.Rebuild() end },
        Slider("Left / right", "x", 0, zo_floor(GuiRoot:GetWidth()), 1),
        Slider("Up / down", "y", 0, zo_floor(GuiRoot:GetHeight()), 1),
        Percent("Overall size (%)", "size", 20, 400, 2, "Scales everything together, 1% at a time."),
        Check("Extra sharp pixels (fewer sizes)", "snapSize", "Only allows sizes that fit whole screen pixels, so the size moves in big jumps. Leave off to use every size."),
        Percent("Name and callout size (%)", "nameScale", 40, 300, 1),
        Percent("Number size (%)", "numberScale", 40, 300, 1, "Numbers never grow past the bar or ult box they sit in."),
        Slider("Bar length", "barWidth", 60, 400, 1),
        Slider("Bar height", "barHeight", 12, 60, 1),
        Slider("Magicka and stamina line height", "lineHeight", 1, 12, 1),
        Check("Compact layout", "compact", "Pulls the name, bar and ults tightly together."),
        Check("Fill gaps", "fillGaps", "If someone does not share ults, magicka or stamina, their health bar grows into the empty space."),
        Slider("Space between players", "rowGap", 0, 40, 1),
        Slider("Players per column", "perColumn", 1, PS.MAX_MEMBERS, 1),

        { type = "header", name = "Opacity" },
        Slider("Overall opacity (%)", "opacity", 10, 100, 1, "See-through for the whole add-on."),
        Slider("Bar background opacity (%)", "barBackOpacity", 0, 100, 1, "Just the empty part of the health bar."),

        { type = "header", name = "What to show" },
        Check("Remove the @ from names", "hideAt"),
        Check("Show yourself", "showSelf"),
        Check("Put the leader first", "leaderFirst"),
        Check("Leader crown", "showCrown"),
        Percent("Crown size (%)", "crownScale", 40, 300, 1),
        Check("Magicka and stamina lines", "showLines"),
        Check("Shields", "showShield", "Light blue over the missing health. Any extra shield shows as a strip on top of the health."),
        Check("Ultimates", "showUlts"),
        Check("Shine on the health bar", "barShine"),
        Check("Hide the game's own group frames", "hideGameFrames"),
        Slider("Bar glide time (milliseconds)", "glide", 0, 400, 10, "Higher is softer, lower is snappier. 0 turns gliding off."),
        Choice("Health number", "healthText", { "36.1k", "95%", "36.1k 95%", "Off" }, { "value", "percent", "both", "none" }),
        Slider("Low health colour below (%)", "lowHealth", 0, 90, 5, "0 keeps one colour."),
        Slider("Fade when out of range (%)", "rangeFade", 10, 100, 5, "100 means no fade."),

        { type = "header", name = "Ults ready message" },
        Check("Show how many ults are ready", "showReady", "Counts players in your group with an ult ready, once each. Hidden when nobody has one."),
        Words("Message (x becomes the number)", "readyText", 24),
        Percent("Message size (%)", "readyScale", 40, 400, 1),
        Choice("Message position", "readyAlign", { "Left", "Centre", "Right" }, { "left", "center", "right" }),
        Slider("Only show from this many ults", "readyFrom", 1, PS.MAX_MEMBERS, 1),

        { type = "header", name = "Ults and callouts" },
        Check("Glow when an ult is ready", "showGlow"),
        Choice("Glow style", "glowStyle", { "Flicker", "Slow pulse", "Steady" }, { "flicker", "pulse", "steady" }),
        Slider("Flicker strength (%)", "flicker", 10, 100, 5, "Low is a faint shimmer, high is a lively flame."),
        Choice("Number on a charging ult", "ultText", { "Percent", "Ult points", "Off" }, { "percent", "points", "none" }),
        Check("Show the ULTED! callout", "showUlted"),
        Words("Ult callout words", "ultedText"),
        Slider("Ult callout time (seconds)", "ultedSeconds", 1, 10, 1),
        Check("Show the DIED! callout", "showDied", "Stays up until they are back on their feet."),
        Words("Death callout words", "diedText"),
        Words("Offline words", "offlineText"),
    }

    for _, group in ipairs(PS.colorGroups) do
        local controls = {}
        for _, entry in ipairs(group[2]) do
            local key = entry[1]
            controls[#controls + 1] = { type = "colorpicker", name = entry[2], default = Color(key),
                getFunc = function() return unpack(sv.colors[key]) end,
                setFunc = function(r, g, b, a)
                    sv.colors[key] = { r, g, b, a or 1 }
                    PS.Rebuild()
                end }
        end
        options[#options + 1] = { type = "submenu", name = group[1], controls = controls }
    end

    LAM:RegisterOptionControls("PixelSquadPanel", options)
end
