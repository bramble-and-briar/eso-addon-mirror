-- Wearing a registered costume.
--
-- A collectible: UseCollectible(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER), what the Collections screen's own button calls.
-- Using the active one puts it away. The client greys its button out and shows the reason when the game would
-- refuse; the same questions are asked here first and the same words are shown. When the game refuses after that, it
-- shows its own line (alerthandlers.lua, EVENT_COLLECTIBLE_USE_RESULT).
--
-- An item of the costume slot: RequestEquipItem / RequestUnequipItem on EQUIP_SLOT_COSTUME. The game answers nothing,
-- so a moment later the slot is looked at and a line is shown when it did not change.
--
-- THE LOOKS KEPT WITH A COSTUME (hair, markings, hat ...) are collectibles too, and the game takes one request at a
-- time (COLLECTIBLE_USAGE_BLOCK_REASON_COLLECTIBLE_ALREADY_QUEUED, _ON_COOLDOWN). So they are a list of steps behind the
-- costume, worked off by one timer: ask for one, look until it is worn, go on to the next. Using an active collectible
-- takes it off, so nothing is ever asked for twice without an answer from the game (EVENT_COLLECTIBLE_USE_RESULT) that
-- the first request was refused.
--
-- None of the three is marked private or protected in ESOUIDocumentation.txt, but the markers are not reliable: the
-- game is asked first (IsPrivateFunction / IsProtectedFunction), a private one is never even read as a global (that
-- alone raises the UI error, measured on PS5 with UseItem), and a protected one goes through CallSecureProtected
-- directly, with no pcall around it.

local A, S = PBS_COSTUME_CHANGER, PBS_COSTUME_CHANGER_STRINGS

local CHECK_MS = 2000

A.last = nil -- what the last use did, for /pbcos status

-- Call a game function by name, or say why not. Never wrapped in pcall (see above).
local function Invoke(name, ...)
	if type(IsPrivateFunction) == "function" and IsPrivateFunction(name) then
		return false, "private: " .. name
	end
	if type(IsProtectedFunction) == "function" and IsProtectedFunction(name) then
		if type(CallSecureProtected) ~= "function" then
			return false, "protected: " .. name
		end
		local ok = CallSecureProtected(name, ...)
		if ok == false then
			return false, "protected: " .. name
		end
		return true
	end
	if type(_G[name]) ~= "function" then
		return false, "missing: " .. name
	end
	_G[name](...)
	return true
end

local function BlockText(id, name)
	local ok, text = pcall(function()
		return zo_strformat(GetString("SI_COLLECTIBLEUSAGEBLOCKREASON", GetCollectibleBlockReason(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)))
	end)
	return ok and type(text) == "string" and text ~= "" and text or string.format(S.blocked, name)
end

function A:UseCostumeCollectible(entry, name)
	local id, player = entry.id, GAMEPLAY_ACTOR_CATEGORY_PLAYER
	local state = self:EntryState(entry)
	if state == "locked" or state == "unfit" then
		return false, string.format(S[state], name)
	end
	if IsCollectibleActive(id, player) then
		if not self.sv.takeOff then
			return true, "already worn"
		end
	else
		if (GetCollectibleCooldownAndDuration(id) or 0) > 0 then
			return false, string.format(S.cooldown, name)
		end
		if IsCollectibleBlocked(id, player) then
			return false, BlockText(id, name)
		end
	end
	local done, why = Invoke("UseCollectible", id, player)
	if not done then
		return false, string.format(S.refused, why)
	end
	return true, "used"
end

function A:UseCostumeItem(entry, name)
	local bag, slot = self:FindItem(entry)
	if not bag then
		return false, string.format(S.missing, name)
	end
	local worn = bag == BAG_WORN
	if worn and not self.sv.takeOff then
		return true, "already worn"
	end
	if IsUnitInCombat("player") then
		return false, S.inCombat
	end
	local done, why
	if worn then
		if GetNumBagFreeSlots(BAG_BACKPACK) < 1 then
			return false, string.format(S.noSpace, name)
		end
		done, why = Invoke("RequestUnequipItem", BAG_WORN, EQUIP_SLOT_COSTUME)
	else
		-- the game's own screen asks the player before an item is bound by equipping it; here nobody would be asked
		if type(ZO_InventorySlot_WillItemBecomeBoundOnEquip) == "function" and ZO_InventorySlot_WillItemBecomeBoundOnEquip(bag, slot) then
			return false, string.format(S.wouldBind, name)
		end
		done, why = Invoke("RequestEquipItem", bag, slot, BAG_WORN, EQUIP_SLOT_COSTUME)
	end
	if not done then
		return false, string.format(S.refused, why)
	end
	zo_callLater(function()
		local nowWorn = self:FindItem(entry) == BAG_WORN
		if nowWorn == worn then
			self.last = (self.last or "") .. "; unchanged after " .. CHECK_MS .. " ms"
			self:Fail(string.format(S.didNotTake, name))
		end
	end, CHECK_MS)
	return true, worn and "unequip asked" or "equip asked"
