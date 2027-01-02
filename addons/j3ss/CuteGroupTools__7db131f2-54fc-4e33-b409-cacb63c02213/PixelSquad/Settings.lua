local PS = PixelSquad

local function Color(key)
    local d = PS.defaults.colors[key]
    return { d[1], d[2], d[3], d[4], r = d[1], g = d[2], b = d[3], a = d[4] }
end

local EFFECT_NAMES = { "Sparkles", "Flames", "Lightning", "Spinning rays", "Pulse rings", "Comet", "Vortex", "Glitch", "Hearts", "Confetti",
    "Snow", "Bubbles", "Circling lights", "Light sweep", "Bounce", "None" }
local EFFECT_KEYS = { "sparkle", "flames", "lightning", "rays", "rings", "comet", "vortex", "glitch", "hearts", "confetti",
    "snow", "bubbles", "orbit", "sweep", "bounce", "none" }

-- Every setting has a rule that turns whatever the menu or an old save hands over into a value that can be drawn.
-- A rule gives nothing back when the value makes no sense, and then the setting stays as it was.
local rules = {}

-- Settings that only change colours, words or movement. These never move or resize anything.
local PAINT_ONLY = {}
for _, key in ipairs({ "gradient", "gradientCount", "gradientFlow", "opacity", "barBackOpacity", "hideAt", "namePos", "healthPos", "healthText", "distanceFrom", "farFrom",
    "glide", "lowHealth", "rangeFade", "readyText", "readyFrom", "showGlow", "glowStyle", "flicker", "ultEffect", "ultEffect2", "effectOwn",
    "effectSpeed", "effectSize", "burstStyle", "ultedText", "ultedSeconds", "diedText", "offlineText", "calloutStyle", "calloutFlash", "calloutRainbow",
    "showUlted", "showDied", "showShield", "showSelf", "showSolo", "hideInMenus", "leaderFirst", "hideGameFrames", "showCP", "showClass", "showDistance" }) do
    PAINT_ONLY[key] = true
end

local function Number(value)
    value = tonumber(value)
    if value and value == value and zo_abs(value) < 1e6 then return value end
end

local function CheckColor(c, fallback)
    if type(c) ~= "table" then c = fallback end
    local out = {}
    for i = 1, 4 do out[i] = zo_clamp(Number(c[i]) or fallback[i], 0, 1) end
    return out
end

-- Puts back anything missing or broken in the saved settings.
local function Repair(sv, d)
    for key, rule in pairs(rules) do
        local value = rule(sv[key])
        if value == nil then value = d[key] end
        if sv[key] ~= value then sv[key] = value end
    end
    if type(sv.colors) ~= "table" then sv.colors = {} end
    for key, color in pairs(d.colors) do sv.colors[key] = CheckColor(sv.colors[key], color) end
end

