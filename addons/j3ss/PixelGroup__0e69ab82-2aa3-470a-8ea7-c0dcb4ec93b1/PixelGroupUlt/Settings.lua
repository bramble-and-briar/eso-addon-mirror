-- Every row here is a checkbox, slider or button, on purpose. Colour, text and list rows can open
-- a gamepad dialog from add-on code. The game then reuses that dialog's buttons for its own prompts,
-- and "Destroy item?" can no longer be answered until the UI is reloaded.
local PGU = PixelGroupUlt
local abs = math.abs

local PALETTE = {
    { 1, 1, 1 }, { .75, .75, .8 }, { .4, .4, .45 }, { .02, .01, .04 },
    { 1, .25, .25 }, { .93, .16, .26 }, { .5, .05, .1 }, { 1, .55, .12 }, { 1, .55, .26 },
    { 1, .84, .32 }, { 1, .96, .4 }, { .55, 1, .22 }, { .22, .8, .16 }, { .05, .4, .15 },
    { .2, 1, .8 }, { .25, .62, .95 }, { .16, .5, 1 }, { .05, .15, .5 },
    { .56, .22, .78 }, { .78, .5, 1 }, { .25, .08, .4 }, { 1, .42, .74 }, { 1, .2, .6 }, { .45, .28, .15 },
}
local PALETTE_TIP = "1-4 white to black, 5-7 reds, 8-9 oranges, 10-11 yellows, 12-15 greens, 16-18 blues, 19-21 purples, 22-23 pinks, 24 brown."

local function Nearest(c)
    local best, bestGap
    for i, p in ipairs(PALETTE) do
        local gap = abs(p[1] - c[1]) + abs(p[2] - c[2]) + abs(p[3] - c[3])
        if not best or gap < bestGap then best, bestGap = i, gap end
    end
    return best
end

