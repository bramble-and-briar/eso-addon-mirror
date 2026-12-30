local L = RaidTools.L
-- Addition by @Irnp to the Alternative Group Frames (AGF) module.
-- License: GPL-3.0, see LICENSE.
-- Модуль: таймер отката банки. Первые секунды (CC-иммунитет) выделяются цветом.
-- Данные передаются группе через LibGroupBroadcast.
local M = RaidTools.ALTGF_MODULES
local NAME = "AltGroupFramesPotionTimer"

-- ID протокола уникален среди всех аддонов (0-511) и одинаков у всей группы.
-- Блок 380-389 записан за .Ebosh Raid Tools: https://wiki.esoui.com/LibGroupBroadcast_IDs
local PROTOCOL_ID = 380
-- Потолок значения в протоколе. Менять нельзя: сломается обмен с теми, у кого старая версия.
local MAX_COOLDOWN = 45

M.AddDefaults({
	POTION_ENABLED = true,
	POTION_COOLDOWN = 45,
	POTION_IMMUNITY = 10.5,
	POTION_DELAY = 0,
	POTION_SHARE = true,
	POTION_SHOW_OWN = true,
	POTION_SHOW_OTHERS = true,
	POTION_COMBAT_ONLY = false,
	POTION_SHOW_READY = false,
	POTION_DECIMALS = 0,
	POTION_SIDE = "left",
	POTION_GAP = 4,
	POTION_FONT = "$(GAMEPAD_MEDIUM_FONT)",
	POTION_FONTSIZE = 0, -- 0 = как у имён
	POTION_COLOR_IMMUNE = { 1, 0.15, 0.15, 1 },
	POTION_COLOR_COOLDOWN = { 1, 1, 1, 1 },
	POTION_COLOR_READY = { 0.4, 1, 0.4, 1 },
})

local timers = {} -- [@account] = { start, length } по часам этого клиента
local labels = {} -- [frame] = label
local protocol
local channel
local lastShare = 0
local RESEND = 5 -- с: повтор, пока идёт откат, на случай потерянного сообщения

local function FontSize(settings)
	local size = M.sv.POTION_FONTSIZE
	return size > 0 and size or settings.UNIT_FRAME_FONTSIZE
end

-- ширина колонки таймера с той стороны фрейма, где он стоит
local function ColumnWidth(settings, side)
	local sv = M.sv
	if not sv or not sv.POTION_ENABLED or sv.POTION_SIDE ~= side then return 0 end
	local factor = sv.POTION_DECIMALS > 0 and 1.6 or sv.POTION_SHOW_READY and 1.35 or 1
	return zo_ceil(FontSize(settings) * factor) + sv.POTION_GAP - 1
end
RaidTools.ALTGF_PotionWidthProvider = ColumnWidth

-- age: сколько секунд прошло с использования банки к этому моменту
local function Start(unitTag, length, age)
	local name = GetUnitDisplayName(unitTag)
	if name and name ~= "" then
		timers[name] = { start = GetGameTimeSeconds() - age, length = length }
	end
end

local function Remaining(timer)
	return timer.start + timer.length - GetGameTimeSeconds()
end

local function Share()
	if not protocol or not M.sv.POTION_SHARE or not IsUnitGrouped("player") then return end
	local timer = timers[GetUnitDisplayName("player")]
	if not timer or timer.test then return end
	local remaining, now = Remaining(timer), GetGameTimeSeconds()
	if remaining <= 1 or now - lastShare < RESEND then return end
	if protocol:Send({ remaining = math.min(remaining, MAX_COOLDOWN) }) ~= false then
		lastShare = now
		channel.sent = channel.sent + 1
	end
end

local function OnSlotUpdate(_, _, _, _, soundCategory, _, stackChange)
	if soundCategory ~= ITEM_SOUND_CATEGORY_POTION or stackChange ~= -1 then return end
	if GetInteractionType() ~= INTERACTION_NONE then return end -- продажа, банк и т.п.
	local timer = timers[GetUnitDisplayName("player")]
	if timer and Remaining(timer) > 1 then return end

	local cooldown = M.sv.POTION_COOLDOWN
	Start("player", cooldown, 0)
	lastShare = 0
	Share()
end

