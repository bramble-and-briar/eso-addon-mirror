-- Crafting order: its window. Pending orders on top, completed orders under a divider. The New order
-- pop-up is in CraftOrderNew.lua, Start here in CraftOrderGuide.lua.

local QOL = FurysQualityOfLife
local I = QOL.orderInner
local NAME, Line, Orders, SentCount = I.NAME, I.Line, I.Orders, I.SentCount
local Label, PieceList = I.Label, I.PieceList
local CraftedIn, TakeMatch, ShareOut = I.CraftedIn, I.TakeMatch, I.ShareOut
local PieceWords, StopWaiting = I.PieceWords, I.StopWaiting

local SCENE = "FurysQualityOfLifeCraftOrder"
local W, H, MIN_H = 760, 740, 600   -- as it first opens; never narrower than that
local MAX_MISSING = 20   -- pieces the "Missing pieces" pop-up names

local ShowOrders   -- draws the page (below)

-- The list of orders
local ROW_H, SECTION_H, CELL_GAP = 28, 32, 6
local PAGE_TOP, LIST_TOP = 66, 66   -- the page in the window, the list on the page
local COLUMNS = {
    { key = "name", text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_FOR },
    { key = "level", width = 64, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_LEVEL },
    { key = "made", width = 94, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_MADE },
    { key = "tip", width = 84, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_TIP },
    { key = "time", width = 109, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_ACCEPTED },
    { key = "status", width = 109, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_STATUS },
}

-- One control per column, side by side from `y` on `parent`. "For" gets its width in Layout.
local function PlaceCells(parent, cells, y)
    local last
    for _, column in ipairs(COLUMNS) do
        local cell = cells[column.key]
        if column.width then cell:SetWidth(column.width) end
        if last then
            cell:SetAnchor(TOPLEFT, last, TOPRIGHT, CELL_GAP, 0)
        else
            cell:SetAnchor(TOPLEFT, parent, TOPLEFT, CELL_GAP, y)
        end
        last = cell
    end
end

-- What a row shows: the order, the slots of its finished pieces, and its cells.
local function RowData(order, mine)
    local T = QOL.Theme
    local sent, inBag, total = SentCount(order), 0, #order.links
    for _ in pairs(mine) do inBag = inBag + 1 end
    local status, color
    if order.done then
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_DONE, T.MUTED
    elseif sent + inBag == total then
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_READY, T.GOOD
    elseif order.paused then
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_STOPPED, T.MUTED
    elseif sent > 0 then
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_PART_SENT, T.BLUE
    else
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_MAKING, T.WARN
    end
    return { order = order, mine = mine, made = sent + inBag, ready = I.IsReady(order, mine), inBag = inBag, color = color, cells = {
        name = order.name, level = order.level, tip = LibFury.Num(order.tip), time = T.Date(order.time),
        made = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_N_OF_N), sent + inBag, total),
        status = GetString(status) } }
end

local function SortValue(row, key)
    local order = row.order
    if key == "made" then return row.cells.made, row.made end
    if key == "tip" then return row.cells.tip, order.tip end
    if key == "time" then return row.cells.time, order.time end
    if key == "level" then
        -- champion levels after the plain ones
        local cp = string.match(order.level, "^CP(%d+)$")
        return order.level, cp and 1000 + tonumber(cp) or tonumber(order.level)
    end
    return row.cells[key]
end

local function SearchWords(row)
    local words = { row.order.name, row.cells.status }
    for _, link in ipairs(row.order.links) do words[#words + 1] = PieceWords(link) end
    return table.concat(words, " ")
end

local function Remove(order)
    QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE),
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE_ASK), order.name),
        GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE), function()
            local orders = Orders()
            for i, other in ipairs(orders) do
                if other == order then
                    table.remove(orders, i)
                    break
                end
            end
            if I.mailing and I.mailing.order == order then StopWaiting() end
            if I.win.picked == order then I.win.picked = nil end
            I.OrdersChanged()
            ShowOrders()
        end, nil, "danger")
end

