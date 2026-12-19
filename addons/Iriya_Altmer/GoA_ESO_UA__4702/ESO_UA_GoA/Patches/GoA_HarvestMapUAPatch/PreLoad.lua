-- HarvestMap UA compatibility/localization patch
--
-- HarvestMap already has a graceful built-in localization system:
-- Harvest.GetLocalization(tag) always falls back to English if a
-- translation is missing, and its own manifest tries to load
-- Localization/$(language).lua - which silently does nothing for "ua"
-- since HarvestMap ships no such file. Because of that graceful design,
-- this patch does NOT need any of the aggressive spoofing the TTC patch
-- needed - HarvestMap never breaks or shows error popups without it.
-- This patch only adds the missing Ukrainian text on top.
--
-- Our translation data lives in Localization/ua.lua under our OWN
-- namespace (GoA_HarvestMapUA), not under Harvest, because we can't
-- guarantee the "Harvest" table already exists by the time our own
-- manifest's files run (ESO doesn't guarantee load order between
-- unrelated addons). This file is the one that actually wires our data
-- into HarvestMap, and it works no matter which addon's files happen to
-- execute first: Harvest.GetLocalization is a public function, so we
-- wrap it directly - Lua resolves "Harvest.GetLocalization(...)" at call
-- time, not when the caller was defined.

local function InstallUALocalization()
	if Harvest == nil or type(Harvest.GetLocalization) ~= "function" then
		return false
	end

	if Harvest.UAPatch_LocalizationInstalled then
		return true
	end
	-- 1.1.1: only for the Ukrainian client (after /lang en HarvestMap stays English), like the LWC patch
	local lang = GetCVar("language.2")
	if lang ~= "ua" and lang ~= "ut" then
		return true
	end
	Harvest.UAPatch_LocalizationInstalled = true

	local uaData = GoA_HarvestMapUA or {}
	local uaStrings = uaData.strings or {}

	local originalGetLocalization = Harvest.GetLocalization
	Harvest.GetLocalization = function(tag)
		return uaStrings[tag] or originalGetLocalization(tag)
	end

	-- Node/container name detection: merge our Ukrainian container names
	-- (heavy sack, chest-like containers, etc) into the existing table.
	-- This is purely additive - HarvestMap already keeps the English
	-- names loaded as a permanent fallback, so this only helps, it can
	-- never break detection.
	Harvest.interactableName2PinTypeId = Harvest.interactableName2PinTypeId or {}
	for name, pinTypeConstantName in pairs(uaData.interactableNames or {}) do
		local pinTypeId = Harvest[pinTypeConstantName]
		if pinTypeId then
			Harvest.interactableName2PinTypeId[zo_strlower(name)] = pinTypeId
		end
	end

	-- HarvestMap bakes its keybind display names into the string table
	-- once, at load time, using whatever Harvest.GetLocalization returned
	-- back then (likely still English if we lost the load-order race).
	-- Re-run that same step now that our translations are wired in, so
	-- the keybind names in the Controls menu are Ukrainian too.
	local keybindStrings = {
		"SI_BINDING_NAME_HARVEST_SHOW_FILTER", "SI_BINDING_NAME_SKIP_TARGET",
		"SI_BINDING_NAME_TOGGLE_WORLDPINS", "SI_BINDING_NAME_TOGGLE_MAPPINS",
		"SI_BINDING_NAME_TOGGLE_MINIMAPPINS", "SI_BINDING_NAME_HARVEST_SHOW_PANEL",
		"HARVESTFARM_GENERATOR", "HARVESTFARM_EDITOR", "HARVESTFARM_SAVE",
	}
	for _, str in pairs(keybindStrings) do
		ZO_CreateStringId(str, Harvest.GetLocalization(str))
	end

	-- English text -> Ukrainian text, for controls that were already built in English
	local englishToUA = {}
	for tag, text in pairs(uaStrings) do
		local english = originalGetLocalization(tag)
		if type(english) == "string" and english ~= tag and english ~= text then
			englishToUA[english] = text
		end
	end
	Harvest.UAPatch_EnglishToUA = englishToUA

	return true
end

-- 1.1.1: HarvestMap builds its filter checkboxes (world map filter tab, filter window, tour editor)
-- in its own EVENT_ADD_ON_LOADED, which runs before this patch is loaded (DependsOn: HarvestMap).
-- Their labels were made from the English strings, so they get the Ukrainian text here, in place,
-- the same way HarvestMap set them (label field + label text + colour refresh).
local function RelabelCheckbox(checkbox, pinTypeId, textField)
	if not (checkbox and checkbox.label and pinTypeId) then return 0 end
	local text = Harvest.GetLocalization("pintype" .. pinTypeId)
	if checkbox.label[textField] == text then return 0 end
	checkbox.label[textField] = text
	ZO_CheckButton_SetLabelText(checkbox, text)
	ZO_CheckButtonLabel_ColorText(checkbox.label, false)
	return 1
