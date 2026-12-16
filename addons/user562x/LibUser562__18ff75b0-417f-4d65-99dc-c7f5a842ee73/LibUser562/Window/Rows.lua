local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local TRACK_CENTER = P.TRACK_CENTER
local DISABLED_ALPHA = P.DISABLED_ALPHA
local NAME_WIDTH = P.NAME_WIDTH
local NAME_WIDTH_WIDE = P.NAME_WIDTH_WIDE
local SLIDER_TRACK_W = P.SLIDER_TRACK_W
local HORIZONTAL = P.HORIZONTAL
local SWATCH_ROW_OFFSET = P.SWATCH_ROW_OFFSET
local ACCENT = P.ACCENT
local POINTER_INSET = P.POINTER_INSET
local POINTER_INDENT = P.POINTER_INDENT
local POINTER_SPACE = P.POINTER_SPACE
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local IsDisabled = P.IsDisabled
local GetValue = P.GetValue
local GetChoices = P.GetChoices
local ChoiceName = P.ChoiceName
local FindChoiceIndex = P.FindChoiceIndex
local GetStyleColor = P.GetStyleColor
local ToggleText = P.ToggleText
local IsChooseToggle = P.IsChooseToggle
local ChecklistText = P.ChecklistText
local SliderNumberText = P.SliderNumberText
local SetLabelColor = P.SetLabelColor
local ROW_CORNER = P.ROW_CORNER
local SetBoxColors = P.SetBoxColors
local ApplyRowBackdrop = P.ApplyRowBackdrop

--------------------------------------------------
-- Rows
--------------------------------------------------
local function RowParts(control)
    local parts = control.libParts
    if parts then return parts end
    local area = control:GetNamedChild("Value")
    local track = area:GetNamedChild("Track")
    parts = {
        bg      = control:GetNamedChild("Bg"),
        icon    = control:GetNamedChild("RowIcon"),
        name    = control:GetNamedChild("Label"),
        chevron = control:GetNamedChild("Chevron"),
        left    = area:GetNamedChild("Left"),
        right   = area:GetNamedChild("Right"),
        text    = area:GetNamedChild("Text"),
        track   = track,
        fill    = track:GetNamedChild("Fill"),
        number  = area:GetNamedChild("Number"),
        swatch  = area:GetNamedChild("Swatch"),
        preview = area:GetNamedChild("Preview"),
    }
    parts.track:SetCenterColor(TRACK_CENTER[1], TRACK_CENTER[2], TRACK_CENTER[3], TRACK_CENTER[4])
    parts.track:SetEdgeColor(0, 0, 0, 0)
    parts.fill:SetEdgeColor(0, 0, 0, 0)
    parts.swatch:SetEdgeColor(1, 1, 1, 0.9)
    control.libParts = parts
    return parts
end

local function HideValueParts(parts)
    parts.left:SetHidden(true)
    parts.right:SetHidden(true)
    parts.text:SetHidden(true)
    parts.track:SetHidden(true)
    parts.number:SetHidden(true)
    parts.swatch:SetHidden(true)
    parts.preview:SetHidden(true)
    parts.chevron:SetHidden(true)
end

local function ShowValueText(parts, text, focused)
    parts.text:SetText(text or "")
    SetLabelColor(parts.text, focused)
    parts.text:SetHidden(false)
end

