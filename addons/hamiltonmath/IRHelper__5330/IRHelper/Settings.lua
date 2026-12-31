-- The page under Settings > Addons. Needs the LibAddonMenu-2.0 library.
local IRH = IRHelper
local Settings = {}
IRH.Settings = Settings

function Settings.Init()
    local lam = LibAddonMenu2
    if not lam then return end -- every setting is also a /irh command
    local sv = IRH.sv

    local function Slider(name, min, max, step, get, set)
        return { type = "slider", name = name, min = min, max = max, step = step,
            getFunc = get, setFunc = set }
    end

    lam:RegisterAddonPanel("IRHelperSettings", {
        type = "panel", name = "IR Helper", author = "@hamiltonmaths", version = "0.45.1",
    })
    local function Shows(name, key)
        return { type = "checkbox", name = name,
            getFunc = function() return sv.show[key] end,
            setFunc = function(v) sv.show[key] = v end }
    end

    local choices, values = {}, {}
    for seconds = 3, 20 do
        choices[#choices + 1] = seconds .. " seconds"
        values[#values + 1] = seconds
    end
    choices[#choices + 1] = "20+ seconds (show all)"
    values[#values + 1] = 0

    local controls = {
        { type = "header", name = "Show information about" },
        { type = "checkbox", name = "Show the Timers",
          getFunc = function() return sv.timers ~= false end,
          setFunc = function(v) IRH.UI.SetTimers(v) end },
        { type = "checkbox", name = "Show Group Damage and Olms Health",
          getFunc = function() return sv.damage ~= false end,
          setFunc = function(v) sv.damage = v end },
        Shows("Olms", "olms"),
        Shows("Protectors", "protectors"),
        Shows("Llothis", "llothis"),
        { type = "checkbox", name = "CONE marker over the teammate being coned",
          tooltip = "Idea from ExoY's Support Icon Extention (@ExoYr94, PC/EU)",
          getFunc = function() return sv.coneMarker ~= false end,
          setFunc = function(v) sv.coneMarker = v end },
        Shows("Felms Jumps", "felmsJumps"),
        Shows("Felms", "felms"),
        Shows("Trial by Fire", "fire"),
        { type = "dropdown", name = "Show only the next", scrollable = true,
          choices = choices, choicesValues = values,
          getFunc = function() return sv.lookahead end,
          setFunc = function(v) sv.lookahead = v end },
        { type = "header", name = "Panel and sounds" },
        { type = "checkbox", name = "Split alerts and timers",
          getFunc = function() return sv.split == true end,
          setFunc = function(v) IRH.UI.SetSplit(v) end },
        { type = "checkbox", name = "Unlock panel (drag it with the mouse)",
          getFunc = function() return IRH.UI.unlocked == true end,
          setFunc = function(v) IRH.UI.SetUnlocked(v) end },
        { type = "button", name = "Preview (30s)", func = function() IRH.Test() end },
        Slider("Position: left to right", 0, math.floor(GuiRoot:GetWidth()), 5,
            function() return math.floor(sv.x) end,
            function(v) sv.x = v IRH.UI.Place() end),
        Slider("Position: top to bottom", 0, math.floor(GuiRoot:GetHeight()), 5,
            function() return math.floor(sv.y) end,
            function(v) sv.y = v IRH.UI.Place() end),
        Slider("Split timers: left to right", 0, math.floor(GuiRoot:GetWidth()), 5,
            function() return math.floor((IRH.UI.TimersPosition())) end,
            function(v) sv.ty = select(2, IRH.UI.TimersPosition()) sv.tx = v IRH.UI.Place() end),
        Slider("Split timers: top to bottom", 0, math.floor(GuiRoot:GetHeight()), 5,
            function() return math.floor((select(2, IRH.UI.TimersPosition()))) end,
            function(v) sv.tx = IRH.UI.TimersPosition() sv.ty = v IRH.UI.Place() end),
        { type = "button", name = "Reset position", func = function()
            sv.tx, sv.ty = nil, nil
            sv.x, sv.y = IRH.defaults.x, IRH.defaults.y
            IRH.UI.Place()
        end },
        Slider("Background opacity (percent)", 0, 100, 5,
            function() return sv.opacity end,
            function(v) IRH.UI.SetOpacity(v) end),
        Slider("Size (percent)", 50, 200, 5,
            function() return math.floor(sv.scale * 100 + .5) end,
            function(v) IRH.UI.SetScale(v / 100) end),
        { type = "checkbox", name = "One ding 5 seconds before Llothis channels",
          getFunc = function() return sv.ding end,
          setFunc = function(v) sv.ding = v end },
        Slider("Llothis marker (0 = off)", 0, 8, 1,
            function() return sv.marker end,
            function(v) sv.marker = v end),
    }
    lam:RegisterOptionControls("IRHelperSettings", controls)
end
