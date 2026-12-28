Maxxessibility = Maxxessibility or {}

local PREFIX = "mapIcons_"
local REQUIRED_METHODS = { "SetLocation", "UpdateSize", "ClearData", "GetControl", "ShouldShowPin", "GetPinTypeAndTag" }
local OPTIONAL_METHODS = { "IsFastTravelWayShrine", "GetFastTravelNodeIndex", "IsPOI", "IsDelvePin", "IsPublicDungeonPin", "IsSkyshard",
	"IsQuest", "IsAntiquityDigSitePin", "IsGroup", "IsCompanion", "IsWorldEventPOIPin", "IsWorldEventUnitPin", "IsLockedByLinkedCollectible",
		"GetPOIIndex", "GetPOIZoneIndex" }

	-- ESO's own zone completion types decide which family a plain point of interest belongs to.
	local COMPLETION_FAMILIES = {
		ZONE_COMPLETION_TYPE_GROUP_BOSSES = "groupBosses",
		ZONE_COMPLETION_TYPE_MUNDUS_STONES = "mundusStones",
		ZONE_COMPLETION_TYPE_MAGES_GUILD_BOOKS = "magesGuildBooks",
		ZONE_COMPLETION_TYPE_SET_STATIONS = "setStations",
		ZONE_COMPLETION_TYPE_STRIKING_LOCALES = "strikingLocales",
	}

Maxxessibility.MapIcons = {
	Prefix = PREFIX,
	DefaultSize = 150,
	DefaultColor = { 1, 1, 0, 1 },
	-- Starting colors walk Red, Orange, Yellow, Green, Cyan, Blue, Indigo, Violet through the families in
	-- alphabetical order of title (Public dungeons yellow, Quests green, Set stations cyan). The first eight
	-- titles use the bright pass, the last eight the same colors at 75%.
	Families = {
		{ key = "wayshrines", title = "Wayshrines", noun = "wayshrines", color = "9000BF" },
		{ key = "houses", title = "Houses", noun = "houses", color = "5000FF" },
		{ key = "groupDungeons", title = "Group dungeons", noun = "group dungeons", color = "0060FF" },
		{ key = "delves", title = "Delves", noun = "delves", color = "FFFF00" },
		{ key = "publicDungeons", title = "Public dungeons", noun = "public dungeons", color = "BFBF00" },
		{ key = "groupBosses", title = "Group bosses", noun = "group bosses", color = "00FFFF" },
		{ key = "mundusStones", title = "Mundus stones", noun = "mundus stones", color = "FF0000" },
		{ key = "magesGuildBooks", title = "Mages Guild books", noun = "mages guild books", color = "C000FF" },
		{ key = "setStations", title = "Set stations", noun = "set stations", color = "00BFBF" },
		{ key = "strikingLocales", title = "Striking locales", noun = "striking locales", color = "3C00BF" },
		{ key = "otherPois", title = "Other points of interest", noun = "other points of interest", color = "BF6000" },
		{ key = "skyshards", title = "Skyshards", noun = "skyshards", color = "0048BF" },
		{ key = "quests", title = "Quests", noun = "quests", color = "00BF00" },
		{ key = "digSites", title = "Antiquity dig sites", noun = "antiquity dig sites", color = "FF8000" },
		{ key = "group", title = "Group and companions", noun = "group and companions", color = "00FF00" },
		{ key = "worldEvents", title = "World events", noun = "world events", color = "BF0000" },
	},
}

function Maxxessibility.MapIcons.StartingColor(family)
	local hex = family.color
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 1
end

function Maxxessibility.MapIcons.Defaults()
	local defaults = {}
	for _, family in ipairs(Maxxessibility.MapIcons.Families) do
		local prefix = PREFIX .. family.key .. "_"
		defaults[prefix .. "enabled"] = true
		defaults[prefix .. "native"] = false
		defaults[prefix .. "size"] = Maxxessibility.MapIcons.DefaultSize
		defaults[prefix .. "red"], defaults[prefix .. "green"], defaults[prefix .. "blue"], defaults[prefix .. "alpha"] = Maxxessibility.MapIcons.StartingColor(family)
	end
	return defaults
end

local function Call(pin, name, ...)
	local method = pin[name]
	if type(method) == "function" then return method(pin, ...) end
end

