ESOMaxxFloatingMarkers = { Types = {}, Colors = { "Blue", "Cyan", "Green", "Magenta", "Orange", "Purple", "Red", "Yellow" } }

for _, tracking in ipairs({ { "ASSISTED_", "Assisted" }, { "TRACKED_", "Tracked" }, { "", "Untracked" } }) do
	for _, family in ipairs({ { "", "Quest" }, { "REPEATABLE_", "Repeatable" }, { "ZONE_STORY_", "Zone story" } }) do
		for _, kind in ipairs({ { "CONDITION", "Objective", true }, { "OPTIONAL_CONDITION", "Optional", true }, { "ENDING", "Ending", false } }) do
			local key = tracking[1] .. "QUEST_" .. family[1] .. kind[1]
			table.insert(ESOMaxxFloatingMarkers.Types, { key = key, name = tracking[2] .. " " .. family[2] .. " " .. kind[2], existing = kind[3] })
		end
	end
end
for _, offer in ipairs({ { "QUEST_OFFER", "Quest offer" }, { "QUEST_OFFER_REPEATABLE", "Repeatable offer" }, { "QUEST_OFFER_ZONE_STORY", "Zone story offer" }, { "TRACKED_QUEST_OFFER_ZONE_STORY", "Tracked zone story offer" } }) do
	table.insert(ESOMaxxFloatingMarkers.Types, { key = offer[1], name = offer[2], existing = false })
end

function ESOMaxxFloatingMarkers.Initialize(settings)
	local current = settings
	local active = settings.enabled and settings.inWorldQuestEnabled
	local writing, originals, types, applied, skippedReported = false, {}, {}, {}, {}
	for _, entry in ipairs(ESOMaxxFloatingMarkers.Types) do
		local pinType = _G["MAP_PIN_TYPE_" .. entry.key]
		if pinType ~= nil then types[pinType] = entry end
	end
	if type(SetFloatingMarkerInfo) ~= "function" or type(SecurePostHook) ~= "function" or not next(types) then
		if active then d("ESO Maxx: floating quest markers unavailable: required API or quest marker types are missing.") end
		return function(updated)
			local nextActive = updated.enabled and updated.inWorldQuestEnabled
			if nextActive and not active then d("ESO Maxx: floating quest markers unavailable: required API or quest marker types are missing.") end
			active = nextActive
		end
	end

	local function Signature(pinType)
		if not (current.enabled and current.inWorldQuestEnabled) then return nil end
		local values = { tostring(current.inWorldSimpleSize) }
		if types[pinType].key:find("^ASSISTED_") then
			for _, key in ipairs({ "inWorldDirectStyle", "inWorldDirectImage", "inWorldTransitionStyle", "inWorldTransitionImage" }) do
				values[#values + 1] = tostring(current[key])
			end
		end
		return table.concat(values, "\n")
	end

	local function Apply(pinType, data, signature)
		writing = true
		if signature then
			local args, count = {}, data.count
			for index = 1, data.count do args[index] = data.args[index] end
			if types[pinType].key:find("^ASSISTED_") then
				if current.inWorldDirectStyle == "Custom" then args[1], count = current.inWorldDirectImage, math.max(count, 1) end
				if current.inWorldTransitionStyle == "Custom" then args[2], count = current.inWorldTransitionImage, math.max(count, 2) end
			end
			SetFloatingMarkerInfo(pinType, data.size * current.inWorldSimpleSize / 100, unpack(args, 1, count))
		else
			SetFloatingMarkerInfo(pinType, data.size, unpack(data.args, 1, data.count))
		end
		applied[pinType] = signature
		writing = false
	end

	SecurePostHook(_G, "SetFloatingMarkerInfo", function(pinType, size, ...)
		if writing or not types[pinType] then return end
		if type(size) ~= "number" or size ~= size or size <= 0 or size == math.huge then
			if current.waypointWarnings and not skippedReported[pinType] then
				skippedReported[pinType] = true
				d("ESO Maxx: floating quest marker skipped: invalid native size for type " .. tostring(pinType))
			end
			originals[pinType], applied[pinType] = nil, nil
			return
		end
		local data = { size = size, args = { ... }, count = select("#", ...) }
		originals[pinType], applied[pinType] = data, nil
		local signature = Signature(pinType)
		if signature then Apply(pinType, data, signature) end
	end)

	return function(updated)
		current = updated
		for pinType, data in pairs(originals) do
			local signature = Signature(pinType)
			if signature ~= applied[pinType] then Apply(pinType, data, signature) end
		end
	end
end
