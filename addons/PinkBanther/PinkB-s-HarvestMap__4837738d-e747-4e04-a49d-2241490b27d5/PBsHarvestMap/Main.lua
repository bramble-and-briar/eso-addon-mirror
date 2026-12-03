local A, S = PBS_HARVESTMAP, PBS_HARVESTMAP_STRINGS
local em = EVENT_MANAGER

local TICK_MS = 100
local SLOW = 3 -- every third tick: position, look-up, placing
local MAX_ERRORS = 3
local ERROR_WINDOW_MS = 2000
local RESTART_MS = 5000
local REMOVE_CM = 1500
local CONFIRM_MS = 15000

local function Now()
	return GetGameTimeMilliseconds()
end

local PREFIX = "|cFF69B4PB’s HarvestMap|r: "
function A:Say(text, ...)
	if select("#", ...) > 0 then
		text = string.format(text, ...)
	end
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(PREFIX .. text)
	else
		d(PREFIX .. text)
	end
end

-- ---------------------------------------------------------------------------------------
-- The tick
-- ---------------------------------------------------------------------------------------

local count = 0
A.mapRestUntil, A.worldRestUntil = 0, 0

function A:PartFailed(key, err)
	self.diag.errors = self.diag.errors + 1
	self.diag[key] = tostring(err)
	self.diag.lastError = self.diag[key]
end

function A:HideAll(why)
	self:HideMap(why)
	self:HideWorld(why)
end

function A:WorldFailed(now, err)
	self:PartFailed("worldError", err)
	self.worldRestUntil = now + RESTART_MS
	pcall(self.HideWorld, self, "an error: " .. self.diag.worldError)
end

function A:TickBody(now)
	if not self.sv.enabled then
		return self:HideAll("switched off in the settings")
	end
	local hud = A.OnHud()
	if hud then
		self:SamplePrompt(now)
	end
	self:SampleInteraction(now)
	if not hud then
		return self:HideAll("the screen is not the HUD")
	end
	count = count + 1
	if count % SLOW == 0 then
		local zone, x, y, z = A.PlayerWorld()
		if not zone then
			return self:HideAll("no world position")
		end
		self:EnsureZone(zone)
		self:CheckTest(zone, now)
		if self.zone.n == 0 and not self.test and #self.live.places == 0 then
			return self:HideAll("nothing recorded in this zone yet, and nothing near on the compass")
		end
		local reach = math.max(self.sv.world and self.sv.range * 100 or 0, self.sv.map and self.map.reachCm or 0)
		if self:NeedScan(zone, x, z, reach, now) then
			self:Scan(zone, x, z, reach, now)
		end
		-- apart from each other: an error in one rests that one for a few seconds and must not take the other with it
		if now >= self.mapRestUntil then
			local ok, err = pcall(self.UpdateMap, self, zone, x, y, z)
			if not ok then
				self:PartFailed("mapError", err)
				self.mapRestUntil = now + RESTART_MS
				self:HideMap("an error: " .. self.diag.mapError)
			end
		end
		if now >= self.worldRestUntil then
			local ok, err = pcall(self.UpdateWorld, self, zone, x, y, z)
			if not ok then
				self:WorldFailed(now, err)
			end
		end
	elseif self.map.shown then
		if A.MinimapShowing() then
			self:CullMap()
		else
			self:HideMap("the minimap is not on show")
		end
	end
end

-- Three errors within two seconds stop the updates for a few seconds; then they start again by themselves. (Not "in a row":
-- the ticks that have little to do succeed in between.)
local function Guard(self, fn)
	local now = Now()
	local ok, err = pcall(fn, self, now)
	if ok then
		return
	end
	self.diag.errors = self.diag.errors + 1
	self.diag.lastError = tostring(err)
	if now - (self.errorSince or -ERROR_WINDOW_MS) >= ERROR_WINDOW_MS then
		self.errorSince, self.errorRow = now, 0
	end
	self.errorRow = self.errorRow + 1
	if self.errorRow >= MAX_ERRORS then
		self:StopTicks()
		pcall(self.HideAll, self, "paused after errors")
		em:RegisterForUpdate(self.name .. "Restart", RESTART_MS, function()
			self:StartTicks()
		end)
	end
