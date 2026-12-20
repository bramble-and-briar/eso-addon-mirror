-- local Log = LibImplex_Logger()

-- ----------------------------------------------------------------------------

local lib = {}

lib.name = 'LibImplex'
lib.displayName = 'LibImplex'

local EVENT_NAMESPACE = 'LIBIMPLEX_EVEN_NAMESPACE'
local EVENT_BEFORE_UPDATE = 1
local EVENT_AFTER_UPDATE = 2

local EVENT_NAMES = {
	[EVENT_BEFORE_UPDATE] = 'EVENT_BEFORE_UPDATE',
	[EVENT_AFTER_UPDATE] = 'EVENT_AFTER_UPDATE',
}

lib.callbacks = {
	[EVENT_BEFORE_UPDATE] = {},
	[EVENT_AFTER_UPDATE] = {},
}

-- ----------------------------------------------------------------------------

local PERF_SAMPLE_COUNT = 100

-- Public ring-buffer of performance samples. Times are stored in seconds.
-- work[i] is total time spent inside updateMarkers (all repetitions of a frame),
-- frame[i] is time between consecutive updateMarkers starts.
local performanceSamples = {
	capacity = PERF_SAMPLE_COUNT,
	count = 0,         -- number of valid samples (0..capacity)
	index = 0,         -- ring slot of the newest sample
	repetitions = 1,
	work = {},
	frame = {},
}

local performancePrevStart = nil

local function resetPerformanceSamples()
	performancePrevStart = nil
	performanceSamples.count = 0
	performanceSamples.index = 0
	performanceSamples.repetitions = 1
	for i = 1, PERF_SAMPLE_COUNT do
		performanceSamples.work[i] = nil
		performanceSamples.frame[i] = nil
	end
end

local function calcPerformanceStats(repetitions)
	repetitions = repetitions or 1
	local samples = performanceSamples
	local count = samples.count
	local totalWork, totalFrame, maxWork, peakUsage = 0, 0, 0, 0

	for i = 1, count do
		local work = samples.work[i]
		local frame = samples.frame[i]

		totalWork = totalWork + work
		totalFrame = totalFrame + frame
		if work > maxWork then
			maxWork = work
		end
		local usage = work / frame
		if usage > peakUsage then
			peakUsage = usage
		end
	end

	local divisor = math.max(count, 1)
	return {
		count = count,
		repetitions = repetitions,
		windowSeconds = totalFrame,
		avgWorkMs = totalWork / divisor / repetitions * 1000,
		maxWorkMs = maxWork / repetitions * 1000,
		avgFrameMs = totalFrame / divisor * 1000,
		avgFps = totalFrame > 0 and count / totalFrame or 0,
		cpuUsage = totalFrame > 0 and totalWork / totalFrame * 100 or 0,
		peakUsage = peakUsage * 100,
	}
end

