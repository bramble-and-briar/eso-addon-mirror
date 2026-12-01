-- The looks without a costume: kept while no costume is worn, put back when the costume comes off ("otherLooks" option).
--
-- sv.base["<character id>"] = { looks = { HAIR = 2345, HAT = 0, ... }, state = nil | "dressed" | "restoring" }
--   no state     no costume is worn: what is worn now is the character's own look, and is kept
--   "dressed"    a costume is worn (or was asked for): what is worn now is not kept
--   "restoring"  the costume came off: `looks` has to be put back, and nothing is kept until that is done. It is saved,
--                so a logout in the middle goes on at the next login.
--
-- It does not matter how the costume came off (the wheel, the Collections screen, the Inventory screen): the game tells
-- of every collectible that is set active or inactive (EVENT_COLLECTIBLE_UPDATED), and of the costume slot of the worn
-- bag. "A costume is worn" means a costume collectible, or an item of the costume slot that is registered on the wheel (a
-- guild tabard that is always worn is nobody's costume here).
--
-- Looked at by a timer of our own a moment after each event, never inside it: one costume replacing another may be off
-- for a moment, so "no costume" has to be seen NONE_SEEN times in a row, and not right after a loading screen.

local A, S = PBS_COSTUME_CHANGER, PBS_COSTUME_CHANGER_STRINGS

local UPDATE, EVENTS = A.name .. "Undress", A.name .. "UndressEvents"
local TICK_MS = 500
local WATCH_MS = 6000 -- how long to look after an event or a request
local QUIET_MS = 5000 -- after a loading screen
local NONE_SEEN = 3

local deadline, quietUntil, seen, ticking = 0, 0, 0, false
local resume = false -- the first look after a login (or after the option was switched on)

local function Base()
	local all, id = A.sv.base, A.Character()
	all[id] = all[id] or {}
	return all[id]
end
A.Base = Base

local function IsDressed()
	if (GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_COSTUME, GAMEPLAY_ACTOR_CATEGORY_PLAYER) or 0) > 0 then
		return true
	end
	local item = A:ItemCostume(BAG_WORN, EQUIP_SLOT_COSTUME)
	return item ~= nil and A:IndexOf(item) ~= nil
end

local function Stop()
	ticking = false
	EVENT_MANAGER:UnregisterForUpdate(UPDATE)
end

local function Tick()
	local now = GetGameTimeMilliseconds()
	if not A.sv.otherLooks then
		return Stop()
	elseif now < quietUntil or A:LooksBusy() then
		seen = 0
		deadline = math.max(deadline, now + WATCH_MS)
		return
	end
	local base = Base()
	if IsDressed() then
		seen, resume = 0, false
		base.state = "dressed"
		if now >= deadline then
			Stop()
		end
		return
	end
	seen = seen + 1
	if seen < NONE_SEEN then
		return
	end
	if base.state == "dressed" and resume then
		base.state = nil -- it came off while nobody was looking: what is worn now is the player's own choice
	end
	resume = false
	if base.state == nil or not base.looks then
		base.state = nil
		base.looks = A:CurrentLooks()
		return Stop()
	end
	base.state = "restoring"
	if IsUnitInCombat("player") or IsUnitDead("player") then
		return -- the game refuses; looked at again until it does not
	end
	Stop()
	A:RestoreLooks(base.looks)
end

-- Look at what is worn, from a moment on.
function A:ScheduleCheck()
	if not (self.sv and self.sv.otherLooks) then
		return
	end
	deadline = GetGameTimeMilliseconds() + WATCH_MS
	seen = 0
	if not ticking then
		ticking = true
		EVENT_MANAGER:RegisterForUpdate(UPDATE, TICK_MS, Tick)
	end
end

function A:RestoreLooks(looks)
	for _, step in ipairs(self:LookSteps(looks)) do
		if self:ActiveLook(step.name) ~= step.id then
			self:StartLooks(S.baseName, looks, nil, true)
			return
		end
	end
	self:RestoreEnded()
end

function A:RestoreEnded()
	local base = Base()
	if base.state == "restoring" then
		base.state = nil
	end
end

-- An entry of the wheel was chosen: the last moment to see the looks without a costume.
function A:BeforeWear()
	if not self.sv.otherLooks then
		return
	end
	local base = Base()
	if base.state == nil and not IsDressed() then
		base.looks = self:CurrentLooks()
	end
end

-- A single look was asked for (id 0: taken off). When the costume is off already and the looks are still to be put back,
-- the choice is part of what they are put back to. While a costume is worn it is for the costume only, like any look
-- that is changed then.
function A:LookChosen(kind, id)
	local base = self.sv.otherLooks and Base()
	if base and base.state and base.looks and not IsDressed() then
		base.looks[kind] = id
	end
end

-- A set is being put on (the looks may change before the game has put the costume on).
function A:MarkDressed()
	Base().state = "dressed"
	resume = false
end

-- The panel's button: what is worn now is what to come back to.
function A:StoreBase()
	if not self.sv.otherLooks then
		self:Note(S.looksOff)
		return
	end
	local base = Base()
	base.looks = self:CurrentLooks()
	if base.state == "restoring" then
		base.state = nil
	end
	self:Note(string.format(S.baseStored, self:CountLooks(base.looks)))
end

-- The option was switched.
function A:OtherLooksSwitched()
	local base = Base()
	if base.state == "restoring" then
		base.state = "dressed"
	end
	resume = true
	self:ScheduleCheck()
end

-- At every activation.
function A:InitUndress()
	local now = GetGameTimeMilliseconds()
	quietUntil = now + QUIET_MS
	if not self.undressReady then
		self.undressReady = true
		resume = true
		EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_COLLECTIBLE_UPDATED, function()
			A:ScheduleCheck()
		end)
		EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, slot)
			if bag == BAG_WORN and slot == EQUIP_SLOT_COSTUME then
				A:ScheduleCheck()
			end
		end)
		EVENT_MANAGER:AddFilterForEvent(EVENTS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
		EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_PLAYER_DEACTIVATED, function()
			quietUntil = math.huge
		end)
	end
	self:ScheduleCheck()
end

function A:BaseText()
	local base = Base()
	if not self.sv.otherLooks or not base.looks then
		return S.baseUnknown
	end
	return string.format(S.baseInfo, self:LookNames(base.looks))
end

A.MARK("Undress")
