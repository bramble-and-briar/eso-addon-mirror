local this = LibTimsUtilities

local iconPicker = {}
local categories = this.IconPickerCategories
local icons = {}
local seen = {}
for _, category in ipairs(categories) do
    for _, path in ipairs(category.icons) do
        if not seen[path] then
            seen[path] = true
            icons[#icons + 1] = path
        end
    end
end

local iconButtons = {}
local categoryButtons = {}
local headings = {}
local activeSelection
local white = { 1, 1, 1, 1 }
local columns, tileSize, tileGap = 7, 48, 6
local window = LibTimsUtilities_IconPickerWindow
local cursorLock = LibTimsUtilities_IconPickerCursorLock
-- While this invisible window is shown, the game keeps the cursor on, also after the colour window closes.
-- It doesn't lock cursor mode, as the game would then ignore Escape and the cursor key.
SCENE_MANAGER:RegisterTopLevel(cursorLock, false)
local categoryContainer = window:GetNamedChild("Categories")
local scrollContainer = window:GetNamedChild("ScrollContainer")
local scrollChild = scrollContainer:GetNamedChild("ScrollChild")
local colorButton = window:GetNamedChild("BtnColor")
local colorSwatch = window:GetNamedChild("ColorSwatch")
local previewIcon = window:GetNamedChild("PreviewIcon")
local previewText = window:GetNamedChild("PreviewText")
local confirmButton = window:GetNamedChild("BtnConfirm")

local iconBounds = this.IconTextureBounds
local visualBounds = {
    ["buttons/unpinned_normal.dds"] = { 8, 8, 28, 36 },
    ["currency/currency_inspiration_64.dds"] = { 12, 4, 47, 59 },
    ["unitframes/groupicon_leader.dds"] = { 4, 8, 52, 52 },
    ["worldmap/selectedquesthighlight.dds"] = { 15, 18, 51, 50 },
}

function iconPicker.SetSummaryTexture(control, path)
    control:SetTexture(path)
    local relativePath = path:lower():match("^/?esoui/art/(.+)$")
    local bounds = visualBounds[relativePath] or iconBounds[relativePath]
    if not bounds then
        control:SetTextureCoords(0, 1, 0, 1)
        return
    end
    local size = math.max(bounds[3] - bounds[1], bounds[4] - bounds[2]) / 64
    local x = math.max(0, math.min(1 - size, (bounds[1] + bounds[3]) / 128 - size / 2))
    local y = math.max(0, math.min(1 - size, (bounds[2] + bounds[4]) / 128 - size / 2))
    control:SetTextureCoords(x, x + size, y, y + size)
end

local function CopyColor(color)
    if color == nil then return nil end
    return { color[1], color[2], color[3], color[4] }
end

local function DisplayColor()
    return activeSelection.color or white
end

local function UpdateColorDisplay()
    local color = DisplayColor()
    colorSwatch:SetColor(color[1], color[2], color[3], color[4])
    previewIcon:SetColor(color[1], color[2], color[3], color[4])
    for _, button in ipairs(iconButtons) do
        local texture = button:GetNamedChild("Icon")
        texture:SetColor(color[1], color[2], color[3], color[4])
        button:GetNamedChild("Selection"):SetHidden(activeSelection.icon == nil
            or button.iconPath:lower() ~= activeSelection.icon:lower())
    end
end

local function UpdatePreview()
    if activeSelection.icon then
        iconPicker.SetSummaryTexture(previewIcon, activeSelection.icon)
        previewIcon:SetHidden(false)
        previewText:SetText(activeSelection.icon)
    else
        previewIcon:SetHidden(true)
        previewText:SetText("Select an icon")
    end
    confirmButton:SetEnabled(activeSelection.icon ~= nil)
    UpdateColorDisplay()
end

local function SelectIcon(path)
    activeSelection.icon = path
    UpdatePreview()
end

local function ShowCategory(selected)
    for index, button in ipairs(categoryButtons) do
        button:GetNamedChild("Selection"):SetHidden(index ~= selected)
    end

    local buttonIndex, headingIndex, offset = 0, 0, 0
    for index, category in ipairs(categories) do
        if selected == 1 or selected == index + 1 then
            if selected == 1 then
                headingIndex = headingIndex + 1
                local heading = headings[headingIndex]
                if not heading then
                    heading = CreateControlFromVirtual("LibTimsUtilities_IconPickerHeading",
                        scrollChild, "LibTimsUtilities_IconPickerHeading_Template", headingIndex)
                    headings[headingIndex] = heading
                end
                heading:ClearAnchors()
                heading:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, offset)
                heading:SetDimensions(columns * (tileSize + tileGap), 26)
                heading:SetText(category.name)
                heading:SetHidden(false)
                offset = offset + 26
            end
            for iconIndex, path in ipairs(category.icons) do
                buttonIndex = buttonIndex + 1
                local button = iconButtons[buttonIndex]
                if not button then
                    button = CreateControlFromVirtual("LibTimsUtilities_IconPickerIcon",
                        scrollChild, "LibTimsUtilities_IconPickerIconButton_Template", buttonIndex)
                    iconButtons[buttonIndex] = button
                end
                local column = (iconIndex - 1) % columns
                local row = math.floor((iconIndex - 1) / columns)
                button:ClearAnchors()
                button:SetAnchor(TOPLEFT, scrollChild, TOPLEFT,
                    column * (tileSize + tileGap), offset + row * (tileSize + tileGap))
                button.iconPath = path
                button:GetNamedChild("Icon"):SetTexture(path)
                button:SetHandler("OnClicked", function() SelectIcon(path) end)
                button:SetHidden(false)
            end
            offset = offset + math.ceil(#category.icons / columns) * (tileSize + tileGap)
        end
    end
    for index = buttonIndex + 1, #iconButtons do iconButtons[index]:SetHidden(true) end
    for index = headingIndex + 1, #headings do headings[index]:SetHidden(true) end
    scrollChild:SetWidth(columns * (tileSize + tileGap))
    scrollChild:SetHeight(offset)
    ZO_Scroll_UpdateScrollBar(scrollContainer)
    ZO_Scroll_ResetToTop(scrollContainer)
    UpdateColorDisplay()
end

local function CreateCategoryButtons()
    for index = 1, #categories + 1 do
        local button = categoryButtons[index]
        if not button then
            button = CreateControlFromVirtual("LibTimsUtilities_IconPickerCategory",
                categoryContainer, "LibTimsUtilities_IconPickerCategoryButton_Template", index)
            categoryButtons[index] = button
        end
        local selected = index
        button:ClearAnchors()
        button:SetAnchor(TOPLEFT, categoryContainer, TOPLEFT, 0, (index - 1) * 34)
        button:SetText(index == 1 and "All" or categories[index - 1].name)
        button:SetHandler("OnClicked", function() ShowCategory(selected) end)
    end
end

local function OpenColorPicker()
    local selection = activeSelection
    local color = DisplayColor()
    COLOR_PICKER:Show(function(r, g, b, a)
        if activeSelection ~= selection then return end
        selection.color = { r, g, b, a }
        UpdatePreview()
    end, color[1], color[2], color[3], color[4], "Select Icon Color")
end

function iconPicker.GetIcons()
    local copy = {}
    for index, path in ipairs(icons) do
        copy[index] = path
    end
    return copy
end

function iconPicker.Open(anchorControl, title, initialIcon, initialColor, onConfirm, onCancel)
    assert(activeSelection == nil, "The icon picker is already open")
    assert(anchorControl ~= nil and type(anchorControl.GetLeft) == "function"
        and type(anchorControl.GetTop) == "function", "The icon picker requires a positioned anchor control")
    local left, top = anchorControl:GetLeft(), anchorControl:GetTop()
    assert(type(left) == "number" and type(top) == "number"
        and left == left and top == top and math.abs(left) < math.huge and math.abs(top) < math.huge,
        "The icon picker requires a positioned anchor control")
    assert(type(title) == "string" and title:match("%S"), "The icon picker requires a title")
    assert(initialIcon == nil or type(initialIcon) == "string" and initialIcon ~= "",
        "The initial icon must be a non-empty texture path or nil")
    assert(initialColor == nil or type(initialColor) == "table", "The initial color must be an RGBA array or nil")
    assert(type(onConfirm) == "function", "The icon picker requires a confirmation callback")
    assert(onCancel == nil or type(onCancel) == "function", "The cancellation callback must be a function or nil")

    if initialColor then
        assert(#initialColor == 4, "The initial color must contain four RGBA components")
        for index = 1, 4 do
            local component = initialColor[index]
            assert(type(component) == "number" and component == component
                and component >= 0 and component <= 1, "RGBA components must be finite values between 0 and 1")
        end
    end

    activeSelection = {
        icon = initialIcon,
        color = CopyColor(initialColor),
        onConfirm = onConfirm,
        onCancel = onCancel,
    }

    CreateCategoryButtons()
    ShowCategory(1)
    UpdatePreview()
    window:GetNamedChild("Title"):SetText(title)
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
    window:SetHidden(false)
    SCENE_MANAGER:ShowTopLevel(cursorLock)
    window:BringWindowToTop()
end

function iconPicker.IsOpen()
    return activeSelection ~= nil
end

function iconPicker.Confirm()
    assert(activeSelection ~= nil, "The icon picker is not open")
    assert(activeSelection.icon ~= nil, "Select an icon before confirming")

    local selection = activeSelection
    activeSelection = nil
    window:SetHidden(true)
    SCENE_MANAGER:HideTopLevel(cursorLock)
    selection.onConfirm(selection.icon, CopyColor(selection.color))
end

function iconPicker.Cancel()
    if activeSelection == nil then return end

    local selection = activeSelection
    activeSelection = nil
    window:SetHidden(true)
    SCENE_MANAGER:HideTopLevel(cursorLock)
    if selection.onCancel then
        selection.onCancel()
    end
end

colorButton:SetHandler("OnClicked", OpenColorPicker)
window:GetNamedChild("BtnResetColor"):SetHandler("OnClicked", function()
    assert(activeSelection ~= nil, "The icon picker is not open")
    activeSelection.color = nil
    UpdatePreview()
end)
confirmButton:SetHandler("OnClicked", iconPicker.Confirm)
window:GetNamedChild("BtnCancel"):SetHandler("OnClicked", iconPicker.Cancel)
window:GetNamedChild("BtnCancelBottom"):SetHandler("OnClicked", iconPicker.Cancel)
window:SetHandler("OnHide", iconPicker.Cancel)
cursorLock:SetHandler("OnHide", iconPicker.Cancel)

this.IconPicker = iconPicker