local function Pick(order)
    I.win.picked = order
    ShowOrders()
    ZO_Scroll_ResetToTop(I.win.pieces.scroll)
end

-- An order was taken: the pop-up closes, and the list shows the order with its buttons.
function I.Taken(order)
    I.CloseNew()
    Pick(order)
end

-- Marks an order done. Pieces that are neither mailed nor in the backpack are named first,
--  with a word when one is in the bank.
local function MarkDone(order)
    local function Close()
        order.done = true
        I.OrdersChanged()
        ShowOrders()
    end
    local mine, lines, bank = ShareOut(order)[order], {}, nil
    for i, link in ipairs(order.links) do
        if not order.sent[i] and not mine[i] then
            bank = bank or CraftedIn(BAG_BANK, BAG_SUBSCRIBER_BANK)
            local text = i .. ". " .. PieceWords(link)
            if TakeMatch(bank, link) then
                text = text .. " (" .. GetString(SI_FURYSQUALITYOFLIFE_CRAFT_IN_BANK) .. ")"
            end
            lines[#lines + 1] = text
        end
    end
    if #lines == 0 then
        Close()
        return
    end
    if #lines > MAX_MISSING then   -- the pop-up must fit on the screen
        local more = #lines - MAX_MISSING
        for i = #lines, MAX_MISSING + 1, -1 do lines[i] = nil end
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HE_AND_MORE), more)
    end
    QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MISSING),
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MISSING_TEXT), order.name) .. "\n\n" .. table.concat(lines, "\n"),
        GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MARK_DONE), Close)
end

-- After a choice that changes the order: the list shows it at once.
local function Then(job)
    return function()
        job()
        ShowOrders()
    end
end

local function CraftPicks(row)
    local order = row.order
    if not I.CanCraft(order) or row.ready then return {} end
    local picks = {}
    if I.InWork(order) then
        picks[1] = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SHOW_STOP), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SHOW_STOP_TIP),
            run = function()
                SCENE_MANAGER:Hide(SCENE)
                I.PanelOn()
            end }
        picks[2] = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_STOP), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_STOP_TIP),
            run = Then(function() I.PauseOrder(order) end) }
    else
        picks[1] = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAKE), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAKE_TIP),
            run = Then(function() I.StartOrder(order) end) }
    end
    if #I.LostPieces(order, row.mine) > 0 then
        picks[#picks + 1] = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_AGAIN), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_AGAIN_TIP),
            run = Then(function() I.MakeLostAgain(order, row.mine) end) }
    end
    return picks
end

-- What can be done with an order at its stage: the buttons under the list, and the right-click menu.
local function Picks(row)
    local order = row.order
    local remove = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE_TIP),
        run = function() Remove(order) end, kind = "danger" }
    if order.done then
        return { { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MARK_OPEN), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MARK_OPEN_TIP),
            run = Then(function()
                order.done = false
                I.OrdersChanged()
            end) }, remove }
    end
    local picks = CraftPicks(row)
    -- Orders whose pieces this addon can't make are mailed with a list to attach by hand, as before.
    if row.inBag > 0 or not I.CanCraft(order) then
        for _, pick in ipairs(I.MailPicks(order)) do picks[#picks + 1] = pick end
    end
    if picks[1] then picks[1].kind = "main" end
    picks[#picks + 1] = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MARK_DONE),
        tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MARK_DONE_TIP),
        run = function() MarkDone(order) end }
    picks[#picks + 1] = remove
    return picks
end

local function RowMenu(row)
    ClearMenu()
    for _, pick in ipairs(Picks(row.data)) do AddMenuItem(pick.text, pick.run) end
    ShowMenu(row.control)
end

local function MakeRow(index)
    local T = QOL.Theme
    local name = NAME .. "Row" .. index
    local control = WINDOW_MANAGER:CreateControl(name, I.win.child, CT_CONTROL)
    control:SetHeight(ROW_H)
    control:SetMouseEnabled(true)
    local light = T.Rect(name .. "Highlight", control, T.VIOLET, DL_BACKGROUND, 1)
    light:SetAnchorFill(control)
    light:SetHidden(true)
    local row = { control = control, light = light, cells = {} }
    for _, column in ipairs(COLUMNS) do
        local cell = Label(name .. column.key, control, T.FONT_BODY, T.TEXT)
        cell:SetHeight(ROW_H)
        cell:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        cell:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        cell:SetMaxLineCount(1)
        row.cells[column.key] = cell
    end
    PlaceCells(control, row.cells, 0)
    T.Tip(control, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ROW_TIP))
    control:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside then return end
        T.HideTip()
        if button == MOUSE_BUTTON_INDEX_RIGHT then RowMenu(row) else Pick(row.data.order) end
    end)
    I.win.rows[index] = row
    return row
