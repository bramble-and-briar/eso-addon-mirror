local themeName = "AccurateWorldMap"


_G[ themeName ] = {
   name = themeName,
   displayName = GetString(ACCURATEWORLDMAP_DISPLAY_NAME),
   author = "|C2774B3TheMrPancake|r, |C42ffbdVylaera|r, |C8587FFThal-J|r(EU) & |C7851A9Xiokro|r",
   version = 2606160000, -- affects saved variables
   slashCommand = "/accurateworldmap",
   website = "https://www.esoui.com/downloads/info3377-AccurateWorldMap.html",
   prefix = "AccurateWorldMap",
   dependencies = { LibMapThemer_Core },
   maps = { },
   renames = { },
   mapDescriptions = { },
   overrides = { },
   callbacks = { },
   options = {
      --fontName = "Univers67",
      --fontColor = { 1.0, 1.0, 1.0, 1.0, },
      --fontSize = 18,
      blobFadeStart = 0.05,
      blobFadeEnd = 0.15,
      blobNames = true,
      oceanBlobNames = true,
      zoneBlobNames = true,
      renames = true,
      mapDescriptions = true,
      -- hoverFadeEffect = true,
      storyIndexes = false,
      disablePoiGlow = false,
      extensionsEnabled = true,
      showAllPois = false,
      pois = {
         majorSettlements = false,
         guildShrines = false,
      },
   },
   ["IsRenamesEnabled"] = function ( self )
      return self:GetOptions().renames
   end,
   ["IsMapDescriptionsEnabled"] = function ( self )
      return self:GetOptions().mapDescriptions
   end,
   zoneColors = { 0, 1, 0, 1 }
}

local theme = _G[ themeName ]
local prefix = theme.prefix
local maps = theme.maps
local renames = theme.renames
local mapDescriptions = theme.mapDescriptions
local overrides = theme.overrides
local callbacks = theme.callbacks
local libzone = LibZone

local panAndZoomGlobal = themeName .. "_PanAndZoom"
theme.setup = function( self )
   _G[ panAndZoomGlobal ] = ZO_WorldMap_GetPanAndZoom()

   local mapWidth, mapHeight = ZO_WorldMapContainer:GetDimensions()
   local mapDescPaddingAmount = mapWidth * 0.11
   ZO_WorldMapMouseOverDescription:SetFont("ZoFontGameLargeBold")
   ZO_WorldMapMouseOverDescription:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
   ZO_WorldMapMouseOverDescription:ClearAnchors()
   ZO_WorldMapMouseOverDescription:SetAnchor(TOPLEFT, ZO_WorldMapMouseoverName, BOTTOMLEFT, mapDescPaddingAmount, 2)
   ZO_WorldMapMouseOverDescription:SetAnchor(TOPRIGHT, ZO_WorldMapMouseoverName, BOTTOMRIGHT, -(mapDescPaddingAmount), 4)
   ZO_WorldMapContainerRaggedEdge:SetHidden(not IsInGamepadPreferredMode())
end

local function GetTamrielPinPosition( self, x, y )
   local map = self:GetCurrentMap()
   if map and map:IsMapTamriel() then
      return self:GetFixedGlobalCoordinates( 16, x, y )
   end
   return x, y
end

overrides[ "ZO_WorldMapPins_Manager.CreatePin" ] = function( self, output, pinManager, pinType, pinTag, xLoc, yLoc )
   local pin = output[1]
   if pin and ZO_MapPin.KILL_LOCATION_PIN_TYPES[ pinType ] then
      local x, y = GetTamrielPinPosition( self, xLoc, yLoc )
      pin:SetOriginalPosition( x, y )
      pin:SetLocation( x, y )
   end
   return output
end

local rawMinZoom, rawMaxZoom
overrides[ panAndZoomGlobal .. ".GetZoomMinMax" ] = function( self, output, panAndZoom )
   local minZoom, maxZoom = output[1], output[2]
   rawMinZoom, rawMaxZoom = minZoom, maxZoom

   local map = self:GetCurrentMap()
   if map and map:IsMapTamriel() then
      local startZoom = minZoom + self:GetOptions().blobFadeStart * ( maxZoom - minZoom )
      output[1] = ( startZoom - 0.15 * maxZoom ) / 0.85
   end
   return output
end

local BLOB_NAME_COLOR = { 0.247, 0.204, 0.157, 1 }
overrides[ "ZO_WorldMapManager.UpdateBlobs" ] = function( self, output, manager )
   for _, label in manager.blobNameLabelControlPool:ActiveObjectIterator() do
      if not label.awmStyled then
         label.awmStyled = true
         label:SetColor( unpack( BLOB_NAME_COLOR ) )
         label.shadowLabel:SetHidden( true )
      end
   end

   local map = self:GetCurrentMap()
   if map and map:IsMapTamriel() and manager.blobNamesVisible then
      local panAndZoom = ZO_WorldMap_GetPanAndZoom()
      panAndZoom:GetZoomMinMax()
      local minZoom, maxZoom = rawMinZoom, rawMaxZoom
      if not minZoom then return output end
      local options = self:GetOptions()
      local zoom = zo_percentBetween( minZoom, maxZoom, panAndZoom:GetCurrentCurvedZoom() )
      local fade = zo_clamp( zo_percentBetween( options.blobFadeStart, options.blobFadeEnd, zoom ), 0, 1 )
      local alpha = ( 0.2 + 0.8 * fade ) * manager.blobNameLabelFadeProgress
      for _, label in manager.blobNameLabelControlPool:ActiveObjectIterator() do
         label:SetAlpha( alpha )
      end
   end
   return output
end


