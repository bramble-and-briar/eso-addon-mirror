local ALT = AddonLoadingTimes

local LEJ = LibExtendedJournal

if LEJ then LEJ.Used = true end

function ALT.ColorizeText(text, hexColor)
	return string.format("|c%s%s|r", hexColor, text)
end

function ALT.RegisterResultsPanel()
	LEJ.RegisterTab(
		"ALT_Results",
		{
			title = "ALT — Test Results",
			subtitle = "",
			iconNormal = "/esoui/art/inventory/inventory_tabicon_tool_up.dds",
			iconPressed = "/esoui/art/inventory/inventory_tabicon_tool_down.dds",
			iconHighlight = "/esoui/art/inventory/inventory_tabicon_tool_over.dds",
			order = 995,
			control = ALT.CreateResultsPanel(),
			callbackShow = function()
				ALT.RefreshResultsList()
			end,
		}
	)
end

function ALT.CreateResultsPanel()
	local panel = WINDOW_MANAGER:CreateControlFromVirtual("ALT_ResultsPanel", GuiRoot, "ALT_ResultsPanel")
	panel:SetHidden(true)

	local dropdownContainer = panel:GetNamedChild("ViewModeDropdown")

	local comboContainer = dropdownContainer:GetNamedChild("ComboBox")
	local comboBox = ZO_ComboBox_ObjectFromContainer(comboContainer)
	comboBox:SetSortsItems(false)

	local function onSelectionChanged(_, entryText, entry)
		ALT.SV.viewMode = entry.data or (entryText == "Libraries" and "LIBRARIES" or "ADDONS")
		ALT.RefreshResultsList()
	end

	local addonsEntry = comboBox:CreateItemEntry("Addons", onSelectionChanged)
	addonsEntry.data = "ADDONS"
	comboBox:AddItem(addonsEntry)

	local libsEntry = comboBox:CreateItemEntry("Libraries", onSelectionChanged)
	libsEntry.data = "LIBRARIES"
	comboBox:AddItem(libsEntry)

	local customEntry = comboBox:CreateItemEntry("Custom", onSelectionChanged)
	customEntry.data = "CUSTOM"
	comboBox:AddItem(customEntry)

	panel.modeDropdown = comboBox

	local selectedText = "Addons"
	if ALT.SV.viewMode == "LIBRARIES" then
		selectedText = "Libraries"
	elseif ALT.SV.viewMode == "CUSTOM" then
		selectedText = "Custom"
	end
	comboBox:SetSelectedItem(selectedText)


	local scrollList = panel:GetNamedChild("List")

	ZO_ScrollList_Initialize(scrollList)
	ZO_ScrollList_AddDataType(scrollList, 1, "ALT_ResultsListRow", 25, function(control, data)
		ALT.SetupResultsRow(control, data)
	end)

	ZO_ScrollList_AddDataType(scrollList, 2, "ALT_ModulesListRow", 20, function(control, data)
		ALT.SetupModulesRow(control, data)
	end)

	panel.scrollList = scrollList

	return panel
end

