-- Buttons: the flat Fury Night ones, and the game's stone ones in the ESO theme. Text that is too wide for its
-- button gets a smaller size of the same font.

local L = LibFury
local Inner = L.inner
local Paint = Inner.Paint

-- Buttons: flat Fury Night buttons in place of the game's stone ones.
local function C(hex) return ZO_ColorDef:New(hex) end

-- Text wider than the room it has gets a smaller size of the same font, down to 13, instead of
-- being cut off. Longer words in other languages are the usual cause.
local FIT_MIN = 13
local function TextWidth(label, text)
    return label:GetStringWidth(text) / GetUIGlobalScale()
end

Inner.TextWidth = TextWidth

Inner.AddPart(function(T, K)
    T.BUTTON = {
        normal = { top = C("352E78"), bottom = C("131028"), topOn = C("463C9A"), bottomOn = C("1B1740"),
                   edge = ZO_ColorDef:New(0.29, 0.24, 0.60, 0.55), edgeOn = ZO_ColorDef:New(0.63, 0.55, 1, 0.8),
                   text = ZO_ColorDef:New("D9D2FF"), textOn = T.TEXT },
        main   = { top = C("B9A9FF"), bottom = C("7D69DC"), topOn = C("CFC3FF"), bottomOn = C("9280EA"),
                   edge = T.VIOLET, edgeOn = ZO_ColorDef:New("CFC3FF"), text = T.PANEL, textOn = T.VOID,
                   font = T.FONT_BUTTON_LIGHT },
        danger = { top = C("3A1830"), bottom = C("1F0F1C"), topOn = C("4D1E3D"), bottomOn = C("2B1426"),
                   edge = ZO_ColorDef:New(0.48, 0.20, 0.27, 0.7), edgeOn = T.BAD, text = T.BAD, textOn = ZO_ColorDef:New("FFA3B5") },
    }

    local function LightButton(button, on)
        local skin = button.furySkin
        -- A skinned edit box marks itself with furySkin = true (no button skin to light).
        if type(skin) ~= "table" then return end
        local style = skin.style
        if button:GetState() == BSTATE_DISABLED then
            on = false
            -- grey words can't be read on the bright button
            if style == T.BUTTON.main then style = T.BUTTON.normal end
        end
        T.Fade(skin.fill, on and style.topOn or style.top, on and style.bottomOn or style.bottom)
        skin.edge:SetColor((on and style.edgeOn or style.edge):UnpackRGBA())
    end
    T.LightButton = LightButton

    -- Only added: how wide `text` would be in this label's font, in UI units. The game's
    -- GetStringWidth answers in pixels, which only equal UI units on a 1080p screen at UI scale 1;
    -- sizes and anchors are always UI units.
    T.TextWidth = TextWidth
    function T.FitFont(control, font, room)
        local label = control.GetLabelControl and control:GetLabelControl() or control
        control:SetFont(font)
        local text = label:GetText()
        if not room or room <= 0 or text == "" or TextWidth(label, text) <= room then return font end
        local face, size, rest = string.match(font, "^(.-)|(%d+)(.*)$")
        size = tonumber(size)
        if not size then return font end
        local fitted = font
        while size > FIT_MIN do
            size = size - 1
            fitted = face .. "|" .. size .. rest
            control:SetFont(fitted)
            if TextWidth(label, text) <= room then break end
        end
        return fitted
    end

    local function FitButton(button)
        local skin = button.furySkin
        if skin and skin.style then
            T.FitFont(button, skin.style.font or T.FONT_BODY, button:GetWidth() - 10)
        end
    end

    -- Wraps the button's own SetText, SetWidth and SetDimensions so it fits again after each
    -- (the game does the same for its font-adjusting labels: label.SetText = ...).
    local FIT_METHODS = { "SetText", "SetWidth", "SetDimensions" }
    local function WatchFit(button)
        for _, method in ipairs(FIT_METHODS) do
            local original = button[method]
            button[method] = function(self, ...)
                original(self, ...)
                FitButton(self)
            end
        end
        -- A template button (furyOwn) is told by its template when it shows.
        if button.furyOwn then
            button.furyShown = FitButton
        else
            button:SetHandler("OnEffectivelyShown", FitButton, "FuryFit")
        end
    end
    -- A main button is only bright while it can be pressed, so it is painted again when that changes.
    local STATE_METHODS = { "SetEnabled", "SetState" }
    local function WatchState(button)
        if button.furyStateWatched then return end
        button.furyStateWatched = true
        for _, method in ipairs(STATE_METHODS) do
            local original = button[method]
            button[method] = function(self, ...)
                original(self, ...)
                LightButton(self, false)
            end
        end
    end
    K.FitButton, K.WatchFit, K.WatchState = FitButton, WatchFit, WatchState
end)