overrides[ "GetMapBlobNameInfo" ] = function( self, output, blobIndex )
   output = LibMapThemer_Overrides.overrides[ "GetMapBlobNameInfo" ]( self, output, blobIndex )
   local map = self:GetCurrentMap()
   local blob = map and map:IsMapTamriel() and maps[ 27 ].blobs[ blobIndex ]
   if not blob then return output end

   local options = self:GetOptions()
   if options.extensionsEnabled then
      output[ 2 ] = blob.extXN or output[ 2 ]
      output[ 3 ] = blob.extYN or output[ 3 ]
   end

   local zone = options.storyIndexes and output[ 1 ] ~= "" and blob.zoneId and map:GetZoneById( blob.zoneId )
   local tag = zone and zone:GetFactionAndStoryIndex()
   if tag then
      output[ 1 ] = zo_strformat( SI_ZONE_NAME, output[ 1 ] ) .. "\n" .. tag
   end
   return output
end

overrides[ "GetFastTravelNodeInfo" ] = function ( self, output, nodeIndex )
   output[ 2 ] = self:GetRename( output[2] ) or output[2]
   if self:GetOptions().disablePoiGlow then output[6] = nil end
   local map = self:GetCurrentMap()
   if map and map:IsMapTamriel() then
      local poi = map:GetPoiById( nodeIndex ) -- can be nil
      if poi and poi:GetLocation() then
         local xN, yN = poi:GetLocation()
         if xN ~= nil and yN ~= nil then
            output[ 3 ], output[ 4 ] = xN, yN
         else
            output[ 3 ], output[ 4 ] = self:GetFixedGlobalCoordinates( self:GetGlobalCoordinates( nodeIndex ) )
         end
      else
         output[ 3 ], output[ 4 ] = self:GetFixedGlobalCoordinates( self:GetGlobalCoordinates( nodeIndex ) )
      end
      if output[7] == POI_TYPE_WAYSHRINE then
         if poi then
            output[8] = poi:IsEnabled()
         elseif GetFastTravelNodeMapPriority( nodeIndex ) == 0 then
            output[8] = false
         end
      end
      if poi then
         output[ 2 ] = poi:GetRename() or output[2]
      end
   end
   -- 1      2     3            4            5     6         7        8
   -- known, name, normalizedX, normalizedY, icon, glowIcon, poiType, isLocatedInCurrentMap
   return output
end

-- https://github.com/esoui/esoui/blob/990654b6b54471de5bcdc576b163895518882510/esoui/ingame/map/worldmap.lua#L2331
overrides[ "GetFastTravelNodeMapPriority" ] = function( self, output, nodeIndex )
   local map = self:GetCurrentMap()
   if map and map:IsMapTamriel() then
      local poi = map:GetPoiById( nodeIndex )
      if poi then
         local options = self:GetOptions()
         if (poi:IsMajorSettlement() and options and options.pois.majorSettlements)
         or (poi:IsGuildShrine() and options and options.pois.guildShrines) then
            output[1] = nil
         end
      end
   end
   return output
end

-- quadratic equation fit to selected quest point data. it's still pretty innacurate but whatever.
-- I hoped that a bounding box -> bounding box transform would be better, but the terrain between the two maps is quite different
-- I should revisit this in future and try again.
local function TransformAurbisCoords(x, y)
    local newX = -0.181551 * x * x + 1.131831 * x - 0.003232
    local newY = 0.432271 * y * y + 0.472330 * y + 0.143525
    return newX, newY
end

overrides["WORLD_MAP_QUEST_BREADCRUMBS.AddQuestConditionPosition"] = function(self, output, _self, conditionData, positionData)
   local map = self:GetCurrentMap()
   if map and positionData and positionData.xLoc and positionData.yLoc then
      local isTamriel = map:IsMapTamriel()
      local isAurbis = map:IsMapAurbis()
      if isTamriel or isAurbis then
         local _, _, _, _, _, _, mapId = GetMapMouseoverInfo(positionData.xLoc, positionData.yLoc)
         if mapId then
            local x, y = self:GetFixedGlobalCoordinates(mapId, positionData.xLoc, positionData.yLoc)
            if isAurbis then
               local mapFromId = map:GetZoneById(mapId)
               if mapFromId and mapId ~= 27 then
                  local xN, yN, widthX, heightY = mapFromId:GetBounds()
                  positionData.xLoc, positionData.yLoc = xN + widthX / 2, yN + heightY / 2
               elseif mapId == 27 then
                  positionData.xLoc, positionData.yLoc = TransformAurbisCoords(x, y)
               end
            elseif x and y then
               positionData.xLoc, positionData.yLoc = x, y
            end
         end
      end
   end
   return output
end

overrides[ "GetMapPlayerPosition" ] = function( self, output, unitTag )
   local playerMapId = self:GetPlayerMapIdFromUnitTag( unitTag )
   local map = self:GetCurrentMap()

   if map and map:IsMapTamriel() then
      local zoneId = GetUnitWorldPosition( unitTag )
      local pinX, pinY
      local walkZoneId = zoneId
      for _i = 1, 3 do
         if not walkZoneId or walkZoneId <= 0 or walkZoneId == 2 then break end

         local geoParentId = libzone:GetZoneGeographicalParentZoneId( walkZoneId )
         local pinParentId, pinParentIndex, poiIndex, isValidPin = libzone:GetZoneMapPinInfo( walkZoneId, geoParentId )
         if isValidPin then
            local x, y = GetPOIMapInfo( pinParentIndex, poiIndex )
            if x and y and ( x ~= 0 or y ~= 0 ) then
               if pinParentId == 2 then
                  pinX, pinY = x, y
               else
                  local pinMapId = GetMapIdByZoneId( pinParentId )
                  pinX, pinY = self:GetFixedGlobalCoordinates( pinMapId, x, y )
               end
               if pinX and pinY then
                  break
               end
            end
         end

         if not geoParentId or geoParentId == walkZoneId then break end
         walkZoneId = geoParentId
      end

      if pinX and pinY then
         output[1], output[2] = pinX, pinY
         output[4] = true
         return output
      end

      output[1], output[2] = self:GetFixedGlobalCoordinates( playerMapId, output[1], output[2] )
   end

   if playerMapId == 108 then -- show player in eyevea
      output[4] = true
   end

   if map and map:IsMapAurbis() then
      local _, _, _, _, _, _, mapId = GetMapMouseoverInfo(output[1], output[2])
      local mapFromId = map:GetZoneById(mapId)

      if mapFromId and mapId ~= 27 then
         local xN, yN, widthX, heightY = mapFromId:GetBounds()
         output[1], output[2] = xN + widthX / 2, yN + heightY / 2
         return output
      elseif mapId == 27 then
         local x, y = self:GetFixedGlobalCoordinates(mapId, output[1], output[2])
         output[1], output[2] = TransformAurbisCoords(x, y)
         return output
      end
   end

   -- 1            2            3          4
   -- normalizedX, normalizedY, direction, isShownInCurrentMap
   return output
