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
        type = "panel", name = "Road Route", author = "Road Route", version = "0.3.1",
        slashCommand = "/roadroutesettings", registerForDefaults = true,
    })
    LAM:RegisterOptionControls("RoadRoute_Settings", {
        { type = "description", text = "Follow the solid line along mapped roads and paths. Dots show estimated connections across open ground. The route tries to avoid water and mountains." },
        Toggle("enabled", "Show the route"),
        Toggle("marker", "To my map marker", "While a marker is set, it comes before the quest."),
        Color("markerColor", "Color to my map marker"),
        Toggle("quest", "To my tracked quest"),
        Color("questColor", "Color to my tracked quest"),
        Toggle("minimap", "Also on the minimap", "For minimap addons that use the game's own map, like Votan's Minimap."),
        {
            type = "slider", name = "Line width (%)", min = 50, max = 200, step = 10, default = defaults.width,
            getFunc = function() return sv.width end,
            setFunc = function(value) sv.width = value RR.Refresh() end,
        },
    })
end
