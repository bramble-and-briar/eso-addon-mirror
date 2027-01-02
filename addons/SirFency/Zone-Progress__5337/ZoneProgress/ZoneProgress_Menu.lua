local ZP = ZoneProgress
local LAM = LibAddonMenu2

local defaults = {}
for k, c in pairs(ZP.colors) do defaults[k] = { c[1], c[2], c[3], c[4] } end

local function Refresh()
    if ZO_WorldMap and not ZO_WorldMap:IsHidden() then ZP.RefreshOverlay() end
end

local function SetFontSize(n)
    ZP.fontSize = n
    ZP.sv.fontSize = n
    ZP.labelFont = string.format("$(BOLD_FONT)|%d|soft-shadow-thick", n)
end

function ZP.InitSettings()
    local sv = ZP.sv
    sv.colors = sv.colors or {}
    for k, c in pairs(sv.colors) do
        if ZP.colors[k] then ZP.colors[k] = c end
    end
    ZP.tintAlpha = sv.tintAlpha or ZP.tintAlpha
    ZP.showLabels = sv.showLabels ~= false
    SetFontSize(sv.fontSize or 18)

	local panel = LAM:RegisterAddonPanel("ZoneProgressPanel", {
    type = "panel", name = "Zone Progress", displayName = "Zone Progress",
    author = "Erick Fenstermaker", version = "1.0.0", registerForRefresh = true,
    slashCommand = "/zoneprogress",
	})

	local options = {
		{ type = "description", title = "About",
		  text = "Colors each zone on the Tamriel map by Zone Guide completion, with percentage labels, a color key, and a highlight for the zone closest to done. English client only.  Type /zoneprogress in the chat window to open these settings." },
		{ type = "header", name = "Display" },
        { type = "checkbox", name = "Show labels",
          getFunc = function() return ZP.showLabels end,
          setFunc = function(v) ZP.showLabels = v; sv.showLabels = v; Refresh() end },
        { type = "checkbox", name = "Show color key",
          getFunc = function() return not sv.hideKey end,
          setFunc = function(v) sv.hideKey = not v; Refresh() end },
        { type = "checkbox", name = "Hide labels on 100% zones", default = false,
          getFunc = function() return sv.hideCompleteLabels == true end,
          setFunc = function(v) sv.hideCompleteLabels = v; Refresh() end },
        { type = "checkbox", name = "Hide tint on 100% zones", default = false,
          getFunc = function() return sv.hideCompleteTint == true end,
          setFunc = function(v) sv.hideCompleteTint = v; Refresh() end },
        { type = "slider", name = "Tint opacity (%)", min = 0, max = 100, step = 5, default = 35,
          getFunc = function() return math.floor(ZP.tintAlpha * 100 + 0.5) end,
          setFunc = function(v) ZP.tintAlpha = v / 100; sv.tintAlpha = ZP.tintAlpha; Refresh() end },
        { type = "slider", name = "Label size", min = 12, max = 32, step = 1, default = 18,
          getFunc = function() return ZP.fontSize end,
          setFunc = function(v) SetFontSize(v); Refresh() end },
		{ type = "button", name = "Reset sliders to default",
			func = function()
			ZP.tintAlpha = 0.35
			sv.tintAlpha = 0.35
			SetFontSize(18)
			Refresh()
			CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel)
		end },  

        { type = "header", name = "Move labels" },
        { type = "checkbox", name = "Edit mode (drag labels on the map)",
          getFunc = function() return ZP.editMode end,
          setFunc = function(v) ZP.editMode = v; Refresh() end },
        { type = "button", name = "Reset label positions", warning = "Clears all moved labels.",
          func = function() ZP.sv.pos = {}; Refresh() end },

        { type = "header", name = "Colors" },
    }

    local entries = {
        { "veryLow", "0-25%" }, { "low", "26-50%" }, { "medium", "51-75%" },
        { "high", "76-99%" }, { "complete", "100%" }, { "best", "Next best zone" },
    }
    for _, e in ipairs(entries) do
        local key = e[1]
        options[#options + 1] = {
            type = "colorpicker", name = e[2],
            getFunc = function() local c = ZP.colors[key]; return c[1], c[2], c[3], 1 end,
            setFunc = function(r, g, b)
                ZP.colors[key] = { r, g, b, 1 }
                sv.colors[key] = ZP.colors[key]
                Refresh()
            end,
            default = { r = defaults[key][1], g = defaults[key][2], b = defaults[key][3] },
        }
    end

    options[#options + 1] = {
        type = "button", name = "Reset colors to default",
        func = function()
            for k, c in pairs(defaults) do ZP.colors[k] = { c[1], c[2], c[3], c[4] } end
            sv.colors = {}
            Refresh()
            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel)
        end,
    }

    LAM:RegisterOptionControls("ZoneProgressPanel", options)

    WORLD_MAP_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            ZP.dirty = true
            ZP.RefreshOverlay()
        end
    end)
end