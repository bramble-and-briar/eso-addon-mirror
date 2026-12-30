-- DailiesTracker: what dailies this character still has to do today.
--
-- A quest giver has a pool of dailies and hands out one of them a day, so it is the givers that
-- are ticked off (they are in DailiesTracker_Givers.lua). On the screen: the dailies in your
-- journal, then who still has one for you, for crafting writs, for the Undaunted pledges, and
-- for the zone you are in. The full list has what each daily in your journal still needs, and
-- everyone, with why a thing is locked; it is in the main menu too, as Dailies.
--
--   * Only what the game itself calls a daily is counted.
--   * The day ends when the game says it does: at the end of the daily login reward's countdown,
--     or, when that is of no use, at the server's usual hour.
--   * Who gave you a quest is heard as you take it. So a quest too new to be in the list is put
--     down to its giver, and a giver too new to be in it is added where you met them.
--   * A daily shared with you counts, but leaves its giver with one still to give you.
--   * Each character has their own day.
--
-- Change it from Settings > Add-ons (needs LibHarvensAddonSettings) or in chat:
--   /dt all   /dt todo   /dt show wrothgar always   /dt left 40   /dt right   /dt up 10   /dt down
--   /dt size 27   /dt width 360   /dt combat   /dt dungeon   /dt look   /dt scan   /dt reset

local NAME = "DailiesTracker"
local HOUR, DAY = 3600, 86400

local M = DailiesTracker -- made in DailiesTracker_Givers.lua
M.DEFAULTS = {
	x = 40, -- of its top left corner, from the top left of the screen, in UI units
	y = 540,
	size = 22, -- text size: 18, 22 or 27
	width = 340,
	combat = true, -- hide it in a fight
	dungeon = true, -- hide it in dungeons, delves and trials
	todo = false, -- the full list has only what is still to do
}
M.SIZES = { 18, 22, 27 }
M.FONTS = { [18] = "ZoFontGamepad18", [22] = "ZoFontGamepad22", [27] = "ZoFontGamepad27" }
M.BOLD_FONTS = { [18] = "ZoFontGamepadBold18", [22] = "ZoFontGamepadBold22", [27] = "ZoFontGamepadBold27" }
M.SIZE_NAMES = { [18] = "Small", [22] = "Medium", [27] = "Large" }
M.SHOW_NAMES = { always = "Always", near = "When I'm there", never = "Never" }
M.MIN_WIDTH = 240
M.MAX_WIDTH = 500
M.MAX_ROWS = 12
M.PAD = 8 -- around the text
M.STRIPE = 3 -- the coloured edge on the left
M.ROW_GAP = 6 -- a row is this much taller than its text
M.STEP = 20 -- how far "/dt left" moves it without a number
M.CELL_HEIGHT = 22 -- in the full list, which is always in small writing
M.CELL_WIDTH = 440
M.EDGE = 20 -- kept clear around the full list
M.STRIP = 125 -- how much of the screen the game's strip of buttons takes, at the bottom
M.INDENT = 14 -- of what a quest needs, under its name
M.FINDER_LEVEL = 10 -- from when the game has the dungeon finder
M.ENDLESS = 99 -- a challenge that can be claimed this often counts as one without end, as in the game
M.SCAN_MS = 500 -- how long after a change it looks again
M.TICK_MS = 60000
M.PREVIEW_MS = 4000
M.BOARD_MS = 60000 -- how long the full list stays
M.HEARD_S = 10 -- how long after a conversation a quest can still be that giver's
M.SHARED_S = 600 -- how long after it is shared a quest can be taken
M.LAST_QUEST = 12000 -- how far /dt scan looks, and how many at a time
M.WALK = 100
M.COLOURS = {
	back = { 0, 0, 0, 0.5 },
	board = { 0, 0, 0, 0.88 },
	stripe = { 0.35, 0.7, 1, 1 },
	heading = { 0.75, 0.75, 0.75, 1 },
	group = { 0.55, 0.8, 1, 1 },
	todo = { 1, 1, 1, 1 },
	doing = { 1, 0.8, 0.35, 1 },
	step = { 0.9, 0.85, 0.7, 1 },
	ready = { 0.45, 0.95, 0.45, 1 },
	done = { 0.45, 0.65, 0.45, 1 },
	locked = { 0.55, 0.55, 0.55, 1 },
	more = { 0.75, 0.75, 0.75, 1 },
}

local function round(n)
	return math.floor(n + 0.5)
end

local function clamp(n, low, high)
	return math.max(low, math.min(high, n))
end

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

local function now()
	return GetTimeStamp and GetTimeStamp() or 0
end

-- A name without the grammar marks the game puts after a "^".
local function clean(name)
	return (string.gsub(name or "", "%^.*$", ""))
end

-- A name for comparing: small letters, no marks, spaces or stops, and no "the" in front.
local function plain(name)
	name = string.gsub(string.lower(clean(name)), "^the%s+", "")
	return (string.gsub(name, "[%s%p]", ""))
end

-- ---- settings kept between sessions ----

local function nearestSize(n)
	local best = M.SIZES[1]
	for _, size in ipairs(M.SIZES) do
		if math.abs(size - n) < math.abs(best - n) then
			best = size
		end
	end
	return best
end

function M.Limit(saved)
	saved.size = nearestSize(saved.size)
	saved.width = clamp(round(saved.width), M.MIN_WIDTH, M.MAX_WIDTH)
	return saved
end

local function tableOf(value)
	return type(value) == "table" and value or {}
end

-- What was saved, made safe to use: anything missing or broken becomes the usual value.
function M.Sane(saved)
	local out = {}
	saved = tableOf(saved)
	for key, usual in pairs(M.DEFAULTS) do
		-- Not "a and b or c": a switch saved as off must stay off.
		if type(saved[key]) == type(usual) then
			out[key] = saved[key]
		else
			out[key] = usual
		end
	end
	-- When the day ends, in seconds after midnight UTC, once the game has said.
	if type(saved.resetAt) == "number" and saved.resetAt >= 0 and saved.resetAt < DAY then
		out.resetAt = saved.resetAt
	end
	-- How each group is listed, where that has been changed.
	out.show = {}
	for key, value in pairs(tableOf(saved.show)) do
		if type(key) == "string" and M.SHOW_NAMES[value] then
			out.show[key] = value
		end
	end
	-- Whose each quest is, by its number, as heard from the givers.
	out.learned = {}
	for id, key in pairs(tableOf(saved.learned)) do
		if type(id) == "number" and type(key) == "string" then
			out.learned[id] = key
		end
	end
	-- Givers met who are not in the list: { giver, zone }.
	out.found = {}
	for key, found in pairs(tableOf(saved.found)) do
		if type(key) == "string" and type(found) == "table" and type(found.giver) == "string" and type(found.zone) == "string" then
			out.found[key] = { giver = found.giver, zone = found.zone }
		end
	end
	-- Each character's day: done (quest number to { at, name, slot }), shared (quest numbers of
	-- those in the journal that a friend shared), met (givers who have given them a quest).
	out.chars = {}
	for character, day in pairs(tableOf(saved.chars)) do
		if type(character) == "string" and type(day) == "table" then
			local good = { done = {}, shared = {}, met = {} }
			for id, done in pairs(tableOf(day.done)) do
				if type(id) == "number" and type(done) == "table" and type(done.at) == "number" then
					good.done[id] = {
						at = done.at,
						name = type(done.name) == "string" and done.name or "",
						slot = type(done.slot) == "string" and done.slot or nil,
					}
				end
			end
			for id, value in pairs(tableOf(day.shared)) do
				if type(id) == "number" and value == true then
					good.shared[id] = true
				end
			end
			for key, value in pairs(tableOf(day.met)) do
				if type(key) == "string" and value == true then
					good.met[key] = true
				end
			end
			out.chars[character] = good
		end
	end
	return M.Limit(out)
