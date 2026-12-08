local A, S = PBS_ITEMSEARCH, PBS_ITEMSEARCH_STRINGS
local em = EVENT_MANAGER

-- ---------------------------------------------------------------------------------------
-- Output. A message printed at EVENT_ADD_ON_LOADED is thrown away because chat is not up yet, so anything
-- user-facing is either a command response or fires on EVENT_PLAYER_ACTIVATED.
-- ---------------------------------------------------------------------------------------

local PREFIX = "|cFF69B4" .. A.chatName .. "|r: "

function A:Say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
		CHAT_SYSTEM:AddMessage(text)
	elseif d then
		d(text)
	end
end

function A:Print(text, ...)
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, text, ...)
		text = ok and formatted or text
	end
	self:Say(PREFIX .. text)
end

-- ---------------------------------------------------------------------------------------
-- /pbis status: what the game gave this add-on, place by place
-- ---------------------------------------------------------------------------------------

local function Show(value)
	if value == nil then
		return "nil"
	end
	return tostring(value)
end

function A:StatusLines()
	local lines = {}
	local function add(text, ...)
		lines[#lines + 1] = select("#", ...) > 0 and string.format(text, ...) or text
	end
	local N = A.Number
	add("%s", self.title)
	add("server %s; character %s (id %s); recorded characters on this server: %d", self:WorldName(), Show(self:CharacterName()),
		Show(self:CharacterId()), #self:CharactersInOrder())
	add("GetBagSize: backpack %s, worn %s, bank %s, ESO Plus bank %s; craft bag access %s", Show(N(GetBagSize, BAG_BACKPACK)), Show(N(GetBagSize, BAG_WORN)),
		Show(N(GetBagSize, BAG_BANK)), Show(BAG_SUBSCRIBER_BANK and N(GetBagSize, BAG_SUBSCRIBER_BANK)), Show(A.Call(HasCraftBagAccess)))
	add("house id %s, owner %s, open store bag %s", Show(N(GetCurrentZoneHouseId)), Show(A.Call(IsOwnerOfCurrentHouse)), Show(self.openBag))
	local keys = {}
	for key in pairs(self.reads) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local r = self.reads[key]
		add("read %s: size %s, slots with items %s, kinds %s - %s", key, Show(r.size), Show(r.slots), Show(r.kinds), Show(r.result))
	end
	if #keys == 0 then
		add("nothing read yet")
	end
	for _, row in ipairs(self:RecordedSummary()) do
		add("recorded %s: %d kinds, %s", row.label, row.kinds or 0, self:Ago(row.updated))
	end
	add("events: slot %d, full %d, bank opened %d, readings %d", self.events.slot, self.events.full, self.events.openBank, self.events.flushes)
	add("errors: %d%s", self.errors, self.lastError and (" - last: " .. self.lastError) or "")
	return lines
end

function A:PrintStatus()
	for _, line in ipairs(self:StatusLines()) do
		self:Say(PREFIX .. line)
	end
end

-- ---------------------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------------------

function A:Command(input)
	local words = A.SplitWords(input)
	local verb = A.LowerAscii(words[1])
	if verb == "" then
		self:Print("%s", S.help)
		return
	end
	if verb == "status" and #words == 1 then
		self:PrintStatus()
		return
	end
	-- Anything else is a search. It is also put in the panel's search box, so the panel shows the same.
	local query = A.CleanText(input)
	if query ~= self.sv.query then
		self.sv.query = query
		self.page = 1
	end
	for _, line in ipairs(self:ChatLines(query)) do
		self:Print("%s", line)
	end
	A.window:Update()
end

-- ---------------------------------------------------------------------------------------
-- Start-up
--
-- Start-up proper happens once, at whichever comes first: the game announcing this add-on, or the player
-- becoming active. The second is a fallback for an announcement that never comes under the name the add-on
-- expects (a folder that was renamed on its way to the console); Boot.lua's trace says which it was. Every step
-- is guarded on its own, so one that fails is reported and does not stop the ones after it.
-- ---------------------------------------------------------------------------------------

A.boot = PBS_ITEMSEARCH_BOOT or { files = {}, like = {}, announced = 0, activated = 0 }
local boot = A.boot

local function Step(name, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		A.errors = A.errors + 1
		A.lastError = name .. ": " .. tostring(err)
	end
	return ok
end

local function CopyDefaults(defaults)
	local copy = {}
	for key, value in pairs(defaults) do
		copy[key] = type(value) == "table" and CopyDefaults(value) or value
	end
	return copy
end

-- Whatever is in the saved file (an older version, a hand edit) is brought back into shape.
function A:Sanitize()
	local sv = self.sv
	sv.query = A.CleanText(type(sv.query) == "string" and sv.query or "")
	if type(sv.worlds) ~= "table" then
		sv.worlds = {}
	end
end

function A:Init(how)
	if self.initialised then
		return
	end
	self.initialised = true
	boot.init = how

	Step("saved variables", function()
		self.sv = ZO_SavedVars:NewAccountWide(self.savedVar, 1, nil, self.defaults)
	end)
	-- Without them the add-on still runs, on defaults it cannot save.
	if not self.sv then
		self.sv = CopyDefaults(self.defaults)
	end
	Step("checking the saved data", self.Sanitize, self)
	Step("recording", self.InitStore, self)
	Step("settings panel", self.InitSettings, self)
	Step("commands", function()
		local function command(input)
			local ok, err = pcall(self.Command, self, input)
			if not ok then
				self.errors = self.errors + 1
				self.lastError = tostring(err)
				self:Print("error: " .. tostring(err))
			end
		end
		SLASH_COMMANDS[self.slash] = command
		SLASH_COMMANDS[self.longSlash] = command
	end)
end

function A:OnActivated()
	if not self.sv then
		return
	end
	-- After every loading screen: read everything again once the client has filled its bags.
	self:MarkAll(self.ACTIVATED_MS)
	if self.announcedReady then
		return
	end
	-- Only the first activation is the login (this event fires after every loading screen).
	self.announcedReady = true
	Step("tidying the characters", self.TidyCharacters, self)
	self:Print(S.bannerLine, self.title)
	if boot.init ~= "EVENT_ADD_ON_LOADED" then
		self:Print("started late, by " .. tostring(boot.init) .. ": the game did not announce this add-on as \"" .. self.name .. "\"")
	end
	if self.lastError then
		self:Print("error - " .. self.lastError)
	end
end

-- Registered here, at file load, so that start-up can be started (and traced) from either.
em:RegisterForEvent(A.name .. "Start", EVENT_ADD_ON_LOADED, A.Guard(function(_, name)
	boot.announced = boot.announced + 1
	if name == A.name then
		boot.ours = true
		A:Init("EVENT_ADD_ON_LOADED")
	elseif boot.Looks and boot.Looks(name) and #boot.like < 8 then
		boot.like[#boot.like + 1] = tostring(name)
	end
end))
em:RegisterForEvent(A.name .. "Start", EVENT_PLAYER_ACTIVATED, A.Guard(function()
	boot.activated = boot.activated + 1
	if not A.initialised then
		A:Init("EVENT_PLAYER_ACTIVATED (fallback)")
	end
	A:OnActivated()
end))

PBS_ITEMSEARCH_MARK("Main")
