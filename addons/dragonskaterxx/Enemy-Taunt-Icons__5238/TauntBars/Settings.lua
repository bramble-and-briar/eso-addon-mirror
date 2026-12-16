--[[
  Settings menu (LibAddonMenu-2.0, optional: without it the addon runs on its defaults).
]]
local TB = TauntBars
local S = {}
TB.Settings = S
local floor = math.floor

-- Rings as they will look, counting down, in front of some sky and grass. Runs only while it is visible.
local GAME_ALPHA = 0.35 -- the game draws them that see-through (see Ring.lua), so the samples are too
local SAMPLES = { "You", "Tank 1", "Tank 2", "Tank 3", "Tank 4", "Unknown" }
local function CreateSamples(parent)
    if parent.tbSamples then return end
    parent.tbSamples = true
    local WM = WINDOW_MANAGER
    local width, rings = floor(parent:GetWidth() / #SAMPLES), {}
    local function Area(y, height, r, g, b)
        local back = WM:CreateControl(nil, parent, CT_BACKDROP)
        back:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y)
        back:SetDimensions(width * #SAMPLES, height)
        back:SetCenterColor(r, g, b, 1)
        back:SetEdgeColor(0, 0, 0, 0)
        return back
    end
    local sky = Area(0, 60, 0.55, 0.66, 0.74)
    Area(60, 60, 0.30, 0.40, 0.24)
    for i, name in ipairs(SAMPLES) do
        local ring = WM:CreateControl(nil, parent, CT_TEXTURE)
        ring:SetDimensions(80, 80)
        ring:SetAnchor(TOP, sky, TOPLEFT, width * (i - 0.5), 10)
        ring:SetDrawLevel(2)
        ring:SetAlpha(GAME_ALPHA)
        local label = WM:CreateControl(nil, parent, CT_LABEL)
        label:SetFont("ZoFontGameSmall")
        label:SetColor(1, 1, 1, 1)
        label:SetDrawLevel(2)
        label:SetText(name)
        label:SetAnchor(TOP, ring, BOTTOM, 0, 4)
        rings[i] = ring
    end
    local last = 0
    parent:SetHandler("OnUpdate", function()
        local now = TB.Now()
        if now >= last and now - last < 0.1 then return end
        last = now
        local sv = TB.sv
        for i, ring in ipairs(rings) do
            local color = i == 1 and TB.ColorOf({ who = "me", whoKey = TB.Roster.me and TB.Roster.me.key }) or sv.tankColors[i - 1]
            if i == #rings then color = sv.otherColor end
            local left = 15 - (now + i * 3) % 18 -- (the last three seconds: ran out)
            local file = TB.Ring.File(color, left > 0 and left or nil)
            if ring.tbFile ~= file then
                ring.tbFile = file
                ring:SetTexture(file)
            end
        end
    end)
end

function S.Init()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local sv, def = TB.sv, TB.defaults

    local function Check(key, name, tooltip, after)
        return { type = "checkbox", name = name, tooltip = tooltip, default = def[key],
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; if after then after(v) end end }
    end
    local function Slider(key, name, tooltip, lo, hi, step, after)
        return { type = "slider", name = name, tooltip = tooltip, min = lo, max = hi, step = step, default = def[key],
            decimals = step < 1 and (step < 0.1 and 2 or 1) or 0,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; if after then after(v) end end }
    end
    local function Color(t, d, name, tooltip)
        return { type = "colorpicker", name = name, tooltip = tooltip, default = { r = d[1], g = d[2], b = d[3] },
            getFunc = function() return t()[1], t()[2], t()[3] end,
            setFunc = function(r, g, b) local c = t(); c[1], c[2], c[3] = r, g, b end }
    end

    -- the same colors, chosen from those the ring comes in
    local names, numbers = {}, {}
    for i, c in ipairs(TB.Ring.COLORS) do
        names[i] = string.format("|c%02X%02X%02X%s|r", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5), c.name)
        numbers[i] = i
    end
    local function RingColor(t, d, name, disabled)
        return { type = "dropdown", name = name, choices = names, choicesValues = numbers, default = TB.Ring.Nearest(d), disabled = disabled,
            getFunc = function() return TB.Ring.Nearest(t()) end,
            setFunc = function(i) local c, new = t(), TB.Ring.COLORS[i]; c[1], c[2], c[3] = new[1], new[2], new[3] end }
    end

    local tanks, ringTanks = {}, {}
    for i = 1, #def.tankColors do
        tanks[i] = Color(function() return sv.tankColors[i] end, def.tankColors[i], "Tank " .. i)
        ringTanks[i] = RingColor(function() return sv.tankColors[i] end, def.tankColors[i], "Tank " .. i)
    end
    local markers = {}
    for m, icon in ipairs(TB.Pins.ICONS) do
        markers[m] = { type = "checkbox", width = "half", default = true,
            name = "|t24:24:" .. TB.Pins.IconFile(m) .. "|t " .. icon:gsub("_", " "),
            getFunc = function() return sv.useMarker[m] end,
            setFunc = function(v) sv.useMarker[m] = v end }
    end

    local options = {
        { type = "description", text = "A timer over every taunted enemy's head: the color says which tank has the taunt, the timer runs down as it expires, and a new taunt fills it again." },
        Check("enabled", "Taunt Bars on", nil, TB.SetEnabled),
        { type = "button", name = "Test", width = "half", tooltip = "Watches a fight for 60 seconds and says in chat what works.", func = function() TB.Test.Start() end },

        { type = "header", name = "Ring" },
        { type = "custom", minHeight = 124, createFunc = CreateSamples, refreshFunc = CreateSamples },
        Slider("ringSize", "Ring size", "Not shown in the sample above.", 32, 128, 4),
        Check("useMyColor", "My taunts have their own color", "Off: you see yourself in the same tank color as everybody else sees you."),
        RingColor(function() return sv.myColor end, def.myColor, "My taunts", function() return not sv.useMyColor end),
        { type = "submenu", name = "Other tanks", tooltip = "Tanks are numbered by account name. Everyone in the group sees the same tank in the same color, unless they change it here.", controls = ringTanks },
        RingColor(function() return sv.otherColor end, def.otherColor, "Unknown or other player"),
        Slider("warnAt", "Warn when this many seconds are left", "The ring turns yellow then, and red in the second half of that time. 0: it keeps its color to the end.", 0, 10, 0.5),
        Slider("lostShow", "Show that a taunt ran out for (seconds)", "The red \"!\".", 0, 20, 1),
        Check("hideSymbol", "Hide the game's marker symbol", "Switches off the game's setting Nameplates, Target Markers, so that only the ring is left over the head. Your own setting comes back when you switch this off, or with /tauntbars off.", function() TB.Ring.ApplySymbol() end),
        { type = "dropdown", name = "Ring changes", default = def.ringStep, choices = { "Every second", "Every 2 seconds", "Every 3 seconds", "Every 5 seconds" }, choicesValues = { 1, 2, 3, 5 },
            tooltip = "Every change is a call to a game function that has caused crashes with other addons. Choose a slower one if your game ever crashes in a fight.",
            getFunc = function() return sv.ringStep end, setFunc = function(v) sv.ringStep = v end },

        { type = "header", name = "Bar at the crosshair, and list" },
        Check("crosshairBar", "Bar at the crosshair", "When you look at a taunted enemy that has no ring, or that another tank has, a bar with the name is shown above the crosshair."),
        Slider("width", "Bar width", nil, 60, 260, 5),
        Slider("height", "Bar height", nil, 8, 30, 1),
        Slider("opacity", "Bar opacity", nil, 0.2, 1, 0.05),
        Check("showWho", "Show who has the taunt"),
        { type = "dropdown", name = "Names", choices = { "Account name", "Character name" }, choicesValues = { "account", "character" }, default = def.nameStyle,
            getFunc = function() return sv.nameStyle end, setFunc = function(v) sv.nameStyle = v end },
        Check("showTime", "Show the seconds left"),
        Check("showMarker", "Show the enemy's marker next to the bar", "Tells which bar belongs to which enemy when several stand close together."),

        { type = "header", name = "Exact colors for bar and list" },
        { type = "description", text = "The bar and list show exactly what you pick here. The ring uses the nearest of its eight colors." },
        Color(function() return sv.myColor end, def.myColor, "My taunts"),
        { type = "submenu", name = "Tank colors", tooltip = "Tanks are numbered by account name, so everyone in the group sees the same tank in the same color.", controls = tanks },
        Color(function() return sv.otherColor end, def.otherColor, "Unknown or other player"),

        { type = "header", name = "Target markers" },
        { type = "description", text = "The game doesn't tell addons where enemies are, but it draws things over enemies that carry a target marker. So each taunted enemy needs a marker, and the game has eight. Your whole group sees these markers; only members with this addon see the rings." },
        Check("autoMark", "Mark enemies I taunt", "The marker is placed when you cast the taunt, so that the ring is there when it lands. Off: only enemies that somebody marked get a ring. The list and the crosshair bar work for all."),
        { type = "dropdown", name = "Which enemies get a marker", default = def.markRank, disabled = function() return not sv.autoMark end,
            choices = { "All enemies", "Elites and bosses", "Strong elites and bosses" }, choicesValues = { 1, 2, 3 },
            tooltip = "Saves the eight markers for enemies that matter. Small enemies you taunt get no marker, no ring and no place in the list, unless somebody else marks them.\n\nElites: ogres, keelcutters and the like. Strong elites: behemoths, gargoyles and the like. Bosses and side bosses always count.\n\nOthers in your group with this addon should choose the same, or their addon marks the small ones.",
            getFunc = function() return sv.markRank end, setFunc = function(v) sv.markRank = v end },
        { type = "submenu", name = "Markers the addon may use", tooltip = "Leave out the ones your group uses for something else.", controls = markers },
        Check("compassSetting", "Keep target markers on the compass switched on", "Turns on the game's setting (Interface, Target Markers) at login if it is off. The addon sees there which markers your group already uses, and leaves those alone.",
            function(v) if v then TB.Pins.EnsureSetting() end end),

        { type = "header", name = "List" },
        { type = "dropdown", name = "Show in the list", default = def.list,
            choices = { "Nothing", "Taunted enemies without a ring", "All taunted enemies" }, choicesValues = { "off", "missing", "always" },
            getFunc = function() return sv.list end, setFunc = function(v) sv.list = v end },
        { type = "checkbox", name = "Move the list", tooltip = "Shows a frame that you can drag. Switch it off when done.", default = false,
            getFunc = function() return TB.Display.unlocked == true end, setFunc = function(v) TB.Display.Unlock(v) end },
        Slider("listWidth", "List width", nil, 150, 500, 10, function() TB.Display.PlaceList() end),

        { type = "header", name = "Group" },
        { type = "description", text = function() return "Sharing: " .. TB.Share.status end },
    }
    if TB.Share.PROTOCOL_ID then
        table.insert(options, Check("share", "Tell my group about my taunts", "Send your taunts through LibGroupBroadcast."))
    end

    S.panel = LAM:RegisterAddonPanel("TauntBars_Settings", {
        type = "panel", name = TB.displayName, displayName = TB.displayName, author = "Taunt Bars", version = TB.version,
        registerForRefresh = true, registerForDefaults = true, slashCommand = nil,
    })
    LAM:RegisterOptionControls("TauntBars_Settings", options)
    TB.OpenSettings = function() LAM:OpenToPanel(S.panel) end
end
