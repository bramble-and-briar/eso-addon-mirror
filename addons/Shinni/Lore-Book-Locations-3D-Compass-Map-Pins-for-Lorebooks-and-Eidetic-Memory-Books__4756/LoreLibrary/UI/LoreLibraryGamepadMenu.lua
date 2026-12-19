
local LoreLibraryGamepadMenu = {}
LoreLibrary:RegisterModule("loreLibraryGamepadMenu", LoreLibraryGamepadMenu)

-- Gamepad version of LoreLibraryMenu.
-- Reuses the secondary keybind of the book list (unused for our categories) as "Show On Map".
-- It shows the first location and tracks the book (see Pins/MarkerPin.lua).

local function GetSelectedBookId(screen)
	local selectedData = screen:GetMainList():GetTargetData()
	if not selectedData or not selectedData.bookIndex or screen.mailListIndex then
		return nil
	end

	local _, _, _, bookId = GetLoreBookInfo(screen.categoryIndex, screen.collectionIndex, selectedData.bookIndex)
	return bookId, selectedData.enabled
end

-- locations of the selected book, or nil
local function GetSelectedBookLocations(screen)
	local bookId = GetSelectedBookId(screen)
	if not bookId then return nil end

	return LoreLibrary.data:GetBookLocations(bookId)
end

local function GetSelectedBookLocation(screen)
	local locations = GetSelectedBookLocations(screen)
	return locations and locations[1]
end

function LoreLibraryGamepadMenu:Initialize()
	local screen = LORE_LIBRARY_BOOK_SET_GAMEPAD
	if not screen then return end

	self.showOnMapPrefix = GetString(SI_QUEST_JOURNAL_SHOW_ON_MAP) .. ": "

	table.insert(screen.keybindStripDescriptor, {
		name = function()
			local location = GetSelectedBookLocation(screen)
			return self.showOnMapPrefix .. (location and location.zoneName or "")
		end,
		keybind = "UI_SHORTCUT_SECONDARY",
		alignment = KEYBIND_STRIP_ALIGN_CENTER,
		-- shown for any location, even without a valid mapId, since the book can still be tracked
		visible = function()
			local locations = GetSelectedBookLocations(screen)
			return locations ~= nil and #locations > 0
		end,
		callback = function()
			local bookId = GetSelectedBookId(screen)
			local locations = GetSelectedBookLocations(screen)
			if not locations then return end
			LoreLibrary.ShowLocationOnMap(locations[1])
			LoreLibrary.markerPin:Track(bookId, locations)
		end,
	})
end
