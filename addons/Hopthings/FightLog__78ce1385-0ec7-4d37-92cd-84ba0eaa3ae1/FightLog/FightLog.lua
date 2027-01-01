-- FightLog, a first test version. It keeps your last ten boss fights, and any fight you die in, and
-- shows them as QR codes for the ESO Builder app: /fl show, or the buttons under Settings, Add-ons.
--
-- It listens to the game's combat messages only during a fight. Other add-ons can hand it a report
-- of each fight by putting themselves in FightLogSources; it needs none of them, nor they it:
--   FightLogSources = FightLogSources or {}
--   FightLogSources.Name = { version = "1.0", start = function() end, report = function(since) return { "a line" } end }
--
-- A fight is kept as short lines, "|" between the parts and ":" and ";" within them:
--   FL1 version, character, level, Champion Points, when, seconds   W place, veteran, group size, companion
--   B strong enemies (name, rank, whether it had a boss bar)
--   D your damage (total, hits, criticals)   H your healing (total, too much, hits, criticals)
--   C your companion's damage, healing       T what hit you (whose, total, hits)
--   A what shields took (from, on, total, hits)   K skills used (bar, times)
--   U effects on an enemy or you: whom, seconds seen, then each effect's seconds and whether it was yours
--   P the least you had of each, in per cent, and the seconds spent below a tenth
--   X a death: seconds in, then the last hits (whose, damage, seconds before)
--   S how many events, and how much, the game showed from each kind of source
--   E a part the game refused   R an add-on's report, r its lines

FightLog = {}
local F = FightLog
local NAME = "FightLog"

F.VERSION = "0.1.1"
F.KEEP = 10
F.LOOK_MS = 500
F.REST = 5 -- seconds out of combat that end a fight
F.LONGEST = 1800 -- a fight is closed after half an hour, whatever happens
F.EVERY = 10 -- the least length of an ordinary fight, when every fight is kept
F.LOW = 10 -- per cent
F.LAST_HITS = 5
F.LINE = 900 -- the game can't be trusted to save much longer strings
F.REPORT = 3000 -- the most of one add-on's report, in characters
F.REPORTS = 6000 -- and of all together
F.CYCLE_MS = 400
F.SHOW = 120 -- seconds the codes stay up

local FORMAT = "ESOF1"
local PIECE_CHARS = 630 -- with its heading, what a code of 81 modules a side holds
local SIDE, QUIET, EC_MEDIUM = 540, 4, 2

local HELP = "FightLog (test version) keeps your last ten boss fights and deaths. /fl show: codes of the latest fight (again to hide them). "
	.. "/fl all: of every fight. /fl hide. /fl list. /fl reports: put other add-ons' reports in, or leave them out. "
	.. "/fl every: keep every fight, or only the ones that matter."

local saved, fight

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

local function round(n)
	return math.floor(n + 0.5)
end

-- A name without the game's grammar marks, nor any sign the lines are cut at.
local function clean(name)
	if type(name) ~= "string" then
		return ""
	end
	name = string.gsub(string.gsub(name, "%^.*$", ""), "[|;:%c]+", " ")
	return (string.gsub(string.gsub(name, "%s+", " "), "^ ?(.-) ?$", "%1"))
end

-- At most `most` bytes of a text, never ending inside a letter.
local function clip(text, most)
	if #text <= most then
		return text
	end
	while most > 0 and (string.byte(text, most + 1) or 0) >= 128 and (string.byte(text, most + 1) or 0) < 192 do
		most = most - 1
	end
	return string.sub(text, 1, most)
end

local function lasting(seconds)
	if seconds < 60 then
		return seconds .. " s"
	end
	return string.format("%d min %d s", math.floor(seconds / 60), seconds % 60)
end

local function stamp()
	return GetTimeStamp and GetTimeStamp() or 0
end

-- ---- what the game's numbers mean; any of them may be missing ----

