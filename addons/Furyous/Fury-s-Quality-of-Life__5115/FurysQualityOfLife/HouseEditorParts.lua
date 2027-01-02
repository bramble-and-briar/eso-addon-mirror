-- Fury's Quality of Life - House editor, what its tabs and windows share: the state (HE.UI), the
-- status line, starting a move, and the building blocks (buttons, number boxes, rows). Each tab has
-- a file of its own (HouseEditorItem.lua and so on); HouseEditorWindow.lua puts them together.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local Text = GetString
local S = QOL.SV

HE.UI = {
    NAME = QOL.name .. "HouseEditor",
    WIDTH = 800,
    LIST_WIDTH = 720,       -- text in a scrolling list
    MOST_ROWS = 60,         -- lines shown in a list, the rest is counted
    ALERT_MS = 2500,
    makers = {},            -- tab key -> the function that fills its page, set by each tab's file
    -- win, strip: the window and the small window, made when first shown
    -- item: the Item tab's furniture id. lastPlaced: the last one you placed
    wanted = false,         -- you want a window on screen (it still hides in menus)
    autoOpened = false,     -- it came with the housing editor and goes with it
    houseOn = false,        -- you are in a house you may edit
    bagsStale = true,       -- the furnishings in your bags must be read again
}
local U = HE.UI

function U.Status(text)
    if U.win then U.win.status:SetText(text or "") end
    if U.strip then U.strip.status:SetText(text or "") end
end
local Status = U.Status

function U.Showing()
    return (U.win ~= nil and not U.win.top:IsHidden()) or (U.strip ~= nil and not U.strip.top:IsHidden())
end

-- Like Status, and on screen as an alert when no House editor window shows (a key was pressed).
function U.Say(text)
    Status(text)
    if not U.Showing() then QOL.Theme.Alert(text, "info", U.ALERT_MS) end
end
local Say = U.Say

-- The group, the picked item or where things stand changed.
function U.Changed()
    HE.Marks.Refresh()
    U.Fill()
end

-- The game's reason for a refusal, as the end of a status line.
function U.RefusedWhy()
    local why = HE.Refusal()
    return why and (" " .. why) or ""
end

function U.Done(moved, failed, missing)
    local text = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_DONE), moved)
    if failed > 0 then
        text = text .. "  " .. zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_FAILED), failed) .. U.RefusedWhy()
    end
    if missing > 0 then text = text .. "  " .. zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_GONE), missing) end
    Say(text)
    U.Changed()
end

function U.Start(moves, backup, finished)
    if HE.Busy() then
        Say(Text(SI_FURYSQUALITYOFLIFE_HE_BUSY))
        return false
    end
    if #moves == 0 then
        Say(Text(SI_FURYSQUALITYOFLIFE_HE_NOTHING))
        return false
    end
    if backup or HE.IsLinkedParent(moves[1].id) then HE.SaveBackup() end
    HE.Marks.Preview(nil)
    return HE.Run(moves, nil, finished or U.Done)
end

-- The Undo button of the window and of the small window.
function U.Undo()
    if not HE.Undo(U.Done) then Status(Text(SI_FURYSQUALITYOFLIFE_HE_NOTHING)) end
end

-- Calls fn with the item you look at, or says to look at one first.
function U.WithTarget(fn)
    local id = HE.Target()
    if not id then
        Status(Text(SI_FURYSQUALITYOFLIFE_HE_LOOK_FIRST))
        return
    end
    fn(id)
end

function HE.OnProgress(at, total)
    if not U.win then return end
    if at then Status(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_MOVING), at, total)) end
    U.win.stop:SetHidden(not HE.Busy())
end

-- An item was moved by hand, placed or put away.
function HE.OnChange()
    U.bagsStale = true
    if not HE.Busy() then U.Changed() end
end

-- Building blocks
function U.Label(name, parent, font, color, text)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    if text then label:SetText(text) end
    return label
end

-- A text over the whole width of its page, y below the top.
function U.WideLabel(name, parent, y, font, color, text)
    local label = U.Label(name, parent, font, color, text)
    label:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y)
    label:SetAnchor(TOPRIGHT, parent, TOPRIGHT, 0, y)
    return label
end

function U.Btn(name, parent, text, tip, onClick)
    local button = QOL.Theme.Button(name, parent, text, onClick, tip)
    QOL.Theme.FitButton(button, 60)
    return button
end

-- A small number box. onChange gets the number (nil when the box holds no number).
function U.Num(name, parent, width, tip, onChange)
    local T = QOL.Theme
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_EditBackdrop")
    back:SetDimensions(width, 30)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Edit", back, "ZO_DefaultEditForBackdrop")
    T.SkinEdit(back, edit)
    edit:SetMaxInputChars(9)
    if onChange then
        edit:SetHandler("OnTextChanged", function(self) onChange(tonumber(self:GetText())) end)
    end
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    T.Tip(back, tip)
    T.Tip(edit, tip)
    edit.back = back
    return edit
end

-- A scrolling list from y below the top of the page. Returns the list and what goes inside it.
function U.Scroll(name, parent, y)
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y)
    return scroll, scroll:GetNamedChild("ScrollChild")
end

-- One long text that scrolls, down to the bottom of the page.
function U.ScrollText(name, parent, y, font, color)
    local scroll, child = U.Scroll(name .. "Scroll", parent, y)
    scroll:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, 0, 0)
    local text = U.Label(name .. "List", child, font, color)
    text:SetAnchor(TOPLEFT, child, TOPLEFT, 4, 0)
    text:SetWidth(U.LIST_WIDTH)
    return text
end

-- Places controls in a row, left to right, from (x, y) of parent.
function U.Row(parent, x, y, ...)
    local last
    for _, control in ipairs({ ... }) do
        local c = control.back or control
        c:ClearAnchors()
        if last then
            c:SetAnchor(LEFT, last, RIGHT, 8, 0)
        else
            c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
        end
        last = c
    end
end

-- A window you can drag. Its place is saved in the settings under xKey and yKey.
function U.TopWindow(name, width, height, xKey, yKey, side, x, y)
    local top = WINDOW_MANAGER:CreateTopLevelWindow(name)
    top:SetDimensions(width, height)
    top:SetDrawTier(DT_LOW)
    local sv = S()
    if sv[xKey] then
        top:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv[xKey], sv[yKey])
    else
        top:SetAnchor(side, GuiRoot, side, x, y)
    end
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetHidden(true)
    top:SetHandler("OnMoveStop", function(self)
        S()[xKey], S()[yKey] = self:GetLeft(), self:GetTop()
    end)
    WINDOW_MANAGER:CreateControl(name .. "Bg", top, CT_BACKDROP):SetAnchorFill(top)
    return top
end

-- Choices for the drop-downs
function U.Choice(list, value)
    for _, c in ipairs(list) do
        if c.id == value then return c end
    end
    return list[1]
end

function U.YesNo()
    return { { id = true, label = Text(SI_YES) }, { id = false, label = Text(SI_NO) } }
end