local function UpdateLabel(manager, unitTag, frame)
	local sv = M.sv
	local label = labels[frame]
	if not label then
		label = WINDOW_MANAGER:CreateControl("ALTGF_Potion" .. unitTag, frame:GetControl(), CT_LABEL)
		label:SetDimensions(0, 0)
		label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
		labels[frame] = label
	end

	local shown
	if AreUnitsEqual(unitTag, "player") then
		shown = sv.POTION_SHOW_OWN
	else
		shown = sv.POTION_SHOW_OTHERS
	end
	if sv.POTION_COMBAT_ONLY and not IsUnitInCombat("player") then shown = false end

	local timer = shown and timers[frame.accountName]
	local text, color = "", sv.POTION_COLOR_COOLDOWN
	if timer then
		local remaining = Remaining(timer)
		if remaining > 0 then
			if GetGameTimeSeconds() - timer.start < sv.POTION_IMMUNITY then
				color = sv.POTION_COLOR_IMMUNE
			end
			text = remaining <= sv.POTION_DECIMALS and string.format("%.1f", remaining) or zo_ceil(remaining)
		elseif sv.POTION_SHOW_READY then
			text, color = "OK", sv.POTION_COLOR_READY
		end
	end

	label:ClearAnchors()
	if sv.POTION_SIDE == "right" then
		label:SetAnchor(LEFT, frame:GetControl(), RIGHT, sv.POTION_GAP, 0)
		label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
	else
		label:SetAnchor(RIGHT, frame:GetControl(), LEFT, -sv.POTION_GAP, 0)
		label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
	end
	label:SetFont(sv.POTION_FONT .. "|" .. FontSize(manager.SETTINGS) .. "|soft-shadow-thick")
	label:SetColor(unpack(color))
	label:SetText(text)
	label:SetHidden(false)
end

local function UpdateLabels()
	Share()
	local manager = RaidTools.ALT_GROUP_FRAMES
	for unitTag, frame in pairs(manager.unitFrames) do
		if frame:IsActive() and not frame:IsCompanion() then
			UpdateLabel(manager, unitTag, frame)
		end
	end
end

-- включает или полностью выключает модуль без перезагрузки интерфейса
local function ApplyEnabled()
	EVENT_MANAGER:UnregisterForUpdate(NAME)
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
	if not M.sv.POTION_ENABLED then
		ZO_ClearTable(timers)
		for _, label in pairs(labels) do
			label:SetHidden(true)
		end
		return
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
	EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
		REGISTER_FILTER_BAG_ID, BAG_BACKPACK,
		REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
	EVENT_MANAGER:RegisterForUpdate(NAME, 100, UpdateLabels)
end

local function SetupBroadcast()
	local LGB = LibGroupBroadcast
	if not LGB then return end -- без библиотеки виден только свой таймер
	local handler = LGB:RegisterHandler("AltGroupFrames")
	handler:SetDisplayName("Alternative Group Frames")
	handler:SetDescription(L("Таймеры зелий участников группы"))

	protocol = handler:DeclareProtocol(PROTOCOL_ID, "ALTGF_PotionTimer")
	protocol:AddField(LGB.CreateNumericField("remaining", {
		minValue = 0, maxValue = MAX_COOLDOWN, precision = 0.1, trimValues = true,
	}))
	protocol:OnData(function(unitTag, data)
		RaidTools.Received(channel, unitTag)
		if M.sv.POTION_ENABLED and not AreUnitsEqual(unitTag, "player") then
			-- сообщение шло POTION_DELAY секунд: банку выпили на столько раньше
			local timer = timers[GetUnitDisplayName(unitTag)]
			if not timer then lastShare = 0 end -- новый участник: отдаём ему свой откат
			local age = M.sv.POTION_DELAY
			if timer and math.abs(Remaining(timer) - (data.remaining - age)) < 4 then return end -- повтор
			local length, full = data.remaining, M.sv.POTION_COOLDOWN
			if length < full - 2 then -- пришёл только повтор: банка выпита раньше
				length, age = full, full - length + age
			end
			Start(unitTag, length, age)
		end
	end)
	local ready = protocol:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = true })
	channel = RaidTools.Channel("банки", protocol, ready)
end

