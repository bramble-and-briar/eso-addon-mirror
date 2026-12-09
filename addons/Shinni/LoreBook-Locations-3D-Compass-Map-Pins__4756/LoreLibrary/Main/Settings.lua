
local Settings = {}
zo_mixin(Settings, ZO_CallbackObject)
LoreLibrary:RegisterModule("settings", Settings)

-- Account wide saved variables.
-- SetPinTypeEnabled fires "FilterChanged" (pinTypeId, enabled).
-- SetPinMode fires "PinModeChanged" (system, pinTypeId, mode).
-- Set fires "SettingChanged" (key, value).

-- pin systems with their own display mode per pin type
Settings.COMPASS = "compass"
Settings.WORLD = "world"

-- display modes, MODE_MAP follows the map filter
Settings.MODE_MAP = "map"
Settings.MODE_ON = "on"
Settings.MODE_OFF = "off"

Settings.DEFAULTS = {
	enabled = {
		[LoreLibrary.LOREBOOK] = true,
		[LoreLibrary.EIDETICBOOK] = false,
		[LoreLibrary.MARKER] = true,
	},
	pinModes = {
		[Settings.COMPASS] = {
			[LoreLibrary.LOREBOOK] = Settings.MODE_MAP,
			[LoreLibrary.EIDETICBOOK] = Settings.MODE_MAP,
		},
		[Settings.WORLD] = {
			[LoreLibrary.LOREBOOK] = Settings.MODE_MAP,
			[LoreLibrary.EIDETICBOOK] = Settings.MODE_MAP,
		},
	},
	worldPinsDistance = 250,
	compassPinsDistance = 300,
}

function Settings:Initialize()
	self.savedVars = ZO_SavedVars:NewAccountWide("LoreLibrarySavedVariables", 1, "Settings", Settings.DEFAULTS)

	-- the old global on/off settings become MODE_OFF for every pin type
	local oldKeys = {
		[Settings.COMPASS] = "compassPinsEnabled",
		[Settings.WORLD] = "worldPinsEnabled",
	}
	for system, key in pairs(oldKeys) do
		if self.savedVars[key] == false then
			for pinTypeId in pairs(self.savedVars.pinModes[system]) do
				self.savedVars.pinModes[system][pinTypeId] = Settings.MODE_OFF
			end
		end
		self.savedVars[key] = nil
	end
end

function Settings:IsPinTypeEnabled(pinTypeId)
	return self.savedVars.enabled[pinTypeId] ~= false
end

function Settings:SetPinTypeEnabled(pinTypeId, enabled)
	enabled = enabled and true or false
	if self.savedVars.enabled[pinTypeId] == enabled then return end
	self.savedVars.enabled[pinTypeId] = enabled
	self:FireCallbacks("FilterChanged", pinTypeId, enabled)
end

function Settings:GetPinMode(system, pinTypeId)
	return self.savedVars.pinModes[system][pinTypeId]
end

function Settings:SetPinMode(system, pinTypeId, mode)
	if self:GetPinMode(system, pinTypeId) == mode then return end
	self.savedVars.pinModes[system][pinTypeId] = mode
	self:FireCallbacks("PinModeChanged", system, pinTypeId, mode)
end

-- whether the given pin system shows pinTypeId. MARKER has no mode and follows its filter.
function Settings:IsPinTypeShown(system, pinTypeId)
	local mode = self:GetPinMode(system, pinTypeId)
	if mode == Settings.MODE_ON then return true end
	if mode == Settings.MODE_OFF then return false end
	return self:IsPinTypeEnabled(pinTypeId)
end

function Settings:Get(key)
	return self.savedVars[key]
end

function Settings:Set(key, value)
	if self.savedVars[key] == value then return end
	self.savedVars[key] = value
	self:FireCallbacks("SettingChanged", key, value)
end
