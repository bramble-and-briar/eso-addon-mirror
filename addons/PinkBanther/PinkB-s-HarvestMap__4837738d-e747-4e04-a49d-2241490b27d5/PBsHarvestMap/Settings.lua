local A, S = PBS_HARVESTMAP, PBS_HARVESTMAP_STRINGS

function A:InitSettings()
	local L = LibHarvensAddonSettings
	if not L then
		return
	end
	local panel = L:AddAddon(self.title)
	if not panel then
		return
	end
	self.panel = panel
	panel.author, panel.version, panel.allowDefaults = self.author, self.version, true

	local function label(text)
		panel:AddSetting({ type = L.ST_LABEL, label = text })
	end
	local function toggle(key)
		panel:AddSetting({
			type = L.ST_CHECKBOX, label = S[key], default = self.defaults[key],
			getFunction = function() return self.sv[key] end,
			setFunction = function(value) self:Set(key, value) end,
		})
	end
	local function slider(key, step)
		local range = self.RANGES[key]
		panel:AddSetting({
			type = L.ST_SLIDER, label = S[key], min = range[1], max = range[2], step = step, default = self.defaults[key],
			getFunction = function() return self.sv[key] end,
			setFunction = function(value) self:Set(key, value) end,
		})
	end
	local function button(text, buttonText, handler)
		panel:AddSetting({ type = L.ST_BUTTON, label = text, buttonText = buttonText, clickHandler = handler })
	end

	label(S.note)
	toggle("enabled")
	toggle("map")
	toggle("world")
	toggle("live")
	toggle("liveRecord")
	toggle("compassIcons")
	for kind = 1, self.TYPES do
		toggle("type" .. kind)
	end
	slider("hideMinutes", 1)
	slider("mapSize", 1)
	slider("mapOpacity", 5)
	slider("mapCount", 10)
	slider("range", 10)
	slider("worldCount", 5)
	slider("liveRange", 50)
	slider("worldSize", 10)
	slider("worldOpacity", 5)
	toggle("throughWalls")
	button(S.test, S.testButton, function()
		self:Command("test")
	end)
	button(S.remove, S.removeButton, function()
		self:Command("remove")
	end)
	button(S.reset, S.resetButton, function()
		self:Reset()
		if panel.UpdateControls then
			panel:UpdateControls()
		end
	end)
end

A.loaded.Settings = true
