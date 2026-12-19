
local MarkerPin = {}
zo_mixin(MarkerPin, ZO_CallbackObject)
LoreLibrary:RegisterModule("markerPin", MarkerPin)

-- The tracked book, drawn with the game's custom map pin API for native tooltips and gamepad support.
-- Clicking the pin or discovering the book untracks it.
-- Fires "LocationsChanged" (locations, bookId) for the compass and world pins.

local PIN_TYPE_STRING = "LORELIBRARY_TRACKED_BOOK_PIN"

-- reuse the localized Zone Story string
local STOP_TRACKING_TEXT = GetString(SI_ZONE_STORY_STOP_TRACKING_ZONE_STORY_ACTION)

function MarkerPin:Initialize()
	self.locations = {}

	local pinManager = ZO_WorldMap_GetPinManager()
	pinManager:AddCustomPin(PIN_TYPE_STRING,
		function(mgr) self:AddPins(mgr) end,
		nil,
		LoreLibrary.mapPinLayout[LoreLibrary.MARKER],
		{
			-- Keyboard and gamepad tooltips have different APIs.
			-- The gamepad layout matches the delve pin tooltip.
			creator = function(pin)
				local tooltip = ZO_WorldMap_GetTooltipForMode(ZO_MAP_TOOLTIP_MODE.INFORMATION)
				local title = LoreLibrary.GetBookTitle(self.bookId)

				if IsInGamepadPreferredMode() then
					local section = tooltip.tooltip:AcquireSection(tooltip.tooltip:GetStyle("delveMainSection"))
					if title then
						tooltip:LayoutStringLine(section, title, tooltip.tooltip:GetStyle("delveTooltipName"))
					end
					tooltip:LayoutKeybindStringLine(section, "UI_SHORTCUT_PRIMARY", "Press <<1>> to " .. STOP_TRACKING_TEXT, tooltip.tooltip:GetStyle("delveSkyshardHint"))
					tooltip.tooltip:AddSection(section)
				else
					if title then
						tooltip:AddLine(title, "", ZO_TOOLTIP_DEFAULT_COLOR:UnpackRGB())
					end
					tooltip:AddLine("Left-click to " .. STOP_TRACKING_TEXT, "", ZO_HIGHLIGHT_TEXT:UnpackRGB())
				end
			end,
			tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
		}
	)
	self.pinType = _G[PIN_TYPE_STRING]
	pinManager:SetCustomPinEnabled(self.pinType, true)

	ZO_MapPin.PIN_CLICK_HANDLERS[MOUSE_BUTTON_INDEX_LEFT][self.pinType] = {
		{
			name = STOP_TRACKING_TEXT,
			callback = function(pin) self:Untrack() end,
		},
	}

	LoreLibrary.settings:RegisterCallback("FilterChanged", function(pinTypeId)
		if pinTypeId == LoreLibrary.MARKER then
			pinManager:RefreshCustomPins(self.pinType)
		end
	end)

	-- a discovered book is no longer tracked
	LoreLibrary.data:RegisterCallback("BookRemoved", function(zoneId, nodeId, pinTypeId, bookId)
		if bookId == self.bookId then
			self:Untrack()
		end
	end)
end

-- Called by the pin manager on every map redraw. The game hides pins outside the current map.
-- The tag is the location table, so every pin has a distinct key. A shared tag would leak pins.
function MarkerPin:AddPins(pinManager)
	if not LoreLibrary.settings:IsPinTypeEnabled(LoreLibrary.MARKER) then return end

	for _, location in pairs(self.locations) do
		local normalizedX, normalizedY = GetNormalizedWorldPosition(location.zoneId, location.worldX * 100, location.worldZ * 100, location.worldY * 100)
		if normalizedX and normalizedY then
			pinManager:CreatePin(self.pinType, location, normalizedX, normalizedY)
		end
	end
end

-- locations is the full result of GetBookLocations(bookId)
function MarkerPin:Track(bookId, locations)
	self.bookId = bookId
	self.locations = locations
	ZO_WorldMap_GetPinManager():RefreshCustomPins(self.pinType)
	self:FireCallbacks("LocationsChanged", locations, bookId)
end

function MarkerPin:Untrack()
	self.bookId = nil
	self.locations = {}
	ZO_WorldMap_GetPinManager():RefreshCustomPins(self.pinType)
	self:FireCallbacks("LocationsChanged", self.locations, self.bookId)
end
