local L = RaidTools.L
-- Addition by @Irnp to the Alternative Group Frames (AGF) module.
-- License: GPL-3.0, see LICENSE.
-- Разделы меню для самих фреймов. Разделы модулей описаны в их файлах.
local M = RaidTools.ALTGF_MODULES

CALLBACK_MANAGER:RegisterCallback(RaidTools.ALT_GROUP_FRAMES.EVENT.MANAGER_CREATED, function(manager)
	local DEFAULTS = manager.DEFAULTS
	local movable = false

	local function SV() return manager.SAVEVARS end
	local function Refresh()
		manager:RefreshData()
		manager:RefreshView(true)
	end
	local function SetMovable(value)
		movable = value
		manager:UnlockUI(value)
		Refresh()
	end
	RaidTools.AddMover(function(value)
		SetMovable(value)
		RaidTools.ALTGF_Detach(value)
	end)
	local function Option(kind, key, name, extra)
		return M.Bind(SV, DEFAULTS, Refresh, kind, key, name, extra)
	end

	-- цвета ядра хранятся как ZO_ColorDef, поодиночке или парой для градиента
	local function ColorDefOption(name, get, default, set, width)
		return {
			type = "colorpicker", name = name, width = width,
			default = M.RGBA(default),
			getFunc = function() return get():UnpackRGBA() end,
			setFunc = function(...)
				set(ZO_ColorDef:New(...))
				Refresh()
			end,
		}
	end
	local function Gradient(controls, name, get, default)
		for i, suffix in ipairs({ "начало", "конец" }) do
			table.insert(controls, ColorDefOption(name .. ": " .. suffix,
				function() return get()[i] end, default[i],
				function(color) get()[i] = color end, "half"))
		end
	end

	-- ── Что показывать ──────────────────────────────────────────────────────
	local choices = { choices = { "Ничего", "Роли", "Классы" }, choicesValues = { 0, 1, 2 } }
	M.AddSection("Что показывать на фрейме", {
		Option("dropdown", "COLORS_SHOW", "Цвет полоски по", ZO_ShallowTableCopy(choices)),
		Option("dropdown", "ICONS_SHOW", "Значок слева", ZO_ShallowTableCopy(choices)),
		Option("checkbox", "SHOW_DPS_ICON", "Значок роли у DPS"),
		Option("checkbox", "HIDE_ICON_MARKER", "Убирать значок, если стоит метка цели"),
		Option("checkbox", "USE_CHARACTER_NAMES", "Имена персонажей вместо @аккаунта"),
		Option("checkbox", "SHOW_LEVEL", "Уровень / очки чемпиона"),
		Option("checkbox", "SHOW_NOGROUP", "Показывать себя без группы", {
			tooltip = "Удобно для настройки внешнего вида в одиночку.",
		}),
	})

	-- ── Расположение и размеры ──────────────────────────────────────────────
	local ALT_KEYS = {
		"FRAMES_PER_COLUMN", "FRAME_CONTAINER_BASE_OFFSET_X", "FRAME_CONTAINER_BASE_OFFSET_Y",
		"UNIT_FRAME_WIDTH", "UNIT_FRAME_HEIGHT", "UNIT_FRAME_PAD_X", "UNIT_FRAME_PAD_Y",
	}
	local function Slider(key, name, min, max)
		return Option("slider", key, name, { min = min, max = max, step = 1 })
	end
	M.AddSection("Расположение и размеры", {
		{
			type = "checkbox", name = "Разблокировать (перетаскивание и размер)",
			default = false,
			getFunc = function() return movable end,
			setFunc = SetMovable,
		},
		{
			type = "button", name = "Сбросить позицию",
			func = function()
				SV().FRAME_CONTAINER_BASE_OFFSET_X = DEFAULTS.FRAME_CONTAINER_BASE_OFFSET_X
				SV().FRAME_CONTAINER_BASE_OFFSET_Y = DEFAULTS.FRAME_CONTAINER_BASE_OFFSET_Y
				Refresh()
			end,
		},
		{
			type = "checkbox", name = "Всё в одну строку",
			tooltip = "У однострочного и двухстрочного вида свои размеры и позиция.",
			default = DEFAULTS.SINGLE_ROW_FRAME,
			getFunc = function() return SV().SINGLE_ROW_FRAME end,
			setFunc = function(value)
				if value == SV().SINGLE_ROW_FRAME then return end
				SV().SINGLE_ROW_FRAME = value
				local saved, current = SV().UNIT_FRAME_ALT_SIZE, {}
				for i, key in ipairs(ALT_KEYS) do
					current[i] = SV()[key]
					SV()[key] = saved[i]
				end
				SV().UNIT_FRAME_ALT_SIZE = current
				Refresh()
			end,
		},
		Slider("FRAMES_PER_COLUMN", "Фреймов в колонке", 2, 12),
		Slider("UNIT_FRAME_WIDTH", "Ширина фрейма", 80, 500),
		Slider("UNIT_FRAME_HEIGHT", "Высота фрейма", 16, 90),
		Slider("UNIT_FRAME_PAD_X", "Отступ по горизонтали", 1, 60),
		Slider("UNIT_FRAME_PAD_Y", "Отступ по вертикали", 0, 8),
		Slider("UNIT_FRAME_FONTSIZE", "Размер шрифта", 4, 36),
		Slider("UNIT_FRAME_ICONSIZE", "Размер значков", 5, 40),
		Option("slider", "FADED_ALPHA_VALUE", "Прозрачность тех, кто далеко", { min = 0.1, max = 1, step = 0.05, decimals = 2 }),
	})

	-- ── Порядок ─────────────────────────────────────────────────────────────
	M.AddSection("Порядок фреймов", {
		Option("checkbox", "USE_CUSTOM_ORDER", "Свой порядок (перетаскивание мышью)", {
			tooltip = "Если выключено, порядок по ролям: танк, хил, DPS.",
		}),
		Slider("CUSTOM_ORDER_MAX_SIZE", "Сколько игроков помнить", 12, 100),
		Option("dropdown", "CUSTOM_ORDER_TTL", "Забывать игрока через", {
			choices = { "1 час", "1 день", "10 дней", "1 месяц", "Никогда" },
			choicesValues = { 3600, 86400, 864000, 2592000, 0 },
		}),
		{
			type = "description",
			text = function() return L("Сохранено игроков: |cFFFFFF") .. #SV().CUSTOM_ORDER .. "|r" end,
		},
		{
			type = "button", name = "Очистить список",
			func = function()
				SV().CUSTOM_ORDER = {}
				Refresh()
			end,
		},
	})

	-- ── Цвета ───────────────────────────────────────────────────────────────
	local colors = {}
	for _, key in ipairs({ "SHIELD_COLOR", "TRAUMA_COLOR" }) do
		table.insert(colors, ColorDefOption(key == "SHIELD_COLOR" and "Щит" or "Травма",
			function() return SV()[key] end, DEFAULTS[key],
			function(color) SV()[key] = color end))
	end
	table.insert(colors, { type = "header", name = "Роли" })
	for _, role in ipairs({ { LFG_ROLE_TANK, "Танк" }, { LFG_ROLE_HEAL, "Хил" }, { LFG_ROLE_DPS, "DPS" } }) do
		Gradient(colors, role[2], function() return SV().LFG_COLORS[role[1]] end, DEFAULTS.LFG_COLORS[role[1]])
	end
	table.insert(colors, { type = "header", name = "Классы" })
	for index = 1, #DEFAULTS.CLASS_COLORS do
		local classId = GetClassInfo(index)
		Gradient(colors, zo_strformat("<<1>>", GetClassName(GENDER_MALE, classId)),
			function() return SV().CLASS_COLORS[index] end, DEFAULTS.CLASS_COLORS[index])
	end
	table.insert(colors, { type = "header", name = "Спутники" })
	Gradient(colors, "Спутник", function() return SV().COMPANION_COLORS end, DEFAULTS.COMPANION_COLORS)
	M.AddSection("Цвета", colors)

	-- ── Другие аддоны ───────────────────────────────────────────────────────
	M.AddSection("Другие аддоны", {
		Option("checkbox", "SHOW_CUSTOM_ROLE_ICONS", "Значки Player Role Indicator"),
		Option("checkbox", "SHOW_CUSTOM_ROLE_MENU", "Роли PRI в меню фрейма", {
			disabled = function() return not SV().SHOW_CUSTOM_ROLE_ICONS end,
		}),
		Option("checkbox", "SHOW_CUSTOM_ODY_ICONS", "Значки OdySupportIcons", {
			disabled = function() return OSI == nil end,
		}),
	})
end)
