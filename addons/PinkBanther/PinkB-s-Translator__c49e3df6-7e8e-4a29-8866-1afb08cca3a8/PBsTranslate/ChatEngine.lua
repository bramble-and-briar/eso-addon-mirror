-- PB's Translate -- MMO chat shorthand, telegraphic frames, and discourse layer
--
-- Online game chat rarely arrives as textbook prose. Players drop subjects, auxiliaries and
-- copulas, pack role counts into tokens ("lf1t 1h 2dd vrg hm"), glue status reports onto
-- commands ("tank down rez pls"), and mix discourse markers ("tbh idk if we can clear",
-- "mb didnt see aoe", "full now sry") straight into a clause.
--
-- This module handles two things cleanly and compositionally, without blowing the memory
-- budget or overriding any user dictionary entry:
--
--   1. ChatEngine.Translate: complete, high-confidence MMO chat frames (LFG/recruitment,
--      trade, movement/AFK/timer reports, combat/PvP callouts, telegraphic status reports).
--   2. ChatEngine.Preprocess: separates leading/trailing discourse markers, splits glued
--      chat calls, normalises colloquial tokens ("dc ed", "real quick", "idk + wh/if"),
--      so Syntax.lua and Grammar.lua receive clean clauses.
--
-- Lua 5.1 compatible: no goto, no //, byte-safe ASCII patterns only.

PBsTranslate = PBsTranslate or {}
local T = PBsTranslate

local C = { enabled = true }
T.ChatEngine = C

-- ---------------------------------------------------------------------------------------
-- Helpers & user-dictionary guard
-- ---------------------------------------------------------------------------------------

local function W(item)
	return item and item.kind == "word" and item.w or nil
end

local function HasUserWord(items, a, b)
	local u = T.userLexicon
	if not u or not next(u) then return false end
	for i = a or 1, b or #items do
		local it = items[i]
		if it and it.kind == "word" then
			if u[it.w] or (it.base and u[it.base]) then return true end
			for part in (it.w or ""):gmatch("[^ \t\r\n]+") do
				if u[part] then return true end
			end
		end
	end
	return false
end

local function Slice(items, a, b)
	local out = {}
	for i = a, b do out[#out + 1] = items[i] end
	return out
end

local function CountSpan(items, a, b, stats)
	if not stats then return end
	for i = a, b do
		local it = items[i]
		if it and it.kind == "word" then
			stats.known = (stats.known or 0) + 1
		end
	end
end

-- Look up a word preferring Cyrodiil meanings when the surrounding syntax is clearly a
-- PvP keep/faction callout, even outside Cyrodiil.
local function LookupPvP(w)
	if T.userLexicon and T.userLexicon[w] then return T.userLexicon[w] end
	return (T.cyrodiilLexicon and T.cyrodiilLexicon[w]) or (T.lexicon and T.lexicon[w])
end

local function LookupNormal(w)
	if T.userLexicon and T.userLexicon[w] then return T.userLexicon[w] end
	return T.Exact and T.Exact(w)
end

local function IsPlaceName(ja)
	if type(ja) ~= "string" then return false end
	for _, ending in ipairs({ "砦", "基地", "城", "街" }) do
		if ja:sub(-#ending) == ending then return true end
	end
	return false
end

-- ---------------------------------------------------------------------------------------
-- Shared MMO vocabulary sets
-- ---------------------------------------------------------------------------------------

local ROLE_MAP = {
	t = "タンク", tank = "タンク", tanks = "タンク", mt = "メインタンク", ot = "サブタンク",
	h = "ヒーラー", heal = "ヒーラー", heals = "ヒーラー", healer = "ヒーラー", healers = "ヒーラー",
	gh = "グループヒーラー", kh = "カイトヒーラー",
	dd = "DPS", dds = "DPS", dps = "DPS", d = "DPS",
}

local FACTIONS = {
	ad = "アルドメリ・ドミニオン",
	dc = "ダガーフォール・カバナント",
	ep = "エボンハート・パクト",
	yellows = "ドミニオン勢", yellow = "ドミニオン勢",
	blues = "カバナント勢", blue = "カバナント勢",
	reds = "パクト勢", red = "パクト勢",
	zerg = "大集団", zergs = "大集団",
	ball = "ボールグループ", ["ball group"] = "ボールグループ",
	enemy = "敵", enemies = "敵",
	["small group"] = "少人数グループ",
	bananas = "ドミニオン勢", smurfs = "カバナント勢",
	dominion = "ドミニオン", covenant = "カバナント", pact = "パクト",
}

local COMBATANT_DOWN = {
	tank = "タンク", healer = "ヒーラー", dps = "DPS", dd = "DD",
	boss = "ボス", wb = "ワールドボス", ["world boss"] = "ワールドボス",
	crown = "グループリーダー", emp = "皇帝", emperor = "皇帝",
	ally = "味方", allies = "味方", enemy = "敵", enemies = "敵",
}

local STRUCTURE_WORD = {
	fd = "正門", ["front door"] = "正門", ["front gate"] = "正門", ["main gate"] = "正門",
	bd = "裏門", ["back door"] = "裏門", ["back gate"] = "裏門",
	ifd = "内郭の扉", ["inner fd"] = "内郭の扉", ["inner front door"] = "内郭の扉",
	inner = "内門", ["inner door"] = "内門", ["inner gate"] = "内門", ["inner wall"] = "内壁", ["inner walls"] = "内壁",
	outer = "外壁", ["outer wall"] = "外壁", ["outer walls"] = "外壁", ["outer door"] = "外門",
	wall = "壁", walls = "壁", door = "門", doors = "門", gate = "門", gates = "門",
	postern = "通用門", ["postern door"] = "通用門",
	milegate = "マイルゲート", bridge = "橋", keep = "砦",
}

local SPAWN_TARGETS = {
	wb = "ワールドボス", ["world boss"] = "ワールドボス", boss = "ボス",
	dolmen = "ドルメン", geyser = "ゲイザー", dragon = "ドラゴン",
	harrowstorm = "ハロウストーム", portal = "ポータル", ["oblivion portal"] = "オブリビオンポータル",
	vent = "火山噴出孔", ["volcanic vent"] = "火山噴出孔",
	["mirrormoor incursion"] = "ミラームーアの侵略", incursion = "侵略イベント",
	chest = "宝箱", hs = "重い袋", ["heavy sack"] = "重い袋",
}

local CAMP_WORDS = { camp = true, fc = true, ["forward camp"] = true, tent = true }

local DANGER_WORDS = {
	aoe = "範囲攻撃", red = "赤い範囲", fire = "火", adds = "雑魚", add = "雑魚",
	boss = "ボス", mech = "ギミック", mechs = "ギミック", mechanics = "ギミック",
	mechanic = "ギミック", ["one shot"] = "即死攻撃", bomb = "爆撃", bomber = "ボマー",
	zerg = "大集団", flank = "側面", behind = "背後", left = "左", right = "右",
	ganker = "ガンカー", gankers = "ガンカー", siege = "攻城兵器", oil = "燃え盛る油",
}

local LOST_STATE = {
	taunt = "挑発が外れました",
	aggro = "敵の狙いが外れました",
	buff = "バフが切れました",
	buffs = "バフが切れました",
	food = "食事バフが切れました",
	pot = "ポーション効果が切れました",
	los = "射線が切れました",
}

local PUSH_VERBS = {
	pushing = "攻めています",
	sieging = "包囲攻撃しています",
	attacking = "攻撃しています",
	hitting = "攻めています",
	taking = "制圧しています",
	capping = "占領しています",
	flipping = "奪っています",
	defending = "防衛しています",
	repairing = "修理しています",
}

-- Leading/trailing discourse markers that frame a chat line without belonging inside its syntax.
local LEAD_MARKERS = {
	tbh = "正直に言うと",
	imo = "私の考えでは",
	imho = "私の考えでは",
	btw = "ところで",
	ngl = "正直",
	fr = "マジで",
	otherwise = "そうでなければ",
	mb = "ごめん",
	np = "どういたしまして",
	sry = "ごめんなさい",
	sorry = "ごめんなさい",
	thx = "ありがとう",
	thanks = "ありがとう",
	ty = "ありがとう",
	tyvm = "本当にありがとう",
	tysm = "本当にありがとう",
	nvm = "やっぱりいいです",
	back = "戻りました",
	pls = "お願いします",
	plz = "お願いします",
}

local TRAIL_MARKERS = {
	sry = "ごめんなさい",
	sorry = "ごめんなさい",
	mb = "ごめん",
	tbh = "正直に言うと",
	imo = "私の考えでは",
	btw = "ところで",
	ngl = "正直",
	asap = "至急",
	pst = "ささやいてください",
	obo = "価格相談可",
	pmo = "希望価格をささやいてください",
	wmo = "希望価格をささやいてください",
	["pm offer"] = "希望価格をささやいてください",
	["pm offers"] = "希望価格をささやいてください",
	["whisper offer"] = "希望価格をささやいてください",
	["whisper offers"] = "希望価格をささやいてください",
	["pst offer"] = "希望価格をささやいてください",
	["pst offers"] = "希望価格をささやいてください",
	ty = "ありがとう",
	thx = "ありがとう",
	thanks = "ありがとう",
	tyvm = "本当にありがとう",
	tysm = "本当にありがとう",
	lol = "(笑)",
	lmao = "(爆笑)",
	gg = "お疲れさまでした",
	wp = "ナイスプレイ",
	glhf = "頑張って楽しんで",
	tyfg = "グループありがとう",
}

-- "back" opens a message only in front of one of these: "back sry for wait". "back up",
-- "back off" and "back soon" are not "I am back".
local AFTER_BACK = { sry = true, sorry = true, ty = true, thx = true, thanks = true, mb = true }

local GREET_OR_PRAISE = {
	gg = true, ggs = true, wp = true, gj = true, ty = true, thx = true, thanks = true,
	tyvm = true, tysm = true, gl = true, hf = true, glhf = true, tyfg = true,
	hi = true, hey = true, hello = true, bye = true, cya = true, gn = true, gm = true,
	sry = true, sorry = true, np = true, nw = true, gratz = true, gz = true, congrats = true,
}

-- ---------------------------------------------------------------------------------------
-- Small pattern parsers
-- ---------------------------------------------------------------------------------------

-- Parse a compact duration: "5 mins", "2m", "30s", "1hr", "10 minutes"
local function ParseDuration(items, i)
	local it = items[i]
	if not it then return nil end
	if it.kind == "word" then
		local n, unit = it.w:match("^(%d+)([a-z]+)$")
		if n then
			if unit == "m" or unit == "min" or unit == "mins" then return n .. "分", i + 1 end
			if unit == "s" or unit == "sec" or unit == "secs" then return n .. "秒", i + 1 end
			if unit == "h" or unit == "hr" or unit == "hrs" then return n .. "時間", i + 1 end
		end
	elseif it.kind == "num" then
		local nxt = W(items[i + 1])
		if nxt == "m" or nxt == "min" or nxt == "mins" or nxt == "minute" or nxt == "minutes" then
			return it.v .. "分", i + 2
		elseif nxt == "s" or nxt == "sec" or nxt == "secs" or nxt == "second" or nxt == "seconds" then
			return it.v .. "秒", i + 2
		elseif nxt == "h" or nxt == "hr" or nxt == "hrs" or nxt == "hour" or nxt == "hours" then
			return it.v .. "時間", i + 2
		end
	end
	return nil
end

-- Parse a price token: "50k", "10k", "1.5m", "500g", or "50 k" / "500 gold"
local function ParsePrice(items, i)
	local it = items[i]
	if not it then return nil end
	if it.kind == "word" then
		local n, u = it.w:match("^(%d+%.?%d*)([kmg])$")
		if n then
			if u == "g" then return n .. "ゴールド", i + 1 end
			return n .. u, i + 1
		end
	elseif it.kind == "num" then
		local nxt = W(items[i + 1])
		if nxt == "k" or nxt == "m" then
			return it.v .. nxt, i + 2
		elseif nxt == "g" or nxt == "gold" then
			return it.v .. "ゴールド", i + 2
		end
	end
	return nil
end

-- Parse a compact count with optional "+": "10+", "20+", "5"
local function ParseApproxCount(items, i)
	local it = items[i]
	if not it then return nil end
	if it.kind == "num" then
		local nxt = items[i + 1]
		if nxt and nxt.kind == "raw" and nxt.v == "+" then
			return it.v .. "人以上", i + 2, true
		end
		return it.v .. "人", i + 1, false
	elseif it.kind == "word" then
		local n = it.w:match("^(%d+)%+$")
		if n then return n .. "人以上", i + 1, true end
	end
	return nil
end

-- Parse a PvP place phrase: "roe fd", "chal bd", "ales", "fare", "sej", "the keep", "fd", "roe south wall"
local function ParsePlace(items, a, b, preferPvP)
	if a > b then return nil end
	local i = a
	if W(items[i]) == "the" and i < b then i = i + 1 end
	local parts = {}
	local hasPvPPlace = false
	for k = i, b do
		local it = items[k]
		if it.kind == "raw" then
			parts[#parts + 1] = it.v
		elseif it.kind == "word" then
			local w = it.w
			local structJa = STRUCTURE_WORD[w]
			local e = preferPvP and LookupPvP(w) or LookupNormal(w)
			if preferPvP and e and e.pos ~= "n" and e.alts and e.alts.n then
				e = e.alts.n
			end
			if e and e.pos == "n" then
				if IsPlaceName(e.ja) then hasPvPPlace = true end
				parts[#parts + 1] = { ja = e.ja, join = e.join, isPlace = IsPlaceName(e.ja), isStruct = structJa ~= nil }
			elseif structJa then
				hasPvPPlace = true
				parts[#parts + 1] = { ja = structJa, join = "の", isStruct = true }
			elseif it.entry and T.As(it.entry, "n") then
				local ne = T.As(it.entry, "n")
				parts[#parts + 1] = { ja = ne.ja, join = ne.join, isPlace = IsPlaceName(ne.ja) }
			else
				return nil
			end
		else
			return nil
		end
	end
	if #parts == 0 then return nil end
	-- Join keep + structure naturally: "roe fd" -> ローベック砦の正門, "fd kings" -> キングクレスト砦の正門
	local out = ""
	if #parts == 2 and type(parts[1]) == "table" and type(parts[2]) == "table" then
		if parts[1].isStruct and parts[2].isPlace then
			return parts[2].ja .. "の" .. parts[1].ja, hasPvPPlace
		elseif parts[1].isPlace and parts[2].isStruct then
			return parts[1].ja .. "の" .. parts[2].ja, hasPvPPlace
		end
	end
	local prev
	for _, p in ipairs(parts) do
		if type(p) == "string" then
			out = out .. p
			prev = nil
		else
			if prev and (p.join or (prev.isPlace and p.isStruct)) then
				out = out .. (p.join or "の") .. p.ja
			else
				out = out .. p.ja
			end
			prev = p
		end
	end
	return out, hasPvPPlace
end

-- Parse a dungeon/trial/content target for LFG: "vrg hm", "vcr+0", "vdsa", "vka", "rnd normal", "dolmen"
local function ParseContent(items, a, b)
	if a > b then return nil end
	local out = {}
	local i = a
	while i <= b do
		local it = items[i]
		local w = W(it)
		if w == "rnd" and W(items[i + 1]) == "normal" then
			out[#out + 1] = "ランダムノーマルダンジョン"
			i = i + 2
		elseif w == "rnd" then
			out[#out + 1] = "ランダムノーマルダンジョン"
			i = i + 1
		elseif w == "hm" or w == "hardmode" or w == "hard mode" then
			out[#out + 1] = "ハードモード"
			i = i + 1
		elseif w == "vet" or w == "veteran" then
			out[#out + 1] = "ベテラン"
			i = i + 1
		elseif w == "normal" or w == "norm" then
			out[#out + 1] = "ノーマル"
			i = i + 1
		elseif w and w:match("^[vn][a-z]+%+[0-3]$") then
			if it.entry and it.entry.ja then
				out[#out + 1] = it.entry.ja
			else
				out[#out + 1] = w:sub(1, 1) .. w:sub(2):upper()
			end
			i = i + 1
		elseif it.kind == "word" and it.entry and (it.entry.pos == "n" or (it.entry.alts and it.entry.alts.n)) then
			local ne = T.As(it.entry, "n")
			out[#out + 1] = ne.ja
			i = i + 1
		elseif it.kind == "word" and it.orig and it.orig:match("^[vVnN][A-Za-z0-9%+]+$") then
			out[#out + 1] = it.orig
			i = i + 1
		elseif it.kind == "raw" then
			out[#out + 1] = it.v
			i = i + 1
		else
			return nil
		end
	end
	return table.concat(out, "")
end

-- Parse a role spec token in LFG/recruitment context:
-- "1t", "1h", "2dd", "2dps", "lf1t", "lf1h", "lf2dd", or "1 tank", "2 healers"
local function ParseRoleSpec(items, i)
	local w = W(items[i])
	if not w then
		-- "1 tank", "2 dps"
		if items[i] and items[i].kind == "num" then
			local rw = W(items[i + 1])
			local role = rw and ROLE_MAP[rw]
			if role then return role .. items[i].v .. "人", i + 2, false end
		end
		return nil
	end
	local lfn, lfr = w:match("^lf(%d+)([a-z]+)$")
	if lfn and ROLE_MAP[lfr] then
		return ROLE_MAP[lfr] .. lfn .. "人", i + 1, true
	end
	local n, r = w:match("^(%d+)([a-z]+)$")
	if n and ROLE_MAP[r] then
		return ROLE_MAP[r] .. n .. "人", i + 1, false
	end
	return nil
end

-- ---------------------------------------------------------------------------------------
-- Frame 1: LFG / Recruitment / Invites / Availability
-- ---------------------------------------------------------------------------------------

local ParseItemSpan

local function ReadLFG(items, questionMark)
	local n = #items
	local w1 = W(items[1])

	-- "x for vka", "+ for dolmen", "1 for vss"
	-- Do not hijack existing fixed expressions like "x for invite" / "x for inv".
	if n >= 3 and W(items[2]) == "for" then
		local mark
		if w1 == "x" then mark = "x"
		elseif items[1].kind == "raw" and items[1].v == "+" then mark = "+"
		elseif items[1].kind == "num" and items[1].v == "1" then mark = "1"
		end
		local w3 = W(items[3])
		if mark and not (n == 3 and (w3 == "invite" or w3 == "inv")) then
			local target = ParseContent(items, 3, n)
			if target then
				return target .. "の招待希望（" .. mark .. "）", false
			end
		end
	end

	-- "still lfm?" / "still lfg?"
	if n == 2 and w1 == "still" and (W(items[2]) == "lfm" or W(items[2]) == "lfg") then
		local label = W(items[2]) == "lfm" and "メンバー募集中" or "グループ募集中"
		return "まだ" .. label .. "です" .. (questionMark and "か" or ""), questionMark
	end

	-- "full now" / "full" (only with "now" so standalone "full" stays unchanged)
	if n == 2 and w1 == "full" and W(items[2]) == "now" then
		return "今は満員です", false
	end

	-- "spot open?" / "spots open?" / "any spot open?" / "any spots open?"
	if (n == 2 and (w1 == "spot" or w1 == "spots") and W(items[2]) == "open")
		or (n == 3 and w1 == "any" and (W(items[2]) == "spot" or W(items[2]) == "spots") and W(items[3]) == "open") then
		return "枠は空いています" .. (questionMark and "か" or ""), questionMark
	end

	-- "got room for 1 more?" / "room for 2 more?" / "have room for 1?"
	do
		local idx = 1
		if w1 == "you" or w1 == "u" then idx = 2 end
		if W(items[idx]) == "got" or W(items[idx]) == "have" then idx = idx + 1 end
		if W(items[idx]) == "room" and W(items[idx + 1]) == "for" and items[idx + 2] then
			local num = items[idx + 2].kind == "num" and items[idx + 2].v or nil
			local more = W(items[idx + 3]) == "more"
			if num and ((more and idx + 3 == n) or (not more and idx + 2 == n)) then
				local prefix = more and "あと" or ""
				return prefix .. num .. "人入れます" .. (questionMark and "か" or ""), questionMark
			end
		end
	end

	-- Standalone "x" / "X" / "x pls" in ESO zone/Cyrodiil chat -> "グループを探しています" (LFG / invite request)
	if (n == 1 and w1 == "x") or (n == 2 and w1 == "x" and (W(items[2]) == "pls" or W(items[2]) == "please")) then
		return "グループを探しています", false
	end

	-- "anyone up for <content>?" / "up for <content>?"
	do
		local start
		if (w1 == "anyone" or w1 == "anybody") and W(items[2]) == "up" and W(items[3]) == "for" then start = 4
		elseif w1 == "up" and W(items[2]) == "for" then start = 3 end
		if start and start <= n then
			local target = ParseContent(items, start, n)
			if not target and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local span = Slice(items, start, n)
				local hasOfOrArt = false
				for _, it2 in ipairs(span) do
					local w2 = W(it2)
					if w2 == "of" or w2 == "a" or w2 == "an" then hasOfOrArt = true; break end
				end
				if hasOfOrArt then
					local p = T.Syntax.NewParser(span)
					for _, r in ipairs(p:NP(1)) do
						if r.stop == #span + 1 then
							target = T.Syntax.G.NPText(r.node, {})
							break
						end
					end
				end
			end
			target = target or ParseItemSpan(items, start, n)
			if target then
				local lead = start == 4 and "誰か" or ""
				return lead .. target .. "に行きませんか", true
			end
		end
	end

	-- "any taxi to <place>?" / "need a port to <place>" / "need port to <place>"
	do
		local toIdx, kind
		if (w1 == "any" or w1 == "lf") and W(items[2]) == "taxi" and W(items[3]) == "to" then
			toIdx, kind = 4, "taxi"
		elseif w1 == "taxi" and W(items[2]) == "to" then
			toIdx, kind = 3, "taxi"
		elseif w1 == "need" and W(items[2]) == "a" and W(items[3]) == "port" and W(items[4]) == "to" then
			toIdx, kind = 5, "port"
		elseif w1 == "need" and W(items[2]) == "port" and W(items[3]) == "to" then
			toIdx, kind = 4, "port"
		end
		if toIdx and toIdx <= n then
			local last = n
			while last >= toIdx and W(items[last]) == "please" do last = last - 1 end
			local place = ParsePlace(items, toIdx, last, false) or ParseItemSpan(items, toIdx, last)
			if place then
				if kind == "taxi" then
					return place .. "へ移動させてくれる人はいますか", true
				end
				return place .. "へのテレポートが必要です", false
			end
		end
	end

	-- "lf1t 1h 2dd vrg hm" / "lf 1t 1h 3dd vdsr prog" / "lfm rnd normal" / "lf2m vcr+0"
	-- Must have compact role specs, "rnd normal", or a trial+difficulty token so existing
	-- tests like "lfg vma" and "LF1M healer for vSS" keep their exact snapshot output.
	if w1 then
		local firstRole, nextIdx, isLfRole = ParseRoleSpec(items, 1)
		-- Also handle spaced "lf 1t 1h 3dd ..."
		if not isLfRole and (w1 == "lf" or w1 == "lfm") and n >= 2 then
			local w2 = W(items[2])
			if w2 and w2:match("^%d+[a-z]+$") then
				local r2, nk2 = ParseRoleSpec(items, 2)
				if r2 then
					firstRole, nextIdx, isLfRole = r2, nk2, true
				end
			end
		end
		if isLfRole then
			local roles = { firstRole }
			local k = nextIdx
			while k <= n do
				if W(items[k]) == "and" or (items[k].kind == "raw" and items[k].v == "/") then
					k = k + 1
				end
				local r, nk = ParseRoleSpec(items, k)
				if r then
					roles[#roles + 1] = r
					k = nk
				else
					break
				end
			end
			if W(items[k]) == "for" then k = k + 1 end
			local content = k <= n and ParseContent(items, k, n) or nil
			if k > n or content then
				local roleText = table.concat(roles, "・") .. "募集"
				if content then return content .. "、" .. roleText, false end
				return roleText, false
			end
		end

		-- "lfm rnd normal" / "lfg rnd normal"
		if (w1 == "lfm" or w1 == "lfg") and n >= 2 and W(items[2]) == "rnd" then
			local content = ParseContent(items, 2, n)
			if content then
				local verb = w1 == "lfm" and "メンバー募集中" or "グループ募集中"
				return content .. "、" .. verb, false
			end
		end

		-- "lf2m vcr+0" / "lf1m vcr+1" (trial+difficulty or multi-word content after lfNm)
		local lfmNum = w1:match("^lf(%d+)m$")
		if lfmNum and n >= 2 then
			local hasCompact = false
			for k = 2, n do
				local wk = W(items[k])
				if wk and wk:match("^[vn][a-z]+%+[0-3]$") then hasCompact = true break end
			end
			if hasCompact then
				local content = ParseContent(items, 2, n)
				if content then
					return content .. "、あと" .. lfmNum .. "人募集", false
				end
			end
		end

		-- "need 1t 1h for vdsa" / "need 1t 1h 2dd vrg" / "need tank and heal" / "need 1 more heal"
		if w1 == "need" and n >= 2 then
			-- "need 1 more heal" / "need 2 more dps"
			if n == 4 and items[2].kind == "num" and W(items[3]) == "more" and ROLE_MAP[W(items[4]) or ""] then
				return "あと" .. items[2].v .. "人" .. ROLE_MAP[W(items[4])] .. "が必要です", false
			end
			-- Role list with "heal" (which otherwise gets misread as an imperative verb): "need tank and heal"
			if n == 4 and W(items[3]) == "and" and ROLE_MAP[W(items[2]) or ""] and ROLE_MAP[W(items[4]) or ""]
				and (W(items[2]) == "heal" or W(items[4]) == "heal" or W(items[2]) == "heals" or W(items[4]) == "heals") then
				return ROLE_MAP[W(items[2])] .. "と" .. ROLE_MAP[W(items[4])] .. "が必要です", false
			end
			local r1, nk1 = ParseRoleSpec(items, 2)
			-- Only trigger when compact shorthand like "1t"/"1h"/"2dd" is present
			local w2 = W(items[2])
			if r1 and w2 and w2:match("^%d+[a-z]+$") then
				local roles = { r1 }
				local k = nk1
				while k <= n do
					if W(items[k]) == "and" then k = k + 1 end
					local r, nk = ParseRoleSpec(items, k)
					if r then
						roles[#roles + 1] = r
						k = nk
					else
						break
					end
				end
				if W(items[k]) == "for" then k = k + 1 end
				local content = k <= n and ParseContent(items, k, n) or nil
				if k > n or content then
					local roleText = table.concat(roles, "・") .. "が必要です"
					if content then return content .. "用に" .. roleText, false end
					return roleText, false
				end
			end
		end
	end

	return nil
end

-- ---------------------------------------------------------------------------------------
-- Frame 2: Trade / Price Check / COD
-- ---------------------------------------------------------------------------------------

local function TradeCounter(name)
	if name:find("ポーション", 1, true) then return "本" end
	if name:find("ページ", 1, true) or name:find("地図", 1, true) or name:find("依頼", 1, true)
		or name:find("調査報告", 1, true) or name:find("巻物", 1, true) then
		return "枚"
	end
	return "個"
end

local function ParseQtyToken(item)
	if not item then return nil end
	if item.kind == "num" then return item.v end
	if item.kind == "word" and item.w then
		local q = item.w:match("^(%d+)x$") or item.w:match("^x(%d+)$")
		if q then return q end
	end
	return nil
end

function ParseItemSpan(items, a, b, naturalQty)
	if a > b then return nil end
	local qty
	local i = a
	local q = ParseQtyToken(items[i])
	if q and i < b then
		qty = q
		i = i + 1
	end
	local parts = {}
	for k = i, b do
		local it = items[k]
		if it.kind == "raw" then
			parts[#parts + 1] = it.v
		elseif it.kind == "word" then
			local e = it.entry
			local pcNum = it.w and it.w:match("^(%d+)pc$")
			if pcNum then
				parts[#parts + 1] = pcNum .. "部位"
			elseif e and (e.pos == "n" or e.pos == "pn" or e.pos == "a") then
				parts[#parts + 1] = e.ja
			elseif e and e.alts and e.alts.n then
				parts[#parts + 1] = e.alts.n.ja
			elseif it.orig then
				parts[#parts + 1] = it.orig
			else
				return nil
			end
		elseif it.kind == "num" then
			parts[#parts + 1] = it.v
		else
			return nil
		end
	end
	if #parts == 0 then return nil end
	local name = T.Join(parts)
	if qty then
		if naturalQty then
			return qty .. TradeCounter(name) .. "の" .. name, true
		end
		return name .. "×" .. qty, true
	end
	return name, false
end

-- "pc" is also the computer ("pc is better than ps5"), so what follows a price check has to
-- read as an item and nothing else.
local ITEM_POINTERS = { this = true, that = true, these = true, those = true, it = true }
local ITEM_DETERMINERS = { a = true, an = true, the = true, my = true }
local NOT_A_NAME = {
	is = true, are = true, am = true, was = true, were = true, be = true, ["or"] = true, ["and"] = true, but = true,
	["if"] = true, than = true, ["not"] = true, ["do"] = true, does = true, did = true, has = true, have = true,
	had = true, will = true, can = true,
}
-- Without "on" or "for" ("pc kuta") the last word must also be something traded.
local ITEM_HEADS = {
	wax = true, alloy = true, rosin = true, kuta = true, hakeijo = true, plating = true, dust = true, roe = true,
	motif = true, page = true, recipe = true, plan = true, blueprint = true, design = true, praxis = true,
	pattern = true, set = true, ring = true, necklace = true, sword = true, dagger = true, bow = true, staff = true,
	shield = true, axe = true, mace = true, armor = true, mount = true, pet = true, skin = true, outfit = true,
	style = true, glyph = true, gem = true, rune = true, potion = true, poison = true, furnishing = true,
	container = true, mats = true, ingot = true, item = true, key = true,
}

local function ReadsAsItem(items, a, b, needsProof)
	local proof, last = false, nil
	for k = a, b do
		local it = items[k]
		if it.kind == "raw" then
			if it.v:sub(1, 2) ~= "|H" then return false end
			proof = true
		elseif it.kind == "word" then
			local w, e = it.w, it.entry
			if ITEM_POINTERS[w] then
				proof = true
			elseif not ITEM_DETERMINERS[w] then
				if NOT_A_NAME[w] then return false end
				if e then
					if not (e.pos == "n" or e.pos == "a" or (e.alts and e.alts.n)) then return false end
				elseif not (it.orig and it.orig:match("^[A-Z]") and it.orig:match("[a-z]")) then
					-- a lower-case word nobody knows; a capitalised one is a name
					return false
				end
			end
			last = w
		elseif it.kind ~= "num" then
			return false
		end
	end
	if proof or not needsProof then return true end
	local head = last and last:match("[^ ]+$")
	return head ~= nil and (ITEM_HEADS[head] or (head:sub(-1) == "s" and ITEM_HEADS[head:sub(1, -2)])) == true
end

local function ReadTrade(items)
	local n = #items
	while n > 1 and W(items[n]) == "please" do n = n - 1 end
	local w1 = W(items[1])

	-- "pc on this" / "pc this" / "price check on <item>"
	if (w1 == "pc" or w1 == "price check" or w1 == "pricecheck") and n >= 2 then
		local start = (W(items[2]) == "on" or W(items[2]) == "for") and 3 or 2
		if start <= n and ReadsAsItem(items, start, n, w1 == "pc" and start == 2) then
			local target = ParseItemSpan(items, start, n)
			if target then
				return target .. "の相場を教えてください", false
			end
		end
	end

		-- "cod me 10k" / "cod 10k"
	if w1 == "cod" and n >= 2 then
		local start = (W(items[2]) == "me" or W(items[2]) == "us") and 3 or 2
		if start <= n then
			local price, nxt = ParsePrice(items, start)
			if price and nxt == n + 1 then
				return price .. "の代金引換で送ってください", false
			end
		end
	end

	-- "I will cod it [to you] [right now]" / "will cod it"
	do
		local codIdx
		if w1 == "i" and (W(items[2]) == "will" or W(items[2]) == "can") and W(items[3]) == "cod" then codIdx = 3
		elseif (w1 == "will" or w1 == "can") and W(items[2]) == "cod" then codIdx = 2 end
		if codIdx and codIdx < n then
			local nowSuffix = ""
			local last = n
			if W(items[last]) == "right now" then
				nowSuffix = "今すぐ"
				last = last - 1
			elseif last >= codIdx + 2 and W(items[last - 1]) == "right" and W(items[last]) == "now" then
				nowSuffix = "今すぐ"
				last = last - 2
			elseif W(items[last]) == "now" then
				nowSuffix = "今"
				last = last - 1
			end
			return nowSuffix .. "代金引換で送ります", false
		end
	end

	-- "best I/we can do is <X>"
	if w1 == "best" and (W(items[2]) == "i" or W(items[2]) == "we")
		and W(items[3]) == "can" and W(items[4]) == "do" and W(items[5]) == "is" and n >= 6 then
		local val = ParsePrice(items, 6) or ParseItemSpan(items, 6, n)
		if val then
			return "出せる上限は" .. val .. "です", false
		end
	end

	-- "how much for a stack of <item>" / "how much for <item>"
	if w1 == "how much" and W(items[2]) == "for" and n >= 3 then
		if (W(items[3]) == "a" or W(items[3]) == "1") and W(items[4]) == "stack" and W(items[5]) == "of" and n >= 6 then
			local target = ParseItemSpan(items, 6, n)
			if target then
				return target .. "1スタックはいくらですか", true
			end
		elseif W(items[3]) == "stack" and W(items[4]) == "of" and n >= 5 then
			local target = ParseItemSpan(items, 5, n)
			if target then
				return target .. "1スタックはいくらですか", true
			end
		end
	end

	-- "meet [me/us] at <place> [for <purpose>]"
	if w1 == "meet" and n >= 3 then
		local atIdx = (W(items[2]) == "me" or W(items[2]) == "us") and 3 or 2
		if W(items[atIdx]) == "at" and atIdx < n then
			local pStart = (W(items[atIdx + 1]) == "the" and atIdx + 1 < n) and (atIdx + 2) or (atIdx + 1)
			local forIdx
			for k = pStart + 1, n - 1 do
				if W(items[k]) == "for" then forIdx = k break end
			end
			if forIdx then
				local place = ParseItemSpan(items, pStart, forIdx - 1)
				local purp = ParseItemSpan(items, forIdx + 1, n)
				if place and purp then
					return purp .. "のために" .. place .. "で会いましょう", false
				end
			else
				local place = ParseItemSpan(items, pStart, n)
				if place then
					return place .. "で会いましょう", false
				end
			end
		end
	end

	-- "buying/selling <item> <num:num>" / "wtb/wts <item> at <num:num>" (e.g. "buying crown crates 1500:1", "WTB 5000 crowns at 1800:1")
	if (w1 == "buying" or w1 == "selling" or w1 == "wtb" or w1 == "wts") and n >= 3
		and items[n].kind == "num" and items[n].v:find(":", 1, true) then
		local itemEnd = W(items[n - 1]) == "at" and (n - 2) or (n - 1)
		if itemEnd >= 2 then
			local itemText = ParseItemSpan(items, 2, itemEnd, true)
			if itemText then
				local verb = (w1 == "buying" and "買っています") or (w1 == "selling" and "売っています")
					or (w1 == "wtb" and "買います") or "売ります"
				return itemText .. "をレート" .. items[n].v .. "で" .. verb, false
			end
		end
	end

	-- "wts <qty> <item> [<price> [ea|per stack|for all]] [cod]" / "wtb <qty> <item> [<price>] [cod]"
	if (w1 == "wts" or w1 == "wtb") and n >= 2 then
		local last = n
		-- Let StripDiscourse peel trailing trade markers (pst / pmo / wmo / obo) first.
		local tailW = W(items[last])
		if tailW and (tailW == "pst" or tailW == "pmo" or tailW == "wmo" or tailW == "obo"
			or tailW == "pm offer" or tailW == "pm offers" or tailW == "whisper offer" or tailW == "whisper offers"
			or tailW == "pst offer" or tailW == "pst offers") then
			return nil
		end
		local cod = false
		if W(items[last]) == "cod" then
			cod = true
			last = last - 1
		end
		local function PeelPrice(idx)
			local mode
			local k = idx
			if k >= 3 and (W(items[k]) == "ea" or W(items[k]) == "each") then
				mode = "each"
				k = k - 1
			elseif k >= 4 and W(items[k - 1]) == "for" and W(items[k]) == "all" then
				mode = "all"
				k = k - 2
			elseif k >= 4 and (W(items[k - 1]) == "per" or W(items[k - 1]) == "a") and W(items[k]) == "stack" then
				mode = "stack"
				k = k - 2
			end
			if k >= 3 then
				local p, nxt = ParsePrice(items, k)
				if p and nxt == k + 1 then
					return p, mode, k - 1
				elseif k >= 4 then
					local p2, nxt2 = ParsePrice(items, k - 1)
					if p2 and nxt2 == k + 1 then
						return p2, mode, k - 2
					end
				end
			end
			return nil, nil, idx
		end
		local function FormatPrice(p, mode)
			if mode == "each" then return "1個" .. p
			elseif mode == "all" then return "合計" .. p
			elseif mode == "stack" then return "1スタック" .. p
			end
			return p
		end
		local price, priceMode, nextLast = PeelPrice(last)
		local priceAlt, priceAltMode
		if price then
			last = nextLast
			-- Support dual pricing: "30k ea or 5.5m for all"
			if last >= 4 and W(items[last]) == "or" then
				local p1, m1, nl1 = PeelPrice(last - 1)
				if p1 then
					priceAlt, priceAltMode = price, priceMode
					price, priceMode = p1, m1
					last = nl1
				end
			end
		end
		local hasQty = ParseQtyToken(items[2]) ~= nil and last >= 3
		-- Fire when quantity, price, or cod is present; plain "wts gold jewelry" stays untouched.
		if (hasQty or price or cod) and last >= 2 then
			local itemText = ParseItemSpan(items, 2, last, true)
			if itemText then
				local verb
				if hasQty and not price and not cod then
					verb = w1 == "wts" and "売ります" or "買います"
				elseif hasQty and priceMode then
					verb = w1 == "wts" and "売ります" or "買います"
				else
					verb = w1 == "wts" and "売りたいです" or "買いたいです"
				end
				local cond = ""
				if price then
					local pText = FormatPrice(price, priceMode)
					if priceAlt then
						pText = pText .. "または" .. FormatPrice(priceAlt, priceAltMode)
					end
					cond = cod and (pText .. "の代金引換で") or (pText .. "で")
				elseif cod then
					cond = "代金引換で"
				end
				return itemText .. "を" .. cond .. verb, false
			end
		end
	end

	return nil
end

-- ---------------------------------------------------------------------------------------
-- Frame 3: Movement / AFK / BRB / Countdown / Regroup
-- ---------------------------------------------------------------------------------------

local function ReadStatusTime(items)
	local n = #items
	local w1 = W(items[1])

	-- "brb 5 mins" / "brb 2m"
	if w1 == "brb" and n >= 2 then
		local dur, nxt = ParseDuration(items, 2)
		if dur and nxt == n + 1 then
			return dur .. "ほどすぐ戻ります", false
		end
	end

	-- "be [right] there [after <NP> | in <dur> | soon]" -> dropped-subject "I'll be there ..." (not imperative "あってください")
	if w1 == "be" and ((W(items[2]) == "there") or (W(items[2]) == "right" and W(items[3]) == "there")) then
		local isRight = W(items[2]) == "right"
		local afterIdx = isRight and 4 or 3
		if afterIdx > n then
			return isRight and "すぐそこに行きます" or "そこに行きます", false
		elseif afterIdx == n and W(items[afterIdx]) == "soon" then
			return "すぐそこに行きます", false
		elseif W(items[afterIdx]) == "in" and afterIdx + 1 <= n then
			local dur, nxt = ParseDuration(items, afterIdx + 1)
			if dur and nxt == n + 1 then
				return dur .. "後にそこに行きます", false
			end
		elseif W(items[afterIdx]) == "after" and afterIdx + 1 <= n then
			local npItems = Slice(items, afterIdx + 1, n)
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then
							return txt .. "の後で" .. (isRight and "すぐ" or "") .. "そこに行きます", false
						end
					end
				end
			end
		end
	end

	-- "be [right] back in 3 mins" / "back in 5 mins" (supports word numbers like "five minutes" too)
	if ((w1 == "be" and W(items[2]) == "back" and W(items[3]) == "in" and n >= 4)
		or (w1 == "be" and W(items[2]) == "right" and W(items[3]) == "back" and W(items[4]) == "in" and n >= 5)
		or ((w1 == "be right back" or w1 == "be back" or w1 == "back") and W(items[2]) == "in" and n >= 3)) then
		local isRight = (w1 == "be right back") or (w1 == "be" and W(items[2]) == "right")
		local start = (w1 == "be" and W(items[2]) == "right") and 5 or (w1 == "be" and 4 or 3)
		local dur, nxt = ParseDuration(items, start)
		if not dur and start + 1 == n then
			local numMap = T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD
			local nv = numMap and numMap[W(items[start]) or ""]
			local uJa = ({ sec = "秒", secs = "秒", second = "秒", seconds = "秒",
				min = "分", mins = "分", minute = "分", minutes = "分",
				hr = "時間", hrs = "時間", hour = "時間", hours = "時間" })[W(items[start + 1]) or ""]
			if nv and uJa then dur, nxt = tostring(nv) .. uJa, n + 1 end
		end
		if dur and nxt == n + 1 then
			return dur .. "後に" .. (isRight and "すぐ" or "") .. "戻ります", false
		end
	end

	-- "10 seconds left" / "5 mins left" / "2m left" / "one second left [on the timer]"
	do
		local dur, nxt = ParseDuration(items, 1)
		if not dur and n >= 3 then
			local numMap = T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD
			local nv = (w1 == "a" or w1 == "an") and 1 or (numMap and numMap[w1 or ""])
			local unitJa = ({
				sec = "秒", secs = "秒", second = "秒", seconds = "秒",
				min = "分", mins = "分", minute = "分", minutes = "分",
				hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日",
			})[W(items[2]) or ""]
			if nv and unitJa then
				dur = tostring(nv) .. unitJa
				nxt = 3
			end
		end
		if dur and nxt <= n and W(items[nxt]) == "left" then
			if nxt == n then
				return "残り" .. dur, false
			elseif nxt + 2 <= n and (W(items[nxt + 1]) == "on" or W(items[nxt + 1]) == "in") then
				local npItems = Slice(items, nxt + 2, n)
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
					local p = T.Syntax.NewParser(npItems)
					for _, r in ipairs(p:NP(1)) do
						if r.stop == #npItems + 1 then
							local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
							if okN and txt and txt ~= "" then
								return txt .. "は残り" .. dur, false
							end
						end
					end
				end
			end
		end
	end

	-- "countdown [in] 3 2 1 [pull/go]" / "3 2 1 pull" -> "カウントダウン 3、2、1、プル"
	do
		local k = 1
		local hasCountdown = false
		if w1 == "countdown" then
			hasCountdown = true
			k = (W(items[2]) == "in") and 3 or 2
		end
		if k + 2 <= n and items[k].kind == "num" and items[k].v == "3"
			and items[k + 1].kind == "num" and items[k + 1].v == "2"
			and items[k + 2].kind == "num" and items[k + 2].v == "1" then
			local tail = ""
			if k + 3 == n then
				local tw = W(items[n])
				if tw == "pull" then tail = "、プル"
				elseif tw == "go" then tail = "、ゴー"
				elseif tw == "burn" then tail = "、バーン"
				elseif tw == "push" then tail = "、プッシュ" end
			elseif k + 3 > n then
				tail = ""
			else
				tail = nil
			end
			if tail ~= nil then
				return (hasCountdown and "カウントダウン " or "") .. "3、2、1" .. tail, false
			end
		end
	end

	-- "horn up in 5 seconds" / "ult up in 10s" / "colo up in 3 secs" / "barrier up in 5s"
	do
		local SKILL_UP_SINGLE = {
			["horn up"] = "角笛", ["ult up"] = "アルティメット", ["ults up"] = "アルティメット",
			["colo up"] = "コロッサス", ["barrier up"] = "障壁", ["negate up"] = "ネゲート",
		}
		local SKILL_UP_SPLIT = {
			horn = "角笛", warhorn = "角笛", ult = "アルティメット", ults = "アルティメット",
			colo = "コロッサス", colossus = "コロッサス", barrier = "障壁", negate = "ネゲート",
		}
		local skillJa, durStart
		if n >= 3 and SKILL_UP_SINGLE[w1 or ""] and W(items[2]) == "in" then
			skillJa, durStart = SKILL_UP_SINGLE[w1], 3
		elseif n >= 4 and SKILL_UP_SPLIT[w1 or ""] and W(items[2]) == "up" and W(items[3]) == "in" then
			skillJa, durStart = SKILL_UP_SPLIT[w1], 4
		end
		if skillJa then
			local dur, nxt = ParseDuration(items, durStart)
			if dur and nxt == n + 1 then
				return skillJa .. "はあと" .. dur .. "で使用可能", false
			end
		end
	end

	-- "brb in 5" (bare number = minutes)
	if w1 == "brb" and n == 3 and W(items[2]) == "in" and items[3].kind == "num" then
		return items[3].v .. "分後にすぐ戻ります", false
	end

	-- "wait 1m" / "wait 5 mins"
	if w1 == "wait" and n >= 2 then
		local dur, nxt = ParseDuration(items, 2)
		if dur and nxt == n + 1 then
			return dur .. "待ってください", false
		end
	end

	-- "afk phone" / "afk door" / "afk bio" / "afk food"
	if w1 == "afk" and n == 2 then
		local AFK_REASONS = {
			phone = "電話のため", door = "来客のため", bio = "トイレのため",
			food = "食事のため", dinner = "夕食のため", lunch = "昼食のため",
			dog = "犬の世話のため", cat = "猫の世話のため", kids = "子どもの用事のため",
		}
		local reason = AFK_REASONS[W(items[2]) or ""]
		if reason then
			return reason .. "離席します", false
		end
	end

	-- "afk 2m" / "afk 5 mins"
	if w1 == "afk" and n >= 2 then
		local dur, nxt = ParseDuration(items, 2)
		if dur and nxt == n + 1 then
			return dur .. "ほど離席します", false
		end
	end

	-- "gtg soon" / "g2g soon"
	if (w1 == "gtg" or w1 == "g2g") and n == 2 and W(items[2]) == "soon" then
		return "もうすぐ行かないと", false
	end

	-- "omw to roe" / "otw to chal" / "on my way to keep"
	do
		local toIdx
		if (w1 == "omw" or w1 == "otw" or w1 == "on my way" or w1 == "on the way") and W(items[2]) == "to" then
			toIdx = 3
		elseif w1 == "on" and W(items[2]) == "my" and W(items[3]) == "way" and W(items[4]) == "to" then
			toIdx = 5
		end
		if toIdx and toIdx <= n then
			local place = ParsePlace(items, toIdx, n, true)
			if place then
				local ending = T.cyrodiilPriority and "に向かっている途中" or "に向かっています"
				return place .. ending, false
			end
		end
	end

	-- "pulling in 3" / "pulling in 5 secs" / "pull in 3"
	if (w1 == "pulling" or w1 == "pull") and W(items[2]) == "in" and n >= 3 then
		if items[3].kind == "num" and n == 3 then
			return "あと" .. items[3].v .. "秒で釣ります", false
		end
		local dur, nxt = ParseDuration(items, 3)
		if dur and nxt == n + 1 then
			return "あと" .. dur .. "で釣ります", false
		end
	end

	-- "all to roe [now]" / "everyone to roe [now]"
	if (w1 == "all" or w1 == "everyone") and W(items[2]) == "to" and n >= 3 then
		local last = n
		local timeLead = ""
		if W(items[last]) == "now" or W(items[last]) == "right now" then
			timeLead = "今すぐ"
			last = last - 1
		end
		local place = ParsePlace(items, 3, last, true)
		if place then
			return timeLead .. "全員" .. place .. "へ", false
		end
	end

	return nil
end

-- ---------------------------------------------------------------------------------------
-- Frame 4: Combat / PvP / Status Callouts
-- ---------------------------------------------------------------------------------------

local function ReadCallout(items, questionMark)
	local n = #items
	local w1 = W(items[1])

	-- "u there?" / "you there?"
	if n == 2 and (w1 == "you" or w1 == "u") and W(items[2]) == "there" and questionMark then
		return "いますか", true
	end

	-- "ready when you are" / "ready when u r"
	if n == 4 and (w1 == "ready" or w1 == "rdy") and W(items[2]) == "when"
		and W(items[3]) == "you" and W(items[4]) == "are" then
		return "あなたが準備できたらこちらも準備OKです", false
	end

	-- "watch aoe" / "watch red" / "watch the fire"
	if w1 == "watch" and n >= 2 then
		local k = W(items[2]) == "the" and 3 or 2
		if k == n then
			local danger = DANGER_WORDS[W(items[k]) or ""]
			if danger then
				return danger .. "に気をつけてください", false
			end
		end
	end

	-- "lost taunt" / "lost aggro" / "lost food"
	if w1 == "lost" and n == 2 then
		local msg = LOST_STATE[W(items[2]) or ""]
		if msg then return msg, false end
	end

	-- "too far for heals" / "too far for healing"
	if w1 == "too" and W(items[2]) == "far" and W(items[3]) == "for" and n == 4 then
		local w4 = W(items[4])
		if w4 == "heals" or w4 == "heal" or w4 == "healing" then
			return "回復するには遠すぎます", false
		end
	end

	-- "los me"
	if w1 == "los" and n == 2 and W(items[2]) == "me" then
		return "私との射線が切れています", false
	end

	-- "stuck in load screen" / "stuck in loading screen" / "stuck in <place>"
	if w1 == "stuck" and W(items[2]) == "in" and n >= 3 then
		local k = W(items[3]) == "the" and 4 or 3
		local target = ParseItemSpan(items, k, n)
		if target then
			return target .. "で固まっています", false
		end
	end

	-- "healer down" / "tank down" / "boss down" (without copula)
	if n == 2 and W(items[2]) == "down" and COMBATANT_DOWN[w1 or ""] then
		-- Preserve existing Cyrodiil fixed entry for "crown down" -> グループリーダーが死にました
		if not (w1 == "crown" and T.cyrodiilPriority) then
			return COMBATANT_DOWN[w1] .. "が倒れました", false
		end
	end

	-- "walls down at roe" / "fd down at chal" / "inner down at roe"
	if n >= 4 and W(items[2]) == "down" and (W(items[3]) == "at" or W(items[3]) == "on") and STRUCTURE_WORD[w1 or ""] then
		local place = ParsePlace(items, 4, n, true)
		if place then
			return place .. "の" .. STRUCTURE_WORD[w1] .. "が破られました", false
		end
	end

	-- English tag questions: "didn't you?", "doesn't it?", "aren't we?", "is it?", "right?"
	if questionMark and (n == 2 or n == 3) then
		local TAG_AUX = {
			is = true, are = true, am = true, was = true, were = true,
			["do"] = true, does = true, did = true,
			have = true, has = true, had = true,
			can = true, could = true, will = true, would = true, should = true, must = true,
		}
		local TAG_PRON = { i = true, you = true, we = true, they = true, he = true, she = true, it = true, there = true }
		if n == 3 and TAG_AUX[w1 or ""] and W(items[2]) == "not" and TAG_PRON[W(items[3]) or ""] then
			return "ですよね", true
		elseif n == 2 and TAG_AUX[w1 or ""] and TAG_PRON[W(items[2]) or ""] then
			return "ですよね", true
		end
	end

	-- "wb up?" / "boss up?" / "dolmen up?" / "dragon up in Northern Elsweyr" / "mirrormoor incursion up in West Weald"
	if n == 2 and W(items[2]) == "up" and SPAWN_TARGETS[w1 or ""] then
		return SPAWN_TARGETS[w1] .. "は湧いています" .. (questionMark and "か" or ""), questionMark
	elseif n >= 4 and W(items[2]) == "up" and SPAWN_TARGETS[w1 or ""]
		and (W(items[3]) == "in" or W(items[3]) == "at" or W(items[3]) == "near") then
		local place = ParsePlace(items, 4, n, false) or ParseItemSpan(items, 4, n)
		if place then
			return place .. "で" .. SPAWN_TARGETS[w1] .. "が湧いています" .. (questionMark and "か" or ""), questionMark
		end
	end

	-- "camp up at chal" / "camp up south of bleakers" / "camp down at roe" / "fc up at ales"
	if n >= 4 and CAMP_WORDS[w1 or ""] and (W(items[2]) == "up" or W(items[2]) == "down") then
		local w3 = W(items[3])
		local DIR_JP = { north = "北", south = "南", east = "東", west = "西" }
		if w3 == "at" or w3 == "in" or w3 == "near" or w3 == "on" then
			local place = ParsePlace(items, 4, n, true)
			if place then
				return place .. "に前線キャンプが建っています", false
			end
		elseif DIR_JP[w3 or ""] and W(items[4]) == "of" and n >= 5 then
			local place = ParsePlace(items, 5, n, true)
			if place then
				return place .. "の" .. DIR_JP[w3] .. "に前線キャンプが建っています", false
			end
		end
	end

	-- "oil the front door" / "oil breach" / "oil ram"
	if w1 == "oil" and n >= 2 then
		local start = (W(items[2]) == "the" or W(items[2]) == "their") and 3 or 2
		if start <= n then
			local target = ParsePlace(items, start, n, true) or ParseItemSpan(items, start, n)
			if target then
				return target .. "に燃え盛る油を落としてください", false
			end
		end
	end

	-- "need camp at roe" / "need fc at chal"
	if n >= 4 and w1 == "need" and CAMP_WORDS[W(items[2]) or ""]
		and (W(items[3]) == "at" or W(items[3]) == "in" or W(items[3]) == "near" or W(items[3]) == "on") then
		local place = ParsePlace(items, 4, n, true)
		if place then
			return place .. "で前線キャンプが必要です", false
		end
	end

	-- "fd at 50%" / "inner at 30%" / "roe fd at 40%" / "boss at 20%"
	do
		local atIdx
		for k = 2, n - 1 do
			if W(items[k]) == "at" then atIdx = k break end
		end
		if atIdx and items[atIdx + 1] and items[atIdx + 1].kind == "num" then
			local pct = items[atIdx + 2]
			if pct and pct.kind == "raw" and pct.v == "%" and atIdx + 2 == n then
				local subj = ParsePlace(items, 1, atIdx - 1, true)
				if not subj and atIdx == 2 and COMBATANT_DOWN[w1 or ""] then
					subj = COMBATANT_DOWN[w1]
				end
				if subj then
					return subj .. "は" .. items[atIdx + 1].v .. "%です", false
				end
			end
		end
	end

	-- "inc 10+ ad roe fd" / "inc 20+ blues chal bd" / "20+ blues inc chal bd"
	if (w1 == "inc" or w1 == "incoming") and n >= 3 then
		local cnt, idx, approx = ParseApproxCount(items, 2)
		if cnt and approx then
			local faction = FACTIONS[W(items[idx]) or ""]
			if faction then idx = idx + 1 end
			if W(items[idx]) == "at" or W(items[idx]) == "on" then idx = idx + 1 end
			local place = idx <= n and ParsePlace(items, idx, n, true) or nil
			if place then
				local who = faction and (faction .. cnt) or cnt
				return place .. "に" .. who .. "インカミング", false
			elseif not faction and idx > n then
				return cnt .. "インカミング", false
			end
		end
	end

	do
		local cnt, idx, approx = ParseApproxCount(items, 1)
		if cnt and approx and idx <= n then
			local faction = FACTIONS[W(items[idx]) or ""]
			if faction and (W(items[idx + 1]) == "inc" or W(items[idx + 1]) == "incoming") then
				local pStart = idx + 2
				if W(items[pStart]) == "at" or W(items[pStart]) == "on" then pStart = pStart + 1 end
				local place = pStart <= n and ParsePlace(items, pStart, n, true) or nil
				if place then
					return place .. "に" .. faction .. cnt .. "インカミング", false
				end
			end
		end
	end

	-- "outer open" / "inner open" / "fd open" / "bd open" (works even outside Cyrodiil)
	if n == 2 and W(items[2]) == "open" and STRUCTURE_WORD[w1 or ""]
		and (w1 == "outer" or w1 == "inner" or w1 == "fd" or w1 == "bd" or w1 == "ifd" or w1 == "postern") then
		return STRUCTURE_WORD[w1] .. "は破られています", false
	end

	-- "dc on chal fd" / "ad at roe" / "ep on ales bd" (named factions only so "ball group at bd" / "bananas at blk" stay intact)
	local NAMED_FACTIONS = {
		ad = "アルドメリ・ドミニオン", dc = "ダガーフォール・カバナント", ep = "エボンハート・パクト",
		dominion = "ドミニオン", covenant = "カバナント", pact = "パクト",
		yellows = "ドミニオン勢", blues = "カバナント勢", reds = "パクト勢",
	}
	if NAMED_FACTIONS[w1 or ""] and (W(items[2]) == "on" or W(items[2]) == "at" or W(items[2]) == "in") and n >= 3 then
		local place, isPvP = ParsePlace(items, 3, n, true)
		if place and (isPvP or T.cyrodiilPriority) then
			return NAMED_FACTIONS[w1] .. "が" .. place .. "にいます", false
		end
	end

	-- "ep pushing ales" / "ad sieging chal fd"
	if FACTIONS[w1 or ""] and PUSH_VERBS[W(items[2]) or ""] and n >= 3 then
		local place = ParsePlace(items, 3, n, true)
		if place then
			return FACTIONS[w1] .. "が" .. place .. "を" .. PUSH_VERBS[W(items[2])], false
		end
	end

	-- "zerg heading to sej" / "scroll heading to fare" / "ep heading to roe"
	do
		local headIdx
		for k = 2, n - 2 do
			if W(items[k]) == "heading" and (W(items[k + 1]) == "to" or W(items[k + 1]) == "for") then
				headIdx = k
				break
			end
		end
		if headIdx then
			local place = ParsePlace(items, headIdx + 2, n, true)
			if place then
				local subj
				if headIdx == 2 and FACTIONS[w1 or ""] then
					subj = FACTIONS[w1]
				elseif headIdx == 2 and (w1 == "scroll" or w1 == "elder scroll") then
					subj = T.cyrodiilPriority and "星霜の書" or "エルダースクロール"
				else
					subj = ParsePlace(items, 1, headIdx - 1, true)
				end
				if subj then
					return subj .. "が" .. place .. "に向かっています", false
				end
			end
		end
	end

	-- "lagging so bad [right now / now]"
	if w1 == "lagging" and W(items[2]) == "so" and W(items[3]) == "bad" then
		if n == 3 then
			return "すごくラグいです", false
		elseif n == 4 and (W(items[4]) == "now" or W(items[4]) == "right now") then
			return "今すごくラグいです", false
		elseif n == 5 and W(items[4]) == "right" and W(items[5]) == "now" then
			return "今すごくラグいです", false
		end
	end

	-- "dc ed" (space-typed "dced")
	if n == 2 and w1 == "dc" and W(items[2]) == "ed" then
		return "切断されました", false
	end

	-- "need rez [asap] [pls]"
	if w1 == "need" and (W(items[2]) == "rez" or W(items[2]) == "res") then
		local last = n
		local urgent = false
		while last > 2 do
			local wl = W(items[last])
			if wl == "please" then last = last - 1
			elseif wl == "asap" then urgent = true; last = last - 1
			else break end
		end
		if last == 2 then return (urgent and "至急" or "") .. "蘇生が必要です", false end
	end

	-- "still no <NP>" ("still no drop", "still no tank")
	if w1 == "still" and W(items[2]) == "no" and n >= 3 then
		local target = ParseItemSpan(items, 3, n)
		if target then return "まだ" .. target .. "がありません", false end
	end

	-- "I would rather <V> <NP1> than <NP2>"
	if w1 == "i" and W(items[2]) == "would" and W(items[3]) == "rather" and n >= 6 then
		local thanIdx
		for k = 5, n - 1 do
			if W(items[k]) == "than" then thanIdx = k break end
		end
		if thanIdx then
			local vItem = items[4]
			local ve = vItem and vItem.entry and T.As(vItem.entry, "v")
			local aText = ParseItemSpan(items, 5, thanIdx - 1)
			local bText = ParseItemSpan(items, thanIdx + 1, n)
			if ve and aText and bText then
				local verbJa = (vItem.base == "play" or vItem.w == "play") and { ja = "する", class = "s", particle = "を" } or ve
				return bText .. "より" .. aText .. (verbJa.particle or "を") .. T.Predicate(verbJa, { mode = "want" }), false
			end
		end
	end

	-- "first time in this <place>" / "first time in <place>"
	if w1 == "first" and W(items[2]) == "time" and W(items[3]) == "in" and n >= 4 then
		local start = 4
		local prefix = ""
		if W(items[start]) == "this" then prefix = "この"; start = start + 1
		elseif W(items[start]) == "the" then start = start + 1 end
		local place = ParseItemSpan(items, start, n)
		if place then return prefix .. place .. "は初めてです", false end
	end

	-- "we are getting closer" / "getting closer"
	if (n == 2 and w1 == "getting" and W(items[2]) == "closer")
		or (n == 4 and w1 == "we" and W(items[2]) == "are" and W(items[3]) == "getting" and W(items[4]) == "closer") then
		return "近づいています", false
	end

	-- "feel free to <verb...>"
	if w1 == "feel" and W(items[2]) == "free" and W(items[3]) == "to" and n >= 4 then
		local vItem = items[4]
		local ve = vItem and vItem.entry and T.As(vItem.entry, "v")
		if ve and n == 4 then
			return "気軽に" .. T.Predicate(ve, { mode = "imperative" }), false
		end
	end

	-- "what a/an <adj> <noun>!" exclamative (only without "?")
	if not questionMark and w1 == "what" and (W(items[2]) == "a" or W(items[2]) == "an") and n >= 3 then
		local body
		local endIdx = n
		local tailPast = false
		if n >= 5 and (W(items[n - 1]) == "that" or W(items[n - 1]) == "it" or W(items[n - 1]) == "this")
			and (W(items[n]) == "is" or W(items[n]) == "was") then
			tailPast = W(items[n]) == "was"
			endIdx = n - 2
		end
		local rem = Slice(items, 3, endIdx)
		if endIdx >= 3 and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
			local p = T.Syntax.NewParser(rem)
			local bestNP
			for _, a in ipairs(p:NP(1)) do
				if a.stop == #rem + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
			end
			if bestNP then
				local okN, txt = pcall(T.Syntax.G.NPText, bestNP.node, "object", {})
				if okN and txt and txt ~= "" then body = txt end
			end
		end
		body = body or ParseItemSpan(items, 3, endIdx)
		if body then return "なんて" .. body .. (tailPast and "だったんでしょう" or "でしょう"), false end
	end

	-- Standalone "I mean" / "If anything" discourse markers ("I mean, ...", "If anything, ...")
	if not questionMark and n == 2 and w1 == "i" and W(items[2]) == "mean" then
		return "つまり", false
	end
	if not questionMark and n == 2 and w1 == "if" and W(items[2]) == "anything" then
		return "むしろ", false
	end

	-- "good call [on <NP>]"
	if w1 == "good" and W(items[2]) == "call" then
		if n == 2 then return "いい判断です", false end
		if W(items[3]) == "on" and n >= 4 then
			local rem = Slice(items, 4, n)
			local npJa
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(rem)
				local bestNP
				for _, a in ipairs(p:NP(1)) do
					if a.stop == #rem + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
				end
				if bestNP then
					local okN, txt = pcall(T.Syntax.G.NPText, bestNP.node, "object", {})
					if okN and txt and txt ~= "" then npJa = txt end
				end
			end
			if npJa then return npJa .. "の判断がいいです", false end
		end
	end

	-- "hats off to <NP> [for <V-ing>]"
	if w1 == "hats" and W(items[2]) == "off" and W(items[3]) == "to" and n >= 4 then
		local forIdx
		for k = 5, n - 1 do
			if W(items[k]) == "for" then forIdx = k break end
		end
		local npEnd = forIdx and (forIdx - 1) or n
		local npItems = Slice(items, 4, npEnd)
		local npJa
		if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
			local p = T.Syntax.NewParser(npItems)
			local bestNP
			for _, a in ipairs(p:NP(1)) do
				if a.stop == #npItems + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
			end
			if bestNP then
				local okN, txt = pcall(T.Syntax.G.NPText, bestNP.node, "object", {})
				if okN and txt and txt ~= "" then npJa = txt end
			end
		end
		if npJa then
			if forIdx then
				local gItems = Slice(items, forIdx + 1, n)
				local gp = T.Syntax.NewParser(gItems)
				for _, g in ipairs(gp:Gerund(1)) do
					if g.stop == #gItems + 1 then
						local okG, gTxt = pcall(T.Syntax.G.GerText, g.node, { style = "te", subordinate = true, noSubject = true })
						if okG and gTxt and gTxt ~= "" then
							return gTxt .. "くれた" .. npJa .. "に脱帽です", false
						end
					end
				end
			end
			return npJa .. "に脱帽です", false
		end
	end

	-- "I am [totally/so/definitely/really] down for <X>" / "down for <X>"
	do
		local start
		if w1 == "i" and W(items[2]) == "am" and W(items[3]) == "down" and W(items[4]) == "for" then start = 5
		elseif w1 == "i" and W(items[2]) == "am"
			and ({ totally = true, so = true, definitely = true, really = true, super = true })[W(items[3]) or ""]
			and W(items[4]) == "down" and W(items[5]) == "for" then start = 6
		elseif w1 == "down" and W(items[2]) == "for" then start = 3 end
		if start and start <= n then
			local wT = W(items[start])
			if start == n and (wT == "whatever" or wT == "anything") then
				return "何でもいいですよ", false
			end
			if start < n and (wT == "some" or wT == "a" or wT == "an") then start = start + 1 end
			local target = ParseContent(items, start, n) or ParseItemSpan(items, start, n)
			if target then return target .. "に乗り気です", false end
		end
	end

	-- "I will be on [again] [tonight/tomorrow] around <num>"
	if w1 == "i" and W(items[2]) == "will" and W(items[3]) == "be" and W(items[4]) == "on" then
		local k = 5
		local again = ""
		if W(items[k]) == "again" then again = "また"; k = k + 1 end
		local when = ""
		if W(items[k]) == "tonight" then when = "今夜"; k = k + 1
		elseif W(items[k]) == "tomorrow" then when = "明日"; k = k + 1
		elseif W(items[k]) == "later" then when = "後で"; k = k + 1 end
		if W(items[k]) == "around" and items[k + 1] and items[k + 1].kind == "num" and k + 1 == n then
			return when .. items[k + 1].v .. "時ごろ" .. again .. "ログインします", false
		end
	end

	return nil
end

local FRAMES = { ReadLFG, ReadTrade, ReadStatusTime, ReadCallout }

-- Try complete MMO chat frames on a clean (marker-stripped) segment.
function C.MatchFrame(items, stats, questionMark)
	if not C.enabled or #items == 0 or HasUserWord(items) then return nil end
	for _, reader in ipairs(FRAMES) do
		local text, isQ = reader(items, questionMark)
		if text then
			CountSpan(items, 1, #items, stats)
			return text, isQ
		end
	end
	return nil
end

-- ---------------------------------------------------------------------------------------
-- Discourse marker stripping, run-on splitting, and colloquial normalisation
-- ---------------------------------------------------------------------------------------

local EMBEDDED_OPENERS = {
	what = true, where = true, when = true, who = true, how = true, why = true,
	["if"] = true, whether = true, which = true,
}

-- Particles that commonly form separable phrasal verbs ("pick it up", "figure it out",
-- "turn it off", "set it up", "look it up", "give it back", "put it away").
local PHRASAL_PARTICLES = {
	up = true, out = true, off = true, on = true, down = true, ["in"] = true, away = true, back = true, around = true,
}
local SHORT_OBJ_PRONS = {
	it = true, this = true, that = true, them = true, me = true, you = true, him = true, her = true, us = true,
	["each other"] = true, ["one another"] = true, things = true,
}
local SHORT_OBJ_DETS = {
	the = true, a = true, an = true, my = true, your = true, our = true, their = true, his = true, her = true, this = true, that = true,
}

-- Recombine separable phrasal verbs: "pick it up" -> "[pick up] it", "figured this out" -> "[figure out (past)] this".
-- Only triggers when the particle is NOT clearly starting a prepositional phrase (e.g. "put it on the table").
local function RecombineSeparablePhrasal(items)
	if #items < 3 or HasUserWord(items) then return items, false end
	local out = {}
	local changed = false
	local i, n = 1, #items
	while i <= n do
		local it = items[i]
		local matched = false
		if it.kind == "word" and it.entry and (it.entry.pos == "v" or (it.entry.alts and it.entry.alts.v))
			and not it.phrase then
			local base = it.base or it.w
			-- Look for a 1-token pronoun or 2-token det+noun between verb and particle.
			for span = 1, 2 do
				local pIdx = i + span + 1
				local pItem = items[pIdx]
				local pw = W(pItem)
				if pw and PHRASAL_PARTICLES[pw] then
					local objOk = false
					if span == 1 then
						objOk = SHORT_OBJ_PRONS[W(items[i + 1]) or ""] == true
					elseif span == 2 then
						local d = W(items[i + 1])
						local noun = items[i + 2]
						objOk = SHORT_OBJ_DETS[d or ""] == true and noun and noun.kind == "word"
							and noun.entry and T.As(noun.entry, "n") ~= nil
					end
					-- Guard: if a noun/det/pron follows the particle ("put it on the wall", "back door"),
					-- it is a preposition or compound noun, not a stranded phrasal particle.
					local afterP = items[pIdx + 1]
					local afterIsNP = afterP and (afterP.kind == "num" or afterP.kind == "raw"
						or (afterP.kind == "word" and (SHORT_OBJ_DETS[afterP.w] or SHORT_OBJ_PRONS[afterP.w]
							or (afterP.entry and (afterP.entry.pos == "n" or afterP.entry.pos == "a" or afterP.entry.pos == "det")))))
					if objOk and not afterIsNP then
						local key = base .. " " .. pw
						local pv = T.As(T.Exact(key), "v")
						if pv then
							out[#out + 1] = {
								kind = "word", w = key, base = key, orig = it.orig,
								entry = pv, infl = it.infl, phrase = true,
							}
							for k = i + 1, pIdx - 1 do out[#out + 1] = items[k] end
							i = pIdx + 1
							matched = true
							changed = true
							break
						end
					end
				end
			end
		end
		if not matched then
			out[#out + 1] = it
			i = i + 1
		end
	end
	return changed and out or items, changed
end

-- Normalise colloquial token sequences before parsing, without touching user lexicon words.
local function NormalizeItems(items)
	if HasUserWord(items) then return items end
	local phrasalFixed, phrasalChanged = RecombineSeparablePhrasal(items)
	items = phrasalFixed
	local out = {}
	local normChanged = phrasalChanged
	local i, n = 1, #items
	while i <= n do
		local it = items[i]
		local w = W(it)
		local w2 = W(items[i + 1])

		-- "around/about <num> am/pm [<TZ>]" -> time noun ("午後9時(EST)ごろ")
		if (w == "around" or w == "about") and items[i + 1] and items[i + 1].kind == "num"
			and (W(items[i + 2]) == "pm" or W(items[i + 2]) == "am") then
			local numIt = items[i + 1]
			local ampm = W(items[i + 2]) == "pm" and "午後" or "午前"
			local suffix = numIt.v:find(":", 1, true) and "" or "時"
			local tzW = W(items[i + 3])
			local TZ = { est = true, pst = true, cst = true, mst = true, edt = true, pdt = true, cet = true, cest = true, utc = true, gmt = true, jst = true, aest = true }
			local tzTag = (tzW and TZ[tzW]) and ("(" .. (items[i + 3].orig or tzW:upper()) .. ")") or ""
			out[#out + 1] = {
				kind = "word", w = numIt.v .. W(items[i + 2]), orig = it.orig,
				entry = { pos = "n", ja = ampm .. numIt.v .. suffix .. tzTag .. "ごろ", time = true },
			}
			i = i + ((tzTag ~= "") and 4 or 3); normChanged = true
		-- "<num> am/pm [<TZ>]" -> time noun ("午後10時" / "午後8時(EST)") so "pm" is never misread as private message.
		elseif it.kind == "num" and (w2 == "pm" or w2 == "am") then
			local ampm = w2 == "pm" and "午後" or "午前"
			local suffix = it.v:find(":", 1, true) and "" or "時"
			local tzW = W(items[i + 2])
			local TZ = { est = true, pst = true, cst = true, mst = true, edt = true, pdt = true, cet = true, cest = true, utc = true, gmt = true, jst = true, aest = true }
			local tzTag = (tzW and TZ[tzW]) and ("(" .. (items[i + 2].orig or tzW:upper()) .. ")") or ""
			out[#out + 1] = {
				kind = "word", w = it.v .. w2, orig = it.v .. " " .. w2,
				entry = { pos = "n", ja = ampm .. it.v .. suffix .. tzTag, time = true },
			}
			normChanged = true
			i = i + (tzTag ~= "" and 3 or 2)
		-- "(today|tomorrow|tonight|this week|next week|last week) 's" -> possessive determiner
		elseif (w == "today" or w == "tomorrow" or w == "tonight" or w == "this week" or w == "next week" or w == "last week")
			and w2 == "'s" and it.entry and it.entry.ja then
			out[#out + 1] = {
				kind = "word", w = w .. "'s", base = w .. "'s", orig = it.orig .. "'s",
				entry = { pos = "det", ja = it.entry.ja .. "の" },
			}
			normChanged = true
			i = i + 2
		-- "an hour and a half" -> time noun "1時間半"
		elseif w == "an" and w2 == "hour" and W(items[i + 2]) == "and" and W(items[i + 3]) == "a" and W(items[i + 4]) == "half" then
			out[#out + 1] = {
				kind = "word", w = "hour_half", base = "an hour and a half", orig = "an hour and a half",
				entry = { pos = "n", ja = "1時間半", time = true },
			}
			normChanged = true
			i = i + 5
		-- "[about/around] <num> <min/hour> late/early" -> predicate adj "約10分遅刻"
		elseif ((w == "about" or w == "around") and items[i + 1] and items[i + 1].kind == "num" and i + 3 <= n
			and ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間" })[W(items[i + 2]) or ""]
			and (W(items[i + 3]) == "late" or W(items[i + 3]) == "early"))
			or (it.kind == "num" and i + 2 <= n
			and ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間" })[w2 or ""]
			and (W(items[i + 2]) == "late" or W(items[i + 2]) == "early")) then
			local hasApprox = (w == "about" or w == "around")
			local nIdx = hasApprox and (i + 1) or i
			local uW = W(items[nIdx + 1])
			local leW = W(items[nIdx + 2])
			local uJa = ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間" })[uW]
			out[#out + 1] = {
				kind = "word", w = leW, base = "time_" .. leW, orig = it.orig or it.v,
				entry = { pos = "a", ja = (hasApprox and "約" or "") .. (items[nIdx].formatted or items[nIdx].v) .. uJa .. (leW == "late" and "遅れ" or "早め"), class = "na" },
			}
			normChanged = true
			i = nIdx + 3
		-- "<num> <time_unit> straight" ("two weeks straight", "3 hours straight") -> adv "2週間連続で"
		elseif (it.kind == "num" or (T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD and T.Syntax.L.NUMWORD[w or ""]))
			and i + 2 <= n and W(items[i + 2]) == "straight"
			and ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日", week = "週間", weeks = "週間", month = "か月", months = "か月" })[w2 or ""] then
			local numStr = it.kind == "num" and (it.formatted or it.v) or tostring(T.Syntax.L.NUMWORD[w])
			local uJa = ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日", week = "週間", weeks = "週間", month = "か月", months = "か月" })[w2]
			out[#out + 1] = {
				kind = "word", w = "straight_time", base = "time straight", orig = it.orig or it.v,
				entry = { pos = "adv", ja = numStr .. uJa .. "連続で" },
			}
			normChanged = true
			i = i + 3
		-- "feel free to <verb...>" -> normalize "feel free to" to adverb "気軽に" so any following clause works!
		elseif w == "feel" and w2 == "free" and W(items[i + 2]) == "to" and i + 3 <= n then
			out[#out + 1] = {
				kind = "word", w = "simply", base = "feel free", orig = it.orig,
				entry = { pos = "adv", ja = "気軽に" },
			}
			i = i + 3; normChanged = true
		-- "no longer <V>" -> "[we] do/does/did not もう <V>" (preserves negation & handles 3rd-person noun-shadowed verbs like "drops")
		elseif ((w == "no longer" and i + 1 <= n) or (w == "no" and w2 == "longer" and i + 2 <= n)) then
			local skip = w == "no longer" and 1 or 2
			if #out == 0 then
				out[#out + 1] = { kind = "word", w = "we", base = "we", orig = "we", entry = LookupNormal("we") }
			end
			local prevW = #out >= 1 and W(out[#out]) or nil
			local hasAux = prevW == "am" or prevW == "is" or prevW == "are" or prevW == "was" or prevW == "were"
				or prevW == "can" or prevW == "could" or prevW == "will" or prevW == "would" or prevW == "should"
				or prevW == "have" or prevW == "has" or prevW == "had" or prevW == "do" or prevW == "does" or prevW == "did"
			local vIt = items[i + skip]
			local vEntry, vBase
			if not hasAux and vIt and vIt.kind == "word" and vIt.w and vIt.w:sub(-1) == "s" and #vIt.w > 3
				and (not vIt.entry or not T.As(vIt.entry, "v")) then
				local stemV = T.As(T.Exact(vIt.w:sub(1, -2)), "v")
				if stemV then vEntry, vBase = stemV, vIt.w:sub(1, -2) end
			end
			if not hasAux then
				out[#out + 1] = { kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") }
			end
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			out[#out + 1] = {
				kind = "word", w = "anymore", base = "no longer", orig = it.orig,
				entry = { pos = "adv", ja = "もう" },
			}
			if vEntry then
				out[#out + 1] = { kind = "word", w = vBase, base = vBase, orig = vIt.orig, entry = vEntry, phrase = vIt.phrase }
				i = i + skip + 1
			else
				i = i + skip
			end
			normChanged = true
		-- "not that <adj>" ("not that hard", "not that bad") -> "not" + "それほど" + <adj>
		elseif w == "not" and w2 == "that" and items[i + 2] and items[i + 2].kind == "word"
			and items[i + 2].entry and (items[i + 2].entry.pos == "a" or (items[i + 2].entry.alts and items[i + 2].entry.alts.a)) then
			out[#out + 1] = it
			out[#out + 1] = {
				kind = "word", w = "very", base = "that", orig = "that",
				entry = { pos = "adv", ja = "それほど" },
			}
			i = i + 2; normChanged = true
		-- "hardly anyone" / "hardly anybody" -> negative pronoun "ほとんど誰も"
		elseif w == "hardly" and (w2 == "anyone" or w2 == "anybody") then
			out[#out + 1] = {
				kind = "word", w = "nobody", base = "hardly anyone", orig = it.orig,
				entry = { pos = "pn", ja = "ほとんど誰も", negative = true },
			}
			i = i + 2; normChanged = true
		-- "ion know/care/think/want" -> "i do not know/care/think/want"
		elseif w == "ion" and (w2 == "know" or w2 == "care" or w2 == "think" or w2 == "want" or w2 == "see") then
			out[#out + 1] = { kind = "word", w = "i", base = "i", orig = it.orig, entry = LookupNormal("i") }
			out[#out + 1] = { kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") }
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			i = i + 1; normChanged = true
		-- "just in case" followed by a clause -> "in case"; at end -> adverb "念のため"
		elseif w == "just" and w2 == "in case" then
			if i + 2 <= n then
				out[#out + 1] = items[i + 1]
			else
				out[#out + 1] = {
					kind = "word", w = "just in case", base = "just in case", orig = it.orig,
					entry = { pos = "adv", ja = "念のため" },
				}
			end
			i = i + 2; normChanged = true
		-- "ought to <verb/have>" -> "should <verb/have>"
		elseif (w == "ought" and w2 == "to" and i + 2 <= n) or (w == "ought to" and i + 1 <= n) then
			out[#out + 1] = { kind = "word", w = "should", base = "should", orig = it.orig, entry = LookupNormal("should") }
			i = i + (w == "ought to" and 1 or 2); normChanged = true
		-- "had better <verb>" -> "should <verb>"
		elseif w == "had" and w2 == "better" and i + 2 <= n then
			out[#out + 1] = { kind = "word", w = "should", base = "should", orig = it.orig, entry = LookupNormal("should") }
			local nxt = items[i + 2]
			if nxt and nxt.kind == "word" and nxt.entry and nxt.entry.pos == "n" then
				local origE = T.Exact and T.Exact(nxt.w)
				if origE and (origE.pos == "v" or (origE.alts and origE.alts.v)) then
					out[#out + 1] = { kind = "word", w = nxt.w, base = nxt.base or nxt.w, orig = nxt.orig, entry = origE }
					i = i + 3; normChanged = true
				else
					i = i + 2; normChanged = true
				end
			else
				i = i + 2; normChanged = true
			end
		-- "happen to <verb>" -> adverb "もしかして" + <verb> (never past "happened to" or "happen to everyone")
		elseif w == "happen" and it.infl ~= "past" and w2 == "to" and i + 2 <= n
			and items[i + 2].kind == "word" and items[i + 2].entry
			and (items[i + 2].entry.pos == "v" or (items[i + 2].entry.alts and items[i + 2].entry.alts.v))
			and items[i + 2].entry.pos ~= "pn" and items[i + 2].entry.pos ~= "n" then
			out[#out + 1] = {
				kind = "word", w = "maybe", base = "happen to", orig = it.orig,
				entry = { pos = "adv", ja = "もしかして" },
			}
			i = i + 2; normChanged = true
		-- "make sure to <verb...>" -> adverb "必ず" + <verb...>
		elseif (w == "make sure" and w2 == "to" and i + 2 <= n)
			or (w == "make" and w2 == "sure" and W(items[i + 2]) == "to" and i + 3 <= n) then
			out[#out + 1] = {
				kind = "word", w = "definitely", base = "make sure", orig = it.orig,
				entry = { pos = "adv", ja = "必ず" },
			}
			i = i + (w == "make sure" and 2 or 3); normChanged = true
		-- Leading "remember to <verb...>" -> adverb "忘れずに" + <verb...>
		elseif (i == 1 or (i == 2 and W(items[1]) == "and")) and w == "remember" and w2 == "to" and i + 2 <= n then
			out[#out + 1] = {
				kind = "word", w = "definitely", base = "remember to", orig = it.orig,
				entry = { pos = "adv", ja = "忘れずに" },
			}
			i = i + 2; normChanged = true
		-- "turned/turns/turn out to be <X>" -> "was/is" + adverb "結局"
		elseif (w == "turned" or w == "turns" or w == "turn")
			and w2 == "out" and W(items[i + 2]) == "to" and W(items[i + 3]) == "be" and i + 4 <= n then
			local beWord = w == "turned" and "was" or "is"
			out[#out + 1] = { kind = "word", w = beWord, base = "be", orig = it.orig }
			out[#out + 1] = {
				kind = "word", w = "eventually", base = "turn out", orig = "out",
				entry = { pos = "adv", ja = "結局" },
			}
			i = i + 4; normChanged = true
		-- "might as well" / "may as well" (phrase, 2-token "might" + "as well", or 3-token form) -> "should" + "いっそ"
		elseif ((w == "might as well" or w == "may as well") and i + 1 <= n)
			or ((w == "might" or w == "may") and w2 == "as well" and i + 2 <= n)
			or ((w == "might" or w == "may") and w2 == "as" and W(items[i + 2]) == "well" and i + 3 <= n) then
			out[#out + 1] = { kind = "word", w = "should", base = "should", orig = it.orig }
			out[#out + 1] = {
				kind = "word", w = "simply", base = "might as well", orig = "as well",
				entry = { pos = "adv", ja = "いっそ" },
			}
			local skip = (w == "might as well" or w == "may as well") and 1 or (w2 == "as well" and 2 or 3)
			i = i + skip; normChanged = true
		-- "dc ed" -> single "dced" expression
		elseif w == "dc" and w2 == "ed" then
			out[#out + 1] = {
				kind = "word", w = "dced", base = "dced", orig = it.orig,
				entry = { pos = "x", ja = "切断されました" },
			}
			i = i + 2; normChanged = true
		-- "idk what/if/where..." / "not sure what/if/how..." / "have no idea what/if..." -> "i do not know ..."
		elseif (w == "idk" or w == "dunno") and w2 and EMBEDDED_OPENERS[w2] then
			out[#out + 1] = { kind = "word", w = "i", base = "i", orig = it.orig, entry = LookupNormal("i") }
			out[#out + 1] = { kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") }
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			out[#out + 1] = { kind = "word", w = "know", base = "know", orig = "know", entry = LookupNormal("know"), fromIdk = true }
			i = i + 1; normChanged = true
		elseif w == "idc" and w2 and EMBEDDED_OPENERS[w2] then
			out[#out + 1] = { kind = "word", w = "i", base = "i", orig = it.orig, entry = LookupNormal("i") }
			out[#out + 1] = { kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") }
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			out[#out + 1] = { kind = "word", w = "care", base = "care", orig = "care", entry = LookupNormal("care") }
			i = i + 1; normChanged = true
		elseif (w == "not sure" or (w == "not" and w2 == "sure")) then
			local nextIdx = w == "not sure" and (i + 1) or (i + 2)
			local nw = W(items[nextIdx])
			if nw and EMBEDDED_OPENERS[nw] then
				local hasSubj = #out >= 1 and (W(out[#out]) == "am" or W(out[#out]) == "is" or W(out[#out]) == "are")
				if hasSubj then table.remove(out) end
				if #out == 0 then
					out[#out + 1] = { kind = "word", w = "i", base = "i", orig = it.orig, entry = LookupNormal("i") }
				end
				out[#out + 1] = { kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") }
				out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
				out[#out + 1] = { kind = "word", w = "know", base = "know", orig = "know", entry = LookupNormal("know"), fromIdk = true }
				i = nextIdx; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		elseif ((w == "have no idea" and EMBEDDED_OPENERS[w2 or ""])
			or (w == "have" and w2 == "no" and W(items[i + 2]) == "idea" and EMBEDDED_OPENERS[W(items[i + 3]) or ""])
			or (w == "no" and w2 == "idea" and EMBEDDED_OPENERS[W(items[i + 2]) or ""])) then
			local skip = w == "have no idea" and 1 or (w == "no" and 2 or 3)
			if #out == 0 then
				out[#out + 1] = { kind = "word", w = "i", base = "i", orig = it.orig, entry = LookupNormal("i") }
			end
			out[#out + 1] = { kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") }
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			out[#out + 1] = { kind = "word", w = "know", base = "know", orig = "know", entry = LookupNormal("know"), fromIdk = true }
			i = i + skip; normChanged = true
		-- "this one" / "that one" -> "this" / "that" pronoun; "<adj> one" -> "<adj> もの"
		elseif (w == "this" or w == "that") and w2 == "one" then
			out[#out + 1] = {
				kind = "word", w = w, base = w, orig = it.orig,
				entry = LookupNormal(w),
			}
			i = i + 2; normChanged = true
		elseif w == "one" and #out >= 1 and out[#out].kind == "word" and out[#out].entry
			and (out[#out].entry.pos == "a" or (out[#out].entry.alts and out[#out].entry.alts.a)
				or W(out[#out]) == "first" or W(out[#out]) == "second" or W(out[#out]) == "third"
				or W(out[#out]) == "last" or W(out[#out]) == "next" or W(out[#out]) == "other") then
			out[#out + 1] = {
				kind = "word", w = "thing", base = "thing", orig = it.orig,
				entry = { pos = "n", ja = "もの" },
			}
			i = i + 1; normChanged = true
		elseif w == "one" and #out >= 2 and ({ the = true, a = true, an = true, this = true, that = true })[W(out[#out - 1]) or ""]
			and out[#out].kind == "word" and out[#out].entry and out[#out].entry.pos == "n" then
			local prevW = W(out[#out])
			local isForMode = prevW and ({ cyro = true, cyrodiil = true, pvp = true, pve = true, trial = true, dungeon = true, solo = true, bg = true, tank = true, healer = true, dps = true })[prevW]
			out[#out + 1] = {
				kind = "word", w = "thing", base = "thing", orig = it.orig,
				entry = { pos = "n", ja = isForMode and "用のもの" or "もの", join = isForMode and "" or "の" },
			}
			i = i + 1; normChanged = true
		-- "easily the <superlative>" ("she is easily the best healer") -> "間違いなく"
		elseif w == "easily" and w2 == "the" and i + 2 <= n and items[i + 2].kind == "word"
			and (items[i + 2].infl == "superlative" or W(items[i + 2]) == "best" or W(items[i + 2]) == "worst"
				or W(items[i + 2]) == "most" or W(items[i + 2]) == "least") then
			out[#out + 1] = {
				kind = "word", w = "definitely", base = "easily", orig = it.orig,
				entry = { pos = "adv", ja = "間違いなく" },
			}
			i = i + 1; normChanged = true
		-- "as many/much <NP> as possible" -> "できるだけ多くの<NP>"
		elseif w == "as" and (w2 == "many" or w2 == "much") and i + 4 <= n
			and W(items[i + 3]) == "as" and W(items[i + 4]) == "possible" then
			out[#out + 1] = {
				kind = "word", w = "many", base = "as many as possible", orig = it.orig,
				entry = { pos = "det", ja = w2 == "many" and "できるだけたくさんの" or "できるだけ多くの" },
			}
			out[#out + 1] = items[i + 2]
			i = i + 5; normChanged = true
		-- "way too ..." / "way <comparative>" / "way ahead/behind" -> adverb "はるかに"
		elseif w == "way" and items[i + 1] and items[i + 1].kind == "word"
			and (w2 == "too" or items[i + 1].infl == "comparative" or w2 == "better" or w2 == "worse"
				or (items[i + 1].orig and (items[i + 1].orig:lower() == "better" or items[i + 1].orig:lower() == "worse"))
				or w2 == "more" or w2 == "less" or w2 == "ahead" or w2 == "behind" or w2 == "ahead of schedule" or w2 == "behind schedule") then
			out[#out + 1] = {
				kind = "word", w = "very", base = "way", orig = it.orig,
				entry = { pos = "adv", ja = "はるかに" },
			}
			i = i + 1; normChanged = true
		-- "a whole lot <comparative>" -> adverb "はるかに"
		elseif w == "a" and w2 == "whole" and W(items[i + 2]) == "lot" and i + 3 <= n
			and items[i + 3].kind == "word" and (items[i + 3].infl == "comparative" or W(items[i + 3]) == "better" or W(items[i + 3]) == "worse" or W(items[i + 3]) == "more" or W(items[i + 3]) == "less") then
			out[#out + 1] = {
				kind = "word", w = "very", base = "a whole lot", orig = "a whole lot",
				entry = { pos = "adv", ja = "はるかに" },
			}
			i = i + 3; normChanged = true
		-- "most of the <N>" -> det "ほとんどの"
		elseif w == "most" and w2 == "of" and W(items[i + 2]) == "the" and i + 3 <= n then
			out[#out + 1] = {
				kind = "word", w = "most", base = "most of the", orig = it.orig,
				entry = { pos = "det", ja = "ほとんどの" },
			}
			i = i + 3; normChanged = true
		-- "plenty of <N>" -> det "十分な"
		elseif w == "plenty" and w2 == "of" and i + 2 <= n then
			out[#out + 1] = {
				kind = "word", w = "enough", base = "plenty of", orig = it.orig,
				entry = { pos = "det", ja = "十分な" },
			}
			i = i + 2; normChanged = true
		-- "tons of / loads of / a ton of / a bunch of <N>" -> det "たくさんの"
		elseif (w == "tons" or w == "loads") and w2 == "of" and i + 2 <= n then
			out[#out + 1] = {
				kind = "word", w = "many", base = w .. " of", orig = it.orig,
				entry = { pos = "det", ja = "たくさんの" },
			}
			i = i + 2; normChanged = true
		elseif w == "a" and (w2 == "ton" or w2 == "bunch") and W(items[i + 2]) == "of" and i + 3 <= n then
			out[#out + 1] = {
				kind = "word", w = "many", base = "a " .. w2 .. " of", orig = it.orig,
				entry = { pos = "det", ja = "たくさんの" },
			}
			i = i + 3; normChanged = true
		-- "<comp> and <same comp>" ("harder and harder", "better and better", "worse and worse") -> "どんどん" + <base adj>
		elseif items[i].kind == "word" and w2 == "and" and i + 2 <= n and items[i + 2].kind == "word"
			and (items[i].infl == "comparative" or w == "better" or w == "worse"
				or (it.orig and (it.orig:lower() == "better" or it.orig:lower() == "worse")))
			and (W(items[i + 2]) == w or (it.orig and items[i + 2].orig and it.orig:lower() == items[i + 2].orig:lower())) then
			out[#out + 1] = {
				kind = "word", w = "gradually", base = "more and more", orig = it.orig,
				entry = { pos = "adv", ja = "どんどん" },
			}
			local baseIt = {}
			for k2, v2 in pairs(it) do baseIt[k2] = v2 end
			baseIt.infl = nil
			out[#out + 1] = baseIt
			i = i + 3; normChanged = true
		-- "nowhere near as <adj> as" -> "not" + "まったく" + "as <adj> as"
		elseif w == "nowhere" and w2 == "near" and W(items[i + 2]) == "as" and i + 4 <= n then
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			out[#out + 1] = {
				kind = "word", w = "completely", base = "nowhere near", orig = it.orig,
				entry = { pos = "adv", ja = "まったく" },
			}
			i = i + 2; normChanged = true
		-- "<num> million/billion" ("50 million hp") -> Japanese large unit num ("5000万")
		elseif it.kind == "num" and (w2 == "million" or w2 == "billion") and tonumber(it.v) then
			local mult = w2 == "million" and 100 or 10
			local unit = w2 == "million" and "万" or "億"
			local val = tonumber(it.v) * mult
			local s = (val == math.floor(val)) and tostring(math.floor(val)) or tostring(val)
			out[#out + 1] = { kind = "num", v = s .. unit, formatted = s .. unit, orig = (it.orig or it.v) .. " " .. w2 }
			i = i + 2; normChanged = true
		-- "every single <N>" -> det "すべての"
		elseif w == "every" and w2 == "single" and i + 2 <= n then
			out[#out + 1] = {
				kind = "word", w = "every", base = "every single", orig = it.orig,
				entry = { pos = "det", ja = "すべての" },
			}
			i = i + 2; normChanged = true
		-- "a couple [of] more <N>" -> det "あと2、3の"
		elseif w == "a" and w2 == "couple" and i + 3 <= n
			and ((W(items[i + 2]) == "of" and W(items[i + 3]) == "more" and i + 4 <= n) or W(items[i + 2]) == "more") then
			local skip = W(items[i + 2]) == "of" and 4 or 3
			out[#out + 1] = {
				kind = "word", w = "several", base = "a couple more", orig = it.orig,
				entry = { pos = "det", ja = "あと2、3の" },
			}
			i = i + skip; normChanged = true
		-- "a <num/numword> (min|minute|hour|day|week|month|year) <noun>" ("a five minute break", "a two year break") -> "<N><unit>の<noun>"
		elseif (w == "a" or w == "an") and i + 3 <= n
			and (items[i + 1].kind == "num" or (T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD and T.Syntax.L.NUMWORD[W(items[i + 1]) or ""]))
			and ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日", week = "週間", weeks = "週間", month = "ヶ月", months = "ヶ月", year = "年", years = "年" })[W(items[i + 2]) or ""]
			and items[i + 3].kind == "word" and items[i + 3].entry
			and (items[i + 3].entry.pos == "n" or (items[i + 3].entry.alts and items[i + 3].entry.alts.n)) then
			local numMap = T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD or {}
			local nv = (items[i + 1].kind == "num") and (items[i + 1].formatted or items[i + 1].v) or tostring(numMap[W(items[i + 1])])
			local u = ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日", week = "週間", weeks = "週間", month = "ヶ月", months = "ヶ月", year = "年", years = "年" })[W(items[i + 2])]
			local ne = items[i + 3].entry.pos == "n" and items[i + 3].entry or items[i + 3].entry.alts.n
			out[#out + 1] = {
				kind = "word", w = items[i + 3].w, base = items[i + 3].base or items[i + 3].w, orig = it.orig,
				entry = { pos = "n", ja = nv .. u .. "の" .. ne.ja },
			}
			i = i + 4; normChanged = true
		-- "bad at" + "all" ("not bad at all") -> split back to "bad" + "at all"
		elseif w == "bad at" and w2 == "all" then
			out[#out + 1] = { kind = "word", w = "bad", base = "bad", orig = "bad", entry = { pos = "a", ja = "悪い", class = "i" } }
			out[#out + 1] = { kind = "word", w = "at all", base = "at all", orig = "at all", entry = { pos = "adv", ja = "全く" } }
			i = i + 2; normChanged = true
		-- "<be> far from <adj/NP>" / "<be> anything but <NP/adj>" -> "<be> not 決して <...>"
		elseif (w == "far" and w2 == "from" or w == "far from" or (w == "anything" and w2 == "but")) and i > 1
			and ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true })[W(items[i - 1]) or ""] then
			local skip = (w == "far from") and 1 or 2
			if i + skip <= n then
				out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
				out[#out + 1] = { kind = "word", w = "definitely", base = "definitely", orig = it.orig, entry = { pos = "adv", ja = "決して" } }
				i = i + skip; normChanged = true
			else
				out[#out + 1] = it; i = i + 1
			end
		-- "level <num>" ("level 10 training gear", "level 50") -> noun/modifier "レベル<num>"
		elseif w == "level" and items[i + 1] and items[i + 1].kind == "num" then
			local nv = items[i + 1].formatted or items[i + 1].v
			out[#out + 1] = {
				kind = "word", w = "level", base = "level", orig = it.orig,
				entry = { pos = "n", ja = "レベル" .. nv },
			}
			i = i + 2; normChanged = true
		-- "lumbermill/mine/keep/outpost and/or farm" -> treat "farm" as Cyrodiil noun "農場" (not verb "周回する")
		elseif w == "farm" and not it.infl and i >= 3 and (W(items[i - 1]) == "and" or W(items[i - 1]) == "or")
			and ({ lumbermill = true, lm = true, mine = true, keep = true, outpost = true, resource = true, resources = true })[W(items[i - 2]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "farm", base = "farm", orig = it.orig,
				entry = { pos = "n", ja = "農場" },
			}
			i = i + 1; normChanged = true
		-- "get <siege NP> up" ("get oils and meatbags up") -> "set up <siege NP>"
		elseif w == "get" and i + 2 <= n and W(items[n]) == "up" then
			local hasSiege = false
			for k = i + 1, n - 1 do
				if ({ oil = true, oils = true, meatbag = true, meatbags = true, siege = true, camp = true, ["rez camp"] = true, ram = true, rams = true, treb = true, trebs = true, ballista = true, ballistas = true })[W(items[k]) or ""] then
					hasSiege = true; break
				end
			end
			if hasSiege then
				out[#out + 1] = {
					kind = "word", w = "set up", base = "set up", orig = it.orig,
					entry = { pos = "v", ja = "設置する", class = "s", particle = "を" }, phrase = true,
				}
				for k = i + 1, n - 1 do out[#out + 1] = items[k] end
				i = n + 1; normChanged = true
			else
				out[#out + 1] = it; i = i + 1
			end
		-- "server lag" (uninflected, after prep/det: "due to server lag") -> noun "サーバーラグ" (preserving "the server lags out")
		elseif ((w == "server lag" and not it.infl) or (w == "server" and w2 == "lag" and not items[i + 1].infl)) and i > 1 then
			out[#out + 1] = {
				kind = "word", w = "server lag", base = "server lag", orig = it.orig,
				entry = { pos = "n", ja = "サーバーラグ" }, phrase = true,
			}
			i = i + (w == "server lag" and 1 or 2); normChanged = true
		-- "take/took turns <V-ing>" ("Take turns interrupting the boss") -> "交代で <V>"
		elseif (w == "take" or w == "took") and w2 == "turns" and i + 2 <= n and items[i + 2].infl == "ing" and items[i + 2].entry then
			local v3 = items[i + 2]
			out[#out + 1] = {
				kind = "word", w = "in turns", base = "in turns", orig = it.orig,
				entry = { pos = "adv", ja = "交代で" },
			}
			out[#out + 1] = {
				kind = "word", w = v3.base or v3.w, base = v3.base or v3.w, orig = v3.orig,
				entry = v3.entry, infl = (w == "took" and "past") or nil, phrase = v3.phrase,
			}
			i = i + 3; normChanged = true
		-- "which/what set" -> treat "set" as noun "セット" (not verb "設定する")
		elseif (w == "which" or w == "what") and w2 == "set" and not items[i + 1].infl then
			out[#out + 1] = it
			out[#out + 1] = {
				kind = "word", w = "set", base = "set", orig = items[i + 1].orig,
				entry = { pos = "n", ja = "セット" },
			}
			i = i + 2; normChanged = true
		-- "last/final <num/numword> percent" -> noun "残り<N>パーセント"
		elseif (w == "last" or w == "final") and i + 2 <= n and W(items[i + 2]) == "percent" then
			local numVal = items[i + 1].kind == "num" and (items[i + 1].formatted or items[i + 1].v)
				or ({ one = "1", two = "2", three = "3", four = "4", five = "5", six = "6", seven = "7", eight = "8", nine = "9", ten = "10", fifteen = "15", twenty = "20", twentyfive = "25", thirty = "30", fifty = "50" })[w2 or ""]
			if numVal then
				out[#out + 1] = {
					kind = "word", w = "remaining percent", base = "remaining percent", orig = it.orig,
					entry = { pos = "n", ja = "残り" .. numVal .. "パーセント" },
				}
				i = i + 3; normChanged = true
			else
				out[#out + 1] = it; i = i + 1
			end
		-- "fat finger / fat fingered" -> verb "押し間違える"
		elseif w == "fat" and (w2 == "finger" or w2 == "fingered" or w2 == "fingers" or w2 == "fingering") then
			local infl = (w2 == "fingered" and "past") or (w2 == "fingering" and "ing") or nil
			out[#out + 1] = {
				kind = "word", w = "fat finger", base = "fat finger", orig = it.orig,
				entry = { pos = "v", ja = "押し間違える", class = "1", particle = "を" }, infl = infl, phrase = true,
			}
			i = i + 2; normChanged = true
		-- "<comp> and <same comp>" ("worse and worse", "faster and faster", "harder and harder") -> "ますます <comp>"
		elseif i + 2 <= n and w2 == "and" and W(items[i + 2]) == w
			and ({ worse = true, better = true, faster = true, slower = true, harder = true, easier = true,
				stronger = true, weaker = true, longer = true, shorter = true, higher = true, lower = true,
				bigger = true, smaller = true, cheaper = true, more = true, less = true })[w or ""] then
			out[#out + 1] = {
				kind = "word", w = "increasingly", base = "increasingly", orig = it.orig,
				entry = { pos = "adv", ja = "ますます" },
			}
			out[#out + 1] = it
			i = i + 3; normChanged = true
		-- "cutting out" -> "[cut out (ing)]"
		elseif w == "cutting" and w2 == "out" then
			local pv = T.As(T.Exact("cut out"), "v") or { pos = "v", ja = "途切れる", class = "1" }
			out[#out + 1] = {
				kind = "word", w = "cut out", base = "cut out", orig = it.orig,
				entry = pv, infl = "ing", phrase = true,
			}
			i = i + 2; normChanged = true
		-- "keep/keeps <skill NP> up" ("Keep barbed trap and unstable wall up", "keeps noxious breath up") -> "maintain <skill NP>"
		elseif (w == "keep" or w == "keeps" or w == "kept" or w == "keeping") and i + 2 <= n then
			local upIdx
			local hasSkill = false
			for k = i + 1, math.min(n, i + 7) do
				local wk = W(items[k])
				if wk == "up" then upIdx = k; break end
				if T.Context and T.Context.TagOf and T.Context.TagOf(wk) == "skill" then hasSkill = true end
			end
			if upIdx and hasSkill and upIdx > i + 1 then
				out[#out + 1] = {
					kind = "word", w = "maintain", base = "maintain", orig = it.orig,
					entry = { pos = "v", ja = "維持する", class = "s", particle = "を" }, infl = it.infl,
				}
				for k = i + 1, upIdx - 1 do out[#out + 1] = items[k] end
				i = upIdx + 1; normChanged = true
			else
				out[#out + 1] = it; i = i + 1
			end
		-- "(my|your|our|his|her|their) own" -> determiner "自分の" / "自分たちの"
		elseif ({ my = true, your = true, our = true, his = true, her = true, their = true })[w or ""] and w2 == "own" then
			out[#out + 1] = {
				kind = "word", w = w .. " own", base = w .. " own", orig = it.orig,
				entry = { pos = "det", ja = (w == "our" or w == "their") and "自分たちの" or "自分の" },
			}
			i = i + 2; normChanged = true
		-- "<be> in/on <gear/set>" ("Off tank is in Saxhleel and Archdruid") -> "<be> wearing <gear/set>"
		elseif (w == "in" or w == "on") and i > 1 and i < n
			and ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true })[W(items[i - 1]) or ""]
			and T.Context and T.Context.TagOf and T.Context.TagOf(w2) == "gear" then
			out[#out + 1] = {
				kind = "word", w = "wearing", base = "wear", orig = it.orig,
				entry = { pos = "v", ja = "装備する", class = "s", particle = "を" }, infl = "ing",
			}
			i = i + 1; normChanged = true
		-- "<be> [already|finally|almost] over" ("the event was already over") -> state adverb "終わっている"
		elseif w == "over" and i == n and i > 1
			and (({ am = true, is = true, are = true, was = true, were = true, be = true, been = true })[W(items[i - 1]) or ""]
				or (i > 2 and ({ already = true, finally = true, almost = true, nearly = true, basically = true, just = true, not_ = true })[W(items[i - 1]) or ""]
					and ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true })[W(items[i - 2]) or ""])) then
			out[#out + 1] = {
				kind = "word", w = "over", base = "over", orig = it.orig,
				entry = { pos = "adv", ja = "終わっている" },
			}
			i = i + 1; normChanged = true
		-- "<be> back up" ("should be back up by now") -> state adverb "復旧している"
		elseif (w == "back up" or (w == "back" and w2 == "up")) and i > 1
			and ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true })[W(items[i - 1]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "back up", base = "back up", orig = it.orig,
				entry = { pos = "adv", ja = "復旧している" }, phrase = true,
			}
			i = i + (w == "back up" and 1 or 2); normChanged = true
		-- "<time> sharp" ("at 9 pm sharp") -> adverb "きっかり"
		elseif w == "sharp" and i > 1 and (items[i - 1].kind == "num" or ({ am = true, pm = true, noon = true, midnight = true })[W(items[i - 1]) or ""]) then
			out[#out + 1] = {
				kind = "word", w = "sharp", base = "sharp", orig = it.orig,
				entry = { pos = "adv", ja = "きっかり" },
			}
			i = i + 1; normChanged = true
		-- "need/give/lend a hand" -> "a hand" as noun "手助け"
		elseif w == "a" and w2 == "hand" and i > 1 and ({ need = true, needs = true, needed = true, give = true, gave = true, lend = true, lent = true })[W(items[i - 1]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "a hand", base = "a hand", orig = it.orig,
				entry = { pos = "n", ja = "手助け" }, phrase = true,
			}
			i = i + 2; normChanged = true
		-- "<V-ing> really bad" ("must be lagging really bad") -> adverb "本当にひどく"
		elseif w == "really" and w2 == "bad" and i > 1 and items[i - 1].infl == "ing" then
			out[#out + 1] = {
				kind = "word", w = "really badly", base = "really badly", orig = it.orig,
				entry = { pos = "adv", ja = "本当にひどく" }, phrase = true,
			}
			i = i + 2; normChanged = true
		-- "<be> back" ("I am back now", "he is back") -> state adverb "戻っている" (without breaking "get resources back")
		elseif w == "back" and not it.infl and i > 1
			and ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true })[W(items[i - 1]) or ""]
			and W(items[i + 1]) ~= "up" and W(items[i + 1]) ~= "online" then
			out[#out + 1] = {
				kind = "word", w = "back", base = "back", orig = it.orig,
				entry = { pos = "adv", ja = "戻っている" },
			}
			i = i + 1; normChanged = true
		-- contextual "combo <poss/det/noun>" ("combo your patron cards") -> verb "コンボする" (leaving standalone "combo" as noun)
		elseif w == "combo" and not it.infl and i < n
			and (SHORT_OBJ_DETS[w2 or ""] or ({ patron = true, skill = true, skills = true, ult = true, ults = true, card = true, cards = true })[w2 or ""]) then
			out[#out + 1] = {
				kind = "word", w = "combo", base = "combo", orig = it.orig,
				entry = { pos = "v", ja = "コンボする", class = "s", particle = "を" },
			}
			i = i + 1; normChanged = true
		-- "catch/caught <pron> off guard" -> "[catch off guard] <pron>"
		elseif (w == "catch" or w == "catches" or w == "caught") and i + 3 <= n
			and SHORT_OBJ_PRONS[w2 or ""] and W(items[i + 2]) == "off" and W(items[i + 3]) == "guard" then
			local pv = T.As(T.Exact("catch off guard"), "v") or { pos = "v", ja = "不意を突く", class = "5", particle = "の" }
			out[#out + 1] = {
				kind = "word", w = "catch off guard", base = "catch off guard", orig = it.orig,
				entry = pv, infl = (w == "caught" and "past") or it.infl, phrase = true,
			}
			out[#out + 1] = items[i + 1]
			i = i + 4; normChanged = true
		-- "on my/your/our/his/her/their radar" -> adverb "注目リストに"
		elseif w == "on" and i + 2 <= n and ({ my = true, your = true, our = true, his = true, her = true, their = true, the = true })[w2 or ""]
			and W(items[i + 2]) == "radar" then
			out[#out + 1] = {
				kind = "word", w = "on radar", base = "on radar", orig = it.orig,
				entry = { pos = "adv", ja = "注目リストに" },
			}
			i = i + 3; normChanged = true
		-- "in [the] last/next patch" -> "last/next patch" (already carries "で", preventing "前回のパッチでで")
		elseif w == "in" and ((w2 == "the" and i + 2 <= n and ({ ["last patch"] = true, ["next patch"] = true })[W(items[i + 2]) or ""])
			or ({ ["last patch"] = true, ["next patch"] = true })[w2 or ""]) then
			local pIdx = (w2 == "the") and (i + 2) or (i + 1)
			out[#out + 1] = items[pIdx]
			i = pIdx + 1; normChanged = true
		-- Copula-less wh-questions: "what/where/who u/you/we/they <V-ing>?" ("what u doing after pledges?") -> insert "are"
		elseif i == 1 and ({ what = true, where = true, who = true, why = true, how = true })[w or ""]
			and i + 2 <= n and ({ you = true, we = true, they = true })[w2 or ""]
			and items[i + 2] and items[i + 2].infl == "ing" then
			out[#out + 1] = it
			out[#out + 1] = { kind = "word", w = "are", base = "be", orig = "are", entry = T.Exact("are") }
			i = i + 1; normChanged = true
		-- Copula-less yes/no question: "you/u <V-ing> ...?" ("u coming to the trial tonight?") -> "are you <V-ing> ...?"
		elseif i == 1 and w == "you" and i + 1 <= n and items[i + 1] and items[i + 1].infl == "ing" then
			out[#out + 1] = { kind = "word", w = "are", base = "be", orig = "are", entry = T.Exact("are") }
			out[#out + 1] = it
			i = i + 1; normChanged = true
		-- "ain't/aint no way" -> "no way"; standalone "ain't/aint" -> "am/are/is not"
		elseif (w == "ai" and w2 == "not") or w == "ain't" or w == "aint" then
			local skip = (w == "ai" and w2 == "not") and 2 or 1
			local nxtW = W(items[i + skip])
			if nxtW == "no way" then
				out[#out + 1] = items[i + skip]
				i = i + skip + 1; normChanged = true
			elseif nxtW == "no" and i + skip + 1 <= n and W(items[i + skip + 1]) == "way" then
				out[#out + 1] = items[i + skip]
				out[#out + 1] = items[i + skip + 1]
				i = i + skip + 2; normChanged = true
			else
				local prevW = #out >= 1 and W(out[#out]) or nil
				local beW = (prevW == "i" and "am") or ((prevW == "we" or prevW == "you" or prevW == "they") and "are") or "is"
				out[#out + 1] = { kind = "word", w = beW, base = "be", orig = beW, entry = T.Exact(beW) }
				out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not", entry = T.Exact("not") }
				i = i + skip; normChanged = true
			end
		-- "i/we/they/you dunno <clause/wh>" -> "do not know" (leaving standalone "dunno" intact)
		elseif w == "dunno" and #out >= 1 and i < n
			and ({ i = true, we = true, they = true, you = true })[W(out[#out]) or ""] then
			out[#out + 1] = { kind = "word", w = "do", base = "do", orig = "do", entry = T.Exact("do") }
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not", entry = T.Exact("not") }
			out[#out + 1] = { kind = "word", w = "know", base = "know", orig = "know", entry = T.Exact("know") }
			i = i + 1; normChanged = true
		-- "need/want rez" -> treat "rez" as noun "蘇生" (preserving standalone imperative "rez")
		elseif w == "rez" and not it.infl and #out >= 1
			and ({ need = true, needs = true, needed = true, want = true, wants = true })[W(out[#out]) or ""] then
			out[#out + 1] = { kind = "word", w = "rez", base = "rez", orig = it.orig, entry = { pos = "n", ja = "蘇生" } }
			i = i + 1; normChanged = true
		-- "one tap / one tapped" -> verb "一撃で倒す"
		elseif (w == "one" or (it.kind == "num" and it.v == "1")) and (w2 == "tap" or w2 == "tapped" or w2 == "taps" or w2 == "tapping") then
			local infl = (w2 == "tapped" and "past") or (w2 == "taps" and "third") or (w2 == "tapping" and "ing") or nil
			out[#out + 1] = {
				kind = "word", w = "one tap", base = "one tap", orig = it.orig,
				entry = { pos = "v", ja = "一撃で倒す", class = "5", particle = "を" }, infl = infl, phrase = true,
			}
			i = i + 2; normChanged = true
		-- "running on <poss> back/front bar" -> "using" ("使う", not "周回する")
		elseif w == "running" and i + 3 <= n and w2 == "on"
			and (W(items[i + 2]) == "back bar" or W(items[i + 2]) == "front bar"
				or (i + 3 <= n and (W(items[i + 3]) == "back bar" or W(items[i + 3]) == "front bar"))) then
			out[#out + 1] = {
				kind = "word", w = "using", base = "use", orig = it.orig,
				entry = { pos = "v", ja = "使う", class = "5", particle = "を" }, infl = "ing",
			}
			i = i + 1; normChanged = true
		-- Copula drop in Cyrodiil faction callout: "red/blue/yellow pushing/capping/sieging ..." -> insert "is"
		elseif ({ red = true, reds = true, blue = true, blues = true, yellow = true, yellows = true, ad = true, dc = true, ep = true })[w or ""]
			and i == 1 and i < n and items[i + 1] and items[i + 1].infl == "ing" then
			out[#out + 1] = it
			out[#out + 1] = { kind = "word", w = "is", base = "be", orig = "is", entry = T.Exact("is") }
			i = i + 1; normChanged = true
		-- Apostrophe-less keep + "s" contraction ("Chals prepped", "Roes lit", "Fares open") -> "<keep> is"
		elseif i < n and ({ chals = "chal", arris = "arri", rays = "ray", alesws = "alesw", roes = "roe", fares = "fare", drakes = "drake", brks = "brk", kcs = "kc" })[w or ""]
			and ({ prepped = true, lit = true, ua = true, open = true, down = true, flagged = true, still = true, under = true, being = true, getting = true })[w2 or ""] then
			local keepW = ({ chals = "chal", arris = "arri", rays = "ray", alesws = "alesw", roes = "roe", fares = "fare", drakes = "drake", brks = "brk", kcs = "kc" })[w]
			out[#out + 1] = {
				kind = "word", w = keepW, base = keepW, orig = it.orig,
				entry = T.LookupWord and T.LookupWord(keepW) or T.Exact(keepW),
			}
			out[#out + 1] = {
				kind = "word", w = "is", base = "be", orig = "is",
				entry = T.Exact("is"),
			}
			i = i + 1; normChanged = true
		-- Chat shorthand "4" as preposition "for" ("prepped 4 red", "ready 4 trial", "thx 4 inv")
		elseif it.kind == "num" and it.v == "4" and i > 1 and i < n
			and ({ prepped = true, ready = true, looking = true, waiting = true, good = true, time = true, thx = true, ty = true, thanks = true, lf = true, x = true })[W(items[i - 1]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "for", base = "for", orig = "for",
				entry = T.Exact("for"),
			}
			i = i + 1; normChanged = true
		-- "<be> prepped" ("Chals prepped 4 red") -> state adjective "準備済み" (not active past "準備しました")
		elseif w == "prepped" and #out >= 1
			and ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true })[W(out[#out]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "prepped", base = "prepped", orig = it.orig,
				entry = { pos = "a", ja = "準備済み", class = "na" },
			}
			i = i + 1; normChanged = true
		-- "<be> logging" (not "logging in/on") -> verb "ログアウトする" ("im logging" -> "ログアウトします")
		elseif w == "logging" and w2 ~= "in" and w2 ~= "on" and #out >= 1
			and ({ am = true, is = true, are = true, was = true, were = true, be = true })[W(out[#out]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "log off", base = "log off", orig = it.orig,
				entry = { pos = "v", ja = "ログアウトする", class = "s" }, infl = "ing", phrase = true,
			}
			i = i + 1; normChanged = true
		-- Copula drop before "so <adj>" ("Those ep so wipeable at arri", "this lag so bad") -> insert "are"
		-- Only when no verb/aux precedes "so" (preserving "pulled the boss so early").
		elseif w == "so" and i >= 2 and i < n and items[i + 1] and items[i + 1].entry and items[i + 1].entry.pos == "a"
			and not (function()
				for _, prevIt in ipairs(out) do
					local pw = W(prevIt)
					if ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true,
						can = true, could = true, will = true, would = true, should = true, ["do"] = true, does = true, did = true,
						have = true, has = true, had = true })[pw or ""]
						or (prevIt.entry and prevIt.entry.pos == "v") then
						return true
					end
				end
				return false
			end)() then
			out[#out + 1] = {
				kind = "word", w = "are", base = "be", orig = "are",
				entry = T.Exact("are"),
			}
			out[#out + 1] = it
			i = i + 1; normChanged = true
		-- "'s" contraction -> "is" when followed by adv/ing/clause-final adj/article ("cyro's still broken", "server's lagging", "boss's dead")
		elseif w == "'s" and i > 1 and i < n then
			local nxt = items[i + 1]
			local isIs = false
			if ({ still = true, already = true, just = true, ["not"] = true, always = true, never = true,
				really = true, so = true, very = true, super = true, pretty = true, too = true, almost = true,
				nearly = true, totally = true, completely = true, back = true, here = true, there = true,
				up = true, down = true, out = true, over = true, offline = true, online = true, away = true, gone = true,
				a = true, an = true, the = true, broken = true, bugged = true, lagging = true, dead = true, ready = true,
				full = true, open = true, closed = true, popped = true, fine = true, good = true, bad = true })[w2 or ""] then
				isIs = true
			elseif nxt and nxt.kind == "word" and (nxt.infl == "ing" or (i + 1 == n and nxt.entry and nxt.entry.pos == "a")) then
				isIs = true
			end
			if isIs then
				out[#out + 1] = {
					kind = "word", w = "is", base = "be", orig = "is",
					entry = T.Exact("is"),
				}
				i = i + 1; normChanged = true
			else
				out[#out + 1] = it; i = i + 1
			end
		-- "give/gives/gave/giving a f/fuck/shit/damn/crap" -> verb "care" ("気にする")
		elseif (w == "give" or w == "gives" or w == "gave" or w == "giving") and i + 2 <= n
			and w2 == "a" and ({ f = true, fuck = true, shit = true, damn = true, crap = true, flying = true })[W(items[i + 2]) or ""] then
			local skip = (W(items[i + 2]) == "flying" and i + 3 <= n) and 4 or 3
			local infl = (w == "gives" and "third") or (w == "gave" and "past") or (w == "giving" and "ing") or nil
			out[#out + 1] = {
				kind = "word", w = "care", base = "care", orig = it.orig,
				entry = T.As(T.Exact("care"), "v") or { pos = "v", ja = "気にする", class = "s" }, infl = infl,
			}
			i = i + skip; normChanged = true
		-- "hit/hits/hitting/crit/crits for <num/50k>" ("hit for 50k") -> "deal <num> damage" ("<num>のダメージを出す")
		elseif (w == "hit" or w == "hits" or w == "hitting" or w == "crit" or w == "crits" or w == "critting")
			and i + 2 <= n and w2 == "for" and items[i + 2]
			and (items[i + 2].kind == "num" or (items[i + 2].orig and items[i + 2].orig:match("^%d+%.?%d*[kKmM]?$"))) then
			local infl = (w == "hits" or w == "crits") and "third" or ((w == "hitting" or w == "critting") and "ing") or it.infl
			local numTok = items[i + 2]
			local numTxt = numTok.formatted or numTok.v or numTok.orig
			out[#out + 1] = {
				kind = "word", w = "deal", base = "deal", orig = it.orig,
				entry = { pos = "v", ja = "出す", class = "5", particle = "を" }, infl = infl,
			}
			out[#out + 1] = {
				kind = "word", w = "damage", base = "damage", orig = numTxt,
				entry = { pos = "n", ja = numTxt .. "のダメージ" },
			}
			i = i + 3; normChanged = true
		-- "dc" paired with "ep"/"ad" ("dc or ep", "ad and dc") -> faction noun "ダガーフォール・カバナント" (not verb "disconnect")
		elseif w == "dc" and not it.infl and (
			(i + 2 <= n and (w2 == "or" or w2 == "and") and (W(items[i + 2]) == "ep" or W(items[i + 2]) == "ad"))
			or (i >= 3 and (W(items[i - 1]) == "or" or W(items[i - 1]) == "and") and (W(items[i - 2]) == "ep" or W(items[i - 2]) == "ad"))) then
			out[#out + 1] = {
				kind = "word", w = "dc", base = "dc", orig = it.orig,
				entry = { pos = "n", ja = "ダガーフォール・カバナント" },
			}
			i = i + 1; normChanged = true
		-- contextual "dom" ("will dom map", "can dom cyro") -> verb "制圧する" (preserving dungeon acronym "DoM")
		elseif w == "dom" and ((i > 1 and ({ will = true, can = true, could = true, would = true, should = true, to = true, gonna = true })[W(items[i - 1]) or ""])
			or (i < n and ({ map = true, cyro = true, cyrodiil = true, the = true })[w2 or ""])) then
			out[#out + 1] = {
				kind = "word", w = "dominate", base = "dominate", orig = it.orig,
				entry = { pos = "v", ja = "制圧する", class = "s", particle = "を" },
			}
			i = i + 1; normChanged = true
		-- "or else" -> "or" (triggers imperative "、さもないと")
		elseif w == "or" and w2 == "else" and i + 2 <= n then
			out[#out + 1] = it
			i = i + 2; normChanged = true
		-- "group <num/one..six>" or "healer/tank/dps <one..four>" ("Group one", "Healer one") -> noun "グループ1" / "ヒーラー1"
		-- Never consume digits after role nouns ("lf 1 tank 2 dps" -> "tank" + "2 dps").
		elseif ({ group = "グループ", healer = "ヒーラー", tank = "タンク", dps = "DPS" })[w or ""] and i < n then
			local gNum = (w == "group" and items[i + 1].kind == "num" and (items[i + 1].formatted or items[i + 1].v))
				or ({ one = "1", two = "2", three = "3", four = "4", five = "5", six = "6" })[w2 or ""]
			if gNum then
				local label = ({ group = "グループ", healer = "ヒーラー", tank = "タンク", dps = "DPS" })[w]
				out[#out + 1] = {
					kind = "word", w = w .. " " .. gNum, base = w .. " " .. gNum, orig = it.orig,
					entry = { pos = "n", ja = label .. gNum }, phrase = true,
				}
				i = i + 2; normChanged = true
			else
				out[#out + 1] = it; i = i + 1
			end
		-- "phase <num>" ("phase 1", "phase 2") -> noun "フェーズ<num>"
		elseif w == "phase" and items[i + 1] and items[i + 1].kind == "num" then
			local nv = items[i + 1].formatted or items[i + 1].v
			out[#out + 1] = {
				kind = "word", w = "phase", base = "phase", orig = it.orig,
				entry = { pos = "n", ja = "フェーズ" .. nv },
			}
			i = i + 2; normChanged = true
		-- "cycle <num>" / "arc <num>" (Infinite Archive) -> noun "サイクル<num>" / "アーク<num>"
		elseif (w == "cycle" or w == "arc") and items[i + 1] and items[i + 1].kind == "num" then
			local nv = items[i + 1].formatted or items[i + 1].v
			out[#out + 1] = {
				kind = "word", w = w, base = w, orig = it.orig,
				entry = { pos = "n", ja = (w == "cycle" and "サイクル" or "アーク") .. nv },
			}
			i = i + 2; normChanged = true
		-- "(have|has|had) nothing/something to do with <NP>" -> verb "関係がない/関係がある"
		elseif (w == "have" or w == "has" or w == "had") and (w2 == "nothing" or w2 == "something")
			and W(items[i + 2]) == "to" and W(items[i + 3]) == "do" and W(items[i + 4]) == "with" and i + 5 <= n then
			local isNeg = (w2 == "nothing")
			out[#out + 1] = {
				kind = "word", w = "relate", base = "relate", orig = it.orig,
				infl = (w == "had") and "past" or nil,
				entry = isNeg
					and { pos = "v", ja = "関係がない", class = "i", particle = "と" }
					or { pos = "v", ja = "関係がある", class = "5", particle = "と" },
			}
			i = i + 5; normChanged = true
		-- "anywhere from <num1> to <num2>" -> range det "<num1>〜<num2>の"
		elseif w == "anywhere" and w2 == "from" and i + 4 <= n
			and items[i + 2].kind == "num" and W(items[i + 3]) == "to" and items[i + 4].kind == "num" then
			local n1 = items[i + 2].formatted or items[i + 2].v
			local n2 = items[i + 4].formatted or items[i + 4].v
			out[#out + 1] = {
				kind = "word", w = "several", base = "anywhere from", orig = it.orig,
				entry = { pos = "det", ja = n1 .. "〜" .. n2 .. "の" },
			}
			i = i + 5; normChanged = true
		-- "<num1> in <num2> [runs/pulls/tries/times]" -> "<num2>回に<num1>回" or "<num2>分の<num1>"
		elseif it.kind == "num" and w2 == "in" and i + 2 <= n and items[i + 2].kind == "num" then
			local n1 = it.formatted or it.v
			local n2 = items[i + 2].formatted or items[i + 2].v
			local nw = W(items[i + 3])
			if nw == "runs" or nw == "pulls" or nw == "tries" or nw == "times" or nw == "fights" then
				out[#out + 1] = {
					kind = "word", w = "chance", base = "in_runs", orig = it.orig,
					entry = { pos = "n", ja = n2 .. "回に" .. n1 .. "回" },
				}
				i = i + 4; normChanged = true
			else
				out[#out + 1] = {
					kind = "word", w = "chance", base = "in_ratio", orig = it.orig,
					entry = { pos = "n", ja = n2 .. "分の" .. n1 },
				}
				i = i + 3; normChanged = true
			end
		-- "almost anything/everything/everyone/nothing/..." -> single indefinite NP
		elseif w == "almost" and ({
			anything = "ほとんど何でも", everything = "ほとんどすべて",
			everyone = "ほとんどみんな", everybody = "ほとんどみんな",
			anyone = "ほとんど誰でも", anybody = "ほとんど誰でも",
			nothing = "ほとんど何も", nobody = "ほとんど誰も",
		})[w2 or ""] then
			local m = ({
				anything = "ほとんど何でも", everything = "ほとんどすべて",
				everyone = "ほとんどみんな", everybody = "ほとんどみんな",
				anyone = "ほとんど誰でも", anybody = "ほとんど誰でも",
				nothing = "ほとんど何も", nobody = "ほとんど誰も",
			})[w2]
			out[#out + 1] = {
				kind = "word", w = w2, base = w2, orig = it.orig,
				entry = { pos = "n", ja = m, animate = (w2 == "everyone" or w2 == "everybody" or w2 == "anyone" or w2 == "anybody" or w2 == "nobody") },
			}
			i = i + 2; normChanged = true
		-- "there is/are [a/an] <event/enemy> up" ("there is a dragon up at ...") -> "<event/enemy> is/are up"
		elseif w == "there" and (w2 == "is" or w2 == "are") and i + 2 <= n then
			local det = (W(items[i + 2]) == "a" or W(items[i + 2]) == "an") and 1 or 0
			local subjIdx = i + 2 + det
			local upIdx = subjIdx + 1
			local subjW = W(items[subjIdx]) or ""
			if upIdx <= n and W(items[upIdx]) == "up"
				and ({ dragon = true, dragons = true, boss = true, ["world boss"] = true, wb = true, anchor = true, ["dark anchor"] = true, dolmen = true, harrowstorm = true, vent = true, ["volcanic vent"] = true, geyser = true, portal = true })[subjW] then
				if det == 1 then out[#out + 1] = items[i + 2] end
				out[#out + 1] = items[subjIdx]
				out[#out + 1] = items[i + 1]
				out[#out + 1] = items[upIdx]
				i = upIdx + 1; normChanged = true
			else
				out[#out + 1] = it; i = i + 1
			end
		-- "(i|we|they|you|can|will|should|would|to) raid" -> verb "レイドする/s"
		elseif w == "raid" and i > 1
			and ({ i = true, we = true, they = true, you = true, can = true, will = true, should = true, would = true, ["do"] = true, ["let's"] = true })[W(items[i - 1]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "raid", base = "raid", orig = it.orig,
				entry = { pos = "v", ja = "レイドする", class = "s" },
			}
			i = i + 1; normChanged = true
		-- "(can|could|should|will|would|may|might|must|to|let's) parse" -> verb "火力を計測する/s"
		elseif w == "parse" and i > 1
			and ({ can = true, could = true, should = true, will = true, would = true, may = true, might = true, must = true, to = true, ["let's"] = true, ["do"] = true, does = true, did = true })[W(items[i - 1]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "parse", base = "parse", orig = it.orig,
				entry = { pos = "v", ja = "火力を計測する", class = "s" },
			}
			i = i + 1; normChanged = true
		-- "more than <capable/happy/willing/enough/ready>" -> adv "十分に" + <adj>
		elseif w == "more" and w2 == "than" and i + 2 <= n
			and ({ capable = true, happy = true, willing = true, enough = true, ready = true, glad = true })[W(items[i + 2]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "fully", base = "more than", orig = it.orig,
				entry = { pos = "adv", ja = "十分に" },
			}
			i = i + 2; normChanged = true
		-- "little to no <N>" -> det "ほとんどゼロの"
		elseif w == "little" and w2 == "to" and W(items[i + 2]) == "no" and i + 3 <= n then
			out[#out + 1] = {
				kind = "word", w = "little", base = "little to no", orig = it.orig,
				entry = { pos = "det", ja = "ほとんどゼロの" },
			}
			i = i + 3; normChanged = true
		-- "about <fraction>" ("about one third", "about half", "about a quarter") -> noun "約<fraction>"
		elseif w == "about" and i + 1 <= n and items[i + 1].kind == "word" and items[i + 1].entry and items[i + 1].entry.pos == "n"
			and ({ ["one third"] = true, ["two thirds"] = true, ["one quarter"] = true, ["three quarters"] = true, ["one fourth"] = true, ["three fourths"] = true, ["one fifth"] = true, ["two fifths"] = true, ["three fifths"] = true, ["four fifths"] = true, ["one half"] = true, half = true, quarter = true })[w2 or ""] then
			out[#out + 1] = {
				kind = "word", w = items[i + 1].w, base = items[i + 1].base or items[i + 1].w, orig = it.orig,
				entry = { pos = "n", ja = "約" .. items[i + 1].entry.ja },
			}
			i = i + 2; normChanged = true
		-- "(am|is|are|was|were) on (my|our|your|his|her|their) way to <place>" -> verb "向かっている/1/に"
		elseif ({ am = true, is = true, are = true, was = true, were = true })[w or ""]
			and w2 == "on" and i + 4 <= n
			and ({ my = true, our = true, your = true, his = true, her = true, their = true })[W(items[i + 2]) or ""]
			and W(items[i + 3]) == "way" and W(items[i + 4]) == "to" and i + 5 <= n then
			out[#out + 1] = {
				kind = "word", w = "head", base = "head", orig = it.orig,
				infl = (w == "was" or w == "were") and "past" or nil,
				entry = { pos = "v", ja = "向かっている", class = "1", particle = "に" },
			}
			i = i + 5; normChanged = true
		-- "another <num/numword> <time>" ("another two hours", "another 5 mins") -> "あと<N><unit>"
		elseif w == "another" and i + 2 <= n
			and (items[i + 1].kind == "num" or (T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD and T.Syntax.L.NUMWORD[W(items[i + 1]) or ""]))
			and ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				sec = "秒", secs = "秒", second = "秒", seconds = "秒", day = "日", days = "日", week = "週間", weeks = "週間" })[W(items[i + 2]) or ""] then
			local numMap = T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD or {}
			local nv = (items[i + 1].kind == "num") and (items[i + 1].formatted or items[i + 1].v) or tostring(numMap[W(items[i + 1])])
			local u = ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				sec = "秒", secs = "秒", second = "秒", seconds = "秒", day = "日", days = "日", week = "週間", weeks = "週間" })[W(items[i + 2])]
			out[#out + 1] = {
				kind = "word", w = "time", base = "another_time", orig = it.orig,
				entry = { pos = "n", ja = "あと" .. nv .. u, time = true },
			}
			i = i + 3; normChanged = true
		-- "all of a sudden" -> adv "突然"
		elseif w == "all" and w2 == "of" and W(items[i + 2]) == "a" and W(items[i + 3]) == "sudden" then
			out[#out + 1] = { kind = "word", w = "suddenly", base = "all of a sudden", orig = it.orig, entry = { pos = "adv", ja = "突然" } }
			i = i + 4; normChanged = true
		-- "nothing but <NP>" -> "only" + <NP>
		elseif w == "nothing" and w2 == "but" and i + 2 <= n then
			out[#out + 1] = { kind = "word", w = "only", base = "only", orig = it.orig, entry = { pos = "adv", ja = "だけ" } }
			i = i + 2; normChanged = true
		-- "<num/numword> times <comparative>" ("ten times easier", "3 times faster") -> adv "<N>倍" + <base adj>
		elseif (it.kind == "num" or (T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD and T.Syntax.L.NUMWORD[w or ""]))
			and w2 == "times" and i + 2 <= n and items[i + 2].kind == "word"
			and (items[i + 2].infl == "comparative" or W(items[i + 2]) == "better" or W(items[i + 2]) == "worse") then
			local numMap = T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD or {}
			local nv = (it.kind == "num") and (it.formatted or it.v) or tostring(numMap[w])
			out[#out + 1] = {
				kind = "word", w = "very", base = "N times", orig = it.orig,
				entry = { pos = "adv", ja = nv .. "倍" },
			}
			local baseAdj = {}
			for k2, v2 in pairs(items[i + 2]) do baseAdj[k2] = v2 end
			baseAdj.infl = nil
			out[#out + 1] = baseAdj
			i = i + 3; normChanged = true
		-- "in which" -> "where" (preposition + relative pronoun in formal clauses: "the dungeon in which that set drops")
		elseif w == "in" and w2 == "which" and i > 1 and i + 2 <= n then
			out[#out + 1] = { kind = "word", w = "where", base = "where", orig = "in which", entry = LookupNormal("where") }
			i = i + 2; normChanged = true
		-- "that <hard/fast/bad/much/far/loud/high/low/strong>" (degree adverb "that") -> "so" + word
		elseif w == "that" and i > 1
			and ({ hard = true, fast = true, bad = true, badly = true, much = true, far = true, loud = true, high = true, low = true, strong = true, weak = true, slow = true, slowly = true, expensive = true, cheap = true })[w2 or ""]
			and (i + 2 > n or not (items[i + 2].kind == "word" and items[i + 2].entry and items[i + 2].entry.pos == "n")) then
			out[#out + 1] = { kind = "word", w = "very", base = "that_deg", orig = it.orig, entry = { pos = "adv", ja = "そんなに" } }
			i = i + 1; normChanged = true
		-- "go ahead and <V>" -> adv "そのまま" + <V>
		elseif ((w == "go ahead" and w2 == "and" and i + 2 <= n)
			or (w == "go" and w2 == "ahead" and W(items[i + 2]) == "and" and i + 3 <= n)) then
			local skip = (w == "go ahead") and 2 or 3
			out[#out + 1] = {
				kind = "word", w = "simply", base = "go ahead and", orig = it.orig,
				entry = { pos = "adv", ja = "そのまま" },
			}
			i = i + skip; normChanged = true
		-- "make/made it back" -> verb "戻る/5"
		elseif (w == "make" or w == "made") and w2 == "it" and W(items[i + 2]) == "back" then
			out[#out + 1] = {
				kind = "word", w = "return", base = "return", orig = it.orig,
				infl = (w == "made") and "past" or nil,
				entry = { pos = "v", ja = "戻る", class = "5" },
			}
			i = i + 3; normChanged = true
		-- "(cannot|not|can|could|will|would) make it [tonight/today/tomorrow/on time/...]" -> verb "参加する/s"
		elseif w == "make" and w2 == "it" and i > 1
			and ({ ["not"] = true, can = true, could = true, will = true, would = true, cannot = true })[W(items[i - 1]) or ""]
			and (i + 2 > n or ({ tonight = true, today = true, tomorrow = true, ["on time"] = true, ["in time"] = true, there = true, here = true, ["then"] = true })[W(items[i + 2]) or ""]) then
			out[#out + 1] = {
				kind = "word", w = "attend", base = "attend", orig = it.orig,
				entry = { pos = "v", ja = "参加する", class = "s" },
			}
			i = i + 2; normChanged = true
		-- "make/made it to <place/event>" ("cannot make it to raid") -> "参加する/s/に"
		elseif (w == "make" or w == "made") and w2 == "it" and W(items[i + 2]) == "to" and i + 3 <= n then
			out[#out + 1] = {
				kind = "word", w = "attend", base = "attend", orig = it.orig,
				infl = (w == "made") and "past" or nil,
				entry = { pos = "v", ja = "参加する", class = "s", particle = "に" },
			}
			i = i + 3; normChanged = true
		-- "make/made it into <NP>" ("made it into the top 10") -> "入る/5/に"
		elseif (w == "make" or w == "made") and w2 == "it" and W(items[i + 2]) == "into" and i + 3 <= n then
			out[#out + 1] = {
				kind = "word", w = "enter", base = "enter", orig = it.orig,
				infl = (w == "made") and "past" or nil,
				entry = { pos = "v", ja = "入る", class = "5", particle = "に" },
			}
			i = i + 3; normChanged = true
		-- "top <num>" ("the top 10", "top 3") -> noun "トップ<num>"
		elseif w == "top" and items[i + 1] and items[i + 1].kind == "num" then
			local nv = items[i + 1].formatted or items[i + 1].v
			out[#out + 1] = {
				kind = "word", w = "top", base = "top", orig = it.orig,
				entry = { pos = "n", ja = "トップ" .. nv },
			}
			i = i + 2; normChanged = true
		-- "every other <unit>" ("every other pull", "every other day") -> adv "1<unit>おきに"
		elseif w == "every" and w2 == "other" and i + 2 <= n and ({
			day = "日", week = "週間", hour = "時間", minute = "分",
			pull = "プル", run = "回", round = "ラウンド", time = "回", patch = "パッチ",
		})[W(items[i + 2]) or ""] then
			local u = ({
				day = "日", week = "週間", hour = "時間", minute = "分",
				pull = "プル", run = "回", round = "ラウンド", time = "回", patch = "パッチ",
			})[W(items[i + 2])]
			out[#out + 1] = {
				kind = "word", w = "regularly", base = "every other", orig = it.orig,
				entry = { pos = "adv", ja = "1" .. u .. "おきに" },
			}
			i = i + 3; normChanged = true
		-- "<num1> out of <num2> [people/players/members]" -> "<num2>人中<num1>人" or "<num2>のうち<num1>"
		elseif ((it.kind == "num") or (T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD and T.Syntax.L.NUMWORD[w or ""]))
			and ((w2 == "out of" and i + 2 <= n) or (w2 == "out" and W(items[i + 2]) == "of" and i + 3 <= n)) then
			local numMap = T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD or {}
			local n1 = (it.kind == "num") and (it.formatted or it.v) or tostring(numMap[w])
			local idx2 = (w2 == "out of") and (i + 2) or (i + 3)
			local it2 = items[idx2]
			local w2n = W(it2)
			local n2 = it2 and ((it2.kind == "num") and (it2.formatted or it2.v) or (w2n and numMap[w2n] and tostring(numMap[w2n])))
			if n1 and n2 then
				local nextIt = items[idx2 + 1]
				local nw = W(nextIt)
				if nw == "people" or nw == "players" or nw == "members" or nw == "guildies" or nw == "friends" then
					out[#out + 1] = {
						kind = "word", w = "people", base = "people", orig = it.orig,
						entry = { pos = "n", ja = n2 .. "人中" .. n1 .. "人", animate = true },
					}
					i = idx2 + 2; normChanged = true
				else
					out[#out + 1] = {
						kind = "word", w = "fraction", base = "fraction", orig = it.orig,
						entry = { pos = "n", ja = n2 .. "のうち" .. n1 },
					}
					i = idx2 + 1; normChanged = true
				end
			else
				out[#out + 1] = it; i = i + 1
			end
		-- "what is/was <adj>" mid-clause ("play what is fun", "do what is best") -> noun "<adj>もの"
		elseif i > 1 and w == "what" and (w2 == "is" or w2 == "was") and i + 2 <= n
			and items[i + 2].kind == "word" and items[i + 2].entry
			and (items[i + 2].entry.pos == "a" or (items[i + 2].entry.alts and items[i + 2].entry.alts.a)) then
			local ae = items[i + 2].entry.pos == "a" and items[i + 2].entry or items[i + 2].entry.alts.a
			local adjJa = T.Syntax and T.Syntax.AttributiveAdjective and T.Syntax.AttributiveAdjective(ae, items[i + 2].infl) or ae.ja
			out[#out + 1] = {
				kind = "word", w = "thing", base = "what is adj", orig = it.orig,
				entry = { pos = "n", ja = adjJa .. "もの" },
			}
			i = i + 3; normChanged = true
		-- "how much <NP> goes/go for" -> "how much <NP> costs/cost"
		elseif (w == "goes" or w == "go") and w2 == "for" and i + 1 == n then
			local hasHowMuch = false
			for m = 1, #out do
				if W(out[m]) == "how much" or (W(out[m]) == "how" and W(out[m + 1]) == "much") then hasHowMuch = true break end
			end
			if hasHowMuch then
				local ce = LookupNormal("cost")
				out[#out + 1] = {
					kind = "word", w = w == "goes" and "costs" or "cost", base = "cost", orig = it.orig,
					infl = w == "goes" and "third" or nil,
					entry = ce,
				}
				i = i + 2; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- "a while" (not preceded by "for"/"in") -> noun "しばらくの時間" ("it took me a while to ...")
		elseif w == "a" and w2 == "while" and not (#out >= 1 and (W(out[#out]) == "for" or W(out[#out]) == "in")) then
			out[#out + 1] = {
				kind = "word", w = "while_time", base = "a while", orig = it.orig .. " while",
				entry = { pos = "n", ja = "しばらくの時間", time = true },
			}
			i = i + 2; normChanged = true
		-- "<be> willing to <V>" ("I am willing to pay ...") -> adv "喜んで" + <V>
		elseif (w == "am" or w == "is" or w == "are" or w == "was" or w == "were")
			and w2 == "willing" and W(items[i + 2]) == "to" and i + 3 <= n then
			out[#out + 1] = {
				kind = "word", w = "gladly", base = "willing to", orig = "willing to",
				entry = { pos = "adv", ja = "喜んで" },
			}
			i = i + 3; normChanged = true
		-- "<be> down to <V>" ("I am down to tank or heal", "I'm down to run it") -> adv "喜んで" + <V>
		elseif (w == "am" or w == "is" or w == "are" or w == "was" or w == "were")
			and w2 == "down" and W(items[i + 2]) == "to" and i + 3 <= n
			and items[i + 3].kind == "word" and items[i + 3].entry
			and (items[i + 3].entry.pos == "v" or (items[i + 3].entry.alts and items[i + 3].entry.alts.v)
				or W(items[i + 3]) == "tank" or W(items[i + 3]) == "heal" or W(items[i + 3]) == "dps") then
			out[#out + 1] = {
				kind = "word", w = "gladly", base = "down to", orig = "down to",
				entry = { pos = "adv", ja = "喜んで" },
			}
			i = i + 3; normChanged = true
		-- "cut/cutting it [really|very|super|pretty|too|so] close" -> adj "ギリギリ" (after copula) or verb "ギリギリになる"
		elseif (w == "cutting" or w == "cut") and w2 == "it" and i + 2 <= n
			and (W(items[i + 2]) == "close"
				or (i + 3 <= n and W(items[i + 3]) == "close"
					and ({ really = true, very = true, super = true, pretty = true, too = true, so = true })[W(items[i + 2]) or ""])) then
			local hasInt = W(items[i + 2]) ~= "close"
			local afterBe = #out >= 1 and ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true })[W(out[#out]) or ""]
			if hasInt then
				out[#out + 1] = items[i + 2]
			end
			if afterBe then
				out[#out + 1] = {
					kind = "word", w = "close_call_adj", base = "cut it close", orig = "cutting it close",
					entry = { pos = "a", ja = "ギリギリ", class = "na" },
				}
			else
				out[#out + 1] = {
					kind = "word", w = (w == "cut") and "cut_close_past" or "cut_close",
					base = "cut it close", orig = it.orig,
					infl = (w == "cut") and "past" or nil,
					entry = { pos = "v", ja = "ギリギリになる", class = "5" },
				}
			end
			i = i + (hasInt and 4 or 3); normChanged = true
		-- "interrupt/bash/stop/cancel [the/that/his/its/boss] channel" -> noun "詠唱" (preserves "chat/zone channel")
		elseif w == "channel" and not (T.userLexicon and T.userLexicon["channel"])
			and ((#out >= 1 and ({ interrupt = true, interrupted = true, bash = true, bashed = true, stop = true, cancel = true })[W(out[#out]) or ""])
				or (#out >= 2 and ({ interrupt = true, interrupted = true, bash = true, bashed = true, stop = true, cancel = true })[W(out[#out - 1]) or ""])
				or (#out >= 3 and ({ interrupt = true, interrupted = true, bash = true, bashed = true, stop = true, cancel = true })[W(out[#out - 2]) or ""])) then
			out[#out + 1] = {
				kind = "word", w = "channel", base = "channel", orig = it.orig,
				entry = { pos = "n", ja = "詠唱" },
			}
			i = i + 1; normChanged = true
		-- "send/sent/sending/mail/mailed <short NP> [right] back" ("send the gear right back") -> "[すぐに] 送り返す <NP>"
		elseif (w == "send" or w == "sent" or w == "sending" or w == "mail" or w == "mailed") and i + 2 <= n then
			local backIdx, hasRight
			for j = i + 2, math.min(n, i + 6) do
				if W(items[j]) == "back" then
					backIdx = j
					hasRight = (j > i + 2 and W(items[j - 1]) == "right")
					break
				end
				if W(items[j]) == "and" or W(items[j]) == "but" or W(items[j]) == "or" or items[j].kind == "punct" then
					break
				end
			end
			if backIdx then
				local vInfl = (w == "sent" or w == "mailed") and "past" or (w == "sending" and "ing" or nil)
				if hasRight then
					out[#out + 1] = {
						kind = "word", w = "immediately", base = "right back", orig = "right",
						entry = { pos = "adv", ja = "すぐに" },
					}
				end
				out[#out + 1] = {
					kind = "word", w = "send_back", base = "send back", orig = it.orig, infl = vInfl,
					entry = { pos = "v", ja = "送り返す", class = "5", particle = "を" },
				}
				local npEnd = hasRight and (backIdx - 2) or (backIdx - 1)
				for j = i + 1, npEnd do
					out[#out + 1] = items[j]
				end
				i = backIdx + 1; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- Attributive "<det> golded/purped <noun>" ("a golded inferno staff") -> det "金強化された/紫強化された"
		-- Preserves verbal "golded out", "be golded", "get this weapon golded".
		elseif (w == "golded" or w == "purped") and i < n and #out >= 1
			and ({ a = true, an = true, the = true, my = true, your = true, our = true, his = true, her = true, their = true, this = true, that = true, these = true, those = true, some = true })[W(out[#out]) or ""]
			and items[i + 1].kind == "word" and items[i + 1].entry and items[i + 1].entry.pos == "n" then
			out[#out + 1] = {
				kind = "word", w = w, base = w, orig = it.orig,
				entry = { pos = "det", ja = (w == "golded") and "金強化された" or "紫強化された" },
			}
			i = i + 1; normChanged = true
		-- "let me get <pron/det> <pp>" ("let me get that crafted for you") -> "let me <baseV> <pron/det>"
		elseif w == "let" and w2 == "me" and W(items[i + 2]) == "get" and i + 4 <= n
			and ({ that = true, this = true, it = true, them = true })[W(items[i + 3]) or ""]
			and items[i + 4].kind == "word"
			and (items[i + 4].infl == "ed" or items[i + 4].infl == "past" or items[i + 4].infl == "pp")
			and T.As(T.Lookup(items[i + 4].base or items[i + 4].w or ""), "v") then
			local baseW = items[i + 4].base or items[i + 4].w
			local vEntry = T.As(T.Lookup(baseW), "v")
			out[#out + 1] = it
			out[#out + 1] = items[i + 1]
			out[#out + 1] = {
				kind = "word", w = baseW, base = baseW, orig = items[i + 4].orig,
				entry = vEntry,
			}
			out[#out + 1] = items[i + 3]
			i = i + 5; normChanged = true
		-- Intransitive "<bid/bids/poll/signup/signups/auction/window> close/closes" -> verb "締め切られる" (preserves "raffle closes" -> "閉まります")
		elseif (w == "close" or w == "closes") and #out >= 1
			and ({ bid = true, bids = true, ["guild trader bid"] = true, ["guild trader bids"] = true,
				auction = true, poll = true, signup = true, signups = true, ["sign ups"] = true, ["sign-ups"] = true,
				registration = true, window = true })[W(out[#out]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "close_deadline", base = "close", orig = it.orig,
				entry = { pos = "v", ja = "締め切られる", class = "1" },
			}
			i = i + 1; normChanged = true
		-- Affirmative "drop block" ("Everyone drop block after ...") -> "ブロックを解除する" (preserves "don't drop block" -> "ブロックを切らさないでください")
		elseif w == "drop" and w2 == "block"
			and not (#out >= 1 and ({ ["not"] = true, never = true, dont = true })[W(out[#out]) or ""]) then
			out[#out + 1] = {
				kind = "word", w = "drop_block", base = "drop block", orig = it.orig .. " block",
				entry = { pos = "v", ja = "ブロックを解除する", class = "s" },
			}
			i = i + 2; normChanged = true
		-- "turn <it/him/her/boss/the boss> away [from <NP>]" -> "向きをそらす <obj>"
		elseif (w == "turn" or w == "turns" or w == "turned" or w == "turning") and i + 2 <= n then
			local awayIdx
			if W(items[i + 2]) == "away" and ({ it = true, him = true, her = true, them = true, boss = true, add = true, adds = true })[w2 or ""] then
				awayIdx = i + 2
			elseif i + 3 <= n and w2 == "the" and W(items[i + 3]) == "away" and ({ boss = true, add = true, adds = true })[W(items[i + 2]) or ""] then
				awayIdx = i + 3
			end
			if awayIdx then
				local vInfl = (w == "turned") and "past" or (w == "turning" and "ing" or nil)
				out[#out + 1] = {
					kind = "word", w = "turn_away", base = "turn away", orig = it.orig, infl = vInfl,
					entry = { pos = "v", ja = "向きをそらす", class = "5", particle = "の" },
				}
				for j = i + 1, awayIdx - 1 do
					out[#out + 1] = items[j]
				end
				i = awayIdx + 1; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- Leading "Never <past/pp verb>" ("Never said he was", "never tried for a cyro one") -> subject-dropped "I never <past>" (not negative imperative)
		elseif i == 1 and w == "never" and i < n and items[2].kind == "word"
			and (items[2].infl == "past" or items[2].infl == "ed" or items[2].infl == "pp") then
			out[#out + 1] = { kind = "word", w = "i", base = "i", orig = "I", entry = LookupNormal("i") }
			if items[2].infl == "pp" and ({ seen = true, been = true, done = true, heard = true, gone = true, taken = true, given = true, eaten = true, known = true })[w2 or ""] then
				out[#out + 1] = { kind = "word", w = "have", base = "have", orig = "have", entry = LookupNormal("have") }
			end
			out[#out + 1] = it
			i = i + 1; normChanged = true
		-- Elliptical clause-final "<subj> was/is/were/are" after reporting verb ("Never said he was") -> append predicate "そう"
		elseif i == n and (w == "was" or w == "were" or w == "is" or w == "are") and #out >= 2
			and ({ he = true, she = true, it = true, they = true, we = true, you = true, i = true })[W(out[#out]) or ""]
			and ({ said = true, say = true, says = true, thought = true, think = true, thinks = true, knew = true, know = true, hoped = true, hope = true, bet = true, guess = true, guessed = true, told = true })[W(out[#out - 1]) or ""] then
			out[#out + 1] = it
			out[#out + 1] = {
				kind = "word", w = "so_pred", base = "so", orig = "so",
				entry = { pos = "a", ja = "そう", class = "na" },
			}
			i = i + 1; normChanged = true
		-- Colloquial copula drop: "<he|she|they|we|you|it> not <...>" / "<he|she|they|we|you> <a|an> <NP>" ("He not a bad player", "he a Dk")
		-- Only at clause start (or after conjunction) and never before "not to <V>" ("we need you not to attack").
		elseif ({ he = true, she = true, it = true, they = true, we = true, you = true })[w or ""]
			and (#out == 0 or ({ plus = true, ["and"] = true, but = true, so = true, because = true, that = true, ["if"] = true, when = true })[W(out[#out]) or ""])
			and ((w2 == "not" and i + 2 <= n and W(items[i + 2]) ~= "to")
				or ((w2 == "a" or w2 == "an") and i + 2 <= n)) then
			local beW = (w == "he" or w == "she" or w == "it") and "is" or "are"
			out[#out + 1] = it
			out[#out + 1] = { kind = "word", w = beW, base = "be", orig = beW, entry = T.Exact(beW) }
			i = i + 1; normChanged = true
		-- Text-speak "2" -> "to" after motion/direction verbs ("come 2 ram pls", "go 2 chal", "port 2 ash", "omw 2 chal fd")
		elseif it.kind == "num" and it.v == "2" and i < n and #out >= 1
			and ({ come = true, coming = true, came = true, go = true, going = true, went = true, port = true, porting = true, tp = true,
				omw = true, head = true, heading = true, run = true, running = true, ride = true, riding = true, back = true, move = true, moving = true,
				push = true, pushing = true, close = true, next = true, talk = true, whisper = true, way = true, welcome = true,
				shoutout = true, ["shout out"] = true, trying = true, try = true, want = true, wanted = true })[W(out[#out]) or ""]
			and items[i + 1].kind == "word"
			and not ({ min = true, mins = true, minute = true, minutes = true, sec = true, secs = true, second = true, seconds = true,
				hr = true, hrs = true, hour = true, hours = true, day = true, days = true, week = true, weeks = true,
				pull = true, pulls = true, run = true, runs = true, more = true, dps = true, dd = true, dds = true,
				tank = true, tanks = true, healer = true, healers = true, people = true, spot = true, spots = true,
				slot = true, slots = true, stack = true, stacks = true, group = true, groups = true, bar = true, bars = true, times = true })[w2 or ""] then
			out[#out + 1] = { kind = "word", w = "to", base = "to", orig = "2" }
			i = i + 1; normChanged = true
		-- "still" before locative preposition/state ("Is Drip still at brin") -> adverb "まだ" (never adj "静か")
		elseif w == "still" and i < n and not (T.userLexicon and T.userLexicon.still)
			and ({ at = true, ["in"] = true, on = true, here = true, there = true, up = true, down = true, out = true,
				inside = true, outside = true, near = true, around = true, by = true, with = true, under = true, over = true,
				off = true, away = true, open = true, alive = true, lit = true, broken = true, bugged = true, full = true,
				working = true, waiting = true, loading = true, lagging = true, going = true, running = true, pushing = true, fighting = true })[w2 or ""] then
			out[#out + 1] = {
				kind = "word", w = "still", base = "still", orig = it.orig,
				entry = { pos = "adv", ja = "まだ" },
			}
			i = i + 1; normChanged = true
		-- "<subj/modal> log" ("when I log") -> verb "ログインする/s" (preserves noun "戦闘ログ" elsewhere)
		elseif w == "log" and not (T.userLexicon and T.userLexicon.log)
			and not ({ ["in"] = true, on = true, off = true, out = true })[w2 or ""]
			and #out >= 1 and ({ i = true, you = true, we = true, they = true, he = true, she = true,
				will = true, would = true, can = true, could = true, should = true, to = true })[W(out[#out]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "log_in_v", base = "log", orig = it.orig,
				entry = { pos = "v", ja = "ログインする", class = "s" },
			}
			i = i + 1; normChanged = true
		-- "<modal/to> dmg" ("I can dmg") -> verb "ダメージを与える/1" (preserves noun "ダメージ" elsewhere)
		elseif w == "dmg" and not (T.userLexicon and T.userLexicon.dmg)
			and #out >= 1 and ({ can = true, could = true, will = true, would = true, should = true, to = true })[W(out[#out]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "dmg_v", base = "dmg", orig = it.orig,
				entry = { pos = "v", ja = "ダメージを与える", class = "1" },
			}
			i = i + 1; normChanged = true
		-- Adverbial "a ton" (not followed by "of") ("everyone improved a ton") -> adv "大幅に"
		elseif w == "a" and w2 == "ton" and W(items[i + 2]) ~= "of" then
			out[#out + 1] = {
				kind = "word", w = "greatly", base = "a ton", orig = "a ton",
				entry = { pos = "adv", ja = "大幅に" },
			}
			i = i + 2; normChanged = true
		-- "<non-person> looks/sounds sick" ("Your outfit looks sick!") -> "かっこいい" (not "具合が悪い")
		elseif w == "sick" and #out >= 1 and not (T.userLexicon and T.userLexicon.sick)
			and ({ look = true, looks = true, looked = true, looking = true, sound = true, sounds = true })[W(out[#out]) or ""]
			and not (#out >= 2 and ({ i = true, you = true, he = true, she = true, they = true, we = true })[W(out[#out - 1]) or ""]) then
			out[#out + 1] = {
				kind = "word", w = "cool", base = "sick", orig = it.orig,
				entry = { pos = "a", ja = "かっこいい", class = "i" },
			}
			i = i + 1; normChanged = true
		-- "need reps [on/at <place>]" -> force "reps" to noun "修理" (not verb "修理する")
		elseif (w == "reps" or w == "rep") and #out >= 1 and ({ need = true, needs = true, needed = true, want = true })[W(out[#out]) or ""] then
			out[#out + 1] = {
				kind = "word", w = "repairs_n", base = "reps", orig = it.orig,
				entry = { pos = "n", ja = "修理" },
			}
			i = i + 1; normChanged = true
		-- Cyrodiil "<keep/place> clear" ("chal clear", "ash inner clear") -> "<keep> is 安全/na" (not verb "クリアする")
		elseif w == "clear" and i == n and #out >= 1 and out[#out].kind == "word" and out[#out].entry and out[#out].entry.pos == "n"
			and out[#out].entry.ja and (out[#out].entry.ja:sub(-3) == "砦" or out[#out].entry.ja:sub(-6) == "基地" or out[#out].entry.ja:sub(-9) == "前哨地" or out[#out].entry.ja:sub(-6) == "内門" or out[#out].entry.ja:sub(-6) == "正門" or out[#out].entry.ja:sub(-6) == "裏門") then
			out[#out + 1] = { kind = "word", w = "is", base = "be", orig = "is", entry = T.Exact("is") }
			out[#out + 1] = {
				kind = "word", w = "safe", base = "clear", orig = it.orig,
				entry = { pos = "a", ja = "安全", class = "na" },
			}
			i = i + 1; normChanged = true
		-- Cyrodiil "<keep> rss" ("im at roe rss") -> "<keep>の資源拠点" (place noun)
		elseif w2 == "rss" and it.kind == "word" and it.entry and it.entry.pos == "n" and it.entry.ja
			and (it.entry.ja:sub(-3) == "砦" or it.entry.ja:sub(-6) == "基地" or it.entry.ja:sub(-9) == "前哨地") then
			out[#out + 1] = {
				kind = "word", w = (w or "") .. "_rss", base = (w or "") .. " rss", orig = it.orig .. " rss",
				entry = { pos = "n", ja = it.entry.ja .. "の資源拠点", place = true },
			}
			i = i + 2; normChanged = true
		-- "<be> <almost|nearly|completely|totally> out of <NP>" ("I am almost out of soul gems") -> "<adv> 切らしている/1/を <NP>"
		-- Preserves bare "<be> out of <NP>" (handled by Syntax as "尽きている").
		elseif (w == "am" or w == "is" or w == "are" or w == "was" or w == "were") and i + 3 <= n
			and ({ almost = true, nearly = true, completely = true, totally = true })[w2 or ""] then
			local nextIdx
			local EXCL_OUT = { the = true, here = true, there = true, range = true, combat = true, date = true, luck = true, order = true, curiosity = true, stock = true, control = true, touch = true, place = true, time = true, mana = true, stamina = true, magicka = true, stam = true, mag = true }
			if W(items[i + 2]) == "out of" and i + 3 <= n and not EXCL_OUT[W(items[i + 3]) or ""] then
				nextIdx = i + 3
			elseif W(items[i + 2]) == "out" and W(items[i + 3]) == "of" and i + 4 <= n and not EXCL_OUT[W(items[i + 4]) or ""] then
				nextIdx = i + 4
			end
			if nextIdx then
				out[#out + 1] = items[i + 1]
				out[#out + 1] = {
					kind = "word", w = "run_out_state", base = "out of", orig = "out of",
					infl = (w == "was" or w == "were") and "past" or nil,
					entry = { pos = "v", ja = "切らしている", class = "1", particle = "を" },
				}
				i = nextIdx; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- "<be> [adv] getting <pp>" ("it is definitely getting nerfed") -> passive verb "<ppされる>" (prevents "弱体化を手に入れています")
		elseif w == "getting" and i < n and items[i + 1].kind == "word"
			and ({ nerfed = "弱体化される", buffed = "強化される", fixed = "修正される", patched = "修正される",
				reworked = "リワークされる", kicked = "キックされる", banned = "BANされる",
				farmed = "狩られる", camped = "待ち伏せされる", zerged = "大集団に潰される", carried = "キャリーされる",
				deleted = "削除される", gutted = "徹底的に弱体化される" })[W(items[i + 1]) or ""] then
			local passJa = ({ nerfed = "弱体化される", buffed = "強化される", fixed = "修正される", patched = "修正される",
				reworked = "リワークされる", kicked = "キックされる", banned = "BANされる",
				farmed = "狩られる", camped = "待ち伏せされる", zerged = "大集団に潰される", carried = "キャリーされる",
				deleted = "削除される", gutted = "徹底的に弱体化される" })[W(items[i + 1])]
			local vInfl
			-- Drop preceding copula (allowing 1 intervening adverb like "definitely")
			if #out >= 1 and ({ am = true, is = true, are = true, was = true, were = true })[W(out[#out]) or ""] then
				local bw = W(table.remove(out))
				if bw == "was" or bw == "were" then vInfl = "past" end
			elseif #out >= 2 and ({ am = true, is = true, are = true, was = true, were = true })[W(out[#out - 1]) or ""] then
				local bw = W(table.remove(out, #out - 1))
				if bw == "was" or bw == "were" then vInfl = "past" end
			end
			out[#out + 1] = {
				kind = "word", w = "passive_get_" .. W(items[i + 1]), base = "get " .. W(items[i + 1]),
				orig = it.orig .. " " .. items[i + 1].orig, infl = vInfl,
				entry = { pos = "v", ja = passJa, class = "1" },
			}
			i = i + 2; normChanged = true
		-- "can/could not help but <V...>" ("I cannot help but laugh") -> adv "思わず" + <V...>
		elseif (w == "can" or w == "could") and w2 == "not" and W(items[i + 2]) == "help" and W(items[i + 3]) == "but" and i + 4 <= n then
			out[#out + 1] = {
				kind = "word", w = "always", base = "cannot help but", orig = "cannot help but",
				entry = { pos = "adv", ja = "思わず" },
			}
			if w == "could" and items[i + 4].kind == "word" then
				local copy = {}
				for k, v in pairs(items[i + 4]) do copy[k] = v end
				copy.infl = "past"
				out[#out + 1] = copy
				i = i + 5; normChanged = true
			else
				i = i + 4; normChanged = true
			end
		-- "heal <NP> to full" ("heal the person inside the ice tomb to full") -> "全回復させる/1/を <NP>"
		elseif (w == "heal" or w == "heals" or w == "healed" or w == "healing") and i + 3 <= n then
			local toFullIdx
			for j = i + 2, math.min(n - 1, i + 9) do
				if W(items[j]) == "to" and W(items[j + 1]) == "full" then
					toFullIdx = j; break
				end
				if W(items[j]) == "and" or W(items[j]) == "but" or W(items[j]) == "or" or items[j].kind == "punct" then
					break
				end
			end
			if toFullIdx then
				local vInfl = (w == "healed") and "past" or (w == "healing" and "ing" or nil)
				out[#out + 1] = {
					kind = "word", w = "heal_full", base = "heal to full", orig = it.orig, infl = vInfl,
					entry = { pos = "v", ja = "全回復させる", class = "1", particle = "を" },
				}
				for j = i + 1, toFullIdx - 1 do
					out[#out + 1] = items[j]
				end
				i = toFullIdx + 2; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- "give <pron/everyone/us/me> a heads up" -> verb "事前に知らせる/1/に" + <recipient>
		elseif (w == "give" or w == "gives" or w == "gave" or w == "giving") and i + 3 <= n
			and ({ me = true, us = true, him = true, her = true, them = true, you = true, everyone = true, group = true })[w2 or ""]
			and W(items[i + 2]) == "a"
			and (W(items[i + 3]) == "heads up" or (i + 4 <= n and W(items[i + 3]) == "heads" and W(items[i + 4]) == "up")) then
			local vInfl = (w == "gave") and "past" or (w == "giving" and "ing" or nil)
			out[#out + 1] = {
				kind = "word", w = "heads_up_v", base = "give a heads up", orig = it.orig, infl = vInfl,
				entry = { pos = "v", ja = "事前に知らせる", class = "1", particle = "に" },
			}
			out[#out + 1] = items[i + 1]
			i = i + ((W(items[i + 3]) == "heads up") and 4 or 5); normChanged = true
		-- "get/got/getting booted" ("I got booted to the login screen") -> verb "追い出される/1"
		elseif (w == "get" or w == "gets" or w == "got" or w == "getting") and w2 == "booted" then
			local vInfl = (w == "got") and "past" or (w == "getting" and "ing" or nil)
			out[#out + 1] = {
				kind = "word", w = "get_booted", base = "get booted", orig = it.orig .. " booted", infl = vInfl,
				entry = { pos = "v", ja = "追い出される", class = "1" },
			}
			i = i + 2; normChanged = true
		-- "get <short non-enemy NP> down" ("get this weaving rhythm down", "get the rotation down") -> "master <NP>"
		elseif (w == "get" or w == "gets" or w == "got" or w == "getting") and i + 2 <= n then
			local downIdx
			local blocked = false
			for j = i + 1, math.min(n, i + 5) do
				local jw = W(items[j])
				if jw == "down" and j > i + 1
					and (j == n or W(items[j + 1]) == "and" or W(items[j + 1]) == "but" or W(items[j + 1]) == "yet" or items[j + 1].kind == "punct") then
					downIdx = j; break
				end
				if not jw or ({ boss = true, adds = true, add = true, mob = true, mobs = true, enemy = true, enemies = true,
					him = true, her = true, them = true, hp = true, health = true, wall = true, door = true, gate = true, keep = true,
					to = true, in_ = true, on = true, at = true, from = true, with = true })[jw] then
					blocked = true; break
				end
			end
			if downIdx and not blocked then
				local vInfl = (w == "got") and "past" or (w == "getting" and "ing" or nil)
				out[#out + 1] = {
					kind = "word", w = "master", base = "master", orig = it.orig, infl = vInfl,
					entry = { pos = "v", ja = "マスターする", class = "s", particle = "を" },
				}
				for j = i + 1, downIdx - 1 do
					out[#out + 1] = items[j]
				end
				i = downIdx + 1; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- "go grab <X>" ("gonna go grab dinner") -> "grab <X>"
		elseif w == "go" and w2 == "grab" and i + 2 <= n then
			i = i + 1; normChanged = true
		-- "<idk/know/wonder> y <clause>" ("idk y my game keeps crashing") -> "why"
		elseif w == "y" and #out >= 1 and (W(out[#out]) == "know" or W(out[#out]) == "idk" or W(out[#out]) == "wonder") and i < n then
			out[#out + 1] = {
				kind = "word", w = "why", base = "why", orig = it.orig,
				entry = LookupNormal("why"),
			}
			i = i + 1; normChanged = true
		-- "not much of a/an <N>" ("not much of a tank") -> "not" + det "たいした"
		elseif w == "not" and w2 == "much" and W(items[i + 2]) == "of" and (W(items[i + 3]) == "a" or W(items[i + 3]) == "an") and i + 4 <= n then
			out[#out + 1] = it
			out[#out + 1] = {
				kind = "word", w = "great", base = "much of a", orig = "much of a",
				entry = { pos = "det", ja = "たいした" },
			}
			i = i + 4; normChanged = true
		-- "so <early/late/fast/soon/quickly/far/long/hard>" (not after copula/link verb) -> adv "そんなに<adv>"
		elseif w == "so" and i < n and ({ early = "早く", late = "遅く", fast = "速く", soon = "早く",
			quickly = "速く", far = "遠く", long = "長く", hard = "強く" })[w2 or ""]
			and not (w2 == "far" and #out == 0)
			and not (#out >= 1 and ({ am = true, is = true, are = true, was = true, were = true, be = true, been = true,
				feel = true, feels = true, felt = true, look = true, looks = true, seem = true, seems = true,
				get = true, gets = true, got = true, getting = true })[W(out[#out]) or ""]) then
			local advJa = ({ early = "早く", late = "遅く", fast = "速く", soon = "早く",
				quickly = "速く", far = "遠く", long = "長く", hard = "強く" })[w2]
			out[#out + 1] = {
				kind = "word", w = "very_" .. w2, base = "so " .. w2, orig = "so " .. w2,
				entry = { pos = "adv", ja = "そんなに" .. advJa },
			}
			i = i + 2; normChanged = true
		-- "by no means" -> "not" + adv "決して" (ensures copular & verbal negation alike)
		elseif w == "by no means" and i < n then
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			out[#out + 1] = { kind = "word", w = "never_emph", base = "by no means", orig = it.orig, entry = { pos = "adv", ja = "決して" } }
			i = i + 1; normChanged = true
		-- "right at <num> [percent]" ("start right at 8" -> "ちょうど8時に"; "right at 5 percent" -> "ちょうど5パーセントで")
		elseif w == "right" and w2 == "at" and i + 2 <= n and items[i + 2].kind == "num" then
			local w3 = W(items[i + 3])
			if w3 == "percent" or w3 == "pct" then
				out[#out + 1] = {
					kind = "word", w = "exact_pct", base = "right at percent", orig = "right at " .. items[i + 2].v .. " percent",
					entry = { pos = "adv", ja = "ちょうど" .. items[i + 2].v .. "パーセントで" },
				}
				i = i + 4; normChanged = true
			elseif (tonumber(items[i + 2].v) or 99) <= 24 and w3 ~= "hp" and w3 ~= "health" and w3 ~= "stacks" then
				out[#out + 1] = {
					kind = "word", w = "exact_time", base = "right at", orig = "right at " .. items[i + 2].v,
					entry = { pos = "adv", ja = "ちょうど" .. items[i + 2].v .. "時に" },
				}
				i = i + 3; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- "<num> +" ("999+" ping) -> single num/noun "999+" (prevents "+" becoming multiplier "×"; preserves "CP 600+")
		elseif it.kind == "num" and i < n and items[i + 1].kind == "raw" and items[i + 1].v == "+"
			and not (#out >= 1 and ({ cp = true, level = true, lvl = true })[W(out[#out]) or ""]) then
			out[#out + 1] = {
				kind = "word", w = it.v .. "+", base = it.v .. "+", orig = it.v .. "+",
				entry = { pos = "n", ja = it.v .. "+" },
			}
			i = i + 2; normChanged = true
		-- "finally/just/already hit <num>k / CP <num>" ("I finally hit 120k", "Just hit CP 1000 today") -> past tense "hit"
		elseif w == "hit" and i < n and #out >= 1
			and ({ finally = true, just = true, already = true })[W(out[#out]) or ""]
			and ((items[i + 1].orig and items[i + 1].orig:match("^%d+%.?%d*[kK]$"))
				or W(items[i + 1]) == "cp" or W(items[i + 1]) == "level" or W(items[i + 1]) == "lvl") then
			local copy = {}
			for k, v in pairs(it) do copy[k] = v end
			copy.infl = "past"
			out[#out + 1] = copy
			i = i + 1; normChanged = true
		-- "<num> <time_unit> later/earlier" ("30 minutes later", "1 hour earlier") -> adv "30分後に" / "1時間早く"
		elseif it.kind == "num" and i + 2 <= n
			and ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日", week = "週間", weeks = "週間" })[w2 or ""]
			and (W(items[i + 2]) == "later" or W(items[i + 2]) == "earlier") then
			local uJa = ({ min = "分", mins = "分", minute = "分", minutes = "分", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日", week = "週間", weeks = "週間" })[w2]
			local suf = W(items[i + 2]) == "later" and "後に" or "早く"
			out[#out + 1] = {
				kind = "word", w = "shift_time", base = "time " .. W(items[i + 2]), orig = it.v .. " " .. w2,
				entry = { pos = "adv", ja = (it.formatted or it.v) .. uJa .. suf },
			}
			i = i + 3; normChanged = true
		-- "would you be interested in ..." -> "are you interested in ..."
		elseif i == 1 and w == "would" and w2 == "you" and W(items[i + 2]) == "be" and W(items[i + 3]) == "interested" then
			out[#out + 1] = { kind = "word", w = "are", base = "are", orig = "are", entry = LookupNormal("are") }
			out[#out + 1] = items[i + 1]
			i = i + 3; normChanged = true
		-- "let us <V>" at clause start -> "let's <V>"
		elseif i == 1 and w == "let" and w2 == "us" and i + 2 <= n then
			out[#out + 1] = {
				kind = "word", w = "let's", base = "let's", orig = it.orig,
				entry = LookupNormal("let's"),
			}
			i = i + 2; normChanged = true
		-- "<price> total" ("50k total") / "<price> each" ("35k each") -> "合計50k" / "各35k"
		elseif items[i].kind == "word" and (items[i].orig or ""):match("^[0-9]+[kKmMgG]$") and (w2 == "total" or w2 == "each") then
			local pref = w2 == "total" and "合計" or "各"
			out[#out + 1] = {
				kind = "word", w = "total_price", base = w2, orig = it.orig,
				entry = { pos = "adv", ja = pref .. items[i].orig },
			}
			i = i + 2; normChanged = true
		-- "both <prep> <A> and <B>" ("works both in PvE and PvP") -> "<prep> <A> and <B>" + adv "両方"
		elseif w == "both" and i + 4 <= n and items[i + 1].kind == "word" and items[i + 1].entry and items[i + 1].entry.pos == "prep"
			and W(items[i + 3]) == "and" then
			out[#out + 1] = items[i + 1]
			out[#out + 1] = items[i + 2]
			out[#out + 1] = items[i + 3]
			out[#out + 1] = items[i + 4]
			out[#out + 1] = {
				kind = "word", w = "both_adv", base = "both_adv", orig = it.orig,
				entry = { pos = "adv", ja = "両方" },
			}
			i = i + 5; normChanged = true
		-- "<verb1> / <verb2>" ("selling/trading") -> "<verb1> or <verb2>"
		elseif it.kind == "raw" and it.v == "/" and #out >= 1 and i < n
			and out[#out].kind == "word" and out[#out].entry and (out[#out].entry.pos == "v" or out[#out].infl == "ing")
			and items[i + 1].kind == "word" and items[i + 1].entry and (items[i + 1].entry.pos == "v" or items[i + 1].infl == "ing") then
			out[#out + 1] = {
				kind = "word", w = "or", base = "or", orig = "/",
				entry = LookupNormal("or"),
			}
			i = i + 1; normChanged = true
		-- "as close to <NP> as possible" -> adverb "できるだけ<NP>に近く"
		elseif w == "as" and (w2 == "close to" or (w2 == "close" and W(items[i + 2]) == "to")) and i + 4 <= n then
			local valStart = w2 == "close to" and (i + 2) or (i + 3)
			local asIdx
			for m = valStart + 1, math.min(n - 1, valStart + 3) do
				if W(items[m]) == "as" and W(items[m + 1]) == "possible" then asIdx = m break end
			end
			if asIdx then
				local parts = {}
				for m = valStart, asIdx - 1 do
					local mid = items[m]
					local s = (mid.kind == "num" and (mid.formatted or mid.v))
						or (mid.kind == "raw" and mid.v)
						or (mid.kind == "word" and mid.entry and mid.entry.ja)
						or mid.orig
					if s then parts[#parts + 1] = s end
				end
				if #parts > 0 then
					out[#out + 1] = {
						kind = "word", w = "closely", base = "as close to as possible", orig = it.orig,
						entry = { pos = "adv", ja = "できるだけ" .. table.concat(parts, "") .. "に近く" },
					}
					i = asIdx + 2; normChanged = true
				else
					out[#out + 1] = it
					i = i + 1
				end
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- "<det> <num> <time_unit> <noun>" ("a 5 min break", "a 2 hour raid") -> "<num><単位>の <noun>"
		elseif items[i].kind == "num" and i + 2 <= n
			and ({ min = "分", mins = "分", minute = "分", minutes = "分", sec = "秒", secs = "秒",
				second = "秒", seconds = "秒", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日", week = "週間", weeks = "週間" })[w2 or ""]
			and items[i + 2].kind == "word" and items[i + 2].entry
			and (items[i + 2].entry.pos == "n" or (items[i + 2].entry.alts and items[i + 2].entry.alts.n))
			and #out >= 1 and ({ a = true, an = true, the = true, my = true, our = true, this = true, that = true })[W(out[#out]) or ""] then
			local unitJa = ({ min = "分", mins = "分", minute = "分", minutes = "分", sec = "秒", secs = "秒",
				second = "秒", seconds = "秒", hr = "時間", hrs = "時間", hour = "時間", hours = "時間",
				day = "日", days = "日", week = "週間", weeks = "週間" })[w2]
			out[#out + 1] = {
				kind = "word", w = "short", base = "num_time_mod", orig = it.orig,
				entry = { pos = "det", ja = (it.formatted or it.v) .. unitJa .. "の" },
			}
			i = i + 2; normChanged = true
		-- "as <adj/adv> as possible" -> adverb "できるだけ<副詞>"
		elseif w == "as" and i + 3 <= n and W(items[i + 2]) == "as" and W(items[i + 3]) == "possible" then
			local mid = items[i + 1]
			local mw = W(mid)
			local AS_POSSIBLE = {
				fast = "できるだけ速く", soon = "できるだけ早く", quickly = "できるだけ速く",
				early = "できるだけ早く", hard = "できるだけ強く", much = "できるだけたくさん",
				many = "できるだけ多く", close = "できるだけ近く", quiet = "できるだけ静かに",
				quietly = "できるだけ静かに", carefully = "できるだけ慎重に", long = "できるだけ長く",
				safe = "できるだけ安全に", safely = "できるだけ安全に", far = "できるだけ遠く",
			}
			local ja = AS_POSSIBLE[mw or ""]
			if not ja and mid and mid.entry then
				local e = mid.entry
				if e.pos == "adv" then ja = "できるだけ" .. e.ja
				elseif e.pos == "a" and e.class == "i" then ja = "できるだけ" .. e.ja:sub(1, -4) .. "く"
				elseif e.pos == "a" and e.class == "na" then ja = "できるだけ" .. e.ja .. "に"
				end
			end
			if ja then
				out[#out + 1] = {
					kind = "word", w = "quickly", base = "as possible", orig = it.orig,
					entry = { pos = "adv", ja = ja },
				}
				i = i + 4; normChanged = true
			else
				out[#out + 1] = it
				i = i + 1
			end
		-- "take/taking/took so long" / "takes/take/took forever" -> "... a very long time"
		elseif (w == "take" or w == "takes" or w == "taking" or w == "took")
			and ((w2 == "so" and W(items[i + 2]) == "long") or w2 == "forever") then
			local skip = w2 == "forever" and 2 or 3
			out[#out + 1] = it
			out[#out + 1] = { kind = "word", w = "a", base = "a", orig = "a" }
			out[#out + 1] = { kind = "word", w = "very", base = "very", orig = "so", entry = { pos = "adv", ja = "とても" } }
			out[#out + 1] = { kind = "word", w = "long", base = "long", orig = "long", entry = { pos = "a", ja = "長い", class = "i" } }
			out[#out + 1] = { kind = "word", w = "time", base = "time", orig = "time", entry = { pos = "n", ja = "時間", time = true } }
			i = i + skip; normChanged = true
		-- "sorry for wait" -> fixed expression
		elseif (w == "sorry" or w == "sry") and w2 == "for" and W(items[i + 2]) == "wait" and i + 2 == n then
			out[#out + 1] = {
				kind = "word", w = "sorry for the wait", base = "sorry for the wait", orig = it.orig,
				entry = { pos = "x", ja = "お待たせしてごめんなさい" }, phrase = true,
			}
			i = i + 3; normChanged = true
		-- "looking to <V...>" -> "want to <V...>" ("looking to trade", "looking to buy")
		elseif w == "looking" and w2 == "to" and items[i + 2] and items[i + 2].kind == "word"
			and items[i + 2].entry and T.As(items[i + 2].entry, "v") then
			out[#out + 1] = {
				kind = "word", w = "want", base = "want", orig = it.orig,
				entry = LookupNormal("want"),
			}
			out[#out + 1] = items[i + 1]
			i = i + 2; normChanged = true
		-- "5pc", "2pc" -> noun "5部位", "2部位"
		elseif w and w:match("^(%d+)pc$") then
			local pcNum = w:match("^(%d+)pc$")
			out[#out + 1] = {
				kind = "word", w = w, base = w, orig = it.orig,
				entry = { pos = "n", ja = pcNum .. "部位" },
			}
			i = i + 1; normChanged = true
		-- "arc 1" / "arc 2" / "arc 4" in Infinite Archive -> noun "アーク<N>" (not "アルカニスト")
		elseif w == "arc" and items[i + 1] and items[i + 1].kind == "num" then
			out[#out + 1] = {
				kind = "word", w = "arc " .. items[i + 1].v, base = "arc", orig = it.orig,
				entry = { pos = "n", ja = "アーク" .. items[i + 1].v },
			}
			i = i + 2; normChanged = true
		-- "around 70k" / "about 200k" / "around 5 mins" -> merge "約" onto numeric/price token
		elseif (w == "around" or w == "about") and items[i + 1]
			and (items[i + 1].kind == "num" or (items[i + 1].kind == "word" and items[i + 1].w and items[i + 1].w:match("^%d+%.?%d*[kmb]$"))) then
			local nxt = items[i + 1]
			local val = nxt.kind == "num" and nxt.v or nxt.orig or nxt.w
			out[#out + 1] = {
				kind = "word", w = val, base = val, orig = "約" .. val,
				entry = { pos = "n", ja = "約" .. val },
			}
			i = i + 2; normChanged = true
		-- "real quick" -> adverb "すぐ"
		elseif w == "real" and w2 == "quick" then
			out[#out + 1] = {
				kind = "word", w = "quickly", base = "quick", orig = it.orig,
				entry = { pos = "adv", ja = "すぐ" },
			}
			i = i + 2; normChanged = true
		-- "so bad" after a verb (e.g. "lagging so bad") -> adverb "すごく"
		elseif w == "so" and w2 == "bad" and i > 1 and items[i - 1].kind == "word"
			and items[i - 1].entry and items[i - 1].entry.pos == "v" then
			out[#out + 1] = {
				kind = "word", w = "badly", base = "bad", orig = it.orig,
				entry = { pos = "adv", ja = "すごく" },
			}
			i = i + 2; normChanged = true
		else
			out[#out + 1] = it
			i = i + 1
		end
	end
	return normChanged and out or items
end

-- Split glued multi-call lines:
--   "tank down rez pls" -> { "tank down", "rez pls" }
--   "lf2m vcr+0 need tank and heal" -> { "lf2m vcr+0", "need tank and heal" }
local function SplitGluedCalls(items)
	if #items < 3 or HasUserWord(items) then return nil end
	local w1 = W(items[1])

	-- "<combatant> down <next clause>"
	if COMBATANT_DOWN[w1 or ""] and W(items[2]) == "down" and #items >= 3 then
		local w3 = W(items[3])
		if w3 ~= "at" and w3 ~= "in" and w3 ~= "on" and w3 ~= "near" and w3 ~= "here" and w3 ~= "there" then
			return { Slice(items, 1, 2), Slice(items, 3, #items) }
		end
	end

	-- "lf2m <content> need <roles>"
	if w1 and (w1 == "lfm" or w1 == "lfg" or w1:match("^lf%d+m$")) then
		for k = 2, #items - 1 do
			if W(items[k]) == "need" then
				return { Slice(items, 1, k - 1), Slice(items, k, #items) }
			end
		end
	end

	-- Glued trailing status/departure call: "gotta grab pots brb 1m", "wait for me i am loading"
	-- Never split when preceded by "be" ("the tank is afk") or "still"/"not".
	for k = 3, #items do
		local wk = W(items[k])
		local prevW = W(items[k - 1])
		local afterBeOrNeg = prevW == "am" or prevW == "is" or prevW == "are" or prevW == "was"
			or prevW == "were" or prevW == "be" or prevW == "being" or prevW == "been" or prevW == "still" or prevW == "not"
		if (wk == "brb" or wk == "afk" or wk == "omw" or wk == "gtg") and not afterBeOrNeg then
			return { Slice(items, 1, k - 1), Slice(items, k, #items) }
		end
		if wk == "i" and W(items[k + 1]) == "am" and k + 2 <= #items
			and items[k - 1].kind == "word" and not ({ that = true, ["if"] = true, when = true, because = true, since = true, ["while"] = true, ["and"] = true, but = true, so = true })[prevW or ""]
			and not (items[k - 1].entry and items[k - 1].entry.pos == "v") then
			return { Slice(items, 1, k - 1), Slice(items, k, #items) }
		end
	end

	-- Colloquial "plus" joining two clauses ("He not a bad player plus he a Dk lol")
	for k = 3, #items - 2 do
		if W(items[k]) == "plus" and W(items[k - 1]) ~= "eso" and items[k - 1].kind ~= "num" then
			return { Slice(items, 1, k - 1), Slice(items, k, #items) }
		end
	end

	-- "... and still no <NP>" -> split cleanly so the verbless tail translates naturally.
	for k = 3, #items - 2 do
		if W(items[k]) == "and" and W(items[k + 1]) == "still" and W(items[k + 2]) == "no" then
			return { Slice(items, 1, k - 1), Slice(items, k + 1, #items) }
		end
	end

	-- "no way <clause>" -> "嘘でしょ、" + <clause>
	if w1 == "no" and W(items[2]) == "way" and #items >= 4 then
		return { Slice(items, 1, 2), Slice(items, 3, #items) }
	end

	-- "[do you] mind if <clause>?" -> translate "<clause>" and append "てもいいですか" via ReadCallout?
	-- Split "not going to lie" / "caught me off guard" style leading expressions if glued
	-- "let me know if/when <clause>" -> flip subordinate condition before "教えてください".
	if w1 == "let" and W(items[2]) == "me" and W(items[3]) == "know" and (W(items[4]) == "if" or W(items[4]) == "when") and #items >= 6 then
		return { Slice(items, 4, #items), Slice(items, 1, 3) }
	end

	-- "wait 1m <action>" ("wait 1m repair")
	if w1 == "wait" and #items >= 3 then
		local dur, nxt = ParseDuration(items, 2)
		if dur and nxt <= #items then
			return { Slice(items, 1, nxt - 1), Slice(items, nxt, #items) }
		end
	end

	-- "healer is dead need rez" / "tank is down need rez" -> split before "need" after combat status
	for k = 3, #items - 1 do
		if W(items[k]) == "need" then
			local pw = W(items[k - 1])
			if pw == "dead" or pw == "down" or pw == "afk" or pw == "offline" or pw == "dced" then
				return { Slice(items, 1, k - 1), Slice(items, k, #items) }
			end
		end
	end

	-- Run-on after "ebbs and flows" / "ebs and flows" ("Cyro ebs and flows a few more hours dc or ep will dom map")
	for k = 2, #items - 3 do
		if ({ ["ebbs and flows"] = true, ["ebs and flows"] = true, ["ebb and flow"] = true })[W(items[k]) or ""] then
			if k + 5 <= #items and W(items[k + 1]) == "a few more"
				and ({ hour = true, hours = true, min = true, mins = true, minute = true, minutes = true, day = true, days = true })[W(items[k + 2]) or ""] then
				return { Slice(items, 1, k), Slice(items, k + 1, k + 2), Slice(items, k + 3, #items) }
			end
			return { Slice(items, 1, k), Slice(items, k + 1, #items) }
		end
	end
	-- Run-on leading time phrase without comma: "a few more hours <subj> will ..." -> split after time unit
	if w1 == "a few more" and #items >= 5 and ({ hour = true, hours = true, min = true, mins = true, minute = true, minutes = true, day = true, days = true, sec = true, secs = true, second = true, seconds = true })[W(items[2]) or ""] then
		return { Slice(items, 1, 2), Slice(items, 3, #items) }
	end

	-- Trailing "if needed"
	if #items >= 3 and W(items[#items - 1]) == "if" and W(items[#items]) == "needed" then
		return { Slice(items, 1, #items - 2), Slice(items, #items - 1, #items) }
	end

	-- Leading ESO @AccountID mention before a clause ("@Player_Name-123 can you rez me pls?")
	if items[1].kind == "raw" and items[1].v and items[1].v:sub(1, 1) == "@" and #items >= 3 then
		return { Slice(items, 1, 1), Slice(items, 2, #items) }
	end

	-- Leading "give me a sec <clause>" / "wait a sec <clause>" without punctuation
	if (w1 == "give" and W(items[2]) == "me" and W(items[3]) == "a" and (W(items[4]) == "sec" or W(items[4]) == "second" or W(items[4]) == "min" or W(items[4]) == "minute") and #items >= 6) then
		return { Slice(items, 1, 4), Slice(items, 5, #items) }
	end

	-- Trailing unpunctuated farewell: "... catch you [all] later" / "... see you [all] later" / "... gn [everyone]"
	if #items >= 5 and (W(items[#items - 2]) == "catch" or W(items[#items - 2]) == "see")
		and W(items[#items - 1]) == "you" and W(items[#items]) == "later" then
		return { Slice(items, 1, #items - 3), Slice(items, #items - 2, #items) }
	end
	if #items >= 4 and W(items[#items - 1]) == "gn" and (W(items[#items]) == "everyone" or W(items[#items]) == "all" or W(items[#items]) == "guys") then
		return { Slice(items, 1, #items - 2), Slice(items, #items - 1, #items) }
	end

	return nil
end

-- Strip leading/trailing discourse markers cleanly when a real clause remains.
-- Never strips "sorry for ...", "thanks for ...", "ty for ...", or standalone expressions.
local function StripDiscourse(items)
	if #items < 2 or HasUserWord(items) then return nil, items, nil end
	local prefix, suffix = {}, {}
	local first, last = 1, #items

	-- Leading markers
	while first < last do
		local w = W(items[first])
		local wNext = W(items[first + 1])
		-- Leading "and <clause>" after a comma (", and it is ...", ", and remember to ...")
		if w == "and" and first + 2 <= last then
			prefix[#prefix + 1] = "そして"
			first = first + 1
		-- Leading "plus <clause>" ("plus he a Dk lol") -> "しかも"
		elseif w == "plus" and first + 2 <= last then
			prefix[#prefix + 1] = "しかも"
			first = first + 1
		-- Leading "so <clause>" after a comma (", so please tell me ...", ", so I might dc")
		-- Elongated "sooo"/"soooo" at sentence start is conversational filler "それで", not logical "だから".
		elseif w == "so" and first + 2 <= last
			and not (items[first + 1].kind == "word" and items[first + 1].entry
				and (items[first + 1].entry.pos == "a" or items[first + 1].entry.pos == "adv"))
			and not ({ that = true, much = true, many = true, far = true, long = true, close = true, sorry = true, good = true, bad = true })[wNext or ""] then
			local origSo = items[first].orig and items[first].orig:lower() or "so"
			prefix[#prefix + 1] = (#origSo >= 3 and origSo:match("^so+$")) and "それで" or "だから"
			first = first + 1
		-- Leading "weelax/relax/chill <subject clause>" ("Weelax its Sam", "chill we got this") -> "落ち着いて、" + clause
		elseif (w == "weelax" or w == "relax" or w == "chill") and first + 2 <= last
			and ({ it = true, its = true, i = true, we = true, you = true, he = true, she = true, they = true, that = true, this = true })[wNext or ""] then
			prefix[#prefix + 1] = "落ち着いて"
			first = first + 1
		-- Leading "ye/yea/yeh/nah/nope <clause>" ("Ye its shoo n his group") -> "うん、" / "いや、" + clause
		elseif ({ ye = "うん", yea = "うん", yeh = "うん", nah = "いや", nope = "いや" })[w or ""] and first + 2 <= last then
			prefix[#prefix + 1] = ({ ye = "うん", yea = "うん", yeh = "うん", nah = "いや", nope = "いや" })[w]
			first = first + 1
		-- Leading "whereas <clause>" after a comma (", whereas Relequen is ...")
		elseif w == "whereas" and first + 2 <= last then
			prefix[#prefix + 1] = "一方で"
			first = first + 1
		elseif w == "sec" and first < last then
			prefix[#prefix + 1] = "ちょっと待って"
			first = first + 1
		elseif items[first].kind == "num" and items[first].v == "1" and wNext == "sec" and first + 1 < last then
			prefix[#prefix + 1] = "ちょっと待って"
			first = first + 2
		else
			local marker = w and LEAD_MARKERS[w]
			-- Guard: "sorry for ...", "thanks for ...", "ty for ...", "sorry i am late", "np" alone
			if marker and not ((w == "sorry" or w == "sry" or w == "thanks" or w == "thx" or w == "ty"
					or w == "tyvm" or w == "tysm") and wNext == "for")
				and not (w == "back" and not AFTER_BACK[wNext or ""])
				and not (w == "fr" and wNext == "fr")
				and not (w == "pls" or w == "plz") then
				-- Only strip if the remaining words are not just a single preposition or adjective
				-- and avoid altering existing snapshot "sorry, my bad" (already comma-split) or "ty all"
				if not ((w == "ty" or w == "thanks" or w == "thx") and (wNext == "all" or wNext == "everyone")) then
					prefix[#prefix + 1] = marker
					first = first + 1
				else
					break
				end
			else
				break
			end
		end
	end

	-- Trailing "all" as vocative after greetings/praise: "gg wp all" -> "お疲れさまでした、ナイスプレイ、皆さん"
	if last > first and W(items[last]) == "all" then
		local prevIt = items[last - 1]
		local pw = W(prevIt) or ""
		local isPraise = GREET_OR_PRAISE[pw]
			or (prevIt.entry and prevIt.entry.pos == "x" and (pw:find("gg", 1, true) or pw:find("wp", 1, true)
				or pw:find("gl", 1, true) or pw:find("ty", 1, true) or pw:find("thx", 1, true)))
		if isPraise then
			suffix[#suffix + 1] = "皆さん"
			last = last - 1
		end
	end

	-- Trailing markers ("full now sry", "gtg soon sry", "wts motif 50k pst", "dc ed sry", "omw sec", "relogging 1 sec")
	while last > first do
		local w = W(items[last])
		local prev = W(items[last - 1])
		if w == "sec" and last - 1 >= first and items[last - 1].kind == "num" and items[last - 1].v == "1" and last - 2 >= first then
			table.insert(suffix, 1, "ちょっと待って")
			last = last - 2
		elseif w == "sec" and prev ~= "in" and prev ~= "for" and prev ~= "a" and items[last - 1].kind ~= "num" then
			table.insert(suffix, 1, "ちょっと待って")
			last = last - 1
		else
			local marker = w and TRAIL_MARKERS[w]
			-- Do not strip "sorry" after "am/is/are/was/were/so/very/really" ("I am sorry", "so sorry")
			local predSorry = (w == "sorry" or w == "sry") and (prev == "am" or prev == "is" or prev == "are"
				or prev == "was" or prev == "were" or prev == "so" or prev == "very" or prev == "really" or prev == "be")
			-- Do not strip "gg"/"wp" etc. when preceded by a determiner/preposition/verb
			local prevGrammar = prev == "a" or prev == "an" or prev == "the" or prev == "my" or prev == "your"
				or prev == "for" or prev == "to" or prev == "of" or prev == "in" or prev == "at" or prev == "on"
				or prev == "is" or prev == "was" or prev == "are" or prev == "were" or prev == "be"
			if marker and not predSorry and not prevGrammar then
				-- Only strip trailing sry/sorry/mb/pst/pmo/wmo/obo/asap/wp/glhf safely
				if w == "sry" or w == "sorry" or w == "mb" or w == "pst" or w == "obo"
					or w == "pmo" or w == "wmo" or w == "pm offer" or w == "pm offers"
					or w == "whisper offer" or w == "whisper offers" or w == "pst offer" or w == "pst offers"
					or (w == "asap" and prev ~= nil) or w == "wp" or w == "glhf" then
					table.insert(suffix, 1, marker)
					last = last - 1
				else
					break
				end
			else
				break
			end
		end
	end

	if #prefix == 0 and #suffix == 0 then
		return nil, items, nil
	end
	return prefix, Slice(items, first, last), suffix
end

-- Entry point called by Grammar.lua's TranslateSegment.
-- translateCore(subItems, stats, questionMark, keepSubject, isLast) translates a cleaned sub-segment.
function C.TranslateSegment(items, stats, questionMark, keepSubject, isLast, translateCore)
	if not C.enabled or #items == 0 then return nil end

	-- 0. Context-sensitive ultra-short reply ("me", "inv", "deal", "sold", "r") when live history/channel is set.
	if T.Context and T.Context.ResolveShortReply then
		local ctxText, ctxQ = T.Context.ResolveShortReply(items, questionMark)
		if ctxText then
			CountSpan(items, 1, #items, stats)
			return ctxText, ctxQ
		end
	end

	-- "mind if I/we <V...>" / "do you mind if I/we <V...>"
	local n = #items
	local w1 = W(items[1])
	if not HasUserWord(items) then
		-- "what if <clause>?" -> "もし<clause (cond)>どうですか？"
		if w1 == "what" and W(items[2]) == "if" and n >= 4 then
			local condItems = Slice(items, 2, n)
			local text = translateCore(condItems, stats, false, keepSubject, isLast)
			if text and text ~= "" then
				if text:sub(-3) == "、" then text = text:sub(1, -4) end
				return text .. "どうですか", true
			end
		end

		-- "how come <clause>?" -> "どうして<clause>か？"
		if ((w1 == "how" and W(items[2]) == "come" and n >= 4) or (w1 == "how come" and n >= 3)) then
			local startIdx = w1 == "how come" and 2 or 3
			local inner = Slice(items, startIdx, n)
			local text = translateCore(inner, stats, true, keepSubject, isLast)
			if text and text ~= "" then
				if text:sub(-3) ~= "か" then text = text .. "か" end
				return "どうして" .. text, true
			end
		end

		-- "no need to <V/be ...>" -> "you do not have to <V/be ...>"
		if ((w1 == "no need" and W(items[2]) == "to" and n >= 3)
			or (w1 == "no" and W(items[2]) == "need" and W(items[3]) == "to" and n >= 4)) then
			local startIdx = w1 == "no need" and 3 or 4
			local sub = {
				{ kind = "word", w = "you", base = "you", orig = "you", entry = LookupNormal("you") },
				{ kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") },
				{ kind = "word", w = "not", base = "not", orig = "not" },
				{ kind = "word", w = "have", base = "have", orig = "have", entry = LookupNormal("have") },
				{ kind = "word", w = "to", base = "to", orig = "to" },
			}
			for k = startIdx, n do sub[#sub + 1] = items[k] end
			local text = translateCore(sub, stats, questionMark, keepSubject, isLast)
			if text and text ~= "" then return text, questionMark end
		end

		-- "there is nothing wrong with <NP>" -> "<NP>に問題はありません"
		if w1 == "there" and (W(items[2]) == "is" or W(items[2]) == "was")
			and W(items[3]) == "nothing" and W(items[4]) == "wrong" and W(items[5]) == "with" and n >= 6 then
			local target = translateCore(Slice(items, 6, n), stats, false, keepSubject, false) or ParseItemSpan(items, 6, n)
			if target and target ~= "" then
				local cop = W(items[2]) == "was" and "に問題はありませんでした" or "に問題はありません"
				return target .. cop, questionMark
			end
		end

		-- "would/do you mind <V-ing ...>" / "mind <V-ing ...>" -> "could you <V-base ...>"
		local mindVIdx
		if (w1 == "would" or w1 == "do") and W(items[2]) == "you" and W(items[3]) == "mind" and n >= 4 then
			mindVIdx = 4
		elseif w1 == "mind" and W(items[2]) ~= "if" and n >= 2 then
			mindVIdx = 2
		end
		if mindVIdx then
			local vIt = items[mindVIdx]
			local vw = W(vIt)
			if vw and vw:sub(-3) == "ing" then
				local baseW, baseEntry
				if vIt.infl == "ing" and vIt.base then
					baseW = vIt.base
					baseEntry = T.As(T.Exact(baseW), "v") or LookupNormal(baseW)
				end
				if not baseEntry or baseEntry.pos ~= "v" then
					local st = vw:sub(1, -4)
					local cands = { st, st .. "e" }
					if #st >= 3 and st:sub(-1) == st:sub(-2, -2) then cands[#cands + 1] = st:sub(1, -2) end
					for _, c in ipairs(cands) do
						local ce = T.As(T.Exact(c), "v")
						if ce then baseW, baseEntry = c, ce break end
					end
				end
				if baseW and baseEntry then
					local sub = {
						{ kind = "word", w = "can", base = "can", orig = "can" },
						{ kind = "word", w = "you", base = "you", orig = "you", entry = LookupNormal("you") },
						{ kind = "word", w = baseW, base = baseW, orig = vIt.orig, entry = baseEntry },
					}
					for k = mindVIdx + 1, n do sub[#sub + 1] = items[k] end
					local text = translateCore(sub, stats, true, keepSubject, isLast)
					if text and text ~= "" then return text, true end
				end
			end
		end

		-- "how about <V-ing/NP>?" / "what about <V-ing/NP>?" -> "<X>はどうですか"
		if (w1 == "how" or w1 == "what") and W(items[2]) == "about" and n >= 3 then
			local it3 = items[3]
			if it3.kind == "word" and it3.infl == "ing" and it3.base then
				local baseEntry = LookupNormal(it3.base)
				if baseEntry then
					local sub = {
						{ kind = "word", w = "we", base = "we", orig = "we", entry = LookupNormal("we") },
						{ kind = "word", w = it3.base, base = it3.base, orig = it3.orig, entry = baseEntry },
					}
					for k = 4, n do sub[#sub + 1] = items[k] end
					local text = translateCore(sub, stats, false, keepSubject, isLast)
					if text and text ~= "" then
						local plain = T.ToPlain and T.ToPlain(text) or text
						return plain .. "のはどうですか", true
					end
				end
			else
				local text = translateCore(Slice(items, 3, n), stats, false, keepSubject, false)
				if text and text ~= "" then
					return text .. "はどうですか", true
				end
			end
		end

		-- "<person> [do/does/did not] feel[s] like <V-ing ...>" -> "<person> [do not] want to <V-base ...>"
		do
			for k = 1, math.min(4, n - 1) do
				local wk = W(items[k])
				local isFeelPhrase = wk == "feel like" or wk == "feels like" or wk == "felt like"
				local isFeelPair = (wk == "feel" or wk == "feels" or wk == "felt") and W(items[k + 1]) == "like"
				if isFeelPhrase or isFeelPair then
					local vIdx = isFeelPhrase and (k + 1) or (k + 2)
					local vit = items[vIdx]
					if vit and vit.kind == "word" and vit.infl == "ing" and vit.base then
						local baseEntry = LookupNormal(vit.base)
						if baseEntry then
							local sub = {}
							for m = 1, k - 1 do sub[#sub + 1] = items[m] end
							local wantW = (wk == "feels like" or wk == "feels") and "wants"
								or (wk == "felt like" or wk == "felt") and "wanted" or "want"
							local wantInfl = wantW == "wants" and "third" or wantW == "wanted" and "past" or nil
							sub[#sub + 1] = { kind = "word", w = wantW, base = "want", infl = wantInfl, orig = wantW, entry = LookupNormal("want") }
							sub[#sub + 1] = { kind = "word", w = "to", base = "to", orig = "to" }
							sub[#sub + 1] = { kind = "word", w = vit.base, base = vit.base, orig = vit.orig, entry = baseEntry }
							for m = vIdx + 1, n do sub[#sub + 1] = items[m] end
							local text = translateCore(sub, stats, questionMark, keepSubject, isLast)
							if text and text ~= "" then return text, questionMark end
						end
					end
					break
				end
			end
		end

		-- "<subj> <be> used to <V-ing ...>" -> "<subj>は<V-plain>することに慣れています"
		if n >= 5 and (W(items[2]) == "am" or W(items[2]) == "is" or W(items[2]) == "are" or W(items[2]) == "was" or W(items[2]) == "were")
			and W(items[3]) == "used" and W(items[4]) == "to"
			and items[5].kind == "word" and items[5].infl == "ing" and items[5].base then
			local baseEntry = LookupNormal(items[5].base)
			if baseEntry then
				local sub = {
					{ kind = "word", w = "we", base = "we", orig = "we", entry = LookupNormal("we") },
					{ kind = "word", w = items[5].base, base = items[5].base, orig = items[5].orig, entry = baseEntry },
				}
				for k = 6, n do sub[#sub + 1] = items[k] end
				local act = translateCore(sub, stats, false, false, false)
				if act and act ~= "" then
					local plain = T.ToPlain and T.ToPlain(act) or act
					local subjJa = items[1].entry and items[1].entry.ja or items[1].orig or ""
					local cop = (W(items[2]) == "was" or W(items[2]) == "were") and "ことに慣れていました" or "ことに慣れています"
					local prefix = (w1 == "i" or w1 == "we") and "" or (subjJa .. "は")
					return prefix .. plain .. cop, questionMark
				end
			end
		end

		-- "it seems/feels/looks/sounds like / as if <clause>" -> "<clause (plain)>みたいです/気がします/ようです"
		if w1 == "it" and n >= 4 then
			local SEEM_SUFFIX = {
				seems = "みたいです", seemed = "みたいでした",
				feels = "気がします", felt = "気がしました",
				looks = "ようです", looked = "ようでした",
				sounds = "みたいです", sounded = "みたいでした",
			}
			local AS_IF_SUFFIX = {
				seems = "かのように見えます", seemed = "かのように見えました",
				feels = "かのような気がします", felt = "かのような気がしました",
				looks = "かのように見えます", looked = "かのように見えました",
				sounds = "かのように聞こえます", sounded = "かのように聞こえました",
			}
			local PHRASE_SUFFIX = {
				["feels like"] = "気がします", ["felt like"] = "気がしました",
				["seems like"] = "みたいです", ["seemed like"] = "みたいでした",
				["looks like"] = "ようです", ["looked like"] = "ようでした",
				["sounds like"] = "みたいです", ["sounded like"] = "みたいでした",
			}
			local suf, startIdx, asIfPrefix
			local w2, w3 = W(items[2]), W(items[3])
			if (w3 == "as if" or w3 == "as though") and n >= 5 and AS_IF_SUFFIX[w2 or ""] then
				suf, startIdx, asIfPrefix = AS_IF_SUFFIX[w2], 4, "まるで"
			elseif w3 == "as" and (W(items[4]) == "if" or W(items[4]) == "though") and n >= 6 and AS_IF_SUFFIX[w2 or ""] then
				suf, startIdx, asIfPrefix = AS_IF_SUFFIX[w2], 5, "まるで"
			elseif w3 == "like" and n >= 5 and SEEM_SUFFIX[w2 or ""] then
				suf, startIdx = SEEM_SUFFIX[w2], 4
			elseif PHRASE_SUFFIX[w2 or ""] and n >= 4 then
				suf, startIdx = PHRASE_SUFFIX[w2], 3
			end
			if suf then
				local inner = Slice(items, startIdx, n)
				local text = translateCore(inner, stats, questionMark, keepSubject, isLast)
				if text and text ~= "" then
					local plain = T.ToPlain and T.ToPlain(text) or text
					if asIfPrefix and plain:sub(-3) == "だ" then plain = plain:sub(1, -4)
					elseif suf:sub(1, 6) == "よう" and plain:sub(-3) == "だ" then plain = plain:sub(1, -4) .. "な" end
					return (asIfPrefix or "") .. plain .. suf, questionMark
				end
			end
		end

		-- Multiplier comparison: "<prefix> twice/half/<N> times as much/many [<noun>] as <NP>"
		-- e.g. "this set does twice as much damage as the old one", "it costs half as much as last week"
		for k = 2, n - 3 do
			local wk = W(items[k])
			local multJa, as1Idx
			if wk == "twice" and W(items[k + 1]) == "as" then
				multJa, as1Idx = "2倍", k + 1
			elseif wk == "half" and W(items[k + 1]) == "as" then
				multJa, as1Idx = "半分", k + 1
			elseif W(items[k + 1]) == "times" and W(items[k + 2]) == "as" then
				local numVal = items[k].kind == "num" and items[k].v
					or (T.Syntax and T.Syntax.L and T.Syntax.L.NUMWORD and T.Syntax.L.NUMWORD[wk or ""] and tostring(T.Syntax.L.NUMWORD[wk]))
				if numVal then multJa, as1Idx = numVal .. "倍", k + 2 end
			end
			if multJa and as1Idx and (W(items[as1Idx + 1]) == "much" or W(items[as1Idx + 1]) == "many") then
				local as2Idx
				for m = as1Idx + 2, n - 1 do
					if W(items[m]) == "as" then as2Idx = m break end
				end
				if as2Idx and as2Idx < n then
					local compItems = Slice(items, as2Idx + 1, n)
					local compJa
					if #compItems == 1 and compItems[1].kind == "word" and compItems[1].entry then
						compJa = compItems[1].entry.ja
					else
						if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
							local p = T.Syntax.NewParser(compItems)
							local bestNP
							for _, a in ipairs(p:NP(1)) do
								if a.stop == #compItems + 1 and (not bestNP or a.score > bestNP.score) then
									bestNP = a
								end
							end
							if bestNP then
								local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
								if okNP and txtNP and txtNP ~= "" then compJa = txtNP end
							end
						end
						if not compJa or compJa == "" then
							compJa = translateCore(compItems, stats, false, keepSubject, false)
						end
					end
					if compJa and compJa ~= "" then
						local nounJa, nounW
						if as2Idx > as1Idx + 2 then
							local midItems = Slice(items, as1Idx + 2, as2Idx - 1)
							if #midItems == 1 and midItems[1].kind == "word" and midItems[1].entry then
								nounJa = midItems[1].entry.ja
								nounW = midItems[1].base or midItems[1].w
							else
								nounJa = translateCore(midItems, stats, false, keepSubject, false)
								nounW = midItems[#midItems] and (midItems[#midItems].base or midItems[#midItems].w)
							end
						end
						local synthJa = compJa .. "の" .. multJa .. (nounJa and nounJa ~= "" and ("の" .. nounJa) or "")
						local sub = {}
						for m = 1, k - 1 do sub[#sub + 1] = items[m] end
						sub[#sub + 1] = {
							kind = "word", w = nounW or "amount", base = nounW or "amount", orig = nounW or "amount",
							entry = { pos = "n", ja = synthJa },
						}
						local text = translateCore(sub, stats, questionMark, keepSubject, isLast)
						if text and text ~= "" then return text, questionMark end
					end
				end
			end
		end

		-- "the [exact] same [<NP1>] as <NP2>":
		-- "he is wearing the exact same set as me", "we have the same raid schedule as last month"
		for k = 2, n - 2 do
			if W(items[k]) == "the" then
				local sameIdx
				local exact = false
				if W(items[k + 1]) == "exact" and W(items[k + 2]) == "same" then
					sameIdx = k + 2; exact = true
				elseif W(items[k + 1]) == "same" then
					sameIdx = k + 1
				end
				if sameIdx and sameIdx + 2 <= n then
					local asIdx
					for m = sameIdx + 1, n - 1 do
						if W(items[m]) == "as" then asIdx = m break end
					end
					if asIdx and asIdx < n then
						local np2Items = Slice(items, asIdx + 1, n)
						local np2Ja
						if #np2Items == 1 and np2Items[1].kind == "word" and np2Items[1].entry then
							np2Ja = np2Items[1].entry.ja
						elseif T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
							local p = T.Syntax.NewParser(np2Items)
							local bestNP
							for _, a in ipairs(p:NP(1)) do
								if a.stop == #np2Items + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
							end
							if bestNP then
								local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
								if okNP and txtNP and txtNP ~= "" then np2Ja = txtNP end
							end
						end
						if not np2Ja or np2Ja == "" then
							np2Ja = translateCore(np2Items, stats, false, keepSubject, false)
						end
						if np2Ja and np2Ja ~= "" then
							local np1Ja, np1W = "", nil
							if asIdx > sameIdx + 1 then
								local np1Items = Slice(items, sameIdx + 1, asIdx - 1)
								if #np1Items == 1 and np1Items[1].kind == "word" and np1Items[1].entry then
									np1Ja = np1Items[1].entry.ja
									np1W = np1Items[1].base or np1Items[1].w
								elseif T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
									local p = T.Syntax.NewParser(np1Items)
									local bestNP
									for _, a in ipairs(p:NP(1)) do
										if a.stop == #np1Items + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
									end
									if bestNP then
										local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
										if okNP and txtNP and txtNP ~= "" then np1Ja = txtNP end
									end
									np1W = np1Items[#np1Items] and (np1Items[#np1Items].base or np1Items[#np1Items].w)
								end
								if np1Ja == "" then
									np1Ja = translateCore(np1Items, stats, false, keepSubject, false) or ""
									np1W = np1Items[#np1Items] and (np1Items[#np1Items].base or np1Items[#np1Items].w)
								end
							end
							local synthJa = np2Ja .. "と" .. (exact and "まったく同じ" or "同じ") .. np1Ja
							local sub = {}
							for m = 1, k - 1 do sub[#sub + 1] = items[m] end
							sub[#sub + 1] = {
								kind = "word", w = np1W or "thing", base = np1W or "thing", orig = np1W or "thing",
								entry = { pos = "n", ja = synthJa },
							}
							local text = translateCore(sub, stats, questionMark, keepSubject, isLast)
							if text and text ~= "" then return text, questionMark end
						end
					end
				end
			end
		end

		-- "<Subj> <be> [not] [just] as <adj> as <clause>":
		-- "normal vSS is not as hard as people say", "this dungeon is not as bad as I thought"
		for k = 2, n - 4 do
			if W(items[k]) == "as" and items[k + 1] and items[k + 1].kind == "word" and items[k + 1].entry
				and (items[k + 1].entry.pos == "a" or (items[k + 1].entry.alts and items[k + 1].entry.alts.a))
				and W(items[k + 2]) == "as" and k + 4 <= n then
				local rhsItems = Slice(items, k + 3, n)
				-- Only fire when RHS is a clause (has a verb), leaving NP comparisons to Grammar.lua
				local hasVerb = false
				for _, r in ipairs(rhsItems) do
					if r.kind == "word" and r.entry and (r.entry.pos == "v" or (r.entry.alts and r.entry.alts.v) or r.infl == "past" or r.infl == "s") then
						hasVerb = true break
					end
				end
				if hasVerb then
					local bec = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
					for _, r in ipairs(rhsItems) do bec[#bec + 1] = r end
					local rhsJa = translateCore(bec, stats, false, keepSubject, false)
					if rhsJa and rhsJa ~= "" and rhsJa:sub(-6) == "ので" then
						local rhsPlain = rhsJa:sub(1, -7)
						local isNeg = false
						local isNowhereNear = (k >= 3 and W(items[k - 2]) == "nowhere" and W(items[k - 1]) == "near")
						local isNotNearly = (k >= 2 and W(items[k - 1]) == "not nearly")
						if isNowhereNear or isNotNearly then isNeg = true end
						for m = 1, k - 1 do
							local wm = W(items[m])
							if wm == "not" or wm == "never" then isNeg = true break end
						end
						local sub = {}
						for m = 1, k - 1 do
							if isNowhereNear and (m == k - 2 or m == k - 1) then
								if m == k - 2 then sub[#sub + 1] = { kind = "word", w = "not", base = "not", orig = "not" } end
							elseif isNotNearly and m == k - 1 then
								sub[#sub + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
							elseif not (m == k - 1 and W(items[m]) == "just") then
								sub[#sub + 1] = items[m]
							end
						end
						sub[#sub + 1] = {
							kind = "word", w = "very", base = "as_clause", orig = "as",
							entry = { pos = "adv", ja = ((isNowhereNear or isNotNearly) and "全く" or "") .. rhsPlain .. (isNeg and "ほど" or "のと同じくらい") },
						}
						sub[#sub + 1] = items[k + 1]
						local text = translateCore(sub, stats, questionMark, keepSubject, isLast)
						if text and text ~= "" then return text, questionMark end
					end
				end
			end
		end

		-- Single-clause "not only <A> but [also] <B>": "this set is not only cheap but also strong"
		for k = 2, n - 2 do
			local notOnlyEnd
			if W(items[k]) == "not only" then notOnlyEnd = k
			elseif W(items[k]) == "not" and W(items[k + 1]) == "only" then notOnlyEnd = k + 1 end
			if notOnlyEnd then
				local butIdx
				for m = notOnlyEnd + 2, n - 1 do
					if W(items[m]) == "but" then butIdx = m break end
				end
				if butIdx then
					local bStart = W(items[butIdx + 1]) == "also" and (butIdx + 2) or (butIdx + 1)
					if bStart <= n then
						local part1Items = {
							{ kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") },
						}
						for m = 1, k - 1 do part1Items[#part1Items + 1] = items[m] end
						for m = notOnlyEnd + 1, butIdx - 1 do part1Items[#part1Items + 1] = items[m] end
						local t1 = translateCore(part1Items, stats, false, keepSubject, false)
						if t1 and t1 ~= "" and t1:sub(-6) == "ので" then
							local head1 = t1:sub(1, -7) .. "だけでなく"
							local part2Items = {}
							local prevW = W(items[k - 1])
							local isBe = prevW and ({ is = true, are = true, was = true, were = true, am = true })[prevW]
							if isBe then
								local subjIt = (k == 3 and items[1] and items[1].kind == "word"
									and ({ i = true, you = true, he = true, she = true, we = true, they = true })[W(items[1]) or ""])
									and items[1]
									or { kind = "word", w = "it", base = "it", orig = "it", entry = LookupNormal("it") }
								part2Items[#part2Items + 1] = subjIt
								part2Items[#part2Items + 1] = items[k - 1]
							else
								for m = 1, k - 1 do part2Items[#part2Items + 1] = items[m] end
							end
							for m = bStart, n do part2Items[#part2Items + 1] = items[m] end
							local t2, q2 = translateCore(part2Items, stats, questionMark, keepSubject, isLast)
							if t2 and t2 ~= "" then
								return head1 .. "、" .. t2, q2
							end
						end
					end
				end
				break
			end
		end

		-- "if only <clause>" -> "I wish <clause>"
		if w1 == "if" and W(items[2]) == "only" and n >= 4 then
			local sub = {
				{ kind = "word", w = "i", base = "i", orig = "i", entry = LookupNormal("i") },
				{ kind = "word", w = "wish", base = "wish", orig = "wish", entry = LookupNormal("wish") },
			}
			for k = 3, n do sub[#sub + 1] = items[k] end
			local text = translateCore(sub, stats, questionMark, keepSubject, isLast)
			if text and text ~= "" then return text, questionMark end
		end

		-- "mind if I/we <V...>" / "do/would you mind if I/we <V...>"
		local ifIdx
		if w1 == "mind" and W(items[2]) == "if" then ifIdx = 2
		elseif (w1 == "do" or w1 == "would") and W(items[2]) == "you" and W(items[3]) == "mind" and W(items[4]) == "if" then ifIdx = 4 end
		if ifIdx and ifIdx + 2 <= n and (W(items[ifIdx + 1]) == "i" or W(items[ifIdx + 1]) == "we") then
			local sub = {
				{ kind = "word", w = "can", base = "can", orig = "can" },
				items[ifIdx + 1],
			}
			for k = ifIdx + 2, n do
				local itk = items[k]
				-- In "would you mind if I brought my alt?", demote subjunctive past verb to base form for "can I <base>"
				if k == ifIdx + 2 and w1 == "would" and itk.kind == "word" and itk.infl == "past" and itk.base then
					local be = LookupNormal(itk.base)
					if be then
						sub[#sub + 1] = { kind = "word", w = itk.base, base = itk.base, orig = itk.orig, entry = be }
					else
						sub[#sub + 1] = itk
					end
				else
					sub[#sub + 1] = itk
				end
			end
			local text = translateCore(sub, stats, true, keepSubject, isLast)
			if text and text ~= "" then return text, true end
		end

		-- "any idea <wh/if ...>?" -> "do you know <wh/if ...>?"
		if w1 == "any" and W(items[2]) == "idea" and n >= 4 then
			local w3 = W(items[3])
			local WH_OR_IF = { what = true, where = true, when = true, why = true, how = true, who = true, which = true, whose = true,
				["how much"] = true, ["how many"] = true, ["how long"] = true, ["how far"] = true, ["how often"] = true,
				["if"] = true, whether = true }
			if w3 and WH_OR_IF[w3] then
				local sub = {
					{ kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") },
					{ kind = "word", w = "you", base = "you", orig = "you", entry = LookupNormal("you") },
					{ kind = "word", w = "know", base = "know", orig = "know", entry = LookupNormal("know") },
				}
				for k = 3, n do sub[#sub + 1] = items[k] end
				local text = translateCore(sub, stats, true, keepSubject, isLast)
				if text and text ~= "" then return text, true end
			end
		end

		-- "[the] best I/we can do is <RHS>" -> "私(たち)にできる精一杯は<RHS>です"
		local bestIdx = (w1 == "the" and W(items[2]) == "best") and 2 or (w1 == "best" and 1 or nil)
		if bestIdx and n >= bestIdx + 5
			and (W(items[bestIdx + 1]) == "i" or W(items[bestIdx + 1]) == "we")
			and W(items[bestIdx + 2]) == "can" and W(items[bestIdx + 3]) == "do" and W(items[bestIdx + 4]) == "is" then
			local rhs = Slice(items, bestIdx + 5, n)
			local rhsJa = translateCore(rhs, stats, false, keepSubject, false)
			if rhsJa and rhsJa ~= "" then
				return "出せる上限は" .. rhsJa .. "です", false
			end
		end

		-- "count me in for <NP>" -> "<NP>に私も入れてください"
		if (w1 == "count me in" and W(items[2]) == "for" and n >= 3)
			or (w1 == "count" and W(items[2]) == "me" and W(items[3]) == "in" and W(items[4]) == "for" and n >= 5) then
			local start = w1 == "count me in" and 3 or 5
			local rem = NormalizeItems(Slice(items, start, n))
			local npJa
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(rem)
				local bestNP
				for _, a in ipairs(p:NP(1)) do
					if a.stop == #rem + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
				end
				if bestNP then
					local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
					if okNP and txtNP and txtNP ~= "" then npJa = txtNP end
				end
			end
			if not npJa or npJa == "" then npJa = translateCore(rem, stats, false, keepSubject, false) end
			if npJa and npJa ~= "" then return npJa .. "に私も入れてください", false end
		end

		-- "fingers crossed [that] <clause>" -> "うまくいきますように、<clause>"
		if ((w1 == "fingers crossed" and n >= 3) or (w1 == "fingers" and W(items[2]) == "crossed" and n >= 4)) then
			local start = w1 == "fingers crossed" and 2 or 3
			if W(items[start]) == "that" then start = start + 1 end
			if start <= n then
				local text, q = translateCore(NormalizeItems(Slice(items, start, n)), stats, questionMark, keepSubject, isLast)
				if text and text ~= "" then return "うまくいきますように、" .. text, q end
			end
		end

		-- "<subj> is/are [completely/totally/all] up to <person>" -> "<subj>は<person>次第です"
		for k = 2, n - 2 do
			if (W(items[k]) == "is" or W(items[k]) == "are" or W(items[k]) == "was") then
				local uIdx = k + 1
				local advJa = ""
				if W(items[uIdx]) == "completely" or W(items[uIdx]) == "totally" then
					advJa = "完全に"; uIdx = uIdx + 1
				elseif W(items[uIdx]) == "all" then
					advJa = "すべて"; uIdx = uIdx + 1
				end
				if W(items[uIdx]) == "up to" and uIdx < n then
					local subjJa = translateCore(Slice(items, 1, k - 1), stats, false, true, false)
					local rem = Slice(items, uIdx + 1, n)
					local pJa
					if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
						local p = T.Syntax.NewParser(rem)
						local bestNP
						for _, a in ipairs(p:NP(1)) do
							if a.stop == #rem + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
						end
						if bestNP then
							local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
							if okNP and txtNP and txtNP ~= "" then pJa = txtNP end
						end
					end
					if not pJa or pJa == "" then pJa = translateCore(rem, stats, false, true, false) end
					if subjJa and subjJa ~= "" and pJa and pJa ~= "" then
						local cop = W(items[k]) == "was" and "でした" or "です"
						return subjJa .. "は" .. advJa .. pJa .. "次第" .. cop, questionMark
					end
				end
			end
		end

		-- "so <aux> <pron>" / "neither/nor <aux> <pron>" ("so do I!", "neither have I.")
		if n == 3 and (w1 == "so" or w1 == "neither" or w1 == "nor") then
			local AUX_AGREE = { ["do"] = true, does = true, did = true, am = true, is = true, are = true, was = true, were = true,
				have = true, has = true, had = true, can = true, could = true, will = true, would = true }
			local w2, w3 = W(items[2]), W(items[3])
			if w2 and AUX_AGREE[w2] and w3 then
				local PRON_JA = { i = "私", we = "私たち", you = "あなた", he = "彼", she = "彼女", they = "彼ら" }
				local pJa = PRON_JA[w3]
				if pJa then
					if w1 == "so" then
						return pJa .. (w3 == "i" and "もです" or "もそうです"), false
					else
						return pJa .. "も同じです", false
					end
				end
			end
		end

		-- "<subj> <be> [not] [really/very] into <NP>" ("I am not really into PvP", "he is really into housing")
		for k = 2, n - 2 do
			local wk = W(items[k])
			if wk == "am" or wk == "is" or wk == "are" or wk == "was" or wk == "were" then
				local p = k + 1
				local neg, really = false, false
				if W(items[p]) == "not" then neg = true; p = p + 1 end
				if W(items[p]) == "really" or W(items[p]) == "very" then really = true; p = p + 1 end
				if W(items[p]) == "into" and p < n then
					local sub = {}
					for m = 1, k - 1 do sub[#sub + 1] = items[m] end
					local subjJa = (k == 2 and W(items[1]) == "i") and "" or (translateCore(sub, stats, false, true, false) .. "は")
					local objItems = Slice(items, p + 1, n)
					local objJa
					if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
						local pr = T.Syntax.NewParser(objItems)
						local bestNP
						for _, a in ipairs(pr:NP(1)) do
							if a.stop == #objItems + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
						end
						if bestNP then
							local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
							if okNP and txtNP and txtNP ~= "" then objJa = txtNP end
						end
					end
					if not objJa or objJa == "" then objJa = translateCore(objItems, stats, false, true, false) end
					if objJa and objJa ~= "" then
						local past = (wk == "was" or wk == "were")
						local pred
						if neg then
							pred = (really and "あまり" or "") .. (past and "好きではありませんでした" or "好きではありません")
						else
							pred = (really and "本当に" or "") .. (past and "好きでした" or "好きです")
						end
						return subjJa .. objJa .. (neg and "は" or "が") .. pred, questionMark
					end
				end
			end
		end

		-- "not until <NP> <do/does/did/will/can> <clause>" ("not until phase 3 does the boss spawn meteors")
		if w1 == "not" and W(items[2]) == "until" and n >= 6 then
			local auxIdx
			for k = 4, n - 2 do
				local wk = W(items[k])
				if wk == "do" or wk == "does" or wk == "did" or wk == "will" or wk == "can" or wk == "could" then
					auxIdx = k break
				end
			end
			if auxIdx then
				local npItems = Slice(items, 3, auxIdx - 1)
				local npJa = translateCore(npItems, stats, false, true, false)
				local clItems = Slice(items, auxIdx + 1, n)
				local auxW = W(items[auxIdx])
				if auxW == "will" or auxW == "can" or auxW == "could" then
					-- insert modal after subject (heuristic: after first NP)
					table.insert(clItems, 2, items[auxIdx])
				end
				local clJa = translateCore(clItems, stats, questionMark, keepSubject, isLast)
				if npJa and npJa ~= "" and clJa and clJa ~= "" then
					return npJa .. "になって初めて、" .. clJa, questionMark
				end
			end
		end

		-- "<subj> <be> nothing like <NP>" / "<subj> <be> nowhere near <NP>" (when not "nowhere near as ...")
		for k = 2, n - 3 do
			local wk = W(items[k])
			if wk == "is" or wk == "are" or wk == "was" or wk == "were" or wk == "am" then
				local kind2
				if W(items[k + 1]) == "nothing" and W(items[k + 2]) == "like" then kind2 = "nothing_like"
				elseif W(items[k + 1]) == "nowhere" and W(items[k + 2]) == "near" and W(items[k + 3]) ~= "as" then kind2 = "nowhere_near" end
				if kind2 and k + 3 <= n then
					local subjItems = Slice(items, 1, k - 1)
					local objItems = Slice(items, k + 3, n)
					local subjJa = translateCore(subjItems, stats, false, true, false)
					local objJa
					if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
						local p = T.Syntax.NewParser(objItems)
						local bestNP
						for _, a in ipairs(p:NP(1)) do
							if a.stop == #objItems + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
						end
						if bestNP then
							local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
							if okNP and txtNP and txtNP ~= "" then objJa = txtNP end
						end
					end
					if not objJa or objJa == "" then objJa = translateCore(objItems, stats, false, true, false) end
					if subjJa and subjJa ~= "" and objJa and objJa ~= "" then
						local past = (wk == "was" or wk == "were")
						if kind2 == "nothing_like" then
							return subjJa .. "は" .. objJa .. (past and "とはまったく違いました" or "とはまったく違います"), questionMark
						else
							return subjJa .. "は" .. objJa .. (past and "には程遠かったです" or "には程遠いです"), questionMark
						end
					end
				end
			end
		end

		-- "I am afraid [that] <clause>" -> "申し訳ありませんが、<clause>"
		if w1 == "i" and W(items[2]) == "am" and W(items[3]) == "afraid" and n >= 5 then
			local clStart = W(items[4]) == "that" and 5 or 4
			if clStart + 1 <= n then
				local rem = NormalizeItems(Slice(items, clStart, n))
				local text, q = translateCore(rem, stats, questionMark, keepSubject, isLast)
				if text and text ~= "" then return "申し訳ありませんが、" .. text, q end
			end
		end

		-- "see you <time/PP/adv>" ("see you at 9", "see you in 10 mins", "see you there") -> "<time/PP/adv>また会いましょう"
		if w1 == "see" and W(items[2]) == "you" and n >= 3 then
			local rem = Slice(items, 3, n)
			local remJa
			if #rem == 2 and W(rem[1]) == "at" and rem[2].kind == "num" and (tonumber(rem[2].v) or 99) <= 24 then
				remJa = rem[2].v .. "時に"
			elseif T.Syntax and T.Syntax.NewParser and T.Syntax.G then
				local p = T.Syntax.NewParser(rem)
				local bestPP
				for _, a in ipairs(p:PP(1)) do
					if a.stop == #rem + 1 and (not bestPP or a.score > bestPP.score) then bestPP = a end
				end
				if bestPP then
					local okPP, txtPP = pcall(T.Syntax.G.PPText, bestPP.node, {})
					if okPP and txtPP and txtPP ~= "" then remJa = txtPP end
				end
				if not remJa and #rem == 1 and rem[1].kind == "word" and rem[1].entry and rem[1].entry.pos == "adv" then
					remJa = rem[1].entry.ja .. (rem[1].entry.place and "で" or "")
				end
			end
			if remJa and remJa ~= "" then return remJa .. "また会いましょう", false end
		end

		-- "make sure not to <V...> [before/if/when/until <cl>]" -> "[<cl>、]必ず<V (plain neg)>ようにしてください"
		if (w1 == "make sure" or (w1 == "make" and W(items[2]) == "sure")) then
			local nextIdx = w1 == "make sure" and 2 or 3
			if W(items[nextIdx]) == "not" and W(items[nextIdx + 1]) == "to" and nextIdx + 2 <= n then
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
					local rem = Slice(items, nextIdx, n)
					local subSplit
					for m = 3, #rem - 2 do
						local wm = W(rem[m])
						if wm == "before" or wm == "after" or wm == "if" or wm == "when" or wm == "until" or wm == "while" then subSplit = m break end
					end
					local headItems = subSplit and Slice(rem, 1, subSplit - 1) or rem
					local tailJa = ""
					if subSplit then
						local tSub = translateCore(Slice(rem, subSplit, #rem), stats, false, keepSubject, false)
						if tSub and tSub ~= "" then tailJa = tSub .. "、" end
					end
					local p = T.Syntax.NewParser(headItems)
					for _, inf in ipairs(p:Inf(1)) do
						if inf.stop == #headItems + 1 then
							local okI, txt = pcall(T.Syntax.G.InfText, inf.node, { style = "plain", subordinate = true, noSubject = true })
							if okI and txt and txt ~= "" then
								return tailJa .. "必ず" .. txt .. "ようにしてください", false
							end
						end
					end
				end
			end
		end

		-- "rather than <V-ing ...>" -> "<V-ing (attr)>より"
		if ((w1 == "rather than" and n >= 2) or (w1 == "rather" and W(items[2]) == "than" and n >= 3)) then
			local startIdx = (w1 == "rather than") and 2 or 3
			local rem = Slice(items, startIdx, n)
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local p = T.Syntax.NewParser(rem)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #rem + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" then
							return txt .. "より", false
						end
					end
				end
			end
		end

		-- "do not bother <V-ing...>" -> "わざわざ<V-ing>必要はありません"
		if w1 == "do" and W(items[2]) == "not" and W(items[3]) == "bother" and n >= 4 then
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local rem = Slice(items, 4, n)
				local p = T.Syntax.NewParser(rem)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #rem + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" then
							return "わざわざ" .. txt .. "必要はありません", false
						end
					end
				end
			end
		end

		-- Non-restrictive relative ", which ..." (without "?"):
		--   "which means [that] <cl>" -> "つまり<cl>"
		--   "which is why <cl>" -> "だから<cl>"
		--   "in which case <cl>" -> "その場合は<cl>"
		--   "which <V...>" -> "それは<V...>"
		if not questionMark then
			if w1 == "in" and W(items[2]) == "which" and W(items[3]) == "case" and n >= 5 then
				local rem = Slice(items, 4, n)
				local t = translateCore(rem, stats, false, keepSubject, isLast)
				if t and t ~= "" then return "その場合は" .. t, false end
			elseif w1 == "which" and n >= 3 then
				local w2 = W(items[2])
				if (w2 == "means" or w2 == "meant") and n >= 4 then
					local startIdx = W(items[3]) == "that" and 4 or 3
					local rem = Slice(items, startIdx, n)
					local t = translateCore(rem, stats, false, keepSubject, isLast)
					if t and t ~= "" then return "つまり" .. t, false end
				elseif (w2 == "is" or w2 == "was") and W(items[3]) == "why" and n >= 5 then
					local rem = Slice(items, 4, n)
					local t = translateCore(rem, stats, false, keepSubject, isLast)
					if t and t ~= "" then return "だから" .. t, false end
				elseif w2 == "is" or w2 == "was" or w2 == "makes" or w2 == "made" or w2 == "explains" or w2 == "explained"
					or w2 == "helps" or w2 == "gives" or w2 == "causes" or w2 == "sounds" or w2 == "seems" or w2 == "feels" then
					local sub = { { kind = "word", w = "that", base = "that", orig = "that", entry = LookupNormal("that") } }
					for m = 2, n do sub[#sub + 1] = items[m] end
					local t = translateCore(NormalizeItems(sub), stats, false, keepSubject, isLast)
					if t and t ~= "" then return t, false end
				end
			end
		end

		-- "<subj> (am/is/are/would be) better off <V-ing...>" -> "<V-ing (past)>方がいいです"
		for k = 2, n - 3 do
			if W(items[k]) == "better" and W(items[k + 1]) == "off" then
				local auxIdx = k - 1
				local prevW = W(items[auxIdx])
				local isBeOff = prevW == "am" or prevW == "is" or prevW == "are" or prevW == "be"
				local subjEnd = isBeOff and ((prevW == "be" and auxIdx >= 2 and (W(items[auxIdx - 1]) == "would" or W(items[auxIdx - 1]) == "will")) and (auxIdx - 2) or (auxIdx - 1)) or nil
				if subjEnd and subjEnd >= 1 and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
					local rem = Slice(items, k + 2, n)
					local p = T.Syntax.NewParser(rem)
					for _, g in ipairs(p:Gerund(1)) do
						if g.stop == #rem + 1 then
							local okG, pastTxt = pcall(T.Syntax.G.GerText, g.node, { style = "plain", subordinate = true, noSubject = true, form = { past = true } })
							if okG and pastTxt and pastTxt ~= "" then
								local subjPrefix = ""
								if subjEnd == 1 and W(items[1]) ~= "i" and W(items[1]) ~= "we" and W(items[1]) ~= "you" and items[1].entry then
									subjPrefix = items[1].entry.ja .. "は"
								end
								return subjPrefix .. pastTxt .. "方がいいです", questionMark
							end
						end
					end
				end
				break
			end
		end

		-- "help yourself/yourselves to <NP>" -> "<NP>を自由にどうぞ"
		if w1 == "help" and (W(items[2]) == "yourself" or W(items[2]) == "yourselves") and W(items[3]) == "to" and n >= 4 then
			local npItems = NormalizeItems(Slice(items, 4, n))
			local npTxt
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						npTxt = T.Syntax.G.NPText(r.node, {})
						break
					end
				end
			end
			if not npTxt or npTxt == "" then
				npTxt = translateCore(npItems, stats, false, keepSubject, false)
			end
			if npTxt and npTxt ~= "" then
				return npTxt .. "を自由にどうぞ", questionMark
			end
		end

		-- "there seems/seemed/appears/appeared/happens/happened to be <rest>"
		if w1 == "there" and (W(items[2]) == "seem" or W(items[2]) == "seems" or W(items[2]) == "seemed"
			or W(items[2]) == "appear" or W(items[2]) == "appears" or W(items[2]) == "appeared"
			or W(items[2]) == "happen" or W(items[2]) == "happens" or W(items[2]) == "happened")
			and W(items[3]) == "to" and W(items[4]) == "be" and n >= 5 then
			local v2 = W(items[2])
			local isPast = items[2].infl == "past" or v2 == "seemed" or v2 == "appeared" or v2 == "happened"
			local isHappen = v2 == "happen" or v2 == "happens" or v2 == "happened"
			local beW = isPast and "was" or "is"
			local beEntry = T.Exact(beW) or { pos = "v", ja = "ある", class = "5" }
			local rewritten = {
				items[1],
				{ kind = "word", w = beW, base = "be", orig = beW, entry = beEntry, infl = isPast and "past" or nil },
			}
			for k = 5, n do rewritten[#rewritten + 1] = items[k] end
			local t = translateCore(rewritten, stats, false, keepSubject, false)
			if t and t ~= "" then
				if isHappen then
					return "たまたま" .. t, questionMark
				end
				local plain = T.ToPlain and T.ToPlain(t) or t
				return plain .. (isPast and "ようでした" or "ようです"), questionMark
			end
		end

		-- "it is/was all about <V-ing/NP>" -> "<X>ことがすべてです" / "<NP>がすべてです"
		if w1 == "it" and (W(items[2]) == "is" or W(items[2]) == "was") and W(items[3]) == "all" and W(items[4]) == "about" and n >= 5 then
			local rem = NormalizeItems(Slice(items, 5, n))
			local tail = W(items[2]) == "was" and "がすべてでした" or "がすべてです"
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G then
				local p = T.Syntax.NewParser(rem)
				if T.Syntax.G.GerText then
					for _, g in ipairs(p:Gerund(1)) do
						if g.stop == #rem + 1 then
							local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
							if okG and txt and txt ~= "" then
								return txt .. "こと" .. tail, questionMark
							end
						end
					end
				end
				if T.Syntax.G.NPText then
					for _, r in ipairs(p:NP(1)) do
						if r.stop == #rem + 1 then
							local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
							if okN and txt and txt ~= "" then
								return txt .. tail, questionMark
							end
						end
					end
				end
			end
		end

		-- "it appears/appeared [that] <clause>" -> "<plain cl>ようです/ようでした"
		if w1 == "it" and (W(items[2]) == "appears" or W(items[2]) == "appear" or W(items[2]) == "appeared") and n >= 4 then
			local startIdx = W(items[3]) == "that" and 4 or 3
			if startIdx <= n then
				local rem = NormalizeItems(Slice(items, startIdx, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					if plain:sub(-3) == "だ" then plain = plain:sub(1, -4) .. "な" end
					local isPast = items[2].infl == "past" or W(items[2]) == "appeared"
					return plain .. (isPast and "ようでした" or "ようです"), questionMark
				end
			end
		end

		-- "it is/was worth noting/mentioning/remembering [that] <clause>"
		if w1 == "it" and (W(items[2]) == "is" or W(items[2]) == "was") and W(items[3]) == "worth"
			and (W(items[4]) == "noting" or W(items[4]) == "note" or W(items[4]) == "mentioning" or W(items[4]) == "mention" or W(items[4]) == "remembering" or W(items[4]) == "remember")
			and n >= 6 then
			local startIdx = W(items[5]) == "that" and 6 or 5
			if startIdx <= n then
				local rem = NormalizeItems(Slice(items, startIdx, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					local w4 = W(items[4])
					local tail = (w4 == "noting" or w4 == "note") and "注目に値します"
						or ((w4 == "mentioning" or w4 == "mention") and "言及する価値があります" or "覚えておく価値があります")
					return plain .. "ことは" .. tail, questionMark
				end
			end
		end

		-- "that/this is/was why <clause>" -> "だから<clause>"
		if (w1 == "that" or w1 == "this") and (W(items[2]) == "is" or W(items[2]) == "was") and W(items[3]) == "why" and n >= 5 then
			local rem = Slice(items, 4, n)
			local t, q = translateCore(rem, stats, questionMark, keepSubject, isLast)
			if t and t ~= "" then return "だから" .. t, q end
		end

		-- "chances/odds are [that] <clause>" -> "おそらく<clause>"
		if (w1 == "chances" or w1 == "odds") and W(items[2]) == "are" and n >= 4 then
			local startIdx = W(items[3]) == "that" and 4 or 3
			local rem = Slice(items, startIdx, n)
			local t, q = translateCore(rem, stats, questionMark, keepSubject, isLast)
			if t and t ~= "" then return "おそらく" .. t, q end
		end

		-- "no wonder [that] <clause>" -> "<plain clause>のも無理はありません"
		if w1 == "no" and W(items[2]) == "wonder" and n >= 4 then
			local startIdx = W(items[3]) == "that" and 4 or 3
			local rem = Slice(items, startIdx, n)
			local t = translateCore(rem, stats, false, keepSubject, false)
			if t and t ~= "" then
				local plain = T.ToPlain and T.ToPlain(t) or t
				return plain .. "のも無理はありません", questionMark
			end
		end

		-- "(it) sounds/looks/feels/seems like <clause>" -> "<plain cl>みたいですね / 気がします / ようです"
		local slVerb, slStart
		if (w1 == "sounds" or w1 == "looks" or w1 == "feels" or w1 == "seems") and W(items[2]) == "like" and n >= 4 then
			slVerb, slStart = w1, 3
		elseif (w1 == "sound like" or w1 == "sounds like" or w1 == "look like" or w1 == "looks like" or w1 == "feel like" or w1 == "feels like" or w1 == "seem like" or w1 == "seems like") and n >= 3 then
			slVerb, slStart = w1:match("^(%a+)"), 2
		elseif w1 == "it" and ((W(items[2]) == "sounds" or W(items[2]) == "looks" or W(items[2]) == "feels" or W(items[2]) == "seems") and W(items[3]) == "like" and n >= 5) then
			slVerb, slStart = W(items[2]), 4
		elseif w1 == "it" and (W(items[2]) == "sound like" or W(items[2]) == "look like" or W(items[2]) == "feel like" or W(items[2]) == "seem like") and n >= 4 then
			slVerb, slStart = W(items[2]):match("^(%a+)"), 3
		end
		if slVerb and slStart then
			local rem = NormalizeItems(Slice(items, slStart, n))
			local hasVerb = false
			for _, it2 in ipairs(rem) do
				if it2.kind == "word" and (({ am = true, is = true, are = true, was = true, were = true, have = true, has = true, had = true, will = true, can = true, could = true, would = true, should = true, ["do"] = true, does = true, did = true })[W(it2) or ""]
					or (it2.entry and (it2.entry.pos == "v" or (it2.entry.alts and it2.entry.alts.v)))) then
					hasVerb = true; break
				end
			end
			if hasVerb then
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					if plain:sub(-3) == "だ" then plain = plain:sub(1, -4) .. ((slVerb == "feel" or slVerb == "feels") and "な" or "") end
					local tail = ((slVerb == "feel" or slVerb == "feels") and "気がします") or ((slVerb == "seem" or slVerb == "seems") and "ようです") or "みたいですね"
					return plain .. tail, questionMark
				end
			end
		end

		-- "<prefix> depends/depend on whether/<wh> <clause>" -> "<plain cl>かどうかによります / <embedded wh>によります"
		for k = 2, n - 3 do
			local wk = W(items[k])
			if (wk == "depend on" or wk == "depends on" or (wk == "depend" and W(items[k + 1]) == "on") or (wk == "depends" and W(items[k + 1]) == "on")) then
				local whIdx = (wk == "depend on" or wk == "depends on") and (k + 1) or (k + 2)
				local whW = W(items[whIdx])
				local past = items[k].infl == "past"
				if whW == "whether" and whIdx + 2 <= n then
					local rem = NormalizeItems(Slice(items, whIdx + 1, n))
					local t = translateCore(rem, stats, false, keepSubject, false)
					if t and t ~= "" then
						local plain = T.ToPlain and T.ToPlain(t) or t
						return plain .. "かどうかに" .. (past and "よりました" or "よります"), questionMark
					end
				elseif ({ ["how much"] = true, ["how many"] = true, ["how long"] = true, ["how fast"] = true, how = true, what = true, which = true, who = true, where = true, when = true })[whW or ""] and whIdx + 2 <= n then
					local sub = {
						{ kind = "word", w = "tell", base = "tell", orig = "tell", entry = LookupNormal("tell") },
						{ kind = "word", w = "me", base = "me", orig = "me", entry = LookupNormal("me") },
					}
					for m = whIdx, n do sub[#sub + 1] = items[m] end
					local t = translateCore(sub, stats, false, keepSubject, false)
					if t and t:sub(-21) == "教えてください" then
						return t:sub(1, -22) .. "に" .. (past and "よりました" or "よります"), questionMark
					end
				end
				break
			end
		end

		-- "there is no way [that] <clause>" / "not a chance [that] <clause>" / "no way/shot [that] <clause>" / "ain't no way <clause>" -> "<plain clause>なんてありえません"
		if ((w1 == "there" and (W(items[2]) == "is" or W(items[2]) == "was") and (W(items[3]) == "no way" or (W(items[3]) == "no" and W(items[4]) == "way")))
			or (w1 == "not" and W(items[2]) == "a" and W(items[3]) == "chance")
			or ((w1 == "no way" or w1 == "no shot") and n >= 4)
			or (w1 == "no" and (W(items[2]) == "way" or W(items[2]) == "shot") and n >= 5)
			or (w1 == "ai" and W(items[2]) == "not" and ((W(items[3]) == "no way" and n >= 6) or (W(items[3]) == "no" and W(items[4]) == "way" and n >= 7)))
			or (w1 == "aint" and ((W(items[2]) == "no way" and n >= 5) or (W(items[2]) == "no" and W(items[3]) == "way" and n >= 6)))) then
			local startIdx
			if w1 == "not" then
				startIdx = 4
			elseif w1 == "ai" then
				startIdx = (W(items[3]) == "no way") and 4 or 5
			elseif w1 == "aint" then
				startIdx = (W(items[2]) == "no way") and 3 or 4
			elseif w1 == "no way" or w1 == "no shot" then
				startIdx = 2
			elseif w1 == "no" then
				startIdx = 3
			elseif W(items[3]) == "no way" then
				startIdx = 4
			else
				startIdx = 5
			end
			if W(items[startIdx]) == "that" then startIdx = startIdx + 1 end
			if startIdx <= n - 1 then
				local rem = Slice(items, startIdx, n)
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return plain .. "なんてありえません", questionMark
				end
			end
		end

		-- "why not [just] <V ...>?" -> "why do not we [just] <V ...>?"
		if w1 == "why" and W(items[2]) == "not" and n >= 3 then
			local sub = {
				items[1],
				{ kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") },
				items[2],
				{ kind = "word", w = "we", base = "we", orig = "we", entry = LookupNormal("we") },
			}
			for m = 3, n do sub[#sub + 1] = items[m] end
			local text = translateCore(sub, stats, true, keepSubject, isLast)
			if text and text ~= "" then return text, true end
		end

		-- "how about we <cl>?" / "what do you say we <cl>?" -> "<cl (plain)>のはどうですか"
		local propStart
		if (w1 == "how" or w1 == "what") and W(items[2]) == "about" and W(items[3]) == "we" and n >= 4 then
			propStart = 3
		elseif w1 == "what" and W(items[2]) == "do" and W(items[3]) == "you" and W(items[4]) == "say" and W(items[5]) == "we" and n >= 6 then
			propStart = 5
		end
		if propStart then
			local sub = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
			for m = propStart, n do sub[#sub + 1] = items[m] end
			local t = translateCore(sub, stats, false, keepSubject, false)
			if t and t:sub(-6) == "ので" then
				return t:sub(1, -7) .. "のはどうですか", true
			end
		end

		-- "is there any chance [that] <cl>?" -> "<cl (plain)>可能性はありますか"
		if w1 == "is" and W(items[2]) == "there" and W(items[3]) == "any" and W(items[4]) == "chance" and n >= 6 then
			local startIdx = W(items[5]) == "that" and 6 or 5
			if startIdx <= n then
				local rem = NormalizeItems(Slice(items, startIdx, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return plain .. "可能性はありますか", true
				end
			end
		end

		-- "why bother <V-ing ...> [if/when <cl>]?" -> "[もし<cl>なら、]わざわざ<V>意味がありますか"
		if w1 == "why" and W(items[2]) == "bother" and n >= 3 then
			local rem = Slice(items, 3, n)
			local subSplit
			for m = 2, #rem - 2 do
				if W(rem[m]) == "if" or W(rem[m]) == "when" then subSplit = m break end
			end
			local headItems = subSplit and Slice(rem, 1, subSplit - 1) or rem
			local tailJa = ""
			if subSplit then
				local tj = translateCore(Slice(rem, subSplit, #rem), stats, false, keepSubject, false)
				if tj and tj ~= "" then tailJa = tj .. "、" end
			end
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local p = T.Syntax.NewParser(headItems)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #headItems + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" then
							return tailJa .. "わざわざ" .. txt .. "意味がありますか", true
						end
					end
				end
			end
		end

		-- "there is/was no point [in] <V-ing ...> [before/if/when <cl>]" -> "<V>ことには意味がありません(でした)"
		if w1 == "there" and (W(items[2]) == "is" or W(items[2]) == "was") and W(items[3]) == "no" and W(items[4]) == "point" and n >= 5 then
			local past = W(items[2]) == "was"
			local startIdx = W(items[5]) == "in" and 6 or 5
			if startIdx <= n and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local rem = Slice(items, startIdx, n)
				local subSplit
				for m = 2, #rem - 2 do
					if W(rem[m]) == "before" or W(rem[m]) == "if" or W(rem[m]) == "when" or W(rem[m]) == "until" then subSplit = m break end
				end
				local headItems = subSplit and Slice(rem, 1, subSplit - 1) or rem
				local tailJa = ""
				if subSplit then
					local tj = translateCore(Slice(rem, subSplit, #rem), stats, false, keepSubject, false)
					if tj and tj ~= "" then tailJa = tj .. "、" end
				end
				local p = T.Syntax.NewParser(headItems)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #headItems + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" then
							return tailJa .. txt .. "ことには意味が" .. (past and "ありませんでした" or "ありません"), questionMark
						end
					end
				end
			end
		end

		-- "what is/was the point of <V-ing/NP ...>?" -> "<X>する意味は何ですか"
		if w1 == "what" and (W(items[2]) == "is" or W(items[2]) == "was") and W(items[3]) == "the" and W(items[4]) == "point" and W(items[5]) == "of" and n >= 6 then
			local past = W(items[2]) == "was"
			local rem = Slice(items, 6, n)
			local ifSplit
			for m = 2, #rem - 2 do
				if W(rem[m]) == "if" or W(rem[m]) == "when" then ifSplit = m break end
			end
			local headItems = ifSplit and Slice(rem, 1, ifSplit - 1) or rem
			local tailJa = ""
			if ifSplit then
				local tj = translateCore(Slice(rem, ifSplit, #rem), stats, false, keepSubject, false)
				if tj and tj ~= "" then tailJa = tj .. "、" end
			end
			local headJa
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local p = T.Syntax.NewParser(headItems)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #headItems + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" then headJa = txt end
					end
				end
			end
			if not headJa then
				local rawH = translateCore(headItems, stats, false, keepSubject, false)
				if rawH and rawH ~= "" then
					headJa = rawH:gsub("しています$", "する"):gsub("ています$", "る"):gsub("ます$", "る")
				end
			end
			if headJa and headJa ~= "" then
				return tailJa .. headJa .. "意味は" .. (past and "何でしたか" or "何ですか"), true
			end
		end

		-- "it does/did not matter whether <clause>" -> "<clause (plain)>かどうかは関係ありません(でした)"
		if w1 == "it" and (W(items[2]) == "does" or W(items[2]) == "did") and W(items[3]) == "not" and W(items[4]) == "matter"
			and W(items[5]) == "whether" and n >= 7 then
			local past = W(items[2]) == "did"
			local sub = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
			for m = 6, n do sub[#sub + 1] = items[m] end
			local t = translateCore(sub, stats, false, keepSubject, false)
			if t and t:sub(-6) == "ので" then
				return t:sub(1, -7) .. "かどうかは関係" .. (past and "ありませんでした" or "ありません"), questionMark
			end
		end

		-- "it goes without saying [that] <clause>" -> "<clause (plain)>のは言うまでもありません"
		if w1 == "it" and W(items[2]) == "goes" and W(items[3]) == "without" and W(items[4]) == "saying" and n >= 6 then
			local startIdx = W(items[5]) == "that" and 6 or 5
			if startIdx <= n then
				local sub = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
				for m = startIdx, n do sub[#sub + 1] = items[m] end
				local t = translateCore(sub, stats, false, keepSubject, false)
				if t and t:sub(-6) == "ので" then
					return t:sub(1, -7) .. "のは言うまでもありません", questionMark
				end
			end
		end

		-- "it makes/made sense [that] <clause>" -> "<clause (plain)>のは納得がいきます(でした)"
		if w1 == "it" and (W(items[2]) == "makes" or W(items[2]) == "made") and W(items[3]) == "sense" and n >= 5 then
			local past = W(items[2]) == "made"
			local startIdx = W(items[4]) == "that" and 5 or 4
			if startIdx <= n then
				local sub = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
				for m = startIdx, n do sub[#sub + 1] = items[m] end
				local t = translateCore(sub, stats, false, keepSubject, false)
				if t and t:sub(-6) == "ので" then
					return t:sub(1, -7) .. "のは" .. (past and "納得がいきました" or "納得がいきます"), questionMark
				end
			end
		end

		-- "it is/was <adj / a shame / a pity> that <clause>" -> "<clause (plain)>のは<adj>です"
		if w1 == "it" and (W(items[2]) == "is" or W(items[2]) == "was") and n >= 6 then
			local past = W(items[2]) == "was"
			local adjJa, adjClass, thatIdx
			if (W(items[3]) == "a" or W(items[3]) == "an") and (W(items[4]) == "shame" or W(items[4]) == "pity") and W(items[5]) == "that" then
				adjJa, adjClass, thatIdx = "残念", "na", 5
			elseif items[3].kind == "word" and items[3].entry and W(items[4]) == "that"
				and (items[3].entry.pos == "a" or (items[3].entry.alts and items[3].entry.alts.a)) then
				local ae = items[3].entry.pos == "a" and items[3].entry or items[3].entry.alts.a
				adjJa, adjClass, thatIdx = ae.ja, ae.class, 4
			end
			if adjJa and thatIdx and thatIdx < n then
				local sub = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
				for m = thatIdx + 1, n do sub[#sub + 1] = items[m] end
				local t = translateCore(sub, stats, false, keepSubject, false)
				local plain
				if t and t:sub(-6) == "ので" then
					plain = t:sub(1, -7)
				else
					local t2 = translateCore(Slice(items, thatIdx + 1, n), stats, false, keepSubject, false)
					if t2 and t2 ~= "" then
						plain = T.ToPlain and T.ToPlain(t2) or t2
						if plain:sub(-3) == "だ" then plain = plain:sub(1, -4) .. "な" end
					end
				end
				if plain and plain ~= "" then
					return plain .. "のは" .. T.Copula(adjJa, adjClass or "na", { past = past }), questionMark
				end
			end
		end

		-- "the problem/thing/issue/point/truth/good news/bad news/reason [...] is/was [that] <clause>"
		if w1 == "the" and n >= 5 then
			local isIdx
			for k = 3, n - 2 do
				if W(items[k]) == "is" or W(items[k]) == "was" then isIdx = k break end
			end
			if isIdx then
				local past = W(items[isIdx]) == "was"
				local headW = W(items[isIdx - 1])
				local lhsStart = W(items[isIdx + 1]) == "that" and (isIdx + 2) or (isIdx + 1)
				local isReason = W(items[2]) == "reason"
				local isCleftNoun = isReason or headW == "problem" or headW == "thing" or headW == "issue"
					or headW == "point" or headW == "truth" or headW == "news"
				if isCleftNoun and lhsStart <= n - 1 then
					local rhsItems = Slice(items, lhsStart, n)
					local rhsJa = translateCore(rhsItems, stats, false, keepSubject, false)
					if rhsJa and rhsJa ~= "" then
						if isIdx == 3 and headW == "thing" then
							return "実は" .. rhsJa, questionMark
						end
						local lhsItems = Slice(items, 1, isIdx - 1)
						local lhsJa
						if isReason and isIdx > 3 then
							-- "the reason [why] we wiped": translate via Syntax NP
							if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
								local p = T.Syntax.NewParser(lhsItems)
								local bestNP
								for _, a in ipairs(p:NP(1)) do
									if a.stop == #lhsItems + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
								end
								if bestNP then
									local okN, txt = pcall(T.Syntax.G.NPText, bestNP.node, "subject", {})
									if okN and txt and txt ~= "" then lhsJa = txt end
								end
							end
						elseif T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
							local p = T.Syntax.NewParser(lhsItems)
							local bestNP
							for _, a in ipairs(p:NP(1)) do
								if a.stop == #lhsItems + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
							end
							if bestNP then
								local okN, txt = pcall(T.Syntax.G.NPText, bestNP.node, "subject", {})
								if okN and txt and txt ~= "" then lhsJa = txt end
							end
						end
						if lhsJa and lhsJa ~= "" then
							local plain = T.ToPlain and T.ToPlain(rhsJa) or rhsJa
							local suf = (lhsStart > isIdx + 1) and "ということ" or "こと"
							return lhsJa .. "は" .. plain .. suf .. (past and "でした" or "です"), questionMark
						end
					end
				end
			end
		end

		-- "cod me [anytime]" / "can you cod me <NP>?"
		if w1 == "cod" and W(items[2]) == "me" then
			if n == 2 then return "代金引換で送ってください", false end
			if n == 3 and W(items[3]) == "anytime" then return "いつでも代金引換で送ってください", false end
		end
		if (w1 == "can" or w1 == "could") and W(items[2]) == "you" and W(items[3]) == "cod" and W(items[4]) == "me" and n >= 5 then
			local endIdx = n
			local priceSuffix = ""
			-- Trailing "at <price> [each]" ("at 50k each", "at 10k")
			if endIdx >= 7 and W(items[endIdx]) == "each" and W(items[endIdx - 2]) == "at" then
				local pTok = items[endIdx - 1]
				local pTxt = pTok.formatted or pTok.v or pTok.orig
				if pTxt then
					priceSuffix = "1つ" .. pTxt .. "で"
					endIdx = endIdx - 3
				end
			elseif endIdx >= 6 and W(items[endIdx - 1]) == "at" then
				local pTok = items[endIdx]
				local pTxt = pTok.formatted or pTok.v or pTok.orig
				if pTxt then
					priceSuffix = pTxt .. "で"
					endIdx = endIdx - 2
				end
			end
			local rem = NormalizeItems(Slice(items, 5, endIdx))
			local itemJa
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(rem)
				local bestNP
				for _, a in ipairs(p:NP(1)) do
					if a.stop == #rem + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
				end
				if bestNP then
					local okN, txt = pcall(T.Syntax.G.NPText, bestNP.node, "object", {})
					if okN and txt and txt ~= "" then itemJa = txt end
				end
			end
			itemJa = itemJa or ParseItemSpan(items, 5, endIdx)
			if itemJa then return itemJa .. "を" .. priceSuffix .. "代金引換で送ってもらえますか", true end
		end

		-- "wts/wtb <qty1> <item1> and <qty2> <item2>"
		if (w1 == "wts" or w1 == "wtb") and n >= 6 and items[2].kind == "num" then
			local andIdx
			for k = 4, n - 2 do
				if W(items[k]) == "and" and items[k + 1].kind == "num" then andIdx = k break end
			end
			if andIdx then
				local it1 = ParseItemSpan(items, 3, andIdx - 1)
				local it2 = ParseItemSpan(items, andIdx + 2, n)
				if it1 and it2 then
					local verb = w1 == "wts" and "売ります" or "買いたいです"
					return items[2].v .. "個の" .. it1 .. "と" .. items[andIdx + 1].v .. "個の" .. it2 .. "を" .. verb, false
				end
			end
		end

		-- Slang "you guys/he/she/they are/is cracked" -> 上手すぎます
		if n <= 4 and W(items[n]) == "cracked" and n >= 3
			and (W(items[n - 1]) == "are" or W(items[n - 1]) == "is") then
			local subjW = W(items[1])
			if subjW == "you" or subjW == "you guys" or subjW == "he" or subjW == "she" or subjW == "they" then
				local who = ({ ["you"] = "あなたたちは", ["you guys"] = "みんなは", he = "彼は", she = "彼女は", they = "彼らは" })[subjW]
				return who .. "上手すぎます", questionMark
			end
		end

		-- "there is/was nothing left to <V...>" -> "<V>ことは何も残っていません"
		if w1 == "there" and (W(items[2]) == "is" or W(items[2]) == "was") and W(items[3]) == "nothing"
			and W(items[4]) == "left" and W(items[5]) == "to" and n >= 6 then
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
				local rem = Slice(items, 5, n)
				local p = T.Syntax.NewParser(rem)
				for _, inf in ipairs(p:Inf(1)) do
					if inf.stop == #rem + 1 then
						local okI, txt = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
						if okI and txt and txt ~= "" then
							local past = W(items[2]) == "was"
							return txt .. "ことは何も残って" .. (past and "いませんでした" or "いません"), questionMark
						end
					end
				end
			end
		end

		-- "<subj> have/has/had nowhere to <V...>" -> "<subj>は<V>場所がどこにもありません"
		for k = 2, n - 3 do
			local wk = W(items[k])
			if (wk == "have" or wk == "has" or wk == "had") and W(items[k + 1]) == "nowhere" and W(items[k + 2]) == "to" then
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText and T.Syntax.G.NPText then
					local subjItems = Slice(items, 1, k - 1)
					local infItems = Slice(items, k + 2, n)
					local subjJa
					if #subjItems == 1 and (W(subjItems[1]) == "i" or W(subjItems[1]) == "we") then
						subjJa = ""
					elseif #subjItems == 1 and subjItems[1].entry then
						subjJa = subjItems[1].entry.ja .. "は"
					else
						local sp = T.Syntax.NewParser(subjItems)
						local bestS
						for _, a in ipairs(sp:NP(1)) do
							if a.stop == #subjItems + 1 and (not bestS or a.score > bestS.score) then bestS = a end
						end
						if bestS then
							local okS, sTxt = pcall(T.Syntax.G.NPText, bestS.node, "subject", {})
							if okS and sTxt and sTxt ~= "" then subjJa = sTxt .. "は" end
						end
					end
					local ip = T.Syntax.NewParser(infItems)
					for _, inf in ipairs(ip:Inf(1)) do
						if inf.stop == #infItems + 1 then
							local okI, iTxt = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
							if okI and iTxt and iTxt ~= "" and subjJa ~= nil then
								local past = wk == "had"
								return subjJa .. iTxt .. "場所がどこにも" .. (past and "ありませんでした" or "ありません"), questionMark
							end
						end
					end
				end
				break
			end
		end

		-- "no matter where/who/when/what <clause>" -> "どこで/誰が/いつ/何を<clause (te)>も"
		if ((w1 == "no" and W(items[2]) == "matter") or w1 == "no matter") and n >= 4 then
			local whIdx = w1 == "no matter" and 2 or 3
			local whW = W(items[whIdx])
			local WH_PREFIX = { where = "どこに", who = "誰が", when = "いつ", what = "何を" }
			if whW and WH_PREFIX[whW] and whIdx < n then
				local rem = Slice(items, whIdx + 1, n)
				local innerCl
				if whW == "who" then
					-- "who joins": add dummy subject "he" and strip it after translating to te-form
					innerCl = { { kind = "word", w = "he", base = "he", orig = "he", entry = LookupNormal("he") } }
					for _, it in ipairs(rem) do innerCl[#innerCl + 1] = it end
				else
					innerCl = rem
				end
				if T.Syntax and T.Syntax.Parse and T.Syntax.G and T.Syntax.G.Clause then
					local parsed = T.Syntax.Parse(innerCl)
					if parsed and parsed.parts and #parsed.parts == 1 then
						local okC, te = pcall(T.Syntax.G.Clause, parsed.parts[1].clause, { style = "te", subordinate = true, noSubject = (whW == "who") or nil })
						if okC and te and (te:sub(-3) == "て" or te:sub(-3) == "で") then
							return WH_PREFIX[whW] .. te .. "も", false
						end
					end
				end
			elseif whW == "how long" and whIdx + 2 <= n and W(items[whIdx + 1]) == "it" and (W(items[whIdx + 2]) == "takes" or W(items[whIdx + 2]) == "take") then
				return "どれほど長くかかっても", false
			elseif whW == "how" and whIdx + 2 <= n then
				local degIt = items[whIdx + 1]
				local degW = W(degIt)
				local DEG_ADV = { hard = "一生懸命", long = "長く", much = "多く", many = "多く", fast = "速く", far = "遠く", often = "頻繁に", late = "遅く", early = "早く" }
				local degJa = DEG_ADV[degW or ""]
				if not degJa and degIt and degIt.entry and degIt.entry.pos == "a" then
					if degIt.entry.class == "i" then degJa = degIt.entry.ja:sub(1, -4) .. "く"
					elseif degIt.entry.class == "na" then degJa = degIt.entry.ja .. "に" end
				end
				if degJa and T.Syntax and T.Syntax.Parse and T.Syntax.G and T.Syntax.G.Clause then
					local rem = Slice(items, whIdx + 2, n)
					local parsed = T.Syntax.Parse(rem)
					if parsed and parsed.parts and #parsed.parts == 1 then
						local okC, te = pcall(T.Syntax.G.Clause, parsed.parts[1].clause, { style = "te", subordinate = true })
						if okC and te and (te:sub(-3) == "て" or te:sub(-3) == "で") then
							return "どれほど" .. degJa .. te .. "も", false
						end
					end
				end
			end
		end

		-- "no matter what <N> <clause>" ("no matter what class you play") -> "どんな<N>を<cl (te)>も"
		if w1 == "no matter what" and n >= 4 and items[2].kind == "word" and items[2].entry and items[2].entry.pos == "n" then
			local rem = Slice(items, 3, n)
			if T.Syntax and T.Syntax.Parse and T.Syntax.G and T.Syntax.G.Clause then
				local parsed = T.Syntax.Parse(rem)
				if parsed and parsed.parts and #parsed.parts == 1 then
					local okC, te = pcall(T.Syntax.G.Clause, parsed.parts[1].clause, { style = "te", subordinate = true })
					if okC and te and (te:sub(-3) == "て" or te:sub(-3) == "で") then
						return "どんな" .. items[2].entry.ja .. "を" .. te .. "も", false
					end
				end
			end
		end

		-- "however <adj/adv> <clause>" ("however long it takes") -> "どれほど<adj/adv><cl (te)>も"
		if w1 == "however" and n >= 4 then
			local degIt = items[2]
			local degW = W(degIt)
			if degW == "long" and W(items[3]) == "it" and (W(items[4]) == "takes" or W(items[4]) == "take") and n == 4 then
				return "どれほど長くかかっても", false
			end
			local DEG_ADV = { hard = "一生懸命", long = "長く", much = "多く", many = "多く", fast = "速く", far = "遠く", often = "頻繁に", late = "遅く", early = "早く" }
			local degJa = DEG_ADV[degW or ""]
			if not degJa and degIt and degIt.entry and degIt.entry.pos == "a" then
				if degIt.entry.class == "i" then degJa = degIt.entry.ja:sub(1, -4) .. "く"
				elseif degIt.entry.class == "na" then degJa = degIt.entry.ja .. "に" end
			end
			if degJa and T.Syntax and T.Syntax.Parse and T.Syntax.G and T.Syntax.G.Clause then
				local rem = Slice(items, 3, n)
				local parsed = T.Syntax.Parse(rem)
				if parsed and parsed.parts and #parsed.parts == 1 then
					local okC, te = pcall(T.Syntax.G.Clause, parsed.parts[1].clause, { style = "te", subordinate = true })
					if okC and te and (te:sub(-3) == "て" or te:sub(-3) == "で") then
						return "どれほど" .. degJa .. te .. "も", false
					end
				end
			end
		end

		-- "even if it means <V-ing ...>" -> "たとえ<V-ing (attr)>ことになるとしても"
		if ((w1 == "even if" and W(items[2]) == "it" and W(items[3]) == "means" and n >= 4)
			or (w1 == "even" and W(items[2]) == "if" and W(items[3]) == "it" and W(items[4]) == "means" and n >= 5)) then
			local startIdx = (w1 == "even if") and 4 or 5
			local rem = Slice(items, startIdx, n)
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local p = T.Syntax.NewParser(rem)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #rem + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" then
							return "たとえ" .. txt .. "ことになるとしても", false
						end
					end
				end
			end
		end

		-- "whether <cl> or <rhs>" ("whether we clear tonight or next week") -> "<cl (te)>も<rhs>でも"
		if w1 == "whether" and n >= 5 then
			local orIdx
			for k = 3, n - 1 do
				if W(items[k]) == "or" and W(items[k + 1]) ~= "not" then orIdx = k break end
			end
			if orIdx and T.Syntax and T.Syntax.Parse and T.Syntax.G and T.Syntax.G.Clause then
				local lhs = Slice(items, 2, orIdx - 1)
				local rhs = Slice(items, orIdx + 1, n)
				local parsed = T.Syntax.Parse(lhs)
				if parsed and parsed.parts and #parsed.parts == 1 then
					local okC, te = pcall(T.Syntax.G.Clause, parsed.parts[1].clause, { style = "te", subordinate = true })
					local rhsJa = translateCore(rhs, stats, false, keepSubject, false)
					if okC and te and (te:sub(-3) == "て" or te:sub(-3) == "で") and rhsJa and rhsJa ~= "" then
						return te .. "も" .. rhsJa .. "でも", false
					end
				end
			end
		end

		-- "let me know <wh> ..." -> "tell me <wh> ..."
		if (w1 == "let me know" and n >= 4 and ({ when = true, where = true, what = true, how = true, which = true, who = true, ["how many"] = true, ["how much"] = true, ["how long"] = true, ["how far"] = true, ["how often"] = true })[W(items[2]) or ""]) then
			local sub = {
				{ kind = "word", w = "tell", base = "tell", orig = "tell", entry = LookupNormal("tell") },
				{ kind = "word", w = "me", base = "me", orig = "me", entry = LookupNormal("me") },
			}
			for m = 2, n do sub[#sub + 1] = items[m] end
			local t, q = translateCore(sub, stats, questionMark, keepSubject, isLast)
			if t and t ~= "" then return t, q end
		end

		-- "<prefix> whether to <V1> or <V2>" -> "<V1>べきか<V2>べきか<prefix>"
		for k = 2, n - 4 do
			if W(items[k]) == "whether" and W(items[k + 1]) == "to" then
				local orIdx
				for m = k + 3, n - 1 do
					if W(items[m]) == "or" then orIdx = m break end
				end
				if orIdx and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
					local inf1Items = Slice(items, k + 1, orIdx - 1)
					local inf2Items = { { kind = "word", w = "to", base = "to", orig = "to" } }
					for m = orIdx + 1, n do inf2Items[#inf2Items + 1] = items[m] end
					local p1, p2 = T.Syntax.NewParser(inf1Items), T.Syntax.NewParser(inf2Items)
					local t1, t2
					for _, inf in ipairs(p1:Inf(1)) do
						if inf.stop == #inf1Items + 1 then
							local okI, txt = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
							if okI and txt and txt ~= "" then t1 = txt break end
						end
					end
					for _, inf in ipairs(p2:Inf(1)) do
						if inf.stop == #inf2Items + 1 then
							local okI, txt = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
							if okI and txt and txt ~= "" then t2 = txt break end
						end
					end
					if t1 and t2 then
						local prefW = {}
						for m = 1, k - 1 do prefW[#prefW + 1] = W(items[m]) or "" end
						local prefStr = table.concat(prefW, " ")
						if prefStr:find("not sure") or prefStr:find("do not know") or prefStr:find("no idea") then
							return t1 .. "べきか" .. t2 .. "べきか分かりません", questionMark
						elseif prefStr:find("can not decide") or prefStr:find("cannot decide") then
							return t1 .. "べきか" .. t2 .. "べきか決められません", questionMark
						elseif prefStr:find("wonder") then
							return t1 .. "べきか" .. t2 .. "べきか気になります", questionMark
						end
					end
				end
				break
			end
		end

		-- "how often <aux> <rest>?" -> "どのくらいの頻度で<rest>"
		if ((w1 == "how" and W(items[2]) == "often" and n >= 5) or (w1 == "how often" and n >= 4)) then
			local auxIdx = (w1 == "how often") and 2 or 3
			local auxW = W(items[auxIdx])
			if auxW == "do" or auxW == "does" or auxW == "did" or auxW == "can" or auxW == "will" or auxW == "should" then
				local sub = {
					{ kind = "word", w = "when", base = "when", orig = "when", entry = { pos = "wh", ja = "どのくらいの頻度で" } },
				}
				for m = auxIdx, n do sub[#sub + 1] = items[m] end
				local t = translateCore(sub, stats, true, keepSubject, isLast)
				if t and t ~= "" then return t, true end
			end
		end

		-- "how long ago <aux> <rest>?" -> "どのくらい前に<rest>"
		if ((w1 == "how long" and W(items[2]) == "ago" and n >= 5) or (w1 == "how" and W(items[2]) == "long" and W(items[3]) == "ago" and n >= 6)) then
			local auxIdx = (w1 == "how long") and 3 or 4
			local auxW = W(items[auxIdx])
			if auxW == "did" or auxW == "was" or auxW == "were" then
				local sub = {
					{ kind = "word", w = "where", base = "where", orig = "where", entry = { pos = "wh", ja = "どのくらい前に" } },
				}
				for m = auxIdx, n do sub[#sub + 1] = items[m] end
				local t = translateCore(sub, stats, true, keepSubject, isLast)
				if t and t ~= "" then return (t:gsub("どこで", "どのくらい前に", 1)), true end
			end
		end

		-- "since when <aux> <rest>?" -> "いつから<rest>"
		if w1 == "since" and W(items[2]) == "when" and n >= 5 then
			local auxW = W(items[3])
			if auxW == "did" or auxW == "do" or auxW == "does" or auxW == "have" or auxW == "has" or auxW == "is" or auxW == "are" then
				local sub = {
					{ kind = "word", w = "where", base = "where", orig = "where", entry = { pos = "wh", ja = "いつから" } },
				}
				for m = 3, n do sub[#sub + 1] = items[m] end
				local t = translateCore(sub, stats, true, keepSubject, isLast)
				if t and t ~= "" then return (t:gsub("どこで", "いつから", 1)), true end
			end
		end

		-- "how much longer until <cl>?" -> "<cl (plain)>まであとどのくらいかかりますか"
		if ((w1 == "how much" and W(items[2]) == "longer" and W(items[3]) == "until" and n >= 5)
			or (w1 == "how" and W(items[2]) == "much" and W(items[3]) == "longer" and W(items[4]) == "until" and n >= 6)) then
			local startIdx = (w1 == "how much") and 4 or 5
			local rem = Slice(items, startIdx, n)
			local t = translateCore(rem, stats, false, keepSubject, false)
			if t and t ~= "" then
				local plain = T.ToPlain and T.ToPlain(t) or t
				return plain .. "まであとどのくらいかかりますか", true
			end
		end

		-- Leading sentence-modifying hedge adverbs without comma ("Apparently ...", "Technically ...", "Realistically ...")
		local LEAD_HEDGE = {
			apparently = "どうやら",
			technically = "厳密には",
			realistically = "現実的に",
			presumably = "おそらく",
			theoretically = "理論上",
			ideally = "理想的には",
			ironically = "皮肉なことに",
			logically = "論理的には",
			lowkey = "密かに",
			highkey = "かなり本気で",
			deadass = "ガチで",
		}
		if LEAD_HEDGE[w1 or ""] and n >= 4 then
			local rem = Slice(items, 2, n)
			local t, q = translateCore(rem, stats, questionMark, keepSubject, isLast)
			if t and t ~= "" then return LEAD_HEDGE[w1] .. "、" .. t, q end
		end

		-- Negative inversion: "Never/Rarely/Seldom have/has/had/do/does/did <subj> <rest>"
		-- -> "<subj> <aux> <never|rarely|seldom> <rest>"
		if ({ never = true, rarely = true, seldom = true })[w1 or ""] and n >= 5
			and ({ have = true, has = true, had = true, ["do"] = true, does = true, did = true })[W(items[2]) or ""]
			and ({ i = true, we = true, you = true, he = true, she = true, they = true, it = true })[W(items[3]) or ""] then
			local rewritten = { items[3], items[2], items[1] }
			for k = 4, n do rewritten[#rewritten + 1] = items[k] end
			local t, q = translateCore(rewritten, stats, questionMark, keepSubject, isLast)
			if t and t ~= "" then return t, q end
		end

		-- "What <subj> meant/mean/said/want/wanted is/was [that] <clause>"
		if w1 == "what" and n >= 6 then
			local beIdx
			for k = 4, n - 2 do
				if W(items[k]) == "is" or W(items[k]) == "was" then
					local prevV = W(items[k - 1])
					if ({ meant = true, said = true, wanted = true })[prevV or ""] then
						beIdx = k; break
					end
				end
			end
			if beIdx then
				local prevV = W(items[beIdx - 1])
				local pastBe = W(items[beIdx]) == "was"
				local clStart = W(items[beIdx + 1]) == "that" and (beIdx + 2) or (beIdx + 1)
				if clStart <= n then
					local rem = Slice(items, clStart, n)
					local t = translateCore(rem, stats, false, keepSubject, false)
					if t and t ~= "" then
						local plain = T.ToPlain and T.ToPlain(t) or t
						local subjPrefix = ""
						if beIdx == 4 and W(items[2]) ~= "i" and W(items[2]) ~= "we" and items[2].entry then
							subjPrefix = items[2].entry.ja .. "が"
						end
						local label
						if prevV == "mean" or prevV == "means" then label = "言いたいのは"
						elseif prevV == "meant" then label = "言いたかったのは"
						elseif prevV == "say" or prevV == "says" then label = "言っているのは"
						elseif prevV == "said" then label = "言ったのは"
						elseif prevV == "want" or prevV == "wants" then label = "望んでいるのは"
						else label = "望んでいたのは" end
						local joiner = (plain:sub(-3) == "だ") and "という" or ""
						return subjPrefix .. label .. plain .. joiner .. (pastBe and "ことでした" or "ことです"), questionMark
					end
				end
			end
		end

		-- Leading colloquial "About [damn|freaking|high] time <clause>" -> "やっと<clause>"
		if w1 == "about" and n >= 4 then
			local clStart
			if W(items[2]) == "time" then
				clStart = 3
			elseif ({ damn = true, freaking = true, high = true, friggin = true })[W(items[2]) or ""] and W(items[3]) == "time" and n >= 5 then
				clStart = 4
			end
			if clStart then
				local rem = NormalizeItems(Slice(items, clStart, n))
				local body, bodyQ = translateCore(rem, stats, questionMark, keepSubject, isLast)
				if body and body ~= "" then
					return "やっと" .. body, bodyQ
				end
			end
		end

		-- "Anyone/Anybody down to <V...>" -> "does anyone want to <V...>" ("誰か〜しませんか")
		if (w1 == "anyone" or w1 == "anybody") and W(items[2]) == "down" and W(items[3]) == "to" and n >= 4 then
			local sub = {
				{ kind = "word", w = "does", base = "do", orig = "does", entry = LookupNormal("does") },
				{ kind = "word", w = "anyone", base = "anyone", orig = "anyone", entry = LookupNormal("anyone") },
				{ kind = "word", w = "want", base = "want", orig = "want", entry = LookupNormal("want") },
				{ kind = "word", w = "to", base = "to", orig = "to" },
			}
			for k = 4, n do sub[#sub + 1] = items[k] end
			local t, q = translateCore(NormalizeItems(sub), stats, true, keepSubject, isLast)
			if t and t ~= "" then return t, true end
		end

		-- "It is/was no wonder [that] <cl>" -> "どうりで<cl (plain)>わけです/わけでした"
		if w1 == "it" and (W(items[2]) == "is" or W(items[2]) == "was")
			and ((W(items[3]) == "no wonder" and n >= 5) or (W(items[3]) == "no" and W(items[4]) == "wonder" and n >= 6)) then
			local past = W(items[2]) == "was"
			local clStart = (W(items[3]) == "no wonder") and 4 or 5
			if W(items[clStart]) == "that" then clStart = clStart + 1 end
			if clStart <= n then
				local rem = NormalizeItems(Slice(items, clStart, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return "どうりで" .. plain .. (past and "わけでした" or "わけです"), questionMark
				end
			end
		end

		-- "It is not that <cl>" -> "<cl (plain)>というわけではありません" (requires full clause >= 2 tokens after "that"; preserves "it is not that hard")
		-- "It is just/only that <cl>" -> "ただ<cl (plain)>というだけです"
		if w1 == "it" and (W(items[2]) == "is" or W(items[2]) == "was") and n >= 6 then
			local past = W(items[2]) == "was"
			if W(items[3]) == "not" and W(items[4]) == "that" then
				local rem = NormalizeItems(Slice(items, 5, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return plain .. (past and "というわけではありませんでした" or "というわけではありません"), questionMark
				end
			elseif (W(items[3]) == "just" or W(items[3]) == "only") and W(items[4]) == "that" then
				local rem = NormalizeItems(Slice(items, 5, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return "ただ" .. plain .. (past and "というだけでした" or "というだけです"), questionMark
				end
			end
		end

		-- "As far as <NP> goes/go" -> "<NP>に関して言えば"
		if w1 == "as" and W(items[2]) == "far" and W(items[3]) == "as" and n >= 5
			and (W(items[n]) == "goes" or W(items[n]) == "go") then
			local npItems = NormalizeItems(Slice(items, 4, n - 1))
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then
							return txt .. "に関して言えば", false
						end
					end
				end
			end
		end

		-- "no mic required for <NP>" / "mic required for <NP>" -> "<NP>はマイク不要です / 必須です"
		if ((w1 == "no" and W(items[2]) == "mic" and W(items[3]) == "required" and W(items[4]) == "for" and n >= 5)
			or (w1 == "mic" and W(items[2]) == "required" and W(items[3]) == "for" and n >= 4)) then
			local noMic = (w1 == "no")
			local npStart = noMic and 5 or 4
			local npItems = NormalizeItems(Slice(items, npStart, n))
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then
							return txt .. (noMic and "はマイク不要です" or "はマイク必須です"), questionMark
						end
					end
				end
			end
		end

		-- "<cl1> more than <subj> can/could <V2...>" ("They heal more than I can dmg") -> "<cl2 (plain)>以上に<cl1>"
		do
			local moreIdx
			for k = 3, n - 3 do
				if W(items[k]) == "more" and W(items[k + 1]) == "than"
					and ({ i = true, you = true, we = true, they = true, he = true, she = true })[W(items[k + 2]) or ""]
					and (W(items[k + 3]) == "can" or W(items[k + 3]) == "could") then
					moreIdx = k; break
				end
			end
			if moreIdx then
				local lhs = NormalizeItems(Slice(items, 1, moreIdx - 1))
				local rhs = NormalizeItems(Slice(items, moreIdx + 2, n))
				local t1 = translateCore(lhs, stats, false, keepSubject, false)
				local t2 = translateCore(rhs, stats, false, true, false)
				if t1 and t1 ~= "" and t2 and t2 ~= "" then
					local p2 = T.ToPlain and T.ToPlain(t2) or t2
					return p2 .. "以上に" .. t1, questionMark
				end
			end
		end

		-- "[Huge/Big] shout out to <NP> [for <rest>]" / "shoutout to <NP> [for <rest>]"
		do
			local startTo
			if (w1 == "shout" and W(items[2]) == "out" and W(items[3]) == "to" and n >= 4) then
				startTo = 4
			elseif (w1 == "shoutout" and W(items[2]) == "to" and n >= 3) then
				startTo = 3
			elseif ((w1 == "huge" or w1 == "big") and W(items[2]) == "shout" and W(items[3]) == "out" and W(items[4]) == "to" and n >= 5) then
				startTo = 5
			elseif ((w1 == "huge" or w1 == "big") and W(items[2]) == "shoutout" and W(items[3]) == "to" and n >= 4) then
				startTo = 4
			end
			if startTo then
				local head = (w1 == "huge" or w1 == "big") and "心から感謝します" or "感謝します"
				-- "shoutout to whoever <clause>" ("Big shoutout to whoever has the keeps walls 100%")
				if W(items[startTo]) == "whoever" and startTo + 1 <= n then
					local clItems = NormalizeItems(Slice(items, startTo + 1, n))
					-- Special pattern: "has/kept <NP> <num>%" ("has the keeps walls 100%")
					if (W(clItems[1]) == "has" or W(clItems[1]) == "have" or W(clItems[1]) == "kept" or W(clItems[1]) == "keeps")
						and #clItems >= 3 and clItems[#clItems].kind == "num" and tostring(clItems[#clItems].v):find("%%", 1, true) then
						local objParts = {}
						for k = 2, #clItems - 1 do
							local cw = W(clItems[k])
							if cw ~= "the" and cw ~= "a" and cw ~= "an" then
								local ja = (clItems[k].entry and clItems[k].entry.ja) or clItems[k].orig
								if ja and ja ~= "" then objParts[#objParts + 1] = ja end
							end
						end
						if #objParts > 0 then
							local pct = clItems[#clItems].formatted or clItems[#clItems].v
							return table.concat(objParts, "の") .. "を" .. pct .. "にしてくれた人に" .. head, questionMark
						end
					end
					-- General "whoever <V...>": prepend dummy subject "they" -> plain -> "人"
					local sub = { { kind = "word", w = "they", base = "they", orig = "they", entry = LookupNormal("they") } }
					for k = 1, #clItems do sub[#sub + 1] = clItems[k] end
					local clJa = translateCore(sub, stats, false, false, false)
					if clJa and clJa ~= "" then
						clJa = clJa:gsub("^彼らは", "")
						local plain = T.ToPlain and T.ToPlain(clJa) or clJa
						return plain .. "人に" .. head, questionMark
					end
				end
				local forIdx
				for k = startTo + 1, n - 1 do
					if W(items[k]) == "for" then forIdx = k; break end
				end
				local npEnd = forIdx and (forIdx - 1) or n
				local npItems = NormalizeItems(Slice(items, startTo, npEnd))
				local targetJa
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
					local p = T.Syntax.NewParser(npItems)
					for _, r in ipairs(p:NP(1)) do
						if r.stop == #npItems + 1 then
							local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
							if okN and txt and txt ~= "" then targetJa = txt; break end
						end
					end
				end
				if targetJa then
					local head = (w1 == "huge" or w1 == "big") and "心から感謝します" or "感謝します"
					if not forIdx then
						return targetJa .. "に" .. head, questionMark
					end
					-- Translate "for <V-ing ...>" or "for <NP>"
					local restItems = NormalizeItems(Slice(items, forIdx + 1, n))
					local reasonJa
					if restItems[1] and restItems[1].infl == "ing" and restItems[1].entry then
						local copy = {}
						for k, v in pairs(restItems[1]) do copy[k] = v end
						copy.infl = nil
						local sub = { copy }
						for k = 2, #restItems do sub[#sub + 1] = restItems[k] end
						local parsed = T.Syntax and T.Syntax.Parse and T.Syntax.Parse(sub)
						if parsed and parsed.parts and #parsed.parts == 1 then
							local okC, te = pcall(T.Syntax.G.Clause, parsed.parts[1].clause, { style = "te", subordinate = true, noSubject = true })
							if okC and te and (te:sub(-3) == "て" or te:sub(-3) == "で") then
								reasonJa = te .. "くれて"
							end
						end
					end
					if not reasonJa and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
						local p2 = T.Syntax.NewParser(restItems)
						for _, r in ipairs(p2:NP(1)) do
							if r.stop == #restItems + 1 then
								local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
								if okN and txt and txt ~= "" then reasonJa = txt .. "について"; break end
							end
						end
					end
					if reasonJa then
						return reasonJa .. targetJa .. "に" .. head, questionMark
					end
				end
			end
		end

		-- "Hard pass on <NP>" -> "<NP>は絶対パスします"
		if ((w1 == "hard pass" and W(items[2]) == "on" and n >= 3)
			or (w1 == "hard" and W(items[2]) == "pass on" and n >= 3)
			or (w1 == "hard" and W(items[2]) == "pass" and W(items[3]) == "on" and n >= 4)) then
			local npStart = (w1 == "hard pass" or W(items[2]) == "pass on") and 3 or 4
			local npItems = NormalizeItems(Slice(items, npStart, n))
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then return txt .. "は絶対パスします", questionMark end
					end
				end
			end
		end

		-- "Nothing beats <NP>" -> "<NP>に勝るものはありません"
		if w1 == "nothing" and (W(items[2]) == "beats" or W(items[2]) == "beat") and n >= 3 then
			local npItems = NormalizeItems(Slice(items, 3, n))
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then return txt .. "に勝るものはありません", questionMark end
					end
				end
			end
		end

		-- "Whatever works for <NP>" -> "<NP>に合う方で大丈夫です"
		if w1 == "whatever" and W(items[2]) == "works" and W(items[3]) == "for" and n >= 4 then
			local npItems = NormalizeItems(Slice(items, 4, n))
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then return txt .. "に合う方で大丈夫です", questionMark end
					end
				end
			end
		end

		-- "[You] can not / cannot go wrong with <NP>" -> "<NP>を選んで間違いありません"
		do
			local withIdx
			for k = 2, n - 1 do
				if W(items[k]) == "go wrong" and W(items[k + 1]) == "with"
					and k >= 3 and W(items[k - 1]) == "not" and W(items[k - 2]) == "can" then
					withIdx = k + 1; break
				elseif W(items[k]) == "go" and W(items[k + 1]) == "wrong" and W(items[k + 2]) == "with"
					and k >= 3 and W(items[k - 1]) == "not" and W(items[k - 2]) == "can" then
					withIdx = k + 2; break
				end
			end
			if withIdx and withIdx < n then
				local npItems = NormalizeItems(Slice(items, withIdx + 1, n))
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
					local p = T.Syntax.NewParser(npItems)
					for _, r in ipairs(p:NP(1)) do
						if r.stop == #npItems + 1 then
							local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
							if okN and txt and txt ~= "" then return txt .. "を選んで間違いありません", questionMark end
						end
					end
				end
			end
		end

		-- "<subj> <be> not even on <poss> <role/class> [lol/xd]" ("im not even on my tank xD") -> "<role>キャラですらありません"
		do
			local notIdx
			for k = 2, n - 4 do
				if W(items[k]) == "not" and W(items[k + 1]) == "even" and W(items[k + 2]) == "on"
					and ({ my = true, your = true, our = true, his = true, her = true, their = true })[W(items[k + 3]) or ""] then
					notIdx = k; break
				end
			end
			if notIdx and (notIdx + 4 == n or (notIdx + 5 == n and items[n].entry and items[n].entry.pos == "x")) then
				local roleIt = items[notIdx + 4]
				local roleJa = roleIt.entry and roleIt.entry.ja or roleIt.orig
				if roleJa and roleJa ~= "" then
					local subjPrefix = ""
					if notIdx == 3 and W(items[1]) ~= "i" and W(items[1]) ~= "we" and items[1].entry then
						subjPrefix = items[1].entry.ja .. "は"
					end
					local tail = (notIdx + 5 == n) and ("、" .. items[n].entry.ja) or ""
					return subjPrefix .. roleJa .. "キャラですらありません" .. tail, questionMark
				end
			end
		end

		-- Trailing colloquial "... looks/sounds/seems like" ("Chals prepped 4 red looks like") -> "<plain cl>みたいですね"
		if n >= 4 and ((W(items[n - 1]) == "looks" or W(items[n - 1]) == "sounds" or W(items[n - 1]) == "seems") and W(items[n]) == "like"
			or (W(items[n]) == "looks like" or W(items[n]) == "sounds like" or W(items[n]) == "seems like")) then
			local cutEnd = (W(items[n]) == "like") and (n - 2) or (n - 1)
			local head = NormalizeItems(Slice(items, 1, cutEnd))
			local t = translateCore(head, stats, false, keepSubject, false)
			if t and t ~= "" then
				local plain = T.ToPlain and T.ToPlain(t) or t
				if plain:sub(-3) == "だ" then plain = plain:sub(1, -4) end
				return plain .. "みたいですね", questionMark
			end
		end

		-- Sarcastic "<NP/Adj> much?" ("Attention seeker much?", "Salty much?", "Mad much?") -> "<X>すぎじゃないですか？"
		if questionMark and n >= 2 and n <= 4 and W(items[n]) == "much"
			and not ({ how = true, too = true, so = true, as = true, very = true, this = true, that = true, not_ = true })[w1 or ""] then
			local headItems = NormalizeItems(Slice(items, 1, n - 1))
			local headJa
			if #headItems == 1 and headItems[1].entry and headItems[1].entry.ja then
				headJa = headItems[1].entry.ja
				if headItems[1].entry.class == "i" and headJa:sub(-3) == "い" then
					headJa = headJa:sub(1, -4)
				end
			elseif T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(headItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #headItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then headJa = txt break end
					end
				end
			end
			if headJa and headJa ~= "" then
				return headJa .. "すぎじゃないですか", true
			end
		end

		-- Contrastive "Not <X>[,] it's/its <Y>" ("Not how hard its how many light attacks", "Not my fault its the lag")
		if w1 == "not" and n >= 5 then
			local itsIdx, rhsStart
			for k = 3, n - 1 do
				local wk = W(items[k])
				if wk == "its" then
					itsIdx, rhsStart = k, k + 1; break
				elseif wk == "it" and W(items[k + 1]) == "is" and k + 2 <= n then
					itsIdx, rhsStart = k, k + 2; break
				end
			end
			if itsIdx and rhsStart and rhsStart <= n then
				local function RenderContrastSide(slice)
					local sw1 = W(slice[1])
					-- "how <adj/adv>" ("how hard", "how fast")
					if sw1 == "how" and #slice == 2 and slice[2].entry then
						local aW = W(slice[2])
						local aJa = (aW == "hard" and "強い") or slice[2].entry.ja
						return "どれくらい" .. aJa .. "か"
					end
					-- "how many <NP>" ("how many light attacks")
					if (sw1 == "how many" and #slice >= 2) or (sw1 == "how" and W(slice[2]) == "many" and #slice >= 3) then
						local npStart = (sw1 == "how many") and 2 or 3
						local npSlice = NormalizeItems(Slice(slice, npStart, #slice))
						if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
							local p = T.Syntax.NewParser(npSlice)
							for _, r in ipairs(p:NP(1)) do
								if r.stop == #npSlice + 1 then
									local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
									if okN and txt and txt ~= "" then return txt .. "が何回か" end
								end
							end
						end
					end
					-- General NP
					local normSlice = NormalizeItems(slice)
					if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
						local p = T.Syntax.NewParser(normSlice)
						for _, r in ipairs(p:NP(1)) do
							if r.stop == #normSlice + 1 then
								local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
								if okN and txt and txt ~= "" then return txt end
							end
						end
					end
					return nil
				end
				local lhs = RenderContrastSide(Slice(items, 2, itsIdx - 1))
				local rhs = RenderContrastSide(Slice(items, rhsStart, n))
				if lhs and rhs then
					return lhs .. "ではなく、" .. rhs .. "です", questionMark
				end
			end
		end

		-- Leading "let alone <NP>" / "not to mention <NP>" (after comma) -> "<NP>は言うまでもなく" / "<NP>はもちろんのこと"
		if ((w1 == "let" and W(items[2]) == "alone" and n >= 3)
			or (w1 == "let alone" and n >= 2)
			or (w1 == "not" and W(items[2]) == "to" and W(items[3]) == "mention" and n >= 4)
			or (w1 == "not to mention" and n >= 2)) then
			local isLetAlone = (w1 == "let" or w1 == "let alone")
			local startIdx = (w1 == "let alone" or w1 == "not to mention") and 2 or (isLetAlone and 3 or 4)
			local npItems = NormalizeItems(Slice(items, startIdx, n))
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then
							return txt .. (isLetAlone and "は言うまでもなく" or "はもちろんのこと"), false
						end
					end
				end
			end
		end

		-- Leading "the next/last time <clause>" (before comma) -> "次に/前回<plain cl>ときは"
		if w1 == "the" and ((W(items[2]) == "next time" or W(items[2]) == "last time") and n >= 5
			or ((W(items[2]) == "next" or W(items[2]) == "last") and W(items[3]) == "time" and n >= 6)) then
			local startIdx = (W(items[2]) == "next time" or W(items[2]) == "last time") and 3 or 4
			local isNext = (W(items[2]) == "next time" or W(items[2]) == "next")
			local rem = NormalizeItems(Slice(items, startIdx, n))
			local hasVerb = false
			for _, it2 in ipairs(rem) do
				if it2.kind == "word" and it2.entry and (it2.entry.pos == "v" or (it2.entry.alts and it2.entry.alts.v)) then
					hasVerb = true; break
				end
			end
			if hasVerb then
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					local lead = isNext and "次に" or "前回"
					return lead .. plain .. "ときは", false
				end
			end
		end

		-- "all that matters is [that] <clause>" -> "大事なのは<plain cl>ことだけです"
		if w1 == "all" and W(items[2]) == "that" and W(items[3]) == "matters" and (W(items[4]) == "is" or W(items[4]) == "was") and n >= 6 then
			local clStart = W(items[5]) == "that" and 6 or 5
			if clStart <= n then
				local rem = NormalizeItems(Slice(items, clStart, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return "大事なのは" .. plain .. (W(items[4]) == "was" and "ことだけでした" or "ことだけです"), questionMark
				end
			end
		end

		-- "keep/bear in mind [that] <clause>" -> "<plain cl>ことを覚えておいてください"
		if (w1 == "keep" or w1 == "bear") and W(items[2]) == "in" and W(items[3]) == "mind" and n >= 5 then
			local clStart = W(items[4]) == "that" and 5 or 4
			if clStart <= n then
				local rem = NormalizeItems(Slice(items, clStart, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					local joiner = (plain:sub(-3) == "だ") and "という" or ""
					return plain .. joiner .. "ことを覚えておいてください", false
				end
			end
		end

		-- "if it were/was not for <NP>" / "if it had not been for <NP>" -> "<NP>がなかったら"
		if w1 == "if" and W(items[2]) == "it" and n >= 6 then
			local forIdx
			if (W(items[3]) == "were" or W(items[3]) == "was") and W(items[4]) == "not" and W(items[5]) == "for" then
				forIdx = 5
			elseif W(items[3]) == "had" and W(items[4]) == "not" and W(items[5]) == "been" and W(items[6]) == "for" then
				forIdx = 6
			end
			if forIdx and forIdx < n then
				local npItems = NormalizeItems(Slice(items, forIdx + 1, n))
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
					local p = T.Syntax.NewParser(npItems)
					for _, r in ipairs(p:NP(1)) do
						if r.stop == #npItems + 1 then
							local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
							if okN and txt and txt ~= "" then return txt .. "がなかったら", false end
						end
					end
				end
			end
		end

		-- Leading "the moment/second/minute <clause>" (before comma) -> "<plain cl>瞬間"
		if w1 == "the" and (W(items[2]) == "moment" or W(items[2]) == "second" or W(items[2]) == "minute") and n >= 5 and W(items[3]) ~= "i" then
			local rem = NormalizeItems(Slice(items, 3, n))
			local hasVerb = false
			for _, it2 in ipairs(rem) do
				if it2.kind == "word" and it2.entry and (it2.entry.pos == "v" or (it2.entry.alts and it2.entry.alts.v)) then
					hasVerb = true; break
				end
			end
			if hasVerb then
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return plain .. "瞬間に", false
				end
			end
		end

		-- Leading standalone "on top of <NP>" (before comma: "On top of the lag, ...") -> "<NP>に加えて"
		if (w1 == "on top of" and n >= 2) or (w1 == "on" and W(items[2]) == "top" and W(items[3]) == "of" and n >= 4) then
			local startIdx = (w1 == "on top of") and 2 or 4
			local npItems = NormalizeItems(Slice(items, startIdx, n))
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						local okN, txt = pcall(T.Syntax.G.NPText, r.node, {})
						if okN and txt and txt ~= "" then return txt .. "に加えて", false end
					end
				end
			end
		end

		-- "(my|the|our) point is [that] <clause>" -> "言いたいのは<plain cl>ことです"
		if ((w1 == "my" or w1 == "the" or w1 == "our") and W(items[2]) == "point" and (W(items[3]) == "is" or W(items[3]) == "was") and n >= 5) then
			local clStart = W(items[4]) == "that" and 5 or 4
			if clStart <= n then
				local rem = NormalizeItems(Slice(items, clStart, n))
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					local joiner = (plain:sub(-3) == "だ") and "という" or ""
					local pastBe = W(items[3]) == "was"
					return "言いたいのは" .. plain .. joiner .. (pastBe and "ことでした" or "ことです"), questionMark
				end
			end
		end

		-- "[the] bottom line is [that] <clause>" -> "要するに、<clause>"
		if ((w1 == "bottom" and W(items[2]) == "line" and W(items[3]) == "is" and n >= 5)
			or (w1 == "the" and W(items[2]) == "bottom" and W(items[3]) == "line" and W(items[4]) == "is" and n >= 6)) then
			local isIdx = (w1 == "bottom") and 3 or 4
			local clStart = W(items[isIdx + 1]) == "that" and (isIdx + 2) or (isIdx + 1)
			if clStart <= n then
				local rem = NormalizeItems(Slice(items, clStart, n))
				local t, q = translateCore(rem, stats, questionMark, keepSubject, isLast)
				if t and t ~= "" then return "要するに、" .. t, q end
			end
		end

		-- Leading "I swear <clause>" -> "本当に誓いますが、<clause>"
		if w1 == "i" and W(items[2]) == "swear" and n >= 4 then
			local rem = Slice(items, 3, n)
			local t, q = translateCore(rem, stats, questionMark, keepSubject, isLast)
			if t and t ~= "" then return "本当に誓いますが、" .. t, q end
		end

		-- "the [only|main|real] reason [why] <cl1> is/was [that] <cl2>" -> "<cl1(plain)>(唯一の/主な/本当の)理由は<cl2(plain)>ことです"
		if w1 == "the" and n >= 7 then
			local reasonIdx, reasonAdj
			if W(items[2]) == "reason" then
				reasonIdx, reasonAdj = 2, ""
			elseif W(items[3]) == "reason" and ({ only = "唯一の", main = "主な", real = "本当の", biggest = "最大の" })[W(items[2]) or ""] then
				reasonIdx, reasonAdj = 3, ({ only = "唯一の", main = "主な", real = "本当の", biggest = "最大の" })[W(items[2])]
			end
			if reasonIdx then
				local isIdx
				for k = reasonIdx + 2, n - 2 do
					if (W(items[k]) == "is" or W(items[k]) == "was") and (W(items[k + 1]) == "that" or W(items[k + 1]) == "because") then
						isIdx = k; break
					end
				end
				if isIdx then
					local past = W(items[isIdx]) == "was"
					local cl1Start = W(items[reasonIdx + 1]) == "why" and (reasonIdx + 2) or (reasonIdx + 1)
					local cl1 = Slice(items, cl1Start, isIdx - 1)
					local cl2 = Slice(items, isIdx + 2, n)
					local t1 = translateCore(cl1, stats, false, keepSubject, false)
					local t2 = translateCore(cl2, stats, false, keepSubject, false)
					if t1 and t1 ~= "" and t2 and t2 ~= "" then
						local p1 = T.ToPlain and T.ToPlain(t1) or t1
						local p2 = T.ToPlain and T.ToPlain(t2) or t2
						return p1 .. reasonAdj .. "理由は" .. p2 .. (past and "ことでした" or "ことです"), questionMark
					end
				end
			end
		end

		-- "just because <cl1> does/did not mean [that] <cl2>" -> "<cl1(plain)>からといって、<cl2(plain)>とは限りません"
		if w1 == "just" and W(items[2]) == "because" and n >= 7 then
			local meanIdx
			for k = 4, n - 2 do
				if (W(items[k]) == "does" or W(items[k]) == "did" or W(items[k]) == "do")
					and W(items[k + 1]) == "not" and W(items[k + 2]) == "mean" then
					meanIdx = k; break
				end
			end
			if meanIdx then
				local cl1 = Slice(items, 3, meanIdx - 1)
				local cl2Start = W(items[meanIdx + 3]) == "that" and (meanIdx + 4) or (meanIdx + 3)
				local cl2 = Slice(items, cl2Start, n)
				local t1 = translateCore(cl1, stats, false, keepSubject, false)
				local t2 = translateCore(cl2, stats, false, keepSubject, false)
				if t1 and t1 ~= "" and t2 and t2 ~= "" then
					local p1 = T.ToPlain and T.ToPlain(t1) or t1
					local p2 = T.ToPlain and T.ToPlain(t2) or t2
					return p1 .. "からといって、" .. p2 .. "とは限りません", questionMark
				end
			end
		end

		-- "<subj> <modal> either <vp1> or <vp2>" -> "<vp1(plain)>か、<subj> <modal> <vp2>"
		do
			local eitherIdx, orIdx
			for k = 2, n - 3 do
				if W(items[k]) == "either" and ({ can = true, could = true, will = true, would = true, should = true, may = true, might = true })[W(items[k - 1]) or ""] then
					eitherIdx = k; break
				end
			end
			if eitherIdx then
				for k = eitherIdx + 2, n - 1 do
					if W(items[k]) == "or" then orIdx = k; break end
				end
			end
			if eitherIdx and orIdx then
				local pref = Slice(items, 1, eitherIdx - 1)
				local vp1 = Slice(items, eitherIdx + 1, orIdx - 1)
				local vp2 = {}
				for _, it2 in ipairs(pref) do vp2[#vp2 + 1] = it2 end
				for k = orIdx + 1, n do vp2[#vp2 + 1] = items[k] end
				-- Translate vp1 as infinitive/plain action (using "i" + vp1)
				local cl1 = { { kind = "word", w = "i", base = "i", orig = "I", entry = T.Exact("i") } }
				for _, it2 in ipairs(vp1) do cl1[#cl1 + 1] = it2 end
				local t1 = translateCore(cl1, stats, false, false, false)
				local t2, q2 = translateCore(vp2, stats, questionMark, keepSubject, isLast)
				if t1 and t1 ~= "" and t2 and t2 ~= "" then
					local p1 = T.ToPlain and T.ToPlain(t1) or t1
					return p1 .. "か、" .. t2, q2
				end
			end
		end

		-- "does/did <NP> ring a bell?" -> "<NP>に聞き覚えはありますか/ありましたか"
		if (w1 == "does" or w1 == "did" or w1 == "do") and n >= 5
			and W(items[n - 2]) == "ring" and W(items[n - 1]) == "a" and W(items[n]) == "bell" then
			local npItems = NormalizeItems(Slice(items, 2, n - 3))
			local npTxt
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				for _, r in ipairs(p:NP(1)) do
					if r.stop == #npItems + 1 then
						npTxt = T.Syntax.G.NPText(r.node, {})
						break
					end
				end
			end
			if npTxt and npTxt ~= "" then
				return npTxt .. "に聞き覚えは" .. (w1 == "did" and "ありましたか" or "ありますか"), true
			end
		end

		-- "does/did that mean [that] <clause>?" -> "それは<plain clause>ということですか"
		if (w1 == "does" or w1 == "did") and (W(items[2]) == "that" or W(items[2]) == "this" or W(items[2]) == "it")
			and W(items[3]) == "mean" and n >= 5 then
			local startIdx = W(items[4]) == "that" and 5 or 4
			if startIdx <= n then
				local rem = Slice(items, startIdx, n)
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return "それは" .. plain .. (w1 == "did" and "ということでしたか" or "ということですか"), true
				end
			end
		end

		-- "I was wondering if <clause>" -> polite inquiry ("<clause>かと思いまして" / polite request)
		if w1 == "i" and W(items[2]) == "was" and W(items[3]) == "wondering" and W(items[4]) == "if" and n >= 6 then
			local rem = Slice(items, 5, n)
			if W(rem[1]) == "you" and (W(rem[2]) == "could" or W(rem[2]) == "can" or W(rem[2]) == "would") and #rem >= 3 then
				local req = { rem[2], rem[1] }
				for m = 3, #rem do req[#req + 1] = rem[m] end
				local t = translateCore(req, stats, true, keepSubject, isLast)
				if t and t ~= "" then return t, true end
			else
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return plain .. "かどうかお聞きしたくて", false
				end
			end
		end

		-- "thank you all/everyone for <V-ing>" -> "皆さん<ger>してくれてありがとうございます"
		if ((w1 == "thank you" and (W(items[2]) == "all" or W(items[2]) == "everyone" or W(items[2]) == "guys") and W(items[3]) == "for" and n >= 4)
			or (w1 == "thank" and W(items[2]) == "you" and (W(items[3]) == "all" or W(items[3]) == "everyone" or W(items[3]) == "guys") and W(items[4]) == "for" and n >= 5)) then
			local startIdx = (w1 == "thank you") and 4 or 5
			local rem = NormalizeItems(Slice(items, startIdx, n))
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local p = T.Syntax.NewParser(rem)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #rem + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "te", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" then
							return "皆さん" .. txt .. "くれてありがとうございます", false
						end
					end
				end
			end
		end

		-- "thank you / thanks in advance [for <NP>]" -> "<NP>、あらかじめありがとうございます"
		if ((w1 == "thank" and W(items[2]) == "you" and W(items[3]) == "in" and W(items[4]) == "advance")
			or (w1 == "thanks" and W(items[2]) == "in" and W(items[3]) == "advance")
			or ((w1 == "thank you" or w1 == "thanks") and W(items[2]) == "in advance")) then
			local forIdx
			for k = 2, n do
				if W(items[k]) == "for" then forIdx = k break end
			end
			if forIdx and forIdx < n then
				local pStart = (W(items[forIdx + 1]) == "the" and forIdx + 1 < n) and (forIdx + 2) or (forIdx + 1)
				local rem = Slice(items, pStart, n)
				local npJa = ParseItemSpan(rem, 1, #rem) or translateCore(rem, stats, false, keepSubject, false)
				if npJa and npJa ~= "" then
					return npJa .. "、あらかじめありがとうございます", false
				end
			elseif not forIdx then
				return "あらかじめありがとうございます", false
			end
		end

		-- "all (I|we|you|he|she|they) (need|want|have|know) is/was <rest>" -> "必要なのは<rest>だけです"
		if w1 == "all" and ({ i = true, we = true, you = true, he = true, she = true, they = true })[W(items[2]) or ""]
			and ({ need = "必要なのは", want = "欲しいのは", have = "持っているのは", know = "知っているのは" })[W(items[3]) or ""]
			and (W(items[4]) == "is" or W(items[4]) == "was") and n >= 5 then
			local headJa = ({ need = "必要なのは", want = "欲しいのは", have = "持っているのは", know = "知っているのは" })[W(items[3])]
			local past = W(items[4]) == "was"
			local rem = Slice(items, 5, n)
			local npJa
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(rem)
				local bestNP
				for _, a in ipairs(p:NP(1)) do
					if a.stop == #rem + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
				end
				if bestNP then
					local okN, txt = pcall(T.Syntax.G.NPText, bestNP.node, "object", {})
					if okN and txt and txt ~= "" then npJa = txt end
				end
			end
			if not npJa or npJa == "" then npJa = translateCore(rem, stats, false, keepSubject, false) end
			if npJa and npJa ~= "" then
				return headJa .. npJa .. (past and "だけでした" or "だけです"), questionMark
			end
		end

		-- "what matters is/was [that] <cl>" -> "大切なのは<plain cl>ことです"
		if w1 == "what" and (W(items[2]) == "matters" or W(items[2]) == "matter") and (W(items[3]) == "is" or W(items[3]) == "was") and n >= 5 then
			local past = W(items[3]) == "was"
			local startIdx = W(items[4]) == "that" and 5 or 4
			if startIdx <= n then
				local rem = Slice(items, startIdx, n)
				local t = translateCore(rem, stats, false, keepSubject, false)
				if t and t ~= "" then
					local plain = T.ToPlain and T.ToPlain(t) or t
					return "大切なのは" .. plain .. (past and "ことでした" or "ことです"), questionMark
				end
			end
		end

		-- "the only thing is/was [that] <cl>" -> "ただ一つだけ、<cl>"
		if w1 == "the" and W(items[2]) == "only" and W(items[3]) == "thing" and (W(items[4]) == "is" or W(items[4]) == "was") and n >= 6 then
			local startIdx = W(items[5]) == "that" and 6 or 5
			if startIdx <= n then
				local rem = Slice(items, startIdx, n)
				local t, q = translateCore(rem, stats, questionMark, keepSubject, isLast)
				if t and t ~= "" then
					return "ただ一つだけ、" .. t, q
				end
			end
		end

		-- "got room for <NP>?" -> "<NP>の空きはありますか" (preserve "got room for 1 more?" shorthand)
		if (w1 == "got" and W(items[2]) == "room" and W(items[3]) == "for" and n >= 4)
			and not (n == 5 and ((items[4].kind == "num" and items[4].v == "1") or W(items[4]) == "one") and W(items[5]) == "more") then
			local rem = Slice(items, 4, n)
			local npJa = translateCore(rem, stats, false, keepSubject, false)
			if npJa and npJa ~= "" then
				return npJa .. "の空きはありますか", true
			end
		end

		-- "good luck with/on <NP>" -> "<NP>頑張ってください"
		if ((w1 == "good luck" and (W(items[2]) == "with" or W(items[2]) == "on") and n >= 3)
			or (w1 == "good" and W(items[2]) == "luck" and (W(items[3]) == "with" or W(items[3]) == "on") and n >= 4)) then
			local startIdx = (w1 == "good luck") and 3 or 4
			local rem = Slice(items, startIdx, n)
			local npJa = translateCore(rem, stats, false, keepSubject, false)
			if npJa and npJa ~= "" then
				return npJa .. "頑張ってください", false
			end
		end

		-- "congrats / congratulations / gz on <NP / V-ing>" -> "<NP/V-ing>おめでとうございます"
		if (w1 == "congrats" or w1 == "congratulations" or w1 == "gz" or w1 == "gratz") and W(items[2]) == "on" and n >= 3 then
			local rem = Slice(items, 3, n)
			local body
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G then
				local p = T.Syntax.NewParser(rem)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #rem + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" then body = txt .. "こと" break end
					end
				end
				if not body then
					local bestNP
					for _, a in ipairs(p:NP(1)) do
						if a.stop == #rem + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
					end
					if bestNP then
						local okN, txt = pcall(T.Syntax.G.NPText, bestNP.node, "object", {})
						if okN and txt and txt ~= "" then body = txt end
					end
				end
			end
			if body and body ~= "" then
				local cheers = w1 == "congratulations" and "おめでとうございます" or "おめでとう"
				return body .. cheers, false
			end
		end

		-- "it turns/turned out [that] <clause>" -> "<clause (plain)>ことが分かりました"
		if w1 == "it" and n >= 5 then
			local outStart, past
			if (W(items[2]) == "turned" or W(items[2]) == "turns") and W(items[3]) == "out" then
				past = W(items[2]) == "turned"
				outStart = W(items[4]) == "that" and 5 or 4
			elseif W(items[2]) == "turned out" or W(items[2]) == "turns out" then
				past = W(items[2]) == "turned out"
				outStart = W(items[3]) == "that" and 4 or 3
			end
			if outStart and outStart <= n and W(items[outStart]) ~= "to" then
				local inner = Slice(items, outStart, n)
				local text = translateCore(inner, stats, false, keepSubject, false)
				if text and text ~= "" then
					local plain = T.ToPlain and T.ToPlain(text) or text
					if plain:sub(-3) == "だ" then plain = plain:sub(1, -4) .. "だった" end
					return plain .. "ことが" .. (past and "分かりました" or "分かりました"), questionMark
				end
			end
		end

		-- "it is [about/high] time <clause>" -> "そろそろ<clause>頃です"
		if w1 == "it" and (W(items[2]) == "is" or W(items[2]) == "was")
			and (W(items[3]) == "about" or W(items[3]) == "high") and W(items[4]) == "time" and n >= 6 then
			local clItems = {}
			for k = 5, n do
				local itk = items[k]
				-- Demote subjunctive past verb to base form for natural Japanese ("we cleared" -> "クリアする")
				if k == 6 and itk.kind == "word" and itk.infl == "past" and itk.base then
					local be = LookupNormal(itk.base)
					if be then
						clItems[#clItems + 1] = { kind = "word", w = itk.base, base = itk.base, orig = itk.orig, entry = be }
					else
						clItems[#clItems + 1] = itk
					end
				else
					clItems[#clItems + 1] = itk
				end
			end
			local sub = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
			for _, it in ipairs(clItems) do sub[#sub + 1] = it end
			local t = translateCore(sub, stats, false, keepSubject, false)
			if t and t ~= "" and t:sub(-6) == "ので" then
				return "そろそろ" .. t:sub(1, -7) .. (W(items[2]) == "was" and "頃でした" or "頃です"), questionMark
			end
		end

		-- Pseudo-cleft: "what <subj> <V...> is/was [that] <RHS>" & "all <subj> <V...> is/was <RHS>"
		if (w1 == "what" or w1 == "all") and n >= 5 then
			local isIdx
			for k = 4, n - 1 do
				if W(items[k]) == "is" or W(items[k]) == "was" then isIdx = k break end
			end
			if isIdx then
				local past = W(items[isIdx]) == "was"
				local lhs = Slice(items, 2, isIdx - 1)
				local rhsStart = W(items[isIdx + 1]) == "that" and (isIdx + 2) or (isIdx + 1)
				local rhs = Slice(items, rhsStart, n)
				local lhsJa
				local lw1, lw2, lw3 = W(lhs[1]), W(lhs[2]), W(lhs[3])
				if #lhs == 2 and (lw1 == "i" or lw1 == "we") and lw2 == "mean" then
					lhsJa = "言いたいのは"
				elseif #lhs == 4 and (lw2 == "need" or lw2 == "have") and lw3 == "to" and W(lhs[4]) == "do" then
					lhsJa = w1 == "all" and "やるべきことは" or "する必要があるのは"
				elseif #lhs == 2 and (lw1 == "i" or lw1 == "we") and lw2 == "want" then
					lhsJa = "欲しいのは"
				elseif #lhs == 2 and (lw1 == "i" or lw1 == "we") and lw2 == "need" then
					lhsJa = "必要なのは"
				end
				if lhsJa and #rhs >= 1 then
					local rhsJa
					if rhsStart > isIdx + 1 then
						-- "... is that <clause>"
						local sub = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
						for _, it in ipairs(rhs) do sub[#sub + 1] = it end
						local t = translateCore(sub, stats, false, keepSubject, false)
						if t and t ~= "" then
							local body
							if t:sub(-6) == "ので" then
								body = t:sub(1, -7)
								if body:sub(-3) == "な" then body = body:sub(1, -4) .. "だ" end
							elseif t:sub(-6) == "から" then
								body = t:sub(1, -7)
								if T.ToPlain then body = T.ToPlain(body) end
							end
							if body and body ~= "" then
								rhsJa = body .. "ということ" .. (past and "でした" or "です")
							end
						end
					else
						-- Try bare infinitive ("block the heavy attack", "stay out of red") first
						if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
							local toRhs = { { kind = "word", w = "to", base = "to", orig = "to" } }
							for _, it in ipairs(rhs) do toRhs[#toRhs + 1] = it end
							local p = T.Syntax.NewParser(toRhs)
							for _, inf in ipairs(p:Inf(1)) do
								if inf.stop == #toRhs + 1 then
									local okI, txt = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
									if okI and txt and txt ~= "" then
										rhsJa = txt .. "こと" .. (w1 == "all" and "だけ" or "") .. (past and "でした" or "です")
										break
									end
								end
							end
						end
						-- Otherwise try NP ("one more lead")
						if not rhsJa and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
							local p = T.Syntax.NewParser(rhs)
							local bestNP
							for _, a in ipairs(p:NP(1)) do
								if a.stop == #rhs + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
							end
							if bestNP then
								local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "complement", {})
								if okNP and txtNP and txtNP ~= "" then
									rhsJa = txtNP .. (w1 == "all" and "だけ" or "") .. (past and "でした" or "です")
								end
							end
						end
					end
					if rhsJa then return lhsJa .. rhsJa, questionMark end
				end
			end
		end

		-- "<subj> would rather <V1...> [than <V2...>]"
		for k = 2, n - 2 do
			if W(items[k]) == "would" and W(items[k + 1]) == "rather" then
				local thanIdx
				for m = k + 3, n - 1 do
					if W(items[m]) == "than" then thanIdx = m break end
				end
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
					local v1End = thanIdx and (thanIdx - 1) or n
					local toV1 = { { kind = "word", w = "to", base = "to", orig = "to" } }
					for m = k + 2, v1End do toV1[#toV1 + 1] = items[m] end
					local p1 = T.Syntax.NewParser(toV1)
					local v1Ja
					for _, inf in ipairs(p1:Inf(1)) do
						if inf.stop == #toV1 + 1 then
							local ok1, txt1 = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
							if ok1 and txt1 and txt1 ~= "" then v1Ja = txt1 break end
						end
					end
					if v1Ja then
						local subjPrefix = ""
						if k == 2 and W(items[1]) ~= "i" and W(items[1]) ~= "we" and items[1].entry then
							subjPrefix = items[1].entry.ja .. "は"
						end
						if thanIdx then
							-- Only treat the RHS of "than" as a verb phrase when it has 2+ words (e.g. "than do pvp"),
							-- leaving single-noun comparisons ("I'd rather play healer than tank") to Syntax.lua.
							if n > thanIdx + 1 then
								local toV2 = { { kind = "word", w = "to", base = "to", orig = "to" } }
								for m = thanIdx + 1, n do toV2[#toV2 + 1] = items[m] end
								local p2 = T.Syntax.NewParser(toV2)
								local v2Ja
								for _, inf in ipairs(p2:Inf(1)) do
									if inf.stop == #toV2 + 1 then
										local ok2, txt2 = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
										if ok2 and txt2 and txt2 ~= "" then v2Ja = txt2 break end
									end
								end
								if v2Ja then
									return subjPrefix .. v2Ja .. "より" .. v1Ja .. "方がいいです", questionMark
								end
							end
						else
							return subjPrefix .. "むしろ" .. v1Ja .. "方がいいです", questionMark
						end
					end
				end
				break
			end
		end

		-- Leading "compared to/with <NP>" as a standalone segment
		if (w1 == "compared to" or w1 == "compared with") and n >= 2 then
			local npItems = Slice(items, 2, n)
			local npJa
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
				local p = T.Syntax.NewParser(npItems)
				local bestNP
				for _, a in ipairs(p:NP(1)) do
					if a.stop == #npItems + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
				end
				if bestNP then
					local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
					if okNP and txtNP and txtNP ~= "" then npJa = txtNP end
				end
			end
			if npJa then return npJa .. "と比べて", false end
		end

		-- Standalone participial / framing phrases before a comma:
		-- "speaking of <NP>", "considering <NP>", "judging by/from <NP>", "given <NP>", "based on <NP>", "starting from <NP>"
		if not isLast and n >= 2 then
			local frameStart, frameSuffix
			if w1 == "speaking" and W(items[2]) == "of" and n >= 3 and W(items[3]) ~= "which" then
				frameStart, frameSuffix = 3, "といえば"
			elseif w1 == "considering" then
				frameStart, frameSuffix = 2, "を考えると"
			elseif w1 == "given" then
				frameStart, frameSuffix = 2, "を考えると"
			elseif w1 == "judging" and (W(items[2]) == "by" or W(items[2]) == "from") and n >= 3 then
				frameStart, frameSuffix = 3, "から判断すると"
			elseif w1 == "based on" then
				frameStart, frameSuffix = 2, "に基づくと"
			elseif w1 == "based" and W(items[2]) == "on" and n >= 3 then
				frameStart, frameSuffix = 3, "に基づくと"
			elseif w1 == "starting" and W(items[2]) == "from" and n >= 3 then
				frameStart, frameSuffix = 3, "から"
			end
			if frameStart and frameStart <= n then
				local npItems = Slice(items, frameStart, n)
				local npJa
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.NPText then
					local p = T.Syntax.NewParser(npItems)
					local bestNP
					for _, a in ipairs(p:NP(1)) do
						if a.stop == #npItems + 1 and (not bestNP or a.score > bestNP.score) then bestNP = a end
					end
					if bestNP then
						local okNP, txtNP = pcall(T.Syntax.G.NPText, bestNP.node, "pp", {})
						if okNP and txtNP and txtNP ~= "" then npJa = txtNP end
					end
				end
				if not npJa or npJa == "" then
					npJa = translateCore(npItems, stats, false, keepSubject, false)
				end
				if npJa and npJa ~= "" then return npJa .. frameSuffix, false end
			end
		end

		-- Negative participial clause before a comma: "not knowing the mechanics," -> "ギミックを知らなかったので"
		if not isLast and w1 == "not" and n >= 3 and items[2].kind == "word" and items[2].infl == "ing" then
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local p = T.Syntax.NewParser(items)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == n + 1 then
						local okG, txt = pcall(T.Syntax.G.GerText, g.node, { style = "plain", subordinate = true, noSubject = true })
						if okG and txt and txt ~= "" and txt:sub(-6) == "ない" then
							return txt:sub(1, -7) .. "なかったので", false
						end
					end
				end
			end
		end

		-- Standalone leading time/concession/contrast PP segment: "after this run", "despite being undergeared", "for the sake of time", "out of 10 runs"
		if (w1 == "after" or w1 == "before" or w1 == "during" or w1 == "despite" or w1 == "in spite of"
			or w1 == "for the sake of" or w1 == "contrary to" or w1 == "in contrast to" or w1 == "out of") and n >= 2 and not isLast then
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.PPText then
				local p = T.Syntax.NewParser(items)
				local bestPP
				for _, a in ipairs(p:PP(1)) do
					if a.stop == n + 1 and (not bestPP or a.score > bestPP.score) then bestPP = a end
				end
				if bestPP then
					local okPP, txtPP = pcall(T.Syntax.G.PPText, bestPP.node, {})
					if okPP and txtPP and txtPP ~= "" then
						if w1 == "out of" and bestPP.node.np then
							local npJa = T.Syntax.G.NPText(bestPP.node.np, "pp", {})
							if npJa and npJa ~= "" then return npJa .. "のうち", false end
						end
						if (w1 == "after" or w1 == "before" or w1 == "during") and bestPP.node.np and not bestPP.node.np.gerund then
							local npJa = T.Syntax.G.NPText(bestPP.node.np, "pp", {})
							if npJa and npJa ~= "" then
								local suf = w1 == "after" and "の後に" or (w1 == "before" and "の前に" or "の間に")
								return npJa .. suf, false
							end
						end
						return txtPP, false
					end
				end
			end
		end

		-- "in order to <V...>" (leading or mid-clause) & "so as [not] to <V...>"
		if w1 == "in" and W(items[2]) == "order" and W(items[3]) == "to" and n >= 4 then
			if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
				local rem = Slice(items, 3, n)
				local p = T.Syntax.NewParser(rem)
				for _, inf in ipairs(p:Inf(1)) do
					if inf.stop == #rem + 1 then
						local okI, txt = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
						if okI and txt and txt ~= "" then return txt .. "ために", false end
					end
				end
			end
		end
		for k = 2, n - 3 do
			if W(items[k]) == "in" and W(items[k + 1]) == "order" and W(items[k + 2]) == "to" then
				local mainPart = Slice(items, 1, k - 1)
				local infPart = Slice(items, k + 2, n)
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
					local p = T.Syntax.NewParser(infPart)
					for _, inf in ipairs(p:Inf(1)) do
						if inf.stop == #infPart + 1 then
							local okI, purpose = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
							local mainJa, mainQ = translateCore(mainPart, stats, questionMark, keepSubject, isLast)
							if okI and purpose and purpose ~= "" and mainJa and mainJa ~= "" then
								return purpose .. "ために、" .. mainJa, mainQ
							end
						end
					end
				end
				break
			end
			if W(items[k]) == "so" and W(items[k + 1]) == "as" and (W(items[k + 2]) == "to" or (W(items[k + 2]) == "not" and W(items[k + 3]) == "to")) then
				local negInf = W(items[k + 2]) == "not"
				local toIdx = negInf and (k + 3) or (k + 2)
				local mainPart = Slice(items, 1, k - 1)
				local infPart = Slice(items, toIdx, n)
				if T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
					local p = T.Syntax.NewParser(infPart)
					for _, inf in ipairs(p:Inf(1)) do
						if inf.stop == #infPart + 1 then
							local okI, purpose = pcall(T.Syntax.G.InfText, inf.node, { style = "plain", subordinate = true, noSubject = true, form = negInf and { negative = true } or nil })
							local mainJa, mainQ = translateCore(mainPart, stats, questionMark, keepSubject, isLast)
							if okI and purpose and purpose ~= "" and mainJa and mainJa ~= "" then
								return purpose .. "ように、" .. mainJa, mainQ
							end
						end
					end
				end
				break
			end
		end

		-- "it is/was <adj> of/for <person> to <V...>"
		if w1 == "it" and (W(items[2]) == "is" or W(items[2]) == "was") and n >= 6 then
			local past = W(items[2]) == "was"
			local adjJa, adjClass, prepW, prepIdx
			if W(items[3]) == "kind of" then
				-- "it was kind of him to ...": "kind of" was tagged as the adverb phrase "ちょっと"
				adjJa, adjClass, prepW, prepIdx = "親切", "na", "of", 3
			elseif items[3].kind == "word" and items[3].entry and items[3].w:sub(-4) == " for" then
				adjJa, adjClass, prepW, prepIdx = items[3].entry.ja, items[3].entry.class, "for", 3
			elseif items[3].kind == "word" and items[3].entry and (items[3].entry.pos == "a" or (items[3].entry.alts and items[3].entry.alts.a))
				and (W(items[4]) == "of" or W(items[4]) == "for") then
				local ae = items[3].entry.pos == "a" and items[3].entry or items[3].entry.alts.a
				adjJa, adjClass, prepW, prepIdx = ae.ja, ae.class, W(items[4]), 4
			end
			if adjJa and prepIdx then
				local toIdx
				for m = prepIdx + 2, n - 1 do
					if W(items[m]) == "to" then toIdx = m break end
				end
				if toIdx and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.InfText then
					local personItems = Slice(items, prepIdx + 1, toIdx - 1)
					local infItems = Slice(items, toIdx, n)
					local personJa
					if #personItems == 1 and personItems[1].kind == "word" and personItems[1].entry then
						personJa = personItems[1].entry.ja
					else
						local pp = T.Syntax.NewParser(personItems)
						local bestP
						for _, a in ipairs(pp:NP(1)) do
							if a.stop == #personItems + 1 and (not bestP or a.score > bestP.score) then bestP = a end
						end
						if bestP then
							local okP, txtP = pcall(T.Syntax.G.NPText, bestP.node, "pp", {})
							if okP and txtP and txtP ~= "" then personJa = txtP end
						end
					end
					local ip = T.Syntax.NewParser(infItems)
					for _, inf in ipairs(ip:Inf(1)) do
						if inf.stop == #infItems + 1 then
							local okI, infJa = pcall(T.Syntax.G.InfText, inf.node, { style = "attr", subordinate = true, noSubject = true })
							if okI and infJa and infJa ~= "" and personJa and personJa ~= "" then
								local cop = T.Copula(adjJa, adjClass or "na", { past = past })
								if prepW == "of" then
									local who = (W(personItems[1]) == "you" and #personItems == 1) and "" or (personJa .. "が")
									return who .. infJa .. "なんて" .. cop, questionMark
								else
									return personJa .. "にとって" .. infJa .. "のは" .. cop, questionMark
								end
							end
						end
					end
				end
			end
		end

		-- "<prefix> such a/an <adj> <N> that <result>" -> "because <prefix> a very <adj> <N>, <result>"
		for k = 2, n - 5 do
			if W(items[k]) == "such" and (W(items[k + 1]) == "a" or W(items[k + 1]) == "an") then
				local thatIdx
				for m = k + 3, n - 2 do
					if W(items[m]) == "that" then thatIdx = m break end
				end
				if thatIdx then
					local cause = { { kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") } }
					for m = 1, k - 1 do cause[#cause + 1] = items[m] end
					cause[#cause + 1] = items[k + 1]
					cause[#cause + 1] = { kind = "word", w = "very", base = "very", orig = "such", entry = { pos = "adv", ja = "とても" } }
					for m = k + 2, thatIdx - 1 do cause[#cause + 1] = items[m] end
					local resItems = Slice(items, thatIdx + 1, n)
					local t1 = translateCore(cause, stats, false, keepSubject, false)
					local t2, q2 = translateCore(resItems, stats, questionMark, keepSubject, isLast)
					if t1 and t1 ~= "" and t2 and t2 ~= "" then
						return t1 .. "、" .. t2, q2
					end
				end
				break
			end
		end

		-- "<cause> so <adj/adv> [that] <result clause>" -> "<cause>とても<adj/adv>ので、<result>"
		for k = 2, n - 3 do
			if W(items[k]) == "so" and items[k + 1] and items[k + 1].kind == "word"
				and items[k + 1].entry and (items[k + 1].entry.pos == "a" or items[k + 1].entry.pos == "adv" or (items[k + 1].entry.alts and items[k + 1].entry.alts.a)) then
				local hasThat = W(items[k + 2]) == "that"
				local resStart = hasThat and (k + 3) or (k + 2)
				if resStart <= n - 1 and items[resStart].kind == "word"
					and (hasThat or (items[resStart].entry and (items[resStart].entry.pos == "pn" or items[resStart].entry.pos == "n" or items[resStart].entry.pos == "det"))
						or W(items[resStart]) == "the" or W(items[resStart]) == "a" or W(items[resStart]) == "nobody" or W(items[resStart]) == "no one") then
					local cause = {
						{ kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") },
					}
					for m = 1, k - 1 do cause[#cause + 1] = items[m] end
					cause[#cause + 1] = { kind = "word", w = "very", base = "very", orig = "so", entry = { pos = "adv", ja = "とても" } }
					cause[#cause + 1] = items[k + 1]
					local resItems = Slice(items, resStart, n)
					local t1 = translateCore(cause, stats, false, keepSubject, false)
					local t2, q2 = translateCore(resItems, stats, questionMark, keepSubject, isLast)
					if t1 and t1 ~= "" and t2 and t2 ~= "" then return t1 .. "、" .. t2, q2 end
					break
				end
			end
		end

		-- "it is no use <V-ing>" / "there is no point [in] <V-ing>" -> "<V-ing>しても無駄です"
		if ((w1 == "it" and (W(items[2]) == "is" or W(items[2]) == "was") and W(items[3]) == "no" and W(items[4]) == "use")
			or (w1 == "there" and (W(items[2]) == "is" or W(items[2]) == "was") and W(items[3]) == "no" and W(items[4]) == "point")) and n >= 5 then
			local gStart = (W(items[4]) == "point" and W(items[5]) == "in") and 6 or 5
			if gStart <= n and T.Syntax and T.Syntax.NewParser and T.Syntax.G and T.Syntax.G.GerText then
				local rem = Slice(items, gStart, n)
				local p = T.Syntax.NewParser(rem)
				for _, g in ipairs(p:Gerund(1)) do
					if g.stop == #rem + 1 then
						local okG, te = pcall(T.Syntax.G.GerText, g.node, { style = "te", subordinate = true, noSubject = true })
						local past = W(items[2]) == "was"
						if okG and te and (te:sub(-3) == "て" or te:sub(-3) == "で") then
							return te .. "も" .. (past and "無駄でした" or "無駄です"), questionMark
						end
						local okA, attr = pcall(T.Syntax.G.GerText, g.node, { style = "attr", subordinate = true, noSubject = true })
						if okA and attr and attr ~= "" then
							return attr .. "のは" .. (past and "無駄でした" or "無駄です"), questionMark
						end
					end
				end
			end
		end

		-- "it took [me/us] forever to <V...>"
		if w1 == "it" and (W(items[2]) == "took" or W(items[2]) == "takes") then
			local fIdx = (W(items[3]) == "me" or W(items[3]) == "us") and 4 or 3
			if W(items[fIdx]) == "forever" and W(items[fIdx + 1]) == "to" and fIdx + 2 <= n then
				local sub = {
					{ kind = "word", w = "it", base = "it", orig = "it", entry = LookupNormal("it") },
					items[2],
					{ kind = "word", w = "a", base = "a", orig = "a" },
					{ kind = "word", w = "long", base = "long", orig = "long", entry = { pos = "a", ja = "長い", class = "i" } },
					{ kind = "word", w = "time", base = "time", orig = "time", entry = { pos = "n", ja = "時間", time = true } },
				}
				for k = fIdx + 1, n do sub[#sub + 1] = items[k] end
				local text = translateCore(sub, stats, questionMark, keepSubject, isLast)
				if text and text ~= "" then return text, questionMark end
			end
		end
	end

	-- 1. First try direct complete frame match on the raw segment.
	local direct, directQ = C.MatchFrame(items, stats, questionMark)
	if direct then return direct, directQ end

	-- 2. Check glued multi-call lines ("tank down rez pls", "lf2m vcr+0 need tank and heal").
	local glued = SplitGluedCalls(items)
	if glued then
		local out, q = {}, false
		for idx, part in ipairs(glued) do
			part = NormalizeItems(part)
			local subQ = questionMark and idx == #glued
			local subLast = isLast and idx == #glued
			local ja, partQ = C.MatchFrame(part, stats, subQ)
			if not ja then
				local pfx, core, sfx = StripDiscourse(part)
				if pfx or sfx then
					core = NormalizeItems(core)
					local body, bodyQ = C.MatchFrame(core, stats, subQ)
					if not body then
						body, bodyQ = translateCore(core, stats, subQ, keepSubject, subLast)
					end
					if body and body ~= "" then
						local pieces = {}
						if pfx and #pfx > 0 then pieces[#pieces + 1] = table.concat(pfx, "、") end
						pieces[#pieces + 1] = body
						if sfx and #sfx > 0 then pieces[#pieces + 1] = table.concat(sfx, "、") end
						ja, partQ = table.concat(pieces, "、"), bodyQ
					end
				end
				if not ja then
					ja, partQ = translateCore(part, stats, subQ, keepSubject, subLast)
				end
			end
			if ja and ja ~= "" then out[#out + 1] = ja end
			q = q or partQ
		end
		if #out > 0 then return table.concat(out, "、"), q end
	end

	-- 3. Normalise colloquial tokens ("idk what...", "dc ed", "real quick", "so bad", "sorry for wait").
	local norm = NormalizeItems(items)
	local changed = norm ~= items

	-- 4. Strip leading/trailing discourse markers ("tbh ...", "mb ...", "... sry", "... pst", "gg wp all").
	local prefix, core, suffix = StripDiscourse(norm)
	if prefix or suffix or changed then
		-- Try frame match on the cleaned core first.
		local body, bodyQ = C.MatchFrame(core, stats, questionMark)
		if not body then
			body, bodyQ = translateCore(core, stats, questionMark, keepSubject, isLast)
		end
		if body and body ~= "" then
			if prefix then
				for _ = 1, #prefix do stats.known = (stats.known or 0) + 1 end
			end
			if suffix then
				for _ = 1, #suffix do stats.known = (stats.known or 0) + 1 end
			end
			local pieces = {}
			if prefix and #prefix > 0 then pieces[#pieces + 1] = table.concat(prefix, "、") end
			pieces[#pieces + 1] = body
			if suffix and #suffix > 0 then pieces[#pieces + 1] = table.concat(suffix, "、") end
			return table.concat(pieces, "、"), bodyQ
		end
	end

	return nil
end
