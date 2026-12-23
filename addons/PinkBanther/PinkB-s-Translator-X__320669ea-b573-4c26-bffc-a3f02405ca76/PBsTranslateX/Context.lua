-- PB's Translate X -- Semantic categories, ESO client context, and recent chat history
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
-- standalone /jpx translations are completely deterministic.
--
-- Lua 5.1 compatible.

PBsTranslateX = PBsTranslateX or {}
local T = PBsTranslateX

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
		Ctx.channelKey = patch.channelKey
	end
end

function T.ResetContext()
	Ctx.inCyrodiil = false
	Ctx.inImperialCity = false
	Ctx.inDungeon = false
	Ctx.inBattleground = false
	Ctx.inCombat = false
	Ctx.channel = nil
	Ctx.channelKey = nil
	Ctx.history = {}
end

-- ---------------------------------------------------------------------------------------
-- Rolling per-channel conversation topic tracker
-- ---------------------------------------------------------------------------------------

local function DetectTopic(rawText, jaText)
	local low = T.Lower(rawText or "")
	if low:find("^wt[bs]%s") or low:find("^buying ") or low:find("^selling ")
		or low:find("^want to buy ") or low:find("^want to sell ") then return "trade" end
	-- Keep guild invitations separate from a request for a trial group.
	if (low:find("%f[%a]guild%f[%A]") or low:find("^[%[<]")) and
		(low:find("recruit") or low:find("dues") or low:find("for inv") or low:find("looking for members")
		or (jaText and jaText:find("募集", 1, true))) then return "guild" end
	if low:find("%f[%a]lf[gmf1-9]") or low:find("looking for") or low:find("need 1") or low:find("need 2")
		or low:find("need tank") or low:find("need heal") or low:find("need dps") or low:find("room for")
		or low:find("spot open") or (jaText and (jaText:find("募集", 1, true) or jaText:find("枠", 1, true))) then
		return "lfg"
	end
	if low:find("%f[%a]wt[sb]%f[%A]") or low:find("%f[%a]pc%f[%A]") or low:find("price check")
		or low:find("%f[%a]cod%f[%A]") or low:find("how much") or low:find("selling")
		or (jaText and (jaText:find("値引き", 1, true) or jaText:find("値下げ", 1, true)
			or (jaText:find("ゴールド", 1, true) and low:find("%d"))))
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

-- A reply can only refer to the last message in this channel. Use the actual
-- category for separate guilds. A whisper category is shared by different
-- correspondents, so it cannot establish a safe conversation on its own.
local function clock()
	if type(GetFrameTimeSeconds) == "function" then return GetFrameTimeSeconds() end
	return 0
end