end

-- Aurbis --
maps[ 439 ] = {
   zones = { },
   customMaxZoom = 6,
   tilePath = prefix.."/tiles/aurbis/Aurbis_",
   disableZoneNames = true,
}

-- Tamriel --
maps[ 27 ] = {
   pois = { },
   zones = { },
   tilePath = prefix.."/tiles/tamriel/Tamriel_",
   extension = { -- Eltheric ocean on left side
      left = {
         tilesWide = 1,
         tilePath = prefix.."/tiles/tamriel/Eltheric_",
      }
   },
   disableZoneNames = true,
   ["IsBlobNamesEnabled"] = function ( self, category )
      local options = self:GetOptions()
      if category == "ocean" then return options.oceanBlobNames end
      if category == "zone" then return options.zoneBlobNames end
      return options.blobNames
   end,
   blobs = {
      { name = GetString(ACCURATEWORLDMAP_BLOB_ABECEAN_SEA),    xN = 0.15, yN = 0.53, widthN = 0.10, scale = 3.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_SEA_OF_GHOSTS),  xN = 0.51, yN = 0.14, widthN = 0.12, scale = 5.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_ELTHERIC_OCEAN), xN = 0.06, yN = 0.488, extXN = 0.0, extYN = 0.46, widthN = 0.08, scale = 5.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_ILIAC_BAY),      xN = 0.204, yN = 0.347, widthN = 0.06, scale = 2.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_INNER_SEA),      xN = 0.766, yN = 0.397, widthN = 0.06, scale = 2.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_PADOMAIC_OCEAN), xN = 0.94, yN = 0.55, widthN = 0.10, scale = 5.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_NIBENAY_BAY),    xN = 0.618, yN = 0.547, widthN = 0.03, scale = 2.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_TOPAL_BAY),      xN = 0.616, yN = 0.698, widthN = 0.03, scale = 2.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_SOUTHERN_SEA),   xN = 0.357, yN = 0.756, widthN = 0.15, scale = 5.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_AZURIAN_SEA),    xN = -0.10, yN = 0.50, extXN = -0.16, extYN = 0.32, widthN = 0.08, scale = 3.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_GREAT_BAY),      xN = 0.295, yN = 0.232, widthN = 0.06, scale = 2.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_GREAT_DIVIDE),   xN = 0.509, yN = 0.732, widthN = 0.02, scale = 1.5, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_SEA_OF_PEARLS),  xN = 0.07, yN = 0.61, extXN = -0.04, extYN = 0.577, widthN = 0.08, scale = 3.0, category = "ocean" },
      { name = GetString(ACCURATEWORLDMAP_BLOB_BLUE_DIVIDE),    xN = 0.317, yN = 0.588, widthN = 0.03, scale = 2.0, category = "ocean" },
   },
}

-- Imperial City --
maps[ 660 ] = {
   zones = { },
   tileOverrides = {
      [1] = prefix.."/tiles/imperialcity/ImperialCity_1.dds",
   },
}

-- Daggerfall Covenant --
mapDescriptions[ 201 ]  = GetString(ACCURATEWORLDMAP_DESC_201)
mapDescriptions[ 227 ]  = GetString(ACCURATEWORLDMAP_DESC_227)
mapDescriptions[ 1 ]    = GetString(ACCURATEWORLDMAP_DESC_1)
mapDescriptions[ 12 ]   = GetString(ACCURATEWORLDMAP_DESC_12)
mapDescriptions[ 10 ]   = GetString(ACCURATEWORLDMAP_DESC_10)
mapDescriptions[ 30 ]   = GetString(ACCURATEWORLDMAP_DESC_30)
mapDescriptions[ 20 ]   = GetString(ACCURATEWORLDMAP_DESC_20)

-- Ebonheart Pact --
mapDescriptions[ 74]    = GetString(ACCURATEWORLDMAP_DESC_74)
mapDescriptions[ 75 ]   = GetString(ACCURATEWORLDMAP_DESC_75)
mapDescriptions[ 7 ]    = GetString(ACCURATEWORLDMAP_DESC_7)
mapDescriptions[ 13 ]   = GetString(ACCURATEWORLDMAP_DESC_13)
mapDescriptions[ 26 ]   = GetString(ACCURATEWORLDMAP_DESC_26)
mapDescriptions[ 61 ]   = GetString(ACCURATEWORLDMAP_DESC_61)
mapDescriptions[ 125 ]  = GetString(ACCURATEWORLDMAP_DESC_125)

-- Aldmeri Dominion --
mapDescriptions[ 258 ]  = GetString(ACCURATEWORLDMAP_DESC_258)
mapDescriptions[ 143 ]  = GetString(ACCURATEWORLDMAP_DESC_143)
mapDescriptions[ 9 ]    = GetString(ACCURATEWORLDMAP_DESC_9)
mapDescriptions[ 300 ]  = GetString(ACCURATEWORLDMAP_DESC_300)
mapDescriptions[ 22 ]   = GetString(ACCURATEWORLDMAP_DESC_22)
mapDescriptions[ 256 ]  = GetString(ACCURATEWORLDMAP_DESC_256)

