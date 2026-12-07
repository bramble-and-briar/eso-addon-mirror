-- PB's Translate -- Semantic categories, ESO client context, and recent chat history
--
-- Gives the translation engine three lightweight sources of disambiguation:
--   1. Semantic ontology tags on nouns ("dungeon", "gear", "skill", "siege", "quest", ...)
--      so verbs like run / drop / pop / pull / farm / swap pick the right Japanese sense
--      based on their object without needing an entry for every verb-noun pair.
--   2. Live ESO client context (Cyrodiil, Imperial City, dungeon/trial, battleground,
--      in-combat state, and chat channel kind: zone / party / guild / whisper / say).
--   3. Per-channel rolling chat history (last 8 lines) so ultra-short replies ("me",
--      "i can", "inv", "deal", "sold", "r") can resolve cleanly against the active topic.
--
-- Default state is neutral (all flags false, empty history), so stateless unit tests and
-- standalone /jp translations are completely deterministic.
--
-- Lua 5.1 compatible.

PBsTranslate = PBsTranslate or {}
local T = PBsTranslate

local Ctx = {
	inCyrodiil = false,
	inImperialCity = false,
	inDungeon = false,
	inBattleground = false,
	inCombat = false,
	channel = nil, -- "zone" | "party" | "guild" | "whisper" | "say" | nil
	history = {},  -- [channelKey] = { { topic = ..., raw = ..., ja = ... }, ... }
	maxHistory = 8,
}
T.Context = Ctx

function T.SetContext(patch)
	if type(patch) ~= "table" then return end
	if patch.inCyrodiil ~= nil then Ctx.inCyrodiil = patch.inCyrodiil == true end
	if patch.inImperialCity ~= nil then Ctx.inImperialCity = patch.inImperialCity == true end
	if patch.inDungeon ~= nil then Ctx.inDungeon = patch.inDungeon == true end
	if patch.inBattleground ~= nil then Ctx.inBattleground = patch.inBattleground == true end
	if patch.inCombat ~= nil then Ctx.inCombat = patch.inCombat == true end
	if patch.channel ~= nil then
		Ctx.channel = patch.channel ~= false and patch.channel or nil
	end
end

function T.ResetContext()
	Ctx.inCyrodiil = false
	Ctx.inImperialCity = false
	Ctx.inDungeon = false
	Ctx.inBattleground = false
	Ctx.inCombat = false
	Ctx.channel = nil
	Ctx.history = {}
end

-- ---------------------------------------------------------------------------------------
-- Rolling per-channel conversation topic tracker
-- ---------------------------------------------------------------------------------------

local function DetectTopic(rawText, jaText)
	local low = T.Lower(rawText or "")
	if low:find("%f[%a]lf[gmf1-9]") or low:find("looking for") or low:find("need 1") or low:find("need 2")
		or low:find("need tank") or low:find("need heal") or low:find("need dps") or low:find("room for")
		or low:find("spot open") or (jaText and (jaText:find("募集", 1, true) or jaText:find("枠", 1, true))) then
		return "lfg"
	end
	if low:find("%f[%a]wt[sb]%f[%A]") or low:find("%f[%a]pc%f[%A]") or low:find("price check")
		or low:find("%f[%a]cod%f[%A]") or low:find("how much") or low:find("selling")
		or (jaText and (jaText:find("売りたい", 1, true) or jaText:find("買いたい", 1, true) or jaText:find("相場", 1, true))) then
		return "trade"
	end
	if low:find("%f[%a]inc%f[%A]") or low:find("%f[%a]ua%f[%A]") or low:find("lit")
		or low:find("keep") or low:find("siege") or low:find("scroll")
		or (jaText and (jaText:find("インカミング", 1, true) or jaText:find("砦", 1, true))) then
		return "pvp"
	end
	if low:find("boss") or low:find("wipe") or low:find("rez") or low:find("taunt")
		or low:find("mech") or low:find("adds") or low:find("ready") or low:find("pull")
		or (jaText and (jaText:find("ボス", 1, true) or jaText:find("蘇生", 1, true) or jaText:find("準備", 1, true))) then
		return "combat"
	end
	return nil
end