end

-- The Status cell of a ready order is a button: with C.O.D. when the order has a tip left.
local function MailButton(row)
    local T = QOL.Theme
    row.mail = T.Button(row.control:GetName() .. "Mail", row.control, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_IT), function()
        T.HideTip()
        I.MailPicks(row.data.order)[1].run()
    end, function() return I.MailPicks(row.data.order)[1].tip end, "main")
    row.mail:SetHeight(ROW_H - 4)
    row.mail:SetAnchor(LEFT, row.cells.status, LEFT, 0, 0)
    T.FitButton(row.mail)
end

local function FillRow(row, data, y)
    row.data = data
    row.control:ClearAnchors()
    row.control:SetAnchor(TOPLEFT, I.win.child, TOPLEFT, 0, y)
    for key, cell in pairs(row.cells) do cell:SetText(data.cells[key]) end
    row.cells.status:SetColor(data.color:UnpackRGBA())
    row.cells.status:SetHidden(data.ready)
    if data.ready and not row.mail then MailButton(row) end
    if row.mail then row.mail:SetHidden(not data.ready) end
    row.light:SetHidden(data.order ~= I.win.picked)
    row.light:SetAlpha(0.25)
    row.control:SetHidden(false)
end

-- Under the list: the pieces of the order you clicked, each with where it stands.
local function FillPieces(row)
    local T = QOL.Theme
    if not row then
        I.win.piecesHead:SetText(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_PICK_ONE))
        I.win.pieces:SetText("")
        I.win.choices = {}
        return
    end
    local order, lines = row.order, {}
    I.win.choices = Picks(row)
    I.win.piecesHead:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_PIECES_OF), order.name))
    for i, link in ipairs(order.links) do
        local state = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_P_TO_MAKE))
        if order.sent[i] then
            state = T.BLUE:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_P_MAILED))
        elseif row.mine[i] then
            state = T.GOOD:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_P_IN_BAG))
        elseif order.done then
            state = T.MUTED:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_DONE))
        end
        lines[i] = i .. ". " .. Line({ link = link }) .. "  ·  " .. state
    end
    I.win.pieces:SetText(table.concat(lines, "\n"))
end

local function Heads()
    local sv, T = QOL.SV(), QOL.Theme
    for _, column in ipairs(COLUMNS) do
        I.win.heads[column.key]:SetText(T.HeadText(GetString(column.text), sv.craftSort == column.key, sv.craftDown))
    end
end

-- A heading in the list: Pending orders, and under the divider Completed orders.
local function Section(key, divider)
    local T = QOL.Theme
    local name = NAME .. "Section" .. key
    local control = WINDOW_MANAGER:CreateControl(name, I.win.child, CT_CONTROL)
    control:SetHeight(SECTION_H)
    local label = Label(name .. "Text", control, T.FONT_BODY, T.SUB)
    label:SetAnchor(BOTTOMLEFT, control, BOTTOMLEFT, CELL_GAP, -2)
    if divider then
        local line = T.Rect(name .. "Line", control, T.VIOLET, DL_CONTROLS, 2)
        line:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 2)
        line:SetAnchor(TOPRIGHT, control, TOPRIGHT, 0, 2)
        line:SetHeight(2)
    end
    control.label = label
    return control
end

