-- Controller-friendly settings menu (Settings > Add-Ons on console).
local PGB = PixelGroupBuffs

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = Copy(v) end
    return out
end

-- Ready-made colours. Bar colours stay as chosen for each panel.
local THEME_KEYS = { "trimColor", "tipColor", "panelColor", "emptyColor", "titleColor", "countColor", "textColor", "timeColor" }
local WHITE = { 1, 1, 1 }
local THEMES = {
    { "Purple and orange" }, -- the defaults
    { "Gold and navy", { 0.84, 0.6, 0.26 }, { 1, 0.88, 0.6 }, { 0.06, 0.07, 0.16, 0.95 }, { 0.02, 0.02, 0.06, 1 }, { 1, 0.85, 0.54 }, { 0.6, 0.85, 1 }, WHITE, { 1, 0.85, 0.54 } },
    { "Ice", { 0.24, 0.55, 0.85 }, { 0.6, 0.9, 1 }, { 0.03, 0.07, 0.13, 0.95 }, { 0.01, 0.03, 0.06, 1 }, { 0.75, 0.95, 1 }, { 0.5, 1, 0.9 }, WHITE, { 0.75, 0.95, 1 } },
    { "Blood", { 0.65, 0.12, 0.16 }, { 1, 0.45, 0.35 }, { 0.1, 0.03, 0.04, 0.95 }, { 0.04, 0.01, 0.01, 1 }, { 1, 0.7, 0.6 }, { 1, 0.85, 0.3 }, WHITE, { 1, 0.85, 0.3 } },
    { "Forest", { 0.2, 0.55, 0.28 }, { 0.8, 0.85, 0.35 }, { 0.03, 0.08, 0.05, 0.95 }, { 0.01, 0.03, 0.02, 1 }, { 0.85, 1, 0.55 }, { 0.55, 1, 0.4 }, WHITE, { 1, 0.9, 0.5 } },
    { "Plain dark", { 0.4, 0.42, 0.46 }, { 0.62, 0.64, 0.68 }, { 0.06, 0.06, 0.07, 0.95 }, { 0.02, 0.02, 0.02, 1 }, WHITE, { 0.75, 0.78, 0.82 }, WHITE, WHITE },
}

local function ThemeColor(theme, i)
    return theme[i + 1] or PGB.DEFAULTS[THEME_KEYS[i]]
end

local function CurrentTheme()
    for _, theme in ipairs(THEMES) do
        local same = true
        for i, key in ipairs(THEME_KEYS) do
            local want, have = ThemeColor(theme, i), PGB.sv[key]
            for n = 1, 4 do
                if math.abs((want[n] or 1) - (have[n] or 1)) > 0.01 then same = false end
            end
        end
        if same then return theme[1] end
    end
    return "My own"
end

function PGB.ResetSettings()
    for key, value in pairs(PGB.DEFAULTS) do PGB.sv[key] = Copy(value) end
    PGB.ApplySettings()
end

function PGB.ApplySettings()
    PGB.Tracker:Rebuild()
    PGB.Panels:Refresh()
end

