-- Addition by @Irnp to the Alternative Group Frames (AGF) module.
-- License: GPL-3.0, see LICENSE.
-- Модуль: значок лидера.
local M = RaidTools.ALTGF_MODULES
local TEX = "dEboshRaidTools/Modules/AltGroupFrames/textures/"
local STYLES = {
	[0] = { "Нет" }, -- без пути к текстуре значок не рисуется
	{ "Плоская", TEX .. "crown_flat.dds" },
	{ "Контурная", TEX .. "crown_line.dds" },
	{ "Три пика", TEX .. "crown_peaks.dds" },
	{ "Шеврон", TEX .. "chevron.dds" },
	{ "Ромб", TEX .. "diamond.dds" },
	{ "Стандартная ESO", "EsoUI/Art/UnitFrames/groupIcon_leader.dds" },
}

M.AddDefaults({
	CROWN_STYLE = 1,
	CROWN_COLOR = { 0.93, 0.89, 0.78, 1 },
})

local function ApplyCrown()
	RaidTools.ALTGF_LEADER_ICON = STYLES[M.sv.CROWN_STYLE][2]
end

function RaidTools.ALTGF_FormatIcon(path, size)
	-- красим только свои значки; маркеры цели и значки других аддонов остаются как есть
	if path == RaidTools.ALTGF_LEADER_ICON and path:find(TEX, 1, true) then
		local color = ZO_ColorDef:New(unpack(M.sv.CROWN_COLOR))
		return color:Colorize(zo_iconFormatInheritColor(path, size, size))
	end
	return zo_iconFormat(path, size, size)
end

CALLBACK_MANAGER:RegisterCallback(RaidTools.ALT_GROUP_FRAMES.EVENT.MANAGER_CREATED, function()
	ApplyCrown()

	local choices, values = {}, {}
	for i = 0, #STYLES do
		choices[i + 1], values[i + 1] = STYLES[i][1], i
	end
	local function Changed()
		ApplyCrown()
		M.Refresh()
	end
	M.AddSection("Значок лидера", {
		M.Option(Changed, "dropdown", "CROWN_STYLE", "Вариант", { choices = choices, choicesValues = values }),
		M.Option(Changed, "colorpicker", "CROWN_COLOR", "Цвет (кроме стандартной)", {
			disabled = function() return M.sv.CROWN_STYLE == 0 end,
		}),
	})
end)
