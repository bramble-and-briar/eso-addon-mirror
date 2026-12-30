-- Pixel Set Tracker: one list of options, shown through LibAddonMenu on PC
-- and LibHarvensAddonSettings on console.
local P = PixelSetTracker

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

-- set name, names, number, timer, bar, second bar, solo bar, outline
local THEMES = {
    purple = { "BD85DB", "DBDBDB", "61CC38", "DBAD4D", "9E38E6", "F273D9", "9E38E6", "801AC7" },
    ocean  = { "6FC3E8", "DCE8EE", "7BE0C3", "F0D48A", "2B8FE0", "4FE3E0", "35B8C9", "1B5FAE" },
    fire   = { "FFA25C", "F0E2D8", "FFD23F", "FFC46B", "E8452C", "FFB02E", "F2782E", "A82A1C" },
    forest = { "9BCB6B", "E3E8D8", "D9E86A", "E8C76A", "4C9E45", "B5DB4B", "7FAF3F", "2F6B33" },
    candy  = { "FF9CC8", "FBEAF2", "8FE3FF", "FFE08A", "FF5CA8", "7FD6FF", "B48CFF", "D13C86" },
    gold   = { "F2CE73", "F0EAD8", "FFFFFF", "FFE7A3", "D99A1C", "FFE27A", "C9B037", "8F6413" },
    ice    = { "BFE6FF", "F2F8FC", "9FF0FF", "DDEBFF", "7CB8F0", "E3F4FF", "A3C9F5", "5688BD" },
    mono   = { "FFFFFF", "D0D0D0", "FFFFFF", "E6E6E6", "BEBEBE", "FFFFFF", "9A9A9A", "707070" },
}
local THEME_KEYS = { "cSet", "cName", "cCount", "cTime", "cBar", "cBar2", "cSolo", "cLine" }

local function UseTheme(name)
    for i, key in ipairs(THEME_KEYS) do
        local hex = THEMES[name][i]
        P.sv[key] = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 1 }
    end
    P.sv.cCorner = Copy(P.sv.cBar)
    P.sv.theme = name
end

local editing -- the group set whose colour is being changed

