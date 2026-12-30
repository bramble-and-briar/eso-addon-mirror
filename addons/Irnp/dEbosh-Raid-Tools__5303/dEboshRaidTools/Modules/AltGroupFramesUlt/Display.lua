local ZO_SavedVars = RaidTools.SavedVars
local EVENT_MANAGER = RaidTools.Events("AltGroupFramesUlt", "AltGroupFramesUlt")
local NAME = "AltGroupFramesUlt"
local DEFAULT_ICON = "EsoUI/Art/Icons/ability_ultimate_001.dds"
local DEFAULTS = {
	share = true, shareBar = "adaptive", rdkBar = "auto",
	textPlace = "right", slotGap = 6, swap = false, border = true, dimCharging = true,
	show = true, showIcon = true, textMode = "percent", showMissing = true,
	iconScale = 100, fontSize = 22, gap = 6,
	readyColor = { 0.4, 1, 0.4, 1 }, chargingColor = { 1, 1, 1, 1 }, missingColor = { 0.55, 0.55, 0.55, 1 },
}
local controls = {}
local sv

local function IconSize(settings)
	return zo_round(settings.UNIT_FRAME_HEIGHT * sv.iconScale / 100)
end

local function Slots()
	return sv.shareBar == "adaptive" and 2 or 1
end

local function TextRight()
	return sv.textMode ~= "none" and sv.textPlace == "right"
end

local probe, widthCache = nil, {}

-- настоящая ширина самой длинной надписи, чтобы между ультами не было пустоты
local function MeasureText()
	local sample = sv.textMode == "points" and "500" or "READY"
	local key = sample .. sv.fontSize
	if widthCache[key] then return widthCache[key] end
	if not probe then
		probe = WINDOW_MANAGER:CreateControl("ALTGF_UltProbe", GuiRoot, CT_LABEL)
		probe:SetHidden(true)
	end
	probe:SetFont("$(GAMEPAD_MEDIUM_FONT)|" .. sv.fontSize .. "|soft-shadow-thick")
	probe:SetText(sample)
	local measured = probe:GetTextWidth()
	if type(measured) ~= "number" or measured <= 0 then
		return zo_round(sv.fontSize * 2.6)
	end
	widthCache[key] = math.ceil(measured) + 1
	return widthCache[key]
end

-- ширина одной ячейки: иконка + текст справа; без иконки остаётся только текст
local function SlotWidth(settings)
	local icon = sv.showIcon and IconSize(settings) or 0
	local text = 0
	if TextRight() or (not sv.showIcon and sv.textMode ~= "none") then
		text = MeasureText()
	end
	return icon + text + ((icon > 0 and text > 0) and 4 or 0)
end

-- место под вторую ячейку резервируется всегда, чтобы колонки у всех стояли ровно
local function Width(settings)
	if not sv.show then return 0 end
	return sv.gap + Slots() * SlotWidth(settings) + (Slots() - 1) * sv.slotGap
end

local function CreateSlot(root, name)
	local wm = WINDOW_MANAGER
	local box = wm:CreateControl(name, root, CT_CONTROL)
	local frame = wm:CreateControl(name .. "Frame", box, CT_BACKDROP)
	frame:SetCenterColor(0, 0, 0, 0.8)
	frame:SetEdgeTexture("", 1, 1, 2)
	local icon = wm:CreateControl(name .. "Icon", box, CT_TEXTURE)
	icon:SetDrawLevel(2)
	local text = wm:CreateControl(name .. "Text", box, CT_LABEL)
	text:SetDrawLevel(3)
	text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	return { box = box, frame = frame, icon = icon, text = text }
end

local function Create(frame)
	local tag = frame:GetUnitTag()
	local root = WINDOW_MANAGER:CreateControl("ALTGF_Ult" .. tag, frame:GetControl(), CT_CONTROL)
	controls[frame] = { root = root, CreateSlot(root, "ALTGF_UltA" .. tag), CreateSlot(root, "ALTGF_UltB" .. tag) }
	return controls[frame]
end

local function UpdateSlot(slot, data, size, width)
	local ready = data and data.percent >= 100
	local value, color = "", sv.chargingColor
	if not data then
		value, color = sv.showMissing and "X" or "", sv.missingColor
	else
		if ready then color = sv.readyColor end
		if sv.textMode == "percent" then
			if sv.textPlace == "right" then
				value = ready and "READY" or (data.percent .. "%")
			else
				value = zo_min(data.percent, 100)
			end
		elseif sv.textMode == "points" then
			-- RdK отдаёт только проценты
			value = data.points or (data.percent .. "%")
		end
	end

	local iconShown = sv.showIcon and data ~= nil
	slot.icon:SetHidden(not iconShown)
	slot.frame:SetHidden(not (iconShown and sv.border))
	if iconShown then
		local inset = sv.border and 2 or 0
		slot.frame:ClearAnchors()
		slot.frame:SetAnchor(LEFT, slot.box, LEFT, 0, 0)
		slot.frame:SetDimensions(size, size)
		if ready then
			slot.frame:SetEdgeColor(unpack(sv.readyColor))
		else
			slot.frame:SetEdgeColor(0, 0, 0, 1)
		end
		slot.icon:ClearAnchors()
		slot.icon:SetAnchor(LEFT, slot.box, LEFT, inset, 0)
		slot.icon:SetDimensions(size - 2 * inset, size - 2 * inset)
		slot.icon:SetTexture(data.icon or DEFAULT_ICON)
		local shade = (sv.dimCharging and not ready) and 0.45 or 1
		slot.icon:SetColor(shade, shade, shade, 1)
	end

	local onIcon = iconShown and sv.textPlace == "icon"
	slot.text:ClearAnchors()
	if onIcon then
		slot.text:SetAnchor(CENTER, slot.icon, CENTER, 0, 0)
		slot.text:SetDimensions(size, size)
		slot.text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	else
		local left = iconShown and size + 4 or 0
		slot.text:SetAnchor(LEFT, slot.box, LEFT, left, 0)
		slot.text:SetDimensions(zo_max(width - left, 0), size)
		slot.text:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
	end
	slot.text:SetFont("$(GAMEPAD_MEDIUM_FONT)|" .. sv.fontSize .. "|soft-shadow-thick")
	slot.text:SetColor(unpack(color))
	slot.text:SetText(value)
