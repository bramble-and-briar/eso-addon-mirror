-- PB's Translate -- Elongation normalization and fast edit-distance-1 typo correction
--
-- Players type fast in combat or on a controller: "plsssss", "sooooo", "helar", "tnak",
-- "waht", "thnaks", "dungeonn", "becuase". This module resolves those ONLY for unknown
-- words, preserving:
--   * all dictionary words and inflections (never mutates a real word like "form" or "bone")
--   * all user dictionary words
--   * capitalized proper names (e.g. "ZqxvPlayer")
--   * foreign-language lines (e.g. German "Ich habe keine Zeit heute") and gibberish
--
-- Uses a lazily built SymSpell-style delete index over built-in single-word entries plus
-- QWERTY adjacency checks for substitutions, keeping per-lookup latency well under 0.1 ms
-- and memory overhead within a few MB (20 MB budget).
--
-- Lua 5.1 compatible: byte-safe ASCII patterns only.

PBsTranslate = PBsTranslate or {}
local T = PBsTranslate

local Typo = { enabled = true }
T.Typo = Typo

-- Grammar words that live outside the lexicon table and must be recognized as valid targets.
local GRAMMAR_WORDS = {
	am = true, is = true, are = true, was = true, were = true, be = true, been = true, being = true,
	["do"] = true, does = true, did = true, have = true, has = true, had = true,
	will = true, would = true, shall = true, should = true, can = true, could = true,
	must = true, may = true, might = true, ["not"] = true, never = true,
	a = true, an = true, the = true, to = true, of = true, ["in"] = true, on = true, at = true,
	for_ = false, ["for"] = true, with = true, from = true, by = true, about = true, into = true,
	["and"] = true, but = true, ["or"] = true, so = true, ["then"] = true, ["if"] = true,
	when = true, where = true, what = true, who = true, why = true, how = true, which = true,
	that = true, this = true, these = true, those = true, there = true, here = true,
	i = true, you = true, we = true, they = true, he = true, she = true, it = true,
	me = true, us = true, them = true, him = true, her = true,
	my = true, your = true, our = true, their = true, his = true, its = true,
	please = true, thank = true, thanks = true, sorry = true, because = true, really = true,
}

-- High-frequency chat typos (including short 3-4 letter transpositions / missing letters)
-- that are guaranteed unambiguous in English chat.
local DIRECT_TYPOS = {
	teh = "the", hte = "the", adn = "and", nad = "and", yuo = "you", oyu = "you",
	taht = "that", htat = "that", waht = "what", whta = "what", hwta = "what",
	wiht = "with", wtih = "with", form = nil, -- never override real word "form"
	tnak = "tank", takn = "tank", tamk = "tank",
	helar = "healer", healre = "healer", haeler = "healer", heler = "healer", hesler = "healer", heeler = "healer",
	bos = "boss", geer = "gear", delya = "delay", repiar = "repair", wiat = "wait",
	sory = "sorry", srry = "sorry", sorrry = "sorry",
	thnaks = "thanks", thnks = "thanks", tahnks = "thanks", thankss = "thanks",
	plase = "please", plese = "please", pelaes = "please", pleae = "please",
	realy = "really", raelly = "really", relly = "really",
	becuase = "because", beacuse = "because", becuz = "because",
	freind = "friend", freinds = "friends",
	peopel = "people", poeple = "people",
	dungeo = "dungeon", dungeonn = "dungeon", dungoen = "dungeon",
	queu = "queue", qeue = "queue", queeu = "queue",
	woudl = "would", shoudl = "should", coudl = "could",
	dosent = "does not", doesnt = nil, didint = "did not",
	probaly = "probably", defintely = "definitely", definatly = "definitely",
	tomorow = "tomorrow", tommorow = "tomorrow", yestarday = "yesterday",
	togehter = "together", evryone = "everyone", everyoen = "everyone",
	somone = "someone", someoen = "someone", anyoen = "anyone", anynoe = "anyone",
	nobdy = "nobody", nothign = "nothing", somethign = "something",
	qurst = "quest", quset = "quest", qeust = "quest",
	gruop = "group", gropu = "group", goruop = "group",
	invtie = "invite", ivnite = "invite",
	repiar = "repair", repiarz = "repairs",
	potino = "potion", potinos = "potions",
	damge = "damage", damgae = "damage",
	attakc = "attack", atack = "attack",
	defned = "defend", defedn = "defend",
	resurect = "resurrect",
	wiating = "waiting", watining = "waiting", wating = "waiting",
	comign = "coming", comming = "coming",
	goign = "going", giong = "going",
	doign = "doing",
	lookign = "looking", lokking = "looking",
	needign = "needing",
	healign = "healing", haeling = "healing",
	lagigng = "lagging", laging = "lagging",
	disconected = "disconnected",
	achievment = "achievement", acheivement = "achievement",
	guildd = "guild", guidl = "guild",
	trila = "trial", triasl = "trials",
	bosos = "boss", bss = nil,
	shiled = "shield", sheild = "shield",
	swrod = "sword", swodr = "sword",
	amror = "armor", amrour = "armor",
	poton = "potion", potons = "potions",
	stmaina = "stamina", stamnia = "stamina",
	magika = "magicka", magica = "magicka",
	helath = "health", haelth = "health",
	ultiamte = "ultimate", ultmate = "ultimate",
	synergi = "synergy",
	interupt = "interrupt", interrpt = "interrupt",
	tautn = "taunt", tuant = "taunt",
	mechancis = "mechanics", mechs = nil,
	cyrodil = "cyrodiil", cyrodiill = "cyrodiil", cyrodill = "cyrodiil",
	wayhsrine = "wayshrine", wayshrien = "wayshrine",
	whsiper = "whisper", wihsper = "whisper",
	trdae = "trade", tarade = "trade",
	merchatn = "merchant", bnak = "bank", bnaker = "banker",
	reayd = "ready", raedy = "ready", reday = "ready",
	alredy = "already", alerady = "already",
	alwyas = "always", alwasy = "always",
	agani = "again", agian = "again",
	enouhg = "enough", enogh = "enough",
	toady = "today", tody = nil,
	tonihgt = "tonight", tonigt = "tonight",
	minut = "minute", minuts = "minutes", mintues = "minutes",
	seocnd = "second", seocnds = "seconds",
	dugeon = "dungeon", dungon = "dungeon", dungen = "dungeon",
	dalies = "dailies", daliy = "daily", dpd = "dps",
}

