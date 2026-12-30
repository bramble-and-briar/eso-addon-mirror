Maxxessibility = Maxxessibility or {}

local PREFIX = "mapIcons_"
local MAX_DETAIL_LINES = 30
local REQUIRED_METHODS = { "SetLocation", "UpdateSize", "ClearData", "GetControl", "ShouldShowPin", "GetPinTypeAndTag" }
local OPTIONAL_METHODS = { "IsFastTravelWayShrine", "GetFastTravelNodeIndex", "IsPOI", "IsDelvePin", "IsPublicDungeonPin", "IsSkyshard",
	"IsQuest", "IsAntiquityDigSitePin", "IsGroup", "IsCompanion", "IsWorldEventPOIPin", "IsWorldEventUnitPin", "IsLockedByLinkedCollectible",
	"GetPOIIndex", "GetPOIZoneIndex" }

-- Categories group related icons. A category holds a default style that every member using it inherits.
-- Starting colors walk the rainbow in menu order, all pastel: the same saturation and lightness, so none is darker or lighter.
local Categories = {
	{ key = "travel", title = "Travel", color = "FF9999", about = "Places you can fast travel to: wayshrines, houses, dungeons, trials and arenas." },
	{ key = "delvesPublic", title = "Delves and public dungeons", color = "FFC799", about = "Delves and public dungeons you walk into from the open world." },
	{ key = "pointsOfInterest", title = "Points of interest", color = "FFF599", about = "Notable places in a zone, such as group bosses, Mundus stones and crafting set stations." },
	{ key = "collectibles", title = "Collectibles", color = "DBFF99", about = "Things to find and collect: Skyshards and antiquity dig sites." },
	{ key = "questsAssisted", title = "Quests - Assisted", color = "ADFF99", about = "Icons for the quest you are following right now: its steps and where it ends." },
	{ key = "questsTracked", title = "Quests - Tracked", color = "99FFB3", about = "Icons for the other quests you are tracking: their steps and where they end." },
	{ key = "questsUntracked", title = "Quests - Untracked", color = "99FFE0", about = "Icons for quests you are not tracking: their steps and where they end." },
	{ key = "questOffers", title = "Quest offers", color = "99F0FF", about = "Icons showing where someone offers you a new quest." },
	{ key = "people", title = "People", color = "99C2FF", about = "Other people on the map: your group leader, your group and your companion." },
	{ key = "events", title = "World events", color = "9E99FF", about = "Special events happening out in the world that players can join." },
	{ key = "places", title = "Places and markers", color = "CC99FF", about = "Named places on the map and the waypoint you place yourself." },
}

