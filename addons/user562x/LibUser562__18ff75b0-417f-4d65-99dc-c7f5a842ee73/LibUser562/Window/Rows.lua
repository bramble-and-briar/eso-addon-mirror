local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local TRACK_CENTER = P.TRACK_CENTER
local DISABLED_ALPHA = P.DISABLED_ALPHA
local SLIDER_TRACK_W = P.SLIDER_TRACK_W
local HORIZONTAL = P.HORIZONTAL
local ACCENT = P.ACCENT
local VALUE_ON = P.VALUE_ON
local VALUE_OFF = P.VALUE_OFF
local LINE_COLOR = P.LINE_COLOR
local BOX_COLOR = P.BOX_COLOR
local TEXT_FOCUSED = P.TEXT_FOCUSED
local VALUE_RIGHT = P.VALUE_RIGHT
local VALUE_PAD = P.VALUE_PAD
local NAME_MIN_WIDTH = P.NAME_MIN_WIDTH
local LIST_WIDTH = P.LIST_WIDTH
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
local VALUE_CORNER = P.VALUE_CORNER
local SetBoxColors = P.SetBoxColors
local ApplyRowBackdrop = P.ApplyRowBackdrop

--------------------------------------------------
-- Rows
--------------------------------------------------
local NAME_LEFT     = 24
local ICON_GAP      = 14
local PART_GAP      = 14
local BOX_MAX_WIDTH = 420
local SWATCH_WIDTH  = 96
local LINE_GAP      = 18

local function RowParts(control)
    local parts = control.libParts
    if parts then return parts end
    local box = control:GetNamedChild("Box")
    local track = control:GetNamedChild("Track")
    parts = {
        bg      = control:GetNamedChild("Bg"),
        bar     = control:GetNamedChild("Bar"),
        icon    = control:GetNamedChild("RowIcon"),
        name    = control:GetNamedChild("Label"),
        line    = control:GetNamedChild("Line"),
        chevron = control:GetNamedChild("Chevron"),
        left    = control:GetNamedChild("Left"),
        right   = control:GetNamedChild("Right"),
        box     = box,
        text    = box:GetNamedChild("Text"),
        track   = track,
        fill    = track:GetNamedChild("Fill"),
        swatch  = control:GetNamedChild("Swatch"),
        preview = control:GetNamedChild("Preview"),
    }
    parts.track:SetCenterColor(TRACK_CENTER[1], TRACK_CENTER[2], TRACK_CENTER[3], TRACK_CENTER[4])
    parts.track:SetEdgeColor(0, 0, 0, 0)
    parts.fill:SetEdgeColor(0, 0, 0, 0)
    parts.bar:SetEdgeColor(0, 0, 0, 0)
    parts.line:SetEdgeColor(0, 0, 0, 0)
    parts.line:SetCenterColor(LINE_COLOR[1], LINE_COLOR[2], LINE_COLOR[3], LINE_COLOR[4])
    parts.swatch:SetEdgeColor(1, 1, 1, 0.9)
    control:SetWidth(LIST_WIDTH)
    control.libParts = parts
    return parts
end

local function HideValueParts(parts)
    parts.left:SetHidden(true)
    parts.right:SetHidden(true)
    parts.box:SetHidden(true)
    parts.track:SetHidden(true)
    parts.swatch:SetHidden(true)
    parts.preview:SetHidden(true)
    parts.chevron:SetHidden(true)
    parts.line:SetHidden(true)
end

local function ValueColor(data, focused)
    if data.libOnOff == true then return VALUE_ON end
    if data.libOnOff == false then return VALUE_OFF end
    return TEXT_FOCUSED
end

