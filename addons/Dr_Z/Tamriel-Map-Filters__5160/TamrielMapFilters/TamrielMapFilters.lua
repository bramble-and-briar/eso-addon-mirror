--** Tamriel Map Filters **--

--** Local Vars and Tables **--
local ADDON_NAME			= "TamrielMapFilters"
local ADDON_AUTHOR			= "|c4DA6FF@Dr_Z|r"
local ADDON_DISPLAY_NAME		= "|c4DA6FFTamriel Map Filters|r"
local ADDON_VERSION			= "1.0.2"
local SAVED_VARIABLES_NAME		= "TAMRIEL_MAP_FILTER_VARS"
local AURBIS_MAX_ZOOM			= 3.3
local TAMRIEL_MAP_ID			= 27
local CYRODIIL_ZONE_ID			= 181
local DEADLANDS_ZONE_ID			= 1286
local DEADLANDS_ENTRY_WAYSHRINE_POIS    = {
	[1] = true, -- Raging Coast
	[5] = true, -- False Martyrs' Folly
}

--** Aurbis Primary Wayshrins Realm priorities
local AURBIS_PRIMARY_RULES = {
	[347]  = {group = 347, priorities = {[8] = 1}},		  -- Hollow City
	[980]  = {group = 980, priorities = {[4] = 1}},		  -- Clockwork Crossroads
	[981]  = {group = 980, priorities = {[2] = 2}},		  -- Brass Fortress
	[1027] = {group = 1027, priorities = {[3] = 1}},	  -- Artaeum
	[1282] = {group = 1282, priorities = {[2] = 1, [5] = 2}}, -- Fargrave
	[1283] = {group = 1282, priorities = {}},		  -- The Shambles
	[1413] = {group = 1413, priorities = {[27] = 1}},	  -- Soundless Bight
}
local AURBIS_WAYSHRINE_POSITIONS = { -- Primary Wayshrines
	[347] = {
		[8] = { -- Hollow City --
			x = 0.169658,
			y = 0.376055,
		},
	},
	[1463] = {
		[1] = { -- Scholarium --
			x = 0.145896,
			y = 0.600335,
		},
	},
	[1027] = {
		[3] = { -- Artaeum
			x = 0.715742,
			y = 0.185983,
		},
	},
	[980] = {
		[4] = { -- Clockwork Crossroads --
			x = 0.360563,
			y = 0.856402,
		},
	},
	[981] = {
		[2] = { -- Brass Fortress --
			x = 0.376408,
			y = 0.793024,
		},
	},
	[1282] = {
		[5] = { -- Fargrave --
			x = 0.715544,
			y = 0.804590,
		},
		[2] = { -- Fargrave Outskirts --
			x = 0.715544,
			y = 0.830029,
		},
	},
}
--** Set Custom House Pin Colors to Alliance and DLC zones
local PRIMARY_HOME_ICON_EBONHEART	= "TamrielMapFilters/Art/redhouse.dds"
local PRIMARY_HOME_ICON_DAGGERFALL	= "TamrielMapFilters/Art/bluehouse.dds"
local PRIMARY_HOME_ICON_ALDMERI		= "TamrielMapFilters/Art/yellowhouse.dds"
local PRIMARY_HOME_ICON_DLC		= "TamrielMapFilters/Art/greenhouse.dds"
local PRIMARY_HOME_GLOW_ICON		= "EsoUI/Art/Icons/POI/poi_group_house_glow.dds"
local PRIMARY_HOME_DRAW_LEVEL		= 200
local OWNED_HOUSE_DRAW_LEVEL		= 109
local UNOWNED_HOUSE_DRAW_LEVEL		= 106
local defaults = {
	lastMapTab = SI_MAP_INFO_MODE_FILTERS,
	showTamrielFavoriteHouses = false,
	showZoneFavoriteHouses = false,
	showAurbisFavoriteHouses = false,
	guildHall = {
		houseId = 0,
		owner = "",
		dismissed = false,
	},
	showTamrielOwnedHouses		= false,
	showTamrielUnownedHouses	= false,
	showZoneOwnedHouses		= false,
	showZoneUnownedHouses		= false,
	showPublicDungeons		= false,
	showZonePublicDungeons		= true,
}
local state = {
	favoriteHouseControls = {},
	savedVariables			= nil,
	pinManager			= nil,
	settingsPanel			= nil,
	settingsButton			= nil,
	ownedHousesFilter		= nil,
	unownedHousesFilter		= nil,
	wayshrinesFilterLabel		= nil,
	housesFilterLabel		= nil,
	housesFilterControl		= nil,
	groupMembersFilterControl	= nil,
	wayshrinesFilterText		= nil,
	housesFilterText		= nil,
	primaryHouseFilterHooked	= false,
	installed			= false,
	filterRefreshPending		= false,
	zoneFilters			= nil,
	aurbisRealms			= nil,
	aurbisGeometry			= nil,
	readingRealmMaps		= false,
	overviewKeySignature		= nil,
	overviewKeyNextUpdate		= 0,
	publicDungeonPOIs		= nil,
	publicDungeonControls		= {},
	filterLayouts			= {},
	filterColors			= {},
	uncheckedFilterColor		= nil,
}

--** 
local function IsFullMapShowing()
	return WORLD_MAP_SCENE:IsShowing() and not IsInGamepadPreferredMode()
end

--** Check if a map pin filter is visible
local function IsFilterShown(filterType)
	return filterType ~= nil and ZO_WorldMap_IsPinGroupShown(filterType)
end

--** Check whether the current map is Tamriel
local function IsTamrielWorldMap()
	return GetCurrentMapId() == TAMRIEL_MAP_ID
end

--** Check whether a fast travel destination is primary house.
local function IsPrimaryHomeNode(nodeIndex)
	local houseId = GetFastTravelNodeHouseId(nodeIndex)
	if houseId == nil or houseId == 0 then
		return false
	end
	return IsPrimaryHouse(houseId)
end

--** Define ZONE ID's to their Alliances for Custom House Color Pins 
local PRIMARY_HOME_ICONS_BY_ZONE = {
	[3]	= PRIMARY_HOME_ICON_DAGGERFALL,		-- Glenumbra
	[19]	= PRIMARY_HOME_ICON_DAGGERFALL,		-- Stormhaven
	[20]	= PRIMARY_HOME_ICON_DAGGERFALL,		-- Rivenspire
	[104]	= PRIMARY_HOME_ICON_DAGGERFALL,		-- Alik'r Desert
	[92]	= PRIMARY_HOME_ICON_DAGGERFALL,		-- Bangkorai
	[534]	= PRIMARY_HOME_ICON_DAGGERFALL,		-- Stros M'Kai
	[535]	= PRIMARY_HOME_ICON_DAGGERFALL,		-- Betnikh
	[41]	= PRIMARY_HOME_ICON_EBONHEART,		-- Stonefalls
	[57]	= PRIMARY_HOME_ICON_EBONHEART,		-- Deshaan
	[117]	= PRIMARY_HOME_ICON_EBONHEART,		-- Shadowfen
	[101]	= PRIMARY_HOME_ICON_EBONHEART,		-- Eastmarch
	[103]	= PRIMARY_HOME_ICON_EBONHEART,		-- The Rift
	[280]	= PRIMARY_HOME_ICON_EBONHEART,		-- Bleakrock Isle
	[281]	= PRIMARY_HOME_ICON_EBONHEART,		-- Bal Foyen
	[381]	= PRIMARY_HOME_ICON_ALDMERI,		-- Auridon
	[383]	= PRIMARY_HOME_ICON_ALDMERI,		-- Grahtwood
	[108]	= PRIMARY_HOME_ICON_ALDMERI,		-- Greenshade
	[58]	= PRIMARY_HOME_ICON_ALDMERI,		-- Malabal Tor
	[382]	= PRIMARY_HOME_ICON_ALDMERI,		-- Reaper's March
	[537]	= PRIMARY_HOME_ICON_ALDMERI,		-- Khenarthi's Roost
}

--** Set a house icon color for its alliance or DLC zone
local function GetPrimaryHomeIcon(nodeIndex)
	local houseId = GetFastTravelNodeHouseId(nodeIndex)
	if houseId == nil or houseId == 0 then
		return PRIMARY_HOME_ICON_DLC
	end
	local zoneId = GetHouseFoundInZoneId(houseId)
	-- DLC and undefined zones use the Greenhouse icon
	return PRIMARY_HOME_ICONS_BY_ZONE[zoneId] or PRIMARY_HOME_ICON_DLC
end

--** Check whether a house is marked as a favorite
local function IsFavoriteHouseNode(nodeIndex)
	local houseId = GetFastTravelNodeHouseId(nodeIndex)
	local collectibleId = GetCollectibleIdForHouse(houseId)
	return ZO_FlagHelpers.MaskHasFlag(GetCollectibleUserFlags(collectibleId), COLLECTIBLE_USER_FLAG_FAVORITE)
end

--** Prepare travel pin's: icons, glow, and destination details
local function GetTravelPinData(nodeIndex, icon, glowIcon, linkedCollectibleIsLocked, poiType, isPrimaryHome)
	local isCurrentLocation = ZO_Map_GetFastTravelNode() == nodeIndex
	local useHouseColor = isPrimaryHome
		or (poiType == POI_TYPE_HOUSE and IsFavoriteHouseNode(nodeIndex))
	if useHouseColor then
		icon = GetPrimaryHomeIcon(nodeIndex)
		glowIcon = PRIMARY_HOME_GLOW_ICON
	end
	if isCurrentLocation and not useHouseColor then
		glowIcon = nil
	end
	local tag = ZO_MapPin.CreateTravelNetworkPinTag(nodeIndex, icon, glowIcon, linkedCollectibleIsLocked, poiType)
	local pinType = MAP_PIN_TYPE_FAST_TRAVEL_WAYSHRINE
	if isCurrentLocation then
		pinType = MAP_PIN_TYPE_FAST_TRAVEL_WAYSHRINE_CURRENT_LOC
	end
	return pinType, tag
end

--** Are we viewing the Aurbis map?
local function IsAurbisMap()
	return GetMapType() == MAPTYPE_COSMIC
end

--** Setup Pan and Zoom on the Aurbis Map
local function InstallAurbisZoom()
	local panAndZoom = ZO_WorldMap_GetPanAndZoom()
	local computeMaxZoom = panAndZoom.ComputeMaxZoom
	-- Use TMF's maximum zoom for Aurbis and the game's limit elsewhere.
	function panAndZoom:ComputeMaxZoom()
		if IsFullMapShowing() and IsAurbisMap() then
			return AURBIS_MAX_ZOOM
		end
		return computeMaxZoom(self)
	end

	-- Update the Aurbis zoom limits when the map opens or closes.
	WORLD_MAP_SCENE:RegisterCallback("StateChange", function()
		if IsAurbisMap() then
			panAndZoom:SetMapZoomMinMax(
				panAndZoom:ComputeMinZoom(), panAndZoom:ComputeMaxZoom()
			)
		end
	end)
end

--** Set custom Tamriel map coordinate overlays on the Aurbis map.
local function CacheAurbisDetail()
	if state.aurbisDetail then
		return state.aurbisDetail
	end
	local ax, ay, aw, ah = GetUniversallyNormalizedMapInfo(GetCurrentMapId())
	local tx, ty, tw, th = GetUniversallyNormalizedMapInfo(TAMRIEL_MAP_ID)
	if aw <= 0 or ah <= 0 then
		return
	end
	local detail = {
		x = (tx - ax) / aw,
		y = (ty - ay) / ah,
		scaleX = tw / aw,
		scaleY = th / ah,
		names = {},
	}
	-- Read names once, then restore the current map and its pan/zoom state.
	state.readingRealmMaps = true
	LibGPS3:PushCurrentMap()
	local mapResult = SetMapToMapId(TAMRIEL_MAP_ID)
	if mapResult ~= SET_MAP_RESULT_FAILED then
		for index = 1, GetNumMapBlobs() do
			local name, x, y, nameWidth, scale = GetMapBlobNameInfo(index)
			if name ~= "" then
				table.insert(detail.names, {
					name = zo_strformat(SI_ZONE_NAME, name),
					x = x,
					y = y,
					width = nameWidth,
					scale = scale,
				})
			end
		end
	end
	LibGPS3:PopCurrentMap()
	state.readingRealmMaps = false
	if mapResult == SET_MAP_RESULT_FAILED then
		return
	end
	state.aurbisDetail = detail
	return detail
end

--** Setup custom Tamriel map and zone labels on the Aurbis Map
local function CreateAurbisDetail(detail)
	local layer = WINDOW_MANAGER:CreateControl("TamrielMapFiltersAurbisDetail", ZO_WorldMapContainer, CT_TEXTURE)
	layer:SetTexture("TamrielMapFilters/Art/mapoftamriel.dds")
	layer:SetMouseEnabled(false)
	layer:SetDrawLayer(DL_BACKGROUND)
	layer:SetDrawLevel(3)
	detail.layer = layer
	for index, entry in ipairs(detail.names) do
		local label = WINDOW_MANAGER:CreateControlFromVirtual(
			"TamrielMapFiltersAurbisZoneName" .. index, ZO_WorldMapContainer, "ZO_MapBlobName"
		)
		label:SetMouseEnabled(false)
		label:SetText(entry.name)
		label:SetMaxLineCount(1)
		label:GetNamedChild("Shadow"):SetText(entry.name)
		label:GetNamedChild("Shadow"):SetMaxLineCount(1)
		entry.label = label
	end
end

--** Position and fade in Custom Tamriel's map and labels as you zoom
local function UpdateAurbisDetail()
	if state.readingRealmMaps then
		return
	end
	local shown = IsFullMapShowing() and IsAurbisMap()
	local detail = state.aurbisDetail
	if shown and not detail then
		detail = CacheAurbisDetail()
	end
	if not detail then
		return
	end
	if not detail.layer then
		CreateAurbisDetail(detail)
	end
	detail.layer:SetHidden(not shown)
	for _, entry in ipairs(detail.names) do
		entry.label:SetHidden(not shown)
	end
	if not shown then
		return
	end
	local width, height = ZO_WorldMapContainer:GetDimensions()
	local zoom = ZO_WorldMap_GetPanAndZoom():GetCurrentCurvedZoom()
	local alpha = zo_clamp((zoom - 1.15) / 0.65, 0, 1)
	detail.layer:ClearAnchors()
	detail.layer:SetAnchor(TOPLEFT, ZO_WorldMapContainer, TOPLEFT, detail.x * width, detail.y * height)
	detail.layer:SetDimensions(detail.scaleX * width, detail.scaleY * height)
	detail.layer:SetAlpha(alpha)
	for _, entry in ipairs(detail.names) do
		local label = entry.label
		local x = detail.x + entry.x * detail.scaleX
		local y = detail.y + entry.y * detail.scaleY
		local scale = entry.scale * detail.scaleX * zoom / AURBIS_MAX_ZOOM
		-- Measure at unit scale and convert native pixels to interface units.
		label:SetScale(1)
		local labelWidth = math.max(
			entry.width * detail.scaleX * width / scale,
			label:GetStringWidth(entry.name) / GetUIGlobalScale() + 10
		)
		label:ClearAnchors()
		label:SetAnchor(CENTER, ZO_WorldMapContainer, TOPLEFT, x * width, y * height)
		label:SetScale(scale)
		label:SetWidth(labelWidth)
		label:GetNamedChild("Shadow"):SetWidth(labelWidth)
		label:SetAlpha(alpha)
	end
