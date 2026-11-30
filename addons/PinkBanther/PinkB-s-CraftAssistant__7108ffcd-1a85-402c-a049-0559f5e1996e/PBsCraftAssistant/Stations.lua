-- The colour of a crafting station's name on the HUD.
--
-- What the player sees beside the reticle when looking at a station is the client's own interaction prompt: the label
-- ZO_ReticleContainerInteractContext. While a daily writ of that station's craft is in the journal, the name is drawn
--   red     the writ still has something to craft (or to acquire)
--   green   everything is made, the goods are not handed in yet
-- and in its own colour otherwise.
--
-- No hook: the client writes the label's text every frame and never its colour, so the colour set here stays. (Lazy
-- Writ Crafter replaces the label's SetText; a client function that runs add-on code on every frame is what a console
-- does not forgive.) The prompt has no "target changed" event, so a small check (a hidden flag and a text) runs
-- POLL_MS apart, and ONLY while a daily writ is in the journal; with none it is not registered at all.
--
-- Which station a name belongs to: the game's own station names (below), and names learned when a station opens (a
-- station in a house carries its set's name; any language that is not listed). Which craft a writ belongs to: a
-- word in its name, the item lines, or what was seen for that quest id before (once everything is made, the item lines
-- may be gone and only "deliver" is left).

local A = PBS_CRAFT_ASSIST
local em = EVENT_MANAGER

local POLL_MS = 50
local POLL_NAME = A.name .. "_stations"
local MAX_NAMES = 60 -- learned station names kept
local MAX_QUESTS = 120 -- learned quest ids kept
local RED = { 1, 0.27, 0.27 }
local GREEN = { 0.3, 1, 0.35 }
A.STATION_RED, A.STATION_GREEN = RED, GREEN

-- the game's station names -> option key
A.STATION_NAMES = {
	["Blacksmithing Station"] = "bs", ["Clothing Station"] = "cl", ["Woodworking Station"] = "ww",
	["Jewelry Crafting Station"] = "jw", ["Enchanting Table"] = "en", ["Alchemy Station"] = "al", ["Cooking Fire"] = "pr",
	["鍛冶台"] = "bs", ["仕立台"] = "cl", ["木工台"] = "ww", ["宝飾台"] = "jw", ["付呪台"] = "en", ["錬金台"] = "al",
	["調理用の火"] = "pr",
	["Schmiedestelle"] = "bs", ["Schneidertisch"] = "cl", ["Schreinerbank"] = "ww", ["Schmuckhandwerkstisch"] = "jw",
	["Verzauberungstisch"] = "en", ["Alchemietisch"] = "al", ["Feuerstelle"] = "pr",
	["Atelier de forge"] = "bs", ["Atelier de couture"] = "cl", ["Atelier de travail du bois"] = "ww",
	["Atelier de joaillerie"] = "jw", ["Table d'enchantement"] = "en", ["Établi d'alchimie"] = "al", ["Feu de cuisine"] = "pr",
	["Taller de herrería"] = "bs", ["Taller de sastrería"] = "cl", ["Taller de carpintería"] = "ww",
	["Taller de joyería"] = "jw", ["Mesa de encantamientos"] = "en", ["Estación de alquimia"] = "al", ["Fogón"] = "pr",
}

-- a word of a writ's name, for the languages whose board words (Dialog.lua) name no crafts
local NAME_WORDS = {
	fr = { bs = "forge", cl = "tailleur", ww = "bois", jw = "joaillerie", en = "enchantement", al = "alchimie", pr = "cuisine" },
	es = { bs = "herrería", cl = "sastrería", ww = "carpintería", jw = "joyería", en = "encantamiento", al = "alquimia", pr = "cocina" },
}

-- option key -> "open" | "ready" (no entry: no writ)
A.writState = {}
A.station = { polling = false, dirty = false, text = nil, key = nil, paint = nil, r = 1, g = 1, b = 1, a = 1, learned = 0 }

-- ---------------------------------------------------------------------------------------
-- The writs
-- ---------------------------------------------------------------------------------------

