local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local PANE_CENTER = P.PANE_CENTER
local SELECT_BASE = P.SELECT_BASE

--------------------------------------------------
-- Round Boxes
--------------------------------------------------
local ROUND_FILL = "LibUser562/Textures/boxfill.dds"
local ROUND_EDGE = "LibUser562/Textures/boxedge.dds"
local ROUND_COORDS = {
    { 0,    0.25, 0,    0.25 }, { 0.25, 0.75, 0,    0.25 }, { 0.75, 1,    0,    0.25 },
    { 0,    0.25, 0.25, 0.75 }, { 0.25, 0.75, 0.25, 0.75 }, { 0.75, 1,    0.25, 0.75 },
    { 0,    0.25, 0.75, 1    }, { 0.25, 0.75, 0.75, 1    }, { 0.75, 1,    0.75, 1    },
}
local PANE_CORNER  = 20
local ROW_CORNER   = 12
local TAB_CORNER   = 14
local VALUE_CORNER = 16
local STRIP_CORNER = 2
local PANE_LEVEL   = 0
local ROW_LEVEL    = 1
local VALUE_LEVEL  = 2
local CONTENT_LIFT = 3

local CORNER_LEVELS = {
    [ROW_CORNER]   = ROW_LEVEL,
    [TAB_CORNER]   = ROW_LEVEL,
    [VALUE_CORNER] = VALUE_LEVEL,
}

local rounds = setmetatable({}, { __mode = "k" })
local roundPieces = setmetatable({}, { __mode = "k" })
local lifted = setmetatable({}, { __mode = "k" })

local function RoundPieces(holder, file, level)
    local pieces = {}
    for i = 1, #ROUND_COORDS do
        local piece = WINDOW_MANAGER:CreateControl(nil, holder, CT_TEXTURE)
        local c = ROUND_COORDS[i]
        piece:SetTexture(file)
        piece:SetTextureCoords(c[1], c[2], c[3], c[4])
        piece:SetDrawLevel(level)
        roundPieces[piece] = true
        pieces[i] = piece
    end
    return pieces
end

local function LiftContent(control)
    if not control or roundPieces[control] then return end
    if not lifted[control] then
        lifted[control] = true
        if control.GetDrawLevel and control.SetDrawLevel then
            control:SetDrawLevel(control:GetDrawLevel() + CONTENT_LIFT)
        end
    end
    local count = control.GetNumChildren and control:GetNumChildren() or 0
    for i = 1, count do
        LiftContent(control:GetChild(i))
    end
end

local function LiftWindow()
    local root = LibUser562_WindowRoot
    if not root then return end
    local count = root:GetNumChildren()
    for i = 1, count do
        LiftContent(root:GetChild(i))
    end
end

local function PlaceRound(pieces, box, r)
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

local function TintRound(pieces, r, g, b, a)
    for i = 1, #pieces do pieces[i]:SetColor(r, g, b, a) end
end

local function RoundFor(bg, corner)
    local box = rounds[bg]
    if box ~= nil then return box or nil end
    local holder = bg.GetNamedChild and bg:GetNamedChild("Round")
    if not holder then
        rounds[bg] = false
        return nil
    end
    local level = CORNER_LEVELS[corner] or PANE_LEVEL
    box = { fill = RoundPieces(holder, ROUND_FILL, level), edge = RoundPieces(holder, ROUND_EDGE, level) }
    PlaceRound(box.fill, holder, corner)
    PlaceRound(box.edge, holder, corner)
    rounds[bg] = box
    return box
end

local function SetBoxColors(bg, corner, cr, cg, cb, ca, er, eg, eb, ea)
    local box = RoundFor(bg, corner)
    if box then
        bg:SetCenterColor(0, 0, 0, 0)
        bg:SetEdgeColor(0, 0, 0, 0)
        TintRound(box.fill, cr, cg, cb, ca)
        TintRound(box.edge, er, eg, eb, ea)
    else
        bg:SetCenterColor(cr, cg, cb, ca)
        bg:SetEdgeColor(er, eg, eb, ea)
    end
end

local SELECT_MIX = 0.16

local function ApplyRowBackdrop(bg, selected, active, color)
    if selected and active then
        SetBoxColors(bg, ROW_CORNER,
            SELECT_BASE[1] * (1 - SELECT_MIX) + color[1] * SELECT_MIX,
            SELECT_BASE[2] * (1 - SELECT_MIX) + color[2] * SELECT_MIX,
            SELECT_BASE[3] * (1 - SELECT_MIX) + color[3] * SELECT_MIX, 0.95,
            0, 0, 0, 0)
    else
        SetBoxColors(bg, ROW_CORNER, 0, 0, 0, 0, 0, 0, 0, 0)
    end
end

local function ApplyPane(control, color, edgeAlpha)
    if not control then return end
    SetBoxColors(control, PANE_CORNER,
        PANE_CENTER[1], PANE_CENTER[2], PANE_CENTER[3], S.paneAlpha,
        color[1], color[2], color[3], edgeAlpha)
end

local function ColorHex(color)
    return string.format("%02X%02X%02X",
        math.floor(color[1] * 255 + 0.5),
        math.floor(color[2] * 255 + 0.5),
        math.floor(color[3] * 255 + 0.5))
end

local function Tint(text, color)
    return "|c" .. ColorHex(color) .. text .. "|r"
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.PANE_CORNER = PANE_CORNER
P.ROW_CORNER = ROW_CORNER
P.TAB_CORNER = TAB_CORNER
P.VALUE_CORNER = VALUE_CORNER
P.STRIP_CORNER = STRIP_CORNER
P.LiftContent = LiftContent
P.LiftWindow = LiftWindow
P.SetBoxColors = SetBoxColors
P.ApplyRowBackdrop = ApplyRowBackdrop
P.ApplyPane = ApplyPane
P.ColorHex = ColorHex
P.Tint = Tint