end

--** Keep the Tamriel overlay updated when the map changes.
local function InstallAurbisDetail()
	CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", UpdateAurbisDetail)
	WORLD_MAP_SCENE:RegisterCallback("StateChange", UpdateAurbisDetail)
	ZO_PostHook(ZO_WorldMap_GetPanAndZoom(), "SetCurrentNormalizedZoomInternal", UpdateAurbisDetail)
	ZO_PostHook(WORLD_MAP_MANAGER, "ResizeAndReanchorMap", UpdateAurbisDetail)
end

--** Define Aurbis Filters and Custom Filters
local AURBIS_NATIVE_FILTERS = {
	{filter = MAP_FILTER_WAYSHRINES, choice		= "wayshrines"},
	{filter = MAP_FILTER_DUNGEONS, choice		= "dungeons"},
	{filter = MAP_FILTER_ARENAS, choice		= "arenas"},
	{filter = MAP_FILTER_TRIALS, choice		= "trials"},
	{filter = MAP_FILTER_HOUSES, setting		= "primaryHouse"},
	{filter = MAP_FILTER_GROUP_MEMBERS, setting	= "groupMembers"},
}

--** Get the saved Aurbis filters, creating defaults when needed.
local function GetAurbisFilterSettings()
	if not state.savedVariables.aurbisFilters then
		state.savedVariables.aurbisFilters = {
			selected = "wayshrines",
			primaryHouse = true,
			groupMembers = true,
		}
	end
	return state.savedVariables.aurbisFilters
end

--** Check whether Aurbis is zoomed in enough for multiple filters.
local function IsAurbisMultiSelect()
	local panAndZoom = ZO_WorldMap_GetPanAndZoom()
	-- Follow the zoom destination instead of waiting for the animation to finish.
	local zoom = panAndZoom.targetNormalizedZoom or panAndZoom:GetCurrentNormalizedZoom()
	return IsAurbisMap() and zoom > 0
end

--** Get the saved filter choices for zoomed-in Aurbis map
local function GetAurbisZoomChoices()
	local settings = GetAurbisFilterSettings()
	if not settings.zoomChoices then
		settings.zoomChoices = {}
		if settings.selected then
			settings.zoomChoices[settings.selected] = true
		end
	end
	return settings.zoomChoices
end

--** Check whether an Aurbis map filter is selected at the current zoom.
local function IsAurbisChoiceShown(choice)
	if IsAurbisMultiSelect() then
		return GetAurbisZoomChoices()[choice] == true
	end
	return GetAurbisFilterSettings().selected == choice
end

--** Get an Aurbis filter's saved on or off setting.
local function GetAurbisFilterValue(filter)
	local settings = GetAurbisFilterSettings()
	for _, definition in ipairs(AURBIS_NATIVE_FILTERS) do
		if definition.filter == filter then
			if definition.choice then
				return IsAurbisChoiceShown(definition.choice)
			end
			return settings[definition.setting]
		end
	end
end

--** Get the saved Tamriel map filters, creating defaults when needed
local function GetTamrielFilterSettings()
	if not state.savedVariables.tamrielFilters then
		state.savedVariables.tamrielFilters = {
			wayshrines	= true,
			dungeons	= false,
			arenas		= false,
			trials		= false,
			primaryHouse	= true,
			groupMembers	= true,
		}
	end
	return state.savedVariables.tamrielFilters
end