-- Members are the finest icon types ESO tells apart. pinConstant names the ESO pin type that identifies a member directly;
-- the others are found by the rules in Classify. Discovered and undiscovered icons are one member: ESO already draws them differently.
local Members = {}
local function Member(category, key, title, about, pinConstant)
	Members[#Members + 1] = { key = key, category = category, title = title, about = about, pinConstant = pinConstant }
end
Member("travel", "wayshrines", "Wayshrines", "Wayshrines: places you can fast travel to for free.")
Member("travel", "houses", "Houses", "Houses: homes you can travel to.")
Member("travel", "dungeons", "Dungeons", "Dungeons: group dungeons you can travel to and enter.")
Member("travel", "trials", "Trials", "Trials: large group challenges you can travel to and enter.")
Member("travel", "arenas", "Arenas", "Arenas: combat challenges you can travel to and enter.")
Member("delvesPublic", "delves", "Delves", "Delves: small enclosed areas with a boss, found out in the world.")
Member("delvesPublic", "groupDelves", "Group delves", "Group delves: delves ESO marks as meant for a group.")
Member("delvesPublic", "publicDungeons", "Public dungeons", "Public dungeons: large dungeons open to anyone nearby, with group bosses inside.")
Member("pointsOfInterest", "groupBosses", "Group bosses", "Group bosses: strong bosses out in the world that are meant for a group.")
Member("pointsOfInterest", "mundusStones", "Mundus stones", "Mundus stones: stones that give your character a lasting bonus.")
Member("pointsOfInterest", "magesGuildBooks", "Mages Guild books", "Mages Guild books: places where books for the Mages Guild can be found.")
Member("pointsOfInterest", "setStations", "Set stations", "Set stations: crafting stations where you can craft armor and weapon sets.")
Member("pointsOfInterest", "strikingLocales", "Striking locales", "Striking locales: notable sights in a zone that count toward its completion.")
Member("pointsOfInterest", "featuredAchievements", "Featured achievements", "Featured achievements: places linked to an achievement ESO highlights for the zone.")
Member("pointsOfInterest", "otherPois", "Other points of interest", "Other points of interest: any other place of interest that is not one of the types above.")
Member("collectibles", "skyshards", "Skyshards", "Skyshards: collect three to earn a skill point.")
Member("collectibles", "digSites", "Antiquity dig sites", "Antiquity dig sites: places where you can dig up antiquities.")

-- Quest icons: tracking (assisted, tracked, neither) by kind of quest by part of the quest, named after ESO's pin types.
local QUEST_TRACKING = {
	{ category = "questsAssisted", key = "Assisted", constant = "ASSISTED_", phrase = "that you are following right now" },
	{ category = "questsTracked", key = "Tracked", constant = "TRACKED_", phrase = "that you are tracking" },
	{ category = "questsUntracked", key = "Untracked", constant = "", phrase = "that you are not tracking" },
}
local QUEST_KINDS = {
	{ key = "Quest", title = "Quest", constant = "", phrase = "a quest" },
	{ key = "Repeatable", title = "Repeatable quest", constant = "REPEATABLE_", phrase = "a repeatable quest" },
	{ key = "ZoneStory", title = "Zone story", constant = "ZONE_STORY_", phrase = "a zone story quest" },
}
local QUEST_PARTS = {
	{ key = "Objective", title = "objective", constant = "CONDITION", phrase = "Marks a required step of" },
	{ key = "Optional", title = "optional objective", constant = "OPTIONAL_CONDITION", phrase = "Marks an optional step of" },
	{ key = "Ending", title = "ending", constant = "ENDING", phrase = "Marks where you finish" },
}
for _, tracking in ipairs(QUEST_TRACKING) do
	for _, kind in ipairs(QUEST_KINDS) do
		for _, part in ipairs(QUEST_PARTS) do
			Member(tracking.category, "quest" .. tracking.key .. kind.key .. part.key, kind.title .. " " .. part.title,
				part.phrase .. " " .. kind.phrase .. " " .. tracking.phrase .. ".",
				"MAP_PIN_TYPE_" .. tracking.constant .. "QUEST_" .. kind.constant .. part.constant)
		end
	end
end
Member("questOffers", "offerQuest", "Quest offer", "Marks someone who offers you a new quest.", "MAP_PIN_TYPE_QUEST_OFFER")
Member("questOffers", "offerRepeatable", "Repeatable quest offer", "Marks someone who offers you a repeatable quest.", "MAP_PIN_TYPE_QUEST_OFFER_REPEATABLE")
Member("questOffers", "offerZoneStory", "Zone story quest offer", "Marks someone who offers you a zone story quest.", "MAP_PIN_TYPE_QUEST_OFFER_ZONE_STORY")
Member("questOffers", "offerTrackedZoneStory", "Tracked zone story quest offer", "Marks someone who offers a zone story quest that you are tracking.", "MAP_PIN_TYPE_TRACKED_QUEST_OFFER_ZONE_STORY")
Member("people", "groupLeader", "Group leader", "Your group's leader.", "MAP_PIN_TYPE_GROUP_LEADER")
Member("people", "groupMembers", "Group members", "The other members of your group.")
Member("people", "companion", "Companion", "Your active companion.")
Member("events", "worldEvents", "World events", "Special events out in the world that players can join. ESO shows them with more than one kind of icon; they are all styled together here.")
Member("places", "namedPlaces", "Named places", "Places ESO names on the map. Only the icon changes, not the area around it.", "MAP_PIN_TYPE_LOCATION")
Member("places", "playerWaypoint", "Player waypoint", "The waypoint you place on the map yourself.", "MAP_PIN_TYPE_PLAYER_WAYPOINT")

local categoryByKey, memberByKey = {}, {}
for _, category in ipairs(Categories) do categoryByKey[category.key] = category end
for _, member in ipairs(Members) do
	member.color = categoryByKey[member.category].color
	memberByKey[member.key] = member
end

-- ESO's own zone completion types decide which member a plain point of interest belongs to.
local COMPLETION_MEMBERS = {
	ZONE_COMPLETION_TYPE_GROUP_BOSSES = "groupBosses",
	ZONE_COMPLETION_TYPE_MUNDUS_STONES = "mundusStones",
	ZONE_COMPLETION_TYPE_MAGES_GUILD_BOOKS = "magesGuildBooks",
	ZONE_COMPLETION_TYPE_SET_STATIONS = "setStations",
	ZONE_COMPLETION_TYPE_STRIKING_LOCALES = "strikingLocales",
	ZONE_COMPLETION_TYPE_FEATURED_ACHIEVEMENTS = "featuredAchievements",
}

-- ESO's own map filters decide which kind of travel icon a fast travel location is.
local FILTER_MEMBERS = {
	MAP_FILTER_WAYSHRINES = "wayshrines",
	MAP_FILTER_DUNGEONS = "dungeons",
	MAP_FILTER_ARENAS = "arenas",
	MAP_FILTER_TRIALS = "trials",
	MAP_FILTER_HOUSES = "houses",
}

Maxxessibility.MapIcons = {
	Prefix = PREFIX,
	DefaultSize = 150,
	DefaultColor = { 1, 1, 0, 1 },
	Categories = Categories,
	Members = Members,
}

function Maxxessibility.MapIcons.StartingColor(entry)
	local hex = entry.color
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 1
end

-- The Maxx defaults: every category off, ready at the default size in its own pastel color, and icons that are styled are sticky.
-- Members start by using their category's style and have no style of their own until they are given one.
function Maxxessibility.MapIcons.Defaults()
	local defaults = {}
	local function Style(entry, on)
		local prefix = PREFIX .. entry.key .. "_"
		defaults[prefix .. "enabled"] = on
		defaults[prefix .. "native"] = false
		defaults[prefix .. "size"] = Maxxessibility.MapIcons.DefaultSize
		defaults[prefix .. "red"], defaults[prefix .. "green"], defaults[prefix .. "blue"], defaults[prefix .. "alpha"] = Maxxessibility.MapIcons.StartingColor(entry)
		return prefix
	end
	for _, category in ipairs(Categories) do
		defaults[Style(category, false) .. "sticky"] = "styled"
	end
	for _, member in ipairs(Members) do defaults[Style(member, false) .. "inherit"] = true end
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

-- Diagnostics only. ESO's global table holds private functions, and merely reading one from add-on code raises a UI
-- error, so the global table is never scanned; each known constant name is looked up directly instead. A number that
-- matches none of these is shown as the number itself.
local CONSTANT_SUFFIXES = {
	ZONE_COMPLETION_TYPE_ = { "NONE", "POINTS_OF_INTEREST", "ACHIEVEMENTS", "FEATURED_ACHIEVEMENTS", "ANTIQUITIES", "DELVES", "FISHING_HOLES", "GROUP_BOSSES", "GROUP_DELVES", "LORE_BOOKS", "MAGES_GUILD_BOOKS", "MUNDUS_STONES", "PUBLIC_DUNGEONS", "QUESTS", "SET_STATIONS", "SKYSHARDS", "STRIKING_LOCALES", "TREASURE_MAPS", "WAYSHRINES", "WORLD_EVENTS" },
	POI_TYPE_ = { "NONE", "ACHIEVEMENT", "GROUP_DUNGEON", "HOUSE", "WAYSHRINE" },
	MAP_FILTER_ = { "NONE", "ARENAS", "DUNGEONS", "HOUSES", "TRIALS", "WAYSHRINES" },
	INSTANCE_TYPE_ = { "NONE", "SOLO", "GROUP", "RAID", "PUBLIC", "DELVE" },
}

local function ConstantName(prefix, value)
	for _, suffix in ipairs(CONSTANT_SUFFIXES[prefix] or {}) do
		local constant = _G[prefix .. suffix]
		if constant ~= nil and constant == value then return suffix end
	end
	return tostring(value)
end


local function CompletionName(value) return ConstantName("ZONE_COMPLETION_TYPE_", value) end

local function PlainName(name)
	if type(name) ~= "string" then return nil end
	if type(zo_strformat) == "function" then name = zo_strformat("<<1>>", name) end
	return name
end

-- ESO pin type number to member, for members ESO identifies by pin type alone. Built when the add-on starts, because a
-- constant ESO does not define on this platform is simply skipped.
local pinTypeMembers = {}
local function BuildPinTypes()
	pinTypeMembers = {}
	for _, member in ipairs(Members) do
		local value = member.pinConstant and _G[member.pinConstant]
		if value ~= nil then pinTypeMembers[value] = member.key end
	end
end

local function FastTravelPOI(node)
	if type(GetFastTravelNodePOIIndicies) ~= "function" then return nil end
	return GetFastTravelNodePOIIndicies(node)
end

-- ESO's own rule for a travel icon: the map filter override first, then the kind of place, then raids are Trials and
-- every other instance is a Dungeon. Falls back to the house id and group dungeon type if ESO does not offer the new rule.
local function TravelMember(node)
	if not node or type(GetFastTravelNodeInfo) ~= "function" then return "wayshrines" end
	local poiType = select(7, GetFastTravelNodeInfo(node))
	local modern = POI_TYPE_WAYSHRINE ~= nil and POI_TYPE_HOUSE ~= nil
	if not modern then
		if type(GetFastTravelNodeHouseId) == "function" and (GetFastTravelNodeHouseId(node) or 0) ~= 0 then return "houses" end
		if POI_TYPE_GROUP_DUNGEON ~= nil and poiType == POI_TYPE_GROUP_DUNGEON then return "dungeons" end
		return "wayshrines"
	end
	local zoneIndex, poiIndex = FastTravelPOI(node)
	if zoneIndex ~= nil and poiIndex ~= nil and type(GetPOIMapFilterOverride) == "function" and MAP_FILTER_NONE ~= nil then
		local override = GetPOIMapFilterOverride(zoneIndex, poiIndex)
		if override ~= MAP_FILTER_NONE then
			for name, key in pairs(FILTER_MEMBERS) do
				if _G[name] ~= nil and override == _G[name] then return key end
			end
		end
	end
	if poiType == POI_TYPE_HOUSE then return "houses" end
	if poiType == POI_TYPE_WAYSHRINE then return "wayshrines" end
	if INSTANCE_TYPE_RAID ~= nil and type(GetPOIInstanceType) == "function" and zoneIndex ~= nil and poiIndex ~= nil
		and GetPOIInstanceType(zoneIndex, poiIndex) == INSTANCE_TYPE_RAID then return "trials" end
	return "dungeons"
end

-- Diagnostics only: what ESO itself says about a pin, so a wrong sort can be traced to ESO's own data.
-- Returns a signature that groups alike pins, and one example name.
local function Detail(pin)
	local parts, example = { "pin type " .. tostring(Call(pin, "GetPinTypeAndTag")) }, nil
	if Call(pin, "IsFastTravelWayShrine") then
		local node = Call(pin, "GetFastTravelNodeIndex")
		if node and type(GetFastTravelNodeInfo) == "function" then
			local _, name, _, _, icon, _, poiType = GetFastTravelNodeInfo(node)
			parts[#parts + 1] = "travel type " .. ConstantName("POI_TYPE_", poiType)
			local zoneIndex, poiIndex = FastTravelPOI(node)
			if zoneIndex ~= nil and poiIndex ~= nil and type(GetPOIMapFilterOverride) == "function" then
				local override = GetPOIMapFilterOverride(zoneIndex, poiIndex)
				if override ~= nil and override ~= MAP_FILTER_NONE then parts[#parts + 1] = "filter " .. ConstantName("MAP_FILTER_", override) end
			end
			if zoneIndex ~= nil and poiIndex ~= nil and type(GetPOIInstanceType) == "function" then
				local instance = GetPOIInstanceType(zoneIndex, poiIndex)
				if instance ~= nil and instance ~= INSTANCE_TYPE_NONE then parts[#parts + 1] = "instance " .. ConstantName("INSTANCE_TYPE_", instance) end
			end
			if type(icon) == "string" then parts[#parts + 1] = "icon " .. icon:match("([^/]*)$") end
			example = PlainName(name)
		end
	elseif Call(pin, "IsPOI") then
		local poiIndex, zoneIndex = Call(pin, "GetPOIIndex"), Call(pin, "GetPOIZoneIndex")
		if poiIndex ~= nil and zoneIndex ~= nil and type(GetPOIInfo) == "function" then
			local name, _, _, _, icon = GetPOIInfo(zoneIndex, poiIndex)
			if type(icon) == "string" then parts[#parts + 1] = "icon " .. icon:match("([^/]*)$") end
			example = PlainName(name)
		end
		local completion = CompletionType(pin)
		if completion ~= nil then parts[#parts + 1] = "completion " .. CompletionName(completion) end
	end
	return table.concat(parts, ", "), example
end

-- Whitelist only: pins that match no member (including every PvP and battleground pin) are never touched.
local function Classify(pin)
	if Call(pin, "IsFastTravelWayShrine") then return TravelMember(Call(pin, "GetFastTravelNodeIndex")) end
	local pinType = Call(pin, "GetPinTypeAndTag")
	if Call(pin, "IsPOI") or (MAP_PIN_TYPE_POI_SUGGESTED ~= nil and pinType == MAP_PIN_TYPE_POI_SUGGESTED) then
		local completion = CompletionType(pin)
		if completion ~= nil and ZONE_COMPLETION_TYPE_GROUP_DELVES ~= nil and completion == ZONE_COMPLETION_TYPE_GROUP_DELVES then return "groupDelves" end
		if Call(pin, "IsDelvePin") then return "delves" end
		if Call(pin, "IsPublicDungeonPin") then return "publicDungeons" end
		if completion ~= nil then
			for name, key in pairs(COMPLETION_MEMBERS) do
				if _G[name] ~= nil and completion == _G[name] then return key end
			end
		end
		return "otherPois"
	end
	if Call(pin, "IsSkyshard") or (MAP_PIN_TYPE_SKYSHARD_SUGGESTED ~= nil and pinType == MAP_PIN_TYPE_SKYSHARD_SUGGESTED) then return "skyshards" end
	if pinType ~= nil and pinTypeMembers[pinType] then return pinTypeMembers[pinType] end
	if Call(pin, "IsAntiquityDigSitePin") then return "digSites" end
	if Call(pin, "IsCompanion") then return "companion" end
	if Call(pin, "IsGroup") then return "groupMembers" end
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
	BuildPinTypes()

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
		local counts, total, unstyled, otherTypes, unstyledTypes, details = {}, 0, 0, {}, {}, {}
		for _, pin in ZO_WorldMap_GetPinManager():ActiveObjectIterator() do
			total = total + 1
			local ok, key = pcall(Classify, pin)
			local detailOk, signature, example = pcall(Detail, pin)
			if not detailOk then signature, example = "detail unavailable", nil end
			local label = (ok and key or "left as ESO draws") .. ": " .. signature
			local entry = details[label]
			if not entry then
				entry = { count = 0, example = example }
				details[label] = entry
			end
			entry.count = entry.count + 1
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
		for _, member in ipairs(Members) do
			if counts[member.key] then parts[#parts + 1] = categoryByKey[member.category].title .. " - " .. member.title .. " " .. counts[member.key] end
		end
		local found = #parts > 0 and table.concat(parts, ", ") or "none"
		local lines = { "!Maxxessibility map icons: " .. total .. " pins on the current map, " .. unstyled .. " left as ESO draws them.", "Icon types found: " .. found .. "." }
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
		-- One line per kind of pin ESO reports, so a wrong sort can be traced to ESO's own data.
		local labels = {}
		for label in pairs(details) do labels[#labels + 1] = label end
		table.sort(labels)
		for index, label in ipairs(labels) do
			if index > MAX_DETAIL_LINES then
				lines[#lines + 1] = "Detail: " .. (#labels - MAX_DETAIL_LINES) .. " more kinds not shown."
				break
			end
			local entry = details[label]
			lines[#lines + 1] = "Detail: " .. label .. " x" .. entry.count .. (entry.example and (", e.g. " .. entry.example) or "")
		end
		return lines
	end

	local missing = Missing()
	if #missing > 0 then
		d("!Maxxessibility: map icon styling unavailable. Missing: " .. table.concat(missing, ", "))
		return function() end, Diagnose, function() return true end
	end

	-- A member that uses its category's style reads the category's values; otherwise it reads its own.
	local function StyleOf(key)
		local source = current[PREFIX .. key .. "_inherit"] == false and key or memberByKey[key].category
		local prefix = PREFIX .. source .. "_"
		if not current[prefix .. "enabled"] then return end
		local scale = current[prefix .. "size"] / 100
		-- A style set to ESO's own color is still resized but never tinted.
		if current[prefix .. "native"] then return scale end
		return scale, current[prefix .. "red"], current[prefix .. "green"], current[prefix .. "blue"], current[prefix .. "alpha"]
	end

	local function Style(pin)
		if not current.enabled then return end
		local key = Classify(pin)
		if key then return StyleOf(key) end
	end

	-- Whether the map's reticle may slide onto this icon: its category says all, none, or only the icons that are styled.
	-- An icon in no category is never sticky.
	local function IsSticky(pin)
		local key = Classify(pin)
		if not key then return false end
		local mode = current[PREFIX .. memberByKey[key].category .. "_sticky"]
		if mode == "all" then return true end
		return mode == "styled" and StyleOf(key) ~= nil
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
	end, Diagnose, IsSticky
end