local function ShowBox(parts, text, data, focused)
    local label = parts.text
    label:SetWidth(BOX_MAX_WIDTH)
    label:SetText(text or "")
    local width = math.ceil(label:GetTextWidth() or 0) + 4
    if width > BOX_MAX_WIDTH then width = BOX_MAX_WIDTH end
    if width < 1 then width = 1 end
    label:SetWidth(width)
    local c = ValueColor(data, focused)
    label:SetColor(c[1], c[2], c[3], c[4])
    local boxW = width + VALUE_PAD * 2
    parts.box:SetWidth(boxW)
    SetBoxColors(parts.box, VALUE_CORNER, BOX_COLOR[1], BOX_COLOR[2], BOX_COLOR[3], BOX_COLOR[4], 0, 0, 0, 0)
    parts.box:SetHidden(false)
    return boxW
end

local function PlaceAt(control, parent, right, width)
    control:ClearAnchors()
    control:SetAnchor(RIGHT, parent, RIGHT, -right, 0)
    return right + width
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
    data.libOnOff = nil

    if kind == "toggle" then
        local on = GetValue(opt) == true
        data.libText = ToggleText(opt, on)
        data.libOnOff = on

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

local function SetupHeader(control, parts, data)
    local font = S.fonts.header
    if font and control.libHeaderFont ~= font then
        control.libHeaderFont = font
        control.libFont = nil
        parts.name:SetFont(font)
    end
    ApplyRowBackdrop(parts.bg, false, false, ACCENT)
    parts.bar:SetHidden(true)
    parts.icon:SetHidden(true)
    parts.name:ClearAnchors()
    parts.name:SetAnchor(BOTTOMLEFT, control, BOTTOMLEFT, NAME_LEFT, -4)
    control.libNameAnchored = nil
    parts.name:SetWidth(LIST_WIDTH - NAME_LEFT * 2)
    parts.name:SetText(data.libName)
    local width = math.ceil(parts.name:GetTextWidth() or 0) + 2
    if width > LIST_WIDTH - NAME_LEFT * 2 then width = LIST_WIDTH - NAME_LEFT * 2 end
    parts.name:SetWidth(width)
    parts.name:SetHeight(control:GetHeight())
    parts.name:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
    parts.name:SetColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    local lineLeft = NAME_LEFT + width + LINE_GAP
    if lineLeft < LIST_WIDTH - 40 then
        parts.line:ClearAnchors()
        parts.line:SetAnchor(BOTTOMLEFT, control, BOTTOMLEFT, lineLeft, -math.floor(control:GetHeight() * 0.3))
        parts.line:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -10, -math.floor(control:GetHeight() * 0.3))
        parts.line:SetHeight(2)
        parts.line:SetHidden(false)
    end
end