local function Options()
    local o = {}
    local function Changed(rebuild)
        if rebuild then P.Rebuild() else P.Layout() end
    end
    local function Head(label) o[#o + 1] = { kind = "header", label = label } end
    local function Check(key, label, tip, rebuild)
        o[#o + 1] = { kind = "check", label = label, tip = tip, default = P.defaults[key],
            get = function() return P.sv[key] end,
            set = function(v) P.sv[key] = v Changed(rebuild) end }
    end
    local function Slide(key, label, min, max, step, tip)
        o[#o + 1] = { kind = "slider", label = label, tip = tip, min = min, max = max, step = step, default = P.defaults[key],
            get = function() return P.sv[key] end,
            set = function(v) P.sv[key] = v Changed() end }
    end
    local function Pick(key, label, names, values, tip, rebuild)
        o[#o + 1] = { kind = "pick", label = label, tip = tip, names = names, values = values, default = P.defaults[key],
            get = function() return P.sv[key] end,
            set = function(v) P.sv[key] = v Changed(rebuild) end }
    end
    local function Color(key, label, tip)
        o[#o + 1] = { kind = "color", label = label, tip = tip, default = P.defaults[key],
            get = function() return unpack(P.sv[key]) end,
            set = function(r, g, b, a) P.sv[key] = { r, g, b, a or 1 } Changed() end }
    end

    Head("Place and size")
    o[#o + 1] = { kind = "button", label = "Move the boxes", run = function() P.StartPlacing() end, button = "Move",
        tip = "Controller: left stick moves, d-pad nudges, L1 and R1 change the size. Mouse: drag the boxes." }
    o[#o + 1] = { kind = "check", label = "Show preview", default = false,
        tip = "Stays up with sample timers while you change things. Turn it off when you are done.",
        get = function() return P.preview end, set = function(v) P.SetPreview(v) end }
    Slide("size", "Group size %", 60, 200, 5, "Makes everything in the group panels bigger or smaller together.")
    Slide("soloSize", "Solo size %", 60, 200, 5, "Makes everything in your own box bigger or smaller together.")
    Check("locked", "Lock position", "Stops the panels being dragged with the mouse.")

    Head("Bars")
    Pick("motion", "How bars move", { "Shrink to the left", "Shrink to the right", "Shrink to the middle", "Fill up" },
        { "left", "right", "center", "fill" })
    Pick("effect", "Bar effect", { "Shine", "Flowing colours", "Pulse", "None" }, { "shine", "flow", "pulse", "none" })
    Slide("speed", "Effect speed %", 25, 300, 25)
    Check("smooth", "Smooth bars", "Bars glide every frame. Off updates them ten times a second and stops the effects.")
    Check("tip", "Bright tip", "A small light at the moving end of the bar.")
    Check("showBar", "Show bars")
    Check("showOutline", "Bar outline")
    Slide("barHeight", "Bar height", 5, 24, 1)

    Head("Colours")
    Pick("theme", "Colour theme", { "Purple", "Ocean", "Fire", "Forest", "Candy", "Gold", "Ice", "Mono" },
        { "purple", "ocean", "fire", "forest", "candy", "gold", "ice", "mono" }, "Sets all the colours at once. You can still change each one below.")
    o[#o].set = function(v) UseTheme(v) Changed() end
    Pick("colorMode", "Bar colours", { "One colour", "Each set its own", "Each player their own", "Green to red as it runs out", "Rainbow" },
        { "one", "set", "player", "time", "rainbow" })
    Color("cBar", "Group bars")
    Color("cSolo", "Solo bars")
    Color("cBar2", "Second colour", "Used by Flowing colours and by the blend below.")
    Check("blend", "Blend into the second colour")
    Color("cCool", "Bars on cooldown")
    local names, ids = {}, {}
    for _, id in ipairs(P.watchList) do
        local name = zo_strformat("<<1>>", GetItemSetName(id))
        if name ~= "" then names[#names + 1], ids[#ids + 1] = name, id end
    end
    editing = editing or ids[1]
    if editing then
        o[#o + 1] = { kind = "pick", label = "Set to colour", names = names, values = ids, default = ids[1],
            tip = "Pick a set here, then give it a colour below.",
            get = function() return editing end, set = function(v) editing = v end }
        o[#o + 1] = { kind = "color", label = "Colour for that set", default = P.defaults.cBar,
            tip = "Also switches Bar colours to Each set its own.",
            get = function() return unpack(P.SetColor({ id = editing })) end,
            set = function(r, g, b)
                P.sv.setColors[editing] = { r, g, b, 1 }
                P.sv.colorMode = "set"
                Changed()
            end }
    end
    Check("nameMatch", "Set names match their bars", "Only used with Each set its own.")
    Color("cSet", "Set names")
    Color("cName", "Player names")
    Color("cCount", "Numbers")
    Color("cTime", "Timers")
    Color("cLine", "Outline")
    Color("cCorner", "Pixel corners")
    Color("cTrack", "Empty part of the bar")
    Color("cBack", "Background")

    Head("Group sets")
    Slide("columns", "Panels side by side", 1, 6, 1)
    Slide("width", "Panel width", 160, 400, 10)
    Slide("maxLines", "Most people per set", 1, 12, 1)
    Slide("linger", "Hide a set after (seconds)", 10, 300, 10, "How long a set stays up once nobody in the group has its buff.")
    Pick("names", "Player names", { "@Account", "Character" }, { "account", "character" }, nil, true)
    Pick("idle", "When somebody does not have it", { "--", "READY", "Nothing" }, { "--", "READY", "" })

    Head("My own sets (solo)")
    Check("solo", "Show my own sets", "A small box for the sets you wear that only affect you.", true)
    Slide("soloColumns", "Solo panels side by side", 1, 6, 1)
    Slide("soloWidth", "Solo panel width", 140, 400, 10)
    Check("fullOnly", "Only sets with every piece on", "Turn off to also see sets you are missing pieces for.", true)

    Head("Panels")
    Slide("textSize", "Text size", 9, 26, 1)
    Slide("gap", "Space between panels", 0, 40, 2)
    Check("showIcon", "Show set icons")
    Check("showCorners", "Pixel corners")
    Check("showDivider", "Line under the set name")

    Head("When to show")
    Check("pve", "Show in PvE")
    Check("pvp", "Show in PvP")
    Check("combatOnly", "Only in combat")

    Head("Exact position")
    Slide("x", "Group left / right", 0, math.floor(GuiRoot:GetWidth()), 5)
    Slide("y", "Group up / down", 0, math.floor(GuiRoot:GetHeight()), 5)
    Slide("soloX", "Solo left / right", 0, math.floor(GuiRoot:GetWidth()), 5)
    Slide("soloY", "Solo up / down", 0, math.floor(GuiRoot:GetHeight()), 5)

    Head("Choose group sets (this character)")
    for _, id in ipairs(P.watchList) do
        local name = zo_strformat("<<1>>", GetItemSetName(id))
        if name ~= "" then
            o[#o + 1] = { kind = "pick", label = name, default = "auto",
                names = { "When someone has it", "Always", "Never" }, values = { "auto", "always", "never" },
                get = function() return P.WatchMode(id) end,
                set = function(v) P.char.watch[id] = v P.Rebuild() end }
        end
    end

    Head("Start again")
    o[#o + 1] = { kind = "button", label = "Reset look and position", run = function()
        for k, v in pairs(P.defaults) do P.sv[k] = Copy(v) end
        P.Rebuild()
    end }
    return o
end

local function ForPC(LAM, options)
    LAM:RegisterAddonPanel("PixelSetTrackerPanel", { type = "panel", name = "Pixel Set Tracker", author = "You", version = "1.2.1", registerForRefresh = true })
    local kinds = { header = "header", check = "checkbox", slider = "slider", pick = "dropdown", color = "colorpicker", button = "button" }
    local out = {}
    for i, e in ipairs(options) do
        local d = e.default
        if e.kind == "color" then d = { r = d[1], g = d[2], b = d[3], a = d[4] } end
        out[i] = { type = kinds[e.kind], name = e.label, tooltip = e.tip, default = d, min = e.min, max = e.max, step = e.step,
            choices = e.names, choicesValues = e.values, getFunc = e.get, setFunc = e.set, func = e.run }
    end
    LAM:RegisterOptionControls("PixelSetTrackerPanel", out)
end

local function ForConsole(LHAS, options)
    local panel = LHAS:AddAddon("Pixel Set Tracker", { allowDefaults = false, allowRefresh = true })
    if not panel then return end
    local kinds = { header = LHAS.ST_LABEL, check = LHAS.ST_CHECKBOX, slider = LHAS.ST_SLIDER, pick = LHAS.ST_DROPDOWN,
        color = LHAS.ST_COLOR, button = LHAS.ST_BUTTON }
    for _, e in ipairs(options) do
        local s = { type = kinds[e.kind], label = e.label, tooltip = e.tip, default = e.default, min = e.min, max = e.max, step = e.step,
            getFunction = e.get, setFunction = e.set, clickHandler = e.run, buttonText = e.run and (e.button or "Reset") or nil }
        if e.kind == "pick" then
            local byValue = {}
            s.items = {}
            for i, name in ipairs(e.names) do
                s.items[i] = { name = name, data = e.values[i] }
                byValue[e.values[i]] = name
            end
            s.default = byValue[e.default]
            s.getFunction = function() return byValue[e.get()] end
            s.setFunction = function(_, _, item) e.set(item.data) end
        end
        panel:AddSetting(s)
    end
end

function P.CreateSettings()
    if LibHarvensAddonSettings and not IsKeyboardUISupported() then
        ForConsole(LibHarvensAddonSettings, Options())
    elseif LibAddonMenu2 then
        ForPC(LibAddonMenu2, Options())
    end
end
