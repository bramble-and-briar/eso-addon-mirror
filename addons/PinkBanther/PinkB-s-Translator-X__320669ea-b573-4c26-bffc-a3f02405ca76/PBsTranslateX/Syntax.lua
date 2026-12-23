-- PB's Translate X -- English sentence structure, read as a tree
--
-- Grammar.lua reads a sentence in one pass and writes Japanese as it goes. That is fast and
-- handles the short calls of PvP chat, but it has no memory of structure: it cannot say where
-- a noun phrase ends, which verb an adverb belongs to, or that "what I'm doing" is one unit
-- inside "I have no idea what I'm doing". This file reads a whole segment into a tree first
-- (Syntax.lua), and SyntaxGen.lua writes the Japanese from the tree.
--
-- It only answers when it understood every word: one complete analysis of the whole segment
-- that leaves nothing over. Anything else -- a call with no verb, a word it cannot place, a
-- construction it does not know -- returns nil and the old engine translates the segment as
-- before. So a gap here costs nothing; a wrong tree costs a worse line than before, which is
-- why the tests compare the two engines on every sentence in the test files.
--
-- The parser is a packrat recursive descent: each rule is asked "what can start here?" and
-- answers with every position it could end at, best analysis for each, remembered. English
-- word order is ambiguous in exactly the places a single pass guesses at (is "start" a noun in
-- "does the trial start tonight"?), and a parser that keeps both and lets the rest of the
-- sentence decide gets those right without a special case for each.
--
-- Lua 5.1: no goto, no integer division, at most 60 upvalues in a function -- so the shared
-- word lists live in one table (L) and the rules are methods.

PBsTranslateX = PBsTranslateX or {}
local T = PBsTranslateX

local S = { enabled = true }
T.Syntax = S

local L = {}
S.L = L

-- ---------------------------------------------------------------------------------------
-- Word lists. Grammar words are recognised by spelling, the way Grammar.lua does it.
-- ---------------------------------------------------------------------------------------

L.BE = {
	am = { person = 1 }, is = { person = 3 }, are = {}, was = { past = true }, were = { past = true },
	be = { base = true }, been = { participle = true }, being = { gerund = true },
}
L.DO = { ["do"] = {}, does = {}, did = { past = true } }
L.HAVE = { have = {}, has = {}, had = { past = true } }
L.MODAL = {
	will = "will", would = "would", shall = "shall", can = "can", could = "could",
	should = "should", must = "must", may = "may", might = "might",
}
L.NEG = { ["not"] = true, never = true }
L.ART = { a = "indef", an = "indef", the = "def" }

-- A word that can only be the subject of its clause, and whom it stands for.
L.SUBJECT_PRON = { i = true, you = true, we = true, they = true, he = true, she = true, it = true }
L.OBJECT_PRON = { me = true, us = true, him = true, them = true, her = true, it = true, you = true }

-- Coordinating conjunctions join two clauses of equal rank.
L.CO = { ["and"] = "and", but = "but", ["or"] = "or", so = "so", ["then"] = "then" }

-- Subordinating conjunctions put one clause under another. kind picks the Japanese ending.
L.SUB = {
	["if"] = "if", unless = "unless", when = "when", ["while"] = "while", ["until"] = "until",
	because = "because", since = "since", although = "although", though = "although",
	["even if"] = "even_if", ["even though"] = "even_though", ["even when"] = "even_when",
	["whether or not"] = "whether_or_not", ["as long as"] = "as_long_as", ["so long as"] = "as_long_as", ["as soon as"] = "as_soon_as", ["in case"] = "in_case",
	["now that"] = "now_that", ["seeing that"] = "because",
	["as if"] = "as_if", ["as though"] = "as_if", ["so that"] = "so_that", ["by the time"] = "by_the_time",
	supposing = "supposing", assuming = "supposing", ["provided that"] = "provided_that",
	["right after"] = "right_after", ["right before"] = "right_before", ["right when"] = "right_when", ["right as"] = "right_when",
	after = "after", before = "before", once = "when", whenever = "whenever", wherever = "wherever", ["every time"] = "whenever", ["every single time"] = "whenever",
}
-- Subordinators that are also prepositions: a clause only follows them if a subject does.
L.SUB_PREP = { after = true, before = true, since = true, ["until"] = true, ["while"] = false }

-- Verbs that take a clause as their object: "I think we should wait".
L.REPORT = {
	think = true, guess = true, believe = true, hope = true, know = true, say = true, feel = true,
	suppose = true, bet = true, hear = true, remember = true, forget = true, wonder = true,
	understand = true, mean = true, tell = true, realize = true, realise = true, notice = true,
	wish = true, admit = true, claim = true, explain = true, mention = true, discover = true,
	doubt = true, expect = true, imagine = true, assume = true, learn = true, find = true,
	agree = true, insist = true, suggest = true, warn = true, promise = true, show = true,
	see = true, ask = true, check = true, decide = true, worry = true, bet2 = true, ["make sure"] = true,
	["figure out"] = true, ["find out"] = true, ["look into"] = true, care = true, teach = true,
}
-- Verbs that can take a person object AND a that-clause ("tell me [that] you're ready").
-- Other REPORT verbs ("remember", "find", "forget") do not take NP + that-clause, so "the set he recommended" is a relative clause.
L.OBJ_THAT = {
	tell = true, warn = true, remind = true, promise = true, show = true, teach = true,
	ask = true, inform = true, assure = true, convince = true,
}
-- ... and those that take "to + verb": "I want to go".
L.TO_VERB = {
	want = "want", need = "need", try = "try", like = "like", love = "like", hate = "hate", plan = "plan",
	hope = "hope", wish = "want", decide = "decide", forget = "forget", remember = "remember",
	start = "start", begin = "start", continue = "continue", prefer = "like", manage = "manage",
	afford = "afford", refuse = "refuse", offer = "offer", agree = "agree", promise = "promise",
	expect = "expect", intend = "plan", learn = "learn", choose = "decide", seem = "seem",
	appear = "seem", happen = "happen", used = "usedto",
	tend = "tend", fail = "fail", pretend = "pretend", hesitate = "hesitate", mean = "intend",
	ask = "ask", tell = "tell", order = "tell", allow = "allow", invite = "tell", remind = "tell",
	help = "help", ["get"] = "get", ["come"] = "come", ["go"] = "goto",
}
-- Verbs followed by a gerund: "I enjoy playing", "stop attacking".
L.GERUND = {
	enjoy = "enjoy", stop = "stop", keep = "keep", finish = "finish", start = "start", begin = "start",
	continue = "continue", avoid = "avoid", mind = "mind", practice = "practice", quit = "stop",
	love = "like", like = "like", hate = "hate", try = "try", remember = "remember", forget = "forget",
	["go"] = "go", suggest = "suggest", consider = "consider", risk = "risk", miss = "miss", imagine = "imagine",
	recommend = "recommend", ["end up"] = "endup", help = "help",
}
-- Linking verbs: followed by an adjective or a noun, not an object.
L.LINK = {
	be = true, become = true, seem = true, look = true, feel = true, sound = true, stay = true,
	remain = true, turn = true, get = true, grow = true, smell = true, taste = true, keep = true,
	appear = true, go = true,
}
-- Two objects: "give me the key".
L.DITRANS = {
	give = true, show = true, tell = true, send = true, teach = true, offer = true, bring = true,
	buy = true, sell = true, pay = true, owe = true, lend = true, hand = true, pass = true,
	make = true, get = true, find = true, cook = true, ask = true, grant = true, throw = true, cost = true,
}
-- A verb, an object, then a bare verb: "let me know", "help me find".
L.CAUSE_BARE = { let = true, make = true, help = true, have = true, see = true, hear = true, watch = true }

-- Adverbs that go in front of the whole clause.
L.TIME_ADV = {
	now = true, today = true, tomorrow = true, yesterday = true, tonight = true, later = true, soon = true,
	earlier = true, recently = true, lately = true, ["right now"] = true, ["this week"] = true,
	["last night"] = true, ["next week"] = true, ["this weekend"] = true, ["last week"] = true,
	["at the moment"] = true, ["these days"] = true, ["every day"] = true, ["every week"] = true,
	["every weekend"] = true, ["right away"] = true, ["tonite"] = true, ["this morning"] = true,
	["this evening"] = true, ["next time"] = true, ["last time"] = true, ["every time"] = true,
}
-- Adverbs that stay beside the verb.
L.ASPECT_ADV = {
	already = true, still = true, yet = true, always = true, never = true, usually = true, often = true,
	sometimes = true, just = true, ever = true, finally = true, almost = true, again = true, also = true,
	too = true, only = true, even = true, soon = true, probably = true, maybe = true, possibly = true, really = true,
	actually = true, definitely = true, totally = true, completely = true, simply = true, certainly = true,
	obviously = true, basically = true, seriously = true, honestly = true, apparently = true,
	eventually = true, immediately = true, quickly = true, slowly = true, easily = true, all = true, both = true,
	rarely = true, seldom = true, ["hardly ever"] = true, scarcely = true, barely = true,
}
L.SEMI_NEG_ADV = { rarely = true, seldom = true, ["hardly ever"] = true, scarcely = true, ["barely even"] = true, ["by no means"] = true }
-- Degree words: they modify an adjective or an adverb, not a verb.
L.DEGREE = {
	very = true, so = true, too = true, quite = true, pretty = true, really = true, extremely = true,
	totally = true, super = true, fairly = true, rather = true, how = false, enough = false,
	incredibly = true, absolutely = true, completely = true, much = true,
}
-- Sentence adverbs: the speaker's comment on the whole clause.
-- Adverbs that stand before the verb, not after it.
L.PRE_ONLY = {
	just = true, already = true, still = true, always = true, never = true, usually = true, often = true,
	sometimes = true, even = true, only = true, really = true, actually = true, definitely = true,
	probably = true, maybe = true, possibly = true, simply = true, basically = true, finally = true, almost = true,
	ever = true, totally = true, completely = true, certainly = true, obviously = true,
}
L.SENTENCE_ADV = {
	maybe = true, perhaps = true, probably = true, actually = true, unfortunately = true,
	luckily = true, honestly = true, obviously = true, apparently = true, basically = true,
	anyway = true, however = true, anyways = true, hopefully = true, seriously = true, sadly = true,
}

-- Nouns that may take an infinitive after them: "time to go", "something to eat".
L.INF_NOUN = {
	time = true, chance = true, way = true, place = true, thing = true, reason = true, need = true,
	plan = true, goal = true, option = true, ability = true, right = true, opportunity = true, spot = true,
	room = true, one = true, person = true, people = true, guide = true, tank = true, healer = true,
	dps = true, player = true, players = true, member = true, members = true, something = true,
	anything = true, nothing = true, someone = true, anyone = true, everything = true, food = true,
	money = true, help = true, idea = true, tip = true, tips = true, trick = true, step = true,
	steps = true, day = true, week = true, hour = true, minute = true, effort = true, courage = true,
	energy = true, patience = true, key = true, item = true, items = true, quest = true, friends = true,
	friend = true, book = true, stuff = true, job = true, work = true, task = true, goal2 = true,
}

-- Prepositions, and what each says when no verb tells it more.
L.PLACE_PREP = { ["in"] = true, at = true, on = true, inside = true, outside = true, near = true,
	behind = true, under = true, over = true, above = true, below = true, between = true, around = true,
	across = true, along = true, beside = true, ["in front of"] = true, ["next to"] = true,
	["on top of"] = true, ["far from"] = true, ["close to"] = true, among = true, beyond = true }

L.MOTION = {
	go = true, come = true, move = true, run = true, walk = true, head = true, ["return"] = true,
	travel = true, port = true, teleport = true, arrive = true, fly = true, hurry = true, ride = true,
	drive = true, swim = true, jump = true, ["get to"] = true, ["come back"] = true, ["go back"] = true,
	["head to"] = true, leave = true, enter = true, visit = true,
}

-- ---------------------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------------------

local function Lower(text) return T.Lower and T.Lower(text) or text:lower() end

