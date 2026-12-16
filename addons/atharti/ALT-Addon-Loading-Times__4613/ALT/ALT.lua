AddonLoadingTimes = {}

local ALT = AddonLoadingTimes
local EM = EVENT_MANAGER
local LEJ = LibExtendedJournal
local LAM = LibAddonMenu2

local ORIGINAL_RELOAD_UI = ReloadUI

ALT.name = "ALT"

ZO_CreateStringId("SI_BINDING_NAME_ALT_INTERRUPT", "Interrupt the Test")

local defaultSV = {
	resultsAddons = {},
	resultsLibraries = {},
	testActive = false,
	testPhase = "IDLE",
	testStep = 0,
	testQueue = {},
	currentTestAddon = nil,
	reloadDelay = 1,
	originalState = {},
	showResults = false,
	lastReloadStartTime = nil,
	pendingMessage = nil,
	testStartTime = 0,
	savedFilter = nil,
	testMode = "ADDONS",
	viewMode = "ADDONS",
	baselineAddons = { time = nil, memory = nil },
	baselineLibraries = { time = nil, memory = nil },
	durationAddons = 0,
	durationLibraries = 0,
	customTestAddon = nil,
	customTestIterations = 5,
	customTestResults = {},
	baselineCustom = { time = nil, memory = nil },
	customTestCurrentIteration = 0,
	durationCustom = 0,
}

-- =========================================================
-- Addon Data Collection & Dependency Graphing
-- =========================================================
function ALT.BuildDependencyGraph()
	ALT.DependencyGraph = {
		dependsOn = {},
		dependedBy = {}
	}

	for name, data in pairs(ALT.AddonsData) do
		ALT.DependencyGraph.dependsOn[name] = {}

		for _, dep in ipairs(data.dependencies) do
			table.insert(ALT.DependencyGraph.dependsOn[name], dep)
		end

		ALT.DependencyGraph.dependedBy[name] = {}
	end

	for name, deps in pairs(ALT.DependencyGraph.dependsOn) do
		for _, depName in ipairs(deps) do
			local matchedKey = nil
			for key, _ in pairs(ALT.DependencyGraph.dependedBy) do
				if key and depName and key:lower() == depName:lower() then
					matchedKey = key
					break
				end
			end
			if matchedKey then
				if not ALT.DependencyGraph.dependedBy[matchedKey] then
					ALT.DependencyGraph.dependedBy[matchedKey] = {}
				end
				table.insert(ALT.DependencyGraph.dependedBy[matchedKey], name)
			else
				if not ALT.DependencyGraph.dependedBy[depName] then
					ALT.DependencyGraph.dependedBy[depName] = {}
				end
				table.insert(ALT.DependencyGraph.dependedBy[depName], name)
			end
		end
	end
end

function ALT.GetAllDependents(addonName, includeSelf)
	local visited = {}
	local result = {}

	local function findDependents(name)
		if visited[name] then return end
		visited[name] = true

		local dependents = ALT.DependencyGraph.dependedBy[name]
		for _, dependent in ipairs(dependents) do
			if not visited[dependent] then
				table.insert(result, dependent)
				findDependents(dependent)
			end
		end
	end

	if includeSelf then
		table.insert(result, addonName)
	end

	findDependents(addonName)
	return result
end

function ALT.GetTestableAddons()
	local testableAddons = {}

	for name, data in pairs(ALT.AddonsData) do
		if data.isLibrary ~= true and name ~= ALT.name then
			if ALT.SV.originalState[name] then
				local deps = ALT.DependencyGraph.dependsOn[name]
				local hasNonLibDependencies = false

				for _, dep in ipairs(deps) do
					if ALT.AddonsData[dep] and ALT.AddonsData[dep].isLibrary ~= true then
						hasNonLibDependencies = true
						break
					end
				end

				if not hasNonLibDependencies then
					table.insert(testableAddons, name)
				end
			end
		end
	end

	return testableAddons
end

