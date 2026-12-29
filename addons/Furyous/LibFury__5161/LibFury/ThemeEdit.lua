-- Text boxes in Fury Night, and T.SkinAll for whole windows made in XML.

local L = LibFury
local Inner = L.inner
local Paint = Inner.Paint

Inner.AddPart(function(T)
    local ESO = T.ESO

    -- Text boxes: every box looks the same, a near-black field with an indigo edge that turns violet
    -- while you type in it. `backdrop` is the box's ZO_EditBackdrop, `edit` the text box inside it
    -- (optional), `edgeColor` an edge color of its own (optional).
    function T.SkinEdit(backdrop, edit, edgeColor)
        -- The ESO theme keeps the game's own text box. Only the room between its soft frame and the
        -- text is set (the frame ran into the text).
        if ESO then
            if not edit or edit.furySkin then return end
            edit.furySkin = true
            edit:SetFont(T.FONT_BODY)
            local ok1, point1, to1, toPoint1, x1, y1 = edit:GetAnchor(0)
            local ok2, point2, to2, toPoint2, x2, y2 = edit:GetAnchor(1)
            if ok1 and ok2 and to1 == backdrop and to2 == backdrop then
                edit:ClearAnchors()
                edit:SetAnchor(point1, backdrop, toPoint1, math.max(x1, 8), y1)
                edit:SetAnchor(point2, backdrop, toPoint2, math.min(x2, -8), y2)
            end
            return
        end
        local skin = backdrop.furyEdit
        if not skin then
            -- The game's own frame is a soft picture that is wider than the box and ran into the text.
            -- It is made see-through, and a flat field with a 1 pixel edge is drawn instead.
            backdrop:SetCenterColor(0, 0, 0, 0)
            backdrop:SetEdgeColor(0, 0, 0, 0)
            local name = backdrop:GetName()
            local level = backdrop:GetDrawLevel()
            local edge = T.Rect(name .. "FuryEdge", backdrop, T.EDGE, DL_CONTROLS, level + 1)
            edge:SetAnchorFill(backdrop)
            local fill = T.Rect(name .. "FuryFill", backdrop, T.VOID, DL_CONTROLS, level + 2)
            fill:SetAnchor(TOPLEFT, backdrop, TOPLEFT, 1, 1)
            fill:SetAnchor(BOTTOMRIGHT, backdrop, BOTTOMRIGHT, -1, -1)
            skin = { edge = edge, level = level }
            backdrop.furyEdit = skin
        end
        skin.rest = edgeColor or T.EDGE   -- the edge while you are not typing in it
        skin.edge:SetColor(skin.rest:UnpackRGBA())
        if not edit or edit.furySkin then return end
        edit.furySkin = true
        edit:SetColor(T.TEXT:UnpackRGBA())
        -- The typed text and the grey hint in the box use the header font too.
        edit:SetFont(T.FONT_BODY)
        edit:SetDrawLayer(DL_CONTROLS)
        edit:SetDrawLevel(skin.level + 3)
        -- Room between the edge and the text: at least 8 pixels left and right.
        local ok1, point1, to1, toPoint1, x1, y1 = edit:GetAnchor(0)
        local ok2, point2, to2, toPoint2, x2, y2 = edit:GetAnchor(1)
        if ok1 and ok2 and to1 == backdrop and to2 == backdrop then
            edit:ClearAnchors()
            edit:SetAnchor(point1, backdrop, toPoint1, math.max(x1, 8), y1)
            edit:SetAnchor(point2, backdrop, toPoint2, math.min(x2, -8), y2)
        end
        edit:SetHandler("OnFocusGained", function() skin.edge:SetColor(T.VIOLET:UnpackRGBA()) end, "FuryNight")
        edit:SetHandler("OnFocusLost", function() skin.edge:SetColor(skin.rest:UnpackRGBA()) end, "FuryNight")
    end

    -- For windows made in XML, whose fonts and colors are written there. In the ESO
    -- theme each named child gets a theme font and color; Fury's theme leaves them as they are.
    -- styles = { ChildName = { "FONT_BODY", "SUB" }, ... } (either part may be false).
    function T.Restyle(parent, styles)
        if not ESO then return end
        for name, style in pairs(styles) do
            local child = parent:GetNamedChild(name)
            if child then
                if style[1] then child:SetFont(T[style[1]]) end
                if style[2] then Paint(child, T[style[2]]) end
            end
        end
    end
end)

-- A whole window at once: every text button under `control` gets the Fury Night look and every
-- text box its dark field, for windows whose buttons are made in XML. Buttons with no text (close,
-- gear, check boxes) and tabs are left alone.
local function EditIn(backdrop)
    local edit
    for j = 1, backdrop:GetNumChildren() do
        local inner = backdrop:GetChild(j)
        if inner:GetType() == CT_EDITBOX then edit = inner end
    end
    return edit
end

Inner.AddPart(function(T)
    function T.SkinAll(control, kinds)
        for i = 1, control:GetNumChildren() do
            local child = control:GetChild(i)
            local kind = child:GetType()
            if kind == CT_BUTTON then
                local label = child:GetLabelControl()
                if label and not child.furyLine and not child.furySkin and (label:GetText() or "") ~= "" then
                    T.SkinButton(child, kinds and kinds[child])
                end
            elseif kind == CT_BACKDROP then
                local edit = EditIn(child)
                if edit then T.SkinEdit(child, edit) else T.SkinAll(child, kinds) end
            elseif kind == CT_CONTROL or kind == CT_SCROLL then
                T.SkinAll(child, kinds)
            end
        end
    end
end)
