local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local HEADER_EDGE = P.HEADER_EDGE
local DEFAULT_OPACITY = P.DEFAULT_OPACITY
local DETAILS_EDGE_ALPHA = P.DETAILS_EDGE_ALPHA
local DETAILS_WIDTH = P.DETAILS_WIDTH
local COLOR_DC = P.COLOR_DC
local COLOR_AD = P.COLOR_AD
local COLOR_EP = P.COLOR_EP
local DEFAULT_TEXT_SIZE = P.DEFAULT_TEXT_SIZE
local TEXT_SIZE_MIN = P.TEXT_SIZE_MIN
local TEXT_SIZE_MAX = P.TEXT_SIZE_MAX
local TEXT_SCALE = P.TEXT_SCALE
local ROW_TEXT_MAX = P.ROW_TEXT_MAX
local DEFAULT_FONT_FACE = P.DEFAULT_FONT_FACE
local LIST_PAD = P.LIST_PAD
local PATH_GAP = P.PATH_GAP
local PATH_ICON = P.PATH_ICON
local PATH_COLOR = P.PATH_COLOR
local LINE_COLOR = P.LINE_COLOR
local GamepadFont = P.GamepadFont
local RefreshAccent = P.RefreshAccent
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local STRIP_CORNER = P.STRIP_CORNER
local LiftWindow = P.LiftWindow
local SetBoxColors = P.SetBoxColors
local ApplyPane = P.ApplyPane
local ColorHex = P.ColorHex

--------------------------------------------------
-- Visuals
--------------------------------------------------
local HEADER_FONTS

local function ApplyHeaderFonts(face)
    if not HEADER_FONTS then
        HEADER_FONTS = {
            { label = LibUser562_WindowRootFrameHeaderTitle,       size = 36 },
            { label = LibUser562_WindowRootFrameHeaderVersion,     size = 20 },
            { label = LibUser562_WindowRootFrameHeaderAuthorTitle, size = 20 },
            { label = LibUser562_WindowRootFrameHeaderAuthor,      size = 27 },
        }
    end
    for i = 1, #HEADER_FONTS do
        local entry = HEADER_FONTS[i]
        if entry.label then entry.label:SetFont(GamepadFont(entry.size, face)) end
    end
end

local function ResolveFontFace()
    local face = S.menu and Resolve(S.menu.textFont)
    if type(face) ~= "string" or face == "" then return DEFAULT_FONT_FACE end
    return face
end

local function Round(value)
    return math.floor(value + 0.5)
end

function S.UpdateFonts()
    local size = tonumber(S.menu and Resolve(S.menu.textSize)) or DEFAULT_TEXT_SIZE
    size = Round(size)
    if size < TEXT_SIZE_MIN then size = TEXT_SIZE_MIN end
    if size > TEXT_SIZE_MAX then size = TEXT_SIZE_MAX end
    local face = ResolveFontFace()
    if size == S.fontSize and face == S.fontFace and S.fonts.row then return false end
    if face ~= S.fontFace or not S.fonts.row then ApplyHeaderFonts(face) end
    S.fontSize = size
    S.fontFace = face

    local row = Round(size * TEXT_SCALE)
    if row > ROW_TEXT_MAX then row = ROW_TEXT_MAX end
    local header = Round(row * 0.8)
    local value = Round(row * 0.9)
    local body = row - 4
    if body < 20 then body = 20 end

    local fonts = S.fonts
    fonts.row = GamepadFont(row, face)
    fonts.header = GamepadFont(header, face)
    fonts.value = GamepadFont(value, face)
    fonts.name = GamepadFont(row + 6, face)
    fonts.body = GamepadFont(body, face)
    fonts.path = GamepadFont(header, face)
    S.pathHeight = Round(header * 1.3)
    local tab = Round(row * 0.75)
    if tab > 30 then tab = 30 end
    fonts.tab = GamepadFont(tab, face)

    S.rowHeight = row + 22
    S.headerHeight = header + 20
    S.boxHeight = value + 12
    S.rowIconSize = math.min(48, row + 2)

    LibUser562_WindowRootFrameSettingsTitle:SetFont(fonts.path)
    LibUser562_WindowRootFrameSettingsTitle:SetHeight(S.pathHeight)
    LibUser562_WindowRootFrameDetailsName:SetFont(fonts.name)
    LibUser562_WindowRootFrameDetailsNumber:SetFont(fonts.name)
    LibUser562_WindowRootFrameDetailsNow:SetFont(fonts.body)
    LibUser562_WindowRootFrameDetailsBody:SetFont(fonts.body)
    LibUser562_WindowRootFrameDetailsDefault:SetFont(fonts.body)
    LibUser562_WindowRootFrameHeaderTabName:SetFont(fonts.tab)
    if S.settingsList then S.settingsList:SetRowHeights(S.rowHeight, S.headerHeight) end
    return true
