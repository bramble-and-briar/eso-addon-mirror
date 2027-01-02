-- Drawing: plain rectangles, fades, and the worn, soft-edged panel behind every Fury window.

local L = LibFury
local Inner = L.inner

local function Paint(control, color)
    control:SetColor(color:UnpackRGBA())
end

local SOFT = "LibFury/Art/Soft.dds"   -- white, full in its middle, fading out to its edge

-- A color with its own alpha at each corner of a texture (tl, tr, bl, br: 0 to 1).
local function Corners(texture, color, tl, tr, bl, br)
    local r, g, b = color:UnpackRGB()
    texture:SetColor(1, 1, 1, 1)
    texture:SetVertexColors(VERTEX_POINTS_TOPLEFT, r, g, b, tl)
    texture:SetVertexColors(VERTEX_POINTS_TOPRIGHT, r, g, b, tr)
    texture:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, r, g, b, bl)
    texture:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, r, g, b, br)
end

Inner.Paint, Inner.Corners, Inner.SOFT = Paint, Corners, SOFT

Inner.AddPart(function(T)
    T.Paint, T.Corners = Paint, Corners

    -- Plain colored rectangle (a texture with no file draws as a solid block).
    function T.Rect(name, parent, color, layer, level)
        local t = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
        t:SetDrawLayer(layer or DL_BACKGROUND)
        t:SetDrawLevel(level or 1)
        Paint(t, color)
        return t
    end

    -- Vertical fade from one color to another on a texture.
    function T.Fade(texture, top, bottom)
        local r1, g1, b1, a1 = top:UnpackRGBA()
        local r2, g2, b2, a2 = bottom:UnpackRGBA()
        texture:SetColor(1, 1, 1, 1)
        texture:SetVertexColors(VERTEX_POINTS_TOPLEFT, r1, g1, b1, a1)
        texture:SetVertexColors(VERTEX_POINTS_TOPRIGHT, r1, g1, b1, a1)
        texture:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, r2, g2, b2, a2)
        texture:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, r2, g2, b2, a2)
    end

    -- A soft halo around a control, `out` wide, from our own picture (Art/Soft.dds: white, fading out from
    -- its middle). The picture carries the fade, so it does not depend on the corners' own transparency.
    -- Returns a function: a color with its strength shows the halo, nil hides it.
    function T.Halo(name, control, out)
        local pieces = {}
        local function Piece(key, from, x1, y1, to, x2, y2, left, right, top, bottom)
            local piece = T.Rect(name .. "Halo" .. key, control, T.TEXT, DL_BACKGROUND, 0)
            piece:SetTexture(SOFT)
            piece:SetTextureCoords(left, right, top, bottom)
            piece:SetAnchor(TOPLEFT, control, from, x1, y1)
            piece:SetAnchor(BOTTOMRIGHT, control, to, x2, y2)
            pieces[#pieces + 1] = piece
        end
        Piece("Top", TOPLEFT, 0, -out, TOPRIGHT, 0, 0, 0.5, 0.5, 0, 0.5)
        Piece("Bottom", BOTTOMLEFT, 0, 0, BOTTOMRIGHT, 0, out, 0.5, 0.5, 0.5, 1)
        Piece("Left", TOPLEFT, -out, 0, BOTTOMLEFT, 0, 0, 0, 0.5, 0.5, 0.5)
        Piece("Right", TOPRIGHT, 0, 0, BOTTOMRIGHT, out, 0, 0.5, 1, 0.5, 0.5)
        Piece("TopLeft", TOPLEFT, -out, -out, TOPLEFT, 0, 0, 0, 0.5, 0, 0.5)
        Piece("TopRight", TOPRIGHT, 0, -out, TOPRIGHT, out, 0, 0.5, 1, 0, 0.5)
        Piece("BottomLeft", BOTTOMLEFT, -out, 0, BOTTOMLEFT, 0, out, 0, 0.5, 0.5, 1)
        Piece("BottomRight", BOTTOMRIGHT, 0, 0, BOTTOMRIGHT, out, out, 0.5, 1, 0.5, 1)
        return function(color)
            for _, piece in ipairs(pieces) do
                piece:SetHidden(color == nil)
                if color then Paint(piece, color) end
            end
        end
    end

    -- A line that is `color` at its left end and fades out to the right (page titles, row lights).
    function T.FadeRight(texture, color, alpha)
        Corners(texture, color, alpha or 1, 0, alpha or 1, 0)
    end
end)

-- The window background (look "E"): no frame line. The panel color fades out into the game over
-- its last pixels on every side, and a worn, grainy texture of our own lies over it. It reaches
-- SOFT_OUT pixels past the window and is solid from SOFT_IN pixels inside it.
local WORN = "LibFury/Art/Worn.dds"
local SOFT_OUT, SOFT_IN = 14, 18
Inner.SOFT_OUT = SOFT_OUT

