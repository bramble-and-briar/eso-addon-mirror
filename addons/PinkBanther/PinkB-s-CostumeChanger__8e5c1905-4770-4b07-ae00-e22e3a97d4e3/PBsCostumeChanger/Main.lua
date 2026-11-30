local A, S = PBS_COSTUME_CHANGER, PBS_COSTUME_CHANGER_STRINGS
local em = EVENT_MANAGER

-- ---------------------------------------------------------------------------------------
-- Output
--
-- A message printed at EVENT_ADD_ON_LOADED is thrown away because chat is not up yet, so anything user-facing is either
-- a command response or fires on EVENT_PLAYER_ACTIVATED. A console hides the chat window while a menu is open, so every
-- message is also kept in a short log that the panel shows.
--   Note()  the log only      Print()  the log and the chat
--   Tell()  the log and a line on the screen      Fail()  all three
-- ---------------------------------------------------------------------------------------

local PREFIX = "|cFF69B4" .. A.chatName .. "|r: "
local LOG_LINES = 6

A.log = {}

local function Format(text, ...)
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, text, ...)
		return ok and formatted or text
	end
	return text
end

function A:Note(text, ...)
	local log = self.log
	log[#log + 1] = Format(text, ...)
	while #log > LOG_LINES do
		table.remove(log, 1)
	end
	self:RefreshPanel()
end

function A:Print(text, ...)
	text = Format(text, ...)
	self:Note("%s", text)
	self:Say(PREFIX .. text)
end

function A:Alert(text)
	if ZO_Alert and UI_ALERT_CATEGORY_ALERT then
		pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, SOUNDS and SOUNDS.NONE or nil, text)
	end
end

function A:Tell(text)
	self:Note("%s", text)
	self:Alert(text)
end

function A:Fail(text)
	self:Print("%s", text)
	self:Alert(text)
end

function A:LogText()
	if #self.log == 0 then
		return S.logEmpty
	end
	return table.concat(self.log, "\n")
end

function A:RefreshPanel()
	local panel = self.panel
	if not (panel and panel.selected and panel.UpdateControls) then
		return
	end
	-- only while the library's settings screen is up: its rows are pooled and shared with other add-ons' panels
	local scene = LibHarvensAddonSettings and LibHarvensAddonSettings.scene
	if type(scene) == "table" and type(scene.IsShowing) == "function" and not scene:IsShowing() then
		return
	end
	pcall(panel.UpdateControls, panel)
end

-- ---------------------------------------------------------------------------------------
-- /pbcos status
-- ---------------------------------------------------------------------------------------

