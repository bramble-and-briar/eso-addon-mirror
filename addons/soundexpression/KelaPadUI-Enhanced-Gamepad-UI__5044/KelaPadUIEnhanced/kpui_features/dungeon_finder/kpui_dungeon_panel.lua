-- The dungeon information block shown under the game's description in the dungeon finder.
--
--   status strip   pledge state and skill point quest
--   STYLE PAGES    the monster mask and shoulder style collectibles, one line
--   MONSTER SET    the head and shoulder pieces as icons (dimmed when not collected), one line
--   ARMOR SETS     each dungeon set with its collected / total pieces
--   ACHIEVEMENTS   the main five, then the smaller ones as a strip of icons
--
-- Everything is built from Lua controls (no XML) and pooled: a refresh hides all of them and
-- takes them again. The data comes from KelaPadUI.DungeonInfo (kpui_dungeon_info.lua).
-- If the block would run past the bottom of the screen it drops its least important parts,
-- in order: the smaller achievements, then the section headers.

local KelaPadUI = KelaPadUI

local DungeonPanel = {}
KelaPadUI.DungeonPanel = DungeonPanel

local Colors = KelaPadUI.Const.Colors

-- Every line is larger than the dashboard's 25 point text.
local FONT_BODY = "ZoFontGamepadCondensed27"
local FONT_HEADER = "ZoFontGamepadBold27"
local FONT_VALUE = "ZoFontGamepad27"
-- The game's description label keeps the game's own font on every other finder page.
local FONT_DESCRIPTION = "ZoFontGamepadCondensed34"
local FONT_DESCRIPTION_DEFAULT = "ZoFontGamepadCondensed42"

local CHECK_TEXTURE = "EsoUI/Art/Cadwell/check.dds"

-- The monster set pieces are the picture of the block, so they are large.
local ICON_SIZE = 64
local CHECK_SIZE = 28
local SMALL_ICON_SIZE = 30
local ICON_GAP = 6
local PANEL_TOP_GAP = 20
local SECTION_GAP = 14
local ROW_GAP = 4
local DIM_ALPHA = 0.4

-- How much the block gives up to fit: 0 nothing, 1 the smaller achievements, 2 also the headers.
local MAX_COMPACT_LEVEL = 2

local panels = {}
local panelCount = 0

---------------------------------------------------------------------------------------------------
-- Control pools
---------------------------------------------------------------------------------------------------

local function ResetPools(panel)
	for _, list in ipairs({ panel.labels, panel.textures, panel.dividers }) do
		for _, control in ipairs(list) do
			control:SetHidden(true)
			control:ClearAnchors()
		end
	end
	panel.labelsUsed, panel.texturesUsed, panel.dividersUsed = 0, 0, 0
end

local function AcquireLabel(panel)
	panel.labelsUsed = panel.labelsUsed + 1
	local label = panel.labels[panel.labelsUsed]
	if not label then
		label = WINDOW_MANAGER:CreateControl(panel:GetName() .. "Label" .. panel.labelsUsed, panel, CT_LABEL)
		panel.labels[panel.labelsUsed] = label
	end
	label:SetHidden(false)
	label:SetMaxLineCount(1)
	label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
	label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
	label:SetVerticalAlignment(TEXT_ALIGN_TOP)
	label:SetModifyTextType(MODIFY_TEXT_TYPE_NONE)
	return label
end

local function AcquireTexture(panel)
	panel.texturesUsed = panel.texturesUsed + 1
	local texture = panel.textures[panel.texturesUsed]
	if not texture then
		texture = WINDOW_MANAGER:CreateControl(panel:GetName() .. "Texture" .. panel.texturesUsed, panel, CT_TEXTURE)
		panel.textures[panel.texturesUsed] = texture
	end
	texture:SetHidden(false)
	texture:SetAlpha(1)
	texture:SetColor(1, 1, 1, 1)
	texture:SetDesaturation(0)
	texture:SetTextureCoords(0, 1, 0, 1)
	return texture