local function AddSettings(manager)
	local function Changed(key)
		if key == "POTION_ENABLED" then ApplyEnabled() end
		M.Refresh()
	end
	local function Disabled() return not M.sv.POTION_ENABLED end
	local function Option(kind, key, name, extra)
		extra = extra or {}
		if key ~= "POTION_ENABLED" then extra.disabled = extra.disabled or Disabled end
		return M.Option(Changed, kind, key, name, extra)
	end
	local function NoLibrary() return Disabled() or not LibGroupBroadcast end

	M.AddSection("Таймер банки", {
		Option("checkbox", "POTION_ENABLED", "Включить модуль"),

		{ type = "header", name = "Время" },
		Option("slider", "POTION_COOLDOWN", "Откат банки, сек", {
			min = 20, max = MAX_COOLDOWN, step = 0.5, decimals = 1,
			tooltip = "Ваш откат. Он же передаётся группе.",
		}),
		Option("slider", "POTION_IMMUNITY", "CC-иммунитет (цифры красные), сек", {
			min = 0, max = 20, step = 0.1, decimals = 1,
			tooltip = "Сколько секунд после использования банки таймер выделен цветом. 0 — не выделять.",
		}),

		{ type = "header", name = "Передача группе" },
		Option("checkbox", "POTION_SHARE", "Отправлять свой таймер", { disabled = NoLibrary }),
		Option("slider", "POTION_DELAY", "Задержка передачи, сек", {
			min = 0, max = 5, step = 0.1, decimals = 1, disabled = NoLibrary,
			tooltip = "Насколько чужие данные приходят с опозданием. Это время вычитается из чужих таймеров.",
		}),

		{ type = "header", name = "Что показывать" },
		Option("checkbox", "POTION_SHOW_OWN", "Свой таймер"),
		Option("checkbox", "POTION_SHOW_OTHERS", "Таймеры союзников"),
		Option("checkbox", "POTION_COMBAT_ONLY", "Только в бою"),
		Option("checkbox", "POTION_SHOW_READY", "Писать OK, когда откат прошёл", {
			tooltip = "У союзников — только если от них уже приходил таймер.",
		}),
		Option("slider", "POTION_DECIMALS", "Десятые доли в последние N сек", {
			min = 0, max = 10, step = 1, tooltip = "0 — только целые секунды.",
		}),

		{ type = "header", name = "Внешний вид" },
		Option("dropdown", "POTION_SIDE", "Сторона фрейма", {
			choices = { "Слева", "Справа" }, choicesValues = { "left", "right" },
		}),
		Option("slider", "POTION_GAP", "Отступ от фрейма", { min = 0, max = 20, step = 1 }),
		Option("dropdown", "POTION_FONT", "Шрифт", {
			choices = { "Обычный", "Жирный" },
			choicesValues = { "$(GAMEPAD_MEDIUM_FONT)", "$(GAMEPAD_BOLD_FONT)" },
		}),
		Option("slider", "POTION_FONTSIZE", "Размер шрифта", {
			min = 0, max = 40, step = 1, tooltip = "0 — такой же, как у имён.",
		}),
		Option("colorpicker", "POTION_COLOR_IMMUNE", "Цвет во время CC-иммунитета"),
		Option("colorpicker", "POTION_COLOR_COOLDOWN", "Цвет отката"),
		Option("colorpicker", "POTION_COLOR_READY", "Цвет OK"),

		{
			type = "button", name = "Тестовый запуск",
			tooltip = "Запускает ваш таймер без траты банки. Группе не отправляется. Нужна группа или «Показывать себя без группы».",
			disabled = Disabled,
			func = function()
					Start("player", M.sv.POTION_COOLDOWN, 0)
					local timer = timers[GetUnitDisplayName("player")]
					if timer then timer.test = true end
				end,
		},
	})
end

CALLBACK_MANAGER:RegisterCallback(RaidTools.ALT_GROUP_FRAMES.EVENT.MANAGER_CREATED, function(manager)
	AddSettings(manager)
	SetupBroadcast()
	ApplyEnabled()
	manager:RefreshView(false)

	for _, event in ipairs({ EVENT_PLAYER_ACTIVATED, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_CONNECTED_STATUS }) do
		EVENT_MANAGER:RegisterForEvent(NAME .. "Resend", event, function() lastShare = 0 end)
	end

	-- один раз придвигаем фреймы к левому краю; потом их можно двигать как обычно
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
		if not manager.SAVEVARS.POTION_SNAPPED and M.sv.POTION_ENABLED and M.sv.POTION_SIDE == "left" then
			manager.SAVEVARS.POTION_SNAPPED = true
			manager.SAVEVARS.FRAME_CONTAINER_BASE_OFFSET_X = 0
			manager:RefreshView(true)
		end
	end)
end)
