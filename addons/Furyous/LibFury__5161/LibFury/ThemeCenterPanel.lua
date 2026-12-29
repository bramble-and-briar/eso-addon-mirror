-- "Fury's Command Center isn't installed": a small panel beside the window, on the side where the Fury sidebar
-- used to be, with how to get it. It only shows while the window is open, never pops up by itself, and "Don't
-- show again" hides it in every Fury addon.

local L = LibFury
local Inner = L.inner
local Paint = Inner.Paint

local CC_NAME = "Fury's Command Center"
local CC_URL = "https://www.esoui.com/downloads/info5131-FurysCommandCenter.html"
local PANEL_W, PANEL_PAD, PANEL_GAP = 250, 12, 6

-- True when "Don't show again" was pressed here or in another Fury addon.
local function PanelDismissed(T)
    if T.saved and T.saved.ccPanelOff then return true end
    for _, theme in ipairs(L.themes) do
        if theme ~= T and type(theme.saved) == "table" and theme.saved.ccPanelOff then return true end
    end
    return false
end

-- Left of the window, or right of it when there is no room on the left.
local function PlacePanel(win, panel)
    panel:ClearAnchors()
    if (win:GetLeft() or 0) < PANEL_W + PANEL_GAP then
        panel:SetAnchor(TOPLEFT, win, TOPRIGHT, PANEL_GAP, 0)
    else
        panel:SetAnchor(TOPRIGHT, win, TOPLEFT, -PANEL_GAP, 0)
    end
end

-- A window of its own, as the resize grips got. As a child of the window it sat outside the
-- window's bounds, where the game sends no mouse, so its buttons and "Don't show again" could
-- not be pressed.
local function MakePanel(T, win, name)
    local panel = WINDOW_MANAGER:CreateTopLevelWindow(name)
    panel:SetWidth(PANEL_W)
    panel:SetMouseEnabled(true)
    panel:SetDrawTier(win:GetDrawTier())
    panel:SetDrawLevel(win:GetDrawLevel())
    panel:SetHidden(win:IsHidden())
    win.furyCCPanel = panel
    return T.PanelFrame(panel, name)
end

-- The panel's words and buttons, one under the other. Sets its height.
local function FillPanel(T, panel, name)
    local width = PANEL_W - 2 * PANEL_PAD
    local height, previous = PANEL_PAD, nil
    local function Place(control, h, gap)
        if previous then
            control:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, gap)
            height = height + gap
        else
            control:SetAnchor(TOPLEFT, panel, TOPLEFT, PANEL_PAD, PANEL_PAD)
        end
        previous = control
        height = height + h
    end
    local count = 0
    local function Text(text, font, color, gap)
        count = count + 1
        local label = WINDOW_MANAGER:CreateControl(name .. "Text" .. count, panel, CT_LABEL)
        label:SetFont(font)
        label:SetWidth(width)
        Paint(label, color)
        label:SetText(text)
        Place(label, label:GetTextHeight(), gap)
        return label
    end
    local function Button(text, tip, onClick, gap)
        count = count + 1
        local button = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Button" .. count, panel, "ZO_DefaultButton")
        button:SetDimensions(width, 28)
        button:SetText(text)
        button:SetHandler("OnClicked", onClick)
        T.SkinButton(button)
        T.Tip(button, tip)
        Place(button, 28, gap)
        return button
    end

    Text(CC_NAME, T.FONT_HEADER, T.VIOLET, 0)
    Text(GetString(SI_LIBFURY_ONE_SMALL_STRIP_AND_ONE_PAGE_2),
        T.Font(L.FONT_16), T.SUB, 6)
    Text(GetString(SI_LIBFURY_TO_GET_IT_IN_MINION_SEARCH), T.Font(L.FONT_16), T.TEXT, 10)
    Text(CC_NAME, T.Font(L.FONT_18_THICK), T.GOLD, 2)
    Button(GetString(SI_LIBFURY_OPEN_ITS_ESOUI_PAGE), string.format(GetString(SI_LIBFURY_OPENS_THE_ESOUI_PAGE_OF_ADDON), CC_NAME),
        function() RequestOpenUnsafeURL(CC_URL) end, 10)
    Text(GetString(SI_LIBFURY_OR_COPY_THE_LINK_CLICK_THE), T.Font(L.FONT_16), T.MUTED, 10)
    local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(name .. "LinkBg", panel, "ZO_EditBackdrop")
    boxBg:SetDimensions(width, 28)
    Place(boxBg, 28, 4)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Link", boxBg, "ZO_DefaultEditForBackdrop")
    T.SkinEdit(boxBg, box)
    box:SetText(CC_URL)
    box:SetHandler("OnFocusGained", function(self) self:SelectAll() end)
    box:SetHandler("OnMouseUp", function(self) self:SelectAll() end)
    box:SetHandler("OnTextChanged", function(self)
        if self:GetText() ~= CC_URL then self:SetText(CC_URL); self:SelectAll() end
    end)
    box:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    T.Tip(boxBg, string.format(GetString(SI_LIBFURY_THE_LINK_TO_ADDON_ON_ESOUI), CC_NAME))
    Button(GetString(SI_LIBFURY_DON_T_SHOW_AGAIN), string.format(GetString(SI_LIBFURY_HIDES_THIS_PANEL_FOR_GOOD), CC_NAME),
        function()
            if T.saved then T.saved.ccPanelOff = true end
            panel:SetHidden(true)
        end, 12)
    panel:SetHeight(height + PANEL_PAD)
end

Inner.AddPart(function(T, K)
    if K.cfg.isMenu then return end   -- the Command Center itself

    function T.CommandCenterPanel(win)
        if win.furyCCPanel or L:Host() or PanelDismissed(T) then return end
        local name = win:GetName() .. "FuryCC"
        local panel = MakePanel(T, win, name)
        FillPanel(T, panel, name)

        PlacePanel(win, panel)
        -- Named handlers: they sit beside the window's own, which keep working as before.
        win:SetHandler("OnEffectivelyShown", function()
            if PanelDismissed(T) then
                panel:SetHidden(true)
            else
                PlacePanel(win, panel)
                panel:SetHidden(false)
            end
        end, "FuryCC")
        win:SetHandler("OnEffectivelyHidden", function() panel:SetHidden(true) end, "FuryCC")
        win:SetHandler("OnMoveStop", function() PlacePanel(win, panel) end, "FuryCC")
    end
end)
