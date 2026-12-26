ESOMaxxFloatingMarkers = {}

function ESOMaxxFloatingMarkers.Initialize(settings)
	local active = settings.enabled and settings.experimentalEnabled and settings.inWorldQuestEnabled
	local size, style, image, pulse = settings.inWorldQuestSize, settings.inWorldQuestStyle, settings.inWorldQuestImage, settings.inWorldQuestPulse
	local writing = false
	local originals = {}
	local types = {}
	for _, tracking in ipairs({ "ASSISTED_", "TRACKED_", "" }) do
		for _, family in ipairs({ "", "REPEATABLE_", "ZONE_STORY_" }) do
			for _, kind in ipairs({ "CONDITION", "OPTIONAL_CONDITION" }) do
				local pinType = _G["MAP_PIN_TYPE_" .. tracking .. "QUEST_" .. family .. kind]
				if pinType ~= nil then types[pinType] = true end
			end
		end
	end
	if type(SetFloatingMarkerInfo) ~= "function" or type(SecurePostHook) ~= "function" or not next(types) then
		if active then d("ESO Maxx: experimental floating quest markers unavailable: required API or quest marker types are missing.") end
		return function(newSettings)
			local nextActive = newSettings.enabled and newSettings.experimentalEnabled and newSettings.inWorldQuestEnabled
			if nextActive and not active then d("ESO Maxx: experimental floating quest markers unavailable: required API or quest marker types are missing.") end
			active = nextActive
		end
	end

	local function Apply(pinType, data, enabled)
		writing = true
		if enabled then
			local args = {}
			for index = 1, data.count do args[index] = data.args[index] end
			if style == "Custom" then args[1] = image end
			local count = data.count
			if pulse then args[3], args[4], count = true, true, math.max(count, 4) end
			SetFloatingMarkerInfo(pinType, data.size * size / 100, unpack(args, 1, count))
		else
			SetFloatingMarkerInfo(pinType, data.size, unpack(data.args, 1, data.count))
		end
		writing = false
	end

	SecurePostHook(_G, "SetFloatingMarkerInfo", function(pinType, size, ...)
		if writing or not types[pinType] then return end
		if type(size) ~= "number" or size ~= size or size <= 0 or size == math.huge then
			d("ESO Maxx: experimental floating quest marker skipped: invalid native size for type " .. tostring(pinType))
			originals[pinType] = nil
			return
		end
		local data = { size = size, args = { ... }, count = select("#", ...) }
		originals[pinType] = data
		if active then Apply(pinType, data, true) end
	end)

	return function(newSettings)
		local nextActive = newSettings.enabled and newSettings.experimentalEnabled and newSettings.inWorldQuestEnabled
		local changed = nextActive ~= active or (nextActive and (size ~= newSettings.inWorldQuestSize or style ~= newSettings.inWorldQuestStyle
			or image ~= newSettings.inWorldQuestImage or pulse ~= newSettings.inWorldQuestPulse))
		active = nextActive
		size, style, image, pulse = newSettings.inWorldQuestSize, newSettings.inWorldQuestStyle, newSettings.inWorldQuestImage, newSettings.inWorldQuestPulse
		if changed then for pinType, data in pairs(originals) do Apply(pinType, data, active) end end
	end
end