-- QWERTY adjacent keys (for safe 1-char substitution validation).
local ADJACENT = {
	q = "was", w = "qeasd", e = "wrsdf", r = "etdfg", t = "ryfgh", y = "tughj", u = "yihjk", i = "uojkl", o = "ipkl", p = "ol",
	a = "qwszx", s = "qweadzx", d = "wersfxc", f = "ertdgcv", g = "rtyfhvb", h = "tyugjbn", j = "yuihknm", k = "uiojlm", l = "iopk",
	z = "asx", x = "zsdc", c = "xdfv", v = "cfgb", b = "vghn", n = "bhjm", m = "njk",
}

local function IsAdjacentKey(a, b)
	local row = ADJACENT[a]
	return row ~= nil and row:find(b, 1, true) ~= nil
end

-- Check if a word is already known (lexicon, cyrodiil, irregular, grammar, or inflection).
local function IsKnownWord(w, normalizeTable)
	if GRAMMAR_WORDS[w] then return true end
	if normalizeTable and normalizeTable[w] then return true end
	if T.userLexicon and T.userLexicon[w] then return true end
	if T.Exact and T.Exact(w) then return true end
	if T.irregular and T.irregular[w] then return true end
	if T.Lookup and T.Lookup(w) then return true end
	return false
end

-- ---------------------------------------------------------------------------------------
-- Elongation normalization: "sooooo" -> "so", "plsssss" -> "pls", "goooood" -> "good"
-- ---------------------------------------------------------------------------------------

