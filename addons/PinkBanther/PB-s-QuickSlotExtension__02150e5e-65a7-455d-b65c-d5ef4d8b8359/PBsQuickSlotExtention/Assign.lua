-- The game's own screen for putting an item into a quickslot (inventory, "Assign to quickslot"), with as many
-- places as the wheel has.
--
-- ZO_AssignableUtilityWheel_Gamepad:Show adds the entries self.slots[1 .. self.data.numSlots], and assigning sends the
-- item to the chosen entry's slotIndex. Both are plain data, so the screen is extended without touching its code:
--
--   * data.numSlots is the player's number;
--   * slots[9 ...] come from a table behind the client's (__index is a table, so no add-on function runs when the client
--     reads them). They are not put into `slots` itself, because the client walks that with pairs() and asks the
--     engine about every key -- and the engine has no slot 9;
--   * their slotIndex is 8. So the client's own, trusted code puts the item into slot 8, in combat as well, and what is left to
--     do here is to remember which place the player had chosen (`latch`).
--
-- The assign function itself is not hooked: it makes the protected call.

local A, S = PBS_QUICK_SLOT, PBS_QUICK_SLOT_STRINGS

A.assign = {
	installed = false, why = "not installed yet", errors = 0, extras = {},
	onOff = function()
		-- without the hooks a place beyond 8 would not be remembered: give the client its own number back
		A.assign.wheel.data.numSlots = A.NATIVE
	end,
}

local PANEL_RADIUS = 175 -- ZO_RadialMenuPanelSize_Gamepad is 350 x 350

function A:InstallAssign()
	local a = self.assign
	if a.installed then
		return
	end
	local wheel, class = GAMEPAD_QUICKSLOT and GAMEPAD_QUICKSLOT.wheel, ZO_AssignableUtilityWheel_Gamepad
	if type(SecurePostHook) ~= "function" then
		a.why = "SecurePostHook does not exist"
		return
	end
	if type(wheel) ~= "table" or type(class) ~= "table" or type(wheel.data) ~= "table" or type(wheel.slots) ~= "table" or type(wheel.radialMenu) ~= "table" then
		a.why = "the client's quickslot screen is not as expected"
		return
	end
	if type(rawget(class, "DoSlotUpdate")) ~= "function" or type(rawget(class, "OnSelectionChanged")) ~= "function"
		or wheel.data.numSlots ~= self.NATIVE or wheel.data.startSlotIndex or #wheel.slots ~= self.NATIVE or getmetatable(wheel.slots) ~= nil then
		a.why = "the client's quickslot screen has changed"
		return
	end
	a.wheel = wheel
	setmetatable(wheel.slots, { __index = a.extras })

	local Guarded = self.Guarded
	self.HookAfter(wheel, class, "DoSlotUpdate", function(self, slot, playAnimation)
		if self == a.wheel and self.radialMenu:IsShown() then
			Guarded(a, A.OnAssignUpdate, A, slot, playAnimation)
		end
	end)
	self.HookAfter(wheel, class, "OnSelectionChanged", function(self, entry)
		if self == a.wheel and entry then
			Guarded(a, A.OnAssignSelection, A, entry)
		end
	end)
	a.installed, a.why = true, "installed"
	self:RefreshAssign()
end

function A:AssignShown()
	local wheel = self.assign.wheel
	return wheel ~= nil and wheel.radialMenu:IsShown()
end

-- Bring the places behind the client's table up to date. They are complete before the client is told the number.
function A:RefreshAssign()
	local a = self.assign
	if not a.installed or a.off then
		return
	end
	-- this screen is not used with the toggleable wheels, so it always has the full number
	local count = self:Paused() and self.NATIVE or self:Count()
	for position = self.NATIVE + 1, self.MAX_COUNT do
		local rec = self:Record(position)
		a.extras[position] = {
			name = rec and rec.name or ZO_UTILITY_SLOT_EMPTY_STRING or S.empty,
			icon = rec and rec.icon or self.EMPTY_ICON,
			slotIndex = self.WORK,
			pbqs = position,
		}
	end
	a.wheel.data.numSlots = count
