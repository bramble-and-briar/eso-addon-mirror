-- Hover tips: our own tip box in Fury Night colors (dark, indigo edge, violet line on top) in
-- place of the game's. Shown above the control, or below it when there is no room. `text` is a
-- text, or { title = "...", text = "..." } for a tip with a heading.

local L = LibFury
local Inner = L.inner
local Paint = Inner.Paint

local TIP_MAX, TIP_PAD = 340, 10
local TIP_WATCH_MS = 100

local function NewTipBox(T, name)
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetDrawLevel(10)
    win:SetMouseEnabled(false)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local edge = T.Rect(name .. "Edge", win, T.EDGE, DL_OVERLAY, 10)
    edge:SetAnchorFill(win)
    local fill = T.Rect(name .. "Fill", win, T.VOID, DL_OVERLAY, 11)
    fill:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
    fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -1, -1)
    fill:SetAlpha(0.97)
    local line = T.Rect(name .. "Line", win, T.VIOLET, DL_OVERLAY, 12)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
    line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -1, 1)
    line:SetHeight(2)
    local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    title:SetFont(T.FONT_HEADER)
    title:SetDrawLayer(DL_OVERLAY)
    title:SetDrawLevel(13)
    Paint(title, T.VIOLET)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, TIP_PAD + 2, TIP_PAD)
    local body = WINDOW_MANAGER:CreateControl(name .. "Text", win, CT_LABEL)
    body:SetFont(T.Font(L.FONT_16))
    body:SetDrawLayer(DL_OVERLAY)
    body:SetDrawLevel(13)
    Paint(body, T.TEXT)
    local tip = { win = win, title = title, body = body }
    -- A tip never outlives what it belongs to: when that control goes away (its window closed,
    -- the menu shut), the tip goes with it.
    local watchAt = 0
    win:SetHandler("OnUpdate", function()
        local now = GetFrameTimeMilliseconds()
        if now < watchAt then return end
        watchAt = now + TIP_WATCH_MS
        if tip.watch and tip.watch:IsHidden() then T.HideTip() end
    end)
    return tip
end

-- Fills the tip box and sizes it to its text. Returns its height.
local function FillTip(box, text)
    local heading, words = nil, text
    if type(text) == "table" then heading, words = text.title, text.text end
    heading, words = L:Scrub(heading), L:Scrub(words)   -- hidden accounts read "Hidden"
    local width = 0
    box.title:SetHidden(not heading)
    if heading then
        box.title:SetWidth(TIP_MAX)
        box.title:SetText(heading)
        width = box.title:GetTextWidth()
    end
    box.body:ClearAnchors()
    if heading then
        box.body:SetAnchor(TOPLEFT, box.title, BOTTOMLEFT, 0, 4)
    else
        box.body:SetAnchor(TOPLEFT, box.win, TOPLEFT, TIP_PAD + 2, TIP_PAD)
    end
    box.body:SetWidth(TIP_MAX)
    box.body:SetText(words or "")
    width = zo_min(TIP_MAX, zo_max(width, box.body:GetTextWidth()) + 2)
    box.body:SetWidth(width)
    box.title:SetWidth(width)
    local height = box.body:GetTextHeight() + 2 * TIP_PAD
    if heading then height = height + box.title:GetTextHeight() + 4 end
    box.win:SetDimensions(width + 2 * TIP_PAD + 4, height)
    return height
end

Inner.AddPart(function(T, K)
    local LightButton = T.LightButton
    local tip, tipOwner

    local function TipBox()
        if not tip then tip = NewTipBox(T, K.ADDON_NAME .. "FuryTip") end
        return tip
    end

    local function Own(control)
        if tipOwner and tipOwner ~= control then LightButton(tipOwner, false) end
        tipOwner = control
        if control and control.furySkin then LightButton(control, true) end
    end

    -- The tip at a place of your choosing: (point, relativeTo, relativePoint, x, y) as in SetAnchor.
    function T.ShowTipAt(owner, text, point, relativeTo, relativePoint, x, y)
        if not text or text == "" then return end
        local box = TipBox()
        FillTip(box, text)
        box.win:ClearAnchors()
        box.win:SetAnchor(point, relativeTo, relativePoint, x or 0, y or 0)
        box.watch = owner or relativeTo
        box.win:SetHidden(false)
        Own(owner)
    end

    local function ShowTip(control, text)
        if not text or text == "" then return end
        local box = TipBox()
        local height = FillTip(box, text)
        box.win:ClearAnchors()
        if (control:GetTop() or 0) - height - 10 < 0 then
            box.win:SetAnchor(TOP, control, BOTTOM, 0, 6)
        else
            box.win:SetAnchor(BOTTOM, control, TOP, 0, -6)
        end
        box.watch = control
        box.win:SetHidden(false)
        Own(control)
    end
    local function HideTip()
        if tip then
            tip.watch = nil
            tip.win:SetHidden(true)
        end
        Own(nil)
    end
    T.ShowTip, T.HideTip = ShowTip, HideTip

    -- A hover tip on any control. `tip` is a text, or a function that returns one when the mouse comes
    -- in. The tip is kept on the control and shown by one shared handler (control.libFuryTip).
    local function TipEnter(self)
        local text = self.libFuryTip
        if type(text) == "function" then text = text() end
        ShowTip(self, text)
    end
    function T.Tip(control, tip)
        control.libFuryTip = tip
        if control:GetHandler("OnMouseEnter") == TipEnter and control:GetHandler("OnMouseExit") == HideTip then
            return
        end
        control:SetHandler("OnMouseEnter", TipEnter)
        control:SetHandler("OnMouseExit", HideTip)
    end
end)