-- Islands --
mapDescriptions[ 2143 ] = GetString(ACCURATEWORLDMAP_DESC_2143)
mapDescriptions[ 1864 ] = GetString(ACCURATEWORLDMAP_DESC_1864)
mapDescriptions[ 415 ]  = GetString(ACCURATEWORLDMAP_DESC_415)
mapDescriptions[ 108 ]  = GetString(ACCURATEWORLDMAP_DESC_108)

-- Misc --
mapDescriptions[ 439 ]  = GetString(ACCURATEWORLDMAP_DESC_439)
mapDescriptions[ 27 ]   = GetString(ACCURATEWORLDMAP_DESC_27)
mapDescriptions[ 255 ]  = GetString(ACCURATEWORLDMAP_DESC_255)
mapDescriptions[ 16 ]   = GetString(ACCURATEWORLDMAP_DESC_16)
mapDescriptions[ 2847 ] = GetString(ACCURATEWORLDMAP_DESC_2847)

mapDescriptions[ 103 ]  = GetString(ACCURATEWORLDMAP_DESC_103)
mapDescriptions[ 1552 ] = GetString(ACCURATEWORLDMAP_DESC_1552)
mapDescriptions[ 1997 ] = GetString(ACCURATEWORLDMAP_DESC_1997)
renames[ 1737 ] = GetString(ACCURATEWORLDMAP_RENAME_1737)
mapDescriptions[ 1737 ] = GetString(ACCURATEWORLDMAP_DESC_1737)
mapDescriptions[ 1325 ] = GetString(ACCURATEWORLDMAP_DESC_1325)
mapDescriptions[ 2164 ] = GetString(ACCURATEWORLDMAP_DESC_2164)


-- Chapters
mapDescriptions[ 1060 ] = GetString(ACCURATEWORLDMAP_DESC_1060)
renames[ 1349 ] = GetString(ACCURATEWORLDMAP_RENAME_1349)
mapDescriptions[ 1349 ] = GetString(ACCURATEWORLDMAP_DESC_1349)
mapDescriptions[ 1429 ] = GetString(ACCURATEWORLDMAP_DESC_1429)
renames[ 1555 ] = GetString(ACCURATEWORLDMAP_RENAME_1555)
mapDescriptions[ 1555 ] = GetString(ACCURATEWORLDMAP_DESC_1555)
mapDescriptions[ 1684 ] = GetString(ACCURATEWORLDMAP_DESC_1684)
mapDescriptions[ 1719 ] = GetString(ACCURATEWORLDMAP_DESC_1719)
mapDescriptions[ 1782 ] = GetString(ACCURATEWORLDMAP_DESC_1782)
mapDescriptions[ 1887 ] = GetString(ACCURATEWORLDMAP_DESC_1887)
mapDescriptions[ 2114 ] = GetString(ACCURATEWORLDMAP_DESC_2114)
renames[ 2274 ] = GetString(ACCURATEWORLDMAP_RENAME_2274)
mapDescriptions[ 2274 ] = GetString(ACCURATEWORLDMAP_DESC_2274)
mapDescriptions[ 2275 ] = GetString(ACCURATEWORLDMAP_DESC_2275)
mapDescriptions[ 2427 ] = GetString(ACCURATEWORLDMAP_DESC_2427)
mapDescriptions[ 2603 ] = GetString(ACCURATEWORLDMAP_DESC_2603)

-- DLC --
mapDescriptions[ 1126 ] = GetString(ACCURATEWORLDMAP_DESC_1126)
mapDescriptions[ 667 ]  = GetString(ACCURATEWORLDMAP_DESC_667)
mapDescriptions[ 994 ]  = GetString(ACCURATEWORLDMAP_DESC_994)
mapDescriptions[ 1006 ] = GetString(ACCURATEWORLDMAP_DESC_1006)
mapDescriptions[ 1313 ] = GetString(ACCURATEWORLDMAP_DESC_1313)
mapDescriptions[ 1484 ] = GetString(ACCURATEWORLDMAP_DESC_1484)
renames[ 1654 ] = GetString(ACCURATEWORLDMAP_RENAME_1654)
mapDescriptions[ 1654 ] = GetString(ACCURATEWORLDMAP_DESC_1654)
mapDescriptions[ 1814 ] = GetString(ACCURATEWORLDMAP_DESC_1814)
mapDescriptions[ 2021 ] = GetString(ACCURATEWORLDMAP_DESC_2021)
mapDescriptions[ 2119 ] = GetString(ACCURATEWORLDMAP_DESC_2119)
mapDescriptions[ 2212 ] = GetString(ACCURATEWORLDMAP_DESC_2212)


local tamriel = maps[27]
local tamrielPois = tamriel.pois

tamrielPois[215] = { xN = 0.1525, yN = 0.5607, disabled = false, name = GetString(ACCURATEWORLDMAP_POI_215), majorSettlement = true } -- Eyevea Wayshrine
tamrielPois[221] = { xN = 0.36, yN = 0.27, disabled = false, name = GetString(ACCURATEWORLDMAP_POI_221), majorSettlement = true } -- The Earth Forge Wayshrine
tamrielPois[602] = { xN = 0.3202, yN = 0.5468, disabled = false, majorSettlement = true } -- Stirk Wayshrine

tamrielPois[210] = { disabled = true } -- harborage DC
tamrielPois[211] = { disabled = true } -- harborage
tamrielPois[212] = { disabled = true } -- harborage

