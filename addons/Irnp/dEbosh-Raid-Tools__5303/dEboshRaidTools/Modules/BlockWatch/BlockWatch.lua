-- Inspired by Am I Blocking? by Qcell and Am I Blocking+ by Lykeion.
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("BlockWatch")
local EVENT_MANAGER = RaidTools.Events("BlockWatch", "BlockWatch")
-- BlockWatch: предупреждает, что кнопка блока зажата, а блока нет.
local NAME = "BlockWatch"
local DODGE_EFFECT_ID, DODGE_TIME, GRACE = 28549, 600, 150

local moving = false -- unlocked together with the whole interface, not saved
local function T(russian, english) return RaidTools.lang == "ru" and russian or english end

local DEFAULTS = {
	x = 0, y = 180, size = 34, locked = true, tankOnly = false,
	okColor = { 0.55, 0.85, 1, 1 }, badColor = { 1, 0.25, 0.2, 1 },
	edge = true, blur = false, sound = "GENERAL_ALERT_ERROR", interval = 700,
	counters = true, okText = "", badText = "",
}

local sv, window, status, counters, edge, border
local dodgeAt, lostAt, soundAt, blurred = 0, nil, 0, false

-- пустое поле = стандартная надпись
local function Phrase(custom, default)
	return custom ~= "" and custom or default
end

local function Allowed()
	return not (IsUnitDead("player") or IsUnitSwimming("player"))
		and (not sv.tankOnly or GetSelectedLFGRole() == LFG_ROLE_TANK)
end

-- во время настоящего блока восстановление выносливости (или магии у ледяного посоха) равно нулю
local function ReallyBlocking(now)
	if now - dodgeAt < DODGE_TIME then return true end
	local fight = IsUnitInCombat("player")
	local stamina = GetPlayerStat(fight and STAT_STAMINA_REGEN_COMBAT or STAT_STAMINA_REGEN_IDLE, STAT_BONUS_OPTION_APPLY_BONUS)
	local magicka = GetPlayerStat(fight and STAT_MAGICKA_REGEN_COMBAT or STAT_MAGICKA_REGEN_IDLE, STAT_BONUS_OPTION_APPLY_BONUS)
	return stamina == 0 or magicka == 0
end

local function SetBlur(on)
	if on == blurred then return end
	blurred = on
	if on then
		SetFullscreenEffect(FULLSCREEN_EFFECT_UNIFORM_BLUR)
	else
		SetFullscreenEffect(FULLSCREEN_EFFECT_NONE)
	end
end

local function BlockResource()
	local slot = GetActiveWeaponPairInfo() == ACTIVE_WEAPON_PAIR_MAIN and EQUIP_SLOT_MAIN_HAND or EQUIP_SLOT_BACKUP_MAIN
	return GetItemWeaponType(BAG_WORN, slot) == WEAPONTYPE_FROST_STAFF
		and COMBAT_MECHANIC_FLAGS_MAGICKA or COMBAT_MECHANIC_FLAGS_STAMINA
end

local function Left(statType, resource)
	local _, cost = GetAdvancedStatValue(statType)
	if not cost or cost <= 0 then return "-" end
	return zo_floor(GetUnitPower("player", resource) / cost)
end

local function UpdateCounters(visible)
	counters:SetHidden(not (visible and sv.counters))
	if counters:IsHidden() then return end
	counters:SetText(string.format("%s %s    %s %s    %s %s",
		T("Блок", "Block"), Left(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_COST, BlockResource()),
		T("Удар", "Bash"), Left(ADVANCED_STAT_DISPLAY_TYPE_BASH_COST, COMBAT_MECHANIC_FLAGS_STAMINA),
		T("Уклон", "Dodge"), Left(ADVANCED_STAT_DISPLAY_TYPE_DODGE_COST, COMBAT_MECHANIC_FLAGS_STAMINA)))
end

local function Update()
	local now = GetGameTimeMilliseconds()
	local pressed = Allowed() and IsBlockActive()
	local lost = false
	if pressed and not ReallyBlocking(now) then
		lostAt = lostAt or now
		lost = now - lostAt >= GRACE -- короткий провал не считаем срывом
	else
		lostAt = nil
	end

	local preview = moving or not sv.locked
	status:SetHidden(not (pressed or preview))
	if lost then
		status:SetText(Phrase(sv.badText, T("БЛОК СОРВАН!", "BLOCK LOST!")))
		status:SetColor(unpack(sv.badColor))
		if sv.sound ~= "NONE" and now - soundAt >= sv.interval then
			soundAt = now
			PlaySound(SOUNDS[sv.sound])
		end
	else
		status:SetText(Phrase(sv.okText, T("БЛОК", "GUARD")))
		status:SetColor(unpack(sv.okColor))
	end
	edge:SetHidden(not (lost and sv.edge))
	border:SetEdgeColor(unpack(sv.badColor))
	SetBlur(lost and sv.blur)
	UpdateCounters(pressed or preview)
