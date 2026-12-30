-- AutoDeconstruct: breaks down the gear you do not want when you open a crafting station.
--
-- White and green go. Blue goes when its glyph is for another role than this character's
-- (stamina or health armour on a magicka character, say), and purple the same way once you allow
-- it. Gold never. Breaking down destroys the item, so each character is switched on by itself,
-- and a long list of things is never touched: anything locked, in an Armoury build, made by a
-- crafter, wanted by a writ, with a trait still to research, ornate, a set piece not yet in the
-- Sticker Book, companion gear, junk, stolen, or still tradeable to your group.
--
-- Only the backpack, only what the station you are at can take, and only once the station is
-- quiet, so a writ add-on crafting there is not interrupted. A message at the top of the screen
-- says what it is doing, and when it is done.

AutoDeconstruct = AutoDeconstruct or {}
local D = AutoDeconstruct
local NAME = "AutoDeconstruct"

D.SETTLE_MS = 1500 -- how long the station must be quiet before it looks
D.LANDED_MS = 500 -- how long after the game says it is done before the bag is looked at
D.WAIT_MS = 5000 -- how long it gives the game to break a message down
D.LINGER_MS = 4000 -- how long the last message stays on screen
D.TOP = 140 -- how far down the screen the message is
D.COLOURS = { working = { 1, 0.82, 0.3 }, done = { 0.45, 0.9, 0.45 }, nothing = { 0.85, 0.85, 0.85 }, trouble = { 1, 0.5, 0.35 } }
D.MOST_NAMES = 3 -- how many it names when it says what it broke down
D.CHECK_NAMES = 8 -- and in /dc check
D.ROLES = { "auto", "magicka", "stamina", "health" }
D.DEFAULTS = { on = false, purple = false, role = "auto", show = true }

local HELP = "AutoDeconstruct: /dc on or /dc off (for this character), /dc purple (off-role purple too, on or off), "
	.. "/dc magicka, /dc stamina, /dc health or /dc auto (this character's role), /dc check (what it would break down and what it keeps, and why), "
	.. "/dc now (do it at this station, even when off), /dc show (the message on screen, on or off)."

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

local function capital(word)
	return (string.gsub(word, "^%l", string.upper))
end

-- ---- what is kept ----

local function isRole(value)
	for _, role in ipairs(D.ROLES) do
		if value == role then
			return true
		end
	end
	return false
end

function D.Sane(saved)
	local out = {}
	for key, default in pairs(D.DEFAULTS) do
		out[key] = default
		local value = nil
		if type(saved) == "table" then
			value = saved[key]
		end
		if type(default) == "boolean" and type(value) == "boolean" then
			out[key] = value
		elseif key == "role" and isRole(value) then
			out[key] = value
		end
	end
	return out
end

-- What the game kept, with this character's own switches made whole. Returns the table for the
-- game to keep and this character's part of it.
function D.Load(kept)
	local characters = type(kept) == "table" and type(kept.characters) == "table" and kept.characters or {}
	local id = GetCurrentCharacterId and GetCurrentCharacterId() or nil
	if type(id) ~= "string" or id == "" then
		id = "all"
	end
	characters[id] = D.Sane(characters[id])
	return { characters = characters }, characters[id]
end

-- ---- reading the game ----

-- This character's role, and how it is known: chosen, or from the attribute points when one of
-- the three has more than the others. nil when neither says.
function D.Role()
	local role = D.saved.role
	if role ~= "auto" then
		return role, "chosen by you"
	end
	if not (GetAttributeSpentPoints and ATTRIBUTE_MAGICKA) then
		return nil
	end
	local points = {
		magicka = GetAttributeSpentPoints(ATTRIBUTE_MAGICKA) or 0,
		stamina = GetAttributeSpentPoints(ATTRIBUTE_STAMINA) or 0,
		health = GetAttributeSpentPoints(ATTRIBUTE_HEALTH) or 0,
	}
	local best, most, tie = nil, 0, false
	for name, count in pairs(points) do
		if count > most then
			best, most, tie = name, count, false
		elseif count == most and count > 0 then
			tie = true
		end
	end
	if best and not tie then
		return best, "from your attribute points"
	end
	return nil