local DAMAGE, HEAL, SOURCE = {}, {}, {}
local ORDER = { "player", "pet", "companion", "group", "other", "none" }
local function learn()
	local function mark(list, value, key)
		if key ~= nil then
			list[key] = value
		end
	end
	-- 1 for an ordinary hit, 2 for a critical one
	mark(DAMAGE, 1, ACTION_RESULT_DAMAGE)
	mark(DAMAGE, 1, ACTION_RESULT_DOT_TICK)
	mark(DAMAGE, 1, ACTION_RESULT_BLOCKED_DAMAGE)
	mark(DAMAGE, 1, ACTION_RESULT_PRECISE_DAMAGE)
	mark(DAMAGE, 1, ACTION_RESULT_WRECKING_DAMAGE)
	mark(DAMAGE, 2, ACTION_RESULT_CRITICAL_DAMAGE)
	mark(DAMAGE, 2, ACTION_RESULT_DOT_TICK_CRITICAL)
	mark(HEAL, 1, ACTION_RESULT_HEAL)
	mark(HEAL, 1, ACTION_RESULT_HOT_TICK)
	mark(HEAL, 2, ACTION_RESULT_CRITICAL_HEAL)
	mark(HEAL, 2, ACTION_RESULT_HOT_TICK_CRITICAL)
	mark(SOURCE, "player", COMBAT_UNIT_TYPE_PLAYER)
	mark(SOURCE, "pet", COMBAT_UNIT_TYPE_PLAYER_PET)
	mark(SOURCE, "companion", COMBAT_UNIT_TYPE_PLAYER_COMPANION)
	mark(SOURCE, "group", COMBAT_UNIT_TYPE_GROUP)
	mark(SOURCE, "other", COMBAT_UNIT_TYPE_OTHER)
end

-- ---- counting ----

-- Adds to the entry of a name in a tally, making it if need be.
local function add(tally, key, total, critical, over)
	local entry = tally[key]
	if not entry then
		entry = { key = key, total = 0, hits = 0, criticals = 0, over = 0 }
		tally[key] = entry
	end
	entry.total, entry.hits = entry.total + total, entry.hits + 1
	entry.criticals = entry.criticals + (critical and 1 or 0)
	entry.over = entry.over + (over or 0)
end

