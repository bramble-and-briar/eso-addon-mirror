
local FilterMenu = {}
LoreLibrary:RegisterModule("filterMenu", FilterMenu)

-- Adds a checkbox per pin type to the world map filter menu (keyboard and gamepad).

local PIN_TYPE_LABELS = LoreLibrary.pinTypeLabels

-- ZO_CheckButton recolors the label on hover via SetColor, which would drop the icon.
-- This override rebuilds icon and text instead.
local function SetLabelColorWithIcon(label, r, g, b, a)
	local coloredText = string.format("|c%.2x%.2x%.2x%s|r", zo_round(r * 255), zo_round(g * 255), zo_round(b * 255), label.loreLabelText)
	local size = 20 -- keyboard size
	label:SetText(LoreLibrary.GetColoredPinIcon(label.lorePinTypeId, size) .. " " .. coloredText)
end

function FilterMenu:Initialize()
	self:InitializeKeyboard()
	self:InitializeGamepad()
end

-- The keyboard panel is built once, so the checkboxes are added once. Not available on console.
function FilterMenu:InitializeKeyboard()
	if ZO_IsConsoleOrGameCoreUI() then return end

	local panel = WORLD_MAP_FILTERS and WORLD_MAP_FILTERS.pvePanel
	if not panel then return end

	if not panel.checkBoxPool then
		panel.checkBoxPool = ZO_ControlPool:New("ZO_CheckButton", panel.control, "CheckBox")
	end

	for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
		local checkBox = panel.checkBoxPool:AcquireObject()
		checkBox.lorePinTypeId = pinTypeId
		ZO_CheckButton_SetLabelText(checkBox, PIN_TYPE_LABELS[pinTypeId])

		local label = checkBox.label
		label.lorePinTypeId = pinTypeId
		label.loreLabelText = PIN_TYPE_LABELS[pinTypeId]
		label.SetColor = SetLabelColorWithIcon
		ZO_CheckButtonLabel_ColorText(label, false)

		ZO_CheckButton_SetCheckState(checkBox, LoreLibrary.settings:IsPinTypeEnabled(pinTypeId))
		ZO_CheckButton_SetToggleFunction(checkBox, function(_, checked)
			LoreLibrary.settings:SetPinTypeEnabled(pinTypeId, checked)
		end)
		panel:AnchorControl(checkBox)
	end

	LoreLibrary.settings:RegisterCallback("FilterChanged", function(pinTypeId, enabled)
		self:RefreshKeyboardCheckBoxes()
	end)
end

function FilterMenu:RefreshKeyboardCheckBoxes()
	local panel = WORLD_MAP_FILTERS and WORLD_MAP_FILTERS.pvePanel
	if not panel or not panel.checkBoxPool then return end

	for _, control in panel.checkBoxPool:ActiveObjectIterator() do
		local pinTypeId = control.lorePinTypeId
		if pinTypeId then
			ZO_CheckButton_SetCheckState(control, LoreLibrary.settings:IsPinTypeEnabled(pinTypeId))
		end
	end
end

-- The gamepad panel rebuilds its list on every show or toggle, so add the entries in PostBuildControls.
function FilterMenu:InitializeGamepad()
	local panel = GAMEPAD_WORLD_MAP_FILTERS and GAMEPAD_WORLD_MAP_FILTERS.pvePanel
	if not panel then return end

	ZO_PreHook(panel, "PostBuildControls", function(panelSelf)
		for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
			self:AddGamepadCheckBox(panelSelf, pinTypeId)
		end
	end)
end

function FilterMenu:AddGamepadCheckBox(panel, pinTypeId)
	local function ToggleFunction(data)
		data.currentValue = not data.currentValue
		LoreLibrary.settings:SetPinTypeEnabled(pinTypeId, data.currentValue)
		panel:BuildControls()
		SCREEN_NARRATION_MANAGER:QueueParametricListEntry(panel.list)
	end

	local info = {
		name = PIN_TYPE_LABELS[pinTypeId],
		onSelect = ToggleFunction,
		showSelectButton = true,
		narrationText = function(entryData)
			return ZO_FormatToggleNarrationText(entryData.text, entryData.currentValue)
		end,
	}

	local checkBox = ZO_GamepadEntryData:New(info.name)
	checkBox:SetDataSource(info)
	checkBox.currentValue = LoreLibrary.settings:IsPinTypeEnabled(pinTypeId)
	local size = 40 -- gamepad size
	checkBox:SetText(LoreLibrary.GetColoredPinIcon(pinTypeId, size) .. " " .. PIN_TYPE_LABELS[pinTypeId])

	panel.list:AddEntry("ZO_GamepadWorldMapFilterCheckboxOptionTemplate", checkBox)
end
