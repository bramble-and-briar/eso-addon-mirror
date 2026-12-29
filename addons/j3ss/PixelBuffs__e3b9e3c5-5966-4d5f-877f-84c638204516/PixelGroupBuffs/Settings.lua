-- Controller-friendly settings menu (Settings > Add-Ons on console).
-- One set of options edits either every panel or a single one.
local PGB = PixelGroupBuffs
PGB.editing = 0 -- 0 is all panels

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

-- Quick styles: a few options changed together.
local STYLE_KEYS = { "nameStyle", "barExtra", "rowGap", "showIcon", "showTitle", "showCount", "showNames", "showTime" }
local STYLES = {
    { "Classic bars", "over", 0, 1, true, true, true, true, true },
    { "Big bars", "over", 5, 2, true, true, true, true, true },
    { "Thin lines", "above", 0, 1, true, true, true, true, true },
    { "Compact", "over", 0, 0, false, true, true, true, true },
    { "Names only, no title", "over", 0, 0, false, false, false, true, true },
}

-- These always belong to a panel. Everything else is shared unless overridden.
local PANEL_KEYS = { buff = true, customId = true, color = true, when = true }

local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.005 end
        return a == b
    end
    for n = 1, 4 do
        if math.abs((a[n] or 1) - (b[n] or 1)) > 0.01 then return false end
    end
    return true
end

function PGB.GetOption(key, index)
    index = index or PGB.editing
    local sv = PGB.sv
    if PANEL_KEYS[key] then return sv.panels[math.max(1, index)][key] end
    if index > 0 and sv.panels[index].look[key] ~= nil then return sv.panels[index].look[key] end
    return sv[key]
end

-- Editing all panels also clears any single-panel choice for that option, so
-- the change shows up everywhere.
function PGB.SetOption(key, value, index)
    index = index or PGB.editing
    local sv = PGB.sv
    if index > 0 then
        local panel = sv.panels[index]
        if PANEL_KEYS[key] then panel[key] = Copy(value) else panel.look[key] = Copy(value) end
        return
    end
    if not PANEL_KEYS[key] then sv[key] = Copy(value) end
    for _, panel in ipairs(sv.panels) do
        if PANEL_KEYS[key] then panel[key] = Copy(value) else panel.look[key] = nil end
    end
end

-- Position: moving one panel takes it out of the group from where it stands.
-- Moving all panels moves the group and any separate panels together.
function PGB.GetPosition(axis)
    local sv = PGB.sv
    if PGB.editing == 0 then return sv[axis] end
    local cfg = sv.panels[PGB.editing]
    if cfg.own then return cfg[axis] end
    return PGB.Panels.list[PGB.editing][axis] or sv[axis]
end

function PGB.SetPosition(axis, value)
    local sv = PGB.sv
    if PGB.editing > 0 then
        local cfg = sv.panels[PGB.editing]
        if not cfg.own then
            local x, y = PGB.GetPosition("x"), PGB.GetPosition("y")
            cfg.own, cfg.x, cfg.y = true, x, y
        end
        cfg[axis] = value
        return
    end
    local change = value - sv[axis]
    sv[axis] = value
    for _, cfg in ipairs(sv.panels) do
        if cfg.own then cfg[axis] = math.min(100, math.max(0, cfg[axis] + change)) end
    end
end

local cleared -- the picks to bring back; forgotten once a new buff is picked

function PGB.ResetSettings()
    cleared = nil
    PGB.Panels.previewMode = "menu"
    for key, value in pairs(PGB.DEFAULTS) do PGB.sv[key] = Copy(value) end
    PGB.editing = 0
    PGB.ApplySettings()
end

-- Clears the chosen buffs only. Colours, sizes and positions stay.
function PGB.ClearBuffs()
    local picks, any = {}, false
    for i, cfg in ipairs(PGB.sv.panels) do
        picks[i] = { buff = cfg.buff, customId = cfg.customId }
        any = any or cfg.buff ~= "none"
        cfg.buff, cfg.customId = "none", ""
    end
    if any then cleared = picks end -- a second press must not lose the undo
    PGB.ApplySettings()
end

function PGB.CanUndoClear()
    return cleared ~= nil
end

function PGB.UndoClear()
    if not cleared then return end
    for i, pick in ipairs(cleared) do
        PGB.sv.panels[i].buff, PGB.sv.panels[i].customId = pick.buff, pick.customId
    end
    cleared = nil
    PGB.ApplySettings()