--** Apply NTY house-filter changes to TMF's settings and checkboxes
--[[ NOTE:  I'm the current "No Thank You" Addon Dev. So, This Addon gives support to NTY ]]--
local function SyncNoThankYouMapSettings()
	local vars = state.ntyMapSettings
	if not vars then
		return
	end
	state.syncingNTY = true
	local previous = state.ntyLastMapSettings
	local tamriel = GetTamrielFilterSettings()
	for _, key in ipairs({"ownedHouses", "unownedHouses"}) do
		local mode = vars[key]
		if mode ~= previous[key] then
			-- NTY hides houses on both maps. Its default leaves TMF's saved choices alone.
			if previous[key] ~= nil or mode == 2 then
				local shown = mode ~= 2
				local suffix = key == "ownedHouses" and "OwnedHouses" or "UnownedHouses"
				state.savedVariables["showTamriel" .. suffix] = shown
				state.savedVariables["showZone" .. suffix] = shown
				if key == "ownedHouses" then
					state.savedVariables.showTamrielFavoriteHouses = shown
					state.savedVariables.showZoneFavoriteHouses = shown
					tamriel.primaryHouse = shown
					WORLD_MAP_FILTERS.pvePanel:SetPinFilter(MAP_FILTER_HOUSES, shown)
				end
			end
			previous[key] = mode
		end
	end
	state.syncingNTY = false
	for panel, control in pairs(state.favoriteHouseControls) do
		local setting = "showZoneFavoriteHouses"
		if panel == WORLD_MAP_FILTERS.globalPanel then
			setting = IsAurbisMap() and "showAurbisFavoriteHouses" or "showTamrielFavoriteHouses"
		end
		ZO_CheckButton_SetCheckState(control, state.savedVariables[setting])
	end
	local controls = {
		{state.ownedHousesFilter, "showTamrielOwnedHouses"},
		{state.unownedHousesFilter, "showTamrielUnownedHouses"},
	}
	if state.zoneFilters then
		table.insert(controls, {state.zoneFilters[1], "showZoneOwnedHouses"})
		table.insert(controls, {state.zoneFilters[2], "showZoneUnownedHouses"})
	end
	for _, entry in ipairs(controls) do
		if entry[1] then
			ZO_CheckButton_SetCheckState(entry[1], state.savedVariables[entry[2]])
		end
	end
	for _, control in ipairs(WORLD_MAP_FILTERS.globalPanel.pinFilterCheckBoxes) do
		for _, definition in ipairs(AURBIS_NATIVE_FILTERS) do
			if IsTamrielWorldMap() and control.mapPinGroup == definition.filter then
				ZO_CheckButton_SetCheckState(control, tamriel[definition.choice or definition.setting])
			end
		end
	end
end

--** Keep NTY from hiding houses that TMF is set to show.
local function SetNoThankYouMapFilter(key)
	local vars = state.ntyMapSettings
	if not vars then
		return
	end
	if key == "favoriteHouses" then
		key = "ownedHouses"
	end
	local suffix = key == "ownedHouses" and "OwnedHouses" or "UnownedHouses"
	local tamrielShown = state.savedVariables["showTamriel" .. suffix]
	local zoneShown = state.savedVariables["showZone" .. suffix]
	if key == "ownedHouses" then
		tamrielShown = tamrielShown or GetTamrielFilterSettings().primaryHouse or state.savedVariables.showTamrielFavoriteHouses
		zoneShown = zoneShown or WORLD_MAP_FILTERS.pvePanel:GetPinFilter(MAP_FILTER_HOUSES) or state.savedVariables.showZoneFavoriteHouses
	end
	-- Allow NTY's pins while either map uses them; TMF keeps each map's own filters.
	vars[key] = (tamrielShown or zoneShown) and 0 or 2
	state.ntyLastMapSettings[key] = vars[key]
end

--** Get the filter setting for the Tamriel or Aurbis overview.
local function GetOverviewFilterValue(filter)
	if IsAurbisMap() then
		return GetAurbisFilterValue(filter)
	elseif IsTamrielWorldMap() then
		local settings = GetTamrielFilterSettings()
		for _, definition in ipairs(AURBIS_NATIVE_FILTERS) do
			if definition.filter == filter then
				return settings[definition.choice or definition.setting]
			end
		end
	end
end

--** Check whether the current map uses the zone house filters.
local function IsZoneHouseMap()
	return not IsTamrielWorldMap()
		and not IsAurbisMap()
		and GetMapFilterType() == MAP_FILTER_TYPE_STANDARD
end

--** Choose the favorite-house setting for the current map.
local function FavoriteHouseSetting()
	if IsAurbisMap() then
		return "showAurbisFavoriteHouses"
	elseif IsTamrielWorldMap() then
		return "showTamrielFavoriteHouses"
	end
	return "showZoneFavoriteHouses"
end

--** Decide whether a house should be shown under current filters
local function ShouldShowHouse(nodeIndex)
	if IsPrimaryHomeNode(nodeIndex) then
		return IsFilterShown(MAP_FILTER_HOUSES)
	elseif IsFavoriteHouseNode(nodeIndex) then
		return state.savedVariables[FavoriteHouseSetting()]
	elseif IsAurbisMap() then
		return false
	end
	local houseId = GetFastTravelNodeHouseId(nodeIndex)
	local collectibleId = GetCollectibleIdForHouse(houseId)
	local isOwned = IsCollectibleUnlocked(collectibleId)
	if IsZoneHouseMap() then
		if isOwned then
			return state.savedVariables.showZoneOwnedHouses
		end
		return state.savedVariables.showZoneUnownedHouses
	end
	if isOwned then
		return state.savedVariables.showTamrielOwnedHouses
	end
	return state.savedVariables.showTamrielUnownedHouses
end

--** Check whether a House pin belongs on a map and should it be shown
local function ShouldAddHousePin(nodeIndex, isLocatedInCurrentMap)
	if IsTamrielWorldMap() then
		return ShouldShowHouse(nodeIndex)
	end
	if IsZoneHouseMap() or IsAurbisMap() then
		return isLocatedInCurrentMap and ShouldShowHouse(nodeIndex)
	end
	return isLocatedInCurrentMap
		and IsPrimaryHomeNode(nodeIndex)
		and IsFilterShown(MAP_FILTER_HOUSES)
end

--** Remove an existing travel pin before replacing it
local function RemoveExistingPrimaryHomePin(nodeIndex)
	local existingPin = state.pinManager:GetWayshrinePin(nodeIndex)
	if existingPin == nil then
		return
	end
	local pinType, pinTag = existingPin:GetPinTypeAndTag()
	state.pinManager:RemovePins("fastTravelWayshrine", pinType, pinTag)
end

--** Set which house pins and labels appear in front of others.
local function SetHousePinDrawLevel(mapPin, drawLevel)
	if mapPin == nil then
		return
	end
	mapPin:GetControl():SetDrawLevel(drawLevel)
	mapPin.backgroundControl:SetDrawLevel(drawLevel)
	mapPin.highlightControl:SetDrawLevel(drawLevel - 1)
	--mapPin.labelControl:SetDrawLevel(drawLevel + 1)
end

--** Find and remember the Realm map centers on Aurbis.
local function GetAurbisRealms()
	if state.aurbisRealms then
		return state.aurbisRealms
	end
	local realms = {}
	for row = 1, 19 do
		for column = 1, 19 do
			local hit = {
				GetMapMouseoverInfo(column / 20, row / 20)
			}
			local mapId = hit[7]
			if mapId and mapId > 0 and mapId ~= TAMRIEL_MAP_ID and not realms[mapId] and hit[3] and hit[4] and hit[3] > 0 and hit[4] > 0 then
				local zoneIndex = GetZoneIndexByMapId(mapId)
				if zoneIndex and zoneIndex > 0 then
					realms[mapId] = {
						zoneId = GetZoneId(zoneIndex),
						x = hit[5] + hit[3] / 2,
						y = hit[6] + hit[4] / 2,
					}
				end
			end
		end
	end
	if next(realms) then
		state.aurbisRealms = realms
	end
	return realms
end

--** Check how closely a Zone map matches it's Realm map
local function GetRealmMatchStrength(zoneId, realmZoneId)
	local realmStory = GetZoneStoryZoneIdForZoneId(realmZoneId)
	local visited = {}
	local strength = 0
	while zoneId and zoneId > 0 and not visited[zoneId] do
		if zoneId == realmZoneId then
			return 2
		end
		local story = GetZoneStoryZoneIdForZoneId(zoneId)
		if story and story > 0 and realmStory and realmStory > 0 and story == realmStory then
			strength = 1
		end
		visited[zoneId] = true
		zoneId = GetParentZoneId(zoneId)
	end
	return strength
end

--** Find the best matching Realm and its Aurbis map position
local function GetRealmPositionForZone(zoneId)
	local bestRealm
	local bestMapId
	local bestStrength = 0
	for mapId, realm in pairs(GetAurbisRealms()) do
		local strength = GetRealmMatchStrength(zoneId, realm.zoneId)
		if strength > bestStrength or (strength > 0 and strength == bestStrength and (not bestMapId or mapId < bestMapId)) then
			bestRealm = realm
			bestMapId = mapId
			bestStrength = strength
		end
	end
	if bestRealm then
		return bestRealm.x, bestRealm.y, bestRealm
	end
end

--** Find a travel pin's position on the Aurbis map.
local function GetAurbisNodePosition(nodeIndex, info)
	local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
	if info[7] == POI_TYPE_WAYSHRINE and GetZoneId(zoneIndex) == 1463 and poiIndex == 1 then
		local position = AURBIS_WAYSHRINE_POSITIONS[1463][1]
		return position.x, position.y
	end
	local position = state.aurbisGeometry and state.aurbisGeometry.nodes[nodeIndex]
	if position then
		return position.x, position.y
	end
	local arenaPOI = {GetFastTravelNodePOIIndicies(nodeIndex)}
	-- Separate Dragonstar Arena from Vateshran Hollows on the Aurbis map.
	if arenaPOI[1] and arenaPOI[1] > 0 and GetZoneId(arenaPOI[1]) == 888 and arenaPOI[2] == 11 then
		return 0.418, 0.438
	end
	if info[7] == POI_TYPE_WAYSHRINE then
		local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
		local positions = AURBIS_WAYSHRINE_POSITIONS[GetZoneId(zoneIndex)]
		local position = positions and positions[poiIndex]
		if position then
			-- Overview fallback when the zone map has no location for this node.
			return position.x, position.y
		end
	end
	if info[8] and ZO_WorldMap_IsNormalizedPointInsideMapBounds(info[3], info[4]) then
		return info[3], info[4]
	end
	local houseId = GetFastTravelNodeHouseId(nodeIndex)
	local zoneId
	if houseId and houseId > 0 then
		zoneId = GetHouseFoundInZoneId(houseId)
	else
		local zoneIndex = GetFastTravelNodePOIIndicies(nodeIndex)
		if zoneIndex and zoneIndex > 0 then
			zoneId = GetZoneId(zoneIndex)
		end
	end
	if not zoneId or zoneId <= 0 then
		return
	end
	return GetRealmPositionForZone(zoneId)
end

--** Remove zone House pins before adding TMF's custom House pins.
local function RemoveZoneHousePOIs()
	if not IsZoneHouseMap() then
		return
	end
	local zoneIndex = GetCurrentMapZoneIndex()
	for poiIndex = 1, GetNumPOIs(zoneIndex) do
		if GetPOIType(zoneIndex, poiIndex) == POI_TYPE_HOUSE then
			state.pinManager:RemovePins("poi", zoneIndex, poiIndex)
		end
	end
end

--** Build the list of Public Dungeon locations.
local function GetPublicDungeonPOIs()
	if state.publicDungeonPOIs then
		return state.publicDungeonPOIs
	end
	local entries = {}
	for zoneIndex = 1, GetNumZones() do
		for poiIndex = 1, GetNumPOIs(zoneIndex) do
			if GetPOIType(zoneIndex, poiIndex) == POI_TYPE_PUBLIC_DUNGEON then
				table.insert(entries, {
					zoneIndex = zoneIndex,
					poiIndex = poiIndex,
				})
			end
		end
	end
	state.publicDungeonPOIs = entries
	return entries
end

--** Fit and Scale each real Zone map coordinates into It's Custom Realm map circles on the Aurbis map.
local AURBIS_REALM_CENTERS = {
	[267] = { -- Eyevea
		x = 0.136975,
		y = 0.558425,
		size = 0.121,
		mapScale = 0.892859,
		mapX = 0.026340,
		mapY = 0.084915,
	},
	[347] = { -- Coldharbour
		x = 0.1664,
		y = 0.3589,
		size = 0.121,
		mapScale = 0.876748,
		mapX = 0.065736,
		mapY = 0.039078,
	},
	[980] = { -- Clockwork City
		x = 0.36825,
		y = 0.826325,
		size = 0.121,
		mapScale = 0.903141,
		mapX = 0.047943,
		mapY = 0.014455,
	},
	[1027] = { -- Artaeum
		x = 0.69495,
		y = 0.20985,
		size = 0.121,
		mapScale = 0.941157,
		mapX = 0.026625,
		mapY = 0.013376,
	},
	[1282] = { -- Fargrave
		x = 0.722275,
		y = 0.79055,
		size = 0.121,
		mapScale = 0.857806,
		mapX = 0.072068,
		mapY = 0.072223,
	},
	[1286] = { -- Deadlands
		x = 0.83665,
		y = 0.651225,
		size = 0.121,
		mapScale = 0.850246,
		mapX = 0.072915,
		mapY = 0.059256,
	},
	[1413] = { -- Apocrypha
		x = 0.30125,
		y = 0.2054,
		size = 0.121,
		mapScale = 0.836052,
		mapX = 0.068136,
		mapY = 0.068115,
	},
}

--** Custom Realm Maps for The Aurbis
local AURBIS_REALM_TEXTURES = {
	[267] = "eyeveamaap.dds",
	[347] = "coldharbourmap.dds",
	[980] = "clockworkcitymap.dds",
	[1027] = "artaeummap.dds",
	[1282] = "fargravemap.dds",
	[1286] = "deadlandsmap.dds",
	[1413] = "apocryphamap.dds",
}

--** Position and fade in/out the Realm maps when Zooming in and out on the Aurbis map
local function UpdateAurbisRealmDetail()
	if state.readingRealmMaps then
		return
	end
	local shown = IsFullMapShowing() and IsAurbisMap()
	if not state.aurbisRealmDetail then
		if not shown then
			return
		end
		state.aurbisRealmDetail = {}
		for zoneId, texture in pairs(AURBIS_REALM_TEXTURES) do
			local control = WINDOW_MANAGER:CreateControl(
				"TamrielMapFiltersRealmDetail" .. zoneId, ZO_WorldMapContainer, CT_TEXTURE
			)
			control:SetTexture("TamrielMapFilters/Art/" .. texture)
			control:SetMouseEnabled(false)
			control:SetDrawLayer(DL_BACKGROUND)
			control:SetDrawLevel(3)
			state.aurbisRealmDetail[zoneId] = control
		end
	end
	for _, control in pairs(state.aurbisRealmDetail) do
		control:SetHidden(not shown)
	end
	if not shown then
		return
	end
	local width, height = ZO_WorldMapContainer:GetDimensions()
	local zoom = ZO_WorldMap_GetPanAndZoom():GetCurrentCurvedZoom()
	local alpha = zo_clamp((zoom - 1.15) / 0.65, 0, 1)
	for zoneId, control in pairs(state.aurbisRealmDetail) do
		local center = AURBIS_REALM_CENTERS[zoneId]
		control:ClearAnchors()
		control:SetAnchor(CENTER, ZO_WorldMapContainer, TOPLEFT, center.x * width, center.y * height)
		-- Fit the custom realm maps inside the Aurbis realm rings.
		control:SetDimensions(width * center.size, height * center.size)
		control:SetAlpha(alpha)
	end
end

--** Keep the Realm maps updated when the map changes.
local function InstallAurbisRealmDetail()
	CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", UpdateAurbisRealmDetail)
	WORLD_MAP_SCENE:RegisterCallback("StateChange", UpdateAurbisRealmDetail)
	ZO_PostHook(ZO_WorldMap_GetPanAndZoom(), "SetCurrentNormalizedZoomInternal", UpdateAurbisRealmDetail)
	ZO_PostHook(WORLD_MAP_MANAGER, "ResizeAndReanchorMap", UpdateAurbisRealmDetail)
end

--** Find which outer Realm a Zone belongs to.
local function GetOuterRealmZone(zoneId)
	local aliases = {
		[981]  = 980,  -- Brass Fortress
		[1283] = 1282, -- The Shambles belongs to Fargrave, not Deadlands.
		[1463] = 267,  -- Scholarium beneath Eyevea
	}
	local visited = {}
	while zoneId and zoneId > 0 and not visited[zoneId] do
		if AURBIS_REALM_CENTERS[zoneId] then
			return zoneId
		end
		if aliases[zoneId] then
			return aliases[zoneId]
		end
		visited[zoneId] = true
		zoneId = GetParentZoneId(zoneId)
	end
end

--** Convert a Zone location to its position inside a Realm circle
local function ProjectRealmPosition(center, x, y)
	if not ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
		return
	end
	-- Account for the zone map's placement inside it's Custom Realm map circle 
	local offsetX = (center.mapX + x * center.mapScale - 0.5) * center.size
	local offsetY = (center.mapY + y * center.mapScale - 0.5) * center.size
	return {x = center.x + offsetX, y = center.y + offsetY}
end

--** Remember Realm map pin positions using It's matching Zone
local function CacheAurbisGeometry()
	if not IsAurbisMap() or state.aurbisGeometry or state.readingRealmMaps then
		return
	end
	local realms = GetAurbisRealms()
	if not next(realms) then
		return
	end
	local publicDungeons = GetPublicDungeonPOIs()
	local geometry = {nodes = {}, pois = {}}
	state.readingRealmMaps = true
	LibGPS3:PushCurrentMap()
	-- No callbacks or deferred work while a zone map is temporarily selected.
	for mapId, realm in pairs(realms) do
		-- Fargrave overview uses The Shambles zone ID.
		local realmZoneId = GetOuterRealmZone(realm.zoneId)
		local center = AURBIS_REALM_CENTERS[realmZoneId]
		if center then
			SetMapToMapId(mapId)
			if GetCurrentMapId() == mapId then
				for nodeIndex = 1, GetNumFastTravelNodes() do
					local info = {GetFastTravelNodeInfo(nodeIndex)}
					local zoneIndex = GetFastTravelNodePOIIndicies(nodeIndex)
					local zoneId = GetZoneId(zoneIndex)
					local houseId = GetFastTravelNodeHouseId(nodeIndex)
					if houseId and houseId > 0 then
						zoneId = GetHouseFoundInZoneId(houseId)
					end
					local destination = string.lower(zo_strformat("<<1>>", info[2]))
					local isNightMarket = destination == "night market"
						or destination == "the night market"
						or destination == "event zone: night market"
					if realmZoneId == 1282 and isNightMarket then
						-- Place the event entrance left and slightly below the Fargrave house for better placement
						geometry.nodes[nodeIndex] = ProjectRealmPosition(center, 0.33, 0.33)
					elseif info[8] and GetOuterRealmZone(zoneId) == realmZoneId then
						local position = ProjectRealmPosition(center, info[3], info[4])
						if position then
							geometry.nodes[nodeIndex] = position
						end
					end
				end
				for _, entry in ipairs(publicDungeons) do
					local info = {GetPOIMapInfo(entry.zoneIndex, entry.poiIndex)}
					-- isShown can be false solely because of the users hid Objectives.
					-- Require this POI's actual Realm instead of that display flag.
					local zoneId = GetZoneId(entry.zoneIndex)
					if GetOuterRealmZone(zoneId) == realmZoneId then
						local position = ProjectRealmPosition(center, info[1], info[2])
						if position then
							local zone = geometry.pois[entry.zoneIndex] or {}
							zone[entry.poiIndex] = position
							geometry.pois[entry.zoneIndex] = zone
						end
					end
				end
			end
		end
	end
	-- Restore the map's zoom and pan
	LibGPS3:PopCurrentMap()
	state.readingRealmMaps = false
	state.aurbisGeometry = geometry
end

--** Set the default zone public-dungeon filter when it is missing.
local function InitializePublicDungeonSettings()
	if state.savedVariables.showZonePublicDungeons == nil then
		state.savedVariables.showZonePublicDungeons = defaults.showZonePublicDungeons
	end
end

--** Check whether Public Dungeons should be shown on current map.
local function IsPublicDungeonFilterShown()
	if IsAurbisMap() then
		return IsAurbisChoiceShown("publicDungeons")
	end
	InitializePublicDungeonSettings()
	if IsZoneHouseMap() then
		return state.savedVariables.showZonePublicDungeons
	end
	return state.savedVariables.showPublicDungeons
end

--** Find an available wayshrine closest to a Public Dungeon's entrance.
local function FindPublicDungeonWayshrine(zoneIndex, poiIndex)
	local zoneId = GetZoneId(zoneIndex)
	local preferredPOI
	if zoneId == 1502 and poiIndex == 13 then
		preferredPOI = 44 -- Deetra Grotto: Sunport Docks.
	elseif zoneId == 117 and poiIndex == 40 then
		preferredPOI = 21 -- Sanguine's Demesne: Stormhold avoids the terrain detour.
	end
	if preferredPOI then
		for nodeIndex = 1, GetNumFastTravelNodes() do
			local nodeZone, nodePOI = GetFastTravelNodePOIIndicies(nodeIndex)
			if nodeZone == zoneIndex and nodePOI == preferredPOI then
				local known, _, _, _, _, _, poiType, _, locked = GetFastTravelNodeInfo(nodeIndex)
				if known and not locked and poiType == POI_TYPE_WAYSHRINE and not GetFastTravelNodeOutboundOnlyInfo(nodeIndex) then
					return nodeIndex
				end
				break
			end
		end
	end
	local mapId = GetMapIdByZoneId(GetZoneId(zoneIndex))
	if not mapId or mapId == 0 then
		return nil
	end
	local nearest
	local previousReading = state.readingRealmMaps
	state.readingRealmMaps = true
	LibGPS3:PushCurrentMap()
	SetMapToMapId(mapId)
	if GetCurrentMapId() == mapId then
		local x, y = GetPOIMapInfo(zoneIndex, poiIndex)
		if not (x == 0 and y == 0)
			and ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
			local distance
			for nodeIndex = 1, GetNumFastTravelNodes() do
				local known, _, nodeX, nodeY, _, _, poiType, shown, locked = GetFastTravelNodeInfo(nodeIndex)
				local nodeZone = GetFastTravelNodePOIIndicies(nodeIndex)
				if known and shown and not locked and nodeZone == zoneIndex and poiType == POI_TYPE_WAYSHRINE and not GetFastTravelNodeOutboundOnlyInfo(nodeIndex) and not (nodeX == 0 and nodeY == 0) and ZO_WorldMap_IsNormalizedPointInsideMapBounds(nodeX, nodeY) then
					local candidateDistance = (nodeX - x) ^ 2 + (nodeY - y) ^ 2
					if not distance or candidateDistance < distance then
						nearest = nodeIndex
						distance = candidateDistance
					end
				end
			end
		end
	end
	LibGPS3:PopCurrentMap()
	state.readingRealmMaps = previousReading
	return nearest
end

local PUBLIC_DUNGEON_TRAVEL_DIALOG = "TAMRIEL_MAP_FILTERS_DUNGEON_TRAVEL"
local PUBLIC_DUNGEON_RECALL_DIALOG = "TAMRIEL_MAP_FILTERS_DUNGEON_RECALL"

local DUNGEON_DESTINATION_UPDATE = ADDON_NAME .. "DungeonDestinationDistance"

--** Stop checking the distance to Public Dungeon destinations
local function StopDungeonDestinationTracking()
	EVENT_MANAGER:UnregisterForUpdate(DUNGEON_DESTINATION_UPDATE)
	state.trackedDungeonDestination = nil
end

--** Clear Public Dungeon waypoints when you're within 60 meters.
local function CheckDungeonDestinationDistance()
	local target = state.trackedDungeonDestination
	if not target or state.readingRealmMaps or LibGPS3:IsMeasuring() then
		return
	end
	if GetUnitZoneIndex("player") ~= target.zoneIndex then
		return
	end
	local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
	if not shown or symbolic
		or (px == 0 and py == 0) then
		return
	end
	local measurement = LibGPS3:GetCurrentMapMeasurement()
	if not measurement or not measurement:IsValid() then
		return
	end
	local wx, wy = GetMapPlayerWaypoint()
	if wx == 0 and wy == 0 then
		StopDungeonDestinationTracking()
		return
	end
	local waypointX, waypointY = measurement:ToGlobal(wx, wy)
	local playerX, playerY = measurement:ToGlobal(px, py)
	local difference = LibGPS3:GetGlobalDistanceInMeters(
		waypointX, waypointY, target.x, target.y
	)
	-- Allow coordinate rounding
	if difference > 2 then
		StopDungeonDestinationTracking()
		return
	end
	local distance = LibGPS3:GetGlobalDistanceInMeters(
		playerX, playerY, target.x, target.y
	)
	if distance <= 60 then
		StopDungeonDestinationTracking()
		RemovePlayerWaypoint()
	end
end

--** Remember the Public Dungeon's destination waypoint and start checking the distance.
local function TrackDungeonDestination(zoneIndex, x, y)
	StopDungeonDestinationTracking()
	local measurement = LibGPS3:GetCurrentMapMeasurement()
	if not measurement or not measurement:IsValid() then
		return
	end
	local globalX, globalY = measurement:ToGlobal(x, y)
	state.trackedDungeonDestination = {
		zoneIndex = zoneIndex,
		x = globalX,
		y = globalY,
	}
	EVENT_MANAGER:RegisterForUpdate(DUNGEON_DESTINATION_UPDATE, 500,
		CheckDungeonDestinationDistance)
end

--** Place and track a waypoint at the selected Public Dungeon.
local function PlacePublicDungeonDestination(data)
	local pending = data.tmfDungeonDestination
	if not pending then
		return
	end
	local mapId = GetMapIdByZoneId(GetZoneId(pending.zoneIndex))
	if not mapId or mapId == 0 then
		return
	end
	local previousReading = state.readingRealmMaps
	state.readingRealmMaps = true
	LibGPS3:PushCurrentMap()
	SetMapToMapId(mapId)
	if GetCurrentMapId() == mapId then
		local x, y = GetPOIMapInfo(pending.zoneIndex, pending.poiIndex)
		if not (x == 0 and y == 0)
			and ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
			PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT, MAP_TYPE_LOCATION_CENTERED, x, y)
			TrackDungeonDestination(pending.zoneIndex, x, y)
		end
	end
	LibGPS3:PopCurrentMap()
	state.readingRealmMaps = previousReading
end

--** Set up travel dialogs that place the Public Dungeon's waypoint before traveling
local function InstallPublicDungeonDestination()
	local travel = ZO_DeepTableCopy(ESO_Dialogs["FAST_TRAVEL_CONFIRM"])
	local finishTravel = travel.finishedCallback
	-- Place the Public Dungeon waypoint when wayshrine travel is confirmed.
	travel.finishedCallback = function(dialog)
		if dialog.data.confirmedFastTravel then
			PlacePublicDungeonDestination(dialog.data)
		end
		finishTravel(dialog)
	end
	ZO_Dialogs_RegisterCustomDialog(PUBLIC_DUNGEON_TRAVEL_DIALOG, travel)
	local recall = ZO_DeepTableCopy(ESO_Dialogs["RECALL_CONFIRM"])
	local confirmRecall = recall.buttons[1].callback
	-- Place the Public Dungeon waypoint before confirming recall travel.
	recall.buttons[1].callback = function(dialog)
		PlacePublicDungeonDestination(dialog.data)
		confirmRecall(dialog)
	end
	ZO_Dialogs_RegisterCustomDialog(PUBLIC_DUNGEON_RECALL_DIALOG, recall)

end

--** Open Fast travel confirmation dialog for a Public Dungeon's closest wayshrine.
local function OpenPublicDungeonTravel(pin)
	local nodeIndex = FindPublicDungeonWayshrine(pin:GetPOIZoneIndex(), pin:GetPOIIndex())
	if not nodeIndex then
		ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK,
			"No available discovered wayshrine was found in this Public Dungeon's zone.")
		return
	end
	local known, name, _, _, _, _, poiType, _, locked = GetFastTravelNodeInfo(nodeIndex)
	if not known or locked or poiType ~= POI_TYPE_WAYSHRINE or GetFastTravelNodeOutboundOnlyInfo(nodeIndex) then
		ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK,
			"That wayshrine is no longer available.")
		return
	end
	if IsUnitDead("player") or IsInCampaign() or not CanLeaveCurrentLocationViaTeleport() then
		ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK,
			"You cannot travel to a wayshrine from your current location or state.")
		return
	end
	local dialogName = PUBLIC_DUNGEON_TRAVEL_DIALOG
	if not ZO_Map_GetFastTravelNode() then
		local _, premiumTimeLeft = GetRecallCooldown()
		if premiumTimeLeft > 0 then
			ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK,
				zo_strformat(SI_FAST_TRAVEL_RECALL_COOLDOWN, name,
					ZO_FormatTimeMilliseconds(premiumTimeLeft,
						TIME_FORMAT_STYLE_DESCRIPTIVE, TIME_FORMAT_PRECISION_SECONDS)))
			return
		end
		dialogName = PUBLIC_DUNGEON_RECALL_DIALOG
	end
	ZO_Dialogs_ReleaseDialog("FAST_TRAVEL_CONFIRM")
	ZO_Dialogs_ReleaseDialog("RECALL_CONFIRM")
	ZO_Dialogs_ReleaseDialog("TRAVEL_TO_HOUSE_CONFIRM")
	ZO_Dialogs_ReleaseDialog(PUBLIC_DUNGEON_TRAVEL_DIALOG)
	ZO_Dialogs_ReleaseDialog(PUBLIC_DUNGEON_RECALL_DIALOG)
	ZO_Dialogs_ShowPlatformDialog(dialogName, {
		nodeIndex = nodeIndex,
		tmfDungeonDestination = {
			zoneIndex = pin:GetPOIZoneIndex(),
			poiIndex = pin:GetPOIIndex(),
		},
	}, {mainTextParams = {name}})