end

local function AcquireDivider(panel)
	panel.dividersUsed = panel.dividersUsed + 1
	local divider = panel.dividers[panel.dividersUsed]
	if not divider then
		divider = CreateControlFromVirtual(panel:GetName() .. "Divider" .. panel.dividersUsed, panel,
			"ZO_GamepadHeaderHorizontalDividerSimple")
		panel.dividers[panel.dividersUsed] = divider
	end
	divider:SetHidden(false)
	return divider
end

---------------------------------------------------------------------------------------------------
-- Drawing helpers: each puts one thing at x, y inside the panel and returns its height
---------------------------------------------------------------------------------------------------

-- rowHeight (optional) centers the text vertically inside a row that tall.
local function PlaceText(panel, x, y, width, text, font, color, align, rowHeight)
	local label = AcquireLabel(panel)
	label:SetFont(font)
	label:SetColor(color:UnpackRGBA())
	label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
	label:SetWidth(width)
	label:SetText(text)
	if rowHeight then
		label:SetHeight(rowHeight)
		label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	end
	label:SetAnchor(TOPLEFT, panel, TOPLEFT, x, y)
	return rowHeight or label:GetTextHeight(), label
end

local function PlaceIcon(panel, x, y, size, texturePath, unlocked)
	local texture = AcquireTexture(panel)
	texture:SetTexture(texturePath)
	texture:SetDimensions(size, size)
	texture:SetAnchor(TOPLEFT, panel, TOPLEFT, x, y)
	if not unlocked then
		-- A grey, see-through copy: the same look the collections use for what is missing.
		texture:SetDesaturation(1)
		texture:SetAlpha(DIM_ALPHA)
	end
	return size
end

-- A check mark: green when done, a faint grey ghost when not.
local function PlaceCheck(panel, x, y, done)
	local texture = AcquireTexture(panel)
	texture:SetTexture(CHECK_TEXTURE)
	texture:SetDimensions(CHECK_SIZE, CHECK_SIZE)
	texture:SetAnchor(TOPLEFT, panel, TOPLEFT, x, y)
	if done then
		texture:SetColor(Colors.COLOR_LIGHT_GREEN:UnpackRGBA())
	else
		texture:SetDesaturation(1)
		texture:SetColor(1, 1, 1, 0.25)
	end
	return CHECK_SIZE
end

-- A section title with a line under it, and an optional right aligned value (a count).
local function PlaceHeader(panel, y, width, text, rightText, level)
	if level >= 2 then
		return 0
	end
	local height, label = PlaceText(panel, 0, y, width, text, FONT_HEADER, Colors.COLOR_GOLD)
	label:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE)
	if rightText then
		PlaceText(panel, 0, y, width, rightText, FONT_VALUE, Colors.COLOR_WHITE, TEXT_ALIGN_RIGHT)
	end
	-- The divider control is tall and draws its line in the middle, so it starts above the line.
	local divider = AcquireDivider(panel)
	local top = y + height - 15
	divider:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, top)
	divider:SetAnchor(TOPRIGHT, panel, TOPRIGHT, 0, top)
	return height + 8
end

---------------------------------------------------------------------------------------------------
-- Sections. Each takes the cursor y and returns the new y.
---------------------------------------------------------------------------------------------------

local function CountColor(unlocked, total)
	if total > 0 and unlocked >= total then
		return Colors.COLOR_LIGHT_GREEN
	elseif unlocked > 0 then
		return Colors.COLOR_LIGHT_ORANGE
	end
	return Colors.COLOR_OFF_WHITE
end

local function CountText(unlocked, total)
	return string.format("%d / %d", unlocked, total)
end

