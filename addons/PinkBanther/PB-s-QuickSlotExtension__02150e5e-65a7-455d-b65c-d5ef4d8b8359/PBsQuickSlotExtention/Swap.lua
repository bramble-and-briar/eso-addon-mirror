-- Putting a record's item into the work slot, and understanding what happens to that slot.

local A, S = PBS_QUICK_SLOT, PBS_QUICK_SLOT_STRINGS
local em = EVENT_MANAGER

A.ready = false -- the bars are read only once the character is in the world
A.expecting = nil -- { position, rec }: what slot 8 is about to hold because we asked for it
A.request, A.queued = nil, nil

local VERIFY_MS = 1500 -- by then the game has answered a slot change
local AFTER_COMBAT_MS = 500

-- ---------------------------------------------------------------------------------------
-- Protected calls
--
-- From PB's Craft Assistant on a PS5: never read the protected function itself (reading _G.UseItem alone raises the
-- error screen), call CallSecureProtected straight from a Lua function with no pcall on the stack, and make timer
-- functions while the file loads. Callers here are the bare timers below.
-- ---------------------------------------------------------------------------------------

function A:CallSecure(name, ...)
	local sv = self.sv
	if sv.probe.swap == "bad" then
		return false, S.whyEarlier
	end
	if type(CallSecureProtected) ~= "function" then
		return false, S.whyNoSecure
	end
	sv.pending = "swap"
	local success = CallSecureProtected(name, ...)
	sv.pending = nil
	if success ~= true then
		return false, S.whyDeclined
	end
	sv.probe.swap, sv.strikes.swap = "ok", nil
	return true
end

-- SetCurrentQuickslot has no marker in the API dump, but the dump is not always right: ask first.
function A:MakeCurrent(slot)
	if GetCurrentQuickslot() == slot then
		return true
	end
	if IsPrivateFunction and IsPrivateFunction("SetCurrentQuickslot") then
		return false, S.whyPrivate
	end
	if IsProtectedFunction and IsProtectedFunction("SetCurrentQuickslot") then
		return self:CallSecure("SetCurrentQuickslot", slot)
	end
	SetCurrentQuickslot(slot)
	return true
end

-- ---------------------------------------------------------------------------------------
-- Choosing a record
-- ---------------------------------------------------------------------------------------

local LOAD_TIMER, VERIFY_TIMER = A.name .. "_Load", A.name .. "_Verify"

local function OnLoadTimer()
	em:UnregisterForUpdate(LOAD_TIMER)
	local request = A.request
	A.request = nil
	if request then
		A:Load(request.position, request.keepCurrent)
	end
end

local function OnVerifyTimer()
	em:UnregisterForUpdate(VERIFY_TIMER)
	local expecting = A.expecting
	if not expecting then
		return
	end
	A:OnWorkSlot()
	if A.expecting then -- it never came
		A.expecting = nil
		A:Fail(S.notLoaded, expecting.rec.name)
		A:OnWorkSlot()
	end
end

-- Ask for a position; done a frame later, outside the client's wheel code. `keepCurrent`: do not make it the current
-- quickslot.
function A:Pick(position, keepCurrent, delay)
	self.request = { position = position, keepCurrent = keepCurrent }
	em:UnregisterForUpdate(LOAD_TIMER)
	em:RegisterForUpdate(LOAD_TIMER, delay or 0, OnLoadTimer)
end

function A:Expect(position, rec)
	self.expecting = { position = position, rec = rec }
	em:UnregisterForUpdate(VERIFY_TIMER)
	em:RegisterForUpdate(VERIFY_TIMER, VERIFY_MS, OnVerifyTimer)
end

function A:Load(position, keepCurrent)
	local rec = self:Record(position)
	if not rec or not self.ready or self:Paused() then
		return
	end
	local cat = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
	self.queued = nil

	local function makeCurrent(slot)
		if keepCurrent then
			return
		end
		local ok, why = self:MakeCurrent(slot)
		if not ok then
			self:Fail(S.failed, rec.name, why)
		end
	end

	if self:LoadedPosition() == position then
		makeCurrent(self.WORK)
		return
	end

	-- where the item is, and whether one of the game's slots has it already
	local bagSlot, existing
	if rec.kind == "item" then
		self.bagCache = nil
		local item = self:InBag(rec)
		if not item then
			self:Fail(S.outOfStock, rec.name)
			return
		end
		bagSlot = item.slot
		existing = FindActionSlotMatchingItem(BAG_BACKPACK, bagSlot, cat)
	else
		existing = FindActionSlotMatchingSimpleAction(A.KindToType(rec.kind), rec.id, cat)
	end
	if existing and existing ~= self.WORK and existing <= self.NATIVE then
		makeCurrent(existing)
		return
	end

	if IsUnitInCombat("player") then
		if not keepCurrent then
			self.queued = position
			self:Fail(S.inCombat, rec.name)
		end
		return
	end

	self:Expect(position, rec)
	local ok, why
	if rec.kind == "item" then
		ok, why = self:CallSecure("SelectSlotItem", BAG_BACKPACK, bagSlot, self.WORK, cat)
	else
		ok, why = self:CallSecure("SelectSlotSimpleAction", A.KindToType(rec.kind), rec.id, self.WORK, cat)
	end
	if not ok then
		self.expecting = nil
		self:Fail(S.failed, rec.name, why)
		return
	end
	makeCurrent(self.WORK)
	self:OnWorkSlot()
