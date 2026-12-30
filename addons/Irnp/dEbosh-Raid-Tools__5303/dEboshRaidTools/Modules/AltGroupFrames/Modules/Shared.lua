-- Addition by @Irnp to the Alternative Group Frames (AGF) module.
-- License: GPL-3.0, see LICENSE.
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("AltGroupFrames")
-- Общая часть модулей: настройки, единое меню и помощники для его элементов.
-- Загружается раньше остальных модулей.
RaidTools.ALTGF_MODULES = {
	defaults = {},
	options = {}, -- разделы единого меню в порядке добавления
}
local M = RaidTools.ALTGF_MODULES

function M.AddDefaults(defaults)
	for key, value in pairs(defaults) do
		M.defaults[key] = value
	end
end

function M.Refresh()
	RaidTools.ALT_GROUP_FRAMES:RefreshData()
	RaidTools.ALT_GROUP_FRAMES:RefreshView(true)
end

function M.AddSection(name, controls)
	table.insert(M.options, { type = "submenu", name = name, controls = controls })
end

-- LibAddonMenu ждёт цвет по умолчанию в виде {r=, g=, b=, a=}
function M.RGBA(color)
	return {
		r = color.r or color[1],
		g = color.g or color[2],
		b = color.b or color[3],
		a = color.a or color[4] or 1,
	}
end

-- Элемент меню, привязанный к ключу key.
-- store() возвращает таблицу настроек, defaults — значения по умолчанию.
function M.Bind(store, defaults, onChange, kind, key, name, extra)
	local option = extra or {}
	option.type, option.name = kind, name
	if kind == "colorpicker" then
		option.default = M.RGBA(defaults[key])
		option.getFunc = function() return unpack(store()[key]) end
		option.setFunc = function(r, g, b, a)
			store()[key] = { r, g, b, a or 1 }
			onChange(key)
		end
	else
		option.default = defaults[key]
		option.getFunc = function() return store()[key] end
		option.setFunc = function(value)
			store()[key] = value
			onChange(key)
		end
	end
	return option
end

-- то же для настроек модулей (M.sv)
function M.Option(onChange, kind, key, name, extra)
	return M.Bind(function() return M.sv end, M.defaults, onChange, kind, key, name, extra)
end

CALLBACK_MANAGER:RegisterCallback(RaidTools.ALT_GROUP_FRAMES.EVENT.MANAGER_CREATED, function()
	M.sv = ZO_SavedVars:NewAccountWide("AltGroupFramesSavedVariables", 1, "Modules", M.defaults)

	local LAM = LibAddonMenu2
	LAM:RegisterAddonPanel("ALTGF_Settings", {
		type = "panel",
		name = "Alternative Group Frames",
		displayName = "Alternative Group Frames",
		author = "|c943810BulDeZir|r, Glande-Pas, @Irnp",
		version = string.format("|c00FF00%s|r", RaidTools.ALT_GROUP_FRAMES.VERSION),
		slashCommand = "/altgf",
		registerForRefresh = true,
		registerForDefaults = true,
	})
	-- LibAddonMenu строит меню при первом открытии, поэтому разделы можно добавлять позже
	LAM:RegisterOptionControls("ALTGF_Settings", M.options)
end)