local function NameCraft(self, name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local key = self:OfferCraft(name)
	local words = NAME_WORDS[self.lang]
	if not key and words then
		for i = 1, #self.CRAFT_ORDER do
			local k = self.CRAFT_ORDER[i]
			if name:find(words[k], 1, true) then
				return k
			end
		end
	end
	return key
end

local function Count(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

-- One crafting quest: its option key (nil when unknown) and whether something is still to be made or acquired.
local function ReadWrit(self, q, step, numConditions)
	local lineKey, open, lines = nil, false, 0
	for c = 1, numConditions do
		local _, cur, max, _, _, _, _, conditionType = GetJournalQuestConditionInfo(q, step, c)
		cur, max = tonumber(cur) or 0, tonumber(max) or 0
		lines = lines + 1
		if max > 0 and (conditionType == QUEST_CONDITION_TYPE_CRAFT_ITEM or conditionType == QUEST_CONDITION_TYPE_GATHER_ITEM) then
			local itemId, _, craftType = GetQuestConditionItemInfo(q, step, c)
			-- (a line without an item is not one the player makes: the "deliver" line)
			if itemId and itemId ~= 0 then
				lineKey = lineKey or self.CRAFT_KEYS[craftType]
				if cur < max then
					open = true
				end
			end
		end
	end
	if GetJournalQuestIsComplete and GetJournalQuestIsComplete(q) then
		open = false
	elseif lines == 0 then
		open = true -- nothing is known about it yet
	end
	local seen = self.sv.questCrafts
	local id = GetJournalQuestId and GetJournalQuestId(q) or 0
	local key = NameCraft(self, GetJournalQuestName and GetJournalQuestName(q)) or lineKey or seen[id]
	if key and id ~= 0 and seen[id] ~= key and (seen[id] or Count(seen) < MAX_QUESTS) then
		seen[id] = key
	end
	return key, open
end

-- Read every daily writ in the journal into A.writState; returns how many there are.
function A:ReadWritStates()
	local state = self.writState
	for key in pairs(state) do
		state[key] = nil
	end
	local found = 0
	local step = QUEST_MAIN_STEP_INDEX or 1
	for q = 1, MAX_JOURNAL_QUESTS or 25 do
		if IsValidQuestIndex(q) and self:IsCraftingQuest(q) then
			local numConditions = GetJournalQuestNumConditions(q, step) or 0
			if not self.IsMasterWrit(q, step, numConditions) then
				found = found + 1
				local key, open = ReadWrit(self, q, step, numConditions)
				if key then
					-- two of one craft: anything left to make wins
					state[key] = (open or state[key] == "open") and "open" or "ready"
				end
			end
		end
	end
	return found
end

-- ---------------------------------------------------------------------------------------
-- The label
-- ---------------------------------------------------------------------------------------

function A:StationKey(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	return self.STATION_NAMES[name] or (self.sv and self.sv.stationNames[name])
end

-- state: "open" | "ready" | nil (the label's own colour)
local function Paint(st, label, state)
	if st.paint == state then
		return
	end
	if st.paint == nil then
		st.r, st.g, st.b, st.a = label:GetColor()
	end
	st.paint = state
	if state == nil then
		label:SetColor(st.r, st.g, st.b, st.a)
	else
		local c = state == "open" and RED or GREEN
		label:SetColor(c[1], c[2], c[3], 1)
	end
end

local function StopPoll(st)
	if st.polling then
		st.polling = false
		em:UnregisterForUpdate(POLL_NAME)
	end
	st.text, st.key = nil, nil
	local label = ZO_ReticleContainerInteractContext
	if label then
		Paint(st, label, nil)
	end
end

local function Check(self)
	local st = self.station
	local box, label = ZO_ReticleContainerInteract, ZO_ReticleContainerInteractContext
	if not (box and label) then
		StopPoll(st)
		return
	end
	local text = nil
	if not box:IsHidden() then
		text = label:GetText()
	end
	if text ~= st.text then
		st.text = text
		st.key = self:StationKey(text)
		if st.key then
			st.dirty = true -- a station just came into view: read the writs afresh
		end
	end
	if st.dirty then
		st.dirty = false
		if self:ReadWritStates() == 0 then
			StopPoll(st)
			return
		end
	end
	Paint(st, label, st.key and self.writState[st.key] or nil)
end

local function Poll()
	local ok, err = pcall(Check, A)
	if not ok then
		A.station.polling = false
		em:UnregisterForUpdate(POLL_NAME)
		A:NoteError(err)
	end
end

-- The writs may have changed (journalIndex given: only if that quest is a crafting one).
function A:MarkWrits(journalIndex)
	local st = self.station
	if not (self.sv and self.sv.stationColor) then
		return
	end
	if journalIndex and not st.polling and not self:IsCraftingQuest(journalIndex) then
		return
	end
	st.dirty = true
	if not st.polling then
		st.polling = true
		em:RegisterForUpdate(POLL_NAME, POLL_MS, Poll)
	end
end

function A:StationColorOff()
	StopPoll(self.station)
end

-- A station opened: the prompt still holds its name. A name that is not known yet is kept for that craft.
function A:LearnStation(craftSkill)
	local key = self.CRAFT_KEYS[craftSkill]
	local label = ZO_ReticleContainerInteractContext
	if not (key and label and self.sv) then
		return
	end
	local name = label:GetText()
	local names = self.sv.stationNames
	if type(name) ~= "string" or name == "" or self.STATION_NAMES[name] or names[name] == key then
		return
	end
	if names[name] or Count(names) < MAX_NAMES then
		names[name] = key
		self.station.learned = self.station.learned + 1
	end
end

function A:StationLines(lines)
	local parts = {}
	self:ReadWritStates()
	for i = 1, #self.CRAFT_ORDER do
		local key = self.CRAFT_ORDER[i]
		if self.writState[key] then
			parts[#parts + 1] = key .. "=" .. self.writState[key]
		end
	end
	local st = self.station
	local label = ZO_ReticleContainerInteractContext
	lines[#lines + 1] = string.format("station colour: %s, checking %s, writs %s; prompt \"%s\" -> %s; learned names %d",
		self.sv.stationColor and "on" or "off", st.polling and "yes" or "no", #parts > 0 and table.concat(parts, " ") or "none",
		label and tostring(label:GetText()) or "(no label)", tostring(label and self:StationKey(label:GetText())),
		Count(self.sv.stationNames))
end

PBS_CA_MARK("Stations")