end

-- Which role a glyph is for, by the game's own search category for it.
D.ARMOUR_LEANS = { MAGICKA = "magicka", STAMINA = "stamina", HEALTH = "health" }
D.JEWEL_LEANS = {
	MAGICKA_REGEN = "magicka",
	INCREASE_SPELL_DAMAGE = "magicka",
	REDUCE_SPELL_COST = "magicka",
	STAMINA_REGEN = "stamina",
	INCREASE_PHYSICAL_DAMAGE = "stamina",
	REDUCE_FEAT_COST = "stamina",
	HEALTH_REGEN = "health",
}

local function enchantKind(link)
	local id = 0
	if GetItemLinkFinalEnchantId then
		id = GetItemLinkFinalEnchantId(link) or 0
	elseif GetItemLinkAppliedEnchantId then
		id = GetItemLinkAppliedEnchantId(link) or 0
		if id == 0 and GetItemLinkDefaultEnchantId then
			id = GetItemLinkDefaultEnchantId(link) or 0
		end
	end
	if id == 0 or not GetEnchantSearchCategoryType then
		return nil
	end
	return GetEnchantSearchCategoryType(id)
end

-- The role a piece is made for, or nil when it does not say: weapons (any role uses any weapon
-- now), prismatic glyphs, and pieces with no glyph or one of another sort.
function D.Lean(link, itemType)
	if itemType ~= ITEMTYPE_ARMOR then
		return nil
	end
	local kind = enchantKind(link)
	if kind == nil then
		return nil
	end
	local equip = GetItemLinkEquipType and GetItemLinkEquipType(link)
	local jewel = equip ~= nil and (equip == EQUIP_TYPE_NECK or equip == EQUIP_TYPE_RING)
	for name, role in pairs(jewel and D.JEWEL_LEANS or D.ARMOUR_LEANS) do
		if _G["ENCHANTMENT_SEARCH_CATEGORY_" .. name] == kind then
			return role
		end
	end
	return nil
end

-- Is a crafting writ asking for this very item?
local function wantedByWrit(slot)
	if not (DoesItemFulfillJournalQuestCondition and GetJournalQuestType and QUEST_TYPE_CRAFTING) then
		return false
	end
	for quest = 1, MAX_JOURNAL_QUESTS or 25 do
		if (not IsValidQuestIndex or IsValidQuestIndex(quest)) and GetJournalQuestType(quest) == QUEST_TYPE_CRAFTING then
			for step = 1, GetJournalQuestNumSteps(quest) do
				for condition = 1, GetJournalQuestNumConditions(quest, step) do
					if DoesItemFulfillJournalQuestCondition(BAG_BACKPACK, slot, quest, step, condition) then
						return true
					end
				end
			end
		end
	end
	return false
end

local function asks(fn, ...)
	return fn ~= nil and fn(...) == true
end

