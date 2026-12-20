local DEBUG = HashString(GetDisplayName()) == 1558608849
local df = DEBUG and df or function(...) end


local ADDON_NAME = 'NewMapPins'
local ADDON_VERSION = 'X'
local EVENT_NAMESPACE = ADDON_NAME..'_EVENT_NAMESPACE'

local abs = math.abs

local PANELS = {
	'pvePanel',
	'pvpPanel',
	'imperialPvPPanel',
	-- 'jerallPvPPanel',
	'battlegroundPanel',
	'globalPanel',
}

local function _t(filename)
	return ('/%s/textures/%s'):format(ADDON_NAME, filename)
end

local function _a(atlasName)  -- TODO: move textures to main folder
	return ('/%s/AtlasCreator/out/%s'):format(ADDON_NAME, atlasName)
end

local GET_FILE_NAME_CACHE = {}  -- temp measure until full rework of data
local function _getFileName()
	local mapTileTexture = GetMapTileTexture()

	if not GET_FILE_NAME_CACHE[mapTileTexture] then
		GET_FILE_NAME_CACHE[mapTileTexture] = mapTileTexture:match('[^\\/]+$'):lower():gsub('%.dds$', ''):gsub('_[0-9]+$', '')
	end

	return GET_FILE_NAME_CACHE[mapTileTexture]
end

local function GetCroppedAchievementInfo(id)
    local name, _, _, icon = GetAchievementInfo(id)
    return (name:gsub('<<player{([^/}]+)/[^}]+}>>', '%1')), icon
end

local function ShowInInformationTooltip(icon, name, ...)
	local n = select('#', ...)

	if IsInGamepadPreferredMode() then
		local tg = ZO_MapLocationTooltip_Gamepad
		tg:LayoutIconStringLine(tg.tooltip, icon, zo_strformat('<<1>>', name), tg.tooltip:GetStyle('mapLocationTooltipWayshrineHeader'))

		for i = 1, n do
			local text = select(i, ...)
			if text ~= nil then
				tg:LayoutIconStringLine(tg.tooltip, nil, zo_strformat('<<1>>', text), tg.tooltip:GetStyle('mapRecallCost'))
			end
		end
	else
		-- InformationTooltip:AddLine(text, '', r, g, b, lineAnchor, modifyTextType, textAlignment, setToFullSize, minWidth, lineSpacing)
		InformationTooltip:AddLine(zo_strformat('<<1>> <<2>>',zo_iconFormat(icon, 24, 24), name), 'ZoFontGameOutline', ZO_SELECTED_TEXT:UnpackRGB())

		for i = 1, n do
			local text = select(i, ...)
			if text ~= nil then
				ZO_Tooltip_AddDivider(InformationTooltip)
				InformationTooltip:AddLine(zo_strformat('<<1>>', text), '', ZO_HIGHLIGHT_TEXT:UnpackRGB())
			end
		end
	end
end

local function GetSlotIndexForTrophyItemId(bagId, wantedItemId)
	for _, itemData in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, bagId)) do
		if itemData and itemData.itemType == ITEMTYPE_TROPHY then
			local itemId = GetItemId(bagId, itemData.slotIndex)
			if itemId == wantedItemId then
				return itemData.slotIndex
			end
		end
	end
end

-- ----------------------------------------------------------------------------

-- TODO: what 1..21 means? No 20?  #default_filters_initial
local DEFAULTS = {
    [1] = true,
    [2] = true,
    [3] = true,
    [4] = false,
    [5] = true,
    [6] = false,
    [7] = true,
    [8] = true,
    [9] = false,
    [10] = false,
    [11] = false,
    [12] = false,
    [13] = false,
    [14] = false,
    [15] = false,
    [16] = false,
    [17] = false,
    [18] = false,
    [19] = false,
    [21] = true,
    closedTimeBreaches = {},
    show = {},
    allFish = false,
    -- ColorLore = false
}

local DEFAULTS_GLOBAL = {
    asyncUpdates = true,  -- TODO: expose in settings; false uses synchronous update path
    pinsize = 20,
	userPins = {
		thievesTroves = {},
		chests = {}
	},
}

local DEFAULT_PIN_SIZE = 24
local DEFAULT_PIN_DRAW_LEVEL = 101

-- TODO: #rearrange_pin_type_indices #add_new_pin_type
local DELVE_BOSSES = 1
local DELVE_BOSSES_DONE = 2
local SKYSHARDS = 3
local SKYSHARDS_DONE = 4  -- TODO: #skyshards_done_placeholder
local LOREBOOKS = 5
-- local LOREBOOKS_DONE = 1005
local TREASURE_MAPS = 6
local TREASURE_CHESTS = 7
local UNKNOWN_POI = 8
local UNDAUNTED = 9
local WORLD_ACHIEVEMENTS = 10
local ORSINIUM = 11
local THIEVES_GUILD = 12
local MORROWIND = 13
local SUMMERSET = 14
local TIME_RIFTS = 15
local SHRINES = 16
local FISHING_NODES = 17
local CLOCKWORK_CITY = 18
local MURKMIRE = 19
local ELSWEYR = 20
local VOLENDRUNG = 21
local MARKARTH = 22
local GREYMOOR = 23
local ANTIQUITIES = 24
local BLACKWOOD = 25
local IMPERIAL_CITY = 26
local PORTALS = 27
local HIGH_ISLE = 28
local FIRESONG = 29
local NECROM = 30
local GOLD_ROAD = 31
local SEASONS_OF_THE_WORM_CULT = 32
local DYNAMIC_ENCOUNTERS = 33

local PANEL_PVE = 'pvePanel'
local PANEL_PVP = 'pvpPanel'
local PANEL_IC = 'imperialPvPPanel'

-- local function _simpleCoordinatesFrom(table)
-- 	return function(self, canvas)
-- 		local map = _getFileName()
-- 		local pinData = MP[table][map]
-- 		for i = 1, #pinData do
-- 			local pinDatum = pinData[i]
-- 			canvas:Add(pinDatum[1], pinDatum[2], 0, 0, 32, 32, nil, {i, map})
-- 		end
-- 	end
-- end


local DUMMY_ITEM_LINK = '|H1:item:%d:359:50:0:0:0:0:0:0:0:0:0:0:0:0:1:0:0:0:10000:0|h|h'

local addon = {}
local PinTypes = {}

PinTypes[DELVE_BOSSES] = {
	name = MAP_PINS_SI_DELVE_BOSSES,  -- TODO: think about direct GetText vs late evaluation
	labelIcon = '/esoui/art/icons/poi/poi_groupboss_incomplete.dds',  -- TODO: avoid duplication?
	maxDistance = 0.05,
	level = 30,
	texture = '/esoui/art/icons/poi/poi_groupboss_incomplete.dds',
	size = 30,
	coords = 'Bosses',
	panels = {PANEL_PVE, PANEL_PVP},
	getPins = function(self)
		local map = _getFileName()
		local pinData = MP['Bosses'][map]

		if not pinData then return end  -- TODO: add diagnostic warn

		local out = {}
		for i = 1, #pinData do
			local pinDatum = pinData[i]
			local achievementId, criterionIndex = pinDatum[3], pinDatum[4]
			local itemIds = pinDatum[5]
			local description, numCompleted, numRequired = GetAchievementCriterion(achievementId, criterionIndex)
			if numCompleted ~= numRequired then
				out[#out+1] = {
					x = pinDatum[1],
					y = pinDatum[2],
					tag = {achievementId, criterionIndex, itemIds},
				}
			end
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local name, description, points, icon, completed, date, time = GetAchievementInfo(tag[1])

			local text1, text2
			if tag[3] then
				local temp = {'  Set items:'}
				for _, itemId in pairs(tag[3]) do
					temp[#temp+1] = DUMMY_ITEM_LINK:format(itemId)
				end
				text2 = table.concat(temp, '\n')
			else
				if tag[2] then
					text1 = GetAchievementCriterion(tag[1], tag[2])
				end
			end

			if tag[2] then
				name = ('[%d] %s'):format(tag[2], name)
			end

			ShowInInformationTooltip(icon, name, text1, text2)
		end,
	},
}
-- TODO: STYLE IT LATER
PinTypes[DELVE_BOSSES_DONE] = {
	name = MAP_PINS_SI_DELVE_BOSSES_DONE,
	labelIcon = '/esoui/art/icons/poi/poi_groupboss_complete.dds',
	maxDistance = 0.05,
	level = 30,
	texture = '/esoui/art/icons/poi/poi_groupboss_complete.dds',
	size = 30,
	panels = {PANEL_PVE, PANEL_PVP},
	getPins = function(self)
		local map = _getFileName()
		local pinData = MP['Bosses'][map]

		if not pinData then return end  -- TODO: add diagnostic warn

		local out = {}
		for i = 1, #pinData do
			local pinDatum = pinData[i]
			local achievementId, criterionIndex = pinDatum[3], pinDatum[4]
			local itemIds = pinDatum[5]
			local description, numCompleted, numRequired = GetAchievementCriterion(achievementId, criterionIndex)
			if numCompleted == numRequired then
				out[#out+1] = {
					x = pinDatum[1],
					y = pinDatum[2],
					tag = {achievementId, criterionIndex, itemIds},
				}
			end
		end

		return out
	end,
	tooltip = PinTypes[DELVE_BOSSES].tooltip,
}

local function _getFixedSkyshardZoneId(zoneId)
	local dsf = MP.dumbSkyshardFix

	if dsf[zoneId] then
		zoneId = dsf[zoneId]
	end

	return zoneId
end

local function _getSkyshardPins(acquired)
	local map = _getFileName()
	local pinData = MP['SkyShards'][map]

	local zoneId = _getFixedSkyshardZoneId(GetZoneId(GetCurrentMapZoneIndex()))
	local skyshardAchievements = MP.SkyshardZoneAchievements[zoneId]
	if not skyshardAchievements then
		zoneId = _getFixedSkyshardZoneId(GetParentZoneId(zoneId))
		skyshardAchievements = MP.SkyshardZoneAchievements[zoneId]
	end

	if not (pinData or skyshardAchievements) then return end  -- TODO: add diagnostic warn

	local out = {}

	if skyshardAchievements then
		for _, achievementId in pairs(skyshardAchievements) do
			for criterionIndex = 1, GetNumSkyshardsInAchievement(achievementId) do  -- TODO: U51 skyshardIndex == criterionIndex?
				local skyshardId = GetAchievementSkyshardId(achievementId, criterionIndex)  -- TODO: U52 GetAchievementCriterionSkyshardId
				local skyshardDiscoveryStatus = GetSkyshardDiscoveryStatus(skyshardId)
				if (skyshardDiscoveryStatus == SKYSHARD_DISCOVERY_STATUS_ACQUIRED) == acquired then
					local normalizedX, normalizedY, inMap = GetNormalizedPositionForSkyshardId(skyshardId)
					if inMap and normalizedX > 0 and normalizedX < 1 and normalizedY > 0 and normalizedY < 1 then
						out[#out+1] = {
							x = normalizedX,
							y = normalizedY,
							tag = {achievementId, criterionIndex, skyshardId},
						}
					end
				end
			end
		end
	end

	if pinData then
		for i = 1, #pinData do
			local pinDatum = pinData[i]
			local skyshardId = pinDatum[5]  -- TODO: what about 3 and 4? Why logic in legacy is so complex? Ask about DumbSkyshardFix #skyshard_parent_map_fix #skyshard_tooltip_legacy_fields
			local skyshardDiscoveryStatus = GetSkyshardDiscoveryStatus(skyshardId)
			if (skyshardDiscoveryStatus == SKYSHARD_DISCOVERY_STATUS_ACQUIRED) == acquired then
				out[#out+1] = {
					x = pinDatum[1],
					y = pinDatum[2],
					tag = {pinDatum[3], pinDatum[4], skyshardId},
				}
			end
		end
	end

	return out
end

--[=[
local function _getSkyshardPinsV2()
	local lookup = {}
	if pinData then
		for i = 1, #pinData do
			local pinDatum = pinData[i]
			lookup[pinDatum[5]] = pinDatum
		end
	end

	local numSkyshardsInZone = GetNumSkyshardsInZone(zoneId)
	for skyshardIndex = 1, numSkyshardsInZone do
		local skyshardId = GetZoneSkyshardId(zoneId, skyshardIndex)
		local normalizedX, normalizedY, isShownInCurrentMap = GetNormalizedPositionForSkyshardId(skyshardId)

		local skyshardDiscoveryStatus = GetSkyshardDiscoveryStatus(skyshardId)
		if (skyshardDiscoveryStatus == SKYSHARD_DISCOVERY_STATUS_ACQUIRED) == acquired then

			if not isShownInCurrentMap then
				if lookup[skyshardId] then
					normalizedX = lookup[skyshardId][1]
					normalizedY = lookup[skyshardId][2]
				else
					df('.4%f .4%f', normalizedX, normalizedY)
				end
			end

			out[#out+1] = {
				x = normalizedX,
				y = normalizedY,
				tag = {nil, nil, skyshardId},
			}
		end
	end
end
--]=]

PinTypes[SKYSHARDS] = {
	name = MAP_PINS_SI_SKYSHARDS,
	labelIcon = _t('Skyshard_1.dds'),
	maxDistance = 0.05,
	level = 100,
	texture = _t('Skyshard_1.dds'),  -- TODO: #skyshard_seen_texture
	size = 32,
	panels = {PANEL_PVE, PANEL_PVP, PANEL_IC},
	getPins = function() return _getSkyshardPins(false) end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local name, description, points, icon, completed, date, time = GetAchievementInfo(tag[1])
			local text = GetSkyshardHint(tag[3])  -- TODO: is it OK?
			-- if tag[2] then text = GetAchievementCriterion(tag[1], tag[2]) end  -- TODO: is it OK?

			if tag[2] then
				name = ('[%d] %s'):format(tag[2], name)
			end

			ShowInInformationTooltip(icon, name, text)
		end,
	},
}

PinTypes[SKYSHARDS_DONE] = {  -- TODO: #pintypes_skyshards_done_comment
	name = MAP_PINS_SI_SKYSHARDS_DONE,
	labelIcon = '/esoui/art/mappins/skyshard_complete.dds',
	maxDistance = 0.05,
	level = 100,
	texture = '/esoui/art/tutorial/gamepad/achievement_categoryicon_skyshards.dds',
	size = 28,
	panels = {PANEL_PVE, PANEL_PVP},
	getPins = function() return _getSkyshardPins(true) end,
	tooltip = PinTypes[SKYSHARDS].tooltip,
}

PinTypes[LOREBOOKS] = {
	name = MAP_PINS_SI_LOREBOOKS,
	labelIcon = _t('Lorebook_1.dds'),
	maxDistance = 0.05,
	level = 100,
	texture = _t('Lorebook_1.dds'),
	tint = ZO_ColorDef:New(.6, .6, 1, .8),  -- TODO: tint
	panels = {PANEL_PVE, PANEL_PVP, PANEL_IC},
	getPins = function(self)
		local map = _getFileName()
		local pinData = MP['Lorebooks'][map]

		if not pinData then return end  -- TODO: add diagnostic warn

		local out = {}
		for i = 1, #pinData do
			local pinDatum = pinData[i]
			local collectionIndex, bookIndex = pinDatum[3], pinDatum[4]
			local title, icon, known, bookId = GetLoreBookInfo(1, collectionIndex, bookIndex)
			if not known then
				out[#out+1] = {
					x = pinDatum[1],
					y = pinDatum[2],
					tag = bookId,
					-- TODO: feature: can do dirrerent textures for different books
				}
			end
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local categoryIndex, collectionIndex, bookIndex = GetLoreBookIndicesFromBookId(tag)
			local title, icon, known, bookId = GetLoreBookInfo(categoryIndex, collectionIndex, bookIndex)

			local name = ('[%d] %s'):format(bookIndex, title)

			ShowInInformationTooltip(icon, name)
		end,
	},
	compassTextures = {
		_t('Lorebook_1.dds')
	},
}

-- PinTypes_[LOREBOOKS_DONE] = {
--  name = MAP_PINS_SI_LOREBOOKS_DONE,
-- 	maxDistance=0.05,level=30,texture=texture('Lorebook_2.dds'),k=1,tint=ZO_ColorDef:New(.6,.6,1,.8)
--  coords = 'Lorebooks',
-- }

local TREASURE_MAP_TEXTURES = {
	['staff']    = 5,
    ['2hsword']  = 6,
    ['bow']      = 7,
    ['1haxe']    = 8,
    ['shield']   = 9,
    ['2haxe']    = 10,
    ['dagger']   = 11,
    ['1hhammer'] = 12,
    ['1hsword']  = 13,
    ['2hhammer'] = 14,
}

-- TODO: kinda meh because you have to keet it and table above in sync with atlas...
-- TODO: it can be not required, see `tooltip` question
-- local TREASURE_MAPS_ICONS = {
--     ["../textures/Treasure_1.dds"] = 1,
-- 	-- ...
-- }

