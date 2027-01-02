-- Crafting order: the New order pop-up. Paste the code, look at the pieces, press Add. Also the label and the
-- list of pieces the order window uses. See CraftOrder.lua.

local QOL = FurysQualityOfLife
local I = QOL.orderInner
local NAME, Refresh, Add = I.NAME, I.Refresh, I.Add

local W, H, PAD = 680, 560, 20

function I.Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    return label
end

-- A list of pieces with links to click. An order can have 30 pieces and more, so it scrolls.
-- The caller anchors .scroll.
function I.PieceList(name, page, font, width)
    local T = QOL.Theme
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Scroll", page, "ZO_ScrollContainer")
    local child = scroll:GetNamedChild("ScrollChild")
    local label = I.Label(name, child, font, T.TEXT)
    label:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    label:SetWidth(width)
    label:SetMouseEnabled(true)
    label:SetLinkEnabled(true)
    label:SetHandler("OnLinkMouseUp", function(_, _, link, button)
        ZO_LinkHandler_OnLinkMouseUp(link, button, label)
    end)
    label.scroll = scroll
    return label
end

local Label, PieceList = I.Label, I.PieceList

-- The New order pop-up: the box for the code, its pieces and the Add button

function I.CloseNew()
    I.win.box:LoseFocus()
    I.win.new:SetHidden(true)
    QOL.Theme.HideTip()
end

function I.OpenNew()
    Refresh()
    I.win.new:SetHidden(false)
    I.win.box:TakeFocus()
end

local function MakeNewBox(win, hint)
    local T = QOL.Theme
    local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "BoxBg", win, "ZO_MultiLineEditBackdrop_Keyboard")
    boxBg:SetAnchor(TOPLEFT, hint, BOTTOMLEFT, 0, 10)
    boxBg:SetAnchor(TOPRIGHT, hint, BOTTOMRIGHT, 0, 10)
    boxBg:SetHeight(110)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Box", boxBg, "ZO_DefaultEditMultiLineForBackdrop")
    box:SetFont(T.Font(T.FONT_SMALL))
    box:SetMultiLine(true)
    box:SetNewLineEnabled(true)
    box:SetMaxInputChars(5000)
    box:SetHandler("OnTextChanged", function() Refresh() end)
    box:SetHandler("OnEscape", I.CloseNew)
    T.SkinEdit(boxBg, box)
    I.win.box = box
    return boxBg
end

-- `top`: the order window
function I.MakeNew(top)
    local T = QOL.Theme
    local win = T.PopupWindow(NAME .. "NewOrder", W, 0)
    win:SetDrawLevel(T.POPUP_LEVEL - 1)   -- under the question for an order you already have
    win:ClearAnchors()
    win:SetAnchor(CENTER, top, CENTER, 0, 0)
    win:SetHeight(H)
    I.win.new = win
    local title = Label(NAME .. "NewTitle", win, T.FONT_SECTION, T.TEXT)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 16)
    title:SetText(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEW))
    local hint = Label(NAME .. "Hint", win, T.FONT_SMALL, T.MUTED)
    hint:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 6)
    hint:SetWidth(W - 2 * PAD)
    hint:SetText(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HINT))
    local boxBg = MakeNewBox(win, hint)

    I.win.who = Label(NAME .. "Who", win, T.FONT_BODY, T.WARN)
    I.win.who:SetAnchor(TOPLEFT, boxBg, BOTTOMLEFT, 4, 12)
    I.win.who:SetAnchor(TOPRIGHT, boxBg, BOTTOMRIGHT, -4, 12)

    I.win.list = PieceList(NAME .. "List", win, T.FONT_BODY, W - 2 * PAD - 32)
    I.win.list.scroll:SetAnchor(TOPLEFT, I.win.who, BOTTOMLEFT, 0, 10)
    I.win.list.scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -60)   -- ends above the buttons

    I.win.add = T.Button(NAME .. "Add", win, zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD), 0), Add,
        GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD_TIP), "main")
    I.win.add:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -16)
    local clear = T.Button(NAME .. "Clear", win, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CLEAR), function()
        I.win.box:SetText("")
    end, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CLEAR_TIP))
    clear:SetAnchor(LEFT, I.win.add, RIGHT, 10, 0)
    local cancel = T.Button(NAME .. "Cancel", win, GetString(SI_DIALOG_CANCEL), I.CloseNew,
        GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEW_CANCEL_TIP))
    T.FitButton(cancel, 90)
    cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -16)
    T.FadeIn(win)
    T.KeepSize(win, { sides = "height" })
end