function ALT.ResolveAddonTestGroup(testAddonName)
	local group = {}
	local visited = {}

	local function addDependencies(name)
		local deps = ALT.DependencyGraph.dependsOn[name]
		for _, dep in ipairs(deps) do
			if not visited[dep] and dep ~= ALT.name then
				visited[dep] = true
				group[dep] = true
				addDependencies(dep)
			end
		end
	end

	if ALT.SV.originalState[testAddonName] then
		group[testAddonName] = true
		visited[testAddonName] = true
		addDependencies(testAddonName)
	end

	local dependents = ALT.GetAllDependents(testAddonName, false)
	for _, dep in ipairs(dependents) do
		if not visited[dep] and dep ~= ALT.name then
			if ALT.SV.originalState[dep] then
				group[dep] = true
				visited[dep] = true
				addDependencies(dep)
			end
		end
	end

	local result = {}
	for name, _ in pairs(group) do
		table.insert(result, name)
	end

	return result
end

function ALT.GetTestableLibraries()
	local testableLibraries = {}

	for name, data in pairs(ALT.AddonsData) do
		if data.isLibrary == true and name ~= ALT.name then
			if ALT.SV.originalState[name] then
				table.insert(testableLibraries, name)
			end
		end
	end

	return testableLibraries
end

function ALT.ResolveLibraryTestGroup(libName)
	local group = {}
	local visited = {}

	local function addLibDependencies(name)
		local deps = ALT.DependencyGraph.dependsOn[name]
		for _, dep in ipairs(deps) do
			local info = ALT.AddonsData[dep]
			if not visited[dep] and info and info.isLibrary and dep ~= ALT.name then
				visited[dep] = true
				group[dep] = true
				addLibDependencies(dep)
			end
		end
	end

	if ALT.SV.originalState[libName] then
		group[libName] = true
		visited[libName] = true
		addLibDependencies(libName)
	end

	local result = {}
	for name in pairs(group) do
		table.insert(result, name)
	end
	return result
end

function ALT.GetCustomTestableAddon(addonName)
	if not addonName then return nil end
	local data = ALT.AddonsData[addonName]
	if not data then return nil end
	if data.isLibrary then return nil end
	if addonName == ALT.name then return nil end
	if not ALT.SV.originalState[addonName] then return nil end
	return addonName
end

function ALT.GetGroupResolver()
	if ALT.SV.testMode == "LIBRARIES" then
		return ALT.ResolveLibraryTestGroup
	end
	return ALT.ResolveAddonTestGroup
end

function ALT.CollectAddonsData()
	local addonManager = GetAddOnManager()
	local numAddons = addonManager:GetNumAddOns()
	ALT.AddonsData = {}
	for i = 1, numAddons do
		local name, title, author, description, enabled, state, isOutOfDate, isLibrary = addonManager:GetAddOnInfo(i)
		if name then
			local dependencies = {}
			local numDeps = addonManager:GetAddOnNumDependencies(i)
			for j = 1, numDeps do
				local depName, exists, active = addonManager:GetAddOnDependencyInfo(i, j)
				if exists then table.insert(dependencies, depName) end
			end
			ALT.AddonsData[name] = {
				index = i,
				title = title,
				isLibrary = isLibrary,
				dependencies = dependencies,
				enabled = enabled,
			}
		end
	end
end

-- =========================================================
-- State Control and Reloader Helpers
-- =========================================================
local function SafeReloadUI()
	ALT.SV.lastReloadStartTime = GetGameTimeMilliseconds()
	local delay = (ALT.SV.reloadDelay) * 1000
	if delay == 0 then
		ReloadUI()
	else
		zo_callLater(function() ReloadUI() end, delay)
	end
end

function ALT.GetAddonIndex(addonName)
	local addonManager = GetAddOnManager()
	local numAddons = addonManager:GetNumAddOns()
	for i = 1, numAddons do
		local name = addonManager:GetAddOnInfo(i)
		if name == addonName then
			return i
		end
	end
	return nil
end

function ALT.ExecuteWithSavedFilter(func)
	local addonManager = GetAddOnManager()
	local initialFilter = addonManager:GetAddOnFilter()

	addonManager:SetAddOnFilter(ALT.SV.savedFilter)
	func(addonManager)
	addonManager:SetAddOnFilter(initialFilter)
end

