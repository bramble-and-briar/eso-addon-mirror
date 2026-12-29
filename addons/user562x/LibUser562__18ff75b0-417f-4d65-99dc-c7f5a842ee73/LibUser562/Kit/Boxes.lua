local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local BOX_FILL = P.BOX_FILL
local BOX_EDGE = P.BOX_EDGE
local BOX_SILVER = P.BOX_SILVER
local BOX_COORDS = P.BOX_COORDS

--------------------------------------------------
-- Round Box
--------------------------------------------------
local RoundBox = {}
RoundBox.__index = RoundBox

local function BoxPieces(name, parent, file, level)
    local pieces = {}
    for i = 1, #BOX_COORDS do
        local piece = WINDOW_MANAGER:CreateControl(name .. i, parent, CT_TEXTURE)
        local c = BOX_COORDS[i]
        piece:SetTexture(file)
        piece:SetTextureCoords(c[1], c[2], c[3], c[4])
        piece:SetDrawLevel(level)
        pieces[i] = piece
    end
    return pieces
end

local function PlacePieces(pieces, box, r)
    for i = 1, #pieces do pieces[i]:ClearAnchors() end
    pieces[1]:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
    pieces[1]:SetDimensions(r, r)
    pieces[3]:SetAnchor(TOPRIGHT, box, TOPRIGHT, 0, 0)
    pieces[3]:SetDimensions(r, r)
    pieces[7]:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, 0)
    pieces[7]:SetDimensions(r, r)
    pieces[9]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, 0)
    pieces[9]:SetDimensions(r, r)
    pieces[2]:SetAnchor(TOPLEFT, box, TOPLEFT, r, 0)
    pieces[2]:SetAnchor(BOTTOMRIGHT, box, TOPRIGHT, -r, r)
    pieces[8]:SetAnchor(TOPLEFT, box, BOTTOMLEFT, r, -r)
    pieces[8]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -r, 0)
    pieces[4]:SetAnchor(TOPLEFT, box, TOPLEFT, 0, r)
    pieces[4]:SetAnchor(BOTTOMRIGHT, box, BOTTOMLEFT, r, -r)
    pieces[6]:SetAnchor(TOPLEFT, box, TOPRIGHT, -r, r)
    pieces[6]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, -r)
    pieces[5]:SetAnchor(TOPLEFT, box, TOPLEFT, r, r)
    pieces[5]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -r, -r)
end

local function TintPieces(pieces, r, g, b, a)
    for i = 1, #pieces do pieces[i]:SetColor(r, g, b, a) end
end

function L:CreateRoundBox(name, parent, level)
    level = level or 0
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    local box = setmetatable({ control = control, corner = 0 }, RoundBox)
    box.fill = BoxPieces(name .. "Fill", control, BOX_FILL, level)
    box.edge = BoxPieces(name .. "Edge", control, BOX_EDGE, level + 1)
    TintPieces(box.edge, BOX_SILVER, BOX_SILVER, BOX_SILVER, 1)
    box:SetCorner(12)
    return box
end

function RoundBox:SetCorner(r)
    r = math.max(2, zo_floor(r))
    if r == self.corner then return end
    self.corner = r
    PlacePieces(self.fill, self.control, r)
    PlacePieces(self.edge, self.control, r)
end

function RoundBox:SetFillColor(r, g, b, a)
    TintPieces(self.fill, r, g, b, a)
end

function RoundBox:SetEdgeColor(r, g, b, a)
    TintPieces(self.edge, r, g, b, a)
end

function RoundBox:SetHidden(hidden)
    self.control:SetHidden(hidden)
end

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

--------------------------------------------------
-- Glass Box
--------------------------------------------------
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

local function BoxGlowPieces(box, suffix, flip)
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

local function PlaceBoxGlow(box, pieces, width, height, flip, alpha)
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
    local corners = 1 + Falloff(cutX, 0) + Falloff(0, cutY) + Falloff(cutX, cutY)
    pieces[1]:SetColor(r, g, b, alpha * corners / 4)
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
        self.top = BoxGlowPieces(self, "Top", false)
        self.bottom = BoxGlowPieces(self, "Bottom", true)
        if self.layer then self:SetLayer(self.layer, self.level) end
    end
    PlaceBoxGlow(self, self.top, width * TOP_WIDTH, height * TOP_HEIGHT, false, self.glow * self.opacity)
    PlaceBoxGlow(self, self.bottom, width * END_WIDTH, height * END_HEIGHT, true, self.glow * END_SHARE * self.opacity)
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

--------------------------------------------------
-- Shared
--------------------------------------------------
P.BoxPieces = BoxPieces
P.PlacePieces = PlacePieces
P.TintPieces = TintPieces