end

function A.tick()
	Guard(A, A.TickBody)
end
function A.faceTick()
	local ok, err = pcall(A.Face, A)
	if not ok then
		A:WorldFailed(Now(), err)
	end
end

function A:StopTicks()
	em:UnregisterForUpdate(self.name .. "Tick")
	em:UnregisterForUpdate(self.name .. "Face")
	em:UnregisterForUpdate(self.name .. "Restart")
end

function A:StartTicks()
	self:StopTicks()
	self.errorSince = nil
	if self.active then
		em:RegisterForUpdate(self.name .. "Tick", TICK_MS, A.tick)
	end
end

function A:OnSettingChanged(key)
	if key == "enabled" or key == nil then
		self:ResetInteraction()
	end
	if key == nil or key == "live" or key == "enabled" or key == "compassIcons" or key == "liveRange" then
		self:LiveApply()
	end
	self:DataChanged()
	self.map.version = nil
	self:ApplyMapLook()
	self:ApplyWorldLook()
end

-- ---------------------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------------------

function A:Status()
	local m, w, near, zone = self.map, self.world, self.near, self.zone
	local zones, nodes = self:Totals()
	self:Say("%s  zone %s: %d nodes (all: %d in %d zones)", self.title, tostring(zone.id), zone.n, nodes, zones)
	self:Say("near: %d (found %d within %d m; old guesses kept out until the compass shows them %d), looks %d, recorded %d, merged %d, last loot passed over: %s",
		near.n, near.found or 0, math.floor(near.radius / 100), near.doubtful or 0, self.diag.scans, self.diag.recorded, self.diag.merged, tostring(self.diag.ignored))
	self:Say("last prompt: %s%s", tostring(self.prompt.name), self.prompt.kind and " (" .. S["type" .. self.prompt.kind] .. ")" or "")
	self:Say("minimap: %s; icons inside %d of %d; placements %d", tostring(m.why), m.inside, m.used, self.diag.placements)
	self:Say("map %s: scale %s (%s), normalised position read as %s", tostring(m.mapId), m.s and string.format("%.4g/m", m.s * 100) or "?",
		tostring(m.how), self.sv.nwZone and "the zone's map" or "the open map")
	local shape = self.shape
	self:Say("shape: %s %dx%d (half %.0f x %.0f), PB's MiniMap %s", shape.kind, shape.w, shape.h, shape.a, shape.b, PBS_MINIMAP and "found" or "not found")
	self:Say("3D: %s; markers %d; 3D origin moved %d times", tostring(w.why), w.used, w.moves)
	self:Say("errors: %d %s", self.diag.errors, tostring(self.diag.lastError or ""))
end

