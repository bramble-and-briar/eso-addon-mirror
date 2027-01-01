-- The settings panel (LibHarvensAddonSettings): how many entries, and the positions the add-on keeps (8 and up).

local A, S = PBS_QUICK_SLOT, PBS_QUICK_SLOT_STRINGS
local em = EVENT_MANAGER

local CLEAR_WINDOW_MS = 6000
local COUNT_TIMER = A.name .. "_Count"

-- The slider passes every number on its way: act on the one it stops at.
local function OnCountTimer()
	em:UnregisterForUpdate(COUNT_TIMER)
	A:RefreshPanel()
	-- with the records out of use, slot 8 is position 8 again: put its own item back
	local char = A.char
	if not A:Extended() and A:Count() == A.NATIVE and char.loaded and char.loaded ~= A.WORK and char.records[A.WORK] then
		A:Pick(A.WORK, true)
	end
end

function A:SetCount(value)
	self.sv.count = self.Clamp(value, self.MIN_COUNT, self.MAX_COUNT)
	self.sv.position = self.Clamp(self.sv.position, self.WORK, math.max(self.WORK, self.sv.count))
	self:RefreshAssign()
	em:UnregisterForUpdate(COUNT_TIMER)
	em:RegisterForUpdate(COUNT_TIMER, 500, OnCountTimer)
end

local function PositionName(position)
	return string.format(S.position, position)
end

function A:Overview()
	if not self:Extended() then
		return S.overviewNone
	end
	local lines = {}
	for position = self.WORK, self:Count() do
		local rec = self:Record(position)
		if rec then
			local count = self:CountOf(rec)
			lines[#lines + 1] = string.format("%d: %s%s", position, rec.name, count and string.format(" (%d)", count) or "")
		end
	end
	return #lines > 0 and table.concat(lines, "\n") or S.overviewEmpty
end

function A:InitSettings()
	local L = LibHarvensAddonSettings
	local panel = L and L:AddAddon(self.title)
	if not panel then
		return
	end
	self.panel = panel
	panel.author, panel.version, panel.allowDefaults = self.author, self.version, false

	local function later()
		zo_callLater(function()
			A:RefreshPanel()
		end, 50)
	end
	local function positions()
		local items = {}
		for position = self.WORK, math.max(self.WORK, self:Count()) do
			items[#items + 1] = { name = PositionName(position), data = position }
		end
		return items
	end

	panel:AddSetting({ type = L.ST_LABEL, label = S.note })
	panel:AddSetting({
		type = L.ST_SLIDER, label = S.count, min = self.MIN_COUNT, max = self.MAX_COUNT, step = 1, default = self.defaults.count, format = "%d",
		getFunction = function()
			return self:Count()
		end,
		setFunction = function(value)
			self:SetCount(value)
		end,
	})
	panel:AddSetting({
		type = L.ST_LABEL,
		label = function()
			return self:Overview()
		end,
	})

	panel:AddSetting({
		type = L.ST_DROPDOWN, label = S.positionChoice, items = positions,
		getFunction = function()
			return PositionName(self.sv.position)
		end,
		setFunction = function(_, _, item)
			self.sv.position = item.data
			later()
		end,
	})

	-- an item from the backpack, without the game's screen
	local chosen -- a record
	local function itemNames()
		local items, used = { { name = S.itemNone } }, {}
		for _, rec in ipairs(self:QuickslotItems()) do
			-- two potions may share a name: the library finds the current item by its name
			used[rec.name] = (used[rec.name] or 0) + 1
			local name = used[rec.name] > 1 and string.format("%s [%d]", rec.name, used[rec.name]) or rec.name
			items[#items + 1] = { name = name, data = rec }
		end
		return items
	end
	panel:AddSetting({
		type = L.ST_DROPDOWN, label = S.itemChoice, items = itemNames,
		getFunction = function()
			for _, item in ipairs(itemNames()) do
				if chosen and item.data and item.data.key == chosen.key then
					return item.name
				end
			end
			return S.itemNone
		end,
		setFunction = function(_, _, item)
			chosen = item.data
		end,
	})
	panel:AddSetting({
		type = L.ST_BUTTON, label = S.registerLabel, buttonText = S.registerButton,
		clickHandler = function()
			if not self:Extended() then
				self:Note(S.overviewNone)
			elseif not chosen then
				self:Note(S.chooseFirst)
			else
				for slot = 1, self.WORK - 1 do
					local live = self:ReadSlot(slot)
					if live and A.Same(live, chosen) then
						self:Note(S.alreadyNative, chosen.name, slot)
						return
					end
				end
				self:Put(self.sv.position, chosen)
				self:Note(S.registered, self.sv.position, chosen.name)
				chosen = nil
				self:Changed()
			end
		end,
	})

	local target = self.WORK
	panel:AddSetting({
		type = L.ST_DROPDOWN, label = S.exchangeChoice, items = positions,
		getFunction = function()
			target = math.min(target, math.max(self.WORK, self:Count()))
			return PositionName(target)
		end,
		setFunction = function(_, _, item)
			target = item.data
		end,
	})
	panel:AddSetting({
		type = L.ST_BUTTON, label = S.exchangeLabel, buttonText = S.exchangeButton,
		clickHandler = function()
			if target ~= self.sv.position then
				self:Exchange(self.sv.position, target)
				self:Note(S.exchanged, self.sv.position, target)
			end
		end,
	})
	panel:AddSetting({
		type = L.ST_BUTTON, label = S.clearLabel, buttonText = S.clearButton,
		clickHandler = function()
			local position, armed, now = self.sv.position, self.clearArmed, GetGameTimeMilliseconds()
			if not self:Record(position) then
				self:Note(S.positionEmpty, position)
			elseif armed and armed.position == position and now - armed.at <= CLEAR_WINDOW_MS then
				self.clearArmed = nil
				self:Clear(position)
				self:Note(S.cleared, position)
			else
				self.clearArmed = { position = position, at = now }
				self:Note(S.clearAgain, position)
			end
		end,
	})

	-- a console hides the chat while a menu is open: what the buttons say is shown here
	panel:AddSetting({
		type = L.ST_LABEL,
		label = function()
			return #self.log > 0 and table.concat(self.log, "\n") or S.logEmpty
		end,
	})
	panel:AddSetting({
		type = L.ST_BUTTON, label = S.statusLabel, buttonText = S.statusButton,
		clickHandler = function()
			self:PrintStatus()
		end,
	})
	panel:AddSetting({
		type = L.ST_BUTTON, label = S.retryLabel, buttonText = S.retryButton,
		clickHandler = function()
			self:RetryAll()
		end,
	})
end