local function CollapseRuns(w, maxRun)
	local out = {}
	local i, n = 1, #w
	while i <= n do
		local c = w:sub(i, i)
		local j = i + 1
		while j <= n and w:sub(j, j) == c do j = j + 1 end
		local len = j - i
		if len > maxRun then len = maxRun end
		out[#out + 1] = string.rep(c, len)
		i = j
	end
	return table.concat(out)
end

-- Collapse 3+ repeated ASCII letters only if the collapsed form is a known word.
function Typo.DeElongate(w, normalizeTable)
	if #w < 4 or not w:match("^[a-z]+$") then return nil end
	-- Quick check: does it contain 3 identical letters in a row?
	local hasTriple = false
	for i = 1, #w - 2 do
		local b = w:byte(i)
		if b == w:byte(i + 1) and b == w:byte(i + 2) then
			hasTriple = true
			break
		end
	end
	if not hasTriple then return nil end

	-- Try collapsing runs to max 2 first ("goooood" -> "good", "sooorry" -> "sorry"),
	-- then to max 1 ("sooooo" -> "so", "plsssss" -> "pls", "waitttt" -> "wait").
	local c2 = CollapseRuns(w, 2)
	if c2 ~= w then
		if IsKnownWord(c2, normalizeTable) then return c2 end
		if DIRECT_TYPOS[c2] then return DIRECT_TYPOS[c2] end
	end
	local c1 = CollapseRuns(w, 1)
	if c1 ~= w then
		if IsKnownWord(c1, normalizeTable) then return c1 end
		if DIRECT_TYPOS[c1] then return DIRECT_TYPOS[c1] end
	end

	-- Mixed case: one run needs 2, another needs 1 ("reeealllyyy" -> "really", "soryyy" -> "sory" -> "sorry").
	-- Collapse trailing run to 1 while keeping internal runs at 2.
	if c2 ~= w and #c2 >= 3 and c2:byte(#c2) == c2:byte(#c2 - 1) then
		local trimTail = c2:sub(1, -2)
		if IsKnownWord(trimTail, normalizeTable) then return trimTail end
		if DIRECT_TYPOS[trimTail] then return DIRECT_TYPOS[trimTail] end
	end
	return nil
end

-- ---------------------------------------------------------------------------------------
-- Lazy SymSpell-style delete index for edit-distance-1 typo recovery
-- ---------------------------------------------------------------------------------------

local deleteIndex = nil
local builtSeq = 0
local wordRank = nil
local phraseWords = nil

local function BuildIndex()
	local idx = {}
	local rank = {}
	local pWords = {}
	local function RecordPhraseWords(dict)
		for k in pairs(dict or {}) do
			if k:find(" ", 1, true) then
				for part in k:gmatch("[^ \t\r\n]+") do
					pWords[part] = true
				end
			end
		end
	end
	RecordPhraseWords(T.lexicon)
	RecordPhraseWords(T.cyrodiilLexicon)

	local function AddWord(w, seq)
		if #w < 4 or #w > 18 or not w:match("^[a-z]+$") then return end
		if rank[w] and rank[w] <= seq then return end
		rank[w] = seq
		for i = 1, #w do
			local del = w:sub(1, i - 1) .. w:sub(i + 1)
			local bucket = idx[del]
			if not bucket then
				idx[del] = w
			elseif type(bucket) == "string" then
				if bucket ~= w then idx[del] = { bucket, w } end
			elseif #bucket < 4 then
				local seen = false
				for _, v in ipairs(bucket) do if v == w then seen = true break end end
				if not seen then bucket[#bucket + 1] = w end
			end
		end
	end

	-- Core grammar words get highest priority (rank 1).
	for w in pairs(GRAMMAR_WORDS) do AddWord(w, 1) end
	-- General lexicon: prioritise earlier (everyday/core/ESO) definitions; skip obscure slang-net tail.
	for k, e in pairs(T.lexicon or {}) do
		if not k:find(" ", 1, true) and (e.seq or 99999) <= 6500 then
			AddWord(k, (e.seq or 5000) + 10)
		end
	end
	for k, e in pairs(T.cyrodiilLexicon or {}) do
		if not k:find(" ", 1, true) then
			AddWord(k, (e.seq or 5000) + 20)
		end
	end
	deleteIndex = idx
	wordRank = rank
	phraseWords = pWords
	builtSeq = T.defineSeq or 0
end

local function EnsureIndex()
	if not deleteIndex or builtSeq ~= (T.defineSeq or 0) then
		BuildIndex()
	end
end

function Typo.Warmup()
	EnsureIndex()
end

-- Exact Damerau-Levenshtein distance-1 check with substitution adjacency guard.
-- Returns matchKind: 1 = transposition, 2 = insertion/deletion, 3 = adjacent-key substitution, nil = no match.
local function Distance1Kind(a, b)
	local la, lb = #a, #b
	if la == lb then
		local d1, d2
		for i = 1, la do
			if a:byte(i) ~= b:byte(i) then
				if not d1 then d1 = i
				elseif not d2 then d2 = i
				else return nil end
			end
		end
		if d1 and d2 then
			-- Adjacent transposition: "tnak" <-> "tank"
			if d2 == d1 + 1 and a:byte(d1) == b:byte(d2) and a:byte(d2) == b:byte(d1) then
				return 1
			end
			return nil
		elseif d1 then
			-- Single substitution: require length >= 5 and QWERTY-adjacent key to prevent foreign/gibberish false positives.
			if la >= 5 and IsAdjacentKey(a:sub(d1, d1), b:sub(d1, d1)) then
				return 3
			end
			return nil
		end
		return nil
	elseif la == lb + 1 then
		-- One extra char in a ("dungeonn" -> "dungeon")
		local i, j, diffs = 1, 1, 0
		while i <= la and j <= lb do
			if a:byte(i) == b:byte(j) then
				i = i + 1; j = j + 1
			else
				diffs = diffs + 1
				if diffs > 1 then return nil end
				i = i + 1
			end
		end
		return 2
	elseif lb == la + 1 then
		-- One missing char in a ("helar" -> "healer", "sory" -> "sorry")
		local i, j, diffs = 1, 1, 0
		while i <= la and j <= lb do
			if a:byte(i) == b:byte(j) then
				i = i + 1; j = j + 1
			else
				diffs = diffs + 1
				if diffs > 1 then return nil end
				j = j + 1
			end
		end
		return 2
	end
	return nil
end

-- Correct a single unknown lower-case word, or return nil if it should stay untouched.
-- orig is the as-typed token (used to protect mixed-case proper names like "ZqxvPlayer").
function Typo.Correct(w, orig, normalizeTable)
	if not Typo.enabled or type(w) ~= "string" then return nil end
	if #w < 3 or #w > 18 or not w:match("^[a-z]+$") then return nil end
	if T.userLexicon and T.userLexicon[w] then return nil end
	-- Protect mixed-case proper names (e.g. "ZqxvPlayer", "Zeit"); allow all-lower or ALL-CAPS chat.
	if orig and orig:match("^[A-Z][a-z]") then return nil end
	if IsKnownWord(w, normalizeTable) then return nil end

	-- 1. Elongation normalization ("plsssss", "sooooo", "waitttt", "goooood").
	local de = Typo.DeElongate(w, normalizeTable)
	if de then return de end

	-- Protect words that participate in multi-word dictionary phrases ("zerg surfing", "easter egg", "talking smack")
	-- as well as their regular verb/plural inflections ("spaced" for "space out", "tagged" for "tag along").
	EnsureIndex()
	if phraseWords then
		if phraseWords[w] then return nil end
		local stem = w:match("^(.+)ed$") or w:match("^(.+)ing$") or w:match("^(.+)es$") or w:match("^(.+)s$")
		if stem and #stem >= 3 then
			if phraseWords[stem] or phraseWords[stem .. "e"]
				or (#stem >= 4 and stem:sub(-1) == stem:sub(-2, -2) and phraseWords[stem:sub(1, -2)]) then
				return nil
			end
		end
	end

	-- 2. Direct high-confidence chat typo table.
	local direct = DIRECT_TYPOS[w]
	if direct then return direct end

	-- 3. Require >= 5 letters for automatic edit-distance search so short slang/foreign words
	--    ("habe", "bone", "tcx", "zqxv") are never falsely altered.
	if #w < 5 then return nil end
	local bestWord, bestKind, bestRank

	local function Consider(cand)
		if not cand or cand == w then return end
		local kind = Distance1Kind(w, cand)
		if not kind then return end
		-- First letter mismatch is much riskier (e.g. "unflag", "keine", "heute") unless transposition.
		if kind ~= 1 and w:byte(1) ~= cand:byte(1) then return end
		local r = wordRank[cand] or 99999
		if not bestWord or kind < bestKind or (kind == bestKind and r < bestRank) then
			bestWord, bestKind, bestRank = cand, kind, r
		end
	end

	-- 3a. Direct adjacent transposition probe (exact O(n), highest precision).
	for i = 1, #w - 1 do
		if w:byte(i) ~= w:byte(i + 1) then
			local swapped = w:sub(1, i - 1) .. w:sub(i + 1, i + 1) .. w:sub(i, i) .. w:sub(i + 2)
			if wordRank[swapped] then Consider(swapped) end
		end
	end
	if bestWord and bestKind == 1 then return bestWord end

	-- 3b. Missing-character lookup: w itself is a delete-key of a longer dictionary word.
	local exactBucket = deleteIndex[w]
	if type(exactBucket) == "string" then
		Consider(exactBucket)
	elseif type(exactBucket) == "table" then
		for _, cand in ipairs(exactBucket) do Consider(cand) end
	end

	-- 3c. Extra-character or adjacent-key substitution lookup: delete 1 char from w.
	for i = 1, #w do
		local del = w:sub(1, i - 1) .. w:sub(i + 1)
		if wordRank[del] then Consider(del) end
		local bucket = deleteIndex[del]
		if type(bucket) == "string" then
			Consider(bucket)
		elseif type(bucket) == "table" then
			for _, cand in ipairs(bucket) do Consider(cand) end
		end
	end

	-- Guard: only accept substitutions for well-known core/ESO vocabulary (rank <= 3500).
	if bestWord and bestKind == 3 and (bestRank or 99999) > 3500 then
		return nil
	end
	return bestWord
end