tamrielPois[424] = { xN = 0.432, yN = 0.146 } -- Icereach Dungeon
tamrielPois[434] = { xN = 0.438, yN = 0.173 } -- Kyne's Aegis Trial
tamrielPois[521] = { xN = 0.077, yN = 0.567 } -- Graven Deep Dungeon
tamrielPois[520] = { xN = 0.054, yN = 0.568 } -- Earthen Root Enclave Dungeon
tamrielPois[488] = { xN = 0.025, yN = 0.547 } -- Dreadsail Reef Trial
tamrielPois[364] = { xN = 0.180, yN = 0.622 } -- Cloudrest Trial
tamrielPois[534] = { xN = 0.854, yN = 0.450 } -- Sanity's Edge Trial
tamrielPois[247] = { xN = 0.563, yN = 0.455 } -- White Gold Tower Dungeon
tamrielPois[236] = { xN = 0.563, yN = 0.448 } -- Imperial City Prison Dungeon

-------------------------------------------------------------------------------------------------------------------------------------------------
---- Daggerfall Covenant -------- Daggerfall Covenant -------- Daggerfall Covenant -------- Daggerfall Covenant -------- Daggerfall Covenant ----
-------------------------------------------------------------------------------------------------------------------------------------------------

-----------------
-- Stros M'kai --
-----------------
tamrielPois[138] = { majorSettlement = true, guildShrine = true, }  -- Port Hunding Wayshrine

-------------
-- Betnikh --
-------------
tamrielPois[181] = { majorSettlement = true, guildShrine = true }   -- Stonetooth Wayshrine

---------------
-- Glenumbra --
---------------
tamrielPois[1]   = { guildShrine = true, }                          -- Wyrd Tree Wayshrine
tamrielPois[2]   = { majorSettlement = true, }                      -- Aldcroft Wayshrine
tamrielPois[6]   = { guildShrine = true, }                          -- Lionguard Redoubt Wayshrine
tamrielPois[7]   = { majorSettlement = true, }                      -- Crosswyrch Wayshrine
tamrielPois[62]  = { majorSettlement = true, guildShrine = true }   -- Daggerfall Wayshrine

----------------
-- Stormhaven --
----------------
tamrielPois[14]  = { majorSettlement = true, guildShrine = true, }  -- Koeglin Village Wayshrine
tamrielPois[15]  = { majorSettlement = true, }                      -- Alcaire Castle Wayshrine
tamrielPois[16]  = { guildShrine = true, }                          -- Firebrand Keep Wayshrine
tamrielPois[22]  = { majorSettlement = true, }                      -- Wind Keep Wayshrine
tamrielPois[56]  = { majorSettlement = true, guildShrine = true, }  -- Wayrest Wayshrine

----------------
-- Rivenspire --
----------------
tamrielPois[9]   = { guildShrine = true }                           -- Oldgate Wayshrine
tamrielPois[10]  = { majorSettlement = true, }                      -- Crestshade Wayshrine
tamrielPois[55]  = { majorSettlement = true, guildShrine = true, }  -- Shornhelm Wayshrine
tamrielPois[82]  = { majorSettlement = true, }                      -- Northpoint Wayshrine
tamrielPois[84]  = { majorSettlement = true, guildShrine = true, }  -- Hoarfrost Downs Wayshrine

----------------
-- The Alik'r --
----------------
tamrielPois[42]  = { guildShrine = true, }                          -- Morwha's Bounty Wayshrine
tamrielPois[43]  = { majorSettlement = true, guildShrine = true, }  -- Sentinel Wayshrine
tamrielPois[44]  = { majorSettlement = true, guildShrine = true, }  -- Bergama Wayshrine
tamrielPois[46]  = { majorSettlement = true, }                      -- Satakalaam Wayshrine

---------------
-- Bangkorai --
---------------
tamrielPois[33]  = { majorSettlement = true, } -- Evermore Wayshrine
tamrielPois[36]  = { guildShrine = true, } -- Bangkorai Pass Wayshrine
tamrielPois[38]  = { majorSettlement = true, guildShrine = true, } -- Hallin's Stand Wayshrine
tamrielPois[204] = { guildShrine = true, } -- Eastern Evermore Wayshrine

------------------------------------------------------------------------------------------------------------------------------------------------------------
---- Aldmeri Dominion -------- Aldmeri Dominion -------- Aldmeri Dominion -------- Aldmeri Dominion -------- Aldmeri Dominion -------- Aldmeri Dominion ----
------------------------------------------------------------------------------------------------------------------------------------------------------------

-----------------------
-- Khenarthi's Roost --
-----------------------
tamrielPois[142] = { majorSettlement = true, } -- Mistral Wayshrine

-------------
-- Auridon --
-------------
tamrielPois[121] = { majorSettlement = true, guildShrine = true, }  -- Skywatch Wayshrine
tamrielPois[175] = { majorSettlement = true, guildShrine = true, }  -- Firsthold Wayshrine
tamrielPois[176] = { majorSettlement = true, }                      -- Mathiisen Wayshrine
tamrielPois[177] = { majorSettlement = true, guildShrine = true, }  -- Vulkhel Guard Wayshrine

---------------
-- Grahtwood --
---------------
tamrielPois[164] = { majorSettlement = true, }                      -- Gilvardale Wayshrine
tamrielPois[165] = { majorSettlement = true, }                      -- Haven Wayshrine
tamrielPois[166] = { majorSettlement = true, }                      -- Redfur Trading Post Wayshrine
tamrielPois[167] = { majorSettlement = true, guildShrine = true, }  -- Southpoint Wayshrine
tamrielPois[168] = { majorSettlement = true, guildShrine = true, }  -- Cormount Wayshrine
tamrielPois[214] = { majorSettlement = true, guildShrine = true, }  -- Elden Root Wayshrine