local TREASURE_MAPS_SPECIAL_TINT = ZO_ColorDef:New(1, .3, .3, 1)
local treasureMapsLastMap
PinTypes[TREASURE_MAPS] = {
	name = MAP_PINS_SI_TREASURE_MAPS,
	labelIcon = _t('Treasure_1.dds'),
	maxDistance = 0.05,
	size = 34,
	atlas = _a('TREASURE_MAPS.dds'),
	atlasW = 7,
	atlasH = 2,
	panels = {PANEL_PVE, PANEL_PVP},
	getPins = function(self)
		local map = _getFileName()
		local pinData = MP['TreasureMaps'][map]

		if not pinData then return end  -- TODO: add diagnostic warn

		-- TODO: have not checked if it can be optimized further
		local backpackTrophies = {}
		for _, itemData in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
			if itemData and itemData.itemType == ITEMTYPE_TROPHY then
				local itemId = GetItemId(BAG_BACKPACK, itemData.slotIndex)
				backpackTrophies[itemId] = itemData  -- TODO: it overwrites (OK imo, reevaluate later)
			end
		end

		local youCanFind = {}

		local out = {}
		for i = 1, #pinData do
			local pinDatum = pinData[i]
			local itemId, someIdentifier = pinDatum[3], pinDatum[4]

			local itemData = backpackTrophies[itemId]
			if itemData then
				local atlasIndex = 1  -- TODO: 1 is never used?
				local tint
				if someIdentifier then
					if type(someIdentifier) == 'string' then
						atlasIndex = TREASURE_MAP_TEXTURES[someIdentifier]
						tint = TREASURE_MAPS_SPECIAL_TINT  -- tested with Glenmoril Wyrd Treasure Map: Malabar Tor
					else
						atlasIndex = itemData.stackCount > 1 and 4 or 3
					end
				else
					atlasIndex = 2
				end

				if not atlasIndex then error('No texture selected') end

				out[#out+1] = {
					x = pinDatum[1],
					y = pinDatum[2],
					atlasIndex = atlasIndex,
					tag = {itemId, atlasIndex},
					tint = tint,
				}

				youCanFind[#youCanFind+1] = itemData.name
			end
		end

		-- TODO: default implementation only showed one item. This is kinda spammy tho, switch to turn off?
		if addon.activeTypes[TREASURE_MAPS] and treasureMapsLastMap ~= map and #youCanFind > 0 then
			treasureMapsLastMap = map
			df('In this zone you can find: \n- %s', table.concat(youCanFind, '\n- '))
		end

		return out
	end,
	-- TODO: d('You can find ''..itemData.name..'' in this zone')
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			-- local atlasIndex = tag[2]
			-- local mapIcon = TREASURE_MAPS_ICONS[atlasIndex]  -- TODO: should it show same icon as on map or just item icon?

			local bagId = BAG_BACKPACK
			local slotIndex = GetSlotIndexForTrophyItemId(bagId, tag[1])
			local icon, stack, sellPrice, meetsUsageRequirement, locked, equipType, itemStyleId, functionalQuality, displayQuality = GetItemInfo(bagId, slotIndex)
			local name = ('%s (%d)'):format(GetItemName(bagId, slotIndex), stack)

			ShowInInformationTooltip(icon, name)
		end,
	},
	compassTextures = {
	    _t('Treasure_1.dds'),
		_t('Treasure_2.dds'),
		_t('Treasure_3.dds'),
		_t('Treasure_4.dds'),
		'esoui/art/icons/gear_reach_staff_c.dds',
		'esoui/art/icons/gear_reach_2hsword_c.dds',
		'esoui/art/icons/gear_reach_bow_c.dds',
		'esoui/art/icons/gear_reach_1haxe_c.dds',
		'esoui/art/icons/gear_reach_shield_c.dds',
		'esoui/art/icons/gear_reach_2haxe_c.dds',
		'esoui/art/icons/gear_reach_dagger_c.dds',
		'esoui/art/icons/gear_reach_1hhammer_c.dds',
		'esoui/art/icons/gear_reach_1hsword_c.dds',
		'esoui/art/icons/gear_reach_2hhammer_c.dds',
	},
}

local function _isAbilityUnlocked(abilityId)
	return select(6, GetSkillAbilityInfo(GetSpecificSkillAbilityKeysByAbilityId(abilityId)))
end

local TINT_TREASURE_CHEST_2_TYPE = ZO_ColorDef:New(.6, .6, 1, .8)
local TINT_TREASURE_CHEST_USER_DISCOREVED = ZO_ColorDef:New(.4, 1, .4, .8)
PinTypes[TREASURE_CHESTS] = {
	name = MAP_PINS_SI_TREASURE_CHESTS,
	labelIcon = _t('Chest_1.dds'),
	maxDistance = 0.05,
	level = 100,
	-- texture = _t('Chest_1.dds'),
	atlas = _a('TREASURE_CHESTS.dds'),
	atlasW = 2,
	atlasH = 1,
	size = 26,
	tint = ZO_ColorDef:New(1, 1, 1, .8),  -- tint=ZO_ColorDef:New(.8,.8,.5,.9)
	panels = {PANEL_PVE, PANEL_PVP, PANEL_IC},
	getPins = function(self)
		local map = _getFileName()
		local data = MP['Chests'][map]
		local userData = addon.userPins.chests[map]

		if not data and not userData then return end  -- TODO: add diagnostic warn

		local px, py = GetMapPlayerPosition('player')
		local k = GetMapContentType() == MAP_CONTENT_DUNGEON and 4 or 1

		local findersKeepersUnlocked = _isAbilityUnlocked(74580)
		local chestTypesToDraw = findersKeepersUnlocked and 2 or 1

		local out = {}

		local function _addClosestOnly(coords, atlasIndex, tint)
			for i = 1, #coords do
				local pinDatum = coords[i]
				local x, y = pinDatum[1], pinDatum[2]
				-- if abs(x - px) < 0.08 * k and abs(y - py) < 0.08 * k then
				if true then  -- TODO: revert after testing
					out[#out+1] = {
						x = pinDatum[1],
						y = pinDatum[2],
						atlasIndex = atlasIndex,
						tint = tint
					}
				end
			end
		end

		if data then
			for chestType = 1, chestTypesToDraw do
				local coords = data[chestType]

				if coords then
					local tint = (chestType == 2) and TINT_TREASURE_CHEST_2_TYPE
					_addClosestOnly(coords, 1, tint)
				end
			end
		end

		if userData then
			_addClosestOnly(userData, 2, TINT_TREASURE_CHEST_USER_DISCOREVED)
		end

		return out
	end,
	compassTextures = {
		_t('Chest_1.dds'),
		_t('Chest_2.dds'),
	},
	--[[
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local icon
			local name
			local text

			ShowInformationTooltip(icon, name, text)
		end,
	},
	--]]
}

local UNKNOWN_POI_FILTER_TOOLTIP_TEXT = zo_iconFormat('/esoui/art/icons/poi/poi_areaofinterest_incomplete.dds', 24, 24)..' '..GetString(SI_GAMEPAD_PLAYER_PROGERSS_BAR_UNKNOWN_ZONE)..'\n'  -- Unknown POI
									  ..zo_iconFormat('/esoui/art/icons/poi/poi_crafting_incomplete.dds', 24, 24)..' '..GetString(SI_SPECIALIZEDITEMTYPE213)..'\n'  -- Crafting station description
									  ..zo_iconFormat('/esoui/art/icons/poi/poi_mundus_incomplete.dds', 24, 24)..' '..GetString(SI_ZONECOMPLETIONTYPE12)  -- Mundus description

local DUMMY_ITEM_LINK_2 = '|H1:item:%d:370:50:0:0:0:0:0:0:0:0:0:0:0:0:1:0:0:0:10000:0|h|h'

-- TODO: simplify, move out, it only works in english? #localization_move
local function GetSetDescription(setData)
	if setData then
		local itemLink = DUMMY_ITEM_LINK_2:format(setData[1])
		local _, setName, numBonuses = GetItemLinkSetInfo(itemLink, false)
		local setBonuses = zo_strformat('|cEEEEEE<<1>> traits required|r\n', setData[2])
		local numRequired, Description
		for i = 1, numBonuses do
			numRequired, Description = GetItemLinkSetBonusInfo(itemLink, false, i)
			Description = string.gsub(Description,'%d+ %w+ Health','|cFF2222%1|r')
			Description = string.gsub(Description,'%d+ %w+ Stamina','|c22FF22%1|r')
			Description = string.gsub(Description,'%d+ %w+ Magicka','|c5555EE%1|r')
			Description = string.gsub(Description,'%d+ Health %w+','|cFF2222%1|r')
			Description = string.gsub(Description,'%d+ Stamina %w+','|c22FF22%1|r')
			Description = string.gsub(Description,'%d+ Magicka %w+','|c5555EE%1|r')
			Description = string.gsub(Description,'%d+ Spell Damage','|c5555EE%1|r')
			Description = string.gsub(Description,'%d+ Weapon Damage','|cBBBBBB%1|r')
			Description = string.gsub(Description,'%d+ %w+ Critical','|cBB33BB%1|r')
			setBonuses = setBonuses..Description..(i < numBonuses and '\n' or '')
		end
		return zo_strformat('<<1>> set (<<2>> items)', setName, numRequired), setBonuses
	else
		return '', ''
	end
end

local UNKNOWN_POI_ATLAS = {
    ['/esoui/art/icons/poi/poi_ic_boneshard_complete.dds'] = 1,
    ['/esoui/art/icons/poi/poi_town_incomplete.dds'] = 2,
    ['/esoui/art/icons/poi/poi_areaofinterest_incomplete.dds'] = 3,
    ['/esoui/art/icons/poi/poi_tower_incomplete.dds'] = 4,
    ['/esoui/art/icons/poi/poi_group_ruin_incomplete.dds'] = 5,
    ['/esoui/art/icons/poi/poi_town_complete.dds'] = 6,
    ['/esoui/art/icons/poi/poi_groupboss_complete.dds'] = 7,
    ['/esoui/art/icons/poi/poi_ic_planararmorscraps_complete.dds'] = 8,
    ['/esoui/art/icons/poi/poi_portal_incomplete.dds'] = 9,
    ['/esoui/art/icons/poi/poi_ruin_incomplete.dds'] = 10,
    ['/esoui/art/icons/poi/poi_grove_incomplete.dds'] = 11,
    ['/esoui/art/icons/poi/poi_u26_nord_boat_incomplete.dds'] = 12,
    ['/esoui/art/icons/poi/poi_ic_darkether_complete.dds'] = 13,
    ['/esoui/art/icons/poi/poi_group_estate_incomplete.dds'] = 14,
    ['/esoui/art/icons/poi/poi_camp_incomplete.dds'] = 15,
    ['/esoui/art/icons/poi/poi_mundus_incomplete.dds'] = 16,
    ['/esoui/art/icons/poi/poi_ruin_complete.dds'] = 17,
    ['/esoui/art/icons/poi/poi_lighthouse_complete.dds'] = 18,
    ['/esoui/art/icons/poi/poi_farm_incomplete.dds'] = 19,
    ['/esoui/art/icons/poi/poi_camp_complete.dds'] = 20,
    ['/esoui/art/icons/poi/poi_sewer_incomplete.dds'] = 21,
    ['/esoui/art/icons/poi/poi_ic_tinyclaw_complete.dds'] = 22,
    ['/esoui/art/icons/poi/poi_cemetary_incomplete.dds'] = 23,
    ['/esoui/art/icons/poi/poi_darkbrotherhood_complete.dds'] = 24,
    ['/esoui/art/icons/poi/poi_wayshrine_complete.dds'] = 25,
    ['/esoui/art/icons/poi/poi_crypt_complete.dds'] = 26,
    ['/esoui/art/icons/poi/poi_mundus_complete.dds'] = 27,
    ['/esoui/art/icons/poi/poi_daedricruin_incomplete.dds'] = 28,
    ['/esoui/art/icons/poi/poi_dock_incomplete.dds'] = 29,
    ['/esoui/art/icons/poi/poi_ic_daedricembers_incomplete.dds'] = 30,
    ['/esoui/art/icons/poi/poi_battlefield_complete.dds'] = 31,
    ['/esoui/art/icons/poi/u49_adventurezone_entrance.dds'] = 32,
    ['/esoui/art/icons/poi/poi_u26_nord_boat_complete.dds'] = 33,
    ['/esoui/art/icons/poi/poi_freerunner_incomplete.dds'] = 34,
    ['/esoui/art/icons/poi/poi_mine_incomplete.dds'] = 35,
    ['/esoui/art/icons/poi/poi_crafting_complete.dds'] = 36,
    ['/esoui/art/icons/poi/poi_ayleidruin_complete.dds'] = 37,
    ['/esoui/art/icons/poi/poi_solotrial_incomplete.dds'] = 38,
    ['/esoui/art/icons/poi/poi_dungeon_complete.dds'] = 39,
    ['/esoui/art/icons/poi/poi_adventurezone_jumppad_complete.dds'] = 40,
    ['/esoui/art/icons/poi/u49_poi_adventurezone_skirmish.dds'] = 41,
    ['/esoui/art/icons/poi/poi_areaofinterest_complete.dds'] = 42,
    ['/esoui/art/icons/poi/u49_poi_adventurezone_contentgrouptimed.dds'] = 43,
    ['/esoui/art/icons/poi/poi_keep_complete.dds'] = 44,
    ['/esoui/art/icons/poi/poi_shrine_vampire_incomplete.dds'] = 45,
    ['/esoui/art/icons/poi/poi_group_battleground_incomplete.dds'] = 46,
    ['/esoui/art/icons/poi/poi_group_portal_complete.dds'] = 47,
    ['/esoui/art/icons/poi/u49_adventurezone_faction_glittering.dds'] = 48,
    ['/esoui/art/icons/poi/u49_adventurezone_faction_thousandeyes.dds'] = 49,
    ['/esoui/art/icons/poi/poi_groupinstance_incomplete.dds'] = 50,
    ['/esoui/art/icons/poi/poi_group_keep_incomplete.dds'] = 51,
    ['/esoui/art/icons/poi/poi_shrine_vampire_complete.dds'] = 52,
    ['/esoui/art/icons/poi/poi_cave_complete.dds'] = 53,
    ['/esoui/art/icons/poi/poi_endlessdungeon_incomplete.dds'] = 54,
    ['/esoui/art/icons/poi/poi_mushromtower_complete.dds'] = 55,
    ['/esoui/art/icons/poi/poi_group_portal_incomplete.dds'] = 56,
    ['/esoui/art/icons/poi/poi_tower_complete.dds'] = 57,
    ['/esoui/art/icons/poi/poi_ic_marklegion_complete.dds'] = 58,
    ['/esoui/art/icons/poi/poi_ic_monstrousteeth_complete.dds'] = 59,
    ['/esoui/art/icons/poi/poi_group_areaofinterest_complete.dds'] = 60,
    ['/esoui/art/icons/poi/poi_ayleidruin_incomplete.dds'] = 61,
    ['/esoui/art/icons/poi/poi_u26_dwemergear_incomplete.dds'] = 62,
    ['/esoui/art/icons/poi/poi_explorable_incomplete.dds'] = 63,
    ['/esoui/art/icons/poi/poi_delve_incomplete.dds'] = 64,
    ['/esoui/art/icons/poi/poi_dwemerruin_incomplete.dds'] = 65,
    ['/esoui/art/icons/poi/poi_crafting_incomplete.dds'] = 66,
    ['/esoui/art/icons/poi/poi_u26_dwemergear_complete.dds'] = 67,
    ['/esoui/art/icons/poi/poi_cemetary_complete.dds'] = 68,
    ['/esoui/art/icons/poi/poi_group_house_owned.dds'] = 69,
    ['/esoui/art/icons/poi/poi_gate_complete.dds'] = 70,
    ['/esoui/art/icons/poi/poi_city_complete.dds'] = 71,
    ['/esoui/art/icons/poi/poi_raiddungeon_complete.dds'] = 72,
    ['/esoui/art/icons/poi/poi_shrine_werewolf_incomplete.dds'] = 73,
    ['/esoui/art/icons/poi/poi_daedricruin_complete.dds'] = 74,
    ['/esoui/art/icons/poi/poi_mushromtower_incomplete.dds'] = 75,
    ['/esoui/art/icons/poi/poi_group_lighthouse_incomplete.dds'] = 76,
    ['/esoui/art/icons/poi/poi_ic_daedricshackles_incomplete.dds'] = 77,
    ['/esoui/art/icons/poi/poi_groupinstance_complete.dds'] = 78,
    ['/esoui/art/icons/poi/poi_battlefield_incomplete.dds'] = 79,
    ['/esoui/art/icons/poi/poi_portal_complete.dds'] = 80,
    ['/esoui/art/icons/poi/poi_sewer_complete.dds'] = 81,
    ['/esoui/art/icons/poi/poi_dock_complete.dds'] = 82,
    ['/esoui/art/icons/poi/poi_estate_incomplete.dds'] = 83,
    ['/esoui/art/icons/poi/poi_estate_complete.dds'] = 84,
    ['/esoui/art/icons/poi/u49_adventurezone_faction_ruckus.dds'] = 85,
    ['/esoui/art/icons/poi/poi_mine_complete.dds'] = 86,
    ['/esoui/art/icons/poi/poi_wayshrine_incomplete.dds'] = 87,
    ['/esoui/art/icons/poi/poi_group_cave_incomplete.dds'] = 88,
    ['/esoui/art/icons/poi/poi_city_incomplete.dds'] = 89,
    ['/esoui/art/icons/poi/poi_lighthouse_incomplete.dds'] = 90,
    ['/esoui/art/icons/poi/poi_group_areaofinterest_incomplete.dds'] = 91,
    ['/esoui/art/icons/poi/poi_crypt_incomplete.dds'] = 92,
    ['/esoui/art/icons/poi/poi_keep_incomplete.dds'] = 93,
    ['/esoui/art/icons/poi/poi_delve_complete.dds'] = 94,
    ['/esoui/art/icons/poi/poi_raiddungeon_incomplete.dds'] = 95,
    ['/esoui/art/icons/poi/poi_dungeon_incomplete.dds'] = 96,
    ['/esoui/art/icons/poi/poi_group_cemetery_incomplete.dds'] = 97,
    ['/esoui/art/icons/poi/poi_groupboss_incomplete.dds'] = 98,
    ['/esoui/art/icons/poi/poi_groupdelve_incomplete.dds'] = 99,
    ['/esoui/art/icons/poi/poi_cave_incomplete.dds'] = 100,
    ['/esoui/art/icons/poi/poi_grove_complete.dds'] = 101,
    ['/esoui/art/icons/poi/poi_gate_incomplete.dds'] = 102,
    ['/esoui/art/icons/poi/poi_group_house_unowned.dds'] = 103,
}

