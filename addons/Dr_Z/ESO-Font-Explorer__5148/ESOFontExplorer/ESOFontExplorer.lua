--** ESO Font Explorer - v1.0.1 **--

--** NameSpace **--
ESOFontExplorer = {}
local EFE = ESOFontExplorer
local state = {
	rows = {},
	buttons = {},
	category = 1,
}

--** Change only the preview size, keeping the original typeface and effects
local function PreviewFont(fontName)
	if state.saved.originalSizes then
		return fontName
	end
	local face, _, effects = _G[fontName]:GetFontInfo()
	return string.format("%s|%d|%s", face, state.saved.fontSize, effects)
end

--** Build the copyable font string for a Font Faces preview.
local function FaceFont(fontName)
	local font = string.format("%s|%d", fontName, state.saved.faceSize)
	if state.saved.faceStyle ~= FONT_STYLE_NORMAL then
		font = font .. "|" .. GetFontStyleString(state.saved.faceStyle)
	end
	return font
end

--** Work around for the "|sh" and "|s" for EditBox visual
-- example: $(GAMEPAD_MEDIUM_FONT_LATIN)|20|shadow
-- shows up as: $(GAMEPAD_MEDIUM_FONT_LATIN)|20adow
local function EscapePipes(text)
	return (text:gsub("|", "||"))
end

--** Row Building for Catagroy's Viewing Display
local function CreateRow(index)
	local row = WINDOW_MANAGER:CreateControl(nil, state.scrollChild, CT_CONTROL)
	row:SetWidth(780)
	row.name = WINDOW_MANAGER:CreateControlFromVirtual(nil, row, "ZO_DefaultEdit")
	row.name:SetFont("ZoFontGameBold")
	row.name:SetColor(0.3, 0.65, 1, 1)
	row.name:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
	row.name:SetHeight(24)
	row.name:SetSelectAllOnFocus(true)
	row.name:SetCopyEnabled(true)
	row.name:SetSelectionColor(0, 0, 0, 0)
	row.displayLabel = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
	row.displayLabel:SetFont("ZoFontGameBold")
	row.displayLabel:SetColor(0.3, 0.65, 1, 1)
	row.displayLabel:SetAnchor(TOPLEFT, row.name, TOPLEFT, 0, 2)
	row.displayLabel:SetHeight(24)
	row.copyHighlight = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
	row.copyHighlight:SetColor(0.3, 0.65, 1, 0.5)
	row.copyHighlight:SetDrawLayer(DL_BACKGROUND)
	row.copyHighlight:SetAnchor(TOPLEFT, row.displayLabel, TOPLEFT, -2, 0)
	row.copyHighlight:SetHidden(true)
	row.name:SetHandler("OnFocusGained", function(control)
		control:SetAlpha(0)
		control:SetText(row.fontName)
		control:SelectAll()
		row.displayLabel:SetHidden(false)
		ZO_Tooltips_ShowTextTooltip(row.name, TOP, "Copy to Clipboard")
		row.copyHighlight:SetDimensions(row.displayLabel:GetTextWidth() + 4, 24)
		row.copyHighlight:SetHidden(false)
	end)
	row.name:SetHandler("OnFocusLost", function(control)
		row.copyHighlight:SetHidden(true)
		ZO_Tooltips_HideTextTooltip()
		control:SetText(row.fontName)
		control:SetCursorPosition(0)
		control:SetAlpha(0)
		row.displayLabel:SetText(EscapePipes(row.fontName))
		row.displayLabel:SetHidden(false)
	end)
	row.sizeLabel = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
	row.sizeLabel:SetFont("ZoFontGameBold")
	row.sizeLabel:SetColor(0.3, 0.65, 1, 1)
	row.sizeLabel:SetAnchor(LEFT, row.name, RIGHT, 8, 0)
	row.sample = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
	row.sample:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 30)
	row.sample:SetWidth(780)
	row.sample:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	row.divider = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
	row.divider:SetColor(0.35, 0.35, 0.35, 0.6)
	row.divider:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, 0)
	row.divider:SetDimensions(780, 1)
	state.rows[index] = row
	return row
end

