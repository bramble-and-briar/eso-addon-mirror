-- One list of options, shown through LibAddonMenu (PC keyboard) or LibHarvensAddonSettings (console, gamepad).
local PS = PixelSkills

local function Options()
    local sv, cv = PS.sv, PS.cv
    local list = {}
    local function add(o) list[#list + 1] = o end
    local function toggle(name, tip, key)
        add({ kind = "check", name = name, tip = tip, get = function() return sv[key] end,
            set = function(v) sv[key] = v PS.Refresh() end })
    end
    local function slider(name, tip, key, lo, hi, step)
        add({ kind = "slider", name = name, tip = tip, lo = lo, hi = hi, step = step,
            get = function() return sv[key] end, set = function(v) sv[key] = v PS.Refresh() end })
    end
    local function choice(name, tip, key, items)
        add({ kind = "choice", name = name, tip = tip, items = items,
            get = function() return sv[key] end, set = function(v) sv[key] = v PS.Refresh() end })
    end
    local function color(name, tip, key)
        add({ kind = "color", name = name, tip = tip,
            get = function() local c = sv[key] return c[1], c[2], c[3] end,
            set = function(r, g, b) sv[key] = { r, g, b } PS.Refresh() end })
    end

    add({ kind = "section", name = "Skill bars" })
    add({ kind = "check", name = "Preview while in this menu", tip = "Shows your bar on top of the menu so you can see changes. Turns itself off when you reload.",
        get = PS.IsSetup, set = PS.SetSetup })
    choice("Show skill bars", "Both bars, only the one you are on, always one of them, or none.", "mode", {
        { "Both bars", "both" }, { "One bar (the one you are on)", "one" }, { "Front bar only", "front" },
        { "Back bar only", "back" }, { "Hide pixel bars", "hide" } })
    toggle("Hide the game's skill bar", "Turn off to bring ESO's own bar back.", "hideGameBar")
    toggle("Only show in combat", "Hides the pixel bars when you are not fighting.", "combatOnly")
    toggle("Show quickslot", "Your potion or other quickslot, with its cooldown.", "quickslot")
    toggle("Show companion ultimate", "Only appears while a companion is out.", "companion")

    add({ kind = "section", name = "Size and position" })
    slider("Size %", nil, "size", 50, 200, 5)
    slider("Gap between skills", "0 keeps them joined together.", "gap", 0, 20, 1)
    slider("Left and right", "0 is the middle of the screen.", "x", -1000, 1000, 5)
    slider("Up and down", "0 is the bottom of the screen.", "y", -1100, 0, 5)
    toggle("Unlock to drag with the mouse", nil, "unlocked")

    add({ kind = "section", name = "Look" })
    color("Frame colour", "Used by every skill that does not have its own colour.", "frame")
    toggle("Bounce when a skill is used", nil, "bounce")
    toggle("Show button names", "Shows the button for each skill under the bar.", "keys")

    add({ kind = "section", name = "Timers" })
    toggle("Show timers", nil, "timers")
    add({ kind = "button", name = "Test timers", text = "Test", tip = "Runs a 10 second timer on every skill. Turn on the preview at the top of this menu to watch it.", set = PS.TestTimers })
    choice("Timer style", "How each skill shows its time running out.", "timerStyle", {
        { "Line moving down the skill", "line" }, { "Bar along the top", "top" }, { "Pixel shade", "shade" }, { "Numbers only", "none" } })
    toggle("Show seconds", "Turn off to use just the line or bar.", "numbers")
    color("Line colour", nil, "lineColor")
    slider("Warning colour at (seconds)", nil, "warnAt", 0, 10, 1)
    color("Number colour", nil, "timerColor")
    color("Warning colour", nil, "warnColor")

    add({ kind = "section", name = "Toggled skills" })
    choice("Toggled skills show", "Toggled skills have no end time. Automatic repeats a countdown for the banner and counts up for others.", "toggleStyle", {
        { "Automatic", "auto" }, { "Seconds since turned on", "up" }, { "Coloured frame only", "light" } })
    slider("Banner repeats every (seconds)", "How often your banner's effect comes back. Some scripts are slower than 5.", "bannerEvery", 2, 20, 1)
    color("Frame colour while on", nil, "onColor")

    add({ kind = "section", name = "Ultimate" })
    choice("Ultimate number", "Points is your real ultimate, up to 500. Percent and 0 to 100 show how close you are to being able to use it.", "ultText", {
        { "Points (0 to 500)", "points" }, { "Percent (100%)", "percent" }, { "0 to 100, no % sign", "hundred" }, { "No number", "none" } })
    toggle("Keep the number when ready", "Turn off to see only the icon and rainbow once your ultimate is ready.", "ultWhenReady")
    toggle("Rainbow lines when ready", nil, "rainbow")
    slider("Rainbow speed", nil, "rainbowSpeed", 1, 10, 1)
    slider("Rainbow glow", nil, "rainbowGlow", 0, 10, 1)

    local icons = {}
    for i, name in ipairs(PS.ICONS) do icons[i] = { name, i } end
    for _, bar in ipairs({ { "front", "Front bar" }, { "back", "Back bar" } }) do
        for i = 1, 6 do
            local o = cv.slots[bar[1] .. i]
            local label = bar[2] .. (i == 6 and " ultimate" or " skill " .. i)
            local function set(key) return function(v) o[key] = v PS.Refresh() end end
            add({ kind = "section", name = label, sub = true })
            add({ kind = "check", name = "Show", tip = label .. ". Saved for this character.", get = function() return o.show end, set = set("show") })
            add({ kind = "choice", name = "Icon", tip = label .. ": the game's icon or a pixel one.", items = icons,
                get = function() return o.icon end, set = set("icon") })
            add({ kind = "check", name = "Use its own frame colour", tip = label, get = function() return o.own end, set = set("own") })
            add({ kind = "color", name = "Its frame colour", tip = "Picking a colour also turns on its own frame colour.",
                get = function() if o.own then return o.r, o.g, o.b end return unpack(sv.frame) end,
                set = function(r, g, b) o.own, o.r, o.g, o.b = true, r, g, b PS.Refresh() end })
            if i < 6 then
                add({ kind = "check", name = "Show timer", tip = label, get = function() return o.timer end, set = set("timer") })
            end
        end
    end

    add({ kind = "section", name = "Reset" })
    add({ kind = "button", name = "Reset all skills", tip = "Puts icons, colours and timers for each skill back to normal on this character.", set = PS.ResetSlots })
    add({ kind = "button", name = "Reset everything", tip = "Puts every Pixel Skills setting back to normal.", set = PS.ResetAll })
    return list
end

local function ForLAM(LAM, list)
    LAM:RegisterAddonPanel("PixelSkillsPanel", { type = "panel", name = "Pixel Skills", version = "1.5.0", registerForRefresh = true })
    local out, into = {}, nil
    into = out
    for _, o in ipairs(list) do
        if o.kind == "section" then
            if o.sub then
                into = {}
                out[#out + 1] = { type = "submenu", name = o.name, controls = into }
            else
                into = out
                out[#out + 1] = { type = "header", name = o.name }
            end
        else
            local e = { name = o.name, tooltip = o.tip, getFunc = o.get, setFunc = o.set }
            if o.kind == "check" then e.type = "checkbox"
            elseif o.kind == "slider" then e.type, e.min, e.max, e.step = "slider", o.lo, o.hi, o.step
            elseif o.kind == "color" then e.type = "colorpicker"
            elseif o.kind == "button" then e.type, e.func, e.setFunc = "button", o.set, nil
            elseif o.kind == "choice" then
                e.type, e.choices, e.choicesValues = "dropdown", {}, {}
                for i, item in ipairs(o.items) do e.choices[i], e.choicesValues[i] = item[1], item[2] end
            end
            into[#into + 1] = e
        end
    end
    LAM:RegisterOptionControls("PixelSkillsPanel", out)
end

local function ForLHAS(L, list)
    local panel = L:AddAddon("Pixel Skills", { allowDefaults = false, allowRefresh = true })
    if not panel then return end
    for _, o in ipairs(list) do
        local e = { label = o.name, tooltip = o.tip, getFunction = o.get, setFunction = o.set }
        if o.kind == "section" then e.type = L.ST_SECTION
        elseif o.kind == "check" then e.type = L.ST_CHECKBOX
        elseif o.kind == "slider" then e.type, e.min, e.max, e.step, e.format, e.unit = L.ST_SLIDER, o.lo, o.hi, o.step, "%d", ""
        elseif o.kind == "color" then
            e.type = L.ST_COLOR
            e.getFunction = function() local r, g, b = o.get() return r, g, b, 1 end
        elseif o.kind == "button" then e.type, e.buttonText, e.clickHandler, e.setFunction = L.ST_BUTTON, o.text or "Reset", function() o.set() end, nil
        elseif o.kind == "choice" then
            e.type, e.items = L.ST_DROPDOWN, {}
            for i, item in ipairs(o.items) do e.items[i] = { name = item[1], data = item[2] } end
            e.getFunction = function()
                local v = o.get()
                for _, item in ipairs(o.items) do if item[2] == v then return item[1] end end
            end
            e.setFunction = function(_, _, item) o.set(item.data) end
        end
        panel:AddSetting(e)
    end
end

function PS.CreateSettings()
    if LibAddonMenu2 and IsKeyboardUISupported() then
        ForLAM(LibAddonMenu2, Options())
    elseif LibHarvensAddonSettings then
        ForLHAS(LibHarvensAddonSettings, Options())
    end
end