local function StatusStrip(panel, y, width, status)
	if not status then
		return y
	end
	local half = math.floor(width / 2)
	local x = 0
	local rowHeight = 0

	-- The skill point quest first, on the left.
	if status.skillPoint then
		local done = status.skillPoint.done
		PlaceCheck(panel, x, y + 2, done)
		local text = GetString(KELA_DUNGEON_SKILL_POINT)
		local color = done and Colors.COLOR_WHITE or Colors.COLOR_OFF_WHITE
		local h = PlaceText(panel, x + CHECK_SIZE + 8, y, half - CHECK_SIZE - 28, text, FONT_BODY, color)
		rowHeight = math.max(rowHeight, h)
		x = half
	end

	-- The pledge after it, on the right (on the left when there is no skill point quest).
	if status.pledge then
		local color = status.pledge.ready and Colors.COLOR_LIGHT_GREEN or Colors.COLOR_LIGHT_BLUE
		local text = status.pledge.ready and status.pledge.text or GetString(KELA_DUNGEON_PLEDGE_ACTIVE)
		local h, label = PlaceText(panel, x, y, half - 20, GetString(KELA_DUNGEON_PLEDGE), FONT_BODY, Colors.COLOR_WHITE)
		-- The state sits after its label, in the state's color, at the label's own width (a
		-- translation can be longer than English).
		local labelWidth = math.ceil(label:GetTextWidth()) + 14
		PlaceText(panel, x + labelWidth, y, math.max(half - labelWidth - 20, 40), text, FONT_VALUE, color)
		rowHeight = math.max(rowHeight, h)
	end
	return y + rowHeight + SECTION_GAP
end

local function StylePages(panel, y, width, info, level)
	local pages = info.stylePages
	if not pages or (not pages.mask and not pages.shoulders) then
		return y
	end
	y = y + PlaceHeader(panel, y, width, GetString(KELA_DUNGEON_STYLE_PAGES), nil, level)
	y = y + ROW_GAP
	local half = math.floor(width / 2)
	local rowHeight = CHECK_SIZE
	-- The page's own name says which one it is ("Ilambris Mask", "Ilambris' Shoulder").
	local function Column(x, page)
		if not page then
			return
		end
		PlaceCheck(panel, x, y, page.unlocked)
		local color = page.unlocked and Colors.COLOR_WHITE or Colors.COLOR_OFF_WHITE
		local nameX = x + CHECK_SIZE + 8
		PlaceText(panel, nameX, y, half - (nameX - x) - 16, page.name, FONT_VALUE, color)
	end
	Column(0, pages.mask)
	Column(half, pages.shoulders)
	return y + rowHeight + ROW_GAP + SECTION_GAP
end

-- The width of the widest monster set name, measured once with the font the row uses.
local nameColumnWidth
local function GetNameColumnWidth()
	if nameColumnWidth then
		return nameColumnWidth
	end
	local measure = WINDOW_MANAGER:CreateControl("KelaDungeonInfoMeasure", GuiRoot, CT_LABEL)
	measure:SetHidden(true)
	measure:SetFont(FONT_VALUE)
	local widest = 0
	local names = KelaPadUI.DungeonInfo.GetMonsterSetNames()
	for _, name in ipairs(names) do
		measure:SetText(name)
		widest = math.max(widest, measure:GetTextWidth())
	end
	nameColumnWidth = math.ceil(widest) + 20
	return nameColumnWidth
end