-- Why a piece is kept, or nil when it is to be broken down.
function D.WhyNot(slot, link, itemType)
	local bag = BAG_BACKPACK
	if asks(IsItemPlayerLocked, bag, slot) then
		return "locked"
	elseif asks(IsItemInArmory, bag, slot) then
		return "armoury"
	elseif asks(IsItemStolen, bag, slot) then
		return "stolen"
	elseif asks(IsItemJunk, bag, slot) then
		return "junk"
	elseif GetItemActorCategory and GAMEPLAY_ACTOR_CATEGORY_COMPANION
		and GetItemActorCategory(bag, slot) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then
		return "companion"
	elseif asks(IsItemBoPAndTradeable, bag, slot) then
		return "tradeable"
	elseif asks(IsItemLinkCrafted, link) then
		return "crafted"
	elseif wantedByWrit(slot) then
		return "writ"
	end
	local trait = GetItemTraitInformation and GetItemTraitInformation(bag, slot)
	if trait ~= nil and trait == ITEM_TRAIT_INFORMATION_CAN_BE_RESEARCHED then
		return "research"
	elseif trait ~= nil and trait == ITEM_TRAIT_INFORMATION_ORNATE then
		return "ornate"
	elseif trait ~= nil and (trait == ITEM_TRAIT_INFORMATION_RETRAITED or trait == ITEM_TRAIT_INFORMATION_RECONSTRUCTED)
		or asks(IsItemLinkReconstructed, link) then
		return "reconstructed"
	end
	if asks(IsItemLinkSetCollectionPiece, link) and IsItemSetCollectionPieceUnlocked
		and not IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(link)) then
		return "collection"
	end
	local quality = GetItemDisplayQuality and GetItemDisplayQuality(bag, slot)
	if quality == nil or quality >= (ITEM_DISPLAY_QUALITY_LEGENDARY or 5) then
		return "gold"
	elseif quality <= (ITEM_DISPLAY_QUALITY_MAGIC or 2) then
		return nil
	elseif quality >= (ITEM_DISPLAY_QUALITY_ARTIFACT or 4) and not D.saved.purple then
		return "purple"
	elseif trait ~= nil and trait == ITEM_TRAIT_INFORMATION_INTRICATE then
		return nil
	end
	local role = D.Role()
	if role == nil then
		return "norole"
	end
	local lean = D.Lean(link, itemType)
	if lean == nil or lean == role then
		return "role"
	end
	return nil
end

-- Every piece in the backpack this station can take (any station's, when there is none or it is
-- the universal one), sorted by what is to be done with it:
-- { go = { { slot, link }, ... }, locked = { ... }, ... }.
function D.Sort(station)
	local sorted = { go = {} }
	for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
		local itemType = GetItemType(BAG_BACKPACK, slot)
		if itemType ~= nil and (itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON) then
			local craft = station and not station.universal and station.craft or nil
			if CanItemBeDeconstructed(BAG_BACKPACK, slot, craft) then
				local link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_BRACKETS)
				local pile = D.WhyNot(slot, link, itemType) or "go"
				sorted[pile] = sorted[pile] or {}
				table.insert(sorted[pile], { slot = slot, link = link })
			end
		end
	end
	return sorted
end

-- ---- telling ----