end

function S.UpdateOpacity()
    local pct = tonumber(S.menu and Resolve(S.menu.windowOpacity)) or DEFAULT_OPACITY
    if pct < 0 then pct = 0 elseif pct > 100 then pct = 100 end
    S.paneAlpha = pct / 100
end

function S:ApplyOpacity()
    S.UpdateOpacity()
    if not S.IsShowing() then return end
    S.RefreshPaneVisuals()
end

function S:ApplyAccent()
    RefreshAccent()
    if not S.IsShowing() then return end
    S.RefreshHeader()
    S.RefreshTabs()
    if S.settingsList then S.settingsList:RefreshVisible() end
    S.detailsOption = nil
    S.RefreshDetails()
end

function S:ApplyTextSize()
    if not S.UpdateFonts() then return end
    if not S.IsShowing() then return end
    S.RefreshTabs()
    S.RefreshPageTitle()
    S.detailsOption = nil
    S.RefreshDetails()
end

local FRAME_COLOR = { 1, 1, 1 }

local function PaneColors()
    local custom = S.menu and Resolve(S.menu.frameColor)
    if type(custom) == "table" then
        FRAME_COLOR[1] = custom.r or custom[1] or 1
        FRAME_COLOR[2] = custom.g or custom[2] or 1
        FRAME_COLOR[3] = custom.b or custom[3] or 1
        return FRAME_COLOR, FRAME_COLOR, FRAME_COLOR, FRAME_COLOR
    end
    return COLOR_DC, COLOR_AD, COLOR_EP, HEADER_EDGE
end

function S.RefreshHeader()
    local menu = S.menu or {}
    LibUser562_WindowRootFrameHeaderTitle:SetText(ResolveText(menu.title))
    local version = ResolveText(menu.version)
    LibUser562_WindowRootFrameHeaderVersion:SetText(version ~= "" and ("Version " .. version) or "")
    LibUser562_WindowRootFrameHeaderAuthor:SetText(ResolveText(menu.author))
end

local STRIPS

function S.RefreshPaneVisuals()
    local left, middle, right, header = PaneColors()
    ApplyPane(LibUser562_WindowRootFrameHeader, header, HEADER_EDGE[4])
    ApplyPane(LibUser562_WindowRootFrameSettings, left, 1)
    ApplyPane(LibUser562_WindowRootFrameDetails, right, DETAILS_EDGE_ALPHA)

    if not STRIPS then
        STRIPS = {
            LibUser562_WindowRootFrameStripDC,
            LibUser562_WindowRootFrameStripAD,
            LibUser562_WindowRootFrameStripEP,
        }
    end
    local colors = { left, middle, right }
    for i = 1, #STRIPS do
        local control, color = STRIPS[i], colors[i]
        SetBoxColors(control, STRIP_CORNER, color[1], color[2], color[3], 1, 0, 0, 0, 0)
    end
    for _, line in ipairs({ LibUser562_WindowRootFrameSettingsTitleLine, LibUser562_WindowRootFrameDetailsDefaultLine }) do
        line:SetEdgeColor(0, 0, 0, 0)
        line:SetCenterColor(LINE_COLOR[1], LINE_COLOR[2], LINE_COLOR[3], LINE_COLOR[4])
    end
    LiftWindow()
end

function S.LayoutList()
    local list = S.settingsList
    if not list then return end
    local paneH = S.paneHeight or 760
    local top = LIST_PAD
    if S.pathShown then
        top = 14 + (S.pathHeight or 36) + 10 + PATH_GAP
    end
    if S.listTop ~= top then
        S.listTop = top
        local control = LibUser562_WindowRootFrameSettingsList
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, LibUser562_WindowRootFrameSettings, TOPLEFT, LIST_PAD, top)
    end
    local height = paneH - top - LIST_PAD
    if list.height ~= height then list:SetHeight(height) end