--** Update Previews of selected Category's Font names, Sizes, Colors, and Sample text
local function RefreshPreviews()
	local category = EFE.fontCategories[state.category]
	local offset = 0
	for index, fontName in ipairs(category.fonts) do
		local row = state.rows[index] or CreateRow(index)
		row:SetHidden(false)
		row:ClearAnchors()
		row:SetAnchor(TOPLEFT, state.scrollChild, TOPLEFT, 0, offset)
		local size
		local preview
		if category.faces then
			size = state.saved.faceSize
			preview = FaceFont(fontName)
		else
			local _, originalSize = _G[fontName]:GetFontInfo()
			size = state.saved.originalSizes and originalSize or state.saved.fontSize
			preview = PreviewFont(fontName)
		end
		local displayName = category.faces and preview or fontName
		row.name:LoseFocus()
		row.fontName = displayName
		if category.faces then
			row.name:SetWidth(780)
		else
			row.name:SetWidth(row.sizeLabel:GetStringWidth(displayName) + 24)
		end
		row.name:SetText(displayName)
		row.name:SetCursorPosition(0)
		row.name:SetAlpha(0)
		row.displayLabel:SetText(EscapePipes(displayName))
		row.displayLabel:SetHidden(false)
		row.sizeLabel:SetText(string.format("(%d)", size))
		row.sizeLabel:SetHidden(category.faces == true)
		row.sample:SetFont(preview)
		row.sample:SetStyleColor(unpack(state.saved.styleColor))
		row.sample:SetColor(unpack(state.saved.color))
		row.sample:SetModifyTextType(not category.faces and state.saved.allCaps and MODIFY_TEXT_TYPE_UPPERCASE or MODIFY_TEXT_TYPE_NONE)
		row.sample:SetText(state.saved.sampleText)
		local height = math.max(row.sample:GetTextHeight(), size)
		row.sample:SetHeight(height)
		row:SetHeight(height + 48)
		offset = offset + height + 60
	end
	for index = #category.fonts + 1, #state.rows do
		state.rows[index].name:LoseFocus()
		state.rows[index]:SetHidden(true)
	end
	state.scrollChild:SetHeight(offset)
	ZO_Scroll_UpdateScrollBar(state.list)
	state.window:GetNamedChild("Count"):SetText(#category.fonts .. " fonts")
end

--** Disable Input size until "Original Font Size" is set to FALSE
local function UpdateSizeInput()
	local enabled = EFE.fontCategories[state.category].faces or not state.saved.originalSizes
	state.sizeEdit:SetMouseEnabled(enabled)
	state.sizeEdit:SetEditEnabled(enabled)
	state.sizeEdit:SetAlpha(enabled and 1 or 0.45)
	if not enabled then
		state.sizeEdit:LoseFocus()
	end
end

--** Swap the lower controls only while viewing Font Faces.
local function UpdateCategoryControls()
	local faces = EFE.fontCategories[state.category].faces == true
	state.original:SetHidden(faces)
	state.allCaps:SetHidden(faces)
	for _, name in ipairs({"StyleLabel", "StyleChoice", "FaceControlsBorder"}) do
		state.window:GetNamedChild(name):SetHidden(not faces)
	end
	local label = state.window:GetNamedChild("SizeLabel")
	local box = state.window:GetNamedChild("SizeBox")
	label:ClearAnchors()
	box:ClearAnchors()
	if faces then
		label:SetAnchor(BOTTOMLEFT, state.window, BOTTOMLEFT, 640, -104)
		box:SetAnchor(BOTTOMLEFT, state.window, BOTTOMLEFT, 724, -100)
	else
		label:SetAnchor(BOTTOMLEFT, state.window, BOTTOMLEFT, 630, -59)
		box:SetAnchor(BOTTOMLEFT, state.window, BOTTOMLEFT, 720, -55)
	end
	local styleColorLabel = state.window:GetNamedChild("StyleColorLabel")
	local styleColorButton = state.window:GetNamedChild("StyleColor")
	styleColorLabel:ClearAnchors()
	styleColorButton:ClearAnchors()
	styleColorLabel:SetAnchor(BOTTOMLEFT, state.window, BOTTOMLEFT, faces and 640 or 788, -59)
	styleColorButton:SetAnchor(BOTTOMLEFT, state.window, BOTTOMLEFT, faces and 740 or 888, -56)
	state.sizeEdit:SetText(tostring(faces and state.saved.faceSize or state.saved.fontSize))
	UpdateSizeInput()
end

--** Each Category has their own pages of Font Styles
local function SelectCategory(index)
	state.sizeEdit:LoseFocus()
	state.category = index
	UpdateCategoryControls()
	for buttonIndex, button in ipairs(state.buttons) do
		local title = EFE.fontCategories[buttonIndex].name
		if buttonIndex == index then
			title = "|cFFA64D" .. title .. "|r"
		end
		button:SetText(title)
	end
	RefreshPreviews()
	ZO_Scroll_ResetToTop(state.list)
end

--** Allowed Custom Font sizes: 8 to 72 -- Invalid input restores last saved size
local function CommitSize()
	local size = tonumber(state.sizeEdit:GetText())
	if size then
		local key = EFE.fontCategories[state.category].faces and "faceSize" or "fontSize"
		state.saved[key] = zo_clamp(math.floor(size), 8, 72)
	end
	local currentSize = EFE.fontCategories[state.category].faces and state.saved.faceSize or state.saved.fontSize
	state.sizeEdit:SetText(tostring(currentSize))
	RefreshPreviews()
end

--** Use ESO's Color Picker to change the Sample Text colors
function EFE.ChooseColor()
	local function ColorSelected(r, g, b)
		state.saved.color = {r, g, b, 1}
		state.window:GetNamedChild("Swatch"):SetColor(r, g, b, 1)
		RefreshPreviews()
	end
	local r, g, b = unpack(state.saved.color)
	COLOR_PICKER:Show(ColorSelected, r, g, b)
end

--** Change Style Colors for Outlines or Shadows for Font Face previews.
function EFE.ChooseStyleColor()
	local function ColorSelected(r, g, b)
		state.saved.styleColor = {r, g, b, 1}
		state.window:GetNamedChild("StyleSwatch"):SetColor(r, g, b, 1)
		RefreshPreviews()
	end
	local r, g, b = unpack(state.saved.styleColor)
	COLOR_PICKER:Show(ColorSelected, r, g, b)
end

--** Use ESO's Font Style names when building preview strings.
local function InitializeStyles()
	local styles = {
		{"Normal", FONT_STYLE_NORMAL},
		{"Outline", FONT_STYLE_OUTLINE},
		{"Outline + Shadow", FONT_STYLE_OUTLINE_SHADOW},
		{"Outline + Thick Shadow", FONT_STYLE_OUTLINE_SHADOW_THICK},
		{"Thick Outline", FONT_STYLE_OUTLINE_THICK},
		{"Shadow", FONT_STYLE_SHADOW},
		{"Soft Shadow Thick", FONT_STYLE_SOFT_SHADOW_THICK},
		{"Soft Shadow Thin", FONT_STYLE_SOFT_SHADOW_THIN},
	}
	state.styleCombo = ZO_ComboBox_ObjectFromContainer(state.window:GetNamedChild("StyleChoice"))
	state.styleCombo:SetSortsItems(false)
	local selectedIndex = 1
	for index, style in ipairs(styles) do
		local entry = state.styleCombo:CreateItemEntry(style[1], function()
			state.saved.faceStyle = style[2]
			RefreshPreviews()
		end)
		state.styleCombo:AddItem(entry)
		if style[2] == state.saved.faceStyle then
			selectedIndex = index
		end
	end
	state.styleCombo:SelectItemByIndex(selectedIndex)
	state.window:GetNamedChild("FaceControlsBorder"):SetEdgeColor(0.3, 0.65, 1, 1)
	state.window:GetNamedChild("FaceControlsBorder"):SetCenterColor(0, 0, 0, 0)
	state.window:GetNamedChild("StyleSwatch"):SetColor(unpack(state.saved.styleColor))
end

--** Change only the background behind the Scrolling Font Examples.
local function ApplyBackground(background)
	state.saved.backgroundId = background.id
	state.background = background
	local customColor = background.kind == "default" and state.saved.backgroundColors.default or nil
	local color = customColor or background.color or {1, 1, 1, 1}
	state.window:GetNamedChild("BGSwatch"):SetColor(unpack(color))
	state.window:GetNamedChild("BGSwatchLine"):SetHidden(background.kind == "solid" or (background.kind == "default" and customColor ~= nil))
	state.backgroundPathText = background.texture or "No .dds file for this background"
	state.backgroundPath:SetText(state.backgroundPathText)
	state.backgroundColor:SetHidden(background.kind == "none" or (background.kind == "default" and not customColor))
	state.backgroundImage:SetHidden(background.kind ~= "texture")
	local transparent = background.kind == "none"
	state.window:GetNamedChild("Background"):SetCenterColor(1, 1, 1, transparent and 0 or 1)
	state.window:GetNamedChild("BackgroundMungeOverlay"):SetHidden(transparent)
	for _, side in ipairs({"Top", "Bottom", "Left", "Right"}) do
		state.window:GetNamedChild("PreviewSurround" .. side):SetHidden(not transparent)
	end
	if background.kind == "solid" or background.kind == "default" then
		state.backgroundColor:SetColor(unpack(color))
	elseif background.kind == "texture" then
		state.backgroundColor:SetColor(0, 0, 0, 1)
		state.backgroundImage:SetColor(unpack(color))
		state.backgroundImage:SetTexture(background.texture)
		if background.tileSize then
			state.backgroundImage:SetTextureCoords(0, 780 / background.tileSize, 0, 470 / background.tileSize)
		elseif background.coords then
			state.backgroundImage:SetTextureCoords(unpack(background.coords))
		else
			state.backgroundImage:SetTextureCoords(0, 1, 0, 1)
		end
	end
end

--** Clear Preview BG Color
function EFE.ClearBGColor()
	state.saved.backgroundColors.default = nil
	state.backgroundCombo:SelectItemByIndex(1)
	state.clearBGColorButton:SetHidden(true)
	ZO_Tooltips_HideTextTooltip()
	ZO_Dialogs_ReleaseDialog("COLOR_PICKER")
end

--** Switch Background Texture to Default before applying BG Colors
function EFE.ChooseBGColor()
	local background = state.background
	local color = state.saved.backgroundColors.default or background.color or {1, 1, 1, 1}
	local function ColorSelected(r, g, b)
		state.saved.backgroundColors.default = {r, g, b, 1}
		state.backgroundCombo:SelectItemByIndex(1)
	end
	state.backgroundColorCallback = ColorSelected
	COLOR_PICKER:Show(ColorSelected, color[1], color[2], color[3])
end

--** Build Background dropdown menu from BGCatalog.lua file
local function InitializeBackgrounds()
	state.clearBGColorButton = state.window:GetNamedChild("ClearBGColor")
	state.clearBGColorButton:SetParent(COLOR_PICKER.control)
	state.clearBGColorButton:ClearAnchors()
	state.clearBGColorButton:SetAnchor(RIGHT, COLOR_PICKER.control:GetNamedChild("Accept"), LEFT, -82, 0)
	ZO_PostHook(COLOR_PICKER, "Show", function(_, callback)
		state.clearBGColorButton:SetHidden(callback ~= state.backgroundColorCallback)
	end)
	state.backgroundPath = state.window:GetNamedChild("BackgroundPathEdit")
	state.backgroundPath:SetSelectAllOnFocus(true)
	state.backgroundPath:SetHandler("OnFocusLost", function(control)
		control:SetText(state.backgroundPathText)
	end)
	state.backgroundColor = state.window:GetNamedChild("PreviewBackgroundColor")
	state.backgroundImage = state.window:GetNamedChild("PreviewBackgroundImage")
	state.backgroundCombo = ZO_ComboBox_ObjectFromContainer(state.window:GetNamedChild("BackgroundChoice"))
	state.backgroundCombo:SetSortsItems(false)
	local selectedIndex = 1
	for index, background in ipairs(EFE.backgrounds) do
		local entry = state.backgroundCombo:CreateItemEntry(background.name, function()
			ApplyBackground(background)
		end)
		state.backgroundCombo:AddItem(entry)
		if background.id == state.saved.backgroundId then
			selectedIndex = index
		end
	end
	state.backgroundCombo:SelectItemByIndex(selectedIndex)
end

--** Restore All settings to Default
function EFE.ResetPreview()
	state.saved.sampleText = "ESO Font Explorer"
	state.saved.color = {1, 1, 1, 1}
	state.saved.fontSize = 20
	state.saved.faceSize = 20
	state.saved.faceStyle = FONT_STYLE_NORMAL
	state.saved.styleColor = {0, 0, 0, 1}
	state.saved.originalSizes = true
	state.saved.allCaps = false
	state.saved.backgroundColors = {}
	state.sampleEdit:SetText(state.saved.sampleText)
	state.sizeEdit:SetText("20")
	ZO_CheckButton_SetCheckState(state.original, true)
	ZO_CheckButton_SetCheckState(state.allCaps, false)
	state.backgroundCombo:SelectItemByIndex(1)
	state.styleCombo:SelectItemByIndex(1)
	state.window:GetNamedChild("StyleSwatch"):SetColor(0, 0, 0, 1)
	state.window:GetNamedChild("Swatch"):SetColor(1, 1, 1, 1)
	UpdateSizeInput()
	RefreshPreviews()
	ZO_Scroll_ResetToTop(state.list)
end

--** Remember window position
function EFE.SavePosition()
	state.saved.position = {left = state.window:GetLeft(), top = state.window:GetTop()}
end

function EFE.CloseWindow()
	for _, row in ipairs(state.rows) do
		row.name:LoseFocus()
	end
	state.backgroundPath:LoseFocus()
	state.sampleEdit:LoseFocus()
	state.sizeEdit:LoseFocus()
	SCENE_MANAGER:HideTopLevel(state.window)
end

--** Keep the window visible on smaller resulutions and UI scales
local function FitWindow()
	state.window:SetScale(math.min(1, (GuiRoot:GetWidth() - 32) / 1100, (GuiRoot:GetHeight() - 32) / 740))
end

function EFE.ToggleWindow()
	FitWindow()
	SCENE_MANAGER:ToggleTopLevel(state.window)
end

local function Initialize(_, addonName)
	if addonName ~= "ESOFontExplorer" then
		return
	end
	EVENT_MANAGER:UnregisterForEvent("ESOFontExplorer", EVENT_ADD_ON_LOADED)
	state.saved = ZO_SavedVars:NewAccountWide("ESOFontExplorerVars", 1, GetWorldName(), {
		sampleText = "ESO Font Explorer",
		fontSize = 20,
		faceSize = 20,
		faceStyle = FONT_STYLE_NORMAL,
		styleColor = {0, 0, 0, 1},
		originalSizes = true,
		allCaps = false,
		backgroundId = "default",
		backgroundColors = {},
		color = {1, 1, 1, 1},
		position = false,
	})
	state.window = ESOFontExplorerWindow
	state.list = state.window:GetNamedChild("List")
	state.scrollChild = state.list:GetNamedChild("ScrollChild")
	state.scrollChild:SetResizeToFitDescendents(false)
	state.scrollChild:SetWidth(780)
	state.sampleEdit = state.window:GetNamedChild("SampleBoxEdit")
	state.sizeEdit = state.window:GetNamedChild("SizeBoxEdit")
	state.original = state.window:GetNamedChild("Original")
	state.allCaps = state.window:GetNamedChild("AllCaps")
	InitializeBackgrounds()
	FitWindow()
	if state.saved.position then
		state.window:ClearAnchors()
		state.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, state.saved.position.left, state.saved.position.top)
	end
	SCENE_MANAGER:RegisterTopLevel(state.window, true)
	local categories = state.window:GetNamedChild("Categories")
	for index, category in ipairs(EFE.fontCategories) do
		local button = WINDOW_MANAGER:CreateControlFromVirtual(nil, categories, "ZO_DefaultButton")
		button:SetAnchor(TOPLEFT, categories, TOPLEFT, 0, (index - 1) * 53)
		button:SetDimensions(220, 42)
		button:SetFont("ZoFontGameBold")
		button:SetText(category.name)
		button:SetHandler("OnClicked", function()
			SelectCategory(index)
		end)
		state.buttons[index] = button
	end
	state.sampleEdit:SetText(state.saved.sampleText)
	state.sampleEdit:SetHandler("OnTextChanged", function(control)
		state.saved.sampleText = control:GetText()
		RefreshPreviews()
	end)
	state.sizeEdit:SetText(tostring(state.saved.fontSize))
	state.sizeEdit:SetHandler("OnFocusLost", CommitSize)
	ZO_CheckButton_SetLabelText(state.original, "Original Font Sizes")
	ZO_CheckButton_SetCheckState(state.original, state.saved.originalSizes)
	ZO_CheckButton_SetToggleFunction(state.original, function(_, checked)
		state.saved.originalSizes = checked
		UpdateSizeInput()
		RefreshPreviews()
	end)
	state.allCaps:ClearAnchors()
	state.allCaps:SetAnchor(LEFT, state.original.label, RIGHT, 24, 0)
	ZO_CheckButton_SetLabelText(state.allCaps, "ALL CAPS")
	ZO_CheckButton_SetCheckState(state.allCaps, state.saved.allCaps)
	ZO_CheckButton_SetToggleFunction(state.allCaps, function(_, checked)
		state.saved.allCaps = checked
		RefreshPreviews()
	end)
	state.window:GetNamedChild("Swatch"):SetColor(unpack(state.saved.color))
	InitializeStyles()
	SelectCategory(1)
	SLASH_COMMANDS["/esofonts"] = EFE.ToggleWindow
	ZO_CreateStringId("SI_BINDING_NAME_ESO_FONT_EXPLORER_TOGGLE", "Open / Close ESO Font Explorer")
end

EVENT_MANAGER:RegisterForEvent("ESOFontExplorer", EVENT_ADD_ON_LOADED, Initialize)
