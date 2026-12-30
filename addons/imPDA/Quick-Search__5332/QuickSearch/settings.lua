local LAM = LibAddonMenu2

local settings = {}

--- @param addon table QuickSearch addon object.
function settings:Initialize(addon)
	local sv = addon.sv

	local appearance = addon.appearance
	local settingsName = addon.name..'Settings'

	local panelData = {
		type = 'panel',
		name = addon.displayName,
		author = '@impda',
		-- version = ...,
	}

	LAM:RegisterAddonPanel(settingsName, panelData)

	local optionsData = {}

	optionsData[#optionsData+1] = {
		type = 'slider',
		name = 'History length',
		tooltip = 'Maximum number of previous searches kept in history',
		getFunc = function() return sv.maxHistoryLength end,
		setFunc = function(value)
			sv.maxHistoryLength = value
		end,
		min = 0,
		max = 100,
		step = 1,
		decimals = 0,
	}

	optionsData[#optionsData+1] = {
		type = 'slider',
		name = 'Max cache size (KB)',
		tooltip = 'Maximum memory used by cached search results. Oldest entries are removed first. Set to 0 to disable caching.',
		getFunc = function() return sv.maxCacheSizeKB end,
		setFunc = function(value)
			sv.maxCacheSizeKB = value
			addon:TrimCache()
		end,
		min = 0,
		max = 1024 * 20,
		step = 512,
		decimals = 0,
	}

	local appearanceControls = {}
	optionsData[#optionsData+1] = {
		type = 'submenu',
		name = 'Appearance',
		tooltip = 'Search box appearance settings',
		controls = appearanceControls,
	}

	local function isDifferent(this, other)
		for i = 1, #this do
			if this[i] ~= other[i] then
				return true
			end
		end
	end

	local function addColorPicker(key, name, tooltip)
		appearanceControls[#appearanceControls+1] = {
			type = 'colorpicker',
			name = name,
			tooltip = tooltip,
			getFunc = function()
				return unpack(appearance[key])
			end,
			setFunc = function(r, g, b, a)
				local newColor = {r, g, b, a}
				if isDifferent(appearance[key], newColor) then
					appearance[key] = newColor
					addon:ApplyAppearance()
				end
			end,
		}
	end

	addColorPicker('mainColor', 'Main color', 'Search box color')
	addColorPicker('outlineColor', 'Outline color', 'Search box outline color')
	addColorPicker('secondaryTextColor', 'Secondary text color', 'Hint text color')

	appearanceControls[#appearanceControls+1] = {
		type = 'slider',
		name = 'Outline width',
		tooltip = 'Border outline width around the search box background',
		getFunc = self.outlineWidth,
		setFunc = function(value)
			if self.outlineWidth ~= value then
				self.outlineWidth = value
				addon:ApplyAppearance()
			end
		end,
		min = 0,
		max = 20,
		step = 1,
		decimals = 0,
	}

	appearanceControls[#appearanceControls+1] = {
		type = 'button',
		name = 'Reset',
		tooltip = 'Return colors and outline width to the defaults',
		func = function()
			addon:ResetAppearance()
		end,
	}

	LAM:RegisterOptionControls(settingsName, optionsData)
end

IMP_QUICKSEARCH.Settings = settings
