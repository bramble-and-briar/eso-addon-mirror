local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local PANE_CATEGORIES = P.PANE_CATEGORIES
local PANE_SETTINGS = P.PANE_SETTINGS
local HEADER_EDGE = P.HEADER_EDGE
local ROW_CENTER = P.ROW_CENTER
local DEFAULT_OPACITY = P.DEFAULT_OPACITY
local INACTIVE_EDGE_ALPHA = P.INACTIVE_EDGE_ALPHA
local DETAILS_EDGE_ALPHA = P.DETAILS_EDGE_ALPHA
local DETAILS_WIDTH = P.DETAILS_WIDTH
local COLOR_DC = P.COLOR_DC
local COLOR_AD = P.COLOR_AD
local COLOR_EP = P.COLOR_EP
local DEFAULT_TEXT_SIZE = P.DEFAULT_TEXT_SIZE
local TEXT_SIZE_MIN = P.TEXT_SIZE_MIN
local TEXT_SIZE_MAX = P.TEXT_SIZE_MAX
local DETAILS_NAME_SIZE = P.DETAILS_NAME_SIZE
local DETAILS_BODY_SIZE = P.DETAILS_BODY_SIZE
local DEFAULT_FONT_FACE = P.DEFAULT_FONT_FACE
local GamepadFont = P.GamepadFont
local RefreshAccent = P.RefreshAccent
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local STRIP_CORNER = P.STRIP_CORNER
local LiftWindow = P.LiftWindow
local SetBoxColors = P.SetBoxColors
local ApplyPane = P.ApplyPane
local Tint = P.Tint

--------------------------------------------------
-- Visuals
--------------------------------------------------
local HEADER_FONTS

local function ApplyHeaderFonts(face)
    if not HEADER_FONTS then
        HEADER_FONTS = {
            { label = LibUser562_WindowRootFrameHeaderTitle,       size = 42, default = "ZoFontGamepad42" },
            { label = LibUser562_WindowRootFrameHeaderVersion,     size = 22, default = "ZoFontGamepad22" },
            { label = LibUser562_WindowRootFrameHeaderAuthorTitle, size = 22, default = "ZoFontGamepad22" },
            { label = LibUser562_WindowRootFrameHeaderAuthor,      size = 27, default = "ZoFontGamepad27" },
        }
    end
    for i = 1, #HEADER_FONTS do
        local entry = HEADER_FONTS[i]
        if entry.label then
            if face == DEFAULT_FONT_FACE then
                entry.label:SetFont(entry.default)
            else
                entry.label:SetFont(GamepadFont(entry.size, face))
            end
        end
    end
end

local function ResolveFontFace()
    local face = S.menu and Resolve(S.menu.textFont)
    if type(face) ~= "string" or face == "" then return DEFAULT_FONT_FACE end
    return face
end

function S.UpdateFonts()
    local size = tonumber(S.menu and Resolve(S.menu.textSize)) or DEFAULT_TEXT_SIZE
    size = math.floor(size + 0.5)
    if size < TEXT_SIZE_MIN then size = TEXT_SIZE_MIN end
    if size > TEXT_SIZE_MAX then size = TEXT_SIZE_MAX end
    local face = ResolveFontFace()
    if size == S.fontSize and face == S.fontFace and S.fonts.row then return false end
    if face ~= S.fontFace or not S.fonts.row then ApplyHeaderFonts(face) end
    S.fontSize = size
    S.fontFace = face
    local delta = size - DEFAULT_TEXT_SIZE
    local fonts = S.fonts
    fonts.row = GamepadFont(size, face)
    fonts.name = GamepadFont(DETAILS_NAME_SIZE + delta, face)
    fonts.body = GamepadFont(DETAILS_BODY_SIZE + delta, face)
    LibUser562_WindowRootFrameCategoriesTitle:SetFont(fonts.row)
    LibUser562_WindowRootFrameSettingsTitle:SetFont(fonts.row)
    LibUser562_WindowRootFrameDetailsTitle:SetFont(fonts.row)
    LibUser562_WindowRootFrameDetailsName:SetFont(fonts.name)
    LibUser562_WindowRootFrameDetailsNumber:SetFont(fonts.name)
    LibUser562_WindowRootFrameDetailsBody:SetFont(fonts.body)
    return true
end

function S.UpdateOpacity()
    local pct = tonumber(S.menu and Resolve(S.menu.windowOpacity)) or DEFAULT_OPACITY
    if pct < 0 then pct = 0 elseif pct > 100 then pct = 100 end
    S.paneAlpha = pct / 100
    local row = ROW_CENTER[4] * pct / DEFAULT_OPACITY
    if row > 1 then row = 1 end
    S.rowAlpha = row
end

function S:ApplyOpacity()
    S.UpdateOpacity()
    if not S.IsShowing() then return end
    S.RefreshPaneVisuals()
    if S.categoryList then S.categoryList:RefreshVisible() end
end

function S:ApplyAccent()
    RefreshAccent()
    if not S.IsShowing() then return end
    S.RefreshHeader()
    if S.categoryList then S.categoryList:RefreshVisible() end
    if S.settingsList then S.settingsList:RefreshPointer() end
    S.detailsOption = nil
    S.RefreshDetails()
end

function S:ApplyTextSize()
    if not S.UpdateFonts() then return end
    if not S.IsShowing() then return end
    if S.categoryList then S.categoryList:RefreshVisible() end
    if S.settingsList then S.settingsList:RefreshVisible() end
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
    local left, _, right = PaneColors()
    LibUser562_WindowRootFrameHeaderTitle:SetText(ResolveText(menu.title))
    LibUser562_WindowRootFrameHeaderVersion:SetText("Version " .. ResolveText(menu.version))
    LibUser562_WindowRootFrameHeaderAuthor:SetText(ResolveText(menu.author))
    LibUser562_WindowRootFrameCategoriesTitle:SetText(Tint("Categories", left))
    LibUser562_WindowRootFrameDetailsTitle:SetText(Tint("Details", right))
end

local STRIPS

function S.RefreshPaneVisuals()
    local left, middle, right, header = PaneColors()
    ApplyPane(LibUser562_WindowRootFrameHeader, header, HEADER_EDGE[4])
    ApplyPane(LibUser562_WindowRootFrameCategories, left, S.pane == PANE_CATEGORIES and 1 or INACTIVE_EDGE_ALPHA)
    ApplyPane(LibUser562_WindowRootFrameSettings, middle, S.pane == PANE_SETTINGS and 1 or INACTIVE_EDGE_ALPHA)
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
    LiftWindow()
end

function S.RefreshPageTitle()
    local title = S.PageTitle()
    if title == "" then title = "Settings" end
    local suffix = S.menu and ResolveText(S.menu.titleSuffix)
    if suffix and suffix ~= "" then title = title .. "  " .. suffix end
    LibUser562_WindowRootFrameSettingsTitle:SetText(title)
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
    control:SetAnchor(TOPLEFT, LibUser562_WindowRootFrameDetailsTitle, BOTTOMLEFT, 0, 22)
    control:SetAnchor(BOTTOMRIGHT, pane, BOTTOMRIGHT, -24, -20)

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
    if not tip:IsHidden() then tip:SetHidden(true) end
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
