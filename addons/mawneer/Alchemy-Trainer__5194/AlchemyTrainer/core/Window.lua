-- A movable, scrollable text window for the plan. Built in Lua (no XML) so the two addons'
-- copies of the core create differently named controls and never collide.

local NS = TrainerCore_Target
NS.Window = NS.Window or {}
local Window = NS.Window

local WIDTH, HEIGHT = 720, 560
local win, label, scroll, title

local function build()
    local name = NS.name .. "PlanWindow"
    win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(WIDTH, HEIGHT)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)

    local bg = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Bg", win, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(win)

    title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    title:SetFont("ZoFontWinH3")
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 12)
    title:SetColor(1, 1, 1, 1)

    local close = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -10, 10)
    close:SetHandler("OnClicked", function() win:SetHidden(true) end)

    scroll = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Scroll", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 44)
    scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -14, -14)
    local child = scroll:GetNamedChild("ScrollChild")

    label = WINDOW_MANAGER:CreateControl(name .. "Text", child, CT_LABEL)
    label:SetFont("ZoFontGame")
    label:SetWidth(WIDTH - 60)
    label:SetAnchor(TOPLEFT, child, TOPLEFT, 4, 0)
    label:SetColor(0.85, 0.85, 0.85, 1)
end

function Window.Show(heading, lines)
    NS.Core.Log((heading or NS.title or NS.name) .. "\n" .. table.concat(lines, "\n"))
    if not win then build() end
    title:SetText(heading or NS.title or NS.name)
    label:SetText(table.concat(lines, "\n"))
    win:SetHidden(false)
    if ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(scroll) end
end

function Window.Hide()
    if win then win:SetHidden(true) end
end