end

function M.Character()
	return tostring(GetCurrentCharacterId and GetCurrentCharacterId() or "all")
end

-- This character's day.
function M.Day()
	local character = M.Character()
	local day = M.saved.chars[character]
	if not day then
		day = { done = {}, shared = {}, met = {} }
		M.saved.chars[character] = day
	end
	return day
end

-- ---- when the day ends ----

-- The next reset, as a time stamp; and where that comes from, for /dt look.
-- The login reward's countdown runs to the same moment, but only a countdown that ends on an
-- hour is believed, in case it should ever count to something else.
function M.NextReset(at)
	local from = "the server's usual hour"
	local left = GetTimeUntilNextDailyLoginRewardClaimS and GetTimeUntilNextDailyLoginRewardClaimS() or 0
	if left > 0 and left <= DAY then
		local ends = (at + left) % DAY
		local hour = round(ends / HOUR) * HOUR
		if math.abs(ends - hour) <= 120 then
			M.saved.resetAt = hour % DAY
			from = "the login reward's countdown"
		end
	end
	local resetAt = M.saved.resetAt
	if not resetAt then
		local server = string.upper(GetWorldName and GetWorldName() or "")
		resetAt = (string.find(server, "EU", 1, true) and 3 or 10) * HOUR
	elseif from == "the server's usual hour" then
		from = "the login reward's countdown, seen earlier"
	end
	local reset = at - at % DAY + resetAt
	if reset <= at then
		reset = reset + DAY
	end
	return reset, from
end

-- Forgets what was done before the last reset, and returns how long there is to the next.
function M.Turn()
	local at = now()
	local reset = M.NextReset(at)
	for _, day in pairs(M.saved.chars) do
		for id, done in pairs(day.done) do
			if done.at < reset - DAY then
				day.done[id] = nil
			end
		end
	end
	return reset - at
end

function M.Clock(seconds)
	local minutes = math.floor(seconds / 60)
	if minutes >= 60 then
		return math.floor(minutes / 60) .. "h " .. minutes % 60 .. "m"
	end
	return math.max(1, minutes) .. "m"
end

-- ---- where you are ----

-- The names of the zone you are in and the one it is part of, as a set for comparing; and the
-- larger one's name as it reads.
function M.Here()
	local here, name = {}, ""
	local index = GetUnitZoneIndex and GetUnitZoneIndex("player")
	if index then
		name = clean(GetZoneNameByIndex and GetZoneNameByIndex(index))
		here[plain(name)] = true
		if GetZoneId and GetParentZoneId and GetZoneNameById then
			local parent = clean(GetZoneNameById(GetParentZoneId(GetZoneId(index))))
			if parent ~= "" then
				here[plain(parent)] = true
				name = parent
			end
		end
	end
	return here, name
end

local function isHere(group, here)
	for _, zone in ipairs(group.zones or {}) do
		if here[plain(zone)] then
			return true
		end
	end
	return false
end

-- Where each zone is in the game's own list, by name. A name can be there more than once.
function M.Zones()
	if not M.zones then
		M.zones = {}
		for i = 1, GetNumZones and GetZoneNameByIndex and GetNumZones() or 0 do
			local name = plain(GetZoneNameByIndex(i))
			if name ~= "" then
				M.zones[name] = M.zones[name] or {}
				table.insert(M.zones[name], i)
			end
		end
	end
	return M.zones
end

-- Whether a group's zone has yet to be bought. One the game cannot find is not said to be.
function M.Unowned(group)
	local places = group.zones and M.Zones()[plain(group.zones[1])]
	if not places or not IsZoneCollectibleLocked then
		return false
	end
	for _, index in ipairs(places) do
		if not IsZoneCollectibleLocked(index) then
			return false
		end
	end
	return true
end

-- ---- the groups and their givers ----

