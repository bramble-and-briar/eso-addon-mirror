-- LibSearch_UI.lua
-- The window: saved variable names on the left, results or contents on the right.
-- Built in Lua with explicit font strings and plain textures. The game's keyboard
-- fonts, backdrops and tooltips are tiny or missing in some UI modes.
-- Text size: the A- / A+ buttons or /svsize <0.6-2.5>.

local L = LibSearch
local UI = { mode = "all" }
L.UI = UI

local floor, max, min = math.floor, math.max, math.min

local MAX_BROWSE_ROWS = 5000
local HELP = "Click a name to look inside it, or type words and press Enter. Use \"quotes\" for an exact phrase."
local DETAIL_HELP = "Click a value above to show it here in full. Click this box to select the text, then press Ctrl+C. "
	.. "It is a copy: nothing here changes saved data."

local MODES = {
	{ key = "all", name = "Keys and values" },
	{ key = "keys", name = "Keys" },
	{ key = "values", name = "Values" },
	{ key = "names", name = "Names" },
}

---------------------------------------------------------------------------
-- Display text
---------------------------------------------------------------------------
-- Cuts long text without splitting a UTF-8 character
local function Shorten(text, limit)
	if #text <= limit then return text end
	local cut = limit
	while cut > 0 do
		local byte = text:byte(cut + 1)
		if byte < 128 or byte >= 192 then break end
		cut = cut - 1
	end
	return text:sub(1, cut) .. "..."
end

-- One line, with markup such as |cFF0000 and |H links shown as plain text
local function Plain(text, limit)
	text = Shorten(text, limit or 200):gsub("[\r\n\t]+", " "):gsub("|", "||")
	return text
end

local function ValueText(value)
	local text = Plain(L.ValueToString(value))
	local kind = type(value)
	if kind == "string" then return "|c9CDC8C\"" .. text .. "\"|r" end
	if kind == "number" then return "|cF2C14E" .. text .. "|r" end
	return "|cE08CD8" .. text .. "|r"
end

local function Entries(count)
	return count == 1 and "1 entry" or (count .. " entries")
end

local function EntryLine(keyText, isTable, value)
	if isTable then
		return "|c4FC3F7" .. keyText .. "|r  |c999999{ " .. Entries(value) .. " }|r"
	end
	return keyText .. " = " .. ValueText(value)
end

---------------------------------------------------------------------------
-- Control helpers
-- Controls are made once without a size. UI.Layout places them and sets
-- every font, so a new text size or window size only needs another layout.
---------------------------------------------------------------------------
local WM
local S = {}     -- current sizes
local texts = {} -- { control, base size, bold }

-- Smallest window that holds everything at text size 1
local MIN_W, MIN_H = 760, 460

local function ComputeSizes()
	-- never larger than the screen can hold
	local k = min(L.sv.uiScale or 1, GuiRoot:GetWidth() / MIN_W, GuiRoot:GetHeight() / MIN_H)
	local function px(n) return floor(n * k + 0.5) end
	S.k = k
	S.pad = px(12)
	S.gap = px(6)
	S.rowH = px(28)
	S.buttonH = px(34)
	S.editH = px(38)
	S.lineH = px(26)
	S.detailH = px(110)
	S.barW = px(14)
end

local function ApplyFont(entry)
	entry[1]:SetFont(string.format("%s|%d|soft-shadow-thin",
		entry[3] and "$(BOLD_FONT)" or "$(MEDIUM_FONT)", floor(entry[2] * S.k + 0.5)))
end