end

local function UpdateFrame(manager, frame)
	local c = controls[frame]
	if not sv.show or not frame:IsActive() or frame:IsCompanion() then
		if c then c.root:SetHidden(true) end
		return
	end
	c = c or Create(frame)
	local settings = manager.SETTINGS
	local list = RaidTools.ALTGF_ULT.Get(frame:GetUnitTag())
	local size, width = IconSize(settings), SlotWidth(settings)

	c.root:ClearAnchors()
	c.root:SetAnchor(LEFT, frame:GetControl(), RIGHT, RaidTools.ALTGF_UltOffset(settings) + sv.gap, 0)
	c.root:SetDimensions(Width(settings), size)
	c.root:SetHidden(false)

	-- перестановка только когда есть обе ульты
	if sv.swap and Slots() == 2 and list and list[2] then
		list = { list[2], list[1] }
	end

	for i = 1, 2 do
		local slot = c[i]
		local data = list and list[i]
		-- первая ячейка показывает и крестик, вторая только настоящую ульту
		local visible = i == 1 or (Slots() == 2 and data ~= nil)
		slot.box:SetHidden(not visible)
		if visible then
			slot.box:ClearAnchors()
			slot.box:SetAnchor(LEFT, c.root, LEFT, (i - 1) * (width + sv.slotGap), 0)
			slot.box:SetDimensions(width, size)
			UpdateSlot(slot, data, size, width)
		end
	end
end

local function Settings(manager)
	local M = RaidTools.ALTGF_MODULES
	local options = {}
	local function Refresh() manager:RefreshView(true) end
	local function Option(kind, key, name, extra)
		table.insert(options, M.Bind(function() return sv end, DEFAULTS, Refresh, kind, key, name, extra))
	end
	local function Color(key, name) Option("colorpicker", key, name) end
	table.insert(options, { type = "header", name = "Шаринг" })
	Option("checkbox", "share", "Делиться своей ультой", { disabled = function() return not LibGroupBroadcast end })
	Option("dropdown", "shareBar", "Режим панели", {
		choices = { "Адаптивный (обе)", "Активная", "Основная", "Запасная" },
		choicesValues = { "adaptive", "active", "front", "back" },
	})
	Option("dropdown", "rdkBar", "Ульта для RdK: с какой панели", {
		choices = { "Авто", "Основная", "Запасная", "Активная" },
		choicesValues = { "auto", "front", "back", "active" },
		tooltip = "Работает, только если установлен RdK Group Tool. Авто: остаётся выбор из самого RdK.",
		disabled = function() return not (LibGroupBroadcast and RdKGTool) end,
	})
	table.insert(options, { type = "header", name = "Отображение" })
	Option("checkbox", "show", "Показывать ульты")
	Option("checkbox", "showIcon", "Иконка")
	Option("dropdown", "textMode", "Текст", {
		choices = { "Проценты", "Очки", "Без текста" }, choicesValues = { "percent", "points", "none" },
	})
	Option("dropdown", "textPlace", "Место текста", {
		choices = { "Справа от иконки", "На иконке" }, choicesValues = { "right", "icon" },
	})
	Option("checkbox", "swap", "Поменять ульты местами", {
		disabled = function() return sv.shareBar ~= "adaptive" end,
	})
	Option("slider", "slotGap", "Отступ между ультами", { min = 0, max = 24, step = 1 })
	Option("checkbox", "border", "Рамка вокруг иконки")
	Option("checkbox", "dimCharging", "Затемнять неготовую")
	Option("checkbox", "showMissing", "Крестик, если нет данных")
	Option("slider", "iconScale", "Размер иконки, %", { min = 50, max = 150, step = 5 })
	Option("slider", "fontSize", "Размер текста", { min = 10, max = 32, step = 1 })
	Option("slider", "gap", "Отступ от фрейма", { min = 0, max = 30, step = 1 })
	Color("readyColor", "Ульта готова")
	Color("chargingColor", "Копится")
	Color("missingColor", "Крестик")


	M.AddSection("Ульты", options)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
	if addonName ~= NAME then return end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	local manager = RaidTools.ALT_GROUP_FRAMES
	sv = ZO_SavedVars:NewAccountWide("AltGroupFramesUltSavedVariables", 1, nil, DEFAULTS)
	if sv.rdkBar == "off" then sv.rdkBar = "auto" end -- значение из версии 1.1, такого выбора больше нет
	RaidTools.ALTGF_ULT.sv = sv
	RaidTools.ALTGF_ULT.SetupShare()
	RaidTools.ALTGF_UltWidthProvider = Width
	Settings(manager)
	manager:RefreshView(true)
	EVENT_MANAGER:RegisterForUpdate(NAME, 250, function()
		for _, frame in pairs(manager.unitFrames) do
			UpdateFrame(manager, frame)
		end
	end)
end)