end

-- ---------------------------------------------------------------------------------------
-- The looks
-- ---------------------------------------------------------------------------------------

local UPDATE, USE_RESULT = A.name .. "Looks", A.name .. "LooksResult"
local STEP_MS = 200 -- how often the list is looked at
local GAP_MS = 300 -- between the game's last answer and the next request
local TAKE_MS = 4000 -- a request that did not show by then has failed
local READY_MS = 15000 -- how long to wait for a cooldown
local MAX_REFUSED = 5

local job -- { name, steps, at, sent, notBefore, since, refused, done, failed, skipped }
local failed = {} -- "HAIR 2345" -> true: was tried and did not take

local function StepKey(step)
	return step.name .. " " .. step.id
end

function A:LookFailed(step)
	return failed[StepKey(step)] == true
end

function A:LookName(id)
	return self:EntryName({ kind = "collectible", id = id })
end

local function StepName(step)
	local id = step.id > 0 and step.id or step.was
	return id and id > 0 and A:LookName(id) or step.name
end

-- Reasons that pass by themselves in a moment.
local function IsPassing(reason)
	return reason ~= nil and (reason == COLLECTIBLE_USAGE_BLOCK_REASON_ON_COOLDOWN or reason == COLLECTIBLE_USAGE_BLOCK_REASON_COLLECTIBLE_ALREADY_QUEUED
		or reason == COLLECTIBLE_USAGE_BLOCK_REASON_IN_AIR)
end

