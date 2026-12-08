-- The results, drawn beside the settings panel.
--
-- LibHarvensAddonSettings can show an info panel for a row (its `tooltip`), but on a console that is one gamepad
-- quadrant wide (470 units) in the client's body font: about a dozen characters a line. A list of items and places
-- needs more, so the panel holds the search box and the buttons, and the results are drawn in a window of our own
-- on the right, built from plain controls (a top-level window, textures and labels: no client template and no client
-- function), the way PB's Chat Window Customizer draws its preview, which was measured on a PS5.
--
-- Two parts:
--   A:WindowModel()  what to show, as plain data (no controls): testable
--   win              the window: created once, filled by Update(), shown while this add-on's panel is open

local A, S = PBS_ITEMSEARCH, PBS_ITEMSEARCH_STRINGS

-- UI units: the gamepad UI is laid out on 1920 x 1080, with a safe zone of 96 x 54. The window takes the right of
-- the screen from the top of the quadrants down (x 1024..1864, y 54..920), where the panel leaves room.
local WIDTH = 840
local PAD = 18
local TITLE_HEIGHT = 44
local SUBTITLE_HEIGHT = 30
local ROW = 30
local ROWS = 24
local FOOTER_HEIGHT = 28
local ICON = 26
local ICON_GAP = 8
local INDENT = ICON + ICON_GAP + 16 -- a place row starts under the item's name, a little further in
local COUNT_WIDTH = 140
local CHECK_INTERVAL_MS = 250
A.WINDOW_ROWS = ROWS

local PINK = { 1, 0.41, 0.71, 1 }
local WHITE = { 1, 1, 1, 1 }
local DIM = { 1, 1, 1, 0.65 }
local SOFT = { 0.85, 0.85, 0.85, 1 }

-- Named fonts the gamepad UI has already built.
local FONT_TITLE, FONT_ITEM, FONT_PLACE, FONT_SMALL = "ZoFontGamepad34", "ZoFontGamepad27", "ZoFontGamepad22", "ZoFontGamepad18"

-- ---------------------------------------------------------------------------------------
-- What to show
-- ---------------------------------------------------------------------------------------

