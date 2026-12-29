-- Settings menu (controller friendly, uses LibHarvensAddonSettings)
-- The first page holds everything most people need. Fine tuning is in the sub-pages.
local PB = PixelBeacons
local CUSTOM = "Custom"

local MODES = {
    { name = "Everyone", data = PB.MODE_ALL },
    { name = "Crown only", data = PB.MODE_LEADER },
    { name = "Crown, friends and picked", data = PB.MODE_KEY },
}

local function SizeName()
    local sv = PB.sv
    for _, size in ipairs(PB.SIZES) do
        if size.height == sv.height and size.width == sv.width and size.brightness == sv.brightness then return size.name end
    end
    return CUSTOM
end

local function ThemeName()
    for _, theme in ipairs(PB.THEMES) do
        local same = not PB.sv.twoTone
        for key, c in pairs(theme.colors) do
            local mine = PB.sv.colors[key]
            for i = 1, 3 do
                if math.abs(mine[i] - c[i]) > 0.005 then same = false end
            end
        end
        if same then return theme.name end
    end
    return CUSTOM
end

local function PresetItems(list)
    local items = {}
    for i, entry in ipairs(list) do items[i] = { name = entry.name, data = entry.name } end
    items[#items + 1] = { name = CUSTOM, data = CUSTOM }
    return items
end

function PB.BuildSettings()
    local L = LibHarvensAddonSettings
    if not L then return end
    local sv, defaults = PB.sv, PB.defaults

    local panel = L:AddAddon("Pixel Beacons", {
        allowDefaults = true,
        allowRefresh = true,
        defaultsFunction = PB.ResetSettings,
    })
    if not panel then return end

    local function Section(label)
        panel:AddSetting({ type = L.ST_SECTION, label = label })
    end
    local function Check(key, label, tooltip, apply)
        panel:AddSetting({
            type = L.ST_CHECKBOX, label = label, tooltip = tooltip, default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value) sv[key] = value; (apply or PB.Apply)() end,
        })
    end
    local function Slider(key, label, tooltip, min, max, step, unit, apply)
        panel:AddSetting({
            type = L.ST_SLIDER, label = label, tooltip = tooltip, default = defaults[key],
            min = min, max = max, step = step, unit = unit, format = "%d",
            getFunction = function() return sv[key] end,
            setFunction = function(value) sv[key] = value; (apply or PB.Apply)() end,
        })
    end
    local function Dropdown(label, tooltip, items, default, get, set)
        panel:AddSetting({
            type = L.ST_DROPDOWN, label = label, tooltip = tooltip, items = items, default = default,
            getFunction = get, setFunction = function(_, name) set(name) end,
        })
    end
    local function OneTone() return not sv.twoTone end
    local function Color(set, key, label, disable)
        panel:AddSetting({
            type = L.ST_COLOR, label = label, default = defaults[set][key], disable = disable,
            getFunction = function()
                local c = sv[set][key]
                return c[1], c[2], c[3], 1
            end,
            setFunction = function(r, g, b) sv[set][key] = { r, g, b, 1 } PB.ApplyLook() end,
        })
    end

    -- First page -----------------------------------------------------
    Check("enabled", "Beams on", nil, function()
        if sv.enabled then PB.Apply() else PB.StopTest() end
    end)
    Dropdown("Who gets a beam", "The crown always gets one.", MODES, MODES[1].name,
        function()
            for _, mode in ipairs(MODES) do
                if mode.data == sv.mode then return mode.name end
            end
            return MODES[1].name
        end,
        function(name)
            for _, mode in ipairs(MODES) do
                if mode.name == name then sv.mode = mode.data end
            end
            PB.Apply()
        end)
    Dropdown("Beam size", "One-click sizes. Fine tune under Size and look.", PresetItems(PB.SIZES), "Normal", SizeName,
        function(name)
            for _, size in ipairs(PB.SIZES) do
                if size.name == name then
                    sv.height, sv.width, sv.brightness = size.height, size.width, size.brightness
                    PB.ApplyLook()
                end
            end
        end)
    Dropdown("Colour theme", "One-click colours. Change single colours under All colours.", PresetItems(PB.THEMES), "Classic", ThemeName,
        function(name)
            for _, theme in ipairs(PB.THEMES) do
                if theme.name == name then
                    sv.twoTone = false
                    for key, c in pairs(theme.colors) do sv.colors[key] = { c[1], c[2], c[3], 1 } end
                    PB.ApplyLook()
                end
            end
        end)
    Color("colors", "leader", "Crown colour")
    Color("colors", "group", "Group colour")
    panel:AddSetting({
        type = L.ST_BUTTON, label = "Preview", buttonText = "Show / hide",
        tooltip = "Shows one beam of each colour in front of you. No group needed.",
        clickHandler = function() PB.ToggleTest() end,
    })

    -- Sub-pages ------------------------------------------------------
    Section("Crown")
    Check("crownIcon", "Crown icon over the leader", "Always visible, even when you are standing next to them.", PB.ApplyLook)
    Check("crownBig", "Bigger beam for the leader", "Makes the crown's beam taller, wider and brighter than the rest.", PB.ApplyLook)

    Section("All colours")
    Color("colors", "friend", "Friends")
    Color("colors", "picked", "Picked people")
    Color("colors", "dead", "Dead")
    Color("colors", "rez", "Being resurrected")
    Check("twoTone", "Two-colour beams", "Beams blend from the main colour at the bottom to a second colour at the top.", PB.ApplyLook)
    Color("topColors", "leader", "Crown top", OneTone)
    Color("topColors", "group", "Group top", OneTone)
    Color("topColors", "friend", "Friends top", OneTone)
    Color("topColors", "picked", "Picked people top", OneTone)
    Color("topColors", "dead", "Dead top", OneTone)
    Color("topColors", "rez", "Being resurrected top", OneTone)

    Section("Size and look")
    Slider("height", "Height", "How tall the beams are.", 2, 150, 1, "m", PB.ApplyLook)
    Slider("width", "Width", nil, 20, 500, 10, "%", PB.ApplyLook)
    Slider("brightness", "Brightness", nil, 10, 100, 5, "%", PB.ApplyLook)
    Check("pixel", "Pixel style", "Chunky pixel beam instead of a soft one.", PB.ApplyLook)
    Check("glow", "Extra glow", "Shines like light. Best at night; can look washed out against a bright sky.", PB.ApplyLook)
    Check("growFar", "Wider when far away", "Keeps distant beams easy to see.")
    Slider("nearFade", "Hide when closer than", "Keeps beams out of your face in fights. 0 = never hide. Dead players always show.", 0, 30, 1, "m")
    Slider("maxDistance", "Hide when further than", nil, 50, 1000, 50, "m")

    Section("One person's colour")
    local NOBODY = "Nobody in your group"
    local chosen
    local function Names()
        local items = {}
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and not AreUnitsEqual("player", tag) then
                local name = GetUnitDisplayName(tag)
                if name and name ~= "" then items[#items + 1] = { name = name, data = name } end
            end
        end
        if #items == 0 then items[1] = { name = NOBODY, data = NOBODY } end
        return items
    end
    local function Chosen()
        local items = Names()
        for _, item in ipairs(items) do
            if item.name == chosen then return chosen end
        end
        chosen = items[1].name
        return chosen
    end
    local function Nobody() return Chosen() == NOBODY end
    Dropdown("Group member", "Choose someone, then just change their colour below.", Names, NOBODY, Chosen, function(name)
        chosen = name
        PB.testName = name
        PB.Apply()
    end)
    local function PersonColor(set, fallback, label, tooltip, needsTwoTone)
        panel:AddSetting({
            type = L.ST_COLOR, label = label, tooltip = tooltip, default = defaults[fallback].picked,
            getFunction = function()
                local c = sv[set][Chosen()] or sv[fallback].picked
                return c[1], c[2], c[3], 1
            end,
            setFunction = function(r, g, b)
                if Nobody() then return end
                local name = Chosen()
                PB.testName = name
                sv.picked[name] = true
                sv[set][name] = { r, g, b, 1 }
                PB.Apply()
            end,
            disable = function() return Nobody() or (needsTwoTone and not sv.twoTone) end,
        })
    end
    PersonColor("personColors", "colors", "Their colour", "Picks this person and remembers them. The crown keeps the crown colour.")
    PersonColor("personTops", "topColors", "Their top colour", "Needs Two-colour beams turned on.", true)
    panel:AddSetting({
        type = L.ST_BUTTON, label = "Forget this person", buttonText = "Forget",
        clickHandler = function()
            local name = Chosen()
            sv.picked[name], sv.personColors[name], sv.personTops[name] = nil, nil, nil
            PB.Apply()
        end,
        disable = Nobody,
    })
    panel:AddSetting({
        type = L.ST_BUTTON, label = "Forget everyone", buttonText = "Clear",
        clickHandler = function()
            ZO_ClearTable(sv.picked)
            ZO_ClearTable(sv.personColors)
            ZO_ClearTable(sv.personTops)
            PB.testName = nil
            PB.Apply()
        end,
    })

    Section("Advanced")
    Check("showDead", "Always show dead players", "Dead group members get a beam no matter who is chosen.")
    Check("pvpOnly", "Only in PvP", "Only show beams in Cyrodiil, Imperial City and battlegrounds.")
    Slider("rate", "Updates per second", "Lower = less work for the console. Higher = smoother movement.", 10, 60, 5)
    Slider("maxBeams", "Most beams at once", "The crown and dead players come first, then picked, friends and whoever is closest.", 1, 23, 1)
end