end

local function RelabelFilters()
	if not Harvest or not Harvest.UAPatch_LocalizationInstalled then return end
	local changed = 0

	-- world map filter tab (keyboard); the gamepad one is built on demand and is already Ukrainian
	local mapPanel = Harvest.mapFilterPanel
	if mapPanel and type(mapPanel.checkboxes) == "table" then
		for pinTypeId, list in pairs(mapPanel.checkboxes) do
			for _, checkbox in pairs(list) do
				changed = changed + RelabelCheckbox(checkbox, pinTypeId, "text")
			end
		end
	end

	-- filter window (keybind "show filter"): two columns sized from the label widths
	local profiles = Harvest.filterProfiles
	if profiles and type(profiles.checkboxes) == "table" and Harvest.PINTYPES then
		local half = zo_floor(#Harvest.PINTYPES / 2)
		local column = {}
		for i, pinTypeId in ipairs(Harvest.PINTYPES) do column[pinTypeId] = (i < half) and 1 or 2 end
		local width1, width2, firstOfSecond = 240, 0, nil
		for _, checkbox in ipairs(profiles.checkboxes) do
			changed = changed + RelabelCheckbox(checkbox, checkbox.pinTypeId, "labelText")
			local width = checkbox.label and checkbox.label:GetTextWidth() or 0
			if column[checkbox.pinTypeId] == 1 then
				width1 = zo_max(width1, width)
			else
				width2 = zo_max(width2, width)
				firstOfSecond = firstOfSecond or checkbox
			end
		end
		if firstOfSecond and HarvestFilter and HarvestFilterDivider then
			local isValid, _, columnParent = firstOfSecond:GetAnchor(0)
			if isValid and columnParent and columnParent ~= HarvestFilter and columnParent ~= HarvestFilterDivider then
				columnParent:ClearAnchors()
				columnParent:SetAnchor(TOPLEFT, HarvestFilterDivider, BOTTOMLEFT, 85 + 32 + width1, 0)
			end
			HarvestFilter:SetWidth(zo_max(HarvestFilter:GetWidth(), 64 + width1 + width2))
		end
	end

	-- tour editor filters
	local farmFilters = Harvest.farm and Harvest.farm.filters
	if farmFilters and type(farmFilters.filterControls) == "table" then
		for pinTypeId, checkbox in pairs(farmFilters.filterControls) do
			changed = changed + RelabelCheckbox(checkbox, pinTypeId, "labelText")
		end
	end
	return changed
end

-- Settings panel (LibAddonMenu): the option tables were filled with English text at load time,
-- the controls are created when the panel is first opened. Swap the texts on the created controls.
local function TranslateSettingsPanel(panel)
	if not (Harvest and panel and panel == Harvest.optionsPanel) then return end
	local map = Harvest.UAPatch_EnglishToUA
	if not map then return end
	local function visit(control)
		-- GetChild can return nil for some indices (seen in game 2026-12-18): skip those
		if not control then return end
		local data = control.data
		if type(data) == "table" then
			if type(data.name) == "string" and map[data.name] then
				data.name = map[data.name]
				local label = control.label or control.header or control.title
				if label and label.SetText then label:SetText(data.name) end
			end
			if type(data.text) == "string" and map[data.text] and control.desc then
				data.text = map[data.text]
				control.desc:SetText(data.text)
			end
			if type(data.tooltipText) == "string" and map[data.tooltipText] then
				data.tooltipText = map[data.tooltipText]
			end
		end
		if not control.GetNumChildren then return end
		for i = 1, control:GetNumChildren() do
			visit(control:GetChild(i))
		end
	end
	visit(panel)
end

if InstallUALocalization() then
	RelabelFilters()
else
	EVENT_MANAGER:RegisterForEvent(
		"GoA_HarvestMapUAPatch_PreLoad",
		EVENT_ADD_ON_LOADED,
		function()
			if InstallUALocalization() then
				EVENT_MANAGER:UnregisterForEvent("GoA_HarvestMapUAPatch_PreLoad", EVENT_ADD_ON_LOADED)
				RelabelFilters()
			end
		end
	)
end

if CALLBACK_MANAGER then
	CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", TranslateSettingsPanel)
end

-- Safety net: HarvestMap builds its filter checkboxes and settings tables once, at load time
-- (before this patch), so they are re-labelled above (RelabelFilters, TranslateSettingsPanel).
-- Run both again after the first loading screen, in case some module initialised later.
-- Texts read on demand (notifications, map/compass tooltips) are Ukrainian anyway.
EVENT_MANAGER:RegisterForEvent(
	"GoA_HarvestMapUAPatch_PlayerActivated",
	EVENT_PLAYER_ACTIVATED,
	function()
		EVENT_MANAGER:UnregisterForEvent("GoA_HarvestMapUAPatch_PlayerActivated", EVENT_PLAYER_ACTIVATED)
		if InstallUALocalization() then
			RelabelFilters()
		end
	end
)