PinTypes[UNKNOWN_POI] = {  -- TODO: unknown POIs include known mundus stones and crafting stations for some reason :/
	name = MAP_PINS_SI_UNKNOWN_POI,
	labelIcon = '/esoui/art/icons/poi/poi_areaofinterest_incomplete.dds',
	filterTooltip = UNKNOWN_POI_FILTER_TOOLTIP_TEXT,
	maxDistance = 0.05,
	level = 10,
	atlas = _a('UNKNOWN_POI.dds'),
	atlasW = 14,
	atlasH = 8,
	size = 44,
	tint = ZO_ColorDef:New(.7, .7, .7, .6),
	panels = {PANEL_PVE, PANEL_PVP, PANEL_IC},
	getPins = function(self)
		local zoneIndex = GetCurrentMapZoneIndex()
		local zoneId = GetZoneId(zoneIndex)
		local data = MP['UnknownPOI'][zoneId]

		if not data then return end  -- TODO: add diagnostic warn

		local out = {}
		for poiIndex = 1, GetNumPOIs(zoneIndex) do
			local poiType = GetPOIType(zoneIndex, poiIndex)
			if poiType ~= POI_TYPE_HOUSE then
				local objectiveName, objectiveLevel, startDescription, finishedDescription = GetPOIInfo(zoneIndex, poiIndex)
				if objectiveName ~= '' then
					local normalizedX, normalizedY, _, icon, _, _, isDiscovered = GetPOIMapInfo(zoneIndex, poiIndex)
					local extras = nil  -- 1 = Mundus, 2 = Crafting Station
					if icon:find('mundus') then extras = 1 end
					if icon:find('crafting') then extras = 2 end

					-- check if data is missing
					if extras == 1 or extras == 2 then
						if not data or not data[poiIndex] then
							extras = nil  -- TODO: data and data[poiIndex] better?
						end
					end

					-- TODO: is norm > 0 really needed? #poi_map_info_outside_map
					if (not isDiscovered and (normalizedX > 0 or normalizedY > 0)) or extras then
						out[#out+1] = {
							x = normalizedX,
							y = normalizedY,
							atlasIndex = UNKNOWN_POI_ATLAS[icon],
							tag = {zoneIndex, poiIndex, extras, data[poiIndex]},
						}
						-- TODO: size thing is weird
						-- local size = (BUI and BUI.name == 'BanditsUserInterface' and BUI.init.MiniMap) and 40 * BUI.Vars.PinScale/100 or 40
						-- ZO_MapPin.PIN_DATA[id].size = size
					end
				end
			end
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local zoneIndex, poiIndex, extras, data = tag[1], tag[2], tag[3], tag[4]
			local objectiveName, objectiveLevel, startDescription, finishedDescription = GetPOIInfo(zoneIndex, poiIndex)
			local normalizedX, normalizedY, _, icon, _, _, isDiscovered = GetPOIMapInfo(zoneIndex, poiIndex)

			local name = objectiveName

			local text
			if extras == 1 then	 -- Mundus
				text = zo_strformat('<<C:1>>', GetAbilityDescription(data, nil, 'player'))
			elseif extras == 2 then  -- Crafting station
				name, text = GetSetDescription(data)
			end

			-- df('Mouse over unkonwn POI: %s', name)

			ShowInInformationTooltip(icon, name, text)
		end,
	},
}

local function AchievementHandler(achievements)
	return function(self)
		local map = _getFileName()  -- TODO: can do it once on map change and then just reuse, time saving is good
		local data = MP['Achievements'][map]

		if not data then return end  -- TODO: add diagnostic warn #getpins_nil_hides_checkbox

		local pinsPotentionallyExist = false
		local out = {}
		for index, achievementId in pairs(achievements) do
			local achievementData = data[achievementId]
			if achievementData then
				pinsPotentionallyExist = true
				for _, pinData in pairs(achievementData) do
					local x, y, criterionIndex = pinData[1], pinData[2], pinData[3]

					local completed
					if self.sv.show[achievementId] then
						completed = false
					else
						if criterionIndex then
							local description, numCompleted, numRequired = GetAchievementCriterion(achievementId, criterionIndex)
							completed = numCompleted >= numRequired
						else
							completed = IsAchievementComplete(achievementId)
						end
					end

					local achievementItems = addon.achievementItems

					local haveItem = (achievementItems[achievementId]
										and achievementItems[achievementId][criterionIndex]) and true or false

					if not (completed or haveItem) then
						out[#out+1] = {
							x = x,
							y = y,
							atlasIndex = index,  -- TODO: no default
							tag = {achievementId, criterionIndex}
						}
					end
				end
			end
		end

		return pinsPotentionallyExist and out
	end
end

local function _achievementTooltipBuilder(achievements)
	local temp = {}

	for achievementId, icon in pairs(achievements) do
		local name = GetCroppedAchievementInfo(achievementId)
		temp[#temp+1] = ('%s %s'):format(zo_iconFormat(icon, 24, 24), name)
	end

	return table.concat(temp, '\n')
end

local UNDAUNTER_ICONS = {
	[704] = '/esoui/art/icons/crafting_beer_003.dds',
	[1082] = '/esoui/art/icons/ability_warrior_007.dds',
}

PinTypes[UNDAUNTED] = {
	name = MAP_PINS_SI_UNDAUNTED,
	labelIcon = '/esoui/art/icons/crafting_beer_003.dds',
	filterTooltip = _achievementTooltipBuilder(UNDAUNTER_ICONS),
	atlas = _a('UNDAUNTED.dds'), -- TODO: #per_pintype_atlas #atlas_layout_128x64
	atlasW = 2,
	atlasH = 1,
	maxDistance = 0.05,
	size = 24,
	-- 	[704] = {name='pinType_This_One\'s_On_Me', texture=},
	-- [1082] = {name='pinType_Undaunted_Rescuer', texture=},
	panels = {PANEL_PVE},
	getPins = AchievementHandler({704, 1082}),
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local achievementId, criterionIndex = tag[1], tag[2]
			local name, description, points, icon, completed, date, time = GetAchievementInfo(tag[1])
			local text = description

			if criterionIndex then
				name = ('[%d] %s'):format(criterionIndex, name)
				text = GetAchievementCriterion(achievementId, criterionIndex)
			end

			ShowInInformationTooltip(icon, name, text)
		end,
	},
	achievements = {704, 1082},
	compassTextures = {
		'/esoui/art/icons/crafting_beer_003.dds',
		'/esoui/art/icons/ability_warrior_007.dds',
	},
}

-- TODO: move to strings?
local LIGHTBRINGER_TOOLTIP_BODY_TEXT = ('%s\n%s\n%s'):format(
	zo_strformat('|t24:24:<<4>>|t <<1>>', GetAchievementInfo(873)),  -- Lightbringer
	zo_strformat('|t24:24:<<4>>|t <<1>>', GetAchievementInfo(871)),  -- Give to Poor
	zo_strformat('|t24:24:<<4>>|t <<1>>', GetAchievementInfo(869))   -- Crime Pays
)

local WORLD_ACHIEVEMENTS_SIZES = {
	[2] = DEFAULT_PIN_SIZE * 1.25,
}

local function _allCompletedWithCriterion(achievementIds, zone)
	for i = 1, #achievementIds do
		local description, numCompleted, numRequired = GetAchievementCriterion(achievementIds[i], zone)
		if numCompleted < numRequired then
			return false
		end
	end

	return true
end

PinTypes[WORLD_ACHIEVEMENTS] = {
	name = MAP_PINS_SI_WORLD_ACHIEVEMENTS,
	labelIcon = '/esoui/art/progression/progression_indexicon_world_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[872] = '/esoui/art/icons/achievement_066.dds',
		[873] = '/esoui/art/icons/perks_mages_guild_001.dds',  -- '/esoui/art/miscellaneous/help_icon.dds',
		[871] = '/esoui/art/icons/perks_mages_guild_004.dds',
		[869] = '/esoui/art/icons/item_generic_coinbag.dds',
		[716] = '/esoui/art/icons/ability_healer_017.dds',
		-- zo_strformat("|t24:24:<<2>>|t <<1>>\n", GetCroppedAchievementInfo(873))  -- Lightbringer
		-- zo_strformat("|t24:24:<<2>>|t <<1>>\n", GetCroppedAchievementInfo(871))  -- Give to Poor
		-- zo_strformat("|t24:24:<<2>>|t <<1>>", GetCroppedAchievementInfo(869))  -- Crime Pays
	}),
	maxDistance = 0.05,
	-- size = ...,  -- TODO: Lightbringer size 25!
	atlas = _a('WORLD_ACHIEVEMENTS.dds'),
	atlasW = 3,
	atlasH = 1,
	getSize = function(pin)
		return WORLD_ACHIEVEMENTS_SIZES[pin.atlasIndex]
	end,
	panels = {PANEL_PVE},
	-- getPins = AchievementHandler({872, 873, 716}),
	getPins = function(self)  -- special case, mostly copy of AchievementHandler
		local achievements = {872, 873, 716}

		local map = _getFileName()
		local data = MP['Achievements'][map]

		if not data then return end  -- TODO: add diagnostic warn #getpins_nil_hides_checkbox

		local pinsPotentionallyExist = false
		local out = {}
		for index, achievementId in pairs(achievements) do
			local achievementData = data[achievementId]
			if achievementData then
				pinsPotentionallyExist = true
				for _, pinData in pairs(achievementData) do
					local x, y, criterionIndex = pinData[1], pinData[2], pinData[3]

					local completed
					if self.sv.show[achievementId] then
						completed = false
					else
						if achievementId == 873 then  -- special case, 873 has no `criterionIndex`
							local criterion = MP.LightbringerZoneToCriterion[map]
							if criterion then
								completed = _allCompletedWithCriterion({873, 871, 869}, criterion)
							end
						else
							if criterionIndex then
								local description, numCompleted, numRequired = GetAchievementCriterion(achievementId, criterionIndex)
								completed = numCompleted >= numRequired
							else
								completed = IsAchievementComplete(achievementId)
							end
						end
					end

					local achievementItems = addon.achievementItems

					local haveItem = (achievementItems[achievementId]
										and achievementItems[achievementId][criterionIndex]) and true or false

					if not (completed or haveItem) then
						out[#out+1] = {
							x = x,
							y = y,
							atlasIndex = index,  -- TODO: no default
							tag = {achievementId, criterionIndex}
						}
					end
				end
			end
		end

		return pinsPotentionallyExist and out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local achievementId = tag[1]

			if achievementId == 873 then
				local icon = '/esoui/art/miscellaneous/help_icon.dds'
				local name = GetString(SI_JOURNAL_MENU_ACHIEVEMENTS)
				local text = LIGHTBRINGER_TOOLTIP_BODY_TEXT

				ShowInInformationTooltip(icon, name, text)
			else
				-- TODO: it is default achievement route, creator in general is too complex tbh, maybe simplify it?
				PinTypes[UNDAUNTED].tooltip.creator(tag)
			end
		end,
	},
	achievements = {872, 873, 716},
	compassTextures = {
		'/esoui/art/icons/achievement_066.dds',
		'/esoui/art/miscellaneous/help_icon.dds',
		'/esoui/art/icons/ability_healer_017.dds',
	},
}

PinTypes[ORSINIUM] = {
	name = MAP_PINS_SI_ORSINIUM,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_wrothgar_up.dds',  -- '/esoui/art/icons/store_orsiniumdlc_collectable.dds'
	filterTooltip = _achievementTooltipBuilder({
		[1247] = 'esoui/art/icons/achievement_wrothgar_010.dds',
		[1316] = 'esoui/art/icons/achievement_wrothgar_024.dds',
		[1250] = 'esoui/art/icons/achievement_wrothgar_008.dds',
	}),
	maxDistance = 0.05,
	atlas = _a('ORSINIUM.dds'),
	atlasW = 3,
	atlasH = 1,
	level = 101,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({1247, 1316, 1250}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {1247, 1316, 1250},
	compassTextures = {
		'/esoui/art/icons/achievement_wrothgar_010.dds',
		'/esoui/art/icons/achievement_wrothgar_024.dds',
		'/esoui/art/icons/achievement_wrothgar_008.dds',
	},

	-- showOnlyFor = {
	-- 	["argentmine2_base"] = true,
	-- 	["coldperchcavern_base"] = true,
	-- 	["honorsrestleft_base"] = true,
	-- 	["oldorsiniummap07_base"] = true,
	-- 	["orsinium_base"] = true,
	-- 	["thukozods_base"] = true,
	-- 	["wrothgar_base"] = true,
	-- }
}

-- have to do this because 1383 is a special case again  -- TODO: can somehow redo
local THIEVES_GUILD_1349_ACHIEVEMENT_HANDLER = AchievementHandler({1349})

PinTypes[THIEVES_GUILD] = {
	name = MAP_PINS_SI_THIEVES_GUILD,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_thievesguild_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		-- swapped order here, they were the other way  -- TODO: is it OK?
		[1349] = '/esoui/art/icons/perks_theives_guild_004.dds',
		[1383] = '/esoui/art/icons/achievement_thievesguild_044.dds',
	}),
	maxDistance = 0.05,
	atlas = _a('THIEVES_GUILD.dds'),
	atlasW = 2,
	atlasH = 1,
	level = 101,
	panels = {PANEL_PVE},
	getPins = function(self)
		local map = _getFileName()
		local mapData = MP['Achievements'][map]
		local data = mapData and mapData[1383]

		if not data then return end  -- TODO: add diagnostic warn

		local out = {}
		for _, pinDatum in ipairs(data) do
			local achievementId, criterionIndex = pinDatum[3], pinDatum[4]

			-- >> basically a copy from AchievementHandler  -- TODO: DRY
			local completed
			if self.sv.show[achievementId] then
				completed = false
			else
				if criterionIndex then
					local description, numCompleted, numRequired = GetAchievementCriterion(achievementId, criterionIndex)
					completed = numCompleted >= numRequired
				else
					completed = IsAchievementComplete(achievementId)
				end
			end

			local achievementItems = addon.achievementItems

			local haveItem = (achievementItems[achievementId]
								and achievementItems[achievementId][criterionIndex]) and true or false

			if not (completed or haveItem) then
				out[#out+1] = {
					x = pinDatum[1],
					y = pinDatum[2],
					atlasIndex = 2,  -- `2` because all 1349 pins will receive `1` in THIEVES_GUILD_1349_ACHIEVEMENT_HANDLER
					tag = {achievementId, criterionIndex}
				}
			end
			-- << basically a copy from AchievementHandler
		end

		-- TODO: can do nothing but implementing this monstrosity because of 1383...
		local someMorePins = THIEVES_GUILD_1349_ACHIEVEMENT_HANDLER(self)

		if someMorePins then
			for i = 1, #someMorePins do
				out[#out+1] = someMorePins[i]
			end
		end

		return out
	end,
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip  -- TODO: special case for 1383?
	achievements = {1349, 1383, 1379, 1380, 1381, 1382},  -- 1379..1382 -> A Cutpurse Above Achievement
	compassTextures = {
		'/esoui/art/icons/perks_theives_guild_004.dds',
		'/esoui/art/icons/achievement_thievesguild_044.dds',
	},
}

