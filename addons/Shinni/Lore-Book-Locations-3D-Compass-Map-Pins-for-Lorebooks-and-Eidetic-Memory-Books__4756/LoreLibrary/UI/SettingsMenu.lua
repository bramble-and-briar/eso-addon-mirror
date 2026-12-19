
local SettingsMenu = {}
LoreLibrary:RegisterModule("settingsMenu", SettingsMenu)

function SettingsMenu:Initialize()
	if not LibHarvensAddonSettings then return end

	local Settings = LoreLibrary.settings
	local DEFAULTS = Settings.DEFAULTS

	local options = {
		allowDefaults = true,
		allowRefresh = true,
	}
	local settings = LibHarvensAddonSettings:AddAddon("Lore Book Locations", options)
	settings.author = "Shinni"

	local modeItems = {
		{name = "Same as Map", data = Settings.MODE_MAP},
		{name = "Always On", data = Settings.MODE_ON},
		{name = "Always Off", data = Settings.MODE_OFF},
	}
	local modeNames = {}
	for _, item in ipairs(modeItems) do
		modeNames[item.data] = item.name
	end

	local function SectionLabel(pinTypeId)
		return LoreLibrary.GetColoredPinIcon(pinTypeId, "100%") .. " " .. LoreLibrary.pinTypeLabels[pinTypeId]
	end

	local function AddModeDropdown(label, system, pinTypeId)
		settings:AddSetting({
			type = LibHarvensAddonSettings.ST_DROPDOWN,
			label = label,
			items = modeItems,
			default = modeNames[DEFAULTS.pinModes[system][pinTypeId]],
			setFunction = function(_, _, item) Settings:SetPinMode(system, pinTypeId, item.data) end,
			getFunction = function() return modeNames[Settings:GetPinMode(system, pinTypeId)] end,
		})
	end

	for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
		if pinTypeId ~= LoreLibrary.MARKER then
			settings:AddSetting({
				type = LibHarvensAddonSettings.ST_SECTION,
				label = SectionLabel(pinTypeId),
			})
			settings:AddSetting({
				type = LibHarvensAddonSettings.ST_CHECKBOX,
				label = "Map Pins",
				default = DEFAULTS.enabled[pinTypeId],
				setFunction = function(enabled) Settings:SetPinTypeEnabled(pinTypeId, enabled) end,
				getFunction = function() return Settings:IsPinTypeEnabled(pinTypeId) end,
			})
			AddModeDropdown("Compass Pins", Settings.COMPASS, pinTypeId)
			AddModeDropdown("3D World Pins", Settings.WORLD, pinTypeId)
		end
	end

	settings:AddSetting({
		type = LibHarvensAddonSettings.ST_SECTION,
		label = SectionLabel(LoreLibrary.MARKER),
	})
	settings:AddSetting({
		type = LibHarvensAddonSettings.ST_CHECKBOX,
		label = "Show Tracked Book",
		tooltip = "You can track books by selecting them in 'Journal -> Lore Library'.",
		default = DEFAULTS.enabled[LoreLibrary.MARKER],
		setFunction = function(enabled) Settings:SetPinTypeEnabled(LoreLibrary.MARKER, enabled) end,
		getFunction = function() return Settings:IsPinTypeEnabled(LoreLibrary.MARKER) end,
	})

	settings:AddSetting({
		type = LibHarvensAddonSettings.ST_SECTION,
		label = "Distance",
	})
	settings:AddSetting({
		type = LibHarvensAddonSettings.ST_SLIDER,
		label = "Compass Pin Distance",
		default = DEFAULTS.compassPinsDistance,
		min = 100,
		max = 2000,
		step = 100,
		format = "%d",
		unit = "m",
		setFunction = function(value) Settings:Set("compassPinsDistance", value) end,
		getFunction = function() return Settings:Get("compassPinsDistance") end,
	})
	settings:AddSetting({
		type = LibHarvensAddonSettings.ST_SLIDER,
		label = "3D World Pin Distance",
		default = DEFAULTS.worldPinsDistance,
		min = 100,
		max = 1000,
		step = 50,
		format = "%d",
		unit = "m",
		setFunction = function(value) Settings:Set("worldPinsDistance", value) end,
		getFunction = function() return Settings:Get("worldPinsDistance") end,
	})
end
