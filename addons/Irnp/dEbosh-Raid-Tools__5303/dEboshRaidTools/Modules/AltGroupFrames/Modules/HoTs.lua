-- Addition by @Irnp to the Alternative Group Frames (AGF) module.
-- License: GPL-3.0, see LICENSE.
-- Модуль: счётчик HoT на каждом союзнике (цифра на фрейме).
local M = RaidTools.ALTGF_MODULES

M.AddDefaults({
	HOT_POSITION = "right",
	HOT_STYLE = "cell",
	HOT_HIDE_ZERO = true,
	HOT_OFFSET_X = 0,
	HOT_REPLACE_ICON = false,
})

function RaidTools.ALTGF_CountHoTs(unitTag)
	local count, now = 0, GetGameTimeSeconds()
	for i = 1, GetNumBuffs(unitTag) do
		local _, _, timeEnding, _, _, _, _, effectType, abilityType = GetUnitBuffInfo(unitTag, i)
		if effectType == BUFF_EFFECT_TYPE_BUFF and abilityType == ABILITY_TYPE_HEAL and timeEnding > now then
			count = count + 1
		end
	end
	return count
end

local function CellWidth(settings)
	return zo_round(settings.UNIT_FRAME_FONTSIZE * 1.35)
end

local function Texture(parent, name, level)
	local texture = WINDOW_MANAGER:CreateControl(parent:GetName() .. name, parent, CT_TEXTURE)
	texture:SetDrawLayer(DL_CONTROLS) -- над полосками, но под текстом
	texture:SetDrawLevel(level)
	return texture
end

-- ячейка: подложка, цветная черта и цифра; гаснет вместе с остальным фреймом
local function GetCell(frame)
	if frame.hotCell then return frame.hotCell end
	local cell = WINDOW_MANAGER:CreateControl("ALTGF_HoTCell" .. frame.unitTag, frame.control, CT_CONTROL)
	cell.bg = Texture(cell, "Bg", 5)
	cell.bg:SetAnchorFill(cell)
	cell.bg:SetColor(0, 0, 0, 0.45)
	cell.accent = Texture(cell, "Accent", 6)
	cell.accent:SetWidth(2)

	local label = frame.hotControl
	label:SetParent(cell)
	label:ClearAnchors()
	label:SetAnchor(CENTER, cell, CENTER, 0, 0)
	label:SetHidden(false)

	table.insert(frame.fadeComponents, cell)
	frame.hotCell = cell
	return cell
end

local function Update(frame)
	local settings = frame.container.SETTINGS
	local cell, label = GetCell(frame), frame.hotControl
	local count = 0
	local show = settings.SHOW_HOTS and frame.isOnline and not frame.isDead
	if show then
		count = RaidTools.ALTGF_CountHoTs(frame.unitTag)
		show = count > 0 or not (M.sv.HOT_HIDE_ZERO or M.sv.HOT_REPLACE_ICON)
	end
	cell:SetHidden(not show)
	-- цифра вместо значка: пока есть HoT, значок прячется, потом возвращается
	local replace = show and M.sv.HOT_REPLACE_ICON
	if replace then
		frame.iconControl:SetHidden(true)
		frame.iconReplaced = true
	elseif frame.iconReplaced then
		frame.iconControl:SetHidden(frame.iconControl:GetText() == "")
		frame.iconReplaced = false
	end
	if not show then return end

	local key = count == 0 and "HOT_COLOR_ZERO" or count <= 5 and "HOT_COLOR_SAFE"
		or count <= 7 and "HOT_COLOR_WARNING" or "HOT_COLOR_DANGER"
	local r, g, b, a = unpack(settings[key])
	cell.accent:SetColor(r, g, b, a)
	if M.sv.HOT_STYLE == "cell" then
		-- цифра чуть ближе к белому, как остальной текст; чистый цвет несёт черта
		label:SetColor((r + 1) / 2, (g + 1) / 2, (b + 1) / 2, a)
	else
		label:SetColor(r, g, b, a)
	end
	label:SetText(count)
