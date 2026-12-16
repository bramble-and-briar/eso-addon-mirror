-- AutoLearn: learns the recipes and furnishing plans in your bag that this character does not know.
--
-- Learning one uses it up, so each character is switched on by itself: an alt does not eat what
-- your crafter needed. Motifs have their own switch, and so do purple and gold ones, and both are
-- off to begin with. Anything you have locked is never touched.
--
-- It learns one at a time, out of combat and with no menu open, and checks that each one was
-- learned before starting the next.

AutoLearn = AutoLearn or {}
local A = AutoLearn
local NAME = "AutoLearn"

A.SETTLE_MS = 1500 -- how long the bag must be quiet before it looks
A.WAIT_MS = 3000 -- how long it gives the game to learn one
A.TRIES = 2 -- how often it tries the same one
A.MAX_FAILURES = 2 -- how many in a row may fail before it stops for now
A.MOST_NAMES = 3 -- how many it names when it tells you what it left
A.DEFAULTS = { on = false, motifs = false, valuable = false }

local HELP = "AutoLearn: /al on or /al off (for this character), /al motifs (learn motifs too, on or off), "
	.. "/al valuable (purple and gold too, on or off), /al check (what it would learn and what it leaves, and why), /al now (do it now)."

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

-- ---- what is kept ----

function A.Sane(saved)
	local out = {}
	for key, default in pairs(A.DEFAULTS) do
		out[key] = default
		if type(saved) == "table" and type(saved[key]) == "boolean" then
			out[key] = saved[key]
		end
	end
	return out
end

-- What the game kept, with this character's own switches made whole. Returns the table for the
-- game to keep and this character's part of it.
function A.Load(kept)
	local characters = type(kept) == "table" and type(kept.characters) == "table" and kept.characters or {}
	local id = GetCurrentCharacterId and GetCurrentCharacterId() or nil
	if type(id) ~= "string" or id == "" then
		id = "all"
	end
	characters[id] = A.Sane(characters[id])
	return { characters = characters }, characters[id]
end

-- ---- reading the game ----

-- Does this character know it already? The game has one question for recipes and plans and another
-- for motifs, and answers "no" to the wrong one. nil when it is a motif that cannot be asked about.
function A.Known(item)
	if not item.motif then
		return IsItemLinkRecipeKnown(item.link)
	end
	if IsItemLinkBook and IsItemLinkBookKnown and IsItemLinkBook(item.link) then
		return IsItemLinkBookKnown(item.link)
	end
	return nil
end

-- Is it purple or gold? One whose colour cannot be read is taken to be.
local function isValuable(link)
	local quality = GetItemLinkDisplayQuality and GetItemLinkDisplayQuality(link)
	return quality == nil or quality >= (ITEM_DISPLAY_QUALITY_ARTIFACT or 4)
end

-- Are this character's crafting ranks high enough? The same sum the game does for its tooltip.
local function rankIsEnough(link)
	if not GetNonCombatBonus then
		return true
	end
	if GetItemLinkRecipeNumTradeskillRequirements and GetNonCombatBonusLevelTypeForTradeskillType then
		for i = 1, GetItemLinkRecipeNumTradeskillRequirements(link) do
			local craft, level = GetItemLinkRecipeTradeskillRequirement(link, i)
			if GetNonCombatBonus(GetNonCombatBonusLevelTypeForTradeskillType(craft)) < level then
				return false
			end
		end
	end
	if GetItemLinkRecipeQualityRequirement and NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL then
		local needed = GetItemLinkRecipeQualityRequirement(link)
		if needed > 0 and GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL) < needed then
			return false
		end
	end
	return true
end

-- Would the game's own Use do anything with it?
local function canBeUsed(slot)
	if IsItemUsable then
		local usable, onlyFromQuickslot = IsItemUsable(BAG_BACKPACK, slot)
		if not usable or onlyFromQuickslot then
			return false
		end
	end
	return CanInteractWithItem == nil or CanInteractWithItem(BAG_BACKPACK, slot)
end

-- Why an item is left alone, or nil when it is to be learned.
local function whyNot(item)
	local known = A.Known(item)
	if known then
		return "known"
	elseif IsItemPlayerLocked and IsItemPlayerLocked(BAG_BACKPACK, item.slot) then
		return "locked"
	elseif item.motif and not A.saved.motifs then
		return "motifs"
	elseif isValuable(item.link) and not A.saved.valuable then
		return "valuable"
	elseif not item.motif and not rankIsEnough(item.link) then
		return "rank"
	elseif known == nil or not canBeUsed(item.slot) then
		return "unusable"
	end
end

