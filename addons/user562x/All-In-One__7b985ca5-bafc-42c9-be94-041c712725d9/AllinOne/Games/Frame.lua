local ME = AllinOne
local GF = {}
ME.GameFrame = GF

--------------------------------------------------
-- Config
--------------------------------------------------
local FRAME_W     = 1792
local HEADER_H    = 98
local PANE_GAP    = 26
local BODY_H      = 772
local FRAME_H     = HEADER_H + PANE_GAP + BODY_H
local FRAME_TOP   = 34
local SIDE_MARGIN = 32
local FOOTER_GAP  = 25
local CORNER      = 20
local INSET       = 6

GF.WORLD_H   = 680
GF.SCALE     = (BODY_H - INSET * 2) / GF.WORLD_H
GF.WORLD_W   = zo_floor((FRAME_W - INSET * 2) / GF.SCALE)

local SKY_TEXTURE   = "EsoUI/Art/Champion/champion_sky.dds"
local CLOUD_TEXTURE = "EsoUI/Art/Champion/champion_sky_cloud1.dds"

local FONT_TITLE  = "$(GAMEPAD_BOLD_FONT)|36|soft-shadow-thick"
local FONT_CENTER = "$(GAMEPAD_BOLD_FONT)|48|soft-shadow-thick"
local FONT_RIGHT  = "$(GAMEPAD_MEDIUM_FONT)|30|soft-shadow-thick"
local FONT_SUB    = "$(GAMEPAD_MEDIUM_FONT)|24|soft-shadow-thick"
local FONT_CORNER = "$(GAMEPAD_MEDIUM_FONT)|26|soft-shadow-thick"

local SUB_COLOR = { 0.75, 0.78, 0.84 }

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Box(name, parent, level, fillAlpha)
    local box = ME:CreateRoundBox(name, parent, level)
    box:SetCorner(CORNER)
    box:SetFillColor(0, 0, 0, fillAlpha)
    return box
end

local function NewLabel(name, parent, font, level)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    label:SetDrawLevel(level or 10)
    return label
end

--------------------------------------------------
-- Layout
--------------------------------------------------
function GF:Layout(frame)
    local rootW, rootH = GuiRoot:GetDimensions()
    if type(rootW) ~= "number" or rootW <= 0 then rootW = 1920 end
    if type(rootH) ~= "number" or rootH <= 0 then rootH = 1080 end
    local footer = (tonumber(ZO_KEYBIND_STRIP_GAMEPAD_VISUAL_HEIGHT) or 125) + FOOTER_GAP
    local scale = zo_min(1, (rootW - SIDE_MARGIN * 2) / FRAME_W, (rootH - FRAME_TOP - footer) / FRAME_H)
    frame.panel:SetScale(scale)
    frame.panel:ClearAnchors()
    frame.panel:SetAnchor(TOP, GuiRoot, TOP, 0, FRAME_TOP)
end

--------------------------------------------------
-- Creating
--------------------------------------------------
function GF:Create(name, options)
    options = options or {}
    local frame = {}
    local panel = WINDOW_MANAGER:CreateTopLevelWindow(name .. "Panel")
    panel:SetDimensions(FRAME_W, FRAME_H)
    panel:SetHidden(true)
    panel:SetDrawTier(DT_HIGH)
    frame.panel = panel

    local header = Box(name .. "Header", panel, 0, 0.88)
    header.control:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 0)
    header.control:SetDimensions(FRAME_W, HEADER_H)
    frame.header = header.control

    local body = WINDOW_MANAGER:CreateControl(name .. "Body", panel, CT_CONTROL)
    body:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, HEADER_H + PANE_GAP)
    body:SetDimensions(FRAME_W, BODY_H)
    frame.body = body

    if not options.noSky then
        local back = Box(name .. "BodyBack", body, 0, 0.95)
        back.control:SetAnchorFill(body)

        local sky = WINDOW_MANAGER:CreateControl(name .. "Sky", body, CT_TEXTURE)
        sky:SetTexture(SKY_TEXTURE)
        sky:SetAnchor(TOPLEFT, body, TOPLEFT, INSET, INSET)
        sky:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, -INSET, -INSET)
        sky:SetDrawLevel(1)
        if sky.SetAddressMode and TEX_MODE_WRAP then sky:SetAddressMode(TEX_MODE_WRAP) end
        sky:SetTextureCoords(0, 2, 0, 2 * BODY_H / FRAME_W)
        sky:SetColor(0.7, 0.7, 0.8, 1)
        frame.sky = sky

        local cloud = WINDOW_MANAGER:CreateControl(name .. "Cloud", body, CT_TEXTURE)
        cloud:SetTexture(CLOUD_TEXTURE)
        cloud:SetAnchor(TOPLEFT, body, TOPLEFT, INSET, INSET)
        cloud:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, -INSET, -INSET)
        cloud:SetDrawLevel(1)
        if cloud.SetBlendMode and TEX_BLEND_MODE_ADD then cloud:SetBlendMode(TEX_BLEND_MODE_ADD) end
        cloud:SetColor(0.5, 0.45, 0.65, 0.35)
        frame.cloud = cloud
    end

    local area = WINDOW_MANAGER:CreateControl(name .. "Area", body, CT_CONTROL)
    area:SetDimensions(GF.WORLD_W, GF.WORLD_H)
    area:SetAnchor(TOPLEFT, body, TOPLEFT, INSET, INSET)
    area:SetScale(GF.SCALE)
    area:SetDrawLevel(2)
    frame.area = area

    local edge = Box(name .. "BodyEdge", body, 30, 0)
    edge.control:SetAnchorFill(body)

    frame.title = NewLabel(name .. "HeadTitle", panel, FONT_TITLE)
    frame.title:SetAnchor(LEFT, panel, TOPLEFT, 30, HEADER_H / 2)

    frame.center = NewLabel(name .. "HeadCenter", panel, FONT_CENTER)
    frame.center:SetAnchor(CENTER, panel, TOP, 0, HEADER_H / 2)

    frame.right = NewLabel(name .. "HeadRight", panel, FONT_RIGHT)
    frame.right:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    frame.rightSub = NewLabel(name .. "HeadRightSub", panel, FONT_SUB)
    frame.rightSub:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    frame.rightSub:SetColor(SUB_COLOR[1], SUB_COLOR[2], SUB_COLOR[3], 1)

    frame.corner = NewLabel(name .. "Corner", body, FONT_CORNER, 40)
    frame.corner:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    frame.corner:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, -28, -16)

    GF:PlaceRight(frame)
    GF:Layout(frame)
    panel:SetHandler("OnEffectivelyShown", function() GF:Layout(frame) end)
    return frame
end

function GF:PlaceRight(frame)
    local sub = frame.rightSub:GetText() or ""
    frame.right:ClearAnchors()
    frame.rightSub:ClearAnchors()
    if sub == "" then
        frame.right:SetAnchor(RIGHT, frame.panel, TOPRIGHT, -30, HEADER_H / 2)
    else
        frame.right:SetAnchor(BOTTOMRIGHT, frame.panel, TOPRIGHT, -30, HEADER_H / 2 + 2)
        frame.rightSub:SetAnchor(TOPRIGHT, frame.panel, TOPRIGHT, -30, HEADER_H / 2 + 2)
    end
end

function GF:SetRight(frame, text, sub)
    frame.right:SetText(text or "")
    frame.rightSub:SetText(sub or "")
    GF:PlaceRight(frame)
end
