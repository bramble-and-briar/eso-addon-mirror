-- Crafting order: its pop-ups. Before a station makes anything, when an order is ready to mail, and
-- before a mail without C.O.D.

local QOL = FurysQualityOfLife
local CraftCOD = QOL.CraftCOD
local I = QOL.orderInner

local NAME = QOL.name .. "CraftAsk"
local W, PAD, GAP = 560, 20, 10
local BUTTON_H = 30
local CURSOR_MS = 250
local MAX_PIECES = 12      -- pieces the question at a station names

local ask                  -- the window, made when it is first needed

-- A row of buttons that is filled again and again

-- `host` keeps them. A button does what its `craftPick` says: { text, tip, run, kind }.
local function PoolButton(host, index)
    local button
    button = QOL.Theme.Button(host:GetName() .. "Pick" .. index, host, "", function(self)
        QOL.Theme.HideTip()
        self.craftPick.run()
    end, function() return button.craftPick.tip end)
    button:SetHeight(BUTTON_H)
    host.craftButtons[index] = button
    return button
end

-- Puts one button per pick on `host`, in lines no wider than `width`. Answers their height.
function I.FillButtons(host, picks, width)
    local T = QOL.Theme
    host.craftButtons = host.craftButtons or {}
    local x, y = 0, 0
    for index, pick in ipairs(picks) do
        local button = host.craftButtons[index] or PoolButton(host, index)
        button.craftPick = pick
        button:SetText(pick.text)
        T.SkinButton(button, pick.kind)
        local w = T.FitButton(button, 90)
        if x > 0 and x + w > width then x, y = 0, y + BUTTON_H + GAP end
        button:ClearAnchors()
        button:SetAnchor(TOPLEFT, host, TOPLEFT, x, y)
        button:SetHidden(false)
        x = x + w + GAP
    end
    for index = #picks + 1, #host.craftButtons do host.craftButtons[index]:SetHidden(true) end
    local height = #picks > 0 and y + BUTTON_H or 0
    host:SetHeight(height)
    return height
end

-- The pop-up

local function KeepCursor(on)
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    if not on then return end
    local function CursorOn()
        if not IsGameCameraUIModeActive() then SetGameCameraUIMode(true) end
    end
    CursorOn()
    EVENT_MANAGER:RegisterForUpdate(NAME, CURSOR_MS, CursorOn)
end

function I.CloseAsk()
    if not ask or ask.win:IsHidden() then return end
    KeepCursor(false)
    ask.win:SetHidden(true)
    QOL.Theme.BackToGame()
end

local function MakeAsk()
    local T = QOL.Theme
    local win = T.PopupWindow(NAME, W, 0)
    -- the middle of the left third: the game's own questions come up in the middle of the screen
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, LEFT, zo_max(W / 2 + PAD, GuiRoot:GetWidth() / 6), -80)
    local function Text(name, font, color)
        local label = WINDOW_MANAGER:CreateControl(NAME .. name, win, CT_LABEL)
        label:SetFont(font)
        label:SetWidth(W - 2 * PAD)
        T.Paint(label, color)
        return label
    end
    ask = { win = win, title = Text("Title", T.FONT_SECTION, T.TEXT), text = Text("Text", T.FONT_BODY, T.SUB) }
    ask.title:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 16)
    ask.text:SetAnchor(TOPLEFT, ask.title, BOTTOMLEFT, 0, 10)
    ask.buttons = WINDOW_MANAGER:CreateControl(NAME .. "Buttons", win, CT_CONTROL)
    ask.buttons:SetWidth(W - 2 * PAD)
    ask.buttons:SetAnchor(TOPLEFT, ask.text, BOTTOMLEFT, 0, 20)
    T.FadeIn(win)
end

