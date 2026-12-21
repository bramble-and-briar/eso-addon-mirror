local LAM = LibAddonMenu2
local LMT = LibMapThemer
local theme = LMT:CreateTheme(_G["AccurateWorldMap"])

local panelName, panelData = theme:GetLAMPanelData()

local idnt = "    "
local optionsData = {
   {
      type = "header",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_HEADER_OPTIONS),
      width = "full",
   },
   {
      type = "checkbox",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_OCEAN_BLOB_NAMES),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_OCEAN_BLOB_NAMES_TOOLTIP),
      getFunc = function ( ) return theme:GetOptions().oceanBlobNames end,
      setFunc = function (value)
         theme:GetOptions().oceanBlobNames = value
         theme:RefreshBlobNames()
      end
   },
   {
      type = "checkbox",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_ZONE_BLOB_NAMES),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_ZONE_BLOB_NAMES_TOOLTIP),
      getFunc = function ( ) return theme:GetOptions().zoneBlobNames end,
      setFunc = function (value)
         theme:GetOptions().zoneBlobNames = value
         theme:RefreshBlobNames()
      end
   },
   {
      type = "slider",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_BLOB_FADE_START),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_BLOB_FADE_START_TOOLTIP),
      disabled = function ( ) return not ( theme:GetOptions().oceanBlobNames or theme:GetOptions().zoneBlobNames ) end,
      min = 0,
      max = 95,
      step = 5,
      default = 50,
      getFunc = function ( ) return zo_round( theme:GetOptions().blobFadeStart * 100 ) end,
      setFunc = function ( value )
         local options = theme:GetOptions()
         options.blobFadeStart = value / 100
         options.blobFadeEnd = zo_max( options.blobFadeEnd, ( value + 5 ) / 100 )
         theme:RefreshBlobNames()
      end
   },
   {
      type = "slider",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_BLOB_FADE_END),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_BLOB_FADE_END_TOOLTIP),
      disabled = function ( ) return not ( theme:GetOptions().oceanBlobNames or theme:GetOptions().zoneBlobNames ) end,
      min = 5,
      max = 100,
      step = 5,
      default = 60,
      getFunc = function ( ) return zo_round( theme:GetOptions().blobFadeEnd * 100 ) end,
      setFunc = function ( value )
         local options = theme:GetOptions()
         options.blobFadeEnd = value / 100
         options.blobFadeStart = zo_min( options.blobFadeStart, ( value - 5 ) / 100 )
         theme:RefreshBlobNames()
      end
   },
   {
      type = "checkbox",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_STORY_INDEXES),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_STORY_INDEXES_TOOLTIP),
      disabled = function ( ) return not theme:GetOptions().zoneBlobNames end,
      getFunc = function ( ) return theme:GetOptions().storyIndexes end,
      setFunc = function (value)
         theme:GetOptions().storyIndexes = value
         theme:RefreshBlobNames()
      end
   },
   {
      type = "checkbox",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_RENAMES),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_RENAMES_TOOLTIP),
      getFunc = function ( ) return theme:GetOptions().renames end,
      setFunc = function (value) theme:GetOptions().renames = value end
   },
   {
      type = "checkbox",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_DESCRIPTIONS),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_DESCRIPTIONS_TOOLTIP),
      getFunc = function ( ) return theme:GetOptions().mapDescriptions end,
      setFunc = function (value) theme:GetOptions().mapDescriptions = value end
   },
   {
      type = "checkbox",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_POI_GLOW),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_POI_GLOW_TOOLTIP),
      getFunc = function ( ) return theme:GetOptions().disablePoiGlow end,
      setFunc = function (value) theme:GetOptions().disablePoiGlow = value end
   },
   {
      type = "checkbox",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_EXTENSIONS),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_EXTENSIONS_TOOLTIP),
      getFunc = function ( ) return theme:GetOptions().extensionsEnabled end,
      setFunc = function (value)
         theme:GetOptions().extensionsEnabled = value
         LMT.RefreshExtension()
         theme:RefreshBlobNames()
      end,
      warning = GetString(ACCURATEWORLDMAP_SETTINGS_COMPATIBILITY_WARNING_TOOLTIP),
   },
   {
      type = "header",
      name = GetString(ACCURATEWORLDMAP_SETTINGS_HEADER_POI_VISIBILITY),
      width = "full",
   },
   {
      type = "checkbox",
      name = idnt..GetString(ACCURATEWORLDMAP_SETTINGS_MAJOR_SETTLEMENTS),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_MAJOR_SETTLEMENTS_TOOLTIP),
      getFunc = function ( ) return theme:GetOptions().pois.majorSettlements end,
      setFunc = function (value) theme:GetOptions().pois.majorSettlements = value end,
   },
   {
      type = "checkbox",
      name = idnt..GetString(ACCURATEWORLDMAP_SETTINGS_GUILD_SHRINES),
      tooltip = GetString(ACCURATEWORLDMAP_SETTINGS_GUILD_SHRINES_TOOLTIP),
      getFunc = function ( ) return theme:GetOptions().pois.guildShrines end,
      setFunc = function (value) theme:GetOptions().pois.guildShrines = value end,
   },
}

EVENT_MANAGER:RegisterForEvent(theme:GetName(), EVENT_ADD_ON_LOADED, function (_, addonName)
   if (addonName ~= theme:GetName()) then return end
   EVENT_MANAGER:UnregisterForEvent(addonName, EVENT_ADD_ON_LOADED)
   LAM:RegisterAddonPanel(panelName, panelData)
   LAM:RegisterOptionControls(panelName, optionsData)
   theme:Enable()
end)