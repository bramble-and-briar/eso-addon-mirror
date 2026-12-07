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
	t = "タンク", tank = "タンク", tanks = "タンク",
	h = "ヒーラー", heal = "ヒーラー", heals = "ヒーラー", healer = "ヒーラー", healers = "ヒーラー",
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

	-- "anyone up for <content>?" / "up for <content>?"
	do
		local start
		if (w1 == "anyone" or w1 == "anybody") and W(items[2]) == "up" and W(items[3]) == "for" then start = 4
		elseif w1 == "up" and W(items[2]) == "for" then start = 3 end
		if start and start <= n then
			local target = ParseContent(items, start, n) or ParseItemSpan(items, start, n)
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

local function ParseItemSpan(items, a, b, naturalQty)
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

	-- "meet [me/us] at <place>"
	if w1 == "meet" and n >= 3 then
		local atIdx = (W(items[2]) == "me" or W(items[2]) == "us") and 3 or 2
		if W(items[atIdx]) == "at" and atIdx < n then
			local place = ParseItemSpan(items, atIdx + 1, n)
			if place then
				return place .. "で会いましょう", false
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

	-- "be back in 3 mins" / "back in 5 mins"
	if ((w1 == "be" and W(items[2]) == "back" and W(items[3]) == "in" and n >= 4)
		or ((w1 == "be back" or w1 == "back") and W(items[2]) == "in" and n >= 3)) then
		local start = w1 == "be" and 4 or 3
		local dur, nxt = ParseDuration(items, start)
		if dur and nxt == n + 1 then
			return dur .. "後に戻ります", false
		end
	end

	-- "10 seconds left" / "5 mins left" / "2m left"
	do
		local dur, nxt = ParseDuration(items, 1)
		if dur and nxt == n and W(items[n]) == "left" then
			return "残り" .. dur, false
		end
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
		local body = ParseItemSpan(items, 3, n)
		if body then return "なんて" .. body .. "でしょう", false end
	end

	-- "I am down for <X>" / "down for <X>"
	do
		local start
		if w1 == "i" and W(items[2]) == "am" and W(items[3]) == "down" and W(items[4]) == "for" then start = 5
		elseif w1 == "down" and W(items[2]) == "for" then start = 3 end
		if start and start <= n then
			local wT = W(items[start])
			if start == n and (wT == "whatever" or wT == "anything") then
				return "何でもいいですよ", false
			end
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

		-- "feel free to <verb...>" -> normalize "feel free to" to adverb "気軽に" so any following clause works!
		if w == "feel" and w2 == "free" and W(items[i + 2]) == "to" and i + 3 <= n then
			out[#out + 1] = {
				kind = "word", w = "simply", base = "feel free", orig = it.orig,
				entry = { pos = "adv", ja = "気軽に" },
			}
			i = i + 3; normChanged = true
		-- "no longer <V>" -> "[we] do not <V> anymore" (preserves negation!)
		elseif ((w == "no longer" and i + 1 <= n) or (w == "no" and w2 == "longer" and i + 2 <= n)) then
			local skip = w == "no longer" and 1 or 2
			if #out == 0 then
				out[#out + 1] = { kind = "word", w = "we", base = "we", orig = "we", entry = LookupNormal("we") }
			end
			local prevW = #out >= 1 and W(out[#out]) or nil
			local hasAux = prevW == "am" or prevW == "is" or prevW == "are" or prevW == "was" or prevW == "were"
				or prevW == "can" or prevW == "could" or prevW == "will" or prevW == "would" or prevW == "should"
				or prevW == "have" or prevW == "has" or prevW == "had" or prevW == "do" or prevW == "does" or prevW == "did"
			if not hasAux then
				out[#out + 1] = { kind = "word", w = "do", base = "do", orig = "do", entry = LookupNormal("do") }
			end
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			out[#out + 1] = {
				kind = "word", w = "anymore", base = "no longer", orig = it.orig,
				entry = { pos = "adv", ja = "もう" },
			}
			i = i + skip; normChanged = true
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
		-- "had better <verb>" -> "should <verb>"
		elseif w == "had" and w2 == "better" and i + 2 <= n then
			out[#out + 1] = { kind = "word", w = "should", base = "should", orig = it.orig }
			i = i + 2; normChanged = true
		-- "happen to <verb>" -> adverb "もしかして" + <verb>
		elseif w == "happen" and w2 == "to" and i + 2 <= n then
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
		-- "as many/much <NP> as possible" -> "できるだけ多くの<NP>"
		elseif w == "as" and (w2 == "many" or w2 == "much") and i + 4 <= n
			and W(items[i + 3]) == "as" and W(items[i + 4]) == "possible" then
			out[#out + 1] = {
				kind = "word", w = "many", base = "as many as possible", orig = it.orig,
				entry = { pos = "det", ja = w2 == "many" and "できるだけたくさんの" or "できるだけ多くの" },
			}
			out[#out + 1] = items[i + 2]
			i = i + 5; normChanged = true
		-- "way too ..." / "way <comparative>" -> adverb "ずっと" / "はるかに"
		elseif w == "way" and items[i + 1] and items[i + 1].kind == "word"
			and (w2 == "too" or items[i + 1].infl == "comparative" or w2 == "better" or w2 == "worse" or w2 == "more" or w2 == "less") then
			out[#out + 1] = {
				kind = "word", w = "very", base = "way", orig = it.orig,
				entry = { pos = "adv", ja = "はるかに" },
			}
			i = i + 1; normChanged = true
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
		-- "<comp> and <same comp>" ("harder and harder", "better and better") -> "どんどん" + <comp>
		elseif items[i].kind == "word" and (items[i].infl == "comparative" or w == "better" or w == "worse")
			and w2 == "and" and W(items[i + 2]) == w then
			out[#out + 1] = {
				kind = "word", w = "gradually", base = "more and more", orig = it.orig,
				entry = { pos = "adv", ja = "どんどん" },
			}
			out[#out + 1] = it
			i = i + 3; normChanged = true
		-- "nowhere near as <adj> as" -> "not" + "まったく" + "as <adj> as"
		elseif w == "nowhere" and w2 == "near" and W(items[i + 2]) == "as" and i + 4 <= n then
			out[#out + 1] = { kind = "word", w = "not", base = "not", orig = "not" }
			out[#out + 1] = {
				kind = "word", w = "completely", base = "nowhere near", orig = it.orig,
				entry = { pos = "adv", ja = "まったく" },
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
			or prevW == "were" or prevW == "be" or prevW == "still" or prevW == "not"
		if (wk == "brb" or wk == "afk" or wk == "omw" or wk == "gtg") and not afterBeOrNeg then
			return { Slice(items, 1, k - 1), Slice(items, k, #items) }
		end
		if wk == "i" and W(items[k + 1]) == "am" and k + 2 <= #items
			and items[k - 1].kind == "word" and not ({ that = true, ["if"] = true, when = true, because = true, since = true, ["while"] = true, ["and"] = true, but = true, so = true })[prevW or ""]
			and not (items[k - 1].entry and items[k - 1].entry.pos == "v") then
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

	-- Trailing "if needed"
	if #items >= 3 and W(items[#items - 1]) == "if" and W(items[#items]) == "needed" then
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
		-- Leading "sec ..." / "1 sec ..."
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

		-- "would/do you mind <V-ing ...>" -> "can you <V-base ...>"
		if (w1 == "would" or w1 == "do") and W(items[2]) == "you" and W(items[3]) == "mind" and n >= 4
			and items[4].kind == "word" and items[4].infl == "ing" and items[4].base then
			local baseEntry = LookupNormal(items[4].base)
			if baseEntry then
				local sub = {
					{ kind = "word", w = "can", base = "can", orig = "can" },
					items[2],
					{ kind = "word", w = items[4].base, base = items[4].base, orig = items[4].orig, entry = baseEntry },
				}
				for k = 5, n do sub[#sub + 1] = items[k] end
				local text = translateCore(sub, stats, true, keepSubject, isLast)
				if text and text ~= "" then return text, true end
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

		-- "it seems/feels/looks/sounds like <clause>" -> "<clause (plain)>みたいです/気がします/ようです"
		if w1 == "it" and n >= 4 then
			local SEEM_SUFFIX = {
				seems = "みたいです", seemed = "みたいでした",
				feels = "気がします", felt = "気がしました",
				looks = "ようです", looked = "ようでした",
				sounds = "みたいです", sounded = "みたいでした",
			}
			local PHRASE_SUFFIX = {
				["feels like"] = "気がします", ["felt like"] = "気がしました",
				["seems like"] = "みたいです", ["seemed like"] = "みたいでした",
				["looks like"] = "ようです", ["looked like"] = "ようでした",
				["sounds like"] = "みたいです", ["sounded like"] = "みたいでした",
			}
			local suf, startIdx
			if W(items[3]) == "like" and n >= 5 and SEEM_SUFFIX[W(items[2]) or ""] then
				suf, startIdx = SEEM_SUFFIX[W(items[2])], 4
			elseif PHRASE_SUFFIX[W(items[2]) or ""] and n >= 4 then
				suf, startIdx = PHRASE_SUFFIX[W(items[2])], 3
			end
			if suf then
				local inner = Slice(items, startIdx, n)
				local text = translateCore(inner, stats, questionMark, keepSubject, isLast)
				if text and text ~= "" then
					local plain = T.ToPlain and T.ToPlain(text) or text
					return plain .. suf, questionMark
				end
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

		-- "<cause> so <adj> [that] <result clause>" -> "<cause>とても<adj>ので、<result>"
		for k = 2, n - 3 do
			if W(items[k]) == "so" and items[k + 1] and items[k + 1].kind == "word"
				and items[k + 1].entry and (items[k + 1].entry.pos == "a" or (items[k + 1].entry.alts and items[k + 1].entry.alts.a)) then
				local resStart = W(items[k + 2]) == "that" and (k + 3) or (k + 2)
				if resStart <= n - 1 and items[resStart].kind == "word"
					and (items[resStart].entry and (items[resStart].entry.pos == "pn" or items[resStart].entry.pos == "n" or items[resStart].entry.pos == "det")
						or W(items[resStart]) == "the" or W(items[resStart]) == "a" or W(items[resStart]) == "nobody" or W(items[resStart]) == "no one") then
					local cause = {
						{ kind = "word", w = "because", base = "because", orig = "because", entry = LookupNormal("because") },
					}
					for m = 1, k - 1 do cause[#cause + 1] = items[m] end
					cause[#cause + 1] = { kind = "word", w = "very", base = "very", orig = "so", entry = { pos = "adv", ja = "とても" } }
					cause[#cause + 1] = items[k + 1]
					for m = resStart, n do cause[#cause + 1] = items[m] end
					local text = translateCore(cause, stats, questionMark, keepSubject, isLast)
					if text and text ~= "" then return text, questionMark end
					break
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
			local subQ = questionMark and idx == #glued
			local subLast = isLast and idx == #glued
			local ja, partQ = C.MatchFrame(part, stats, subQ)
			if not ja then
				ja, partQ = translateCore(part, stats, subQ, keepSubject, subLast)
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