function A:ListLines()
	local lines = {}
	local items = self:HasItemEntries() and self:CostumeItems() or nil
	for i = 1, self:SlotCount() do
		local entry = self:Entry(i)
		if entry then
			lines[#lines + 1] = string.format("%d: %s (%s, %s)%s", i, self:EntryName(entry), entry.kind == "item" and "item" or ("id " .. entry.id), self:EntryState(entry, items), self:LooksOf(entry) and " + looks: " .. self:CountLooks(self:LooksOf(entry)) or "")
		end
	end
	return lines
end

function A:StatusLines()
	local lines = { self.title }
	local function add(list)
		for _, line in ipairs(list) do
			lines[#lines + 1] = line
		end
	end
	add(self:ListLines())
	add(self:WheelStatusLines())
	add(self:KeybindStatusLines())
	lines[#lines + 1] = "last use: " .. tostring(self.last or "-")
	local base = self.Base()
	lines[#lines + 1] = string.format("looks without a costume: %s; state: %s", base.looks and self:CountLooks(base.looks) or "not known", base.state or "no costume")
	lines[#lines + 1] = "last looks: " .. tostring(self.lastLooks or "-")
	local function asked(name)
		local private = type(IsPrivateFunction) == "function" and IsPrivateFunction(name)
		local protected = type(IsProtectedFunction) == "function" and IsProtectedFunction(name)
		return name .. "=" .. (private and "private" or protected and "protected" or "open")
	end
	lines[#lines + 1] = "game calls: " .. table.concat({ asked("UseCollectible"), asked("RequestEquipItem"), asked("RequestUnequipItem") }, " ")
	local sv = self.sv
	lines[#lines + 1] = string.format("options: entries=%d wheel=%s first=%s takeOff=%s otherLooks=%s perCharacter=%s; left over at start-up: %s; started by %s; start errors: %s",
		self:SlotCount(), tostring(sv.wheel), tostring(sv.wheelFirst), tostring(sv.takeOff), tostring(sv.otherLooks), tostring(sv.perCharacter), tostring(self.leftOver or "-"), tostring(self.startedBy), tostring(self.startError or "-"))
	return lines
end

function A:PrintStatus()
	for _, line in ipairs(self:StatusLines()) do
		self:Print("%s", line)
	end
end

-- ---------------------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------------------

function A:PrintHelp()
	for line in S.help:gmatch("[^\n]+") do
		self:Print("%s", line)
	end
end

function A:Command(input)
	local words = A.SplitWords(input)
	local verb = A.LowerAscii(words[1])
	local function slot(position)
		local number = tonumber(words[position])
		if number and number == math.floor(number) and number >= 1 and number <= self:SlotCount() then
			return number
		end
		self:Print(S.noSuchSlot, self:SlotCount())
		return nil
	end

	if verb == "list" then
		local lines = self:ListLines()
		for _, line in ipairs(lines) do
			self:Print("%s", line)
		end
		if #lines == 0 then
			self:Print(S.noneSaved)
		end
	elseif verb == "wear" then
		local number = slot(2)
		if number then
			self:Wear(number, "command")
		end
	elseif verb == "add" then
		self:RegisterWorn()
	elseif verb == "looks" then
		local number = slot(2)
		if number then
			self:Set("slot", number)
			self:UpdateLooks()
			self:Print("%s", self.log[#self.log])
		end
	elseif verb == "remove" then
		local number = slot(2)
		if number then
			local entry = self:Unregister(number)
			if entry then
				self:Print(S.removed, self:EntryName(entry))
			else
				self:Print(S.slotUnused, number)
			end
		end
	elseif verb == "move" then
		local from = slot(2)
		local to = from and slot(3)
		if to then
			local entry = self:Entry(from)
			if not entry then
				self:Print(S.slotUnused, from)
			elseif self:Swap(from, to) then
				self:Print(S.moved, self:EntryName(entry), to)
			end
		end
	elseif verb == "count" and tonumber(words[2]) then
		self:Set("slotCount", tonumber(words[2]))
		self:Print(S.countSet, self:SlotCount())
		local _, limited = self:WheelEntryCount()
		if limited then
			self:Print(S.countLimited, self.TOGGLABLE_LIMIT)
		end
	elseif verb == "wheel" and (words[2] == "on" or words[2] == "off") then
		local on = words[2] == "on"
		self:Set("wheel", on)
		self:Print(on and S.wheelOn or S.wheelOff)
		if on then
			self:RetryWheel()
		end
	elseif verb == "status" then
		self:PrintStatus()
	elseif verb == "retry" then
		self:Retry()
		self:Print(S.retried)
		self:RetryWheel()
	else
		self:PrintHelp()
	end
end

-- ---------------------------------------------------------------------------------------
-- Start-up
-- ---------------------------------------------------------------------------------------

local function Step(name, fn)
	local ok, err = pcall(fn)
	if not ok then
		A.startError = name .. ": " .. tostring(err)
	end
	return ok
end

local function Start(by)
	if A.sv then
		return
	end
	if not Step("saved variables", function()
		A.sv = ZO_SavedVars:NewAccountWide("PBsCostumeChanger_Data", 1, nil, A.defaults)
		A:Sanitize()
	end) then
		return
	end
	Step("constants", function()
		A:ResolveConstants()
	end)
	A.started, A.startedBy = true, by
	Step("settings", function()
		A:InitSettings()
	end)
end

local function OnLoaded(_, addonName)
	if addonName ~= A.name then
		return
	end
	em:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)
	Start("the add-on loaded event")
end

local bannerShown = false

local function OnActivated()
	Start("player activation") -- only when the loaded event never came under this add-on's name
	if not A.started then
		return
	end
	-- The client's wheel exists by now; try again at every activation until the page is installed.
	Step("wheel", function()
		A:InstallWheel()
		A:ScheduleWheelRetry()
	end)
	Step("undress", function()
		A:InitUndress()
	end)
	Step("buttons", function()
		A:InitKeybinds()
	end)
	if not bannerShown then
		bannerShown = true
		A:Print(S.bannerLine, A.title)
		if A.startError then
			A:Print("%s", A.startError)
		end
	end
end

em:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, OnLoaded)
-- Registered at file load, not inside OnLoaded: see the last line of Wheel.lua's header.
em:RegisterForEvent(A.name, EVENT_PLAYER_ACTIVATED, OnActivated)

A.MARK("Main")
