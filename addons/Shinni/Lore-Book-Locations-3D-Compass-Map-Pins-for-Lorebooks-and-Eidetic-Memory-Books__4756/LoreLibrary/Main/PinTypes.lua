
LoreLibrary.LOREBOOK = 1
LoreLibrary.EIDETICBOOK = 2

-- Marker for the book tracked via "Show On Map" (see Pins/MarkerPin.lua).
-- No book is added to a ZoneCache with this type, so it is listed last and its block stays empty.
LoreLibrary.MARKER = 3

LoreLibrary.PINTYPES = {
	LoreLibrary.LOREBOOK,
	LoreLibrary.EIDETICBOOK,
	LoreLibrary.MARKER,
}

-- Lore categories. 1 is Shalidor's Library, 3 is Eidetic Memory.
local SHALIDOR_CATEGORY = 1
local EIDETIC_CATEGORY = 3
local LoreCategoryIndexToPinTypeId = {
	[SHALIDOR_CATEGORY] = LoreLibrary.LOREBOOK,
	[EIDETIC_CATEGORY] = LoreLibrary.EIDETICBOOK,
}

-- returns nil for other categories and for discovered books
function LoreLibrary.GetPinTypeForBookId(bookId)
	local categoryIndex, collectionIndex, bookIndex = GetLoreBookIndicesFromBookId(bookId)
	if not categoryIndex then
		return nil
	end

	local _, _, known = GetLoreBookInfo(categoryIndex, collectionIndex, bookIndex)
	if known then
		return nil
	end

	return LoreCategoryIndexToPinTypeId[categoryIndex]
end

LoreLibrary.pinTypeLabels = {
	[LoreLibrary.LOREBOOK] = "Lore Books",
	[LoreLibrary.EIDETICBOOK] = "Eidetic Memory",
	[LoreLibrary.MARKER] = "Tracked Book",
}

LoreLibrary.mapPinLayout = {
	[LoreLibrary.LOREBOOK] = {
		texture = "EsoUI/Art/ZoneStories/completionTypeIcon_lorebooks.dds",
		level = 1,
		size = 24,
		tint = ZO_ColorDef:New(0.4, 0.8, 1),
	},
	[LoreLibrary.EIDETICBOOK] = {
		texture = "EsoUI/Art/ZoneStories/completionTypeIcon_lorebooks.dds",
		level = 1,
		size = 24,
	},
	[LoreLibrary.MARKER] = {
		texture = "EsoUI/Art/ZoneStories/completionTypeIcon_lorebooks.dds",
		level = 10,
		size = 36,
		tint = ZO_ColorDef:New(1, 0.15, 0.15),
	},
}
