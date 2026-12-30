-- Addition by @Irnp to the Alternative Group Frames (AGF) module.
-- License: GPL-3.0, see LICENSE.
-- Модуль: вид полосок здоровья союзников.
local M = RaidTools.ALTGF_MODULES
local TEX = "dEboshRaidTools/Modules/AltGroupFrames/textures/"

M.AddDefaults({
	BAR_TEXTURE = "flat",
	BG_COLOR = { 0, 0, 0, 0.8 },
	BORDER_COLOR = { 0, 0, 0, 0 },
	BORDER_SIZE = 2,
	LOWHP_ENABLED = false,
	LOWHP_PERCENT = 35,
	LOWHP_COLOR = { 0.9, 0.15, 0.1, 1 },
	NUMBERS_HIDE_K = false,
	NUMBERS_OFFSET_X = 0,
})

local function IsLow(frame)
	local sv = M.sv
	return sv.LOWHP_ENABLED and not frame.isDead and frame.maxHP > 0
		and frame.curHP / frame.maxHP * 100 <= sv.LOWHP_PERCENT
end

local function PaintLow(frame)
	local r, g, b, a = unpack(M.sv.LOWHP_COLOR)
	frame.healthBarControl:SetGradientColors(r, g, b, a, r, g, b, a)
	frame.isLow = true
end

ZO_PostHook(RaidTools.ALTGF_UnitFrameClass, "RefreshView", function(frame)
	local sv = M.sv
	frame.healthBarControl:SetTexture(TEX .. "bar_" .. sv.BAR_TEXTURE .. ".dds")
	GetControl(frame.control, "Background"):SetColor(unpack(sv.BG_COLOR))
	frame.borderControl:SetEdgeTexture("", 1, 1, sv.BORDER_SIZE)
	frame.borderControl:SetEdgeColor(unpack(sv.BORDER_COLOR))
	if IsLow(frame) then PaintLow(frame) end
	-- сдвигается только сама надпись: имя и уровень, привязанные к ней, остаются на месте
	frame.resourceNumbersControl:SetTransformOffsetX(sv.NUMBERS_OFFSET_X)
	if frame.isOnline and not frame.isDead and frame.curHP then
		frame:UpdateResourceNumbers(frame.curHP, frame.maxHP, frame.curShield, frame.curTrauma)
	end
end)

ZO_PostHook(RaidTools.ALTGF_UnitFrameClass, "OnUpdateHp", function(frame)
	if IsLow(frame) then
		PaintLow(frame)
	elseif frame.isLow then
		frame.isLow = false
		frame:RefreshColor()
	end
end)

-- смена роли/цветов не должна сбивать подсветку низкого HP
ZO_PostHook(RaidTools.ALTGF_UnitFrameClass, "RefreshColor", function(frame)
	if IsLow(frame) then PaintLow(frame) end
end)

CALLBACK_MANAGER:RegisterCallback(RaidTools.ALT_GROUP_FRAMES.EVENT.MANAGER_CREATED, function()
	local function Option(...) return M.Option(M.Refresh, ...) end
	M.AddSection("Полоски здоровья", {
		Option("dropdown", "BAR_TEXTURE", "Текстура", {
			choices = { "Плоская", "Мягкий объём", "Глянец", "Штриховка" },
			choicesValues = { "flat", "soft", "gloss", "stripes" },
		}),
		Option("colorpicker", "BG_COLOR", "Фон"),
		Option("colorpicker", "BORDER_COLOR", "Рамка"),
		Option("slider", "BORDER_SIZE", "Толщина рамки", { min = 1, max = 4, step = 1 }),
		Option("checkbox", "LOWHP_ENABLED", "Перекрашивать при низком HP"),
		Option("slider", "LOWHP_PERCENT", "Порог, %", { min = 5, max = 90, step = 5 }),
		Option("colorpicker", "LOWHP_COLOR", "Цвет низкого HP"),
	})
	M.AddSection("Цифры HP и щита", {
		Option("checkbox", "NUMBERS_HIDE_K", "Скрыть букву K у тысяч"),
		Option("slider", "NUMBERS_OFFSET_X", "Сдвиг по горизонтали", {
			min = -500, max = 500, step = 1,
			tooltip = "Минус — влево, плюс — вправо. 0 — на месте.",
		}),
	})
end)