local function MonsterSet(panel, y, width, info, level)
	local monster = info.monster
	if not monster or #monster.pieces == 0 then
		return y
	end
	y = y + PlaceHeader(panel, y, width, GetString(KELA_DUNGEON_MONSTER_SET), nil, level)
	y = y + ROW_GAP
	-- The name first, in a column wide enough for the longest monster set name, then the pieces,
	-- then the count at the right. If the pieces would not fit, they shrink.
	local nameWidth = GetNameColumnWidth()
	local countWidth = 100
	local iconSize = ICON_SIZE
	local room = width - nameWidth - countWidth
	local count = #monster.pieces
	if count * (iconSize + ICON_GAP) > room then
		iconSize = math.max(24, math.floor(room / count) - ICON_GAP)
	end
	local nameColor = monster.unlocked > 0 and Colors.COLOR_WHITE or Colors.COLOR_OFF_WHITE
	PlaceText(panel, 0, y, nameWidth - 10, monster.name, FONT_VALUE, nameColor, nil, ICON_SIZE)
	local x = nameWidth
	for _, piece in ipairs(monster.pieces) do
		PlaceIcon(panel, x, y + math.floor((ICON_SIZE - iconSize) / 2), iconSize, piece.icon, piece.unlocked)
		x = x + iconSize + ICON_GAP
	end
	local countColor = CountColor(monster.unlocked, monster.total)
	PlaceText(panel, 0, y, width, CountText(monster.unlocked, monster.total), FONT_VALUE, countColor, TEXT_ALIGN_RIGHT, ICON_SIZE)
	return y + ICON_SIZE + ROW_GAP + SECTION_GAP
end

local function ArmorSets(panel, y, width, info, level)
	if #info.sets == 0 then
		return y
	end
	y = y + PlaceHeader(panel, y, width, GetString(KELA_DUNGEON_ARMOR_SETS), nil, level)
	y = y + ROW_GAP
	for _, set in ipairs(info.sets) do
		local nameColor = set.unlocked > 0 and Colors.COLOR_WHITE or Colors.COLOR_OFF_WHITE
		local height = PlaceText(panel, 0, y, width - 130, set.name, FONT_VALUE, nameColor)
		PlaceText(panel, 0, y, width, CountText(set.unlocked, set.total), FONT_VALUE, CountColor(set.unlocked, set.total), TEXT_ALIGN_RIGHT)
		y = y + height + ROW_GAP
	end
	return y + SECTION_GAP - ROW_GAP
end

local MAIN_ACHIEVEMENT_LABELS =
{
	normal = function() return GetString(SI_DUNGEONDIFFICULTY1) end,
	veteran = function() return GetString(SI_DUNGEONDIFFICULTY2) end,
	hardMode = function() return GetString(KELA_DUNGEON_HARD_MODE) end,
	speedRun = function() return GetString(KELA_DUNGEON_SPEED_RUN) end,
	noDeath = function() return GetString(KELA_DUNGEON_NO_DEATH) end,
}

