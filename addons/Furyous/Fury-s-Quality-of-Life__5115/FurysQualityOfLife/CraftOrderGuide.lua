-- Crafting order: Start here. One page that leads from the order on Discord to the C.O.D. mail.

local QOL = FurysQualityOfLife
local I = QOL.orderInner

local NAME = I.NAME .. "Guide"
local W, H, PAD = 680, 640, 20
local TEXT_W = W - 2 * PAD - 32   -- leaves room for the scroll bar

local guide   -- the window, made when it is first needed

-- Each step: its title, its text, and the names of the buttons the text tells about.
local STEPS = {
    { SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_T1, SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_1 },
    { SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_T2, SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_2 },
    { SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_T3, SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_3 },
    { SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_T4, SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_4, SI_FURYSQUALITYOFLIFE_CRAFT_NEW },
    { SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_T5, SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_5, SI_FURYSQUALITYOFLIFE_CRAFT_SHOW_STOP },
    { SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_T6, SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_6, SI_FURYSQUALITYOFLIFE_CRAFT_START },
    { SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_T7, SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_7, SI_FURYSQUALITYOFLIFE_CRAFT_READY_TITLE,
        SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_COD },
    { SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_T8, SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_8 },
}

function I.CloseGuide()
    if not guide then return end
    guide.keys:LoseFocus()
    guide.win:SetHidden(true)
    QOL.Theme.HideTip()
end

local function Name(id)
    if not id then return "" end
    return GetString(id)
end

local function FillSteps(child)
    local T = QOL.Theme
    local last
    local function Add(name, text, font, color, gap)
        local label = I.Label(NAME .. name, child, font, color)
        label:SetWidth(TEXT_W)
        label:SetText(text)
        if last then
            label:SetAnchor(TOPLEFT, last, BOTTOMLEFT, 0, gap)
        else
            label:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
        end
        last = label
    end
    Add("Intro", GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_INTRO), T.FONT_BODY, T.SUB, 0)
    for index, step in ipairs(STEPS) do
        Add("Title" .. index, index .. ". " .. GetString(step[1]), T.FONT_SECTION, T.BLUE, 18)
        Add("Text" .. index, zo_strformat(GetString(step[2]), Name(step[3]), Name(step[4])),
            T.FONT_BODY, T.TEXT, 6)
    end
end

local function Make()
    local T = QOL.Theme
    local win = T.PopupWindow(NAME, W, 0)
    win:ClearAnchors()
    win:SetAnchor(CENTER, I.win.top, CENTER, 0, 0)
    win:SetHeight(H)
    local title = I.Label(NAME .. "Title", win, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 14)
    title:SetText(GetString(SI_LIBFURY_START_HERE))
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Scroll", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 12)
    scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -60)   -- ends above the button
    FillSteps(scroll:GetNamedChild("ScrollChild"))
    local close = T.Button(NAME .. "Close", win, GetString(SI_DIALOG_CLOSE), I.CloseGuide, GetString(SI_LIBFURY_CLOSE_ESC), "main")
    T.FitButton(close, 110)
    close:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -16)
    guide = { win = win, scroll = scroll, keys = T.KeyCatcher(NAME .. "Keys", win, nil, I.CloseGuide) }
    T.FadeIn(win)
    T.KeepSize(win, { sides = "height" })
end

function I.OpenGuide()
    if not guide then Make() end
    ZO_Scroll_ResetToTop(guide.scroll)
    guide.win:SetHidden(false)
    guide.keys:TakeFocus()
end
