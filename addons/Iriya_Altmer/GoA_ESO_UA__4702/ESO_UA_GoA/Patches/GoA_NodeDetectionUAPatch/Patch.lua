-- NodeDetection (inside HarvestMap, also used by ResourceRadar) tells the kind of a resource node by the name
-- on the compass. It knows English, German, French, Spanish and Russian names; this adds the Ukrainian ones.
-- The English names stay, nothing of the library is replaced.

local function AddNames()
	local lang = GetCVar("language.2")
	if lang ~= "ua" and lang ~= "ut" then return end
	local pinTypes = LibNodeDetection and LibNodeDetection.pinTypes
	if not pinTypes then return end

	-- the library makes the table when it starts and keeps an existing one, so the order does not matter
	pinTypes.interactableName2PinTypeId = pinTypes.interactableName2PinTypeId or {}
	for kind, names in pairs(GoA_NodeDetectionUA.names) do
		local pinTypeId = pinTypes[kind]
		if pinTypeId then
			for _, name in ipairs(names) do
				pinTypes.interactableName2PinTypeId[zo_strlower(name)] = pinTypeId
			end
		end
	end
end

AddNames()
