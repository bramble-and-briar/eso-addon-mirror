
BGMeter = BGMeter or {}
local BGMeter = BGMeter
BGMeter.Plot = BGMeter.Plot or {}

local P = {}

local function ui() return BGMeter.zenimax.ui end

local _id = 0
local function uniq(prefix)
    _id = _id + 1
    return (prefix or "BGMeterC") .. _id
end

function P.label(parent, font, color, name)
    local c = ui().create_control(name or uniq("BGMeterLbl"), parent, CT_LABEL)
    c:SetFont(font or BGMeter.Plot.style.FONT.row)
    if color then BGMeter.Plot.style.color(c, color) end
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return c
end

local FILL = "EsoUI/Art/UnitAttributeVisualizer/attributeBar_dynamic_fill.dds"

function P.rect(parent, color, name)
    local c = ui().create_control(name or uniq("BGMeterRect"), parent, CT_TEXTURE)
    c:SetTexture(FILL)
    c:SetTextureCoords(0, 1, 0, 0.05)
    c:SetPixelRoundingEnabled(false)
    local col = color or { 1, 1, 1, 1 }
    c:SetColor(col[1], col[2], col[3], col[4] or 1)
    return c
end

function P.polygon(parent, name)
    if not CT_POLYGON then return nil end
    return ui().create_control(name or uniq("BGMeterPoly"), parent, CT_POLYGON)
end

function P.canvas(parent, name)
    if not CT_CANVAS then return nil end
    return ui().create_control(name or uniq("BGMeterCanvas"), parent, CT_CANVAS)
end

function P.set_rect_color(c, color)
    if not c or not color then return end
    c:SetColor(color[1], color[2], color[3], color[4] or 1)
end

function P.backdrop(parent, name)
    return P.rect(parent, BGMeter.Constants.COLOR.panel, name or uniq("BGMeterBd"))
end

P.FRAME_EDGE = "bgmeter/assets/frame.dds"
P.FRAME_SIZE = 14
P.FRAME_THIN_EDGE = "bgmeter/assets/frame_thin.dds"
P.FRAME_THIN_SIZE = 8

function P.frame(parent, name)
    local c = ui().create_control(name or uniq("BGMeterFrame"), parent, CT_BACKDROP)
    c:SetEdgeTexture(P.FRAME_EDGE, 256, 32, P.FRAME_SIZE)
    c:SetCenterColor(0, 0, 0, 0)
    c:SetInsets(0, 0, 0, 0)
    return c
end

function P.frame_thin(parent, name)
    local c = ui().create_control(name or uniq("BGMeterFrameThin"), parent, CT_BACKDROP)
    c:SetEdgeTexture(P.FRAME_THIN_EDGE, 128, 16, P.FRAME_THIN_SIZE)
    c:SetCenterColor(0, 0, 0, 0)
    c:SetInsets(0, 0, 0, 0)
    return c
end

function P.pixel()
    return 1 / BGMeter.zenimax.api.get_ui_scale()
end

function P.hairline(parent, color)
    local c = P.rect(parent, color)
    c:SetPixelRoundingEnabled(true)
    return c
end

function P.hairline_box(parent, color, crisp)
    local box = {}
    local col = color or { 1, 1, 1, 0.16 }
    local line = crisp and P.hairline or P.rect
    local thick = crisp and P.pixel() or 1
    local top = line(parent, col)
    top:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    top:SetAnchor(TOPRIGHT, parent, TOPRIGHT, 0, 0)
    top:SetHeight(thick)
    local bottom = line(parent, col)
    bottom:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, 0, 0)
    bottom:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, 0, 0)
    bottom:SetHeight(thick)
    local left = line(parent, col)
    left:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    left:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, 0, 0)
    left:SetWidth(thick)
    local right = line(parent, col)
    right:SetAnchor(TOPRIGHT, parent, TOPRIGHT, 0, 0)
    right:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, 0, 0)
    right:SetWidth(thick)
    box.top, box.bottom, box.left, box.right = top, bottom, left, right
    return box
end

function P.button(parent, normal, pressed, over, name)
    local b = ui().create_control(name or uniq("BGMeterBtn"), parent, CT_BUTTON)
    b:SetNormalTexture(normal)
    if pressed then b:SetPressedTexture(pressed) end
    if over then b:SetMouseOverTexture(over) end
    b:SetMouseEnabled(true)
    return b
end

P.BUTTON_TEX = {
    up = "bgmeter/assets/button_up.dds", over = "bgmeter/assets/button_over.dds",
    down = "bgmeter/assets/button_down.dds", disabled = "bgmeter/assets/button_disabled.dds",
}
P.BUTTON_FACE = { 0.18, 0.13, 0.12 }
P.BUTTON_SQ_TEX = {
    up = "bgmeter/assets/button_sq_up.dds", over = "bgmeter/assets/button_sq_over.dds",
    down = "bgmeter/assets/button_sq_down.dds", disabled = "bgmeter/assets/button_sq_disabled.dds",
}

function P.gold_button(parent, label, name, square)
    local b = ui().create_from_virtual(name or uniq("BGMeterGoldButton"), parent, "ZO_DefaultButton")
    if label then b:SetText(label) end
    local tex = square and P.BUTTON_SQ_TEX or P.BUTTON_TEX
    if b.SetNormalTexture then
        b:SetNormalTexture(tex.up)
        b:SetMouseOverTexture(tex.over)
        b:SetPressedTexture(tex.down)
        b:SetDisabledTexture(tex.disabled)
        b:SetEndCapWidth(0)
        b:SetMouseOverBlendMode(TEX_BLEND_MODE_ALPHA)
    end
    P.button_text_color(b, true)
    return b
end

function P.button_text_color(b, lit)
    if not b.SetNormalFontColor then return end
    local g = BGMeter.Constants.COLOR.gold
    if lit then
        b:SetNormalFontColor(g[1], g[2], g[3], 1)
        b:SetMouseOverFontColor(1, 0.94, 0.66, 1)
        b:SetPressedFontColor(g[1] * 0.85, g[2] * 0.85, g[3] * 0.85, 1)
    else
        b:SetNormalFontColor(0.62, 0.58, 0.50, 1)
        b:SetMouseOverFontColor(0.80, 0.76, 0.66, 1)
        b:SetPressedFontColor(0.50, 0.46, 0.40, 1)
    end
    b:SetDisabledFontColor(0.45, 0.42, 0.35, 1)
end

function P.button_text_silver(b, font)
    if font then b:SetFont(font) end
    if not b.SetNormalFontColor then return end
    b:SetNormalFontColor(0.84, 0.82, 0.78, 1)
    b:SetMouseOverFontColor(1, 1, 1, 1)
    b:SetPressedFontColor(0.66, 0.64, 0.60, 1)
    b:SetDisabledFontColor(0.45, 0.42, 0.35, 1)
end

function P.icon(parent, texturePath, name)
    local c = ui().create_control(name or uniq("BGMeterIcon"), parent, CT_TEXTURE)
    if texturePath then c:SetTexture(texturePath) end
    return c
end

function P.line(parent, color, thickness)
    local c = ui().create_from_virtual(uniq("BGMeterLine"), parent, "BGMeterLineTemplate")
    c:SetPixelRoundingEnabled(false)
    c:SetThickness(thickness or 2)
    local col = color or { 1, 1, 1, 1 }
    c:SetColor(col[1], col[2], col[3], col[4] or 1)
    return c
end

BGMeter.Plot.primitives = P
