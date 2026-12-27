-- Global cooldown bar in the gamepad style.
--   * Shows the global cooldown (GCD) as a bar that drains while the cooldown
--     runs down. Its length is the game's own, read from the slots.
--   * Turns the light attack colour for the last part of the cooldown (setting
--     7814), with a mark on the bar where that starts. The game has no light
--     attack event or window, so this is a timing cue the player sets, not a
--     game rule.
--   * Placed with the game's Edit HUD: the bar is registered as a gamepad HUD
--     element, so the player drags it anywhere, and Edit HUD offers its
--     orientation, length and light attack window (stored in this add-on's
--     settings, which show the same choices). Under the reticle until moved.
--   * Shown only in combat, while the ability bar is shown (HUD scenes), and
--     always while Edit HUD is open so it can be seen while it is placed.
--   * A skill with a cast or channel time longer than the global cooldown keeps the
--     bar running for that whole time, so the bar matches the time you are tied up.
-- GetSlotCooldownInfo reports a slot's cooldown with a global flag while the
-- global cooldown runs. The bar reads it again on every cooldown update, so
-- nothing is hard-coded. The cast or channel time comes from GetAbilityCastInfo.

local KelaPadUI = KelaPadUI

local NAMESPACE = "KelaPadUIEnhanced_GCDBar"
-- Fired by the Ability Bar settings rows so changes apply while the menu is open.
local SETTINGS_CHANGED_EVENT = "KELA_ACTIONBAR_SETTINGS_CHANGED"
-- The base game's HUD editor scene (ingame/hud/keyboard/hudeditor_keyboard.lua),
-- also used in gamepad mode.
local HUD_EDITOR_SCENE_NAME = "hud_editor_keyboard"

-- Orientation codes (setting 7812; names in KELA_GCD_ORIENTATION<code>).
local ORIENTATION_HORIZONTAL_CODE = 0
local ORIENTATION_VERTICAL_CODE = 1
-- Length codes (setting 7813; names in KELA_GCD_LENGTH<code>) and their size in
-- UI units: the width across, or the height upright.
local LENGTHS = { [0] = 160, [1] = 240, [2] = 360, [3] = 480 }
local DEFAULT_LENGTH_CODE = 1
-- Light attack window choices in Edit HUD (ms), the same steps as the setting.
local WEAVE_STEP_MS = 100
local WEAVE_MAX_MS = 1000
-- String ids for those choices are KELA_GCD_WEAVE<ms>, made at setup.
local WEAVE_STRING_PREFIX = "KELA_GCD_WEAVE"

local FIRST_SLOT = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
local LAST_NORMAL_SLOT = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + ACTION_BAR_SLOTS_PER_PAGE - 1
local ULTIMATE_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1

-- The gamepad medium status bar art is drawn at this thickness.
local BAR_THICKNESS = 12
-- Default place: centred under the reticle (a 64 px texture centred on the
-- screen, so its bottom edge is 32 px below the centre), this far below it.
local RETICLE_HALF_SIZE = 32
local RETICLE_GAP = 12
local TRACK_ALPHA = 0.5
-- The light attack mark: a line across the bar, as long as the bar is thick.
local MARK_THICKNESS = 2
-- Above the fill and its gloss (levels 500 and 550 in the game's status bar
-- templates, statusbartemplates_gamepad.xml). A higher level alone still drew
-- under the fill in game, so the mark is also on the overlay layer, which draws
-- above the controls layer the bars use.
local MARK_DRAW_LEVEL = 600
-- The global cooldown's length until the game reports one (the game reported
-- 1000 ms in testing); the mark is placed against the last length seen.
local DEFAULT_GCD_MS = 1000
-- While Edit HUD is open the bar shows half full, so its fill can be seen.
local PREVIEW_FILL = 0.5

-- Colours: the running cooldown, and the light attack cue.
local COOLDOWN_COLOR = ZO_SELECTED_TEXT
local WEAVE_COLOR = ZO_SUCCEEDED_TEXT

