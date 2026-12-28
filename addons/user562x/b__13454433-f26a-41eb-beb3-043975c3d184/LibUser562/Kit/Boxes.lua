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
-- Shared
--------------------------------------------------
P.BoxPieces = BoxPieces
P.PlacePieces = PlacePieces
P.TintPieces = TintPieces