----------------
-- Greenshade --
----------------
tamrielPois[143] = { majorSettlement = true, guildShrine = true, }  -- Marbruk Wayshrine
tamrielPois[147] = { majorSettlement = true, guildShrine = true, }  -- Greenheart Wayshrine
tamrielPois[151] = { majorSettlement = true, guildShrine = true, }  -- Verrant Morass Wayshrine
tamrielPois[152] = { majorSettlement = true, }                      -- Woodhearth Wayshrine

-----------------
-- Malabal Tor --
-----------------
tamrielPois[100] = { majorSettlement = true, }                      -- Vulkwasten Wayshrine
tamrielPois[101] = { guildShrine = true, }                          -- Dra'bul Wayshrine
tamrielPois[102] = { majorSettlement = true, }                      -- Vely Harbour Wayshrine
tamrielPois[106] = { majorSettlement = true, guildShrine = true, } -- Baandari Trading Post Wayshrine    name = "Baandari Trading Post Wayshrine",
tamrielPois[107] = { majorSettlement = true, guildShrine = true, }  -- Valeguard Wayshrine

--------------------
-- Reaper's March --
--------------------
tamrielPois[158] = { majorSettlement = true, }                      -- Arenthia Wayshrine
tamrielPois[144] = { majorSettlement = true, guildShrine = true, }  -- Vinedusk Wayshrine
tamrielPois[159] = { majorSettlement = true, guildShrine = true, }  -- Dune Wayshrine
tamrielPois[162] = { majorSettlement = true, guildShrine = true, }  -- Rawl'kha Wayshrine
tamrielPois[163] = { majorSettlement = true, }                      -- S'ren-ja Wayshrine

------------------------------------------------------------------------------------------------------------------------------------------------
---- Ebonheart Pact -------- Ebonheart Pact -------- Ebonheart Pact -------- Ebonheart Pact -------- Ebonheart Pact -------- Ebonheart Pact ----
------------------------------------------------------------------------------------------------------------------------------------------------

--------------------
-- Bleakrock Isle --
--------------------
tamrielPois[172] = { majorSettlement = true, guildShrine = true } -- Bleakrock Isle Wayshrine

---------------
-- Bal Foyen --
---------------
tamrielPois[173] = { majorSettlement = true, guildShrine = true, } -- Dhalmora Wayshrine

----------------
-- Stonefalls --
----------------
tamrielPois[65] = { majorSettlement = true, guildShrine = true } -- Davon's Watch Wayshrine
tamrielPois[67] = { majorSettlement = true, guildShrine = true } -- Ebonheart Wayshrine
tamrielPois[76] = { majorSettlement = true, guildShrine = true } -- Kragenmoor Wayshrine

-------------
-- Deshaan --
-------------
tamrielPois[24] = { majorSettlement = true, }                    -- West Narsis Wayshrine
tamrielPois[25] = { guildShrine = true, }                        -- Muth Gnaar Hills Wayshrine
tamrielPois[28] = { majorSettlement = true, guildShrine = true } -- Mournhold Wayshrine
tamrielPois[29] = { guildShrine = true, }                        -- Tal'Deic Grounds Wayshrine
tamrielPois[79] = { majorSettlement = true, }                    -- Selfora Wayshrine

---------------
-- Shadowfen --
---------------
tamrielPois[48] = { majorSettlement = true, guildShrine = true, }   -- Stormhold Wayshrine
tamrielPois[50] = { majorSettlement = true, }                       -- Alten Corimont Wayshrine
tamrielPois[52] = { guildShrine = true, }                           -- Hissmir Wayshrine
tamrielPois[78] = { guildShrine = true, }                           -- Venomous Fens Wayshrine

---------------
-- Eastmarch --
---------------
tamrielPois[87] = { majorSettlement = true, guildShrine = true } -- Windhelm Wayshrine
tamrielPois[88] = { majorSettlement = true, }                    -- Fort Morvunskar Wayshrine
tamrielPois[90] = { guildShrine = true, }                        -- Voljar Meadery Wayshrine
tamrielPois[92] = { majorSettlement = true, guildShrine = true } -- Fort Amol Wayshrine

--------------
-- The Rift --
--------------
tamrielPois[114] = { majorSettlement = true, guildShrine = true }   -- Fallowstone Hall Wayshrine
tamrielPois[118] = { majorSettlement = true, guildShrine = true }   -- Nimalten Wayshrine
tamrielPois[116] = { majorSettlement = true, }                      -- Geirmund's Hall Wayshrine
tamrielPois[109] = { majorSettlement = true, guildShrine = true }   -- Riften Wayshrine
tamrielPois[110] = { guildShrine = true, }                          -- Skald's Retreat Wayshrine


------------------------------------------------------------------------------------------------------------------------------------------------------------------
---- Craglorn -------- Craglorn -------- Craglorn -------- Craglorn -------- Craglorn -------- Craglorn -------- Craglorn -------- Craglorn -------- Craglorn ----
------------------------------------------------------------------------------------------------------------------------------------------------------------------

--------------
-- Craglorn --
--------------
tamrielPois[220] = { majorSettlement = true, guildShrine = true, }  -- Belkarth Wayshrine
tamrielPois[229] = { majorSettlement = true, }                      -- Elinhir Wayshrine
tamrielPois[233] = { majorSettlement = true, }                      -- Dragonstar Wayshrine
tamrielPois[270] = { groupArena = true, }                           -- Dragonstar Arena

