-- Window pieces several addons draw the same way: the frame of a pop-up, the hidden box that hears Enter and
-- Esc, the hidden box a copy is taken from, the slow glow around a button and the button of a drop-down.

local L = LibFury

L.inner.AddPart(function(T)
    -- A window with a thin edge, the dark panel color and a violet line along its top.
    function T.PanelFrame(win, name)
        local edge = T.Rect(name .. "Edge", win, T.EDGE, DL_BACKGROUND, 0)
        edge:SetAnchorFill(win)
        local fill = T.Rect(name .. "Fill", win, T.PANEL, DL_BACKGROUND, 1)
        fill:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
        fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -1, -1)
        local line = T.Rect(name .. "Line", win, T.VIOLET, DL_BACKGROUND, 2)
        line:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
        line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -1, 1)
        line:SetHeight(2)
        return win
    end

    -- A hidden pop-up window in the middle of the screen, on the game's pop-up layer (over the Fury windows,
    -- under the game's menus and tooltips), with the frame above.
    function T.PopupWindow(name, width, y)
        local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
        win:SetDrawTier(T.POPUP_TIER)
        win:SetDrawLevel(T.POPUP_LEVEL)
        win:SetDrawLayer(DL_OVERLAY)
        win:SetMouseEnabled(true)
        win:SetClampedToScreen(true)
        win:SetWidth(width)
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, y)
        win:SetHidden(true)
        return T.PanelFrame(win, name)
    end

    local function HiddenBox(name, win, font)
        local box = WINDOW_MANAGER:CreateControl(name, win, CT_EDITBOX)
        box:SetFont(font)
        box:SetDimensions(1, 1)
        box:SetAlpha(0)
        box:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
        return box
    end

    -- Enter and Esc for a pop-up: an invisible text box that holds the keyboard while the pop-up is open.
    function T.KeyCatcher(name, win, onEnter, onEscape)
        local keys = HiddenBox(name, win, T.FONT_BODY)
        if onEnter then keys:SetHandler("OnEnter", onEnter) end
        keys:SetHandler("OnEscape", onEscape)
        keys:SetHandler("OnTextChanged", function(self) if self:GetText() ~= "" then self:SetText("") end end)
        win:SetHandler("OnMouseUp", function() keys:TakeFocus() end)
        return keys
    end

    -- The box Ctrl+C copies from when the text shown is not the text to copy. While it has the keyboard, the
    -- shown text turns violet.
    function T.CopySource(name, win, shown, maxChars)
        local box = HiddenBox(name, win, T.Font(L.FONT_18))
        box:SetMultiLine(true)
        box:SetNewLineEnabled(true)
        box:SetMaxInputChars(maxChars)
        box:SetHandler("OnFocusGained", function() T.Paint(shown, T.VIOLET) end)
        box:SetHandler("OnFocusLost", function() T.Paint(shown, T.TEXT) end)
        box:SetHandler("OnEscape", function(self) self:LoseFocus() end)
        return box
    end
end)

L.inner.AddPart(function(T)
    -- A frame of light `out` around a button, `thick` wide.
    local function Ring(parent, button, out, thick, color)
        local ring = WINDOW_MANAGER:CreateControl("$(parent)Glow", parent, CT_BACKDROP)
        ring:SetAnchor(TOPLEFT, button, TOPLEFT, -out, -out)
        ring:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, out, out)
        ring:SetEdgeTexture("", 1, 1, thick, 0)
        ring:SetCenterColor(0, 0, 0, 0)
        ring:SetEdgeColor(color:UnpackRGBA())
        return ring
    end

    -- A soft light that slowly fades in and out around a button. Made the first time it is turned on.
    -- wide: two paler rings more around it.
    local GLOW_MS = 1300
    function T.Glow(button, on, color, wide)
        local glow = button.furyGlow
        if not glow then
            if not on then return end
            glow = Ring(button, button, 3, 2, color)
            if wide then
                local middle = Ring(glow, button, 5, 2, color)
                middle:SetAlpha(0.5)
                Ring(middle, button, 7, 2, color):SetAlpha(0.4)
            end
            local timeline = ANIMATION_MANAGER:CreateTimeline()
            local fade = timeline:InsertAnimation(ANIMATION_ALPHA, glow, 0)
            fade:SetAlphaValues(0.1, 0.9)
            fade:SetDuration(GLOW_MS)
            fade:SetEasingFunction(ZO_EaseInOutQuadratic)
            timeline:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)
            button.furyGlow, button.furyGlowAnim = glow, timeline
        end
        on = on == true
        if button.furyGlowOn == on then return end
        button.furyGlowOn = on
        glow:SetHidden(not on)
        if on then button.furyGlowAnim:PlayFromStart() else button.furyGlowAnim:Stop() end
    end

    -- Makes a button from a window file the button of a drop-down (T.SetDrop fills it). Its hover text is `tip`
    -- (a text or a function), or else the tip given to T.SetDrop, with the hint for picking several.
    local function OpenDrop(button)
        local d = button.furyDrop
        if d then
            T.HideTip()
            T.ShowChoices(button, d.choices, d.value, d.onPick, d)
        end
    end
    function T.DropButton(button, tip)
        if button.furyDropReady then return button end
        button.furyDropReady = true
        T.SkinButton(button)
        button:SetHandler("OnClicked", OpenDrop)
        T.Tip(button, tip or function()
            local d = button.furyDrop
            if not d then return nil end
            return d.multi and d.tip and (d.tip .. "\n" .. T.MULTI_HINT) or d.tip
        end)
        return button
    end
end)
