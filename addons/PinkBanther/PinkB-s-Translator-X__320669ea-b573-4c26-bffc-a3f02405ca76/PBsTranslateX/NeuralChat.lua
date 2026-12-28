-- PB's Translate X: the rule engine and the neural model share the chat.
--
-- The rule engine answers at once, and for a recruiting post, a price or a set phrase its
-- answer is the one shown. An ordinary sentence goes to the model, whose answer arrives a
-- moment later; until then its place in the output order is kept, so translations never
-- overtake each other. The rule engine's line is the fallback for everything that can go
-- wrong: too many waiting lines, a dropped name, an error, a model that is switched off.

local T = PBsTranslateX
local addon = PBS_TRANSLATE_X
local N, Q = T.Neural, T.NeuralQueue
if not addon or not N or not Q then return end

local em = EVENT_MANAGER
local TIMER = "PBsTranslateXNeuralTimer"
local PATIENCE = 8000                 -- ms a line may wait before the rule engine's text is shown
local PER_PART = 1000                 -- and this much longer for every further sentence in it

local box = {}                        -- lines in arrival order: { ready, ja, emit, at }
addon.neuralBox = box
addon.neuralStats = { asked = 0, used = 0, kept = 0, late = 0, busy = 0 }
local stats = addon.neuralStats
local kept = {}                       -- the last lines the model lost to the rules, for /pbtrx neural

local function Now()
	return type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds() or 0
end

-- The model starts by itself only on a console where it has loaded once before: a game that goes
-- down while loading saves nothing, so it can never get into a loop of going down at every login.
local PROVEN = 130                    -- raise it when the way of loading changes
function addon:NeuralOn()
	return self.sv ~= nil and self.sv.neural ~= false and self:Direction() == "en2ja"
		and (N.model ~= nil or self.sv.neuralProven == PROVEN and N.Available() and N.Free() >= N.NEED)
end

local function PoolText()
	local used, all = N.Pool()
	return used and string.format("%.1f / %.0f MB", used, all) or "?"
end

-- `loud`: the player asked for it, so every stage is announced before it begins. After a login
-- only the outcome is.
function addon:LoadNeural(loud)
	local function Tell(id, ...) self.Print(GetString(id), ...) end
	if N.model then return Tell(SI_PBSTRX_NEURAL_READY, PoolText()) end
	if self.neuralLoading then return end
	local stage = { encoder = 1, decoder = 2, vocabulary = 3 }
	N.onStage = loud and function(name) Tell(SI_PBSTRX_NEURAL_STAGE, stage[name] or 0, PoolText()) end or nil
	if loud then Tell(SI_PBSTRX_NEURAL_LOADING, PoolText()) end
	self.neuralLoading = true
	local started, why = Q.Warmup(function(loaded)
		self.neuralLoading, N.onStage = nil, nil
		if loaded then
			self.sv.neuralProven = PROVEN
			Tell(SI_PBSTRX_NEURAL_READY, PoolText())
		else
			Tell(SI_PBSTRX_NEURAL_FAILED, tostring(N.dropped or Q.lastError))
		end
	end)
	if not started then
		self.neuralLoading, N.onStage = nil, nil
		if why == "memory" then
			local used, all = N.Pool()
			Tell(SI_PBSTRX_NEURAL_NO_ROOM, N.NEED, all - used)
		else
			Tell(SI_PBSTRX_NEURAL_FAILED, tostring(why or Q.lastError))
		end
	end
end

-- After a login the other add-ons are still filling the pool: wait a little, then look.
function addon:StartNeuralLater()
	if N.model or self.sv.neural == false or self:Direction() ~= "en2ja" then return end
	local name = "PBsTranslateXNeuralStart"
	em:UnregisterForUpdate(name)
	em:RegisterForUpdate(name, 10000, function()
		em:UnregisterForUpdate(name)
		if N.model or self.sv.neural == false or self:Direction() ~= "en2ja" then return end
		if self.sv.neuralProven == PROVEN then self:LoadNeural(false) else self.Print(GetString(SI_PBSTRX_NEURAL_HINT)) end
	end)
end

local function Flush()
	while box[1] and box[1].ready do
		local line = table.remove(box, 1)
		local ok, err = pcall(line.emit, line.ja, line.late, line.neural)
		if not ok then
			addon.stats.errors = addon.stats.errors + 1
			addon.lastError = tostring(err)
		end
	end
	if not box[1] then em:UnregisterForUpdate(TIMER) end
end

local function OnTimer()
	local now = Now()
	for _, line in ipairs(box) do
		if not line.ready and now - line.at > PATIENCE + (line.extra or 0) then
			line.ready, line.expired = true, true
			stats.late = stats.late + 1
		end
	end
	Flush()
end