-- Puts one part of the list at `y`: its heading, then its rows, which go on after row `used`.
local function FillSection(section, text, list, y, used)
    section:ClearAnchors()
    section:SetAnchor(TOPLEFT, I.win.child, TOPLEFT, 0, y)
    section:SetHidden(false)
    section.label:SetText(zo_strformat(GetString(text), #list))
    y = y + SECTION_H
    for i, data in ipairs(list) do
        FillRow(I.win.rows[used + i] or MakeRow(used + i), data, y)
        y = y + ROW_H
    end
    return y, used + #list
end

-- Fits everything to the window's size. The list is as high as its rows; while an order's pieces show
-- under it, it takes at most 40 of 100 parts of the room.
local function Layout()
    local win = I.win
    local inner, room = win.top:GetWidth() - 32, win.top:GetHeight() - PAGE_TOP - 16 - LIST_TOP
    local rowW = inner - 28   -- leaves room for the scroll bar
    local nameW = rowW - CELL_GAP
    for _, column in ipairs(COLUMNS) do
        if column.width then nameW = nameW - column.width - CELL_GAP end
    end
    win.heads.name:SetWidth(nameW)
    for _, row in ipairs(win.rows) do
        row.control:SetWidth(rowW)
        row.cells.name:SetWidth(nameW)
    end
    win.pending:SetWidth(rowW)
    win.completed:SetWidth(rowW)
    win.child:SetHeight(win.listHeight)
    local most = #win.choices > 0 and zo_floor(room * 0.4) or room - 40
    win.scroll:SetHeight(zo_clamp(win.listHeight, 3 * ROW_H, most))
    win.picks:SetWidth(inner)
    I.FillButtons(win.picks, win.choices, inner)
    win.pieces:SetWidth(inner - 32)
end

function ShowOrders()
    local sv, T = QOL.SV(), QOL.Theme
    Heads()
    local shares, list, picked = ShareOut(), {}, nil
    for _, order in ipairs(Orders()) do
        local row = RowData(order, shares[order])
        if order == I.win.picked then picked = row end
        list[#list + 1] = row
    end
    list = T.SearchRows(list, I.win.search:GetSearch(), SearchWords)
    list = T.SortRows(list, function(row) return SortValue(row, sv.craftSort) end, sv.craftDown)
    local open, done = {}, {}
    for _, row in ipairs(list) do
        local part = row.order.done and done or open
        part[#part + 1] = row
    end
    I.win.pending:SetHidden(true)
    I.win.completed:SetHidden(true)
    local y, used = 0, 0
    if #list > 0 then
        y, used = FillSection(I.win.pending, SI_FURYSQUALITYOFLIFE_CRAFT_PENDING, open, y, used)
    end
    if #done > 0 then
        y, used = FillSection(I.win.completed, SI_FURYSQUALITYOFLIFE_CRAFT_COMPLETED, done, y + 8, used)
    end
    for i = used + 1, #I.win.rows do I.win.rows[i].control:SetHidden(true) end
    I.win.listHeight = y
    I.win.empty:SetHidden(#list > 0)
    I.win.empty:SetText(GetString(#Orders() == 0 and SI_FURYSQUALITYOFLIFE_CRAFT_NONE_YET or SI_FURYSQUALITYOFLIFE_CRAFT_NONE_HERE))
    FillPieces(picked)
    Layout()
end

local function SortBy(key)
    local sv = QOL.SV()
    if sv.craftSort == key then
        sv.craftDown = not sv.craftDown
    else
        sv.craftSort, sv.craftDown = key, false
    end
    ShowOrders()
end

local function MakeOrdersPage(page)
    local T = QOL.Theme
    I.win.rows, I.win.heads, I.win.choices, I.win.listHeight = {}, {}, {}, 0
    local new = T.Button(NAME .. "New", page, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEW), function()
        T.HideTip()
        I.OpenNew()
    end, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEW_TIP), "main")
    new:SetHeight(30)
    new:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 0)
    T.FitButton(new, 120)
    local start = T.Button(NAME .. "Start", page, GetString(SI_LIBFURY_START_HERE), function()
        T.HideTip()
        I.OpenGuide()
    end, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HOWTO_TIP))
    start:SetHeight(30)
    start:SetAnchor(LEFT, new, RIGHT, 10, 0)
    T.FitButton(start, 110)
    I.win.search = T.SearchBox(NAME .. "Search", page, 250, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SEARCH),
        function() ShowOrders() end)
    I.win.search:SetAnchor(TOPRIGHT, page, TOPRIGHT, 0, 0)
    for _, column in ipairs(COLUMNS) do
        local key = column.key
        local head = LibFury.Make(NAME .. "Head" .. key, page, "Button", { OnClicked = function() SortBy(key) end })
        head:SetFont(T.Font(T.FONT_SMALL))
        head:SetNormalFontColor(T.SUB:UnpackRGBA())
        head:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
        head:SetHeight(24)
        head:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        T.Tip(head, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SORT_TIP))
        I.win.heads[key] = head
    end
    PlaceCells(page, I.win.heads, 40)
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Scroll", page, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, page, TOPLEFT, 0, LIST_TOP)
    scroll:SetAnchor(TOPRIGHT, page, TOPRIGHT, 0, LIST_TOP)
    I.win.scroll, I.win.child = scroll, scroll:GetNamedChild("ScrollChild")
    I.win.pending, I.win.completed = Section("Pending"), Section("Completed", true)
    I.win.empty = Label(NAME .. "Empty", page, T.FONT_BODY, T.MUTED)
    I.win.empty:SetAnchor(TOPLEFT, page, TOPLEFT, 6, 74)
    I.win.empty:SetAnchor(TOPRIGHT, page, TOPRIGHT, -6, 74)
    I.win.piecesHead = Label(NAME .. "PiecesHead", page, T.FONT_BODY, T.WARN)
    I.win.piecesHead:SetAnchor(TOPLEFT, scroll, BOTTOMLEFT, 6, 10)
    I.win.picks = WINDOW_MANAGER:CreateControl(NAME .. "Picks", page, CT_CONTROL)
    I.win.picks:SetAnchor(TOPLEFT, I.win.piecesHead, BOTTOMLEFT, 0, 6)
    I.win.pieces = PieceList(NAME .. "Pieces", page, T.FONT_SMALL, W - 64)
    I.win.pieces.scroll:SetAnchor(TOPLEFT, I.win.picks, BOTTOMLEFT, 0, 8)
    I.win.pieces.scroll:SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, 0, 0)
