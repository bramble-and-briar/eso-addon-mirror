
local LoreLibraryMenu = {}
LoreLibrary:RegisterModule("loreLibraryMenu", LoreLibraryMenu)

-- Adds a "Show On Map" entry per zone to the right click menu of a book in the Lore Library.
-- Selecting one also tracks the book (see Pins/MarkerPin.lua). Keyboard only.

function LoreLibraryMenu:Initialize()
	if ZO_IsConsoleOrGameCoreUI() then return end

	SecurePostHook(LORE_LIBRARY.list, "OnRowMouseUp", function(list, control, button)
		self:OnRowMouseUp(control, button)
	end)
	self.showOnMapPrefix = GetString(SI_QUEST_JOURNAL_SHOW_ON_MAP) .. ": "
end

function LoreLibraryMenu:OnRowMouseUp(control, button)
	if button ~= MOUSE_BUTTON_INDEX_RIGHT then return end
	if control.bookIndex == nil then return end

	local _, _, _, bookId = GetLoreBookInfo(control.categoryIndex, control.collectionIndex, control.bookIndex)
	if not bookId then return end

	local locations = LoreLibrary.data:GetBookLocations(bookId)
	if #locations == 0 then return end

	for _, location in ipairs(locations) do
		-- mapId can be 0 here, ShowLocationOnMap then shows the Aurbis map
		local label = self.showOnMapPrefix .. (location and location.zoneName or "")
		AddMenuItem(label, function()
			LoreLibrary.ShowLocationOnMap(location)
			LoreLibrary.markerPin:Track(bookId, locations)
		end)
	end

	ShowMenu(control)
end
