-- PB's Translate X -- splitting a chat line into words
--
-- Chat text is not clean prose. It carries the client's own markup -- item links, colour
-- codes, texture icons -- and it is typed fast, on a controller, by people who write "u r"
-- and "dont". Both are dealt with here, before the grammar sees anything:
--
--   * markup is lifted out whole and handed back untouched in the output, so a linked item
--     stays a working link inside the translation;
--   * contractions and chat spellings are expanded into the words they stand for, so the
--     grammar only ever has to know "do not", never "don't", "dont" and "do'nt".
--
-- A token is one of
--   { kind = "word", w = "lower case", orig = "As Typed" }
--   { kind = "num",  v = "160" }
--   { kind = "punct", v = "." | "!" | "?" | "," | ";" | ":" }
--   { kind = "raw",  v = "anything else, verbatim" }

PBsTranslateX = PBsTranslateX or {}
local T = PBsTranslateX

-- Chat spellings, and the apostrophe-less contractions people type on a console keyboard.
-- Only forms that cannot mean anything else are listed: "its", "ill" and "were" are real
-- words and are left alone ("its" is the one exception -- in chat it is "it is" far more often
-- than the possessive). "def" is not here: in Cyrodiil it means defend, and dict/Cyrodiil.lua
-- has it.
local NORMALIZE = {
	-- Basic chat spellings use existing words so verbs and modifiers still compose.
	w8 = "wait", gr8 = "great", rly = "really", prolly = "probably",
	plox = "please", srs = "serious", m8 = "mate",
	im = "i am", ive = "i have", youre = "you are", theyre = "they are", hes = "he is", shes = "she is",
	eziest = "easiest", ezier = "easier",
	dont = "do not", doesnt = "does not", didnt = "did not", isnt = "is not", arent = "are not",
	wasnt = "was not", werent = "were not", cant = "can not", cannot = "can not",
	wont = "will not", couldnt = "could not", shouldnt = "should not", wouldnt = "would not",
	havent = "have not", hasnt = "has not", hadnt = "had not", mustnt = "must not",
	thats = "that is", whats = "what is", wheres = "where is", hows = "how is", whos = "who is",
	theres = "there is", heres = "here is", lets = "let's",
	wanna = "want to", gonna = "going to", gotta = "have to", hafta = "have to",
	imma = "i am going to", ima = "i am going to", finna = "going to", tryna = "trying to",
	outta = "out of", whatcha = "what are you", ["ya'll"] = "you all",
	musta = "must have", shoulda = "should have", coulda = "could have", woulda = "would have",
	lemme = "let me", gimme = "give me", yall = "you all", kinda = "kind of", sorta = "sort of",
	wat = "what", wut = "what", wot = "what",
	u = "you", ur = "your", r = "are", ya = "you", yu = "you", pls = "please", plz = "please",
	pl0x = "please", cuz = "because", coz = "because", bc = "because", cos = "because",
	tho = "though", thru = "through", til = "until", abt = "about", w = "with", bout = "about",
	b4 = "before", b = "be", shud = "should", cud = "could", wud = "would", ["2day"] = "today", tmrw = "tomorrow", tmr = "tomorrow", tonite = "tonight",
	rn = "right now", atm = "at the moment", n = "and", nd = "and", k = "ok", kk = "ok",
	okay = "ok", yea = "yes", yeah = "yes", yep = "yes", yup = "yes", nope = "no", nah = "no",
	ppl = "people", msg = "message", pic = "picture", ez = "easy", srsly = "seriously",
	prob = "probably", probs = "probably", sry = "sorry", soz = "sorry",
	plsss = "please", pleeease = "please", plss = "please", plzz = "please", plzzz = "please",
	someone = "someone", sb = "somebody", smth = "something", sth = "something",
	any1 = "anyone", every1 = "everyone", some1 = "someone", no1 = "no one",
	["w/o"] = "without", ["b/c"] = "because",
	tht = "that", aswell = "as well", theyy = "they", theyyy = "they",
	talkin = "talking", playin = "playing", goin = "going", doin = "doing",
	runnin = "running", chillin = "chilling", kiddin = "kidding", waitin = "waiting",
	tryin = "trying", lookin = "looking", comin = "coming", leavin = "leaving",
	gettin = "getting", sayin = "saying", feelin = "feeling", fightin = "fighting",
	nothin = "nothing", somethin = "something", staching = "stacking",
	-- 1.9.2 (wave 59): digits for sounds
	["2nite"] = "tonight", ["2night"] = "tonight", ["2morrow"] = "tomorrow", ["2moro"] = "tomorrow", ["2mrw"] = "tomorrow",
	w8 = "wait", w8in = "waiting", w8ing = "waiting", gr8 = "great", m8 = "mate", m8s = "mates", str8 = "straight",
	["4ever"] = "forever", l8 = "late", dat = "that", any1s = "anyone's", some1s = "someone's",
}