local function BuildOptions(L)
    local sv, D = PGU.sv, PGU.defaults
    local rows = {}

    -- Any change shows the example group so the result is visible right away.
    local function Apply()
        PGU.Layout()
        if not PGU.preview then PGU.SetPreview(true) end
    end
    local function Section(label) rows[#rows + 1] = { type = L.ST_SECTION, label = label } end
    local function Check(key, label, tip)
        rows[#rows + 1] = { type = L.ST_CHECKBOX, label = label, tooltip = tip, default = D[key],
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v Apply() end }
    end
    local function Slider(key, label, min, max, step, tip, format)
        rows[#rows + 1] = { type = L.ST_SLIDER, label = label, tooltip = tip, default = D[key],
            min = min, max = max, step = step, format = format or "%.0f",
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v Apply() end }
    end
    -- A numbered slider. The tooltip says what each number means.
    local function Numbered(label, names, tip, get, set)
        local legend = {}
        for i, name in ipairs(names) do legend[i] = i .. " = " .. name end
        rows[#rows + 1] = { type = L.ST_SLIDER, label = label, min = 1, max = #names, step = 1, format = "%.0f",
            tooltip = table.concat(legend, ", ") .. "." .. (tip and " " .. tip or ""),
            getFunction = get,
            setFunction = function(v)
                v = zo_clamp(zo_round(v), 1, #names)
                if v ~= get() then set(v) end
            end }
    end
    local function Choice(key, label, items, tip)
        local names = {}
        for i, it in ipairs(items) do names[i] = it.name end
        Numbered(label, names, tip, function()
            for i, it in ipairs(items) do if it.data == sv[key] then return i end end
            return 1
        end, function(i)
            sv[key] = items[i].data
            Apply()
            if key == "columns" or key == "cardStyle" then PGU.KeepOnScreen() end
        end)
    end
    local colorKeys, colorNames = {}, {}
    local function Color(key, label, tip)
        colorKeys[#colorKeys + 1], colorNames[#colorNames + 1] = key, label
        rows[#rows + 1] = { type = L.ST_SLIDER, label = label, min = 1, max = #PALETTE, step = 1, format = "%.0f",
            tooltip = PALETTE_TIP .. (tip and " " .. tip or ""),
            getFunction = function() return Nearest(sv.c[key]) end,
            setFunction = function(v)
                v = zo_clamp(zo_round(v), 1, #PALETTE)
                -- A colour mixed by hand stays as it is until the slider really moves.
                if v == Nearest(sv.c[key]) then return end
                local p = PALETTE[v]
                sv.c[key] = { p[1], p[2], p[3], 1 }
                Apply()
            end }
    end
    local function Button(label, text, tip, fn)
        rows[#rows + 1] = { type = L.ST_BUTTON, label = label, buttonText = text, tooltip = tip, clickHandler = fn }
    end

    Section("General")
    Check("enabled", "Enabled")
    Button("Show example group", "Show / Hide", "Shows 12 example players so you can see your changes. It goes away when you return to the game.",
        function() PGU.SetPreview(not PGU.preview) end)
    Choice("where", "Show in", { { name = "Everywhere", data = "always" }, { name = "PvP only", data = "pvp" }, { name = "PvE only", data = "pve" } })
    Check("hideGameFrames", "Hide the game's group frames", "Stops you seeing the group twice. This also hides companion group frames.")
    rows[#rows + 1] = { type = L.ST_CHECKBOX, label = "Message at login", default = true,
        tooltip = "Says that the add-on is running. Problems are always shown.",
        getFunction = function() return sv.loginMessage end, setFunction = function(v) sv.loginMessage = v end }
    Check("showSelf", "Include me")
    Check("soloCard", "Show my card when solo", "Shows your own card while you are not in a group.")
    Choice("order", "Player order", { { name = "DPS, tanks, healers", data = "dth" }, { name = "DPS, healers, tanks", data = "dht" },
        { name = "Healers, tanks, DPS", data = "htd" }, { name = "Tanks, healers, DPS", data = "thd" }, { name = "Group order", data = "group" } },
        "Uses the role each player has picked in the group menu.")
    Check("crownFirst", "Crown always first", "Turn it off to sort the crown by role as well.")

    Section("Saved looks")
    local looks = {}
    for i = 1, PGU.LOOKS do looks[i] = "Look " .. i end
    Numbered("Look being edited", looks, "Each look keeps its own settings, position and colours, saved as you go. A new look starts as a copy of the current one.",
        function() return sv.look end, function(n) PGU.UseLook(n) if not PGU.preview then PGU.SetPreview(true) end end)
    rows[#rows + 1] = { type = L.ST_CHECKBOX, label = "Switch look automatically", tooltip = "Changes look when you enter or leave PvP.",
        getFunction = function() return sv.autoLook end, setFunction = function(v) sv.autoLook = v end }
    Numbered("Look for PvP", looks, nil, function() return sv.pvpLook end, function(n) sv.pvpLook = n end)
    Numbered("Look for PvE", looks, nil, function() return sv.pveLook end, function(n) sv.pveLook = n end)
    local pressedAt
    Button("Reset this look", "Press twice", "Puts every setting and colour of this look back to the start. Press it twice within 3 seconds.", function()
        local now = GetGameTimeMilliseconds()
        if pressedAt and now - pressedAt < 3000 then
            pressedAt = nil
            PGU.ResetLook()
            Apply()
        else
            pressedAt = now
        end
    end)

    Section("Position")
    Button("Move with the stick", "Move", "Left stick moves it, the right stick moves it slowly. Save or cancel with the buttons shown at the bottom.", function() PGU.StartMoving("group") end)
    Slider("x", "Left / right", 0, zo_max(100, zo_floor(GuiRoot:GetWidth()) - 60), 5)
    Slider("y", "Up / down", 0, zo_max(100, zo_floor(GuiRoot:GetHeight()) - 60), 5)

    Section("Crown icon")
    Check("headCrown", "Crown over the leader's head", "Floats over them in the game world.")
    Slider("headSize", "Head crown size", 10, 300, 5, "In centimetres.")
    Slider("headGrowth", "Head crown growth with distance %", 0, 100, 5, "0 keeps one size, so it looks smaller far away. 100 makes it look about as big from anywhere.")
    Slider("headHeight", "Head crown height", 100, 600, 5, "In centimetres above the ground. Raise it if it covers their head or name.")
    Slider("headOpacity", "Head crown opacity %", 5, 100, 5)
    Check("headSelf", "Also over my head when I am crown")
    Check("showCrown", "Crown on the leader's card")
    Slider("crownSize", "Card crown size %", 50, 200, 5)

    Section("Size")
    Slider("scale", "Overall size %", 20, 250, 1, "Everything on the cards together. 50, 100 and 150 look sharpest. If it stops growing, Shrink to fit the screen is holding it back.")
    Check("fitScreen", "Shrink to fit the screen", "Keeps the size down so that 12 players always fit.")
    Slider("width", "Card width", 100, 400, 2, "Cards never get too narrow for what is shown on them.")
    Slider("barHeight", "Health bar height", 11, 40, 1)
    Slider("resBar", "Resource bar thickness", 3, 24, 1, "Numbers need 8 or more at normal text size.")
    Slider("ultIcon", "Ult icon size", 10, 48, 1)
    Slider("nameSize", "Name text size %", 50, 200, 5, "Also the metres, the ult points and ULTED!")
    Slider("hpTextSize", "Health text size %", 50, 200, 5)
    Slider("ultTextSize", "Ult percent text size %", 50, 200, 5, "On the icon it never gets wider than the icon.")
    Slider("resTextSize", "Resource number size %", 50, 200, 5)
    Slider("counterSize", "Counter bar size %", 50, 200, 5)
    Slider("gapX", "Gap between columns", 0, 60, 1)
    Slider("gapY", "Gap between players", 0, 60, 1)

    Section("Layout")
    Button("One full column", "Apply", "All 12 players in a single column, slim cards, sized to fit the screen.", function()
        sv.columns, sv.cardStyle, sv.fill, sv.fitScreen = 1, "slim", "down", true
        Apply()
        PGU.KeepOnScreen()
    end)
    Choice("columns", "Columns", { { name = "1 column", data = 1 }, { name = "2 columns", data = 2 }, { name = "3 columns", data = 3 },
        { name = "4 columns", data = 4 }, { name = "6 columns", data = 6 }, { name = "12 (one long row)", data = 12 } })
    Choice("fill", "Fill order", { { name = "Down, then next column", data = "down" }, { name = "Across, then next row", data = "across" } },
        "Down fills the first column before starting the second. Across keeps the columns even in small groups.")
    Choice("cardStyle", "Card style", { { name = "Full", data = "full" }, { name = "Slim", data = "slim" } },
        "Slim puts the name inside the health bar, so each player takes less height.")
    Slider("opacity", "Whole display opacity %", 20, 100, 5, "Fades everything, text included.")
    Slider("rangeFade", "Opacity when out of range %", 10, 100, 5)

    Section("Backgrounds")
    Slider("barBgOpacity", "Bar background opacity %", 0, 100, 5, "The empty part of the health, stamina and magicka bars. Lower is more see-through, higher is darker.")
    Slider("bgOpacity", "Card background opacity %", 0, 100, 2, "The panel behind each player. Lower both sliders to see the game through the bars.")
    Color("barBg", "Bar background colour", "Opacity comes from the slider above.")

    Section("What to show")
    Choice("nameStyle", "Names", { { name = "@Username", data = "account" }, { name = "Username without @", data = "plain" }, { name = "Character name", data = "character" } })
    Choice("hpText", "Health text", { { name = "Percent", data = "percent" }, { name = "Value and percent", data = "both" }, { name = "Value", data = "value" }, { name = "None", data = "none" } })
    Check("showDistance", "Metres from crown", "Shown top right on every card except the crown's own.")
    Check("showUlted", "Show ULTED!", "Appears next to a player's name when they cast an ultimate. They need to be sharing their ults.")
    Slider("ultedSeconds", "Seconds to show ULTED!", 1, 10, 1)
    Check("showIcons", "Ultimate icons")
    Choice("ultPercent", "Ultimate percent", { { name = "On the icon", data = "icon" }, { name = "Beside the icon", data = "beside" }, { name = "Hidden", data = "none" } },
        "On the icon: it fills up as the ult charges and lights up when ready. This leaves the most room for the resource bars.")
    Choice("points", "Ultimate points", { { name = "Top right corner", data = "top" }, { name = "Next to the icons", data = "row" }, { name = "Hidden", data = "none" } })
    Check("showResources", "Stamina and magicka bars")
    Check("resNumbers", "Numbers on the resource bars")
    Check("stripes", "Striped health bar")
    Check("readyTintsHealth", "Recolour health when an ult is ready", "The health bar uses the Health (ult ready) colour while that player can cast an ultimate.")

    Section("Shields")
    Check("shield", "Show shields", "Its length is the size of the damage shield compared to max health.")
    Choice("shieldPlace", "Shield position", { { name = "Over the missing health", data = "lost" }, { name = "From the left edge", data = "left" } },
        "Over the missing health: starts where their health ends. If the shield is bigger than the gap, the rest lies as a strip over their health.")
    Slider("shieldHeight", "Shield thickness", 1, 36, 1, "For the part that lies over health. Turn it right up to cover the whole bar.")
    Slider("shieldOpacity", "Shield opacity %", 10, 100, 5)
    Check("shieldNumber", "Show the shield number", "Adds it to the health text, like 50% +8.2k.")

    Section("Counters")
    Check("showStack", "Players on crown", "Example: 9/12. Counts everyone alive inside the crown distance. Turns green when the whole group is in.")
    Check("showReady", "Ults ready", "How many living players can cast an ultimate right now.")

    Section("Get to crown")
    Check("warn", "Get to crown warning", "A big warning on your screen when you are too far from the crown. Never shown while you are the crown.")
    local phrases = { "GET TO CROWN", "STACK UP!", "STACK ON CROWN", "REGROUP!", "TOO FAR!", "MOVE IN!", "ON ME!", "TIGHTEN UP!" }
    Numbered("Warning words", phrases, nil, function()
        for i, words in ipairs(phrases) do if words == sv.warnText then return i end end
        return 1
    end, function(i) sv.warnText = phrases[i] Apply() end)
    Slider("crownRange", "Warn past this many metres", 3, 50, 1, "Also decides when the metres on the cards change colour.")
    Slider("warnMax", "Stop warning past this many metres", 50, 500, 10, "Keeps it quiet while you ride back from a respawn.")
    Check("warnCombat", "Only when I am in combat")
    Check("warnSound", "Play a sound", "Plays once each time you drift out of range.")
    Check("warnFlash", "Flash")
    Slider("warnScale", "Warning size %", 20, 250, 2)
    Button("Move the warning", "Move", "Left stick moves it, the right stick moves it slowly.", function() PGU.StartMoving("warning") end)

    Section("Arrow to crown")
    Check("arrow", "Show the arrow", "Lies on the ground at your feet and points to the crown. Hidden while you are the crown.")
    Slider("arrowOpacity", "Opacity %", 5, 100, 5)
    Numbered("Arrow style", { "Chevron", "Arrow", "Double chevron", "Dart" }, nil, function() return sv.arrowStyle end, function(i) sv.arrowStyle = i Apply() end)
    Slider("arrowSize", "Arrow size", 10, 300, 5, "In centimetres.")
    Slider("arrowAway", "Distance from my feet", 0, 300, 5, "In centimetres. 0 puts it right under you.")
    Slider("arrowHeight", "Height above the ground", 0, 200, 5, "In centimetres. Raise it if hills cover it.")
    Slider("arrowHide", "Hide when closer than", 0, 30, 1, "In metres.")
    Check("arrowMetres", "Show the metres")
    Slider("arrowTextSize", "Size of the metres %", 20, 300, 5)
    Check("arrowRange", "Colour by distance", "Uses Metres in range and Metres too far. Turn it off to use the Arrow colour.")

    Section("Colours")
    local themes = {}
    for i, t in ipairs(PGU.themes) do themes[i] = t.name end
    Numbered("Frame theme", themes, "Sets the border, corner and background colours together.", function() return sv.theme or 1 end, function(i)
        sv.theme = i
        local t = PGU.themes[i]
        for _, k in ipairs({ "border", "accent", "bg" }) do sv.c[k] = { t[k][1], t[k][2], t[k][3], t[k][4] } end
        Apply()
    end)
    Color("border", "Border")
    Color("accent", "Corners and health frame")
    Color("bg", "Card background", "Its opacity is under Backgrounds.")
    Color("name", "Names")
    Color("leader", "Crown's name")
    Color("hp", "Health")
    Color("hpReady", "Health (ult ready)")
    Color("shield", "Shield")
    Color("hpText", "Health text")
    Color("charging", "Ult % while charging")
    Color("ready", "Ult % when ready")
    Color("ulted", "ULTED! text")
    Color("points", "Ultimate points")
    Color("stam", "Stamina")
    Color("mag", "Magicka")
    Color("arrow", "Arrow", "Used when Colour by distance is off.")
    Color("counter", "Counters")
    Color("near", "Metres in range")
    Color("far", "Metres too far")
    Color("warn", "Get to crown warning")

    Section("Mix your own colour")
    local mixing = 1
    Numbered("Which colour", colorNames, nil, function() return mixing end, function(i) mixing = i end)
    for channel, name in ipairs({ "Red %", "Green %", "Blue %" }) do
        rows[#rows + 1] = { type = L.ST_SLIDER, label = name, min = 0, max = 100, step = 5, format = "%.0f",
            tooltip = "Changes the colour picked in the row above.",
            getFunction = function() return zo_round(sv.c[colorKeys[mixing]][channel] * 100) end,
            setFunction = function(v)
                local c = sv.c[colorKeys[mixing]]
                if zo_round(v) == zo_round(c[channel] * 100) then return end
                local new = { c[1], c[2], c[3], c[4] or 1 }
                new[channel] = zo_clamp(v / 100, 0, 1)
                sv.c[colorKeys[mixing]] = new
                Apply()
            end }
    end

    return rows
end

function PGU.InitSettings()
    local L = LibHarvensAddonSettings
    if not L then return end
    local panel = L:AddAddon("Pixel Group Ult", { allowDefaults = false, allowRefresh = true })
    if not panel then return end
    PGU.rows = BuildOptions(L)
    panel:AddSettings(PGU.rows)
    PGU.menuReady = true
end
