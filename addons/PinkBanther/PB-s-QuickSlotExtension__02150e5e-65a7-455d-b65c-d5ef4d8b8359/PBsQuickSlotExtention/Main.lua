local A, S = PBS_QUICK_SLOT, PBS_QUICK_SLOT_STRINGS
local em = EVENT_MANAGER

-- ---------------------------------------------------------------------------------------
-- Output: Note() goes to the panel's log, Print() to the chat as well, Fail() also onto the screen (nobody looks at the
-- chat while using the wheel).
-- ---------------------------------------------------------------------------------------

local PREFIX = "|cFF69B4" .. A.chatName .. "|r: "
local LOG_LINES = 8

A.log = {}

local function Format(text, ...)
	return select("#", ...) > 0 and string.format(text, ...) or text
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
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(PREFIX .. text)
	else
		d(PREFIX .. text)
	end
end

function A:Fail(text, ...)
	text = Format(text, ...)
	self:Print("%s", text)
	if ZO_Alert and UI_ALERT_CATEGORY_ALERT then
		pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, SOUNDS and SOUNDS.NONE or nil, text)
	end
end

-- Only while the library's screen shows this panel: its rows are shared with other add-ons' panels.
function A:RefreshPanel()
	local panel = self.panel
	if not (panel and panel.selected and panel.UpdateControls) then
		return
	end
	local scene = LibHarvensAddonSettings and LibHarvensAddonSettings.scene
	if type(scene) == "table" and type(scene.IsShowing) == "function" and not scene:IsShowing() then
		return
	end
	pcall(panel.UpdateControls, panel)
end

-- The records changed.
function A:Changed()
	self.bagCache = nil
	self:RefreshAssign()
	self:RefreshPanel()
end

-- ---------------------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------------------

function A:PrintStatus()
	local function part(label, p)
		self:Print("%s: %s%s", label, p.why, p.errors > 0 and string.format(" (%d errors, last: %s)", p.errors, tostring(p.lastError)) or "")
	end
	self:Print("%s; entries %d%s", self.title, self:Count(), self:Paused() and " (paused: Vengeance campaign)" or "")
	part("wheel", self.wheel)
	part("quickslot screen", self.assign)
	local live = self:ReadSlot(self.WORK)
	self:Print("slot 8: %s; position in it: %s; current quickslot: %s; waiting for combat to end: %s",
		live and string.format("%s [%s]", live.name, live.key) or "empty", tostring(self:LoadedPosition()), tostring(GetCurrentQuickslot()), tostring(self.queued))
	local sv = self.sv
	self:Print("learned: wheel=%s swap=%s; strikes: wheel=%s swap=%s; left over at start-up: %s", tostring(sv.probe.wheel), tostring(sv.probe.swap),
		tostring(sv.strikes.wheel or 0), tostring(sv.strikes.swap or 0), tostring(self.leftOver))
	local function ask(fn, name)
		return fn and tostring(fn(name)) or "?"
	end
	self:Print("SelectSlotItem protected=%s private=%s; SetCurrentQuickslot protected=%s private=%s",
		ask(IsProtectedFunction, "SelectSlotItem"), ask(IsPrivateFunction, "SelectSlotItem"), ask(IsProtectedFunction, "SetCurrentQuickslot"), ask(IsPrivateFunction, "SetCurrentQuickslot"))
end

function A:RetryAll()
	self:Retry()
	self:InstallWheel()
	self:InstallAssign()
	self:Print(S.retried)
end

function A:Command(input)
	local verb, rest = tostring(input or ""):match("^ *([^ ]*) *(.-) *$")
	local number = tonumber(rest)
	if verb == "count" and number then
		self:SetCount(number)
		self:Print(S.countSet, self:Count())
	elseif verb == "list" then
		for line in self:Overview():gmatch("[^\n]+") do
			self:Print("%s", line)
		end
	elseif verb == "use" and number and self:Extended() and self:Record(number) then
		self:Pick(number)
	elseif verb == "status" then
		self:PrintStatus()
	elseif verb == "retry" then
		self:RetryAll()
	else
		for line in S.help:gmatch("[^\n]+") do
			self:Print("%s", line)
		end
	end
end

-- ---------------------------------------------------------------------------------------
-- Start-up
-- ---------------------------------------------------------------------------------------

local READY_TIMER = A.name .. "_Ready"
local READY_MS = 1500 -- after a loading screen, before the bars are believed

local function OnReady()
	em:UnregisterForUpdate(READY_TIMER)
	A.ready = true
	A:OnWorkSlot()
	A:RefreshAssign()
end

local function OnActivated()
	A:InstallWheel()
	A:InstallAssign()
	em:UnregisterForUpdate(READY_TIMER)
	em:RegisterForUpdate(READY_TIMER, READY_MS, OnReady)
	if not A.reported then
		A.reported = true
		if not A.wheel.installed then
			A:Print(S.wheelOff, A.wheel.why)
		end
		if not A.assign.installed then
			A:Print(S.assignOff, A.assign.why)
		end
	end
end

local function OnDeactivated()
	A.ready = false
	A.expecting, A.request, A.queued = nil, nil, nil
end

local function OnLoaded(_, addonName)
	if addonName ~= A.name then
		return
	end
	em:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)
	A.sv = ZO_SavedVars:NewAccountWide("PBsQuickSlotExtention_Data", 1, nil, A.defaults)
	A:Sanitize()
	A:InitSettings()
	local function command(input)
		A:Command(input)
	end
	SLASH_COMMANDS[A.slash], SLASH_COMMANDS[A.shortSlash] = command, command

	em:RegisterForEvent(A.name, EVENT_PLAYER_ACTIVATED, OnActivated)
	em:RegisterForEvent(A.name, EVENT_PLAYER_DEACTIVATED, OnDeactivated)
	em:RegisterForEvent(A.name, EVENT_HOTBAR_SLOT_UPDATED, A.OnSlotEvent)
	em:RegisterForEvent(A.name, EVENT_PLAYER_COMBAT_STATE, A.OnCombat)
	em:RegisterForEvent(A.name, EVENT_ACTIVE_QUICKSLOT_CHANGED, A.OnCurrentChanged)
end

em:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, OnLoaded)