----------------------------------------------------------------------------------------------------------------------------------------------------------
---- Cyrodiil PvP -------- Cyrodiil PvP -------- Cyrodiil PvP -------- Cyrodiil PvP -------- Cyrodiil PvP -------- Cyrodiil PvP -------- Cyrodiil PvP ----
----------------------------------------------------------------------------------------------------------------------------------------------------------
maps[16] = { pois = { }, }
local cyrodiil = maps[16]
local cyrodiilPois = cyrodiil.pois
--------------
-- Cyrodiil --
--------------
cyrodiilPois[201] = { name = GetString(ACCURATEWORLDMAP_POI_201),  majorSettlement = true, } -- Western Elsweyr Wayshrine
cyrodiilPois[200] = { name = GetString(ACCURATEWORLDMAP_POI_200),  majorSettlement = true, } -- Eastern Elsweyr Wayshrine
cyrodiilPois[202] = { name = GetString(ACCURATEWORLDMAP_POI_202),  majorSettlement = true, } -- Northern Morrowind Wayshrine
cyrodiilPois[203] = { name = GetString(ACCURATEWORLDMAP_POI_203),  majorSettlement = true, } -- Southern Morrowind Wayshrine
cyrodiilPois[170] = { name = GetString(ACCURATEWORLDMAP_POI_170),  majorSettlement = true, } -- Northern Hammerfell Wayshrine
cyrodiilPois[199] = { name = GetString(ACCURATEWORLDMAP_POI_199),  majorSettlement = true, } -- Southern Hammerfell Wayshrine
tamrielPois[200] = cyrodiilPois[200] tamrielPois[201] = cyrodiilPois[201]
tamrielPois[202] = cyrodiilPois[202] tamrielPois[203] = cyrodiilPois[203]
tamrielPois[170] = cyrodiilPois[170] tamrielPois[199] = cyrodiilPois[199]


----------------------------------------------------------------------------------------------------------------------------------------------------------
---- Orsinium DLC -------- Orsinium DLC -------- Orsinium DLC -------- Orsinium DLC -------- Orsinium DLC -------- Orsinium DLC -------- Orsinium DLC ----
----------------------------------------------------------------------------------------------------------------------------------------------------------

--------------
-- Wrothgar --
--------------
tamrielPois[250] = { soloArena = true, }                            -- Maelstrom Arena
tamrielPois[244] = { majorSettlement = true, guildShrine = true, }  -- Orsinium Wayshrine
tamrielPois[237] = { majorSettlement = true, guildShrine = true, }  -- Shatul Wayshrine

------------------------------------------------------------------------------------------------------------------------------------------------------
---- Thieves Guild DLC / Dark Brotherhood DLC -------- Thieves Guild DLC / Dark Brotherhood DLC -------- Thieves Guild DLC / Dark Brotherhood DLC ----
------------------------------------------------------------------------------------------------------------------------------------------------------

----------------
-- Hew's Bane --
----------------
tamrielPois[255] = { majorSettlement = true, guildShrine = true, } -- Abah's Landing Wayshrine

----------------
-- Gold Coast --
----------------
tamrielPois[251] = { majorSettlement = true, guildShrine = true, }  -- Anvil Wayshrine
tamrielPois[252] = { majorSettlement = true, }                      -- Kvatch Wayshrine

-----------------------------------------------------------------------------------------------------------------------------------------------------------------
---- Morrowind DLC -------- Morrowind DLC -------- Morrowind DLC -------- Morrowind DLC -------- Morrowind DLC -------- Morrowind DLC -------- Morrowind DLC ----
-----------------------------------------------------------------------------------------------------------------------------------------------------------------

-----------------
-- Vvardenfell --
-----------------
tamrielPois[272] = { majorSettlement = true, }                      -- Seyda Neen Wayshrine
tamrielPois[273] = { majorSettlement = true, }                      -- Gnisis Wayshrine
tamrielPois[274] = { majorSettlement = true, }                      -- Ald'ruhn Wayshrine
tamrielPois[275] = { majorSettlement = true, guildShrine = true }   -- Balmora Wayshrine
tamrielPois[276] = { majorSettlement = true, }                      -- Suran Wayshrine
tamrielPois[277] = { majorSettlement = true, }                      -- Molag Mar Wayshrine
tamrielPois[278] = { majorSettlement = true, }                      -- Tel Branora Wayshrine
tamrielPois[280] = { majorSettlement = true, }                      -- Tel Mora Wayshrine
tamrielPois[281] = { majorSettlement = true, guildShrine = true }   -- Sadrith Mora Wayshrine
tamrielPois[284] = { majorSettlement = true, guildShrine = true }   -- Vivec City Wayshrine

-----------------------------------------------------------------------------------------------------------------------------------------------------------------
---- Summerset DLC -------- Summerset DLC -------- Summerset DLC -------- Summerset DLC -------- Summerset DLC -------- Summerset DLC -------- Summerset DLC ----
-----------------------------------------------------------------------------------------------------------------------------------------------------------------

---------------
-- Summerset --
---------------
tamrielPois[350] = { majorSettlement = true, guildShrine = true, }  -- Shimmerene Wayshrine
tamrielPois[354] = { majorSettlement = true, }                      -- Ebon Stadmont Wayshrine
tamrielPois[355] = { majorSettlement = true, guildShrine = true, }  -- Alinor Wayshrine
tamrielPois[356] = { majorSettlement = true, guildShrine = true, }  -- Lilandril Wayshrine
tamrielPois[365] = { majorSettlement = true, }                      -- Sunhold Wayshrine
tamrielPois[373] = { xN = 0.236, yN = 0.862, disabled = true, }     -- Grand Psijic Villa

--------------
-- Murkmire --
--------------
tamrielPois[374] = { majorSettlement = true, guildShrine = true, }  -- Lilmoth Wayshrine
tamrielPois[375] = { majorSettlement = true, }                      -- Bright-Throat Wayshrine
tamrielPois[376] = { majorSettlement = true, }                      -- Dead-Water Wayshrine
tamrielPois[378] = { groupArena = true, }                           -- Blackrose Prison