end

local function ApplyLayout()
	window:ClearAnchors()
	window:SetAnchor(CENTER, GuiRoot, CENTER, sv.x, sv.y)
	window:SetMouseEnabled(moving or not sv.locked)
	window:SetMovable(moving or not sv.locked)
	status:SetFont("$(BOLD_FONT)|" .. sv.size .. "|soft-shadow-thick")
	counters:SetFont("$(MEDIUM_FONT)|" .. zo_floor(sv.size * 0.55) .. "|soft-shadow-thin")
end

local function CreateUI()
	local wm = WINDOW_MANAGER
	window = wm:CreateTopLevelWindow("BlockWatchWindow")
	window:SetDimensions(420, 90)
	window:SetClampedToScreen(true)
	window:SetHandler("OnMoveStop", function()
		local x, y = window:GetCenter()
		local cx, cy = GuiRoot:GetCenter()
		sv.x, sv.y = x - cx, y - cy
	end)
	status = wm:CreateControl("BlockWatchStatus", window, CT_LABEL)
	status:SetAnchor(TOP, window, TOP, 0, 0)
	counters = wm:CreateControl("BlockWatchCounters", window, CT_LABEL)
	counters:SetAnchor(TOP, status, BOTTOM, 0, 4)

	edge = wm:CreateTopLevelWindow("BlockWatchEdge")
	edge:SetAnchorFill(GuiRoot)
	border = wm:CreateControl("BlockWatchBorder", edge, CT_BACKDROP)
	border:SetAnchorFill(edge)
	border:SetCenterColor(0, 0, 0, 0)
	border:SetEdgeTexture("", 1, 1, 8)
	edge:SetHidden(true)

	-- панель видна только в игровом интерфейсе, не поверх меню
	local fragment = ZO_SimpleSceneFragment:New(window)
	HUD_SCENE:AddFragment(fragment)
	HUD_UI_SCENE:AddFragment(fragment)
	RaidTools.AddMover(function(value)
		moving = value
		RaidTools.Detach(window, fragment, value)
		ApplyLayout()
	end)
end

local function Settings()
	local options = {}
	local function Add(kind, key, name, extra)
		local o = extra or {}
		o.type, o.name = kind, name
		if kind == "colorpicker" then
			o.getFunc = function() return unpack(sv[key]) end
			o.setFunc = function(r, g, b, a) sv[key] = { r, g, b, a } end
		else
			o.getFunc = function() return sv[key] end
			o.setFunc = function(v) sv[key] = v; ApplyLayout() end
		end
		table.insert(options, o)
	end
	Add("checkbox", "locked", T("Закрепить панель", "Lock panel"))
	Add("checkbox", "tankOnly", T("Только в роли танка", "Tank role only"))
	Add("slider", "size", T("Размер текста", "Text size"), { min = 18, max = 60, step = 1 })
	Add("editbox", "okText", T("Свой текст при блоке", "Guard text"),
		{ tooltip = T("Оставьте пустым для стандартного", "Leave empty for default") })
	Add("editbox", "badText", T("Свой текст при срыве", "Alert text"),
		{ tooltip = T("Оставьте пустым для стандартного", "Leave empty for default") })
	Add("colorpicker", "okColor", T("Цвет при блоке", "Guard color"))
	Add("colorpicker", "badColor", T("Цвет тревоги", "Alert color"))
	Add("checkbox", "edge", T("Рамка по краям экрана", "Screen border"))
	Add("checkbox", "blur", T("Размытие экрана", "Screen blur"))
	Add("dropdown", "sound", T("Звук", "Sound"), {
		choices = { T("Нет", "None"), T("Ошибка", "Error"), T("Граница дуэли", "Duel boundary") },
		choicesValues = { "NONE", "GENERAL_ALERT_ERROR", "DUEL_BOUNDARY_WARNING" },
	})
	Add("slider", "interval", T("Повтор звука, мс", "Sound repeat, ms"), { min = 200, max = 2000, step = 100 })
	Add("checkbox", "counters", T("Сколько блоков, ударов, уклонений осталось", "Actions left counters"))
	LibAddonMenu2:RegisterAddonPanel("BlockWatchPanel", { type = "panel", name = NAME })
	LibAddonMenu2:RegisterOptionControls("BlockWatchPanel", options)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
	if addon ~= NAME then return end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	sv = ZO_SavedVars:NewAccountWide("BlockWatchSaved", 1, nil, DEFAULTS)
	CreateUI()
	ApplyLayout()
	Settings()
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, function() dodgeAt = GetGameTimeMilliseconds() end)
	EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_COMBAT_EVENT,
		REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
		REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_EFFECT_GAINED,
		REGISTER_FILTER_ABILITY_ID, DODGE_EFFECT_ID)
	EVENT_MANAGER:RegisterForUpdate(NAME, 50, Update)
end)