local MORROWIND_TINTS = {ZO_ColorDef:New(.8,.8,.8,.8)}
PinTypes[MORROWIND] = {
	name = MAP_PINS_SI_MORROWIND,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_morrowind_up.dds',  -- '/esoui/art/icons/store_morrowind_collectable.dds'
	-- texture = '/esoui/art/treeicons/tutorial_idexicon_morrowind_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[1824] = _t('Scroll_1.dds'),
		[1712] = '/esoui/art/icons/poi/poi_crypt_incomplete.dds',
		[1827] = '/esoui/art/icons/achievement_vvardenfel_032.dds',
	}),
	maxDistance = 0.05,
	-- TODO: different levels?
	atlas = _a('MORROWIND.dds'),
	atlasW = 3,
	atlasH = 1,
	getTint = function(pin)
		return MORROWIND_TINTS[pin.atlasIndex]
	end,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({1824, 1712, 1827}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {1824, 1712, 1827},
	compassTextures = {
		_t('Scroll_1.dds'),
		'/esoui/art/icons/poi/poi_crypt_incomplete.dds',
		'/esoui/art/icons/achievement_vvardenfel_032.dds',
	},

	-- showOnlyFor = {
	-- 	["balmora_base"] = true,
	-- 	["sadrithmora_base"] = true,
	-- 	["vivecstolms03_base"] = true,
	-- 	["viviccity_base"] = true,
	-- 	["vvardenfell_base"] = true,
	-- }
}

local SUMMERSET_SIZES = {
	[3] = DEFAULT_PIN_SIZE * 1.25,
}
PinTypes[SUMMERSET] = {
	name = MAP_PINS_SI_SUMMERSET,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_summerset_up.dds',  -- '/esoui/art/icons/store_summerset_collectable.dds'
	filterTooltip = _achievementTooltipBuilder({
		[2099] = '/esoui/art/icons/quest_strosmkai_open_treasure_chest.dds',
		[2211] = '/esoui/art/icons/crafting_stoneware_bottle_003.dds',
		[2171] = '/esoui/art/icons/achievement_su_rds_01.dds',
	}),
	maxDistance = 0.05,
	getSize = function(pin)
		return SUMMERSET_SIZES[pin.atlasIndex]
	end,
	atlas = _a('SUMMERSET.dds'),
	atlasW = 3,
	atlasH = 1,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({2099, 2211, 2171}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {2099, 2211, 2171},
	compassTextures = {
		'/esoui/art/icons/quest_strosmkai_open_treasure_chest.dds',
		'/esoui/art/icons/crafting_stoneware_bottle_003.dds',
		'/esoui/art/miscellaneous/help_icon.dds',
	},

	-- showOnlyFor = {
	-- 	['summerset_base'] = true,
	-- 	['shimmerene_base'] = true,
	-- },
}

local PSIJIC_PASSIVE_SKILL_ID = 103793
local function _getPsijicRank()
	local skillType, skillLineIndex = GetSpecificSkillAbilityKeysByAbilityId(PSIJIC_PASSIVE_SKILL_ID)
	local rank, isAdvised, isActive, isDiscovered, isAccountSkill, isInTraining, isClassMastery = GetSkillLineDynamicInfo(skillType, skillLineIndex)
	return rank
end

local function _getPsijicXP()
	local skillType, skillLineIndex = GetSpecificSkillAbilityKeysByAbilityId(PSIJIC_PASSIVE_SKILL_ID)
	local lastRankXP,nextRankXP, currentXP = GetSkillLineXPInfo(skillType, skillLineIndex)
	return lastRankXP
end

-- TODO: PSIJIC V2
-- local QUESTS = {
-- 	[6172] = 1,
-- }

PinTypes[TIME_RIFTS] = {
	name = MAP_PINS_SI_TIME_RIFTS,
	labelIcon = _t('Treasure_1-2.dds'),
	maxDistance = 0.05,
	texture = _t('Treasure_1-2.dds'),
	size = 36,
	panels = {PANEL_PVE},
	getPins = function(self)
		local map = _getFileName()
		local data = MP['TimeBreaches'][map]

		if not data then return end  -- TODO: add diagnostic warn

		local out = {}

		-- local psijicRank = _getPsijicRank()
		local psijicRank = _getPsijicXP() / 10 + 2
		-- local psijicQuestJournalIndex = 14  -- TODO: PSIJIC V2

		local function isTimeBreachClosed(mapName, index)  -- TODO: move out
			return addon.closedTimeBreaches[mapName] and addon.closedTimeBreaches[mapName][index]
		end

		-- local function isTimeBreachClosedV2(step, condition)  -- TODO: move out
		-- 	local conditionText, current, max, isFailCondition, isComplete = GetJournalQuestConditionInfo(psijicQuestJournalIndex, step, condition, false)
		-- 	return current == max
		-- end

		for index, pinDatum in ipairs(data) do
			-- local step, condition = pinDatum[4], pinDatum[5]  -- TODO: PSIJIC V2
			if pinDatum[3] == psijicRank and not isTimeBreachClosed(map, index) then
				out[#out+1] = {
					x = pinDatum[1],
					y = pinDatum[2],
				}
			end
		end

		return out

		-- TODO: listen for some quest event to update pins #track_completed_pintype_enabled
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local icon = _t('Treasure_1-2.dds')
			local name = GetString(MAP_PINS_SI_TIME_RIFTS)

			ShowInInformationTooltip(icon, name)
		end,
	},
	compassTextures = {
		_t('Treasure_1-2.dds'),
	},
}

local SHRINES_FILTER_TOOLTIP_TEXT = zo_iconFormat('/esoui/art/icons/ability_vampire_007.dds', 24, 24)..' '..GetString(SI_MONSTERSOCIALCLASS42)..'\n'
								  ..zo_iconFormat('/esoui/art/icons/ability_werewolf_010.dds', 24, 24)..' '..GetString(SI_MONSTERSOCIALCLASS45)

PinTypes[SHRINES] = {
	name = MAP_PINS_SI_SHRINES,
	labelIcon = '/esoui/art/icons/poi/poi_daedricruin_incomplete.dds',
	filterTooltip = SHRINES_FILTER_TOOLTIP_TEXT,
	maxDistance = 0.05,
	size = 30,

	atlas = _a('SHRINES.dds'),
	atlasW = 2,
	atlasH = 1,

	panels = {PANEL_PVE},
	getPins = function(self)
		local map = _getFileName()
		local data = MP['Shrines'][map]

		if not data then return end  -- TODO: add diagnostic warn

		local out = {}

		for index, pinDatum in ipairs(data) do
			local shrineType = pinDatum[3]
			out[#out+1] = {
				x = pinDatum[1],
				y = pinDatum[2],
				atlasIndex = shrineType,
			}
		end

		return out
	end
}

local FISHING_NODE_TYPE = {
	[GetString(MAP_PINS_SI_FISHING_NODE_FOUL):lower()]	  	= 1,
	[GetString(MAP_PINS_SI_FISHING_NODE_RIVER):lower()]	  	= 2,
	[GetString(MAP_PINS_SI_FISHING_NODE_SALT):lower()]	  	= 3,
	[GetString(MAP_PINS_SI_FISHING_NODE_LAKE):lower()]	  	= 4,
	[GetString(MAP_PINS_SI_FISHING_NODE_OILY):lower()]	  	= 5,
	[GetString(MAP_PINS_SI_FISHING_NODE_MYSTIC):lower()]	= 6,
	[GetString(MAP_PINS_SI_FISHING_NODE_FOUL2):lower()] 	= 7,
	[GetString(MAP_PINS_SI_FISHING_NODE_SALT2):lower()]		= 8,
}

local FISHING_BUCKET = {
	[1] = 1, [5] = 1, [7] = 1,  -- Oily = Foul = zh_Foul2
	[2] = 2,  		   			-- Running = River
	[3] = 3, [6] = 3, [8] = 3,  -- Mystic = Salt = fr_Salt2
	[4] = 4,		   			-- Lake
}

-- TODO: french, Solstice -> vanilla does not work it seems
local function GetFishingNodeTypesLeftForAchievement(achievementId)
	-- df('Fishing achievementId: %d', achievementId)

	local buckets = {false, false, false, false}
	-- local total = {Lake = 0, Foul = 0, River = 0, Salt = 0, Oily = 0, Mystic = 0, Running = 0}
	for criterionIndex = 1, GetAchievementNumCriteria(achievementId) do
		local description, numCompleted, numRequired = GetAchievementCriterion(achievementId, criterionIndex)
		-- local waterName = string.match(description:lower(), '%(([^%(%)]+)%)$')  -- TODO: better way
		-- local waterType = FISHING_NODE_TYPE[waterName]
		-- df('Criterion index: %d, description: %s, extracted name: %s, type: %s', criterionIndex, description, waterName, tostring(waterType))

		local waterType

		for waterName, waterType_ in pairs(FISHING_NODE_TYPE) do
			if string.match(description:lower(), waterName) then
				waterType = waterType_
				break
			end
		end

		if waterType == 7 then df(description) end -- TODO: remove after testing
		-- df('Criterion index: %d, description: %s, type: %s', criterionIndex, description, tostring(waterType))

		local bucket = FISHING_BUCKET[waterType]
		if bucket then
			if numCompleted < numRequired then
				buckets[bucket] = true
			end
		else
			-- TODO: big auto check across all achievements
			df('Failed to extract water type from %s', description)  -- TODO:: warn
		end

		-- TODO: is FishingBugFix needed? #zos_spelling_recheck
		-- if MP.FishingBugFix[achievementId] and MP.FishingBugFix[achievementId][criterionIndex] then
		-- 	total[ MP.FishingBugFix[achievementId][criterionIndex] ] = total[ MP.FishingBugFix[achievementId][criterionIndex] ] + numRequired - numCompleted
		-- else
		-- 	local waterType = string.match(description, '%(([^%(%)]+)%)$')
		-- end
	end
	return buckets
end

local FISHING_NODE_TYPES = {
	[1] = '/esoui/art/icons/crafting_slaughterfish.dds',		-- Foul
	[2] = '/esoui/art/icons/crafting_fishing_river_betty.dds',	-- River
	[3] = '/esoui/art/icons/crafting_fishing_merringar.dds',	-- Salt
	[4] = '/esoui/art/icons/crafting_fishing_perch.dds',		-- Lake
}
local FISHING_FILTER_TOOLTIP_TEXT = zo_iconFormat(FISHING_NODE_TYPES[1], 24, 24)..' '..GetString(MAP_PINS_SI_FISHING_NODE_FOUL)..'\n'
								  ..zo_iconFormat(FISHING_NODE_TYPES[2], 24, 24)..' '..GetString(MAP_PINS_SI_FISHING_NODE_RIVER)..'\n'
								  ..zo_iconFormat(FISHING_NODE_TYPES[3], 24, 24)..' '..GetString(MAP_PINS_SI_FISHING_NODE_SALT)..'\n'
								  ..zo_iconFormat(FISHING_NODE_TYPES[4], 24, 24)..' '..GetString(MAP_PINS_SI_FISHING_NODE_LAKE)

PinTypes[FISHING_NODES] = {
	name = MAP_PINS_SI_FISHING_NODES,
	labelIcon = '/esoui/art/icons/achievements_indexicon_fishing_up.dds',
	filterTooltip = FISHING_FILTER_TOOLTIP_TEXT,
	maxDistance = 0.05,
	size = 30,
	atlas = _a('FISHING_NODES.dds'),
	atlasW = 2,
	atlasH = 2,
	panels = {PANEL_PVE, PANEL_PVP, PANEL_IC},
	getPins = function(self)
		local map = _getFileName()

		-- df('Map: %s', map)

		local mapsToProcess  -- TODO: kinda meh
		if map == 'u48_overland_base' then
			mapsToProcess = {'u48_overland_base_east', 'u48_overland_base_west'}
			-- df('Solstice detected')
		else
			mapsToProcess = {map}
		end

		local dataExists = false
		for i = 1, #mapsToProcess do
			if MP.FishingNodes[mapsToProcess[i]] then
				dataExists = true
				break
			end
		end

		if not dataExists then return end  -- TODO: add diagnostic warn

		local out = {}
		for i = 1, #mapsToProcess do
			local nodesToShow
			if self.sv.allFish then
				nodesToShow = {true, true, true, true}
			else
				-- TODO: meh #town_zone_legacy_fix
				local achievementId = MP.FishingZones[mapsToProcess[i]] or MP.FishingZones[GetZoneId(GetCurrentMapZoneIndex())]
				if not achievementId then return end

				nodesToShow = GetFishingNodeTypesLeftForAchievement(achievementId)    -- TODO: check it works correctly
			end

			-- df('Fishing nodes to show in %s:', mapsToProcess[i])
			-- for node, show in pairs(nodesToShow) do
			-- 	df('%d - %s', node, tostring(show))
			-- end

			local data = MP['FishingNodes'][mapsToProcess[i]]
			for index, pinDatum in ipairs(data) do
				local fishingNodeType = pinDatum[3]
				if nodesToShow[fishingNodeType] then
					out[#out+1] = {
						x = pinDatum[1],
						y = pinDatum[2],
						atlasIndex = fishingNodeType,
					}
				end
			end
		end

		return out
	end
}

local PRECURSOR_TOOLTIP = {
	{criterionIndex = 1,  description = '  Alik\'r Desert: Yldzuun'},  -- TODO: english only?
	{criterionIndex = 4,  description = '  Alik\'r Desert: Santaki'},
	{criterionIndex = 6,  description = '  Alik\'r Desert: Aldunz'},
	{criterionIndex = 2,  description = '  Bangkorai: Klathzgar'},
	{criterionIndex = 3,  description = '  Rift: Avancheznel'},
	{criterionIndex = 7,  description = '  Eastmarch: Mzulft'},
	{criterionIndex = 8,  description = '  Stonefalls: Inner Sea Armature'},
	{criterionIndex = 9,  description = '  Deshaan: Mzithumz'},
	{criterionIndex = 5,  description = '  Deshaan: Lower Bthanual'},
	{criterionIndex = 14, description = 'Deshaan: Bthanual'},
	{criterionIndex = 10, description = 'Stros M\'Kai: Bthzark'},
	{criterionIndex = 11, description = 'Brass Bortress: Mechanical Fundament'},
	{criterionIndex = 12, description = 'Clockwork Base'},
	{criterionIndex = 13, description = 'Brass Bortress: Machine District'}
}