end

local function PathText()
    local stack = S.stack
    local arrow = "  " .. zo_iconFormat(PATH_ICON, 24, 24) .. "  "
    local dim = "|c" .. ColorHex(PATH_COLOR)
    local parts = {}
    for i = 1, #stack do
        local name = ResolveText(stack[i].option.name)
        if i < #stack then
            parts[#parts + 1] = dim .. name .. "|r"
        else
            parts[#parts + 1] = name
        end
    end
    return table.concat(parts, arrow)
end

function S.RefreshPageTitle()
    local title = LibUser562_WindowRootFrameSettingsTitle
    local line = LibUser562_WindowRootFrameSettingsTitleLine
    local suffix = S.menu and ResolveText(S.menu.titleSuffix) or ""
    local show = #S.stack > 1 or suffix ~= ""
    if show then
        local text = PathText()
        if suffix ~= "" then text = text .. "  " .. suffix end
        title:SetText(text)
    else
        title:SetText("")
    end
    S.pathShown = show
    title:SetHidden(not show)
    line:SetHidden(not show)
    S.LayoutList()
end

--------------------------------------------------
-- Item Tooltip
--------------------------------------------------
local function ItemTip()
    if S.itemTip then return S.itemTip end
    if not (ZO_ScrollTooltip_Gamepad and ZO_TOOLTIP_STYLES and WINDOW_MANAGER) then return nil end
    local pane = LibUser562_WindowRootFrameDetails
    local ok, control = pcall(function()
        return WINDOW_MANAGER:CreateControlFromVirtual("LibUser562_WindowItemTip", pane, "ZO_ScrollTooltip_Gamepad")
    end)
    if not (ok and control) then return nil end
    control:SetAnchor(TOPLEFT, LibUser562_WindowRootFrameDetailsTitle, BOTTOMLEFT, 0, 14)
    control:SetAnchor(BOTTOMRIGHT, pane, BOTTOMRIGHT, -30, -20)

    local style = {}
    local base = ZO_TOOLTIP_STYLES.tooltip
    if type(base) == "table" then
        for k, v in pairs(base) do style[k] = v end
    end
    style.width = DETAILS_WIDTH
    local styles = setmetatable({ libUser562Tip = style }, { __index = ZO_TOOLTIP_STYLES })

    local initOk = pcall(function() ZO_ScrollTooltip_Gamepad:Initialize(control, styles, "libUser562Tip") end)
    if not initOk then
        control:SetHidden(true)
        return nil
    end
    local indicator = control.scrollIndicator or control:GetNamedChild("ScrollIndicator")
    if indicator then
        indicator:ClearAnchors()
        indicator:SetAnchor(CENTER, pane, RIGHT, 0, 0)
        if indicator.SetDrawLayer and DL_OVERLAY then indicator:SetDrawLayer(DL_OVERLAY) end
    end
    control:SetHidden(true)
    S.itemTip = control
    return control
end

local function HideItemTip()
    local tip = S.itemTip
    if not tip then return end
    tip:SetHidden(true)
    if S.itemTipKey then
        S.itemTipKey = nil
        if tip.tooltip and tip.tooltip.ClearLines then pcall(tip.tooltip.ClearLines, tip.tooltip) end
    end
end

local function AddItemTipHeader(tooltip, header)
    local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
    section:AddLine(header, tooltip:GetStyle("bodyDescription"))
    tooltip:AddSection(section)
end

local function ShowItemTip(itemLink, header)
    local tip = ItemTip()
    if not (tip and tip.tooltip) then return false end
    if type(header) ~= "string" then header = "" end
    local key = header == "" and itemLink or (itemLink .. "\n" .. header)
    if S.itemTipKey ~= key then
        pcall(tip.tooltip.ClearLines, tip.tooltip)
        if header ~= "" then pcall(AddItemTipHeader, tip.tooltip, header) end
        local ok = pcall(tip.tooltip.LayoutItem, tip.tooltip, itemLink, false)
        if not ok then
            pcall(tip.tooltip.ClearLines, tip.tooltip)
            S.itemTipKey = nil
            tip:SetHidden(true)
            return false
        end
        S.itemTipKey = key
    end
    tip:SetHidden(false)
    return true
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.HideItemTip = HideItemTip
P.ShowItemTip = ShowItemTip