end

-- Место под счётчик зарезервировано всегда, пока он включён:
-- цифры HP и имя не прыгают, когда HoT появляются и пропадают.
local function Layout(frame)
	local settings, sv = frame.container.SETTINGS, M.sv
	local cell, control = GetCell(frame), frame.control
	local width = CellWidth(settings)
	local position = sv.HOT_POSITION
	local single = settings.SINGLE_ROW_FRAME

	frame.hotControl:SetFont("$(GAMEPAD_MEDIUM_FONT)|" .. settings.UNIT_FRAME_FONTSIZE .. "|soft-shadow-thick")
	cell.bg:SetHidden(sv.HOT_STYLE ~= "cell")
	cell.accent:SetHidden(sv.HOT_STYLE ~= "cell")

	-- в однострочном виде у правого края стоит повёрнутый уровень
	local inset = 1
	if position == "right" and single and settings.SHOW_LEVEL then
		inset = zo_round(settings.UNIT_FRAME_FONTSIZE * 1.1)
	end
	local point, x = "", 0
	if position == "right" then
		point, x = "RIGHT", -inset
	elseif position == "left" then
		point, x = "LEFT", inset
	end

	-- сдвиг двигает только ячейку: имя и цифры HP остаются на месте
	local cellX = x + sv.HOT_OFFSET_X
	cell:ClearAnchors()
	cell:SetAnchor(_G["TOP" .. point], control, _G["TOP" .. point], cellX, 1)
	cell:SetAnchor(_G["BOTTOM" .. point], control, _G["BOTTOM" .. point], cellX, -1)
	cell:SetWidth(width)

	-- черта смотрит внутрь фрейма
	local side = position == "left" and "RIGHT" or "LEFT"
	cell.accent:ClearAnchors()
	cell.accent:SetAnchor(_G["TOP" .. side], cell, _G["TOP" .. side], 0, 0)
	cell.accent:SetAnchor(_G["BOTTOM" .. side], cell, _G["BOTTOM" .. side], 0, 0)

	if not settings.SHOW_HOTS then return end

	if sv.HOT_REPLACE_ICON then
		-- цифра стоит по центру между краем фрейма и ником; значок центрируется там же
		local size = settings.UNIT_FRAME_ICONSIZE
		local slot = zo_max(size, width) + 10
		local icon, name = frame.iconControl, frame.nameControl
		cell:ClearAnchors()
		icon:ClearAnchors()
		if single then
			cell:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 1)
			cell:SetAnchor(BOTTOMLEFT, control, BOTTOMLEFT, 0, -1)
			icon:SetAnchor(CENTER, control, LEFT, slot / 2, 0)
			-- ширина под значок постоянная, чтобы цифра и ник не зависели от самого значка
			name:ClearAnchors()
			name:SetAnchor(LEFT, control, LEFT, slot, 0)
			name:SetAnchor(RIGHT, frame.resourceNumbersControl, LEFT, -2, 0)
			cell:SetWidth(slot)
		else
			icon:SetAnchor(BOTTOM, control, BOTTOMLEFT, slot / 2, -2)
			cell:SetAnchor(BOTTOMLEFT, control, BOTTOMLEFT, 0, -2)
			cell:SetDimensions(slot, size)
		end
		cell.accent:ClearAnchors()
		cell.accent:SetAnchor(TOPLEFT, cell, TOPLEFT, 0, 0)
		cell.accent:SetAnchor(BOTTOMLEFT, cell, BOTTOMLEFT, 0, 0)
		return
	end

	local name, numbers, icon = frame.nameControl, frame.resourceNumbersControl, frame.iconControl
	if position == "right" then
		numbers:ClearAnchors()
		if single then
			numbers:SetAnchor(RIGHT, control, RIGHT, -(inset + width + 6), 0)
		else
			numbers:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -zo_max(30, width + 6), 0)
			name:ClearAnchors()
			name:SetAnchor(TOPLEFT, control, TOPLEFT, 4, -1)
			name:SetAnchor(TOPRIGHT, control, TOPRIGHT, -(width + 4), 0)
		end
	elseif position == "left" then
		icon:ClearAnchors()
		if single then
			icon:SetAnchor(LEFT, control, LEFT, width + 6, 0)
		else
			icon:SetAnchor(BOTTOMLEFT, control, BOTTOMLEFT, width + 4, 0)
			name:ClearAnchors()
			name:SetAnchor(TOPLEFT, control, TOPLEFT, width + 4, -1)
			name:SetAnchor(TOPRIGHT, control, TOPRIGHT, -4, 0)
		end
	end
