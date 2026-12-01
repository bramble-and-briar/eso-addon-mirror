-- The settings panel (LibHarvensAddonSettings): how many entries, arranging and removing them, registering what is worn,
-- and the options. The panel's rows are pooled and shared with other add-ons' panels, so every row reads its value from
-- the saved list. The entry drop-down's items are plain "Entry 1" ...: a registered name must not change the text of an
-- item, because the library looks the current value up among the items it listed before.

local A, S = PBS_COSTUME_CHANGER, PBS_COSTUME_CHANGER_STRINGS

local STATE_TEXT = { worn = S.worn, changed = S.changed, ready = S.ready, locked = S.stateLocked, missing = S.stateMissing, unfit = S.stateUnfit }

-- The entries at a glance: the group of PAGE_SIZE that holds the entry the panel works on (24 lines would not fit a row).
function A:OverviewText()
	local lines = {}
	local count, size = self:SlotCount(), self.PAGE_SIZE
	local first = (math.ceil(self.sv.slot / size) - 1) * size + 1
	local last = math.min(count, first + size - 1)
	if count > size then
		lines[1] = string.format(S.overviewRange, first, last, count)
	end
	for i = first, last do
		local entry = self:Entry(i)
		lines[#lines + 1] = string.format(S.overviewLine, i, entry and A.ShortText(self:EntryName(entry), 20) or S.slotEmpty, (entry and entry.kind == "item" and S.overviewItem or "") .. (entry and self:LooksOf(entry) and S.overviewLooks or ""))
	end
	return table.concat(lines, "\n")
end

function A:SlotInfoText()
	local i = self.sv.slot
	local entry = self:Entry(i)
	if not entry then
		return string.format(S.slotInfoEmpty, i)
	end
	return string.format(S.slotInfo, i, self:EntryName(entry), STATE_TEXT[self:EntryState(entry)] or "") .. self:LooksText(entry)
end

function A:LookNames(looks)
	local names = {}
	for _, name in ipairs(self.LOOKS) do
		if looks[name] and looks[name] > 0 then
			names[#names + 1] = self:LookName(looks[name])
		end
	end
	return #names > 0 and table.concat(names, S.listComma) or S.looksNone
end

-- The looks kept with an entry, by their names; "" when it has none (or the option is off).
function A:LooksText(entry)
	local looks = self:LooksOf(entry)
	return looks and "\n" .. string.format(S.looksInfo, self:LookNames(looks)) or ""
end

-- Keep what is worn now with the entry the panel works on.
function A:UpdateLooks()
	local entry = self:Entry(self.sv.slot)
	if not entry then
		self:Note(string.format(S.slotUnused, self.sv.slot))
	elseif not self.sv.otherLooks then
		self:Note(S.looksOff)
	elseif self:LookKind(entry) then
		self:Note(string.format(S.looksSingle, self:EntryName(entry)))
	else
		self:Note(string.format(S.looksStored, self:EntryName(entry), self:CountLooks(self:StoreLooks(entry))))
	end
end

-- Move the entry the panel works on; the panel stays on it.
function A:MoveSlot(step)
	local from = self.sv.slot
	local to = from + step
	if not self:Swap(from, to) then
		return false
	end
	self:Set("slot", to)
	local entry = self:Entry(to)
	if entry then
		self:Note(string.format(S.moved, self:EntryName(entry), to))
	end
	return true
end

function A:InitSettings()
	local L = LibHarvensAddonSettings
	if not L then
		return
	end
	local panel = L:AddAddon(self.title)
	if not panel then
		return
	end
	self.panel = panel
	panel.author, panel.version, panel.allowDefaults = self.author, self.version, false

	local function refresh()
		self:RefreshPanel()
	end
	local function label(text)
		panel:AddSetting({ type = L.ST_LABEL, label = text })
	end
	local function button(labelText, buttonText, click)
		panel:AddSetting({
			type = L.ST_BUTTON,
			label = labelText,
			buttonText = buttonText,
			clickHandler = function()
				click()
				refresh()
			end,
		})
	end
	local function toggle(key, after)
		panel:AddSetting({
			type = L.ST_CHECKBOX,
			label = S[key],
			default = self.defaults[key],
			getFunction = function()
				return self.sv[key]
			end,
			setFunction = function(value)
				self:Set(key, value)
				if after then
					zo_callLater(function()
						after(value)
					end, 50)
				end
			end,
		})
	end

	label(S.note)
	label(function()
		return self:OverviewText()
	end)

	panel:AddSetting({
		type = L.ST_SLIDER,
		label = S.count,
		min = self.MIN_SLOTS,
		max = self.MAX_SLOTS,
		step = 1,
		default = self.defaults.slotCount,
		format = "%d",
		getFunction = function()
			return self:SlotCount()
		end,
		setFunction = function(value)
			self:Set("slotCount", value)
			zo_callLater(refresh, 50)
		end,
	})

	local function itemName(i)
		return string.format(S.slotItem, i)
	end
	panel:AddSetting({
		type = L.ST_DROPDOWN,
		label = S.slotChoice,
		items = function()
			local items = {}
			for i = 1, self:SlotCount() do
				items[i] = { name = itemName(i), data = i }
			end
			return items
		end,
		getFunction = function()
			return itemName(self.sv.slot)
		end,
		setFunction = function(_, _, item)
			if item and item.data then
				self:Set("slot", item.data)
				-- the rows are redrawn after the drop-down's own callback has returned
				zo_callLater(refresh, 50)
			end
		end,
	})
	label(function()
		return self:SlotInfoText()
	end)
	button(S.upLabel, S.upButton, function()
		self:MoveSlot(-1)
	end)
	button(S.downLabel, S.downButton, function()
		self:MoveSlot(1)
	end)
	button(S.clearLabel, S.clearButton, function()
		local entry = self:Unregister(self.sv.slot)
		if entry then
			self:Note(string.format(S.removed, self:EntryName(entry)))
		end
	end)
	button(S.looksLabel, S.looksButton, function()
		self:UpdateLooks()
	end)
	button(S.addWornLabel, S.addWornButton, function()
		self:RegisterWorn()
	end)
	-- a console hides the chat window while a menu is open, so what the actions said is shown here
	label(function()
		return self:LogText()
	end)

	toggle("takeOff")
	toggle("otherLooks", function()
		self:OtherLooksSwitched()
		refresh()
	end)
	label(function()
		return self:BaseText()
	end)
	button(S.baseLabel, S.baseButton, function()
		self:StoreBase()
	end)
	toggle("perCharacter", refresh)
	toggle("wheelFirst")
	toggle("wheel", function(value)
		-- turning the page on needs no reload; turning it off does (other add-ons' pages may have learned it)
		if value then
			self:RetryWheel()
		end
	end)

	button(S.statusLabel, S.statusButton, function()
		self:PrintStatus()
	end)
	button(S.retryLabel, S.retryButton, function()
		self:Retry()
		self:Print(S.retried)
		self:RetryWheel()
	end)
end

A.MARK("Settings")