end

-- The client laid the screen out again (a slot changed, or it has just opened).
function A:OnAssignUpdate(slot, playAnimation)
	if slot == self.WORK then
		self:OnWorkSlot()
	end
	self:PaintAssign()
	if slot == self.WORK and playAnimation then
		self:MoveSparkle()
	end
end

-- Draw positions 8 and up as what they are: for the client they are all slot 8.
function A:PaintAssign()
	local a = self.assign
	local entries = a.wheel.radialMenu.entries
	local size = A.IconSize(#entries, PANEL_RADIUS)
	for _, entry in ipairs(entries) do
		if entry.control then
			entry.control:SetDimensions(size, size)
		end
	end
	if not self:Extended() then
		return
	end
	local loaded = self:LoadedPosition()
	for position = self.WORK, #entries do
		local entry, rec = entries[position], self:Record(position)
		local name = rec and rec.name or ZO_UTILITY_SLOT_EMPTY_STRING or S.empty
		local icon = rec and rec.icon or self.EMPTY_ICON
		entry.name, entry.inactiveIcon, entry.activeIcon = name, icon, icon
		entry.data = { name = name, icon = icon, slotIndex = self.WORK, pbqs = position }
		local control = entry.control
		if control then
			control.icon:SetTexture(icon)
			if position ~= loaded then
				local count = rec and self:CountOf(rec)
				self.DressEntry(control, count, count == 0)
			end
		end
	end
end

-- The player moved to another entry.
function A:OnAssignSelection(entry)
	local a = self.assign
	local position = entry.data.pbqs or entry.data.slotIndex
	-- assigning clears the pending item at once, the slot changes a moment later: from then on the latch stands still
	if a.wheel.pendingSlotData ~= nil then
		a.latch = position
	end
	if position < self.WORK or not self:Extended() or position == self:LoadedPosition() then
		return
	end
	-- the client has laid out slot 8's tooltip
	local tooltips, where = GAMEPAD_TOOLTIPS, a.wheel.tooltipType
	local rec = self:Record(position)
	tooltips:ClearTooltip(where)
	if not rec then
		return
	end
	if rec.kind == "item" then
		tooltips:LayoutItemWithStackCountSimple(where, rec.link, ZO_ITEM_TOOLTIP_INVENTORY_TITLE_COUNT)
	elseif rec.kind == "collectible" then
		tooltips:LayoutCollectibleFromLink(where, rec.link)
	elseif rec.kind == "quest" then
		tooltips:LayoutQuestItem(where, rec.id)
	elseif rec.kind == "emote" then
		tooltips:LayoutUtilityWheelEmote(where, rec.id)
	elseif rec.kind == "quickchat" then
		tooltips:LayoutUtilityWheelQuickChat(where, rec.id)
	end
end

-- Slot 8 has just been filled: was it this screen, and for which position?
function A:TakeAssignedPosition()
	local a = self.assign
	local position = a.latch
	if not position or not self:AssignShown() or a.wheel.pendingSlotData ~= nil then
		return nil
	end
	a.latch = nil
	if position < self.WORK or position > self:Count() then
		return nil
	end
	a.sparkle = position
	return position
end

-- The client plays its "assigned" sparkle (whose end closes the screen) on the last entry it knows as slot 8.
function A:MoveSparkle()
	local a = self.assign
	local position = a.sparkle
	a.sparkle = nil
	local entry = position and a.wheel.radialMenu.entries[position]
	local played = a.wheel.radialEntryControls[self.WORK]
	if entry and entry.control and played and entry.control ~= played then
		local anim = played.icon and played.icon.animData
		if anim then
			anim.sparkle:SetHidden(true) -- its timeline runs on and closes the screen
			ZO_PlaySparkleAnimation(entry.control)
		end
	end
end