local function CompletionType(pin)
	if type(GetPOIZoneCompletionType) ~= "function" then return nil end
	local poiIndex, zoneIndex = Call(pin, "GetPOIIndex"), Call(pin, "GetPOIZoneIndex")
	if poiIndex == nil or zoneIndex == nil then return nil end
	return GetPOIZoneCompletionType(zoneIndex, poiIndex)
end

local function CompletionName(value)
	for name, constant in pairs(_G) do
		if value == constant and type(name) == "string" and name:find("^ZONE_COMPLETION_TYPE_") then return (name:gsub("^ZONE_COMPLETION_TYPE_", "")) end
	end
	return tostring(value)
end

-- Whitelist only: pins that match no family (including every PvP and battleground pin) are never touched.
local function Classify(pin)
	if Call(pin, "IsFastTravelWayShrine") then
		local node = Call(pin, "GetFastTravelNodeIndex")
		if node and type(GetFastTravelNodeHouseId) == "function" and (GetFastTravelNodeHouseId(node) or 0) ~= 0 then return "houses" end
		if node and type(GetFastTravelNodeInfo) == "function" and POI_TYPE_GROUP_DUNGEON ~= nil then
			local poiType = select(7, GetFastTravelNodeInfo(node))
			if poiType == POI_TYPE_GROUP_DUNGEON then return "groupDungeons" end
		end
		return "wayshrines"
	end
	local pinType = Call(pin, "GetPinTypeAndTag")
	if Call(pin, "IsPOI") or (MAP_PIN_TYPE_POI_SUGGESTED ~= nil and pinType == MAP_PIN_TYPE_POI_SUGGESTED) then
		if Call(pin, "IsDelvePin") then return "delves" end
		if Call(pin, "IsPublicDungeonPin") then return "publicDungeons" end
		local completion = CompletionType(pin)
		if completion ~= nil then
			for name, key in pairs(COMPLETION_FAMILIES) do
				if _G[name] ~= nil and completion == _G[name] then return key end
			end
		end
		return "otherPois"
	end
	if Call(pin, "IsSkyshard") or (MAP_PIN_TYPE_SKYSHARD_SUGGESTED ~= nil and pinType == MAP_PIN_TYPE_SKYSHARD_SUGGESTED) then return "skyshards" end
	if Call(pin, "IsQuest") or (MAP_PIN_TYPE_TRACKED_QUEST_OFFER_ZONE_STORY ~= nil and pinType == MAP_PIN_TYPE_TRACKED_QUEST_OFFER_ZONE_STORY) then return "quests" end
	if Call(pin, "IsAntiquityDigSitePin") then return "digSites" end
	if Call(pin, "IsGroup") or Call(pin, "IsCompanion") then return "group" end
	if Call(pin, "IsWorldEventPOIPin") or Call(pin, "IsWorldEventUnitPin") then return "worldEvents" end
end

local function NativeColor(pin)
	local pinType = pin:GetPinTypeAndTag()
	local data = ZO_MapPin.PIN_DATA and ZO_MapPin.PIN_DATA[pinType]
	local tint = data and data.tint
	if type(tint) == "function" then tint = tint(pin) end
	if type(tint) == "table" and type(tint.UnpackRGBA) == "function" then return tint:UnpackRGBA() end
	return 1, 1, 1, 1
end