-- Every recipe, plan and motif in the bag, sorted by what is to be done with it:
-- { learn = { item, ... }, locked = { ... }, motifs = { ... }, ... }. Each kind is listed once,
-- however many copies there are.
function A.Sort()
	local sorted, seen = { learn = {} }, {}
	for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
		local itemType = GetItemType(BAG_BACKPACK, slot)
		if itemType ~= nil and (itemType == ITEMTYPE_RECIPE or itemType == ITEMTYPE_RACIAL_STYLE_MOTIF) then
			local item = {
				slot = slot,
				link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_BRACKETS),
				motif = itemType == ITEMTYPE_RACIAL_STYLE_MOTIF,
			}
			local pile = whyNot(item) or "learn"
			if not seen[pile .. item.link] then
				seen[pile .. item.link] = true
				sorted[pile] = sorted[pile] or {}
				table.insert(sorted[pile], item)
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

local function status()
	local saved = A.saved
	return "AutoLearn is " .. (saved.on and "on" or "off") .. " for this character. Motifs: "
		.. (saved.motifs and "learned" or "left alone") .. ". Purple and gold: " .. (saved.valuable and "learned" or "left alone") .. "."
end

A.PILES = {
	{ key = "learn", text = "Would learn: " },
	{ key = "valuable", text = "Left because they are purple or gold: ", after = " /al valuable lets it learn them." },
	{ key = "motifs", text = "Motifs are off: ", after = " /al motifs lets it learn them." },
	{ key = "locked", text = "Locked by you: " },
	{ key = "rank", text = "Your crafting rank is too low: " },
	{ key = "unusable", text = "The game says these cannot be used now: " },
}

