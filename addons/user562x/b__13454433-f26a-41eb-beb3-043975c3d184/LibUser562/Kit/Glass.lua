local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local BOX_FILL = P.BOX_FILL
local BOX_COORDS = P.BOX_COORDS
local BoxPieces = P.BoxPieces
local PlacePieces = P.PlacePieces
local TintPieces = P.TintPieces

--------------------------------------------------
-- Glass
--------------------------------------------------
local GLOW_FILE   = "LibUser562/Textures/panelglow.dds"
local GLASS_COLOR = { 0.055, 0.05, 0.075 }
local GLASS_CORNER = 40
local CARD_COLOR  = { 1, 1, 1, 0.055 }
local CARD_CORNER = 24
local TOP_SIZE    = 820
local TOP_ALPHA   = 0.18
local END_SIZE    = 900
local END_ALPHA   = 0.1

local Glass = {}
Glass.__index = Glass

local function GlowPieces(name, parent, level, flip)
    local pieces = {}
    for i = 1, 3 do
        local piece = WINDOW_MANAGER:CreateControl(name .. i, parent, CT_TEXTURE)
        piece:SetTexture(i == 1 and BOX_FILL or GLOW_FILE)
        piece:SetDrawLevel(level)
        pieces[i] = piece
    end
    local c = BOX_COORDS[flip and 9 or 1]
    pieces[1]:SetTextureCoords(c[1], c[2], c[3], c[4])
    return pieces
end

local function PlaceGlow(pieces, control, size, r, flip)
    local point = flip and BOTTOMRIGHT or TOPLEFT
    local way = flip and -1 or 1
    local cut = r / size
    for i = 1, #pieces do pieces[i]:ClearAnchors() end
    pieces[1]:SetAnchor(point, control, point, 0, 0)
    pieces[1]:SetDimensions(r, r)
    pieces[2]:SetAnchor(point, control, point, r * way, 0)
    pieces[2]:SetDimensions(size - r, r)
    pieces[3]:SetAnchor(point, control, point, 0, r * way)
    pieces[3]:SetDimensions(size, size - r)
    if flip then
        pieces[2]:SetTextureCoords(1, cut, cut, 0)
        pieces[3]:SetTextureCoords(1, 0, 1, cut)
    else
        pieces[2]:SetTextureCoords(cut, 1, 0, cut)
        pieces[3]:SetTextureCoords(0, 1, cut, 1)
    end
end

function L:CreateGlass(name, frame, side, top, bottom)
    local window = WINDOW_MANAGER:CreateTopLevelWindow(name)
    window:SetHidden(true)
    window:SetAnchorFill(GuiRoot)
    window:SetDrawLayer(DL_BACKGROUND)
    window:SetDrawTier(DT_LOW)
    window:SetDrawLevel(0)
    local control = WINDOW_MANAGER:CreateControl(name .. "Box", window, CT_CONTROL)
    control:SetAnchor(TOPLEFT, frame, TOPLEFT, -side, -top)
    control:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, side, bottom)
    local glass = setmetatable({ window = window, control = control, opacity = 1, r = 1, g = 1, b = 1 }, Glass)
    glass.fill = BoxPieces(name .. "Fill", control, BOX_FILL, 0)
    PlacePieces(glass.fill, control, GLASS_CORNER)
    glass.top = GlowPieces(name .. "Top", control, 1, false)
    glass.bottom = GlowPieces(name .. "Bottom", control, 1, true)
    glass:SetGlowLimit(END_SIZE)
    glass:Refresh()
    return glass
end

function Glass:Refresh()
    local a = self.opacity
    TintPieces(self.fill, GLASS_COLOR[1], GLASS_COLOR[2], GLASS_COLOR[3], a)
    TintPieces(self.top, self.r, self.g, self.b, TOP_ALPHA * a)
    TintPieces(self.bottom, self.r, self.g, self.b, END_ALPHA * a)
end

function Glass:SetGlowLimit(height)
    PlaceGlow(self.top, self.control, zo_min(TOP_SIZE, height), GLASS_CORNER, false)
    PlaceGlow(self.bottom, self.control, zo_min(END_SIZE, height), GLASS_CORNER, true)
end

function Glass:SetAccent(r, g, b)
    self.r, self.g, self.b = r, g, b
    self:Refresh()
end

function Glass:SetOpacity(opacity)
    self.opacity = opacity
    self:Refresh()
end

function L:CreateCard(name, parent, level, corner)
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    local pieces = BoxPieces(name .. "Fill", control, BOX_FILL, level or 0)
    PlacePieces(pieces, control, corner or CARD_CORNER)
    TintPieces(pieces, CARD_COLOR[1], CARD_COLOR[2], CARD_COLOR[3], CARD_COLOR[4])
    return control
end