-- Is the step's result there?
local function StepDone(step)
	if step.costume then
		return IsCollectibleActive(step.id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
	end
	return A:ActiveLook(step.name) == step.id
end

local function StopLooks(how, replaced)
	local ended = job
	if not ended then
		return nil
	end
	job = nil
	EVENT_MANAGER:UnregisterForUpdate(UPDATE)
	EVENT_MANAGER:UnregisterForEvent(USE_RESULT, EVENT_COLLECTIBLE_USE_RESULT)
	A.lastLooks = string.format("%s: %s; changed %d, skipped: %s, failed: %s", ended.name, how, ended.done,
		#ended.skipped > 0 and table.concat(ended.skipped, ", ") or "-", #ended.failed > 0 and table.concat(ended.failed, ", ") or "-")
	if ended.restore and not replaced then
		A:RestoreEnded()
	else
		A:ScheduleCheck()
	end
	return ended
end

function A:LooksBusy()
	return job ~= nil
end

-- On to the next step. `list` is where a step that was not done is noted (job.failed or job.skipped).
local function NextStep(step, list, now)
	if list then
		list[#list + 1] = StepName(step)
		if list == job.failed then
			failed[StepKey(step)] = true
		end
	else
		failed[StepKey(step)] = nil
		if job.sent and not step.costume then
			job.done = job.done + 1
		end
	end
	if job.sent then
		job.notBefore = now + GAP_MS
	end
	job.at, job.sent, job.refused, job.since = job.at + 1, nil, 0, now
end

-- What a step that is not done yet has to wait for, or why it cannot be done: "wait", "failed", "skipped" or nil (go).
local function Obstacle(step, id, off)
	if not off and not step.costume and not A:CanUseLook(id) then
		return "skipped"
	elseif (GetCollectibleCooldownAndDuration(id) or 0) > 0 then
		return "wait"
	elseif not off and IsCollectibleBlocked(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER) then
		return IsPassing(GetCollectibleBlockReason(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)) and "wait" or "failed"
	end
	return nil
end

local function Finish()
	local ended = StopLooks("finished")
	if #ended.failed > 0 then
		A:Fail(string.format(S.looksFailed, ended.name, table.concat(ended.failed, S.listComma)))
	elseif #ended.skipped > 0 then
		A:Note(string.format(S.looksSkipped, ended.name, table.concat(ended.skipped, S.listComma)))
	end
end

-- Work on the list: one request at most. Made once, at load (not inside a screen's callback).
local function Work()
	local now = GetGameTimeMilliseconds()
	while job do
		local step = job.steps[job.at]
		if not step then
			return Finish()
		end
		local failure
		if StepDone(step) then
			NextStep(step, nil, now)
		elseif job.sent then
			if now - job.sent < TAKE_MS then
				return
			end
			failure = "failed"
		elseif now < job.notBefore then
			return
		else
			-- what is asked for: the thing to wear, or the thing worn now, which is put away by using it
			local off = step.id == 0
			local id = off and A:ActiveLook(step.name) or step.id
			step.was = id
			failure = Obstacle(step, id, off)
			if failure == "wait" then
				if now - job.since < READY_MS then
					return
				end
				failure = "failed"
			end
			if not failure then
				job.sent = now
				local done, why = Invoke("UseCollectible", id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
				if not done then
					StopLooks(why)
					A:Fail(string.format(S.refused, why))
				end
				return
			end
		end
		if failure and step.costume then
			-- without the costume there is nothing to dress for
			local ended = StopLooks("the costume could not be worn")
			local blocked = not ended.sent and IsCollectibleBlocked(step.id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
			A:Fail(blocked and BlockText(step.id, ended.name) or string.format(ended.sent and S.didNotTake or S.cooldown, ended.name))
		elseif failure then
			NextStep(step, failure == "failed" and job.failed or job.skipped, now)
		end
	end
end

-- The game's answer to a request. A refusal that passes by itself is asked again a little later.
local function OnUseResult(_, result)
	if not (job and job.sent) or result == COLLECTIBLE_USAGE_BLOCK_REASON_NOT_BLOCKED then
		return
	end
	local step = job.steps[job.at]
	if not step or StepDone(step) then
		return
	end
	job.refused = job.refused + 1
	if IsPassing(result) and job.refused < MAX_REFUSED then
		job.sent, job.notBefore = nil, GetGameTimeMilliseconds() + 1000
	else
		job.sent = GetGameTimeMilliseconds() - TAKE_MS -- given up at the next look
	end
end

-- Wear a set. `costume` is the collectible that goes on first, or nil when the costume is on (or is an item, which was
-- asked for already). `restore`: the looks without a costume are put back (Undress.lua).
function A:StartLooks(name, looks, costume, restore)
	local now = GetGameTimeMilliseconds()
	StopLooks("replaced by another choice", true)
	local steps = self:LookSteps(looks)
	if costume then
		table.insert(steps, 1, { name = "COSTUME", id = costume, costume = true })
	end
	job = {
		name = name,
		restore = restore,
		steps = steps,
		at = 1,
		notBefore = now,
		since = now,
		refused = 0,
		done = 0,
		failed = {},
		skipped = {},
	}
	EVENT_MANAGER:RegisterForEvent(USE_RESULT, EVENT_COLLECTIBLE_USE_RESULT, OnUseResult)
	EVENT_MANAGER:RegisterForUpdate(UPDATE, STEP_MS, Work)
	Work()
end

-- Wear (or take off) a single look. While a list of looks is being worked off, it becomes part of that list: the rest of
-- the list goes on, and what the list had for that kind is dropped.
function A:UseLook(entry, name, kind)
	local active = IsCollectibleActive(entry.id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
	local target = active and self.sv.takeOff and 0 or entry.id
	if not job then
		local done, what = self:UseCostumeCollectible(entry, name)
		if done then
			self:LookChosen(kind, target)
		end
		return done, what
	end
	if not IsCollectibleUnlocked(entry.id) then
		return false, string.format(S.locked, name)
	elseif target ~= 0 and not self:CanUseLook(entry.id) then
		return false, string.format(S.unfit, name)
	end
	local steps = job.steps
	for i = #steps, job.sent and job.at + 1 or job.at, -1 do
		if steps[i].name == kind then
			table.remove(steps, i)
		end
	end
	steps[#steps + 1] = { name = kind, id = target }
	if job.restore then
		self:LookChosen(kind, target)
	end
	return true, "added to the looks being changed"
end

-- Wear (or take off) entry `index`. `source` is for the status line.
function A:Wear(index, source)
	local entry = self:Entry(index)
	if not entry then
		self:Fail(string.format(S.slotUnused, index))
		return false
	end
	local name = self:EntryName(entry)
	local looks = self:LooksOf(entry)
	local state = looks and self:EntryState(entry)
	local done, what
	self:BeforeWear()
	local kind = self:LookKind(entry)
	if kind then
		done, what = self:UseLook(entry, name, kind)
	elseif state == "changed" or (state == "ready" and entry.kind == "collectible") then
		-- "changed": the costume is on and stays, only its looks are put on
		done, what = true, "asked, with looks"
		self:MarkDressed()
		self:StartLooks(name, looks, state == "ready" and entry.id or nil)
	else
		StopLooks("another choice", true)
		if entry.kind == "collectible" then
			done, what = self:UseCostumeCollectible(entry, name)
		else
			done, what = self:UseCostumeItem(entry, name)
			if done and state == "ready" then
				self:MarkDressed()
				self:StartLooks(name, looks, nil)
			end
		end
	end
	self.last = string.format("entry %d (%s, %s) from %s: %s", index, entry.kind, name, tostring(source), what)
	if not done then
		self:Fail(what)
	end
	self:ScheduleCheck()
	return done
end

A.MARK("Wear")