function ALT.RefreshResultsList()
	local panel = WINDOW_MANAGER:GetControlByName("ALT_ResultsPanel")

	ALT.CollectAddonsData()
	ALT.BuildDependencyGraph()

	local viewMode = ALT.SV.viewMode

	local sourceResults
	if viewMode == "LIBRARIES" then
		sourceResults = ALT.SV.resultsLibraries
	elseif viewMode == "CUSTOM" then
		sourceResults = ALT.SV.customTestResults
	else
		sourceResults = ALT.SV.resultsAddons
	end

	local dataList = {}
	local totalTime = 0
	local totalMemoryKB = 0
	local entryCount = 0

	for addonName, data in pairs(sourceResults) do
		local timeContribution = math.max(0, data.time)
		local rawMem = math.max(0, data.memory)

		local memContribution = rawMem
		if (rawMem / 1024) < 2.0 then
			memContribution = 0
		end

		totalTime = totalTime + timeContribution
		totalMemoryKB = totalMemoryKB + memContribution
		entryCount = entryCount + 1

		local moduleList = {}
		if viewMode == "LIBRARIES" then
			local deps = ALT.DependencyGraph.dependsOn[addonName]
			for _, depName in ipairs(deps) do
				local info = ALT.AddonsData[depName]
				if depName ~= addonName and info and info.isLibrary then
					table.insert(moduleList, depName)
				end
			end
		elseif viewMode == "CUSTOM" then
			local baseAddon = ALT.SV.customTestAddon
			if baseAddon then
				local resolvedGroup = ALT.ResolveAddonTestGroup(baseAddon)
				for _, depName in ipairs(resolvedGroup) do
					local addonInfo = ALT.AddonsData[depName]
					if depName ~= baseAddon and (not addonInfo or not addonInfo.isLibrary) then
						table.insert(moduleList, depName)
					end
				end
			end
		else
			local resolvedGroup = ALT.ResolveAddonTestGroup(addonName)
			for _, depName in ipairs(resolvedGroup) do
				local addonInfo = ALT.AddonsData[depName]
				if depName ~= addonName and (not addonInfo or not addonInfo.isLibrary) then
					table.insert(moduleList, depName)
				end
			end
		end

		table.insert(dataList, {
			name = addonName,
			time = timeContribution,
			memory = memContribution,
			modules = moduleList,
		})
	end

	local loadTimeLabel = panel:GetNamedChild("LoadTimeSummary")
	local memoryLabel = panel:GetNamedChild("MemorySummary")

	local displayTime = totalTime
	local displayMemoryKB = totalMemoryKB
	if viewMode == "CUSTOM" and entryCount > 0 then
		displayTime = totalTime / entryCount
		displayMemoryKB = totalMemoryKB / entryCount
	end


	loadTimeLabel:SetWidth(250)
	local label = (viewMode == "CUSTOM") and "Avg Load Time: " or "Load Time: "
	loadTimeLabel:SetText(string.format(label .. "|c33CCFF~%.2f sec|r", displayTime / 1000))

	memoryLabel:SetWidth(250)
	local label = (viewMode == "CUSTOM") and "Avg Memory Usage: " or "Memory Usage: "
	memoryLabel:SetText(string.format(label .. "|c33CCFF~%.1f MB|r", displayMemoryKB / 1024))

	local durationLabel = panel:GetNamedChild("TestDurationSummary")
	if not durationLabel and loadTimeLabel then
		durationLabel = WINDOW_MANAGER:CreateControl("$(parent)TestDurationSummary", panel, CT_LABEL)
		durationLabel:SetFont("ZoFontGameLargeBold")
		durationLabel:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_TEXT_COLORS, INTERFACE_TEXT_COLOR_HIGHLIGHT))
		durationLabel:SetAnchor(LEFT, loadTimeLabel, RIGHT, 20, 0)
		durationLabel:SetDimensions(350, 25)
	end

	local durationSec
	if viewMode == "LIBRARIES" then
		durationSec = ALT.SV.durationLibraries
	elseif viewMode == "CUSTOM" then
		durationSec = ALT.SV.durationCustom
	else
		durationSec = ALT.SV.durationAddons
	end

	local durationMinutes = math.floor(durationSec / 60)
	local durationSeconds = durationSec % 60
	local formattedDuration = (durationMinutes > 0)
		and string.format("%dm %ds", durationMinutes, durationSeconds)
		or	string.format("%ds", durationSeconds)

	durationLabel:SetText(string.format("Test Duration: |c33CCFF%s|r", formattedDuration))

	local baselineLabel = panel:GetNamedChild("BaselineSummary")
	if not baselineLabel and memoryLabel then
		baselineLabel = WINDOW_MANAGER:CreateControl("$(parent)BaselineSummary", panel, CT_LABEL)
		baselineLabel:SetFont("ZoFontGameLargeBold")
		baselineLabel:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_TEXT_COLORS, INTERFACE_TEXT_COLOR_HIGHLIGHT))
		baselineLabel:SetAnchor(LEFT, memoryLabel, RIGHT, 20, 0)
		baselineLabel:SetDimensions(350, 25)
	end

	local b
	if viewMode == "LIBRARIES" then
		b = ALT.SV.baselineLibraries
	elseif viewMode == "CUSTOM" then
		b = ALT.SV.baselineCustom
	else
		b = ALT.SV.baselineAddons
	end

	local bTimeMs = b.time
	local bMemKB  = b.memory

	local prefix
	if viewMode == "LIBRARIES" then prefix = "Baseline (Nothing): "
	elseif viewMode == "CUSTOM" then prefix = "Baseline (Libs): "
	else prefix = "Baseline (Libs): " end

	baselineLabel:SetText(string.format(
		prefix .. "|c33CCFF~%.2f sec|r / |c33CCFF%.1f MB|r",
		bTimeMs / 1000, bMemKB / 1024
	))

	if viewMode == "CUSTOM" then
		table.sort(dataList, function(a, b)
			local aNum = tonumber(a.name:match("_(%d+)$"))
			local bNum = tonumber(b.name:match("_(%d+)$"))
			return aNum < bNum
		end)
	else
		table.sort(dataList, function(a, b) return a.time > b.time end)
	end

	ZO_ScrollList_Clear(panel.scrollList)

	local scrollData = ZO_ScrollList_GetDataList(panel.scrollList)
	for i, data in ipairs(dataList) do
		table.insert(scrollData, ZO_ScrollList_CreateDataEntry(1, {
			rank = i, name = data.name, time = data.time,
			memory = data.memory, modules = data.modules, panel = panel,
		}))
		if #data.modules > 0 then
			for _, moduleName in ipairs(data.modules) do
				table.insert(scrollData, ZO_ScrollList_CreateDataEntry(2, {
					name = "  → " .. moduleName, panel = panel,
				}))
			end
		end
	end
	ZO_ScrollList_Commit(panel.scrollList)
