local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local BOX_FILL = P.BOX_FILL
local BOX_EDGE = P.BOX_EDGE
local BOX_COORDS = P.BOX_COORDS
local BoxPieces = P.BoxPieces
local PlacePieces = P.PlacePieces
local TintPieces = P.TintPieces

--------------------------------------------------
-- Glass Box
--------------------------------------------------
local GLOW_FILE  = "LibUser562/Textures/panelglow.dds"
local BASE_R, BASE_G, BASE_B = 0.055, 0.05, 0.075
local CORNER     = 16
local GLOW       = 0.18
local TOP_WIDTH  = 0.45
local TOP_HEIGHT = 0.89
local END_WIDTH  = 0.49
local END_HEIGHT = 0.97
local END_SHARE  = 0.55
local HALF_PI    = math.pi / 2

local GlassBox = {}
GlassBox.__index = GlassBox

local function LayerPieces(pieces, layer, level)
    if not pieces then return end
    for i = 1, #pieces do
        pieces[i]:SetDrawLayer(layer)
        pieces[i]:SetDrawLevel(level)
    end
end

local function GlowPieces(box, suffix, flip)
    local pieces = {}
    for i = 1, 3 do
        local piece = WINDOW_MANAGER:CreateControl(box.name .. suffix .. i, box.control, CT_TEXTURE)
        piece:SetTexture(i == 1 and BOX_FILL or GLOW_FILE)
        piece:SetDrawLevel(box.level + 1)
        pieces[i] = piece
    end
    local c = BOX_COORDS[flip and 9 or 1]
    pieces[1]:SetTextureCoords(c[1], c[2], c[3], c[4])
    return pieces
end

local function Falloff(x, y)
    local far = math.sqrt(x * x + y * y)
    if far >= 1 then return 0 end
    return math.cos(HALF_PI * far) ^ 2
end

local function PlaceGlow(box, pieces, width, height, flip, alpha)
    local corner = zo_min(box.corner, width, height)
    local point = flip and BOTTOMRIGHT or TOPLEFT
    local way = flip and -1 or 1
    local cutX, cutY = corner / width, corner / height
    for i = 1, #pieces do pieces[i]:ClearAnchors() end
    pieces[1]:SetAnchor(point, box.control, point, 0, 0)
    pieces[1]:SetDimensions(corner, corner)
    pieces[2]:SetAnchor(point, box.control, point, corner * way, 0)
    pieces[2]:SetDimensions(width - corner, corner)
    pieces[3]:SetAnchor(point, box.control, point, 0, corner * way)
    pieces[3]:SetDimensions(width, height - corner)
    if flip then
        pieces[2]:SetTextureCoords(1, cutX, cutY, 0)
        pieces[3]:SetTextureCoords(1, 0, 1, cutY)
    else
        pieces[2]:SetTextureCoords(cutX, 1, 0, cutY)
        pieces[3]:SetTextureCoords(0, 1, cutY, 1)
    end
    local r, g, b = box.accentR, box.accentG, box.accentB
    local near, side, down, far = alpha, alpha * Falloff(cutX, 0), alpha * Falloff(0, cutY), alpha * Falloff(cutX, cutY)
    pieces[1]:SetVertexColors(VERTEX_POINTS_TOPLEFT, r, g, b, flip and far or near)
    pieces[1]:SetVertexColors(VERTEX_POINTS_TOPRIGHT, r, g, b, flip and down or side)
    pieces[1]:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, r, g, b, flip and side or down)
    pieces[1]:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, r, g, b, flip and near or far)
    pieces[2]:SetColor(r, g, b, alpha)
    pieces[3]:SetColor(r, g, b, alpha)
end

function L:CreateGlassBox(name, parent, level)
    level = level or 0
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    local box = setmetatable({
        control = control, name = name, level = level, corner = 0, edge = {},
        r = BASE_R, g = BASE_G, b = BASE_B, opacity = 1, glow = GLOW,
        accentR = 1, accentG = 1, accentB = 1,
    }, GlassBox)
    box.fill = BoxPieces(name .. "Fill", control, BOX_FILL, level)
    box:SetCorner(CORNER)
    local function OnResize()
        if box.glow > 0 then box:Refresh() end
    end
    control:SetHandler("OnRectWidthChanged", OnResize)
    control:SetHandler("OnRectHeightChanged", OnResize)
    return box
end

function GlassBox:Refresh()
    TintPieces(self.fill, self.r, self.g, self.b, self.opacity)
    local width, height = self.control:GetDimensions()
    if self.glow <= 0 or width <= 0 or height <= 0 then return end
    if not self.top then
        self.top = GlowPieces(self, "Top", false)
        self.bottom = GlowPieces(self, "Bottom", true)
        if self.layer then self:SetLayer(self.layer, self.level) end
    end
    PlaceGlow(self, self.top, width * TOP_WIDTH, height * TOP_HEIGHT, false, self.glow * self.opacity)
    PlaceGlow(self, self.bottom, width * END_WIDTH, height * END_HEIGHT, true, self.glow * END_SHARE * self.opacity)
end

function GlassBox:SetCorner(r)
    r = zo_max(2, zo_floor(r))
    if r == self.corner then return end
    self.corner = r
    PlacePieces(self.fill, self.control, r)
    if #self.edge > 0 then PlacePieces(self.edge, self.control, r) end
    self:Refresh()
end

function GlassBox:SetFillColor(r, g, b, a)
    if self.r == r and self.g == g and self.b == b and self.opacity == a then return end
    self.r, self.g, self.b, self.opacity = r, g, b, a
    self:Refresh()
end

function GlassBox:SetOpacity(opacity)
    if self.opacity == opacity then return end
    self.opacity = opacity
    self:Refresh()
end

function GlassBox:SetGlow(glow)
    if self.glow == glow then return end
    self.glow = glow
    self:Refresh()
end

function GlassBox:SetAccent(r, g, b)
    if self.accentR == r and self.accentG == g and self.accentB == b then return end
    self.accentR, self.accentG, self.accentB = r, g, b
    self:Refresh()
end

function GlassBox:SetEdgeColor(r, g, b, a)
    if #self.edge == 0 then
        self.edge = BoxPieces(self.name .. "Edge", self.control, BOX_EDGE, self.level + 1)
        PlacePieces(self.edge, self.control, self.corner)
        if self.layer then self:SetLayer(self.layer, self.level) end
    end
    if self.edgeHidden then
        self.edgeHidden = false
        for i = 1, #self.edge do self.edge[i]:SetHidden(false) end
    end
    TintPieces(self.edge, r, g, b, a)
end

function GlassBox:HideEdge()
    if self.edgeHidden or #self.edge == 0 then return end
    self.edgeHidden = true
    for i = 1, #self.edge do self.edge[i]:SetHidden(true) end
end

function GlassBox:SetLayer(layer, level)
    self.layer, self.level = layer, level
    LayerPieces(self.fill, layer, level)
    LayerPieces(self.top, layer, level + 1)
    LayerPieces(self.bottom, layer, level + 1)
    LayerPieces(self.edge, layer, level + 1)
end

function GlassBox:SetHidden(hidden)
    self.control:SetHidden(hidden)
end
