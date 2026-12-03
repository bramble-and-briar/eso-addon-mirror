-- PB's HarvestMap
-- Author: PinkBanther
--
-- Remembers where the player harvested something and shows those places on the minimap and in the world.
-- The idea of a map of harvest nodes is HarvestMap's (by Shinni). No code, artwork or data of that add-on is used here:
-- its licence (CC BY-NC-ND) does not allow changed copies, and a console needs a different build anyway.
--
-- HOW IT STAYS LIGHT
--   * nothing is hooked and nothing is drawn by the world map's pin manager: only the nearest few are drawn (48 on the map and 20 in the world unless the player asks
--     for more), with textures that are made once and reused;
--   * nodes are kept as short strings per zone; only the zone the player is in is unpacked;
--   * the unpacked nodes are looked through once per 25 m of movement, not per frame. Between two looks only the few
--     near ones are touched. Per frame there is nothing but the turn of the visible 3D markers towards the camera;
--   * no table and no closure is made in a tick that has nothing new to do (tests/run.lua measures it).
--
-- All positions are RAW world centimetres (GetUnitRawWorldPosition): +X is east, +Z is south, Y is the height. That is
-- what WorldPositionToGuiRender3DPosition takes, so the 3D part needs no map at all (see PB's WayPoint).

PBS_HARVESTMAP = {
	name = "PBsHarvestMap",
	baseTitle = "PB’s HarvestMap",
	author = "PinkBanther",
	version = "0.4.0",
	slash = "/pbhm",
	longSlash = "/pbharvestmap",
	loaded = {}, -- a file marks itself here on its last line
	startErrors = {},
	defaults = {
		enabled = true,
		map = true, -- icons on the minimap
		world = true, -- markers in the world
		type1 = true, -- ore and jewelry dust
		type2 = true, -- fibre
		type3 = true, -- wood
		type4 = true, -- runestones and psijic portals
		type5 = true, -- mushrooms
		type6 = true, -- flowers
		type7 = true, -- water plants
		type8 = true, -- herbalist's satchels
		type9 = true, -- crimson nirnroot
		type10 = true, -- water
		type11 = true, -- giant clams
		type12 = true, -- treasure chests
		type13 = true, -- heavy sacks
		type14 = true, -- Thieves Troves
		type15 = true, -- safeboxes
		type16 = true, -- hidden stashes
		type17 = true, -- fishing places
		type18 = true, -- resources near by whose kind is not known yet
		live = true, -- resources near by that nobody has harvested yet, from the compass (Live.lua)
		liveRecord = false, -- ... are recorded when they were seen from near by
		compassIcons = true, -- ... have a pin on the compass
		mapSize = 20, -- pixels
		mapOpacity = 100, -- percent
		range = 1000, -- metres, 3D
		worldCount = 20, -- markers at most
		mapCount = 48, -- icons on the minimap at most
		liveRange = 1000, -- metres, how far the compass is asked for resources
		worldSize = 100, -- percent
		worldOpacity = 85, -- percent
		throughWalls = true,
		hideMinutes = 0, -- a node that was just harvested is not shown for this long
	},
}
local A = PBS_HARVESTMAP

do
	local manager = GetAddOnManager and GetAddOnManager()
	if manager then
		for index = 1, manager:GetNumAddOns() do
			local name, title = manager:GetAddOnInfo(index)
			if name == A.name and title then
				local plain = title:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
				A.version = plain:match("(%d+[%d%.]*)%s*$") or A.version
				break
			end
		end
	end
end
A.title = A.baseTitle .. " " .. A.version

-- The kinds and their order are HarvestMap's (its PINTYPES), so that the two read alike; the pictures are this add-on's own.
A.TYPES = 18
A.ORE, A.FIBRE, A.WOOD, A.RUNE, A.MUSHROOM, A.FLOWER, A.WATERPLANT, A.HERBALIST, A.CRIMSON = 1, 2, 3, 4, 5, 6, 7, 8, 9
A.WATER, A.CLAM, A.CHEST, A.SACK, A.TROVE, A.SAFEBOX, A.STASH, A.FISHING, A.UNKNOWN = 10, 11, 12, 13, 14, 15, 16, 17, 18
A.TYPE_KEYS = {}
for kind = 1, A.TYPES do
	A.TYPE_KEYS[kind] = "type" .. kind
end

A.RANGES = {
	mapSize = { 8, 40 },
	mapOpacity = { 20, 100 },
	range = { 20, 1000 },
	worldCount = { 5, 100 },
	mapCount = { 10, 200 },
	liveRange = { 100, 1000 },
	worldSize = { 40, 250 },
	worldOpacity = { 20, 100 },
	hideMinutes = { 0, 30 },
}

A.diag = { errors = 0, lastError = nil, scans = 0, recorded = 0, merged = 0, ignored = nil, placements = 0 }

local floor, max, min = math.floor, math.max, math.min

function A:Validate(key, value, default)
	local range = self.RANGES[key]
	if range then
		local n = tonumber(value)
		if not n or n ~= n then
			return default
		end
		return floor(max(range[1], min(range[2], n)) + 0.5)
	end
	if type(value) ~= type(default) then
		return default
	end
	return value
end

-- Whatever is in the saved file, the add-on runs on values it can use.
function A:Sanitize()
	local sv = self.sv
	for key, default in pairs(self.defaults) do
		sv[key] = self:Validate(key, sv[key], default)
	end
	-- Up to 0.1.1 the default was 5 minutes: with no data to begin with, the first place harvested was the only one known and
	-- was not shown, so the add-on seemed to draw nothing. The old default is in the saved file, so it is changed here once.
	if type(sv.rev) ~= "number" then
		if sv.hideMinutes == 5 then
			sv.hideMinutes = 0
		end
		sv.rev = 2
	end
	-- 0.2.1: the radii are as wide as they go unless the player chose otherwise (60 and 500 were the defaults up to 0.2.0)
	if sv.rev < 3 then
		if sv.range == 60 then
			sv.range = self.defaults.range
		end
		if sv.liveRange == 500 then
			sv.liveRange = self.defaults.liveRange
		end
		sv.rev = 3
	end
	if sv.rev < 4 then -- 0.2.2 could learn a wrong ratio of distances
		sv.units = {}
		sv.rev = 4
	end
	if type(sv.nodes) ~= "table" then
		sv.nodes = {}
	end
	-- Up to 0.2.7 the compass was read as if everything were measured from the player and the bar were even: resources were put
	-- down metres off, and some of those were marked as measured. That mark goes, so that they can be put right.
	if sv.rev < 5 then
		sv.units = {}
		for _, chunks in pairs(sv.nodes) do
			if type(chunks) == "table" then
				self:ForgetMeasured(chunks)
			end
		end
		sv.rev = 5
	end
	-- Up to 0.2.9 the sizes of the pins changed by a thousandth for a metre. If a console rounds them, what was learned and measured from
	-- them may be off by metres. It is learned anew, and places that were gathered can be put right again.
	if sv.rev < 6 then
		sv.sizesOk, sv.compassModel, sv.compassBar = nil, nil, nil
		for _, chunks in pairs(sv.nodes) do
			if type(chunks) == "table" then
				self:ForgetMeasured(chunks)
			end
		end
		sv.rev = 6
	end
	-- 0.4.0, as HarvestMap does it: only what the player took or opened is written down. Writing down estimates made bad ones
	-- last for ever. What was written down before is drawn only while the compass shows a resource there (see Near.lua).
	if sv.rev < 7 then
		sv.liveRecord = false
		sv.rev = 7
	end
	if type(sv.scale) ~= "table" then
		sv.scale = {}
	end
	for mapId, value in pairs(sv.scale) do
		local good = type(value) == "number" and value > 0 and value < 1
		if type(value) == "table" then
			good = true
			for i = 1, 4 do
				local v = value[i]
				if type(v) ~= "number" or v ~= v or v <= -1 or v >= 1 then
					good = false
				end
			end
			good = good and value[1] > 0 and value[4] > 0
		end
		if type(mapId) ~= "number" or not good then
			sv.scale[mapId] = nil
		end
	end
	if type(sv.names) ~= "table" then
		sv.names = {}
	end
	for name, kind in pairs(sv.names) do
		if type(name) ~= "string" or type(kind) ~= "number" or kind ~= floor(kind) or kind < 1 or kind >= self.UNKNOWN then
			sv.names[name] = nil
		end
	end
	-- the compass call was started and never finished: the game showed its error dialog (see Live.lua)
	if sv.probePending then
		sv.probePending, sv.probeBad = nil, true
	end
	if type(sv.clean) ~= "table" then
		sv.clean = {}
	end
	if type(sv.units) ~= "table" then
		sv.units = {}
	end
	for zone, value in pairs(sv.units) do
		if type(zone) ~= "number" or type(value) ~= "number" or not (value > 0.3 and value < 3) then
			sv.units[zone] = nil
		end
	end
	if type(sv.nwZone) ~= "boolean" then
		sv.nwZone = nil
	end
end

function A:Set(key, value)
	if self.defaults[key] == nil then
		return
	end
	self.sv[key] = self:Validate(key, value, self.defaults[key])
	self:OnSettingChanged(key)
end

function A:Reset()
	for key, value in pairs(self.defaults) do
		self.sv[key] = value
	end
	self:OnSettingChanged()
end

function A.IsNumber(v)
	return type(v) == "number" and v > -math.huge and v < math.huge
end

-- zone, x, y, z; nil when the player has no position.
function A.PlayerWorld()
	local zone, x, y, z = GetUnitRawWorldPosition("player")
	if not (A.IsNumber(zone) and zone > 0 and A.IsNumber(x) and A.IsNumber(y) and A.IsNumber(z)) or (x == 0 and z == 0) then
		return nil
	end
	return zone, x, y, z
end

A.loaded.Core = true