local function RowCache(data)
    if data.libVersion == S.valueVersion then return end
    local opt = data.libOption
    local kind = opt.type
    data.libVersion = S.valueVersion
    data.libName = ResolveText(opt.name)
    if opt.namePrefix ~= nil then
        data.libName = ResolveText(Resolve(opt.namePrefix, opt)) .. data.libName
    end
    data.libIcon = kind == "submenu" and Resolve(opt.icon) or nil
    data.libText = nil
    data.libPct = nil
    data.libTexture = nil
    data.libDetails = nil
    data.libCustom = nil

    if kind == "toggle" then
        data.libText = ToggleText(opt, GetValue(opt) == true)

    elseif kind == "slider" then
        local min, max = opt.min or 0, opt.max or 100
        local value = tonumber(GetValue(opt)) or min
        local pct = 0
        if max > min then pct = (value - min) / (max - min) end
        if pct < 0 then pct = 0 end
        if pct > 1 then pct = 1 end
        data.libPct = pct
        data.libText = SliderNumberText(opt, value)

    elseif kind == "dropdown" or kind == "selector" or kind == "stylecolor" then
        local value = GetValue(opt)
        local index = FindChoiceIndex(opt, value)
        local choices = GetChoices(opt)
        data.libText = index and ChoiceName(choices[index]) or ResolveText(value)
        if kind == "stylecolor" and value == opt.customValue then
            data.libCustom = true
            data.libR, data.libG, data.libB = GetStyleColor(opt)
        end

    elseif kind == "checklist" then
        data.libText = ChecklistText(opt)

    elseif kind == "editbox" then
        data.libText = ResolveText(GetValue(opt))

    elseif kind == "colorpicker" then
        local r, g, b = GetValue(opt)
        data.libR, data.libG, data.libB = r or 1, g or 1, b or 1

    elseif kind == "iconpicker" then
        local choices = GetChoices(opt)
        local texture = choices[tonumber(GetValue(opt)) or 1]
        if type(texture) == "string" and texture ~= "" then data.libTexture = texture end
    end
end

local function SettingRowSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    RowCache(data)
    local parts = RowParts(control)
    local rowFont = S.fonts.row
    if rowFont and control.libFont ~= rowFont then
        control.libFont = rowFont
        parts.name:SetFont(rowFont)
        parts.text:SetFont(rowFont)
        parts.number:SetFont(rowFont)
    end
    local opt = data.libOption
    local kind = opt.type
    local disabled = IsDisabled(opt)
    local focused = selected and active

    ApplyRowBackdrop(parts.bg, selected, active, ACCENT)
    control:SetAlpha(disabled and DISABLED_ALPHA or 1)

    local iconTexture = data.libIcon
    local hasIcon = iconTexture ~= nil
    local indent = focused and POINTER_INDENT or 0
    if control.libIconShown ~= hasIcon or control.libIndent ~= indent then
        control.libIconShown = hasIcon
        control.libIndent = indent
        parts.name:ClearAnchors()
        if hasIcon then
            parts.icon:ClearAnchors()
            parts.icon:SetAnchor(LEFT, control, LEFT, 14 + indent, 0)
            parts.name:SetAnchor(LEFT, parts.icon, RIGHT, 14, 0)
        else
            parts.name:SetAnchor(LEFT, control, LEFT, 20 + indent, 0)
        end
    end
    if iconTexture then
        parts.icon:SetTexture(iconTexture)
        parts.icon:SetHidden(false)
    else
        parts.icon:SetHidden(true)
    end
    local wide = kind == "submenu" or kind == "button" or kind == "header"
    parts.name:SetWidth((wide and NAME_WIDTH_WIDE or NAME_WIDTH) - indent)
    parts.name:SetText(data.libName)
    SetLabelColor(parts.name, focused)

    HideValueParts(parts)

    if kind == "header" then
        SetBoxColors(parts.bg, ROW_CORNER, 0, 0, 0, 0, 0, 0, 0, 0)
        parts.name:SetColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        return
    end

    local swatchRight = kind == "stylecolor"
    if control.libSwatchRight ~= swatchRight then
        control.libSwatchRight = swatchRight
        parts.swatch:ClearAnchors()
        if swatchRight then
            parts.swatch:SetAnchor(RIGHT, parts.swatch:GetParent(), RIGHT, SWATCH_ROW_OFFSET, 0)
        else
            parts.swatch:SetAnchor(CENTER, parts.swatch:GetParent(), CENTER, 0, 0)
        end
    end

    local showArrows = focused and HORIZONTAL[kind] and not disabled and not IsChooseToggle(opt)
    parts.left:SetHidden(not showArrows)
    parts.right:SetHidden(not showArrows)

    if kind == "slider" then
        local width = math.floor(SLIDER_TRACK_W * (data.libPct or 0) + 0.5)
        parts.fill:SetCenterColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        parts.fill:SetWidth(width > 0 and width or 1)
        parts.fill:SetHidden(width <= 0)
        parts.track:SetHidden(false)
        parts.number:SetText(data.libText or "")
        SetLabelColor(parts.number, focused)
        parts.number:SetHidden(false)

    elseif kind == "colorpicker" then
        parts.swatch:SetCenterColor(data.libR or 1, data.libG or 1, data.libB or 1, 1)
        parts.swatch:SetHidden(false)

    elseif kind == "iconpicker" then
        if data.libTexture then
            parts.preview:SetTexture(data.libTexture)
            parts.preview:SetHidden(false)
        end

    elseif kind == "stylecolor" then
        ShowValueText(parts, data.libText, focused)
        if data.libCustom then
            parts.swatch:SetCenterColor(data.libR or 1, data.libG or 1, data.libB or 1, 1)
            parts.swatch:SetHidden(false)
        end

    elseif kind == "submenu" then
        parts.chevron:SetHidden(false)

    elseif data.libText then
        ShowValueText(parts, data.libText, focused)
    end