-- A result set: best analysis per end position.
local function NewResults() return { by = {} } end
local function Add(results, stop, node, score)
	local current = results.by[stop]
	if current == nil then
		local entry = { stop = stop, node = node, score = score }
		results.by[stop] = entry
		results[#results + 1] = entry
	elseif score > current.score then
		current.node, current.score = node, score
	end
end

S.NewResults, S.Add = NewResults, Add

-- ---------------------------------------------------------------------------------------
-- Readings: what each word could be
--
-- cat is one of
--   BE DO HAVE MODAL NEG ART TO CONJ THAT LET LETS THERE POSS
--   N PRON DET ADJ ADV PREP WH V X NUM RAW UNK
-- pref biases the parser toward the reading Disambiguate already chose.
-- ---------------------------------------------------------------------------------------

local function Reading(cat, item, extra)
	local r = { cat = cat, w = item.w, item = item, pref = 0 }
	if extra then
		for k, v in pairs(extra) do r[k] = v end
	end
	return r
end

-- The adverb an adjective makes: 強い -> 強く, 静か -> 静かに.
local function AdverbOf(entry)
	if entry.class == "na" then return entry.ja .. "に" end
	if entry.class == "rel" then return entry.ja end
	local word = entry.ja == "いい" and "よ" or entry.ja:sub(1, -4)
	return word .. "く"
end
S.AdverbOf = AdverbOf

-- The English base of a verb reading, checked against the dictionary: "lives" is also the plural
-- of "life", but the verb it reads as is "live".
local function VerbBase(item, entry, infl)
	local w = item.w
	local function IsIt(candidate)
		local found = T.As(T.Exact(candidate), "v")
		return found ~= nil and found.ja == entry.ja
	end
	if item.base and IsIt(item.base) then return item.base end
	local candidates = {}
	local irregular = T.irregular and T.irregular[w]
	if irregular then candidates[#candidates + 1] = irregular.base end
	if infl == "third" then
		candidates[#candidates + 1] = w:sub(1, -2)
		candidates[#candidates + 1] = w:sub(1, -3)
		if w:sub(-3) == "ies" then candidates[#candidates + 1] = w:sub(1, -4) .. "y" end
	elseif infl == "past" then
		candidates[#candidates + 1] = w:sub(1, -3)
		candidates[#candidates + 1] = w:sub(1, -2)
		if w:sub(-3) == "ied" then candidates[#candidates + 1] = w:sub(1, -4) .. "y" end
		candidates[#candidates + 1] = w:sub(1, -4)
	elseif infl == "ing" then
		candidates[#candidates + 1] = w:sub(1, -4)
		candidates[#candidates + 1] = w:sub(1, -4) .. "e"
		candidates[#candidates + 1] = w:sub(1, -5)
	else
		candidates[#candidates + 1] = w
	end
	for _, candidate in ipairs(candidates) do
		if candidate ~= "" and IsIt(candidate) then return candidate end
	end
	return item.base
end

function S.Readings(item)
	local out = {}
	if item.kind == "raw" then
		out[1] = Reading("RAW", item, { ja = item.v })
		return out
	elseif item.kind == "num" then
		out[1] = Reading("NUM", item, { v = item.v })
		return out
	elseif item.kind ~= "word" then
		return out
	end
	local w = item.w
	local entry = item.entry

	-- grammar words
	if L.BE[w] then out[#out + 1] = Reading("BE", item, { be = L.BE[w], pref = 3 }) end
	if L.DO[w] then out[#out + 1] = Reading("DO", item, { dobe = L.DO[w], pref = 3 }) end
	if L.HAVE[w] then out[#out + 1] = Reading("HAVE", item, { have = L.HAVE[w], pref = 3 }) end
	if L.MODAL[w] then out[#out + 1] = Reading("MODAL", item, { modal = L.MODAL[w], pref = 3 }) end
	if L.NEG[w] then out[#out + 1] = Reading("NEG", item, { neg = w, pref = 3 }) end
	if L.ART[w] then out[#out + 1] = Reading("ART", item, { art = L.ART[w], pref = 3 }) end
	if w == "to" then out[#out + 1] = Reading("TO", item, { pref = 2 }) end
	if w == "that" then out[#out + 1] = Reading("THAT", item, { pref = 2 }) end
	if w == "let's" then
		out[#out + 1] = Reading("LETS", item, { pref = 3 })
		if item.orig and item.orig:lower() == "lets" then
			out[#out + 1] = Reading("V", item, { entry = { pos = "v", ja = "させる", class = "1" }, base = "let", infl = "third", pref = 2 })
		end
	end
	if w == "keeps" then
		out[#out + 1] = Reading("V", item, { entry = { pos = "v", ja = "取っておく", class = "5" }, base = "keep", infl = "third", pref = 2 })
	end
	if w == "let" then
		out[#out + 1] = Reading("LET", item, { pref = 1 })
		out[#out + 1] = Reading("V", item, { entry = { pos = "v", ja = "させる", class = "1" }, base = "let", pref = 2 })
	end
	if w == "there" then out[#out + 1] = Reading("THERE", item, { pref = 1 }) end
	if w == "'s" then out[#out + 1] = Reading("POSS", item, { pref = 3 }) end
	if w == "before" then
		out[#out + 1] = Reading("ADV", item, { entry = { pos = "adv", ja = "以前", time = true }, pref = 0 })
		out[#out + 1] = Reading("PREP", item, { entry = { pos = "prep", ja = "の前に" }, pref = 1 })
	end
	if w == "after" then
		out[#out + 1] = Reading("PREP", item, { entry = { pos = "prep", ja = "の後で" }, pref = 1 })
	end
	if w == "better" then out[#out + 1] = Reading("ADV", item, { entry = { pos = "adv", ja = "もっとうまく" }, pref = 0 }) end
	if w == "all" then out[#out + 1] = Reading("ADV", item, { entry = { pos = "adv", ja = "みんな" }, pref = 0 }) end
	if w == "both" then out[#out + 1] = Reading("ADV", item, { entry = { pos = "adv", ja = "二人とも" }, pref = 0 }) end
	if w == "back up" and not (T.userLexicon and T.userLexicon["back up"]) then
		out[#out + 1] = Reading("ADV", item, { entry = { pos = "adv", ja = "復旧している" }, pref = 0 })
	end
	if w == "worth" and not (T.userLexicon and T.userLexicon.worth) then
		out[#out + 1] = Reading("ADJ", item, { entry = { pos = "a", ja = "価値がある", class = "worth" }, pref = 3 })
	end
	if w == "of" then out[#out + 1] = Reading("OF", item, { pref = 3 }) end
	if w == "as" then
		out[#out + 1] = Reading("AS", item, { pref = 3 })
		out[#out + 1] = Reading("PREP", item, { entry = { pos = "prep", ja = "として" }, pref = 0 })
	end
	if w == "than" then out[#out + 1] = Reading("THAN", item, { pref = 3 }) end
	if L.CO[w] and not item.phrase then out[#out + 1] = Reading("CONJ", item, { conj = L.CO[w], kind = "co", pref = 2 }) end
	if L.SUB[w] and (not item.phrase or (entry and (entry.pos == "conj" or (entry.alts and entry.alts.conj)))) then out[#out + 1] = Reading("CONJ", item, { conj = L.SUB[w], kind = "sub", pref = 2 }) end

	-- dictionary readings
	local function FromEntry(e, primary)
		local pref = primary and 2 or 0
		local pos, infl = e.pos, item.infl
		if not primary and item.altInflection and pos == "v" then infl = item.altInflection end
		if pos == "n" then
			local plural = infl == "plural" or infl == "third" or nil
			out[#out + 1] = Reading("N", item, { entry = e, plural = plural, pref = pref, base = item.base })
		elseif pos == "pn" then
			out[#out + 1] = Reading("PRON", item, { entry = e, pref = pref })
		elseif pos == "det" then
			out[#out + 1] = Reading("DET", item, { entry = e, pref = pref })
		elseif pos == "a" then
			local adjPref = (w == "still" and e.ja == "静か") and -2 or pref
			out[#out + 1] = Reading("ADJ", item, { entry = e, infl = infl, pref = adjPref })
			if infl == "adverb" then
				out[#out + 1] = Reading("ADV", item, { entry = { pos = "adv", ja = AdverbOf(e) }, adjective = e, pref = pref + 1 })
			end
		elseif pos == "adv" then
			out[#out + 1] = Reading("ADV", item, { entry = e, pref = pref })
		elseif pos == "prep" then
			out[#out + 1] = Reading("PREP", item, { entry = e, pref = pref })
		elseif pos == "wh" then
			out[#out + 1] = Reading("WH", item, { entry = e, pref = pref })
		elseif pos == "v" and (infl == "comparative" or infl == "superlative") and (e.class == "i" or e.class == "na") then
			out[#out + 1] = Reading("ADJ", item, { entry = e, infl = infl, pref = pref })
		elseif pos == "v" then
			local verbInfl = infl
			if verbInfl == "plural" then verbInfl = "third" end
			local inflectedPhrase
			if verbInfl == nil and item.phrase then
				-- "made of", "known as": the phrase starts with an inflected form, so it is no bare verb
				local first = w:match("^(%S+)")
				local irregular = first and T.irregular and T.irregular[first]
				inflectedPhrase = (irregular and irregular.base ~= first)
					or (first and #first > 4 and first:sub(-2) == "ed" and first:sub(-3) ~= "eed") or nil
			end
			local base = (not primary and item.altBase) or VerbBase(item, e, verbInfl)
			out[#out + 1] = Reading("V", item, { entry = e, infl = verbInfl, base = base, pref = pref, inflectedPhrase = inflectedPhrase })
		elseif pos == "x" then
			out[#out + 1] = Reading("X", item, { entry = e, pref = pref })
		end
	end
	if entry then
		FromEntry(entry, true)
		-- Invariant past/present verbs ("let", "hit", "put", "cut", "set", "hurt", "cost", "shut", "quit"):
		-- add a past reading alongside the bare reading so "he let me", "I panicked and hit ..." read as past.
		if item.infl == nil and not item.phrase and entry.pos == "v"
			and T.irregular and T.irregular[w] and T.irregular[w].base == w and T.irregular[w].inflection == "past" then
			out[#out + 1] = Reading("V", item, { entry = entry, infl = "past", base = w, pref = 2 })
		end
		-- "done": stored as a state ("is done"), and also the past participle of "do" ("never done this")
		if item.infl == nil and not item.phrase and w == "done" then
			local doEntry = T.As(T.Exact("do"), "v") or { pos = "v", ja = "する", class = "s", particle = "を" }
			out[#out + 1] = Reading("V", item, { entry = doEntry, infl = "past", base = "do", pref = 1, extraPast = true })
		end
		-- Exact or inflected plural nouns that are also 3rd-person singular verbs ("drops", "heals", "lives", "leaves", "loses"):
		-- add a third-person verb reading when the singular stem is a verb in the lexicon.
		if (item.infl == nil or item.infl == "plural") and not item.phrase and entry.pos == "n" and not (entry.alts and entry.alts.v)
			and #w >= 4 and w:sub(-1) == "s" and w:sub(-2) ~= "ss" then
			local stem = w:sub(1, -2)
			local verb = T.As(T.Exact(stem), "v")
			if verb then
				out[#out + 1] = Reading("V", item, { entry = verb, infl = "third", base = stem, pref = 1 })
			end
		end
		-- "finished", "closed": stored as a state ("is finished"), but "I finished it" is the past of the verb
		if item.infl == nil and not item.phrase and entry.pos == "v" and #w > 4 and w:sub(-2) == "ed" then
			local ja = entry.ja or ""
			if ja:sub(-9) == "ている" or ja:sub(-9) == "でいる" then
				local candidates = { w:sub(1, -3), w:sub(1, -2) }
				if w:sub(-3) == "ied" then candidates[#candidates + 1] = w:sub(1, -4) .. "y" end
				if w:sub(-3, -3) == w:sub(-4, -4) then candidates[#candidates + 1] = w:sub(1, -4) end
				for _, candidate in ipairs(candidates) do
					local stem = T.As(T.Exact(candidate), "v")
					if stem and stem ~= entry and stem.ja ~= entry.ja then
						out[#out + 1] = Reading("V", item, { entry = stem, infl = "past", base = candidate, pref = 1, extraPast = true })
						break
					end
				end
			end
		end
		-- "buying", "selling": exact -ing verb entries stored as state ("買っている") also have a gerund/participle reading
		-- 1.9.0: also -ing nouns of a verb ("cooking" = 料理, "fishing"): I am cooking dinner
		if item.infl == nil and not item.phrase and (entry.pos == "v" or entry.pos == "n" and S.afterBe or entry.pos == "a" and S.afterBe and S.detAfter) and #w > 4 and w:sub(-3) == "ing" then
			local stem = w:sub(1, -4)
			local cands = { stem, stem .. "e" }
			if #stem >= 3 and stem:sub(-1) == stem:sub(-2, -2) then cands[#cands + 1] = stem:sub(1, -2) end
			for _, candidate in ipairs(cands) do
				local baseVerb = T.As(T.Exact(candidate), "v")
				if baseVerb then
					out[#out + 1] = Reading("V", item, { entry = baseVerb, infl = "ing", base = candidate, pref = entry.pos == "v" and 2 or 1 })
					break
				end
			end
		end
		-- "looking for": a dictionary phrase of its own, and also the -ing form of "look for"
		if item.phrase and item.infl == nil and entry.pos ~= "n" then
			local first, rest = w:match("^(%S+)(.*)$")
			local _, firstInfl, firstBase = T.Lookup(first)
			if firstInfl and firstBase and firstBase ~= first and rest ~= "" then
				local candidate = T.As(T.Exact(firstBase .. rest), "v")
				if candidate and candidate ~= entry then
					out[#out + 1] = Reading("V", item, { entry = candidate, infl = firstInfl == "plural" and "third" or firstInfl,
						base = firstBase .. rest, pref = 2 })
				end
			end
		end
		-- "quests": Lookup may hand back the verb alone; the noun is still a reading
		local base = item.base
		if base and base ~= w then
			local full = T.Exact(base)
			if full then
				local have = {}
				for _, r in ipairs(out) do have[r.cat] = true end
				local infl = item.infl
				local function Extra(e)
					if e == entry then return end
					if e.pos == "n" and not have.N and (infl == nil or infl == "plural" or infl == "third") then FromEntry(e, false); have.N = true
					elseif e.pos == "v" and not have.V and (infl == nil or infl == "third" or infl == "past" or infl == "ing") then FromEntry(e, false); have.V = true
					elseif e.pos == "a" and not have.ADJ and (infl == nil or infl == "comparative" or infl == "superlative") then FromEntry(e, false); have.ADJ = true end
				end
				Extra(full)
				for _, alt in pairs(full.alts or {}) do Extra(alt) end
			end
		end
		if entry.alts then
			-- stable order, so two runs read a word the same way
			local order = {}
			for pos in pairs(entry.alts) do order[#order + 1] = pos end
			table.sort(order)
			for _, pos in ipairs(order) do
				-- Inflected past-tense verbs ("pulled", "queued", "buffed") are never nouns.
				if not (pos == "n" and item.infl == "past") then
					FromEntry(entry.alts[pos], false)
				end
			end
		end
	end

	-- an unknown word: a name if it is capitalised, otherwise a guess the caller may refuse
	if not entry and #out == 0 then
		local orig = item.orig or w
		local capital = orig:match("^[A-Z]") ~= nil
		out[#out + 1] = Reading("UNK", item, { ja = orig, name = capital and not item.sentenceStart, pref = capital and 1 or -2 })
	end
	return out
end

-- ---------------------------------------------------------------------------------------
-- The parser
-- ---------------------------------------------------------------------------------------

local P = {}
P.__index = P
S.P = P

function S.NewParser(items)
	local parser = setmetatable({ items = items, n = #items, R = {}, memo = {} }, P)
	for i, item in ipairs(items) do
		-- 1.9.0: an -ing noun ("cooking") reads as a verb only right after a form of be
		local before = items[i - 1]
		S.afterBe = before and before.kind == "word" and L.BE[before.w] and true or false
		-- "who is leading the raid": an -ing adjective with a determiner after it is a verb
		local after = items[i + 1]
		S.detAfter = after and after.kind == "word" and ({ the = true, a = true, an = true, my = true, your = true, our = true, their = true, this = true, that = true })[after.w] or false
		parser.R[i] = S.Readings(item)
	end
	S.afterBe = false
	S.detAfter = false
	return parser
end

-- Memoise a rule at a position. A rule called again at the same position while it is still
-- being worked out (left recursion) sees nothing, which is what stops the loop.
function P:Memo(name, i, rule)
	local table_ = self.memo[name]
	if not table_ then
		table_ = {}
		self.memo[name] = table_
	end
	local cached = table_[i]
	if cached ~= nil then return cached end
	table_[i] = NewResults()
	local results = rule(self, i) or NewResults()
	table_[i] = results
	return results
end

-- The readings of word i with a given category.
function P:Has(i, cat)
	for _, r in ipairs(self.R[i] or {}) do
		if r.cat == cat then return r end
	end
	return nil
end

-- Is word i an adjective -- or a verb the dictionary stores as one (busy = 忙しい, tired = 疲れている)?
function P:AdjLike(i)
	if self:Has(i, "ADJ") then return true end
	local v = self:Has(i, "V")
	if v and v.infl == nil and v.entry then
		local e = v.entry
		return e.class == "i" or e.class == "na" or (e.ja or ""):sub(-9) == "ている" or (e.ja or ""):sub(-9) == "でいる"
			or ((e.ja or ""):sub(-9) == "がある" and e.particle ~= nil)
	end
	return false
end

function P:W(i)
	local item = self.items[i]
	return item and item.kind == "word" and item.w or nil
end

-- ---------------------------------------------------------------------------------------
-- Noun phrases
--
-- A node is { cat = "NP", ja = "...", ... }. ja is the Japanese for the phrase without any
-- particle. The fields the generator needs besides it:
--   pron      the English pronoun ("i", "you", "someone", ...)   head   the head noun's entry
--   def       definite (the, this, my, a name, a pronoun)         indef  a/an/some/any/a number
--   plural    animate   neg (no X, nobody)   wh (who, what)   count (a quantity)
--   time place unit   -- the head noun's flags
-- ---------------------------------------------------------------------------------------

-- Nouns that name a stretch of time even when the dictionary does not say so.
L.TIME_NOUN = { day = true, week = true, weekend = true, night = true, morning = true, afternoon = true, evening = true,
	month = true, year = true, monday = true, tuesday = true, wednesday = true, thursday = true, friday = true,
	saturday = true, sunday = true, hour = true, minute = true, second = true, today = true, tonight = true }
L.EVERY = { day = "毎日", week = "毎週", weekend = "毎週末", night = "毎晩", morning = "毎朝", afternoon = "毎日午後", evening = "毎晩",
	month = "毎月", year = "毎年", monday = "毎週月曜日", tuesday = "毎週火曜日", wednesday = "毎週水曜日", thursday = "毎週木曜日",
	friday = "毎週金曜日", saturday = "毎週土曜日", sunday = "毎週日曜日" }
L.DURATION = { ["秒"] = true, ["分"] = true, ["時間"] = true, ["日"] = true, ["週"] = true, ["月"] = true, ["年"] = true,
	["世紀"] = true, ["瞬間"] = true }
L.NUMWORD = {
	one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9, ten = 10,
	eleven = 11, twelve = 12, thirteen = 13, fourteen = 14, fifteen = 15, sixteen = 16, seventeen = 17,
	eighteen = 18, nineteen = 19, twenty = 20, thirty = 30, forty = 40, fifty = 50, sixty = 60,
	seventy = 70, eighty = 80, ninety = 90, hundred = 100, thousand = 1000, dozen = 12,
}
L.FREQ_UNIT = { day = "1日", week = "週", month = "月", year = "年", hour = "1時間", night = "夜", weekend = "週末", minute = "1分" }
L.QUANT_OF = { all = true, most = true, many = true, both = true, several = true }
L.APPROX = { about = true, around = true, roughly = true, approximately = true }
L.POSSESSIVE = { my = true, your = true, our = true, their = true, his = true, its = true }
L.DEMONSTRATIVE = { this = "この", that = "その", these = "これらの", those = "それらの" }
-- Determiners with no Japanese of their own in an ordinary sentence.
L.DROP_DET = { any = true, some = true, a = true, an = true, the = true }
L.INDEF_PRON = {
	someone = true, somebody = true, anyone = true, anybody = true, nobody = true, ["no one"] = true,
	something = true, anything = true, nothing = true, everyone = true, everybody = true, everything = true,
	none = true,
}
L.NEG_PRON = { nobody = true, ["no one"] = true, nothing = true, none = true }

-- The number a word stands for: "5" or "twenty".
function P:NumberAt(i)
	local item = self.items[i]
	if not item then return nil end
	if item.kind == "num" then return item.formatted or item.v end
	if item.kind == "word" and L.NUMWORD[item.w] and not T.userLexicon[item.w] then
		return tostring(L.NUMWORD[item.w])
	end
	return nil
end

local NO_ATTR_ADJS = { ["全体"] = true, ["メイン"] = true, ["即時"] = true, ["未収集"] = true, ["スロット用"] = true, ["現在"] = true, ["無料"] = true, ["二倍"] = true, ["3倍"] = true, ["一つ"] = true, ["近接"] = true, ["遠隔"] = true, ["初心者向け"] = true, ["ソロ向け"] = true, ["最小"] = true, ["最低"] = true, ["最大"] = true, ["お気に入り"] = true, ["最終"] = true, ["盗品"] = true }
local function AttributiveAdjective(entry, infl, degreePrefix)
	local word
	if entry.ja == "同じ" then
		word = "同じ"
	elseif entry.class == "na" and NO_ATTR_ADJS[entry.ja] then
		word = entry.ja .. "の"
	elseif entry.class == "na" then
		word = entry.ja .. "な"
	else
		word = entry.ja
	end
	if infl == "comparative" then word = "もっと" .. word
	elseif infl == "superlative" then word = "一番" .. word end
	return (degreePrefix or "") .. word
end
S.AttributiveAdjective = AttributiveAdjective

-- Read the modifiers in front of a head noun, starting at i. Returns the index of the first
-- word that is not one, and what was read.
function P:PreModifiers(i)
	local items, R = self.items, self.R
	local info = { adjs = {}, score = 0 }
	local k = i
	while R[k] do
		local item = items[k]
		local w = item.kind == "word" and item.w or nil
		local number = self:NumberAt(k)
		local art = self:Has(k, "ART")
		local det = self:Has(k, "DET")
		local nextIsNP = self:StartsNoun(k + 1)
		if #info.adjs > 0 and (art or (w and (L.POSSESSIVE[w] or L.DEMONSTRATIVE[w])) or w == "her") then
			-- "sorry my internet": the adjective is not part of this noun phrase
			break
		elseif art then
			info.art = art.art
			k = k + 1
		elseif w and L.APPROX[w] and not info.number and not info.approx and self:NumberAt(k + 1) and self:StartsNoun(k + 2) then
			-- "about ten minutes": 約10分
			info.approx = "約"
			info.score = info.score + 0.4
			k = k + 1
		elseif w == "at least" and not info.approx and (self:NumberAt(k + 1) or self:StartsNoun(k + 1)) then
			info.approx = "少なくとも"
			info.score = info.score + 0.5
			k = k + 1
		elseif w == "at most" and not info.approx and (self:NumberAt(k + 1) or self:StartsNoun(k + 1)) then
			info.approx = "最大"
			info.score = info.score + 0.5
			k = k + 1
		elseif (w == "more" or w == "less" or w == "fewer") and self:W(k + 1) == "than" and not info.numSuffix
			and self:NumberAt(k + 2) and self:StartsNoun(k + 3) then
			info.numSuffix = w == "more" and "以上" or "未満"
			info.score = info.score + 0.8
			k = k + 2
		elseif (w == "over" or w == "under") and not info.numSuffix
			and self:NumberAt(k + 1) and self:StartsNoun(k + 2) then
			info.numSuffix = w == "over" and "以上" or "未満"
			info.score = info.score + 0.8
			k = k + 1
		elseif w == "close to" and not info.numSuffix
			and self:NumberAt(k + 1) and self:StartsNoun(k + 2) then
			info.numSuffix = "近く"
			info.score = info.score + 0.8
			k = k + 1
		elseif w == "every" and self:NumberAt(k + 1) and self:StartsNoun(k + 2) and not info.number then
			-- "every 30 seconds": 30秒ごとに
			info.everyNum = true
			info.number = self:NumberAt(k + 1)
			info.score = info.score + 0.8
			k = k + 2
		elseif (L.ORDINAL[w or ""] or w == "last" or w == "next") and self:NumberAt(k + 1) and self:StartsNoun(k + 2) and not info.number then
			-- "the first two bosses", "the last three pulls"
			info.ordLead = w == "first" and "最初の" or (w == "last" and "最後の" or (w == "next" and "次の" or (tostring(L.ORDINAL[w]) .. "番目の")))
			info.number = self:NumberAt(k + 1)
			info.score = info.score + 0.6
			k = k + 2
		elseif number and self:W(k + 1) == "more" and self:StartsNoun(k + 2) and not info.number then
			-- "one more person": あと1人
			info.number = number
			info.more = true
			k = k + 2
		elseif number and (self:StartsNoun(k + 1) or self:W(k + 1) == "more") and not info.number then
			info.number = number
			k = k + 1
		elseif w == "more" and self:Has(k + 1, "ADJ") and not info.number then
			info.degree = "comparative"
			k = k + 1
		elseif w == "most" and self:Has(k + 1, "ADJ") then
			info.degree = "superlative"
			k = k + 1
		elseif w and L.DEMONSTRATIVE[w] and nextIsNP and not info.dem then
			info.dem = L.DEMONSTRATIVE[w]
			k = k + 1
		elseif w == "her" and nextIsNP and not info.poss then
			info.poss = "彼女の"
			k = k + 1
		elseif det and w and L.POSSESSIVE[w] and not info.poss then
			info.poss = det.entry.ja
			k = k + 1
		elseif w == "no" and nextIsNP then
			info.neg = true
			k = k + 1
		elseif w == "even" and nextIsNP and not info.even then
			info.even = true
			k = k + 1
		elseif w == "not" and self:W(k + 1) == "even" and self:StartsNoun(k + 2) and not info.even then
			info.even = true
			info.neg = true
			k = k + 2
		elseif w == "not" and self:W(k + 1) == "all" and self:StartsNoun(k + 2) and not info.quant then
			info.quant = "すべての"
			info.quantWord = "all"
			info.neg = true
			info.partialNeg = true
			k = k + 2
		elseif w == "hardly" and self:W(k + 1) == "any" and self:StartsNoun(k + 2) and not info.quant then
			info.quant = "ほとんど"
			info.quantWord = "any"
			info.neg = true
			k = k + 2
		elseif w == "neither" and nextIsNP then
			info.neg = true
			info.neither = true
			info.quant = "どちらの"
			info.quantWord = "neither"
			k = k + 1
		elseif det and w and L.QUANT_OF[w] and self:W(k + 1) == "of" and not info.quant and not info.art
			and (self:Has(k + 2, "ART") or L.POSSESSIVE[self:W(k + 2) or ""] or L.DEMONSTRATIVE[self:W(k + 2) or ""]) and self:StartsNoun(k + 3) then
			-- "all of the quests", "most of my friends"
			info.quant = det.entry.ja
			info.quantWord = w
			k = k + 2
		elseif w == "too" and (self:W(k + 1) == "many" or self:W(k + 1) == "much") and self:Has(k + 1, "DET") and self:StartsNoun(k + 2)
			and not info.quant then
			-- "too many players": a statement about how many, not a quantity
			info.quant = ""
			info.tooMany = true
			k = k + 2
		elseif det and w and not number and nextIsNP and not info.quant then
			-- some, any, every, many, a lot of, a few, ...
			info.quant = det.entry.ja
			info.quantWord = w
			if w == "only" and info.art == "def" then info.onlyAfterDef = true end
			k = k + 1
		else
			-- an adjective, with a degree adverb in front of it
			local degree
			local adverb = self:Has(k, "ADV")
			local m = k
			if adverb and w and L.DEGREE[w] and self:Has(k + 1, "ADJ") then
				degree = adverb.entry.ja
				m = k + 1
			end
			local adj = self:Has(m, "ADJ")
			if adj and adj.w ~= "still" and self:StartsNoun(m + 1, true) and adj.infl ~= "adverb" then
				info.adjs[#info.adjs + 1] = { entry = adj.entry, infl = adj.infl or info.degree, degree = degree }
				info.degree = nil
				if adj.pref < 2 then info.score = info.score - 1 end
				k = m + 1
			else
				break
			end
		end
	end
	return k, info
end

-- Could a noun phrase's head begin at i, once the modifiers are skipped? (cheap look-ahead,
-- so a modifier is only taken when a noun follows it)
function P:StartsNoun(i, afterAdjective)
	local R = self.R[i]
	if not R then return false end
	local k = i
	-- skip modifiers
	while self.R[k] do
		local item = self.items[k]
		local w = item.kind == "word" and item.w or nil
		if self:Has(k, "N") or self:Has(k, "UNK") then return true end
		if afterAdjective and (w == "one" or w == "ones") then return true end
		if item.kind == "raw" or item.kind == "num" then return true end
		if self:Has(k, "PRON") and not afterAdjective then return true end
		if w and L.QUANT_OF[w] and self:W(k + 1) == "of" and self:Has(k, "DET") and (self:Has(k + 2, "ART")
			or L.POSSESSIVE[self:W(k + 2) or ""] or L.DEMONSTRATIVE[self:W(k + 2) or ""]) then
			k = k + 2
		elseif self:Has(k, "ART") or self:Has(k, "DET") or self:Has(k, "ADJ") or self:Has(k, "ADV")
			or (w and L.DEMONSTRATIVE[w]) or w == "her" or w == "no" or w == "more" or w == "most" then
			k = k + 1
		elseif self:NumberAt(k) then
			k = k + 1
		else
			return false
		end
	end
	return false
end

-- Keep, outpost and town names end in these.
local function IsPlaceName(ja)
	for _, ending in ipairs({ "砦", "基地", "城", "街" }) do
		if (ja or ""):sub(-#ending) == ending then return true end
	end
	return false
end
S.IsPlaceName = IsPlaceName

L.DIRECTIONS = { north = true, south = true, east = true, west = true, northern = true, southern = true, eastern = true, western = true }
L.STRUCTURES = { wall = true, door = true, gate = true, tower = true }

-- Join a run of nouns into one Japanese word, with the joins some entries ask for:
-- "fd kings" is キングクレスト砦の正門, "roe south wall" ローベック砦の南の壁.
local function JoinNouns(entries)
	local ja = ""
	local previous
	local first = 1
	if #entries >= 2 and entries[1].join and IsPlaceName(entries[2].ja) and not entries[2].direction then
		ja = entries[2].ja .. entries[1].join .. entries[1].ja
		previous = entries[1]
		first = 3
	end
	for index = first, #entries do
		local e = entries[index]
		if e.direction then
			ja = ja .. "の" .. (e.ja or "")
		elseif previous and previous.direction then
			ja = ja .. (previous.ja:sub(-3) == "の" and "" or "の") .. (e.ja or "")
		elseif previous and previous["then"] and not e.ends then
			ja = ja .. previous["then"] .. (e.ja or "")
		elseif previous and e.join then
			ja = ja .. e.join .. (e.ja or "")
		else
			ja = ja .. (e.ja or "")
		end
		previous = e
	end
	return ja
end

-- The head of a noun phrase and every length it could have: "trial start" is one noun or a
-- noun and the start of something else. Returns { stop = index after the run, ... }.
function P:Heads(i)
	local heads = {}
	local k = i
	local entries, flags = {}, {}
	local unknown = 0
	local penalty = 0
	local lastWasVerbNoun = false
	while self.R[k] do
		local item = self.items[k]
		local reading = self:Has(k, "N")
		local unk = not reading and self:Has(k, "UNK")
		if item.kind == "raw" then
			-- a link ends the run: it is a noun phrase of its own
			if k == i then
				heads[#heads + 1] = { stop = k + 1, ja = item.v, raw = true, entries = {}, count = 1 }
			end
			break
		elseif reading and lastWasVerbNoun then
			break
		elseif reading then
			entries[#entries + 1] = reading.entry
			-- a noun that is really a verb (heal, run, push) can end a compound ("dungeon run") but
			-- not sit in the middle of one ("fd heal allies")
			if reading.pref < 2 then
				lastWasVerbNoun = true
				if #entries > 1 then penalty = penalty + 0.8 end
			end
			flags.plural = reading.plural
			flags.base = reading.base or item.w
			heads[#heads + 1] = {
				stop = k + 1, entries = {},
				ja = JoinNouns(entries), plural = reading.plural, last = reading.entry, w = item.w,
				score = reading.pref * 0.3 - penalty, count = #entries,
			}
			-- a place name, a direction, a structure: "roe south wall"
			local nextItem = self.items[k + 1]
			local after = self.items[k + 2]
			if IsPlaceName(reading.entry.ja) and nextItem and nextItem.kind == "word" and L.DIRECTIONS[nextItem.w]
				and (self:Has(k + 1, "ADJ") or self:Has(k + 1, "N")) and after and after.kind == "word" and L.STRUCTURES[after.base or after.w]
				and self:Has(k + 2, "N") and not T.userLexicon[nextItem.w] then
				local dir = self:Has(k + 1, "ADJ") or self:Has(k + 1, "N")
				entries[#entries + 1] = { ja = dir.entry.ja, direction = true }
				k = k + 1
			end
			-- a run of nouns is a compound only if the next word could not start something else
			k = k + 1
		elseif unk then
			if unk.name or #entries == 0 then
				unknown = unknown + 1
				local ja = unk.ja
				heads[#heads + 1] = {
					stop = k + 1, entries = {}, ja = ((#entries > 0) and JoinNouns(entries) or "") .. ja,
					unknown = true, name = unk.name, last = nil, w = item.w, score = unk.pref, count = #entries + 1,
				}
				-- a name can be followed by another capitalised word: "Vivec City" is in the dictionary,
				-- "Fungal Grotto" is not
				entries[#entries + 1] = { ja = ja }
				k = k + 1
			else
				break
			end
		else
			break
		end
	end
	return heads
end

-- Person and number of the English pronouns.
L.PRON_INFO = {
	i = { person = 1 }, me = { person = 1 }, myself = { person = 1 }, mine = { person = 1, possessive = true },
	we = { person = 1, plural = true }, us = { person = 1, plural = true }, ours = { person = 1, plural = true, possessive = true },
	you = { person = 2 }, yourself = { person = 2 }, yours = { person = 2, possessive = true },
	he = { person = 3 }, him = { person = 3 }, she = { person = 3 }, her = { person = 3 },
	it = { person = 3, thing = true }, they = { person = 3, plural = true }, them = { person = 3, plural = true },
	theirs = { person = 3, plural = true, possessive = true },
	this = { person = 3, thing = true }, that = { person = 3, thing = true },
	these = { person = 3, thing = true, plural = true }, those = { person = 3, thing = true, plural = true },
	everyone = { person = 3, plural = true }, everybody = { person = 3, plural = true }, guys = { person = 2, plural = true },
	["y'all"] = { person = 2, plural = true }, yall = { person = 2, plural = true },
}

-- Build the node for a noun phrase from what was read in front of the head and the head itself.
function P:BuildNP(info, head)
	local parts = {}
	if info.poss then parts[#parts + 1] = info.poss end
	if info.dem then parts[#parts + 1] = info.dem end
	local quantWord = info.quantWord
	if info.quant then
		if quantWord == "only" then
			-- said after the noun, below
		elseif quantWord == "any" or quantWord == "some" then
			-- "any help", "some food": nothing in Japanese; "some potions" is いくつかの
			if quantWord == "some" and head.plural then parts[#parts + 1] = "いくつかの" end
		else
			parts[#parts + 1] = info.quant
		end
	end
	-- 1.9.2: "our whole raid": レイド全体 (not 全体のレイド); "a full tank build": フルタンクビルド (not いっぱいな)
	local wholeAfter = ""
	for _, adj in ipairs(info.adjs) do
		if adj.entry.ja == "全体" and not adj.degree and not adj.infl then
			wholeAfter = "全体"
		elseif adj.entry.ja == "いっぱい" and not adj.degree and not adj.infl
			and not ({ bag = true, bags = true, inventory = true, bank = true, house = true, server = true, zone = true,
				room = true, glass = true, cup = true, box = true, chest = true })[head.w or ""] then
			parts[#parts + 1] = "フル"
		else
			parts[#parts + 1] = AttributiveAdjective(adj.entry, adj.infl, adj.degree)
		end
	end
	local last = head.last
	local suffix = ""
	local moreLead = ""
	local ja = head.ja
	if (head.w == "month" or head.w == "months") and ja == "月" then ja = "か月" end
	if quantWord == "every" and L.EVERY[head.w or ""] and #info.adjs == 0 then
		return { cat = "NP", ja = L.EVERY[head.w], head = last, headJa = head.ja, def = true, w = head.w, time = true }
	end
	if quantWord and L.ORDINAL[quantWord] and head.w == "time" and #info.adjs == 0 then
		-- "the third time": 3回目
		return {
			cat = "NP", ja = tostring(L.ORDINAL[quantWord]) .. "回目", head = last, headJa = head.ja, def = true, w = head.w, time = true,
		}
	end
	local animate = last and T.IsAnimateEntry and T.IsAnimateEntry(last) or false
	if info.number then
		if info.more then
			-- "two more healers": あと2人のヒーラー
			moreLead = "あと" .. info.number .. (animate and "人" or "つ") .. "の"
		elseif info.everyNum then
			ja = info.number .. ja .. "ごとに"
		elseif head.ja == "%" then
			ja = info.number .. "%"
		elseif last and (last.time or last.unit or L.TIME_NOUN[head.w or ""]) then
			ja = (info.approx or "") .. info.number .. ja .. (info.numSuffix or "")
		elseif info.numSuffix then
			local hasUnit = info.number:find("万", 1, true) or info.number:find("億", 1, true) or info.number:match("[kKmM]$")
			ja = info.number .. (hasUnit and "" or (animate and "人" or "つ")) .. info.numSuffix .. "の" .. ja
			if head.w == "people" or head.w == "person" then ja = info.number .. "人" .. info.numSuffix end
		elseif animate and (head.w == "people" or head.w == "person" or head.w == "ppl") then
			-- 1.9.2: "5 people": 5人 (not 人々5人)
			ja = info.number .. "人"
		elseif animate then
			suffix = info.number .. "人"
		elseif head.ja == "周回" or head.ja == "周" then
			-- 1.9.0: "after 50 runs": 50周
			ja = info.number .. "周"
		else
			suffix = "×" .. info.number
		end
	elseif info.approx then
		moreLead = info.approx
	elseif info.art == "indef" and last and head.w ~= "time" and #info.adjs == 0 and (last.time or L.DURATION[last.ja or ""]) and (L.DURATION[last.ja or ""] or L.TIME_NOUN[head.w or ""]) then
		-- "a minute": 1分
		ja = "1" .. ja
		info.number = "1"
	end
	if info.ordLead then moreLead = info.ordLead .. moreLead end
	parts[#parts + 1] = ja .. wholeAfter .. suffix
	local text = moreLead
	for _, p in ipairs(parts) do text = text .. p end
	if info.neither then text = text .. "も" end
	if info.even then text = text .. "でさえ" end
	-- "the only thing": 唯一のもの; "only the guards": ガードだけ
	if quantWord == "only" then
		if info.onlyAfterDef then
			text = "唯一の" .. text
		else
			text = text .. "だけ"
		end
	end
	local whDetFromQuant = (quantWord == "what kind of" or quantWord == "what sort of" or quantWord == "what type of") and "what" or nil
	return {
		cat = "NP", ja = text, neither = info.neither, even = info.even, onlyNP = quantWord == "only" or nil, head = last, headJa = head.ja, plural = head.plural or (info.number and tonumber(info.number) ~= 1) or nil,
		whDet = whDetFromQuant,
		def = (info.art == "def") or info.poss ~= nil or info.dem ~= nil or head.name or nil,
		indef = (info.art == "indef") or info.number ~= nil or info.quant ~= nil or nil,
		bare = (not info.art and not info.poss and not info.dem and not info.quant and not info.number) or nil,
		neg = info.neg, count = (not info.everyNum and info.number) and tonumber(info.number) or nil, numSuffix = info.numSuffix, animate = animate,
		time = last and (last.time or L.DURATION[last.ja or ""] or L.TIME_NOUN[head.w or ""]) or nil, place = last and last.place or nil, unit = last and last.unit or nil,
		enough = quantWord == "enough" or nil, tooMany = info.tooMany,
		name = head.name, unknown = head.unknown, raw = head.raw, w = head.w, possJa = info.poss,
		adjective = (#info.adjs > 0) and info.adjs or nil, superlative = info.adjs[1] and info.adjs[1].infl == "superlative" or nil,
	}
end

function P:NPCore(i) return self:Memo("NPCore", i, P.NPCoreRule) end
function P.NPCoreRule(self, i)
	local res = NewResults()
	local item = self.items[i]
	if not item then return res end
	local w = item.kind == "word" and item.w or nil

	-- how often: "three times a week", "twice a day", "once a month"
	do
		local n, k
		if w == "once" then n, k = "1", i + 1
		elseif w == "twice" then n, k = "2", i + 1
		elseif self:NumberAt(i) and self:W(i + 1) == "times" then n, k = self:NumberAt(i), i + 2 end
		local unit = n and L.FREQ_UNIT[self:W(k + 1) or ""]
		local article = n and self:W(k)
		if unit and (article == "a" or article == "per" or article == "each" or article == "every") then
			Add(res, k + 2, { cat = "NP", ja = unit .. "に" .. n .. "回", time = true, def = true, w = "times", freq = true }, 1.5)
		elseif n and self:W(i + 1) == "times" and w ~= "once" and w ~= "twice" then
			-- "three times": 3回
			Add(res, i + 2, { cat = "NP", ja = n .. "回", time = true, def = true, w = "times", freq = true, repeatCount = true }, 1.2)
		end
		if w == "twice" then
			Add(res, i + 1, { cat = "NP", ja = "2回", time = true, def = true, w = "times", freq = true, repeatCount = true }, 0.6)
		end
		if self:W(i + 1) == "times" and (w == "many" or w == "several") then
			Add(res, i + 2, { cat = "NP", ja = w == "many" and "何度も" or "数回", time = true, def = true, w = "times", freq = true, repeatCount = true }, 1.6)
		elseif w == "a" and self:W(i + 1) == "few" and self:W(i + 2) == "times" then
			Add(res, i + 3, { cat = "NP", ja = "数回", time = true, def = true, w = "times", freq = true, repeatCount = true }, 2.2)
		end
	end

	-- pronouns, and the pronoun reading of this/that
	local pron = self:Has(i, "PRON")
	if pron and w then
		local info = L.PRON_INFO[w] or { person = 3 }
		local possessiveHer = w == "her" and self:StartsNoun(i + 1)
		local determiner = L.DEMONSTRATIVE[w] and self:StartsNoun(i + 1)
		if not possessiveHer and not determiner then
			local indefinite = L.INDEF_PRON[w] ~= nil
			local baseNode = {
				cat = "NP", ja = pron.entry.ja, pron = w, person = info.person, plural = info.plural,
				def = not indefinite or nil, indef = indefinite or nil, neg = L.NEG_PRON[w] or nil,
				animate = info.person ~= 3 or w == "someone" or w == "somebody" or w == "anyone" or w == "anybody"
					or w == "everyone" or w == "everybody" or w == "nobody" or w == "no one" or w == "guys" or nil,
				thing = info.thing or w == "everything" or w == "something" or w == "anything" or w == "nothing" or nil,
				possessivePron = info.possessive,
			}
			Add(res, i + 1, baseNode, 0.3 + pron.pref * 0.1)
			-- "anything else", "something else", "anyone else", "someone else", "nothing else"
			if indefinite and self:W(i + 1) == "else" then
				local elseNode = {}
				for k2, v2 in pairs(baseNode) do elseNode[k2] = v2 end
				elseNode.ja = "他に" .. (pron.entry.ja or "")
				elseNode.hasElse = true
				Add(res, i + 2, elseNode, 0.7 + pron.pref * 0.1)
			end
			-- Post-modifying adjective on indefinite pronouns: "something wrong", "anything good", "nothing special"
			if indefinite and (w == "something" or w == "anything" or w == "nothing" or w == "someone" or w == "anyone" or w == "somebody" or w == "anybody") then
				local adjR = self:Has(i + 1, "ADJ")
				if adjR and adjR.entry and adjR.w ~= "else" and adjR.w ~= "only" and adjR.w ~= "more" and adjR.w ~= "other" then
					local adjNode = {}
					for k2, v2 in pairs(baseNode) do adjNode[k2] = v2 end
					local adjJa = AttributiveAdjective(adjR.entry, adjR.infl)
					if w == "nothing" then
						adjNode.ja = adjJa .. "ことは何も"
					elseif w == "someone" or w == "anyone" or w == "somebody" or w == "anybody" then
						adjNode.ja = "誰か" .. adjJa .. "人"
					else
						adjNode.ja = "何か" .. adjJa .. "こと"
					end
					Add(res, i + 2, adjNode, 0.8 + pron.pref * 0.1)
				end
			end
		end
	end

	-- "the one [who/that ...]": pronoun head
	if w == "the" and self:W(i + 1) == "one" then
		Add(res, i + 2, { cat = "NP", ja = "それ", def = true, w = "one" }, 0.4)
	end

	-- wh-words standing for a noun: who, what, what else, who else (which/what/whose + noun is handled below)
	local wh = self:Has(i, "WH")
	if wh and w and (w == "who" or w == "what" or w == "whom" or w == "which" or w == "what else" or w == "who else" or w == "which one") then
		Add(res, i + 1, { cat = "NP", ja = wh.entry.ja, wh = w, pron = w, def = false, person = 3 }, -0.3)
	end
	-- "which one of these sets": これらのセットのうちどれ
	if w == "which one" and self:Has(i + 1, "OF") then
		for _, a in ipairs(self:NP(i + 2)) do
			if not a.node.wh then
				Add(res, a.stop, {
					cat = "NP", ja = (a.node.ja or "") .. "のうちどれ", wh = "which", pron = "which",
					def = false, person = 3,
				}, 0.5 + a.score)
			end
		end
	end

	-- "5%", "80%": a percentage as one noun phrase
	if item.kind == "num" and self.items[i + 1] and self.items[i + 1].kind == "raw" and self.items[i + 1].v == "%" then
		Add(res, i + 2, { cat = "NP", ja = item.v .. "%", def = true, unit = true, w = "%" }, 1.2)
	end
	-- "that one", "these ones"
	if w and L.DEMONSTRATIVE[w] and (self:W(i + 1) == "one" or self:W(i + 1) == "ones") then
		local ja = ({ this = "これ", that = "それ", these = "これら", those = "それら" })[w]
		Add(res, i + 2, { cat = "NP", ja = ja, pron = w, person = 3, thing = true, def = true, plural = (w == "these" or w == "those") or nil }, 0.6)
	end
	-- standalone "another": "wanna run another?"
	if w == "another" and not self:StartsNoun(i + 1) then
		Add(res, i + 1, { cat = "NP", ja = "もう1つ", pron = "another", person = 3, thing = true, indef = true, w = "another" }, 0.3)
	end
	-- how many [more] people, how much [more] money
	if wh and (w == "how many" or w == "how much") then
		local moreLead = self:W(i + 1) == "more"
		local startAt = moreLead and (i + 2) or (i + 1)
		if self:StartsNoun(startAt) then
			local k2, info2 = self:PreModifiers(startAt)
			for _, head in ipairs(self:Heads(k2)) do
				local node = self:BuildNP(info2, head)
				local animate = node.animate
				local prefix = moreLead and "あと" or ""
				node.ja = prefix .. (w == "how many" and (animate and "何人の" or "いくつの") or "どれくらいの") .. node.ja
				node.whDet = w
				node.indef = nil
				Add(res, head.stop, node, info2.score + (head.score or 0) * 0.1 - 0.3 * (head.count - 1) + (moreLead and 0.4 or 0))
			end
		end
	end
	-- "not everyone", "not everybody", "not everything": partial negation subject
	if w == "not" and (self:W(i + 1) == "everyone" or self:W(i + 1) == "everybody" or self:W(i + 1) == "everything") then
		local nw = self:W(i + 1)
		local ja = nw == "everything" and "すべてが" or "全員が"
		Add(res, i + 2, {
			cat = "NP", ja = ja, pron = nw, person = 3, neg = true, partialNeg = true,
			animate = nw ~= "everything" or nil, thing = nw == "everything" or nil, def = true,
		}, 1.0)
	end
	-- "almost everyone", "nearly half of my bank", "more than half of the group"
	if (w == "almost" or w == "nearly") and i + 1 <= self.n then
		for _, a in ipairs(self:NP(i + 1)) do
			if not a.node.wh and (a.node.pron == "everyone" or a.node.pron == "everybody" or a.node.pron == "everything"
				or a.node.pron == "all" or a.node.partitive ~= nil or a.node.count ~= nil) then
				local copy = {}
				for k2, v2 in pairs(a.node) do copy[k2] = v2 end
				copy.ja = "ほぼ" .. (a.node.ja or "")
				Add(res, a.stop, copy, a.score + 0.9)
			end
		end
	end
	if (w == "more" or w == "less") and self:W(i + 1) == "than" and i + 2 <= self.n then
		for _, a in ipairs(self:NP(i + 2)) do
			if not a.node.wh and (a.node.partitive ~= nil or a.node.count ~= nil) then
				local copy = {}
				for k2, v2 in pairs(a.node) do copy[k2] = v2 end
				copy.ja = (a.node.ja or "") .. (w == "more" and "以上" or "未満")
				Add(res, a.stop, copy, a.score + 1.0)
			end
		end
	end
	-- "about 20 percent of the boss hp": <NP2>の約20パーセント
	if (w == "about" or w == "around" or w == "nearly" or w == "almost") and self:NumberAt(i + 1)
		and (self:W(i + 2) == "percent" or (self.items[i + 2] and self.items[i + 2].kind == "raw" and self.items[i + 2].v == "%"))
		and self:Has(i + 3, "OF") then
		local pct = "約" .. self:NumberAt(i + 1) .. (self:W(i + 2) == "percent" and "パーセント" or "%")
		for _, a in ipairs(self:NP(i + 4)) do
			if not a.node.wh then
				Add(res, a.stop, {
					cat = "NP", ja = (a.node.ja or "") .. "の" .. pct, def = true, thing = true, w = "percent",
				}, a.score + 1.2)
			end
		end
	end
	-- "any of the markers", "one of the keeps", "all of them"
	if w and L.PARTITIVE[w] and self:Has(i + 1, "OF") then
		for _, a in ipairs(self:NP(i + 2)) do
			local inner = a.node
			if (inner.plural or inner.pron or inner.def) and not inner.wh then
				local node = {}
				for k, v in pairs(inner) do node[k] = v end
				local rule = L.PARTITIVE[w]
				local text = inner.ja or ""
				if rule == "one" then text = text .. (inner.pron and "のうちの1人" or "の1つ")
				elseif rule == "none" or rule == "neither" then
					node.neg = true
					text = text .. ((inner.pron and inner.person ~= 3 or inner.animate) and "の誰も" or "のどれも")
				elseif rule == "" then text = text
				elseif inner.pron then
					text = text .. ((w == "all" or w == "both") and "全員" or "の一部")
				else
					text = rule .. text
				end
				node.ja = text
				node.rel = nil
				node.partitive = w
				node.plural = (rule ~= "one") or nil
				Add(res, a.stop, node, 0.2 + a.score)
			end
		end
	end

	-- a link or other markup is a noun phrase as it stands
	if item.kind == "raw" then
		Add(res, i + 1, { cat = "NP", ja = item.v, raw = true, def = true, w = "raw" }, 0.4)
		return res
	end

	-- modifiers, then a head noun
	local k, info = self:PreModifiers(i)
	-- which class / what kind of / whose turn: the question word is the modifier
	if wh and w and (w == "which" or w == "what" or w == "whose") and self:StartsNoun(i + 1) then
		local k2, info2 = self:PreModifiers(i + 1)
		for _, head in ipairs(self:Heads(k2)) do
			info2.quant = w == "which" and "どの" or (w == "whose" and "誰の" or "どんな")
			local node = self:BuildNP(info2, head)
			node.whDet = w
			node.indef = nil
			Add(res, head.stop, node, info2.score + (head.score or 0) * 0.1 - 0.3 * (head.count - 1))
		end
	end
	for _, head in ipairs(self:Heads(k)) do
		local node = self:BuildNP(info, head)
		local score = info.score + (head.score or 0) - 0.3 * (head.count - 1)
		if head.unknown and not head.name then score = score - 3 end
		if info.degree then score = score - 1 end
		-- "a lot of", "lots of" and friends already read as determiners
		Add(res, head.stop, node, score)
	end
	-- "the old one", "a better one", "the new ones": adjective + pronoun head "one(s)" -> もの
	if #info.adjs > 0 and (self:W(k) == "one" or self:W(k) == "ones") then
		local head = { stop = k + 1, ja = "もの", w = self:W(k), plural = self:W(k) == "ones" or nil, count = 1, score = 0.4 }
		local node = self:BuildNP(info, head)
		node.thing = true
		Add(res, head.stop, node, info.score + 0.4)
	end

	-- a gerund as a noun: "playing healer", "knowing the mechanics"
	if self.Gerund then
		local gerunds = self:Gerund(i)
		local gBonus = i == 1 and 0.6 or -0.2
		for _, g in ipairs(gerunds) do
			Add(res, g.stop, { cat = "NP", gerund = g.node, ja = nil, def = true, w = "gerund" }, gBonus + g.score)
		end
	end
	return res
end

-- A possessive: the boss's HP. A noun phrase, 's, then another noun phrase.
function P:NPPoss(i) return self:Memo("NPPoss", i, P.NPPossRule) end
function P.NPPossRule(self, i)
	local res = NewResults()
	for _, a in ipairs(self:NPCore(i)) do
		Add(res, a.stop, a.node, a.score)
		if self:Has(a.stop, "POSS") and not a.node.pron then
			for _, b in ipairs(self:NPCore(a.stop + 1)) do
				local node = {}
				for key, value in pairs(b.node) do node[key] = value end
				node.ja = (a.node.ja or "") .. "の" .. (b.node.ja or "")
				node.def = a.node.def or b.node.def
				node.possessor = a.node
				Add(res, b.stop, node, b.score + a.score)
			end
		end
	end
	return res
end

-- Noun phrase with what can follow it: of-phrases, "and"/"or" lists.
function P:NP(i) return self:Memo("NP", i, P.NPRule) end
function P.NPRule(self, i)
	local res = NewResults()
	-- "neither X nor Y": negative coordinated noun phrase
	if self:W(i) == "neither" and i + 2 <= self.n then
		for _, a in ipairs(self:NPPoss(i + 1)) do
			if not a.node.wh and not a.node.gerund and self:W(a.stop) == "nor" then
				for _, b in ipairs(self:NPPoss(a.stop + 1)) do
					if not b.node.wh and not b.node.gerund then
						local node = {}
						for key, value in pairs(a.node) do node[key] = value end
						node.ja = (a.node.ja or "") .. "も" .. (b.node.ja or "") .. "も"
						node.plural = true
						node.list = true
						node.neitherPair = true
						node.neither = true
						node.neg = true
						node.rel = nil
						node.first = a.node
						node.second = b.node
						node.joiner = "も"
						node.time = (a.node.time and b.node.time) or nil
						node.place = (a.node.place and b.node.place) or nil
						node.animate = a.node.animate or b.node.animate
						Add(res, b.stop, node, a.score + b.score + 0.8)
					end
				end
			end
		end
	end
	for _, a in ipairs(self:NPPoss(i)) do
		Add(res, a.stop, a.node, a.score)
		-- "the end of the dungeon"
		if self:Has(a.stop, "OF") and not a.node.pron and not a.node.wh then
			for _, b in ipairs(self:NPPoss(a.stop + 1)) do
				local node = {}
				for key, value in pairs(a.node) do node[key] = value end
				node.ja = (b.node.ja or "") .. "の" .. (a.node.ja or "")
				node.ofOwner = b.node
				Add(res, b.stop, node, a.score + b.score + 0.2)
			end
		end
	end
	-- two years ago
	local snapshot = {}
	for _, a in ipairs(res) do snapshot[#snapshot + 1] = a end
	for _, a in ipairs(snapshot) do
		if a.node.time and a.node.count and self:W(a.stop) == "ago" then
			local node = {}
			for key, value in pairs(a.node) do node[key] = value end
			node.ja = a.node.ja .. "前"
			node.ago = true
			node.count = nil
			Add(res, a.stop + 1, node, a.score + 0.5)
		end
		self:RelVariants(a, res)
	end
	-- lists: "food and potions", "a tank or a healer", "a tank as well as two healers"
	local more = {}
	for _, a in ipairs(res) do more[#more + 1] = a end
	for _, a in ipairs(more) do
		local conj = self.items[a.stop]
		local joiner, nextStart
		if conj and conj.kind == "word" and (conj.w == "and" or conj.w == "or") then
			joiner, nextStart = (conj.w == "and" and "と" or "か"), a.stop + 1
		elseif conj and conj.kind == "word" and conj.w == "as well as" then
			joiner, nextStart = "と", a.stop + 1
		elseif conj and conj.kind == "word" and conj.w == "as" and self:W(a.stop + 1) == "well" and self:W(a.stop + 2) == "as" then
			joiner, nextStart = "と", a.stop + 3
		end
		if joiner and not a.node.pron and not a.node.wh and not a.node.gerund then
			for _, b in ipairs(self:NP(nextStart)) do
				if not b.node.pron and not b.node.wh and not b.node.gerund then
					local node = {}
					for key, value in pairs(a.node) do node[key] = value end
					node.ja = (a.node.ja or "") .. joiner .. (b.node.ja or "")
					node.plural = true
					node.list = true
					node.rel = nil
					node.first = a.node
					node.second = b.node
					node.joiner = joiner
					node.neg = a.node.neg or b.node.neg
					Add(res, b.stop, node, a.score + b.score - 0.5)
				end
			end
		end
	end
	return res
end

-- Nouns whose "to / from / for X" belongs to the noun: ダンジョンへの入口, 友達からのメッセージ.
L.TO_NOUN = { entrance = true, way = true, road = true, path = true, access = true, key = true, answer = true, solution = true,
	guide = true, invitation = true, reply = true, response = true, trip = true, journey = true, visit = true, door = true, gate = true,
	bridge = true, portal = true, route = true, passage = true, link = true, introduction = true, ticket = true, reaction = true }
L.FROM_NOUN = { message = true, gift = true, letter = true, mail = true, email = true, call = true, reply = true, answer = true,
	news = true, support = true, protection = true, distance = true, invitation = true, whisper = true }
L.FOR_NOUN = { key = true, reason = true, ticket = true, recipe = true, set = true, build = true, gear = true, spot = true, room = true,
	request = true, plan = true, reward = true, offer = true, guide = true, tips = true, tip = true, need = true, place = true }
-- Nouns with a place after them: the players in my guild, the quest in Auridon.
L.IN_NOUN = { player = true, players = true, member = true, members = true, people = true, everyone = true, someone = true,
	anyone = true, quest = true, quests = true, item = true, items = true, boss = true, enemy = true, enemies = true, monster = true,
	house = true, shop = true, store = true, guild = true, group = true, keep = true, dungeon = true, zone = true, thing = true,
	things = true, stuff = true, bug = true, event = true, trader = true, one = true, ones = true, all = true }

-- Nouns that take "with X" or "about X": "help with this", "information about the dungeon".
L.PP_NOUN = { help = true, advice = true, tips = true, tip = true, info = true, information = true, question = true,
	questions = true, guide = true, guides = true, problem = true, problems = true, issue = true, issues = true,
	idea = true, ideas = true, details = true, news = true, updates = true, update = true }

-- Words that stand for someone or something an infinitive can describe: "something to eat".
L.INF_PRON = { something = "もの", anything = "もの", someone = "人", anyone = "人", somebody = "人", anybody = "人" }
-- Indefinite pronouns that can also take a relative clause ("anyone who wants to join", "everything we need").
L.REL_PRON_HEAD = {
	something = "もの", anything = "もの", everything = "すべて", nothing = "もの",
	someone = "人", anyone = "人", everyone = "全員", everybody = "全員",
	somebody = "人", anybody = "人", nobody = "人",
}

-- Post-modifiers of a noun: a relative clause (the guy who sold me this), a contact clause
-- (the item you need), a participle (a man playing guitar), an infinitive (time to go).
-- Each is added as another way to read the noun phrase, with the clause kept in node.rel.
function P:RelVariants(a, res)
	local node = a.node
	if node.wh or node.raw or node.gerund then return end
	local nounHead = node.head or node.name or node.unknown or node.ofOwner or node.possessor
	local infPron = node.pron and L.INF_PRON[node.pron]
	local relPronHead = node.pron and L.REL_PRON_HEAD[node.pron]
	local theOne = node.def and node.w == "one"
	if not nounHead and not infPron and not relPronHead and not theOne then return end
	local k = a.stop
	local w = self:W(k)
	if not w then return end
	local function With(rel, stop, score)
		local copy = {}
		for key, value in pairs(node) do copy[key] = value end
		copy.rel = rel
		Add(res, stop, copy, a.score + score)
	end

	if not infPron and not relPronHead and L.PP_NOUN[node.w or ""] and (w == "with" or w == "about" or w == "on" or w == "regarding") then
		for _, pp in ipairs(self:PP(k)) do
			With({ kind = "pp", pp = pp.node }, pp.stop, pp.score + 0.8)
		end
	end
	if not infPron and not relPronHead and nounHead and (w == "to" or w == "from" or w == "for" or w == "in" or w == "at" or w == "on") then
		local nw = node.w or ""
		local bonus = -0.8
		if w == "to" and L.TO_NOUN[nw] then bonus = 0.8
		elseif w == "from" and L.FROM_NOUN[nw] then bonus = 0.8
		elseif w == "for" and L.FOR_NOUN[nw] then bonus = 0.5
		elseif (w == "in" or w == "at" or w == "on") and L.IN_NOUN[nw] then bonus = 0.2 end
		if not (w == "to" and self:Has(k, "TO") and #self:Inf(k) > 0 and not L.TO_NOUN[nw]) then
			for _, pp in ipairs(self:PP(k)) do
				if not pp.node.np.wh then With({ kind = "pp", pp = pp.node, general = true }, pp.stop, pp.score + bonus) end
			end
		end
	end

	local relpron = (w == "that" and self:Has(k, "THAT")) or w == "who" or w == "which" or w == "whom"
	if relpron then
		-- the pronoun is the subject: "the guy who sold me this", "anyone who wants to join"
		for _, vg in ipairs(self:VG(k + 1)) do
			local v = vg.node
			if v.verb or v.be then
				for _, c in ipairs(self:Comps(v.stop, v)) do
					local ok = not (v.be and not v.verb and not S.HasComplement(c.node.comps))
					if ok then With({ kind = "subj", vg = v, comps = c.node.comps }, c.stop, vg.score + c.score + 0.4) end
				end
			end
		end
		-- the pronoun is the object: "the item that you need"
		if w ~= "who" then
			for _, s in ipairs(self:NP(k + 1)) do
				if not s.node.wh then
					for _, vg in ipairs(self:VG(s.stop)) do
						local v = vg.node
						if v.verb then
							for _, c in ipairs(self:Comps(v.stop, v)) do
								local npIdx, npCount = nil, 0
								for ci, comp in ipairs(c.node.comps) do
									if comp.kind == "np" and not comp.node.time and not comp.node.place then
										npCount = npCount + 1
										npIdx = ci
									end
								end
								local vBase = v.verb and (v.verb.base or v.verb.w) or ""
								local ditransIO = npCount == 1 and L.DITRANS[vBase] and c.node.comps[npIdx]
									and (c.node.comps[npIdx].node.pron or c.node.comps[npIdx].node.animate)
								if npCount == 0 or ditransIO then
									local useComps = c.node.comps
									if ditransIO then
										useComps = {}
										for ci, comp in ipairs(c.node.comps) do
											if ci == npIdx then
												local npCopy = {}
												for nk, nv in pairs(comp.node) do npCopy[nk] = nv end
												npCopy.relIO = true
												useComps[ci] = { kind = "np", node = npCopy }
											else
												useComps[ci] = comp
											end
										end
									end
									With({ kind = "obj", subj = s.node, vg = v, comps = useComps }, c.stop, s.score + vg.score + c.score + 0.2)
									if npCount == 0 then
										local sp = self:W(c.stop)
										if sp and ({ about = true, with = true, on = true, ["for"] = true, ["in"] = true, at = true, from = true, to = true })[sp] then
											With({ kind = "obj", subj = s.node, vg = v, comps = c.node.comps, strandedPrep = sp }, c.stop + 1, s.score + vg.score + c.score + 0.5)
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
	-- whose: "the player whose guild we joined"
	if w == "whose" and not relPronHead then
		for _, owned in ipairs(self:NP(k + 1)) do
			if not owned.node.pron and not owned.node.wh then
				for _, s in ipairs(self:NP(owned.stop)) do
					if not s.node.wh then
						for _, vg in ipairs(self:VG(s.stop)) do
							local v = vg.node
							if v.verb then
								for _, c in ipairs(self:Comps(v.stop, v)) do
									local hasObject = false
									for _, comp in ipairs(c.node.comps) do
										if comp.kind == "np" and not comp.node.time and not comp.node.place then hasObject = true end
									end
									if not hasObject then
										With({ kind = "whose", owned = owned.node, subj = s.node, vg = v, comps = c.node.comps }, c.stop, owned.score + s.score + vg.score + c.score + 0.5)
									end
								end
							end
						end
					end
				end
			end
		end
	end
	-- where / when: "the place where we met", "this is the dungeon where the lead drops"
	if not relPronHead and (w == "where" or (w == "when" and (L.GAP_NOUN[node.w or ""] or L.TIME_NOUN[node.w or ""]))) then
		for _, cl in ipairs(self:Clause(k + 1)) do
			if cl.node.kind == "decl" then With({ kind = "adv", clause = cl.node, wh = w }, cl.stop, cl.score + 0.2) end
		end
	end
	-- no pronoun: "the item you need", "everything we need", "an armory assistant I can use", "the set I was talking about"
	if (node.def or node.indef or node.superlative or relPronHead) and (L.SUBJECT_FORMS[w] or w == "you") and not self:Has(k, "WH") then
		local indefPenalty = (node.indef and not node.def and not node.superlative and not relPronHead) and -0.25 or 0
		for _, s in ipairs(self:NP(k)) do
			if s.node.pron and not s.node.wh then
				for _, vg in ipairs(self:VG(s.stop)) do
					local v = vg.node
					if v.verb then
						for _, c in ipairs(self:Comps(v.stop, v)) do
							local npIdx, npCount = nil, 0
							for ci, comp in ipairs(c.node.comps) do
								if comp.kind == "np" and not comp.node.time and not comp.node.place then
									npCount = npCount + 1
									npIdx = ci
								end
							end
							local vBase = v.verb and (v.verb.base or v.verb.w) or ""
							local ditransIO = npCount == 1 and L.DITRANS[vBase] and c.node.comps[npIdx]
								and (c.node.comps[npIdx].node.pron or c.node.comps[npIdx].node.animate)
							if npCount == 0 or ditransIO then
								local useComps = c.node.comps
								if ditransIO then
									useComps = {}
									for ci, comp in ipairs(c.node.comps) do
										if ci == npIdx then
											local npCopy = {}
											for nk, nv in pairs(comp.node) do npCopy[nk] = nv end
											npCopy.relIO = true
											useComps[ci] = { kind = "np", node = npCopy }
										else
											useComps[ci] = comp
										end
									end
								end
								With({ kind = "obj", subj = s.node, vg = v, comps = useComps, contact = true }, c.stop, s.score + vg.score + c.score + 0.2 + indefPenalty)
								if npCount == 0 then
									local sp = self:W(c.stop)
									if sp and ({ about = true, with = true, on = true, ["for"] = true, ["in"] = true, at = true, from = true, to = true })[sp] then
										With({ kind = "obj", subj = s.node, vg = v, comps = c.node.comps, contact = true, strandedPrep = sp }, c.stop + 1, s.score + vg.score + c.score + 0.6 + indefPenalty)
									end
								end
							elseif L.GAP_NOUN[node.w or ""] then
								local clause = { cat = "CL", kind = "decl", subj = s.node, vg = v, comps = c.node.comps }
								With({ kind = "adv", clause = clause, contact = true }, c.stop, s.score + vg.score + c.score + 0.3 + indefPenalty)
							end
						end
					end
				end
			end
		end
	end
	-- a participle: "a man playing guitar" / passive participle with PP: "the gear sold on that trader"
	if not relPronHead then
		local ing = self:VerbAt(k, "ing")
		if ing then
			local vg = { cat = "VG", verb = ing, prog = true, advs = {}, stop = k + 1 }
			for _, c in ipairs(self:Comps(k + 1, vg)) do
				With({ kind = "subj", vg = vg, comps = c.node.comps }, c.stop, c.score + 0.1)
			end
		end
		local pp = self:VerbAt(k, "past")
		local ppFirst = pp and pp.orig and pp.orig:lower():match("^([a-z]+)")
		local pastOnly = ppFirst and ({
			ran = true, went = true, came = true, saw = true, did = true, fell = true,
			began = true, broke = true, chose = true, drove = true, ate = true, flew = true,
			forgot = true, forgave = true, froze = true, gave = true, grew = true, hid = true,
			knew = true, rode = true, rang = true, rose = true, shook = true, sang = true,
			sank = true, spoke = true, stole = true, swam = true, took = true, tore = true,
			threw = true, woke = true, wore = true, wrote = true,
		})[ppFirst]
		if pp and not pp.extraPast and not pastOnly and self:Has(k + 1, "PREP") then
			local vg = { cat = "VG", verb = pp, passive = true, prog = true, advs = {}, stop = k + 1 }
			for _, c in ipairs(self:Comps(k + 1, vg)) do
				if #c.node.comps >= 1 and c.node.comps[1].kind == "pp" then
					With({ kind = "subj", vg = vg, comps = c.node.comps }, c.stop, c.score + 0.1)
				end
			end
		end
	end
	-- an infinitive: "time to go", "something to eat", "a group to do Cloudrest"
	if self:Has(k, "TO") and (infPron or L.INF_NOUN[node.w or ""]) then
		for _, inf in ipairs(self:Inf(k)) do
			With({ kind = "inf", inf = inf.node }, inf.stop, inf.score + 0.6)
		end
	end
end

-- ---------------------------------------------------------------------------------------
-- Adjective phrases
-- ---------------------------------------------------------------------------------------

-- [degree adverb] adjective: "very strong", "so laggy", "more expensive", "the best"
function P:AdjP(i) return self:Memo("AdjP", i, P.AdjPRule) end
function P.AdjPRule(self, i)
	local res = NewResults()
	local k = i
	local degreeJa, tooFlag, more
	local w = self:W(k)
	if w == "more" or w == "most" then
		more = w == "more" and "comparative" or "superlative"
		k = k + 1
		w = self:W(k)
	end
	-- "the easiest", "the best", "the strongest": standalone superlative adjective complement
	if w == "the" then
		local sup = self:Has(k + 1, "ADJ")
		if sup and sup.infl == "superlative" and not self:StartsNoun(k + 2, true) then
			Add(res, k + 2, {
				cat = "ADJP", entry = sup.entry, infl = "superlative",
				ja = sup.entry.ja, w = self:W(k + 1),
			}, 0.8 + sup.pref * 0.2)
		end
	end
	-- "way too hard", "much too easy"
	if (w == "way" or w == "much" or w == "far") and self:W(k + 1) == "too" and self:AdjLike(k + 2) then
		k = k + 1
		w = self:W(k)
	end
	-- "much better", "way faster", "far easier", "even stronger", "a lot easier": comparative intensifier
	if (w == "much" or w == "way" or w == "far" or w == "even") and self:Has(k + 1, "ADJ") and self:Has(k + 1, "ADJ").infl == "comparative" then
		degreeJa = w == "even" and "さらに" or "ずっと"
		k = k + 1
		w = self:W(k)
	elseif w == "a" and self:W(k + 1) == "lot" and self:Has(k + 2, "ADJ") and self:Has(k + 2, "ADJ").infl == "comparative" then
		degreeJa = "ずっと"
		k = k + 2
		w = self:W(k)
	end
	local adverb = self:Has(k, "ADV")
	if adverb and w and (L.DEGREE[w] or L.ASPECT_ADV[w]) and self:AdjLike(k + 1) then
		if w == "too" then tooFlag = true else degreeJa = adverb.entry.ja end
		k = k + 1
	end
	local adj = self:Has(k, "ADJ")
	if adj then
		Add(res, k + 1, {
			cat = "ADJP", entry = adj.entry, infl = adj.infl or more, degree = degreeJa, too = tooFlag,
			ja = adj.entry.ja, w = self:W(k),
		}, adj.pref * 0.2 - (adj.infl == "adverb" and 3 or 0))
		-- "<adj> enough": "high enough", "good enough", "big enough"
		if self:W(k + 1) == "enough" and adj.infl ~= "adverb" and not tooFlag then
			Add(res, k + 2, {
				cat = "ADJP", entry = adj.entry, infl = adj.infl or more, degree = degreeJa, enough = true,
				ja = adj.entry.ja, w = self:W(k),
			}, adj.pref * 0.2 + 0.9)
		end
	end
	-- a verb that is stored as a state: tired, ready, done
	local verb = self:Has(k, "V")
	if verb and verb.entry and (verb.entry.class == "i" or verb.entry.class == "na" or (verb.entry.ja or ""):sub(-9) == "ている"
		or (verb.entry.ja or ""):sub(-9) == "でいる" or ((verb.entry.ja or ""):sub(-9) == "がある" and verb.entry.particle ~= nil)) and (verb.infl == nil) then
		local entry = verb.entry
		local state = (entry.ja:sub(-9) == "ている" or entry.ja:sub(-9) == "でいる" or entry.ja:sub(-9) == "がある")
		Add(res, k + 1, {
			cat = "ADJP", entry = state and { ja = entry.ja:sub(1, -10), class = "state", stateVerb = entry, particle = entry.particle } or entry,
			infl = more, degree = degreeJa, too = tooFlag, ja = entry.ja, w = self:W(k), fromVerb = true,
		}, -0.6 + verb.pref * 0.1)
	end
	-- "friendly and active", "strong but slow"
	local base = {}
	for _, a in ipairs(res) do base[#base + 1] = a end
	for _, a in ipairs(base) do
		local conj = self:W(a.stop)
		if conj == "and" or conj == "but" or conj == "or" then
			for _, b in ipairs(self:AdjP(a.stop + 1)) do
				local node = { cat = "ADJP", list = true, first = a.node, second = b.node, conj = conj, entry = a.node.entry, ja = a.node.ja, w = a.node.w }
				Add(res, b.stop, node, a.score + b.score + 0.2)
			end
		end
	end
	return res
end

-- how long, how big: a question word with an adjective.
function P:WhAdj(i)
	if self:W(i) == "how" and self:Has(i, "WH") then
		for _, a in ipairs(self:AdjP(i + 1)) do
			if not a.node.list then return a end
		end
	end
	return nil
end

-- ---------------------------------------------------------------------------------------
-- Prepositional phrases
-- ---------------------------------------------------------------------------------------

function P:PP(i) return self:Memo("PP", i, P.PPRule) end
function P.PPRule(self, i)
	local res = NewResults()
	local w = self:W(i)
	if not w then return res end
	local prep = self:Has(i, "PREP")
	local isTo = self:Has(i, "TO")
	-- "in the middle of a fight": 戦いの最中
	if w == "in the middle" and self:Has(i + 1, "OF") then
		for _, a in ipairs(self:NP(i + 2)) do
			Add(res, a.stop, { cat = "PP", prep = "in the middle of", entry = { ja = "の最中に" }, np = a.node, w = "in the middle of" }, a.score + 1.0)
		end
	end
	if prep or isTo then
		local entry = prep and prep.entry or { ja = "に" }
		local prepBonus = (w == "before" or w == "after") and 0.6 or 0
		for _, a in ipairs(self:NP(i + 1)) do
			if not a.node.wh or true then
				Add(res, a.stop, { cat = "PP", prep = w, entry = entry, np = a.node, w = w }, a.score + prepBonus + (prep and prep.pref * 0.1 or 0))
			end
		end
		if w == "before" or w == "after" or w == "despite" or w == "in spite of" then
			for _, g in ipairs(self:Gerund(i + 1)) do
				Add(res, g.stop, { cat = "PP", prep = w, entry = entry, np = { cat = "NP", gerund = g.node, time = (w == "before" or w == "after") or nil }, w = w }, g.score + 1.5)
			end
		end
		-- "from here", "in there": an adverb of place after the preposition
		local adverb = self:Has(i + 1, "ADV")
		if adverb and adverb.entry and adverb.entry.place then
			Add(res, i + 2, { cat = "PP", prep = w, entry = entry, np = { cat = "NP", ja = adverb.entry.ja, place = true, def = true, w = self:W(i + 1) }, w = w }, 1.5)
		end
	end
	return res
end

-- ---------------------------------------------------------------------------------------
-- Verb groups
--
-- modal, do-support, perfect, progressive, passive and "going to" are read into one node:
--   { modal, doSupport, perfect, prog, passive, neg, past, haveto, goingto, usedto, ableto,
--     advs = { {ja=, w=} }, verb = <reading or nil for a copular be>, be = true, stop }
-- The verb's own inflection says the tense of a plain verb; an auxiliary says it otherwise.
-- ---------------------------------------------------------------------------------------

local function CopyState(st)
	local c = {}
	for k, v in pairs(st) do c[k] = v end
	local advs = {}
	for k, v in ipairs(st.advs or {}) do advs[k] = v end
	c.advs = advs
	return c
end
S.CopyState = CopyState

-- Can a verb group continue at k (an auxiliary or a verb), so that an adverb before it is part
-- of the group rather than something else?
function P:CanContinueVG(k, st)
	for _, r in ipairs(self.R[k] or {}) do
		local cat = r.cat
		if cat == "V" or cat == "BE" or cat == "MODAL" or cat == "DO" or cat == "HAVE" or cat == "NEG" then
			return true
		end
		if cat == "ADV" and r.entry and (L.ASPECT_ADV[r.w] or L.DEGREE[r.w]) and k < self.n then
			return self:CanContinueVG(k + 1, st)
		end
	end
	return false
end

local function Emit(res, st, verb, stop, bonus)
	local node = CopyState(st)
	node.cat = "VG"
	node.verb = verb
	node.stop = stop
	local score = (bonus or 0) + (st.bonus or 0) + (verb and verb.pref * 0.3 or 0)
	Add(res, stop, node, score)
end

-- Is word k a V reading with this inflection ("" = base form)?
-- 1.9.0: participles that look like the base form: "has come out", "have become", "have run"
local SAME_PP = { come = true, become = true, run = true, overcome = true }
local function SamePP(r)
	if r.cat ~= "V" or r.infl ~= nil then return false end
	local first = (r.base or r.w or ""):match("^(%S+)")
	return first and SAME_PP[first] or false
end
function P:SamePPAt(k)
	for _, r in ipairs(self.R[k] or {}) do
		if SamePP(r) then return r end
	end
	return nil
end

function P:VerbAt(k, infl)
	-- a phrase such as "looking for" can be read as a verb form of two entries
	for _, r in ipairs(self.R[k] or {}) do
		if r.cat == "V" then
			if infl == "base" then
				if r.infl == nil then return r end
			elseif r.infl == infl then
				return r
			end
		end
	end
	return nil
end

-- The verb group starting at i. st0, when given, is what an auxiliary already read in front
-- of the subject contributed ("can" in "can you help").
function P:VG(i, st0)
	local res = NewResults()
	self:VGStep(i, st0 and CopyState(st0) or { advs = {} }, res)
	return res
end

function P:VGStep(k, st, res)
	-- negation and adverbs between the parts of the group
	while true do
		local neg = self:Has(k, "NEG")
		if neg then
			st = CopyState(st)
			st.neg = true
			if neg.neg == "never" then st.never = true end
			k = k + 1
		else
			local adv = self:Has(k, "ADV")
			local aw = self:W(k)
			if adv and aw and (L.ASPECT_ADV[aw] or L.DEGREE[aw]) and adv.entry and self:CanContinueVG(k + 1, st)
				and not (L.DEGREE[aw] and self:AdjLike(k + 1)) then
				st = CopyState(st)
				st.advs[#st.advs + 1] = { ja = adv.entry.ja, w = aw }
				if L.SEMI_NEG_ADV[aw] then st.neg = true end
				k = k + 1
			else
				break
			end
		end
	end
	local w = self:W(k)
	if not w then return end
	local hasMain = st.verbSeen
	local bareNeeded = st.modal or st.doSupport or st.haveto or st.goingto or st.usedto or st.ableto or st.supposedto or st.aboutto or st.inf

	-- modal
	local modal = self:Has(k, "MODAL")
	if modal and not st.modal and not st.perfect and not st.prog and not st.doSupport and not st.be then
		local s = CopyState(st)
		s.modal = modal.modal
		self:VGStep(k + 1, s, res)
	end

	-- do / does / did
	local d = self:Has(k, "DO")
	if d and not st.modal and not st.doSupport and not st.perfect and not st.prog and not st.be then
		local s = CopyState(st)
		s.doSupport = true
		s.doWord = w
		if d.dobe.past then s.past = true end
		self:VGStep(k + 1, s, res)
	end

	-- have / has / had
	local h = self:Has(k, "HAVE")
	if h and not st.perfect and not st.prog and not st.be and not st.haveto then
		-- have to: obligation
		local m = k + 1
		if self:Has(m, "TO") and (self:VerbAt(m + 1, "base") or self:Has(m + 1, "BE")) then
			local s = CopyState(st)
			s.haveto = true
			s.bonus = (s.bonus or 0) + 2.0
			if h.have.past then s.past = true end
			self:VGStep(m + 1, s, res)
		end
		-- perfect: have + been / past participle
		local nextVerbPast, nextBeen = false, false
		local m2 = k + 1
		while self:Has(m2, "NEG") or (self:Has(m2, "ADV") and (L.ASPECT_ADV[self:W(m2) or ""])) do m2 = m2 + 1 end
		if self:VerbAt(m2, "past") or self:SamePPAt(m2) or (self:Has(m2, "BE") and self:W(m2) == "been") then
			local s = CopyState(st)
			s.perfect = true
			s.bonus = (s.bonus or 0) + 2.2
			s.haveWord = w
			if h.have.past then s.past = true end
			if st.modal then s.past = true end
			self:VGStep(k + 1, s, res)
		end
	end

	-- be
	local b = self:Has(k, "BE")
	if b and not st.be then
		local s = CopyState(st)
		local form = b.be
		-- be (base) only after to / a modal / do; been only after have; a command takes "be", not "is"
		if form.base and not (st.inf or st.modal or st.goingto or st.doSupport or st.haveto or st.usedto or st.supposedto or st.aboutto or st.ableto) then return end
		if st.inf and not form.base then return end
		if form.participle and not st.perfect then return end
		if form.past then s.past = true end
		s.be = true
		s.beWord = w
		if form.participle then s.beenForm = true end
		self:AfterBe(k + 1, s, res, form)
	end

	-- "ought to" + verb: equivalent to "should"
	if w == "ought" and self:Has(k + 1, "TO") and not bareNeeded and not st.modal then
		local s = CopyState(st)
		s.modal = "should"
		s.bonus = (s.bonus or 0) + 1.5
		self:VGStep(k + 2, s, res)
	end

	-- used to + verb / be
	if w == "used" and self:Has(k + 1, "TO") and (self:VerbAt(k + 2, "base") or self:W(k + 2) == "be") and not bareNeeded and not st.be then
		local s = CopyState(st)
		s.usedto = true
		s.past = true
		s.bonus = (s.bonus or 0) + 3.5
		self:VGStep(k + 2, s, res)
	end

	-- the main verb
	local verbReadings = {}
	for _, r in ipairs(self.R[k] or {}) do
		if r.cat == "V" then verbReadings[#verbReadings + 1] = r end
	end
	for _, v in ipairs(verbReadings) do
	if L.DO[w] and (self:Has(k + 1, "NEG") or not st.doSupport and false) and not st.doSupport then v = nil end
	if v and not st.be then
		local infl = v.infl
		local ok = false
		if bareNeeded then
			ok = infl == nil
		elseif st.perfect then
			ok = infl == "past" or SamePP(v)
		else
			ok = infl == nil or infl == "third" or infl == "past"
		end
		if ok then
			local s = CopyState(st)
			s.verbSeen = true
			if not bareNeeded and not st.perfect and infl == "past" then s.past = true end
			-- get/got + participle: a passive ("got kicked", "got healed", "will get banned", "saw the tank get one-shot")
			if v.base == "get" and self:VerbAt(k + 1, "past") then
				local pp = self:VerbAt(k + 1, "past")
				local g = CopyState(s)
				g.passive = true
				g.getPassive = true
				Emit(res, g, pp, k + 2, 1.4)
			end
			-- "finished": the verb form wins over the state it is also stored as
			local penalty = 0
			if infl == nil and not bareNeeded and not st.perfect then
				local sibling = self:VerbAt(k, "past")
				if sibling and sibling.extraPast then penalty = -1.0 end
			end
			Emit(res, s, v, k + 1, penalty)
		end
	end
	end
end

-- What can follow a form of "be" that has been read (or, in a question, whose subject has):
-- an -ing form, a participle, "going to", "able to", or nothing at all -- a copula.
function P:AfterBe(m, s, res, form)
	local j = m
	while self:Has(j, "NEG") or (self:Has(j, "ADV") and L.ASPECT_ADV[self:W(j) or ""] and self:CanContinueVG(j + 1, s)
		and not (L.DEGREE[self:W(j) or ""] and self:AdjLike(j + 1))) do
		local nr = self:Has(j, "NEG")
		s = CopyState(s)
		if nr then
			s.neg = true
			if nr.neg == "never" then s.never = true end
		else
			s.advs[#s.advs + 1] = { ja = self:Has(j, "ADV").entry.ja, w = self:W(j) }
		end
		j = j + 1
	end
	local ing = self:VerbAt(j, "ing")
	local pp = self:VerbAt(j, "past")
	-- "is finished" is a state, not the passive of "finish"
	if pp and pp.extraPast then pp = nil end
	if ing then
		-- "going to" + verb
		if self:W(j) == "going" and self:Has(j + 1, "TO") and self:VerbAt(j + 2, "base") then
			local g = CopyState(s)
			g.be = nil
			g.goingto = true
			g.bonus = (g.bonus or 0) + 2.5
			self:VGStep(j + 2, g, res)
		end
		if not (self:W(j) == "going" and self:Has(j + 1, "TO") and self:VerbAt(j + 2, "base")) then
			-- "is getting nerfed", "are getting farmed": progressive get-passive
			if ing.base == "get" and self:VerbAt(j + 1, "past") then
				local gpp = self:VerbAt(j + 1, "past")
				local gp = CopyState(s)
				gp.be = nil
				gp.prog = true
				gp.passive = true
				gp.getPassive = true
				Emit(res, gp, gpp, j + 2, 2.2)
			end
			local p = CopyState(s)
			p.be = nil
			p.prog = true
			Emit(res, p, ing, j + 1, 1.0)
		end
	end
	if pp and not s.prog then
		local p = CopyState(s)
		p.be = nil
		p.passive = true
		Emit(res, p, pp, j + 1, 1.2)
		if form and form.gerund then
			local q = CopyState(p)
			q.prog = true
			Emit(res, q, pp, j + 1, 0.2)
		end
	end
	-- "able to" + verb / be
	if self:W(j) == "able" and self:Has(j + 1, "TO") and (self:VerbAt(j + 2, "base") or self:W(j + 2) == "be") then
		local a = CopyState(s)
		a.be = nil
		a.ableto = true
		a.bonus = (a.bonus or 0) + 2.5
		self:VGStep(j + 2, a, res)
	end
	-- "supposed to" / "meant to" + verb / be
	local jOrig = self.items[j] and self.items[j].orig and self.items[j].orig:lower()
	if (self:W(j) == "supposed" or self:W(j) == "meant" or jOrig == "supposed" or jOrig == "meant")
		and self:Has(j + 1, "TO") and (self:VerbAt(j + 2, "base") or self:W(j + 2) == "be") then
		local sp = CopyState(s)
		sp.be = nil
		sp.supposedto = true
		sp.bonus = (sp.bonus or 0) + 3.5
		self:VGStep(j + 2, sp, res)
	end
	-- "about to" + verb ("the server is about to crash")
	if self:W(j) == "about" and self:Has(j + 1, "TO") and (self:VerbAt(j + 2, "base") or self:W(j + 2) == "be") then
		local ab = CopyState(s)
		ab.be = nil
		ab.aboutto = true
		ab.bonus = (ab.bonus or 0) + 3.0
		self:VGStep(j + 2, ab, res)
	end
	-- a plain copula: the complement follows; the clause reads it
	Emit(res, s, nil, j, -0.1)
end

-- ---------------------------------------------------------------------------------------
-- What follows a verb
--
-- A list of complements, read left to right by a small dynamic program: the best way to reach
-- each position, extending by one complement at a time.
--   { kind = "np", node }   { kind = "pp", node }   { kind = "adv", node }
--   { kind = "adj", node }  { kind = "than", node } { kind = "inf", node }
--   { kind = "ger", node }  { kind = "that", node } { kind = "wh", node }
-- Which kinds a verb takes comes from its English base and the tables above.
-- ---------------------------------------------------------------------------------------

L.SUBJECT_FORMS = { i = true, we = true, they = true, he = true, she = true }
-- Verbs after which an adjective describes the object: "make it easy", "keep it clean".
L.OBJ_ADJ = { make = true, keep = true, find = true, get = true, leave = true, drive = true, consider = true, want = true, like = true }
-- Verbs with an object and then "to + verb": "I want you to wait".
L.OBJ_INF = {
	want = true, need = true, ask = true, tell = true, expect = true, allow = true, invite = true, order = true,
	remind = true, wish = true, help = true, get = true, ["would like"] = true, like = true, force = true,
	require = true, teach = true, advise = true, warn = true, encourage = true, trust = true,
	convince = true, persuade = true, cause = true, enable = true, urge = true,
	let = true, make = true, have = true, see = true, hear = true, watch = true,
}
L.STATIVE_START = {
	need = true, want = true, have = true, like = true, love = true, hate = true, know = true, think = true,
	hope = true, wish = true, miss = true, got = true, ["look for"] = true, ["looking for"] = true,
}

function P:Comps(i, vg)
	local verb = vg.verb
	local base = verb and (verb.base or verb.w) or nil
	local copula = vg.be and not verb
	local ctx = { base = base, copula = copula, link = copula or (base and L.LINK[base]) or false, vg = vg }
	local states = { [i] = { score = 0, comps = {}, nnp = 0 } }
	local final = NewResults()
	for idx = i, self.n + 1 do
		local st = states[idx]
		if st then
			Add(final, idx, { comps = st.comps, adj = st.adj, clause = st.clause }, st.score)
			if idx <= self.n then self:ExtendComps(idx, st, states, ctx) end
		end
	end
	return final
end

-- Every complement costs a little, so that one long constituent beats the same words cut into
-- several ("the best way to level up quickly without spending money" is one noun phrase).
S.COMP_COST = 0.3

local function Push(states, j, st, comp, kind, inc, flags)
	local comps = {}
	for k, v in ipairs(st.comps) do comps[k] = v end
	comps[#comps + 1] = { kind = kind, node = comp }
	local new = { score = st.score + inc - S.COMP_COST, comps = comps, nnp = st.nnp, adj = st.adj, clause = st.clause }
	if flags then for k, v in pairs(flags) do new[k] = v end end
	local old = states[j]
	if not old or new.score > old.score then states[j] = new end
end

function P:ExtendComps(idx, st, states, ctx)
	local base = ctx.base
	local R = self.R[idx]
	local noClause = not st.clause
	-- an NP (object, or the complement of a copula, or complement of "worth")
	if noClause and (not st.adj or ((st.adj.entry and st.adj.entry.particle or st.adj.w == "worth") and st.nnp == 0)) then
		for _, a in ipairs(self:NP(idx)) do
			local np = a.node
			local inc = 0.45 + a.score
			local ok = true
			if np.pron and L.SUBJECT_FORMS[np.pron] then inc = inc - 2.5 end
			if np.wh then inc = inc - 1.5 end
			if np.gerund then inc = inc - 0.3 end
			if np.rel and (np.rel.kind == "inf" or (np.rel.kind == "pp" and not np.rel.general)) then inc = inc + 0.9 end
			if np.ago then inc = inc + 1.0 end
			-- "realized that the situation was ...": that opens a clause, it is not the object
			if np.pron == "that" and base and L.REPORT[base] and #self:Clause(a.stop) > 0 then inc = inc - 2.5 end
			-- "stop healing", "is healing": the -ing word is a verb, not the noun it also names
			if np.w and not np.gerund and self:Has(a.stop - 1, "V") then
				local vr = self:Has(a.stop - 1, "V")
				if vr.infl == "ing" and np.w:sub(-3) == "ing" and (L.GERUND[base or ""] or ctx.copula) then inc = inc - 1.8 end
				if vr.infl == "past" and ctx.copula and vr.pref >= 2 then inc = inc - 1.8 end
			end
			if st.nnp >= 1 then
				-- a second noun phrase: two objects, or a time or place said as a noun
				if np.time or np.place then
					inc = inc - 0.2
				elseif ((L.DITRANS[base or ""] or L.OBJ_INF[base or ""]) and st.nnp == 1 and not L.CAUSE_BARE[base or ""] or (base == "make" or base == "get" or base == "consider") and st.nnp == 1)
					and st.comps[#st.comps] and st.comps[#st.comps].kind == "np" then
					local first
					for k = #st.comps, 1, -1 do
						if st.comps[k].kind == "np" then first = st.comps[k].node break end
					end
					if base == "consider" or (first and (first.pron or first.animate or first.name)) then inc = inc + 0.2 else ok = false end
				else
					ok = false
				end
			end
			if ctx.copula and st.nnp >= 1 and not (np.time or np.place) then ok = false end
			if np.pron and ctx.copula and not ({ me = true, you = true, him = true, her = true, us = true, them = true, it = true, mine = true,
				yours = true, ours = true, theirs = true, this = true, that = true, these = true, those = true, who = true, what = true,
				someone = true, anyone = true, nobody = true, everyone = true, something = true, nothing = true, anything = true,
				everything = true, guys = true, everybody = true, somebody = true, anybody = true })[np.pron] then
				ok = false
			end
			if ok then Push(states, a.stop, st, np, "np", inc, { nnp = st.nnp + 1 }) end
		end
	end
	-- a preposition with nothing after it, at the end of a question: "which server are you on"
	if self.allowStranded and idx == self.n and self:Has(idx, "PREP") then
		local prep = self:Has(idx, "PREP")
		Push(states, idx + 1, st, { cat = "PP", prep = self:W(idx), entry = prep.entry, stranded = true, w = self:W(idx) }, "pp", 0.3)
	end
	-- a prepositional phrase
	local infHere = self:Has(idx, "TO") and #self:Inf(idx) > 0 and base ~= "swap"
	for _, a in ipairs(self:PP(idx)) do
		local inc = 0.1 + a.score
		if infHere and a.node.prep == "to" then inc = inc - 1.5 end
		if base == "swap" and a.node.prep == "to" then inc = inc + 1.0 end
		-- a gerund after a preposition is read in the NP; keep the phrase attached to the verb
		Push(states, a.stop, st, a.node, "pp", inc)
	end
	-- an adverb
	local adv = self:Has(idx, "ADV")
	if adv and adv.entry then
		local aw = self:W(idx)
		local inc = 0.0
		if L.DEGREE[aw] and self:AdjLike(idx + 1) then inc = inc - 1.2 end
		if L.PRE_ONLY[aw or ""] then inc = inc - 0.9 end
		Push(states, idx + 1, st, { cat = "ADV", ja = adv.entry.ja, w = aw, entry = adv.entry }, "adv", inc)
	end
	-- an adjective: after a link verb, or after an object that it describes
	if ctx.link and noClause and not st.adj and st.nnp == 0 or (L.OBJ_ADJ[base or ""] and st.nnp == 1 and not st.adj) then
		for _, a in ipairs(self:AdjP(idx)) do
			local inc = 0.6 + a.score
			Push(states, a.stop, st, a.node, "adj", inc, { adj = a.node })
		end
	end
	-- "than X" after an adjective ("stronger than a healer", "easier than before")
	if st.adj and self:Has(idx, "THAN") then
		for _, a in ipairs(self:NP(idx + 1)) do
			Push(states, a.stop, st, a.node, "than", 0.3 + a.score, nil)
		end
		local thanAdv = self:Has(idx + 1, "ADV")
		if thanAdv and thanAdv.entry and thanAdv.entry.time then
			Push(states, idx + 2, st, { cat = "NP", ja = thanAdv.entry.ja, time = true, def = true, w = self:W(idx + 1) }, "than", 0.3, nil)
		end
	end
	-- "[not] to" + verb (not for "swap to dps/tank/healer" where "to" is a destination preposition)
	local hasInfHere = self:Has(idx, "TO") or (self:W(idx) == "not" and self:Has(idx + 1, "TO"))
	if hasInfHere and not st.thatClause and base ~= "swap" then
		for _, a in ipairs(self:Inf(idx)) do
			local inc
			if L.OBJ_INF[base or ""] and st.nnp >= 1 then
				inc = 1.4 + a.score
			elseif L.TO_VERB[base or ""] then
				inc = 0.7 + a.score
			elseif st.adj then
				inc = 0.5 + a.score
			elseif ctx.copula then
				inc = -0.2 + a.score
			else
				inc = 0.0 + a.score
			end
			if self:W(idx) == "not" then inc = inc + 0.8 end
			Push(states, a.stop, st, a.node, "inf", inc, { clause = true })
		end
	end
	-- a bare verb after its object: "let you know", "help me find", "make him wait"
	-- 1.9.0: "have you eaten", "have you finished": a perfect question, not "have you do it"
	local lastNP = st.comps[#st.comps] and st.comps[#st.comps].kind == "np" and st.comps[#st.comps].node
	local haveYou = base == "have" and lastNP and (lastNP.pron == "you" or lastNP.pron == "they" or lastNP.pron == "we" or lastNP.w == "you" or lastNP.w == "they" or lastNP.w == "we")
	if noClause and base and L.CAUSE_BARE[base] and st.nnp == 1 and st.comps[#st.comps] and st.comps[#st.comps].kind == "np" and not haveYou then
		local group = NewResults()
		self:VGStep(idx, { advs = {}, inf = true }, group)
		for _, vg in ipairs(group) do
			local v = vg.node
			if v.verb and not v.be and not v.verb.inflectedPhrase then
				for _, c in ipairs(self:Comps(v.stop, v)) do
					Push(states, c.stop, st, { cat = "INF", vg = v, comps = c.node.comps }, "bare", 0.5 + vg.score + c.score, { clause = true })
				end
			end
		end
	end
	-- "get my gear repaired", "had his account hacked": get/have + NP + past participle
	if noClause and (base == "get" or base == "have") and st.nnp == 1 and not haveYou then
		local pp = self:VerbAt(idx, "past")
		if pp and not pp.extraPast then
			Push(states, idx + 1, st, pp, "objPP", 1.3)
		end
	end
	-- a verb with -ing (after gerund-taking verbs, "worth", "busy", "spend/waste <NP>", "have trouble/a hard time", "keep/leave/catch <NP>")
	local objGerund = false
	if st.nnp == 1 and (base == "spend" or base == "waste" or base == "keep" or base == "leave" or base == "catch") then
		objGerund = true
	elseif st.nnp == 1 and base == "have" then
		local firstNP
		for _, comp in ipairs(st.comps) do if comp.kind == "np" then firstNP = comp.node break end end
		local fw = firstNP and firstNP.w or ""
		if fw == "trouble" or fw == "difficulty" or fw == "problems" or fw == "fun"
			or (fw == "time" and firstNP.adjective and #firstNP.adjective > 0) then
			objGerund = true
		end
	end
	if noClause and (L.GERUND[base or ""] or base == "go" or objGerund
		or (st.adj and (st.adj.w == "worth" or st.adj.w == "busy" or st.adj.w == "done") and st.nnp == 0)) then
		local bonus = objGerund and 1.8 or 1.3
		for _, a in ipairs(self:Gerund(idx)) do
			Push(states, a.stop, st, a.node, "ger", bonus + a.score, { clause = true })
		end
	end
	-- "have no idea what I'm doing"
	if noClause and base == "have" and st.nnp == 1 and st.comps[1] and st.comps[1].kind == "np" and st.comps[1].node.w == "idea"
		and st.comps[1].node.neg then
		for _, a in ipairs(self:EmbeddedWh(idx)) do
			Push(states, a.stop, st, a.node, "wh", 1.0 + a.score, { clause = true })
		end
	end
	-- a clause as the object: "think we should wait", "know where it is"
	if noClause and base and L.REPORT[base] then
		if st.nnp == 0 or L.OBJ_THAT[base] then
			local k = idx
			if self:Has(k, "THAT") and self:W(k) == "that" then k = k + 1 end
			for _, a in ipairs(self:Clause(k)) do
				if (a.node.kind == "decl" and a.node.subj) or a.node.kind == "there" then
					Push(states, a.stop, st, a.node, "that", 0.55 + a.score, { clause = true, thatClause = true })
				end
			end
		end
		for _, a in ipairs(self:EmbeddedWh(idx)) do
			-- "know the player who won" is a noun with a relative clause; only tell/show/ask take a person and a question
			if st.nnp == 0 or base == "tell" or base == "show" or base == "ask" or base == "teach" then
				Push(states, a.stop, st, a.node, "wh", 0.55 + a.score, { clause = true, thatClause = true })
			end
		end
	end
end

-- "to + verb ...": an infinitive clause with no subject of its own.
function P:Inf(i) return self:Memo("Inf", i, P.InfRule) end
function P.InfRule(self, i)
	local res = NewResults()
	local k = i
	local neg = false
	if self:W(k) == "not" and self:Has(k + 1, "TO") then
		neg = true
		k = k + 1
	end
	if not self:Has(k, "TO") then return res end
	local st = { advs = {}, inf = true, neg = neg or nil }
	local group = NewResults()
	self:VGStep(k + 1, st, group)
	for _, vg in ipairs(group) do
		for _, c in ipairs(self:Comps(vg.stop, vg.node)) do
			Add(res, c.stop, { cat = "INF", vg = vg.node, comps = c.node.comps }, vg.score + c.score)
		end
	end
	return res
end

-- A verb with -ing and what it takes: "playing a tank", "waiting for 20 minutes".
function P:Gerund(i) return self:Memo("Gerund", i, P.GerundRule) end
function P.GerundRule(self, i)
	local res = NewResults()
	local neg = false
	local k = i
	if self:Has(k, "NEG") and self:W(k) == "not" then neg = true k = k + 1 end
	-- "being afk", "being late", "being a tank" (never steal "am/was/been being <pp>" passive progressive)
	if self:W(k) == "being" and not self:VerbAt(k + 1, "past") and not (k > 1 and self:Has(k - 1, "BE")) then
		local vg = { cat = "VG", be = true, gerund = true, neg = neg or nil, advs = {}, stop = k + 1 }
		for _, c in ipairs(self:Comps(k + 1, vg)) do
			if S.HasComplement(c.node.comps) then
				Add(res, c.stop, { cat = "GER", vg = vg, comps = c.node.comps }, c.score - 0.3)
			end
		end
	end
	local ing = self:VerbAt(k, "ing")
	if not ing then return res end
	local vg = { cat = "VG", verb = ing, gerund = true, neg = neg or nil, advs = {}, stop = k + 1 }
	for _, c in ipairs(self:Comps(k + 1, vg)) do
		Add(res, c.stop, { cat = "GER", vg = vg, comps = c.node.comps }, c.score)
	end
	return res
end

-- An embedded question: "where it is", "what I'm doing", "how to get there", "if you can".
function P:EmbeddedWh(i) return self:Memo("EmbeddedWh", i, P.EmbeddedWhRule) end
function P.EmbeddedWhRule(self, i)
	local res = NewResults()
	local w = self:W(i)
	if not w then return res end
	local wh = self:Has(i, "WH")
	local isIf = w == "if" or w == "whether"
	if not wh and not isIf then return res end
	if wh then
		-- "how long this queue is"
		local howAdj = self:WhAdj(i)
		if howAdj then
			for _, s in ipairs(self:NP(howAdj.stop)) do
				if not s.node.wh then
					for _, vg in ipairs(self:VG(s.stop)) do
						local v = vg.node
						if v.be and not v.verb then
							local clause = { cat = "CL", kind = "decl", subj = s.node, vg = v, comps = {}, gapBe = true, wh = { word = "how", adj = howAdj.node } }
							Add(res, vg.stop, { cat = "WHCL", wh = "how", whEntry = wh.entry, clause = clause, howAdj = true }, s.score + vg.score + 0.5)
						end
					end
				end
			end
		end
		-- how to / what to / where to + verb
		if self:Has(i + 1, "TO") then
			for _, a in ipairs(self:Inf(i + 1)) do
				Add(res, a.stop, { cat = "WHCL", wh = w, whEntry = wh.entry, inf = a.node }, a.score + 0.5)
			end
		end
		-- how many / how much + noun, which + noun, what + noun
		local np = nil
		if w == "which" or w == "what" or w == "whose" then
			for _, a in ipairs(self:NP(i)) do
				if a.node.whDet or a.node.wh then np = a end
			end
		end
		local start = i + 1
		-- the question word is the subject: "who killed the boss", "what happened"
		for _, vg in ipairs(self:VG(start)) do
			for _, c in ipairs(self:Comps(vg.stop, vg.node)) do
				local clause = { cat = "CL", kind = "decl", subj = { cat = "NP", wh = w, ja = wh.entry.ja, pron = w }, vg = vg.node, comps = c.node.comps, subjGap = true }
				Add(res, c.stop, { cat = "WHCL", wh = w, whEntry = wh.entry, clause = clause, subjectWh = true }, vg.score + c.score)
			end
		end
		-- "where the group is", "what that is": a subject and a be with nothing after it
		for _, s in ipairs(self:NP(start)) do
			if not s.node.wh then
				for _, vg in ipairs(self:VG(s.stop)) do
					local v = vg.node
					if v.be and not v.verb then
						local clause = { cat = "CL", kind = "decl", subj = s.node, vg = v, comps = {}, gapBe = true }
						Add(res, vg.stop, { cat = "WHCL", wh = w, whEntry = wh.entry, clause = clause }, s.score + vg.score - 0.1)
					end
				end
			end
		end
		-- the question word is not the subject: a complete clause (an object or adverb gap)
		for _, a in ipairs(self:Clause(start)) do
			if a.node.kind == "decl" then
				Add(res, a.stop, { cat = "WHCL", wh = w, whEntry = wh.entry, clause = a.node }, a.score + 0.2)
			end
		end
		if np then
			for _, a in ipairs(self:Clause(np.stop)) do
				if a.node.kind == "decl" then
					Add(res, a.stop, { cat = "WHCL", wh = w, whEntry = wh.entry, whNP = np.node, clause = a.node }, a.score + 0.2)
				end
			end
		end
	else
		for _, a in ipairs(self:Clause(i + 1)) do
			if a.node.kind == "decl" then
				Add(res, a.stop, { cat = "WHCL", wh = "if", clause = a.node, yesno = true }, a.score + 0.2)
			end
		end
	end
	return res
end

-- ---------------------------------------------------------------------------------------
-- Clauses
--
--   { cat = "CL", kind = "decl" | "ynq" | "whq" | "imp" | "lets" | "there",
--     subj = NP | nil, vg = verb group, comps = { ... },
--     wh = { word, entry, np }   -- the question word, when it is not the subject
--     implied = "i"              -- a fragment with no subject ("looking for a group")
--     frontAdv, frontPP, let = true, ... }
-- ---------------------------------------------------------------------------------------

-- A penalty for a verb that does not agree with its subject: "I starts", "the boss start".
function P:Agreement(subj, vg)
	if not subj or not vg then return 0 end
	local singular3 = (subj.pron == nil or subj.pron == "he" or subj.pron == "she" or subj.pron == "it"
		or subj.pron == "that" or subj.pron == "this" or L.INDEF_PRON[subj.pron or ""] ~= nil) and not subj.plural
	local score = 0
	local verb = vg.verb
	local function Bad() score = score - 2 end
	if vg.beWord and not vg.inverted then
		local bw = vg.beWord
		if bw == "am" and subj.pron ~= "i" then Bad() end
		if bw == "is" and not singular3 then Bad() end
		if bw == "are" and (singular3 and subj.pron ~= "you") then Bad() end
		if bw == "was" and not (singular3 or subj.pron == "i") then Bad() end
		if bw == "were" and (singular3 or subj.pron == "i") then score = score - 0.5 end
	elseif vg.doWord then
		if vg.doWord == "does" and not singular3 then Bad() end
		if vg.doWord == "do" and singular3 and subj.pron ~= "you" then Bad() end
	elseif vg.haveWord then
		if vg.haveWord == "has" and singular3 then score = score + 0.4 end
		if vg.haveWord == "has" and not singular3 then Bad() end
		if vg.haveWord == "have" and singular3 and subj.pron ~= "you" then Bad() end
	elseif verb and not (vg.modal or vg.perfect or vg.prog or vg.passive or vg.goingto or vg.haveto or vg.ableto or vg.usedto or vg.supposedto) then
		if verb.infl == "third" then
			if not singular3 then Bad() else score = score + 0.4 end
		elseif verb.infl == nil then
			-- a bare verb in the present: not for a singular third-person subject
			if singular3 and subj.pron ~= "you" then Bad() end
		end
	end
	return score
end

-- Does a copular group have something after it to be?
local function HasComplement(comps)
	for _, c in ipairs(comps) do
		if c.kind == "np" or c.kind == "adj" or c.kind == "pp" or c.kind == "adv" or c.kind == "inf" or c.kind == "ger" then
			return true
		end
	end
	return false
end
S.HasComplement = HasComplement

function P:Clause(i) return self:Memo("Clause", i, P.ClauseRule) end
function P.ClauseRule(self, i)
	local res = NewResults()
	if i > self.n then return res end
	self:ClauseDecl(i, res)
	self:ClauseYesNo(i, res)
	self:ClauseWh(i, res)
	self:ClauseImperative(i, res)
	self:ClauseThere(i, res)
	self:ClauseFragment(i, res)
	self:ClauseFront(i, res)
	return res
end

-- Subject, verb group, complements.
function P:ClauseDecl(i, res)
	for _, s in ipairs(self:NP(i)) do
		local subj = s.node
		if not subj.wh and not subj.whDet then
			local group = self:VG(s.stop)
			for _, vg in ipairs(group) do
				local v = vg.node
				for _, c in ipairs(self:Comps(v.stop, v)) do
					local comps = c.node.comps
					if not (v.be and not v.verb and not HasComplement(comps)) then
						-- Invariant past/present verb with 3rd-person singular subject ("she hit", "he let",
						-- "he put", "my internet cut out", "he quit", "that hurt") is unambiguously past tense.
						local useV = v
						local singular3 = (subj.pron == nil or subj.pron == "he" or subj.pron == "she" or subj.pron == "it"
							or subj.pron == "that" or subj.pron == "this" or L.INDEF_PRON[subj.pron or ""] ~= nil) and not subj.plural
						if singular3 and subj.pron ~= "you" and v.verb and v.verb.infl == nil and not v.past
							and not (v.modal or v.perfect or v.prog or v.passive or v.doSupport or v.be or v.haveto or v.goingto or v.ableto or v.usedto or v.supposedto) then
							local vb = v.verb.base or v.verb.w or ""
							local lead = vb:match("^(%S+)") or vb
							local irr = T.irregular and T.irregular[lead]
							if irr and irr.base == lead and irr.inflection == "past" then
								local vPast = CopyState(v)
								vPast.past = true
								local verbCopy = {}
								for k2, val2 in pairs(v.verb) do verbCopy[k2] = val2 end
								verbCopy.infl = "past"
								vPast.verb = verbCopy
								useV = vPast
							end
						end
						local node = { cat = "CL", kind = "decl", subj = subj, vg = useV, comps = comps }
						local wrongCase = subj.pron and ({ me = true, him = true, them = true, us = true })[subj.pron] and -3 or 0
						Add(res, c.stop, node, 1 + s.score + vg.score + c.score + self:Agreement(subj, useV) + wrongCase)
						-- "everyone stack on me", "guys wait": a command with the group named in front
						if subj.pron and L.VOCATIVE[subj.pron] and v.verb and v.verb.infl == nil
							and not (v.modal or v.perfect or v.prog or v.passive or v.doSupport or v.be or v.haveto or v.goingto) then
							local imp = { cat = "CL", kind = "imp", vocative = subj, vg = v, comps = comps }
							Add(res, c.stop, imp, 1 + s.score + vg.score + c.score + 0.8)
						end
					end
				end
			end
		end
	end
end

-- An auxiliary first: "can you help", "is it ok", "has the boss spawned", "do you know".
function P:AuxStates(i)
	local states = {}
	local w = self:W(i)
	for _, r in ipairs(self.R[i] or {}) do
		if r.cat == "BE" and not r.be.base and not r.be.participle and not r.be.gerund then
			states[#states + 1] = { st = { advs = {}, be = true, beWord = w, inverted = true, past = r.be.past or nil }, form = r.be, kind = "be" }
		elseif r.cat == "DO" then
			states[#states + 1] = { st = { advs = {}, doSupport = true, doWord = w, inverted = true, past = r.dobe.past or nil }, kind = "do" }
		elseif r.cat == "HAVE" then
			states[#states + 1] = { st = { advs = {}, perfect = true, haveWord = w, inverted = true, past = r.have.past or nil }, kind = "have" }
		elseif r.cat == "MODAL" then
			states[#states + 1] = { st = { advs = {}, modal = r.modal, inverted = true }, kind = "modal" }
		end
	end
	return states
end

-- After an inverted auxiliary: subject, then the rest of the verb group, then complements.
-- Calls back with (subject, vg, comps, stop, score).
function P:Inverted(i, callback, allowWhGap)
	for _, aux in ipairs(self:AuxStates(i)) do
		local k = i + 1
		local st = aux.st
		if self:Has(k, "NEG") then
			st = CopyState(st)
			st.neg = true
			k = k + 1
		end
		for _, s in ipairs(self:NP(k)) do
			local subj = s.node
			if not subj.wh and not subj.whDet then
				local group = NewResults()
				if aux.kind == "be" then
					self:AfterBe(s.stop, CopyState(st), group, aux.form)
				else
					self:VGStep(s.stop, CopyState(st), group)
				end
				for _, vg in ipairs(group) do
					local v = vg.node
					for _, c in ipairs(self:Comps(v.stop, v)) do
						callback(subj, v, c.node.comps, c.stop, s.score + vg.score + c.score + self:Agreement(subj, v))
					end
				end
			end
		end
	end
end

function P:ClauseYesNo(i, res)
	self:Inverted(i, function(subj, v, comps, stop, score)
		if v.be and not v.verb and not HasComplement(comps) then return end
		Add(res, stop, { cat = "CL", kind = "ynq", subj = subj, vg = v, comps = comps }, score + 0.8)
	end)
end

L.WH_NP = { who = true, whom = true, what = true, which = true, whose = true, ["what else"] = true, ["who else"] = true, ["which one"] = true }
L.VOCATIVE = { everyone = true, everybody = true, guys = true, someone = true, somebody = true }
-- "any of the markers", "one of the keeps", "all of them"
L.PARTITIVE = {
	any = "", some = "いくつかの", all = "すべての", most = "ほとんどの", many = "多くの", each = "それぞれの", both = "両方の",
	one = "one", none = "none", neither = "neither", few = "少数の", several = "いくつかの", half = "半分の",
}
-- Nouns an adverbial relative clause can describe: "the third time I failed this trial".
L.GAP_NOUN = { time = true, day = true, week = true, year = true, moment = true, reason = true, place = true, way = true, night = true }
L.ORDINAL = { first = 1, second = 2, third = 3, fourth = 4, fifth = 5, sixth = 6, seventh = 7, eighth = 8, ninth = 9, tenth = 10 }

function P:ClauseWh(i, res)
	local w = self:W(i)
	if not w then return end
	-- the question word is a noun phrase: who / what / which X
	for _, a in ipairs(self:NP(i)) do
		local np = a.node
		if np.wh or np.whDet then
			-- as the subject: "who killed the boss", "what happened", "which class is better"
			for _, vg in ipairs(self:VG(a.stop)) do
				local v = vg.node
				for _, c in ipairs(self:Comps(v.stop, v)) do
					Add(res, c.stop, { cat = "CL", kind = "whq", subj = np, vg = v, comps = c.node.comps, whSubject = true },
						1 + a.score + vg.score + c.score)
				end
			end
			-- as an object or complement: "what are you doing", "who did you see", "what is that"
			self.allowStranded = true
			self:Inverted(a.stop, function(subj, v, comps, stop, score)
				Add(res, stop, { cat = "CL", kind = "whq", subj = subj, vg = v, comps = comps,
					wh = { word = np.wh or np.whDet, np = np } }, 1 + a.score + score)
			end)
			self.allowStranded = false
		end
	end
	-- how long is the queue
	local howAdj = self:WhAdj(i)
	if howAdj then
		self:Inverted(howAdj.stop, function(subj, v, comps, stop, score)
			if v.be and not v.verb and not S.HasComplement(comps) then
				Add(res, stop, { cat = "CL", kind = "whq", subj = subj, vg = v, comps = comps, wh = { word = "how", adj = howAdj.node } }, 1.5 + howAdj.score + score)
			end
		end)
	end
	-- an adverbial question word: where, when, why, how, what time, how much
	local wh = self:Has(i, "WH")
	if wh and not L.WH_NP[w] then
		self:Inverted(i + 1, function(subj, v, comps, stop, score)
			Add(res, stop, { cat = "CL", kind = "whq", subj = subj, vg = v, comps = comps,
				wh = { word = w, entry = wh.entry } }, 1 + score)
		end)
		-- "when is the raid": a noun after "is"
		-- the adverbial word as the start of a plain clause: "how you doing"
	end
end

-- Commands: "heal me", "do not push", "please wait", "be careful", "let's go", "let me know".
function P:ClauseImperative(i, res)
	local k = i
	local st = { advs = {}, inf = true, imperative = true }
	-- let's / let us + verb
	if self:Has(k, "LETS") then
		local group = NewResults()
		self:VGStep(k + 1, st, group)
		for _, vg in ipairs(group) do
			for _, c in ipairs(self:Comps(vg.stop, vg.node)) do
				Add(res, c.stop, { cat = "CL", kind = "lets", vg = vg.node, comps = c.node.comps }, 0.5 + vg.score + c.score)
			end
		end
	elseif self:W(k) == "let" and self:W(k + 1) == "us" then
		local group = NewResults()
		self:VGStep(k + 2, st, group)
		for _, vg in ipairs(group) do
			for _, c in ipairs(self:Comps(vg.stop, vg.node)) do
				Add(res, c.stop, { cat = "CL", kind = "lets", vg = vg.node, comps = c.node.comps }, 0.9 + vg.score + c.score)
			end
		end
	end
	-- let me / let us / let him + verb: the verb "let" with a bare verb after its object
	if self:Has(k, "LET") and false then return end
	-- do not / never
	if self:Has(k, "DO") and self:Has(k + 1, "NEG") then
		st.neg = true
		k = k + 2
	elseif self:Has(k, "NEG") then
		st.neg = true
		k = k + 1
	end
	local group = NewResults()
	self:VGStep(k, st, group)
	for _, vg in ipairs(group) do
		local v = vg.node
		if v.verb or v.be then
			for _, c in ipairs(self:Comps(v.stop, v)) do
				local comps = c.node.comps
				if not (v.be and not v.verb and not HasComplement(comps)) then
					local base = v.verb and (v.verb.base or v.verb.w) or "be"
					local penalty = L.STATIVE_START[base] and -1.5 or 0
					-- Bare role noun ("tank", "dps") alone or before a place ("tank on right") is not a command
					local skipRoleImp = (base == "tank" or base == "dps") and (#comps == 0 or (comps[1].kind == "pp" and L.PLACE_PREP[comps[1].node.prep]))
					-- a verb stored as an adjective (売りたい, 好き) is a statement about the speaker, not a command
					local ve = v.verb and v.verb.entry
					if ve and (ve.class == "i" or ve.class == "na" or (ve.ja or ""):sub(-9) == "ている" or (ve.ja or ""):sub(-9) == "でいる") then
						penalty = penalty - 4
					end
					if not skipRoleImp then
						Add(res, c.stop, { cat = "CL", kind = "imp", vg = v, comps = comps }, 0.3 + vg.score + c.score + penalty)
					end
				end
			end
		end
	end
end

-- there is / are: "there is a guild in the city"
function P:ClauseThere(i, res)
	if self:Has(i, "THERE") then
		for _, vg in ipairs(self:VG(i + 1)) do
			local v = vg.node
			if v.be and not v.verb then
				for _, c in ipairs(self:Comps(v.stop, v)) do
					if c.node.comps[1] and c.node.comps[1].kind == "np" then
						Add(res, c.stop, { cat = "CL", kind = "there", vg = v, comps = c.node.comps }, 1.5 + vg.score + c.score)
					end
				end
			end
		end
	end
	-- "is there a healer here", "are there any tanks"
	for _, aux in ipairs(self:AuxStates(i)) do
		if aux.kind == "be" and self:Has(i + 1, "THERE") then
			local group = NewResults()
			self:AfterBe(i + 2, CopyState(aux.st), group, aux.form)
			for _, vg in ipairs(group) do
				local v = vg.node
				if v.be and not v.verb then
					for _, c in ipairs(self:Comps(v.stop, v)) do
						if c.node.comps[1] and c.node.comps[1].kind == "np" then
							Add(res, c.stop, { cat = "CL", kind = "there", ynq = true, vg = v, comps = c.node.comps }, 1.6 + vg.score + c.score)
						end
					end
				end
			end
		end
	end
end

-- No subject: "looking for a group" (we are), "need two healers" (we need),
-- and telegraphic chat clauses ("cant rez in combat", "didnt see aoe", "been waiting 20 mins",
-- "never done this vet before", "gonna grab food", "missed mech", "got any pots?").
function P:ClauseFragment(i, res)
	local w = self:W(i)
	-- "going to + V" (from "gonna")
	if w == "going" and self:Has(i + 1, "TO") and self:VerbAt(i + 2, "base") then
		local group = NewResults()
		self:VGStep(i + 2, { advs = {}, goingto = true }, group)
		for _, vg in ipairs(group) do
			for _, c in ipairs(self:Comps(vg.node.stop, vg.node)) do
				Add(res, c.stop, { cat = "CL", kind = "decl", vg = vg.node, comps = c.node.comps, implied = "i" }, 0.8 + vg.score + c.score)
			end
		end
	end
	-- "been waiting 20 mins" / "been trying to join" (omitted "I have")
	if w == "been" and self:Has(i, "BE") then
		local group = NewResults()
		local st = { advs = {}, perfect = true, be = true, beWord = "been", beenForm = true }
		self:AfterBe(i + 1, st, group, L.BE.been)
		for _, vg in ipairs(group) do
			if vg.node.verb or HasComplement({}) then
				for _, c in ipairs(self:Comps(vg.node.stop, vg.node)) do
					if not (vg.node.be and not vg.node.verb and not HasComplement(c.node.comps)) then
						Add(res, c.stop, { cat = "CL", kind = "decl", vg = vg.node, comps = c.node.comps, implied = "i" }, 0.85 + vg.score + c.score)
					end
				end
			end
		end
	end
	-- "never done this vet before" / "never seen this" (omitted "I have" + past participle)
	if w == "never" then
		local pp = self:VerbAt(i + 1, "past")
		if not pp and self:W(i + 1) == "done" and not (T.userLexicon and T.userLexicon.done) then
			pp = { cat = "V", w = "done", base = "do", infl = "past", entry = { pos = "v", ja = "する", class = "s", particle = "を" }, pref = 2 }
		end
		if pp then
			local vg = { cat = "VG", verb = pp, perfect = true, neg = true, never = true, advs = {}, stop = i + 2 }
			for _, c in ipairs(self:Comps(i + 2, vg)) do
				Add(res, c.stop, { cat = "CL", kind = "decl", vg = vg, comps = c.node.comps, implied = "i" }, 0.9 + c.score)
			end
		end
	end
	-- Subjectless modal / past-did clauses: "cant rez in combat", "couldnt heal u", "didnt see aoe", "can tank or heal"
	if self:Has(i, "MODAL") or (w == "did" and self:Has(i, "DO")) then
		local group = self:VG(i)
		for _, vg in ipairs(group) do
			local v = vg.node
			if v.verb or v.be then
				for _, c in ipairs(self:Comps(v.stop, v)) do
					if not (v.be and not v.verb and not HasComplement(c.node.comps)) then
						Add(res, c.stop, { cat = "CL", kind = "decl", vg = v, comps = c.node.comps, implied = "i" }, 0.65 + vg.score + c.score)
					end
				end
			end
		end
	end
	local ing = self:VerbAt(i, "ing")
	if ing and not (w == "going" and self:Has(i + 1, "TO")) then
		local vg = { cat = "VG", verb = ing, prog = true, advs = {}, stop = i + 1 }
		for _, c in ipairs(self:Comps(i + 1, vg)) do
			Add(res, c.stop, { cat = "CL", kind = "decl", vg = vg, comps = c.node.comps, implied = "i" }, 0.6 + c.score)
		end
	end
	-- Subjectless past-tense statement: "missed mech", "forgot food", "crashed", "got any pots?"
	local past = self:VerbAt(i, "past")
	if past and w and not (T.userLexicon and T.userLexicon[w]) and not L.BE[w] and not L.DO[w] and not L.HAVE[w] then
		-- Avoid consuming a single-word noun/adjective with an irregular past homograph ("left")
		if not (i == self.n and self:Has(i, "N") and self:Has(i, "N").pref >= 2) then
			local group = NewResults()
			self:VGStep(i, { advs = {} }, group)
			for _, vg in ipairs(group) do
				if vg.node.verb and vg.node.past then
					for _, c in ipairs(self:Comps(vg.node.stop, vg.node)) do
						Add(res, c.stop, { cat = "CL", kind = "decl", vg = vg.node, comps = c.node.comps, implied = "i" }, 0.55 + vg.score + c.score)
					end
				end
			end
		end
	end
	local v = self:Has(i, "V")
	if v and v.infl == nil and (L.STATIVE_START[v.base or v.w or ""] or (v.entry and (v.entry.class == "i" or v.entry.class == "na"
		or (v.entry.ja or ""):sub(-9) == "ている" or (v.entry.ja or ""):sub(-9) == "でいる") and not L.BE[v.w or ""])) then
		local group = NewResults()
		self:VGStep(i, { advs = {} }, group)
		for _, vg in ipairs(group) do
			for _, c in ipairs(self:Comps(vg.node.stop, vg.node)) do
				Add(res, c.stop, { cat = "CL", kind = "decl", vg = vg.node, comps = c.node.comps, implied = "i" }, 0.5 + vg.score + c.score)
			end
		end
	end
end

-- A time word or a comment on the whole clause, in front of it: "now we need healers".
function P:ClauseFront(i, res)
	local adv = self:Has(i, "ADV")
	local w = self:W(i)
	if adv and adv.entry and w and (L.TIME_ADV[w] or L.SENTENCE_ADV[w] or adv.entry.time or (adv.item and adv.item.phrase)) then
		for _, a in ipairs(self:Clause(i + 1)) do
			local node = {}
			for k, v in pairs(a.node) do node[k] = v end
			local isSent = L.SENTENCE_ADV[w] or (adv.item and adv.item.phrase and not L.TIME_ADV[w] and not adv.entry.time)
			local front = { { ja = adv.entry.ja, w = w, sentence = isSent } }
			for _, f in ipairs(a.node.frontAdv or {}) do front[#front + 1] = f end
			node.frontAdv = front
			Add(res, a.stop, node, a.score + 0.1)
		end
	end
	-- "just let me know", "still need tank?", "feel free to ask": an adverb in front of a command or fragment
	if adv and adv.entry and w and L.ASPECT_ADV[w] and not L.TIME_ADV[w] and not L.SENTENCE_ADV[w] then
		for _, a in ipairs(self:Clause(i + 1)) do
			if a.node.kind == "imp" or (a.node.kind == "decl" and a.node.implied) then
				local node = {}
				for k, v in pairs(a.node) do node[k] = v end
				local front = { { ja = adv.entry.ja, w = w, aspect = true } }
				for _, f in ipairs(a.node.frontAdv or {}) do front[#front + 1] = f end
				node.frontAdv = front
				local bonus = (adv.item and adv.item.base == "feel free" and a.node.kind == "imp") and 1.2 or (a.node.implied and 0.25 or 0.1)
				Add(res, a.stop, node, a.score + bonus)
			end
		end
	end
	-- a time or place phrase in front: "in Cyrodiil we need healers"
	for _, p in ipairs(self:PP(i)) do
		for _, a in ipairs(self:Clause(p.stop)) do
			if a.node.kind == "decl" or a.node.kind == "ynq" or a.node.kind == "whq" or a.node.kind == "imp" then
				local node = {}
				for k, v in pairs(a.node) do node[k] = v end
				local front = { p.node }
				for _, f in ipairs(a.node.frontPP or {}) do front[#front + 1] = f end
				node.frontPP = front
				Add(res, a.stop, node, a.score + 0.05)
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------
-- A whole segment: clauses joined by conjunctions
--   { parts = { { conj = "and"|nil, kind = "main"|"sub", clause = CL, elliptical = bool } } }
-- ---------------------------------------------------------------------------------------

function P:Utterance(i)
	local need = { [i] = { score = 0, parts = {}, conj = nil } }
	local done = {}
	local best
	for idx = i, self.n + 1 do
		-- a main clause may follow a subordinate one directly: "if you need help let me know"
		local finished = done[idx]
		if finished and idx <= self.n and finished.parts[#finished.parts].kind == "sub" and not need[idx] then
			need[idx] = { score = finished.score, parts = finished.parts, conj = nil, subKind = nil, afterSub = true }
		end
		local n = need[idx]
		if n then
			-- a clause here
			for _, a in ipairs(self:Clause(idx)) do
				if not (n.subKind == "sub" and (n.conj == "before" or n.conj == "after") and a.node.kind == "imp") then
					local parts = {}
					for k, v in ipairs(n.parts) do parts[k] = v end
					parts[#parts + 1] = { conj = n.conj, kind = (n.subKind == "sub") and "sub" or "main", clause = a.node, leadConj = n.conj }
					local cand = { score = n.score + a.score, parts = parts }
					if not done[a.stop] or cand.score > done[a.stop].score then done[a.stop] = cand end
				end
			end
			-- a subordinate clause: "if you need help" (imperatives do not follow before/after)
			local sub = self:Has(idx, "CONJ")
			if sub and sub.kind == "sub" then
				for _, a in ipairs(self:Clause(idx + 1)) do
					local allowImp = not (sub.conj == "before" or sub.conj == "after")
					if a.node.kind == "decl" or a.node.kind == "ynq" or a.node.kind == "there" or (allowImp and a.node.kind == "imp") then
						local parts = {}
						for k, v in ipairs(n.parts) do parts[k] = v end
						parts[#parts + 1] = { conj = sub.conj, kind = "sub", clause = a.node, word = sub.w, leadConj = n.conj }
						local cand = { score = n.score + a.score + 0.2, parts = parts }
						if not done[a.stop] or cand.score > done[a.stop].score then done[a.stop] = cand end
					end
				end
			end
			-- a plain verb phrase sharing the subject (or modal): "went home and slept", "can tank or heal"
			if #n.parts > 0 and n.conj then
				local last
				for k = #n.parts, 1, -1 do if n.parts[k].kind == "main" then last = n.parts[k] break end end
				if last and (last.clause.subj or last.clause.implied) then
					local inheritModal = last.clause.vg and last.clause.vg.modal
					local group = NewResults()
					self:VGStep(idx, { advs = {} }, group)
					for _, vg in ipairs(group) do
						local v = vg.node
						if v.verb or v.be then
							for _, c in ipairs(self:Comps(v.stop, v)) do
								local comps = c.node.comps
								if not (v.be and not v.verb and not HasComplement(comps)) then
									local parts = {}
									for k2, v2 in ipairs(n.parts) do parts[k2] = v2 end
									local vCopy = v
									if inheritModal and not v.modal and not v.past and not v.doSupport and not v.perfect and v.verb and v.verb.infl == nil then
										vCopy = CopyState(v)
										vCopy.modal = inheritModal
									end
									local clause = { cat = "CL", kind = "decl", vg = vCopy, comps = comps, sharedSubject = last.clause.subj, implied = last.clause.implied }
									parts[#parts + 1] = { conj = n.conj, kind = "main", clause = clause, elliptical = true }
									local bonus = (inheritModal and vCopy.modal == inheritModal) and 0.35 or -0.2
									local cand = { score = n.score + vg.score + c.score + bonus, parts = parts }
									if not done[c.stop] or cand.score > done[c.stop].score then done[c.stop] = cand end
								end
							end
						end
					end
				end
			end
		end
		-- after a clause, a conjunction asks for another
		local d = done[idx]
		if d then
			if idx == self.n + 1 then
				if not best or d.score > best.score then best = d end
			end
			local conj = self:Has(idx, "CONJ")
			if conj and idx < self.n then
				local cand = { score = d.score, parts = d.parts, conj = conj.conj, subKind = conj.kind }
				if not need[idx + 1] or cand.score > need[idx + 1].score then need[idx + 1] = cand end
			end
		end
	end
	return best
end

-- ---------------------------------------------------------------------------------------
-- Entry points
-- ---------------------------------------------------------------------------------------

S.MAX_ITEMS = 40

-- Parse the words of one segment. Returns the best whole-segment analysis, or nil.
function S.Parse(items)
	if #items == 0 or #items > S.MAX_ITEMS then return nil end
	local parser = S.NewParser(items)
	local best = parser:Utterance(1)
	if best then best.parser = parser end
	return best
end

-- A readable dump of a tree, for the tests and for looking at what was understood.
function S.Dump(node, indent)
	indent = indent or ""
	if type(node) ~= "table" then return tostring(node) end
	local keys = {}
	for k in pairs(node) do
		if k ~= "parser" and k ~= "entry" and k ~= "item" and k ~= "head" and k ~= "whEntry" and k ~= "last" then keys[#keys + 1] = k end
	end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local out = {}
	for _, k in ipairs(keys) do
		local v = node[k]
		if type(v) == "table" then
			out[#out + 1] = indent .. tostring(k) .. ":\n" .. S.Dump(v, indent .. "  ")
		else
			out[#out + 1] = indent .. tostring(k) .. " = " .. tostring(v)
		end
	end
	return table.concat(out, "\n")
end