end

function ALT.ShowAddonTooltip(control, addonName)
	InitializeTooltip(InformationTooltip, control, RIGHT, -10, 0, LEFT)
	InformationTooltip:ClearLines()

	local addonInfo = ALT.AddonsData[addonName]
	if addonInfo and #addonInfo.dependencies > 0 then
		local lines = {}
		for _, depName in ipairs(addonInfo.dependencies) do
			local depInfo = ALT.AddonsData[depName]
			local color = (depInfo and depInfo.isLibrary) and "66AAFF" or "FFFFFF"
			table.insert(lines, string.format("|c%s%s|r", color, depName))
		end
		SetTooltipText(InformationTooltip, table.concat(lines, "\n"))
	else
		InformationTooltip:AddLine("|c666666No dependencies|r")
	end
end

function ALT.SetupResultsRow(control, data)
	local rank = control:GetNamedChild("Rank")
	local name = control:GetNamedChild("Name")
	local time = control:GetNamedChild("Time")
	local memory = control:GetNamedChild("Memory")

	rank:SetText(tostring(data.rank))
	name:SetText(data.name)

	local timeValue = data.time
	local timeText = string.format("~%.0f ms", timeValue)
	local timeColor

	if timeValue <= 50 then
		timeColor = "44FF44" -- Green
	elseif timeValue <= 500 then
		timeColor = "FFAA44" -- Orange
	else
		timeColor = "FF4444" -- Red
	end
	time:SetText(ALT.ColorizeText(timeText, timeColor))

	local memValueMB = data.memory / 1024

	local memText
	if memValueMB <= 0 then
		memText = "~0.0 MB"
	else
		memText = string.format("~%.1f MB", memValueMB)
	end

	local memColor

	if memValueMB < 1.0 then
		memColor = "44FF44" -- Green
	elseif memValueMB < 25.0 then
		memColor = "FFAA44" -- Orange
	else
		memColor = "FF4444" -- Red
	end
	memory:SetText(ALT.ColorizeText(memText, memColor))

	control:SetMouseEnabled(true)

	control:SetHandler("OnMouseEnter", function()
		ALT.ShowAddonTooltip(control, data.name)
	end)

	control:SetHandler("OnMouseExit", function()
		ClearTooltip(InformationTooltip)
	end)

	control:SetHandler("OnMouseUp", nil)
end

function ALT.SetupModulesRow(control, data)
	local name = control:GetNamedChild("Name")
	name:SetText(data.name)

	name:SetColor(0.6, 0.6, 0.6, 1)

	name:SetFont("ZoFontGameSmall")
end