function PS.BuildSettings()
    local sv, d = PS.sv, PS.defaults
    -- The console menu knows a dropdown's default by its label, the PC menu by its value.
    local console = IsKeyboardUISupported and not IsKeyboardUISupported()

    local function Save(key, value)
        local good = rules[key](value)
        if good == nil or good == sv[key] then return end
        sv[key] = good
        PS.Changed(PAINT_ONLY[key] and "paint" or (key == "x" or key == "y") and "place" or "layout")
    end
    local function Default(value, choices, values)
        if console then
            for i, v in ipairs(values) do if v == value then return choices[i] end end
        end
        return value
    end
    -- Takes a dropdown's value or its label.
    local function Pick(choices, values)
        return function(value)
            for i, v in ipairs(values) do if v == value or choices[i] == value then return v end end
        end
    end

    local panel = {
        type = "panel",
        name = "Pixel Squad",
        displayName = "|cB04FD0Pixel Squad|r",
        author = "xxjuggyxx",
        version = PS.version,
        slashCommand = "/pixelsquad",
        registerForRefresh = not console,       -- on console that makes every change run through the whole menu again
        registerForDefaults = true,
    }

    local function Check(name, key, tooltip)
        rules[key] = function(value) if type(value) == "boolean" then return value end end
        return { type = "checkbox", name = name, tooltip = tooltip, default = d[key],
            getFunc = function() return sv[key] end,
            setFunc = function(value) Save(key, value) end }
    end
    local function Slider(name, key, min, max, step, tooltip)
        rules[key] = function(value)
            value = Number(value)
            return value and zo_clamp(min + zo_round((value - min) / step) * step, min, max)
        end
        return { type = "slider", name = name, tooltip = tooltip, min = min, max = max, step = step,
            decimals = step < 1 and 1 or 0, default = d[key],
            getFunc = function() return sv[key] end,
            setFunc = function(value) Save(key, value) end }
    end
    local function Choice(name, key, choices, values)
        rules[key] = Pick(choices, values)
        return { type = "dropdown", name = name, choices = choices, choicesValues = values, default = Default(d[key], choices, values),
            getFunc = function() return sv[key] end,
            setFunc = function(value) Save(key, value) end }
    end

    -- Saved as a multiplier, shown as a percentage. "whole" is the saved value that means 100%.
    local function Percent(name, key, min, max, whole, tooltip)
        rules[key] = function(value)
            value = Number(value)
            return value and zo_clamp(value, min * whole / 100, max * whole / 100)
        end
        return { type = "slider", name = name, tooltip = tooltip, min = min, max = max, step = 1, decimals = 0,
            default = zo_round(d[key] / whole * 100),
            getFunc = function() return zo_round(sv[key] / whole * 100) end,
            setFunc = function(value)
                value = Number(value)
                Save(key, value and zo_round(value) * whole / 100)
            end }
    end
    local function Words(name, key, longest)
        rules[key] = function(value) if type(value) == "string" then return value ~= "" and value or d[key] end end
        return { type = "editbox", name = name, default = d[key], maxChars = longest or 14,
            getFunc = function() return sv[key] end,
            setFunc = function(value) Save(key, value) end }
    end
    local function Font(name, key)
        return Choice(name, key, { "Classic", "Chunky", "Bubble", "Arcade", "Small caps", "Mini", "Fine", "Terminal" },
            { "classic", "chunky", "bubble", "arcade", "caps", "mini", "fine", "terminal" })
    end
    -- Picking a ready-made look copies its values into the normal options.
    local function Preset(name, list, tooltip)
        local names, keys, slot = {}, {}, list == PS.styles and "styleName" or "themeName"
        for i, look in ipairs(list) do names[i], keys[i] = look[2], look[1] end
        rules[slot] = Pick(names, keys)
        return { type = "dropdown", name = name, tooltip = tooltip, choices = names, choicesValues = keys, default = Default(d[slot], names, keys),
            getFunc = function() return sv[slot] end,
            setFunc = function(value)
                value = rules[slot](value)
                if value == nil then return end
                sv[slot] = value
                for _, look in ipairs(list) do
                    if look[1] == value then
                        if list == PS.styles then
                            for key, setting in pairs(look[3]) do sv[key] = setting end
                        else
                            for key, c in pairs(look[3]) do sv.colors[key] = { c[1], c[2], c[3], c[4] } end
                            -- A theme is a gradient unless it says otherwise, also when the bar was one plain colour before.
                            if look[1] ~= "custom" then
                                sv.gradient = look[4] or sv.gradient > 1 and sv.gradient or sv.gradientCount
                                if sv.gradient > 1 then sv.gradientCount = sv.gradient end
                            end
                        end
                    end
                end
                PS.Changed(list == PS.styles and "layout" or "paint")
            end }
    end
    local function Status(found) return found and "|c4FDC54found|r" or "|cE62933missing|r" end
    local function Picker(key, name)
        return { type = "colorpicker", name = name, default = Color(key),
            getFunc = function() return unpack(sv.colors[key]) end,
            setFunc = function(r, g, b, a)
                if not Number(r) or not Number(g) or not Number(b) then return end
                sv.colors[key] = CheckColor({ r, g, b, a or 1 }, d.colors[key])
                PS.Changed("paint")
            end }
    end
    -- One colour or a gradient, with every colour picked by hand.
    local function Whole(min, max)
        return function(value)
            value = Number(value)
            return value and zo_clamp(zo_round(value), min, max)
        end
    end
    rules.gradient, rules.gradientCount = Whole(1, 4), Whole(2, 4)
    local barControls = {
        { type = "checkbox", name = "Gradient", default = true, tooltip = "On blends the colours below. Off makes the whole bar Colour 1.",
            getFunc = function() return sv.gradient > 1 end,
            setFunc = function(value)
                if type(value) == "boolean" then Save("gradient", value and sv.gradientCount or 1) end
            end },
        { type = "slider", name = "Colours in the gradient", min = 2, max = 4, step = 1, decimals = 0, default = 3,
            tooltip = "How many of the colours below are blended. Changing this also switches the gradient on.",
            getFunc = function() return sv.gradientCount end,
            setFunc = function(value)
                value = rules.gradientCount(value)
                if not value then return end
                sv.gradientCount = value
                Save("gradient", value)
            end },
    }
    for _, entry in ipairs(PS.barColors) do
        local picker = Picker(entry[1], entry[2])
        local set = picker.setFunc
        picker.setFunc = function(...)
            sv.themeName = "custom"
            set(...)
        end
        barControls[#barControls + 1] = picker
    end
    barControls[#barControls + 1] = Slider("Gradient movement", "gradientFlow", 0, 100, 5, "Makes the colours drift along the bar. 0 keeps them still.")
    local options = {
        { type = "description", text = "Ult sharing (LibGroupCombatStats): " .. Status(PS.ultStats)
            .. "\nMagicka and stamina sharing (LibGroupResources): " .. Status(PS.resources)
            .. "\nWorks with anyone using the same libraries, including Artaeum Group Tool users." },
        { type = "checkbox", name = "Preview with a pretend group", default = false,
            tooltip = "Shows the frames so you can move and colour them while solo. Turns itself off when a fight starts.",
            getFunc = function() return PS.preview end,
            setFunc = function(value) PS.SetPreview(value == true) end },
        { type = "slider", name = "Preview players", min = 1, max = PS.MAX_MEMBERS, step = 1, default = 4,
            getFunc = function() return PS.previewCount end,
            setFunc = function(value)
                PS.previewCount = zo_clamp(zo_round(Number(value) or 4), 1, PS.MAX_MEMBERS)
                PS.Changed()
            end },

        { type = "header", name = "Quick looks" },
        Preset("Style", PS.styles, "Sets corners, fonts and the ult effect in one go. Change anything you like afterwards."),
        Preset("Colour theme", PS.themes, "Sets the bar gradient and borders."),

        { type = "submenu", name = "Bar colours", controls = barControls },
        { type = "submenu", name = "Move and size", controls = {
            { type = "button", name = "Move with the controller", func = function() PS.Mover:Start() end,
                tooltip = "Left stick moves, D-pad nudges by one, right stick resizes, triggers change the bar length. On keyboard it unlocks the frames for dragging." },
            { type = "checkbox", name = "Unlock to drag with the mouse", default = false, isPCOnly = true,
                getFunc = function() return not sv.locked end,
                setFunc = function(value) sv.locked = not value PS.Changed() end },
            Slider("Left / right", "x", 0, zo_floor(GuiRoot:GetWidth()), 1),
            Slider("Up / down", "y", 0, zo_floor(GuiRoot:GetHeight()), 1),
            Percent("Overall size (%)", "size", 10, 500, 2, "Scales everything together, 1% at a time."),
            Slider("Bar length", "barWidth", 40, 600, 1),
            Slider("Bar height", "barHeight", 8, 100, 1),
            Slider("Magicka and stamina line height", "lineHeight", 1, 20, 1),
            Check("Ult boxes match the bar height", "ultMatch", "Turn off to set your own ult box size below."),
            Slider("Ult box width", "ultWidth", 10, 150, 1, "Used when the ult boxes do not match the bar."),
            Slider("Ult box height", "ultHeight", 10, 150, 1, "Used when the ult boxes do not match the bar."),
            Percent("Name and callout size (%)", "nameScale", 40, 400, 1),
            Percent("Number size (%)", "numberScale", 40, 400, 1, "Numbers never grow past the box they sit in."),
            Percent("Crown size (%)", "crownScale", 40, 400, 1),
            Slider("Name position", "namePos", 0, 100, 5, "0 is left, 50 is centre, 100 is right. The class icon and champion points move with it."),
            Slider("Health number position", "healthPos", 0, 100, 5, "0 is left, 50 is centre, 100 is right. Makes room for the distance when that is on."),
            Slider("Space between bar and ults", "ultGap", -2, 40, 1),
            Slider("Space between the two ults", "ultSpace", -2, 40, 1),
            Slider("Space between players", "rowGap", 0, 60, 1),
            Slider("Space between columns", "columnGap", 0, 100, 1),
            Slider("Players per column", "perColumn", 1, PS.MAX_MEMBERS, 1),
            Check("Compact layout", "compact", "Rests the names and crown right on the bars."),
            Check("Fill gaps", "fillGaps", "If someone does not share ults, magicka or stamina, their health bar grows into the empty space."),
            Check("Extra sharp pixels (fewer sizes)", "snapSize", "Only allows sizes that fit whole screen pixels, so the size moves in big jumps."),
        } },
        { type = "submenu", name = "Shape and shine", controls = {
            Choice("Corners", "corners", { "Round", "Pixel", "Square" }, { "round", "pixel", "square" }),
            Slider("Roundness (%)", "roundness", 5, 100, 1, "For round corners. 100 gives full bubbly ends."),
            Choice("Shine", "gloss", { "Bubble", "Line", "Off" }, { "bubble", "line", "off" }),
            Slider("Border thickness", "borderSize", 0, 6, 1),
            Slider("Outline thickness", "outlineSize", 0, 4, 1),
            Slider("Overall opacity (%)", "opacity", 10, 100, 1),
            Slider("Bar background opacity (%)", "barBackOpacity", 0, 100, 1, "Just the empty part of the health bar."),
        } },
        { type = "submenu", name = "Fonts", controls = {
            Font("Name font", "nameFont"),
            Font("Number font", "numberFont"),
            Font("Callout font", "calloutFont"),
        } },
        { type = "submenu", name = "What to show", controls = {
            Check("Champion points", "showCP", "In front of the name. Players below champion rank show their level."),
            Check("Class icon", "showClass"),
            Check("Distance", "showDistance", "Metres, on the right of the bar."),
            Choice("Measure distance from", "distanceFrom", { "You", "The group leader" }, { "me", "leader" }),
            Slider("Far colour from (metres)", "farFrom", 5, 100, 1),
            Check("Remove the @ from names", "hideAt"),
            Check("Show yourself", "showSelf"),
            Check("Show your bars when not in a group", "showSolo", "Keeps your own health, magicka, stamina and ults on screen while you play alone."),
            Check("Hide while a menu is open", "hideInMenus", "Off keeps the frames up all the time. They never hide during a fight either way. The full-screen map always pauses them."),
            Check("Put the leader first", "leaderFirst"),
            Check("Leader crown", "showCrown"),
            Check("Magicka and stamina lines", "showLines"),
            Check("Shields", "showShield", "Light blue over the missing health. Any extra shield shows as a strip on top of the health."),
            Check("Ultimates", "showUlts"),
            Check("Hide the game's own group frames", "hideGameFrames", "So ESO's group list does not show behind these. It stays visible while you are alone, for your companion."),
            Choice("Health number", "healthText", { "36.1k", "36.1/38.0k", "95%", "36.1k 95%", "Off" }, { "value", "max", "percent", "both", "none" }),
            Slider("Bar glide time (milliseconds)", "glide", 0, 400, 10, "Higher is softer, lower is snappier. 0 turns gliding off."),
            Slider("Low health colour below (%)", "lowHealth", 0, 90, 5, "0 turns it off."),
            Slider("Fade when out of range (%)", "rangeFade", 10, 100, 5, "100 means no fade."),
        } },
        { type = "submenu", name = "Ult effects", controls = {
            Choice("Ready effect", "ultEffect", EFFECT_NAMES, EFFECT_KEYS),
            Choice("Second effect on top", "ultEffect2", EFFECT_NAMES, EFFECT_KEYS),
            Check("Natural colours for fire, lightning, hearts, snow", "effectOwn"),
            Slider("Effect speed (%)", "effectSpeed", 20, 300, 5),
            Slider("Effect size (%)", "effectSize", 40, 200, 5),
            Check("Glow when an ult is ready", "showGlow"),
            Choice("Glow style", "glowStyle", { "Flicker", "Slow pulse", "Steady", "Rainbow" }, { "flicker", "pulse", "steady", "rainbow" }),
            Slider("Flicker strength (%)", "flicker", 10, 100, 5),
            Slider("Glow size (%)", "glowSize", 30, 200, 5),
            Choice("Burst when someone ults", "burstStyle", { "Flying stars", "Shockwave", "Confetti pop", "Lightning strike", "Flash", "Off" },
                { "stars", "wave", "confetti", "bolts", "flash", "none" }),
            Choice("Number on a charging ult", "ultText", { "Percent", "Ult points", "Off" }, { "percent", "points", "none" }),
        } },
        { type = "submenu", name = "Callouts", controls = {
            Check("Show the ult callout", "showUlted"),
            Words("Ult callout words", "ultedText"),
            Slider("Ult callout time (seconds)", "ultedSeconds", 1, 10, 1),
            Check("Show the death callout", "showDied", "Stays up until they are back on their feet."),
            Words("Death callout words", "diedText"),
            Words("Offline words", "offlineText"),
            Choice("Callout movement", "calloutStyle", { "Hop", "Bounce", "Shake", "Float in", "Steady" }, { "hop", "bounce", "shake", "float", "steady" }),
            Check("Callouts flash at first", "calloutFlash"),
            Check("Rainbow ult callout", "calloutRainbow"),
        } },
        { type = "submenu", name = "Ults ready message", controls = {
            Check("Show how many ults are ready", "showReady", "Counts players in your group with an ult ready, once each."),
            Words("Message (x becomes the number)", "readyText", 24),
            Font("Message font", "readyFont"),
            Percent("Message size (%)", "readyScale", 40, 400, 1),
            Choice("Message position", "readyAlign", { "Left", "Centre", "Right" }, { "left", "center", "right" }),
            Slider("Only show from this many ults", "readyFrom", 1, PS.MAX_MEMBERS, 1),
        } },
    }

    for _, group in ipairs(PS.colorGroups) do
        local controls = {}
        for _, entry in ipairs(group[2]) do
            controls[#controls + 1] = Picker(entry[1], entry[2])
        end
        options[#options + 1] = { type = "submenu", name = group[1], controls = controls }
    end

    -- The frames can sit anywhere, so their place is kept exactly and only checked for being a number.
    local snapX, snapY = rules.x, rules.y
    rules.x, rules.y = Number, Number
    Repair(sv, d)
    rules.x, rules.y = snapX, snapY

    local function Protect(list)
        for _, control in ipairs(list) do
            if control.controls then Protect(control.controls) end
            if control.setFunc then control.setFunc = PS.Safe(control.setFunc) end
            if control.func then control.func = PS.Safe(control.func) end
        end
    end
    Protect(options)

    local LAM = LibAddonMenu2
    if not LAM then return end
    LAM:RegisterAddonPanel("PixelSquadPanel", panel)
    LAM:RegisterOptionControls("PixelSquadPanel", options)
end
