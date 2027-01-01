local IR = InventoryReforged
local LAM = LibAddonMenu2

local PANEL = "InventoryReforgedPanel"
local ruleLabels, ruleIds = {}, {}
local selectedId, panel

function IR.SelectedPosition()
	return IR.positions[selectedId]
end

function IR.RefreshPanel()
	CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel)
end

function IR.RebuildRuleList()
	ZO_ClearNumericallyIndexedTable(ruleLabels)
	ZO_ClearNumericallyIndexedTable(ruleIds)
	for position, rule in ipairs(IR.order) do
		local label = rule.index and IR.ArmoryTitle(IR.buildNames[rule.index]) or IR.GetRuleName(rule)
		if IR.SV.disabled[rule.id] then
			label = "|c6B6B6B" .. zo_strformat("<<1>> (off)", label) .. "|r"
		end
		ruleLabels[position], ruleIds[position] = position .. ".  " .. label, rule.id
	end
	if InventoryReforgedRuleDropdown then
		InventoryReforgedRuleDropdown:UpdateChoices(ruleLabels, ruleIds)
		InventoryReforgedRuleDropdown:UpdateValue()
	end
	IR.RefreshPanel()
end

function IR.InitSettings()
	selectedId = IR.order[1].id

	panel = LAM:RegisterAddonPanel(PANEL, {
		type = "panel",
		name = "InventoryReforged",
		displayName = "|cFFD700Inventory Reforged|r",
		author = "|cFFD700@Atharti|r",
		registerForRefresh = true,
	})

	IR.RebuildRuleList()

	local optionsData = {
		{
			type = "description",
			text = "Turn categories on or off and set their order.",
		},
		{
			type = "header",
			name = "Categories",
		},
		{
			type = "dropdown",
			name = "Category",
			scrollable = true,
			choices = ruleLabels,
			choicesValues = ruleIds,
			reference = "InventoryReforgedRuleDropdown",
			getFunc = function() return selectedId end,
			setFunc = function(id)
				selectedId = id
				IR.RefreshPanel()
			end,
		},
		{
			type = "checkbox",
			name = "Active",
			getFunc = function() return not IR.SV.disabled[selectedId] end,
			setFunc = function(enabled)
				IR.SetRuleEnabled(selectedId, enabled)
				IR.RebuildRuleList()
			end,
		},
		{
			type = "button",
			name = "Up",
			width = "half",
			func = function()
				IR.MoveRule(selectedId, -1)
				IR.RebuildRuleList()
			end,
			disabled = function() return IR.SelectedPosition() == 1 end,
		},
		{
			type = "button",
			name = "Down",
			width = "half",
			func = function()
				IR.MoveRule(selectedId, 1)
				IR.RebuildRuleList()
			end,
			disabled = function() return IR.SelectedPosition() == #IR.order end,
		},
		{
			type = "header",
			name = "Appearance",
		},
		{
			type = "checkbox",
			name = "Grid View",
			requiresReload = true,
			getFunc = function() return IR.SV.gridView end,
			setFunc = function(enabled) IR.SV.gridView = enabled end,
		},
		{
			type = "dropdown",
			name = "Category Header Position",
			choices = {
				"Left",
				"Center",
				"Right",
			},
			choicesValues = {
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_RIGHT,
			},
			getFunc = function() return IR.SV.titleAlign end,
			setFunc = function(align)
				IR.SV.titleAlign = align
				IR.Refresh()
			end,
		},
		{
			type = "checkbox",
			name = "Alternative Edge Frame",
			requiresReload = true,
			getFunc = function() return IR.SV.altEdge end,
			setFunc = function(enabled) IR.SV.altEdge = enabled end,
		},
	}

	LAM:RegisterOptionControls(PANEL, optionsData)
end