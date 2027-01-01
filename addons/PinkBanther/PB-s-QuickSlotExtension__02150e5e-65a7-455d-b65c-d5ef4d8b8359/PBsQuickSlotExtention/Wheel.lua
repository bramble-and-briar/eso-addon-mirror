-- The quickslot page of the utility wheel (hold D-pad up).
--
-- The client's code is not wrapped: a client closure made while an add-on frame is on the stack is untrusted for good,
-- and PopulateMenu makes the callbacks that use the player's quickslots. As in PB's Quick Chat and PB's Equipment
-- Changer, SecurePostHook runs after the client and edits plain data: ZO_RadialMenu lays out whatever its entry
-- list holds when it is shown, which is after PopulateMenu (ZO_RadialMenuController:ShowMenu).
--
-- Every entry added here keeps data.slotNum at 8, a slot that exists: the client's setup of an entry asks the engine
-- about that number. What it then draws (count, cooldown, "current" mark) is put right after SetupEntryControl.

local A, S = PBS_QUICK_SLOT, PBS_QUICK_SLOT_STRINGS

A.wheel = { installed = false, why = "not installed yet", errors = 0, resized = {} }

local HUD_RADIUS = 250 -- ZO_RadialMenuHUDSize_Gamepad is 500 x 500
local MAX_HOOK_ERRORS = 3

-- One callback per position, made while the file loads.
local callbacks = {}
for position = A.WORK, A.MAX_COUNT do
	callbacks[position] = function()
		A:Pick(position)
	end
end

-- Run a hook body so that an error in it never reaches the client; after a few the hooks do nothing any more.
function A.Guarded(part, fn, ...)
	if part.off then
		return
	end
	local ok, err = pcall(fn, ...)
	if not ok then
		part.errors = part.errors + 1
		part.lastError = tostring(err)
		if part.errors >= MAX_HOOK_ERRORS then
			part.off = true
			part.why = "switched off after errors: " .. part.lastError
			if part.onOff then
				part.onOff()
			end
		end
	end
end

-- Put a hook on the class, or on the object when another add-on has put its own there already (that one holds the
-- class's function as it was and would never run a later class hook).
function A.HookAfter(object, class, name, fn)
	if type(rawget(object, name)) == "function" then
		SecurePostHook(object, name, fn)
	else
		SecurePostHook(class, name, fn)
	end
end

function A:InstallWheel()
	local w = self.wheel
	if w.installed then
		return
	end
	if self.sv.probe.wheel == "bad" then
		w.why = S.whyEarlier
		return
	end
	local wheel, shared, gamepad = UTILITY_WHEEL_GAMEPAD, ZO_UtilityWheel_Shared, ZO_UtilityWheel_Gamepad
	if type(SecurePostHook) ~= "function" then
		w.why = "SecurePostHook does not exist"
		return
	end
	if type(wheel) ~= "table" or type(shared) ~= "table" or type(gamepad) ~= "table" or type(wheel.menu) ~= "table" or type(wheel.menu.entries) ~= "table" then
		w.why = "the client's utility wheel is not as expected"
		return
	end
	if type(rawget(shared, "PopulateMenu")) ~= "function" or type(rawget(gamepad, "SetupEntryControl")) ~= "function" or type(rawget(gamepad, "StopInteraction")) ~= "function" then
		w.why = "the client's utility wheel functions are not as expected"
		return
	end

	local Guarded = self.Guarded
	self.HookAfter(wheel, shared, "PopulateMenu", function(self)
		if self == UTILITY_WHEEL_GAMEPAD then
			w.size = 64
			if self:GetHotbarCategory() == HOTBAR_CATEGORY_QUICKSLOT_WHEEL then
				Guarded(w, A.FillPage, A, self.menu.entries)
			end
		end
	end)
	self.HookAfter(wheel, gamepad, "SetupEntryControl", function(self, control, data)
		if self == UTILITY_WHEEL_GAMEPAD then
			Guarded(w, A.TouchEntry, A, control, data)
		end
	end)
	self.HookAfter(wheel, gamepad, "StopInteraction", function()
		if A.sv.pending == "wheel" then
			A.sv.pending, A.sv.strikes.wheel = nil, nil
		end
	end)
	w.installed, w.why = true, "installed"
end

-- The client has just filled the list with its eight slots.
function A:FillPage(entries)
	local shown, limited = self:Shown()
	local w = self.wheel
	w.shown, w.limited = shown, limited
	if shown == self.NATIVE and not self:Extended() then
		return
	end
	if #entries ~= self.NATIVE then
		error(string.format("the client built %d entries", #entries))
	end
	if shown < self.NATIVE then
		for i = self.NATIVE, shown + 1, -1 do
			entries[i] = nil
		end
		return
	end

	self.sv.pending = "wheel" -- cleared when the wheel closes
	-- Everything that can fail comes first, into a list of our own; then the client's list is written.
	local native = entries[self.WORK]
	local loaded = self:LoadedPosition()
	local plan = {}
	for position = self.WORK, shown do
		local rec = self:Record(position)
		if rec and position == loaded then
			-- the client's own entry for slot 8, callback included, wherever it belongs on the page
			plan[position] = {
				name = native.name, inactiveIcon = native.inactiveIcon, activeIcon = native.activeIcon, callback = native.callback,
				data = { slotNum = self.WORK, name = rec.name, pbqs = position, live = true },
			}
		elseif rec then
			plan[position] = {
				name = A.WheelName(rec), inactiveIcon = rec.icon, activeIcon = rec.icon, callback = callbacks[position],
				data = { slotNum = self.WORK, name = rec.name, pbqs = position, count = self:CountOf(rec), locked = IsUnitInCombat("player") },
			}
		else
			plan[position] = {
				name = ZO_UTILITY_SLOT_EMPTY_STRING or S.empty, inactiveIcon = self.EMPTY_ICON, activeIcon = self.EMPTY_ICON,
				data = { slotNum = self.WORK, name = S.empty, pbqs = position },
			}
		end
	end
	for position = self.WORK, shown do
		entries[position] = plan[position]
	end
	w.size = A.IconSize(shown, HUD_RADIUS)
end

-- The client has set up an entry's control (of any page: the controls are pooled).
function A:TouchEntry(control, data)
	local w = self.wheel
	if (w.resized[control] or 64) ~= (w.size or 64) then
		control:SetDimensions(w.size, w.size)
		w.resized[control] = w.size
	end
	if data.pbqs and not data.live then
		self.DressEntry(control, data.count, data.locked or data.count == 0)
	end
end

-- Take back what the client drew for slot 8 and show the record's own count; grey means "not now".
function A.DressEntry(control, count, grey)
	ZO_SetupSelectableItemRadialMenuEntryTemplate(control, false, count)
	control.icon:SetDesaturation(grey and 1 or 0)
	if control.cooldown then
		control.cooldown:ResetCooldown()
		control.cooldown:SetHidden(true)
	end
end