local function names(list, most)
	local out = {}
	for i = 1, math.min(#list, most or #list) do
		out[i] = list[i].link
	end
	local text = table.concat(out, ", ")
	if #list > #out then
		text = text .. " and " .. (#list - #out) .. " more"
	end
	return text
end

local function roleText()
	local role, how = D.Role()
	if role then
		return "Role: " .. capital(role) .. " (" .. how .. ")."
	end
	return "Role: not known, as your attribute points do not show one, so blue and purple are kept. "
		.. "/dc magicka, /dc stamina or /dc health sets it."
end

local function status()
	return "AutoDeconstruct is " .. (D.saved.on and "on" or "off") .. " for this character. " .. roleText()
		.. " Purple: " .. (D.saved.purple and "broken down when off role" or "kept") .. ". Message on screen: "
		.. (D.saved.show and "on" or "off") .. "."
end

D.PILES = {
	{ key = "go", text = "Would break down: " },
	{ key = "purple", text = "Purple, kept: ", after = " /dc purple lets off-role purple go." },
	{ key = "role", text = "Blue or purple kept, as it suits your role or its glyph does not say: " },
	{ key = "norole", text = "Blue or purple kept until a role is known: " },
	{ key = "research", text = "Kept for research, a trait this character does not know: " },
	{ key = "collection", text = "Not in your Sticker Book yet: " },
	{ key = "locked", text = "Locked by you: " },
	{ key = "armoury", text = "In an Armoury build: " },
	{ key = "crafted", text = "Made by a crafter: " },
	{ key = "writ", text = "Wanted by a writ: " },
	{ key = "ornate", text = "Ornate, worth more sold: " },
	{ key = "reconstructed", text = "Reconstructed or retraited: " },
	{ key = "companion", text = "Companion gear: " },
	{ key = "tradeable", text = "Still tradeable to your group: " },
	{ key = "junk", text = "Marked as junk, for selling: " },
	{ key = "stolen", text = "Stolen: " },
}

-- What it would break down and what it keeps, in lines for chat. It changes nothing.
function D.Report()
	local lines = { status() }
	if D.private then
		lines[#lines + 1] = "The game does not let add-ons break things down here, so this is a list for you to do by hand."
	end
	if not D.station then
		lines[#lines + 1] = "Away from a station this is everything any station could take."
	end
	local sorted, any = D.Sort(D.station), false
	for _, pile in ipairs(D.PILES) do
		if sorted[pile.key] and #sorted[pile.key] > 0 then
			any = true
			lines[#lines + 1] = pile.text .. names(sorted[pile.key], D.CHECK_NAMES) .. "." .. (pile.after or "")
		end
	end
	if not any then
		lines[#lines + 1] = "Nothing in your backpack can be broken down" .. (D.station and " here." or ".")
	end
	return lines
end

-- ---- on screen ----

local function build()
	if not (WINDOW_MANAGER and GuiRoot) then
		return
	end
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	window:SetDimensions(960, 64)
	window:SetAnchor(TOP, GuiRoot, TOP, 0, D.TOP)
	window:SetHidden(true)
	local back = WINDOW_MANAGER:CreateControl(NAME .. "Back", window, CT_TEXTURE)
	back:SetAnchorFill(window)
	back:SetColor(0, 0, 0, 0.75)
	local text = WINDOW_MANAGER:CreateControl(NAME .. "Text", window, CT_LABEL)
	text:SetFont("ZoFontGamepadBold34")
	text:SetAnchor(CENTER, window, CENTER, 0, 0)
	text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	text:SetDrawLevel(1)
	D.window, D.text = window, text
end

local function hide()
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Hide")
	D.working = false
	if D.window then
		D.window:SetHidden(true)
	end
end

-- Puts a message on screen. "working" stays until something replaces it; the others say how it
-- ended, and go away by themselves.
local function show(kind, message)
	if not (D.window and D.saved.show and D.TakesGear(D.station)) then
		return
	end
	hide()
	D.working = kind == "working"
	local colour = D.COLOURS[kind]
	D.text:SetColor(colour[1], colour[2], colour[3], 1)
	D.text:SetText(message)
	D.window:SetHidden(false)
	if not D.working then
		EVENT_MANAGER:RegisterForUpdate(NAME .. "Hide", D.LINGER_MS, hide)
	end
end

local function items(count)
	return count .. (count == 1 and " item" or " items")
end

-- Is this a station that takes armour, weapons or jewellery? The others are left without a message.
function D.TakesGear(station)
	if not station then
		return false
	end
	local craft = station.craft
	return station.universal or craft ~= nil and (craft == CRAFTING_TYPE_BLACKSMITHING or craft == CRAFTING_TYPE_CLOTHIER
		or craft == CRAFTING_TYPE_WOODWORKING or craft == CRAFTING_TYPE_JEWELRYCRAFTING)
end

-- ---- doing ----

local function busy()
	return asks(IsAwaitingCraftingProcessResponse)
end

-- Is there still something for it to do at this station?
function D:Wanted()
	return self.station ~= nil and not self.finished and (self.saved.on or self.forced)
end

local function showWaiting()
	show("working", "Waiting for other crafting to finish...")
end

-- Look again once the station has been quiet for a moment.
function D:Wake()
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Check")
	if self.waiting then
		return -- it goes on by itself once these are gone
	end
	if not self:Wanted() then
		if self.working then
			hide()
		end
		return
	end
	show("working", "Checking your backpack...")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Check", self.SETTLE_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Check")
		D:Step()
	end)
end

-- Says what went, in one line, once everything at this station is done.
local function tellGone()
	if #D.gone > 0 then
		say("AutoDeconstruct broke down " .. #D.gone .. ": " .. names(D.gone, D.MOST_NAMES) .. ".")
	end
	D.gone = {}
end

-- Everything at this station is done. `kind` and `message` say how it ended, when it was not
-- simply done.
local function finish(kind, message)
	if kind then
		show(kind, message)
	elseif #D.gone > 0 then
		show("done", "Done: " .. items(#D.gone) .. " broken down")
	else
		show("nothing", "Nothing to break down")
	end
	tellGone()
	D.finished, D.forced = true, false
end

-- Some would not go: how many did, and how many did not.
local function finishShort(left)
	if #D.gone > 0 then
		finish("trouble", items(#D.gone) .. " broken down, " .. left .. " could not be")
	else
		finish("trouble", "Could not break down " .. items(left))
	end
end

local function send()
	if IsProtectedFunction and IsProtectedFunction("SendDeconstructMessage") and CallSecureProtected then
		CallSecureProtected("SendDeconstructMessage")
	else
		SendDeconstructMessage()
	end
end

-- Breaks down the next message's worth, if there is any and the station is quiet.
function D:Step()
	if self.waiting or not self:Wanted() then
		return
	end
	if busy() then
		showWaiting()
		return -- the game says when it is done, and that wakes it
	end
	local list = self.Sort(self.station).go
	if #list == 0 then
		if self.forced and #self.gone == 0 then
			say("AutoDeconstruct: there is nothing here to break down. /dc check says what it keeps, and why.")
		end
		finish()
		return
	end
	if self.private then
		say("AutoDeconstruct: the game does not let add-ons break things down here. /dc check lists what it would, for you to do by hand.")
		finish("trouble", "The game does not let add-ons break things down here")
		return
	end
	local most = MAX_ITEM_SLOTS_PER_DECONSTRUCTION or 100
	local batch = {}
	PrepareDeconstructMessage()
	for _, piece in ipairs(list) do
		if #batch >= most or not AddItemToDeconstructMessage(BAG_BACKPACK, piece.slot, 1) then
			break
		end
		batch[#batch + 1] = piece
	end
	if #batch == 0 then
		finishShort(#list)
		return
	end
	self.waiting = batch
	local done = #self.gone
	show("working", "Breaking down " .. items(done + #list) .. (done > 0 and ": " .. done .. " done..." or "..."))
	send()
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Wait", self.WAIT_MS, function()
		D:Landed(true)
	end)
end

-- Which of the message's pieces are gone? Called a moment after the game says it is done, and
-- once more when time is up.
function D:Landed(timeUp)
	local batch = self.waiting
	if not batch then
		return
	end
	local gone = {}
	for _, piece in ipairs(batch) do
		if GetItemLink(BAG_BACKPACK, piece.slot, LINK_STYLE_BRACKETS) ~= piece.link then
			gone[#gone + 1] = piece
		end
	end
	if #gone == 0 and not timeUp then
		return
	end
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Wait")
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Landed")
	self.waiting = nil
	for _, piece in ipairs(gone) do
		self.gone[#self.gone + 1] = piece
	end
	if #gone == 0 then
		finishShort(#self.Sort(self.station).go)
		say("AutoDeconstruct could not break down " .. names(batch, self.MOST_NAMES) .. ". It will try again at the next station.")
		return
	end
	if not self:Wanted() then
		finish() -- switched off part way
		return
	end
	self:Step()
end

function D:Opened(craft, mode)
	local universal = CRAFTING_INTERACTION_MODE_UNIVERSAL_DECONSTRUCTION ~= nil and mode == CRAFTING_INTERACTION_MODE_UNIVERSAL_DECONSTRUCTION
	self.station = { craft = craft, universal = universal }
	self.finished, self.forced, self.waiting, self.gone = false, false, nil, {}
	self:Wake()
end

function D:Closed()
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Check")
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Wait")
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Landed")
	self.waiting = nil
	if self.working then
		hide()
	end
	tellGone()
	self.station, self.forced = nil, false
end

-- The game has finished something at the station: ours, or another add-on's.
function D:CraftDone()
	if self.waiting then
		EVENT_MANAGER:RegisterForUpdate(NAME .. "Landed", self.LANDED_MS, function()
			EVENT_MANAGER:UnregisterForUpdate(NAME .. "Landed")
			D:Landed(false)
		end)
	else
		self:Wake()
	end
end

-- Do it now, at this station, whether or not it is on for this character.
function D:Now()
	if not self.station then
		say("AutoDeconstruct: open a crafting station first, then /dc now (or the button in the settings).")
		return
	end
	self.finished, self.forced = false, true
	self:Wake()
end

function D:Set(key, value)
	self.saved[key] = value
	if key == "show" then
		if not value then
			hide()
		end
	elseif self.station then
		self.finished = false
		self:Wake()
	end
end

-- ---- chat ----

function D.Command(text)
	local word = string.match(string.lower(text or ""), "^%s*(%a+)")
	if word == "on" or word == "off" then
		D:Set("on", word == "on")
		say(status())
	elseif word == "purple" then
		D:Set("purple", not D.saved.purple)
		say(status())
	elseif word == "show" then
		D:Set("show", not D.saved.show)
		say(status())
	elseif isRole(word) then
		D:Set("role", word)
		say(status())
	elseif word == "check" then
		for _, line in ipairs(D.Report()) do
			say(line)
		end
	elseif word == "now" then
		D:Now()
	else
		say(HELP)
		say(status())
	end
end

-- ---- the settings menu, when the settings library is installed ----

local function addSettings()
	local lib = LibHarvensAddonSettings
	local panel = lib and lib:AddAddon(NAME)
	if not panel then
		return
	end
	local function tick(label, tooltip, key)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = D.DEFAULTS[key],
			getFunction = function()
				return D.saved[key]
			end,
			setFunction = function(value)
				D:Set(key, value and true or false)
			end,
		}
	end
	local roles = {
		{ name = "From attribute points", data = "auto" },
		{ name = "Magicka", data = "magicka" },
		{ name = "Stamina", data = "stamina" },
		{ name = "Health (tank)", data = "health" },
	}
	panel:AddSettings({
		tick(
			"Break down on this character",
			"At a crafting station, white and green gear in your backpack is broken down, and blue made for another role. Breaking down destroys the item. Locked items, Armoury gear, set pieces not in your Sticker Book and traits still to research are always kept. Each character has its own switches.",
			"on"
		),
		tick("Off-role purple too", "Purple gear made for another role is broken down too. Gold never is.", "purple"),
		tick(
			"Show a message on screen",
			"At a crafting station, says at the top of the screen when it is checking your backpack, when it is breaking things down, and when it is done.",
			"show"
		),
		{
			type = lib.ST_DROPDOWN,
			label = "This character's role",
			tooltip = "Blue (and purple, if allowed) whose glyph is for another role is broken down. From attribute points: the one with the most points; with a tie, blue and purple are kept.",
			items = roles,
			default = roles[1].name,
			getFunction = function()
				for _, choice in ipairs(roles) do
					if choice.data == D.saved.role then
						return choice.name
					end
				end
				return roles[1].name
			end,
			setFunction = function(_, name)
				for _, choice in ipairs(roles) do
					if choice.name == name then
						D:Set("role", choice.data)
					end
				end
			end,
		},
		{
			type = lib.ST_BUTTON,
			label = "Break down now",
			buttonText = "Break down now",
			tooltip = "At a crafting station: breaks down what your switches allow, even when it is off for this character.",
			clickHandler = function()
				D:Now()
			end,
		},
	})
end

-- ---- start ----

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	AutoDeconstructSaved, D.saved = D.Load(AutoDeconstructSaved)
	D.station, D.waiting, D.finished, D.forced, D.gone = nil, nil, false, false, {}
	D.private = IsPrivateFunction ~= nil and IsPrivateFunction("SendDeconstructMessage") or false
	D.working = false
	build()

	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFTING_STATION_INTERACT, function(_, craft, _, mode)
		D:Opened(craft, mode)
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_END_CRAFTING_STATION_INTERACT, function()
		D:Closed()
	end)
	if EVENT_CRAFT_STARTED then
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_STARTED, function()
			if not D.waiting then
				EVENT_MANAGER:UnregisterForUpdate(NAME .. "Check") -- another add-on is crafting: wait for it
				if D:Wanted() then
					showWaiting()
				end
			end
		end)
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function()
		D:CraftDone()
	end)
	if EVENT_CRAFT_FAILED then
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function()
			D:CraftDone()
		end)
	end

	SLASH_COMMANDS["/autodeconstruct"] = D.Command
	SLASH_COMMANDS["/dc"] = D.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
