-- AutoDialogue: gets you through daily and writ conversations.
--
-- It takes the quest, goes through the talk and hands it in. Story quests are left to you, unless
-- "Everything else too" is on. Whatever is on, it never picks for you when there is a real choice,
-- when the game marks an answer as important, or when an answer costs gold; and it never takes a
-- quest that came from using an item, since that uses the item up.
--
-- The game does not say whether a quest is a daily until it is in your journal. So a giver is
-- remembered: whoever last gave you a daily is taken to be giving another. The list below is only
-- a start, and only in English; everyone else is learned the first time, by name.
--
-- It waits a moment before it answers a page. If you or another add-on (a writ crafting one, say)
-- has answered by then, that page is left alone.

AutoDialogue = {}
local D = AutoDialogue
local NAME = "AutoDialogue"

D.DEFAULTS = { on = true, all = false }
D.PAUSE_MS = 50 -- how long other add-ons have to answer a page first
D.LEARN_S = 10 -- how soon after you take a quest the game must add it for its giver to be learned
D.MOST_STEPS = 40 -- answers in one conversation before it gives up
D.MOST_SEEN = 24 -- pages kept for /ad look

-- People and boards known to give dailies (the same ones DailiesTracker lists).
D.GIVERS = {
	"Alvur Baren", "Ardanir", "Arzorag", "Battlemaster Rivyn", "Battlereeve Tanerline",
	"Beleru Omoril", "Bolgrul", "Bolu", "Bounty Board", "Bounty Mission Board", "Bralthahawn",
	"Brihana", "Britta Silanus", "Bruccius Baenius", "Bursar of Tributes", "Cardea Gallus",
	"Chizbari the Chipper", "Clockwork Facilitator", "Commandant Salerius", "Conquest Missions Board",
	"Crusader Dalamar", "Deetum-Jas", "Dirge Truptor", "Druid Aishabeh", "Druid Gastoc",
	"Druid Peeska", "Esalinwe", "Fada at-Glina", "Fights-With-Tail", "Glirion the Redbeard", "Greban",
	"Grigerda", "Guruzug", "Guybert Flaubert", "Gwenyfe", "Heist Board", "Hidaver", "Hjorik",
	"Huntmaster Sorim-Nakar", "Ibrula", "Juline Courcelles", "Jurana", "Justiciar Farowel",
	"Justiciar Tanorian", "Kishka the Broker", "Lashburr Tooth-Breaker", "Lector Volonaro",
	"Legate Gallus", "Legionary Jaida", "Lieutenant Agrance", "Lliae the Quick", "Loncano",
	"Luna Beriel", "Mael", "Maj al-Ragath", "Marunji the Broker", "Master Malkhest", "Mederic Vyger",
	"Morlia", "Nelerien", "Nelldena", "Nendirume", "Nhalan", "Nisuzi", "Novice Holli", "Numani-Rasi",
	"Ordinator Nelyn", "Ordinator Tandasea", "Ordinator Tilena", "Parisse Plouff", "Prefect Antias",
	"Quintia Rullus", "Ralai", "Razgurug", "Reacquisition Board", "Ri'hirr", "Safa al-Satakalaam",
	"Sara Benele", "Scattered-Leaves", "Sister J'Reeza", "Speaker Terenus", "Swordthane Jylta",
	"Sylvian Herius", "Tinzen", "Traylan Omoril", "Tuwul", "Ufgra gra-Gum", "Urgarlag Chief-bane",
	"Valga Atrius", "Varo Hosidias", "Vaveli Indavel", "Vyctoria Girien", "Wayllod",
}

local HELP = "AutoDialogue: /ad dailies (dailies and writs on or off), /ad all (everything else too, on or off), "
	.. "/ad look (the last conversations, and what it did). Crouch before you talk to do one yourself."

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

-- A name without the grammar marks the game puts after it ("Hunts-in-Reeds^M").
local function clean(name)
	return type(name) == "string" and (string.gsub(name, "%^.*$", "")) or ""
end