-- The first pick is the main button, the last one changes nothing.
local function Ask(title, text, picks)
    local T = QOL.Theme
    local first, last = picks[1], picks[#picks]
    if IsInGamepadPreferredMode() then
        T.Confirm(title, text, first.text, first.run, last.run)
        return
    end
    if not ask then MakeAsk() end
    for _, pick in ipairs(picks) do
        local run = pick.run
        pick.run = function()
            I.CloseAsk()
            run()
        end
    end
    first.kind = "main"
    ask.title:SetText(title)
    ask.text:SetText(text)
    local height = I.FillButtons(ask.buttons, picks, W - 2 * PAD)
    ask.win:SetHeight(16 + ask.title:GetTextHeight() + 10 + ask.text:GetTextHeight() + 20 + height + 16)
    ask.win:SetHidden(false)
    KeepCursor(true)
end

-- The question at a station

local function PiecesText(rows)
    local T, lines, last = QOL.Theme, {}, nil
    for index, row in ipairs(rows) do
        if index > MAX_PIECES then
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HE_AND_MORE), #rows - MAX_PIECES)
            break
        end
        if row.order ~= last then
            last = row.order
            lines[#lines + 1] = T.WARN:Colorize(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_PIECES_OF), last.name))
        end
        lines[#lines + 1] = I.Line({ link = row.order.links[row.piece] })
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = T.MUTED:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ASK_HINT))
    return table.concat(lines, "\n")
end

function I.AskStation(rows, onStart, onNot)
    Ask(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ASK_TITLE), PiecesText(rows), {
        { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_START), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_START_TIP), run = onStart },
        { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NOT_NOW), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NOT_NOW_TIP),
            run = onNot },
    })
end

-- Mailing

local function PickCOD(order)
    return { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_COD), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_COD_TIP),
        run = function() I.OpenMail(order, true) end }
end

local function PickCancel()
    return { text = GetString(SI_DIALOG_CANCEL), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_LATER_TIP), run = function() end }
end

local function PiecesLeft(order) return #order.links - I.SentCount(order) end

-- A mail without C.O.D.: asks first when the order still has a tip to ask for.
function I.MailPlain(order)
    if not CraftCOD.Offered(order, I.SentCount(order)) then
        I.OpenMail(order, false)
        return
    end
    local T = QOL.Theme
    local text = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_FREE_WARN)) .. "\n\n"
        .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_FREE_TEXT), order.name, PiecesLeft(order),
            LibFury.Num(order.tip - (order.cod or 0)))
    Ask(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_FREE_TITLE), text, {
        PickCOD(order),
        { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_FREE_YES), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_PLAIN_TIP),
            run = function() I.OpenMail(order, false) end, kind = "danger" },
        PickCancel(),
    })
end

-- The mail window holds a mail the player wrote.
function I.AskReplace(asCOD, onYes)
    local tip = asCOD and SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_COD_TIP or SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_PLAIN_TIP
    Ask(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_REPLACE), {
        { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_REPLACE_YES), tip = GetString(tip), run = onYes },
        PickCancel(),
    })
end

-- The two ways to mail an order; the order page and the pop-up below show them.
function I.MailPicks(order)
    local plain = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_IT), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_PLAIN_TIP),
        run = function() I.MailPlain(order) end }
    if not CraftCOD.Offered(order, I.SentCount(order)) then return { plain } end
    plain.text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_PLAIN)
    return { PickCOD(order), plain }
end

local function ReadyText(order)
    local left = PiecesLeft(order)
    local mails = math.ceil(left / MAIL_MAX_ATTACHED_ITEMS)
    local text = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_READY_TEXT), order.name, left) .. "\n\n"
    if CraftCOD.Offered(order, I.SentCount(order)) then
        return text .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_READY_COD), LibFury.Num(order.tip - (order.cod or 0)), mails)
    end
    return text .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_READY_PLAIN), mails)
end

-- All pieces that were not mailed are in the backpack.
function I.IsReady(order, mine)
    for piece = 1, #order.links do
        if not order.sent[piece] and not mine[piece] then return false end
    end
    return not order.done
end

-- Once per order, after the station is closed. Later = the next ready order, if there is one.
function I.ShowReady()
    -- the panel and the order page still say it
    if IsUnitInCombat("player") or SCENE_MANAGER:IsShowing("mailSend") then return end
    local list, shares = I.Left()
    for _, left in ipairs(list) do
        local order = left.order
        if not order.told and I.IsReady(order, shares[order]) then
            order.told = true
            local picks = I.MailPicks(order)
            picks[#picks + 1] = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_LATER),
                tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_LATER_TIP), run = function() I.ShowReady() end }
            Ask(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_READY_TITLE), ReadyText(order), picks)
            return
        end
    end
end