-- =========================================================
-- Test Controller
-- =========================================================
function ALT.StartTest(mode)
	ALT.ClearTestData()
	ALT.SV.testMode = mode or "ADDONS"

	if ALT.SV.testMode == "LIBRARIES" then
		ALT.SV.resultsLibraries = {}
		ALT.SV.baselineLibraries = { time = nil, memory = nil }
	else
		ALT.SV.resultsAddons = {}
		ALT.SV.baselineAddons = { time = nil, memory = nil }
	end

	ALT.ExecuteWithSavedFilter(function(addonManager)
		ALT.CollectAddonsData()
		ALT.BuildDependencyGraph()

		ALT.SV.originalState = {}
		for name, data in pairs(ALT.AddonsData) do
			ALT.SV.originalState[name] = data.enabled
		end

		local testable
		if ALT.SV.testMode == "LIBRARIES" then
			testable = ALT.GetTestableLibraries()
		else
			testable = ALT.GetTestableAddons()
		end

		for _, name in ipairs(testable) do
			table.insert(ALT.SV.testQueue, name)
		end

		if #ALT.SV.testQueue == 0 then
			local what = ALT.SV.testMode == "LIBRARIES" and "libraries" or "addons"
			d("[" .. ALT.name .. "] No testable " .. what .. " found.")
			return
		end

		ALT.SV.testActive = true
		ALT.SV.testStep = 1
		ALT.SV.testPhase = "INIT_DISABLE"
		ALT.SV.pendingMessage = "[" .. ALT.name .. "] Disabling everything..."
		ALT.SV.testStartTime = GetTimeStamp()

		for name, data in pairs(ALT.AddonsData) do
			if name ~= ALT.name then
				if ALT.SV.testMode == "LIBRARIES" or not data.isLibrary then
					addonManager:SetAddOnEnabled(data.index, false)
				end
			end
		end
	end)

	SafeReloadUI()
end

function ALT.StartCustomTest(addonName, iterations)
	ALT.ClearTestData()
	ALT.SV.testMode = "CUSTOM"

	ALT.SV.customTestResults = {}
	ALT.SV.customTestAddon = addonName
	ALT.SV.customTestIterations = math.max(1, math.min(30, tonumber(iterations)))
	ALT.SV.customTestCurrentIteration = 0
	ALT.SV.baselineCustom = { time = nil, memory = nil }

	ALT.ExecuteWithSavedFilter(function(addonManager)
		ALT.CollectAddonsData()
		ALT.BuildDependencyGraph()

		ALT.SV.originalState = {}
		for name, data in pairs(ALT.AddonsData) do
			ALT.SV.originalState[name] = data.enabled
		end

		if not ALT.GetCustomTestableAddon(addonName) then
			d("[" .. ALT.name .. "] Custom test: invalid addon '" .. tostring(addonName) .. "'")
			return
		end

		ALT.SV.testActive = true
		ALT.SV.testStep = 1
		ALT.SV.testPhase = "INIT_DISABLE"
		ALT.SV.pendingMessage = "[" .. ALT.name .. "] Custom test: disabling everything..."
		ALT.SV.testStartTime = GetTimeStamp()

		for name, data in pairs(ALT.AddonsData) do
			if name ~= ALT.name and not data.isLibrary then
				addonManager:SetAddOnEnabled(data.index, false)
			end
		end
	end)

	SafeReloadUI()
end

function ALT.RunCustomStep()
	local addonName = ALT.SV.customTestAddon
	local iterations = ALT.SV.customTestIterations
	local current = ALT.SV.customTestCurrentIteration

	if current >= iterations then
		ALT.EndTest()
		return
	end

	ALT.ExecuteWithSavedFilter(function(addonManager)
		local group = ALT.ResolveAddonTestGroup(addonName)
		for _, name in ipairs(group) do
			local index = ALT.GetAddonIndex(name)
			if index then
				addonManager:SetAddOnEnabled(index, true)
			end
		end
	end)

	ALT.SV.pendingMessage = string.format(
		"[%s] Custom: %s iteration %d/%d",
		ALT.name, addonName, current + 1, iterations
	)

	SafeReloadUI()
end