local function lastMessage(channel)
	if not channel and Ctx.channel == "whisper" then return end
	local list = Ctx.history[channel or Ctx.channelKey or Ctx.channel or "default"]
	local entry = list and list[#list]
	if entry then
		local age = clock() - entry.at
		if age >= 0 and age <= 60 then return entry end
	end
end

local function question(raw)
	local s = T.Lower(raw):gsub("[?!.]+$", ""):gsub("'", "")
	if s == "ready" or s == "rdy" or s == "everyone ready" or s == "are we ready" then return "ready" end
	if s:find("need the quest", 1, true) or s:find("share the quest", 1, true) then return "quest" end
	if s:find("^anyone need ") or s:find("^anyone want ") or s:find("^does anyone need ") then
		if s:find("ring") or s:find("staff") or s:find("necklace") or s:find("gear") or s:find("helm") then return "loot" end
	end
	if s:find("^can someone ") or s:find("^can anyone ") or s:find("^who can ") then
		if s:find(" rez ") or s:find(" res ") then return "rez" end
		if s:find(" tank$") then return "tank" end
		if s:find(" heal$") then return "heal" end
	end
end

local reply = {
	quest = { me="クエストが必要です", ["me too"]="私もクエストが必要です", ["yes pls"]="はい、共有お願いします", ["got it"]="クエストを受け取りました" },
	loot = { me="私が欲しいです", ["me pls"]="私にください", ["ill take it"]="私がもらいます", pass="今回は見送ります" },
	ready = { ["not yet"]="まだ準備できていません", ["one sec"]="準備するので少し待ってください", ["yep"]="準備OK" },
	rez = { ["i can"]="私が蘇生できます", ["on it"]="今蘇生しています", ["got it"]="私が蘇生します" },
	tank = { ["i can"]="私がタンクを出せます", me="私がタンクを担当します" },
	heal = { ["i can"]="私がヒーラーを出せます", me="私がヒーラーを担当します" },
	lfg = { hm="ハードモードですか？", ["still open"]="まだ空きはありますか？", ["got room"]="まだ空きはありますか？", ["im in"]="参加します", ["what role"]="どのロールが必要ですか？" },
	guild = {
		["any reqs"]="加入条件はありますか？", ["reqs"]="加入条件は何ですか？", ["dues"]="会費はいくらですか？",
		["any dues"]="会費はありますか？", ["inv pls"]="ギルドに招待してください", ["inv"]="ギルドに招待してください",
		["still open"]="まだギルドに入れますか？", ["got room"]="まだギルドに空きはありますか？",
		["mic required"]="マイクは必要ですか？", ["discord required"]="Discordへの参加は必要ですか？",
	},
	trade = {
		["lowest"]="いくらまで値下げできますか？", ["how low"]="いくらまで値下げできますか？",
		["for both"]="両方合わせてその値段ですか？", ["both"]="両方合わせてその値段ですか？",
		["hm for both"]="両方でいくらですか？", ["per item"]="1個あたりですか？",
		["negotiable"]="価格交渉はできますか？", ["any wiggle room"]="少し値下げできますか？",
		["too steep"]="その値段だと高すぎます", ["too much"]="その値段だと高すぎます",
		["per stack"]="1スタックあたりですか？", ["for all"]="全部でその値段ですか？",
		["each"]="1個あたりですか？", ["firm"]="値下げはできませんか？", ["take offers"]="価格交渉はできますか？",
		["hm ea"]="1個いくらですか？", ["hm for all"]="全部でいくらですか？", hm="いくらですか？", ["how much each"]="1個いくらですか？", ["ea"]="1個あたりですか？", ["cod"]="代金引換ですか？", ["still available"]="まだ買えますか？" },
}

function Ctx.EnglishReply(text)
	if #text > 28 or not Ctx.channel then return end
	local prev = lastMessage()
	if not prev then return end
	local key = T.Lower(T.Trim(text)):gsub("'", "")
	if T.cyrodiilPriority and prev.cyroSubject then
		local answer = T.CyroChat.Question(prev.cyroSubject, key)
		if answer then return answer end
	end
	local choices = reply[prev.question] or reply[prev.topic]
	if not choices then return end
	local phrase = key:gsub("[?!]+$", "")
	local value = choices[phrase]
	if prev.buying then
		if phrase == "lowest" or phrase == "how low" then return end
		if phrase == "highest" or phrase == "how high" then value = "いくらまで出せますか？" end
		if phrase == "still need" or phrase == "still buying" then value = "まだ買い取り中ですか？" end
		if phrase == "still available" then value = "まだ買い取ってもらえますか？" end
		if phrase == "i have some" then value = "いくつか売れます" end
	end
	-- Do not turn a question ("me?") into a statement or a command into a question.
	if not value or (key:find("?$") and not value:find("？$")) then return end
	if (key == "cod" or key == "ea") then return end
	if key == "hm" and prev.topic == "lfg" then return end
	return value
end

function T.RecordChatContext(channel, rawText, jaText)
	if type(rawText) ~= "string" then return end
	local key = channel or Ctx.channelKey or Ctx.channel or "default"
	local topic, prompt = DetectTopic(rawText, jaText), question(rawText)
	local subject
	if T.cyrodiilPriority and not prompt and topic ~= "trade" and topic ~= "guild" then
		subject = T.CyroChat.Subject(jaText)
	end
	if not topic and not prompt and not subject then
		-- An unrelated line ends the previous exchange, even if it has no topic.
		Ctx.history[key] = nil
		return
	end
	local list = Ctx.history[key] or {}
	Ctx.history[key] = list
	local buying = false
	if topic == "trade" then
		local low = T.Lower(rawText)
		buying = (low:find("^wtb ") or low:find("^buying ") or low:find("^want to buy ")) ~= nil
	end
	list[#list + 1] = { topic = topic, question = prompt, cyroSubject = subject, buying = buying, at = clock() }
	if #list > Ctx.maxHistory then table.remove(list, 1) end
end

function Ctx.RecentTopic(channel)
	local last = lastMessage(channel)
	if last then return last.topic end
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
	["crimson oath"] = "gear", ["lucent echoes"] = "gear", pearlescent = "gear", ["pearlescent ward"] = "gear",
	nazaray = "gear", encratis = "gear", archdruid = "gear", kilt = "gear", alkosh = "gear",
	["martial knowledge"] = "gear", ["elemental catalyst"] = "gear", ["pillager 's profit"] = "gear", ["roaring opportunist"] = "gear",
	["dark convergence"] = "gear", ["vicious death"] = "gear", ["rush of agony"] = "gear",
	plaguebreak = "gear", ["rallying cry"] = "gear", ["wretched vitality"] = "gear",
	["mechanical acuity"] = "gear", oakfather = "gear", ["tarnished nightmare"] = "gear",
	["stat stick"] = "gear", ["proc set"] = "gear", ["proc sets"] = "gear",
	["spc/pp"] = "gear", ["ro/jo"] = "gear", ["ro/jorvuld"] = "gear",
	["deadly strike"] = "gear", ["sul-xan"] = "gear", ["sul xan"] = "gear", ansuul = "gear", ["velothi amulet"] = "gear",
	["harpooner's wading kilt"] = "gear", ["mora's whispers"] = "gear", ["sea-serpent's coil"] = "gear", ["sea serpent's coil"] = "gear",
	["harpooner 's wading kilt"] = "gear", ["mora 's whispers"] = "gear", ["sea serpent 's coil"] = "gear",
	["markyn ring"] = "gear", ["death dealer's fete"] = "gear", ["death dealer 's fete"] = "gear",
	["gaze of sithis"] = "gear", ["velothi ur-mage's amulet"] = "gear", ["velothi ur mage 's amulet"] = "gear", ["velothi your mage 's amulet"] = "gear",
	["ring of the pale order"] = "gear", ["oakensoul ring"] = "gear", zaan = "gear", slimecraw = "gear", selene = "gear", balorgh = "gear",
	oakensorc = "gear", build = "gear", builds = "gear", setup = "gear", setups = "gear", meta = "gear", metas = "gear",
	divines = "gear", infused = "gear", nirnhoned = "gear", charged = "gear", sharpened = "gear",
	precise = "gear", bloodthirsty = "gear", swift = "gear", sturdy = "gear", reinforced = "gear",
	impenetrable = "gear", training = "gear", decisive = "gear", defending = "gear", powered = "gear",
	triune = "gear", protective = "gear", harmony = "gear", arcane = "gear", robust = "gear", healthy = "gear",

	-- Skills / Ultimates / Buffs
	skill = "skill", skills = "skill", ult = "skill", ults = "skill", ulti = "skill", ultis = "skill", ultimate = "skill",
	buff = "skill", buffs = "skill", debuff = "skill", debuffs = "skill",
	dot = "skill", dots = "skill", hot = "skill", hots = "skill",
	shield = "skill", shields = "skill", uptime = "skill", uptimes = "skill",
	["major breach"] = "skill", ["minor breach"] = "skill", ["major courage"] = "skill",
	["major brutality"] = "skill", ["major sorcery"] = "skill", ["major resolve"] = "skill",
	["minor toughness"] = "skill", ["major slayer"] = "skill", ["major vulnerability"] = "skill",
	["barbed trap"] = "skill", ["unstable wall"] = "skill", ["noxious breath"] = "skill",
	["bound armaments"] = "skill", ["crystal frags"] = "skill", ["merciless resolve"] = "skill",
	["razor caltrops"] = "skill", ["endless hail"] = "skill", ["subterranean assault"] = "skill",
	["wall of elements"] = "skill", fatecarver = "skill", flail = "skill",
	["banner bearer"] = "skill", ["soul burst"] = "skill", ["combat prayer"] = "skill",
	["reviving barrier"] = "skill", ["glacial colossus"] = "skill", ["blood altar"] = "skill",
	["energy orb"] = "skill", ["engulfing flames"] = "skill", crusher = "skill",
	["luminous shards"] = "skill", ["bone shield"] = "skill", barrier = "skill", synergy = "skill", synergies = "skill",
	["major force"] = "skill", ["minor force"] = "skill", ["major brittle"] = "skill", ["minor brittle"] = "skill",
	["major evasion"] = "skill", ["minor evasion"] = "skill", ["major heroism"] = "skill", ["minor heroism"] = "skill",
	["major expedition"] = "skill", ["off balance"] = "skill",
	["boundless vitality"] = "skill", fortified = "skill", rejuvenation = "skill", celerity = "skill",
	["wrathful strikes"] = "skill", ["deadly aim"] = "skill", thaumaturge = "skill", ["biting aura"] = "skill",
	["fighting finesse"] = "skill", backstabber = "skill", ["master at arms"] = "skill", ["expert evasion"] = "skill",
	synergy = "skill", warhorn = "skill", ["war horn"] = "skill", horn = "skill", horns = "skill", barrier = "skill",
	negate = "skill", nova = "skill", colossus = "skill", colo = "skill",
	["wall of elements"] = "skill", crux = "skill", ["burst combo"] = "skill", combo = "skill",
	script = "skill", scripts = "skill", grimoire = "skill", grimoires = "skill",
	["focus script"] = "skill", ["signature script"] = "skill", ["affix script"] = "skill",
	bar = "skill", ["front bar"] = "skill", ["back bar"] = "skill",

	-- Consumables
	pot = "consumable", pots = "consumable", potion = "consumable", potions = "consumable",
	["immov pot"] = "consumable", ["immov pots"] = "consumable",
	["xp scroll"] = "consumable", ["xp scrolls"] = "consumable", ["experience scroll"] = "consumable",
	ambrosia = "consumable", ["psijic ambrosia"] = "consumable", ["mythic aetherial ambrosia"] = "consumable",
	food = "consumable", drink = "consumable", elixir = "consumable", poison = "consumable",

	-- Siege / Camps
	siege = "siege", ram = "siege", rams = "siege", ballista = "siege", ballistas = "siege",
	trebuchet = "siege", treb = "siege", trebs = "siege", catapult = "siege", cata = "siege",
	oil = "siege", oils = "siege", meatbag = "siege", meatbags = "siege",
	camp = "siege", ["forward camp"] = "siege", fc = "siege", tent = "siege",

	-- Quests
	quest = "quest", quests = "quest", daily = "quest", dailies = "quest",
	writ = "quest", writs = "quest", ["master writ"] = "quest",
	endeavor = "quest", endeavors = "quest",

	-- Roles / Classes
	tank = "role", tanks = "role", healer = "role", healers = "role", dps = "role", dd = "role", dds = "role", support = "role", role = "role", roles = "role",

	-- Enemies / Targets
	boss = "enemy", ["final boss"] = "enemy", ["last boss"] = "enemy", ["main boss"] = "enemy", ["side boss"] = "enemy", ["side bosses"] = "enemy",
	wb = "enemy", ["world boss"] = "enemy",
	add = "enemy", adds = "enemy", mob = "enemy", mobs = "enemy", trash = "enemy",
	enemy = "enemy", enemies = "enemy", guard = "enemy", guards = "enemy",
	archer = "enemy", archers = "enemy", caster = "enemy", casters = "enemy",
	dragon = "enemy", zerg = "enemy", bomber = "enemy", ganker = "enemy",

	-- Groups / Queues
	group = "group", grp = "group", party = "group", roster = "group",
	queue = "queue", bg = "queue", battleground = "queue", ["dungeon finder"] = "queue", ["group finder"] = "queue",

	-- Combat states / Resources
	taunt = "combat_state", aggro = "combat_state", block = "combat_state",
	curse = "combat_state", stacks = "combat_state",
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

	-- 1.9.2: "if you pass the gate we lose", "we lost because nobody healed": losing a fight (負ける), not losing a thing
	if base == "lose" and not objNP then
		return { ja = "負ける", class = "1" }
	end
	-- 1.9.2: "pass the scroll to me", "pass crown": handing over (渡す); a gate or a bridge is still passed through (通る)
	if base == "pass" and objNP and ({ scroll = true, scrolls = true, emp = true, crown = true, lead = true, leader = true, it = true,
		pots = true, potions = true, food = true, gold = true, item = true, items = true, ball = true, flag = true, ["the scroll"] = true,
		["elder scroll"] = true, salt = true, mats = true, materials = true })[objW or ""] then
		return { ja = "渡す", class = "5", particle = "を" }
	end
	-- 1.9.2: "burn the healer first": bringing a target down fast (一気に削る), not setting it on fire
	if base == "burn" and objNP and (objNP.animate or objTag == "class" or objTag == "role" or (objNP.pron and objNP.pron ~= "it")
		or ({ healer = true, healers = true, tank = true, tanks = true, boss = true, add = true, adds = true, target = true, nb = true,
			sorc = true, dk = true, templar = true, necro = true, warden = true, arcanist = true, him = true, her = true, them = true,
			bomber = true, bombers = true, crown = true, ["the healer"] = true })[objW or ""]) then
		return { ja = "一気に削る", class = "5", particle = "を" }
	end
	-- 1.9.2: "we want to keep the scroll", "keep the bridge": holding on to it (守る), not saving it for later
	if base == "keep" and objNP and T.cyrodiilPriority and ({ scroll = true, scrolls = true, emp = true, flag = true, flags = true,
		bridge = true, keep = true, keeps = true, res = true, resource = true, resources = true, outpost = true, town = true,
		district = true, districts = true, gate = true, door = true, ic = true, mile = true })[objW or ""] then
		return { ja = "守る", class = "5", particle = "を" }
	end
	-- 1.9.2: "you should have told me", "tell him": the person told takes に (私に教える)
	if base == "tell" and objNP and objNP.pron and ({ me = true, us = true, him = true, her = true, them = true, you = true })[objNP.pron] then
		return { ja = "教える", class = "1", particle = "に" }
	end
	-- 1.9.2: "i used to play nb", "play healer", "play pvp": a class, a role or a mode of the game is played (プレイする)
	if base == "play" and objNP and (objTag == "class" or objTag == "role" or ({ pvp = true, pve = true, cyro = true, cyrodiil = true,
		eso = true, game = true, bgs = true, bg = true, ranked = true, tank = true, healer = true, dps = true, nb = true, sorc = true,
		dk = true, templar = true, warden = true, necro = true, arcanist = true, stamplar = true, magplar = true, stamden = true,
		magden = true, magsorc = true, stamsorc = true, magblade = true, stamblade = true })[objW or ""]) then
		return { ja = "プレイする", class = "s", particle = "を" }
	end
	-- 1.9.2: "my weapon damage stacks with major brutality": a buff or a number stacks (重複する), people stack up (固まる)
	if base == "stack" and not objNP and subjNP and not subjNP.pron and not subjNP.animate
		and (subjTag == "skill" or subjTag == "gear" or subjTag == "resource"
			or ({ damage = true, ["weapon damage"] = true, ["spell damage"] = true, crit = true, ["crit damage"] = true, penetration = true,
				pen = true, it = true, this = true, that = true, ["major brutality"] = true, ["minor brutality"] = true, dot = true, dots = true,
				effect = true, effects = true, bonus = true, bonuses = true, ["set bonus"] = true, proc = true, procs = true })[subjW or ""]) then
		return { ja = "重複する", class = "s" }
	end
	-- 1.9.2: "the wall drops": a wall or a door falls (落ちる); "the keep dropped to 50 percent": a bar goes down (下がる)
	if base == "drop" and not objNP and subjNP and ({ wall = true, walls = true, door = true, gate = true, fd = true, bd = true,
		outer = true, inner = true, ["outer wall"] = true, ["inner wall"] = true, ["back door"] = true, ["front door"] = true })[subjW or ""] then
		return { ja = "落ちる", class = "1" }
	end
	if base == "drop" and not objNP and subjNP and ({ keep = true, shield = true, ram = true, health = true, hp = true })[subjW or ""] then
		return { ja = "下がる", class = "5" }
	end
	-- 1.9.2: "the ball group rolled our raid", "they rolled us": 蹂躙する (not 転がす)
	if base == "roll" and objNP and (objTag == "group" or objW == "raid" or objW == "raids" or objW == "zerg" or objW == "pug" or objW == "pugs"
		or objW == "team" or objW == "everyone" or objW == "ball group" or objW == "bg"
		or (objNP.pron and ({ us = true, them = true, him = true, her = true, me = true, you = true, everyone = true })[objNP.pron])) then
		return { ja = "蹂躙する", class = "s", particle = "を" }
	end
	-- 1.9.2: "that nb been camping the bridge all night": a place camped is 張り付く (not キャンプする)
	if base == "camp" and objNP and objTag ~= "siege" and objTag ~= "enemy"
		and (objNP.place or ({ bridge = true, bridges = true, door = true, gate = true, res = true, resource = true, keep = true,
			spawn = true, wayshrine = true, flag = true, flags = true, outpost = true, road = true, milegate = true, transit = true })[objW or ""]
			or (objNP.ja and (objNP.ja:sub(-3) == "砦" or objNP.ja:sub(-6) == "基地" or objNP.ja:sub(-3) == "橋" or objNP.ja:sub(-3) == "門"))) then
		return { ja = "張り付く", class = "5", particle = "に" }
	end
	-- 1.9.2: "who is leading the raid": 率いる (not リードする)
	if base == "lead" and objNP and (objTag == "group" or objW == "raid" or objW == "raids" or objW == "zerg" or objW == "team"
		or objW == "guild" or objW == "pug" or objW == "army" or objW == "push" or objW == "charge") then
		return { ja = "率いる", class = "1", particle = "を" }
	end
	-- "run <set/gear/skill/consumable>": 使う; "run <role>": 編成する (not 周回する)
	if base == "run" and (objTag == "gear" or objTag == "skill" or objTag == "consumable") then
		return { ja = "使う", class = "5", particle = "を" }
	end
	if base == "run" and objTag == "role" then
		return { ja = "編成する", class = "s", particle = "を" }
	end
	-- "drop <siege/camp>": 設置する; "drop <ult/skill>": 撃つ; "drop <quest>": 破棄する; "drop <group>": 抜ける; "drop <taunt/block>": 切らす
	-- intransitive "<price/fps> drops": 下がる; "<gear/lead/set/item> drops": ドロップする
	if base == "drop" then
		if not objNP and subjNP then
			if subjW == "price" or subjW == "prices" or subjW == "fps" or subjW == "dps" or subjW == "cost" or subjW == "value"
				or subjW == "stage" or subjW == "vampire stage" or subjW == "level" or subjW == "rate" or subjW == "ping" or subjW == "rank" or subjW == "hp" or subjW == "health" then
				return { ja = "下がる", class = "5" }
			end
			if subjW == "anchor" or subjW == "anchors" or subjW == "dark anchor" or subjW == "meteor" then
				return { ja = "降ってくる", class = "k" }
			end
			if subjW == "patch" or subjW == "update" or subjW == "dlc" or subjW == "chapter" then
				return { ja = "配信される", class = "1" }
			end
			if subjW == "shield" or subjW == "shields" or subjW == "buff" or subjW == "buffs" then
				return { ja = "切れる", class = "1" }
			end
			if not subjNP.animate then
				return { ja = "ドロップする", class = "s" }
			end
		end
		if objTag == "siege" then return { ja = "設置する", class = "s", particle = "を" } end
		if objTag == "skill" then return { ja = "撃つ", class = "5", particle = "を" } end
		if objTag == "quest" then return { ja = "破棄する", class = "s", particle = "を" } end
		if objTag == "group" then return { ja = "抜ける", class = "1", particle = "を" } end
		if objTag == "combat_state" then return { ja = "切らす", class = "5", particle = "を" } end
	end
	-- "focus <healer/tank/boss/adds/target>": 集中攻撃する
	if base == "focus" and objNP and (objTag == "role" or objTag == "enemy" or objNP.animate or objW == "target" or objW == "priority target" or objW == "targets") then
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
	-- "work" with time subject ("does 7 pm work for everyone?"): 都合がいい
	if base == "work" and not objNP and subjNP and subjNP.time then
		return { ja = "都合がいい", class = "i" }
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
	-- "<power/internet/lights> go out": 停電する / 切れる
	if base == "go out" and not objNP and subjNP then
		if subjW == "power" or subjW == "electricity" then return { ja = "停電する", class = "s" } end
		if subjW == "internet" or subjW == "wifi" or subjW == "lights" or subjW == "light" then return { ja = "切れる", class = "1" } end
	end
	-- "flex <tank/healer/dps>": 担当する; "<subj> can flex": 別ロールを担当する (keep standalone "flex" as 自慢する)
	if base == "flex" then
		if objNP and objTag == "role" then
			return { ja = "担当する", class = "s", particle = "を" }
		elseif not objNP and subjNP then
			return { ja = "別ロールを担当する", class = "s" }
		end
	end
	-- "<spot/slot> open up": 空く
	if base == "open up" and not objNP and subjNP and (subjW == "spot" or subjW == "slot" or subjW == "spots" or subjW == "slots" or subjW == "space") then
		return { ja = "空く", class = "5" }
	end
	-- "<guild trader> flip": 入れ替わる (not 奪う)
	if base == "flip" and not objNP and subjNP and (subjW == "trader" or subjW == "traders" or subjW == "guild trader" or subjW == "guild traders"
		or (subjNP.ja and subjNP.ja:find("トレーダー", 1, true))
		or (subjNP.head and subjNP.head.ja and subjNP.head.ja:find("トレーダー", 1, true))) then
		return { ja = "入れ替わる", class = "5" }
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
	-- "hold <boss/adds/aggro>": 引きつける; "hold <ult/skill>": 温存する; "hold <keep/flag/point>": 維持する
	if base == "hold" then
		if objTag == "enemy" or objW == "aggro" then return { ja = "引きつける", class = "1", particle = "を" } end
		if objTag == "skill" then return { ja = "温存する", class = "s", particle = "を" } end
		if objW == "keep" or objW == "inner keep" or objW == "outer keep" or objW == "flag" or objW == "point" or objW == "choke" or objW == "bridge" or objW == "gate" then
			return { ja = "死守する", class = "s", particle = "を" }
		end
	end
	-- "save <ult/skill/pot/stamina>": 温存する; "save <group/person>": 救う (not 保存する)
	if base == "save" then
		if objTag == "skill" or objTag == "consumable" or objTag == "resource" then
			return { ja = "温存する", class = "s", particle = "を" }
		end
		if (objW and ({ gold = true, money = true, time = true, crowns = true, ap = true, mats = true, ["tel var"] = true })[objW])
			or (objNP and objNP.ja and (objNP.ja:find("ゴールド", 1, true) or objNP.ja:find("お金", 1, true) or objNP.ja:find("時間", 1, true))) then
			return { ja = "節約する", class = "s", particle = "を" }
		end
		if objW and ({ ["endeavor seals"] = true, ["seals of endeavor"] = true, ["crown gems"] = true, tickets = true, ["event tickets"] = true })[objW] then
			return { ja = "貯める", class = "1", particle = "を" }
		end
		if objNP and (objTag == "group" or objNP.animate or (objNP.pron and ({ me = true, us = true, you = true, him = true, her = true, them = true })[objNP.pron])) then
			return { ja = "救う", class = "5", particle = "を" }
		end
	end
	-- "go for": animate subject ("we are going for trifecta") -> 狙う; inanimate ("motif goes for 200k") -> 取引される; infinitive ("where to go for...") -> 行く
	if base == "go for" then
		if subjNP and (subjNP.animate or (subjNP.pron and ({ i = true, you = true, we = true, he = true, she = true, they = true })[subjNP.pron])) then
			return { ja = "狙う", class = "5", particle = "を" }
		end
		if not subjNP and objW and ({ title = true, ["trifecta title"] = true, trifecta = true, achievement = true, ["challenger achievement"] = true, skin = true, clear = true, hm = true, ["hard mode"] = true, ["no death"] = true, ["speed run"] = true })[objW] then
			return { ja = "狙う", class = "5", particle = "を" }
		end
		if subjNP and not subjNP.animate then
			return { ja = "取引される", class = "1", particle = "で" }
		end
		return { ja = "行く", class = "5", particle = "に" }
	end
	-- "slam" (boss mechanic / intransitive): 叩きつける (not バタンと閉める)
	if base == "slam" and (subjTag == "enemy" or not objNP) then
		return { ja = "叩きつける", class = "1" }
	end
	-- "make a great <role/companion>" ("Isobel makes a great tank companion"): なる/に (not 作る)
	if base == "make" and objNP and (objTag == "role" or objW == "companion" or objW == "tank companion" or objW == "healer companion" or objW == "dps companion") then
		return { ja = "なる", class = "5", particle = "に" }
	end
	-- "feed <enemy/them>" in PvP ("do not feed them"): キルを稼がせる/に
	if base == "feed" and objNP and (objTag == "enemy" or (objNP.pron and (objNP.pron == "them" or objNP.pron == "him"))) then
		return { ja = "キルを稼がせる", class = "1", particle = "に" }
	end
	-- intransitive "change" ("what changed in this patch?"): 変わる (not 変える)
	if base == "change" and not objNP then
		return { ja = "変わる", class = "5" }
	end
	-- "missing <role>" ("we are missing one healer"): 不足している/が; "miss <you/guys/them>": 恋しく思う
	if base == "miss" and objTag == "role" then
		return { ja = "不足している", class = "1", particle = "が" }
	end
	if base == "miss" and objNP and objNP.pron and ({ you = true, guys = true, him = true, her = true, them = true, everyone = true })[objNP.pron] then
		return { ja = "恋しく思う", class = "5", particle = "を" }
	end
	-- "hit <cp/level/rank>" ("I finally hit CP 1000"): 到達する/に; "hit <load screen/bug>": 遭遇する/に
	if base == "hit" and objW and (objW == "cp" or objW:match("^cp ") or objW == "level" or objW == "rank") then
		return { ja = "到達する", class = "s", particle = "に" }
	end
	if base == "hit" and objW and (objW == "screen" or objW == "load screen" or objW == "loading screen" or objW == "infinite load screen" or objW == "bug" or objW == "error") then
		return { ja = "遭遇する", class = "s", particle = "に" }
	end
	-- "they/he/she/<enemy> got me/us/him/her" in combat ("they finally got me at ray"): 倒す (not 手に入れる)
	if base == "get" and objNP and objNP.pron and ({ me = true, us = true, him = true, her = true })[objNP.pron]
		and subjNP and (subjTag == "enemy" or (subjNP.pron and ({ they = true, he = true, she = true })[subjNP.pron])) then
		return { ja = "倒す", class = "5", particle = "を" }
	end
	-- Slang "slaps" intransitive ("this build slaps"): めちゃくちゃ強い
	if base == "slap" and not objNP and subjNP and (subjTag == "gear" or subjTag == "skill" or subjW == "build" or subjW == "set" or subjW == "class") then
		return { ja = "めちゃくちゃ強い", class = "i" }
	end
	-- Slang "got cooked" (passive with animate/pron subject): ボコボコにする (-> ボコボコにされました)
	if base == "cook" and not objNP and subjNP and (subjNP.animate or subjNP.pron) then
		return { ja = "ボコボコにする", class = "s" }
	end
	-- Slang "got clapped" (passive with animate/pron/enemy subject): 叩きのめす (-> 叩きのめされました)
	if base == "clap" and not objNP and subjNP and (subjNP.animate or subjNP.pron or subjTag == "enemy") then
		return { ja = "叩きのめす", class = "5" }
	end
	-- Intransitive "<wall/door/gate> breached": 突破される (not 突破する)
	if base == "breach" and not objNP and subjW and (subjW == "wall" or subjW == "outer wall" or subjW == "inner wall" or subjW == "door" or subjW == "gate" or subjW == "fd" or subjW == "bd") then
		return { ja = "突破される", class = "1" }
	end
	-- Slang intransitive "he is throwing" (on purpose): トロールする (not 投げる)
	if base == "throw" and not objNP and subjNP and (subjNP.animate or (subjNP.pron and ({ i = true, you = true, we = true, he = true, she = true, they = true })[subjNP.pron])) then
		return { ja = "トロールする", class = "s" }
	end
	-- "hit <synergy/orb/altar>": 使う (not 叩く)
	if base == "hit" and objW and (objW == "synergy" or objW == "synergies" or objW == "energy orb" or objW == "blood altar" or objW == "orb" or objW == "orbs") then
		return { ja = "使う", class = "5", particle = "を" }
	end
	-- "soak <meteor/orb/damage/aoe>": 受け止める (not 浸す)
	if base == "soak" and objNP and (objW == "meteor" or objW == "orb" or objW == "orbs" or objW == "damage" or objW == "aoe" or objW == "hit" or objW == "blast") then
		return { ja = "受け止める", class = "1", particle = "を" }
	end
	-- "take <left side/right side/north side/south side>": 担当する (not 取る)
	if base == "take" and objW and (objW == "left side" or objW == "right side" or objW == "north side" or objW == "south side" or objW == "side") then
		return { ja = "担当する", class = "s", particle = "を" }
	end
	-- "promote <person>": 昇格させる (not 促進する)
	if base == "promote" and objNP and (objNP.animate or objNP.name or (objNP.pron and ({ me = true, us = true, you = true, him = true, her = true, them = true })[objNP.pron])) then
		return { ja = "昇格させる", class = "1", particle = "を" }
	end
	-- "bring <friend/family/person>" (excluding ESO role "bring my healer"): 連れてくる
	if base == "bring" and objNP and objTag ~= "role" and (objW == "friend" or objW == "friends" or objW == "guildmate" or objW == "guildmates" or objW == "buddy" or objW == "partner" or objW == "brother" or objW == "sister") then
		return { ja = "連れてくる", class = "k", particle = "を" }
	end
	-- "throw <error/errors/lua error>": 出す (not 投げる)
	if base == "throw" and objW and (objW == "error" or objW == "errors" or objW == "lua error" or objW == "lua errors" or objW == "ui error" or objW == "ui errors") then
		return { ja = "出す", class = "5", particle = "を" }
	end
	-- "stack <shields/buffs/dots>": 重ねる (not 固まる)
	if base == "stack" and objTag == "skill" then
		return { ja = "重ねる", class = "1", particle = "を" }
	end
	-- transitive "double <NP>" ("Whitestrake's Mayhem doubles AP"): 2倍にする (intransitive stays 2倍になる)
	if base == "double" and objNP then
		return { ja = "2倍にする", class = "s", particle = "を" }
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
	-- "hit <limit/cap>": 達する; "hit <dps>": 出す
	if base == "hit" and ((objW and (objW == "limit" or objW == "furnishing limit" or objW == "item limit" or objW == "slot limit" or objW == "cap"))
		or (objNP and objNP.ja and objNP.ja:find("上限", 1, true))
		or (subjW and (subjW == "stack" or subjW == "stacks"))) then
		return { ja = "達する", class = "s", particle = "に" }
	end
	if base == "hit" and objNP and (objW == "dps" or (objNP.ja and (objNP.ja:find("DPS", 1, true) or objNP.ja:match("^%d+%.?%d*[kK]$")))
		or (objNP.orig and objNP.orig:match("^%d+%.?%d*[kK]$"))) then
		return { ja = "出す", class = "5", particle = "を" }
	end
	if base == "pull" and objNP and (objW == "dps" or (objNP.ja and (objNP.ja:find("DPS", 1, true) or objNP.ja:match("^%d+%.?%d*[kK]$")))
		or (objNP.orig and objNP.orig:match("^%d+%.?%d*[kK]$"))) then
		return { ja = "出す", class = "5", particle = "を" }
	end
	if base == "hit" and objNP and ((objNP.ja and (objNP.ja:find("%%", 1, true) or objNP.ja:find("CP", 1, true)))
		or (objNP.v and tostring(objNP.v):find("%%", 1, true))
		or objW == "hp" or objW == "health" or objW == "execute" or objW == "cp") then
		return { ja = "到達する", class = "s", particle = "に" }
	end
	-- "restore <health/stamina/magicka/hp>": 回復する (not 修復する)
	if base == "restore" and objNP and (objTag == "resource" or objW == "health" or objW == "hp" or objW == "stamina" or objW == "magicka" or objW == "mana") then
		return { ja = "回復する", class = "s", particle = "を" }
	end
	-- "make <gold/money>": 稼ぐ; "make <progress>": 進める/遂げる (not 作る)
	if base == "make" and objNP and (objW == "gold" or objW == "money" or objW == "ap") then
		return { ja = "稼ぐ", class = "5", particle = "を" }
	end
	if base == "make" and objNP and (objW == "progress" or (objNP.ja and objNP.ja:find("進歩", 1, true))) then
		return { ja = "遂げる", class = "1", particle = "を" }
	end
	-- "burn <adds>": 一気に倒す (leave "burn the boss" as existing idiom)
	if base == "burn" and objW and (objW == "adds" or objW == "add" or objW == "mobs" or objW == "mob") then
		return { ja = "一気に倒す", class = "5", particle = "を" }
	end
	-- "do <damage>": 与える; "do <dps>": 出す (not する)
	if base == "do" and objNP and (objW == "damage" or (objNP.ja and objNP.ja:find("ダメージ", 1, true))) then
		return { ja = "与える", class = "1", particle = "を" }
	end
	if base == "do" and objNP and (objW == "dps" or (objNP.ja and objNP.ja:find("DPS", 1, true))) then
		return { ja = "出す", class = "5", particle = "を" }
	end
	-- "pass <crown/lead/gear/item>": 渡す (not 通る)
	if base == "pass" and objNP and (objW == "crown" or objW == "lead" or objW == "leader" or objTag == "gear" or objTag == "item") then
		return { ja = "渡す", class = "5", particle = "を" }
	end
	-- "keep <taunt/aggro/block>": 維持する (not 取っておく); "keep <buff/taunt> up": 維持する; "keep <trader>": 維持する
	if (base == "keep" or base == "keep up") and (objTag == "combat_state" or objTag == "skill" or objW == "trader" or objW == "guild trader") then
		return { ja = "維持する", class = "s", particle = "を" }
	end
	-- "pick up <quest/daily>": 受ける (not 拾う)
	if base == "pick up" and objTag == "quest" then
		return { ja = "受ける", class = "1", particle = "を" }
	end
	-- "break down <mechanics/fight/rotation>": 分かりやすく説明する (not 分解する)
	if base == "break down" and objW and (objW == "mechanics" or objW == "mechanic" or objW == "mech" or objW == "mechs" or objW == "fight" or objW == "rotation") then
		return { ja = "分かりやすく説明する", class = "s", particle = "を" }
	end
	-- "put on <gear/set>" / "wear <gear/set>": 装備する (not 着る)
	if (base == "put on" or base == "wear") and objTag == "gear" then
		return { ja = "装備する", class = "s", particle = "を" }
	end
	-- "stack <adds/enemies>": 集める (not 固まる)
	if base == "stack" and objTag == "enemy" then
		return { ja = "集める", class = "1", particle = "を" }
	end
	-- "spawn <adds/enemies>": 湧かせる (transitive for enemy objects; leave intransitive "adds spawn" as 湧く)
	if base == "spawn" and objNP and objTag == "enemy" then
		return { ja = "湧かせる", class = "1", particle = "を" }
	end
	-- "take <damage>": 受ける (not 取る)
	if base == "take" and objNP and (objW == "damage" or (objNP.ja and objNP.ja:find("ダメージ", 1, true))) then
		return { ja = "受ける", class = "1", particle = "を" }
	end
	-- intransitive "shake" ("my hands are shaking"): 震える (not 振る)
	if base == "shake" and not objNP then
		return { ja = "震える", class = "1" }
	end
	-- intransitive "flip" ("flag is flipping"): 切り替わる; "flip <motif/item/gear>": 転売する (not 奪う)
	if base == "flip" and not objNP then
		-- 1.9.2: "chal flipped" / "keep got flipped": a keep is taken (奪われる), it does not switch
		local sj = subjNP and (subjNP.ja or (subjNP.head and subjNP.head.ja)) or ""
		local keepLike = subjW == "keep" or subjW == "keeps" or subjW == "it" or subjW == "res" or subjW == "resource"
			or sj:sub(-3) == "砦" or sj:sub(-6) == "基地" or sj:sub(-9) == "前哨地" or sj:sub(-3) == "街"
		if not keepLike then
			return { ja = "切り替わる", class = "5" }
		end
		return { ja = "奪われる", class = "1", ergative = true }
	end
	if base == "flip" and objNP and (objW == "motif" or objW == "motifs" or objW == "item" or objW == "items" or objTag == "gear" or objTag == "item" or (objNP.ja and objNP.ja:find("スタイル", 1, true))) then
		return { ja = "転売する", class = "s", particle = "を" }
	end
	-- intransitive "turn" ("boss turning towards the group"): 向く (not 回す)
	if base == "turn" and not objNP then
		return { ja = "向く", class = "5" }
	end
	-- intransitive "break" ("my addons broke"): 壊れる (not 壊す)
	if base == "break" and not objNP then
		return { ja = "壊れる", class = "1" }
	end
	-- "walk <dog/pet>": 散歩させる (not 歩く)
	if base == "walk" and objW and (objW == "dog" or objW == "dogs" or objW == "pet" or objW == "pets") then
		return { ja = "散歩させる", class = "1", particle = "を" }
	end
	-- "build <crux/stacks/ult>": 溜める (not 建てる)
	if base == "build" and objW and (objW == "crux" or objW == "stack" or objW == "stacks" or objW == "ult" or objW == "ulti" or objW == "ultimate") then
		return { ja = "溜める", class = "1", particle = "を" }
	end
	-- "weave <light attacks>": 挟む (not 織る)
	if base == "weave" and objW and (objW == "light attacks" or objW == "light attack" or objW == "la") then
		return { ja = "挟む", class = "5", particle = "を" }
	end
	-- "rush <person>": 急がせる (not 急ぐ)
	if base == "rush" and objNP and (objNP.animate or (objNP.pron and ({ me = true, you = true, him = true, her = true, us = true, them = true })[objNP.pron])) then
		return { ja = "急がせる", class = "1", particle = "を" }
	end
	-- "carry <knot/orb/relic/scroll/crystal>": 運ぶ (not キャリーする)
	if base == "carry" and objW and (objW == "arcane knot" or objW == "knot" or objW == "orb" or objW == "relic" or objW == "scroll" or objW == "crystal") then
		return { ja = "運ぶ", class = "5", particle = "を" }
	end
	-- "save <run/raid/pull/group/day/academy/keep/city/scroll/person>": 救う (not 保存する)
	if base == "save" and objW and (objW == "run" or objW == "raid" or objW == "pull" or objW == "group" or objW == "day" or objW == "trial" or objW == "dungeon" or objW == "fight" or objW == "party"
		or objW == "academy" or objW == "keep" or objW == "keeps" or objW == "city" or objW == "town" or objW == "village" or objW == "outpost" or objW == "scroll" or objW == "world"
		or objW == "everyone" or objW == "us" or objW == "me" or objW == "him" or objW == "her" or objW == "them") then
		return { ja = "救う", class = "5", particle = "を" }
	end
	-- intransitive "change" with dps subject ("his dps changed a lot"): 変わる
	if base == "change" and not objNP and subjW == "dps" then
		return { ja = "変わる", class = "5" }
	end
	-- intransitive "jump" with dps/price/ping subject ("my dps jumped", "my ping jumped"): 跳ね上がる
	if base == "jump" and not objNP and (subjW == "dps" or subjW == "price" or subjW == "prices" or subjW == "ping" or subjW == "latency") then
		return { ja = "跳ね上がる", class = "5" }
	end
	-- 1.9.2: in Cyrodiil, "they ran again" with nobody/nothing run is running away (逃げる)
	if base == "run" and not objNP and T.cyrodiilPriority and subjNP
		and (subjNP.pron and ({ they = true, he = true, she = true, we = true, you = true, i = true })[subjNP.pron]
			or subjW == "zerg" or subjW == "group" or subjW == "ad" or subjW == "dc" or subjW == "ep" or subjW == "nb" or subjNP.animate) then
		return { ja = "逃げる", class = "1" }
	end
	-- intransitive "run" with system/game subject ("my game runs smoother"): 動作する
	if base == "run" and not objNP and subjW and (subjW == "game" or subjW == "client" or subjW == "eso" or subjW == "pc" or subjW == "server" or subjW == "addon") then
		return { ja = "動作する", class = "s" }
	end
	-- "clear <debuffs/buffs/curse>": 解除する (not クリアする)
	if base == "clear" and objW and (objW == "debuff" or objW == "debuffs" or objW == "buff" or objW == "buffs" or objW == "curse" or objW == "effect" or objW == "effects" or objW == "poison") then
		return { ja = "解除する", class = "s", particle = "を" }
	end
	-- "deal <damage>": 与える (not 取引する)
	if base == "deal" and objNP and (objW == "damage" or objW == "direct damage" or (objNP.ja and objNP.ja:find("ダメージ", 1, true))) then
		return { ja = "与える", class = "1", particle = "を" }
	end
	-- "break <tether/chain/link>": 切る; "break <curse>": 解除する (not 壊す)
	if base == "break" and objW and (objW == "tether" or objW == "tethers" or objW == "chain" or objW == "chains" or objW == "link") then
		return { ja = "切る", class = "5", particle = "を" }
	end
	if base == "break" and objW and (objW == "curse" or objW == "curses" or objW == "hex") then
		return { ja = "解除する", class = "s", particle = "を" }
	end
	-- "drop <gamertag/psn/name/handle/discord/id>": 教える (not 落とす)
	if base == "drop" and objW and (objW == "gamertag" or objW == "gamertags" or objW == "psn" or objW == "name" or objW == "handle" or objW == "discord" or objW == "id") then
		return { ja = "教える", class = "1", particle = "を" }
	end
	-- "lock <gear/item/weapon/armor>": ロックする (not 鍵をかける)
	if base == "lock" and objNP and (objTag == "gear" or objTag == "item" or objW == "dagger" or objW == "daggers" or objW == "staff" or objW == "sword" or objW == "ring" or objW == "gear" or objW == "item" or objW == "items") then
		return { ja = "ロックする", class = "s", particle = "を" }
	end
	-- "call <horn/ult/colo/barrier/negate>": コールする (not 呼ぶ; preserves "call your synergies")
	if base == "call" and objW and (objW == "horn" or objW == "warhorn" or objW == "ult" or objW == "colo" or objW == "colossus" or objW == "barrier" or objW == "negate") then
		return { ja = "コールする", class = "s", particle = "を" }
	end
	-- intransitive "<attack/heavy attack/meteor/aoe> lands": 着弾する (not 着陸する)
	if base == "land" and not objNP and subjW and (subjW == "heavy attack" or subjW == "attack" or subjW == "hit" or subjW == "meteor" or subjW == "meteors" or subjW == "aoe" or subjW == "aoes" or subjW == "slam" or subjW == "cone") then
		return { ja = "着弾する", class = "s" }
	end
	-- "take <front kite/back kite/left bridge/right bridge/portal>": 担当する (not 取る)
	if base == "take" and objW and (objW == "front kite" or objW == "back kite" or objW == "left bridge" or objW == "right bridge" or objW == "portal" or objW == "portals") then
		return { ja = "担当する", class = "s", particle = "を" }
	end
	-- "feed <horse/mount>": 餌をやる (not 食べさせる)
	if base == "feed" and objW and (objW == "horse" or objW == "mount" or objW == "mounts" or objW == "pet" or objW == "pets" or objW == "dog" or objW == "cat") then
		return { ja = "餌をやる", class = "5", particle = "に" }
	end
	-- intransitive "<access/feature> unlocks": 解放される (not 解除する)
	if base == "unlock" and not objNP then
		return { ja = "解放される", class = "1" }
	end
	-- "leave <note/message/comment>": 残す (not 出る)
	if base == "leave" and objW and (objW == "note" or objW == "notes" or objW == "guild note" or objW == "message" or objW == "comment" or objW == "feedback" or objW == "review") then
		return { ja = "残す", class = "5", particle = "を" }
	end
	-- intransitive "<scroll/relic/flag> dropped": 落とされる (not 置く)
	if base == "drop" and not objNP and subjW and (subjW == "scroll" or subjW == "elder scroll" or subjW == "relic" or subjW == "flag") then
		return { ja = "落とされる", class = "1" }
	end
	-- "clap <enemy/faction/player>": ボコボコにする (active PvP slang, not 拍手する)
	if base == "clap" and objNP and (objTag == "enemy" or objNP.animate
		or (objW and ({ reds = true, blues = true, yellows = true, red = true, blue = true, yellow = true,
			ep = true, dc = true, ad = true, him = true, her = true, them = true, me = true, you = true,
			guy = true, guys = true, player = true, players = true, group = true, zerg = true, bomber = true, bombers = true, ganker = true, gankers = true })[objW])) then
		return { ja = "ボコボコにする", class = "s", particle = "を" }
	end
	-- "get <kills>": 獲得する (not もらう)
	if base == "get" and objW and (objW == "kills" or objW == "kills_n" or objW == "kill") then
		return { ja = "獲得する", class = "s", particle = "を" }
	end
	-- "get <fans>": できる (ファンができました, not もらう)
	if base == "get" and objW and (objW == "fan" or objW == "fans") then
		return { ja = "できる", class = "1", particle = "が" }
	end
	return nil
end