function A:Command(input)
	local text = {}
	for word in (input or ""):gmatch("[a-z]+") do
		text[#text + 1] = word
	end
	local command = text[1]
	if #self.startErrors > 0 then
		self:Say("start-up: %s", table.concat(self.startErrors, "; "))
	end
	if not self.sv then
		self:Say("%s", S.notReady)
		return
	end
	local now = Now()
	if command == "status" then
		self:Status()
	elseif command == "test" then
		self:Say("%s", self:StartTest(now) and S.testOn or S.noPosition)
	elseif command == "check" then
		if text[2] == "report" then
			self:CheckReport()
		else
			self:Say("%s", self:CheckStart(now) and S.checkOn or S.noPosition)
		end
	elseif command == "live" then
		self:LiveCommand(text[2])
	elseif command == "remove" then
		local zone, x, _, z = A.PlayerWorld()
		if zone then
			self:EnsureZone(zone)
		end
		local i, cm = nil, nil
		if zone then
			i, cm = self:Nearest(x, z)
		end
		if i and cm <= REMOVE_CM then
			local kind = self.zone.t[i]
			self:RemoveNode(i)
			self:Say(S.removed, S["type" .. kind], cm / 100)
		else
			self:Say(S.nothingNear, REMOVE_CM / 100)
		end
	elseif command == "clear" then
		if text[2] == "yes" and self.clearAt and now - self.clearAt <= CONFIRM_MS and self.clearZone == self.zone.id then
			self.clearAt = nil
			self:Say(S.cleared, self:ClearZone())
		else
			self.clearAt, self.clearZone = now, self.zone.id
			self:Say(S.clearAsk, self.zone.n)
		end
	elseif command == "on" or command == "off" then
		self:Set("enabled", command == "on")
		self:Say("%s", command == "on" and S.on or S.off)
	else
		self:Say("%s", S.help)
	end
	if self.panel and self.panel.UpdateControls then
		self.panel:UpdateControls()
	end
end

-- ---------------------------------------------------------------------------------------
-- Start-up
-- ---------------------------------------------------------------------------------------

local function Step(name, fn)
	local ok, err = pcall(fn)
	if not ok then
		local text = name .. ": " .. tostring(err)
		for _, old in ipairs(A.startErrors) do
			if old == text then -- a step that runs at every loading screen
				return
			end
		end
		A.startErrors[#A.startErrors + 1] = text
	end
end

local function HideWhenMapOpens(scene)
	if scene then
		scene:RegisterCallback("StateChange", function(_, state)
			if state == SCENE_SHOWING then
				A:HideMap("the full map is open")
			end
		end)
	end
end

local function OnLoaded(_, name)
	if name ~= A.name then
		return
	end
	em:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)
	Step("saved variables", function()
		A.sv = ZO_SavedVars:NewAccountWide("PBsHarvestMap_Data", 1, nil, A.defaults)
		A:Sanitize()
	end)
	if not A.sv then
		return
	end
	Step("settings", function()
		A:InitSettings()
	end)
	Step("scenes", function()
		HideWhenMapOpens(GAMEPAD_WORLD_MAP_SCENE)
		HideWhenMapOpens(WORLD_MAP_SCENE)
	end)
	Step("loot", function()
		local function noted(ok, err)
			if not ok then
				A.diag.errors = A.diag.errors + 1
				A.diag.lastError = tostring(err)
			end
		end
		em:RegisterForEvent(A.name .. "Loot", EVENT_LOOT_RECEIVED, function(_, _, link, _, _, lootType, isSelf)
			noted(pcall(A.OnLoot, A, link, lootType, isSelf, Now()))
		end)
		em:RegisterForEvent(A.name .. "Reticle", EVENT_RETICLE_TARGET_CHANGED, function()
			if A.active and A.sv.enabled and A.OnHud() then
				noted(pcall(A.SamplePrompt, A, Now()))
			end
		end)
		em:RegisterForEvent(A.name .. "Lock", EVENT_BEGIN_LOCKPICK, function()
			noted(pcall(A.OnBeginLockpick, A, Now()))
		end)
		em:RegisterForEvent(A.name .. "Opened", EVENT_LOCKPICK_SUCCESS, function()
			noted(pcall(A.OnLockOpened, A, Now()))
		end)
	end)
	em:RegisterForEvent(A.name, EVENT_PLAYER_ACTIVATED, function()
		A.active = true
		A.map.mapId = nil -- a loading screen: the last pairing of map and world is worth nothing
		A:ResetInteraction()
		A:HideAll("the game was loading")
		A:StartTicks()
		Step("compass", function()
			A:LiveApply()
		end)
	end)
	em:RegisterForEvent(A.name, EVENT_PLAYER_DEACTIVATED, function()
		A.active = false
		A:HideAll("the game is loading")
		A:StopTicks()
		A:LiveApply()
	end)
end

-- At file load, so that the command answers even if start-up failed.
local function command(input)
	A:Command(input)
end
SLASH_COMMANDS[A.slash] = command
SLASH_COMMANDS[A.longSlash] = command

em:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, OnLoaded)
A.loaded.Main = true