function ALT.OnTestPlayerActivated(_, initial)
	local currentTime = GetGameTimeMilliseconds()
	local loadTime = currentTime - (ALT.SV.lastReloadStartTime or currentTime)
	local currentMemory = collectgarbage("count")

	if ALT.SV.pendingMessage then
		d(ALT.SV.pendingMessage)
		ALT.SV.pendingMessage = nil
	end

	local phase = ALT.SV.testPhase

	if phase == "INIT_DISABLE" then
		ALT.SV.testPhase = "MEASURE_BASELINE_1"
		ALT.SV.pendingMessage = "[" .. ALT.name .. "] Measuring baseline #1..."
		SafeReloadUI()

	elseif phase == "MEASURE_BASELINE_1" then
		local baseline = ALT.GetBaselineForMode(ALT.SV.testMode)
		baseline.time = loadTime
		baseline.memory = currentMemory

		ALT.SV.testPhase = "MEASURE_BASELINE_2"
		ALT.SV.pendingMessage = "[" .. ALT.name .. "] Purifying... Measuring baseline #2..."
		SafeReloadUI()

	elseif phase == "MEASURE_BASELINE_2" then
		local baseline = ALT.GetBaselineForMode(ALT.SV.testMode)
		if loadTime < baseline.time then
			baseline.time = loadTime
			baseline.memory = currentMemory
		end

		ALT.SV.testPhase = "MEASURE_BASELINE_3"
		ALT.SV.pendingMessage = "[" .. ALT.name .. "] Double purifying... Measuring baseline #3..."
		SafeReloadUI()

	elseif phase == "MEASURE_BASELINE_3" then
		local baseline = ALT.GetBaselineForMode(ALT.SV.testMode)
		if loadTime < baseline.time then
			baseline.time = loadTime
			baseline.memory = currentMemory
		end

		ALT.SV.testStep = 1
		if ALT.SV.testMode == "CUSTOM" then
			ALT.SV.customTestCurrentIteration = 0
			ALT.SV.testPhase = "TEST_CUSTOM"
			ALT.RunCustomStep()
		else
			ALT.SV.testPhase = "TEST_MEASURE"
			ALT.RunQueueStep()
		end

	elseif phase == "TEST_CUSTOM" then
		local baseline = ALT.SV.baselineCustom
		local timeDelta = loadTime - baseline.time
		local memoryDelta = currentMemory - baseline.memory

		local iterationNum = ALT.SV.customTestCurrentIteration + 1
		local label = string.format("%s_%d", ALT.SV.customTestAddon, iterationNum)
		ALT.SV.customTestResults[label] = {
			time = timeDelta,
			memory = memoryDelta,
		}

		ALT.SV.customTestCurrentIteration = iterationNum
		ALT.RunCustomStep()

	elseif phase == "TEST_MEASURE" then
		local addonName = ALT.SV.currentTestAddon

		local baseline = (ALT.SV.testMode == "LIBRARIES")
			and ALT.SV.baselineLibraries
			or	ALT.SV.baselineAddons

		local timeDelta = loadTime - baseline.time
		local memoryDelta = currentMemory - baseline.memory

		local targetResults = (ALT.SV.testMode == "LIBRARIES")
			and ALT.SV.resultsLibraries
			or	ALT.SV.resultsAddons

		targetResults[addonName] = {
			time = timeDelta,
			memory = memoryDelta,
		}

		ALT.SV.testStep = ALT.SV.testStep + 1
		ALT.RunQueueStep()
	end
end