-- 1.9.2 (wave 59): "comin", "pushin", "happenin": a dropped g, read back only when the -ing form is a known verb.
local G_DROP_KEEP = {
	login = true, plugin = true, admin = true, cabin = true, within = true, begin = true, violin = true, robin = true,
	basin = true, origin = true, margin = true, muffin = true, penguin = true, dolphin = true, goblin = true, raisin = true,
	assassin = true, napkin = true, pumpkin = true, cousin = true, latin = true, satin = true, toxin = true, vitamin = true,
	protein = true, bulletin = true, akin = true, again = true, coffin = true, griffin = true, puffin = true, kevin = true,
	martin = true, justin = true, austin = true, gremlin = true, javelin = true, mannequin = true, sequin = true,
}
-- 1.9.2 (wave 59): "2" and "4" standing for to / too / for, and "c" for see
local NUM_WORD_PREV_BLOCK = {
	top = true, the = true, a = true, an = true, every = true, only = true, last = true, first = true, x = true, v = true, vs = true,
	page = true, phase = true, level = true, lvl = true, rank = true, tier = true, part = true, stage = true, wave = true, room = true,
	group = true, grp = true, number = true, ["or"] = true, ["and"] = true, about = true, around = true, of = true, by = true,
	plus = true, minus = true, times = true, kill = true, killed = true, kills = true, at = true, ["in"] = true, under = true, over = true,
}
local TO_FOR_OBJECT = {
	you = true, me = true, him = true, her = true, us = true, them = true, the = true, a = true, an = true, my = true, your = true,
	our = true, their = true, his = true, this = true, that = true, it = true, everyone = true, everybody = true,
}
local TO_VERB_PREV = {
	sec = true, second = true, secs = true, min = true, minute = true, moment = true, time = true, way = true, chance = true,
	reason = true, how = true, what = true, where = true, when = true, who = true, which = true, whether = true, lazy = true,
	hard = true, easy = true, fun = true, nice = true, good = true, ready = true, able = true, busy = true, tired = true,
	scared = true, afraid = true, happy = true, glad = true, sorry = true, want = true, wants = true, wanted = true,
	going = true, trying = true, try = true, tried = true, used = true, supposed = true, love = true, like = true, hate = true,
	forgot = true, forget = true, remember = true, decided = true, start = true, started = true, plan = true, planning = true,
	need = true, needs = true, needed = true, have = true, has = true, had = true, ought = true, too = true, enough = true,
	nothing = true, something = true, anything = true, here = true, there = true, back = true, home = true, ask = true,
	asked = true, tell = true, told = true, help = true, me = true, you = true, him = true, her = true, us = true, them = true,
}
local COUNTED_ROLE = {
	tank = true, tanks = true, heal = true, heals = true, healer = true, healers = true, dps = true, dd = true, dds = true,
	support = true, more = true, people = true, man = true, players = true, player = true,
}
local TOO_ADJ = {
	many = true, much = true, lazy = true, late = true, early = true, far = true, strong = true, weak = true, op = true,
	hard = true, easy = true, slow = true, fast = true, tanky = true, squishy = true, busy = true, tired = true, close = true,
	high = true, low = true, long = true, short = true, expensive = true, cheap = true, laggy = true, bad = true, good = true,
	big = true, small = true, scared = true, young = true, old = true, broke = true, stupid = true, dumb = true, hot = true,
	cold = true, loud = true, quiet = true, ez = true, soon = true, broken = true, squishy = true, slow = true,
}
local SEE_NEXT = {
	you = true, ya = true, them = true, him = true, her = true, it = true, the = true, that = true, this = true, what = true,
	your = true, anything = true, nothing = true, anyone = true, any = true, my = true, ur = true, there = true, him = true,
}
local SEE_PREV = { can = true, ["not"] = true, to = true, will = true, gonna = true, lets = true, ["let's"] = true, could = true }

-- Apostrophe past-tense shorthand in MMO chat ("dc'd", "rez'd", "res'd") is not "would".
local APOSTROPHE_PAST = {
	dc = "dced",
	rez = "rezzed",
	res = "resed",
}

