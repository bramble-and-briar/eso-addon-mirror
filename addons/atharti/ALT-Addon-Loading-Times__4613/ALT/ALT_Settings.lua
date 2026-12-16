local ALT = AddonLoadingTimes

local LEJ = LibExtendedJournal
local LAM = LibAddonMenu2

local function BuildCustomAddonChoices()
	local list = {}
	ALT.CollectAddonsData()
	ALT.BuildDependencyGraph()
	for name, data in pairs(ALT.AddonsData) do
		if not data.isLibrary and name ~= ALT.name and data.enabled then
			table.insert(list, name)
		end
	end
	table.sort(list)
	return list, list
end

function ALT.RegisterSettingsPanel()
	local customChoices, customChoicesValues = BuildCustomAddonChoices()

	local panelData = {
		type = "panel",
		name = "ALT",
		displayName = "|cFFD700Addon Loading Times|r",
		author = "|cFFD700@Atharti|r",
		registerForRefresh = true,
	}

	local optionsData = {
		{
			type = "header",
			name = "|t35:35:/esoui/art/treeicons/gamepad/gp_tools.dds|t Test Configuration",
		},

		{
			type = "slider",
			name = "Reload Delay",
			tooltip = "Time in seconds to wait between each reload.",
			min = 0,
			max = 15,
			step = 0.5,
			decimals = 1,
			getFunc = function()
				return ALT.SV.reloadDelay
			end,
			setFunc = function(value)
				ALT.SV.reloadDelay = value
			end,
			width = "full",
		},

		{
			type = "button",
			name = "Start Addons Test",
			func = function()
				ALT.CollectAddonsData()
				ALT.ShowTestConfirmationDialog()
			end,
			width = "half",
			warning = "This will take a while. Move your character into a tavern room to minimize hardware impact on desync. The more addons you got, the longer tests will take.",
		},
		{
			type = "button",
			name = "Start Libraries Test",
			func = function()
				ALT.CollectAddonsData()
				ALT.ShowTestConfirmationDialog("LIBRARIES")
			end,
			width = "half",
			warning = "Disables ALL addons and libraries for the baseline, then tests libraries one by one. Results overwrite the addon results.",
		},

		{
			type = "header",
			name = "|t35:35:/esoui/art/treeicons/gamepad/gp_tools.dds|t Custom Test",
		},

		{
			type = "dropdown",
			name = "Addon",
			tooltip = "Pick the addon to test repeatedly.",
			choices = customChoices,
			choicesValues = customChoicesValues,
			getFunc = function() return ALT.SV.customTestAddon end,
			setFunc = function(value) ALT.SV.customTestAddon = value end,
			width = "full",
			reference = "ALT_CUSTOM_ADDON_DROPDOWN",
		},

		{
			type = "slider",
			name = "Iterations",
			tooltip = "How many times to test the addon.",
			min = 1,
			max = 30,
			step = 1,
			getFunc = function()
				return ALT.SV.customTestIterations
			end,
			setFunc = function(value)
				ALT.SV.customTestIterations = value
			end,
			width = "half",
		},

		{
			type = "button",
			name = "Start Custom Test",
			func = function()
				if not ALT.SV.customTestAddon then
					d("[ALT] No addon selected for custom test.")
					return
				end
				ALT.CollectAddonsData()
				ALT.ShowCustomTestConfirmationDialog()
			end,
			width = "half",
			warning = "Runs baseline 3 times, then N iterations of the selected addon. Each iteration = one reload.",
		},
		{
			type = "header",
			name = "|t35:35:/esoui/art/lfg/gamepad/gp_lfg_groupfinder_editlisting.dds|t Results Display",
		},

		{
			type = "button",
			name = "Open Results in Journal",
			tooltip = "Opens ExtendedJournal tab with your latest test results.",
			func = function()
				LEJ.Show("ALT_Results")
			end,
			width = "half",
		},

		{
			type = "button",
			name = "Clear Results",
			tooltip = "Clears all stored test results from memory.",
			func = function()
					ALT.SV.resultsAddons = {}
					ALT.SV.resultsLibraries = {}
					ALT.SV.originalState = {}
					ALT.SV.baselineAddons = { time = nil, memory = nil }
					ALT.SV.baselineLibraries = { time = nil, memory = nil }
					ALT.SV.durationAddons = 0
					ALT.SV.durationLibraries = 0
					ALT.SV.customTestResults = {}
					ALT.SV.durationCustom = 0
					ReloadUI()
			end,
			width = "half",
			warning = "This will permanently delete all test data and reload the UI.",
		},
		{
			type = "header",
			name = "|t35:35:/esoui/art/login/login_icon_info.dds|t Information",
		},

		{
			type = "description",
			text = "|cFFAA44Color Codes:|r\n\n" ..
				   "• |c44FF44Green|r: Low impact (~0 ms / <1 MB)\n" ..
				   "• |cFFAA44Orange|r: Medium impact (250-500 ms / 1-25 MB)\n" ..
				   "• |cFF4444Red|r: High impact (>500 ms / >25 MB)",
			width = "full",
		},
	}

	local mySettingsPanel = LAM:RegisterAddonPanel("ALT_SettingsPanel", panelData)
	LAM:RegisterOptionControls("ALT_SettingsPanel", optionsData)

	CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
		if panel ~= mySettingsPanel then return end
		local newChoices, newValues = BuildCustomAddonChoices()
		local dropdown = ALT_CUSTOM_ADDON_DROPDOWN
		dropdown:UpdateChoices(newChoices, newValues)
		dropdown:UpdateValue()
	end)
end