-- Diagnostics go to LibDebugLogger (read in SavedVariables/LibDebugLogger.lua).
local function Log(message, ...)
	local logger = KelaPadUI.log
	if logger then
		logger:Info("GCD bar: " .. message, ...)
	end
end

local inCombat = false
local editorShowing = false
-- The last shown state written to the log, so a refresh logs only changes.
local loggedShown = nil
-- Whether a global cooldown has been seen since the last reload.
local loggedCooldown = false
-- The running global cooldown, or nil: when it started, and how much was left
-- and in total (ms).
local cooldown = nil
-- The cast or channeled skill in progress, or nil: when it started and its length (ms).
-- Only one longer than the global cooldown is kept.
local channel = nil
local holder
local track
-- One fill per orientation (the game has separate horizontal and vertical art);
-- `fill` is the one in use.
local horizontalFill
local verticalFill
local fill
local mark
-- The length of the last global cooldown seen (ms), for placing the mark.
local lastDurationMs = DEFAULT_GCD_MS

local function GetSettingCode(settingId, default, last)
	local value = KelaPadUI.GetSettingNumber(KelaPadUI.Setting.SYSTEM, settingId) or default
	value = math.floor(value)
	if value < 0 or value > last then
		return default
	end
	return value
end

local function GetOrientation()
	return GetSettingCode(KelaPadUI.Setting.PANEL_ACTIONBAR_GCD_ORIENTATION, ORIENTATION_HORIZONTAL_CODE, ORIENTATION_VERTICAL_CODE)
end