end

-- The window
local function Make()
    if I.win then return end
    local T = QOL.Theme
    I.win = {}
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    I.win.top = top
    top:SetDimensions(W, H)
    top:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetHidden(true)
    WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP):SetAnchorFill(top)
    local title = Label(NAME .. "Title", top, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 12)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:Hide(SCENE) end)
    T.CloseTip(close)
    T.Window(top)
    T.SetTitle(top, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), QOL.version)
    T.NotMain(top)
    T.TitleIcons(top, close)

    local page = WINDOW_MANAGER:CreateControl(NAME .. "Page", top, CT_CONTROL)
    page:SetAnchor(TOPLEFT, top, TOPLEFT, 16, PAGE_TOP)
    page:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -16, -16)
    MakeOrdersPage(page)
    I.MakeNew(top)
    T.Resizable(top, { minW = W, minH = MIN_H, onSize = Layout,
        get = function() return QOL.SV().craftSize or { w = W, h = H } end,
        save = function(w, h) QOL.SV().craftSize = { w = w, h = h } end }):Fit()

    local fragment = ZO_SimpleSceneFragment:New(top)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            ShowOrders()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            I.CloseNew()
            I.CloseGuide()
        end
    end)
    local scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

function QOL.ToggleCraftOrder()
    Make()
    if SCENE_MANAGER:IsShowing(SCENE) then
        SCENE_MANAGER:Hide(SCENE)
    else
        SCENE_MANAGER:Show(SCENE)
    end
end

function QOL.InitCraftOrder()
    QOL.Theme.Slash(function() QOL.ToggleCraftOrder() end, "/fcraftorder")
    QOL.SV().craftView = nil   -- a saved choice that nothing reads
    I.OrdersChanged()
end
