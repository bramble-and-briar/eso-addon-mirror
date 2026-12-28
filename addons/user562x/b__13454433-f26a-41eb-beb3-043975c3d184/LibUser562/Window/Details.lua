local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local PANE_SETTINGS = P.PANE_SETTINGS
local VALUE_ON = P.VALUE_ON
local VALUE_OFF = P.VALUE_OFF
local CHECKED_ICON = P.CHECKED_ICON
local UNCHECKED_ICON = P.UNCHECKED_ICON
local DETAILS_WIDTH = P.DETAILS_WIDTH
local DETAILS_ICON_SIZE = P.DETAILS_ICON_SIZE
local SAMPLE_ICON_MIN = P.SAMPLE_ICON_MIN
local ACCENT = P.ACCENT
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local GetChoices = P.GetChoices
local ChoiceValue = P.ChoiceValue
local ChoiceName = P.ChoiceName
local SelectedSet = P.SelectedSet
local LiftWindow = P.LiftWindow
local ColorHex = P.ColorHex
local SetReleasable = P.SetReleasable
local RowCache = P.RowCache
local HideItemTip = P.HideItemTip
local ShowItemTip = P.ShowItemTip

--------------------------------------------------
-- Details Scroll
--------------------------------------------------
local function BodyScroll()
    if S.bodyScroll ~= nil then return S.bodyScroll or nil end
    S.bodyScroll = false
    if not (ZO_ScrollTooltip_Gamepad and ZO_TOOLTIP_STYLES and WINDOW_MANAGER) then return nil end
    local pane = LibUser562_WindowRootFrameDetails
    local ok, control = pcall(function()
        return WINDOW_MANAGER:CreateControlFromVirtual("LibUser562_WindowBodyScroll", pane, "ZO_ScrollTooltip_Gamepad")
    end)
    if not (ok and control) then return nil end
    local initOk = pcall(function() ZO_ScrollTooltip_Gamepad:Initialize(control, ZO_TOOLTIP_STYLES, "tooltip") end)
    if not initOk then
        control:SetHidden(true)
        return nil
    end
    control:SetWidth(DETAILS_WIDTH)
    local body = LibUser562_WindowRootFrameDetailsBody
    body:SetParent(control.scrollChild)
    body:ClearAnchors()
    body:SetAnchor(TOPLEFT, control.scrollChild, TOPLEFT, 0, 0)
    body:SetWidth(DETAILS_WIDTH)
    local indicator = control.scrollIndicator or control:GetNamedChild("ScrollIndicator")
    if indicator then
        indicator:ClearAnchors()
        indicator:SetAnchor(CENTER, pane, RIGHT, 0, 0)
        if indicator.SetDrawLayer and DL_OVERLAY then indicator:SetDrawLayer(DL_OVERLAY) end
    end
    S.bodyScroll = control
    return control
end

local function AnchorBody(anchorTo, hasDefault)
    local scroll = BodyScroll()
    local body = LibUser562_WindowRootFrameDetailsBody
    if not scroll then
        if body.libAnchor ~= anchorTo then
            body.libAnchor = anchorTo
            body:ClearAnchors()
            body:SetAnchor(TOP, anchorTo, BOTTOM, 0, 18)
        end
        return
    end
    if scroll.libAnchor ~= anchorTo or scroll.libDefault ~= hasDefault then
        scroll.libAnchor = anchorTo
        scroll.libDefault = hasDefault
        scroll:ClearAnchors()
        scroll:SetAnchor(TOP, anchorTo, BOTTOM, 0, 18)
        if hasDefault then
            scroll:SetAnchor(BOTTOM, LibUser562_WindowRootFrameDetailsDefaultLine, TOP, 0, -14)
        else
            scroll:SetAnchor(BOTTOM, LibUser562_WindowRootFrameDetails, BOTTOM, 0, -20)
        end
    end
end

local DEFAULT_PATTERN = "|c" .. tostring(L.TIP_GOOD_HEX or "7FD16B") .. "(Default[^|]*)|r"