local function _buildTooltip(output, achievementId, tooltipData)
	for i = 1, #tooltipData do
		local data = tooltipData[i]

		local criterionIndex = data.criterionIndex
		local description, numCompleted, numRequired = GetAchievementCriterion(achievementId, criterionIndex)

		local color = 'EEEEEE'
		if numCompleted == numRequired then
			color = '33EE33'
		elseif addon.achievementItems[achievementId] and addon.achievementItems[achievementId][criterionIndex] then
			color = 'EEEE22'
		end

		local info = ('[|c%s%d|r] '):format(color, criterionIndex)

		output[#output+1] = info..data.description
	end

	return table.concat(output, '\n')
end

PinTypes[CLOCKWORK_CITY] = {
	name = MAP_PINS_SI_CLOCKWORK_CITY,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_cwc_up.dds',  -- '/art/fx/texture/clockworksigil.dds'

	filterTooltip = function()
		local temp = {zo_strformat("|t24:24:<<2>>|t <<1>>", GetCroppedAchievementInfo(1958))}

		_buildTooltip(temp, 1958, PRECURSOR_TOOLTIP)

		return table.concat(temp, '\n')
	end,

	texture = '/esoui/art/menubar/gamepad/gp_playermenu_icon_settings.dds',
	maxDistance = 0.05,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({1958}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {1958},
	compassTextures = {
		'/esoui/art/menubar/gamepad/gp_playermenu_icon_settings.dds',
	},

	-- showOnlyFor = {
	-- 	["aldunz_base"] = true,
	-- 	["avancheznel_base"] = true,
	-- 	["brassfortress_base"] = true,
	-- 	["bthanual_base"] = true,
	-- 	["bthzark_base"] = true,
	-- 	["ccunderground_base"] = true,
	-- 	["clockwork_base"] = true,
	-- 	["innerseaarmature_base"] = true,
	-- 	["jaggerjaw_base"] = true,
	-- 	["lowerbthanuel_base"] = true,
	-- 	["mzithumz_base"] = true,
	-- 	["mzulft_base"] = true,
	-- 	["santaki_base"] = true,
	-- 	["yldzuun_base"] = true,
	-- }
}

PinTypes[MURKMIRE] = {
	name = MAP_PINS_SI_MURKMIRE,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_murkmire_up.dds',  -- '/esoui/art/icons/store_murkmiredlc_collectable.dds'
	filterTooltip = _achievementTooltipBuilder({
		[2320] = '/esoui/art/icons/achievement_murkmire_museum.dds',
		[2341] = _t('Scroll_1.dds'),
		[2355] = '/esoui/art/tutorial/gamepad/gp_icon_new.dds',	 -- esoui/art/floatingmarkers/quest_icon.dds
		[2330] = '/esoui/art/icons/achievement_murkmire_shadowscale_wisdom.dds',
		[2358] = '/esoui/art/icons/achievement_murkmire_rescue_villagers.dds',
		[2357] = '/esoui/art/icons/mh_hedgeguardian_strang.dds',
	}),
	atlas = _a('MURKMIRE.dds'),
	atlasW = 3,
	atlasH = 2,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({2320, 2341, 2355, 2330, 2358, 2357}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {2320, 2341, 2355, 2330, 2358, 2357},
	compassTextures = {
		'/esoui/art/inventory/gamepad/gp_inventory_icon_craftbag_stylematerial.dds',
		_t('Scroll_1.dds'),
		'/esoui/art/tutorial/gamepad/gp_icon_new.dds',
		'/esoui/art/miscellaneous/help_icon.dds',
		'/esoui/art/death/death_soulreservoir_icon.dds',
		_t('Lorebook_1-2.dds'),
	},
}

PinTypes[ELSWEYR] = {
	name = MAP_PINS_SI_ELSWEYR,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_elsweyr_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[2463] = '/esoui/art/icons/achievement_els_museum_mural.dds',
		[2534] = '/esoui/art/icons/achievement_u24_museum_tapestry.dds',
		[2619] = '/esoui/art/icons/quest_book_003.dds',
		[2621] = '/esoui/art/icons/achievement_u24_familyofpirates.dds',
		[2620] = '/esoui/art/icons/achievement_u24_grappletreasures.dds',
	}),
	atlas = _a('ELSWEYR.dds'),
	atlasW = 5,
	atlasH = 1,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({2463, 2534, 2619, 2621, 2620}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {2463, 2534, 2619, 2621, 2620},
	compassTextures = {
		'/esoui/art/icons/achievement_els_museum_mural.dds',
		'/esoui/art/icons/achievement_u24_museum_tapestry.dds',
		_t('Scroll_1.dds'),
		'/esoui/art/icons/achievement_u24_familyofpirates.dds',
		'/esoui/art/icons/achievement_u24_grappletreasures.dds',
	},
}

PinTypes[VOLENDRUNG] = {
	name = MAP_PINS_SI_VOLENDRUNG,
	labelIcon = '/esoui/art/miscellaneous/help_icon.dds',
	texture = '/esoui/art/miscellaneous/help_icon.dds',
	size = 25,
	maxDistance = 0.05,
	level = 30,
	panels = {PANEL_PVP},
	getPins = function(self)
		local map = _getFileName()
		if map ~= 'ava_whole' then return end

		local data = MP['Volendrung']
		if not data then return end  -- TODO: add diagnostic warn

		local out = {}
		for index, pinDatum in ipairs(data) do
			out[#out+1] = {
				x = pinDatum[1],
				y = pinDatum[2],
			}
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local icon = '/esoui/art/miscellaneous/help_icon.dds'
			local name = GetString(MAP_PINS_SI_VOLENDRUNG_SPAWN_LOCATION)

			ShowInInformationTooltip(icon, name)
		end,
	},
}

PinTypes[MARKARTH] = {
	name = MAP_PINS_SI_MARKARTH,
	labelIcon = '/esoui/art/treeicons/tutorial_indexicon_markarth_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[2927] = '/esoui/art/icons/achievement_u28_jump_flavor.dds',
		[2851] = '/esoui/art/icons/achievement_u28_reach_flavor.dds',
		[2964] = '/esoui/art/icons/ability_u26_vampire_infection_stage4.dds',
	}),
	atlas = _a('MARKARTH.dds'),
	atlasW = 3,
	atlasH = 1,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({2927, 2851, 2964}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {2927, 2851, 2964},
	compassTextures = {
		'/esoui/art/icons/achievement_u28_jump_flavor.dds',
		'/esoui/art/icons/achievement_u28_reach_flavor.dds',
		'/esoui/art/icons/ability_u26_vampire_infection_stage4.dds',
	},
}

local INSTRUMENTS_TOOLTIP = {
	{criterionIndex = 2,  description = '  Nchuthnkarst: Lute of Blue Longing'},
	{criterionIndex = 3,  description = '  Blackreach: Chime of the Endless'},
	{criterionIndex = 4,  description = '  Shadowgreen: Tenderclaw '},
	{criterionIndex = 5,  description = '  Dragonhome: Shadow of Rahjin'},
	{criterionIndex = 6,  description = '  Chill Wind Depths: Lilytongue'},
	{criterionIndex = 7,  description = '  Labyrinthian: Sky talker'},
	{criterionIndex = 8,  description = '  Western Skryim: Long Fire'},
	{criterionIndex = 9,  description = '  Scraps: Hightmourn Dizi'},
	{criterionIndex = 10, description = 'Western Skryim: Jarlsbane'},
	{criterionIndex = 11, description = 'Western Skryim: King Thunder'},
	{criterionIndex = 12, description = 'Western Skryim: Jahar Fuso\'ja'},
	{criterionIndex = 13, description = 'Blackreach: Pan Flute of Morachellis'},
	{criterionIndex = 14, description = 'Blackreach: Reman War Drum'},
	{criterionIndex = 15, description = 'Blackreach: Ateian Fife'},
	{criterionIndex = 16, description = 'Western Skryim: Shiek-of-Silk'},
	{criterionIndex = 17, description = 'Western Skryim: Kothringi Leviathan Bugle'},
	{criterionIndex = 18, description = 'Western Skryim: Lodestone'},
	{criterionIndex = 19, description = 'Western Skryim: Dozzen Talharpa'},
}

local MINING_SAMPLE_TOOLTIP = {
	{criterionIndex = 1, description = 'Kelbarn\'s Mining Samples'},
	{criterionIndex = 2, description = 'Inguya\'s Mining Samples'},
	{criterionIndex = 3, description = 'Reeh-La\'s Mining Samples'},
	{criterionIndex = 4, description = 'Adanzda\'s Mining Samples'},
	{criterionIndex = 5, description = 'Ghamborz\'s Mining Samples'},
}

PinTypes[GREYMOOR] = {
	name = MAP_PINS_SI_GREYMOOR,
	labelIcon = '/esoui/art/treeicons/tutorial_indexicon_greymoor_up.dds',
	filterTooltip = function()
		local temp = {zo_strformat("|t24:24:<<2>>|t <<1>>", GetCroppedAchievementInfo(2759))}

		_buildTooltip(temp, 2759, MINING_SAMPLE_TOOLTIP)

		temp[#temp+1] = '|t300:8:/EsoUI/Art/Miscellaneous/horizontalDivider.dds|t'
		temp[#temp+1] = zo_strformat("|t24:24:<<2>>|t <<1>>", GetCroppedAchievementInfo(2669))

		_buildTooltip(temp, 2669, INSTRUMENTS_TOOLTIP)

		return table.concat(temp, '\n')
	end,
	atlas = _a('GREYMOOR.dds'),  -- TODO: typo esoui/art/icons/poi/poi_mine_comp[e]te.dds, fix?
	atlasW = 2,
	atlasH = 1,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({2669, 2759}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {2669, 2759},
	compassTextures = {
		'/esoui/art/miscellaneous/help_icon.dds',
		'/esoui/art/icons/poi/poi_mine_complete.dds',
	},
}

PinTypes[ANTIQUITIES] = {
	name = MAP_PINS_SI_ANTIQUITIES,
	labelIcon = '/esoui/art/icons/servicetooltipicons/servicetooltipicon_antiquities.dds',
	texture = '/esoui/art/icons/servicetooltipicons/servicetooltipicon_antiquities.dds',
	filterTooltip = zo_iconFormat('/esoui/art/icons/servicetooltipicons/servicetooltipicon_antiquities.dds', 24, 24)..GetString(MAP_PINS_SI_ANTIQUITY_LEADS),
	size = 32,
	maxDistance = 0.05,
	panels = {PANEL_PVE},
	getPins = function(self)
		local map = _getFileName()
		local data = MP['Antiquities'][map]

		if not data then return end  -- TODO: add diagnostic warn

		local out = {}
		for index, pinDatum in ipairs(data) do
			local antiquityId = pinDatum[3]
			if GetNumAntiquitiesRecovered(antiquityId) < 1 then  -- not DoesAntiquityHaveLead(antiquityId)
				out[#out+1] = {
					x = pinDatum[1],
					y = pinDatum[2],
					tag = antiquityId,
				}
			end
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local icon = '/esoui/art/icons/servicetooltipicons/servicetooltipicon_antiquities.dds'

			local antiquityId = tag
			local name = ZO_CachedStrFormat('<<C:1>>', GetAntiquityName(antiquityId))

			ShowInInformationTooltip(icon, name)
		end,
	},
	compassTextures = {
		'/esoui/art/icons/servicetooltipicons/servicetooltipicon_antiquities.dds',
	},
	-- TODO: name = ZO_CachedStrFormat("<<C:1>>",GetAntiquityName(pinData[3]))
}

local BLACKWOOD_GET_ACHIEVEMENT_PINS = AchievementHandler({3083, 3081, 3082, 3080})  -- 74 is not achievement! Removed from here
PinTypes[BLACKWOOD] = {
	name = MAP_PINS_SI_BLACKWOOD,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_blackwood_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[3083] = '/esoui/art/icons/achievement_u30_flavor4.dds',
		[3081] = '/esoui/art/icons/achievement_u30_flavor2.dds',
		[3082] = '/esoui/art/icons/achievement_u30_rds.dds',
		[3080] = '/esoui/art/icons/achievement_u30_flavor1.dds',
		-- [74]   = '/esoui/art/miscellaneous/help_icon.dds',  -- TODO: ?
	})..'\n'..zo_iconFormat('/esoui/art/miscellaneous/help_icon.dds', 24, 24)..' '..GetString(MAP_PINS_SI_RANDOM_ENCOUNTERS),  -- TODO: HAVE NOT EXPECTED THAT
	atlas = _a('BLACKWOOD.dds'),
	atlasW = 5,
	atlasH = 1,
	panels = {PANEL_PVE},
	getPins = function(self)
		local out = BLACKWOOD_GET_ACHIEVEMENT_PINS(self)

		local map = _getFileName()
		local mapData = MP['Achievements'][map]
		local data = mapData and mapData[74]  -- TODO: separate! 74 is not an achievement

		if not data then  -- TODO: add diagnostic warn ?
			return out
		end

		out = out or {}

		for index, pinDatum in ipairs(data) do
			out[#out+1] = {
				x = pinDatum[1],
				y = pinDatum[2],
				atlasIndex = 5,  -- first 4 - achievement based icons
				tag = {}
			}
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local achievementId = tag[1]

			if achievementId then
				-- TODO: it is default achievement route, if it will ever be refactored, do not forget about this one
				PinTypes[UNDAUNTED].tooltip.creator(tag)
			else  -- 74 special case (random encounter)
				local icon = '/esoui/art/treeicons/tutorial_idexicon_blackwood_up.dds'
				local name = GetString(MAP_PINS_SI_RANDOM_ENCOUNTER)

				ShowInInformationTooltip(icon, name)
			end
		end,
	},
	achievements = {3083, 3081, 3082, 3080},
	compassTextures = {
		'/esoui/art/icons/achievement_u30_flavor4.dds',
		'/esoui/art/icons/achievement_u30_flavor2.dds',
		'/esoui/art/icons/achievement_u30_rds.dds',
		'/esoui/art/icons/achievement_u30_flavor1.dds',
		'/esoui/art/miscellaneous/help_icon.dds',
	},
}

local IC_GET_ACHIEVEMENT_PINS = AchievementHandler({1270, 1272})
local IMPERIAL_CITY_TOOLTIP_TEXT = ('%s %s\n%s %s'):format(
	zo_iconFormat('/esoui/art/icons/poi/poi_groupboss_incomplete.dds', 24, 24), GetString(MAP_PINS_SI_IC_BOSSES),
	zo_iconFormat('/esoui/art/death/death_soulreservoir_icon.dds', 24, 24), GetString(MAP_PINS_SI_IC_RESPAWNS)
)
local ALLIANCE_COLORS = {
	[ALLIANCE_ALDMERI_DOMINION]    = ZO_ColorDef:New( 1,  1,  0, .8),
	[ALLIANCE_EBONHEART_PACT] 	   = ZO_ColorDef:New( 1, .2, .2, .8),
	[ALLIANCE_DAGGERFALL_COVENANT] = ZO_ColorDef:New(.2, .2,  1, .8),
	[ALLIANCE_NONE] 			   = ZO_ColorDef:New( 1,  1,  1, .8),
}
PinTypes[IMPERIAL_CITY] = {
	name = MAP_PINS_SI_IMPERIAL_CITY,
	labelIcon = '/esoui/art/compass/ava_imperialcity_neutral.dds',
	filterTooltip = IMPERIAL_CITY_TOOLTIP_TEXT..'\n'.._achievementTooltipBuilder({  -- TODO: refactor this mess
		[1270] = '/esoui/art/icons/achievement_ic_telvarscamp.dds',
		[1272] = '/esoui/art/icons/achievement_ic_treasurescamp.dds',
	}),
	atlas = _a('IMPERIAL_CITY.dds'),
	atlasW = 2,
	atlasH = 2,
	panels = {PANEL_IC},
	getPins = function(self)  -- TODO: function to chain pins (smth like providers to combine pin sources?)
		local out = IC_GET_ACHIEVEMENT_PINS(self)

		local map = _getFileName()
		if map ~= 'imperialcity_base' then  -- TODO: mapId
			return out
		end

		local data = MP.ImperialCity

		out = out or {}
		-- bosses
		for _, pinDatum in ipairs(data[1]) do
			local bossName = pinDatum[3]  -- TODO: tooltip
			out[#out+1] = {
				x = pinDatum[1],
				y = pinDatum[2],
				atlasIndex = 3,  -- 1 and 2 should be for achievements
				tag = bossName,  -- TODO: it is in EN only now, can translate?
				size = 36,
			}
		end
		-- spawns
		for _, pinDatum in ipairs(data[2]) do
			local allianceId = pinDatum[3]
			out[#out+1] = {
				x = pinDatum[1],
				y = pinDatum[2],
				atlasIndex = 4,    -- 1 and 2 should be for achievements
				tint = ALLIANCE_COLORS[allianceId],
			}
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		hasTooltip = function(tag)
			-- accounts for special case (77): if `tag` not defined, tooltip should not be shown
			return not not tag
		end,
		creator = function(tag)
			if type(tag) == 'string' then    -- 76 special case (bosses)
				local icon = '/esoui/art/icons/poi/poi_groupboss_incomplete.dds'
				local name = tag

				ShowInInformationTooltip(icon, name)
			else
				-- TODO: it is default achievement route, if it will ever be refactored, do not forget about this one
				PinTypes[UNDAUNTED].tooltip.creator(tag)
			end
		end,
	},
	achievements = {1270, 1272},
	compassTextures = {
		'/esoui/art/icons/achievement_ic_telvarscamp.dds',
		'/esoui/art/icons/achievement_ic_treasurescamp.dds',
		'/esoui/art/icons/poi/poi_groupboss_incomplete.dds',
		'/esoui/art/death/death_soulreservoir_icon.dds',
	},
}

local PORTAL_NAMES_MAPPING = {
	GetString(MAP_PINS_SI_PORTAL_CELESTIAL_RIFTS),
	GetString(MAP_PINS_SI_PORTAL_DARK_FISSURES),
	GetString(MAP_PINS_SI_PORTAL_OBLIVION_PORTALS),
	GetString(MAP_PINS_SI_PORTAL_SHADOW_FISSURES),
	GetString(MAP_PINS_SI_PORTAL_LAVA_LASHERS),
	GetString(MAP_PINS_SI_PORTAL_SOUL_REAPER),
}
local PORTAL_TOOLTIP_TEMPLATE = zo_iconFormat('/esoui/art/icons/poi/poi_portal_complete.dds', 24, 24)..' %s'

local PORTAL_NAMES = {
	GetString(MAP_PINS_SI_PORTAL_OBLIVION_PORTALS),
	GetString(MAP_PINS_SI_PORTAL_DARK_FISSURES),
	GetString(MAP_PINS_SI_PORTAL_CELESTIAL_RIFTS),
	GetString(MAP_PINS_SI_PORTAL_SHADOW_FISSURES),
	GetString(MAP_PINS_SI_PORTAL_LAVA_LASHERS),
	GetString(MAP_PINS_SI_PORTAL_SOUL_REAPER),
}

PinTypes[PORTALS] = {
	name = MAP_PINS_SI_PORTALS,
	labelIcon = '/esoui/art/icons/poi/poi_portal_complete.dds',
	filterTooltip = (function()
		local temp = {}

		for i = 1, #PORTAL_NAMES_MAPPING do
			temp[i] = PORTAL_TOOLTIP_TEMPLATE:format(PORTAL_NAMES_MAPPING[i])
		end

		return table.concat(temp, '\n')
	end)(),
	texture = '/esoui/art/icons/poi/poi_portal_complete.dds',
	maxDistance = 0.05,
	level = 30,
	size = 28,
	panels = {PANEL_PVE},
	getPins = function(self)
		local map = _getFileName()
		local data = MP['Portals'][map]

		if not data then return end  -- TODO: add diagnostic warn

		local out = {}
		for index, pinDatum in ipairs(data) do
			local someIndex = pinDatum[3]
			out[#out+1] = {
				x = pinDatum[1],
				y = pinDatum[2],
				-- atlasIndex = pinDatum[3],
				tag = someIndex,
			}
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local icon = '/esoui/art/icons/poi/poi_portal_complete.dds'
			local name = PORTAL_NAMES[tag]

			ShowInInformationTooltip(icon, name)
		end,
	},
}

