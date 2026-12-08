PBS_ITEMSEARCH_STRINGS = {
	-- where an item is
	placeWorn = "Equipped",
	placeBackpack = "Inventory",
	placeBank = "Bank",
	placeCraftBag = "Craft Bag",
	placeHouseBank = "House Bank",
	placeVault = "Furnishing Vault",
	placeJoin = " · ", -- between a character's name and the place on that character
	countFormat = "×%d",

	-- how long ago a place was recorded
	agoNow = "just now",
	agoMinutes = "%d min ago",
	agoHours = "%d h ago",
	agoDays = "%d days ago",
	agoNever = "not recorded yet",

	-- the results window
	windowTitle = "PB’s Item Search",
	windowQuery = "“%s”: %d item(s) found",
	windowNothing = "“%s”: nothing found",
	windowNoQuery = "Type the name of an item (or part of it) in the search box on the left.",
	windowPage = "Page %d / %d   (Next page / Previous page on the left)",
	windowMorePlaces = "… and %d more place(s)",
	windowRecorded = "Recorded so far",
	windowKinds = "%d kind(s) · %s",
	windowCurrent = " (you)",
	windowHint = "Log in once on each character to record it. House storage: in your own house.",

	-- settings panel
	note = "Finds where an item is: the inventory and equipment of each of your characters, the bank, the craft bag and the storage in your houses. Each character is recorded when it logs in with this add-on on, so log in once on every character first. Results are shown on the right while this panel is open.",
	queryField = "Item name to find",
	queryTooltip = "Part of a name is enough. Several words: items that have all of them. Upper / lower case, hiragana / katakana and full-width letters are treated alike.",
	nextPage = "Next page",
	prevPage = "Previous page",
	pageButton = "Go",
	clearLabel = "Clear the search box",
	clearButton = "Clear",
	statusLabel = "Print what the game gave this add-on to the chat (for a bug report)",
	statusButton = "Status",

	-- chat and commands
	bannerLine = "%s is ready. Type /pbis <item name> to find an item.",
	chatQuery = "“%s”: %d item(s)",
	chatNothing = "“%s”: nothing found among %d recorded character(s), the bank and the craft bag.",
	chatItem = "%s %s: %s",
	chatMore = "… and %d more. Narrow the search, or see them all in the settings panel (Add-Ons > PB’s Item Search).",
	chatPlaceSep = ", ",
	help = "/pbis <item name> - where the item is | /pbis status - what was recorded",
}

PBS_ITEMSEARCH_MARK("strings")