local function Achievements(panel, y, width, info, level)
	local main = info.achievements.main
	local extra = info.achievements.extra
	if #main == 0 and #extra == 0 then
		return y
	end

	local mainDone = 0
	for _, achievement in ipairs(main) do
		if achievement.done then
			mainDone = mainDone + 1
		end
	end
	local headerCount = #main > 0 and CountText(mainDone, #main) or nil
	y = y + PlaceHeader(panel, y, width, GetString(KELA_DUNGEON_ACHIEVEMENTS), headerCount, level)
	y = y + ROW_GAP

	-- The main five share the row evenly.
	if #main > 0 then
		local column = math.floor(width / #main)
		for index, achievement in ipairs(main) do
			local x = (index - 1) * column
			PlaceCheck(panel, x, y, achievement.done)
			local label = MAIN_ACHIEVEMENT_LABELS[achievement.key]
			local color = achievement.done and Colors.COLOR_WHITE or Colors.COLOR_OFF_WHITE
			PlaceText(panel, x + CHECK_SIZE + 6, y, column - CHECK_SIZE - 10, label and label() or achievement.name, FONT_BODY, color)
		end
		y = y + CHECK_SIZE + ROW_GAP
	end

	-- The smaller ones: a count, then one icon each (dimmed until earned), as many rows as it takes.
	if #extra > 0 and level < 1 then
		local done = 0
		for _, achievement in ipairs(extra) do
			if achievement.done then
				done = done + 1
			end
		end
		y = y + 6
		local labelWidth = 260
		PlaceText(panel, 0, y, labelWidth, GetString(KELA_DUNGEON_OTHER_ACHIEVEMENTS), FONT_BODY, Colors.COLOR_OFF_WHITE)
		PlaceText(panel, 0, y, labelWidth - 12, CountText(done, #extra), FONT_BODY, CountColor(done, #extra), TEXT_ALIGN_RIGHT)
		local stripX = labelWidth + 10
		local perRow = math.max(1, math.floor((width - stripX + ICON_GAP) / (SMALL_ICON_SIZE + ICON_GAP)))
		for index, achievement in ipairs(extra) do
			local column = (index - 1) % perRow
			local row = math.floor((index - 1) / perRow)
			PlaceIcon(panel, stripX + column * (SMALL_ICON_SIZE + ICON_GAP), y + row * (SMALL_ICON_SIZE + ICON_GAP),
				SMALL_ICON_SIZE, achievement.icon, achievement.done)
		end
		local rows = math.ceil(#extra / perRow)
		y = y + rows * (SMALL_ICON_SIZE + ICON_GAP)
	end
	return y
end

---------------------------------------------------------------------------------------------------
-- The block
---------------------------------------------------------------------------------------------------

local function Render(panel, info, status, level)
	ResetPools(panel)
	local width = panel:GetWidth()
	local y = 0
	y = StatusStrip(panel, y, width, status)
	y = StylePages(panel, y, width, info, level)
	y = MonsterSet(panel, y, width, info, level)
	y = ArmorSets(panel, y, width, info, level)
	y = Achievements(panel, y, width, info, level)
	panel:SetHeight(y)
	return y
end

-- Whether the block ends above the bottom of the quadrant (the keybind strip sits below it).
local function Fits(panel)
	local bottom = panel:GetBottom()
	if not bottom or bottom <= 0 then
		return true -- not laid out yet; nothing to measure
	end
	return bottom <= GuiRoot:GetHeight() + ZO_GAMEPAD_QUADRANT_BOTTOM_OFFSET
end

local function GetPanel(finder)
	local panel = panels[finder]
	if panel then
		return panel
	end
	local description = finder.descriptionLabel
	if not description then
		return nil
	end
	panelCount = panelCount + 1
	panel = WINDOW_MANAGER:CreateControl("KelaDungeonInfoPanel" .. panelCount, description:GetParent(), CT_CONTROL)
	panel:SetWidth(ZO_GAMEPAD_QUADRANT_2_3_CONTAINER_WIDTH)
	panel:SetHeight(1)
	panel:SetAnchor(TOPLEFT, description, BOTTOMLEFT, 0, PANEL_TOP_GAP)
	panel.labels, panel.textures, panel.dividers = {}, {}, {}
	panel.labelsUsed, panel.texturesUsed, panel.dividersUsed = 0, 0, 0
	panel.finder = finder
	panels[finder] = panel
	return panel
end

-- Shows the block for a finder row. status = { pledge = { ready, text }, skillPoint = { done } }.
function DungeonPanel.Show(finder, zoneId, status)
	local panel = GetPanel(finder)
	if not panel then
		return
	end
	local info = KelaPadUI.DungeonInfo and KelaPadUI.DungeonInfo.Get(zoneId)
	if not info then
		DungeonPanel.Hide(finder)
		return
	end
	finder.descriptionLabel:SetFont(FONT_DESCRIPTION)
	panel.descriptionShrunk = true
	panel:SetHidden(false)
	for level = 0, MAX_COMPACT_LEVEL do
		Render(panel, info, status, level)
		if Fits(panel) then
			break
		end
	end
end

function DungeonPanel.Hide(finder)
	local panel = panels[finder]
	if not panel then
		return
	end
	panel:SetHidden(true)
	if panel.descriptionShrunk then
		finder.descriptionLabel:SetFont(FONT_DESCRIPTION_DEFAULT)
		panel.descriptionShrunk = false
	end
end
