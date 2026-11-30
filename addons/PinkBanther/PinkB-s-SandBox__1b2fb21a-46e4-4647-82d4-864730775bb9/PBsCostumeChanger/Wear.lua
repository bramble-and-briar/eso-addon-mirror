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

function A:UseCostumeCollectible(entry, name)
	local id, player = entry.id, GAMEPLAY_ACTOR_CATEGORY_PLAYER
	if not IsCollectibleUnlocked(id) then
		return false, string.format(S.locked, name)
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
			local ok, text = pcall(function()
				return zo_strformat(GetString("SI_COLLECTIBLEUSAGEBLOCKREASON", GetCollectibleBlockReason(id, player)))
			end)
			return false, ok and type(text) == "string" and text ~= "" and text or string.format(S.blocked, name)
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

-- Wear (or take off) entry `index`. `source` is for the status line.
function A:Wear(index, source)
	local entry = self:Entry(index)
	if not entry then
		self:Fail(string.format(S.slotUnused, index))
		return false
	end
	local name = self:EntryName(entry)
	local done, what
	if entry.kind == "collectible" then
		done, what = self:UseCostumeCollectible(entry, name)
	else
		done, what = self:UseCostumeItem(entry, name)
	end
	self.last = string.format("entry %d (%s, %s) from %s: %s", index, entry.kind, name, tostring(source), what)
	if not done then
		self:Fail(what)
	end
	return done
end

A.MARK("Wear")