-- The list of givers with those met since added to it: to their zone, or to a new one.
function M.Build()
	M.groups, M.slots = {}, {}
	local function add(group, slot)
		group.slots[#group.slots + 1] = slot
		M.slots[slot.key] = slot
		slot.group = group
	end
	for _, group in ipairs(M.GROUPS) do
		local copy = { key = group.key, name = group.name, zones = group.zones, show = group.show, apart = group.apart, slots = {} }
		M.groups[#M.groups + 1] = copy
		for _, slot in ipairs(group.slots) do
			add(copy, slot)
		end
	end
	local keys = {}
	for key in pairs(M.saved.found) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local found, home = M.saved.found[key], nil
		for _, group in ipairs(M.groups) do
			if not home and not group.apart and isHere(group, { [plain(found.zone)] = true }) then
				home = group
			end
		end
		if not home then
			home = { key = "place." .. plain(found.zone), name = found.zone, zones = { found.zone }, slots = {} }
			M.groups[#M.groups + 1] = home
		end
		add(home, { key = key, kind = "Daily", giver = found.giver })
	end
	-- For finding whose a quest is.
	M.byId, M.byTitle = {}, {}
	for _, slot in pairs(M.slots) do
		for _, id in ipairs(slot.ids or {}) do
			M.byId[id] = slot
		end
		for _, title in ipairs(slot.titles or {}) do
			M.byTitle[plain(title)] = slot
		end
	end
end

-- The slot of the giver of that name. Two can share one: then it is the one in this zone, or
-- nil if that does not settle it.
function M.GiverSlot(giver)
	local name = plain(giver)
	if name == "" then
		return nil
	end
	local all, near = {}, {}
	local here = M.Here()
	for _, slot in pairs(M.slots) do
		if slot.giver and plain(slot.giver) == name then
			all[#all + 1] = slot
			if isHere(slot.group, here) then
				near[#near + 1] = slot
			end
		end
	end
	if #all == 1 then
		return all[1]
	end
	return #near == 1 and near[1] or nil
end

-- Whose quest this is, as well as can be told; nil if it is nobody's we know.
function M.SlotFor(id, name, questType)
	local slot = M.slots[M.saved.learned[id]] or M.byId[id] or M.byTitle[plain(name)]
	if slot then
		return slot
	end
	for _, other in pairs(M.slots) do
		if other.starts and string.sub(clean(name), 1, #other.starts) == other.starts then
			return other
		end
		if other.type == "pledge" and questType ~= nil and questType == QUEST_TYPE_UNDAUNTED_PLEDGE then
			return other
		end
	end
end

local function labelOf(slot)
	return slot.label or (slot.kind .. ": " .. slot.giver)
end

-- The guilds in your skills: a name for comparing to { name, rank }, with rank 0 for one not
-- joined; nil if the game will not say.
function M.Lines()
	local lines
	if GetNumSkillLines and GetSkillLineId and GetSkillLineNameById and GetSkillLineDynamicInfo and SKILL_TYPE_GUILD then
		lines = {}
		for i = 1, GetNumSkillLines(SKILL_TYPE_GUILD) do
			local name = clean(GetSkillLineNameById(GetSkillLineId(SKILL_TYPE_GUILD, i)))
			local rank, _, _, discovered = GetSkillLineDynamicInfo(SKILL_TYPE_GUILD, i)
			lines[plain(name)] = { name = name, rank = discovered and rank or 0 }
		end
	end
	return lines
end

-- Why this character cannot have a giver's dailies yet; nil when nothing is known against it.
function M.Locked(slot, lines)
	local need = slot.need
	if not need then
		return nil
	end
	if need.level and GetUnitLevel and GetUnitLevel("player") < need.level then
		return "level " .. need.level
	end
	if need.line and lines then
		local line = lines[plain(need.line)]
		-- The guilds are known by their English names, so in another language they say nothing.
		local readable = (GetCVar and GetCVar("language.2") or "en") == "en"
		if (line and line.rank == 0) or (not line and readable) then
			return "join the " .. need.line
		elseif line and line.rank < (need.rank or 1) then
			return need.line .. " rank " .. need.rank
		end
	end
	local quests = need.quests
	if need.tribute and GetTributeRequiredQuestId then
		quests = { [GetTributeRequiredQuestId()] = "the Tales of Tribute introduction" }
	end
	if quests and HasCompletedQuest then
		local missing
		for id, name in pairs(quests) do
			if HasCompletedQuest(id) then
				return nil
			end
			local own = clean(GetQuestName and GetQuestName(id))
			missing = own ~= "" and own or name
		end
		return "finish " .. missing
	end
end

-- ---- the journal ----

-- The words of an objective without the count the game ends them with, as in "Anchors closed: 1 / 3",
-- and that count as "1/3"; no count where there is only one to do.
local function split(text)
	local words, current, max = string.match(text, "^(.-)[%s:]*(%d+)%s*/%s*(%d+)%s*$")
	if not words or words == "" then
		return text
	end
	return words, tonumber(max) > 1 and current .. "/" .. max or nil
end

-- What a quest in the journal still needs, as rows { text, count }; and how far along it is in a
-- word, as "1/3": the count of the one thing to do, or how many of several things are done.
-- It goes by what the game's own quest tracker shows: the main step, without what is hidden.
function M.Needs(index)
	local needs = {}
	if not (GetJournalQuestStepInfo and GetJournalQuestConditionInfo) then
		return needs
	end
	local step = QUEST_MAIN_STEP_INDEX or 1
	local _, _, stepType, override, conditions = GetJournalQuestStepInfo(index, step)
	if override and override ~= "" then
		local text, count = split(override)
		return { { text = text, count = count } }, count
	end
	local total, done, only = 0, 0, nil
	for condition = 1, conditions or 0 do
		local text, current, max, isFail, isComplete, _, isVisible = GetJournalQuestConditionInfo(index, step, condition)
		if isVisible and not isFail and text and text ~= "" then
			local count = max and max > 1 and current .. "/" .. max or nil
			total, only = total + 1, count
			if isComplete then
				done = done + 1
			else
				needs[#needs + 1] = { text = split(text), count = count }
			end
		end
	end
	if total < 2 then
		return needs, only
	end
	if stepType ~= nil and stepType == QUEST_STEP_TYPE_OR then
		table.insert(needs, 1, { text = "Any one of these:" })
		return needs
	end
	return needs, done .. "/" .. total
end

-- The dailies in the journal: { index, id, name, type, ready, slot, shared, needs, count }
function M.Journal()
	local quests, day = {}, M.Day()
	if not (IsValidQuestIndex and GetJournalQuestId and GetJournalQuestRepeatType and QUEST_REPEAT_DAILY) then
		return quests
	end
	for index = 1, MAX_JOURNAL_QUESTS or 25 do
		if IsValidQuestIndex(index) and GetJournalQuestRepeatType(index) == QUEST_REPEAT_DAILY then
			local id = GetJournalQuestId(index)
			local name = clean(GetJournalQuestName(index))
			local questType = GetJournalQuestType and GetJournalQuestType(index)
			local quest = {
				index = index,
				id = id,
				name = name,
				type = questType,
				ready = GetJournalQuestIsComplete ~= nil and GetJournalQuestIsComplete(index),
				slot = M.SlotFor(id, name, questType),
				shared = day.shared[id] or false,
				needs = {},
			}
			if not quest.ready then
				quest.needs, quest.count = M.Needs(index)
			end
			quests[#quests + 1] = quest
		end
	end
	-- Kept for when one is handed in, as by then it is out of the journal.
	M.seen = {}
	for _, quest in ipairs(quests) do
		M.seen[quest.index] = quest
	end
	return quests
end

-- Someone has offered a quest: who it is can be asked only now. A board is no one, so for that
-- it is the name of the thing last touched.
function M.OnOffered()
	local giver = clean(GetUnitName and GetUnitName("interact"))
	if giver == "" then
		giver = M.touched or ""
	end
	M.heard = { giver = giver }
	M.lastGiver = giver
end

function M.OnAdded(index)
	local quest
	for _, candidate in ipairs(M.Journal()) do
		if candidate.index == index then
			quest = candidate
		end
	end
	local at, heard = now(), M.heard
	M.heard = nil
	if not quest then
		return
	end
	local day = M.Day()
	if heard and heard.ended and at - heard.ended > M.HEARD_S then
		heard = nil
	end
	local offered = M.offers[quest.id]
	M.offers[quest.id] = nil
	if not heard then
		day.shared[quest.id] = offered ~= nil and at - offered <= M.SHARED_S or nil
		return
	end
	day.shared[quest.id] = nil
	local slot = M.GiverSlot(heard.giver)
	if slot then
		M.saved.learned[quest.id] = slot.key
	else
		slot = quest.slot
	end
	-- A festival's givers are gone when it is, and are not worth remembering.
	if not slot and heard.giver ~= "" and quest.type ~= (QUEST_TYPE_HOLIDAY_EVENT or -1) then
		local _, zone = M.Here()
		if zone ~= "" then
			local key = "found." .. plain(zone) .. "." .. plain(heard.giver)
			M.saved.found[key] = { giver = heard.giver, zone = zone }
			M.saved.learned[quest.id] = key
			M.Build()
			slot = M.slots[key]
		end
	end
	if slot then
		day.met[slot.key] = true
	end
end

function M.OnRemoved(completed, index, name, id)
	local seen = M.seen[index]
	if not id or id == 0 then
		id = seen and seen.id
	end
	if not id then
		return
	end
	if seen and seen.id ~= id then
		seen = nil
	end
	local day = M.Day()
	local daily = seen ~= nil
		or (GetQuestRepeatableType ~= nil and QUEST_REPEAT_DAILY ~= nil and GetQuestRepeatableType(id) == QUEST_REPEAT_DAILY)
	if completed and daily then
		local slot
		if not day.shared[id] then
			slot = M.SlotFor(id, name, GetQuestType and GetQuestType(id) or seen and seen.type)
		end
		day.done[id] = { at = now(), name = clean(name), slot = slot and slot.key or nil }
	end
	day.shared[id] = nil
end

-- ---- what else can be done once a day ----

-- Not quests and from no giver, so they are kept apart from the groups, though shown as one.
M.ONCE = { key = "once", name = "Once a day", show = "always" }

-- The day's challenges: { text, kind, count }.
local function challenges()
	local out = {}
	if not (GetNumTimedActivities and GetTimedActivityName and GetTimedActivityType and TIMED_ACTIVITY_TYPE_DAILY)
		or (IsTimedActivitySystemAvailable and not IsTimedActivitySystemAvailable())
	then
		return out
	end
	for i = 1, GetNumTimedActivities() do
		local name = clean(GetTimedActivityName(i))
		local ends = GetTimedActivityEndTimeS and GetTimedActivityEndTimeS(i) or 0
		if GetTimedActivityType(i) == TIMED_ACTIVITY_TYPE_DAILY and name ~= "" and (ends <= 0 or ends > now()) then
			local current, most = GetTimedActivityProgress(i), GetTimedActivityMaxProgress(i)
			local claimed, claims = GetTimedActivityNumTimesClaimed(i), GetTimedActivityTotalNumTimesClaimable(i)
			if claims <= 0 or claims >= M.ENDLESS then
				claims = 1
			end
			if claimed >= claims then
				out[#out + 1] = { text = name .. " - done", kind = "done" }
			elseif current >= most then
				out[#out + 1] = { text = name .. " - claim", kind = "ready" }
			else
				out[#out + 1] = { text = name, kind = "todo", count = current .. "/" .. most }
			end
		end
	end
	return out
end

-- What there is today, as rows: { text, kind, count }. Anything the game will not say is left out.
-- The second is the day's challenges, which the small list has on one line.
function M.Once()
	local rows = {}
	if GetRidingStats and GetTimeUntilCanBeTrained then
		local bags, mostBags, stamina, mostStamina, speed, mostSpeed = GetRidingStats()
		if bags < mostBags or stamina < mostStamina or speed < mostSpeed then
			local wait = GetTimeUntilCanBeTrained() or 0
			rows[#rows + 1] = wait <= 0 and { text = "Riding lesson", kind = "todo" }
				or { text = "Riding lesson - in " .. M.Clock(wait / 1000), kind = "done" }
		end
	end
	if IsActivityEligibleForDailyReward and LFG_ACTIVITY_DUNGEON then
		if GetUnitLevel and GetUnitLevel("player") < M.FINDER_LEVEL then
			rows[#rows + 1] = { text = "Random dungeon - needs level " .. M.FINDER_LEVEL, kind = "locked" }
		else
			rows[#rows + 1] = IsActivityEligibleForDailyReward(LFG_ACTIVITY_DUNGEON) and { text = "Random dungeon", kind = "todo" }
				or { text = "Random dungeon - done", kind = "done" }
		end
	end
	if GetDailyLoginClaimableRewardIndex then
		rows[#rows + 1] = GetDailyLoginClaimableRewardIndex() and { text = "Login reward", kind = "todo" }
			or { text = "Login reward - done", kind = "done" }
	end
	return rows, challenges()
end

-- ---- what to show ----

-- How every giver stands: slot key to { kind, text }, with kind one of todo, doing, ready, done
-- or locked, and text saying so; the dailies in the journal; and how many are done today.
function M.Standing()
	local day, lines = M.Day(), M.Lines()
	local standing, journal, count = {}, M.Journal(), 0
	for key, slot in pairs(M.slots) do
		-- One who has given this character a quest before can again, whatever the list thinks.
		local why = not day.met[key] and M.Locked(slot, lines) or nil
		standing[key] = why and { kind = "locked", text = why } or { kind = "todo" }
	end
	for _, done in pairs(day.done) do
		count = count + 1
		if done.slot and standing[done.slot] then
			standing[done.slot] = { kind = "done", text = "done" }
		end
	end
	for _, quest in ipairs(journal) do
		if quest.slot and not quest.shared then
			standing[quest.slot.key] = quest.ready and { kind = "ready", text = "hand in" } or { kind = "doing", text = "in your journal" }
		end
	end
	return standing, journal, count
end

function M.ShowMode(group)
	return M.saved.show[group.key] or group.show or "near"
end

local function questRow(quest)
	if quest.ready then
		return { text = quest.name .. " - hand in", kind = "ready" }
	end
	return { text = quest.name, kind = "doing", count = quest.count }
end

-- What else there is to do once a day, for the window on the screen.
local function addOnce(rows)
	local once, tasks = M.Once()
	local done, claim = 0, false
	for _, task in ipairs(tasks) do
		done = done + (task.kind == "done" and 1 or 0)
		claim = claim or task.kind == "ready"
	end
	if done < #tasks then
		once[#once + 1] = {
			text = "Daily challenges" .. (claim and " - claim" or ""),
			kind = claim and "ready" or "todo",
			count = done .. "/" .. #tasks,
		}
	end
	local first = true
	for _, row in ipairs(once) do
		if row.kind == "todo" or row.kind == "ready" then
			if first then
				rows[#rows + 1] = { text = M.ONCE.name, kind = "group" }
				first = false
			end
			rows[#rows + 1] = row
		end
	end
end

-- The rows of the window on the screen: { text, kind, count }, with the count at the right.
function M.Rows(standing, journal)
	local rows = {}
	for _, quest in ipairs(journal) do
		rows[#rows + 1] = questRow(quest)
	end
	-- What is where you are comes first, as that is what you can do now: the rest can be many.
	local here = M.Here()
	for _, near in ipairs({ true, false }) do
		if not near and M.ShowMode(M.ONCE) ~= "never" then
			addOnce(rows)
		end
		for _, group in ipairs(M.groups) do
			local mode, first = M.ShowMode(group), true
			if isHere(group, here) == near and (mode == "always" or (mode == "near" and near)) and not M.Unowned(group) then
				for _, slot in ipairs(group.slots) do
					if standing[slot.key].kind == "todo" then
						if first then
							rows[#rows + 1] = { text = group.name, kind = "group" }
							first = false
						end
						rows[#rows + 1] = { text = labelOf(slot), kind = "todo" }
					end
				end
			end
		end
	end
	return rows
end

local STILL_TO_DO = { todo = true, doing = true, ready = true }

-- The rows of the full list: what is in the journal and needs doing, then every giver. With `left`
-- it has only those with something still to do.
function M.AllRows(standing, journal, left)
	local rows = {}
	if #journal > 0 then
		rows[1] = { text = "In your journal", kind = "group" }
	end
	for _, quest in ipairs(journal) do
		-- How far along it is can be seen from what it needs.
		rows[#rows + 1] = { text = questRow(quest).text, kind = questRow(quest).kind }
		for _, need in ipairs(quest.needs) do
			rows[#rows + 1] = { text = need.text, count = need.count, kind = "step", indent = M.INDENT }
		end
	end
	local once, tasks = M.Once()
	for _, task in ipairs(tasks) do
		once[#once + 1] = task
	end
	local onceDone, onceRows = 0, {}
	for _, row in ipairs(once) do
		onceDone = onceDone + (row.kind == "done" and 1 or 0)
		if not left or STILL_TO_DO[row.kind] then
			onceRows[#onceRows + 1] = row
		end
	end
	if #onceRows > 0 then
		rows[#rows + 1] = { text = M.ONCE.name .. " " .. onceDone .. "/" .. #once, kind = "group" }
	end
	for _, row in ipairs(onceRows) do
		rows[#rows + 1] = row
	end
	for _, group in ipairs(M.groups) do
		if not M.Unowned(group) then
			local heading = { kind = "group" }
			local done, listed = 0, { heading }
			for _, slot in ipairs(group.slots) do
				local how = standing[slot.key]
				local text = labelOf(slot)
				if how.text then
					text = text .. " - " .. how.text
				elseif slot.hint then
					text = text .. " (" .. slot.hint .. ")"
				end
				done = done + (how.kind == "done" and 1 or 0)
				if not left or STILL_TO_DO[how.kind] then
					listed[#listed + 1] = { text = text, kind = how.kind }
				end
			end
			heading.text = group.name .. " " .. done .. "/" .. #group.slots
			for _, row in ipairs(#listed > 1 and listed or {}) do
				rows[#rows + 1] = row
			end
		elseif not left then
			rows[#rows + 1] = { text = group.name .. " - not owned", kind = "locked" }
		end
	end
	if left then
		if #rows == 0 then
			rows[1] = { text = "Nothing left to do today", kind = "done" }
		end
		return rows
	end
	local others = {}
	for _, done in pairs(M.Day().done) do
		if not (done.slot and standing[done.slot]) then
			others[#others + 1] = done.name
		end
	end
	if #others > 0 then
		table.sort(others)
		rows[#rows + 1] = { text = "Others done today", kind = "group" }
		for _, name in ipairs(others) do
			rows[#rows + 1] = { text = name .. " - done", kind = "done" }
		end
	end
	return rows
end

-- ---- drawing ----

local function paint(control, colour)
	control:SetColor(colour[1], colour[2], colour[3], colour[4])
end

local function label(name, window)
	local l = M.labels[name]
	if not l then
		l = WINDOW_MANAGER:CreateControl(NAME .. name, window, CT_LABEL)
		l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
		if l.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
			l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
		end
		if l.SetMaxLineCount then
			l:SetMaxLineCount(1)
		end
		M.labels[name] = l
	end
	return l
end

local function write(name, window, font, colour, text, x, y, width, height, align)
	local l = label(name, window)
	l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
	l:SetDrawLevel(2)
	l:SetFont(font)
	l:ClearAnchors()
	l:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
	l:SetDimensions(width, height)
	l:SetText(text)
	paint(l, colour)
	l:SetHidden(false)
end

local function block(name, window, level, colour, width, height)
	local t = M.labels[name]
	if not t then
		t = WINDOW_MANAGER:CreateControl(NAME .. name, window, CT_TEXTURE)
		M.labels[name] = t
	end
	t:SetDrawLevel(level)
	t:ClearAnchors()
	t:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
	t:SetDimensions(width, height)
	paint(t, colour)
end

local function hide(name)
	if M.labels[name] then
		M.labels[name]:SetHidden(true)
	end
end

-- One row of either list. The count has a place of its own at the right, so a long name is cut
-- short before it and not instead of it.
local function writeRow(list, i, window, size, row, x, y, width, height)
	local count = row.count
	local room = count and math.ceil(#count * size * 0.6) or 0
	local colour, indent = M.COLOURS[row.kind], row.indent or 0
	local font = list == "Cell" and row.kind == "group" and M.BOLD_FONTS[size] or M.FONTS[size]
	write(list .. i, window, font, colour, row.text, x + indent, y, width - indent - room, height)
	if count then
		write(list .. "Count" .. i, window, font, colour, count, x + width - room, y, room, height, TEXT_ALIGN_RIGHT)
	else
		hide(list .. "Count" .. i)
	end
end

local function hideFrom(list, i)
	while M.labels[list .. i] do
		hide(list .. i)
		hide(list .. "Count" .. i)
		i = i + 1
	end
end

-- The window on the screen: the heading, how the day stands, and the rows.
function M:Draw(rows, status)
	local saved = self.saved
	local shown = rows
	if #rows > M.MAX_ROWS then
		shown = {}
		for i = 1, M.MAX_ROWS - 1 do
			shown[i] = rows[i]
		end
		shown[M.MAX_ROWS] = { text = "+" .. (#rows - (M.MAX_ROWS - 1)) .. " more", kind = "more" }
	end
	local rowHeight = saved.size + M.ROW_GAP
	local height = M.PAD * 2 + (#shown + 1) * rowHeight
	saved.x = clamp(saved.x, 0, math.max(0, GuiRoot:GetWidth() - saved.width))
	saved.y = clamp(saved.y, 0, math.max(0, GuiRoot:GetHeight() - height))
	local window = self.window
	window:ClearAnchors()
	window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, saved.x, saved.y)
	window:SetDimensions(saved.width, height)
	block("Back", window, 0, M.COLOURS.back, saved.width, height)
	block("Stripe", window, 1, M.COLOURS.stripe, M.STRIPE, height)

	local left = M.STRIPE + M.PAD
	local inside = saved.width - left - M.PAD
	local half = math.floor(inside * 0.4)
	write("Heading", window, M.BOLD_FONTS[saved.size], M.COLOURS.heading, "Dailies", left, M.PAD, half, rowHeight)
	write("Status", window, M.FONTS[saved.size], M.COLOURS.heading, status, left + half, M.PAD, inside - half, rowHeight, TEXT_ALIGN_RIGHT)
	for i, row in ipairs(shown) do
		writeRow("Row", i, window, saved.size, row, left, M.PAD + i * rowHeight, inside, rowHeight)
	end
	hideFrom("Row", #shown + 1)
end

-- The full list, in as many columns as it takes, in the middle of the screen; opened from the
-- main menu, in the middle of what is above the game's strip of buttons.
function M:DrawBoard(rows, status)
	local screenWidth, screenHeight = GuiRoot:GetWidth(), GuiRoot:GetHeight() - (self.onScreen and M.STRIP or 0)
	local tall = math.max(5, math.floor((screenHeight - 2 * (M.EDGE + M.PAD)) / M.CELL_HEIGHT) - 1)
	-- Where each goes. A heading is not left by itself at the foot of a column.
	local places, at = {}, 0
	for i, row in ipairs(rows) do
		if row.kind == "group" and at % tall == tall - 1 then
			at = at + 1
		end
		places[i] = at
		at = at + 1
	end
	local columns = math.max(1, math.ceil(at / tall))
	local cell = math.min(M.CELL_WIDTH, math.floor((screenWidth - 2 * (M.EDGE + M.PAD)) / columns))
	local width = columns * cell + 2 * M.PAD
	local height = (math.min(tall, at) + 1) * M.CELL_HEIGHT + 2 * M.PAD
	local board = self.board
	board:ClearAnchors()
	board:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, math.floor((screenWidth - width) / 2), math.floor((screenHeight - height) / 2))
	board:SetDimensions(width, height)
	block("BoardBack", board, 0, M.COLOURS.board, width, height)
	local half = math.floor((width - 2 * M.PAD) / 2)
	write("BoardHeading", board, M.BOLD_FONTS[18], M.COLOURS.heading, self.saved.todo and "Still to do" or "All dailies", M.PAD, M.PAD, half, M.CELL_HEIGHT)
	write("BoardStatus", board, M.FONTS[18], M.COLOURS.heading, status, M.PAD + half, M.PAD, half, M.CELL_HEIGHT, TEXT_ALIGN_RIGHT)
	for i, row in ipairs(rows) do
		local column, line = math.floor(places[i] / tall), places[i] % tall
		writeRow("Cell", i, board, 18, row, M.PAD + column * cell, M.PAD + (line + 1) * M.CELL_HEIGHT, cell - 3 * M.PAD, M.CELL_HEIGHT)
	end
	hideFrom("Cell", #rows + 1)
end

-- Whether you are in a dungeon. The game means delves, public dungeons and trials by that as well,
-- and may mean houses, which are not.
function M.InDungeon()
	return IsUnitInDungeon ~= nil and IsUnitInDungeon("player")
		and not (GetCurrentZoneHouseId and (GetCurrentZoneHouseId() or 0) ~= 0)
end

-- Shown with the HUD when there is something to do, not under the full list, and not in a fight
-- or a dungeon unless that is switched off; and for a few seconds after a setting changes, so it can be placed
-- from a menu.
function M:Refresh()
	if not self.window then
		return
	end
	local wanted = self.hud and self.rows > 0 and not self.boardOpen and not (self.saved.combat and self.inCombat)
		and not (self.saved.dungeon and M.InDungeon())
	self.window:SetHidden(not (wanted or self.previewing))
	self.board:SetHidden(not self.boardOpen)
end

-- Looks at the day and the journal again and redraws.
function M:Update()
	if not self.window then
		return
	end
	local left = M.Turn()
	local standing, journal, count = M.Standing()
	local status = count .. " done, " .. M.Clock(left)
	local rows = M.Rows(standing, journal)
	self.rows = #rows
	if #rows == 0 then
		rows = { { text = "Nothing to do here", kind = "done" } } -- seen only while it is being placed
	end
	self:Draw(rows, status)
	if self.boardOpen then
		self:DrawBoard(M.AllRows(standing, journal, self.saved.todo), status)
	end
	self:Refresh()
end

-- Something changed: look again in a moment. Many changes at once make one look.
function M:Wake()
	if self.scanPending then
		return
	end
	self.scanPending = true
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Scan", M.SCAN_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scan")
		M.scanPending = false
		M:Update()
	end)
end

-- Opens the full list, or puts it away. It goes by itself after a while, unless it was opened
-- from the menu.
function M:Board(open)
	self.boardOpen = open
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Board")
	if open then
		if not self.onScreen then
			EVENT_MANAGER:RegisterForUpdate(NAME .. "Board", M.BOARD_MS, function()
				M:Board(false)
			end)
		end
		self:Update()
	else
		self:Refresh()
	end
end

-- Has the full list show only what is still to do, or everything.
function M:OnlyLeft(only)
	self.saved.todo = only
	self:Update()
	if self.onScreen then
		KEYBIND_STRIP:UpdateKeybindButtonGroup(self.buttons)
	end
end

function M:Preview()
	self.previewing = true
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Preview", M.PREVIEW_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
		M.previewing = false
		M:Refresh()
	end)
end

-- After any change to the settings: redraw it and show it for a moment.
function M:Changed()
	M.Limit(self.saved)
	self:Preview()
	self:Update()
end

function M:Reset()
	for key, usual in pairs(M.DEFAULTS) do
		self.saved[key] = usual
	end
	self.saved.show = {}
	self:Changed()
end

-- ---- looking into it ----

-- What the game reports, for when the list looks wrong. It changes nothing.
function M.Look()
	local out, day = {}, M.Day()
	local _, here = M.Here()
	local left = M.Turn()
	local _, from = M.NextReset(now())
	out[1] = "Zone: " .. here .. ". Level " .. tostring(GetUnitLevel and GetUnitLevel("player") or "?")
		.. ". In a dungeon: " .. (M.InDungeon() and "yes" or "no") .. ". The day ends in " .. M.Clock(left) .. ", from " .. from .. "."
	local guilds = {}
	for _, line in pairs(M.Lines() or {}) do
		guilds[#guilds + 1] = line.name .. " " .. line.rank
	end
	table.sort(guilds)
	out[#out + 1] = "Guilds (0 is not joined): " .. table.concat(guilds, ", ")
	local lost = {}
	for _, group in ipairs(M.GROUPS) do
		if group.zones and not M.Zones()[plain(group.zones[1])] then
			lost[#lost + 1] = group.zones[1]
		end
	end
	if #lost > 0 then
		out[#out + 1] = "Zones the game has no such name for: " .. table.concat(lost, ", ")
	end
	out[#out + 1] = M.inMenu and "Main menu: Dailies is in it." or "Main menu: no entry, as the game's menu is not as expected."
	local once, tasks = M.Once()
	local said = {}
	for _, list in ipairs({ once, tasks }) do
		for _, row in ipairs(list) do
			said[#said + 1] = row.text .. (row.count and " " .. row.count or "")
		end
	end
	out[#out + 1] = "Once a day: " .. (#said > 0 and table.concat(said, ", ") or "the game says nothing") .. "."
	out[#out + 1] = "Last quest giver heard: " .. tostring(M.lastGiver)
	for _, quest in ipairs(M.Journal()) do
		out[#out + 1] = quest.id .. " " .. quest.name .. ": " .. (quest.slot and quest.slot.key or "not in the list")
			.. ", type " .. tostring(quest.type) .. (quest.ready and ", to hand in" or "") .. (quest.shared and ", shared" or "")
	end
	for id, done in pairs(day.done) do
		local finished = HasCompletedQuest and HasCompletedQuest(id)
		out[#out + 1] = id .. " " .. done.name .. ": done today, the game says finished " .. (finished and "yes" or "no")
			.. (done.slot and ", " .. done.slot or "")
	end
	return out
end

-- Walks every quest the game has, a few at a time, and says which dailies are not in the list:
-- how many for each zone, or their names for the zones asked for.
function M.Walk(wanted)
	if not (GetQuestRepeatableType and GetQuestName and QUEST_REPEAT_DAILY) then
		say("DailiesTracker: this game will not say which quests are dailies.")
		return
	end
	say("DailiesTracker: looking through the game's quests...")
	wanted = plain(wanted)
	local id, total, zones = 0, 0, {}
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Walk")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Walk", 20, function()
		for _ = 1, M.WALK do
			id = id + 1
			if GetQuestRepeatableType(id) == QUEST_REPEAT_DAILY then
				total = total + 1
				local name = clean(GetQuestName(id))
				local questType = GetQuestType and GetQuestType(id)
				if questType ~= (QUEST_TYPE_HOLIDAY_EVENT or -1) and not M.SlotFor(id, name, questType) then
					local zone = clean(GetQuestZoneId and GetZoneNameById and GetZoneNameById(GetQuestZoneId(id)))
					zone = zone ~= "" and zone or "No zone"
					zones[zone] = zones[zone] or {}
					table.insert(zones[zone], id .. " " .. name)
				end
			end
		end
		if id < M.LAST_QUEST then
			return
		end
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Walk")
		say("DailiesTracker: the game has " .. total .. " dailies. Those not in the list:")
		local names = {}
		for zone in pairs(zones) do
			names[#names + 1] = zone
		end
		table.sort(names)
		for _, zone in ipairs(names) do
			if wanted == "" then
				say(zone .. ": " .. #zones[zone])
			elseif string.find(plain(zone), wanted, 1, true) then
				for _, quest in ipairs(zones[zone]) do
					say(quest)
				end
			end
		end
	end)
end

-- ---- chat ----

local HELP = "DailiesTracker: /dt all (the full list, or put it away); /dt todo (only what is left in it, or everything); /dt show <group> always, near or never; "
	.. "/dt left, right, up or down (add a number for how far); /dt size 18, 22 or 27; /dt width 240-500; "
	.. "/dt combat (hide in a fight, or not); /dt dungeon (hide in dungeons, delves and trials, or not); /dt look (what the game reports); /dt scan (dailies not in the list); /dt reset"

local MOVES = {
	left = { -1, 0 },
	l = { -1, 0 },
	right = { 1, 0 },
	r = { 1, 0 },
	up = { 0, -1 },
	u = { 0, -1 },
	down = { 0, 1 },
	d = { 0, 1 },
}

local function setShow(which, mode)
	local keys, wanted = {}, plain(which)
	for i = 0, #M.groups do
		local group = i == 0 and M.ONCE or M.groups[i]
		if M.SHOW_NAMES[mode] and (plain(group.key) == wanted or plain(group.name) == wanted) then
			M.saved.show[group.key] = mode
			M:Changed()
			return
		end
		keys[#keys + 1] = group.key
	end
	say("DailiesTracker: /dt show <group> always, near or never. The groups: " .. table.concat(keys, ", "))
end

function M.Command(text)
	text = string.lower(text or "")
	local word, number = string.match(text, "^%s*(%a+)%s*(%-?%d*)")
	local amount = tonumber(number)
	local saved = M.saved
	if MOVES[word] then
		local step = amount or M.STEP
		saved.x = saved.x + MOVES[word][1] * step
		saved.y = saved.y + MOVES[word][2] * step
		M:Changed()
	elseif word == "all" then
		M:Board(not M.boardOpen)
	elseif word == "todo" then
		M:OnlyLeft(not saved.todo)
		say(saved.todo and "DailiesTracker: the full list has only what is still to do." or "DailiesTracker: the full list has everything.")
	elseif word == "show" then
		local which, mode = string.match(text, "^%s*show%s+(.-)%s+(%a+)%s*$")
		setShow(which, mode)
	elseif (word == "size" or word == "s") and amount then
		saved.size = amount
		M:Changed()
	elseif (word == "width" or word == "w") and amount then
		saved.width = amount
		M:Changed()
	elseif word == "combat" then
		saved.combat = not saved.combat
		M:Changed()
		say(saved.combat and "DailiesTracker: hidden in a fight." or "DailiesTracker: shown in a fight too.")
	elseif word == "dungeon" then
		saved.dungeon = not saved.dungeon
		M:Changed()
		say(saved.dungeon and "DailiesTracker: hidden in dungeons, delves and trials." or "DailiesTracker: shown in dungeons too.")
	elseif word == "look" then
		for _, line in ipairs(M.Look()) do
			say(line)
		end
	elseif word == "scan" then
		M.Walk(string.match(text, "^%s*scan%s*(.-)%s*$"))
	elseif word == "reset" then
		M:Reset()
	else
		say(HELP)
	end
end

-- ---- the settings menu, when the settings library is installed ----

local function addSettings()
	local lib = LibHarvensAddonSettings
	local panel = lib and lib:AddAddon(NAME)
	if not panel then
		return
	end
	local function slider(text, tooltip, key, low, high, step)
		return {
			type = lib.ST_SLIDER,
			label = text,
			tooltip = tooltip,
			min = low,
			max = high,
			step = step,
			format = "%d",
			unit = "",
			default = M.DEFAULTS[key],
			getFunction = function()
				return M.saved[key]
			end,
			setFunction = function(value)
				M.saved[key] = value
				M:Changed()
			end,
		}
	end
	-- A choice by name: `names` is value to name, `order` the values in order.
	local function choice(text, tooltip, order, names, usual, get, set)
		local items = {}
		for _, value in ipairs(order) do
			items[#items + 1] = { name = names[value], data = value }
		end
		return {
			type = lib.ST_DROPDOWN,
			label = text,
			tooltip = tooltip,
			items = items,
			default = names[usual],
			getFunction = function()
				return names[get()]
			end,
			setFunction = function(_, name, item)
				local value = item and item.data
				for _, candidate in ipairs(items) do
					if not value and candidate.name == name then
						value = candidate.data
					end
				end
				set(value or usual)
				M:Changed()
			end,
		}
	end
	local wide = math.floor((GuiRoot:GetWidth() - M.MIN_WIDTH) / 10) * 10
	local high = math.floor((GuiRoot:GetHeight() - 60) / 10) * 10
	local settings = {
		{
			type = lib.ST_BUTTON,
			label = "Full list",
			buttonText = "Show or hide",
			tooltip = "Every quest giver: done, in your journal, still to do, or why it is locked. It goes away by itself after a minute. It is also in the main menu, as Dailies.",
			clickHandler = function()
				M:Board(not M.boardOpen)
			end,
		},
		{
			type = lib.ST_CHECKBOX,
			label = "Full list: only what is left",
			tooltip = "Leave out of the full list what is done, locked or not owned.",
			default = M.DEFAULTS.todo,
			getFunction = function()
				return M.saved.todo
			end,
			setFunction = function(value)
				M:OnlyLeft(value and true or false)
			end,
		},
		slider("Left and right", "How far from the left edge of the screen. The list shows for a few seconds as you move it.", "x", 0, wide, 10),
		slider("Up and down", "How far from the top of the screen.", "y", 0, high, 10),
		slider("Width", "How wide the list is. A name too long for it is cut short.", "width", M.MIN_WIDTH, M.MAX_WIDTH, 20),
		choice("Text size", "How big the writing is.", M.SIZES, M.SIZE_NAMES, M.DEFAULTS.size, function()
			return M.saved.size
		end, function(value)
			M.saved.size = value
		end),
		{
			type = lib.ST_CHECKBOX,
			label = "Hide in combat",
			tooltip = "Keep the list out of the way while you are in a fight.",
			default = M.DEFAULTS.combat,
			getFunction = function()
				return M.saved.combat
			end,
			setFunction = function(value)
				M.saved.combat = value and true or false
				M:Changed()
			end,
		},
		{
			type = lib.ST_CHECKBOX,
			label = "Hide in dungeons",
			tooltip = "Keep the list out of the way in dungeons, public dungeons, delves and trials.",
			default = M.DEFAULTS.dungeon,
			getFunction = function()
				return M.saved.dungeon
			end,
			setFunction = function(value)
				M.saved.dungeon = value and true or false
				M:Changed()
			end,
		},
		{
			type = lib.ST_BUTTON,
			label = "Put it back",
			buttonText = "Put it back",
			tooltip = "Everything here as it was to begin with. What you have done today is kept.",
			clickHandler = function()
				M:Reset()
			end,
		},
	}
	for i = 0, #M.groups do
		local group = i == 0 and M.ONCE or M.groups[i]
		settings[#settings + 1] = choice(
			group.name,
			"When the list on the screen has these. What is in your journal is always there.",
			group.zones and { "always", "near", "never" } or { "always", "never" },
			M.SHOW_NAMES,
			group.show or "near",
			function()
				return M.ShowMode(group)
			end,
			function(value)
				M.saved.show[group.key] = value
			end
		)
	end
	panel:AddSettings(settings)
end

-- ---- the main menu ----

-- The full list as a screen of the game's own, opened from an entry in the main menu and closed
-- with the back button. The game fills its menu anew from this table each time it opens, so the
-- entry has only to be put there once. Where the game has no such menu there is no entry, and the
-- list is still to be had from the settings and from chat.
local SCREEN = NAME .. "Screen"

local function addToMenu()
	if not (ZO_MENU_ENTRIES and ZO_GamepadEntryData and ZO_Scene and SCENE_MANAGER and KEYBIND_STRIP and FRAGMENT_GROUP) then
		return false
	end
	M.buttons = {
		alignment = KEYBIND_STRIP_ALIGN_LEFT,
		{
			name = GetString and SI_GAMEPAD_BACK_OPTION and GetString(SI_GAMEPAD_BACK_OPTION) or "Back",
			keybind = "UI_SHORTCUT_NEGATIVE",
			callback = function()
				SCENE_MANAGER:HideCurrentScene()
			end,
		},
		{
			name = function()
				return M.saved.todo and "Everything" or "Still to do"
			end,
			keybind = "UI_SHORTCUT_SECONDARY",
			callback = function()
				M:OnlyLeft(not M.saved.todo)
			end,
		},
	}
	local screen = ZO_Scene:New(SCREEN, SCENE_MANAGER)
	screen:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
	if MINIMIZE_CHAT_FRAGMENT then
		screen:AddFragment(MINIMIZE_CHAT_FRAGMENT)
	end
	screen:RegisterCallback("StateChange", function(_, newState)
		local open = newState == SCENE_SHOWN or newState == SCENE_SHOWING
		if open == M.onScreen then
			return
		end
		M.onScreen = open
		M:Board(open)
		if open then
			KEYBIND_STRIP:AddKeybindButtonGroup(M.buttons)
		else
			KEYBIND_STRIP:RemoveKeybindButtonGroup(M.buttons)
		end
	end)

	local icon = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_quests.dds"
	local entry = ZO_GamepadEntryData:New("Dailies", icon)
	entry:SetIconTintOnSelection(true)
	entry:SetIconDisabledTintOnSelection(true)
	entry.id = NAME
	entry.data = { name = "Dailies", icon = icon, scene = SCREEN }
	local place = #ZO_MENU_ENTRIES + 1
	for i, other in ipairs(ZO_MENU_ENTRIES) do
		if ZO_MENU_MAIN_ENTRIES and other.id == ZO_MENU_MAIN_ENTRIES.JOURNAL then
			place = i + 1
		end
	end
	table.insert(ZO_MENU_ENTRIES, place, entry)
	return true
end

-- ---- start ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

local function watchScene(scene, key)
	if not scene then
		return
	end
	scene:RegisterCallback("StateChange", function(_, newState)
		M.scenes[key] = newState == SCENE_SHOWN or newState == SCENE_SHOWING
		M.hud = M.scenes.hud or M.scenes.hudui or false
		M:Refresh()
	end)
end

local function makeWindow(name)
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. name)
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	window:SetHidden(true)
	return window
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	DailiesTrackerSaved = M.Sane(DailiesTrackerSaved)
	M.saved = DailiesTrackerSaved
	M.labels, M.rows, M.seen, M.offers = {}, 0, {}, {}
	M.onScreen = false
	M.Build()
	M.window, M.board = makeWindow("Window"), makeWindow("Board")

	-- Without the HUD's scenes to follow, it is simply there whenever there is something to do.
	M.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
	M.hud = (not HUD_SCENE and not HUD_UI_SCENE) or M.scenes.hud or M.scenes.hudui
	watchScene(HUD_SCENE, "hud")
	watchScene(HUD_UI_SCENE, "hudui")
	M.inCombat = IsUnitInCombat ~= nil and IsUnitInCombat("player") or false

	M:Update()

	local function on(event, act)
		if event then
			EVENT_MANAGER:RegisterForEvent(NAME, event, act)
		end
	end
	local function wake()
		M:Wake()
	end
	on(EVENT_QUEST_ADVANCED, wake)
	on(EVENT_QUEST_LIST_UPDATED, wake)
	on(EVENT_QUEST_CONDITION_COUNTER_CHANGED, wake)
	on(EVENT_QUEST_CONDITION_OVERRIDE_TEXT_CHANGED, wake)
	on(EVENT_SKILL_LINE_ADDED, wake)
	on(EVENT_SKILL_RANK_UPDATE, wake)
	on(EVENT_LEVEL_UPDATE, wake)
	on(EVENT_RIDING_SKILL_IMPROVEMENT, wake)
	on(EVENT_ACTIVITY_FINDER_COOLDOWNS_UPDATE, wake)
	on(EVENT_DAILY_LOGIN_REWARDS_UPDATED, wake)
	on(EVENT_DAILY_LOGIN_REWARDS_CLAIMED, wake)
	on(EVENT_TIMED_ACTIVITIES_UPDATED, wake)
	on(EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED, wake)
	on(EVENT_TIMED_ACTIVITY_SYSTEM_STATUS_UPDATED, wake)
	on(EVENT_ZONE_CHANGED, wake)
	on(EVENT_CLIENT_INTERACT_RESULT, function(_, _, name)
		M.touched = clean(name)
	end)
	on(EVENT_QUEST_OFFERED, M.OnOffered)
	on(EVENT_CHATTER_END, function()
		if M.heard then
			M.heard.ended = now()
		end
	end)
	on(EVENT_QUEST_SHARED, function(_, id)
		M.offers[id] = now()
	end)
	on(EVENT_QUEST_ADDED, function(_, index)
		M.OnAdded(index)
		M:Wake()
	end)
	on(EVENT_QUEST_REMOVED, function(_, completed, index, name, _, _, id)
		M.OnRemoved(completed, index, name, id)
		M:Wake()
	end)
	on(EVENT_PLAYER_ACTIVATED, function()
		if HUD_SCENE or HUD_UI_SCENE then
			M.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
			M.hud = M.scenes.hud or M.scenes.hudui
		end
		M:Wake()
	end)
	on(EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		M.inCombat = inCombat
		-- Opened from the menu it stays, as the game's own screens do: there is nothing behind it.
		if inCombat and M.boardOpen and not M.onScreen then
			M:Board(false)
		end
		M:Refresh()
	end)
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Tick", M.TICK_MS, function()
		M:Update()
	end)

	SLASH_COMMANDS["/dailiestracker"] = M.Command
	SLASH_COMMANDS["/dt"] = M.Command
	addSettings()
	M.inMenu = addToMenu()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