-- 's after these is "is"; after anything else it is the possessive.
local S_IS = {
	it = true, that = true, what = true, where = true, who = true, how = true, there = true,
	here = true, he = true, she = true, this = true, everything = true, everyone = true,
	nothing = true, something = true, someone = true, when = true, why = true,
}

local N_T_BASE = { ca = "can", wo = "will", sha = "shall" }

-- Words after "ur" that make it "you are": ur doing great, ur so lucky, ur the best.
local YOU_ARE_NEXT = {
	so = true, too = true, very = true, really = true, ["not"] = true, welcome = true, right = true,
	a = true, an = true, the = true, all = true, here = true, there = true, back = true, late = true,
	free = true, online = true, ok = true, good = true, great = true, awesome = true, amazing = true,
	best = true, fine = true, lucky = true, crazy = true, funny = true, kidding = true, wrong = true,
	sure = true, still = true, already = true, just = true, gonna = true, going = true, being = true,
	cute = true, nice = true, kind = true, insane = true, op = true, dead = true, up = true, ready = true,
	["in"] = true, on = true, at = true, with = true, like = true,
}
-- Words after a sentence-initial "ill" that make it "I will".
local WILL_NEXT = {
	be = true, b = true, just = true, probably = true, prob = true, try = true, have = true, ["do"] = true,
	go = true, get = true, take = true, tank = true, heal = true, dps = true, come = true, check = true,
	wait = true, send = true, pass = true, join = true, never = true, always = true, still = true,
	brb = true, see = true, let = true, make = true, need = true, help = true, port = true, ["return"] = true,
}
-- Words after "be on" that make it "online": be on later, be on tonight.
local ONLINE_NEXT = {
	later = true, tonight = true, soon = true, tomorrow = true, today = true, now = true,
	after = true, ["in"] = true, at = true, all = true, every = true, ["until"] = true, til = true,
	most = true, mostly = true, usually = true, weekends = true, weekdays = true, daily = true,
}
-- Things that "are out" when released: the patch notes are out, is the new chapter out yet?
local RELEASED = {
	update = true, updates = true, patch = true, notes = true, chapter = true, dlc = true, trailer = true, video = true,
	season = true, expansion = true, pack = true, crate = true, crates = true, event = true, livestream = true, stream = true,
	pts = true, roadmap = true, set = true, sets = true, mount = true, bundle = true,
}
local OUT_AFTER = { yet = true, now = true, already = true, today = true, tomorrow = true, finally = true }
-- Counts read as minutes after a clause-final "in": in five, in twenty.
local BARE_COUNT = {
	one = true, two = true, three = true, four = true, five = true, six = true, seven = true, eight = true,
	nine = true, ten = true, fifteen = true, twenty = true, thirty = true, forty = true, fifty = true, sixty = true,
}
-- Words after a line-initial "wb" that make it "welcome back": wb man, wb guys.
local WB_GREETING_NEXT = {
	man = true, bro = true, dude = true, mate = true, buddy = true, everyone = true, all = true, guys = true,
	friend = true, hun = true, girl = true, sir = true, ["!"] = true, again = true, we = true, i = true,
}