end

function PGB.ResetPanel(index)
    local cfg, base = PGB.sv.panels[index], PGB.DEFAULTS.panels[index]
    cfg.look, cfg.own, cfg.color, cfg.when = {}, false, Copy(base.color), base.when
    PGB.ApplySettings()
end

function PGB.ApplySettings()
    PGB.Tracker:Rebuild()
    PGB.Panels:Refresh()
end

function PGB.CreateSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return false end
    local sv, defaults, Panels = PGB.sv, PGB.DEFAULTS, PGB.Panels
    local menu = LHAS:AddAddon("Pixel Group Buffs", {
        allowDefaults = true, allowRefresh = true, defaultsFunction = PGB.ResetSettings,
    })

    -- Changing one option makes the menu redraw the rest. If that redraw writes
    -- their old values back in the same frame, it is ignored.
    local lastFrame, lastKey
    local function Allowed(key)
        local frame = GetFrameTimeMilliseconds()
        if lastFrame == frame and lastKey ~= key then return false end
        lastFrame, lastKey = frame, key
        return true
    end
    local function Redraw()
        if menu.UpdateControls then menu:UpdateControls() end
    end

    local function Add(kind, label, tooltip, id, get, set, extra)
        local setting = extra or {}
        setting.type, setting.label, setting.tooltip = kind, label, tooltip
        setting.getFunction = function()
            Panels:MenuSeen()
            return get()
        end
        setting.setFunction = function(...)
            if not Allowed(id) then return end
            Panels:MenuSeen()
            set(...)
            PGB.ApplySettings()
        end
        menu:AddSetting(setting)
    end
    local function Section(label) menu:AddSetting({ type = LHAS.ST_SECTION, label = label }) end
    local function Button(label, tooltip, click, disable)
        menu:AddSetting({ type = LHAS.ST_BUTTON, label = label, buttonText = label, tooltip = tooltip, disable = disable,
            clickHandler = function()
                lastFrame, lastKey = GetFrameTimeMilliseconds(), label
                click()
                Redraw()
            end })
    end

    -- Plain settings that are the same for every panel use Shared; the rest follow Editing.
    local function Shared(key) return function() return sv[key] end, function(value) sv[key] = value end end
    local function Edited(key) return function() return PGB.GetOption(key) end, function(value) PGB.SetOption(key, value) end end
    local function DefaultOf(key)
        if defaults[key] ~= nil then return defaults[key] end
        return defaults.panels[1][key]
    end

    local function Check(from, key, label, tooltip, disable)
        local get, set = from(key)
        Add(LHAS.ST_CHECKBOX, label, tooltip, key, get, set, { default = DefaultOf(key), disable = disable })
    end
    local function Slider(from, key, label, tooltip, min, max, step, unit, format, disable)
        local get, set = from(key)
        Add(LHAS.ST_SLIDER, label, tooltip, key, get, set, { default = DefaultOf(key), min = min, max = max, step = step,
            unit = unit or "", format = format or "%d", disable = disable })
    end
    local function Color(key, label, tooltip, disable)
        Add(LHAS.ST_COLOR, label, tooltip, key,
            function() local c = PGB.GetOption(key) return c[1], c[2], c[3], c[4] or 1 end,
            function(r, g, b, a) PGB.SetOption(key, { r, g, b, a or 1 }) end,
            { default = DefaultOf(key), disable = disable })
    end
    -- choices: { { name, value }, ... }
    local function Pick(id, label, tooltip, get, set, choices, default, disable)
        local items = {}
        local function NameFor(value)
            for _, choice in ipairs(choices) do if choice[2] == value then return choice[1] end end
            return choices[1][1]
        end
        for i, choice in ipairs(choices) do items[i] = { name = choice[1], data = choice[2] } end
        Add(LHAS.ST_DROPDOWN, label, tooltip, id, function() return NameFor(get()) end,
            function(_, name)
                for _, choice in ipairs(choices) do
                    if choice[1] == name then return set(choice[2]) end
                end
            end, { items = items, default = NameFor(default), disable = disable })
    end
    local function Dropdown(from, key, label, tooltip, choices, disable)
        local get, set = from(key)
        Pick(key, label, tooltip, get, set, choices, DefaultOf(key), disable)
    end
    -- A dropdown that changes several options together.
    local function Bundle(id, label, tooltip, keys, list, valueOf)
        local choices = {}
        for i, entry in ipairs(list) do choices[i] = { entry[1], i } end
        choices[#choices + 1] = { "My own", 0 }
        Pick(id, label, tooltip, function()
            for i, entry in ipairs(list) do
                local same = true
                for n, key in ipairs(keys) do
                    if not Same(valueOf(entry, n), PGB.GetOption(key)) then same = false end
                end
                if same then return i end
            end
            return 0
        end, function(i)
            if i == 0 then return end
            for n, key in ipairs(keys) do PGB.SetOption(key, valueOf(list[i], n)) end
        end, choices, 1)
    end
    local function OnlyWhen(key) return function() return not PGB.GetOption(key) end end
    local function EditingOne() return PGB.editing > 0 end
    local function EditingAll() return PGB.editing == 0 end
    local function EditName()
        if PGB.editing == 0 then return "all panels" end
        local buff = PGB.BuffFor(sv.panels[PGB.editing])
        return "panel " .. PGB.editing .. (buff and " (" .. buff.name .. ")" or "")
    end

    Section("1. Preview")
    Pick("previewMode", "Preview", "Shows pretend players so you can see your changes. 'Stays on' keeps it up after you leave the menu, until you turn it off here.",
        function() return Panels.previewMode end, function(mode) Panels:SetPreviewMode(mode) end,
        { { "While in this menu", "menu" }, { "Stays on", "always" }, { "Off", "off" } }, "menu")
    Slider(Shared, "previewCount", "Preview players", nil, 1, 12, 1)

    Section("2. Buffs to track")
    local buffs = {}
    for i, buff in ipairs(PGB.BUFFS) do buffs[i] = { buff.name, buff.key } end
    for i = 1, PGB.NUM_PANELS do
        Pick("buff" .. i, "Panel " .. i, "Pick None to hide this panel.",
            function() return sv.panels[i].buff end, function(value) sv.panels[i].buff, cleared = value, nil end,
            buffs, defaults.panels[i].buff)
    end
    Button("Clear all buffs", "Sets every panel to None so you can pick again. Your colours, sizes and positions stay.", PGB.ClearBuffs,
        function()
            for _, cfg in ipairs(sv.panels) do if cfg.buff ~= "none" then return false end end
            return true
        end)
    Button("Undo clear", "Brings back the buffs you just cleared. Works until you pick a new one.", PGB.UndoClear,
        function() return not PGB.CanUndoClear() end)

    Section("3. What do you want to change?")
    local targets = { { "All panels", 0 } }
    for i = 1, PGB.NUM_PANELS do targets[i + 1] = { "Panel " .. i .. " only", i } end
    Pick("editing", "Editing", "Everything below changes what you pick here.",
        function() return PGB.editing end, function(value) PGB.editing = value end, targets, 0)
    Bundle("style", "Quick style", "Changes the whole shape in one go.", STYLE_KEYS, STYLES, function(entry, n) return entry[n + 1] end)
    Bundle("theme", "Colour theme", "Changes the frame, panel and text colours in one go.", THEME_KEYS, THEMES, ThemeColor)
    Color("color", "Bar colour")
    local function Position(axis) return function() return PGB.GetPosition(axis) end, function(value) PGB.SetPosition(axis, value) end end
    Slider(function() return Position("x") end, "x", "Left / right", nil, 0, 100, 0.5, "%", "%.1f")
    Slider(function() return Position("y") end, "y", "Up / down", nil, 0, 100, 0.5, "%", "%.1f")
    Slider(Edited, "scale", "Size", "Whole numbers look sharpest.", 1, 5, 0.5, "x", "%.1f")
    Slider(Edited, "panelWidth", "Width", nil, 90, 240, 2, " px")
    Button("Line panels up again", "Puts panels you moved on their own back with the rest.", function()
        for _, cfg in ipairs(sv.panels) do cfg.own = false end
        PGB.ApplySettings()
    end)
    Button("Reset this panel's look", "Makes the panel you are editing match the others again.",
        function() if PGB.editing > 0 then PGB.ResetPanel(PGB.editing) end end, EditingAll)

    local function Title(text) return function() return text .. ": " .. EditName() end end
    Section(Title("Bars"))
    Dropdown(Edited, "nameStyle", "Name position", nil, { { "On the bar", "over" }, { "Above a thin bar", "above" } })
    Dropdown(Edited, "pattern", "Pattern", nil, { { "Striped", "stripe" }, { "Plain", "plain" } })
    Slider(Edited, "barExtra", "Thicker bars", nil, 0, 7, 1, " px")
    Slider(Edited, "rowGap", "Gap between players", nil, 0, 8, 1, " px")
    Dropdown(Edited, "drain", "Drains towards", nil, { { "The left", "left" }, { "The right", "right" } })
    Slider(Edited, "opacity", "Opacity", nil, 10, 100, 5, "%")

    Section(Title("Text and icons"))
    Check(Edited, "showTitle", "Buff name")
    Check(Edited, "showIcon", "Buff icon")
    Check(Edited, "showCount", "Count", "How many players have the buff, such as 8/12.")
    Check(Edited, "showNames", "Player names")
    Dropdown(Edited, "charNames", "Name type", nil, { { "Usernames", false }, { "Character names", true } }, OnlyWhen("showNames"))
    Check(Edited, "showAt", "Show the @", nil, function() return not PGB.GetOption("showNames") or PGB.GetOption("charNames") end)
    Check(Edited, "showTime", "Seconds")
    Check(Edited, "decimals", "Tenths", "Shows 4.7 instead of 4 when under 10 seconds.", OnlyWhen("showTime"))
    Check(Edited, "markSelf", "Highlight my name")

    Section(Title("Colours"))
    Color("trimColor", "Frame")
    Color("tipColor", "Corners and bar outline")
    Color("panelColor", "Panel background")
    Color("emptyColor", "Empty bar")
    Color("titleColor", "Buff name")
    Color("countColor", "Count")
    Color("textColor", "Player names")
    Color("timeColor", "Seconds")
    Color("selfColor", "My name", nil, OnlyWhen("markSelf"))
    Slider(Edited, "dimLevel", "Brightness when missing", "How bright a player looks without the buff.", 10, 100, 5, "%")

    Section(Title("Running out"))
    Slider(Edited, "warnAt", "Warn at", nil, 1, 10, 1, " sec")
    Check(Edited, "warnOn", "Change colour")
    Color("warnColor", "Warning colour", nil, OnlyWhen("warnOn"))
    Check(Edited, "flash", "Flash")

    Section(Title("Which rows show"))
    Dropdown(Edited, "rows", "Players to list", nil,
        { { "Everyone", "all" }, { "Only with the buff", "have" }, { "Only missing the buff", "missing" } })
    Dropdown(Edited, "sort", "Order", nil,
        { { "Group order", "group" }, { "Needs it first", "needs" }, { "Longest left first", "longest" }, { "A to Z", "name" } })
    Dropdown(Edited, "when", "Show the panel", "The preview always shows it.",
        { { "Always", "always" }, { "When someone is missing it", "missing" }, { "When someone has it", "have" } })
    Add(LHAS.ST_EDIT, "Custom ability ID", "First set this panel's buff to Custom. Follows any buff or debuff by its ability ID.", "customId",
        function() return EditingOne() and tostring(PGB.GetOption("customId") or "") or "" end,
        function(value) if EditingOne() then PGB.SetOption("customId", tostring(value or ""):match("%d+") or "") end end,
        { default = "", textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT, maxChars = 7,
          disable = function() return EditingAll() or PGB.GetOption("buff") ~= "custom" end })

    Section("Whole add-on")
    Check(Shared, "enabled", "Turned on")
    Check(Shared, "pve", "Show in PvE")
    Check(Shared, "pvp", "Show in PvP", "Cyrodiil, Imperial City and battlegrounds.")
    Check(Shared, "combatOnly", "Only in combat")
    Check(Shared, "solo", "Show when solo", "Tracks just you when you are not in a group.")
    Check(Shared, "tanks", "List tanks", "Uses the role each player picked in the group menu.")
    Check(Shared, "healers", "List healers")
    Check(Shared, "damage", "List damage dealers")
    Check(Shared, "showSelf", "List me")
    Dropdown(Shared, "stacked", "Panel arrangement", nil, { { "Side by side", false }, { "Stacked", true } })
    Slider(Shared, "gap", "Gap between panels", nil, 0, 40, 1, " px")
    Button("Reset everything", "Puts every setting back to how it started.", PGB.ResetSettings)
    return true
end