end

--** Add the nearby-wayshrine travel actions to Public dungeon pins.
local function InstallPublicDungeonTravel()
	InstallPublicDungeonDestination()
	local handlers = ZO_MapPin.PIN_CLICK_HANDLERS[MOUSE_BUTTON_INDEX_LEFT]
	for pinType in pairs(ZO_MapPin.POI_PIN_TYPES) do
		-- Copy the list: several native pin types share their handler tables.
		local entries = {}
		for _, handler in ipairs(handlers[pinType] or {}) do
			table.insert(entries, handler)
		end
		table.insert(entries, {
			name = "Travel to nearest discovered wayshrine",
			-- Supply the public dungeon travel action's gamepad label.
			gamepadName = function()
				return "Travel to nearest discovered wayshrine"
			end,
			-- Show this travel action only for Public dungeon pins.
			show = function(pin)
				return pin:IsPOI()
					and GetPOIType(pin:GetPOIZoneIndex(), pin:GetPOIIndex()) == POI_TYPE_PUBLIC_DUNGEON
			end,
			callback = OpenPublicDungeonTravel,
		})
		handlers[pinType] = entries
	end
end

--** Rebuild Public Dungeon pins for the current map and filters.
local function RefreshPublicDungeonPins()
	if state.readingRealmMaps then
		return
	end
	CacheAurbisGeometry()
	if not IsTamrielWorldMap() and not IsAurbisMap() and not IsZoneHouseMap() then
		return
	end
	for nodeIndex = 1, GetNumFastTravelNodes() do
		local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
		if zoneIndex and zoneIndex > 0 and GetZoneId(zoneIndex) == 1502 and poiIndex == 83 then
			local pin = state.pinManager:GetWayshrinePin(nodeIndex)
			if pin then
				local pinType, pinTag = pin:GetPinTypeAndTag()
				state.pinManager:RemovePins("fastTravelWayshrine", pinType, pinTag)
			end
		end
	end
	local realmSlots = {}
	for _, entry in ipairs(GetPublicDungeonPOIs()) do
		local zoneIndex = entry.zoneIndex
		local poiIndex = entry.poiIndex
		state.pinManager:RemovePins("poi", zoneIndex, poiIndex)
		local hiddenFortress = GetZoneId(zoneIndex) == 1502 and poiIndex == 83
		if IsPublicDungeonFilterShown() and not hiddenFortress then
			local info = {
				GetPOIMapInfo(zoneIndex, poiIndex)
			}
			local x = info[1]
			local y = info[2]
			local eligible = info[5]
			local realmPOIs = state.aurbisGeometry and state.aurbisGeometry.pois[zoneIndex]
			local position = realmPOIs and realmPOIs[poiIndex]
			if IsAurbisMap() and position then
				x = position.x
				y = position.y
				eligible = true
			elseif IsAurbisMap() and not eligible then
				local realm
				local realmX, realmY
				realmX, realmY, realm = GetRealmPositionForZone(GetZoneId(zoneIndex))
				if realm then
					x = realmX
					y = realmY
				end
				eligible = realm ~= nil
				if not realm and ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
					local hit = {
						GetMapMouseoverInfo(x, y)
					}
					eligible = hit[7] == TAMRIEL_MAP_ID
				end
				if realm then
					local slot = (realmSlots[realm] or 0) + 1
					realmSlots[realm] = slot
					x = x + (slot - 1) * 0.025
					y = y - 0.055
				end
			elseif IsTamrielWorldMap() then
				-- Native POI coordinates are relative to the displayed map.
				eligible = true
			end
			if eligible and (info[7] or info[8]) and ZO_MapPin.POI_PIN_TYPES[info[3]] and ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
				local tag = ZO_MapPin.CreatePOIPinTag(zoneIndex, poiIndex, info[4], info[6])
				state.pinManager:CreatePin(info[3], tag, x, y)
			end
		end
	end
end

--** Add visible house pins with their Custom colors and Drawing order.
local function AddCustomHousePins()
	if state.readingRealmMaps then
		return
	end
	CacheAurbisGeometry()
	RemoveZoneHousePOIs()
	local primaryHomePin
	for nodeIndex = 1, GetNumFastTravelNodes() do
		local nodeInfo = {
			GetFastTravelNodeInfo(nodeIndex)
		}
		local known = nodeInfo[1]
		local normalizedX = nodeInfo[3]
		local normalizedY = nodeInfo[4]
		local icon = nodeInfo[5]
		local glowIcon = nodeInfo[6]
		local poiType = nodeInfo[7]
		local isLocatedInCurrentMap = nodeInfo[8]
		if IsAurbisMap() and nodeInfo[7] == POI_TYPE_HOUSE then
			local realm
			normalizedX, normalizedY, realm = GetAurbisNodePosition(nodeIndex, nodeInfo)
			isLocatedInCurrentMap = normalizedX ~= nil and normalizedY ~= nil
			if realm and IsPrimaryHomeNode(nodeIndex) then
				-- Keep the primary house above the realm's travel icons
				normalizedY = normalizedY - 0.025
			end
		end
		local linkedCollectibleIsLocked = nodeInfo[9]
		local isHouse = poiType == POI_TYPE_HOUSE
		if isHouse and IsZoneHouseMap() and not known then
			local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
			if zoneIndex and poiIndex and zoneIndex > 0 and poiIndex > 0 then
				local poiInfo = {
					GetPOIMapInfo(zoneIndex, poiIndex)
				}
				known = poiInfo[7] or poiInfo[8]
			end
		end
		local isInsideMap = type(normalizedX) == "number" and type(normalizedY) == "number" and ZO_WorldMap_IsNormalizedPointInsideMapBounds(normalizedX, normalizedY)
		local shouldAddPin = false
		if isHouse then
			if IsTamrielWorldMap() or IsAurbisMap() or IsZoneHouseMap() then
				RemoveExistingPrimaryHomePin(nodeIndex)
			end
			shouldAddPin = ShouldAddHousePin(nodeIndex, isLocatedInCurrentMap)
		end
		if known and isHouse and isInsideMap and shouldAddPin then
			local isPrimaryHome = IsPrimaryHomeNode(nodeIndex)
			local pinData = {
				nodeIndex = nodeIndex,
				normalizedX = normalizedX,
				normalizedY = normalizedY,
				icon = icon,
				glowIcon = glowIcon,
				linkedCollectibleIsLocked = linkedCollectibleIsLocked,
				poiType = poiType,
				isPrimaryHome = isPrimaryHome,
			}
			if isPrimaryHome then
				primaryHomePin = pinData
			else
				local pinType, tag = GetTravelPinData(nodeIndex, icon, glowIcon, linkedCollectibleIsLocked, poiType, false)
				local mapPin = state.pinManager:CreatePin(pinType, tag, normalizedX, normalizedY)
				local houseId = GetFastTravelNodeHouseId(nodeIndex)
				local collectibleId = GetCollectibleIdForHouse(houseId)
				local drawLevel = UNOWNED_HOUSE_DRAW_LEVEL
				if IsCollectibleUnlocked(collectibleId) then
					drawLevel = OWNED_HOUSE_DRAW_LEVEL
				end
				SetHousePinDrawLevel(mapPin, drawLevel)
			end
		end
	end
	if primaryHomePin == nil then
		return
	end
	RemoveExistingPrimaryHomePin(primaryHomePin.nodeIndex)
	local pinType, tag = GetTravelPinData(primaryHomePin.nodeIndex, primaryHomePin.icon, primaryHomePin.glowIcon, primaryHomePin.linkedCollectibleIsLocked, primaryHomePin.poiType, true)
	local mapPin = state.pinManager:CreatePin(pinType, tag, primaryHomePin.normalizedX, primaryHomePin.normalizedY)
	SetHousePinDrawLevel(mapPin, PRIMARY_HOME_DRAW_LEVEL)
end

--** Choose the preferred discovered wayshrine for each listed Realm.
local function GetKnownAurbisPrimaries()
	local selected = {}
	for nodeIndex = 1, GetNumFastTravelNodes() do
		local info = {GetFastTravelNodeInfo(nodeIndex)}
		if info[1] and info[7] == POI_TYPE_WAYSHRINE then
			local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
			local rule = AURBIS_PRIMARY_RULES[GetZoneId(zoneIndex)]
			local priority = rule and rule.priorities[poiIndex]
			if priority then
				local previous = selected[rule.group]
				if not previous or priority > previous.priority then
					selected[rule.group] = {
						nodeIndex = nodeIndex,
						priority = priority,
					}
				end
			end
		end
	end
	return selected
end