local function AddFont(control, size, bold)
	local entry = { control, size, bold }
	texts[#texts + 1] = entry
	ApplyFont(entry)
end

local function Place(control, parent, x, y, w, h)
	control:ClearAnchors()
	control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
	control:SetDimensions(w, h)
end

local function Solid(parent, name, r, g, b, a)
	local texture = WM:CreateControl("LibSearch_" .. name, parent, CT_TEXTURE)
	texture:SetColor(r, g, b, a)
	return texture
end

local function Label(parent, name, size, bold)
	local label = WM:CreateControl("LibSearch_" .. name, parent, CT_LABEL)
	AddFont(label, size, bold)
	label:SetColor(0.94, 0.94, 0.94, 1)
	label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
	label:SetMaxLineCount(1)
	return label
end

local function Button(parent, name, text, onClick)
	local button = WM:CreateControl("LibSearch_" .. name, parent, CT_CONTROL)
	button:SetMouseEnabled(true)
	button.enabled = true
	local bg = Solid(button, name .. "BG", 0.16, 0.3, 0.4, 0.95)
	bg:SetAnchorFill(button)
	local label = Label(button, name .. "Text", 18, true)
	label:SetAnchorFill(button)
	label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	label:SetText(text)
	label:SetMouseEnabled(false)

	local function Paint(hover)
		if not button.enabled then
			bg:SetColor(0.12, 0.14, 0.17, 0.95)
			label:SetColor(0.45, 0.45, 0.45, 1)
			return
		end
		label:SetColor(0.95, 0.95, 0.95, 1)
		if button.selected then
			bg:SetColor(0.12, 0.55, 0.75, 1)
		elseif hover then
			bg:SetColor(0.25, 0.48, 0.62, 1)
		else
			bg:SetColor(0.16, 0.3, 0.4, 0.95)
		end
	end
	function button.SetState(enabled, selected)
		button.enabled, button.selected = enabled, selected
		Paint(false)
	end
	button:SetHandler("OnMouseEnter", function() Paint(true) end)
	button:SetHandler("OnMouseExit", function() Paint(false) end)
	button:SetHandler("OnMouseUp", function(_, _, upInside)
		if upInside and button.enabled then onClick() end
	end)
	-- rough text width, so buttons grow with the text size
	button.units = #text * 10.5 + 26
	return button
end

local function ButtonWidth(button)
	return floor(button.units * S.k)
end

-- Edit box on a dark background. The game's own click-to-focus does not fire
-- for edit boxes made in Lua in every UI mode, so an invisible control on top
-- takes the click and steps aside while the box has focus.
local function EditBox(parent, name, size, onFocusClick)
	local bg = Solid(parent, name .. "BG", 0, 0, 0, 0.85)
	local edit = WM:CreateControl("LibSearch_" .. name, parent, CT_EDITBOX)
	edit:SetAnchor(TOPLEFT, bg, TOPLEFT, 8, 4)
	edit:SetAnchor(BOTTOMRIGHT, bg, BOTTOMRIGHT, -8, -4)
	AddFont(edit, size, false)
	edit:SetColor(1, 1, 1, 1)
	edit:SetMouseEnabled(true)
	edit:SetDrawLevel(3)
	local catcher = WM:CreateControl("LibSearch_" .. name .. "Click", parent, CT_CONTROL)
	catcher:SetAnchorFill(bg)
	catcher:SetMouseEnabled(true)
	catcher:SetDrawLevel(4)
	catcher:SetHandler("OnMouseDown", function()
		catcher:SetHidden(true)
		edit:TakeFocus()
		if onFocusClick then onFocusClick(edit) end
	end)
	edit:SetHandler("OnFocusGained", function()
		catcher:SetHidden(true)
		bg:SetColor(0.05, 0.12, 0.18, 0.95)
	end)
	edit:SetHandler("OnFocusLost", function()
		catcher:SetHidden(false)
		bg:SetColor(0, 0, 0, 0.85)
	end)
	edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
	return edit, bg
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function ShowTip(anchorTo, text)
	local tip = UI.tip
	local label = tip.label
	local maxW = floor(min(GuiRoot:GetWidth() * 0.45, 760 * S.k))
	label:SetDimensions(0, 0)
	label:SetDimensionConstraints(0, 0, maxW, 0)
	label:SetText(text)
	local w = min(maxW, label:GetTextWidth() + 2)
	label:SetWidth(w)
	tip:SetDimensions(w + 2 * S.pad, label:GetTextHeight() + 2 * S.pad)
	label:ClearAnchors()
	label:SetAnchor(TOPLEFT, tip, TOPLEFT, S.pad, S.pad)
	tip:ClearAnchors()
	tip:SetAnchor(BOTTOMLEFT, anchorTo, TOPLEFT, 0, -6)
	tip:SetHidden(false)
end

local function HideTip()
	if UI.tip then UI.tip:SetHidden(true) end
end

local function CreateTip()
	local tip = WM:CreateTopLevelWindow("LibSearch_Tip")
	tip:SetDrawTier(DT_HIGH)
	tip:SetDrawLayer(DL_OVERLAY)
	tip:SetDrawLevel(60)
	tip:SetClampedToScreen(true)
	tip:SetMouseEnabled(false)
	tip:SetHidden(true)
	Solid(tip, "TipBG", 0.02, 0.03, 0.05, 0.97):SetAnchorFill(tip)
	local label = WM:CreateControl("LibSearch_TipText", tip, CT_LABEL)
	AddFont(label, 19, false)
	label:SetColor(0.94, 0.94, 0.94, 1)
	tip.label = label
	UI.tip = tip
end

local function RowTip(data)
	local tip = data.tip
	if not tip then
		tip = L.PathToString(data.name, data.path)
		if not data.isTable then
			tip = tip .. "\n(" .. type(data.value) .. ") " .. Shorten(L.ValueToString(data.value), 600)
		end
		tip = tip .. (data.isTable and "\nClick to look inside." or "\nClick to show in full.")
		if not UI.browse then tip = tip .. " Right-click to open the table around it." end
	end
	return (tip:gsub("|", "||"))
end

---------------------------------------------------------------------------
-- Scrolling list: only as many row controls as fit, refilled on scroll
---------------------------------------------------------------------------
local function CreateList(parent, name, onClick)
	local list = { rows = {}, controls = {}, offset = 0, visible = 1 }
	local area = WM:CreateControl("LibSearch_" .. name, parent, CT_CONTROL)
	area:SetMouseEnabled(true)
	Solid(area, name .. "BG", 0.1, 0.11, 0.14, 0.9):SetAnchorFill(area)
	list.area = area

	local bar = WM:CreateControl("LibSearch_" .. name .. "Bar", area, CT_CONTROL)
	bar:SetMouseEnabled(true)
	Solid(bar, name .. "Track", 1, 1, 1, 0.07):SetAnchorFill(bar)
	local thumb = WM:CreateControl("LibSearch_" .. name .. "Thumb", bar, CT_CONTROL)
	thumb:SetMouseEnabled(true)
	thumb:SetDrawLevel(7)
	Solid(thumb, name .. "ThumbTexture", 0.31, 0.76, 0.97, 0.7):SetAnchorFill(thumb)

	local function MaxOffset() return max(0, #list.rows - list.visible) end

	function list.Render()
		list.offset = max(0, min(MaxOffset(), floor(list.offset + 0.5)))
		for i, control in ipairs(list.controls) do
			local data = i <= list.visible and list.rows[list.offset + i] or nil
			control.data = data
			control:SetHidden(data == nil)
			if data then control.label:SetText(data.text) end
		end
		local maxOffset = MaxOffset()
		thumb:SetHidden(maxOffset == 0)
		if maxOffset > 0 then
			local size = max(S.barW * 2, floor(list.height * list.visible / #list.rows))
			list.room = max(1, list.height - size)
			Place(thumb, bar, 0, floor(list.room * list.offset / maxOffset), S.barW, size)
		end
	end

	function list.ScrollTo(offset)
		HideTip()
		list.offset = offset
		list.Render()
	end

	function list.SetRows(rows)
		list.rows = rows
		list.ScrollTo(0)
	end

	local function OnWheel(_, delta)
		list.ScrollTo(list.offset + (delta > 0 and -3 or 3))
	end
	area:SetHandler("OnMouseWheel", OnWheel)
	bar:SetHandler("OnMouseWheel", OnWheel)
	thumb:SetHandler("OnMouseWheel", OnWheel)

	thumb:SetHandler("OnMouseDown", function()
		local _, startY = GetUIMousePosition()
		local startOffset = list.offset
		thumb:SetHandler("OnUpdate", function()
			local _, y = GetUIMousePosition()
			local offset = startOffset + (y - startY) * MaxOffset() / (list.room or 1)
			if floor(offset + 0.5) ~= list.offset then list.ScrollTo(offset) end
		end)
	end)
	function list.StopDrag() thumb:SetHandler("OnUpdate", nil) end
	thumb:SetHandler("OnMouseUp", list.StopDrag)
	bar:SetHandler("OnMouseUp", function(_, _, upInside)
		if not upInside or thumb:IsHidden() then return end
		local _, y = GetUIMousePosition()
		local page = max(1, list.visible - 1)
		list.ScrollTo(list.offset + (y < thumb:GetTop() and -page or page))
	end)

	local function CreateRow(i)
		local id = name .. "Row" .. i
		local row = WM:CreateControl("LibSearch_" .. id, area, CT_CONTROL)
		row:SetMouseEnabled(true)
		local idle = i % 2 == 0 and 0.05 or 0
		local stripe = Solid(row, id .. "BG", 1, 1, 1, idle)
		stripe:SetAnchorFill(row)
		row.label = Label(row, id .. "Text", 18, false)
		row.label:SetAnchor(TOPLEFT, row, TOPLEFT, 8, 0)
		row.label:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -4, 0)
		row.label:SetMouseEnabled(false)
		row:SetHandler("OnMouseEnter", function()
			stripe:SetColor(0.31, 0.76, 0.97, 0.2)
			if row.data then ShowTip(row, RowTip(row.data)) end
		end)
		row:SetHandler("OnMouseExit", function()
			stripe:SetColor(1, 1, 1, idle)
			HideTip()
		end)
		row:SetHandler("OnMouseUp", function(_, button, upInside)
			if upInside and row.data then
				HideTip()
				onClick(row.data, button)
			end
		end)
		row:SetHandler("OnMouseWheel", OnWheel)
		return row
	end

	function list.Layout(x, y, w, h)
		Place(area, parent, x, y, w, h)
		Place(bar, area, w - S.barW, 0, S.barW, h)
		list.height = h
		list.visible = max(1, floor(h / S.rowH))
		for i = 1, list.visible do
			if not list.controls[i] then list.controls[i] = CreateRow(i) end
			Place(list.controls[i], area, 0, (i - 1) * S.rowH, w - S.barW, S.rowH)
		end
		list.Render()
	end
	return list
end

---------------------------------------------------------------------------
-- Status, detail box, lists
---------------------------------------------------------------------------
local function SetStatus(text)
	UI.status:SetText(text)
end

local function SetDetail(text)
	UI.settingDetail = true
	UI.detail:SetText(text)
	UI.detailText = UI.detail:GetText()
	UI.settingDetail = false
end

-- Typing in the detail box is undone, so it only serves for selecting and copying
function UI.OnDetailChanged(edit)
	if UI.settingDetail or not UI.detailText then return end
	if edit:GetText() ~= UI.detailText then SetDetail(UI.detailText) end
end

-- Left side: everything, or only the saved variables that contain a match
function UI.RefreshNames()
	local rows = {}
	if UI.result then
		for _, group in ipairs(UI.result.groups) do
			rows[#rows + 1] = {
				name = group.name,
				text = string.format("|cF2C14E%d|r  %s", group.count, group.name),
				tip = group.name .. "\nClick to look inside.",
			}
		end
		UI.namesTitle:SetText(string.format("Containing a match (%d)", #rows))
	else
		for _, name in ipairs(L.GetSavedVariables()) do
			rows[#rows + 1] = { name = name, text = name, tip = name .. "\nClick to look inside." }
		end
		UI.namesTitle:SetText(string.format("Saved variables (%d)", #rows))
	end
	UI.names.SetRows(rows)
end

local function UpdateButtons()
	UI.back.SetState(UI.result ~= nil and UI.browse ~= nil)
	UI.up.SetState(UI.browse ~= nil and #UI.browse.path > 0)
end

function UI.ShowResults()
	UI.browse = nil
	local rows = {}
	if UI.result then
		for _, group in ipairs(UI.result.groups) do
			rows[#rows + 1] = {
				name = group.name,
				path = {},
				isTable = true,
				text = string.format("|cE8D58A%s|r  |c999999%d %s|r", group.name, group.count,
					group.count == 1 and "match" or "matches"),
				tip = group.name .. "\nClick to look inside.",
			}
			for _, match in ipairs(group.rows) do
				local parts = {}
				for i = 1, #match.path do parts[i] = Plain(L.ValueToString(match.path[i]), 60) end
				local last = table.remove(parts)
				local prefix = #parts > 0 and ("|c999999" .. table.concat(parts, " > ") .. " >|r ") or ""
				rows[#rows + 1] = {
					name = group.name,
					path = match.path,
					isTable = match.isTable,
					value = match.value,
					text = "    " .. prefix .. EntryLine(last, match.isTable, match.value),
				}
			end
		end
	end
	UI.path:SetText(UI.result and "Search results" or "")
	UI.data.SetRows(rows)
	UpdateButtons()
end

-- Right side: the contents of one table
function UI.Browse(name, path)
	local tbl = L.Resolve(name, path)
	if type(tbl) ~= "table" then
		SetStatus("That data no longer exists. Press Rescan or search again.")
		return
	end
	UI.browse = { name = name, path = path }
	local rows = {}
	local keys = L.SortedKeys(tbl)
	for i = 1, min(#keys, MAX_BROWSE_ROWS) do
		local key = keys[i]
		local value = rawget(tbl, key)
		local isTable = type(value) == "table"
		if isTable then value = L.CountEntries(value) end
		local childPath = {}
		for j = 1, #path do childPath[j] = path[j] end
		childPath[#childPath + 1] = key
		rows[i] = {
			name = name,
			path = childPath,
			isTable = isTable,
			value = value,
			text = EntryLine(Plain(L.ValueToString(key)), isTable, value),
		}
	end
	UI.path:SetText(Plain(L.PathToString(name, path), 400))
	if #keys > MAX_BROWSE_ROWS then
		SetStatus(string.format("Showing the first %d of %d entries.", MAX_BROWSE_ROWS, #keys))
	else
		SetStatus(Entries(#keys) .. " here.")
	end
	UI.data.SetRows(rows)
	UpdateButtons()
end

function UI.Up()
	if not UI.browse or #UI.browse.path == 0 then return end
	local path = {}
	for i = 1, #UI.browse.path - 1 do path[i] = UI.browse.path[i] end
	UI.Browse(UI.browse.name, path)
end

-- Left click: open a table, or show a value in full.
-- Right click: open the table that holds the entry.
function UI.OnDataClicked(data, button)
	if button == MOUSE_BUTTON_INDEX_RIGHT then
		if #data.path > 0 then
			local parent = {}
			for i = 1, #data.path - 1 do parent[i] = data.path[i] end
			UI.Browse(data.name, parent)
		end
	elseif data.isTable then
		UI.Browse(data.name, data.path)
	else
		SetDetail(L.PathToString(data.name, data.path) .. "\n" .. L.ValueToString(data.value))
	end
end

---------------------------------------------------------------------------
-- Search controls
---------------------------------------------------------------------------
local function StopSearch()
	L.Cancel(UI.search)
	UI.search = nil
end

-- Exact text first. When nothing has it, a second pass accepts similar words.
function UI.RunSearch(similar)
	StopSearch()
	local query = UI.edit:GetText()
	if #L.ParseQuery(query) == 0 then
		UI.Clear()
		return
	end
	local busy = similar and "No exact match. Looking for similar words..." or "Searching..."
	SetStatus(busy)
	UI.search = L.Search(query, { mode = UI.mode, similar = similar }, function(result)
		UI.search = nil
		if #result.groups == 0 and not result.error and not similar then
			UI.RunSearch(true)
			return
		end
		UI.result = result
		UI.RefreshNames()
		UI.ShowResults()
		if result.error then
			SetStatus("The search stopped early: " .. Plain(result.error))
		elseif #result.groups == 0 then
			SetStatus(string.format("Nothing matches. %d entries searched.", result.entries))
		else
			local text = string.format("%s: %d. Saved variables: %d.",
				similar and "No exact match. Similar" or "Matches", result.total, #result.groups)
			if result.shown < result.total then
				text = text .. string.format(" Showing the first %d; add a word to narrow it down.", result.shown)
			end
			SetStatus(text)
		end
	end, function(done, total)
		SetStatus(string.format("%s %d of %d", busy, done, total))
	end)
end

function UI.SetMode(mode)
	UI.mode = mode
	for _, button in ipairs(UI.modeButtons) do button.SetState(true, button.mode == mode) end
	if #L.ParseQuery(UI.edit:GetText()) > 0 then UI.RunSearch() end
end

function UI.Clear()
	StopSearch()
	UI.result = nil
	UI.edit:SetText("")
	UI.RefreshNames()
	UI.ShowResults()
	SetStatus(HELP)
	SetDetail(DETAIL_HELP)
end

function UI.Rescan()
	StopSearch()
	L.GetSavedVariables(true)
	if #L.ParseQuery(UI.edit:GetText()) > 0 then UI.RunSearch() else UI.Clear() end
end

-- Called when the list of names changed
function UI.Refresh()
	if UI.win then UI.RefreshNames() end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
function UI.SavePosition()
	local win = UI.win
	L.sv.window = { x = win:GetLeft(), y = win:GetTop(), w = win:GetWidth(), h = win:GetHeight() }
end

function UI.Layout()
	ComputeSizes()
	for _, entry in ipairs(texts) do ApplyFont(entry) end
	local win, pad, gap, bh = UI.win, S.pad, S.gap, S.buttonH
	local minW, minH = floor(MIN_W * S.k), floor(MIN_H * S.k)
	local w, h = max(minW, win:GetWidth()), max(minH, win:GetHeight())
	win:SetDimensionConstraints(minW, minH, 4000, 3000)
	win:SetDimensions(w, h)

	-- title row
	local y = pad
	local x = w - pad
	for _, button in ipairs({ UI.close, UI.bigger, UI.smaller }) do
		local bw = ButtonWidth(button)
		x = x - bw
		Place(button, win, x, y, bw, bh)
		x = x - gap
	end
	Place(UI.title, win, pad, y, max(1, x - pad), bh)
	y = y + bh + gap

	-- search row
	x = w - pad
	for _, button in ipairs({ UI.rescan, UI.clear, UI.go }) do
		local bw = ButtonWidth(button)
		x = x - bw
		Place(button, win, x, y, bw, S.editH)
		x = x - gap
	end
	Place(UI.editBG, win, pad, y, max(1, x - pad), S.editH)
	y = y + S.editH + gap

	-- what to search
	x = pad
	for _, button in ipairs(UI.modeButtons) do
		local bw = ButtonWidth(button)
		Place(button, win, x, y, bw, bh)
		x = x + bw + gap
	end
	y = y + bh + gap
	Place(UI.status, win, pad, y, w - 2 * pad, S.lineH)
	y = y + S.lineH + gap

	-- lists
	local leftW = floor((w - 3 * pad) * 0.3)
	local rightX = pad + leftW + pad
	local rightW = w - pad - rightX
	Place(UI.namesTitle, win, pad, y, leftW, bh)
	local backW, upW = ButtonWidth(UI.back), ButtonWidth(UI.up)
	Place(UI.back, win, rightX, y, backW, bh)
	Place(UI.up, win, rightX + backW + gap, y, upW, bh)
	Place(UI.path, win, rightX + backW + upW + gap * 3, y, max(1, rightW - backW - upW - gap * 3), bh)
	y = y + bh + gap
	local listH = max(S.rowH, h - y - pad - S.detailH - pad)
	UI.names.Layout(pad, y, leftW, listH)
	UI.data.Layout(rightX, y, rightW, listH)
	Place(UI.detailBG, win, pad, y + listH + pad, w - 2 * pad, S.detailH)
end

function UI.SetScale(scale)
	L.sv.uiScale = max(0.6, min(2.5, floor((tonumber(scale) or 1) * 10 + 0.5) / 10))
	if UI.win then
		HideTip()
		UI.Layout()
	end
	return L.sv.uiScale
end

function UI.Create()
	if UI.win then return end
	WM = WINDOW_MANAGER
	ComputeSizes()

	local win = WM:CreateTopLevelWindow("LibSearch_Window")
	UI.win = win
	local saved = L.sv.window
	local rootW, rootH = GuiRoot:GetWidth(), GuiRoot:GetHeight()
	if saved then
		win:SetDimensions(min(saved.w, rootW), min(saved.h, rootH))
		win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, saved.x, saved.y)
	else
		win:SetDimensions(floor(min(rootW * 0.85, 1500)), floor(min(rootH * 0.82, 1000)))
		win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
	end
	win:SetMouseEnabled(true)
	win:SetMovable(true)
	win:SetClampedToScreen(true)
	win:SetResizeHandleSize(10)
	win:SetDrawTier(DT_HIGH)
	win:SetHidden(true)
	win:SetHandler("OnMoveStop", UI.SavePosition)
	win:SetHandler("OnResizeStop", function()
		UI.SavePosition()
		UI.Layout()
	end)
	Solid(win, "BG", 0.04, 0.05, 0.07, 0.95):SetAnchorFill(win)

	UI.title = Label(win, "Title", 24, true)
	UI.title:SetText("|c4FC3F7LibSearch|r  Saved variable search")
	UI.close = Button(win, "Close", "X", function() UI.Hide() end)
	UI.bigger = Button(win, "Bigger", "A+", function() UI.SetScale(S.k + 0.1) end)
	UI.smaller = Button(win, "Smaller", "A-", function() UI.SetScale(S.k - 0.1) end)

	UI.edit, UI.editBG = EditBox(win, "Query", 20)
	UI.edit:SetMaxInputChars(300)
	UI.edit:SetDefaultText("Search saved variables")
	UI.edit:SetHandler("OnEnter", function(self)
		UI.RunSearch()
		self:LoseFocus()
	end)
	UI.go = Button(win, "Go", "Search", function() UI.RunSearch() end)
	UI.clear = Button(win, "Clear", "Clear", function() UI.Clear() end)
	UI.rescan = Button(win, "Rescan", "Rescan", function() UI.Rescan() end)

	UI.modeButtons = {}
	for i, mode in ipairs(MODES) do
		local button = Button(win, "Mode" .. i, mode.name, function() UI.SetMode(mode.key) end)
		button.mode = mode.key
		button.SetState(true, mode.key == UI.mode)
		UI.modeButtons[i] = button
	end

	UI.status = Label(win, "Status", 18, false)
	UI.status:SetColor(1, 0.9, 0.35, 1)
	UI.namesTitle = Label(win, "NamesTitle", 19, true)
	UI.back = Button(win, "Back", "Results", function() UI.ShowResults() end)
	UI.up = Button(win, "Up", "Up", function() UI.Up() end)
	UI.path = Label(win, "Path", 19, true)

	UI.names = CreateList(win, "Names", function(data) UI.Browse(data.name, {}) end)
	UI.data = CreateList(win, "Data", UI.OnDataClicked)

	UI.detail, UI.detailBG = EditBox(win, "Detail", 18, function(edit)
		if edit.SelectAll then edit:SelectAll() end
	end)
	UI.detail:SetMultiLine(true)
	UI.detail:SetNewLineEnabled(true)
	UI.detail:SetCopyEnabled(true)
	UI.detail:SetMaxInputChars(10000)
	UI.detail:SetHandler("OnTextChanged", UI.OnDetailChanged)

	CreateTip()
	UI.Layout()
	UI.Clear()
end

function UI.Show(query)
	UI.Create()
	UI.win:SetHidden(false)
	SCENE_MANAGER:SetInUIMode(true)
	if query then
		UI.edit:SetText(query)
		UI.RunSearch()
	else
		UI.edit:TakeFocus()
	end
end

function UI.Hide()
	if not UI.win then return end
	UI.win:SetHidden(true)
	UI.edit:LoseFocus()
	UI.detail:LoseFocus()
	UI.names.StopDrag()
	UI.data.StopDrag()
	HideTip()
end

function UI.Toggle()
	if UI.win and not UI.win:IsHidden() then UI.Hide() else UI.Show() end
end

function UI.Init()
	-- Close together with the cursor (Esc)
	EVENT_MANAGER:RegisterForEvent("LibSearch_Window", EVENT_GAME_CAMERA_UI_MODE_CHANGED, function()
		if not IsGameCameraUIModeActive() then UI.Hide() end
	end)
end