-- Returns false when the caller should show ruleJa itself, now. Otherwise emit(japanese, late,
-- neural) is called later, exactly once; `neural` says that the model made the line.
function addon:TranslateInOrder(text, ruleJa, ruleStats, emit)
	local ask = ruleJa and self:NeuralOn() and T.NeuralWants(text, ruleJa, ruleStats)
	if not ask and not box[1] then return false end
	local line = { ready = not ask, ja = ruleJa, emit = emit, at = Now(), late = true }
	if ask then
		stats.asked = stats.asked + 1
		local parts = N.Parts(text)
		line.extra = parts and (#parts - 1) * PER_PART or 0
		local accepted = Q.Submit(text, function(ja, confidence, missing)
			if line.expired then return end
			local chosen, fromModel, why = T.NeuralChoose(text, ruleJa, ruleStats, ja, confidence, missing)
			if fromModel then stats.used = stats.used + 1 else
				stats.kept = stats.kept + 1
				local shown = text:gsub("|", "/")
				-- never cut through a character: the chat must not be given broken text
				if #shown > 70 then shown = shown:sub(1, 70):gsub("[\192-\255][\128-\191]*$", "") end
				kept[#kept + 1] = tostring(why) .. ": " .. shown
				if #kept > 4 then table.remove(kept, 1) end
			end
			line.ja, line.neural, line.ready = chosen, fromModel, true
			Flush()
		end)
		if not accepted then
			stats.busy = stats.busy + 1
			if not box[1] then return false end
			line.ready = true
		end
	end
	box[#box + 1] = line
	em:UnregisterForUpdate(TIMER)
	em:RegisterForUpdate(TIMER, 1000, OnTimer)
	return true
end

-- The player's own words: nouns and fixed expressions are shown to the model as names, so the
-- player's Japanese appears exactly as entered. Lines with a user verb or adjective, which has
-- to be conjugated, stay with the rule engine.
function addon:ApplyNeuralWords()
	local ms = self.sv and tonumber(self.sv.neuralMs)
	if ms then Q.MILLISECONDS, Q.auto = math.max(1, math.min(12, ms)), false end
	local terms, starts, others = {}, {}, {}
	for english, value in pairs(self.sv and self.sv.userWords or {}) do
		if type(english) == "string" and type(value) == "string" then
			local pos, rest = value:match("^([A-Za-z]+):(.+)$")
			if not pos or pos == "n" or pos == "x" then
				terms[english] = rest or value
				local first = english:match("^[^ ]+")
				local count = select(2, english:gsub(" ", " ")) + 1
				if first and (starts[first] or 0) < count then starts[first] = count end
			else
				others[english] = true
			end
		end
	end
	T.NeuralUserTerms, T.NeuralUserStarts = terms, starts
	T.NeuralUserOther = next(others) and others or nil
end

local function OnOff(value)
	return GetString(value and SI_PBSTRX_ON or SI_PBSTRX_OFF)
end

function addon:PrintNeural()
	if self.sv.neural ~= false and N.model then self.Print(GetString(SI_PBSTRX_NEURAL_READY), PoolText()) end
	self.Say(string.format("  neural=%s loaded=%s waiting=%d done=%d failed=%d", tostring(self:NeuralOn()),
		tostring(N.model ~= nil), #box, Q.done, Q.failed))
	self.Say(string.format("  asked=%d used=%d kept=%d late=%d busy=%d last=%.2fs/%s frames ms=%d%s width=%d",
		stats.asked, stats.used, stats.kept, stats.late, stats.busy, Q.lastSeconds, tostring(Q.lastFrames), Q.MILLISECONDS, Q.auto and " auto" or "", Q.width))
	for _, line in ipairs(kept) do self.Say("  kept, " .. line) end
	self.Say(string.format("  add-on memory=%s proven=%s data=%s dropped=%s", PoolText(), tostring(self.sv.neuralProven == PROVEN),
		tostring(N.Available()), tostring(N.dropped)))
	if Q.lastError then self.Say("  neural error: " .. Q.lastError) end
	if self.sv.neural ~= false and not N.model then self.Print(GetString(SI_PBSTRX_NEURAL_HINT)) end
	if type(collectgarbage) == "function" then
		local ok, kilobytes = pcall(collectgarbage, "count")
		if ok and type(kilobytes) == "number" then self.Say(string.format("  lua memory=%.1f MB", kilobytes / 1024)) end
	end
end

function addon:NeuralCommand(rest)
	local word, value = tostring(rest or ""):match("^(%a*) *(%w*)")
	if word == "on" or word == "off" then
		self.sv.neural = word == "on"
		self:RefreshPanel()
		if word == "on" then return self:LoadNeural(true) end
	elseif word == "ms" and tonumber(value) then
		Q.MILLISECONDS, Q.auto = math.max(1, math.min(12, tonumber(value))), false
		self.sv.neuralMs = Q.MILLISECONDS
	elseif word == "ms" and value == "auto" then
		Q.MILLISECONDS, Q.auto, self.sv.neuralMs = 4, true, nil
	end
	self.Print(GetString(SI_PBSTRX_STATUS_NEURAL), OnOff(self.sv.neural ~= false))
	self:PrintNeural()
end