--** Add Aurbis travel pins and all Realm wayshrines when zoomed in.
local function AddAurbisTravelPins()
	for _, entry in ipairs(state.otherWayshrinePOIs or {}) do
		state.pinManager:RemovePins("poi", entry.zoneIndex, entry.poiIndex)
	end
	state.otherWayshrinePOIs = {}
	if not IsAurbisMap() then
		return
	end
	local candidates = {}
	local primaryWayshrines = {}
	local selectedPrimaries = GetKnownAurbisPrimaries()
	for nodeIndex = 1, GetNumFastTravelNodes() do
		local info = {
			GetFastTravelNodeInfo(nodeIndex)
		}
		local poiType = info[7]
		if info[1] and poiType ~= POI_TYPE_HOUSE and poiType ~= POI_TYPE_PUBLIC_DUNGEON then
			local x, y, realm = GetAurbisNodePosition(nodeIndex, info)
			local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
			local filter = GetPOIMapFilterOverride(zoneIndex, poiIndex)
			if filter == MAP_FILTER_NONE then
				if poiType == POI_TYPE_WAYSHRINE then
					filter = MAP_FILTER_WAYSHRINES
				elseif GetPOIInstanceType(zoneIndex, poiIndex) == INSTANCE_TYPE_RAID then
					filter = MAP_FILTER_TRIALS
				else
					filter = MAP_FILTER_DUNGEONS
				end
			end
			local supported = filter == MAP_FILTER_WAYSHRINES or filter == MAP_FILTER_DUNGEONS or filter == MAP_FILTER_ARENAS or filter == MAP_FILTER_TRIALS
			if x and y and supported and (filter == MAP_FILTER_WAYSHRINES or IsFilterShown(filter)) then
				local candidate = {
					nodeIndex = nodeIndex,
					info = info,
					x = x,
					y = y,
					realm = realm,
				}
				local priority
				if poiType == POI_TYPE_WAYSHRINE then
					priority = GetFastTravelNodeMapPriority(nodeIndex)
				end
				local zoneId = GetZoneId(zoneIndex)
				local rule = AURBIS_PRIMARY_RULES[zoneId]
				if poiType == POI_TYPE_WAYSHRINE and zoneId == DEADLANDS_ZONE_ID then
					if DEADLANDS_ENTRY_WAYSHRINE_POIS[poiIndex] then
						table.insert(candidates, candidate)
					end
				elseif poiType == POI_TYPE_WAYSHRINE and rule then
					local selected = selectedPrimaries[rule.group]
					if selected and selected.nodeIndex == nodeIndex then
						table.insert(candidates, candidate)
					end
				elseif priority then
					if IsFastTravelNodeAutoDiscovered(nodeIndex) then
						priority = priority + 0.5
					end
					candidate.priority = priority
					local previous = primaryWayshrines[zoneIndex]
					if not previous or priority > previous.priority then
						primaryWayshrines[zoneIndex] = candidate
					end
				else
					-- ESO marks certain special nodes exempt from priritization.
					table.insert(candidates, candidate)
				end
			end
		end
	end
	for _, candidate in pairs(primaryWayshrines) do
		table.insert(candidates, candidate)
	end
	--** Sort travel destinations by node number for consistent placement.
	table.sort(candidates, function(left, right)
		return left.nodeIndex < right.nodeIndex
	end)
	local primaryNodes = {}
	for _, candidate in ipairs(candidates) do
		if candidate.info[7] == POI_TYPE_WAYSHRINE then
			primaryNodes[candidate.nodeIndex] = true
		end
	end
	if IsAurbisMultiSelect() and IsAurbisChoiceShown("wayshrines") then
		for nodeIndex = 1, GetNumFastTravelNodes() do
			local info = {GetFastTravelNodeInfo(nodeIndex)}
			local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
			if info[7] == POI_TYPE_WAYSHRINE and not primaryNodes[nodeIndex]
				and GetOuterRealmZone(GetZoneId(zoneIndex)) then
				local x, y = GetAurbisNodePosition(nodeIndex, info)
				if x and y and ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
					if info[1] then
						local pinType, tag = GetTravelPinData(nodeIndex, info[5], info[6], info[9], info[7], false)
						RemoveExistingPrimaryHomePin(nodeIndex)
						state.pinManager:CreatePin(pinType, tag, x, y)
					else
						-- Undiscovered wayshrines are POIs and are excluded from fast travel destinations.
						local _, _, _, icon, _, locked = GetPOIMapInfo(zoneIndex, poiIndex)
						local tag = ZO_MapPin.CreatePOIPinTag(zoneIndex, poiIndex, icon, locked)
						state.pinManager:RemovePins("poi", zoneIndex, poiIndex)
						state.pinManager:CreatePin(MAP_PIN_TYPE_POI_SEEN, tag, x, y)
						table.insert(state.otherWayshrinePOIs, {zoneIndex = zoneIndex, poiIndex = poiIndex})
					end
				end
			end
		end
	end
	local realmCounts = {}
	for _, candidate in ipairs(candidates) do
		if candidate.realm then
			realmCounts[candidate.realm] = (realmCounts[candidate.realm] or 0) + 1
		end
	end
	local realmSlots = {}
	for _, candidate in ipairs(candidates) do
		local realm = candidate.realm
		if realm then
			local slot = (realmSlots[realm] or 0) + 1
			realmSlots[realm] = slot
			local count = realmCounts[realm]
			candidate.x = realm.x + ((slot - 1) % 4 - math.min(count - 1, 3) / 2) * 0.025
			candidate.y = realm.y + 0.025 + math.floor((slot - 1) / 4) * 0.025
		end
		local shown = candidate.info[7] ~= POI_TYPE_WAYSHRINE or IsAurbisChoiceShown("wayshrines")
		if shown and ZO_WorldMap_IsNormalizedPointInsideMapBounds(candidate.x, candidate.y) then
			local info = candidate.info
			RemoveExistingPrimaryHomePin(candidate.nodeIndex)
			local pinType, tag = GetTravelPinData(candidate.nodeIndex, info[5], info[6], info[9], info[7], false)
			state.pinManager:CreatePin(pinType, tag, candidate.x, candidate.y)
		end
	end
end

--** Remove Cyrodill Wayshrines from Tamriel and Aurbis maps
local function RemoveOverviewCyrodiilWayshrines()
	if not IsTamrielWorldMap() and not IsAurbisMap() then
		return
	end
	for nodeIndex = 1, GetNumFastTravelNodes() do
		local info = {GetFastTravelNodeInfo(nodeIndex)}
		if info[7] == POI_TYPE_WAYSHRINE then
			local zoneIndex = GetFastTravelNodePOIIndicies(nodeIndex)
			if zoneIndex and zoneIndex > 0 and GetZoneId(zoneIndex) == CYRODIIL_ZONE_ID then
				local pin = state.pinManager:GetWayshrinePin(nodeIndex)
				if pin then
					local pinType, pinTag = pin:GetPinTypeAndTag()
					state.pinManager:RemovePins("fastTravelWayshrine", pinType, pinTag)
				end
			end
		end
	end
end

--** Refresh TMF's extra pins and remove unwanted wayshrines.
local function AddSupplementalPins()
	if state.readingRealmMaps then
		return
	end
	CacheAurbisGeometry()
	AddAurbisTravelPins()
	AddCustomHousePins()
	RefreshPublicDungeonPins()
	RemoveOverviewCyrodiilWayshrines()
end

--** Added support for Votan's Minimap **--
--** Restore Arena map pins after Votan's minimap refreshes them.
local function RefreshVotanArenaPins()
	if IsAurbisMap() then
		return
	end
	for nodeIndex = 1, GetNumFastTravelNodes() do
		local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
		if GetPOIMapFilterOverride(zoneIndex, poiIndex) == MAP_FILTER_ARENAS then
			RemoveExistingPrimaryHomePin(nodeIndex)
			local known, name, x, y, icon, glow, poiType, shown, locked = GetFastTravelNodeInfo(nodeIndex)
			if known and shown and IsFilterShown(MAP_FILTER_ARENAS)
				and ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
				local pinType, tag = GetTravelPinData(nodeIndex, icon, glow, locked, poiType, false)
				state.pinManager:CreatePin(pinType, tag, x, y)
			end
		end
	end
end

--** Added support for Votan's Minimap **--
-- Base Game getting a Minimap.  What is the future of Votan's Minimap?
--** Refresh TMF pins after the game or Votan's minimap updates them.
local function InstallPinRefreshHooks()
	-- Lets try and play nice with Votan's Minimap and LibAsync if they're installed
	if VOTANS_MINIMAP and VOTANS_MINIMAP.account.enableTweaks then
		state.votanRefresh = {
			pending = {},
			generations = {},
			tasks = {},
			cancelled = false,
		}
		local refresh = state.votanRefresh
		-- Lets wait for Votan's minimap to start updating its map pins.
		local function BeginRefresh(name)
			if not next(refresh.pending) then
				refresh.cancelled = false
			end
			refresh.generations[name] = (refresh.generations[name] or 0) + 1
			refresh.pending[name] = true
		end
		ZO_PreHook("ZO_WorldMap_RefreshAllPOIs", function()
			BeginRefresh("VOTAN_RefreshAllPOIs")
		end)
		ZO_PreHook("ZO_WorldMap_RefreshWayshrines", function()
			BeginRefresh("VOTAN_RefreshWayshrines")
		end)
		-- Capture Votan's tasks when they begin rebuilding their pin groups.
		ZO_PostHook(state.pinManager, "RemovePins", function(_, group)
			if group ~= "poi" and group ~= "fastTravelWayshrine" then
				return
			end
			local task = LibAsync:GetCurrent()
			if not task or not refresh.pending[task.name] then
				return
			end
			local record = refresh.tasks[task]
			if record then
				record.cancelled = false
				return
			end
			record = {cancelled = false}
			refresh.tasks[task] = record
			ZO_PostHook(task, "Cancel", function()
				record.cancelled = true
			end)
			local previousFinally = task.finally
			task:Finally(function(completedTask)
				local name = completedTask.name
				local generation = refresh.generations[name]
				if previousFinally then
					previousFinally(completedTask)
				end
				-- Lets make sure Votan finishes a restart before TMF does its thing.
				if generation ~= refresh.generations[name] or #completedTask.callstack > 0 then
					return
				end
				refresh.pending[name] = nil
				if record.cancelled then
					refresh.cancelled = true
				end
				if next(refresh.pending) or refresh.cancelled then
					return
				end
				if IsFullMapShowing() and not state.readingRealmMaps then
					RefreshVotanArenaPins()
					AddSupplementalPins()
				end
			end)
		end)
	else
		ZO_PostHook("ZO_WorldMap_RefreshWayshrines", AddSupplementalPins)
		-- Restore TMF travel, house, and dungeon pins after a POI and Wayshrine refresh.
		ZO_PostHook("ZO_WorldMap_RefreshAllPOIs", function()
			AddAurbisTravelPins()
			AddCustomHousePins()
			RefreshPublicDungeonPins()
			RemoveOverviewCyrodiilWayshrines()
		end)
	end
end

local RefreshPins

--** Find the game's filter labels and controls that TMF uses.
local function FindNativeFilterLabels()
	local wayshrinesText = GetString("SI_MAPFILTER", MAP_FILTER_WAYSHRINES)
	local housesText = GetString("SI_MAPFILTER", MAP_FILTER_HOUSES)
	local groupMembersText = GetString("SI_MAPFILTER", MAP_FILTER_GROUP_MEMBERS)
	for childIndex = 1, ZO_WorldMapFiltersGlobal:GetNumChildren() do
		local control = ZO_WorldMapFiltersGlobal:GetChild(childIndex)
		local label = control.label
		if label == nil then
			label = control:GetNamedChild("Label")
		end
		if label ~= nil and label:GetText() == wayshrinesText then
			state.wayshrinesFilterLabel = label
			state.wayshrinesFilterText = wayshrinesText
		elseif label ~= nil and label:GetText() == housesText then
			state.housesFilterLabel = label
			state.housesFilterControl = control
			state.housesFilterText = housesText
		elseif label ~= nil and label:GetText() == groupMembersText then
			state.groupMembersFilterControl = control
		end
	end
end

--** Schedule one pin refresh after a filter or house change.
local function RefreshAfterPrimaryHouseFilterChange()
	if state.filterRefreshPending then
		return
	end
	state.filterRefreshPending = true
	-- Run the scheduled pin refresh and clear its pending flag.
	zo_callLater(function()
		state.filterRefreshPending = false
		RefreshPins()
	end, 0)
end

--** Refresh pins when the Primary house filter is clicked.
local function HookPrimaryHouseFilter()
	if state.primaryHouseFilterHooked then
		return
	end
	if state.housesFilterControl == nil then
		return
	end
	ZO_PostHookHandler(
		state.housesFilterControl,
		"OnMouseUp",
		RefreshAfterPrimaryHouseFilterChange
	)
	if state.housesFilterLabel ~= nil then
		ZO_PostHookHandler(
			state.housesFilterLabel,
			"OnMouseUp",
			RefreshAfterPrimaryHouseFilterChange
		)
	end
	state.primaryHouseFilterHooked = true
end

