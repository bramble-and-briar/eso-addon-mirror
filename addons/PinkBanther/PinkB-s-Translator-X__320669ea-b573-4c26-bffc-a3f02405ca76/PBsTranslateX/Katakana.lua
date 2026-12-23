-- A spelling-based fallback for English UI terms. Explicit readings and dictionary
-- entries are resolved by the caller before this is used. Works on ASCII bytes in Lua 5.1.
local addon = PBS_TRANSLATE_X
if not addon then return end
local T = addon.engine

-- Index by consonant and then by vowel. The last entry is the sound before another
-- consonant or at the end of a word.
local sounds = {
	[""] = { "ア", "イ", "ウ", "エ", "オ" },
	b = { "バ", "ビ", "ブ", "ベ", "ボ", "ブ" },
	d = { "ダ", "ディ", "ドゥ", "デ", "ド", "ド" },
	f = { "ファ", "フィ", "フ", "フェ", "フォ", "フ" },
	g = { "ガ", "ギ", "グ", "ゲ", "ゴ", "グ" },
	h = { "ハ", "ヒ", "フ", "ヘ", "ホ", "フ" },
	j = { "ジャ", "ジ", "ジュ", "ジェ", "ジョ", "ジ" },
	k = { "カ", "キ", "ク", "ケ", "コ", "ク" },
	m = { "マ", "ミ", "ム", "メ", "モ", "ム" },
	n = { "ナ", "ニ", "ヌ", "ネ", "ノ", "ン" },
	p = { "パ", "ピ", "プ", "ペ", "ポ", "プ" },
	r = { "ラ", "リ", "ル", "レ", "ロ", "ル" },
	s = { "サ", "シ", "ス", "セ", "ソ", "ス" },
	t = { "タ", "ティ", "トゥ", "テ", "ト", "ト" },
	v = { "ヴァ", "ヴィ", "ヴ", "ヴェ", "ヴォ", "ヴ" },
	w = { "ワ", "ウィ", "ウ", "ウェ", "ウォ", "ウ" },
	y = { "ヤ", "イ", "ユ", "イェ", "ヨ", "イ" },
	z = { "ザ", "ジ", "ズ", "ゼ", "ゾ", "ズ" },
	sh = { "シャ", "シ", "シュ", "シェ", "ショ", "シュ" },
	ch = { "チャ", "チ", "チュ", "チェ", "チョ", "チ" },
	th = { "サ", "シ", "ス", "セ", "ソ", "ス" },
}
sounds.l = sounds.r
sounds.q = sounds.k
local vowels = { a = 1, i = 2, u = 3, e = 4, o = 5, y = 2 }
local pairsOfVowels = {
	ai = "ai", ay = "ai", au = "o-", aw = "o-", ea = "i-", ee = "i-", ei = "ei",
	ey = "ei", ie = "i-", oa = "o-", oi = "oi", oo = "u-", ou = "au", oy = "oi",
	ar = "a-", er = "a-", ir = "a-", ["or"] = "o-", ur = "a-",
}
local longVowel = { a = "ei", i = "ai", o = "o-", u = "u-" }
-- Product and fantasy names often join familiar roots without spaces. Recognise
-- these before collapsing double letters or treating "gh" as two consonants.
local roots = {
	black = "ブラック", white = "ホワイト", gold = "ゴールド", silver = "シルバー", iron = "アイアン",
	heart = "ハート", light = "ライト", night = "ナイト", knight = "ナイト", sky = "スカイ",
	wolf = "ウルフ", wyrm = "ワーム", raven = "レイヴン", caller = "コーラー", spire = "スパイア",
	berg = "ベルグ", ford = "フォード", wood = "ウッド", stone = "ストーン",
	fall = "フォール", watch = "ウォッチ", fire = "ファイア", heim = "ヘイム", dale = "デイル", hold = "ホールド", haven = "ヘイヴン",
}

local function ReadWord(word)
	word = word:gsub("ph", "f"):gsub("ck", "k"):gsub("qu", "kw"):gsub("x", "ks")
	word = word:gsub("c([eiy])", "s%1"):gsub("c([^h])", "k%1"):gsub("c$", "k")
	word = word:gsub("([bdfgklmnprstz])%1", "%1")
	local result, i = {}, 1
	while i <= #word do
		local c = word:sub(i, i)
		local pair = word:sub(i, i + 1)
		if sounds[pair] and #pair == 2 then
			c, i = pair, i + 2
		elseif vowels[c] and not (c == "y" and vowels[word:sub(i + 1, i + 1)]) then
			c = ""
		else
			i = i + 1
		end
		local row = sounds[c]
		if not row then return end
		local vowel = word:sub(i, i)
		local two = word:sub(i, i + 1)
		local sound = pairsOfVowels[two]
		if two:sub(2) == "r" and vowels[word:sub(i + 2, i + 2)] then sound = nil end
		if word:sub(i, i + 3) == "ight" then
			sound, i = "ai", i + 3
		elseif sound then
			i = i + 2
		elseif vowels[vowel] then
			if longVowel[vowel] and word:sub(i + 1):match("^[^aeiouy]e$") then
				sound = longVowel[vowel]
				word = word:sub(1, -2)
			else
				sound = vowel
			end
			i = i + 1
		end
		if sound then
			result[#result + 1] = row[vowels[sound:sub(1, 1)]]
			local extra = sound:sub(2)
			if extra ~= "" then result[#result + 1] = extra == "-" and "ー" or sounds[""][vowels[extra]] end
		else
			result[#result + 1] = row[6]
		end
	end
	return table.concat(result)
end

function addon.ToKatakana(word)
	-- Leave acronyms, account handles, mixed-case identifiers and unpronounceable IDs intact.
	if #word < 3 or #word > 48 or not word:match("^[A-Za-z]+$") or word:match("^[A-Z]+$")
		or word:find("[a-z][A-Z]") then return end
	local lower = T.Lower(word)
	if not lower:find("[aeiouy]") or lower:find("([jqvx])%1") then return end
	if roots[lower] then return roots[lower] end
	-- Plural product names retain the reading of their underlying compound.
	if lower:sub(-1) == "s" then
		for length = 3, math.min(6, #lower - 4) do
			if roots[lower:sub(-length - 1, -2)] then lower = lower:sub(1, -2); break end
		end
	end
	for length = math.min(6, #lower - 3), 3, -1 do
		local first, last = roots[lower:sub(1, length)], roots[lower:sub(-length)]
		if first then
			local rest = lower:sub(length + 1)
			local tail = roots[rest] or ReadWord(rest)
			if tail then return first .. tail end
		elseif last then
			local rest = lower:sub(1, -length - 1)
			local head = roots[rest] or ReadWord(rest)
			if head then return head .. last end
		end
	end
	if lower:find("[^aeiouy][^aeiouy][^aeiouy][^aeiouy][^aeiouy]") then return end
	return ReadWord(lower)
end