local function GetLengthCode()
	return GetSettingCode(KelaPadUI.Setting.PANEL_ACTIONBAR_GCD_LENGTH, DEFAULT_LENGTH_CODE, #LENGTHS)
end

local function GetWeaveMs()
	return math.max(0, KelaPadUI.GetSettingNumber(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_ACTIONBAR_GCD_WEAVE_MS) or 0)
end

-- The window as one of Edit HUD's choices: the nearest step.
local function GetWeaveChoice()
	local choice = zo_round(GetWeaveMs() / WEAVE_STEP_MS) * WEAVE_STEP_MS
	return math.min(WEAVE_MAX_MS, choice)
end

-- Puts the mark where the fill's edge is when the light attack colour starts.
-- The fill drains toward the bar's start: the left end across, the bottom end
-- upright (confirmed in game).
local function ApplyMark()
	if not mark then
		return
	end
	local weaveMs = GetWeaveMs()
	if weaveMs <= 0 or weaveMs >= lastDurationMs then
		mark:SetHidden(true)
		return
	end
	local share = weaveMs / lastDurationMs
	mark:ClearAnchors()
	if GetOrientation() == ORIENTATION_VERTICAL_CODE then
		mark:SetDimensions(BAR_THICKNESS, MARK_THICKNESS)
		mark:SetAnchor(CENTER, holder, BOTTOM, 0, -zo_round(holder:GetHeight() * share))
	else
		mark:SetDimensions(MARK_THICKNESS, BAR_THICKNESS)
		mark:SetAnchor(CENTER, holder, LEFT, zo_round(holder:GetWidth() * share), 0)
	end
	mark:SetHidden(false)
end

-- Sizes the bar from its orientation and length, and picks the fill. The place
-- is Edit HUD's: only the size changes here, and the bar is anchored by its
-- centre, so it grows around where the player put it.
local function ApplyLayout()
	if not holder then
		return
	end
	local length = LENGTHS[GetLengthCode()]
	local vertical = GetOrientation() == ORIENTATION_VERTICAL_CODE
	if vertical then
		holder:SetDimensions(BAR_THICKNESS, length)
	else
		holder:SetDimensions(length, BAR_THICKNESS)
	end
	local newFill = vertical and verticalFill or horizontalFill
	if newFill ~= fill then
		local min, max = fill:GetMinMax()
		local value = fill:GetValue()
		fill:SetHidden(true)
		fill = newFill
		fill:SetMinMax(min, max)
		fill:SetValue(value)
		fill:SetHidden(false)
	end
	ApplyMark()
end

-- Shown in combat while the ability bar is shown, and always while Edit HUD is
-- open.
local function IsBarShown()
	if editorShowing then
		return true
	end
	return inCombat and ACTION_BAR_FRAGMENT:IsShowing()
end

local function SetFillColor(color)
	fill:SetColor(color:UnpackRGBA())
end

local function ShowPreview()
	fill:SetMinMax(0, 1)
	fill:SetValue(PREVIEW_FILL)
	SetFillColor(COOLDOWN_COLOR)
end

local function Refresh()
	local shown = IsBarShown()
	holder:SetHidden(not shown)
	if editorShowing and not cooldown then
		ShowPreview()
	end
	if shown ~= loggedShown then
		loggedShown = shown
		Log("shown=%s inCombat=%s editor=%s at %d,%d size %dx%d",
			tostring(shown), tostring(inCombat), tostring(editorShowing),
			zo_round(holder:GetLeft()), zo_round(holder:GetTop()),
			zo_round(holder:GetWidth()), zo_round(holder:GetHeight()))
	end
end

local function StopCooldown()
	cooldown = nil
	channel = nil
	holder:SetHandler("OnUpdate", nil)
	if editorShowing then
		ShowPreview()
	else
		fill:SetValue(0)
	end
end

local function OnBarUpdate()
	local current = cooldown
	if not current then
		return
	end
	local left = current.remainMs - (GetGameTimeMilliseconds() - current.startMs)
	if left <= 0 then
		StopCooldown()
	else
		fill:SetValue(left)
		local weaveMs = GetWeaveMs()
		SetFillColor((weaveMs > 0 and left <= weaveMs) and WEAVE_COLOR or COOLDOWN_COLOR)
	end
end

local function StartCooldown(remainMs, durationMs)
	cooldown = { startMs = GetGameTimeMilliseconds(), remainMs = remainMs }
	if durationMs ~= lastDurationMs then
		lastDurationMs = durationMs
		ApplyMark()
	end
	fill:SetMinMax(0, durationMs)
	OnBarUpdate()
	holder:SetHandler("OnUpdate", OnBarUpdate)
end

local function ForEachSlot(callback)
	for slot = FIRST_SLOT, LAST_NORMAL_SLOT do
		callback(slot)
	end
	callback(ULTIMATE_SLOT)
end

-- The time left and the length of the global cooldown on the active bar, or nil
-- when none runs. Several slots can report it; the longest time left wins.
local function ReadGlobalCooldown()
	local category = GetActiveHotbarCategory()
	local bestRemain = 0
	local bestDuration = 0
	ForEachSlot(function(slot)
		local remain, duration, isGlobal = GetSlotCooldownInfo(slot, category)
		if isGlobal and duration > 0 and remain > bestRemain then
			bestRemain = remain
			bestDuration = duration
		end
	end)
	if bestRemain > 0 then
		return bestRemain, bestDuration
	end
	return nil, nil
end

-- The time left of the cast or channel in progress (ms); nil when there is none.
local function GetChannelRemaining()
	if not channel then
		return nil
	end
	local left = channel.durationMs - (GetGameTimeMilliseconds() - channel.startMs)
	if left <= 0 then
		channel = nil
		return nil
	end
	return left
end

local function OnCooldownsUpdated()
	-- The global cooldown ends long before a long cast or channel does: keep its bar.
	local channelLeft = GetChannelRemaining()
	if channelLeft then
		return
	end
	local remainMs, durationMs = ReadGlobalCooldown()
	if remainMs then
		if not loggedCooldown then
			loggedCooldown = true
			Log("first global cooldown read: %d ms left of %d ms", remainMs, durationMs)
		end
		StartCooldown(remainMs, durationMs)
	elseif cooldown then
		StopCooldown()
	end
end

-- A skill was used. One whose cast or channel time is longer than the global cooldown starts the bar
-- for that whole time; any other skill ends the previous one, and the global cooldown read takes over.
local function OnSlotAbilityUsed(_, slot)
	channel = nil
	local abilityId = GetSlotBoundId(slot, GetActiveHotbarCategory())
	if not abilityId or abilityId == 0 then
		return
	end
	local _, durationMs = GetAbilityCastInfo(abilityId)
	if durationMs and durationMs > DEFAULT_GCD_MS then
		Log("cast or channel %d ms (ability %d)", durationMs, abilityId)
		channel = { startMs = GetGameTimeMilliseconds(), durationMs = durationMs }
		StartCooldown(durationMs, durationMs)
	end
end

-- Being interrupted ends a cast or channel.
local function OnInterrupted()
	if channel then
		StopCooldown()
	end
end

local function OnCombatState(_, nowInCombat)
	inCombat = nowInCombat
	if not inCombat and cooldown then
		StopCooldown()
	end
	Refresh()
end

local function OnLayoutChanged()
	ApplyLayout()
	Refresh()
end

local function OnPlayerActivated()
	inCombat = IsUnitInCombat("player")
	ApplyLayout()
	OnCooldownsUpdated()
	Refresh()
end

local function OnEditorStateChange(_, newState)
	local showing = newState == SCENE_SHOWING or newState == SCENE_SHOWN
	if showing ~= editorShowing then
		editorShowing = showing
		if not showing and not cooldown then
			fill:SetValue(0)
		end
		Refresh()
	end
end

local function CreateFill(name, template)
	local bar = CreateControlFromVirtual(NAMESPACE .. name, holder, template)
	bar:SetAnchor(TOPLEFT, holder, TOPLEFT)
	bar:SetAnchor(BOTTOMRIGHT, holder, BOTTOMRIGHT)
	bar:SetDrawLevel(1)
	bar:SetMinMax(0, 1)
	bar:SetValue(0)
	bar:SetColor(COOLDOWN_COLOR:UnpackRGBA())
	bar:SetHidden(true)
	return bar
end

local function CreateBar()
	-- A top-level window, as the add-on's other screens use: the first build, a
	-- plain control parented to GuiRoot, never appeared in game.
	holder = WINDOW_MANAGER:CreateTopLevelWindow(NAMESPACE .. "Bar")
	holder:SetHidden(true)
	-- Above the HUD's own bars, so the health bar never covers it.
	holder:SetDrawTier(DT_HIGH)

	-- Edit HUD frames an element by its `hudElementRef` child, as the game's
	-- ZO_HUDManager_Element template sets up (ingame/hud/hudmanager.xml).
	local ref = WINDOW_MANAGER:CreateControl(NAMESPACE .. "BarHUDElementRef", holder, CT_CONTROL)
	ref:SetAnchorFill(holder)
	holder.hudElementRef = ref

	-- The dark track behind the fill, so the empty bar still shows where it is.
	track = WINDOW_MANAGER:CreateControl(NAMESPACE .. "Track", holder, CT_BACKDROP)
	track:SetAnchorFill(holder)
	track:SetEdgeColor(0, 0, 0, 0)
	track:SetCenterColor(0, 0, 0, TRACK_ALPHA)
	track:SetDrawLevel(0)

	-- The game's own gamepad status bars (the ones its ability timers use).
	horizontalFill = CreateFill("Fill", "ZO_GamepadStatusBarMedium")
	verticalFill = CreateFill("VerticalFill", "ZO_VerticalGamepadStatusBarMedium")
	fill = horizontalFill
	fill:SetHidden(false)

	mark = WINDOW_MANAGER:CreateControl(NAMESPACE .. "Mark", holder, CT_TEXTURE)
	mark:SetColor(WEAVE_COLOR:UnpackRGBA())
	mark:SetDrawLayer(DL_OVERLAY)
	mark:SetDrawLevel(MARK_DRAW_LEVEL)
	mark:SetHidden(true)
end

-- Names the light attack window choices for Edit HUD, which reads a choice's
-- name as GetString(prefix, value). Made at setup so the format string is the
-- client's language.
local function CreateWeaveChoices()
	local values = {}
	for ms = 0, WEAVE_MAX_MS, WEAVE_STEP_MS do
		values[#values + 1] = ms
		local stringId = WEAVE_STRING_PREFIX .. ms
		if _G[stringId] == nil then
			local text = ms == 0 and GetString(KELA_SETTING_INFO_OFF) or zo_strformat(GetString(KELA_GCD_WEAVE_VALUE), ms)
			ZO_CreateStringId(stringId, text)
		end
	end
	return values
end

-- An Edit HUD choice that reads and writes one of this add-on's settings.
local function LayoutOption(name, key, settingId, prefix, values, getCode)
	return
	{
		type = ZO_HUD_EDITOR_OPTION_TYPES.ENUM,
		name = GetString(name),
		key = key,
		valueStringPrefix = prefix,
		values = values,
		defaultValue = getCode,
		-- Stored in this add-on's settings, not the HUD layout.
		dontSave = true,
		callback = function(_, _, oldValue, value)
			if value ~= oldValue then
				KelaPadUI.SetSetting(KelaPadUI.Setting.SYSTEM, settingId, tostring(value))
				OnLayoutChanged()
			end
		end,
	}
end

local function RegisterWithEditHud()
	local defaultAnchor = ZO_Anchor:New(CENTER, GuiRoot, CENTER, 0, RETICLE_HALF_SIZE + RETICLE_GAP + BAR_THICKNESS / 2)
	defaultAnchor:Set(holder)
	local options =
	{
		LayoutOption(KELA_SETTINGS_ACTIONBAR_GCD_ORIENTATION, "Orientation", KelaPadUI.Setting.PANEL_ACTIONBAR_GCD_ORIENTATION,
			"KELA_GCD_ORIENTATION", { ORIENTATION_HORIZONTAL_CODE, ORIENTATION_VERTICAL_CODE }, GetOrientation),
		LayoutOption(KELA_SETTINGS_ACTIONBAR_GCD_LENGTH, "Length", KelaPadUI.Setting.PANEL_ACTIONBAR_GCD_LENGTH,
			"KELA_GCD_LENGTH", { 0, 1, 2, 3 }, GetLengthCode),
		LayoutOption(KELA_SETTINGS_ACTIONBAR_GCD_WEAVE_MS, "LightAttackWindow", KelaPadUI.Setting.PANEL_ACTIONBAR_GCD_WEAVE_MS,
			WEAVE_STRING_PREFIX, CreateWeaveChoices(), GetWeaveChoice),
	}
	HUD_MANAGER:RegisterGamepadElement(holder, GetString(KELA_GCD_HUD_NAME), { defaultAnchor = defaultAnchor }, options)
end

function KelaPadUI.SetupGCDBar()
	if KelaPadUI.KelaGCDBarInitialized then
		return
	end
	KelaPadUI.KelaGCDBarInitialized = true

	CreateBar()
	ApplyLayout()
	-- Before EVENT_ADD_ONS_LOADED, when Edit HUD applies saved places.
	RegisterWithEditHud()
	Log("set up")
	EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
	EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_ACTION_UPDATE_COOLDOWNS, OnCooldownsUpdated)
	EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
	EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_ACTION_SLOT_ABILITY_USED, OnSlotAbilityUsed)
	-- One registration, all filters in one call.
	EVENT_MANAGER:RegisterForEvent(NAMESPACE .. "_Interrupted", EVENT_COMBAT_EVENT, OnInterrupted)
	EVENT_MANAGER:AddFilterForEvent(NAMESPACE .. "_Interrupted", EVENT_COMBAT_EVENT,
		REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_INTERRUPT,
		REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
	CALLBACK_MANAGER:RegisterCallback(SETTINGS_CHANGED_EVENT, OnLayoutChanged)
	ACTION_BAR_FRAGMENT:RegisterCallback("StateChange", Refresh)
	local editorScene = SCENE_MANAGER:GetScene(HUD_EDITOR_SCENE_NAME)
	if editorScene then
		editorScene:RegisterCallback("StateChange", OnEditorStateChange)
	end
end