local function PushWords(tokens, phrase, orig)
	local first = true
	for word in phrase:gmatch("[^ \t\r\n]+") do
		tokens[#tokens + 1] = { kind = "word", w = word, orig = first and orig or word }
		first = false
	end
end

-- One word as typed, possibly with an apostrophe, into one or more word tokens.
local function PushWord(tokens, orig, domain)
	local lower = T.Lower(orig)

	-- Double contractions: couldn't've / I'd've / shouldn't've.
	local compound = lower:match("^(.+'.+)'ve$")
	if compound then
		PushWord(tokens, compound, domain)
		PushWords(tokens, "have", orig)
		return
	end

	local head, tail = lower:match("^(.-)'([A-Za-z]*)$")
	if head and head ~= "" then
		if lower == "let's" then
			PushWords(tokens, "let's", orig)
			return
		end
		if lower == "ya'll" then
			PushWords(tokens, "y'all", orig)
			return
		end
		if tail == "t" and head:sub(-1) == "n" then
			local base = head:sub(1, -2)
			PushWords(tokens, (N_T_BASE[base] or base) .. " not", orig)
			return
		end
		if tail == "m" then
			PushWords(tokens, head .. " am", orig)
			return
		elseif tail == "re" then
			PushWords(tokens, head .. " are", orig)
			return
		elseif tail == "ve" then
			PushWords(tokens, head .. " have", orig)
			return
		elseif tail == "ll" then
			PushWords(tokens, head .. " will", orig)
			return
		elseif tail == "d" then
			local pastShorthand = APOSTROPHE_PAST[head]
			if pastShorthand then
				PushWords(tokens, pastShorthand, orig)
			else
				PushWords(tokens, head .. " would", orig)
			end
			return
		elseif tail == "s" or tail == "" then
			if tail == "s" and S_IS[head] then
				PushWords(tokens, head .. " is", orig)
			else
				local original = orig:match("^(.-)'") or head
				tokens[#tokens + 1] = { kind = "word", w = head, orig = original }
				tokens[#tokens + 1] = { kind = "word", w = "'s", orig = "'s" }
			end
			return
		end
		-- Anything else with an apostrophe in it: drop the apostrophe and carry on.
		lower = head .. tail
		orig = lower
	end

	-- UI terms and proper names must not be autocorrected into chat abbreviations.
	if domain == "ui" or (T.userLexicon and T.userLexicon[lower]) then
		tokens[#tokens + 1] = { kind = "word", w = lower, orig = orig }
		return
	end
	local expanded = NORMALIZE[lower]
	if expanded then
		PushWords(tokens, expanded, orig)
		return
	end
	if #lower >= 3 and lower:match("^o+$") then
		PushWords(tokens, "oh", orig)
		return
	end
	if #lower >= 5 and lower:sub(-2) == "in" and not lower:find("[^a-z]") and not G_DROP_KEEP[lower] and T.Lookup
		and not T.Lookup(lower) then
		local full = lower .. "g"
		local entry, infl = T.Lookup(full)
		if entry and (infl == "ing" or entry.pos == "v") then
			PushWords(tokens, full, orig)
			return
		end
	end
	if T.Typo and T.Typo.enabled and T.Typo.Correct then
		local corrected = T.Typo.Correct(lower, orig, NORMALIZE)
		if corrected then
			local reExpanded = NORMALIZE[corrected]
			PushWords(tokens, reExpanded or corrected, orig)
			return
		end
	end
	tokens[#tokens + 1] = { kind = "word", w = lower, orig = orig }
end

local PUNCT = { ["."] = true, ["!"] = true, ["?"] = true, [","] = true, [";"] = true, [":"] = true }

function T.Tokenize(text, domain)
	local tokens = {}
	if type(text) ~= "string" then
		return tokens
	end

	-- Typographic apostrophes (U+2018/U+2019) are what a phone or a PS5 keyboard may produce.
	text = text:gsub("\226\128\153", "'"):gsub("\226\128\152", "'")

	local i, length = 1, #text
	while i <= length do
		local c = text:sub(i, i)

		if c == "|" then
			local markup = text:match("^|H.-|h.-|h", i) or text:match("^|t.-|t", i)
			if markup then
				tokens[#tokens + 1] = { kind = "raw", v = markup }
				i = i + #markup
			else
				local colour = text:match("^|c%x%x%x%x%x%x", i) or text:match("^|r", i)
				if colour then
					i = i + #colour
				else
					tokens[#tokens + 1] = { kind = "raw", v = "|" }
					i = i + 1
				end
			end
		elseif c == "@" and (text:match("^@[ \t]", i) or text:match("^@%d+[ \t,.!?:]", i) or text:match("^@%d+$", i)
			or text:match("^@%d+[ap]m", i) or text:match("^@%d+:%d", i)) then
			-- 1.9.2 (wave 59): "push glade @ 5", "rez me @ the bridge": @ standing for "at"
			tokens[#tokens + 1] = { kind = "word", w = "at", orig = "@" }
			i = i + 1
		elseif c == "@" and text:match("^@[a-z]+", i) and T.Lookup and (function()
				local place = text:match("^@([a-z]+)", i)
				local after = text:sub(i + 1 + #place, i + 1 + #place)
				if after ~= "" and not after:match("[ \t,.!?]") then return false end
				local e = T.Lookup(place)
				local ja = e and e.ja or ""
				for _, tail in ipairs({ "砦", "街", "橋", "前哨地", "鉱山", "製材所", "農場", "シティ", "門", "地区" }) do
					if ja:sub(-#tail) == tail then return true end
				end
				return false
			end)() then
			-- 1.9.2 (wave 59): "@chal", "@ale": @ before a keep or town is "at" (an account id is not a place name)
			tokens[#tokens + 1] = { kind = "word", w = "at", orig = "@" }
			i = i + 1
		elseif c == "@" and text:match("^@[A-Za-z0-9]", i) then
			-- Protect ESO @AccountID mentions from being split and translated word-by-word.
			local handle = text:match("^@[A-Za-z0-9_.%-]+", i)
			while handle and #handle > 2 and handle:sub(-1) == "." do
				handle = handle:sub(1, -2)
			end
			tokens[#tokens + 1] = { kind = "raw", v = handle }
			i = i + #handle
		elseif (c == "h" or c == "H" or c == "w" or c == "W")
			and (text:match("^[Hh][Tt][Tt][Pp][Ss]?://[^%s]+", i) or text:match("^[Ww][Ww][Ww]%.[^%s]+", i)) then
			-- Protect URLs (https://..., http://..., www....) from being split and translated.
			local url = text:match("^[Hh][Tt][Tt][Pp][Ss]?://[^%s]+", i) or text:match("^[Ww][Ww][Ww]%.[^%s]+", i)
			while url and #url > 4 and url:sub(-1):match("[.,!?;:)%]]") do
				url = url:sub(1, -2)
			end
			tokens[#tokens + 1] = { kind = "raw", v = url }
			i = i + #url
		elseif c:match("[ \t\r\n]") then
			i = i + 1
		elseif c:match("[A-Za-z]") then
			local word
			if text:match("^[Ww]/[OoEe]", i) and not text:sub(i + 3, i + 3):match("[A-Za-z0-9]") then
				word = text:sub(i, i + 2)
			elseif text:match("^[Bb]/[Cc]", i) and not text:sub(i + 3, i + 3):match("[A-Za-z0-9]") then
				word = text:sub(i, i + 2)
			elseif text:match("^[Ww]/", i) and (i + 2 > length or text:sub(i + 2, i + 2):match("[ \t\r\n]")) then
				PushWords(tokens, "with", text:sub(i, i + 1))
				i = i + 2
				word = nil
			else
				word = text:match("^[vVnN][A-Za-z]+%+[0-3]", i)
					or text:match("^[A-Za-z][A-Za-z0-9]*'[A-Za-z]+'[Vv][Ee]", i)
					or text:match("^[A-Za-z][A-Za-z0-9]*'[A-Za-z]+", i)
					or text:match("^[A-Za-z][A-Za-z0-9]*", i)
			end
			if word then
				PushWord(tokens, word, domain)
				i = i + #word
			end
		elseif c:match("[0-9]") then
			local ratio = text:match("^[0-9]+:[0-9]+", i)
			if ratio then
				tokens[#tokens + 1] = { kind = "num", v = ratio }
				i = i + #ratio
			else
				local word = text:match("^[0-9]+[A-Za-z][A-Za-z0-9]*", i)
				if word then
					PushWord(tokens, word, domain)
					i = i + #word
				else
					local number = text:match("^[0-9]+[%.,]?[0-9]*", i)
					if number:sub(-1) == "." or number:sub(-1) == "," then
						number = number:sub(1, -2)
					end
					tokens[#tokens + 1] = { kind = "num", v = number }
					i = i + #number
				end
			end
		elseif PUNCT[c] then
			-- "..." and "?!" collapse to one mark; a question mark anywhere in the run wins.
			local run = text:match("^[%.!%?,;:]+", i)
			local mark = run:find("?", 1, true) and "?" or run:sub(1, 1)
			tokens[#tokens + 1] = { kind = "punct", v = mark }
			i = i + #run
		elseif text:sub(i, i + 1) == "--" then
			-- A typed double-hyphen separates clauses ("boss is at 15% -- burn it now!").
			tokens[#tokens + 1] = { kind = "punct", v = ";" }
			i = i + 2
		elseif text:sub(i, i + 2) == "—" or text:sub(i, i + 2) == "–" then
			-- A typed dash separates calls; do not turn it into a noun/object.
			tokens[#tokens + 1] = { kind = "punct", v = ";" }
			i = i + 3
		elseif c == "-" and text:sub(i - 1, i - 1):match("%s") and text:sub(i + 1, i + 1):match("%s") then
			tokens[#tokens + 1] = { kind = "punct", v = ";" }
			i = i + 1
		elseif c == "&" and i > 1 and text:sub(i - 1, i - 1):match("%s") and text:sub(i + 1, i + 1):match("%s") then
			tokens[#tokens + 1] = { kind = "word", w = "and", orig = "&" }
			i = i + 1
		elseif c == "-" and #tokens > 0 and tokens[#tokens].kind == "word" and text:sub(i + 1, i + 1):match("[A-Za-z]") then
			-- well-known, re-roll: read as two words.
			i = i + 1
		elseif c == "'" or c == "\"" or c == "(" or c == ")" or c == "*" or c == "~" then
			i = i + 1
		else
			-- Anything else -- another script, an emoji, a symbol -- stays as typed. Runs of it
			-- are kept together so a Japanese word is not cut into bytes.
			local run = text:match("^[^ \t\r\nA-Za-z0-9|%.!%?,;:]+", i) or c
			tokens[#tokens + 1] = { kind = "raw", v = run }
			i = i + #run
		end
	end

	-- Chat spellings whose reading depends on the next word (1.9.0):
	--   ur + doing / so / the best    -> you are   (ur gear stays "your")
	--   ill + verb at a clause start  -> I will    ("I feel ill" stays ill)
	--   wb at a line start, alone     -> welcome back ("any wb?" stays world boss)
	local i2 = 1
	while i2 <= #tokens do
		local token = tokens[i2]
		local previous, following = tokens[i2 - 1], tokens[i2 + 1]
		local atStart = not previous or previous.kind == "punct"
		local nextWord = following and following.kind == "word" and following.w or nil
		local typed = token.kind == "word" and token.orig and T.Lower(token.orig) or ""
		if typed == "ur" and token.w == "your" and nextWord and (YOU_ARE_NEXT[nextWord]
			or (#nextWord > 4 and nextWord:sub(-3) == "ing" and (T.Lookup(nextWord) or {}).pos ~= "n")) then
			token.w = "you"
			table.insert(tokens, i2 + 1, { kind = "word", w = "are", orig = "are" })
			i2 = i2 + 1
		elseif typed == "ya" and token.w == "you" and atStart
			and (not following or following.kind == "punct"
				or (nextWord and ({ i = true, we = true, he = true, she = true, they = true, it = true, you = true,
					there = true, that = true, this = true, my = true, our = true, the = true, all = true })[nextWord])) then
			-- Clause-initial "Ya we blocked em" is "yes", while "see ya" stays "you".
			token.w = "yes"
		elseif token.kind == "num" and (token.v == "2" or token.v == "4")
			and not (previous and (previous.kind == "num" or (previous.kind == "word" and NUM_WORD_PREV_BLOCK[previous.w])))
			and (function()
				-- 1.9.2 (wave 59): "comin 2 u", "ty 4 the res", "2 lazy 2 farm", "me 2"
				local prevW = previous and previous.kind == "word" and previous.w or nil
				local after = tokens[i2 + 2]
				local afterW = after and after.kind == "word" and after.w or nil
				local afterEnds = not after or after.kind == "punct"
				local function set(w) token.kind = "word"; token.w = w; token.orig = token.v; token.v = nil; return true end
				if nextWord and TO_FOR_OBJECT[nextWord] and prevW then
					return set(token.v == "2" and "to" or "for")
				end
				if token.v == "4" and nextWord and prevW and not COUNTED_ROLE[nextWord] and ({ more = true, tank = true, healer = true,
					dps = true, dd = true, lf = true, lfm = true, need = true, ready = true, here = true, someone = true, anyone = true,
					one = true, port = true, inv = true, invite = true, ty = true, thx = true, thanks = true, sellin = true, selling = true,
					wts = true, wtb = true, buying = true, sell = true, buy = true, looking = true })[prevW] then
					local e, infl = T.Lookup(nextWord)
					if e and infl ~= "plural" and (e.pos == "n" or e.pos == "a" or e.pos == "proper") then return set("for") end
				end
				if token.v == "2" and nextWord and TOO_ADJ[nextWord] and (nextWord == "many" or nextWord == "much" or afterEnds
					or ({ to = true, ["for"] = true, lol = true, now = true, today = true, tonight = true, though = true, man = true,
						bro = true, dude = true, ["and"] = true, but = true, because = true })[afterW or ""]
					or (after and after.kind == "num" and after.v == "2")) then
					return set("too")
				end
				if token.v == "2" and nextWord and prevW and TO_VERB_PREV[prevW] and not COUNTED_ROLE[nextWord] then
					local e, infl = T.Lookup(nextWord)
					local compound = afterW and T.Lookup(nextWord .. " " .. afterW)
					if e and not infl and (e.pos == "v" or (e.alts and e.alts.v)) and not (compound and compound.pos == "n") then
						return set("to")
					end
				end
				if token.v == "2" and not following and prevW and ({ me = true, you = true, us = true })[prevW] then
					return set("too")
				end
				return false
			end)() then
			-- rewritten in place
		elseif token.kind == "word" and token.w == "let" and nextWord == "us" and tokens[i2 + 2] and tokens[i2 + 2].kind == "word"
			and tokens[i2 + 2].w == "know" then
			-- 1.9.2: "let us know if you need heals" is "tell us" (never "let's know")
			token.w = "tell"
			table.remove(tokens, i2 + 2)
		elseif token.kind == "word" and token.w == "c" and nextWord and (SEE_NEXT[nextWord] or (previous and previous.kind == "word" and SEE_PREV[previous.w])) then
			token.w = "see"
		elseif typed == "ill" and token.w == "ill" and (atStart or (previous and previous.kind == "word"
			and ({ ok = true, yes = true, sure = true, alright = true, np = true, lol = true, fine = true })[previous.w])) and nextWord then
			local entry = T.Lookup(nextWord)
			if WILL_NEXT[nextWord] or (entry and (entry.pos == "v" or entry.alts and entry.alts.v) and not (entry.pos == "a")) then
				token.w, token.orig = "i", "I"
				table.insert(tokens, i2 + 1, { kind = "word", w = "will", orig = "will" })
				i2 = i2 + 1
			end
		elseif typed == "wb" and token.w == "wb" and atStart
			and (not following or following.kind == "punct" or (nextWord and WB_GREETING_NEXT[nextWord])) then
			token.w = "welcome"
			table.insert(tokens, i2 + 1, { kind = "word", w = "back", orig = "back" })
			if nextWord and nextWord ~= "we" and nextWord ~= "i" then
				-- wb man -> welcome back, man
				table.insert(tokens, i2 + 2, { kind = "punct", v = "," })
				i2 = i2 + 1
			end
			i2 = i2 + 1
		elseif token.kind == "word" and token.w == "on" and previous and previous.kind == "word" and previous.w == "be"
			and (not following or following.kind == "punct" or (nextWord and ONLINE_NEXT[nextWord])) then
			-- I'll be on later, be on tonight: online
			token.w = "online"
		elseif token.kind == "word" and token.w == "on" and previous and previous.kind == "word" and ({ am = true, are = true, is = true })[previous.w]
			and nextWord and ONLINE_NEXT[nextWord] and nextWord ~= "all"
			and tokens[i2 - 2] and tokens[i2 - 2].kind == "word" and ({ i = true, you = true, we = true, he = true, she = true, they = true })[tokens[i2 - 2].w] then
			-- I'm on most weekends, we're on tonight: online
			token.w = "online"
		elseif token.kind == "word" and token.w == "out" and previous and previous.kind == "word"
			and (not following or following.kind == "punct" or (nextWord and OUT_AFTER[nextWord] and (not tokens[i2 + 2] or tokens[i2 + 2].kind == "punct")))
			and (RELEASED[previous.w] or (({ is = true, are = true })[previous.w] and tokens[i2 - 2] and tokens[i2 - 2].kind == "word" and RELEASED[tokens[i2 - 2].w])) then
			-- 1.9.0: "the patch notes are out" -> have come out; "is the new chapter out yet" -> has ... come out
			if RELEASED[previous.w] then
				local k = i2 - 1
				while k > 1 and tokens[k].kind == "word" and not ({ is = true, are = true })[tokens[k].w] do k = k - 1 end
				if tokens[k] and tokens[k].kind == "word" and ({ is = true, are = true })[tokens[k].w] and (k == 1 or tokens[k - 1].kind == "punct") then
					tokens[k].w = tokens[k].w == "is" and "has" or "have"
					token.w = "come"
					table.insert(tokens, i2 + 1, { kind = "word", w = "out", orig = "out" })
					i2 = i2 + 1
				end
			else
				previous.w = previous.w == "is" and "has" or "have"
				token.w = "come"
				table.insert(tokens, i2 + 1, { kind = "word", w = "out", orig = "out" })
				i2 = i2 + 1
			end
		elseif token.kind == "word" and token.w == "on" and previous and previous.kind == "word" and previous.w == "still"
			and (not following or following.kind == "punct")
			and tokens[i2 - 2] and tokens[i2 - 2].kind == "word" and ({ you = true, u = true, he = true, she = true, they = true, we = true, i = true })[tokens[i2 - 2].w]
			and tokens[i2 - 3] and tokens[i2 - 3].kind == "word" and ({ are = true, is = true, am = true, r = true })[tokens[i2 - 3].w] then
			-- are you still on?: online
			token.w = "online"
		elseif token.kind == "word" and token.w == "on" and previous and previous.kind == "word" and previous.w == "still"
			and (not following or following.kind == "punct")
			and tokens[i2 - 2] and tokens[i2 - 2].kind == "word" and ({ are = true, is = true })[tokens[i2 - 2].w] then
			-- the buff is still on, is the deal still on?: still valid
			token.w = "valid"
		elseif token.kind == "word" and token.w == "on" and previous and previous.kind == "word" and previous.w == "still"
			and (not following or following.kind == "punct") and i2 >= 4 then
			-- is the event still on?: still valid
			local k = i2 - 2
			while k > 1 and tokens[k].kind == "word" and not ({ is = true, are = true })[tokens[k].w] do k = k - 1 end
			if tokens[k] and tokens[k].kind == "word" and ({ is = true, are = true })[tokens[k].w] and (k == 1 or tokens[k - 1].kind == "punct") then
				token.w = "valid"
			end
		elseif token.kind == "word" and (token.w == "afk" or token.w == "brb") and following and following.kind == "num"
			and tonumber(following.v) and tonumber(following.v) <= 120
			and (not tokens[i2 + 2] or tokens[i2 + 2].kind == "punct") then
			-- afk 5, brb 10: minutes
			table.insert(tokens, i2 + 2, { kind = "word", w = "minutes", orig = "minutes" })
			i2 = i2 + 2
		elseif token.kind == "word" and token.w == "in" and following and not (previous and previous.kind == "word" and previous.w == "be" and atStart)
			and (following.kind == "num" and tonumber(following.v) and tonumber(following.v) <= 120 or following.kind == "word" and BARE_COUNT[following.w]) then
			-- A bare count after "in" at the end of a clause is minutes in chat: be there in 5,
			-- we start in five, back in twenty. A pull countdown is seconds: pulling in three.
			local after = tokens[i2 + 2]
			if not after or after.kind == "punct" then
				local unit = "minutes"
				for back = i2 - 1, 1, -1 do
					local t = tokens[back]
					if t.kind == "punct" then break end
					if t.kind == "word" and (t.w == "pull" or t.w == "pulling" or t.w == "pulls" or t.w == "go" or t.w == "going")
						and not (tokens[back + 1] and tokens[back + 1].kind == "word" and tokens[back + 1].w == "to") then
						unit = "seconds"
						break
					end
				end
				table.insert(tokens, i2 + 2, { kind = "word", w = unit, orig = unit })
				i2 = i2 + 2
			end
		end
		i2 = i2 + 1
	end

	-- Resolve ambiguous contracted auxiliaries only with a following participle.
	-- Keep "I'd go" as would and "he's tired" as is; "I'd left" is had.
	for index, token in ipairs(tokens) do
		local previous = tokens[index - 1]
		local original = previous and previous.orig and previous.orig:lower() or ""
		local contractionD = token.w == "would" and original:match("'d$")
		local contractionS = token.w == "is" and original:match("'s$")
		if contractionD or contractionS then
			local k = index + 1
			local perfectAdverb = false
			while tokens[k] and tokens[k].kind == "word" and
				(tokens[k].w == "already" or tokens[k].w == "just" or tokens[k].w == "never" or tokens[k].w == "not") do
				if tokens[k].w ~= "not" then perfectAdverb = true end
				k = k + 1
			end
			local nextToken = tokens[k]
			if nextToken and nextToken.kind == "word" then
				local entry, infl = T.Lookup(nextToken.w)
				local irregular = T.irregular[nextToken.w]
				local participle = nextToken.w == "been" or infl == "past" or irregular and irregular.inflection == "past"
				-- 's + adjective is usually a state, even if a verb has the same spelling.
				local adjective = entry and (entry.pos == "a" or entry.alts and entry.alts.a)
				local following = tokens[k + 1]
				local hasObject = following and following.kind == "word" and
					(following.w == "me" or following.w == "you" or following.w == "him" or following.w == "her"
					or following.w == "us" or following.w == "them" or following.w == "the" or following.w == "a")
				local perfectEvidence = nextToken.w == "been" or nextToken.w == "gone" or perfectAdverb or hasObject
				if participle and (contractionD or nextToken.w == "gone" or nextToken.w == "been" or not adjective and perfectEvidence) then
					token.w = contractionD and "had" or "has"
				end
			end
		end
	end
	return tokens
end