------------------------------------------------------------------------------------------------------------------------------------------------------------------------
---- Elsweyr DLC -------- Elsweyr DLC -------- Elsweyr DLC -------- Elsweyr DLC -------- Elsweyr DLC -------- Elsweyr DLC -------- Elsweyr DLC -------- Elsweyr DLC ----
------------------------------------------------------------------------------------------------------------------------------------------------------------------------

----------------------
-- Northern Elsweyr --
----------------------
tamrielPois[381] = { majorSettlement = true, }                      -- Riverhold Wayshrine Wayshrine
tamrielPois[382] = { majorSettlement = true, guildShrine = true, }  -- Rimmen Wayshrine
tamrielPois[383] = { majorSettlement = true, }                      -- The Stitches Wayshrine
tamrielPois[387] = { majorSettlement = true, }                      -- Hakoshae Wayshrine

----------------------
-- Southern Elsweyr --
----------------------
tamrielPois[402] = { majorSettlement = true, guildShrine = true, }  -- Senchal Wayshrine
tamrielPois[405] = { majorSettlement = true, }                      -- Black Heights Wayshrine

--------------
-- Tideholm --
--------------
tamrielPois[407] = { majorSettlement = true, }                      -- Dragonguard Sanctum Wayshrine

----------------------------------------------------------------------------------------------------------------------------------------------------------
---- Greymoor DLC -------- Greymoor DLC -------- Greymoor DLC -------- Greymoor DLC -------- Greymoor DLC -------- Greymoor DLC -------- Greymoor DLC ----
----------------------------------------------------------------------------------------------------------------------------------------------------------

--------------------
-- Western Skyrim --
--------------------
tamrielPois[421] = { majorSettlement = true, guildShrine = true }   -- Solitude Wayshrine
tamrielPois[416] = { majorSettlement = true, }                      -- Morthal Wayshrine
tamrielPois[417] = { majorSettlement = true, }                      -- Morkazgur Wayshrine
tamrielPois[418] = { majorSettlement = true, }                      -- Dragonbridge Wayshrine
tamrielPois[419] = { majorSettlement = true, }                      -- Southern Watch Wayshrine

---------------
-- The Reach --
---------------
tamrielPois[445] = { majorSettlement = true, }                      -- Karthwasten Wayshrine
tamrielPois[449] = { majorSettlement = true, guildShrine = true }   -- Markarth Wayshrine
tamrielPois[457] = { soloArena = true, }                            -- Vateshran Hollows

-----------------------------------------------------------------------------------------------------------------------------------------------------------------
---- Blackwood DLC -------- Blackwood DLC -------- Blackwood DLC -------- Blackwood DLC -------- Blackwood DLC -------- Blackwood DLC -------- Blackwood DLC ----
-----------------------------------------------------------------------------------------------------------------------------------------------------------------

---------------
-- Blackwood --
---------------
tamrielPois[483] = { majorSettlement = true, } -- Hutan-Tzel Wayshrine
tamrielPois[459] = { majorSettlement = true, } -- Gideon Wayshrine
tamrielPois[464] = { majorSettlement = true, } -- Stonewastes Wayshrine
tamrielPois[458] = { majorSettlement = true, guildShrine = true } -- Leyawiin Wayshrine

--------------------------------------------------------------------------------------------------------------------------------------------------------
---- High Isle DLC / Firesong DLC -------- High Isle DLC / Firesong DLC -------- High Isle DLC / Firesong DLC -------- High Isle DLC / Firesong DLC ----
--------------------------------------------------------------------------------------------------------------------------------------------------------

--------------------------
-- High Isle and Amenos --
--------------------------
tamrielPois[513] = { majorSettlement = true, guildShrine = true, } -- Gonfalon Square Wayshrine
tamrielPois[508] = { majorSettlement = true, } -- Amenos Station

------------------------
-- Galen and Y'ffelon --
------------------------
tamrielPois[529] = { majorSettlement = true, guildShrine = true, } -- Vastyr Wayshrine

----------------------------------------------------------------------------------------------------------------------------------------------------------------
---- Necrom DLC -------- Necrom DLC -------- Necrom DLC -------- Necrom DLC -------- Necrom DLC -------- Necrom DLC -------- Necrom DLC -------- Necrom DLC ----
----------------------------------------------------------------------------------------------------------------------------------------------------------------

------------------------
-- Telvanni Peninsula --
------------------------
tamrielPois[536] = { majorSettlement = true, guildShrine = true, }  -- Necrom Wayshrine
tamrielPois[538] = { majorSettlement = true, }                      -- Ald Isra Wayshrine
tamrielPois[554] = { majorSettlement = true, }                      -- Alavelis Wayshrine

------------------------------------------------------------------------------------------------------------------------------------------
---- Gold Road DLC -------- Gold Road DLC -------- Gold Road DLC -------- Gold Road DLC -------- Gold Road DLC -------- Gold Road DLC ----
------------------------------------------------------------------------------------------------------------------------------------------

----------------
-- West Weald --
----------------
tamrielPois[558] = { xN = 0.4625, yN = 0.5030, majorSettlement = true, guildShrine = true, }  -- Skingrad Wayshrine
tamrielPois[560] = { majorSettlement = true, }                      -- Vashabar Wayshrine
tamrielPois[561] = { majorSettlement = true, }                      -- Ontus Wayshrine
-- tamrielPois[562] = { majorSettlement = true, }                      -- Sutch Wayshrine
-- tamrielPois[578] = { majorSettlement = true, }                      -- Ostumir Wayshrine

------------------------------------------------------------------------------------------------------------------------------------
---- Solstice DLC -------- Solstice DLC -------- Solstice DLC -------- Solstice DLC -------- Solstice DLC -------- Solstice DLC ----
------------------------------------------------------------------------------------------------------------------------------------

--------------
-- Solstice --
--------------
tamrielPois[598] = { xN = 0.7015, yN = 0.8638, majorSettlement = true, guildShrine = true, }  -- Sunport Wayshrine