-- Only names with true or false against them.
local function people(kept)
	local out = {}
	for name, value in pairs(type(kept) == "table" and kept or {}) do
		if type(name) == "string" and type(value) == "boolean" then
			out[name] = value
		end
	end
	return out
end

function D.Sane(kept)
	kept = type(kept) == "table" and kept or {}
	local out = { gives = people(kept.gives), takes = people(kept.takes), writs = people(kept.writs) }
	for key, default in pairs(D.DEFAULTS) do
		out[key] = default
		if type(kept[key]) == "boolean" then
			out[key] = kept[key]
		end
	end
	return out
end

-- ---- the kinds of answer ----

local function kinds(...)
	local out = {}
	for _, name in ipairs({ ... }) do
		local value = _G["CHATTER_" .. name]
		if value ~= nil then
			out[value] = name
		end
	end
	return out
end
-- Read when the add-on loads. Anything not named here (a shop, a bank, paying) is never picked.
local ASK, GIVE, PLACE, TALK

-- ---- what is in the journal ----

local REPEATS -- the kinds of repeat that count as a daily

function D.IsDaily(quest)
	local repeats = GetJournalQuestRepeatType(quest)
	return repeats ~= nil and REPEATS[repeats] == true
end

-- Whether a quest's current step names somebody, in what it still asks for.
local function names(quest, who)
	local function has(text)
		return type(text) == "string" and string.find(string.lower(text), who, 1, true) ~= nil
	end
	for step = 1, GetJournalQuestNumSteps(quest) or 0 do
		if GetJournalQuestStepInfo then
			local _, _, _, shown = GetJournalQuestStepInfo(quest, step)
			if has(shown) then
				return true
			end
		end
		for condition = 1, GetJournalQuestNumConditions(quest, step) or 0 do
			local text, _, _, isFail, isDone, _, isVisible = GetJournalQuestConditionInfo(quest, step, condition)
			if isVisible ~= false and not isFail and not isDone and has(text) then
				return true
			end
		end
	end
	return false
end

-- What the journal says about somebody: whether a daily, and only a daily, sends you to them, and
-- how many dailies and other quests are ready to hand in.
function D.Journal(name)
	local who = string.lower(name)
	local dailySends, otherSends, dailyReady, otherReady = false, false, 0, 0
	for quest = 1, MAX_JOURNAL_QUESTS or 25 do
		if IsValidQuestIndex(quest) then
			local daily = D.IsDaily(quest)
			local sends = who ~= "" and names(quest, who)
			if GetJournalQuestIsComplete(quest) then
				dailyReady = dailyReady + (daily and 1 or 0)
				otherReady = otherReady + (daily and 0 or 1)
			end
			dailySends = dailySends or (daily and sends)
			otherSends = otherSends or (not daily and sends)
		end
	end
	return dailySends and not otherSends, dailyReady, otherReady
end

-- Whether a reward would take a currency over what you can carry. The game asks first, so it is
-- left to ask.
local function tooMuch(quest)
	if not (GetCurrencyTypeFromRewardType and GetCurrencyPlayerStoredLocation and GetMaxPossibleCurrency) then
		return false
	end
	for reward = 1, GetJournalQuestNumRewards(quest) or 0 do
		local rewardType, _, amount = GetJournalQuestRewardInfo(quest, reward)
		local currency = GetCurrencyTypeFromRewardType(rewardType)
		if currency ~= nil and currency ~= CURT_NONE then
			local where = GetCurrencyPlayerStoredLocation(currency)
			if GetCurrencyAmount(currency, where) + (amount or 0) > GetMaxPossibleCurrency(currency, where) then
				return true
			end
		end
	end
	return false
end

-- ---- the conversation ----

-- D.talk is the conversation: name, byHand (you crouched), answered (somebody has picked
-- something), mine (the add-on has), last (whether the last pick was the add-on's), done (it took
-- or handed in a quest), steps, and picked.
-- D.page is what is on screen: kind ("start", "talk", "offer" or "reward"), body, quest, and
-- answered, once anybody has answered it.
-- D.saved is the switches, and by name: gives (whoever last gave you a daily), takes (whoever
-- last took one) and writs (the boards that give crafting writs).

