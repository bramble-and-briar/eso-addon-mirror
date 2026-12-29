-- Pixel Ult Border: settings menu (LibHarvensAddonSettings, works with a controller)
local P = PixelUltBorder

function P.BuildSettings(sv)
    local L = LibHarvensAddonSettings
    if not L then return end
    local menu = L:AddAddon("Pixel Ult Border", { allowDefaults = false, allowRefresh = true })
    if not menu then return end

    local function redraw() if menu.UpdateControls then menu:UpdateControls() end end
    local function section(label) menu:AddSetting({ type = L.ST_SECTION, label = label }) end
    local function note(label) menu:AddSetting({ type = L.ST_LABEL, label = label }) end
    local function button(label, text, tip, fn)
        menu:AddSetting({ type = L.ST_BUTTON, label = label, buttonText = text, tooltip = tip, clickHandler = fn })
    end

    -- where = "look" edits the current look, "main" edits the add-on's own options
    local function get(where, key) if where == "look" then return sv.look[key] end return sv[key] end
    local function set(where, key, v, spot)
        if where == "look" then sv.look[key] = v else sv[key] = v end
        P.Changed(spot, false, where == "main" and key:find("^build") ~= nil)
    end
    local function check(where, key, label, tip, disable)
        menu:AddSetting({
            type = L.ST_CHECKBOX, label = label, tooltip = tip, disable = disable,
            default = where == "look" and P.base[key] or P.defaults[key],
            getFunction = function() return get(where, key) end,
            setFunction = function(v) set(where, key, v) end,
        })
    end
    local function slider(where, key, label, lo, hi, step, unit, tip, disable, spot)
        menu:AddSetting({
            type = L.ST_SLIDER, label = label, tooltip = tip, min = lo, max = hi, step = step, unit = unit or "",
            format = step < 1 and "%.1f" or "%d", disable = disable,
            default = where == "look" and P.base[key] or P.defaults[key],
            getFunction = function() return get(where, key) end,
            setFunction = function(v) set(where, key, v, spot) end,
        })
    end
    local function dropdown(where, key, label, list, tip, disable, spot)
        local items = {}
        for i, n in ipairs(list) do items[i] = { name = n, data = n } end
        menu:AddSetting({
            type = L.ST_DROPDOWN, label = label, tooltip = tip, items = items, disable = disable,
            default = where == "look" and P.base[key] or P.defaults[key],
            getFunction = function() return get(where, key) end,
            setFunction = function(_, name) set(where, key, name, spot) end,
        })
    end

    local chosen = "Rainbow Pulse"

    section("Quick start")
    note("Every change shows a live preview on the right side of the screen for a few seconds.")
    check("main", "enabled", "Enabled", "Turn the whole border on or off.")
    check("main", "removeGameBorder", "Remove the game's yellow border", "Hides the game's own ultimate frame and its yellow fill all the time.")
    do
        local items = {}
        for i, n in ipairs(P.presetOrder) do items[i] = { name = n, data = n } end
        menu:AddSetting({
            type = L.ST_DROPDOWN, label = "Ready-made look", items = items, default = chosen,
            tooltip = "Picking one replaces your current look, then tweak anything below. Save your look first if you want to keep it.",
            getFunction = function() return chosen end,
            setFunction = function(_, name)
                chosen = name
                sv.look = P.MakePreset(name)
                P.Changed(false, true)
                redraw()
            end,
        })
    end
    button("Surprise look", "Roll the dice", "Makes a random look. Keep pressing until you love one, then save it.", function()
        sv.look = P.RandomLook()
        P.Changed(false, true)
        redraw()
    end)
    button("Preview", "Play it", "Plays your current look with its burst.", function() P.Changed(false, true) end)
    button("Test on my HUD", "Start 20 second test", "Press this, then close the menu. It fills up, then shows your ready border.", function() P.TestOnHud() end)

    section("Shape")
    dropdown("look", "shape", "Border shape", P.shapeOrder, "The outline drawn around your ultimate. The square ones come first.")
    slider("look", "size", "Pixel size", 2, 10, 1, "", "Small for fine lines, big for chunky retro blocks.")
    slider("look", "rings", "Thickness", 1, 4, 1, "", "How many rings of pixels. Very small pixels on a big icon may stop at fewer rings to keep things smooth.")
    slider("look", "ringGap", "Space between rings", 0, 4, 1, "", "Splits the thickness into separate squares inside each other. Needs thickness 2 or more.")
    slider("look", "gap", "Distance from icon", -10, 40, 1, "", "Below 0 overlaps the icon.")
    check("look", "outline", "Dark pixel outline", "Makes the border easier to see on bright ground.")
    slider("look", "opacity", "Opacity", 10, 100, 5, "%", "How solid the whole border is.")

    section("Animation")
    dropdown("look", "style", "Animation", P.styleOrder, "How the lights move around the border.")
    dropdown("look", "style2", "Mix in a second animation", P.style2Order, "Plays two animations at once for even more combinations.")
    slider("look", "speed", "Animation speed", 0, 10, 1)
    dropdown("look", "dir", "Direction", { "Clockwise", "Anticlockwise", "Rings alternate" }, "Rings alternate spins each ring the opposite way. Needs thickness 2 or more.")
    slider("look", "count", "How many", 1, 6, 1, "", "Number of comets, waves, teeth or dash groups.")
    slider("look", "tail", "Tail length", 10, 100, 5, "%", "How long the light trails behind. Used by comets, scanners, sweeps, rain and similar.")
    slider("look", "unlit", "Unlit pixels", 0, 80, 5, "%", "How bright the pixels are when the light isn't on them.")

    section("Outer square effect")
    dropdown("look", "aura", "Outer effect", P.auraOrder, "Extra squares and cubes that move around the outside of the border. Works with any animation.")
    local function noAura() return sv.look.aura == "Off" end
    slider("look", "auraCount", "Outer: how many", 1, 6, 1, "", nil, noAura)
    slider("look", "auraSpeed", "Outer: speed", 1, 10, 1, "", nil, noAura)
    slider("look", "auraReach", "Outer: how far out", 10, 150, 5, "%", nil, noAura)
    slider("look", "auraOpacity", "Outer: opacity", 10, 100, 5, "%", nil, noAura)

    section("Border colours")
    note("Pick a theme, then change any colour in it on the wheel.")
    local function wheel(label, tip, getC, setC, disable, building)
        local d = getC()
        menu:AddSetting({
            type = L.ST_COLOR, label = label, tooltip = tip, disable = disable, default = { d[1], d[2], d[3], 1 },
            getFunction = function() local c = getC() return c[1], c[2], c[3], 1 end,
            setFunction = function(r, g, b) setC({ r, g, b }) P.Changed(false, false, building) end,
        })
    end
    do
        local items = {}
        for i, n in ipairs(P.paletteOrder) do items[i] = { name = n, data = n } end
        menu:AddSetting({
            type = L.ST_DROPDOWN, label = "Colour theme", items = items, default = "Rainbow",
            tooltip = "Fills the colours below with a theme. Changes you made to them are replaced.",
            getFunction = function() return sv.look.palette end,
            setFunction = function(_, name) P.LoadTheme(sv.look, name) P.Changed() redraw() end,
        })
    end
    wheel("One colour for everything", "Makes the border and all its effects this single colour.",
        function() return sv.look.c1 end,
        function(c)
            local look = sv.look
            look.palette, look.colours, look.c1 = P.CUSTOM, 1, c
            for _, part in ipairs({ "glow", "spark", "burst", "word", "unlit", "aura" }) do look[part .. "Match"] = true end
            sv.buildMode = "Match the ready border"
        end)
    slider("look", "colours", "How many colours", 1, P.MAX_COLOURS, 1, "", "The border blends through this many of the colours below.")
    for i = 1, P.MAX_COLOURS do
        local key = "c" .. i
        wheel("Colour " .. i, "Opens the colour picker.",
            function() return sv.look[key] end,
            function(c) sv.look[key] = c sv.look.palette = P.CUSTOM end,
            function() return i > sv.look.colours end)
    end
    slider("look", "colourSpeed", "Colour speed", 0, 10, 1, "", "0 keeps the colours still.")
    slider("look", "spread", "Colour spread", 0, 4, 0.5, "", "0 makes the whole border one colour that changes over time. Higher fits more of the rainbow around it.")
    check("look", "chunky", "Retro colour steps", "Hard colour bands instead of smooth blending.")

    section("Colours for each part")
    note("Picking a colour gives that part its own colour. Tick Match to make it follow the border again.")
    for _, part in ipairs({
        { "glow", "Soft glow" }, { "aura", "Outer effect" }, { "spark", "Floating pixels" }, { "burst", "Burst" },
        { "word", "Pixel word" }, { "unlit", "Unlit pixels" },
    }) do
        local key, name = part[1], part[2]
        wheel(name .. " colour", nil,
            function() return sv.look[key .. "C"] end,
            function(c) sv.look[key .. "C"] = c sv.look[key .. "Match"] = false end)
        check("look", key .. "Match", name .. ": match the border")
    end
    wheel("Pixel outline colour", nil, function() return sv.look.outlineC end, function(c) sv.look.outlineC = c end)
    wheel("Snack colour", "The snack in Snake and the dots in Dot muncher.", function() return sv.look.snackC end, function(c) sv.look.snackC = c end)

    section("Pulse")
    dropdown("look", "pulse", "Pulse", { "Off", "Breathe", "Heartbeat", "Blink" }, "Works on top of any animation.")
    local function noPulse() return sv.look.pulse == "Off" end
    slider("look", "pulseSpeed", "Pulse speed", 2, 20, 1, "", "10 is one pulse per second.", noPulse)
    slider("look", "pulseDim", "Pulse fade", 0, 100, 5, "%", "How dark it gets between pulses.", noPulse)
    slider("look", "pulseGrow", "Pulse size", 0, 30, 1, "%", "How much it grows on each pulse.", noPulse)

    section("Extras")
    slider("look", "glow", "Soft glow", 0, 100, 5, "%")
    slider("look", "sparks", "Floating pixels", 0, 24, 1, "", "Little pixels that drift off the border.")
    dropdown("look", "sparkDir", "Floating direction", { "Up", "Down", "Outward" })
    check("look", "burst", "Pixel burst when ready", "Pops once when your ultimate becomes ready.")
    check("look", "castBurst", "Bigger burst when you ult", "Explodes when you press your ultimate.")
    dropdown("look", "word", "Pixel word", P.wordOrder, "Shows a little pixel word with the border.")
    check("look", "wordBelow", "Word goes below")
    check("look", "wordHop", "Word hops")

    section("Ult building border")
    note("Your own border that fills up while your ultimate charges.")
    local function noBuild() return not sv.buildOn end
    local function sameShape() return noBuild() or sv.buildSame end
    local function noOwn() return noBuild() or sv.buildMode == "Match the ready border" end
    check("main", "buildOn", "Show it building", "Turn off to only show a border when your ultimate is ready.")
    dropdown("main", "buildFill", "How it fills", P.buildOrder, "The way the pixels light up as you gain ultimate.", noBuild)
    dropdown("main", "buildEffect", "Building effect", { "None", "Shimmer", "Breathe" }, nil, noBuild)
    check("main", "buildTip", "Bright leading edge", "Lights up the newest pixels as it fills.", noBuild)
    check("main", "buildHype", "Speeds up when almost ready", "The effect gets faster from 70 percent.", noBuild)
    check("main", "buildQuarter", "Small burst every quarter", "Pops at 25, 50 and 75 percent.", noBuild)
    check("main", "buildSame", "Same shape as ready border", "Turn off to give the building border its own shape and size.", noBuild)
    dropdown("main", "buildShape", "Building: shape", P.shapeOrder, nil, sameShape)
    slider("main", "buildSize", "Building: pixel size", 2, 10, 1, "", nil, sameShape)
    slider("main", "buildRings", "Building: thickness", 1, 4, 1, "", nil, sameShape)
    slider("main", "buildGap", "Building: distance from icon", -10, 40, 1, "", nil, sameShape)
    dropdown("main", "buildMode", "Building: colours", { "Match the ready border", "Blend around the border", "Change as it fills" },
        "Change as it fills turns the whole border from the first colour to the last as you charge.", noBuild)
    for i, n in ipairs({ "start colour", "halfway colour", "full colour" }) do
        wheel("Building: " .. n, "Used unless the colours match the ready border.",
            function() return sv["buildC" .. i] end, function(c) sv["buildC" .. i] = c end, noOwn, true)
    end
    wheel("Building: leading edge colour", nil, function() return sv.buildTipC end, function(c) sv.buildTipC = c end, noBuild, true)
    wheel("Building: empty colour", "The part that hasn't filled yet.", function() return sv.buildEmptyC end, function(c) sv.buildEmptyC = c end, noBuild, true)
    slider("main", "buildEmpty", "Building: empty brightness", 0, 80, 5, "%", "0 hides the empty part.", noBuild)
    slider("main", "buildGlow", "Building: soft glow", 0, 100, 5, "%", nil, noBuild)
    slider("main", "buildOpacity", "Building: opacity", 10, 100, 5, "%", nil, noBuild)
    dropdown("main", "buildNumber", "Pixel number", { "Off", "Percent", "Ultimate points" }, "Shows how charged you are in pixel numbers.", noBuild)
    check("main", "buildNumberBelow", "Number goes below", nil, noBuild)
    wheel("Number colour", nil, function() return sv.buildNumberC end, function(c) sv.buildNumberC = c end, noBuild, true)

    section("Saved looks")
    for i = 1, 3 do
        button("Look " .. i, "Save here", "Saves your current look into this slot.", function() sv.saved[i] = P.Copy(sv.look) P.Changed(false, true) end)
        button("Look " .. i, "Load", "Brings this saved look back.", function()
            if sv.saved[i] then
                sv.look = P.Copy(sv.saved[i])
                P.Changed(false, true)
                redraw()
            end
        end)
    end
    local slots = { "Saved look 1", "Saved look 2", "Saved look 3" }
    dropdown("main", "backLook", "Back bar ultimate", { "Same as main", slots[1], slots[2], slots[3] }, "Give your back bar ultimate its own look.")
    dropdown("main", "fullLook", "At 500 ultimate", { "No change", "Turbo speed", slots[1], slots[2], slots[3] }, "Something special when your ultimate is completely full.")
    check("main", "surprise", "New random look every time", "Each time your ultimate comes ready you get a different look. Your own look stays saved.")

    section("When and where")
    check("main", "combatOnly", "Only in combat")
    dropdown("main", "sound", "Extra ready sound", P.soundOrder, "Plays on top of the game's own sound.")
    dropdown("main", "place", "Position", { "On my ult button", "Anywhere I want" }, "Use Anywhere I want if another add-on replaces your skill bar.", nil, true)
    local function onButton() return sv.place == "On my ult button" end
    slider("main", "x", "Left / right", -50, 50, 0.5, "%", "0 is the middle of the screen.", onButton, true)
    slider("main", "y", "Up / down", -50, 50, 0.5, "%", "0 is the middle. Higher moves it down.", onButton, true)
    slider("main", "iconSize", "Icon size", 30, 160, 2, "", nil, onButton, true)
    check("main", "freeIcon", "Show the ultimate icon", "Turn off to lay just the border over another add-on's skill bar.", onButton)
    check("main", "hideGameGlow", "Hide the game's own ready glow")
    slider("main", "fps", "Smoothness", 15, 60, 5, " fps", "Lower it if you ever notice lag in big fights.")
end