-- A tally's entries, the largest first.
local function ranked(tally)
	local list = {}
	for _, entry in pairs(tally) do
		list[#list + 1] = entry
	end
	table.sort(list, function(a, b)
		if a.total ~= b.total then
			return a.total > b.total
		end
		return a.key < b.key
	end)
	return list
end

-- One line of as many whole entries as fit.
local function line(head, parts)
	local size, fit = #head + 1, {}
	for _, part in ipairs(parts) do
		size = size + #part + 1
		if size > F.LINE then
			break
		end
		fit[#fit + 1] = part
	end
	return head .. "|" .. table.concat(fit, ";")
end

local function tallied(head, tally, write)
	local parts = {}
	for i, entry in ipairs(ranked(tally)) do
		parts[i] = write(entry)
	end
	return line(head, parts)
end

local function OnCombatEvent(_, result, isError, ability, _, _, source, sourceType, _, targetType, amount, _, _, _, _, _, id, overflow)
	if isError or not fight then
		return
	end
	local damage, heal = DAMAGE[result], HEAL[result]
	local shielded = ACTION_RESULT_DAMAGE_SHIELDED ~= nil and result == ACTION_RESULT_DAMAGE_SHIELDED
	if not (damage or heal or shielded) then
		return
	end
	local from, name = SOURCE[sourceType] or "none", clean(ability)
	if name == "" then
		name = clean(GetAbilityName and GetAbilityName(id))
	end
	if name == "" then
		name = "?"
	end
	amount = amount or 0
	if shielded then
		add(fight.shielded, name .. ":" .. from .. ":" .. (SOURCE[targetType] or "none"), amount)
		return
	end
	local seen = fight.sources[from]
	seen.events, seen.total = seen.events + 1, seen.total + amount
	if from == "player" or from == "pet" then
		if damage then
			add(fight.damage, name, amount, damage == 2)
		else
			add(fight.healing, name, amount, heal == 2, overflow)
		end
	elseif from == "companion" then
		local what = damage and "damage" or "healing"
		fight.companion[what] = fight.companion[what] + amount
	end
	if damage and SOURCE[targetType] == "player" then
		local whose = clean(source)
		add(fight.taken, name .. ":" .. whose, amount)
		table.insert(fight.last, { name = name, by = whose, damage = amount, at = GetFrameTimeSeconds() })
		if #fight.last > F.LAST_HITS then
			table.remove(fight.last, 1)
		end
	end
end

-- ---- skills ----

local function skillIn(slot, bar)
	local kind = GetSlotType and GetSlotType(slot, bar)
	if kind ~= nil and kind == ACTION_TYPE_NOTHING then
		return ""
	elseif kind ~= nil and kind ~= ACTION_TYPE_ABILITY then
		return clean(GetSlotName and GetSlotName(slot, bar)) -- a scribed one's number is of another kind
	end
	return clean(GetAbilityName(GetSlotBoundId(slot, bar)))
end

local function skill(name, bar)
	local key = bar .. ":" .. name
	local entry = fight.skills[key]
	if not entry then
		entry = { name = name, bar = bar, times = 0 }
		fight.skills[key] = entry
		fight.skills[#fight.skills + 1] = entry
	end
	return entry
end

local function readBars()
	for letter, bar in pairs({ f = HOTBAR_CATEGORY_PRIMARY, b = HOTBAR_CATEGORY_BACKUP }) do
		for slot = 3, 8 do
			local name = skillIn(slot, bar)
			if name ~= "" then
				skill(name, letter).order = (letter == "f" and 0 or 10) + slot
			end
		end
	end
end

local function OnUsed(_, slot)
	if not fight then
		return
	end
	local bar = GetActiveHotbarCategory()
	local name = skillIn(slot, bar)
	if name ~= "" then
		local letter = slot >= 3 and (bar == HOTBAR_CATEGORY_PRIMARY and "f" or bar == HOTBAR_CATEGORY_BACKUP and "b") or ""
		local entry = skill(name, letter)
		entry.times = entry.times + 1
	end
end

-- ---- looking, twice a second ----

local function inCombat(tag)
	return not IsUnitInCombat or IsUnitInCombat(tag)
end

local function health(tag)
	local now, most = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
	return now or 0, most or 0
end

-- Whether somebody is alive and in the fight. A boss that is hurt is, whatever the game says of it.
local function fighting(tag)
	if not DoesUnitExist(tag) or IsUnitDead(tag) then
		return false
	end
	if inCombat(tag) then
		return true
	end
	local now, most = health(tag)
	return now < most
end

-- An enemy met in this fight. Two of one name at the same time are told apart by a number.
local function enemy(key, tag, bar)
	local found = fight.enemies[key]
	if not found then
		local name, same = clean(GetUnitName(tag)), 1
		for _, other in ipairs(fight.enemies) do
			same = same + (other.plain == name and other.bar and bar and 1 or 0)
		end
		found = {
			plain = name, name = same > 1 and name .. " " .. same or name, bar = bar,
			rank = GetUnitDifficulty and GetUnitDifficulty(tag) or 0, seen = 0, effects = {},
		}
		fight.enemies[key] = found
		fight.enemies[#fight.enemies + 1] = found
	end
	return found
end

-- Adds the time since the last look to every effect worth telling of. On an enemy: yours, and those
-- with a named kind (Major Breach and the like). On you: all that wear off.
local function effects(who, tag, passed)
	who.seen = who.seen + passed
	local counted = {}
	for i = 1, GetNumBuffs(tag) do
		local name, from, ends, _, _, _, _, _, _, _, id, _, mine = GetUnitBuffInfo(tag, i)
		name = clean(name)
		local kind = GetAbilityBuffType and GetAbilityBuffType(id) or BUFF_TYPE_NONE
		local told = tag == "player" and ends > from or tag ~= "player" and (mine or kind ~= BUFF_TYPE_NONE)
		if told and name ~= "" then
			local entry = who.effects[name] or { key = name, total = 0 }
			who.effects[name] = entry
			entry.mine = entry.mine or mine
			if not counted[name] then
				counted[name] = true
				entry.total = entry.total + passed
			end
		end
	end
end

local function bossTags()
	local tags = {}
	for i = 1, MAX_BOSSES or 12 do
		local tag = "boss" .. i
		if fighting(tag) then
			tags[#tags + 1] = tag
		end
	end
	return tags
end

local function lookAtEnemies(tags, passed)
	for _, tag in ipairs(tags) do
		effects(enemy(tag .. clean(GetUnitName(tag)), tag, true), tag, passed)
	end
	local aim = "reticleover"
	if not DoesUnitExist(aim) or IsUnitPlayer(aim) or not (GetUnitDifficulty and MONSTER_DIFFICULTY_HARD)
		or GetUnitDifficulty(aim) < MONSTER_DIFFICULTY_HARD or IsUnitAttackable and not IsUnitAttackable(aim) or not fighting(aim) then
		return
	end
	for _, tag in ipairs(tags) do
		if AreUnitsEqual(tag, aim) then
			return
		end
	end
	effects(enemy("aim" .. clean(GetUnitName(aim)), aim, false), aim, passed)
end

local function lookAtYou(passed)
	if IsUnitDead("player") then
		return
	end
	effects(fight.you, "player", passed)
	for _, power in ipairs(fight.power) do
		local now, most = GetUnitPower("player", power.kind)
		if now and most and most > 0 then
			local share = now / most * 100
			power.least = math.min(power.least, share)
			if share < F.LOW then
				power.low = power.low + passed
			end
		end
	end
end

-- ---- deaths ----

-- The game's own account of a death, where it gives one, or else the last hits seen here.
local function account(death)
	local hits = {}
	for i = 1, GetNumKillingAttacks and GetNumKillingAttacks() or 0 do
		local name, damage, _, _, ago = GetKillingAttackInfo(i)
		local by = (not DoesKillingAttackHaveAttacker or DoesKillingAttackHaveAttacker(i)) and GetKillingAttackerInfo and GetKillingAttackerInfo(i) or ""
		hits[i] = { name = clean(name), by = clean(by), damage = damage or 0, ago = (ago or 0) / 1000, place = i }
	end
	if #hits == 0 then
		return death.hits
	end
	table.sort(hits, function(a, b)
		if a.ago ~= b.ago then
			return a.ago > b.ago
		end
		return a.place < b.place
	end)
	return hits
end

local function settleDeath()
	local death = fight.dying
	if death then
		fight.dying = nil
		local ok, hits = pcall(account, death)
		death.hits = ok and hits or death.hits
	end
end

local function OnDead()
	if not fight then
		return
	end
	settleDeath()
	local now = GetFrameTimeSeconds()
	local death = { at = now, hits = {} }
	for i, hit in ipairs(fight.last) do
		death.hits[i] = { name = hit.name, by = hit.by, damage = hit.damage, ago = now - hit.at }
	end
	fight.last = {}
	fight.deaths[#fight.deaths + 1] = death
	fight.dying = death
end

-- ---- writing a fight down ----

local function names()
	local list, had = {}, {}
	for _, wanted in ipairs({ true, false }) do
		for _, foe in ipairs(fight.enemies) do
			if foe.bar == wanted and not had[foe.plain] and #list < 3 and (wanted or #list == 0) then
				had[foe.plain] = true
				list[#list + 1] = foe.plain
			end
		end
	end
	return table.concat(list, ", ")
end

local function number(entry, ...)
	return table.concat({ entry.key, ... }, ":")
end

local function uptimes(who, name)
	return tallied("U|" .. name .. "|" .. round(who.seen), who.effects, function(e)
		return number(e, round(e.total), e.mine and 1 or 0)
	end)
end

local SECTIONS = {
	{ "enemies", function(out)
		local parts = {}
		for i, foe in ipairs(fight.enemies) do
			parts[i] = foe.name .. ":" .. foe.rank .. ":" .. (foe.bar and 1 or 0)
		end
		out[1] = line("B", parts)
	end },
	{ "damage", function(out)
		out[1] = tallied("D", fight.damage, function(e) return number(e, e.total, e.hits, e.criticals) end)
	end },
	{ "healing", function(out)
		out[1] = tallied("H", fight.healing, function(e) return number(e, e.total, e.over, e.hits, e.criticals) end)
	end },
	{ "companion", function(out)
		local own = fight.companion
		if own.damage + own.healing > 0 then
			out[1] = "C|" .. own.damage .. ":" .. own.healing
		end
	end },
	{ "damage taken", function(out)
		out[1] = tallied("T", fight.taken, function(e) return number(e, e.total, e.hits) end)
	end },
	{ "shields", function(out)
		out[1] = tallied("A", fight.shielded, function(e) return number(e, e.total, e.hits) end)
	end },
	{ "skills", function(out)
		local parts = {}
		table.sort(fight.skills, function(a, b)
			local first, second = a.order or 99, b.order or 99
			if first ~= second then
				return first < second
			end
			return a.name < b.name
		end)
		for i, entry in ipairs(fight.skills) do
			parts[i] = entry.name .. ":" .. entry.bar .. ":" .. entry.times
		end
		out[1] = line("K", parts)
	end },
	{ "effects", function(out)
		for i = 1, math.min(#fight.enemies, 12) do
			out[i] = uptimes(fight.enemies[i], fight.enemies[i].name)
		end
		out[#out + 1] = uptimes(fight.you, "you")
	end },
	{ "resources", function(out)
		local parts = {}
		for i, power in ipairs(fight.power) do
			parts[i] = power.name .. ":" .. round(power.least) .. ":" .. round(power.low)
		end
		out[1] = line("P", parts)
	end },
	{ "deaths", function(out)
		for i = 1, math.min(#fight.deaths, 10) do
			local parts = {}
			for n, hit in ipairs(fight.deaths[i].hits) do
				parts[n] = string.format("%s:%s:%d:%.1f", hit.name, hit.by, hit.damage, hit.ago)
			end
			out[i] = line("X|" .. round(fight.deaths[i].at - fight.from), parts)
		end
	end },
	{ "sources", function(out)
		local parts = {}
		for i, from in ipairs(ORDER) do
			parts[i] = from .. ":" .. fight.sources[from].events .. ":" .. fight.sources[from].total
		end
		out[1] = line("S", parts)
	end },
}

local function write(length)
	local place = fight.place
	local lines = {
		table.concat({ "FL1", F.VERSION, clean(GetRawUnitName("player")), GetUnitLevel("player"),
			GetPlayerChampionPointsEarned and GetPlayerChampionPointsEarned() or 0, fight.at, length }, "|"),
		table.concat({ "W", place.zone, place.veteran, place.size, place.companion }, "|"),
	}
	for _, section in ipairs(SECTIONS) do
		local found = {}
		if pcall(section[2], found) then
			for _, text in ipairs(found) do
				lines[#lines + 1] = text
			end
		else
			lines[#lines + 1] = "E|" .. section[1]
		end
	end
	return lines
end

-- ---- the other add-ons ----

local function sources()
	local list = {}
	for name, source in pairs(type(FightLogSources) == "table" and FightLogSources or {}) do
		if type(name) == "string" and type(source) == "table" then
			list[#list + 1] = { name = name, source = source }
		end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

local function reports(since)
	local lines, all = {}, 0
	for _, one in ipairs(sources()) do
		local ok, found = pcall(one.source.report, since)
		if not ok or type(found) ~= "table" then
			found = { "It could not give a report." }
		end
		local size, head = 0, "R|" .. clean(one.name) .. "|" .. clean(one.source.version)
		for _, text in ipairs(found) do
			text = "r|" .. clip((string.gsub(tostring(text), "[|%c]+", " ")), F.LINE)
			local more = #text + (size == 0 and #head or 0)
			if size + more > F.REPORT or all + more > F.REPORTS then
				break
			end
			if size == 0 then
				lines[#lines + 1] = head
			end
			lines[#lines + 1] = text
			size, all = size + more, all + more
		end
	end
	return lines
end

-- ---- a fight from start to end ----

local function place()
	return {
		zone = clean(GetPlayerActiveZoneName and GetPlayerActiveZoneName()),
		veteran = GetCurrentZoneDungeonDifficulty and DUNGEON_DIFFICULTY_VETERAN and GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN and 1 or 0,
		size = GetGroupSize(),
		companion = HasActiveCompanion and HasActiveCompanion() and 1 or 0,
	}
end

local function keep(length)
	local name = names()
	if name == "" and #fight.deaths == 0 and not (saved.every and length >= F.EVERY) then
		return
	end
	if name == "" then
		name = fight.place.zone ~= "" and fight.place.zone or "A fight"
	end
	table.insert(saved.fights, 1, {
		name = name, at = fight.at, length = length, deaths = #fight.deaths,
		lines = write(length), reports = reports(fight.from),
	})
	while #saved.fights > F.KEEP do
		table.remove(saved.fights)
	end
	say("FightLog saved " .. F.Heading(saved.fights[1]) .. ". /fl show gives its codes.")
end

local tick
local function finish()
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Tick")
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_COMBAT_EVENT)
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED)
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_DEAD)
	settleDeath()
	keep(round(fight.active - fight.from))
	fight = nil
end

local function start()
	F.Hide()
	local now = GetFrameTimeSeconds()
	fight = {
		from = now, at = stamp(), active = now, looked = now, place = place(),
		damage = {}, healing = {}, taken = {}, shielded = {}, companion = { damage = 0, healing = 0 },
		skills = {}, enemies = {}, you = { seen = 0, effects = {} }, last = {}, deaths = {}, sources = {},
		power = {
			{ name = "health", kind = COMBAT_MECHANIC_FLAGS_HEALTH, least = 100, low = 0 },
			{ name = "magicka", kind = COMBAT_MECHANIC_FLAGS_MAGICKA, least = 100, low = 0 },
			{ name = "stamina", kind = COMBAT_MECHANIC_FLAGS_STAMINA, least = 100, low = 0 },
		},
	}
	for _, from in ipairs(ORDER) do
		fight.sources[from] = { events = 0, total = 0 }
	end
	pcall(readBars)
	for _, one in ipairs(sources()) do
		if one.source.start then
			pcall(one.source.start)
		end
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, OnCombatEvent)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, OnUsed)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEAD, OnDead)
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Tick", F.LOOK_MS, tick)
end

function tick()
	local now = GetFrameTimeSeconds()
	local passed = math.min(now - fight.looked, 2)
	fight.looked = now
	if fight.dying and now - fight.dying.at >= 1 then
		settleDeath()
	end
	local tags, on = bossTags(), IsUnitInCombat("player")
	for _, tag in ipairs(tags) do
		on = on or inCombat(tag) -- it fights on while you are dead
	end
	if on then
		fight.active = now
		lookAtEnemies(tags, passed)
		lookAtYou(passed)
	end
	if now - fight.active >= F.REST then
		finish()
	elseif now - fight.from >= F.LONGEST then
		finish()
		if on then
			start()
		end
	end
end

local function OnCombatState(_, on)
	if on and not fight then
		start()
	elseif fight then
		fight.active = GetFrameTimeSeconds()
	end
end

-- ---- the codes ----

function F.Heading(one)
	local deaths = one.deaths or 0
	return one.name .. ", " .. lasting(one.length) .. (deaths > 0 and ", " .. deaths .. (deaths == 1 and " death" or " deaths") or "")
end

-- The lines of a kept fight, with the other add-ons' reports unless they are switched off.
function F.Lines(one)
	local lines = {}
	for _, text in ipairs(one.lines) do
		lines[#lines + 1] = text
	end
	for _, text in ipairs(saved.reports and one.reports or {}) do
		lines[#lines + 1] = text
	end
	return lines
end

local function checksum(text)
	local h = 5381
	for i = 1, #text do
		h = (h * 33 + string.byte(text, i)) % 4294967296
	end
	return h % 100000
end

-- One fight as pieces: format, sum of the text, which fight of how many, which piece of how many, the piece.
local function pieces(text, at, of)
	local packed, parts, sum = FightLogPack.Base45(FightLogPack.Deflate(text)), {}, checksum(text)
	local count = math.max(1, math.ceil(#packed / PIECE_CHARS))
	for i = 1, count do
		parts[i] = table.concat({ FORMAT, sum, at, of, i, count, string.sub(packed, (i - 1) * PIECE_CHARS + 1, i * PIECE_CHARS) }, ":")
	end
	return parts
end

-- The dark modules as runs along each row, to need fewer rectangles: three bytes each, for the column
-- and the row from 0, and the length. A code has some 1,700; a table for each took 130 KB a code.
local function runsOf(matrix)
	local size, runs = #matrix, {}
	for y = 1, size do
		local from
		for x = 1, size + 1 do
			local dark = x <= size and matrix[x][y] > 0
			if dark and not from then
				from = x
			elseif not dark and from then
				runs[#runs + 1] = string.char(from - 1, y - 1, x - from)
				from = nil
			end
		end
	end
	return table.concat(runs), size
end

local function build()
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	window:SetHidden(true)
	window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -48, 48)
	local paper = WINDOW_MANAGER:CreateControl(NAME .. "Paper", window, CT_TEXTURE)
	paper:SetAnchorFill(window)
	paper:SetColor(0.92, 0.92, 0.92, 1) -- a little off white: full white blooms on a bright TV
	paper:SetDrawLevel(0)
	local title = WINDOW_MANAGER:CreateControl(NAME .. "Title", window, CT_LABEL)
	title:SetFont("ZoFontGamepad27")
	title:SetColor(1, 1, 1, 1)
	title:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
	title:SetAnchor(TOPRIGHT, window, BOTTOMRIGHT, 0, 8)
	F.window, F.title, F.textures = window, title, {}
end

local function draw(index)
	local drawn = F.drawn[index]
	if not drawn then
		local ok, matrix = FightLogQR.qrcode(F.pieces[index], EC_MEDIUM)
		if not ok then
			return
		end
		drawn = {}
		drawn.runs, drawn.size = runsOf(matrix)
		F.drawn[index] = drawn
	end
	local module = math.max(3, math.floor(SIDE / (drawn.size + 2 * QUIET)))
	local side = (drawn.size + 2 * QUIET) * module
	F.window:SetDimensions(side, side)
	F.title:SetText(F.titles[index])
	local count = #drawn.runs / 3
	for i = 1, count do
		local column, row, length = string.byte(drawn.runs, 3 * i - 2, 3 * i)
		local tex = F.textures[i]
		if not tex then
			tex = WINDOW_MANAGER:CreateControl(NAME .. "Module" .. i, F.window, CT_TEXTURE)
			tex:SetColor(0, 0, 0, 1)
			tex:SetDrawLevel(1)
			F.textures[i] = tex
		end
		tex:ClearAnchors()
		tex:SetAnchor(TOPLEFT, F.window, TOPLEFT, (column + QUIET) * module, (row + QUIET) * module)
		tex:SetDimensions(length * module, module)
		tex:SetHidden(false)
	end
	for i = count + 1, #F.textures do
		F.textures[i]:SetHidden(true)
	end
end

-- The main menu is where the scanner add-on shows the character's codes: these wait until it closes.
local function settle()
	F.window:SetHidden(not F.up or F.menu == true)
end

local function turn()
	if GetFrameTimeSeconds() - F.since > F.SHOW then
		F.Hide()
		return
	end
	if #F.pieces > 1 or F.at == 0 then
		F.at = F.at % #F.pieces + 1
		draw(F.at)
	end
end

-- Nothing of the codes is kept once they are hidden: the console gives add-ons little memory.
function F.Hide()
	F.up = false
	F.pieces, F.titles, F.drawn, F.at = {}, {}, {}, 0
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Codes")
	if F.window then
		settle()
	end
end

-- Shows the codes of the latest fight, or of all of them one after another, the newest first.
function F.Show(which)
	local of = which == "all" and #saved.fights or math.min(1, #saved.fights)
	if of == 0 then
		say("FightLog has no fights saved yet. It keeps boss fights, and any fight you die in.")
		return
	end
	if not F.window then
		build()
	end
	F.pieces, F.titles, F.drawn, F.at = {}, {}, {}, 0
	for i = 1, of do
		local one = saved.fights[i]
		for _, piece in ipairs(pieces(table.concat(F.Lines(one), "\n"), i, of)) do
			F.pieces[#F.pieces + 1] = piece
			F.titles[#F.pieces] = (of > 1 and "Fight " .. i .. " of " .. of .. ": " or "Fight: ") .. F.Heading(one)
		end
	end
	F.up, F.since = true, GetFrameTimeSeconds()
	turn()
	settle()
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Codes", F.CYCLE_MS, turn)
end

-- ---- chat, settings, start ----

local function ago(at)
	local minutes = math.max(0, math.floor((stamp() - at) / 60))
	if minutes < 60 then
		return minutes .. " min ago"
	elseif minutes < 1440 then
		return math.floor(minutes / 60) .. " h ago"
	end
	return math.floor(minutes / 1440) .. " days ago"
end

local function toggle(key, on, off)
	saved[key] = not saved[key]
	say("FightLog: " .. (saved[key] and on or off))
end

function F.Command(text)
	local word = string.match(string.lower(text or ""), "^%s*(%a+)")
	if word == "show" or word == "all" then
		if F.up then
			F.Hide()
		else
			F.Show(word)
		end
	elseif word == "hide" then
		F.Hide()
	elseif word == "list" then
		if #saved.fights == 0 then
			say("FightLog has no fights saved yet.")
		end
		for i, one in ipairs(saved.fights) do
			say(i .. ". " .. F.Heading(one) .. ", " .. ago(one.at) .. ".")
		end
	elseif word == "reports" then
		toggle("reports", "other add-ons' reports are included.", "other add-ons' reports are left out.")
	elseif word == "every" then
		toggle("every", "every fight over ten seconds is kept.", "only boss fights and deaths are kept.")
	else
		say(HELP)
	end
end

local function addSettings()
	local lib = LibHarvensAddonSettings
	local panel = lib and lib:AddAddon(NAME)
	if not panel then
		return
	end
	local function button(label, tooltip, act)
		return { type = lib.ST_BUTTON, label = label, buttonText = label, tooltip = tooltip, clickHandler = act }
	end
	local function box(label, tooltip, key, default)
		return {
			type = lib.ST_CHECKBOX, label = label, tooltip = tooltip, default = default,
			getFunction = function() return saved[key] end,
			setFunction = function(on) saved[key] = on end,
		}
	end
	panel:AddSettings({
		button("Show my latest fight", "Shows the codes of your latest fight, to scan into the app. If you can't see them here, close the menus. They go after two minutes.", function() F.Show() end),
		button("Show all fights", "Shows the codes of every fight it holds, one after another, the newest first.", function() F.Show("all") end),
		button("Hide the codes", "Takes the codes off the screen.", function() F.Hide() end),
		box("Include add-on reports", "Puts what MissingBuffs and ShieldWatch have to say of each fight in its codes, if you have them.", "reports", true),
		box("Keep every fight", "Keeps every fight over ten seconds, not only those with a boss or a death. Useful for a quick test.", "every", false),
	})
end

-- What was saved, without anything damaged.
local function restore()
	local old = type(FightLogSaved) == "table" and FightLogSaved or {}
	saved = { fights = {}, reports = old.reports ~= false, every = old.every == true }
	for _, one in ipairs(type(old.fights) == "table" and old.fights or {}) do
		if type(one) == "table" and type(one.name) == "string" and type(one.at) == "number" and type(one.length) == "number"
			and type(one.lines) == "table" and #saved.fights < F.KEEP then
			one.reports = type(one.reports) == "table" and one.reports or {}
			saved.fights[#saved.fights + 1] = one
		end
	end
	FightLogSaved = saved
end

local function OnActivated()
	if not F.greeted then
		F.greeted = true
		local count = #saved.fights
		say("FightLog is on (test version). " .. (count == 0 and "No fights saved yet." or count == 1 and "1 fight saved." or count .. " fights saved."))
	end
	if IsUnitInCombat("player") and not fight then
		start()
	end
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	restore()
	learn()
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnActivated)
	if MAIN_MENU_GAMEPAD_SCENE then
		MAIN_MENU_GAMEPAD_SCENE:RegisterCallback("StateChange", function(_, state)
			F.menu = state == SCENE_SHOWN or state == SCENE_SHOWING
			if F.window then
				settle()
			end
		end)
	end
	SLASH_COMMANDS["/fightlog"] = F.Command
	SLASH_COMMANDS["/fl"] = F.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