function D.Gives(name)
	local learned = D.saved.gives[name]
	if learned ~= nil then
		return learned
	end
	return D.known[name] == true
end

-- Whether another add-on is there to take the crafting writs. Lazy Writ Creator is, unless its own
-- switch for it is off; which crafts it takes is set there too, so none are taken behind its back.
local function writsAreTaken()
	if type(WritCreater) ~= "table" then
		return false
	end
	local ok, on = pcall(function()
		return WritCreater:GetSettings().autoAccept
	end)
	return ok and on == true
end

local function talkNow()
	local name = clean(GetUnitName("interact"))
	if name == "" then
		name = D.touched or "" -- a board or a crate, which has a name only as you touch it
	end
	if not D.talk or D.talk.name ~= name then
		D.talk = { name = name, steps = 0, picked = {} }
		if GetUnitStealthState and STEALTH_STATE_NONE then
			D.talk.byHand = GetUnitStealthState("player") ~= STEALTH_STATE_NONE
		end
	end
	return D.talk
end

local function readOptions()
	local options = {}
	for index = 1, GetChatterOptionCount() or 0 do
		local text, kind, cost, important, seen = GetChatterOption(index)
		options[index] = { index = index, text = text or "", kind = kind, cost = cost, important = important, seen = seen }
	end
	return options
end

-- The same answer to the same words is given once, so a conversation that goes in a circle is
-- walked round once.
local function key(page, option)
	return page.body .. "\n" .. tostring(option.kind) .. "\n" .. option.text
end