function lib:OnPlayerActivated(initial)
	if self.working then return end
	self.working = true

	local updateVectors = LibImplex.UpdateVectors
	local getUpdateableObjects = LibImplex.GetUpdateableObjects

	local function updateMarkers()
		self:FireCallbacks(EVENT_BEFORE_UPDATE)
		updateVectors()

		for object, _ in pairs(getUpdateableObjects()) do
			object:Update()
		end

		self:FireCallbacks(EVENT_AFTER_UPDATE)
	end

	resetPerformanceSamples()

	if self.sv.debugEnabled then
		local function timedUpdateMarkers()
			local repetitions = self.sv.repetitions
			local start = GetGameTimeSeconds()

			for _ = 1, repetitions do
				updateMarkers()
			end

			local finish = GetGameTimeSeconds()
			local prevStart = performancePrevStart
			if prevStart then
				local frame = start - prevStart
				if frame > 0 then
					local samples = performanceSamples
					local index = samples.index % PERF_SAMPLE_COUNT + 1
					samples.index = index
					if index > samples.count then
						samples.count = index
					end
					samples.repetitions = repetitions
					samples.work[index] = finish - start
					samples.frame[index] = frame
				end
			end
			performancePrevStart = start
		end

		local function updateDebugPerformanceText()
			local repetitions = self.sv.repetitions
			local stats = calcPerformanceStats(repetitions)

			local contextStats = LibImplex.Context.GetContextStats()
			local stats_table = {}
			for context, counts in pairs(contextStats) do
				stats_table[#stats_table+1] = ('%s: %d / %d'):format(context, counts[1], counts[2])
			end

			local avgWork = stats.avgWorkMs
			local maxWork = stats.maxWorkMs
			local workUnits, workPrecision = 'ms', 3
			if avgWork < 0.1 then
				avgWork = avgWork * 1000
				maxWork = maxWork * 1000
				workUnits = 'us'
				workPrecision = 1
			end
			local cpuLine = ('CPU: |c00EE00%.2f%%|r (peak: %.2f%%)'):format(stats.cpuUsage, stats.peakUsage)
			if self.sv.debugMinimized then
				LibImplex_DebugWindowText2:SetText(cpuLine)
				return
			end
			LibImplex_DebugWindowText2:SetText(
				(
[[|c00EE00%dx|r repetition(s)

Objects per context (active/total):
%s

Avg: |c00EE00%.]] .. workPrecision .. [[f %s|r (max: %.]] .. workPrecision .. [[f %s)
Frame: %.2f ms (~%.1f FPS)
%s]]
				):format(
					repetitions,
					table.concat(stats_table, '\n'),
					avgWork,
					workUnits,
					maxWork,
					workUnits,
					stats.avgFrameMs,
					stats.avgFps,
					cpuLine
				)
			)
		end
		LibImplex_UpdateDebugPerformanceText = updateDebugPerformanceText

		EVENT_MANAGER:RegisterForUpdate(EVENT_NAMESPACE..'DebugWindow', 1000, updateDebugPerformanceText)

		EVENT_MANAGER:RegisterForUpdate(EVENT_NAMESPACE, 0, timedUpdateMarkers)
	else
		EVENT_MANAGER:RegisterForUpdate(EVENT_NAMESPACE, 0, updateMarkers)
	end
end

function lib:RegisterForEvent(namespace, event, callback)
	if self.callbacks[event][namespace] then
		error(('Event %s for %s already registered'):format(EVENT_NAMES[event], namespace))
	end

	self.callbacks[event][namespace] = callback
end

function lib:UnregisterForEvent(namespace, event)
	self.callbacks[event][namespace] = nil
end

function lib:FireCallbacks(event)
	for _, callback in pairs(self.callbacks[event]) do
		callback()  -- TODO: pcall
	end
end

-- ----------------------------------------------------------------------------

function lib:AddSettings()
	local LAM = LibAddonMenu2

	if not LAM then return end

	local panelName = self.name .. 'SettingsPanelControl'
	local panelData = {
        type = 'panel',
        name = self.displayName,
        author = '@imPDA',
    }

    local panel = LAM:RegisterAddonPanel(panelName, panelData)

    local optionsData = {
		{
			type = 'checkbox',
			name = 'Show on HUD scene only',
			tooltip = 'All objects/markers will be displayed on HUD UI scene only and hidden on all other scenes (inventory, map, menu, etc.)',
			getFunc = function() return self.sv.hudOnly end,
			setFunc = function(value) self.sv.hudOnly = value end,
			requiresReload = true,
		}
    }

    LAM:RegisterOptionControls(panelName, optionsData)
end

function lib:AddDebugSettings()
	local LAM = LibAddonMenu2

	if not LAM then return end

	local panelName = self.name .. 'DebugSettingsPanelControl'
	local panelData = {
        type = 'panel',
        name = '[DEV] '..self.displayName,
        author = '@imPDA',
    }

    local panel = LAM:RegisterAddonPanel(panelName, panelData)

    local optionsData = {
		{
			type = 'checkbox',
			name = 'Enable',
			getFunc = function() return self.sv.debugEnabled end,
			setFunc = function(value) self.sv.debugEnabled = value end,
			requiresReload = true,
		},
		{
			type = 'slider',
			name = 'Repetitions',
			getFunc = function() return self.sv.repetitions end,
			setFunc = function(value)
				self.sv.repetitions = value
			end,
			disabled = function() return not self.sv.debugEnabled end,
			min = 1,
			max = 300,
		},
		{
			type = 'checkbox',
			name = 'Show 3D Origin',
			getFunc = function() return self.sv.showOrigin end,
			setFunc = function(value)
				self.sv.showOrigin = value
				if value then
					LibImplex_ShowOrigin()
				else
					LibImplex_HideOrigin()
				end
			end,
			disabled = function() return not self.sv.debugEnabled end,
		}
    }

    LAM:RegisterOptionControls(panelName, optionsData)
end

function lib:OnLoad()
	local sv = ZO_SavedVars:NewAccountWide('LibImplexSavedVariables', 1, nil, {
		debugEnabled = false,
		debugMinimized = true,
		debugAnchorOffsets = {128, 20},
		repetitions = 1,
		devMode = false,
		hudOnly = true,
	})
	self.sv = sv

	if sv.devMode then
		SLASH_COMMANDS['/r'] = SLASH_COMMANDS['/reloadui']
		self:AddDebugSettings()

		if sv.debugEnabled then
			LibImplex_ShowDebugWindow(self)
			if sv.showOrigin then
				LibImplex_ShowOrigin()
			end
		end
	end

	self:AddSettings()

	-- TODO: do not update if scene is different (small impact	)
	if sv.hudOnly then
		local canvasFargment = ZO_HUDFadeSceneFragment:New(IMP_LibImplex_Canvas)
		HUD_SCENE:AddFragment(canvasFargment)  -- TODO: HUD_UI_SCENE?

		-- TODO: detect setting change on the fly
		---@diagnostic disable-next-line: param-type-mismatch
		if GetSetting(SETTING_TYPE_GRAPHICS, GRAPHICS_SETTING_SUB_SAMPLING) ~= '2' then
			local secondCanvasFargment = ZO_HUDFadeSceneFragment:New(IMP_LibImplex_SecondCanvas)
			HUD_SCENE:AddFragment(secondCanvasFargment)  -- TODO: HUD_UI_SCENE?
		end
	end

	LibImplex.RegisterReticleOverEvents()
	---@diagnostic disable-next-line: param-type-mismatch
	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, function(_, initial) self:OnPlayerActivated(initial) end)
end

---@diagnostic disable-next-line: param-type-mismatch
EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED, function(_, addonName)
	if addonName ~= lib.name then return end
	---@diagnostic disable-next-line: param-type-mismatch
	EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED)

    lib:OnLoad()
end)

LibImplex = LibImplex or {}

-- Read-only access to the performance ring-buffer (times in seconds):
-- samples.work[i]  - total time spent inside the update in a frame
-- samples.frame[i] - time between consecutive update starts
-- samples.index    - ring slot of the newest sample
-- samples.count    - number of valid samples (0 when debug is disabled)
function LibImplex.GetPerformanceSamples()
	return performanceSamples
end

-- Aggregated stats over the ring-buffer (same values the debug window shows).
function LibImplex.GetPerformanceStats()
	return calcPerformanceStats(performanceSamples.repetitions)
end

LibImplex.EVENT_MANAGER = {
	RegisterForEvent = function(...) lib:RegisterForEvent(...) end,
	UnregisterForEvent = function(...) lib:UnregisterForEvent(...) end,
	EVENT_BEFORE_UPDATE = EVENT_BEFORE_UPDATE,
	EVENT_AFTER_UPDATE = EVENT_AFTER_UPDATE,
}
