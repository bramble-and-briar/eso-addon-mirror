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

		-- BombTimer-style timer window
		local BT = FMAP.BT
		local bt = sv.bt
		local function section(text)
			if LHAS.ST_SECTION then panel:AddSetting({ type = LHAS.ST_SECTION, label = text }) end
		end
		local function btslider(label, key, min, max, step, fmt, apply)
			panel:AddSetting({
				type = LHAS.ST_SLIDER, label = label, min = min, max = max, step = step, format = fmt,
				default = FMAP.BT_DEFAULTS[key],
				getFunction = function() return bt[key] end,
				setFunction = function(v) bt[key] = v; if apply ~= false then BT.ApplyLayout() end end,
			})
		end
		local function btcheck(label, key, fn)
			panel:AddSetting({
				type = LHAS.ST_CHECKBOX, label = label, default = FMAP.BT_DEFAULTS[key],
				getFunction = function() return bt[key] end,
				setFunction = function(v) bt[key] = v; if fn then fn(v) end end,
			})
		end
		section("Timer window")
		btcheck("Enable timer module", "enabled", function(v) BT.SetEnabled(v) end)
		local items = {}
		for i, n in ipairs(BT.Names()) do items[i] = { name = n, data = n } end
		panel:AddSetting({
			type = LHAS.ST_DROPDOWN, label = "Timer", items = items,
			getFunction = function() return bt.timerType end,
			setFunction = function(_, name) BT.Select(name) end,
		})
		panel:AddSetting({
			type = LHAS.ST_CHECKBOX, label = "Lock (off = show window so you can place it)", default = true,
			getFunction = function() return BT.IsLocked() end,
			setFunction = function(v) BT.SetLocked(v) end,
		})
		btcheck("Countdown numbers", "countdown")
		btcheck("Combine timer sequence", "combine")
		local styles = {}
		for i, n in ipairs(BT.FONT_STYLES) do styles[i] = { name = n, data = n } end
		panel:AddSetting({
			type = LHAS.ST_DROPDOWN, label = "Countdown font style", items = styles,
			getFunction = function() return bt.fontStyle end,
			setFunction = function(_, name) bt.fontStyle = name; BT.ApplyLayout() end,
		})
		btslider("Timer width", "width", 4, 800, 1, "%d")
		btslider("Timer height", "height", 1, 200, 1, "%d")
		btslider("Timer scale", "scale", 0.5, 4, 0.1, "%.1f")
		btslider("Timer position X", "offsetX", -1500, 1500, 5, "%d")
		btslider("Timer position Y", "offsetY", -1000, 1000, 5, "%d")
		btslider("Group trigger sensitivity (ms)", "sensitivity", 10, 2000, 10, "%d", false)
		btslider("Hue rotation between stages", "hueRotation", -359, 359, 1, "%d")
		for _, c in ipairs({ { "Foreground", "fg" }, { "Background", "bg" }, { "Flash", "flash" }, { "Font", "font" } }) do
			for _, ch in ipairs({ { "red", "R" }, { "green", "G" }, { "blue", "B" } }) do
				btslider(c[1] .. " " .. ch[1], c[2] .. ch[2], 0, 1, 0.05, "%.2f")
			end
		end
		panel:AddSetting({
			type = LHAS.ST_BUTTON, label = "Add missing default timers", buttonText = "Load",
			clickHandler = function() d("[Fish Map] presets added: " .. BT.LoadPresets()); pcall(BT.NotifyChanged) end,
		})
		panel:AddSetting({
			type = LHAS.ST_BUTTON, label = "Test timer", buttonText = "Test",
			clickHandler = function() BT.Restart(0) end,
		})
		-- Create / edit timers
		section("Edit timers")
		local ED = BT.editor
		local function say(ok, msg)
			d("[Fish Map] " .. msg)
			pcall(function() ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, msg) end)
		end
		local function refresh()
			pcall(function() panel.selected = false; panel:Select() end)
		end
		local pick = {}
		for i, n in ipairs(BT.Names()) do pick[i] = { name = n, data = n } end
		BT.OnListChanged(function()
			for i = #items, 1, -1 do items[i] = nil end
			for i = #pick, 1, -1 do pick[i] = nil end
			for i, n in ipairs(BT.Names()) do items[i] = { name = n, data = n }; pick[i] = { name = n, data = n } end
		end)
		panel:AddSetting({
			type = LHAS.ST_DROPDOWN, label = "Timer to edit", items = pick,
			getFunction = function() return ED.old end,
			setFunction = function(_, name) BT.LoadEditor(name) end,  -- no menu rebuild here: scrolling the list calls this for every entry
		})
		panel:AddSetting({
			type = LHAS.ST_BUTTON, label = "Show the picked timer in the fields below", buttonText = "Load",
			clickHandler = function() refresh() end,
		})
		if LHAS.ST_EDIT then
			local function edit(label, key, maxChars)
				panel:AddSetting({
					type = LHAS.ST_EDIT, label = label, maxChars = maxChars,
					getFunction = function() return ED[key] end,
					setFunction = function(v) ED[key] = v end,
				})
			end
			edit("Name", "name", 60)
			edit("Ability ID", "ability", 12)
			edit("Durations in ms (comma separated)", "durations", 80)
		else
			d("[Fish Map] no text fields in this LibHarvensAddonSettings; use /fishmap bt add")
		end
		panel:AddSetting({
			type = LHAS.ST_CHECKBOX, label = "Trigger: group casts (off = solo, my own casts)", default = false,
			getFunction = function() return ED.group end,
			setFunction = function(v) ED.group = v end,
		})
		panel:AddSetting({
			type = LHAS.ST_BUTTON, label = "Save as a new timer", buttonText = "Add",
			clickHandler = function() say(BT.EditorCreate()); refresh() end,
		})
		panel:AddSetting({
			type = LHAS.ST_BUTTON, label = "Save changes to the timer being edited", buttonText = "Save",
			clickHandler = function() say(BT.EditorSave()); refresh() end,
		})
		panel:AddSetting({
			type = LHAS.ST_BUTTON, label = "Delete the timer being edited", buttonText = "Delete",
			clickHandler = function() say(BT.EditorDelete()); refresh() end,
		})
		-- Compass
		local CP = FMAP.Compass
		local cp = sv.compass
		local function cpcheck(label, key, fn)
			panel:AddSetting({
				type = LHAS.ST_CHECKBOX, label = label, default = FMAP.COMPASS_DEFAULTS[key],
				getFunction = function() return cp[key] end,
				setFunction = function(v) cp[key] = v; if fn then fn(v) end; CP.ApplyLayout() end,
			})
		end
		local function cpslider(label, key, min, max, step, fmt)
			panel:AddSetting({
				type = LHAS.ST_SLIDER, label = label, min = min, max = max, step = step, format = fmt,
				default = FMAP.COMPASS_DEFAULTS[key],
				getFunction = function() return cp[key] end,
				setFunction = function(v) cp[key] = v; CP.ApplyLayout() end,
			})
		end
		section("Compass")
		cpcheck("Enable compass", "enabled")
		local cstyles = {}
		for i, n in ipairs(CP.STYLES) do cstyles[i] = { name = n, data = n } end
		panel:AddSetting({
			type = LHAS.ST_DROPDOWN, label = "Compass style", items = cstyles,
			getFunction = function() return cp.style end,
			setFunction = function(_, name) cp.style = name; CP.ApplyLayout() end,
		})
		cpcheck("Show degrees", "showDegrees")
		cpcheck("Ring: tilt letters outward", "rotateLetters")
		cpcheck("Ring: also show NE / SE / SW / NW", "showInter")
		cpcheck("Ring: show center cross", "showCross")
		cpcheck("Strip: show small tick marks", "showTicks")
		cpcheck("Flip direction (use if E and W are swapped)", "flip")
		local cfonts = {}
		for i, n in ipairs(CP.FONTS) do cfonts[i] = { name = n, data = n } end
		panel:AddSetting({
			type = LHAS.ST_DROPDOWN, label = "Compass font", items = cfonts,
			getFunction = function() return cp.font end,
			setFunction = function(_, name) cp.font = name; CP.ApplyLayout() end,
		})
		cpslider("Compass text size", "fontSize", 0.5, 3, 0.1, "%.1f")
		cpslider("Ring: radius", "radius", 30, 400, 5, "%d")
		cpslider("Strip: width", "width", 100, 1600, 10, "%d")
		cpslider("Strip: height", "height", 16, 120, 2, "%d")
		cpslider("Strip: visible arc (degrees)", "arc", 60, 360, 10, "%d")
		cpslider("Compass scale", "scale", 0.5, 4, 0.1, "%.1f")
		cpslider("Compass position X", "offsetX", -1500, 1500, 5, "%d")
		cpslider("Compass position Y", "offsetY", -1000, 1000, 5, "%d")
		cpslider("Strip background opacity", "bgAlpha", 0, 1, 0.05, "%.2f")
		for _, c in ipairs({ { "Text", "text" }, { "Strip center marker", "mark" }, { "Ring center cross", "cross" }, { "Strip background", "bg" } }) do
			for _, ch in ipairs({ { "red", "R" }, { "green", "G" }, { "blue", "B" } }) do
				cpslider("Compass " .. string.lower(c[1]) .. " " .. ch[1], c[2] .. ch[2], 0, 1, 0.05, "%.2f")
			end
		end
		section("Bars")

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