PinTypes[HIGH_ISLE] = {
	name = MAP_PINS_SI_HIGH_ISLE,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_highisle_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[3298] = '/esoui/art/icons/achievement_u34_flavor4_druid.dds',
		[3424] = '/esoui/art/icons/u34_flavor5_drunkedleap.dds',  -- '/esoui/art/tutorial/gamepad/gp_icon_new.dds'
		[3299] = '/esoui/art/icons/achievement_u34_rds.dds',  -- '/esoui/art/miscellaneous/help_icon.dds'
		[3295] = '/esoui/art/icons/achievement_u34_flavor1_lockbox.dds',  -- '/esoui/art/icons/servicetooltipicons/servicetooltipicon_bagvendor.dds'
	}),
	atlas = _a('HIGH_ISLE.dds'),
	atlasW = 2,
	atlasH = 2,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({3298, 3424, 3299, 3295}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {3298, 3424, 3299, 3295},
	compassTextures = {
		'/esoui/art/icons/achievement_u34_flavor4_druid.dds',
		'/esoui/art/tutorial/gamepad/gp_icon_new.dds',
		'/esoui/art/miscellaneous/help_icon.dds',
		'/esoui/art/icons/servicetooltipicons/servicetooltipicon_bagvendor.dds',
	},
}

PinTypes[FIRESONG] = {
	name = MAP_PINS_SI_FIRESONG,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_firesong_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[3502] = 'esoui/art/icons/achievement_u36_zone_flavor1.dds',
		[3503] = 'esoui/art/icons/achievement_u36_zone_flavor2.dds',
		[3504] = 'esoui/art/icons/achievement_u36_zone_flavor3.dds',
		[3505] = 'esoui/art/icons/achievement_u36_zone_flavor4.dds',
	}),
	atlas = _a('FIRESONG.dds'),
	atlasW = 2,
	atlasH = 2,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({3502, 3503, 3504, 3505}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {3502, 3503, 3504, 3505},
	compassTextures = {
		'/esoui/art/icons/achievement_u36_zone_flavor1.dds',
		'/esoui/art/icons/achievement_u36_zone_flavor2.dds',
		'/esoui/art/icons/achievement_u36_zone_flavor3.dds',
		'/esoui/art/icons/achievement_u36_zone_flavor4.dds',
	},
}

PinTypes[NECROM] = {
	name = MAP_PINS_SI_NECROM,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_necrom_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[3678] = '/esoui/art/icons/achievement_u38_flavor4.dds',
		[3677] = '/esoui/art/icons/achievement_u38_flavor3.dds',
		[3675] = '/esoui/art/icons/achievement_u38_flavor1.dds',
		[3749] = '/esoui/art/icons/u38_slaughtered_apocrypha.dds',
	}),
	atlas = _a('NECROM.dds'),
	atlasW = 2,
	atlasH = 2,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({3678, 3677, 3675, 3749}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {3678, 3677, 3675, 3749},
	compassTextures = {
		'/esoui/art/icons/achievement_u38_flavor4.dds',
		'/esoui/art/icons/achievement_u38_flavor3.dds',
		'/esoui/art/icons/achievement_u38_flavor1.dds',
		'/esoui/art/icons/u38_slaughtered_apocrypha.dds',
	},
}

