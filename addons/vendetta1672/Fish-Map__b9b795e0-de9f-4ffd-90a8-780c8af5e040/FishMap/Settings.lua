-- Fish Map: settings menu.
-- Uses LibHarvensAddonSettings (the console settings library) when it is installed.
-- STATUS: written from memory of that library's interface and NOT yet run in game. Everything is wrapped
-- in pcall so a wrong call cannot stop the addon from loading.

local FMAP = FMAP

local registered = false

function FMAP.RegisterSettings()
	if registered then return end
	if LibHarvensAddonSettings == nil then
		FMAP.Dbg("LibHarvensAddonSettings not found; use /fishmap commands")
		return
	end
	registered = true
	local ok, err = pcall(function()
		local LHAS = LibHarvensAddonSettings
		local sv = FMAP.sv
		local D = FMAP.DEFAULTS
		local panel = LHAS:AddAddon("Fish Map")

		local function slider(label, key, min, max, step, fmt)
			panel:AddSetting({
				type = LHAS.ST_SLIDER,
				label = label,
				min = min, max = max, step = step,
				format = fmt,
				default = D[key],
				getFunction = function() return sv[key] end,
				setFunction = function(v) sv[key] = v; FMAP.ApplyLayout() end,
			})
		end

		slider("Scale", "scale", 0.5, 4, 0.1, "%.1f")
		slider("Position X", "x", 0, 3000, 10, "%d")
		slider("Position Y", "y", 0, 2000, 10, "%d")
		slider("Bar width", "rowW", 150, 600, 10, "%d")
		slider("Bar height", "rowH", 14, 40, 1, "%d")
		slider("Seconds shown on a full bar", "axis", 5, 12, 0.5, "%.1f")
		slider("Maximum bars", "maxRows", 4, 24, 1, "%d")
		slider("Text size", "textScale", 0.8, 2.5, 0.05, "%.2f")
		slider("Background opacity", "bgAlpha", 0.2, 1.0, 0.05, "%.2f")

		panel:AddSetting({
			type = LHAS.ST_CHECKBOX,
			label = "Show ability tags",
			default = D.showTags,
			getFunction = function() return sv.showTags end,
			setFunction = function(v) sv.showTags = v; FMAP.ApplyLayout() end,
		})

		for _, g in ipairs(FMAP.GROUP_ORDER) do
			panel:AddSetting({
				type = LHAS.ST_CHECKBOX,
				label = "Track " .. FMAP.GROUPS[g].label,
				default = true,
				getFunction = function() return sv.enabled[g] end,
				setFunction = function(v) sv.enabled[g] = v end,
			})
		end

		local function bslider(label, key, min, max, step, fmt)
			panel:AddSetting({
				type = LHAS.ST_SLIDER, label = label, min = min, max = max, step = step, format = fmt,
				default = D[key],
				getFunction = function() return sv[key] end,
				setFunction = function(v) sv[key] = v; FMAP.ApplyBuffLayout() end,
			})
		end
		panel:AddSetting({
			type = LHAS.ST_CHECKBOX,
			label = "Show group buff window",
			default = D.buffWindow,
			getFunction = function() return sv.buffWindow end,
			setFunction = function(v) sv.buffWindow = v end,
		})
		bslider("Buff window scale", "buffScale", 0.5, 4, 0.1, "%.1f")
		bslider("Buff window X", "buffX", 0, 3000, 10, "%d")
		bslider("Buff window Y", "buffY", 0, 2000, 10, "%d")
		for _, k in ipairs(FMAP.BUFF_ORDER) do
			panel:AddSetting({
				type = LHAS.ST_CHECKBOX,
				label = "Track " .. FMAP.BUFFS[k].label,
				default = true,
				getFunction = function() return sv.buffEnabled[k] end,
				setFunction = function(v) sv.buffEnabled[k] = v; FMAP.ApplyBuffLayout() end,
			})
		end
		panel:AddSetting({
			type = LHAS.ST_BUTTON,
			label = "Show test buff window",
			buttonText = "Test",
			clickHandler = function() FMAP.StartBuffTest() end,
		})

		panel:AddSetting({
			type = LHAS.ST_BUTTON,
			label = "Show test bars",
			buttonText = "Test",
			clickHandler = function() FMAP.StartTest() end,
		})
	end)
	if not ok then
		d("[FMAP] settings menu could not be created: " .. tostring(err))
	end
end