-- Which answer to pick, or nil and why not. `close` says the conversation is finished with.
function D.Choose(talk, page)
	local options = page.options
	local all = D.saved.all
	local asks, gives, places, topics, others = {}, {}, {}, {}, 0
	for _, option in ipairs(options) do
		if option.important then
			return nil, "left to you: an answer is marked important"
		end
		local fresh = not talk.picked[key(page, option)]
		if ASK[option.kind] then
			asks[#asks + 1] = fresh and option or nil
		elseif GIVE[option.kind] then
			gives[#gives + 1] = fresh and option or nil
		elseif PLACE[option.kind] then
			places[#places + 1] = fresh and option or nil
		elseif TALK[option.kind] then
			topics[#topics + 1] = fresh and option or nil
		else
			others = others + 1
		end
	end

	local sent, dailyReady, otherReady = D.Journal(talk.name)
	local takes = D.saved.takes[talk.name] == true
	-- The page after this one says which quest it is, and only a daily's reward is taken there.
	if #gives > 0 and (all or takes or sent or (dailyReady > 0 and otherReady == 0)) then
		return gives[1]
	end
	if #places > 0 and (all or takes or sent) then
		return places[1]
	end
	if #asks > 0 and (all or D.Gives(talk.name)) then
		-- A writ board lists one for each craft, and each is taken. Anywhere else (Cyrodiil's
		-- mission boards, say) several are a choice.
		local writs = D.saved.writs[talk.name] == true
		if writs and writsAreTaken() then
			return nil, "left to your writ add-on"
		elseif writs or #asks == 1 then
			return asks[1]
		end
		return nil, "left to you: there is a choice of quests"
	end

	if page.kind == "start" then
		if #options == 1 and #topics == 1 and not topics[1].seen and (all or sent) then
			return topics[1]
		end
		if talk.done and #asks + #gives + #places + others == 0 then
			return nil, "finished, and closed", true
		end
		return nil, #options == 0 and "nothing to pick" or "left to you"
	end
	if not (all or talk.mine) then
		return nil, "left to you"
	end
	if #options == 1 and #topics == 1 then
		return topics[1]
	end
	if #options == 0 then
		if talk.last then
			return nil, "finished, and closed", true
		end
		return nil, "left open for you to read"
	end
	return nil, others > 0 and "left to you" or #options > 1 and "left to you: there is a choice" or "left to you: it goes in a circle"
end

local function act(talk, page, what, ...)
	page.answered = true
	talk.steps = talk.steps + 1
	talk.mine = true
	D.acting = true
	what(...)
	D.acting = false
end

-- Answers the page on screen, if it is one to answer. Returns what it did, or why it did not.
local function answer(talk, page)
	local saved = D.saved
	if not (saved.on or saved.all) then
		return "switched off"
	elseif talk.byHand then
		return "left to you: you were crouching"
	elseif IsUnderArrest and IsUnderArrest() then
		return "left to you: a guard is after you"
	elseif IsInteractingWithMyCompanion and IsInteractingWithMyCompanion() then
		return "left to you: your companion"
	elseif talk.steps >= D.MOST_STEPS then
		return "given up: too long"
	end

	if page.kind == "offer" then
		if not talk.answered then
			return "left to you: it came from an item"
		elseif not (saved.all or D.Gives(talk.name)) then
			return "left to you: not known to give dailies yet"
		end
		talk.done = true
		act(talk, page, AcceptOfferedQuest)
		return "took the quest"
	elseif page.kind == "reward" then
		if not (saved.all or D.IsDaily(page.quest)) then
			return "left to you: not a daily"
		elseif tooMuch(page.quest) then
			return "left to you: no room for all of the reward"
		end
		talk.done = true
		act(talk, page, CompleteQuest)
		return "handed it in"
	end

	local option, why, close = D.Choose(talk, page)
	if option then
		act(talk, page, SelectChatterOption, option.index)
		return "picked " .. option.text
	end
	local interaction = GetInteractionType and GetInteractionType()
	if close and interaction ~= nil and (interaction == INTERACTION_CONVERSATION or interaction == INTERACTION_QUEST) then
		act(talk, page, EndInteraction, interaction)
	end
	return why
end

local function note(talk, page, result)
	local parts = {}
	for _, option in ipairs(page.options) do
		local kind = ASK[option.kind] or GIVE[option.kind] or PLACE[option.kind] or TALK[option.kind] or tostring(option.kind)
		parts[#parts + 1] = option.text .. " (" .. kind .. ")"
	end
	local what = page.kind == "offer" and "a quest is offered" or page.kind == "reward" and "a reward is shown" or table.concat(parts, "; ")
	D.seen[#D.seen + 1] = talk.name .. ": " .. (what ~= "" and what or "no answers") .. " > " .. result
	while #D.seen > D.MOST_SEEN do
		table.remove(D.seen, 1)
	end
end

local function frame()
	return GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
end

-- Somebody has answered: you, this add-on or another. Another add-on can be told of a page before
-- this one is, and answer it there and then. The page known here has been answered already (or
-- there is none), so the answer is to the page this add-on is about to be told of.
local function answered()
	if D.page and not D.page.answered then
		D.page.answered = true
	elseif not D.acting then
		D.early = frame()
	end
end

local function newPage(kind, body, quest)
	local talk = talkNow()
	local page = { kind = kind, body = type(body) == "string" and body or "", quest = quest, options = {} }
	page.answered = D.early ~= nil and D.early == frame()
	D.early = nil
	D.page = page
	zo_callLater(function()
		if D.page ~= page then
			return
		end
		if kind == "start" or kind == "talk" then
			page.options = readOptions()
		end
		if page.answered then
			note(talk, page, "already answered, by you or another add-on")
		else
			note(talk, page, answer(talk, page))
		end
	end, D.PAUSE_MS)
end

-- ---- learning ----

local function learn(quest, name)
	local taken = D.taken
	D.taken = nil
	if not taken or taken.name == "" or (GetFrameTimeSeconds and GetFrameTimeSeconds() - taken.at > D.LEARN_S) then
		return
	end
	local daily = D.IsDaily(quest)
	if taken.mine and not daily and not D.saved.all then
		say("AutoDialogue: " .. clean(name) .. " is not a daily, sorry. " .. taken.name
			.. " is left to you from now on, until you take a daily there.")
	end
	D.saved.gives[taken.name] = daily
	if daily and GetJournalQuestType and QUEST_TYPE_CRAFTING ~= nil and GetJournalQuestType(quest) == QUEST_TYPE_CRAFTING then
		D.saved.writs[taken.name] = true
	end
end

-- ---- chat ----

local function status()
	return "Dailies and writs: " .. (D.saved.on and "on" or "off") .. ". Everything else too: " .. (D.saved.all and "on" or "off") .. "."
end

function D.Command(args)
	local word = string.match(string.lower(args or ""), "^%s*(%S*)")
	if word == "dailies" then
		D.saved.on = not D.saved.on
		say("AutoDialogue: " .. status())
	elseif word == "all" then
		D.saved.all = not D.saved.all
		say("AutoDialogue: " .. status())
	elseif word == "look" then
		if #D.seen == 0 then
			say("AutoDialogue: you have not talked to anybody since you logged in.")
		end
		for _, line in ipairs(D.seen) do
			say(line)
		end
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
	local function tick(label, tooltip, name)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = D.DEFAULTS[name],
			getFunction = function()
				return D.saved[name]
			end,
			setFunction = function(value)
				D.saved[name] = value and true or false
			end,
		}
	end
	panel:AddSettings({
		tick(
			"Dailies and writs",
			"Takes daily quests and writs, goes through the talk and hands them in. Someone new is left to you the first time they give you a daily, and remembered. Crouch before you talk to do a conversation yourself.",
			"on"
		),
		tick(
			"Everything else too",
			"Does the same for every other conversation, story quests included. Real choices, answers marked important and anything that costs gold are still left to you.",
			"all"
		),
	})
end

-- ---- start ----

local function watch(name, fn)
	if ZO_PreHook and type(_G[name]) == "function" then
		ZO_PreHook(name, function(...)
			fn(...)
			return false -- and let it go ahead
		end)
	end
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	D.saved = D.Sane(AutoDialogueSaved)
	AutoDialogueSaved = D.saved
	D.touched, D.talk, D.page, D.taken, D.early, D.acting, D.seen, D.known = nil, nil, nil, nil, nil, false, {}, {}
	for _, name in ipairs(D.GIVERS) do
		D.known[name] = true
	end
	ASK = kinds("START_NEW_QUEST_BESTOWAL")
	GIVE = kinds("START_COMPLETE_QUEST")
	PLACE = kinds("START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS")
	TALK = kinds("START_TALK", "TALK_CHOICE")
	REPEATS = {}
	for _, name in ipairs({ "DAILY", "WEEKLY", "MONTHLY", "EVENT_RESET", "REPEATABLE_PER_DURATION" }) do
		local value = _G["QUEST_REPEAT_" .. name]
		if value ~= nil then
			REPEATS[value] = true
		end
	end

	-- Whoever answers, the page is answered.
	watch("SelectChatterOption", function(index)
		local talk, page = talkNow(), D.page
		talk.answered = true
		talk.last = D.acting == true
		if page then
			local text, kind = GetChatterOption(index)
			talk.picked[key(page, { text = text or "", kind = kind })] = true
		end
		answered()
	end)
	watch("AcceptOfferedQuest", function()
		local talk = talkNow()
		if talk.answered then
			D.taken = { name = talk.name, mine = D.acting == true, at = GetFrameTimeSeconds and GetFrameTimeSeconds() or 0 }
		end
		answered()
	end)
	watch("CompleteQuest", answered)

	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CHATTER_BEGIN, function()
		newPage("start", GetChatterGreeting and GetChatterGreeting())
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CONVERSATION_UPDATED, function(_, body)
		newPage("talk", body)
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_OFFERED, function()
		newPage("offer")
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_COMPLETE_DIALOG, function(_, quest)
		newPage("reward", nil, quest)
		local name = D.talk.name
		if name ~= "" then
			D.saved.takes[name] = D.IsDaily(quest) or nil
		end
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CHATTER_END, function()
		D.talk, D.page, D.touched = nil, nil, nil
	end)
	if EVENT_CLIENT_INTERACT_RESULT then
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CLIENT_INTERACT_RESULT, function(_, _, name)
			D.touched = clean(name)
		end)
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_ADDED, function(_, quest, name)
		learn(quest, name)
	end)

	SLASH_COMMANDS["/autodialogue"] = D.Command
	SLASH_COMMANDS["/ad"] = D.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
