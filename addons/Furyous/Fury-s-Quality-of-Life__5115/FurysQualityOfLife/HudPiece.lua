-- Fury's Quality of Life - one movable piece on the game screen. Shared by Group frames, Group
-- companions, Resource bars and the Side panel. Each piece is a top-level window that only shows on
-- the game screen (with or without the mouse cursor), never in menus, with the shared "Unlocked: drag
-- to move" frame from LibFury (T.Hud) while it may move.

local QOL = FurysQualityOfLife

function QOL.HudPiece(name, keys, defaultAnchor)
    local piece = {}
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(false)
    win:SetMovable(false)

    local cornerKey = keys.x .. "Corner"   -- true once x/y hold the top left corner

    local function Save()
        local sv = QOL.SV()
        sv[keys.x], sv[keys.y] = zo_round(win:GetLeft()), zo_round(win:GetTop())
        sv[cornerKey] = true
    end
    win:SetHandler("OnMoveStop", Save)

    local body = WINDOW_MANAGER:CreateControl(name .. "Body", win, CT_CONTROL)
    body:SetAnchorFill(win)
    local box = WINDOW_MANAGER:CreateControl(name .. "MoveBox", win, CT_CONTROL)
    box:SetAnchor(TOPLEFT, win, TOPLEFT, -4, -4)
    box:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 4, 4)
    local hud = QOL.Theme.Hud(name, box)

    local fragment = ZO_HUDFadeSceneFragment:New(win)
    local added = false
    body:SetHidden(true)

    piece.win, piece.body, piece.hud = win, body, hud

    function piece.Moving()
        return QOL.SV()[keys.move] == true
    end

    function piece.Place()
        local sv = QOL.SV()
        win:ClearAnchors()
        if sv[keys.x] and sv[keys.y] then
            if not sv[cornerKey] then
                sv[keys.x] = zo_round(sv[keys.x] - win:GetWidth() / 2)
                sv[keys.y] = zo_round(sv[keys.y] - win:GetHeight() / 2)
                sv[cornerKey] = true
            end
            win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv[keys.x], sv[keys.y])
        else
            local a = defaultAnchor
            win:SetAnchor(a[1], GuiRoot, a[2], a[3], a[4])
        end
        local moving = piece.Moving()
        win:SetMovable(moving)
        win:SetMouseEnabled(moving)
        hud.Set(false, moving)
    end

    function piece.Show(on)
        if on and not added then
            HUD_SCENE:AddFragment(fragment)
            HUD_UI_SCENE:AddFragment(fragment)
            added = true
        elseif not on and added then
            HUD_SCENE:RemoveFragment(fragment)
            HUD_UI_SCENE:RemoveFragment(fragment)
            added = false
        end
        body:SetHidden(not on)
        if not on then
            win:SetMouseEnabled(false)
            hud.Set(false, false)
        end
    end

    function piece.DragFrom(control)
        control:SetHandler("OnMouseDown", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT and piece.Moving() then
                QOL.Theme.HideTip()
                win:StartMoving()
            end
        end, "FuryMove")
        control:SetHandler("OnMouseUp", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT and piece.Moving() then
                win:StopMovingOrResizing()
                Save()
            end
        end, "FuryMove")
    end

    return piece
end