function T.RecordChatContext(channel, rawText, jaText)
	local key = channel or Ctx.channel or "default"
	local topic = DetectTopic(rawText, jaText)
	if not topic then return end
	local list = Ctx.history[key]
	if not list then
		list = {}
		Ctx.history[key] = list
	end
	list[#list + 1] = { topic = topic, raw = rawText, ja = jaText }
	if #list > Ctx.maxHistory then
		table.remove(list, 1)
	end
end

function Ctx.RecentTopic(channel)
	local key = channel or Ctx.channel or "default"
	local list = Ctx.history[key]
	if list and #list > 0 then
		return list[#list].topic
	end
	return nil
end

-- Resolve ultra-short replies ONLY when live chat context or channel history gives clear intent.
-- Never overrides user lexicon entries.
function Ctx.ResolveShortReply(items, questionMark)
	if #items == 0 or #items > 2 then return nil end
	local u = T.userLexicon
	for _, it in ipairs(items) do
		if it.kind == "word" and u and (u[it.w] or (it.base and u[it.base]) or (it.orig and u[T.Lower(it.orig)])) then return nil end
	end
	local w1 = items[1] and items[1].kind == "word" and items[1].w or nil
	local w2 = items[2] and items[2].kind == "word" and items[2].w or nil
	if not w1 then return nil end

	local topic = Ctx.RecentTopic()
	local ch = Ctx.channel

	-- Active LFG conversation replies
	if topic == "lfg" then
		if #items == 1 then
			if w1 == "me" then return "参加希望です（私）", false
			elseif w1 == "inv" or w1 == "invite" then return "招待お願いします", false
			elseif w1 == "full" then return "満員です", false
			elseif w1 == "x" then return "招待希望（x）", false
			end
		elseif #items == 2 and w1 == "i" and w2 == "can" then
			return "私できます", false
		end
	end

	-- Active trade conversation replies
	if topic == "trade" then
		if #items == 1 then
			if w1 == "deal" then return "取引成立です", false
			elseif w1 == "sold" then return "売れました", false
			elseif w1 == "pass" then return "今回は見送ります", false
			elseif w1 == "hm" then return "いくらですか", true
			elseif w1 == "pc" then return "相場確認", false
			end
		elseif #items == 2 and w1 == "how" and w2 == "much" then
			return "いくらですか", true
		end
	end

	-- Active dungeon / combat replies
	if (topic == "combat" or Ctx.inDungeon or Ctx.inCombat) and not T.cyrodiilPriority then
		if #items == 1 then
			local rawOrig = items[1].orig and T.Lower(items[1].orig) or nil
			if w1 == "r" or (w1 == "are" and rawOrig == "r") then return "準備OK", false
			elseif w1 == "rdy" or w1 == "ready" then
				return questionMark and "準備できていますか" or "準備OK", questionMark
			end
		end
	end

	-- Zone chat standalone "pc" = price check
	if ch == "zone" and #items == 1 and w1 == "pc" then
		return "相場確認", false
	end

	return nil
end

-- ---------------------------------------------------------------------------------------
-- Semantic ontology tags & verb-by-object disambiguation
-- ---------------------------------------------------------------------------------------

local TAGS = {
	-- Dungeons / Trials / Arenas / PvE content
	dungeon = "dungeon", dungeons = "dungeon", trial = "dungeon", trials = "dungeon",
	arena = "dungeon", arenas = "dungeon", delve = "dungeon", delves = "dungeon",
	raid = "dungeon", raids = "dungeon", pledge = "dungeon", pledges = "dungeon",
	dolmen = "dungeon", dolmens = "dungeon", geyser = "dungeon", harrowstorm = "dungeon",
	rnd = "dungeon", random = "dungeon", vet = "dungeon", normal = "dungeon",
	vss = "dungeon", vka = "dungeon", vrg = "dungeon", vdsa = "dungeon", vma = "dungeon",
	vbrp = "dungeon", vvh = "dungeon", vdsr = "dungeon", vse = "dungeon", vlc = "dungeon",
	vhof = "dungeon", vmol = "dungeon", vhrc = "dungeon", vaa = "dungeon", vso = "dungeon",
	vcr = "dungeon", ["vcr+0"] = "dungeon", ["vcr+1"] = "dungeon", ["vcr+2"] = "dungeon", ["vcr+3"] = "dungeon",
	["vas+0"] = "dungeon", ["vas+1"] = "dungeon", ["vas+2"] = "dungeon", ia = "dungeon",

	-- Gear / Sets / Builds / Mythics / Cosmetics
	set = "gear", sets = "gear", gear = "gear", build = "gear", setup = "gear",
	armor = "gear", armour = "gear", weapon = "gear", weapons = "gear",
	staff = "gear", bow = "gear", sword = "gear", shield = "gear", dagger = "gear",
	mythic = "gear", ["monster set"] = "gear", ["proc set"] = "gear", ["body set"] = "gear",
	jewelry = "gear", ring = "gear", necklace = "gear", helm = "gear", shoulder = "gear",
	trait = "gear", motif = "gear", motifs = "gear", lead = "gear", leads = "gear",
	antiquity = "gear", antiquities = "gear", mundus = "gear", ["mundus stone"] = "gear",
	["shadow mundus"] = "gear", ["thief mundus"] = "gear", ["lover mundus"] = "gear",
	oakensoul = "gear", oaken = "gear", velothi = "gear", ["pale order"] = "gear",
	relequen = "gear", releq = "gear", bahsei = "gear", ["coral riptide"] = "gear",
	whorl = "gear", ["pillar of nirn"] = "gear", spc = "gear", ["spell power cure"] = "gear",
	olorime = "gear", olo = "gear", pillager = "gear", jorvuld = "gear",
	saxhleel = "gear", sax = "gear", ["powerful assault"] = "gear", ["turning tide"] = "gear",
	["crimson oath"] = "gear", ["lucent echoes"] = "gear", pearlescent = "gear",
	nazaray = "gear", encratis = "gear", archdruid = "gear", kilt = "gear",

	-- Skills / Ultimates / Buffs
	skill = "skill", skills = "skill", ult = "skill", ults = "skill", ultimate = "skill",
	buff = "skill", buffs = "skill", debuff = "skill", debuffs = "skill",
	dot = "skill", dots = "skill", hot = "skill", hots = "skill",
	["major breach"] = "skill", ["minor breach"] = "skill", ["major courage"] = "skill",
	["major brutality"] = "skill", ["major sorcery"] = "skill", ["major resolve"] = "skill",
	["minor toughness"] = "skill", ["major slayer"] = "skill", ["major vulnerability"] = "skill",
	synergy = "skill", warhorn = "skill", horn = "skill", barrier = "skill",
	negate = "skill", nova = "skill", colossus = "skill", colo = "skill",
	bar = "skill", ["front bar"] = "skill", ["back bar"] = "skill",

	-- Consumables
	pot = "consumable", pots = "consumable", potion = "consumable", potions = "consumable",
	food = "consumable", drink = "consumable", elixir = "consumable", poison = "consumable",

	-- Siege / Camps
	siege = "siege", ram = "siege", rams = "siege", ballista = "siege", ballistas = "siege",
	trebuchet = "siege", treb = "siege", trebs = "siege", catapult = "siege", cata = "siege",
	oil = "siege", oils = "siege", meatbag = "siege", meatbags = "siege",
	camp = "siege", ["forward camp"] = "siege", fc = "siege", tent = "siege",

	-- Quests
	quest = "quest", quests = "quest", daily = "quest", dailies = "quest",
	writ = "quest", writs = "quest", ["master writ"] = "quest",

	-- Roles / Classes
	tank = "role", healer = "role", dps = "role", dd = "role", support = "role", role = "role",

	-- Enemies / Targets
	boss = "enemy", ["final boss"] = "enemy", ["last boss"] = "enemy",
	wb = "enemy", ["world boss"] = "enemy",
	add = "enemy", adds = "enemy", mob = "enemy", mobs = "enemy", trash = "enemy",
	enemy = "enemy", enemies = "enemy", guard = "enemy", guards = "enemy",
	dragon = "enemy", zerg = "enemy", bomber = "enemy", ganker = "enemy",

	-- Groups / Queues
	group = "group", grp = "group", party = "group", roster = "group",
	queue = "queue", bg = "queue", battleground = "queue", ["dungeon finder"] = "queue", ["group finder"] = "queue",

	-- Combat states / Resources
	taunt = "combat_state", aggro = "combat_state", block = "combat_state",
	stamina = "resource", magicka = "resource", stam = "resource", mag = "resource",
	resource = "resource", resources = "resource", health = "resource", hp = "resource",
}

function Ctx.TagOf(word)
	if not word then return nil end
	local direct = TAGS[word]
	if direct then return direct end
	-- Compound phrase fallback: "daily quest" -> "quest", "monster set" -> "set"
	local tail = word:match(" ([^ ]+)$")
	return tail and TAGS[tail] or nil
end

-- Choose the most natural Japanese verb entry given the English verb base and its object NP.
-- Returns an entry table or nil to keep the default dictionary verb.
function Ctx.ResolveVerbByObject(base, objNP, subjNP)
	if not base or (T.userLexicon and T.userLexicon[base]) then return nil end
	local objW = objNP and (objNP.w or (objNP.head and objNP.head.w)) or nil
	local objTag = Ctx.TagOf(objW)
	local subjW = subjNP and subjNP.w or nil
	local subjTag = Ctx.TagOf(subjW)

	-- "run <set/gear/skill>": 使う (not 周回する / 走る)
	if base == "run" and (objTag == "gear" or objTag == "skill") then
		return { ja = "使う", class = "5", particle = "を" }
	end
	-- "drop <siege/camp>": 設置する; "drop <ult/skill>": 撃つ; "drop <quest>": 破棄する; "drop <group>": 抜ける; "drop <taunt/block>": 切らす
	-- intransitive "<price/fps> drops": 下がる; "<gear/lead/set/item> drops": ドロップする
	if base == "drop" then
		if not objNP and subjNP and not subjNP.animate then
			if subjW == "price" or subjW == "prices" or subjW == "fps" or subjW == "cost" or subjW == "value" then
				return { ja = "下がる", class = "5" }
			end
			return { ja = "ドロップする", class = "s" }
		end
		if objTag == "siege" then return { ja = "設置する", class = "s", particle = "を" } end
		if objTag == "skill" then return { ja = "撃つ", class = "5", particle = "を" } end
		if objTag == "quest" then return { ja = "破棄する", class = "s", particle = "を" } end
		if objTag == "group" then return { ja = "抜ける", class = "1", particle = "を" } end
		if objTag == "combat_state" then return { ja = "切らす", class = "5", particle = "を" } end
	end
	-- "focus <healer/tank/boss/adds>": 集中攻撃する
	if base == "focus" and objNP and (objTag == "role" or objTag == "enemy" or objNP.animate) then
		return { ja = "集中攻撃する", class = "s", particle = "を" }
	end
	-- "hit <key/button>": 押す
	if base == "hit" and objW and (objW == "key" or objW == "wrong key" or objW == "button" or objW == "wrong button") then
		return { ja = "押す", class = "5", particle = "を" }
	end
	-- "grab <food/pots/gear>": 取ってくる
	if base == "grab" and (objTag == "consumable" or objTag == "gear") then
		return { ja = "取ってくる", class = "k", particle = "を" }
	end
	-- "work" with inanimate/system subject ("how sticker book works", "my addon isn't working"): 機能する
	if base == "work" and not objNP and subjNP and not subjNP.animate
		and not (subjNP.pron and ({ i = true, you = true, we = true, he = true, she = true, they = true })[subjNP.pron]) then
		return { ja = "機能する", class = "s" }
	end
	-- "pop <ult/skill>": 発動する; "pop <potion/food>": 使う; "<queue> popped": マッチする
	if base == "pop" then
		if objTag == "skill" then return { ja = "発動する", class = "s", particle = "を" } end
		if objTag == "consumable" then return { ja = "使う", class = "5", particle = "を" } end
		if not objNP and subjTag == "queue" then return { ja = "マッチする", class = "s" } end
	end
	-- "pull <boss/adds/enemy>": 釣る (in combat/dungeon contexts)
	if base == "pull" and objTag == "enemy" then
		return { ja = "釣る", class = "5", particle = "を" }
	end
	-- "farm <gear/set/lead/motif>": 集める (keep "farming mats" unchanged for existing snapshot)
	if base == "farm" and objTag == "gear" then
		return { ja = "集める", class = "1", particle = "を" }
	end
	-- "swap <bar/gear/skill/role>": 切り替える (or 交代する for tank/healer)
	if base == "swap" then
		if objW == "tank" or objW == "healer" then return { ja = "交代する", class = "s", particle = "を" } end
		if objTag == "skill" or objTag == "gear" or objTag == "role" then
			return { ja = "切り替える", class = "1", particle = "を" }
		end
	end
	-- "roll <role>": 作る
	if base == "roll" and objTag == "role" then
		return { ja = "作る", class = "5", particle = "を" }
	end
	-- "hold <boss/adds/aggro>": 引きつける; "hold <ult/skill>": 温存する
	if base == "hold" then
		if objTag == "enemy" or objW == "aggro" then return { ja = "引きつける", class = "1", particle = "を" } end
		if objTag == "skill" then return { ja = "温存する", class = "s", particle = "を" } end
	end
	-- "save <ult/skill/pot/stamina>": 温存する; "save <group/person>": 救う (not 保存する)
	if base == "save" then
		if objTag == "skill" or objTag == "consumable" or objTag == "resource" then
			return { ja = "温存する", class = "s", particle = "を" }
		end
		if objNP and (objTag == "group" or objNP.animate or (objNP.pron and ({ me = true, us = true, you = true, him = true, her = true, them = true })[objNP.pron])) then
			return { ja = "救う", class = "5", particle = "を" }
		end
	end
	-- "go for": animate subject ("we are going for trifecta") -> 狙う; inanimate ("motif goes for 200k") -> 取引される
	if base == "go for" then
		if subjNP and (subjNP.animate or (subjNP.pron and ({ i = true, you = true, we = true, he = true, she = true, they = true })[subjNP.pron])) then
			return { ja = "狙う", class = "5", particle = "を" }
		end
		return { ja = "取引される", class = "1", particle = "で" }
	end
	-- "clear <ram/siege>": 破壊する / 排除する
	if base == "clear" and objTag == "siege" then
		return { ja = "破壊する", class = "s", particle = "を" }
	end
	-- "fire" with skill subject ("my skills aren't firing"): 発動する
	if base == "fire" and not objNP and subjTag == "skill" then
		return { ja = "発動する", class = "s" }
	end
	-- "die" with device/controller subject ("my controller died"): 電源が切れる
	if base == "die" and not objNP and (subjW == "controller" or subjW == "battery" or subjW == "mic" or subjW == "headset") then
		return { ja = "切れる", class = "1" }
	end
	-- "freeze" with game/screen/device subject ("the game froze"): フリーズする
	if base == "freeze" and not objNP and (subjW == "game" or subjW == "screen" or subjW == "pc" or subjW == "ps5" or subjW == "xbox" or subjW == "console" or subjW == "client") then
		return { ja = "フリーズする", class = "s" }
	end
	-- "trade <person>": 取引する/と (not 交換する/を)
	if base == "trade" and objNP and (objNP.animate or (objNP.pron and ({ me = true, us = true, you = true, him = true, her = true, them = true })[objNP.pron])) then
		return { ja = "取引する", class = "s", particle = "と" }
	end
	-- "cover <person>": 援護する (not 覆う)
	if base == "cover" and objNP and (objNP.animate or (objNP.pron and ({ me = true, us = true, you = true, him = true, her = true, them = true })[objNP.pron])) then
		return { ja = "援護する", class = "s", particle = "を" }
	end
	-- "burn <boss/adds/it>": 一気に削る (not 燃やす)
	if base == "burn" and objNP and (objTag == "enemy" or objNP.pron == "it" or objNP.pron == "them") then
		return { ja = "一気に削る", class = "5", particle = "を" }
	end
	-- "wake <person> up": 起こす (transitive; leave intransitive "I wake up early" as 起きる)
	if base == "wake up" and objNP then
		return { ja = "起こす", class = "5", particle = "を" }
	end
	-- "hide <object>": 隠す (transitive; leave intransitive "hide behind pillar" as 隠れる)
	if base == "hide" and objNP then
		return { ja = "隠す", class = "5", particle = "を" }
	end
	-- "apply <buff/debuff/breach/dot>": 付与する (not 申し込む)
	if base == "apply" and objTag == "skill" then
		return { ja = "付与する", class = "s", particle = "を" }
	end
	-- "depend on" with subject "it" ("it depends on the group"): よる (not 頼る)
	if base == "depend on" and subjNP and subjNP.pron == "it" then
		return { ja = "よる", class = "5", particle = "に" }
	end
	-- "hit <limit/cap>": 達する
	if base == "hit" and objW and (objW == "limit" or objW == "furnishing limit" or objW == "cap") then
		return { ja = "達する", class = "s", particle = "に" }
	end
	return nil
end