--** Arrange custom Filters with Game filters
local function LayoutFilterGroup(panel, filterType, controls, shown)
	local native = panel:FindCheckBox(filterType)
	if not native then
		return
	end
	local parent = native:GetParent()
	local layout = state.filterLayouts[native]
	if not layout then
		layout = {
			followers = {},
		}
		for childIndex = 1, parent:GetNumChildren() do
			local child = parent:GetChild(childIndex)
			local valid, point, relativeTo, relativePoint, x, y = child:GetAnchor(0)
			if valid and relativeTo == native then
				table.insert(layout.followers, {
					control = child,
					point = point,
					relativePoint = relativePoint,
					x = x,
					y = y,
				})
			end
		end
		state.filterLayouts[native] = layout
	end
	local previous = native
	for _, control in ipairs(controls) do
		control:SetParent(parent)
		control:SetHidden(not shown)
		control:ClearAnchors()
		control:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, 8)
		if shown then
			previous = control
		end
	end
	for _, follower in ipairs(layout.followers) do
		local gap = follower.y
		if shown then
			gap = math.max(gap, 8)
		end
		follower.control:ClearAnchors()
		follower.control:SetAnchor(
			follower.point,
			previous,
			follower.relativePoint,
			follower.x,
			gap
		)
	end
	if panel.lastControl == native or panel.lastControl == layout.lastControl or panel.lastControl == controls[#controls] then
		panel.lastControl = previous
	end
	layout.lastControl = previous
end

--** Create the Zone Map's: "Owned Houses" and "Unowned Houses" Filters.
local function CreateZoneHouseFilters()
	if state.zoneFilters then
		return
	end
	local panel = WORLD_MAP_FILTERS.pvePanel
	local primary = panel:FindCheckBox(MAP_FILTER_HOUSES)
	if primary then
		ZO_CheckButton_SetLabelText(primary, "Primary House")
	end
	state.zoneFilters = {}
	local definitions = {
		{
			name    = "Owned",
			label   = "Owned Houses",
			setting = "showZoneOwnedHouses",
		},
		{
			name    = "Unowned",
			label   = "Unowned Houses",
			setting = "showZoneUnownedHouses",
		},
	}
	for _, definition in ipairs(definitions) do
		local setting = definition.setting
		local control = WINDOW_MANAGER:CreateControlFromVirtual(
			"TamrielMapFiltersZone" .. definition.name .. "HousesFilter",
			panel.control,
			"ZO_CheckButton"
		)
		ZO_CheckButton_SetLabelText(control, definition.label)
		ZO_CheckButton_SetCheckState(control, state.savedVariables[setting])
		-- Save the Zone house filter choice, update NTY, and refresh pins.
		ZO_CheckButton_SetToggleFunction(control, function(_, checked)
			state.savedVariables[setting] = checked
			SetNoThankYouMapFilter(definition.name == "Owned" and "ownedHouses" or "unownedHouses")
			RefreshPins()
		end)
		table.insert(state.zoneFilters, control)
	end
end

--** Create Favorite Houses Filters for aTamriel and Zone maps.
local function CreateFavoriteHouseFilters()
	for index, panel in ipairs({WORLD_MAP_FILTERS.globalPanel, WORLD_MAP_FILTERS.pvePanel}) do
		local control = state.favoriteHouseControls[panel]
		if not control then
			control = WINDOW_MANAGER:CreateControlFromVirtual(
				"TamrielMapFiltersFavoriteHouses" .. index, panel.control, "ZO_CheckButton")
			ZO_CheckButton_SetLabelText(control, "Favorite Houses")
			-- Save the Favorite House choice and refresh the affected pins.
			ZO_CheckButton_SetToggleFunction(control, function(_, checked)
				local setting = panel == WORLD_MAP_FILTERS.globalPanel and FavoriteHouseSetting() or "showZoneFavoriteHouses"
				state.savedVariables[setting] = checked
				if not IsAurbisMap() then
					SetNoThankYouMapFilter("favoriteHouses")
				end
				RefreshPins()
			end)
			state.favoriteHouseControls[panel] = control
		end
		local setting = panel == WORLD_MAP_FILTERS.globalPanel and FavoriteHouseSetting() or "showZoneFavoriteHouses"
		ZO_CheckButton_SetCheckState(control, state.savedVariables[setting])
	end
end

--** Make the overview checkboxes match their current filter settings.
local function SyncAurbisFilterControls()
	local panel = WORLD_MAP_FILTERS.globalPanel
	for _, control in ipairs(panel.pinFilterCheckBoxes) do
		for _, definition in ipairs(AURBIS_NATIVE_FILTERS) do
			if control.mapPinGroup == definition.filter then
				ZO_CheckButton_SetCheckState(control, panel:GetPinFilter(control.mapPinGroup) ~= false)
			end
		end
	end
	local publicControl = state.publicDungeonControls[panel]
	if publicControl then
		ZO_CheckButton_SetCheckState(publicControl, IsPublicDungeonFilterShown())
	end
end

--** Save an Aurbis filter choice for Radio buttons or Checkbox mode.
local function SetAurbisFilterChoice(choice, checked)
	local settings = GetAurbisFilterSettings()
	if IsAurbisMultiSelect() then
		GetAurbisZoomChoices()[choice] = checked
	elseif checked then
		settings.selected = choice
	elseif settings.selected == choice then
		settings.selected = false
	end
	SyncAurbisFilterControls()
	RefreshAfterPrimaryHouseFilterChange()
end

--** Give Tamriel and Aurbis their own saved filter behavior.
local function InstallAurbisFilters()
	GetTamrielFilterSettings()
	local panel = WORLD_MAP_FILTERS.globalPanel
	local originalGet = panel.GetPinFilter
	--** Read TMF's overview filter setting or use the game's normal setting.
	panel.GetPinFilter = function(self, filter)
		if (IsAurbisMap() or IsTamrielWorldMap()) and not state.readingRealmMaps then
			local value = GetOverviewFilterValue(filter)
			if value ~= nil then
				return value
			end
		end
		return originalGet(self, filter)
	end
	local originalSet = panel.SetPinFilter
	-- Save overview filter changes or pass other changes to the game.
	panel.SetPinFilter = function(self, filter, checked)
		if (IsAurbisMap() or IsTamrielWorldMap()) and not state.readingRealmMaps then
			for _, definition in ipairs(AURBIS_NATIVE_FILTERS) do
				if definition.filter == filter then
					if IsTamrielWorldMap() then
						GetTamrielFilterSettings()[definition.choice or definition.setting] = checked
						local key = definition.choice or definition.setting
						if key == "primaryHouse" then
							SetNoThankYouMapFilter("ownedHouses")
						end
						SyncAurbisFilterControls()
						RefreshAfterPrimaryHouseFilterChange()
						state.pinManager:RefreshGroupPins()
					elseif definition.choice then
						SetAurbisFilterChoice(definition.choice, checked)
					else
						GetAurbisFilterSettings()[definition.setting] = checked
						SyncAurbisFilterControls()
						RefreshAfterPrimaryHouseFilterChange()
						state.pinManager:RefreshGroupPins()
					end
					return
				end
			end
		end
		return originalSet(self, filter, checked)
	end
	local originalValue = WORLD_MAP_MANAGER.GetFilterValue
	-- Supply TMF's overview filter values to the map manager.
	WORLD_MAP_MANAGER.GetFilterValue = function(self, filter)
		if (IsAurbisMap() or IsTamrielWorldMap()) and not state.readingRealmMaps then
			local value = GetOverviewFilterValue(filter)
			if value ~= nil then
				return value
			end
		end
		return originalValue(self, filter)
	end
end

--** Create Public Dungeon filters for overview and zone maps.
local function CreatePublicDungeonFilters()  --  Yes, I went there and added them anyways.
	InitializePublicDungeonSettings()
	local panels = {
		WORLD_MAP_FILTERS.globalPanel,
		WORLD_MAP_FILTERS.pvePanel,
	}
	for panelIndex, panel in ipairs(panels) do
		local setting = "showPublicDungeons"
		if panel == WORLD_MAP_FILTERS.pvePanel then
			setting = "showZonePublicDungeons"
		end
		if not state.publicDungeonControls[panel] then
			local control = WINDOW_MANAGER:CreateControlFromVirtual(
				"TamrielMapFiltersPublicDungeonsFilter" .. panelIndex,
				panel.control,
				"ZO_CheckButton"
			)
			ZO_CheckButton_SetLabelText(control, "Public Dungeons")
			-- Save the Public Dungeon filter choice and refresh its pins.
			ZO_CheckButton_SetToggleFunction(control, function(_, checked)
				if panel == WORLD_MAP_FILTERS.globalPanel and IsAurbisMap() then
					SetAurbisFilterChoice("publicDungeons", checked)
					return
				end
				state.savedVariables[setting] = checked
				RefreshPins()
			end)
			state.publicDungeonControls[panel] = control
		end
		ZO_CheckButton_SetCheckState(
			state.publicDungeonControls[panel],
			state.savedVariables[setting]
		)
	end
end

--** Make Unchecked filter's Text gray while keeping its Mouseover Highlight Effects
--** so Users don't get confused if an Unchecked Filter is disabled or not.
local function UpdateFilterColor(control)
	local colors = state.filterColors[control]
	if not colors then
		return
	end
	local label = control.label
	if ZO_CheckButton_IsChecked(control) then
		label.defaultNormalColor = colors.normal
		label.defaultHighlightColor = colors.highlight
	else
		label.defaultNormalColor = state.uncheckedFilterColor
		label.defaultHighlightColor = colors.highlight
	end
	ZO_CheckButtonLabel_ColorText(label, false)
end

--** Remember a filter's original state before applying TMF's Custom Text colors.
local function RegisterFilterColor(control)
	if not control or not control.label then
		return
	end
	if not state.filterColors[control] then
		state.filterColors[control] = {
			normal = control.label.defaultNormalColor,
			highlight = control.label.defaultHighlightColor,
		}
	end
	UpdateFilterColor(control)
end

--** Unchecked Filters get gray text so you can easily see what filters are not in use
local function RefreshFilterColors()
	if not state.uncheckedFilterColor then
		state.uncheckedFilterColor = ZO_ColorDef:New("999999")
	end
	local panels = {
		WORLD_MAP_FILTERS.globalPanel,
		WORLD_MAP_FILTERS.pvePanel,
		WORLD_MAP_FILTERS.pvpPanel,
		WORLD_MAP_FILTERS.imperialPvPPanel,
		WORLD_MAP_FILTERS.battlegroundPanel,
	}
	for _, panel in pairs(panels) do
		for _, control in ipairs(panel.pinFilterCheckBoxes) do
			RegisterFilterColor(control)
		end
	end
	for _, control in pairs(state.publicDungeonControls) do
		RegisterFilterColor(control)
	end
	for _, control in ipairs(state.zoneFilters or {}) do
		RegisterFilterColor(control)
	end
	for _, control in pairs(state.favoriteHouseControls) do
		RegisterFilterColor(control)
	end
	RegisterFilterColor(state.ownedHousesFilter)
	RegisterFilterColor(state.unownedHousesFilter)
end

--** Aurbis uses radio buttons when fully zoomed out and checkboxes when zoomed in.
local function UpdateAurbisRadioButtons()
	local panel = WORLD_MAP_FILTERS.globalPanel
	local controls = {}
	for _, control in ipairs(panel.pinFilterCheckBoxes) do
		for _, definition in ipairs(AURBIS_NATIVE_FILTERS) do
			if definition.choice and control.mapPinGroup == definition.filter then
				table.insert(controls, control)
			end
		end
	end
	local publicControl = state.publicDungeonControls[panel]
	if publicControl then
		table.insert(controls, publicControl)
	end
	state.filterRadioButtons = state.filterRadioButtons or {}
	for _, control in ipairs(controls) do
		if IsAurbisMap() and not IsAurbisMultiSelect() then
			state.filterRadioButtons[control] = true
			control:SetNormalTexture("EsoUI/Art/Buttons/RadioButtonUp.dds")
			control:SetPressedTexture("EsoUI/Art/Buttons/RadioButtonDown.dds")
			control:SetMouseOverTexture("EsoUI/Art/Buttons/RadioButtonUpHighlight.dds")
			control:SetPressedMouseOverTexture("EsoUI/Art/Buttons/RadioButtonUpHighlight.dds")
			control:SetDisabledTexture("EsoUI/Art/Buttons/RadioButtonDisabledUp.dds")
			control:SetDisabledPressedTexture("EsoUI/Art/Buttons/RadioButtonDisabledDown.dds")
		elseif state.filterRadioButtons[control] then
			state.filterRadioButtons[control] = nil
			control:SetNormalTexture("EsoUI/Art/Buttons/checkbox_unchecked.dds")
			control:SetPressedTexture("EsoUI/Art/Buttons/checkbox_checked.dds")
			control:SetMouseOverTexture("EsoUI/Art/Buttons/checkbox_mouseover.dds")
			control:SetPressedMouseOverTexture("EsoUI/Art/Buttons/checkbox_mouseover.dds")
			control:SetDisabledTexture("EsoUI/Art/Buttons/checkbox_disabled.dds")
			control:SetDisabledPressedTexture("EsoUI/Art/Buttons/checkbox_checked_disabled.dds")
		end
	end
end

--** Show 'FILTERS Zoomed In' as Filters Header and Aurbis's map multi-filter selection.
local function UpdateAurbisZoomHeading()
	local label = ZO_WorldMapInfoMenuBarLabel
	if WORLD_MAP_INFO.modeBar.lastFragmentName == SI_MAP_INFO_MODE_FILTERS then
		if IsAurbisMultiSelect() then
			label:SetModifyTextType(MODIFY_TEXT_TYPE_NONE)
			label:SetText("FILTERS Zoomed In")
		else
			label:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE)
			label:SetText(GetString(SI_MAP_INFO_MODE_FILTERS))
		end
	end
end

--** Update filters and pins when Aurbis map changes selection mode.
local function UpdateAurbisZoomFilters()
	if state.readingRealmMaps or not IsAurbisMap() then
		return
	end
	local multiSelect = IsAurbisMultiSelect()
	if state.aurbisMultiSelect == multiSelect then
		return
	end
	state.aurbisMultiSelect = multiSelect
	UpdateAurbisZoomHeading()
	SyncAurbisFilterControls()
	UpdateAurbisRadioButtons()
	RefreshFilterColors()
	RefreshPins()
end

--** Refresh the Filter names, layout, selections, colors, and map pins.
local function UpdateMapFilterUI()
	state.aurbisMultiSelect = IsAurbisMultiSelect()
	CreatePublicDungeonFilters()
	CreateZoneHouseFilters()
	CreateFavoriteHouseFilters()
	UpdateAurbisZoomHeading()
	FindNativeFilterLabels()
	local isTamriel = IsTamrielWorldMap()
	if state.wayshrinesFilterLabel ~= nil then
		local labelText = state.wayshrinesFilterText
		if isTamriel or IsAurbisMap() then
			labelText = "Primary Wayshrines"
		end
		state.wayshrinesFilterLabel:SetText(labelText)
	end
	if state.housesFilterLabel ~= nil then
		local labelText = state.housesFilterText
		if isTamriel or IsAurbisMap() then
			labelText = "Primary House"
		end
		state.housesFilterLabel:SetText(labelText)
	end
	if state.ownedHousesFilter ~= nil then
		state.ownedHousesFilter:SetHidden(not isTamriel)
	end
	if state.unownedHousesFilter ~= nil then
		state.unownedHousesFilter:SetHidden(not isTamriel)
	end
	for panel, control in pairs(state.publicDungeonControls) do
		LayoutFilterGroup(panel, MAP_FILTER_DUNGEONS, {control}, true)
	end
	LayoutFilterGroup(
		WORLD_MAP_FILTERS.pvePanel,
		MAP_FILTER_HOUSES,
		{state.favoriteHouseControls[WORLD_MAP_FILTERS.pvePanel], state.zoneFilters[1], state.zoneFilters[2]},
		true
	)
	local globalHouseControls = {state.favoriteHouseControls[WORLD_MAP_FILTERS.globalPanel]}
	if isTamriel then
		table.insert(globalHouseControls, state.ownedHousesFilter)
		table.insert(globalHouseControls, state.unownedHousesFilter)
	end
	LayoutFilterGroup(WORLD_MAP_FILTERS.globalPanel, MAP_FILTER_HOUSES, globalHouseControls, isTamriel or IsAurbisMap())
	SyncAurbisFilterControls()
	UpdateAurbisRadioButtons()
	RefreshFilterColors()
	RefreshPins()
	state.pinManager:RefreshGroupPins()
end

--**  Create Custom Owned and Unowned Map Filters
local function CreateCustomMapFilters()
	FindNativeFilterLabels()
	local ownedHousesFilter = WINDOW_MANAGER:CreateControlFromVirtual("TamrielMapFiltersOwnedHousesFilter", ZO_WorldMapFiltersGlobal, "ZO_CheckButton")
	ZO_CheckButton_SetLabelText(ownedHousesFilter, "Owned Houses")
	ZO_CheckButton_SetCheckState(ownedHousesFilter, state.savedVariables.showTamrielOwnedHouses)
	-- Save Tamriel's Owned house filter choice and update the filters.
	ZO_CheckButton_SetToggleFunction(ownedHousesFilter, function(_, checked)
		state.savedVariables.showTamrielOwnedHouses = checked
		SetNoThankYouMapFilter("ownedHouses")
		UpdateMapFilterUI()
	end)
	state.ownedHousesFilter = ownedHousesFilter
	local unownedHousesFilter = WINDOW_MANAGER:CreateControlFromVirtual("TamrielMapFiltersUnownedHousesFilter", ZO_WorldMapFiltersGlobal, "ZO_CheckButton")
	ZO_CheckButton_SetLabelText(unownedHousesFilter, "Unowned Houses")
	ZO_CheckButton_SetCheckState(unownedHousesFilter, state.savedVariables.showTamrielUnownedHouses)
	-- Save Tamriel's Unowned house filter choice and refresh pins.
	ZO_CheckButton_SetToggleFunction(unownedHousesFilter, function(_, checked)
		state.savedVariables.showTamrielUnownedHouses = checked
		SetNoThankYouMapFilter("unownedHouses")
		RefreshPins()
	end)
	state.unownedHousesFilter = unownedHousesFilter
	CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", UpdateMapFilterUI)
	UpdateMapFilterUI()
end

--** Refresh Travel, House, and Public Dungeon pins.
RefreshPins = function()
	ZO_WorldMap_RefreshWayshrines()
	ZO_WorldMap_RefreshAllPOIs()
	-- Votan's completion hooks apply TMF pins after both tasks finish.
	if state.votanRefresh then
		return
	end
	AddCustomHousePins()
	RefreshPublicDungeonPins()
end