function ALT.RunQueueStep()
	local queue = ALT.SV.testQueue
	local step = ALT.SV.testStep
	local isLibMode = (ALT.SV.testMode == "LIBRARIES")
	local resolveGroup = ALT.GetGroupResolver()

	ALT.CollectAddonsData()
	ALT.BuildDependencyGraph()

	ALT.ExecuteWithSavedFilter(function(addonManager)
		local previousAddon = ALT.SV.currentTestAddon
		if previousAddon then
			local oldGroup = resolveGroup(previousAddon)
			for _, name in ipairs(oldGroup) do
				local addonInfo = ALT.AddonsData[name]
				local shouldDisable
				if isLibMode then
					shouldDisable = addonInfo and addonInfo.isLibrary
				else
					shouldDisable = addonInfo and not addonInfo.isLibrary
				end
				if shouldDisable then
					local index = ALT.GetAddonIndex(name)
					if index then
						addonManager:SetAddOnEnabled(index, false)
					end
				end
			end
		end

		if step > #queue then
			return
		end

		local nextAddon = queue[step]
		ALT.SV.currentTestAddon = nextAddon

		ALT.SV.pendingMessage = string.format("[%s] Testing: %d/%d: %s", ALT.name, step, #queue, nextAddon)

		local newGroup = resolveGroup(nextAddon)
		for _, name in ipairs(newGroup) do
			local index = ALT.GetAddonIndex(name)
			if index then
				addonManager:SetAddOnEnabled(index, true)
			end
		end
	end)

	if step > #queue then
		ALT.EndTest()
		return
	end

	SafeReloadUI()
end

function ALT.EndTest()
	ALT.ExecuteWithSavedFilter(function(addonManager)
		for name, wasEnabled in pairs(ALT.SV.originalState) do
			local index = ALT.GetAddonIndex(name)
			if index then
				addonManager:SetAddOnEnabled(index, wasEnabled)
			end
		end
	end)

	local duration = 0
	if ALT.SV.testStartTime and ALT.SV.testStartTime > 0 then
		duration = math.max(0, GetTimeStamp() - ALT.SV.testStartTime)
	end

	if ALT.SV.testMode == "LIBRARIES" then
		ALT.SV.durationLibraries = duration
	elseif ALT.SV.testMode == "CUSTOM" then
		ALT.SV.durationCustom = duration
	else
		ALT.SV.durationAddons = duration
	end

	ALT.SV.viewMode = ALT.SV.testMode

	ALT.SV.testActive = false
	ALT.SV.testPhase = "IDLE"
	ALT.SV.showResults = true

	ALT.SV.testQueue = nil
	ALT.SV.currentTestAddon = nil
	ALT.SV.lastReloadStartTime = nil
	ALT.SV.testStep = nil
	ALT.SV.testStartTime = nil

	ALT.SV.savedFilter = nil

	EM:UnregisterForEvent(ALT.name .. "_Test", EVENT_PLAYER_ACTIVATED)
	SafeReloadUI()
end

function ALT.GetBaselineForMode(mode)
	if mode == "LIBRARIES" then return ALT.SV.baselineLibraries end
	if mode == "CUSTOM" then return ALT.SV.baselineCustom end
	return ALT.SV.baselineAddons
end

-- =========================================================
-- Dialog and Setup Panels
-- =========================================================
function ALT.RegisterConfirmationDialog()
	ZO_CreateStringId("ALT_DIALOG_HEADER", "Addon Loading Times")

	ESO_Dialogs["ALT_CONFIRMATION_DIALOG"] = {
		gamepadInfo = {
			dialogType = GAMEPAD_DIALOGS.BASIC,
		},
		title = {
			text = ALT_DIALOG_HEADER,
		},
		mainText = {
			text = function(dialog)
				return dialog.data.mainText
			end,
		},
		mustChoose = true,
		buttons = {
			[1] = {
				text = SI_DIALOG_ACCEPT,
				callback = function(dialog)
					if dialog.data.callback then
						dialog.data.callback()
					end
				end,
			},
			[2] = {
				text = SI_DIALOG_CANCEL,
			},
		},
	}
end

function ALT.ShowTestConfirmationDialog(mode)
	mode = mode or "ADDONS"

	local addonManager = GetAddOnManager()
	ALT.SV.savedFilter = addonManager:GetAddOnFilter()

	ALT.ExecuteWithSavedFilter(function()
		ALT.CollectAddonsData()
		ALT.BuildDependencyGraph()
	end)

	ALT.SV.originalState = {}
	for name, data in pairs(ALT.AddonsData) do
		ALT.SV.originalState[name] = data.enabled
	end

	local testable
	local label, plural
	if mode == "LIBRARIES" then
		testable = ALT.GetTestableLibraries()
		label, plural = "libraries", "libraries"
	else
		testable = ALT.GetTestableAddons()
		label, plural = "addons", "addons"
	end

	local count = #testable
	local reloadDelay = ALT.SV.reloadDelay or 1

	local extraWarning = ""
	if mode == "LIBRARIES" then
		extraWarning = "• This test disables |cFFFFFFeverything|r (addons + libraries) for the baseline, then re-enables libraries one by one.\n\n"
	end

	local warningText = string.format(
		"|cFFAA44WARNING!|r\n\n" ..
		"You have |cFFFFFF%d|r %s to test.\n\n" ..
		"|cFFAA44Important:|r\n" ..
		"• Move your character to a small location (tavern room without any furnishings) to minimize hardware impact.\n\n" ..
		extraWarning ..
		"• If you got too many %s |cFFFFFF(>40)|r consider increasing Reload Delay to at least |cFFFFFF2|r seconds, so you can move your character from time to time to prevent AFK-timeout.\n\n" ..
		"• Current Reload Delay: |cFFFFFF%.1f|r seconds.\n\n" ..
		"Do you want to proceed?",
		count, label, plural, reloadDelay
	)

	local dialogParams = {
		callback = function()
			ALT.StartTest(mode)
		end,
		mainText = warningText
	}

	ZO_Dialogs_ShowDialog("ALT_CONFIRMATION_DIALOG", dialogParams)
end

function ALT.ShowCustomTestConfirmationDialog()
	local addonName = ALT.SV.customTestAddon
	local iterations = ALT.SV.customTestIterations or 5

	if not addonName then
		d("[ALT] No addon selected for custom test.")
		return
	end

	local addonManager = GetAddOnManager()
	ALT.SV.savedFilter = addonManager:GetAddOnFilter()

	ALT.ExecuteWithSavedFilter(function()
		ALT.CollectAddonsData()
		ALT.BuildDependencyGraph()
	end)

	if not ALT.GetCustomTestableAddon(addonName) then
		d("[ALT] Cannot test '" .. addonName .. "' (not a valid addon or disabled).")
		return
	end

	local warningText = string.format(
		"|cFFAA44CUSTOM TEST|r\n\n" ..
		"Addon: |cFFFFFF%s|r\n" ..
		"Iterations: |cFFFFFF%d|r\n" ..
		"Total reloads: |cFFFFFF%d|r (3 baseline + %d test)\n\n" ..
		"|cFFAA44Important:|r\n" ..
		"• All addons will be disabled during baseline.\n\n" ..
		"• Only the selected addon and all libraries will be enabled during each iteration.\n\n" ..
		"• Move your character to a small location to minimize hardware impact.\n\n" ..
		"Do you want to proceed?",
		addonName, iterations, iterations + 3, iterations
	)

	ZO_Dialogs_ShowDialog("ALT_CONFIRMATION_DIALOG", {
		callback = function()
			ALT.StartCustomTest(addonName, iterations)
		end,
		mainText = warningText,
	})
end

function ALT.ClearTestData()
	ALT.SV.testQueue = {}
	ALT.SV.currentTestAddon = nil
	ALT.SV.testStep = 0
	ALT.SV.testActive = false
	ALT.SV.testPhase = "IDLE"
	ALT.SV.showResults = false
	ALT.SV.lastReloadStartTime = nil
	ALT.SV.pendingMessage = nil
	ALT.SV.testStartTime = 0
end

function ALT.displayResults()
	EM:UnregisterForEvent(ALT.name .. "_Results", EVENT_PLAYER_ACTIVATED)
	ALT.SV.showResults = false
	LEJ.Show("ALT_Results")
end

function AddonLoadingTimes.Interrupt()
	if not ALT.SV.testActive then
		d("[" .. ALT.name .. "] No active test to interrupt.")
		return
	end

	d("[" .. ALT.name .. "] Interrupting test...")
	ALT.EndTest()
end

-- =========================================================
-- Initialization
-- =========================================================
function ALT.OnAddonLoaded(_, addonName)
	if addonName ~= ALT.name then return end
	EM:UnregisterForEvent(ALT.name, EVENT_ADD_ON_LOADED)

	ALT.SV = ZO_SavedVars:NewAccountWide("ALT_SV", 4, nil, defaultSV)

	ALT.RegisterConfirmationDialog()

	if LEJ then
		ALT.RegisterResultsPanel()
	end

	if LAM then
		ALT.RegisterSettingsPanel()
	end

	ALT.CollectAddonsData()
	ALT.BuildDependencyGraph()

	SLASH_COMMANDS["/alts"] = AddonLoadingTimes.Interrupt

	if ALT.SV.testActive then
		EM:RegisterForEvent(ALT.name .. "_Test", EVENT_PLAYER_ACTIVATED, ALT.OnTestPlayerActivated)
		
		EM:RegisterForEvent(ALT.name .. "_LibHistoireRestore", EVENT_ADD_ON_LOADED, function(_, addonName)
			if addonName ~= "LibHistoire" then return end
			EM:UnregisterForEvent(ALT.name .. "_LibHistoireRestore", EVENT_ADD_ON_LOADED)
			zo_callLater(function()
				ReloadUI = ORIGINAL_RELOAD_UI
			end, 100)
		end)
	end

	if ALT.SV.showResults then
		EM:RegisterForEvent(ALT.name .. "_Results", EVENT_PLAYER_ACTIVATED, ALT.displayResults)
	end
end

EM:RegisterForEvent(ALT.name, EVENT_ADD_ON_LOADED, ALT.OnAddonLoaded)