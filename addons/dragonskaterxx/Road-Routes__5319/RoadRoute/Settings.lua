-- Settings page, only when LibAddonMenu is installed
local RR = RoadRoute

function RR.CreateSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local sv, defaults = RR.sv, RR.defaults

    local function Toggle(key, name, tooltip)
        return {
            type = "checkbox", name = name, tooltip = tooltip, default = defaults[key],
            getFunc = function() return sv[key] end,
            setFunc = function(value) sv[key] = value RR.Refresh() end,
        }
    end
    local function Color(key, name)
        local c = defaults[key]
        return {
            type = "colorpicker", name = name, default = { r = c[1], g = c[2], b = c[3] },
            getFunc = function() return sv[key][1], sv[key][2], sv[key][3] end,
            setFunc = function(r, g, b) sv[key] = { r, g, b } RR.Refresh() end,
        }
    end

    LAM:RegisterAddonPanel("RoadRoute_Settings", {
        type = "panel", name = "Road Route", author = "Road Route", version = "0.4.13",
        slashCommand = "/roadroutesettings", registerForDefaults = true,
    })
    LAM:RegisterOptionControls("RoadRoute_Settings", {
        { type = "description", text = "Follow the solid line along mapped roads and paths. Dots show estimated connections across open ground. The route tries to avoid water and mountains. With off-road shortcuts on, it may swim across rivers." },
        Toggle("enabled", "Show the route"),
        Toggle("marker", "To my map marker", "While a marker is set, it comes before the quest."),
        Color("markerColor", "Color to my map marker"),
        Toggle("quest", "To my tracked quest"),
        Color("questColor", "Color to my tracked quest"),
        Toggle("shortcuts", "Off-road shortcuts", "Leaves the road where cutting across open ground or a river saves a lot of travel, and joins it again afterwards. The dotted parts are the shortcuts. Off: stay on the roads."),
        Toggle("minimap", "Also on the minimap", "For minimap addons that use the game's own map, like Votan's Minimap."),
        {
            type = "slider", name = "Line width (%)", min = 50, max = 200, step = 10, default = defaults.width,
            getFunc = function() return sv.width end,
            setFunc = function(value) sv.width = value RR.Refresh() end,
        },
    })
end
