-- What sits over the game world: the look of a floating panel (T.Hud) and the big alerts (T.Alert, T.Note).

local L = LibFury
local Inner = L.inner
local Paint, SOFT = Inner.Paint, Inner.SOFT

-- soft = no frame: the fill fades out at its left and right side, and the frame shows only while moving.
local HUD_SOFT = 9

Inner.AddPart(function(T)
    -- Floating panels: one look for every panel that sits over the game world (meters, lists,
    -- trackers, markers).
    T.HUD_ALPHA = 0.85
    T.HUD_MOVE_TEXT = GetString(SI_LIBFURY_UNLOCKED_DRAG_TO_MOVE)
    T.FONT_HUD_TAG = T.Font("$(ANTIQUE_FONT)|14|soft-shadow-thick")

    function T.Hud(name, box, soft)
        local hud, fills = {}, {}
        local function Piece(key, color, list)
            local piece = T.Rect(name .. "FuryHud" .. key, box, color, DL_BACKGROUND, 0)
            list[#list + 1] = piece
            return piece
        end
        -- The edges and the word above. A soft box has them only while it is moved, so it makes them then.
        local function MakeEdges()
            hud.top = Piece("Top", T.VIOLET, hud)
            hud.top:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
            hud.top:SetAnchor(TOPRIGHT, box, TOPRIGHT, 0, 0)
            hud.top:SetHeight(2)
            hud.bottom = Piece("Bottom", T.EDGE, hud)
            hud.bottom:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, 0)
            hud.bottom:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, 0)
            hud.bottom:SetHeight(1)
            hud.left = Piece("Left", T.EDGE, hud)
            hud.left:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 2)
            hud.left:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, -1)
            hud.left:SetWidth(1)
            hud.right = Piece("Right", T.EDGE, hud)
            hud.right:SetAnchor(TOPRIGHT, box, TOPRIGHT, 0, 2)
            hud.right:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, -1)
            hud.right:SetWidth(1)
            hud.tag = WINDOW_MANAGER:CreateControl(name .. "FuryHudTag", box, CT_LABEL)
            hud.tag:SetFont(T.FONT_HUD_TAG)
            Paint(hud.tag, T.VIOLET)
            hud.tag:SetText(T.HUD_MOVE_TEXT)
            hud.tag:SetAnchor(BOTTOMLEFT, box, TOPLEFT, 0, -3)
            hud.tag:SetHidden(true)
        end
        if not soft then MakeEdges() end
        local inset = soft and HUD_SOFT or 1
        hud.fill = Piece("Fill", T.PANEL, fills)
        hud.fill:SetAnchor(TOPLEFT, box, TOPLEFT, inset, soft and 0 or 2)
        hud.fill:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -inset, soft and 0 or -1)
        hud.fill:SetAlpha(T.HUD_ALPHA)
        if soft then
            local west, east = Piece("West", T.PANEL, fills), Piece("East", T.PANEL, fills)
            west:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
            west:SetAnchor(BOTTOMRIGHT, box, BOTTOMLEFT, HUD_SOFT, 0)
            east:SetAnchor(TOPLEFT, box, TOPRIGHT, -HUD_SOFT, 0)
            east:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, 0)
            -- the fade is in the picture: its left half row for the west side, its right half row for the east
            west:SetTexture(SOFT)
            west:SetTextureCoords(0, 0.5, 0.5, 0.5)
            east:SetTexture(SOFT)
            east:SetTextureCoords(0.5, 1, 0.5, 0.5)
            west:SetAlpha(T.HUD_ALPHA)
            east:SetAlpha(T.HUD_ALPHA)
        end

        function hud.Set(back, moving)
            local shown = back == true or moving == true
            for _, piece in ipairs(fills) do piece:SetHidden(not shown) end
            hud.fill:SetAlpha(T.HUD_ALPHA)
            if moving == true and not hud.tag then MakeEdges() end
            if not hud.tag then return end
            for _, piece in ipairs(hud) do piece:SetHidden(not (moving == true or back == true and not soft)) end
            local frame = (moving == true) and T.VIOLET or T.EDGE
            Paint(hud.bottom, frame)
            Paint(hud.left, frame)
            Paint(hud.right, frame)
            hud.tag:SetHidden(moving ~= true)
        end
        hud.Set(false, false)
        return hud
    end
end)

Inner.AddPart(function(T, K)
    local CHAT, GLYPH, PRIVATE = K.CHAT, K.GLYPH, K.PRIVATE

    -- Big on-screen alerts: one line of Prose Antique 40 with an outline over a soft violet wash, a
    -- short line under it colored by how urgent it is, an optional smaller second line, and a quick
    -- fade out.
    T.ALERT_FADE_MS = 250

    -- In combat the screen tint is left off, so the fight stays clear; `tint` true keeps it (the Tank
    -- Toolset Qualification test, which is meant to show mid-fight).
    function T.Alert(text, level, ms, sub, tint)
        if PRIVATE and L:IsStealth() then return end   -- quiet in Stealth mode
        text, sub = L:Scrub(text), L:Scrub(sub)
        L:PushAlert(T, CHAT, GLYPH, text, level, ms, sub, tint)
    end

    -- T.Note(text, level, ms): a sentence in the same stack as T.Alert, with the addon's icon and
    -- name, in smaller text that wraps, without the screen tint. level as T.Alert; ms is how long it
    -- stays (4000 if left out). Sounds are the addon's own.
    function T.Note(text, level, ms)
        if PRIVATE and L:IsStealth() then return end
        L:PushAlert(T, CHAT, GLYPH, L:Scrub(text), level, ms or 4000, nil, false, true)
    end
end)