-- What it would learn and what it leaves, in lines for chat. It changes nothing.
function A.Report()
	local lines = { status() }
	if A.private then
		lines[#lines + 1] = "The game does not let add-ons learn recipes here, so this is a list for you to do by hand."
	end
	local sorted, any = A.Sort(), false
	for _, pile in ipairs(A.PILES) do
		if sorted[pile.key] and #sorted[pile.key] > 0 then
			any = true
			lines[#lines + 1] = pile.text .. names(sorted[pile.key]) .. "." .. (pile.after or "")
		end
	end
	if not any then
		lines[#lines + 1] = "Nothing in your bag is new to this character."
	end
	return lines
end

-- Says once about each purple or gold one it left, so that leaving it does not look like a fault.
local function tellLeft(list)
	local new = {}
	for _, item in ipairs(list or {}) do
		if not A.told[item.link] then
			A.told[item.link] = true
			new[#new + 1] = item
		end
	end
	if #new > 0 then
		say("AutoLearn left " .. names(new, A.MOST_NAMES) .. " for you, being purple or gold. "
			.. "'Purple and gold too' in the settings, or /al valuable, lets it learn them.")
	end
	return #new > 0
end

-- ---- doing ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

-- Only out of a fight, alive, and with no menu open.
function A:Allowed()
	if IsUnitInCombat and IsUnitInCombat("player") then
		return false
	end
	if IsUnitDead and IsUnitDead("player") then
		return false
	end
	if (HUD_SCENE or HUD_UI_SCENE) and not (showing(HUD_SCENE) or showing(HUD_UI_SCENE)) then
		return false
	end
	return true
end

-- Something changed: look again once things have been quiet for a moment.
function A:Wake()
	if not (self.saved.on or self.forced) then
		return
	end
	if not self:Allowed() then
		self.pending = true
		return
	end
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Check")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Check", self.SETTLE_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Check")
		A:Step()
	end)
end

-- The moment became right again (the fight ended, the menu closed).
function A:Resume()
	if self.pending then
		self.pending = false
		self:Wake()
	end
end

-- Learns the next one, if there is one and this is the moment for it.
function A:Step()
	if self.waiting or self.stopped or not (self.saved.on or self.forced) then
		return
	end
	if not self:Allowed() then
		self.pending = true
		return
	end
	local sorted = self.Sort()
	local item
	for _, candidate in ipairs(sorted.learn) do
		if (self.tries[candidate.link] or 0) < self.TRIES then
			item = candidate
			break
		end
	end
	if not item then
		local told = tellLeft(sorted.valuable)
		if self.forced and not self.didOne and not told then
			say("AutoLearn: there is nothing in your bag to learn. /al check says what it leaves, and why.")
		end
		self.forced = false
		return
	end
	if self.private then
		self.stopped, self.forced = true, false
		say("AutoLearn: the game does not let add-ons learn recipes here. /al check lists the new ones for you to do by hand.")
		return
	end
	-- Nothing tells an add-on that you have left the water or that a cooldown is over, so it looks again.
	local cooldown = GetItemCooldownInfo and GetItemCooldownInfo(BAG_BACKPACK, item.slot) or 0
	if cooldown > 0 or (IsUnitSwimming and IsUnitSwimming("player")) then
		self:Wake()
		return
	end
	self.waiting = item
	if IsProtectedFunction and IsProtectedFunction("UseItem") and CallSecureProtected then
		CallSecureProtected("UseItem", BAG_BACKPACK, item.slot)
	else
		UseItem(BAG_BACKPACK, item.slot)
	end
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Wait", self.WAIT_MS, function()
		A:Landed(true)
	end)
end

-- Was it learned? Called when the game says something was, when the bag changes, and once more
-- when time is up.
function A:Landed(timeUp)
	local item = self.waiting
	if not item then
		return
	end
	local learned = self.Known(item)
	if not learned and not timeUp then
		return
	end
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Wait")
	self.waiting = nil
	if learned then
		self.failures = 0
		self.didOne = true
		say("AutoLearn learned " .. item.link .. ".")
	else
		self.tries[item.link] = (self.tries[item.link] or 0) + 1
		if self.tries[item.link] >= self.TRIES then
			self.didOne = true
			self.failures = self.failures + 1
			say("AutoLearn could not learn " .. item.link .. ".")
			if self.failures >= self.MAX_FAILURES then
				self.stopped, self.forced = true, false
				say("AutoLearn has stopped trying for now: the game may not let add-ons learn recipes here. "
					.. "/al check still lists the new ones, and /al now tries again.")
				return
			end
		end
	end
	self:Wake()
end

-- Forget what failed before.
function A:Fresh()
	self.tries, self.failures, self.stopped = {}, 0, false
end

-- Do it now, whether or not it is on for this character.
function A:Now()
	self:Fresh()
	self.told, self.didOne, self.forced = {}, false, true
	if self:Allowed() then
		self:Step()
	else
		self.pending = true
		say("AutoLearn will do it as soon as you are out of the fight and the menus.")
	end
end

function A:Set(key, value)
	self.saved[key] = value
	self:Fresh()
	self:Wake()
end

-- ---- chat ----

function A.Command(text)
	local word = string.match(string.lower(text or ""), "^%s*(%a+)")
	if word == "on" or word == "off" then
		A:Set("on", word == "on")
		say(status())
	elseif word == "motifs" or word == "valuable" then
		A:Set(word, not A.saved[word])
		say(status())
	elseif word == "check" then
		for _, line in ipairs(A.Report()) do
			say(line)
		end
	elseif word == "now" then
		A:Now()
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
			default = A.DEFAULTS[key],
			getFunction = function()
				return A.saved[key]
			end,
			setFunction = function(value)
				A:Set(key, value and true or false)
			end,
		}
	end
	panel:AddSettings({
		tick(
			"Learn on this character",
			"Recipes and furnishing plans in your bag that this character does not know are learned once you are out of combat and the menus. Learning one uses it up. Each character has its own switches.",
			"on"
		),
		tick("Motifs too", "Learns motif books and chapters this character does not know.", "motifs"),
		tick(
			"Purple and gold too",
			"Off: purple and gold ones are left for you to learn or sell, and you are told about them. Anything you have locked is always left.",
			"valuable"
		),
		{
			type = lib.ST_BUTTON,
			label = "Learn now",
			buttonText = "Learn now",
			tooltip = "Learns what is in your bag as soon as you close the menus, even when it is off for this character, and tries again anything that failed.",
			clickHandler = function()
				A:Now()
			end,
		},
	})
end

-- ---- start ----

local function watchScene(scene)
	if scene then
		scene:RegisterCallback("StateChange", function(_, newState)
			if newState == SCENE_SHOWN then
				A:Resume()
			end
		end)
	end
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	AutoLearnSaved, A.saved = A.Load(AutoLearnSaved)
	A:Fresh()
	A.told, A.didOne, A.forced, A.pending, A.waiting = {}, false, false, false, nil
	A.private = IsPrivateFunction ~= nil and IsPrivateFunction("UseItem") or false

	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, _, _, _, reason)
		if bag ~= BAG_BACKPACK then
			return
		end
		if reason ~= nil and INVENTORY_UPDATE_REASON_DEFAULT ~= nil and reason ~= INVENTORY_UPDATE_REASON_DEFAULT then
			return
		end
		if A.waiting then
			A:Landed(false)
		else
			A:Wake()
		end
	end)
	if EVENT_MANAGER.AddFilterForEvent and REGISTER_FILTER_INVENTORY_UPDATE_REASON and INVENTORY_UPDATE_REASON_DEFAULT then
		EVENT_MANAGER:AddFilterForEvent(
			NAME,
			EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
			REGISTER_FILTER_INVENTORY_UPDATE_REASON,
			INVENTORY_UPDATE_REASON_DEFAULT
		)
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		A:Wake()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		if not inCombat then
			A:Resume()
		end
	end)
	if EVENT_PLAYER_ALIVE then
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ALIVE, function()
			A:Resume()
		end)
	end
	for _, event in pairs({ EVENT_RECIPE_LEARNED or false, EVENT_STYLE_LEARNED or false }) do
		if event then
			EVENT_MANAGER:RegisterForEvent(NAME, event, function()
				A:Landed(false)
			end)
		end
	end
	watchScene(HUD_SCENE)
	watchScene(HUD_UI_SCENE)

	SLASH_COMMANDS["/autolearn"] = A.Command
	SLASH_COMMANDS["/al"] = A.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