local function SettingRowSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    RowCache(data)
    local parts = RowParts(control)
    local opt = data.libOption
    local kind = opt.type
    local disabled = IsDisabled(opt)
    local focused = selected and active

    HideValueParts(parts)
    control:SetAlpha(disabled and DISABLED_ALPHA or 1)

    if kind == "header" then
        SetupHeader(control, parts, data)
        return
    end

    local rowFont = S.fonts.row
    if rowFont and control.libFont ~= rowFont then
        control.libFont = rowFont
        control.libHeaderFont = nil
        parts.name:SetFont(rowFont)
        parts.text:SetFont(S.fonts.value or rowFont)
    end
    parts.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    parts.name:SetHeight(control:GetHeight())
    local boxH = S.boxHeight or 44
    if parts.box.libH ~= boxH then
        parts.box.libH = boxH
        parts.box:SetHeight(boxH)
        parts.text:SetHeight(boxH)
        parts.swatch:SetHeight(boxH - 8)
    end

    ApplyRowBackdrop(parts.bg, selected, active, ACCENT)
    if focused then
        parts.bar:SetCenterColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        parts.bar:SetHeight(math.floor(control:GetHeight() * 0.6))
        parts.bar:SetHidden(false)
    else
        parts.bar:SetHidden(true)
    end

    local iconTexture = data.libIcon
    local hasIcon = iconTexture ~= nil
    local iconSize = S.rowIconSize or 38
    if control.libIconShown ~= hasIcon or not control.libNameAnchored or parts.icon.libSize ~= iconSize then
        control.libIconShown = hasIcon
        control.libNameAnchored = true
        parts.icon.libSize = iconSize
        parts.icon:SetDimensions(iconSize, iconSize)
        parts.name:ClearAnchors()
        if hasIcon then
            parts.icon:ClearAnchors()
            parts.icon:SetAnchor(LEFT, control, LEFT, NAME_LEFT, 0)
            parts.name:SetAnchor(LEFT, parts.icon, RIGHT, ICON_GAP, 0)
        else
            parts.name:SetAnchor(LEFT, control, LEFT, NAME_LEFT, 0)
        end
    end
    if iconTexture then
        parts.icon:SetTexture(iconTexture)
        parts.icon:SetHidden(false)
    else
        parts.icon:SetHidden(true)
    end

    local showArrows = focused and HORIZONTAL[kind] and not disabled and not IsChooseToggle(opt)
    parts.right:SetHidden(not showArrows)

    local used = 0
    local right = VALUE_RIGHT

    if kind == "slider" then
        local boxW = ShowBox(parts, data.libText, data, focused)
        right = PlaceAt(parts.box, control, right, boxW) + PART_GAP
        local width = math.floor(SLIDER_TRACK_W * (data.libPct or 0) + 0.5)
        parts.fill:SetCenterColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        parts.fill:SetWidth(width > 0 and width or 1)
        parts.fill:SetHidden(width <= 0)
        right = PlaceAt(parts.track, control, right, SLIDER_TRACK_W)
        parts.track:SetHidden(false)
        used = right

    elseif kind == "colorpicker" then
        parts.swatch:SetCenterColor(data.libR or 1, data.libG or 1, data.libB or 1, 1)
        parts.swatch:SetWidth(SWATCH_WIDTH)
        used = PlaceAt(parts.swatch, control, right, SWATCH_WIDTH)
        parts.swatch:SetHidden(false)

    elseif kind == "iconpicker" then
        if data.libTexture then
            parts.preview:SetTexture(data.libTexture)
            used = PlaceAt(parts.preview, control, right, 48)
            parts.preview:SetHidden(false)
        end

    elseif kind == "stylecolor" then
        local boxW = ShowBox(parts, data.libText, data, focused)
        used = PlaceAt(parts.box, control, right, boxW)
        if data.libCustom then
            parts.swatch:SetCenterColor(data.libR or 1, data.libG or 1, data.libB or 1, 1)
            parts.swatch:SetWidth(70)
            used = PlaceAt(parts.swatch, control, used + PART_GAP, 70)
            parts.swatch:SetHidden(false)
        end

    elseif kind == "submenu" then
        parts.chevron:SetHidden(false)
        used = 60

    elseif data.libText then
        local boxW = ShowBox(parts, data.libText, data, focused)
        used = PlaceAt(parts.box, control, right, boxW)
    end

    if showArrows and used > 0 then
        parts.left:ClearAnchors()
        parts.left:SetAnchor(RIGHT, control, RIGHT, -(used + 6), 0)
        parts.left:SetHidden(false)
        used = used + 32
    end

    local nameLeft = NAME_LEFT + (hasIcon and (iconSize + ICON_GAP) or 0)
    local nameWidth = LIST_WIDTH - nameLeft - used - PART_GAP
    if used == 0 then nameWidth = LIST_WIDTH - nameLeft - NAME_LEFT end
    if nameWidth < NAME_MIN_WIDTH then nameWidth = NAME_MIN_WIDTH end
    parts.name:SetWidth(nameWidth)
    parts.name:SetText(data.libName)
    SetLabelColor(parts.name, focused)
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.RowParts = RowParts
P.RowCache = RowCache
P.SettingRowSetup = SettingRowSetup