-- The rows an item takes: its own line, then one per place. An item in more places than a page has rows is cut,
-- with a last line that says how many places were left out.
local function GroupRows(group, color)
	local rows = { { kind = "item", text = group.name, right = string.format(S.countFormat, group.total), icon = group.icon, color = color } }
	local room = ROWS - 1
	local places = group.places
	local shown = #places
	if shown > room then
		shown = room - 1
	end
	for i = 1, shown do
		rows[#rows + 1] = { kind = "place", text = places[i].label, right = string.format(S.countFormat, places[i].count) }
	end
	if shown < #places then
		rows[#rows + 1] = { kind = "more", text = string.format(S.windowMorePlaces, #places - shown) }
	end
	return rows
end

-- Items are put on pages whole, in order, as many as fit.
function A:Pages(groups)
	local pages, page, used = {}, {}, 0
	for _, group in ipairs(groups) do
		local rows = GroupRows(group, { self:QualityColor(group.quality) })
		if used > 0 and used + #rows > ROWS then
			pages[#pages + 1] = page
			page, used = {}, 0
		end
		for _, row in ipairs(rows) do
			page[#page + 1] = row
		end
		used = used + #rows
	end
	if used > 0 then
		pages[#pages + 1] = page
	end
	return pages
end

-- { title, subtitle, rows = { { kind, text, right, icon, color } }, footer, page, pages }
function A:WindowModel()
	local query = self.sv and self.sv.query or ""
	local model = { title = S.windowTitle, rows = {}, page = 1, pages = 1 }
	local words = A.QueryWords(query)
	if #words == 0 then
		model.subtitle = S.windowNoQuery
		model.rows[1] = { kind = "section", text = S.windowRecorded }
		local summary = self:RecordedSummary()
		for _, entry in ipairs(summary) do
			if #model.rows >= ROWS then
				break
			end
			model.rows[#model.rows + 1] = {
				kind = "info",
				text = entry.label .. (entry.current and S.windowCurrent or ""),
				right = string.format(S.windowKinds, entry.kinds or 0, self:Ago(entry.updated)),
				dim = (entry.updated or 0) <= 0,
			}
		end
		model.footer = S.windowHint
		return model
	end

	local result = self:Search(query)
	local shown = A.CleanText(query)
	if #result.groups == 0 then
		model.subtitle = string.format(S.windowNothing, shown)
		model.footer = S.windowHint
		return model
	end
	model.subtitle = string.format(S.windowQuery, shown, #result.groups)
	local pages = self:Pages(result.groups)
	model.pages = #pages
	local page = math.max(1, math.min(tonumber(self.page) or 1, #pages))
	self.page = page
	model.page = page
	model.rows = pages[page] or {}
	model.footer = #pages > 1 and string.format(S.windowPage, page, #pages) or S.windowHint
	return model
end

-- Next (+1) or previous (-1) page of the current search; returns whether the page changed.
function A:TurnPage(step)
	local before = tonumber(self.page) or 1
	local query = self.sv and self.sv.query or ""
	local count = 1
	if #A.QueryWords(query) > 0 then
		count = math.max(1, #self:Pages(self:Search(query).groups))
	end
	self.page = math.max(1, math.min(before + step, count))
	return self.page ~= before
end

-- ---------------------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------------------

local win = { rows = {} }
A.window = win

local NAME = "PBsItemSearchWindow"

local counter = 0
local function Unique(suffix)
	counter = counter + 1
	return NAME .. suffix .. counter
end

local function Texture(parent, r, g, b, a)
	local texture = WINDOW_MANAGER:CreateControl(Unique("Tex"), parent, CT_TEXTURE)
	texture:SetColor(r, g, b, a)
	return texture
end

-- Text that ends in "..." rather than wrapping into the row below.
local function Label(parent, font, width, height)
	local label = WINDOW_MANAGER:CreateControl(Unique("Label"), parent, CT_LABEL)
	label:SetFont(font)
	label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
	label:SetMaxLineCount(1)
	label:SetDimensions(width, height)
	if label.SetVerticalAlignment and TEXT_ALIGN_CENTER then
		label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	end
	return label
end

local function Place(control, parent, x, y)
	control:ClearAnchors()
	control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
end

local function SetText(label, text, color)
	if text == nil or text == "" then
		label:SetHidden(true)
		return
	end
	label:SetText(text)
	color = color or WHITE
	label:SetColor(color[1], color[2], color[3], color[4] or 1)
	label:SetHidden(false)
end

function win:Create()
	if self.control then
		return self.control
	end
	if not (WINDOW_MANAGER and GuiRoot) then
		return nil
	end

	local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
	top:SetHidden(true)
	top:SetMouseEnabled(false)
	-- above the settings panel, which is what it is drawn beside
	top:SetDrawLayer(DL_OVERLAY)
	top:SetDrawTier(DT_HIGH)
	self.control = top

	-- the background and a thin pink edge, created first so that everything else is drawn over them
	local fill = Texture(top, 0, 0, 0, 0.8)
	fill:SetAnchor(TOPLEFT, top, TOPLEFT, 0, 0)
	fill:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, 0, 0)
	local edges = {
		{ TOPLEFT, TOPRIGHT, "height" },
		{ BOTTOMLEFT, BOTTOMRIGHT, "height" },
		{ TOPLEFT, BOTTOMLEFT, "width" },
		{ TOPRIGHT, BOTTOMRIGHT, "width" },
	}
	for _, edge in ipairs(edges) do
		local line = Texture(top, PINK[1], PINK[2], PINK[3], 0.9)
		line:SetAnchor(edge[1], top, edge[1], 0, 0)
		line:SetAnchor(edge[2], top, edge[2], 0, 0)
		if edge[3] == "height" then
			line:SetHeight(2)
		else
			line:SetWidth(2)
		end
	end

	local contentWidth = WIDTH - 2 * PAD
	local y = PAD
	self.title = Label(top, FONT_TITLE, contentWidth, TITLE_HEIGHT)
	Place(self.title, top, PAD, y)
	y = y + TITLE_HEIGHT
	self.subtitle = Label(top, FONT_PLACE, contentWidth, SUBTITLE_HEIGHT)
	Place(self.subtitle, top, PAD, y)
	y = y + SUBTITLE_HEIGHT + 8

	-- Rows are made once; Update() places their parts by the kind of row and fills them.
	self.rowsTop = y
	for i = 1, ROWS do
		local row = {}
		row.icon = Texture(top, 1, 1, 1, 1)
		row.icon:SetDimensions(ICON, ICON)
		row.text = Label(top, FONT_PLACE, contentWidth, ROW)
		row.right = Label(top, FONT_PLACE, COUNT_WIDTH, ROW)
		if row.right.SetHorizontalAlignment and TEXT_ALIGN_RIGHT then
			row.right:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
		end
		Place(row.right, top, PAD + contentWidth - COUNT_WIDTH, y + (i - 1) * ROW)
		row.icon:SetHidden(true)
		row.text:SetHidden(true)
		row.right:SetHidden(true)
		self.rows[i] = row
	end
	y = y + ROWS * ROW + 6

	self.footer = Label(top, FONT_SMALL, contentWidth, FOOTER_HEIGHT)
	Place(self.footer, top, PAD, y)
	y = y + FOOTER_HEIGHT + 12

	self.height = y
	top:SetDimensions(WIDTH, y)
	top:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, ZO_GAMEPAD_QUADRANT_4_RIGHT_OFFSET or -56, ZO_GAMEPAD_QUADRANT_TOP_OFFSET or 54)

	-- Checked a few times a second while shown: the window goes away by itself once the panel it belongs to is no
	-- longer on screen, whichever way the player left it.
	local nextCheck = 0
	top:SetHandler("OnUpdate", function()
		local now = GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
		if now < nextCheck then
			return
		end
		nextCheck = now + CHECK_INTERVAL_MS
		if not win:StillWanted() then
			win:Hide()
		end
	end)
	return top
end

-- One row, laid out by its kind.
function win:DrawRow(index, entry)
	local row = self.rows[index]
	local top, y = self.control, self.rowsTop + (index - 1) * ROW
	local contentWidth = WIDTH - 2 * PAD
	if not entry then
		row.icon:SetHidden(true)
		row.text:SetHidden(true)
		row.right:SetHidden(true)
		return
	end
	local x, font, color = PAD, FONT_PLACE, SOFT
	if entry.kind == "item" then
		font, color = FONT_ITEM, entry.color or WHITE
		if entry.icon then
			row.icon:SetTexture(entry.icon)
			Place(row.icon, top, PAD, y + math.floor((ROW - ICON) / 2))
			row.icon:SetHidden(false)
		else
			row.icon:SetHidden(true)
		end
		x = PAD + ICON + ICON_GAP
	else
		row.icon:SetHidden(true)
		if entry.kind == "section" then
			font, color = FONT_ITEM, PINK
		elseif entry.kind == "place" or entry.kind == "more" then
			x = PAD + INDENT
			color = entry.kind == "more" and DIM or SOFT
		elseif entry.kind == "info" then
			color = entry.dim and DIM or WHITE
		end
	end
	row.text:SetFont(font)
	-- the text stops where the count begins
	local rightWidth = entry.right and (entry.kind == "info" and 300 or COUNT_WIDTH) or 0
	row.text:SetDimensions(contentWidth - (x - PAD) - rightWidth, ROW)
	Place(row.text, top, x, y)
	SetText(row.text, entry.text, color)

	row.right:SetFont(entry.kind == "item" and FONT_ITEM or FONT_PLACE)
	row.right:SetDimensions(rightWidth, ROW)
	Place(row.right, top, PAD + contentWidth - rightWidth, y)
	SetText(row.right, entry.right, entry.kind == "item" and WHITE or (entry.dim and DIM or SOFT))
end

function win:Draw(model)
	SetText(self.title, model.title, PINK)
	SetText(self.subtitle, model.subtitle, WHITE)
	for i = 1, ROWS do
		self:DrawRow(i, model.rows[i])
	end
	SetText(self.footer, model.footer, DIM)
end

function win:IsShown()
	return self.control ~= nil and not self.control:IsHidden()
end

-- Redraws. Cheap, and a no-op while hidden. Never raises: a window that fails must not take the panel with it, so
-- the error is kept for /pbis status instead.
function win:Update()
	if not self:IsShown() then
		return
	end
	local ok, err = pcall(function()
		self:Draw(A:WindowModel())
	end)
	self.lastError = (not ok) and tostring(err) or nil
	if not ok then
		A.errors = A.errors + 1
		A.lastError = "window: " .. tostring(err)
	end
end

function win:Show()
	if not self:Create() then
		return false
	end
	self.scene = SCENE_MANAGER and SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene() or nil
	self.control:SetHidden(false)
	self:Update()
	return true
end

function win:Hide()
	if self.control then
		self.control:SetHidden(true)
	end
	self.forPanel = false
end

-- Whether the panel is still on screen: the scene the window was shown in, and the panel itself. The library marks the
-- selected add-on's panel with .selected; a copy of the library that does not is judged by the scene alone.
function win:StillWanted()
	if not self.forPanel then
		return false
	end
	local current = SCENE_MANAGER and SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene() or nil
	if current ~= self.scene then
		return false
	end
	local panel = A.panel
	if panel and panel.selected == false then
		return false
	end
	return true
end

-- ---------------------------------------------------------------------------------------
-- Following the settings panel
--
-- On console the library opens a panel in two steps (LibHarvensAddonSettings, Console/Settings.lua):
--
--   addon:Select()                                      fires AddonSelected, then sets .selected
--   SCENE_MANAGER:Push("LibHarvensAddonSettingsScene")  and only then shows the panel
--
-- So AddonSelected arrives while the add-on list is still the current scene, and Select() returns early for the
-- add-on already selected, so a second visit to the same panel fires nothing at all. The panel scene itself is the
-- reliable signal: shown with our panel selected means the window is wanted, hiding means it is not. (Measured on a
-- PS5 in PB's Chat Window Customizer, which does the same.) The scene exists only once the library has initialised,
-- so it is looked up when a panel is picked, not at load.
-- ---------------------------------------------------------------------------------------

local PANEL_SCENE_NAME = "LibHarvensAddonSettingsScene"

function win:PanelScene()
	local library = LibHarvensAddonSettings
	local scene = library and library.scene
	if not scene and SCENE_MANAGER and type(SCENE_MANAGER.GetScene) == "function" then
		scene = SCENE_MANAGER:GetScene(PANEL_SCENE_NAME)
	end
	if type(scene) == "table" and type(scene.RegisterCallback) == "function" then
		return scene
	end
	return nil
end

-- Registered on the library's scene, beside the library's own callbacks. Once only.
function win:WatchPanelScene()
	if self.panelScene then
		return self.panelScene
	end
	local scene = self:PanelScene()
	if not scene then
		return nil
	end
	self.panelScene = scene
	scene:RegisterCallback("StateChange", A.Guard(function(_, newState)
		if newState == SCENE_SHOWN then
			local panel = A.panel
			win:SetPanelOpen(panel ~= nil and panel.selected == true)
		elseif newState == SCENE_HIDING then
			win:SetPanelOpen(false)
		end
	end))
	return scene
end

-- LibHarvensAddonSettings_AddonSelected. On console the panel scene is not up yet, and its SCENE_SHOWN does the
-- showing; the PC copy of the library has no such scene and shows the panel in place, so there it goes up at once.
function win:OnAddonSelected(addonSettings)
	local scene = self:WatchPanelScene()
	if addonSettings ~= A.panel then
		self:SetPanelOpen(false)
		return
	end
	if scene and not (type(scene.IsShowing) == "function" and scene:IsShowing()) then
		return
	end
	self:SetPanelOpen(true)
end

function win:SetPanelOpen(open)
	self.forPanel = open and true or false
	if self.forPanel then
		self:Show()
	else
		self:Hide()
	end
end

-- The records changed (a bag was read again): a shown window follows.
function A:OnDataChanged()
	win:Update()
end

PBS_ITEMSEARCH_MARK("Window")