end

local CATEGORY_ROW_WIDTH  = 353
local CATEGORY_ICON_SIZE  = 38
local CATEGORY_ICON_GAP   = 12
local CATEGORY_LABEL_MAX  = 279

local function CenterCategoryRow(control, parts, hasIcon, pointed)
    local reserve = pointed and POINTER_SPACE or 0
    local iconSpace = hasIcon and (CATEGORY_ICON_SIZE + CATEGORY_ICON_GAP) or 0
    local maxWidth = CATEGORY_LABEL_MAX
    if pointed then
        maxWidth = math.min(maxWidth, CATEGORY_ROW_WIDTH - reserve - POINTER_INSET - iconSpace)
    end
    parts.label:SetWidth(CATEGORY_LABEL_MAX)
    local width = math.ceil(parts.label:GetTextWidth() or 0) + 2
    if width > maxWidth then width = maxWidth end
    if width < 1 then width = 1 end
    local total = width + iconSpace
    local startX = reserve + math.floor((CATEGORY_ROW_WIDTH - reserve - total) / 2 + 0.5)
    if control.libStartX == startX and control.libLabelW == width and control.libHasIcon == hasIcon then
        parts.label:SetWidth(width)
        return
    end
    control.libStartX, control.libLabelW, control.libHasIcon = startX, width, hasIcon
    parts.label:SetWidth(width)
    parts.label:ClearAnchors()
    if hasIcon then
        parts.icon:ClearAnchors()
        parts.icon:SetAnchor(LEFT, control, LEFT, startX, 0)
        parts.label:SetAnchor(LEFT, parts.icon, RIGHT, CATEGORY_ICON_GAP, 0)
    else
        parts.label:SetAnchor(LEFT, control, LEFT, startX, 0)
    end
end

local function CategoryParts(control)
    local parts = control.libParts
    if parts then return parts end
    parts = {
        bg    = control:GetNamedChild("Bg"),
        icon  = control:GetNamedChild("RowIcon"),
        label = control:GetNamedChild("Label"),
    }
    control.libParts = parts
    return parts
end

local function CategoryRowSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    local parts = CategoryParts(control)
    local bg, icon, label = parts.bg, parts.icon, parts.label
    local opt = data.libOption
    local rowFont = S.fonts.row
    if rowFont and control.libFont ~= rowFont then
        control.libFont = rowFont
        label:SetFont(rowFont)
    end

    ApplyRowBackdrop(bg, selected, active, ACCENT)
    control:SetAlpha(IsDisabled(opt) and DISABLED_ALPHA or 1)

    local texture = Resolve(opt.icon)
    local hasIcon = type(texture) == "string" and texture ~= ""
    if hasIcon then
        icon:SetTexture(texture)
        icon:SetHidden(false)
    else
        icon:SetHidden(true)
    end

    label:SetText(ResolveText(opt.name))
    SetLabelColor(label, selected and active)
    CenterCategoryRow(control, parts, hasIcon, selected and active)
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.RowParts = RowParts
P.RowCache = RowCache
P.SettingRowSetup = SettingRowSetup
P.CategoryParts = CategoryParts
P.CategoryRowSetup = CategoryRowSetup