-- The ESO theme keeps the game's own stone button and its text colors; a "danger" button keeps its
-- red words. A button made without the game's button art gets it here.
local GAME_BUTTON = "EsoUI/Art/Buttons/ESO_buttonLarge_"
local function GameButton(T, button, kind)
    if not button.furyGame then
        button.furyGame = true
        button:SetNormalTexture(GAME_BUTTON .. "normal.dds")
        button:SetPressedTexture("EsoUI/Art/Buttons/ESO_buttonlLarge_mouseDown.dds")
        button:SetMouseOverTexture(GAME_BUTTON .. "mouseOver.dds")
        button:SetDisabledTexture(GAME_BUTTON .. "disabled.dds")
    end
    button:SetFont(T.FONT_BOLD)
    local text = kind == "danger" and T.BAD or ZO_NORMAL_TEXT
    button:SetNormalFontColor(text:UnpackRGBA())
    button:SetMouseOverFontColor((kind == "danger" and T.BAD or ZO_HIGHLIGHT_TEXT):UnpackRGBA())
    button:SetPressedFontColor((kind == "danger" and T.BAD or ZO_SELECTED_TEXT):UnpackRGBA())
    button:SetDisabledFontColor(ZO_DISABLED_TEXT:UnpackRGBA())
    button:SetDisabledPressedFontColor(ZO_DISABLED_TEXT:UnpackRGBA())
    return button
end

Inner.AddPart(function(T, K)
    local LightButton, FitButton, WatchFit, WatchState = T.LightButton, K.FitButton, K.WatchFit, K.WatchState

    -- A Fury-skinned T.Button keeps its tip in button.furyButtonTip and shows it from the hover-light
    -- handlers it already has, instead of two more handlers per button (each SetHandler is costly when
    -- a window is first built).
    local function SkinnedEnter(self)
        LightButton(self, true)
        local tip = self.furyButtonTip
        if tip ~= nil and not self:GetHandler("OnMouseEnter") then
            if type(tip) == "function" then tip = tip() end
            T.ShowTip(self, tip)
        end
    end

    local function SkinnedExit(self)
        LightButton(self, false)
        if self.furyButtonTip ~= nil and not self:GetHandler("OnMouseExit") then T.HideTip() end
    end

    function T.SkinButton(button, kind)
        if T.ESO then return GameButton(T, button, kind) end
        local style = T.BUTTON[kind or "normal"] or T.BUTTON.normal
        local skin = button.furySkin
        if not skin then
            button:SetNormalTexture("")
            button:SetPressedTexture("")
            button:SetMouseOverTexture("")
            button:SetDisabledTexture("")
            button:SetDisabledPressedTexture("")
            if button.furyOwn then
                -- From the template: the edge and fill came with it, and it calls these two itself.
                skin = { edge = button:GetNamedChild("FuryEdge"), fill = button:GetNamedChild("FuryFill") }
                Paint(skin.fill, style.top)
                button.furyEnter, button.furyExit = SkinnedEnter, SkinnedExit
            else
                local name = button:GetName()
                local edge = T.Rect(name .. "FuryEdge", button, style.edge, DL_CONTROLS, 3)
                edge:SetAnchorFill(button)
                local fill = T.Rect(name .. "FuryFill", button, style.top, DL_CONTROLS, 4)
                fill:SetAnchor(TOPLEFT, button, TOPLEFT, 1, 1)
                fill:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -1, -1)
                skin = { edge = edge, fill = fill }
                -- Under a name of their own, so the button's other handlers (its tip) stay as they are.
                button:SetHandler("OnMouseEnter", SkinnedEnter, "FuryNight")
                button:SetHandler("OnMouseExit", SkinnedExit, "FuryNight")
            end
            button.furySkin = skin
            WatchFit(button)
        end
        skin.style = style
        if style == T.BUTTON.main then WatchState(button) end
        FitButton(button)
        button:SetDrawLayer(DL_CONTROLS)
        button:SetDrawLevel(5)
        button:SetNormalFontColor(style.text:UnpackRGBA())
        button:SetMouseOverFontColor(style.textOn:UnpackRGBA())
        button:SetPressedFontColor(style.textOn:UnpackRGBA())
        button:SetDisabledFontColor(T.MUTED:UnpackRGBA())
        button:SetDisabledPressedFontColor(T.MUTED:UnpackRGBA())
        LightButton(button, false)
        return button
    end

    -- A new button: name, parent, text, what a click does, its hover tip and its kind.
    function T.Button(name, parent, text, onClick, tip, kind)
        local button
        if T.ESO then
            button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_DefaultButton")
            button:SetHandler("OnClicked", onClick)
        else
            button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "LibFuryButton")
            button.furyOwn = { OnClicked = onClick }
            button.furyGameSet, button.furyGameGet = button.SetHandler, button.GetHandler
            button.SetHandler, button.GetHandler = L.Btn.SetHandler, L.Btn.GetHandler
        end
        button:SetDimensions(140, 28)
        button:SetText(text)
        T.SkinButton(button, kind)
        if tip then
            -- A Fury-skinned button shows its tip from its own hover handlers.
            if type(button.furySkin) == "table" then button.furyButtonTip = tip else T.Tip(button, tip) end
        end
        return button
    end
end)