Inner.AddPart(function(T)
    T.PANEL_ALPHA = 0.97

    function T.SoftBack(win)
        local name = win:GetName() .. "ThemeSoft"
        -- The ESO theme uses the game's own window backdrop.
        if T.ESO then
            -- A dark fill under it, because the game's backdrop alone lets windows behind show
            -- through.
            local fill = WINDOW_MANAGER:CreateControl(name .. "Fill", win, CT_TEXTURE)
            fill:SetDrawLayer(DL_BACKGROUND)
            fill:SetDrawLevel(0)
            fill:SetAnchor(TOPLEFT, win, TOPLEFT, 4, 4)
            fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -4, -4)
            local pr, pg, pb = T.PANEL:UnpackRGB()
            fill:SetColor(pr, pg, pb, T.PANEL_ALPHA or 0.97)
            local back = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Game", win, "ZO_DefaultBackdrop")
            back:SetDrawLayer(DL_BACKGROUND)
            back:SetDrawLevel(1)
            -- The backdrop's dark middle lay over item icons and other pictures in the window and made
            -- them look faded. The dark fill above already does that job, so only the game's frame is
            -- kept.
            back:SetCenterColor(0, 0, 0, 0)
            return
        end
        local a = T.PANEL_ALPHA
        local function Piece(key, level)
            local t = WINDOW_MANAGER:CreateControl(name .. key, win, CT_TEXTURE)
            t:SetDrawLayer(DL_BACKGROUND)
            t:SetDrawLevel(level or 0)
            return t
        end
        local mid = Piece("Mid")
        mid:SetAnchor(TOPLEFT, win, TOPLEFT, SOFT_IN, SOFT_IN)
        mid:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SOFT_IN, -SOFT_IN)
        local pr, pg, pb = T.PANEL:UnpackRGB()
        mid:SetColor(pr, pg, pb, a)
        -- The four sides: solid at the middle piece, nothing at the outer edge.
        local top = Piece("Top")
        top:SetAnchor(TOPLEFT, win, TOPLEFT, SOFT_IN, -SOFT_OUT)
        top:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, -SOFT_IN, SOFT_IN)
        Corners(top, T.PANEL, 0, 0, a, a)
        local bottom = Piece("Bottom")
        bottom:SetAnchor(TOPLEFT, win, BOTTOMLEFT, SOFT_IN, -SOFT_IN)
        bottom:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SOFT_IN, SOFT_OUT)
        Corners(bottom, T.PANEL, a, a, 0, 0)
        local left = Piece("Left")
        left:SetAnchor(TOPLEFT, win, TOPLEFT, -SOFT_OUT, SOFT_IN)
        left:SetAnchor(BOTTOMRIGHT, win, BOTTOMLEFT, SOFT_IN, -SOFT_IN)
        Corners(left, T.PANEL, 0, a, 0, a)
        local right = Piece("Right")
        right:SetAnchor(TOPLEFT, win, TOPRIGHT, -SOFT_IN, SOFT_IN)
        right:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, SOFT_OUT, -SOFT_IN)
        Corners(right, T.PANEL, a, 0, a, 0)
        -- The four corners: solid only at the corner that touches the middle piece.
        local tl = Piece("TL")
        tl:SetAnchor(TOPLEFT, win, TOPLEFT, -SOFT_OUT, -SOFT_OUT)
        tl:SetAnchor(BOTTOMRIGHT, win, TOPLEFT, SOFT_IN, SOFT_IN)
        Corners(tl, T.PANEL, 0, 0, 0, a)
        local tr = Piece("TR")
        tr:SetAnchor(TOPLEFT, win, TOPRIGHT, -SOFT_IN, -SOFT_OUT)
        tr:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, SOFT_OUT, SOFT_IN)
        Corners(tr, T.PANEL, 0, 0, a, 0)
        local bl = Piece("BL")
        bl:SetAnchor(TOPLEFT, win, BOTTOMLEFT, -SOFT_OUT, -SOFT_IN)
        bl:SetAnchor(BOTTOMRIGHT, win, BOTTOMLEFT, SOFT_IN, SOFT_OUT)
        Corners(bl, T.PANEL, 0, a, 0, 0)
        local br = Piece("BR")
        br:SetAnchor(TOPLEFT, win, BOTTOMRIGHT, -SOFT_IN, -SOFT_IN)
        br:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, SOFT_OUT, SOFT_OUT)
        Corners(br, T.PANEL, a, 0, 0, 0)
        -- The wear: our own picture (Art/Worn.dds), light violet scuffs and grain that fade out at
        -- its own edges, so it needs no fading here.
        local worn = Piece("Worn", 1)
        worn:SetTexture(WORN)
        worn:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
        worn:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 0, 0)
    end
end)