function Maxxessibility.MapIcons.Initialize(settings)
	local current = settings
	local pins, tinted, ready, failed = {}, {}, false, false

	local function Missing()
		local missing = {}
		if type(SecurePostHook) ~= "function" then missing[#missing + 1] = "SecurePostHook" end
		if type(ZO_WorldMap_GetPinManager) ~= "function" then missing[#missing + 1] = "ZO_WorldMap_GetPinManager" end
		if type(ZO_MapPin) ~= "table" then
			missing[#missing + 1] = "ZO_MapPin"
		else
			for _, name in ipairs(REQUIRED_METHODS) do
				if type(ZO_MapPin[name]) ~= "function" then missing[#missing + 1] = "ZO_MapPin." .. name end
			end
		end
		return missing
	end

	local function Diagnose()
		local missing = Missing()
		if #missing > 0 then return { "!Maxxessibility map icons unavailable. Missing: " .. table.concat(missing, ", ") } end
		local counts, total, unstyled, otherTypes, unstyledTypes = {}, 0, 0, {}, {}
		for _, pin in ZO_WorldMap_GetPinManager():ActiveObjectIterator() do
			total = total + 1
			local ok, key = pcall(Classify, pin)
			if ok and key then
				counts[key] = (counts[key] or 0) + 1
				if key == "otherPois" then
					local name = CompletionName(select(2, pcall(CompletionType, pin)))
					otherTypes[name] = (otherTypes[name] or 0) + 1
				end
			else
				unstyled = unstyled + 1
				local name = tostring(Call(pin, "GetPinTypeAndTag"))
				unstyledTypes[name] = (unstyledTypes[name] or 0) + 1
			end
		end
		local parts = {}
		for _, family in ipairs(Maxxessibility.MapIcons.Families) do
			parts[#parts + 1] = family.title .. " " .. (counts[family.key] or 0)
		end
		local lines = { "!Maxxessibility map icons: " .. total .. " pins on the current map, " .. unstyled .. " left as ESO draws them.", table.concat(parts, ", ") .. "." }
		local function Summary(label, map)
			local names = {}
			for name in pairs(map) do names[#names + 1] = name end
			if #names == 0 then return end
			table.sort(names)
			for index, name in ipairs(names) do names[index] = name .. " " .. map[name] end
			lines[#lines + 1] = label .. table.concat(names, ", ") .. "."
		end
		Summary("Other points of interest by ESO completion type: ", otherTypes)
		Summary("Left as ESO draws them by ESO pin type number: ", unstyledTypes)
		local absent = {}
		for _, name in ipairs(OPTIONAL_METHODS) do
			if type(ZO_MapPin) == "table" and type(ZO_MapPin[name]) ~= "function" then absent[#absent + 1] = name end
		end
		if #absent > 0 then lines[#lines + 1] = "ESO pin methods not found on this platform: " .. table.concat(absent, ", ") .. "." end
		return lines
	end

	local missing = Missing()
	if #missing > 0 then
		d("!Maxxessibility: map icon styling unavailable. Missing: " .. table.concat(missing, ", "))
		return function() end, Diagnose
	end

	local function Style(pin)
		if not current.enabled then return end
		local key = Classify(pin)
		if not key then return end
		local prefix = PREFIX .. key .. "_"
		if not current[prefix .. "enabled"] then return end
		local scale = current[prefix .. "size"] / 100
		-- A family set to ESO's own color is still resized but never tinted.
		if current[prefix .. "native"] then return scale end
		return scale, current[prefix .. "red"], current[prefix .. "green"], current[prefix .. "blue"], current[prefix .. "alpha"]
	end

	local function ApplySize(pin)
		local scale = Style(pin)
		if not scale or scale == 1 or not pin:ShouldShowPin() then return end
		local control = pin:GetControl()
		local width, height = control:GetDimensions()
		control:SetDimensions(width * scale, height * scale)
	end

	local function ApplyTint(pin)
		local scale, red, green, blue, alpha = Style(pin)
		local control = pin:GetControl()
		local background = control and control:GetNamedChild("Background")
		if not background then return end
		-- ESO grays pins locked behind an unowned DLC or chapter; leave that signal alone.
		if scale and red ~= nil and not Call(pin, "IsLockedByLinkedCollectible") then
			background:SetColor(red, green, blue, alpha)
			tinted[pin] = true
		elseif tinted[pin] then
			background:SetColor(NativeColor(pin))
			tinted[pin] = nil
		end
	end

	-- A styling error must not break ESO's own map; report the first one and keep going.
	local function Guard(action, pin)
		local ok, err = pcall(action, pin)
		if not ok and not failed then
			failed = true
			d("!Maxxessibility: map icon styling error: " .. tostring(err))
		end
	end

	local function Refresh()
		for pin in pairs(pins) do
			Guard(function(target)
				target:UpdateSize()
				ApplyTint(target)
			end, pin)
		end
	end

	SecurePostHook(ZO_MapPin, "SetLocation", function(pin)
		if ready then
			pins[pin] = true
			Guard(ApplyTint, pin)
		end
	end)
	SecurePostHook(ZO_MapPin, "UpdateSize", function(pin)
		if ready then Guard(ApplySize, pin) end
	end)
	SecurePostHook(ZO_MapPin, "ClearData", function(pin)
		if ready then
			pins[pin] = nil
			tinted[pin] = nil
		end
	end)
	ready = true

	for _, pin in ZO_WorldMap_GetPinManager():ActiveObjectIterator() do pins[pin] = true end
	Refresh()

	return function(updated)
		current = updated
		Refresh()
	end, Diagnose
end
