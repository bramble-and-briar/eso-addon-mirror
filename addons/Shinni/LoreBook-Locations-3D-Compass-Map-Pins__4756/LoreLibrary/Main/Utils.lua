
function LoreLibrary.GetPlayer3DPosition()
	local _, worldX, worldZ, worldY = GetUnitRawWorldPosition("player")
	return worldX / 100, worldY / 100, worldZ / 100
end

-- zone of the viewed map, not necessarily the player's zone
function LoreLibrary.GetViewedZoneId()
	return GetZoneId(GetCurrentMapZoneIndex())
end

-- zone the player is in
function LoreLibrary.GetPlayerZoneId()
	return GetZoneId(GetUnitZoneIndex("player"))
end

-- returns nil if the title can't be resolved
function LoreLibrary.GetBookTitle(bookId)
	local categoryIndex, collectionIndex, bookIndex = GetLoreBookIndicesFromBookId(bookId)
	if not categoryIndex then return nil end
	return GetLoreBookInfo(categoryIndex, collectionIndex, bookIndex)
end

-- |t icon markup of the pin type in its |c tint color. size may be a number or a string like "100%".
function LoreLibrary.GetColoredPinIcon(pinTypeId, size)
	local layout = LoreLibrary.mapPinLayout[pinTypeId]
	local tint = layout.tint or ZO_ColorDef:New(1, 1, 1)
	return tint:Colorize(string.format("|t%s:%s:%s:inheritcolor|t", size, size, layout.texture))
end

local SHOW_ON_MAP_POLL_INTERVAL_MS = 16 -- roughly one frame
local SHOW_ON_MAP_POLL_TIMEOUT_S = 2 -- pan anyway after this

-- After SetMapById the pan and zoom bounds can still belong to the previous map,
-- even when pendingInitializeMap is false. So poll the readiness check of
-- CanInitializeMap every frame and pan once it passes, or after the timeout.
local function IsWorldMapReadyToPanTo()
	local panAndZoom = ZO_WorldMap_GetPanAndZoom()
	return not panAndZoom.pendingInitializeMap
		and ZO_WorldMapContainer1 and ZO_WorldMapContainer1:IsTextureLoaded() and not ZO_WorldMapContainer1:IsHidden()
end

local function PanWhenMapIsReady(normalizedX, normalizedY, deadlineS)
	if IsWorldMapReadyToPanTo() or GetFrameTimeSeconds() >= deadlineS then
		ZO_WorldMap_PanToNormalizedPosition(normalizedX, normalizedY)
		return
	end
	zo_callLater(function()
		PanWhenMapIsReady(normalizedX, normalizedY, deadlineS)
	end, SHOW_ON_MAP_POLL_INTERVAL_MS)
end

local AURBIS_MAP_ID = 439

-- fallback for locations without a usable map
function LoreLibrary.ShowAurbisMap()
	WORLD_MAP_MANAGER:SetMapById(AURBIS_MAP_ID)
	ZO_WorldMap_ShowWorldMap()
end

function LoreLibrary.ShowLocationOnMap(location)
	if not location then return end
	if location.mapId <= 0 then
		LoreLibrary.ShowAurbisMap()
		return
	end

	-- otherwise SetMapById may not report SET_MAP_RESULT_MAP_CHANGED
	SetMapToPlayerLocation()
	WORLD_MAP_MANAGER:SetMapById(location.mapId)

	local normalizedX, normalizedY = GetNormalizedWorldPosition(location.zoneId, location.worldX * 100, location.worldZ * 100, location.worldY * 100)
	ZO_WorldMap_ShowWorldMap()

	ZO_WorldMap_GetGamepadMap():StopMotion()
	PanWhenMapIsReady(normalizedX, normalizedY, GetFrameTimeSeconds() + SHOW_ON_MAP_POLL_TIMEOUT_S)
end
