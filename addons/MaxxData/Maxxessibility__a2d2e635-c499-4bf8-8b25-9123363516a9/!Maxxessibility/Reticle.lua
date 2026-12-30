Maxxessibility = Maxxessibility or {}

-- 100% speed is ESO's normal reticle speed. Both settings are global (not per Map Profile). stickyMode is "default" (ESO's own pull),
-- "profile" (the Map Profile decides which icons are sticky, per category, see MapIcons.lua) or "disabled" (no icon is sticky).
Maxxessibility.Reticle = {
	Defaults = { reticleSpeed = 100, stickyMode = "profile" },
}

local STICKY_METHODS = { "ConsiderPin", "SetStickyPin", "SetStickyPinFromNearestCandidate", "ClearNearestCandidate" }

-- The gamepad map reticle has two behaviors to tune. Speed is one number ESO reads every frame. The pull is ESO's "sticky pin":
-- when the stick is released, the map slides the reticle onto the nearest icon within a set distance. ESO's own choice is
-- replaced by the nearest icon that isSticky allows, at ESO's own distance, so the pull is never stronger than ESO's.
function Maxxessibility.Reticle.Initialize(settings, isSticky)
	local current = settings
	local candidate, candidateDistanceSq, failed
	local baseSpeed

	local function SpeedMissing()
		if type(ZO_WorldMap_GetGamepadMap) ~= "function" then return "ZO_WorldMap_GetGamepadMap" end
		local map = ZO_WorldMap_GetGamepadMap()
		if type(map) ~= "table" or type(map.GAMEPAD_MAP_MOVE_SCALE) ~= "number" then return "the gamepad map reticle speed" end
	end

	local function PullMissing()
		local missing = {}
		if type(SecurePostHook) ~= "function" then missing[#missing + 1] = "SecurePostHook" end
		if type(ZO_WorldMapStickyPin) ~= "table" then
			missing[#missing + 1] = "ZO_WorldMapStickyPin"
		else
			for _, name in ipairs(STICKY_METHODS) do
				if type(ZO_WorldMapStickyPin[name]) ~= "function" then missing[#missing + 1] = "ZO_WorldMapStickyPin." .. name end
			end
		end
		if type(WORLD_MAP_MANAGER) ~= "table" or type(WORLD_MAP_MANAGER.AreStickyPinsEnabledForPinGroup) ~= "function" then
			missing[#missing + 1] = "WORLD_MAP_MANAGER.AreStickyPinsEnabledForPinGroup"
		end
		return missing
	end

	local function ApplySpeed()
		if SpeedMissing() then return end
		local map = ZO_WorldMap_GetGamepadMap()
		if baseSpeed == nil then baseSpeed = map.GAMEPAD_MAP_MOVE_SCALE end
		local percent = current.enabled and current.reticleSpeed or 100
		map.GAMEPAD_MAP_MOVE_SCALE = baseSpeed * percent / 100
	end

	-- With the add-on switched off, ESO's own pull applies whatever the mode says.
	local function Mode()
		if not current.enabled then return "default" end
		return current.stickyMode
	end

	local function Sticky(pin)
		local ok, allowed = pcall(isSticky, pin)
		return ok and allowed
	end

	-- An error here must not break ESO's own map; report the first one and keep going.
	local function Guard(action, ...)
		local ok, err = pcall(action, ...)
		if not ok and not failed then
			failed = true
			d("!Maxxessibility: map reticle error: " .. tostring(err))
		end
	end

	local function Consider(sticky, pin, x, y)
		if Mode() ~= "profile" or not sticky.enabled or pin:IsHidden() then return end
		local group = pin:GetPinGroup()
		if group ~= nil and not WORLD_MAP_MANAGER:AreStickyPinsEnabledForPinGroup(group) then return end
		local distanceSq = pin:DistanceToSq(x, y)
		if distanceSq >= sticky.thresholdDistanceSq or not Sticky(pin) then return end
		if not candidate or distanceSq < candidateDistanceSq then candidate, candidateDistanceSq = pin, distanceSq end
	end

	local missing = PullMissing()
	if #missing > 0 then
		d("!Maxxessibility: map reticle pull unavailable. Missing: " .. table.concat(missing, ", "))
	else
		SecurePostHook(ZO_WorldMapStickyPin, "ClearNearestCandidate", function()
			candidate, candidateDistanceSq = nil, nil
		end)
		SecurePostHook(ZO_WorldMapStickyPin, "ConsiderPin", function(sticky, pin, x, y)
			Guard(Consider, sticky, pin, x, y)
		end)
		SecurePostHook(ZO_WorldMapStickyPin, "SetStickyPinFromNearestCandidate", function(sticky)
			if Mode() ~= "default" then Guard(sticky.SetStickyPin, sticky, candidate) end
		end)
	end

	local speedMissing = SpeedMissing()
	if speedMissing then d("!Maxxessibility: map reticle speed unavailable. Missing: " .. speedMissing) end
	ApplySpeed()

	return function(updated)
		current = updated
		ApplySpeed()
	end
end