end

-- ---------------------------------------------------------------------------------------
-- Slot 8 changed (or may have): who did it, and what does it mean?
-- ---------------------------------------------------------------------------------------

function A:OnWorkSlot()
	if not self.ready or self:Paused() then
		return
	end
	local char = self.char
	local live = self:ReadSlot(self.WORK)
	local key = live and live.key or ""

	local expecting = self.expecting
	if expecting then
		local rec = expecting.rec
		if not live or not A.Same(live, rec) then
			return -- on its way (the slot is emptied first); the verify timer has the last word
		end
		self.expecting = nil
		char.work = key
		if char.records[expecting.position] == rec then -- not changed in the settings meanwhile
			rec.bagKey = rec.bagKey or rec.key
			rec.key = key -- as the quickslot writes it: LoadedPosition compares with that
			char.loaded = expecting.position
		end
		self:Changed()
		return
	end
	if key == char.work then
		return
	end

	-- the player (or the game) changed it
	char.work = key
	if not live then
		-- Emptied on the game's quickslot screen: it takes the item that is about to be registered out of its old slot.
		-- Emptied in any other way: the record stays, choosing it puts the item back.
		if char.loaded and (not self:Extended() or self:AssignShown()) then
			char.records[char.loaded] = nil
		end
		char.loaded = nil
		self:Changed()
		return
	end
	if live.kind == "other" then
		char.loaded = nil
		self:Changed()
		return
	end

	local position
	if not self:Extended() then
		position = self.WORK
	else
		position = self:TakeAssignedPosition()
		if not position then
			-- put into slot 8 somewhere else (the collections book, another add-on)
			local known = self:FindRecord(live)
			if known then
				char.records[known].key = key
				char.loaded = known
				self:Changed()
				return
			end
			position = self:FirstEmpty()
			if not position then
				position = char.loaded and char.loaded <= self:Count() and char.loaded or self.WORK
			end
		end
	end
	self:Put(position, live)
	char.loaded = position
	if self:Extended() then
		self:Note(S.registered, position, live.name)
	end
	self:Changed()
end

-- One of the game's own slots 1 to 7 changed: a thing that is there now need not be a record as well.
function A:OnNativeSlot(slot)
	if not self.ready or not self:Extended() or next(self.char.records) == nil then
		return
	end
	local live = self:ReadSlot(slot)
	local position = live and self:FindRecord(live)
	if position then
		self.char.records[position] = nil
		if self.char.loaded == position then
			self.char.loaded = nil
		end
		self:Changed()
	end
end

-- Empty a position from the settings panel. When its item is in slot 8 the slot is emptied too, if the game lets us.
function A:Clear(position)
	local loaded = self:LoadedPosition() == position
	self.char.records[position] = nil
	if self.char.loaded == position then
		self.char.loaded = nil
	end
	if self.queued == position then
		self.queued = nil
	end
	self:Changed()
	if loaded and not IsUnitInCombat("player") then
		em:UnregisterForUpdate(A.name .. "_Empty")
		em:RegisterForUpdate(A.name .. "_Empty", 0, A.OnEmptyTimer)
	end
end

function A.OnEmptyTimer()
	em:UnregisterForUpdate(A.name .. "_Empty")
	-- only while slot 8 still holds what no position names
	local live = A:ReadSlot(A.WORK)
	if live and not A:FindRecord(live) then
		A:CallSecure("ClearSlot", A.WORK, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
	end
end

-- ---------------------------------------------------------------------------------------
-- Events (registered by Main.lua)
-- ---------------------------------------------------------------------------------------

function A.OnSlotEvent(_, slot, category)
	if category ~= HOTBAR_CATEGORY_QUICKSLOT_WHEEL then
		return
	end
	if slot == A.WORK then
		A:OnWorkSlot()
	elseif slot < A.WORK then
		A:OnNativeSlot(slot)
	end
end

function A.OnCombat(_, inCombat)
	if not inCombat and A.queued then
		local position = A.queued
		A.queued = nil
		A:Pick(position, false, AFTER_COMBAT_MS)
	end
end

-- The player chose another quickslot while a choice was waiting for the end of combat: that one counts.
function A.OnCurrentChanged()
	A.queued = nil
end
