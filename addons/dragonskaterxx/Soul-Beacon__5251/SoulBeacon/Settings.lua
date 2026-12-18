local SB = SoulBeacon

-- the panel under Settings > Addons. Without LibAddonMenu there is none, and /soul still works
function SB.InitSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end
    LAM:RegisterAddonPanel("SoulBeaconOptions", {
        type = "panel", name = "Soul Beacon", displayName = "|c33F2FFSoul Beacon|r", author = "Soul Beacon",
        version = SB.version, registerForRefresh = true, registerForDefaults = true,
    })
    local sv, D = SB.sv, SB.DEFAULTS
    local function Check(name, key, tooltip, after)
        return { type = "checkbox", name = name, tooltip = tooltip, default = D[key],
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; if after then after() end end }
    end
    local function Percent(name, key, least, most)
        return { type = "slider", name = name, min = least, max = most, step = 5, default = D[key] * 100,
            getFunc = function() return math.floor(sv[key] * 100 + 0.5) end,
            setFunc = function(v) sv[key] = v / 100 end }
    end
    local function Color(name, key, tooltip)
        return { type = "colorpicker", name = name, tooltip = tooltip,
            default = { r = D[key][1], g = D[key][2], b = D[key][3] },
            getFunc = function() return unpack(sv[key]) end,
            setFunc = function(r, g, b) sv[key] = { r, g, b } end }
    end
    LAM:RegisterOptionControls("SoulBeaconOptions", {
        { type = "description", text = "Works by itself while you wear at least 3 pieces of Sul-Xan's Torment. Type |cFFFFFF/soul test|r to see it." },
        Check("Enabled", "enabled", nil, SB.Refresh),
        { type = "header", name = "What to show" },
        { type = "dropdown", name = "Look", tooltip = "Minimal: just a thin line and a thin circle. Hologram: a big glowing beacon. The settings below are for both. Also: /soul look",
            choices = { "Minimal", "Hologram" }, choicesValues = { "minimal", "hologram" }, default = D.style,
            getFunc = function() return sv.style end, setFunc = function(v) sv.style = v end },
        Check("Circle on the ground", "ring", "The soul should be inside. It gets wider if the place is less sure."),
        Check("Beacon", "beam", "The line or the pillar of light."),
        Check("Big arrow over the beacon", "pointer", "Also: /soul arrow"),
        Check("Arrow when it is off screen", "arrow", "Around the crosshair, pointing the way."),
        Percent("Size of the beacon", "beacon", 50, 200),
        Percent("Size of the circle", "circle", 50, 200),
        Percent("Size of the arrows", "scale", 50, 200),
        Percent("Brightness", "bright", 20, 100),
        Color("Color: place known", "sure", "Your crosshair was on that enemy, or you looked at its corpse."),
        Color("Color: place guessed", "guess", "Your crosshair was never on that enemy. Look at the corpses: the beacon moves when it finds the right one."),
        Check("Click when you pick it up", "pickupSound", "A short sound."),
    })
end