PinTypes[GOLD_ROAD] = {
	name = MAP_PINS_SI_GOLD_ROAD,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_goldroad_up.dds',
	filterTooltip = _achievementTooltipBuilder({
    	[3968] = '/esoui/art/icons/achievement_u42_zone_flavor1.dds',
    	[4040] = '/esoui/art/icons/achievement_u42_rds.dds',
    	[4041] = '/esoui/art/icons/u42_wandering_world_boss.dds',
	}),
	atlas = _a('GOLD_ROAD.dds'),
	atlasW = 3,
	atlasH = 1,
	maxDistance = 0.05,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({3968, 4040, 4041}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {3968, 4040, 4041},
	compassTextures = {
		'/esoui/art/icons/achievement_u42_zone_flavor1.dds',
		'/esoui/art/icons/achievement_u42_rds.dds',
		'/esoui/art/icons/u42_wandering_world_boss.dds',
	},

	-- getPins = function(self)
    --     local map = _getFileName()
    --     local data = MP['Achievements'][map]

    --     if not data then return end  -- TODO: add diagnostic warn

	-- 	local out = {}
    --     for index, achievementId in pairs({3968, 4040, 4041}) do
    --         local achData = data[achievementId]
    --         if achData then
    --             for _, pinData in pairs(achData) do
    --                 local x, y, criterionIndex = pinData[1], pinData[2], pinData[3]

    --                 local completed
	-- 				if self.sv.show[achievementId] then
	-- 					completed = false
	-- 				else
	-- 					if criterionIndex then
	-- 						local description, numCompleted, numRequired = GetAchievementCriterion(achievementId, criterionIndex)
	-- 						completed = numCompleted >= numRequired
	-- 					else
	-- 						completed = IsAchievementComplete(achievementId)
	-- 					end
	-- 				end

	-- 				-- TODO: v move out, this must be filled on inventory change or full invventory scan
	-- 				local AchievementItems = {[1712]={},[1250]={},[2099]={},[1958]={},[2320]={},[2463]={},[2534]={},[2669]={},[2759]={}}

    --                 local haveItem = (AchievementItems[achievementId]
    --                                   and AchievementItems[achievementId][criterionIndex]) and true or false

    --                 if not (completed or haveItem) then
    --                     out[#out+1] = {
    --                         x = x,
    --                         y = y,
	-- 						atlasIndex = index,  -- TODO: no default
    --                     }
    --                 end
    --             end
    --         end
    --     end

    --     return out
    -- end,
}

PinTypes[SEASONS_OF_THE_WORM_CULT] = {
	name = MAP_PINS_SI_SEASONS_OF_THE_WORM_CULT,
	labelIcon = '/esoui/art/treeicons/tutorial_idexicon_goldroad_up.dds',
	filterTooltip = _achievementTooltipBuilder({
		[4432] = 'esoui/art/icons/achievement_u46_zone_flavor1.dds',
		[4433] = 'esoui/art/icons/achievement_u46_zone_flavor2.dds',
		[4434] = 'esoui/art/icons/achievement_u46_zone_flavor3.dds',
		[4435] = 'esoui/art/icons/achievement_u46_zone_flavor4.dds',
		[4455] = 'esoui/art/icons/u48_zone_flavor1.dds',
		[4456] = 'esoui/art/icons/u48_zone_flavor2.dds',
		[4457] = 'esoui/art/icons/u48_zone_flavor3.dds',
	}),
	atlas = _a('SEASONS_OF_THE_WORM_CULT.dds'),
	atlasW = 7,
	atlasH = 1,
	maxDistance = 0.05,
	panels = {PANEL_PVE},
	getPins = AchievementHandler({4432, 4433, 4434, 4435, 4455, 4456, 4457}),
	tooltip = PinTypes[UNDAUNTED].tooltip,  -- default achievements tooltip
	achievements = {4432, 4433, 4434, 4435, 4455, 4456, 4457},
	compassTextures = {
		'/esoui/art/icons/achievement_u46_zone_flavor1.dds',
		'/esoui/art/icons/achievement_u46_zone_flavor2.dds',
		'/esoui/art/icons/achievement_u46_zone_flavor3.dds',
		'/esoui/art/icons/achievement_u46_zone_flavor4.dds',
		'/esoui/art/icons/u48_zone_flavor1.dds',
		'/esoui/art/icons/u48_zone_flavor2.dds',
		'/esoui/art/icons/u48_zone_flavor3.dds',
	},
}

PinTypes[DYNAMIC_ENCOUNTERS] = {
	name = MAP_PINS_SI_DYNAMIC_ENCOUNTERS,
	labelIcon = '/esoui/art/icons/mapkey/mapkey_dynamic_world_event.dds',
	texture = '/esoui/art/icons/mapkey/mapkey_dynamic_world_event.dds',

	maxDistance = 0.05,
	level = 100,
	size = 28,
	panels = {PANEL_PVE},
	getPins = function(self)
		local map = _getFileName()
		local data = MP['DynamicEncounters'][map]

		if not data then return end  -- TODO: add diagnostic warn

		local out = {}
		for _, pinDatum in ipairs(data) do
			out[#out+1] = {
				x = pinDatum[1],
				y = pinDatum[2],
			}
		end

		return out
	end,
	tooltip = {
		-- TODO: legacy ZOS way of doing this is kinda fragile and disconnect between tooltip and creator is possible :/
		tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		creator = function(tag)
			local icon = '/esoui/art/icons/mapkey/mapkey_dynamic_world_event.dds'
			local name = GetString(MAP_PINS_SI_DYNAMIC_ENCOUNTERS)

			ShowInInformationTooltip(icon, name)
		end,
	},
}

-- ----------------------------------------------------------------------------

function addon:Initialize()
    GLOBAL_MP_Perf.Start('Initialize')
    self.sv = ZO_SavedVars:New('MP_SavedVars', 2, nil, DEFAULTS)
	self.gsv = ZO_SavedVars:NewAccountWide('MP_SavedGlobal', 1, nil, DEFAULTS_GLOBAL)  -- SavedGlobal

	self.userPins = self.gsv.userPins
	self.closedTimeBreaches = self.sv.closedTimeBreaches

    self.customChestData = ZO_SavedVars:NewAccountWide('MP_ChestData', 2, nil, {})
	self.customThievesTroveData = ZO_SavedVars:NewAccountWide('MP_ThievesTrove', 2, nil, {})

	self.pinManager = ZO_WorldMap_GetPinManager()

    self:AddSlashCommands()

    self.filterCount = 33  -- TODO: can replace by something better?

    -- zo_callLater(function()
	-- 	local loadIndex = 0
	-- 	EVENT_MANAGER:RegisterForUpdate(EVENT_NAMESPACE, 5, function()
	-- 		loadIndex = loadIndex + 1
	-- 		if loadIndex == 1 then self:LoadBosses() end
	-- 		if loadIndex == 2 then self:LoadSkyShards() end
	-- 		if loadIndex == 3 then self:LoadLorebooks() end
	-- 		if loadIndex == 4 then self:LoadTreasureMaps() end
	-- 		if loadIndex == 5 then self:LoadUnknownPOI() end
	-- 		if loadIndex == 6 then self:LoadChestData() end
	-- 		if loadIndex == 7 then self:LoadAchievements() end
	-- 		if loadIndex == 8 then self:LoadFishingNodes() end
	-- 		if loadIndex == 9 then
	-- 			EVENT_MANAGER:UnregisterForUpdate(EVENT_NAMESPACE)
	-- 			self:CreateFilter()
	-- 			self:CreateSettingMenu()

	-- 			self:OnMapChanged()
	-- 			CALLBACK_MANAGER:RegisterCallback('OnWorldMapChanged', function() self:OnMapChanged() end)
	-- 			self:RegisterEvents()
	-- 		end
	-- 	end)
	-- end, 250)

	self.asyncTasks = {}
	self.taskStatus = {}

	self.mapCache = {}
	self.pinCache = {}

	self.checkBoxPool = ZO_ControlPool:New('ZO_CheckButton', ZO_WorldMapFilters, 'CheckBox')  -- TODO: parent control - ZO_WorldMapInfo?

	ZO_PostHook(ZO_WorldMapFilterPanel_Shared, 'AnchorControl', function()  -- TODO: temporary to make all custom filters appear after default
		self:ReanchorActiveFilters()
	end)

	self:AddCompassTypes()

	self:MakeFiltersScroll()
	self:AddFilterControls()

	local function PostBuildPreHook(panel)
		-- df('panel.PostBuildControls')
		self:AddActiveFilters(panel)
	end

	-- TODO: somehow it worked once and then stopped, so I have to prehook every panel
	-- ZO_PreHook(ZO_WorldMapFilterPanel_Gamepad, 'PostBuildControls', PostBuildPreHook)

	for i = 1, #PANELS do
		local panelName = PANELS[i]
		ZO_PreHook(GAMEPAD_WORLD_MAP_FILTERS[panelName], 'PostBuildControls', PostBuildPreHook)
	end

	self.surfaces = {}  -- TODO: temporary

	-- self.activeFilters = {}
	self.activeTypes = {}

	local achievementItems = {}
	for achievementId in pairs(MP.TrophyTables) do
		achievementItems[achievementId] = {}
	end
	self.achievementItems = achievementItems
	self:ScanInventory()  -- tested with Construct's Nillification Staff

	self:RegisterEvents()
    GLOBAL_MP_Perf.Finish('Initialize')
end

local dummyFn = function() end
function addon:AddCompassTypes()
	if not COMPASS_PINS then return end

	-- AddCustomPin(pinType, pinCallback, layout, savedVarTable)

	for type_, desc in ipairs(PinTypes) do
		if desc.compassTextures then
			for i = 1, #desc.compassTextures do
				COMPASS_PINS:AddCustomPin(ADDON_NAME..type_..'_'..i, dummyFn, {
					maxDistance = 0.05,
					level = 30,
					size = 40,
					texture = desc.compassTextures[i],
				})
				-- df('Added custom compass type: %s', ADDON_NAME..type_..'_'..i)
			end
		end
	end
end

function addon:MakeFiltersScroll()
	if not WORLD_MAP_FILTERS then return end

	-- local panels = {'pvePanel', 'pvpPanel', 'imperialPvPPanel'}

	local panelSuffixes = {
		pvePanel         = 'PvE',
		pvpPanel         = 'PvP',
		imperialPvPPanel = 'ImperialPvP',
	}

	local function _makePanelScroll(panelName, suffix)
		local panel = WORLD_MAP_FILTERS[panelName]

		if not panel then
			error(('No panel %s found'):format(panelName))
			return
		end

		local parentName = 'ZO_WorldMapFilters'..suffix
		local containerName = parentName..'Container'
		local container = _G[containerName] or WINDOW_MANAGER:CreateControlFromVirtual(containerName, _G[parentName], 'ZO_ScrollContainer')
		local containerScrollChild = container:GetNamedChild('ScrollChild')

		container:SetAnchorFill()

		if panel.checkBoxPool then
			panel.checkBoxPool.parent = containerScrollChild
			for i, control in pairs(panel.checkBoxPool.m_Active) do
				control:SetParent(panel.checkBoxPool.parent)
			end

			local checkBoxName = parentName..'CheckBox1'
			local checkBox = _G[checkBoxName]
			if checkBox then
				local valid, point, control, relPoint, x, y = checkBox:GetAnchor(0)
				if control == panel.control then
					checkBox:SetAnchor(point, containerScrollChild, relPoint, x, y)
				end
			end
		end

		if panel.comboBoxPool then
			panel.comboBoxPool.parent = containerScrollChild
			for i, control in pairs(panel.comboBoxPool.m_Active) do
				control:SetParent(panel.comboBoxPool.parent)
			end

			local comboBoxName             = parentName..'ComboBox1'
			local comboBox = _G[comboBoxName]
			if comboBox then
				local valid, point, control, relPoint, x, y = comboBox:GetAnchor(0)
				if control == panel.control then
					comboBox:SetAnchor(point, containerScrollChild, relPoint, x, y)
				end
			end
		end
	end

	for panelName, panelSuffix in pairs(panelSuffixes) do
		_makePanelScroll(panelName, panelSuffix)
	end
end

local POS = '%.3f,%.3f'
local function _formatPosition(x, y)
	return POS:format(x, y):gsub('0%.', '.')
end

local LOC = '%s={{%s,%s}},'
local LOC1 = '{%s,%s},'
local LOC2 = '%s={%s},'

function addon:AddSlashCommands()
    -- TODO: check commands #loc_commands_data_format
	-- CHAT_ROUTER:AddSystemMessage

    SLASH_COMMANDS['/loc'] = function()
		local pos = _formatPosition(GetMapPlayerPosition('player'))
		StartChatInput(LOC:format(_getFileName(), pos, tostring(self.lastAchievement)))
	end

	SLASH_COMMANDS['/loc1'] = function()
		local pos = _formatPosition(GetMapPlayerPosition('player'))
		StartChatInput(LOC1:format(pos, tostring(self.lastAchievement)))
	end

	SLASH_COMMANDS['/loc2'] = function()
		local pos = _formatPosition(GetMapPlayerWaypoint())
		StartChatInput(LOC2:format(_getFileName(), pos))
    end

    -- SLASH_COMMANDS['/mpdm'] = function()
	-- 	... = not ...
	-- 	df('Map Pins developer mode is now %s', ... and 'enabled' or 'disabled')
	-- end

	local MIN_PIN_SIZE = 16
	local MAX_PIN_SIZE = 40
	local WRONG_PING_SIZE_MESSAGE = ('Wrong pin size, expected %d-%d'):format(MIN_PIN_SIZE, MAX_PIN_SIZE)
    SLASH_COMMANDS['/pinsize'] = function(n)
		n = tonumber(n)

		if n and n >= MIN_PIN_SIZE and n <= MAX_PIN_SIZE then
			self:SetPinSize(n)  -- TODO
		else
			CHAT_ROUTER:AddSystemMessage(WRONG_PING_SIZE_MESSAGE)
		end
	end

	SLASH_COMMANDS['/mpshow'] = function(n)
        n = tonumber(n)
		if not n then return end

        local show = self.sv.show

        if show[n] then
            show[n] = nil
        else
            show[n] = true
        end
	end

	SLASH_COMMANDS['/mpallfish'] = function()
		local newValue = not self.sv.allFish

		self.sv.allFish = newValue
		df('allFish now set to %s', tostring(newValue))

		self:UpdatePins(FISHING_NODES)
	end
end

function addon:SetPinSize(newSize)
    error('Unimplemented')
end

--[[
function addon:LoadBosses()
end

function addon:LoadSkyshards()
end

function addon:LoadLorebooks()
end

function addon:LoadTreasureMaps()
end

function addon:LoadUnknownPOI()
end

function addon:LoadChestData()
end

function addon:LoadAchievements()
end

function addon:LoadFishingNodes()
end
--]]

-- Setup/Call AddCustomPin for filters
function addon:CreateFilter()
    -- local function AddPin(pin, pinLayout)
	-- 	local TooltipCreator = (not PinTooltipSupres[pin] and PinTooltipCreator or nil)
	-- 	local name = pinLayout.name
	-- 	pinLayout.size = pinLayout.size or self.gsv.pinsize * pinLayout.k
	-- 	self.pinManager:AddCustomPin(name, function() MapPinAddCallback(pin) end, nil, pinLayout, TooltipCreator)
	-- 	local id = _G[name]
	-- 	return id
	-- end

	-- for i = 1, self.filterCount do
	-- 	local filter = PinTypes[i]
	-- 	if filter then
	-- 		if filter.section then
	-- 			for i0, pinLayout in pairs(filter) do
	-- 				if type(pinLayout) == 'table' and pinLayout.name then
	-- 					PinTypes[i0] = pinLayout
	-- 					pinLayout.filter = i
	-- 					local id = AddPin(i0, pinLayout)
	-- 					filter.id[i0] = id
    --                     PinId[i0] = id
	-- 					table.insert(filter.pin, i0)
	-- 				end
	-- 			end
	-- 			self.pinManager:AddCustomPin(filter.name)
	-- 			self.filterIdToFilterIndex[_G[filter.name]] = i
	-- 		else
	-- 			local id = AddPin(i,filter)
    --             filter.id[i] = id
    --             PinId[i] = id
	-- 			self.filterIdToFilterIndex[id] = i
	-- 		end
	-- 		if not self.sv[i] then self.sv[i] = false end  -- TODO: in DEFAULTS there are only ~20 filters, but looks like there are 33 in total
	-- 	end
	-- end
end

-- Create LHAS Settings Menu
function addon:CreateSettingMenu()
end

-- Added out filters to the filter controls
function addon:AddFilterControls()
	GLOBAL_MP_Perf.Start('AddFilterControls')
	-- local function GetCroppedAchievementInfo(id)
	-- 	local name, _, _, icon = GetAchievementInfo(id)
	-- 	local pos = string.find(name, '<<player')
	-- 	return pos and table.concat({string.sub(name,0,pos-1), string.match(string.sub(name,pos), '<<player{([%D]+)/[%D]+}>>([%D]*)')}) or name, icon
	-- end

	-- local function SetNameForMapPinGroup(i)
	-- 	local mapPinGroup = _G[CustomPins[i].name]
	-- 	local icon = zo_iconFormat((CustomPins[i].def_texture or CustomPins[i].texture), 24, 24)
	-- 	local name = CustomPins[i].ach and GetCroppedAchievementInfo(i) or Loc(string.gsub(CustomPins[i].name,'pinType_',''))
	-- 	ZO_CreateStringId('SI_MAPFILTER' .. mapPinGroup, icon..' '..name)
	-- 	return mapPinGroup
	-- end

	-- local function FilterCallback()
	-- 	RegisterEvents()
	-- end

	self.checkboxToType = {}
	self.typeToCheckboxControl = {}

	-- GAMEPAD_WORLD_MAP_FILTERS
	-- TODO: reafactor
	local function AddCheckBox(panel, customType, label, callback)
		-- if not panel.checkBoxPool then
        -- 	panel.checkBoxPool = ZO_ControlPool:New('ZO_CheckButton', panel.control, 'CheckBox')
    	-- end

		local checkBox = self.checkBoxPool:AcquireObject()
		ZO_CheckButton_SetLabelText(checkBox, label)
		ZO_CheckButton_SetToggleFunction(checkBox, callback)

		self.checkboxToType[checkBox] = customType

		ZO_CheckButton_SetCheckState(checkBox, self.sv[customType])

		local desc = PinTypes[customType]
		if desc.filterTooltip then
			-- TODO: each tooltip has separate function, refactor
			checkBox:SetHandler('OnMouseEnter', function(ctrl)
				ZO_Tooltips_ShowTextTooltip(ctrl, LEFT, type(desc.filterTooltip) == 'string' and desc.filterTooltip or desc.filterTooltip())
			end)
			checkBox:SetHandler('OnMouseExit', ZO_Tooltips_HideTextTooltip)
		end

		self.typeToCheckboxControl[customType] = checkBox
	end

	local function onCheckboxChange(checkbox, checked)
		local type = self.checkboxToType[checkbox]
		-- df('MapPins checkbox type %d changed to %s', type, tostring(checked))
		self.sv[type] = checked
		self:UpdatePins(type)
	end

	-- TODO: check if refactoring needed
	for type, desc in ipairs(PinTypes) do
		local label = self:GetPinTypeLabel(type)
		-- df('Creating checkbox for id %d type, label: %s', type, label)
		AddCheckBox(nil, type, label, onCheckboxChange)
	end

	self.typeToCheckboxControlGamepad = {}

	local function ToggleFunction(data)
		local self_ = GAMEPAD_WORLD_MAP_FILTERS.currentPanel

		data.currentValue = not data.currentValue
		self_:BuildControls()
		SCREEN_NARRATION_MANAGER:QueueParametricListEntry(self_.list)

		self.sv[data.customType] = data.currentValue
		self:UpdatePins(data.customType)
	end

	local function AddCheckBoxGamepad(customType)
		local info =
		{
			name = self:GetPinTypeLabel(customType),
			onSelect = ToggleFunction,
			-- mapPinGroup = mapPinGroup,
			-- refreshFunction = refreshFunction,
			customType = customType,
			showSelectButton = true,
			narrationText = function(entryData, entryControl)
				return ZO_FormatToggleNarrationText(entryData.text, entryData.currentValue)
			end,
		}

		local checkBox = ZO_GamepadEntryData:New(info.name)
		checkBox:SetDataSource(info)
		checkBox.currentValue = self.sv[customType]  -- TODO: can move to table above?

		-- table.insert(self.pinFilterCheckBoxes, checkBox)  -- TODO: need this or not

		self.typeToCheckboxControlGamepad[customType] = checkBox
		-- self.list:AddEntry('ZO_GamepadWorldMapFilterCheckboxOptionTemplate', checkBox)
	end

	-- TODO: extract
	for type, desc in ipairs(PinTypes) do
		-- df('Creating gamepad checkbox for id %d type', type)
		AddCheckBoxGamepad(type)
	end
	GLOBAL_MP_Perf.Finish('AddFilterControls')
end

local pinPerfTags = {}
local function _getPinPerfTag(prefix, type_)
	local key = prefix .. type_
	local tag = pinPerfTags[key]
	if tag then return tag end

	local desc = PinTypes[type_]
	local name = desc and GetString(desc.name) or tostring(type_)
	tag = ('%s: %s'):format(prefix, name)
	pinPerfTags[key] = tag
	return tag
end

function addon:GetPinTypeLabel(type)  -- TODO: actual names, translated
	-- return ('Text %d'):format(type)
	local desc = PinTypes[type]
	local icon = zo_iconFormat(desc.labelIcon, 24, 24) or ''

	return '(n) '..icon..GetString(desc.name)
end

--[[
function addon:OnMapChanged()
    if not GAMEPAD_WORLD_MAP_FILTERS then return end

    -- Q: what 'i' is? TODO: better naming
	for mapPinGroup, i in pairs(self.filterIdToFilterIndex) do
        GAMEPAD_WORLD_MAP_FILTERS.currentPanel:SetPinFilter(mapPinGroup, self.sv[i] ~= false)
	end
end
--]]

function addon:ReanchorActiveFilters()  -- TODO: rename
	GLOBAL_MP_Perf.Start('ReanchorActiveFilters')
	-- df('addon.ReanchorActiveFilters')
	local function _reanchorKeyboard()
		local panel = WORLD_MAP_FILTERS.currentPanel

		-- global is not used in Map Pins
		if WORLD_MAP_FILTERS.currentPanel == WORLD_MAP_FILTERS.globalPanel then
			return
		end

		local previousControl = panel.lastControl
		local previousOffsetX = panel.lastOffsetX

		local panelScroll = panel.control:GetNamedChild('ContainerScrollChild')

		for customType = 1, #PinTypes do
			local show = false
			for i = 1, #PinTypes[customType].panels do
				local panelName = PinTypes[customType].panels[i]
				local panel_ = WORLD_MAP_FILTERS[panelName]
				if panel_ == panel then
					show = true
					break
				end
			end

			local checkbox = self.typeToCheckboxControl[customType]
			-- local isActive = self.activeFilters[checkbox]
			local isActive = self.activeTypes[customType]

			show = show and isActive

			checkbox:SetHidden(not show)
			if show then
				local offsetX = 0
				checkbox:ClearAnchors()
				checkbox:SetParent(panelScroll)  -- TODO: measure how long it takes
				checkbox:SetAnchor(TOPLEFT, previousControl, BOTTOMLEFT, offsetX - previousOffsetX, 8)  -- TODO: offsetX - previousOffsetX
				previousControl = checkbox
				previousOffsetX = offsetX
			end
		end
	end

	if IsInGamepadPreferredMode() then
		-- df('Calling ...currentPanel:BuildControls()')
		GAMEPAD_WORLD_MAP_FILTERS.currentPanel:BuildControls()
	else
		_reanchorKeyboard()
	end
	GLOBAL_MP_Perf.Finish('ReanchorActiveFilters')
end

local function _getPanelName(panel)
	for i = 1, #PANELS do
		local panelName = PANELS[i]
		if GAMEPAD_WORLD_MAP_FILTERS[panelName] == panel then
			return panelName
		end
	end
end

function addon:AddActiveFilters(panel)
	-- local panel = GAMEPAD_WORLD_MAP_FILTERS.currentPanel
	-- df('Switching to %s, adding active filters to it', _getPanelName(panel))

	-- global is not used in Map Pins
	if panel == GAMEPAD_WORLD_MAP_FILTERS.globalPanel then
		return
	end

	GLOBAL_MP_Perf.Start('AddActiveFilters')

	for customType = 1, #PinTypes do
		local show = false
		for i = 1, #PinTypes[customType].panels do
			local panelName = PinTypes[customType].panels[i]
			local panel_ = GAMEPAD_WORLD_MAP_FILTERS[panelName]

			-- df('Pin type: %d, panelName: %s, currently opened: %s', customType, panelName, tostring(panel_ == panel))

			if panel_ == panel then
				show = true
				break
			end
		end

		-- for i = 1, #PinTypes[customType].panels do
		-- 	local panelName = PinTypes[customType].panels[i]
		-- 	local panel = GAMEPAD_WORLD_MAP_FILTERS[panelName]
		-- 	panel.list:AddEntry('ZO_GamepadWorldMapFilterCheckboxOptionTemplate', checkBox)
		-- end

		local checkbox = self.typeToCheckboxControlGamepad[customType]
		-- local isActive = self.activeFilters[checkbox]
		local isActive = self.activeTypes[customType]
		-- local isActive = true

		show = show and isActive

		if show then
			-- df('%d pin type added to gamepad panel', customType)
			panel.list:AddEntry('ZO_GamepadWorldMapFilterCheckboxOptionTemplate', checkbox)
		end
	end
	GLOBAL_MP_Perf.Finish('AddActiveFilters')
end

function addon:OnAchievementUpdate(achievementId)
	self.lastAchievement = achievementId  -- for /loc, ...

	-- other achievements with `achievements` field specified
	if self.achievementToType[achievementId] then
		self:UpdatePins(self.achievementToType[achievementId])
		return
	end

	-- Delve bosses
	if MP.BossesAchievements[achievementId] then
		self:UpdatePins(DELVE_BOSSES)  -- TODO: does it has "turned on" guard?
		self:UpdatePins(DELVE_BOSSES_DONE)
	-- Fishing
	elseif MP.FishingAchievements[achievementId] then  -- and SavedVars[17] -- TODO: does it has "turned on" guard?
		self:UpdatePins(FISHING_NODES)
	end
end

function addon:OnSkyshardsUpdated()
    self:UpdatePins(SKYSHARDS)
end

function addon:OnBookLearned(categoryIndex, collectionIndex, bookIndex, guildIndex, isMaxRank)
	if categoryIndex == 1 then
		self:UpdatePins(LOREBOOKS)
	end
end

local function _getXY_Interact()
	local x, y = GetMapPlayerPosition('player')
	x = math.floor(x * 10000) / 10000
	y = math.floor(y * 10000) / 10000

	return x, y
end

local function _saveChestOrTrove_Interact(tbl, sub, x, y, name)
	if not tbl[sub] then
		tbl[sub] = {}
	end
	table.insert(tbl[sub], {x, y})
	df('New %s found at %05.02f x %05.02f', name, zo_round(x * 10000)/100, zo_round(y * 10000)/100)
end

local function _coordinateExists(chestData, x, y, delta)
	for i, data in pairs(chestData) do
		if abs(data[1] - x) < delta and abs(data[2] - y) < delta then
			return true
		end
	end
end

function addon:ThievesTroveExists(map, x, y)
	local delta = 0.014

	local mapData = MP.Chests[map]
	if mapData then
		for chestType, chestData in pairs(mapData) do
			if _coordinateExists(chestData, x, y, delta) then
				return true
			end
		end
	end

	mapData = self.userPins.thievesTroves[map]
	if mapData and _coordinateExists(mapData, x, y, delta) then
		return true
	end
end

function addon:ChestExists(zone, x, y)
	local subzoneOrDungeon = (GetMapType() == MAPTYPE_SUBZONE or GetMapContentType() == MAP_CONTENT_DUNGEON)
	local delta = subzoneOrDungeon and 0.01 or 0.003

	local mapData = MP.Chests[zone]
	if mapData then
		for chestType, chestData in pairs(mapData) do
			if _coordinateExists(chestData, x, y, delta) then
				return true
			end
		end
	end

	mapData = self.userPins.chests[zone]
	if mapData and _coordinateExists(mapData, x, y, delta) then
		return true
	end
end

local THIEVES_TROVE_STRING = GetString(MAP_PINS_SI_IS_THIEVES_TROVE)
local CHEST_STRING = GetString(MAP_PINS_SI_IS_CHEST)
local TIME_BREACH_STRING = GetString(MAP_PINS_SI_IS_TIME_BREACH)
function addon:OnInteract(result, interactTargetName)
	if result ~= CLIENT_INTERACT_RESULT_SUCCESS then return end
	if THIEVES_TROVE_STRING == interactTargetName then  -- TODO: if SavedVars[7]
		local zone = _getFileName()
		if zone then
			local x, y = _getXY_Interact()
			if not self:ThievesTroveExists(zone, x, y) then
				_saveChestOrTrove_Interact(self.userPins.thievesTroves, zone, x, y, 'thieves trove')
				df("NEW: %s", THIEVES_TROVE_STRING)  -- TODO: remove after testing
			end
		end
	elseif CHEST_STRING == interactTargetName then  -- TODO: if SavedVars[7]
		-- ChestsLooted = ChestsLooted + 1  -- TODO: ? never used
		local zone = _getFileName()
		if zone then
			local x, y = _getXY_Interact()
			if not self:ChestExists(zone, x, y) then
				_saveChestOrTrove_Interact(self.userPins.chests, zone, x, y, 'chest')
				df("NEW: %s", CHEST_STRING)  -- TODO: remove after testing
			end
		end
	elseif TIME_BREACH_STRING == interactTargetName then  -- TODO: event quest advanced ...
		local zone = _getFileName()
		if zone then
			local x, y = _getXY_Interact()
			local delta = 0.03

			local mapData = MP.TimeBreaches[zone]

			if mapData then
				for i, data in ipairs(mapData) do
					if abs(data[1] - x) < delta and abs(data[2] - y) < delta then
						if not self.closedTimeBreaches[zone] then
							self.closedTimeBreaches[zone] = {}
						end
						self.closedTimeBreaches[zone][i] = true
						self:UpdatePins(TIME_RIFTS)
					end
				end
			end
		end

		-- TOOD: PSIJIC V2
		-- zo_callLater(function()
		-- 	self:UpdatePins(TIME_RIFTS)
		-- end, 6000)
	end
end

function addon:TickAchievementItem(achievementId, itemId)
	local achievementTable = MP.TrophyTables[achievementId]
	-- AchievementItems[achievementId][achievementTable[itemId]] = true
	self.achievementItems[achievementId][achievementTable[itemId]] = true
end

local function _getAchievementItemAchievementId(itemId)
	-- TODO: it was not working at all because of ipairs, is it actually needed then?
	for achievementId, achievementTable in pairs(MP.TrophyTables) do
		if achievementTable[itemId] then
			return achievementId
		end
	end
end

function addon:OnLootReceived(receivedBy, itemName, quantity, soundCategory, lootType, self_, isPickpocketLoot, questItemIcon, itemId, isStolen)
	if lootType ~= LOOT_TYPE_ITEM and lootType ~= LOOT_TYPE_QUEST_ITEM then return end

	-- TODO: add itemData and itemData.itemType == ITEMTYPE_TROPH from `ScanInventory`?

	local achievementId = _getAchievementItemAchievementId(itemId)
	if achievementId then
		self:TickAchievementItem(achievementId, itemId)
		-- PinManager:RefreshCustomPins(_G[CustomPins[achId].name])
		self:UpdatePins(self.achievementToType[achievementId])  -- TODO: correct?
	end
end

function addon:ScanInventory(...)
	GLOBAL_MP_Perf.Start('ScanInventory')
	for _, itemData in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
		if itemData and itemData.itemType == ITEMTYPE_TROPHY then
			local itemId = GetItemId(BAG_BACKPACK, itemData.slotIndex)
			local achievementId = _getAchievementItemAchievementId(itemId)
			if achievementId then
				self:TickAchievementItem(achievementId, itemId)
			end
		end
	end
	GLOBAL_MP_Perf.Finish('ScanInventory')
end

function addon:RegisterEvents()
	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, function()
		self:UpdateAllPins()
	end)

	CALLBACK_MANAGER:RegisterCallback('OnWorldMapChanged', function() self:OnMapChanged() end)
    CALLBACK_MANAGER:RegisterCallback('OnWorldMapModeChanged', function() self:OnMapChanged() end)

	local achievementToType = {}
	for customType, desc in ipairs(PinTypes) do
		if desc.achievements then
			for _, achievementId in ipairs(desc.achievements) do
				if achievementToType[achievementId] and DEBUG then
					error('Achievement '..achievementId..' already tied to pin type'..achievementToType[achievementId])
				end
				achievementToType[achievementId] = customType
			end
		end
	end
	self.achievementToType = achievementToType

	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_ACHIEVEMENT_UPDATED, function(_, achievementId)
		self:OnAchievementUpdate(achievementId)
	end)

	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_ACHIEVEMENT_AWARDED, function(_, name, points, achievementId, link)
		self:OnAchievementUpdate(achievementId)
	end)

    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_SKYSHARDS_UPDATED, function()
		self:OnSkyshardsUpdated()
	end)

	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_LORE_BOOK_LEARNED, function(_, ...)
		self:OnBookLearned(...)
	end)

	local function OnBackpackChanged(bagId, slotIndex, newSlotData, suppressItemAlert)
		if bagId ~= BAG_BACKPACK then return end  -- TODO: or UpdatingMapPin[6], zo_callLater was used
		-- UpdatingMapPin[6] = true
		-- UpdatingMapPin[6] = false

		-- TODO: no check if was map slot changed or any other item slot!!!
		self:UpdatePins(TREASURE_MAPS)
	end

	SHARED_INVENTORY:RegisterCallback('SlotAdded', OnBackpackChanged)  -- TODO: not sure if it will fire if amount of stacks changed
	SHARED_INVENTORY:RegisterCallback('SlotRemoved', OnBackpackChanged)

	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_LOOT_RECEIVED, function(_, ...)
		self:OnLootReceived(...)
	end)

	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_CLIENT_INTERACT_RESULT, function(_, ...)
		self:OnInteract(...)
	end)

	local function RegisterChestRefresh()
		local lastX, lastY = 0, 0
		local lastMap = nil

		EVENT_MANAGER:RegisterForUpdate(EVENT_NAMESPACE..'ChestRefresh', 5000, function()
			local x, y = GetMapPlayerPosition('player')
			if not x or not y then return end

			local map = GetMapTileTexture()
			if map ~= lastMap then
				self:UpdatePins(TREASURE_CHESTS)
			else
				local range = GetMapContentType() == MAP_CONTENT_DUNGEON and 0.15 or 0.05

				local dx, dy = x - lastX, y - lastY
				if dx * dx + dy * dy > range * range then
					self:UpdatePins(TREASURE_CHESTS)
				end
			end
			lastMap = map
			lastX, lastY = x, y
		end)
	end

	-- TODO: integrations
	if VOTANS_MINIMAP or FyrMM or AUI and AUI.Minimap.DoesShow() or BUI and BUI.Vars.MiniMap then
		RegisterChestRefresh()
	end

	WORLD_MAP_SCENE:RegisterCallback('StateChange', function(oldState, newState)
		if newState == SCENE_SHOWING then
			self:UpdatePins(TREASURE_CHESTS)
		end
	end)

	-- else
	-- 	WORLD_MAP_SCENE:UnregisterCallback("StateChange")
	-- 	EVENT_MANAGER:UnregisterForUpdate("MapPins_Chest_Refresh")


	-- local function ResizePins(minimap)
	-- 	ZO_MapPin.PIN_DATA[_G[CustomPins[8].name]].size  = minimap and 40*BUI.Vars.PinScale/100 or 40 	-- Unknown POI
	-- 	ZO_MapPin.PIN_DATA[_G[CustomPins[17].name]].size = minimap and 10 or SavedGlobal.pinsize		-- Fishing nodes
	-- end

	-- if BUI and BUI.name == 'BanditsUserInterface' then  -- TODO:  if SavedVars[8] and
	-- 	CALLBACK_MANAGER:RegisterCallback('BUI_MiniMap_Shown', ResizePins)
	-- end