function PGB.CreateSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return false end
    local sv, defaults = PGB.sv, PGB.DEFAULTS
    local menu = LHAS:AddAddon("Pixel Group Buffs", {
        allowDefaults = true, allowRefresh = true, defaultsFunction = PGB.ResetSettings,
    })

    local function Section(label) menu:AddSetting({ type = LHAS.ST_SECTION, label = label }) end

    local function Check(label, tooltip, store, base, key)
        menu:AddSetting({ type = LHAS.ST_CHECKBOX, label = label, tooltip = tooltip, default = base[key],
            getFunction = function() return store()[key] end,
            setFunction = function(value) store()[key] = value PGB.ApplySettings() end })
    end

    local function Slider(label, tooltip, store, base, key, min, max, step, unit, format)
        menu:AddSetting({ type = LHAS.ST_SLIDER, label = label, tooltip = tooltip, default = base[key],
            min = min, max = max, step = step, unit = unit or "", format = format or "%d",
            getFunction = function() return store()[key] end,
            setFunction = function(value) store()[key] = value PGB.ApplySettings() end })
    end

    local function Color(label, tooltip, store, base, key)
        menu:AddSetting({ type = LHAS.ST_COLOR, label = label, tooltip = tooltip, default = base[key],
            getFunction = function() local c = store()[key] return c[1], c[2], c[3], c[4] or 1 end,
            setFunction = function(r, g, b, a) store()[key] = { r, g, b, a or 1 } PGB.ApplySettings() end })
    end

    -- choices: { { name, value }, ... }
    local function Dropdown(label, tooltip, store, base, key, choices)
        local items = {}
        local function NameFor(value)
            for _, choice in ipairs(choices) do if choice[2] == value then return choice[1] end end
            return choices[1][1]
        end
        for i, choice in ipairs(choices) do items[i] = { name = choice[1], data = choice[2] } end
        menu:AddSetting({ type = LHAS.ST_DROPDOWN, label = label, tooltip = tooltip, items = items,
            default = NameFor(base[key]),
            getFunction = function() return NameFor(store()[key]) end,
            setFunction = function(_, name)
                for _, choice in ipairs(choices) do
                    if choice[1] == name then store()[key] = choice[2] end
                end
                PGB.ApplySettings()
            end })
    end

    local function Main() return sv end

    Section("Preview")
    menu:AddSetting({ type = LHAS.ST_DROPDOWN, label = "Show preview",
        tooltip = "Shows pretend group members on screen while you are in this menu, so you can place and colour the bars. Turns off when you enter combat.",
        items = { { name = "Off", data = 0 }, { name = "4 players", data = 4 }, { name = "12 players", data = 12 } },
        default = "Off",
        getFunction = function() local n = PGB.Panels.preview return n == 0 and "Off" or n .. " players" end,
        setFunction = function(_, name) PGB.Panels:SetPreview(tonumber(name:match("^%d+")) or 0) end })

    Section("When to show")
    Check("Enabled", "Turn the whole add-on on or off.", Main, defaults, "enabled")
    Check("Show in PvE", nil, Main, defaults, "pve")
    Check("Show in PvP", "Cyrodiil, Imperial City and battlegrounds.", Main, defaults, "pvp")
    Check("Only in combat", nil, Main, defaults, "combatOnly")
    Check("Show when solo", "Track just yourself when you are not in a group.", Main, defaults, "solo")

    Section("Position and size")
    Slider("Left / right", "Moves every panel that is not placed on its own.", Main, defaults, "x", 0, 100, 0.5, "%", "%.1f")
    Slider("Up / down", "Moves every panel that is not placed on its own.", Main, defaults, "y", 0, 100, 0.5, "%", "%.1f")
    Slider("Pixel size", "How big each pixel is. Whole numbers look sharpest.", Main, defaults, "scale", 1, 5, 0.5, "x", "%.1f")
    Slider("Panel width", nil, Main, defaults, "panelWidth", 90, 240, 2, " px")
    Slider("Gap between panels", nil, Main, defaults, "gap", 0, 40, 1, " px")
    Dropdown("Panel layout", nil, Main, defaults, "stacked", { { "Side by side", false }, { "Stacked", true } })

    Section("Look")
    local themes = {}
    for i, theme in ipairs(THEMES) do themes[i] = { name = theme[1], data = i } end
    themes[#themes + 1] = { name = "My own", data = 0 }
    menu:AddSetting({ type = LHAS.ST_DROPDOWN, label = "Colour theme", items = themes, default = THEMES[1][1],
        tooltip = "Sets the frame, panel and text colours in one go. You can still change each one below.",
        getFunction = CurrentTheme,
        setFunction = function(_, name)
            for _, theme in ipairs(THEMES) do
                if theme[1] == name then
                    for i, key in ipairs(THEME_KEYS) do sv[key] = Copy(ThemeColor(theme, i)) end
                end
            end
            PGB.ApplySettings()
        end })
    Dropdown("Bar pattern", nil, Main, defaults, "pattern", { { "Striped", "stripe" }, { "Plain", "plain" } })
    Dropdown("Bar drains towards", nil, Main, defaults, "drain", { { "The left", "left" }, { "The right", "right" } })
    Slider("Extra bar height", nil, Main, defaults, "barExtra", 0, 7, 1, " px")
    Slider("Gap between members", nil, Main, defaults, "rowGap", 0, 8, 1, " px")
    Dropdown("Name position", nil, Main, defaults, "nameStyle", { { "On the bar", "over" }, { "Above the bar", "above" } })
    Check("Show names", nil, Main, defaults, "showNames")
    Dropdown("Name type", nil, Main, defaults, "charNames", { { "Usernames", false }, { "Character names", true } })
    Check("Show the @", "The @ in front of usernames.", Main, defaults, "showAt")
    Check("Show seconds", nil, Main, defaults, "showTime")
    Check("Show tenths", "Shows 4.7 instead of 4 when under 10 seconds.", Main, defaults, "decimals")
    Check("Show buff name", nil, Main, defaults, "showTitle")
    Check("Show buff icon", nil, Main, defaults, "showIcon")
    Check("Show count", "How many members have the buff, such as 8/12.", Main, defaults, "showCount")
    Slider("Opacity", nil, Main, defaults, "opacity", 10, 100, 5, "%")
    Color("Frame colour", "The double border around each panel.", Main, defaults, "trimColor")
    Color("Corner and bar outline colour", nil, Main, defaults, "tipColor")
    Color("Panel colour", nil, Main, defaults, "panelColor")
    Color("Empty bar colour", nil, Main, defaults, "emptyColor")
    Color("Buff name colour", nil, Main, defaults, "titleColor")
    Color("Count colour", nil, Main, defaults, "countColor")
    Color("Player name colour", nil, Main, defaults, "textColor")
    Color("Seconds colour", nil, Main, defaults, "timeColor")
    Slider("Brightness when missing", "How bright a member looks without the buff.", Main, defaults, "dimLevel", 10, 100, 5, "%")
    Check("Running-out colour", "Change the bar colour when a buff is about to drop.", Main, defaults, "warnOn")
    Color("Running-out bar colour", nil, Main, defaults, "warnColor")
    Slider("Running out at", nil, Main, defaults, "warnAt", 1, 10, 1, " sec")
    Check("Flash when running out", nil, Main, defaults, "flash")

    Section("Members")
    Dropdown("Members to show", nil, Main, defaults, "rows",
        { { "Everyone", "all" }, { "Only with the buff", "have" }, { "Only missing the buff", "missing" } })
    Dropdown("Order", "Needs it first and Longest left first move people around as timers change.", Main, defaults, "sort",
        { { "Group order", "group" }, { "Needs it first", "needs" }, { "Longest left first", "longest" }, { "A to Z", "name" } })
    Check("Show tanks", "Uses the role each player picked in the group menu.", Main, defaults, "tanks")
    Check("Show healers", nil, Main, defaults, "healers")
    Check("Show damage dealers", nil, Main, defaults, "damage")
    Check("Show yourself", nil, Main, defaults, "showSelf")
    Check("Highlight your name", nil, Main, defaults, "markSelf")
    Color("Your name colour", nil, Main, defaults, "selfColor")

    local buffs = {}
    for i, buff in ipairs(PGB.BUFFS) do buffs[i] = { buff.name, buff.key } end
    for i = 1, PGB.NUM_PANELS do
        local function Panel() return sv.panels[i] end
        local base = defaults.panels[i]
        Section("Panel " .. i)
        Dropdown("Buff", "Pick None to hide this panel.", Panel, base, "buff", buffs)
        menu:AddSetting({ type = LHAS.ST_EDIT, label = "Custom ability ID", default = "",
            tooltip = "Used when Buff is set to Custom. Follows any buff or debuff by its ability ID.",
            textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT, maxChars = 7,
            getFunction = function() return tostring(Panel().customId or "") end,
            setFunction = function(value)
                Panel().customId = tostring(value or ""):match("%d+") or ""
                PGB.ApplySettings()
            end })
        Color("Bar colour", nil, Panel, base, "color")
        Dropdown("When to show", nil, Panel, base, "when",
            { { "Always", "always" }, { "When someone is missing it", "missing" }, { "When someone has it", "have" } })
        Check("Place on its own", "Move this panel separately from the others.", Panel, base, "own")
        Slider("Left / right", "Used when Place on its own is on.", Panel, base, "x", 0, 100, 0.5, "%", "%.1f")
        Slider("Up / down", "Used when Place on its own is on.", Panel, base, "y", 0, 100, 0.5, "%", "%.1f")
    end
    return true
end
