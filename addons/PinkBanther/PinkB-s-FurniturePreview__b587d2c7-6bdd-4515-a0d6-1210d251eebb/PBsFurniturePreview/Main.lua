-- PB's FurniturePreview: commands and start-up.
local A, S = PBS_FURNITURE_PREVIEW, PBS_FURNITURE_PREVIEW_STRINGS
local em = EVENT_MANAGER

-- ---------------------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------------------

function A:PrintStatus()
	self:Say(self.title)
	self:Say(self:WatchStatusLine())
	if self.watch.lastSecureScene then
		self:Say(string.format(S.secureScene, self.watch.lastSecureScene))
	end
	self:Say(string.format("preview: mode %s, previewing %s, empty world %s", tostring(self:Call("GetPreviewModeEnabled")), tostring(self:Call("IsCurrentlyPreviewing")),
		tostring(type(ITEM_PREVIEW_GAMEPAD) == "table" and ITEM_PREVIEW_GAMEPAD.previewInEmptyWorld)))
	for _, line in ipairs(self:FigureStatusLines()) do
		self:Say(line)
	end
	self:Say(self:PanelStatusLine())
	local refused = {}
	for name, state in pairs(self.fnState) do
		if not state.usable or state.errors then
			refused[#refused + 1] = string.format("%s=%s%s", name, tostring(state.why or "ok"), state.errors and ("/err " .. tostring(state.lastError)) or "")
		end
	end
	table.sort(refused)
	self:Say("calls: " .. (#refused > 0 and table.concat(refused, ", ") or "all allowed"))
	if self.startError then
		self:Say("start-up: " .. self.startError)
	end
end

function A:Command(text)
	text = A.Trim(text)
	-- typed text goes through byte-safe helpers only (no %s class: see Core.lua): the verb ends at the first ASCII space
	local space = string.find(text, " ", 1, true)
	local verb = A.Fold(space and text:sub(1, space - 1) or text)
	if verb == "status" then
		self:PrintStatus()
	elseif verb == "2d" then
		self.sv.housingScreenGuides = not self.sv.housingScreenGuides
		self:RefreshWatch()
		self:Say(self.sv.housingScreenGuides and S.housingUIOn or S.housingUIAuto)
	elseif verb == "test" then
		-- the red person locked to the camera (the 1.0.1 measurement), for the next preview
		self.cameraTest = not self.cameraTest
		self:RefreshWatch()
		self:Say("camera-space test person: " .. (self.cameraTest and "on" or "off"))
	else
		self:Say(S.help)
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

-- Keys of earlier versions, which ZO_SavedVars keeps in the file until cleared (0.7.0-0.9.x: the chosen furnishing,
-- the recent list, the search and the saved furnishing list; up to 1.0.2: the furnishing sizes read in houses).
local OLD_KEYS = { "selected", "recent", "keepArmed", "query", "category", "subcategory", "page", "catalog", "sizes", "autoHarvest" }

-- Saved variables include the old defaults. Apply each change once so later user choices persist.
local DATA_VERSION = 4

function A:Migrate()
	local sv = self.sv
	local from = type(sv.dataVersion) == "number" and sv.dataVersion or 0
	if from >= DATA_VERSION then return end
	if from < 3 and sv.figureHeight == 180 then
		sv.figureHeight = 200
	end
	if from < 4 then
		sv.diagnose = false -- 1.0.9 and earlier stored true even if the player never enabled diagnostics
	end
	sv.dataVersion = DATA_VERSION
end

function A:Sanitize()
	local sv = self.sv
	for key, value in pairs(self.defaults) do
		if type(value) ~= "table" and type(sv[key]) ~= type(value) then
			sv[key] = value
		end
	end
	for _, key in ipairs(OLD_KEYS) do
		sv[key] = nil
	end
end

local function Start(by)
	if A.sv then
		return
	end
	if not Step("saved variables", function()
		A.sv = ZO_SavedVars:NewAccountWide("PBsFurniturePreview_Data", 1, nil, A.defaults)
		A:Sanitize()
		A:Migrate()
	end) then
		return
	end
	A.started, A.startedBy = true, by
	Step("settings", function()
		A:InitSettings(by)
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
	Start("player activation")
	if not A.started then
		return
	end
	-- the settings library was not there when we started: once more now that every add-on has loaded
	if not A.panel then
		Step("settings", function()
			A:InitSettings("player activation")
		end)
	end
	Step("watch", function()
		A:InitWatch()
	end)
	if not bannerShown then
		bannerShown = true
		A:Print(S.bannerLine, A.title)
		if not A.panel then
			A:Print(S.noPanel, tostring(A.panelWhy or A.startError or "?"))
		end
		if A.startError then
			A:Print("%s", A.startError)
		end
	end
end

em:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, OnLoaded)
em:RegisterForEvent(A.name, EVENT_PLAYER_ACTIVATED, OnActivated)

A.MARK("Main")