--[[ Settings Menu For Future Upgrades -- Disabled for now ]]--
--[[
--** Show the settings button only on the keyboard world map.
local function UpdateSettingsButtonVisibility()
	state.settingsButton:SetHidden(not IsFullMapShowing() or GetMapType() ~= MAPTYPE_WORLD)
end

--** Open TMF's addon settings panel.
local function OpenSettingsMenu()
	LibAddonMenu2:OpenToPanel(state.settingsPanel)
end

--**  Button link to Tamriel Map Filters Settings Menu ** --
local function CreateSettingsButton()
	if state.settingsButton ~= nil then
		return
	end
	local button = WINDOW_MANAGER:CreateControlFromVirtual("TamrielMapFiltersSettingsButton", ZO_WorldMap, "ZO_DefaultButton")
	button:SetDimensions(190, 28)
	button:SetAnchor(BOTTOMLEFT, ZO_WorldMap, BOTTOMLEFT, 10, -7)
	button:SetText("|cFFFFFFMap Filters Settings|r")
	button:SetHandler("OnClicked", OpenSettingsMenu)
	state.settingsButton = button
	CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", UpdateSettingsButtonVisibility)
	UpdateSettingsButtonVisibility()
end
]]--

local GUILD_HALL_DIALOG = "TAMRIEL_MAP_FILTERS_SET_GUILD_HALL"

--** Get Information of the House and it's Owner you're currently visiting.
local function GetVisitedHouse()
	local houseId = GetCurrentZoneHouseId()
	if not houseId or houseId == 0 then
		return nil
	end
	local owner = GetCurrentHouseOwner()
	if IsOwnerOfCurrentHouse() then
		owner = GetDisplayName()
	end
	if not owner or owner == "" then
		return nil
	end
	return {houseId = houseId, owner = owner}
end

--** Update the Guild Hall link's text, visibility, and travel availability.
local function UpdateGuildHallLink()
	local link = state.guildHallLink
	if not link or state.readingRealmMaps then
		return
	end
	local settings = state.savedVariables.guildHall
	local visible = not settings.dismissed
		and IsFullMapShowing()
	link:SetHidden(not visible)
	local configured = settings.houseId > 0 and settings.owner ~= ""
	link:SetText(configured and "Travel to Guild Hall" or "Guild Hall Not Set")
	link:SetEnabled(configured and CanLeaveCurrentLocationViaTeleport()
		and not IsInCampaign() and not IsUnitDead("player"))
end

--** While visiting a house, a user can Save that house as a Guild Hall.
local function SaveGuildHall(house)
	local current = GetVisitedHouse()
	if not house or not current or house.houseId ~= current.houseId or house.owner ~= current.owner then
		return false
	end
	local settings = state.savedVariables.guildHall
	settings.houseId = house.houseId
	settings.owner = house.owner
	settings.dismissed = false
	UpdateGuildHallLink()
	return true
end

--** If a Guild Hall is not set, this will Handle a user's Answer to the Guild Hall dialog prompt.
local function AnswerGuildHall(dialog, choice)
	local house = dialog.data
	if not state.guildHallPlayerActive or not house or house.visit ~= state.guildHallVisit then
		return
	end
	if choice == "yes" then
		SaveGuildHall(house)
	elseif choice == "dismiss" then
		state.savedVariables.guildHall.dismissed = true
		UpdateGuildHallLink()
	end
end

--** Ask whether the current house should become your Guild Hall if a Guild Hall is not set.
local function ShowGuildHallPrompt(manual)
	local house = GetVisitedHouse()
	if not house or IsInGamepadPreferredMode() then
		return
	end
	local settings = state.savedVariables.guildHall
	if not manual and (settings.houseId > 0 or settings.dismissed or state.guildHallAskedVisit == state.guildHallVisit) then
		return
	end
	state.guildHallAskedVisit = state.guildHallVisit
	house.visit = state.guildHallVisit
	ZO_Dialogs_ReleaseDialog(GUILD_HALL_DIALOG)
	ZO_Dialogs_ShowDialog(GUILD_HALL_DIALOG, house, {
		mainTextParams = {
			GetCollectibleName(GetCollectibleIdForHouse(house.houseId)),
			house.owner,
		},
	})
end

--** Track house visits if a Guild Hall is not set-- then schedule the Guild Hall dialog prompt when user arives.
local function OnGuildHallPlayerActivated()
	state.guildHallPlayerActive = true
	local house = GetVisitedHouse()
	local identity = house and (tostring(house.houseId) .. ":" .. house.owner) or ""
	if identity ~= state.guildHallHouseIdentity then
		state.guildHallHouseIdentity = identity
		state.guildHallVisit = (state.guildHallVisit or 0) + 1
	end
	local visit = state.guildHallVisit
	-- Show the delayed Guild Hall prompt if you are still on the same visit.
	zo_callLater(function()
		if state.guildHallPlayerActive and state.guildHallVisit == visit then
			ShowGuildHallPrompt(false)
		end
	end, 1000)
	UpdateGuildHallLink()
end

--** Create the Guild Hall dialog prompt, travel link, and house selection button.
local function CreateGuildHallControls()
	if state.guildHallLink then
		return
	end
	ZO_Dialogs_RegisterCustomDialog(GUILD_HALL_DIALOG, {
		-- Provide the Guild Hall dialog's XML control.
		customControl = function()
			return TamrielMapFiltersGuildHallDialog
		end,
		title = {text = "Set House as Guild Hall?"},
		mainText = {text = "Use <<1>> (<<2>>) as your Guild Hall?"},
		buttons = {
			{
				control = TamrielMapFiltersGuildHallDialogYes,
				keybind = false,
				text = "YES",
				-- Accept the current house as the Guild Hall.
				callback = function(dialog)
					AnswerGuildHall(dialog, "yes")
				end,
			},
			{
				control = TamrielMapFiltersGuildHallDialogNo,
				keybind = "DIALOG_NEGATIVE",
				text = "NO",
				-- Decline this visit's Guild Hall suggestion.
				callback = function(dialog)
					AnswerGuildHall(dialog, "no")
				end,
			},
			{
				control = TamrielMapFiltersGuildHallDialogDismiss,
				keybind = false,
				text = "DON'T BOTHER ME",
				-- Stop Guild Hall prompts and hide the travel link.
				callback = function(dialog)
					AnswerGuildHall(dialog, "dismiss")
				end,
			},
		},
	})
	local link = WINDOW_MANAGER:CreateControlFromVirtual("TamrielMapFiltersGuildHallLink", ZO_WorldMap, "ZO_DefaultButton")
	link:SetDimensions(240, 28)
	link:SetAnchor(TOPRIGHT, state.primaryHouseLink, BOTTOMRIGHT, 0, 2)
	-- Open travel confirmation for the saved Guild Hall.
	link:SetHandler("OnClicked", function()
		UpdateGuildHallLink()
		local settings = state.savedVariables.guildHall
		if not link:IsHidden() and settings.houseId > 0 and settings.owner ~= "" and CanLeaveCurrentLocationViaTeleport() and not IsInCampaign() and not IsUnitDead("player") then
			HOUSING_SOCIAL_MANAGER:ShowVisitHouseLinkConfirmationDialog(settings.houseId, settings.owner)
		end
	end)
	-- Show the Guild Hall tooltip when mouse is over its link.
	link:SetHandler("OnMouseEnter", function(control)
		local settings = state.savedVariables.guildHall
		InitializeTooltip(InformationTooltip, control, TOPRIGHT, 0, 4, BOTTOMRIGHT)
		if settings.houseId > 0 then
			SetTooltipText(InformationTooltip, GetCollectibleName(GetCollectibleIdForHouse(settings.houseId)) .. "\n" .. settings.owner)
		else
			SetTooltipText(InformationTooltip, "Visit a house to choose your Guild Hall.")
		end
	end)
	-- Clear the Guild Hall tooltip when the mouse leaves.
	link:SetHandler("OnMouseExit", function()
		ClearTooltip(InformationTooltip)
	end)
	-- Clear the Guild Hall tooltip when its link is hidden.
	link:SetHandler("OnHide", function()
		ClearTooltip(InformationTooltip)
	end)
	state.guildHallLinkElapsed = 0
	-- Update Guild Hall travel availability every half second.
	link:SetHandler("OnUpdate", function(_, elapsed)
		state.guildHallLinkElapsed = state.guildHallLinkElapsed + elapsed
		if state.guildHallLinkElapsed >= 0.5 then
			state.guildHallLinkElapsed = 0
			UpdateGuildHallLink()
		end
	end)
	state.guildHallLink = link
	local panel = ZO_HouseInformation_KeyboardTopLevel
	local button = WINDOW_MANAGER:CreateControlFromVirtual("TamrielMapFiltersSetGuildHall", panel, "ZO_DefaultButton")
	button:SetDimensions(250, 28)
	button:SetAnchor(TOP, panel:GetNamedChild("LinkInChat"), BOTTOM, 0, 2)
	button:SetText("Set House as Guild Hall?")
	-- Open the Guild Hall selection prompt from house information.
	button:SetHandler("OnClicked", function()
		ShowGuildHallPrompt(true)
	end)
	-- Show the Guild Hall selection button only in a house with an owner.
	local function UpdateHouseButton()
		button:SetHidden(GetVisitedHouse() == nil)
	end
	ZO_PostHookHandler(panel, "OnShow", UpdateHouseButton)
	UpdateHouseButton()
	state.guildHallSetButton = button
	ZO_PostHookHandler(ZO_WorldMap, "OnShow", UpdateGuildHallLink)
	CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", UpdateGuildHallLink)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "GuildHall", EVENT_PLAYER_ACTIVATED, OnGuildHallPlayerActivated)
	-- Close the Guild Hall dialong prompt when leaving the current location.
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "GuildHall", EVENT_PLAYER_DEACTIVATED, function() state.guildHallPlayerActive = false ZO_Dialogs_ReleaseDialog(GUILD_HALL_DIALOG) end)
	OnGuildHallPlayerActivated()
end


--** Show and enable the Primary House link when travel is available.
local function UpdatePrimaryHouseLink()
	local link = state.primaryHouseLink
	if not link or state.readingRealmMaps then
		return
	end
	local houseId = GetHousingPrimaryHouse()
	local visible = houseId and houseId > 0
		and IsFullMapShowing()
	link:SetHidden(not visible)
	if visible then
		link:SetEnabled(CanLeaveCurrentLocationViaTeleport() and not IsInCampaign() and not IsUnitDead("player"))
	end
end

--** Open travel dialog confirmation for your Primary House.
local function OpenPrimaryHouseTravel()
	UpdatePrimaryHouseLink()
	local houseId = GetHousingPrimaryHouse()
	if not houseId or houseId == 0 or state.primaryHouseLink:IsHidden() or not CanLeaveCurrentLocationViaTeleport() or IsInCampaign() or IsUnitDead("player") then
		return
	end
	local name = GetCollectibleName(GetCollectibleIdForHouse(houseId))
	ZO_Dialogs_ReleaseDialog("FAST_TRAVEL_CONFIRM")
	ZO_Dialogs_ReleaseDialog("RECALL_CONFIRM")
	ZO_Dialogs_ReleaseDialog("TRAVEL_TO_HOUSE_CONFIRM")
	ZO_Dialogs_ShowPlatformDialog("TRAVEL_TO_HOUSE_CONFIRM", {houseId = houseId, travelOutside = false}, {mainTextParams = {name}})
end

--** Create the Primary House travel link and its tooltip.
local function CreatePrimaryHouseLink()
	if state.primaryHouseLink then
		return
	end
	local link = WINDOW_MANAGER:CreateControlFromVirtual("TamrielMapFiltersPrimaryHouseLink", ZO_WorldMap, "ZO_DefaultButton")
	link:SetDimensions(240, 28)
	link:SetAnchor(TOPRIGHT, ZO_WorldMap, TOPRIGHT, -4, 4)
	link:SetText("Travel to Primary House")
	link:SetHandler("OnClicked", OpenPrimaryHouseTravel)
	-- Show users Primary House's name in Tooltip
	link:SetHandler("OnMouseEnter", function(control)
		local houseId = GetHousingPrimaryHouse()
		if houseId and houseId > 0 then
			InitializeTooltip(InformationTooltip, control, TOPRIGHT, 0, 4, BOTTOMRIGHT)
			SetTooltipText(InformationTooltip, GetCollectibleName(GetCollectibleIdForHouse(houseId)))
		end
	end)
	-- Clear the Primary House tooltip when the mouse leaves.
	link:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
	-- Clear the Primary House tooltip when its link is hidden.
	link:SetHandler("OnHide", function() ClearTooltip(InformationTooltip) end)
	-- Update Primary House's travel availability every half second.
	link:SetHandler("OnUpdate", function(_, elapsed)
		state.primaryHouseLinkElapsed = state.primaryHouseLinkElapsed + elapsed
		if state.primaryHouseLinkElapsed >= 0.5 then
			state.primaryHouseLinkElapsed = 0
			UpdatePrimaryHouseLink()
		end
	end)
	state.primaryHouseLink = link
	state.primaryHouseLinkElapsed = 0
	ZO_PostHookHandler(ZO_WorldMap, "OnShow", UpdatePrimaryHouseLink)
	CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", UpdatePrimaryHouseLink)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "PrimaryHouseLink", EVENT_HOUSING_PRIMARY_RESIDENCE_SET, UpdatePrimaryHouseLink)
	UpdatePrimaryHouseLink()
end


--** Choose mapkey names for houses and special destinations.
local function GetRequestedKeyName(pin, sectionName, icon)
	if IsTamrielWorldMap() and sectionName == "Houses" then
		if icon:find("poi_group_house_unowned.dds", 1, true) then
			return "Unowned Houses"
		elseif icon:find("poi_group_house_owned.dds", 1, true) then
			return "Owned Houses"
		end
	end
	if not pin:IsFastTravelWayShrine() then
		return
	end
	local nodeIndex = pin:GetFastTravelNodeIndex()
	local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
	local zoneId = GetZoneId(zoneIndex)
	if sectionName == "Travel" then
		if ((zoneId == 3 or zoneId == 41) and poiIndex == 46) or (zoneId == 381 and poiIndex == 42) then
			return "The Harborage"
		end
	end
	if IsAurbisMap() and sectionName == "Dungeons" then
		if (zoneId == 1413 and poiIndex == 36) or icon:find("poi_endlessdungeon_", 1, true) then
			return "Infinite Archive"
		end
	end
	-- Special travel nodes can report a separate instance instead of the entrance POI.
	local _, destination = GetFastTravelNodeInfo(nodeIndex)
	destination = string.lower(zo_strformat("<<1>>", destination or ""))
	if sectionName == "Travel" and destination == "the harborage" then
		return "The Harborage"
	end
	if IsAurbisMap() and sectionName == "Dungeons" then
		if destination == "infinite archive" then
			return "Infinite Archive"
		elseif destination == "night market" or destination == "the night market" or destination == "event zone: night market" then
			return "Night Market"
		end
	end
end