end

function addon:SetCheckboxTypeActive(customType, active)
	for checkbox, type_ in pairs(self.checkboxToType) do
		if customType == type_ then
			checkbox:SetHidden(not active)
			-- self.activeFilters[checkbox] = active  -- TODO: is there a better approach?
			self.activeTypes[customType] = active
		end
	end
end

function addon:_updatePins(type_)
	-- TODO: if map is closed/no other map shown (minimap) - mark as dirty and exit + COMPASS
	-- if COMPASS_PINS then COMPASS_PINS:RefreshPins(name) end  -- TODO: need to update compass sync with map pins
	self:RemovePins(type_)

	if self.sv[type_] then
		-- local success = self:AddPins(type)  -- TODO: decide how to implement feature to hide checkboxes
		self:AddPins(type_)
	end
end

function addon:UpdatePins(type_)
	if self:UseAsyncUpdates() then
		local task = self:CreateAsyncTask('UpdatePins'..type_, true)
		task:Then(function()
			self:_updatePins(type_)
		end)
	else
		self:_updatePins(type_)
	end
end

function addon:RemovePins(type_)
	-- no per-type testing because it should be fast for any type
	GLOBAL_MP_Perf.Start('RemovePins')

	local canvas = self.surfaces[type_]
	if canvas then
		canvas:Clear()
	end

	if COMPASS_PINS then
		local desc = PinTypes[type_]
		if desc.compassTextures then
			for i = 1, #desc.compassTextures do
				COMPASS_PINS:RemovePins(ADDON_NAME..type_..'_'..i)
			end
		end
	end

	GLOBAL_MP_Perf.Finish('RemovePins')
end

function addon:GetPins(customType)
	local map = _getFileName()

	if self.mapCache[customType] == map then
		df('Cache hit for %s', GetString(PinTypes[customType].name))
		return self.pinCache[customType]
	end

	local perfTagGetPins = _getPinPerfTag('GetPins', customType)
	GLOBAL_MP_Perf.Start(perfTagGetPins)

	local pins = PinTypes[customType].getPins(self)  -- TODO: clear table instead of creating new
	self.mapCache[customType] = map
	self.pinCache[customType] = pins

	GLOBAL_MP_Perf.Finish(perfTagGetPins)

	return pins
end

local THROTTLE_DELAY = 50  -- TODO: remove after testing
local BATCH_SIZE = 10
function addon:AddPins(type_)
	local pins = self:GetPins(type_)

	-- df('%s pins affected', tostring(pins and #pins))
	if not pins then return end  -- early exit, no pins at all

	local perfTag = _getPinPerfTag('AddPins', type_)
	local perfTagCompass = _getPinPerfTag('AddCompassPins', type_)
	GLOBAL_MP_Perf.Start(perfTag)

	self:InitializeCanvas(type_)

	local canvas = self.surfaces[type_]
	local desc = PinTypes[type_]

	-- local map = _getFileName()
	-- df('adding pins to map with file name %s', map)

	local size
	local defaultSize = desc.size or DEFAULT_PIN_SIZE

	-- TODO: unify how size/scale/... work

	local function _addPin(i)
		local pin = pins[i]

		local scale
		if desc.getScale then
			scale = desc.getScale(pin)
		else
			scale = pin.scale or desc.scale
		end

		size = desc.getSize and desc.getSize(pin) or pin.size or defaultSize
		local surface = canvas:Add(pin.x, pin.y, 0, 0, size, size, pin.atlasIndex or 1, pin.tag, scale or 1)  -- TODO: is scale required?

		local tint
		if desc.getTint then
			tint = desc.getTint(pin)
		else
			tint = pin.tint or desc.tint
		end

		if tint then
			surface:SetColor(tint:UnpackRGBA())
		end
	end

	local task = LibAsync:GetCurrent()

	local function _addPinBatch(start)
		GLOBAL_MP_Perf.Start('AddPinsBatch')
		local stop = math.min(start + BATCH_SIZE - 1, #pins)
		for i = start, stop do
			_addPin(i)
		end
		GLOBAL_MP_Perf.Finish('AddPinsBatch')

		task:Delay(THROTTLE_DELAY, dummyFn)  -- TODO: remove after testing
	end

	local function _addCompassPins()
		if COMPASS_PINS and desc.compassTextures then
			GLOBAL_MP_Perf.Start(perfTagCompass)
			for i = 1, #pins do
				local pin = pins[i]
				local pinName = nil
				local textureIndex = pin.atlasIndex or 1
				if desc.compassTextures[textureIndex] then
					COMPASS_PINS:CreatePin(ADDON_NAME..type_..'_'..textureIndex, {}, pin.x, pin.y, pinName)
				end
			end
			GLOBAL_MP_Perf.Finish(perfTagCompass)
		end
	end

	if task then
		task
		:For(1, #pins, BATCH_SIZE):Do(_addPinBatch)
		:Then(_addCompassPins)
	else
		for i = 1, #pins do
			_addPin(i)
		end
		_addCompassPins()
	end

	--[[
	if not PinTypes_[type_].coords then df('`coords` not found in (%d) %s', type_, GetString(PinTypes_[type_].name)) return end  -- TODO: remove afterwards, temporary plug

	if type(PinTypes_[type_].coords) == 'string' then
		local tbl = PinTypes_[type_].coords
		local pinData = MP[tbl][map]

		if not pinData then return end
		for i = 1, #pinData do
			local pinDatum = pinData[i]
			canvas:Add(pinDatum[1], pinDatum[2], 0, 0, 32, 32, nil, {type_, i, map})
		end
	else
		df('Pin types with non-table coordinates not implemented yet')
	end
	--]]

	GLOBAL_MP_Perf.Finish(perfTag)

	return true
end

function addon:InitializeCanvas(pinType)
	if self.surfaces[pinType] then return end

	local function _onMouseEnter(tag, surface, composite)
		-- df('mouse over type %d', pinType)
		composite:AnimateScale(surface, 1, 1.3, 150)
	end

	local function _onMouseExit(tag, surface, composite)
		-- df('mouse exit type %d', pinType)
		composite:AnimateScale(surface, 1.3, 1, 150)
	end

	-- local function _getTexture(type_)
	-- 	if PinTypes_[type_].texture and type(PinTypes_[type_].texture) == 'string' then
	-- 		return PinTypes_[type_].texture
	-- 	end

	-- 	if PinTypes_[type_].def_texture then
	-- 		return PinTypes_[type_].def_texture
	-- 	end

	-- 	return  '/esoui/art/icons/icon_missing.dds'
	-- end

	local desc = PinTypes[pinType]

	local surface = LibSurfaceTools.Tools.FlexRect(ZO_WorldMapContainer, nil, _onMouseEnter, _onMouseExit)
		:SetStickyPinsEnabled(not not desc.tooltip)
	self.surfaces[pinType] = surface

	if not desc then error('Type %d does not exist', pinType) return end  -- TODO: temporary

	if desc.texture then
		if type(desc.texture) == 'string' then
			surface:SetTexture(desc.texture)
		else
			surface:SetTexture('/esoui/art/icons/icon_missing.dds')  -- TODO: temrorary
		end
	elseif desc.atlas then
		-- TODO: separate quick check for debugging only
		if not (desc.atlasW and desc.atlasH) then error(('Atlas W or H is not set for %s'):format(PinTypes[pinType].name)) end
		surface:SetTexture(desc.atlas, desc.atlasW, desc.atlasH)
	else
		-- TODO: separate quick check for debugging only
		error(('Nor texture nor atlas is specified for %s'):format(GetString(PinTypes[pinType].name)))
	end

	if desc.tooltip then
		surface:AddTooltip(desc.tooltip)
	end

	local composite = surface.composite
	composite:SetDrawTier(DT_HIGH)
	composite:SetDrawLayer(DL_CONTROLS)
	-- TODO: level is common for all pins, but in legacy they could have different levels potentially
	-- TODO: have to see what pins are affected and what to do with that (likely not important at all) #draw_level
	composite:SetDrawLevel(desc.level or DEFAULT_PIN_DRAW_LEVEL)
end

function addon:UseAsyncUpdates()
	return self.gsv.asyncUpdates ~= false
end

function addon:CreateAsyncTask(internalName, rescheduleRunning)
	local existingTask = self.asyncTasks[internalName]

	if existingTask then
		if not rescheduleRunning then
			return existingTask
		elseif self.taskStatus[internalName] == 'running' then
			-- Delay can be a source of error responsible for leftover pins after cancellation
			-- seems Delay can resurrect cancelled tasks, TODO: can report later
			existingTask:StopTimer()  -- TODO: remove after testing; see throttled `AddPins`
			existingTask:Cancel()
		end
	end

	local task = LibAsync:Create(ADDON_NAME..internalName)

	task:OnError(function()
		df('[%s] Async task %s failed: %s', ADDON_NAME, internalName, tostring(task.Error))  -- TODO: redo
	end):Finally(function()
		-- GLOBAL_MP_Perf.Finish(perfTag)
		if self.asyncTasks[internalName] == task then
			self.asyncTasks[internalName] = nil
			self.taskStatus[internalName] = nil
		end
	end):Call(function()
		self.taskStatus[internalName] = 'running'
		-- GLOBAL_MP_Perf.Start(perfTag)
	end)

	self.asyncTasks[internalName] = task
	self.taskStatus[internalName] = 'pending'

	return task
end

function addon:OnMapChanged()  -- 6-8 ms
	local newMapId = GetCurrentMapId()
	-- df('loaded mapId %s, new mapId %s', tostring(self.loadedMapId), tostring(newMapId))
	if newMapId == self.loadedMapId then return end
	self.loadedMapId = newMapId

	GLOBAL_MP_Perf.Start('OnMapChanged')

	self:UpdateAllPins()  -- 5.1-6.5 ms
	self:UpdateFilters()

	-- self.loadedMapId = newMapId
	GLOBAL_MP_Perf.Finish('OnMapChanged')
end

function addon:_updateFilters()
	GLOBAL_MP_Perf.Start('UpdateFilters')

	self:UpdateAllFiltersActivity()
	self:ReanchorActiveFilters()

	GLOBAL_MP_Perf.Finish('UpdateFilters')
end

function addon:UpdateFilters()
	if self:UseAsyncUpdates() then
		local task = self:CreateAsyncTask('UpdateFilters', true)
		task:Then(function()
			self:_updateFilters()
		end)
	else
		self:_updateFilters()
	end
end

function addon:UpdateAllPins()
	GLOBAL_MP_Perf.Start('UpdateAllPins')
	for pinType = 1, self.filterCount do
		self:UpdatePins(pinType)
	end
	GLOBAL_MP_Perf.Finish('UpdateAllPins')
end

function addon:UpdateAllFiltersActivity()
	-- df('UpdateAllFiltersVisibility')
	GLOBAL_MP_Perf.Start('UpdateAllFiltersActivity')
	for pinType = 1, self.filterCount do
		-- TODO: decide how to implement feature to hide checkboxes
		-- TODO: not perfect because it takes more than accectable, can split getPins into 2 methods \
		-- TODO: and even cache results for slow queries
		local pins = self:GetPins(pinType)
		self:SetCheckboxTypeActive(pinType, not not pins)
	end
	GLOBAL_MP_Perf.Finish('UpdateAllFiltersActivity')
end

-- ----------------------------------------------------------------------------

local function OnAddonLoad(_, addonName)
	if addonName ~= ADDON_NAME then return end
	EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED)

    addon:Initialize()
end

EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED, OnAddonLoad)

MP = addon
