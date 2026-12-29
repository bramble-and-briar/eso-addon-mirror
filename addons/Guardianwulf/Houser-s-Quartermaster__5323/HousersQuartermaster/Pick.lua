-- Houser's Quartermaster: pick up. The other way round from "Unload my pack": in a home you have ticked as a storehouse
-- he lists what stands there loose by type, and picks up everything, one type, or one stack, into your pack.
-- Linked pieces and collectibles are never touched. Never in any other home.

local HQ = HousersQuartermaster
local K = {}
HQ.PickUp = K

local EV = "HousersQuartermasterPick"
local ROWS, ROW_H, WIDTH = 12, 30, 520
local win, button
local rows, page, inside = {}, 1, nil       -- inside: the type whose stacks are shown

local function Pieces(n) return HQ.Plural(n, "furnishing", "furnishings") end

local function Here()
    local house = HQ.Yard.Here()
    return house and not IsHouseListed(house) and house or nil
end

-- { all = { pieces }, types = { { name, pieces, stacks = { { name, pieces } } } } }, each in order
function K.Look()
    local all, types, byType = {}, {}, {}
    for _, p in ipairs(HQ.Yard.Loose()) do
        p.name = zo_strformat("<<1>>", (GetPlacedHousingFurnitureInfo(p.id)))
        local category = GetFurnitureDataInfo(GetItemLinkFurnitureDataId((GetPlacedFurnitureLink(p.id, LINK_STYLE_DEFAULT))))
        local name = category and GetFurnitureCategoryName(category) or ""
        if name == "" then name = "Everything else" end
        local t = byType[name]
        if not t then
            t = { name = name, pieces = {}, stacks = {}, byName = {} }
            byType[name] = t
            types[#types + 1] = t
        end
        local s = t.byName[p.name]                  -- bound and unbound copies on one line
        if not s then
            s = { name = p.name, pieces = {} }
            t.byName[p.name] = s
            t.stacks[#t.stacks + 1] = s
        end
        s.pieces[#s.pieces + 1] = p
    end
    local function ByName(a, b) return a.name < b.name end
    table.sort(types, ByName)
    for _, t in ipairs(types) do
        table.sort(t.stacks, ByName)
        t.pieces = {}
        -- kind by kind, so that a full pack holds as many whole piles as it can
        for _, s in ipairs(t.stacks) do
            table.sort(s.pieces, function(a, b) return a.key < b.key end)
            for _, p in ipairs(s.pieces) do t.pieces[#t.pieces + 1] = p; all[#all + 1] = p end
        end
    end
    return { all = all, types = types }
end

local function Take(pieces)
    win:SetHidden(true)
    HQ.Yard.Collect(pieces, false, true)
end

function K.Refresh()
    if not win or win:IsHidden() then return end
    if not Here() then win:SetHidden(true) return end
    local look, list = K.Look(), {}
    local open
    for _, t in ipairs(look.types) do if t.name == inside then open = t end end
    if open then
        list[1] = { name = "All of " .. open.name, pieces = open.pieces, whole = true }
        for _, s in ipairs(open.stacks) do list[#list + 1] = { name = s.name, pieces = s.pieces } end
    else
        inside = nil
        if #look.all > 0 then list[1] = { name = "Everything", pieces = look.all, whole = true, ask = true } end
        for _, t in ipairs(look.types) do list[#list + 1] = { name = t.name, pieces = t.pieces, type = t.name } end
    end
    local pages = math.max(1, math.ceil(#list / ROWS))
    page = math.min(math.max(page, 1), pages)
    win.line:SetText(HQ.Say(#look.all == 0 and "picknone" or "pickask", { n = Pieces(#look.all) }))
    for i, row in ipairs(rows) do
        local item = list[(page - 1) * ROWS + i]
        row.item = item
        row:SetHidden(item == nil)
        if item then
            row.count:SetText(#item.pieces)
            row.name:SetText(item.name)
            if item.whole then row.name:SetColor(0.77, 0.64, 0.35, 1) else row.name:SetColor(1, 1, 1, 1) end
            row.look:SetHidden(item.type == nil)
        end
    end
    win.back:SetHidden(inside == nil)
    win.page:SetText(page .. " of " .. pages)
    win.prev:SetEnabled(page > 1)
    win.next:SetEnabled(page < pages)
end

local function Label(name, parent, font, width, ...)
    local l = WINDOW_MANAGER:CreateControl(EV .. name, parent, CT_LABEL)
    l:SetFont(font)
    if width then l:SetWidth(width) end
    l:SetAnchor(...)
    return l
end

local function Button(name, parent, text, width, onClick, ...)
    local b = CreateControlFromVirtual(EV .. name, parent, "ZO_DefaultButton")
    b:SetDimensions(width, 26)
    b:ClearAnchors()
    b:SetAnchor(...)
    b:SetText(text)
    b:SetHandler("OnClicked", onClick)
    return b
end

local function Build()
    win = WINDOW_MANAGER:CreateTopLevelWindow(EV)
    K.win = win
    win:SetDimensions(WIDTH, 144 + ROWS * ROW_H)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetHidden(true)
    local pos = HQ.sv.pickPos
    if pos then win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y) else win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -40) end
    win:SetHandler("OnMoveStop", function(self) HQ.sv.pickPos = { x = self:GetLeft(), y = self:GetTop() } end)
    local back = WINDOW_MANAGER:CreateControl(EV .. "Back", win, CT_BACKDROP)
    back:SetAnchorFill(win)
    back:SetCenterColor(0.02, 0.02, 0.03, 1)
    back:SetEdgeColor(0, 0, 0, 0)
    CreateControlFromVirtual(EV .. "BG", win, "ZO_DefaultBackdrop"):SetAnchorFill(win)
    local close = CreateControlFromVirtual(EV .. "Close", win, "ZO_CloseButton")
    close:ClearAnchors()
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -10, 10)
    close:SetHandler("OnClicked", function() win:SetHidden(true) end)
    local head = Label("Head", win, "ZoFontWinH3", nil, TOP, win, TOP, 0, 8)
    head:SetColor(0.77, 0.64, 0.35, 1)
    head:SetText("Houser's Quartermaster")
    win.line = Label("Line", win, "ZoFontGame", WIDTH - 32, TOPLEFT, win, TOPLEFT, 16, 40)
    win.line:SetMaxLineCount(2)
    for i = 1, ROWS do
        local row = WINDOW_MANAGER:CreateControl(EV .. "Row" .. i, win, CT_CONTROL)
        row:SetDimensions(WIDTH - 32, ROW_H)
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 90 + (i - 1) * ROW_H)
        row.count = Label("Count" .. i, row, "ZoFontGame", 44, LEFT, row, LEFT, 0, 0)
        row.name = Label("Name" .. i, row, "ZoFontGame", 240, LEFT, row, LEFT, 48, 0)
        row.name:SetMaxLineCount(1)
        row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        row.look = Button("Look" .. i, row, "Stacks", 90, function()
            if row.item then inside, page = row.item.type, 1; K.Refresh() end
        end, RIGHT, row, RIGHT, -96, 0)
        row.take = Button("Take" .. i, row, "Pick up", 90, function()
            local item = row.item
            if not item then return end
            if item.ask then
                win:SetHidden(true)
                HQ.Yard.Show(HQ.Say("pickall", { n = Pieces(#item.pieces) }), "Pick it all up", function() Take(item.pieces) end, "Not now", HQ.Yard.Hide)
            else
                Take(item.pieces)
            end
        end, RIGHT, row, RIGHT, 0, 0)
        rows[i] = row
    end
    win.back = Button("BackTo", win, "All types", 120, function() inside, page = nil, 1; K.Refresh() end, BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    win.prev = Button("Prev", win, "Previous", 90, function() page = page - 1; K.Refresh() end, BOTTOMRIGHT, win, BOTTOMRIGHT, -166, -14)
    win.next = Button("Next", win, "Next", 90, function() page = page + 1; K.Refresh() end, BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    win.page = Label("Page", win, "ZoFontGameSmall", nil, BOTTOM, win, BOTTOMRIGHT, -136, -19)
end

function K.Rows() return rows end

function K.Open()
    if not Here() or HQ.Yard.IsBusy() then return end
    if not HQ.Setup.IsDone() then return HQ.Setup.Ask(K.Open) end
    if not win then Build() end
    HQ.Yard.Hide()
    inside, page = nil, 1
    win:SetHidden(false)
    if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
    K.Refresh()
end

function K.Hide() if win then win:SetHidden(true) end end

-- ---------------------------------------------------------------- a button above his icon

function K.Button(visible)
    if button then button:SetHidden(not (visible and Here() and not HQ.Yard.IsBusy() and #HQ.Yard.Loose() > 0)) end
end

function K.Start()
    button = CreateControlFromVirtual(EV .. "Button", HQ.Homes.icon, "ZO_DefaultButton")
    K.button = button
    button:SetDimensions(210, 28)
    button:ClearAnchors()
    button:SetAnchor(BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -102)
    button:SetText("Pick up...")
    button:SetHidden(true)
    button:SetHandler("OnClicked", K.Open)
    button:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -8)
        SetTooltipText(InformationTooltip, "Picks up what stands here, into your pack: everything, one type, or one stack. Linked pieces stay where they are.")
    end)
    button:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
end