end

ZO_PostHook(RaidTools.ALTGF_UnitFrameClass, "RefreshHoTs", Update)
ZO_PostHook(RaidTools.ALTGF_UnitFrameClass, "RefreshIcon", Update)
ZO_PostHook(RaidTools.ALTGF_UnitFrameClass, "RefreshView", Layout)

CALLBACK_MANAGER:RegisterCallback(RaidTools.ALT_GROUP_FRAMES.EVENT.MANAGER_CREATED, function(manager)
	local Changed = M.Refresh -- пересобирает и расположение, и цифры
	-- SHOW_HOTS и цвета лежат в основных настройках, чтобы не потерять сохранённое
	local function Core(kind, key, name, extra)
		return M.Bind(function() return manager.SAVEVARS end, manager.DEFAULTS, Changed, kind, key, name, extra)
	end
	local function Disabled() return not manager.SAVEVARS.SHOW_HOTS end
	local function Fixed() return Disabled() or M.sv.HOT_REPLACE_ICON end
	local function Color(key, name)
		return Core("colorpicker", key, name, { width = "half", disabled = Disabled })
	end

	M.AddSection("Счётчик HoT", {
		Core("checkbox", "SHOW_HOTS", "Показывать"),
		M.Option(Changed, "checkbox", "HOT_REPLACE_ICON", "Вместо значка слева", {
			disabled = Disabled,
			tooltip = "Пока на игроке есть HoT, на месте значка класса или роли стоит их количество. Нет HoT — значок возвращается.",
		}),
		M.Option(Changed, "dropdown", "HOT_POSITION", "Где", {
			choices = { "Правый край", "Левый край", "По центру" },
			choicesValues = { "right", "left", "center" },
			disabled = Fixed,
		}),
		M.Option(Changed, "slider", "HOT_OFFSET_X", "Сдвиг по горизонтали", {
			min = -500, max = 500, step = 1, disabled = Fixed,
			tooltip = "Относительно выбранного места на полоске HP. Минус — влево, плюс — вправо. 0 — на месте.",
		}),
		M.Option(Changed, "dropdown", "HOT_STYLE", "Вид", {
			choices = { "Ячейка с цветной чертой", "Только цифра" },
			choicesValues = { "cell", "text" },
			disabled = Disabled,
		}),
		M.Option(Changed, "checkbox", "HOT_HIDE_ZERO", "Скрывать ноль", { disabled = Fixed }),
		Color("HOT_COLOR_ZERO", "0 HoT"),
		Color("HOT_COLOR_SAFE", "1–5 HoT"),
		Color("HOT_COLOR_WARNING", "6–7 HoT"),
		Color("HOT_COLOR_DANGER", "8+ HoT"),
	})

	EVENT_MANAGER:RegisterForUpdate("AltGroupFramesHoTs", 250, function()
		if manager.SAVEVARS.SHOW_HOTS then
			for _, frame in pairs(manager.unitFrames) do
				if frame:IsActive() then Update(frame) end
			end
		end
	end)
end)