local function SplitDefault(text)
    local found
    local rest = text:gsub(DEFAULT_PATTERN, function(line)
        if found then return nil end
        found = line
        return ""
    end, 1)
    if not found then
        rest = text:gsub("|c" .. string.lower(tostring(L.TIP_GOOD_HEX or "7FD16B")) .. "(Default[^|]*)|r", function(line)
            found = line
            return ""
        end, 1)
    end
    if not found then return text, nil end
    rest = rest:gsub("\n[ \t]*\n[ \t]*\n+", "\n\n")
    rest = rest:gsub("^%s+", ""):gsub("%s+$", "")
    return rest, found
end

local function ShowDefault(line)
    local label = LibUser562_WindowRootFrameDetailsDefault
    local divider = LibUser562_WindowRootFrameDetailsDefaultLine
    if line then
        label:SetText(line)
        label:SetHidden(false)
        divider:SetHidden(false)
    else
        label:SetText("")
        label:SetHidden(true)
        divider:SetHidden(true)
    end
end

local NOW_KINDS = { toggle = true, slider = true, dropdown = true, selector = true, editbox = true, stylecolor = true }

local function ShowNow(data, opt)
    local label = LibUser562_WindowRootFrameDetailsNow
    local text = data and data.libText
    if not (opt and NOW_KINDS[opt.type] and type(text) == "string" and text ~= "") then
        label:SetText("")
        label:SetHidden(true)
        S.nowBox:SetHidden(true)
        return false
    end
    local color
    if data.libOnOff == true then color = VALUE_ON elseif data.libOnOff == false then color = VALUE_OFF end
    if color then text = "|c" .. ColorHex(color) .. text .. "|r" end
    label:SetText("Now: " .. text)
    label:SetHidden(false)
    S.nowBox:SetDimensions((label:GetTextWidth() or 0) + 32, (label:GetTextHeight() or 0) + 10)
    S.nowBox:SetHidden(false)
    return true
end

local function SetBodyScrollHidden(hidden)
    local scroll = S.bodyScroll
    if scroll then scroll:SetHidden(hidden) end
end

local function ResetBodyScroll(opt)
    local scroll = S.bodyScroll
    if not scroll or S.bodyScrollOption == opt then return end
    S.bodyScrollOption = opt
    pcall(scroll.ResetToTop, scroll)
end

local CHECKLIST_DETAILS_MAX = 12