--** Build Mapkey sections from the pins currently shown.
local function GetOverviewKeySections()
	local sections = {}
	local byName = {}
	local nativeSymbols = {}
	for sectionIndex = 1, GetNumMapKeySections() do
		for symbolIndex = 1, GetNumMapKeySectionSymbols(sectionIndex) do
			local name, icon, tooltip = GetMapKeySectionSymbolInfo(sectionIndex, symbolIndex)
			if icon and icon ~= "" then
				nativeSymbols[string.lower(icon)] = {
					section = GetMapKeySectionName(sectionIndex),
					name = name,
					tooltip = tooltip,
				}
			end
		end
	end
	for _, pin in pairs(state.pinManager:GetActiveObjects()) do
		if not pin:IsHidden() and pin.backgroundControl and not pin.backgroundControl:IsHidden() then
			local icon = pin.backgroundControl:GetTextureFileName()
			local normalizedIcon = icon and string.lower(icon)
			local native = normalizedIcon and nativeSymbols[normalizedIcon]
			local sectionName
			local name
			local tooltip = ""
			if pin:IsFastTravelWayShrine() or pin:IsPOI() then
				local poiType = pin:GetPOIType()
				if poiType == POI_TYPE_PUBLIC_DUNGEON then
					sectionName = "Public Dungeons"
					name = "Public Dungeon"
				elseif poiType == POI_TYPE_HOUSE then
					sectionName = "Houses"
					local nodeIndex = pin:GetFastTravelNodeIndex()
					if nodeIndex and IsPrimaryHomeNode(nodeIndex) then
						name = "Primary House"
					else
						name = "House"
					end
				elseif poiType == POI_TYPE_WAYSHRINE then
					sectionName = "Travel"
					name = "Wayshrine"
				elseif pin:IsFastTravelWayShrine() then
					local nodeIndex = pin:GetFastTravelNodeIndex()
					local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
					local filter = GetPOIMapFilterOverride(zoneIndex, poiIndex)
					if filter == MAP_FILTER_TRIALS or GetPOIInstanceType(zoneIndex, poiIndex) == INSTANCE_TYPE_RAID then
						sectionName = "Trials"
						name = "Trial"
					elseif filter == MAP_FILTER_ARENAS then
						sectionName = "Arenas"
						name = "Arena"
					else
						sectionName = "Dungeons"
						name = "Dungeon"
					end
				end
			elseif pin:IsUnit() then
				sectionName = "Players"
				name = pin:IsGroup() and "Group Member" or "Player"
			elseif pin:IsQuest() then
				sectionName = "Quests"
				name = "Quest"
			elseif pin:IsMapPing() then
				sectionName = "Map Markers"
				name = "Map Marker"
			end
			if native then
				sectionName = sectionName or native.section
				name = native.name
				tooltip = native.tooltip or ""
			end
			local requestedName = GetRequestedKeyName(pin, sectionName, normalizedIcon or "")
			if requestedName then
				name = requestedName
				tooltip = ""
			end
			if sectionName and normalizedIcon and normalizedIcon ~= "" then
				local section = byName[sectionName]
				if not section then
					section = {name = sectionName, entries = {}, icons = {}}
					byName[sectionName] = section
					table.insert(sections, section)
				end
				if not section.icons[normalizedIcon] then
					section.icons[normalizedIcon] = true
					table.insert(section.entries, {name = name, icon = icon, tooltip = tooltip})
				end
			end
		end
	end
	local order = {
		["Players"]		= 1,
		["Travel"]		= 2,
		["Dungeons"]		= 3,
		["Public Dungeons"]	= 4,
		["Trials"]		= 5,
		["Arenas"]		= 6,
		["Houses"]		= 7,
	}
	-- Sort Mapkey sections by category, then by name.
	table.sort(sections, function(left, right)
		local leftOrder = order[left.name] or 8
		local rightOrder = order[right.name] or 8
		if leftOrder == rightOrder then
			return left.name < right.name
		end
		return leftOrder < rightOrder
	end)
	for _, section in ipairs(sections) do
		-- Sort each Mapkey section's symbols by texture path.
		table.sort(section.entries, function(left, right)
			return left.icon < right.icon
		end)
	end
	return sections
end

--** Rebuild the Tamriel or Aurbis Map Mapkeys when its contents change.
local function RefreshOverviewKey(key)
	if not IsAurbisMap() and not IsTamrielWorldMap() then
		return false
	end
	if state.readingRealmMaps or not key.fragment:IsShowing() then
		return true
	end
	local sections = GetOverviewKeySections()
	local signature = {tostring(GetCurrentMapId())}
	for _, section in ipairs(sections) do
		table.insert(signature, section.name)
		for _, entry in ipairs(section.entries) do
			table.insert(signature, entry.icon)
			table.insert(signature, entry.name)
		end
	end
	signature = table.concat(signature, "\n")
	if not key.dirty and state.overviewKeySignature == signature then
		return true
	end
	state.overviewKeySignature = signature
	key.dirty = false
	key.headerPool:ReleaseAllObjects()
	key.symbolPool:ReleaseAllObjects()
	key.noKeyLabel:SetHidden(#sections > 0)
	key.symbols = {}
	local params = key.symbolParams
	local lastLeftMostSymbol
	for _, section in ipairs(sections) do
		local header = key.headerPool:AcquireObject()
		header:ClearAnchors()
		header:SetText(section.name)
		if lastLeftMostSymbol then
			header:SetAnchor(TOPLEFT, lastLeftMostSymbol, BOTTOMLEFT, -params.SYMBOL_SECTION_OFFSET_X + params.HEADER_SECTION_OFFSET_X, params.BETWEEN_SECTION_PADDING_Y)
		else
			header:SetAnchor(TOPLEFT, nil, TOPLEFT, params.HEADER_SECTION_OFFSET_X)
		end
		local symbolList
		for index, entry in ipairs(section.entries) do
			local symbol = key.symbolPool:AcquireObject()
			symbol:ClearAnchors()
			symbol:SetDimensions(params.SYMBOL_SIZE, params.SYMBOL_SIZE)
			symbol:SetTexture(entry.icon)
			symbol.name = entry.name
			symbol.tooltip = entry.tooltip
			local row = math.floor((index - 1) / params.NUM_SYMBOLS_PER_ROW)
			local column = (index - 1) % params.NUM_SYMBOLS_PER_ROW
			if column == 0 then
				lastLeftMostSymbol = symbol
				symbolList = {}
				table.insert(key.symbols, symbolList)
			end
			local offsetX = params.SYMBOL_SECTION_OFFSET_X + (params.SYMBOL_SIZE + params.SYMBOL_PADDING) * column
			local offsetY = params.SYMBOL_SECTION_OFFSET_Y + (params.SYMBOL_SIZE + params.SYMBOL_PADDING) * row
			symbol:SetAnchor(TOPLEFT, header, BOTTOMLEFT, offsetX - params.HEADER_SECTION_OFFSET_X, offsetY)
			table.insert(symbolList, symbol)
		end
	end
	return true
end

--** Keep the overview Mapkey in step with visible pins.
local function InstallOverviewKey()
	ZO_PreHook(WORLD_MAP_KEY, "RefreshKey", RefreshOverviewKey)
	-- Pin updates can finish after OnWorldMapChanged and while the Key is open
	-- Compare contents before rebuilding to keep tooltips stable
	ZO_PostHookHandler(WORLD_MAP_KEY.control, "OnUpdate", function()
		local now = GetFrameTimeMilliseconds()
		if now >= state.overviewKeyNextUpdate then
			state.overviewKeyNextUpdate = now + 500
			RefreshOverviewKey(WORLD_MAP_KEY)
		end
	end)
	WORLD_MAP_KEY.dirty = true
end

--** More "No Thank You" addon support
--** Connect TMF's house filters to NTY when its house options are present.
local function ConnectNoThankYouMapOptions()
	if not NOTY_Panel or not NOTYOU_OWNED_HOUSES then
		return
	end
	local vars = ZO_SavedVars:NewAccountWide("NO_THANK_YOU_VARS", 2)
	if vars.ownedHouses == nil then
		return
	end
	state.ntyMapSettings = vars
	state.ntyLastMapSettings = {}
	ZO_PreHook("ZO_WorldMap_RefreshWayshrines", SyncNoThankYouMapSettings)
	-- Update NTY when the zone primary-house filter changes.
	ZO_PostHook(WORLD_MAP_FILTERS.pvePanel, "SetPinFilter", function(_, filter, checked)
		if filter == MAP_FILTER_HOUSES and not state.syncingNTY then
			SetNoThankYouMapFilter("ownedHouses")
		end
	end)
	SyncNoThankYouMapSettings()
end

--** Set up TMF's map features once the user enters the game.
local function OnPlayerActivated()
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
	if state.installed then
		return
	end
	state.pinManager = ZO_WorldMap_GetPinManager()
	InstallPinRefreshHooks()
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_COLLECTIBLE_USER_FLAGS_UPDATED, RefreshAfterPrimaryHouseFilterChange)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_HOUSING_PRIMARY_RESIDENCE_SET, RefreshAfterPrimaryHouseFilterChange)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_POI_UPDATED, RefreshAfterPrimaryHouseFilterChange)
	-- Rebuild cached dungeon locations and realm positions after POIs reload.
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_POIS_INITIALIZED, function() state.publicDungeonPOIs = nil state.aurbisGeometry = nil RefreshAfterPrimaryHouseFilterChange() end)
	ZO_PostHook(ZO_WorldMapFilterPanel_Shared, "SetPinFilter", RefreshAfterPrimaryHouseFilterChange)
	InstallPublicDungeonTravel()
	InstallOverviewKey()
	state.installed = true
	ConnectNoThankYouMapOptions()
	InstallAurbisZoom()
	InstallAurbisDetail()
	InstallAurbisRealmDetail()
	InstallAurbisFilters()
	CreateCustomMapFilters()
	--** Keep the filter heading correct for Aurbis's current zoom mode.
	ZO_PostHook(ZO_WorldMapInfoMenuBarLabel, "SetText", function(label, text)
		local filterTitle = zo_strformat(SI_SCENE_FRAGMENT_BAR_TITLE, GetString(SI_MAP_INFO_MODE_FILTERS))
		if text == filterTitle and IsAurbisMultiSelect() then
			label:SetModifyTextType(MODIFY_TEXT_TYPE_NONE)
			label:SetText("FILTERS Zoomed In")
		elseif text ~= "FILTERS Zoomed In" then
			label:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE)
		end
	end)
	ZO_PostHook(ZO_WorldMap_GetPanAndZoom(), "SetCurrentNormalizedZoomInternal", UpdateAurbisZoomFilters)
	ZO_PostHook(ZO_WorldMap_GetPanAndZoom(), "SetTargetNormalizedZoom", UpdateAurbisZoomFilters)
	ZO_PostHook("ZO_CheckButton_SetChecked", UpdateFilterColor)
	ZO_PostHook("ZO_CheckButton_SetUnchecked", UpdateFilterColor)
	HookPrimaryHouseFilter()

--[[ Settings Menu For Future Upgrades -- Disabled for now ]]--
--[[	CreateSettingsButton()  ]]--

	CreatePrimaryHouseLink()
	CreateGuildHallControls()
	WORLD_MAP_INFO:SelectTab(state.savedVariables.lastMapTab)
	-- Remember the map tab when closing or reloading the UI.
	local function SaveMapTab()
		local selectedTab = WORLD_MAP_INFO.modeBar:GetLastFragment()
		if selectedTab then
			state.savedVariables.lastMapTab = selectedTab
		end
	end
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "MapTab", EVENT_PLAYER_DEACTIVATED, SaveMapTab)
	-- Restore the saved tab, using Filters until the user chooses another tab.
	WORLD_MAP_SCENE:RegisterCallback("StateChange", function(_, newState)
		if newState == SCENE_SHOWING then
			WORLD_MAP_INFO:SelectTab(state.savedVariables.lastMapTab)
		elseif newState == SCENE_HIDING then
			SaveMapTab()
		end
		UpdatePrimaryHouseLink()
		UpdateGuildHallLink()

--[[ Settings Menu For Future Upgrades -- Disabled for now ]]--
--[[		UpdateSettingsButtonVisibility()  ]]--

	end)
	RefreshPins()
end

--** Tell LibGPS when a user choses the displayed map.
local function MarkCurrentMapAsPlayerSelect()
	LibGPS3:SetPlayerChoseCurrentMap()
end

--[[ Settings Menu For Future Upgrades -- Disabled for now ]]--
--[[
-- ** When Button Link is used from the Settings Menu, it Opens Tamriel Map Filters Tab
local function OpenMainTamrielMap()
	ZO_WorldMap_ShowWorldMap()
	local selectMapAttempts = 0
	local stableMapChecks = 0
	--** Keep selecting Tamriel until it stays open, then show its filters.
	local function EnsureTamrielMapIsSelected()
		selectMapAttempts = selectMapAttempts + 1

		if GetCurrentMapId() == TAMRIEL_MAP_ID then
			MarkCurrentMapAsPlayerSelect()
			stableMapChecks = stableMapChecks + 1
		else
			stableMapChecks = 0
			SetMapToMapId(TAMRIEL_MAP_ID)
			CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
		end

		if stableMapChecks >= 3 then
			RefreshPins()
			WORLD_MAP_INFO:SelectTab(SI_MAP_INFO_MODE_FILTERS)
			return
		end

		if selectMapAttempts < 15 then
			zo_callLater(EnsureTamrielMapIsSelected, 200)
		end
	end
	zo_callLater(EnsureTamrielMapIsSelected, 200)
end
]]--

--[[ Settings Menu For Future Upgrades -- Disabled for now ]]--
--[[
--** Build the addon settings panel and its map-opening button.
local function BuildSettingsMenu()
	local panelData = {
		type			= "panel",
		name			= ADDON_NAME,
		displayName		= ADDON_DISPLAY_NAME,
		author			= ADDON_AUTHOR,
		version			= ADDON_VERSION,
		registerForRefresh	= true,
		registerForDefaults	= true,
	}
	local optionsData = {
		{
			type		= "description",
			text		= "Show or hide houses on Tamriel and zone maps. Aurbis shows only your Primary House.",
			width		= "full",
		},
		{
			type		= "button",
			name		= "Open Tamriel Map Filters",
			tooltip		= "Open the main Tamriel map with the Filters tab selected.",
			func		= OpenMainTamrielMap,
			width		= "half",
		},
	}
	state.settingsPanel = LibAddonMenu2:RegisterAddonPanel("TamrielMapFiltersSettingsPanel", panelData)
	LibAddonMenu2:RegisterOptionControls("TamrielMapFiltersSettingsPanel", optionsData)
end
]]--

--** Load accountwide settings for server the user is on.
local function InitializeSavedVariables()
	local server = GetWorldName()
	local account = GetDisplayName()
	local saved = _G[SAVED_VARIABLES_NAME]
	local previous = saved and saved.Default

	-- Assign the old shared settings to the first server used after updating.
	if previous and previous[account] then
		saved[server] = saved[server] or {}
		if not saved[server][account] then
			saved[server][account] = previous[account]
			previous[account] = nil
		end
	end

	state.savedVariables = ZO_SavedVars:NewAccountWide(
		SAVED_VARIABLES_NAME, 1, nil, defaults, server, account
	)
end

--** Load TMF's settings and wait for the player to enter the game.
local function OnAddonLoaded(eventCode, addonName)
	if addonName ~= ADDON_NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, eventCode)
	InitializeSavedVariables()

--[[ Settings Menu For Future Upgrades -- Disabled for now ]]--
--[[	BuildSettingsMenu()   ]]--

	EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