local function ChecklistDetails(opt)
    local set = SelectedSet(opt)
    local choices = GetChoices(opt)
    local long = #choices > CHECKLIST_DETAILS_MAX
    local lines = {}
    for i = 1, #choices do
        local checked = set[ChoiceValue(choices[i])] == true
        if not long or checked then
            lines[#lines + 1] = zo_iconTextFormat(checked and CHECKED_ICON or UNCHECKED_ICON, 28, 28, ChoiceName(choices[i]))
        end
    end
    if long then
        if #lines == 0 then return "Nothing picked." end
        if #lines > CHECKLIST_DETAILS_MAX then
            local more = #lines - (CHECKLIST_DETAILS_MAX - 1)
            for i = #lines, CHECKLIST_DETAILS_MAX, -1 do lines[i] = nil end
            lines[#lines + 1] = "+ " .. more .. " more"
        end
    end
    return table.concat(lines, "\n")
end

local function ShowSampleIcon(preview, texture, size, alpha, r, g, b)
    if type(texture) ~= "string" or texture == "" then return false end
    size = tonumber(size) or DETAILS_ICON_SIZE
    if size > DETAILS_ICON_SIZE then size = DETAILS_ICON_SIZE end
    if size < SAMPLE_ICON_MIN then size = SAMPLE_ICON_MIN end
    preview:SetTexture(texture)
    preview:SetDimensions(size, size)
    preview:SetAlpha(tonumber(alpha) or 1)
    preview:SetColor(r or 1, g or 1, b or 1, 1)
    preview:SetHidden(false)
    return true
end

local BAR_FONT  = "EsoUI/Common/Fonts/FTN57.otf|18|outline"
local BAR_WIDTH = 380

local VBAR_FONT     = "EsoUI/Common/Fonts/FTN57.otf|18|outline"
local VBAR_ROTATION = -ZO_PI / 2
local VBAR_ICON     = 40
local VBAR_THICK    = 18
local VBAR_LEN      = 340
local VBAR_GAP      = 0
local VBAR_STEP     = 17
local VBAR_SPACE    = 8
local VBAR_PAD      = 4

local function BarParts()
    local parts = S.barParts
    if parts then return parts end
    local bar = LibUser562_WindowRootFrameDetailsBar
    parts = {
        bar   = bar,
        icon  = bar:GetNamedChild("Icon"),
        bg    = bar:GetNamedChild("Bg"),
        fill  = bar:GetNamedChild("Fill"),
        left  = bar:GetNamedChild("Left"),
        right = bar:GetNamedChild("Right"),
    }
    parts.bg:SetCenterColor(0.1, 0.1, 0.1, 0.9)
    parts.bg:SetEdgeColor(0, 0, 0, 1)
    parts.fill:SetMinMax(0, 100)
    parts.left:SetFont(BAR_FONT)
    parts.right:SetFont(BAR_FONT)
    parts.left:SetColor(1, 1, 1, 1)
    parts.right:SetColor(1, 1, 1, 1)
    SetReleasable(parts.icon)
    if BAR_WIDTH > DETAILS_WIDTH then bar:SetScale(DETAILS_WIDTH / BAR_WIDTH) end
    S.barParts = parts
    return parts
end

local function VerticalBarParts()
    local parts = S.vbarParts
    if parts then return parts end
    local holder = LibUser562_WindowRootFrameDetailsBarHolder
    local wm = WINDOW_MANAGER
    parts = { holder = holder, top = {}, bottom = {} }

    parts.icon = wm:CreateControl(nil, holder, CT_TEXTURE)
    parts.icon:SetDimensions(VBAR_ICON, VBAR_ICON)
    parts.icon:SetAnchor(TOP, holder, TOP, 0, 0)
    SetReleasable(parts.icon)

    parts.bg = wm:CreateControl(nil, holder, CT_BACKDROP)
    parts.bg:SetDimensions(VBAR_THICK, VBAR_LEN)
    parts.bg:SetAnchor(TOP, holder, TOP, 0, VBAR_ICON + VBAR_GAP)
    parts.bg:SetCenterColor(0.1, 0.1, 0.1, 0.9)
    parts.bg:SetEdgeColor(0, 0, 0, 1)
    parts.bg:SetDrawLevel(1)

    parts.fill = wm:CreateControl(nil, holder, CT_STATUSBAR)
    parts.fill:SetDimensions(VBAR_LEN - 2, VBAR_THICK - 2)
    parts.fill:SetAnchor(CENTER, parts.bg, CENTER, 0, 0)
    parts.fill:SetMinMax(0, 100)
    parts.fill:SetTransformNormalizedOriginPoint(0.5, 0.5)
    parts.fill:SetTransformRotationZ(VBAR_ROTATION)
    parts.fill:SetDrawLevel(2)

    S.vbarParts = parts
    return parts
end

local function StackChars(parts, pool, text, fromBottom)
    local chars, offsets, height = {}, {}, 0
    for ch in tostring(text or ""):gmatch(".") do
        chars[#chars + 1] = ch
        if ch == " " then
            height = height + VBAR_SPACE
        else
            offsets[#chars] = height
            height = height + VBAR_STEP
        end
    end
    local used = 0
    for i = 1, #chars do
        local top = offsets[i]
        if top then
            used = used + 1
            local label = pool[used]
            if not label then
                label = WINDOW_MANAGER:CreateControl(nil, parts.holder, CT_LABEL)
                label:SetFont(VBAR_FONT)
                label:SetColor(1, 1, 1, 1)
                label:SetDimensions(VBAR_THICK + 8, VBAR_STEP + 4)
                label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
                label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                label:SetDrawLevel(3)
                pool[used] = label
            end
            label:SetText(chars[i])
            label:ClearAnchors()
            local centerY = top + math.floor(VBAR_STEP / 2)
            if fromBottom then
                label:SetAnchor(CENTER, parts.bg, BOTTOM, 0, centerY - VBAR_PAD - height)
            else
                label:SetAnchor(CENTER, parts.bg, TOP, 0, centerY + VBAR_PAD)
            end
            label:SetHidden(false)
        end
    end
    for i = used + 1, #pool do
        pool[i]:SetHidden(true)
    end
end

local function ShowSampleBar(vertical, icon, ir, ig, ib, pct, leftText, rightText, br, bg, bb)
    pct = tonumber(pct) or 0
    if pct < 0 then pct = 0 elseif pct > 100 then pct = 100 end
    local hasIcon = type(icon) == "string" and icon ~= ""

    if vertical then
        if S.barParts then S.barParts.bar:SetHidden(true) end
        local parts = VerticalBarParts()
        if hasIcon then
            parts.icon:SetTexture(icon)
            parts.icon:SetColor(ir or 1, ig or 1, ib or 1, 1)
            parts.icon:SetHidden(false)
        else
            parts.icon:SetHidden(true)
        end
        parts.fill:SetValue(pct)
        parts.fill:SetColor(br or 1, bg or 1, bb or 1, 1)
        StackChars(parts, parts.top, leftText, false)
        StackChars(parts, parts.bottom, rightText, true)
        parts.holder:SetHidden(false)
        return parts.holder
    end

    if S.vbarParts then S.vbarParts.holder:SetHidden(true) end
    local parts = BarParts()
    if hasIcon then
        parts.icon:SetTexture(icon)
        parts.icon:SetColor(ir or 1, ig or 1, ib or 1, 1)
        parts.icon:SetHidden(false)
    else
        parts.icon:SetHidden(true)
    end
    parts.fill:SetValue(pct)
    parts.fill:SetColor(br or 1, bg or 1, bb or 1, 1)
    parts.left:SetText(leftText or "")
    parts.right:SetText(rightText or "")
    parts.bar:SetHidden(false)
    return parts.bar
end

local function HideSampleBar()
    if S.barParts then S.barParts.bar:SetHidden(true) end
    if S.vbarParts then S.vbarParts.holder:SetHidden(true) end
    if S.wheelParts then S.wheelParts.holder:SetHidden(true) end
end

--------------------------------------------------
-- Sample Wheel
--------------------------------------------------
local WHEEL_SIZE     = 230
local WHEEL_RADIUS   = 86
local WHEEL_CENTER   = 96
local WHEEL_MAX      = 16
local WHEEL_FONT     = "EsoUI/Common/Fonts/FTN57.otf|20|outline"
local WHEEL_LEVEL    = 3
local WHEEL_NAME     = "LibUser562_WindowRootFrameDetailsWheel"

local function WheelLabel(parent, anchor)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(WHEEL_FONT)
    label:SetColor(1, 1, 1, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchor(CENTER, anchor, CENTER, 0, 0)
    label:SetDrawLevel(WHEEL_LEVEL + 6)
    return label
end

local function WheelParts()
    local parts = S.wheelParts
    if parts then return parts end
    local holder = WINDOW_MANAGER:CreateControl(WHEEL_NAME, LibUser562_WindowRootFrameDetails, CT_CONTROL)
    holder:SetDimensions(WHEEL_SIZE, WHEEL_SIZE)
    holder:SetHidden(true)
    parts = { holder = holder, slots = {} }

    local ring = L:CreateRoundBox(WHEEL_NAME .. "Ring", holder, WHEEL_LEVEL)
    ring.control:SetAnchorFill(holder)
    ring:SetCorner(WHEEL_SIZE / 2)
    ring:SetFillColor(0.04, 0.04, 0.05, 0.9)
    ring:SetEdgeColor(0.35, 0.36, 0.4, 1)

    local center = L:CreateRoundBox(WHEEL_NAME .. "Center", holder, WHEEL_LEVEL + 2)
    center.control:SetDimensions(WHEEL_CENTER, WHEEL_CENTER)
    center.control:SetAnchor(CENTER, holder, CENTER, 0, 0)
    center:SetCorner(WHEEL_CENTER / 2)
    center:SetFillColor(0.08, 0.09, 0.1, 1)
    center:SetEdgeColor(0.35, 0.36, 0.4, 1)
    parts.center = WheelLabel(holder, center.control)

    for i = 1, WHEEL_MAX do
        local box = L:CreateRoundBox(WHEEL_NAME .. "Slot" .. i, holder, WHEEL_LEVEL + 4)
        parts.slots[i] = { box = box, label = WheelLabel(holder, box.control) }
    end
    S.wheelParts = parts
    return parts
end

local function ShowSampleWheel(anchorTo, count, selected)
    count = math.floor(tonumber(count) or 0)
    if count < 1 then return anchorTo end
    if count > WHEEL_MAX then count = WHEEL_MAX end
    selected = tonumber(selected)
    local parts = WheelParts()
    local holder = parts.holder
    local arc = 2 * math.pi / count
    local start = (count == 2 and math.pi / 2 or 0) + arc
    local size = count > 12 and 26 or (count > 8 and 30 or 36)
    for i = 1, WHEEL_MAX do
        local slot = parts.slots[i]
        local control = slot.box.control
        if i <= count then
            local game = L.WheelGamePosition and L:WheelGamePosition(i, count) or i
            local angle = start + (game - 1) * arc
            control:ClearAnchors()
            control:SetAnchor(CENTER, holder, CENTER, math.sin(angle) * WHEEL_RADIUS, math.cos(angle) * WHEEL_RADIUS)
            control:SetDimensions(size, size)
            slot.box:SetCorner(size / 2)
            if i == selected then
                slot.box:SetFillColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
                slot.box:SetEdgeColor(1, 1, 1, 1)
            else
                slot.box:SetFillColor(0.17, 0.18, 0.2, 1)
                slot.box:SetEdgeColor(0.35, 0.36, 0.4, 1)
            end
            slot.label:SetText(i)
            slot.box:SetHidden(false)
            slot.label:SetHidden(false)
        else
            slot.box:SetHidden(true)
            slot.label:SetHidden(true)
        end
    end
    if selected and selected >= 1 and selected <= count then
        parts.center:SetText("Slot " .. selected)
        parts.center:SetColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    else
        parts.center:SetText(count .. (count == 1 and " Slot" or " Slots"))
        parts.center:SetColor(1, 1, 1, 1)
    end
    holder:ClearAnchors()
    holder:SetAnchor(TOP, anchorTo, BOTTOM, 0, 18)
    holder:SetHidden(false)
    return holder
end

local function ShowSample(label, anchorTo, text, font, r, g, b)
    if type(text) ~= "string" or text == "" then return false end
    label:SetScale(1)
    label:SetFont(font or "ZoFontGamepad34")
    label:SetText(text)
    label:SetColor(r or 1, g or 1, b or 1, 1)
    label:ClearAnchors()
    label:SetAnchor(TOP, anchorTo, BOTTOM, 0, 18)
    local width = label:GetTextWidth()
    if width and width > DETAILS_WIDTH then
        label:SetScale(DETAILS_WIDTH / width)
    end
    label:SetHidden(false)
    return true
end

function S.RefreshDetails()
    local data = S.settingsList and S.settingsList:GetSelectedData()
    local opt = data and data.libOption
    if opt == S.detailsOption and opt ~= nil then return end
    S.detailsOption = opt

    local nameLabel = LibUser562_WindowRootFrameDetailsName
    local body = LibUser562_WindowRootFrameDetailsBody
    local preview = LibUser562_WindowRootFrameDetailsPreview
    local swatch = LibUser562_WindowRootFrameDetailsSwatch
    local sample = LibUser562_WindowRootFrameDetailsSample
    local number = LibUser562_WindowRootFrameDetailsNumber

    preview:SetHidden(true)
    swatch:SetHidden(true)
    sample:SetHidden(true)
    HideSampleBar()
    nameLabel:SetColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)

    if not opt then
        HideItemTip()
        nameLabel:SetText("")
        body:SetText("")
        number:SetHidden(true)
        ShowNow(nil, nil)
        ShowDefault(nil)
        return
    end

    RowCache(data)
    local itemLink = Resolve(opt.itemLink, opt)
    if type(itemLink) == "string" and itemLink ~= "" then
        SetBodyScrollHidden(true)
        if ShowItemTip(itemLink, ResolveText(Resolve(opt.itemHeader, opt))) then
            nameLabel:SetText("")
            body:SetText("")
            number:SetHidden(true)
            ShowNow(nil, nil)
            ShowDefault(nil)
            S.bodyScrollOption = nil
            return
        end
    end
    HideItemTip()
    SetBodyScrollHidden(false)

    number:SetHidden(true)
    if opt.detailsNumber ~= nil then
        nameLabel:SetText("|cFFFFFF" .. ResolveText(opt.detailsNumber) .. "|r  " .. ResolveText(opt.detailsTitle or opt.name))
    else
        nameLabel:SetText(data.libName or ResolveText(opt.name))
    end

    local text = data.libDetails
    local anchorTo = nameLabel
    if ShowNow(data, opt) then anchorTo = LibUser562_WindowRootFrameDetailsNow end
    local textAnchor = anchorTo

    if opt.type == "iconpicker" then
        if ShowSampleIcon(preview, data.libTexture, DETAILS_ICON_SIZE, 1) then
            preview:ClearAnchors()
            preview:SetAnchor(TOP, textAnchor, BOTTOM, 0, 18)
            anchorTo = preview
        end
    elseif opt.type == "colorpicker" or (opt.type == "stylecolor" and data.libCustom) then
        swatch:SetCenterColor(data.libR or 1, data.libG or 1, data.libB or 1, 1)
        swatch:SetEdgeColor(1, 1, 1, 0.9)
        swatch:ClearAnchors()
        swatch:SetAnchor(TOP, textAnchor, BOTTOM, 0, 18)
        swatch:SetHidden(false)
        anchorTo = swatch
    end

    if type(opt.sampleBar) == "function" and anchorTo == textAnchor then
        local bar = ShowSampleBar(Resolve(opt.sampleVertical) == true, opt.sampleBar())
        bar:ClearAnchors()
        bar:SetAnchor(TOP, textAnchor, BOTTOM, 0, 18)
        anchorTo = bar
    end

    if type(opt.sampleWheel) == "function" and anchorTo == textAnchor then
        anchorTo = ShowSampleWheel(anchorTo, opt.sampleWheel())
    end

    if type(opt.sampleIcon) == "function" and anchorTo == textAnchor then
        if ShowSampleIcon(preview, opt.sampleIcon()) then
            preview:ClearAnchors()
            preview:SetAnchor(TOP, textAnchor, BOTTOM, 0, 18)
            anchorTo = preview
        end
    end

    if type(opt.sample) == "function" then
        if ShowSample(sample, anchorTo, opt.sample()) then
            anchorTo = sample
        end
    end

    if not text then
        text = ""
        if opt.type == "checklist" then
            text = ChecklistDetails(opt)
        end
        local tooltip = ResolveText(opt.tooltip)
        if tooltip ~= "" then
            if text ~= "" then text = text .. "\n\n" .. tooltip else text = tooltip end
        end
        data.libDetails = text
    end

    if opt.details ~= nil then
        local extra = ResolveText(opt.details)
        if extra ~= "" then
            if text ~= "" then text = extra .. "\n\n" .. text else text = extra end
        end
    end

    local defaultLine
    text, defaultLine = SplitDefault(text)
    ShowDefault(defaultLine)
    AnchorBody(anchorTo, defaultLine ~= nil)
    body:SetText((text:gsub(L.ACCENT_TOKEN, "|c" .. ColorHex(ACCENT))))
    ResetBodyScroll(opt)
end

function S.RefreshKeybinds()
    if not S.keybindsAdded then return end
    local state = S.keybindState
    local primaryVisible = S.PrimaryVisible() == true
    local primaryName = primaryVisible and S.PrimaryName() or ""
    local primaryEnabled = primaryVisible and S.PrimaryEnabled() == true
    local defaultsVisible = S.PageHasDefaults()
    local sliderVisible = S.IsSliderSelected()
    local hasItems = S.settingsList ~= nil and S.settingsList:GetNumItems() > 0
    local canPage = S.PageMode() or false
    local always = S.panel ~= nil and S.panel.hasExtraKeybinds == true
    if not always
        and state.pane == S.pane
        and state.canPage == canPage
        and state.primaryVisible == primaryVisible
        and state.primaryName == primaryName
        and state.primaryEnabled == primaryEnabled
        and state.defaultsVisible == defaultsVisible
        and state.sliderVisible == sliderVisible
        and state.hasItems == hasItems then
        return
    end
    state.pane = S.pane
    state.primaryVisible = primaryVisible
    state.primaryName = primaryName
    state.primaryEnabled = primaryEnabled
    state.defaultsVisible = defaultsVisible
    state.sliderVisible = sliderVisible
    state.hasItems = hasItems
    state.canPage = canPage
    KEYBIND_STRIP:UpdateKeybindButtonGroup(S.activeKeybinds)
end

function S.RefreshAll()
    if not S.IsShowing() then return end
    S.lastRefreshMs = GetFrameTimeMilliseconds()
    S.RefreshPageTitle()
    if S.settingsList then S.settingsList:RefreshVisible() end
    S.detailsOption = nil
    S.RefreshDetails()
    S.RefreshKeybinds()
    LiftWindow()
end
