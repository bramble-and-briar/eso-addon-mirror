-- Houser's Quartermaster: while you build. The housing editor (F5) only lists what you can place from where you
-- stand. What stands in your storehouses and lies in your guild warehouse is not in it, so he shows that beside it,
-- from his notes. It follows the search you type in the editor. Reads only.

local HQ = HousersQuartermaster
local E = {}
HQ.Elsewhere = E

local EV = "HousersQuartermasterElsewhere"
local ROWS, ROW_H, WIDTH = 12, 26, 600
local SEARCHES = { "housePlaceableItemsTextSearch", "houseProductsTextSearch", "houseFurnitureTextSearch" }
local win, fragment
local rows, page, list, words = {}, 1, {}, ""
local mine                   -- showing My list instead of everything

-- the search of the tab you have open
local function Typed()
    for _, context in ipairs(SEARCHES) do
        if TEXT_SEARCH_MANAGER:IsActiveTextSearch(context) then return TEXT_SEARCH_MANAGER:GetSearchText(context) end
    end
    return ""
end

-- every word you typed must be in the name, in any order
local function Fits(name, search)
    name = zo_strlower(name)
    for word in zo_strlower(search):gmatch("%S+") do
        if not name:find(word, 1, true) then return false end
    end
    return true
end

-- { { name, id, count, where } } by name; also when each place was last counted
function E.Collect(search)
    local found, notes = {}, {}
    local function Place(place, where, time, kinds, Count, Id)
        local sum = {}
        notes[#notes + 1] = { where = where, time = time }
        for _, kind in ipairs(kinds) do
            local n = Count(kind)
            if n > 0 and Fits(kind.name, search) then       -- bound and unbound copies on one line
                local id = Id(kind)
                local row = sum[id]
                if not row then
                    row = { name = kind.name, id = id, count = 0, where = where, place = place }
                    sum[id] = row
                    found[#found + 1] = row
                end
                row.count = row.count + n
            end
        end
    end
    for house, book in pairs(HQ.sv.catalogue or {}) do
        if HQ.sv.storehouses[house] and house ~= GetCurrentZoneHouseId() then
            Place(house, HQ.Yard.HouseName(house), book.time, book.list, function(k) return k.count end, function(k) return tonumber(k.key:match("^%d+")) or k.key end)
        end
    end
    local bank = HQ.Warehouse.Notes()
    if bank then
        Place(HQ.Fetch.GUILD, HQ.Warehouse.GuildName(), bank.time, bank.list, function(k) return (k.what or "furnishing") == "furnishing" and k.count or 0 end, function(k) return k.id or k.key end)
    end
    table.sort(found, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.where < b.where
    end)
    return found, notes
end

local function Age(time)
    local hours = math.floor(math.max(0, GetTimeStamp() - time) / 3600)
    if hours < 1 then return "just now" end
    if hours < 24 then return HQ.Plural(hours, "hour", "hours") .. " ago" end
    return HQ.Plural(math.floor(hours / 24), "day", "days") .. " ago"
end

-- plus and minus. A storehouse gives single pieces; the guild bank only hands over whole stacks, so there it is all or none.
local function Change(item, more, all)
    if not item then return end
    if item.held then
        if not more then HQ.Fetch.Release(item.id) end
    else
        local n = HQ.Fetch.Wanted(item.place, item.id)
        if item.place == HQ.Fetch.GUILD or all then n = more and item.count or 0
        else n = math.max(0, math.min(item.count, n + (more and 1 or -1))) end
        HQ.Fetch.Want(item.place, item.id, item.name, n)
    end
    E.Refresh()
end

-- My list: what you asked for, and what he already brought
local function Mine(everything)
    local at, out = {}, {}
    for _, row in ipairs(everything) do at[row.place .. ":" .. row.id] = row end
    for _, item in ipairs(HQ.Fetch.List()) do
        local row = item.place and at[item.place .. ":" .. item.id]
        out[#out + 1] = {
            name = item.name, id = item.id, place = item.place, held = item.held, count = item.held or row and row.count or item.want,
            where = item.held and "in your pack" or row and row.where or item.place == HQ.Fetch.GUILD and (HQ.Warehouse.GuildName() or "the guild bank") or HQ.Yard.HouseName(item.place),
        }
    end
    return out
end

function E.Refresh()
    if not win then return end
    local folded = HQ.sv.elsewhere.folded == true
    local search = Typed()
    if search ~= words then words, page = search, 1 end
    local notes
    list, notes = E.Collect(mine and "" or search)
    if mine then list = Mine(list) end
    local pieces = 0
    for _, row in ipairs(list) do pieces = pieces + row.count end
    local pages = math.max(1, math.ceil(#list / ROWS))
    page = math.min(math.max(page, 1), pages)

    if mine then win.line:SetText(HQ.Say(#list == 0 and "mylistempty" or "mylist"))
    elseif #list == 0 then win.line:SetText(HQ.Say(search == "" and "elseempty" or "elsenone", { search = search }))
    elseif search == "" then win.line:SetText(HQ.Say("elsewhere", { n = HQ.Plural(pieces, "furnishing", "furnishings") }))
    else win.line:SetText(HQ.Say("elsefound", { n = HQ.Plural(pieces, "furnishing", "furnishings"), search = search })) end

    for i, row in ipairs(rows) do
        local item = not folded and list[(page - 1) * ROWS + i] or nil
        row.item = item
        row:SetHidden(item == nil)
        if item then
            row.count:SetText(item.count)
            row.name:SetText(item.name)
            row.where:SetText(item.where)
            local want = item.held or HQ.Fetch.Wanted(item.place, item.id)
            row.want:SetText(want > 0 and want or "")
            row.less:SetHidden(want == 0)
            row.more:SetHidden(item.held ~= nil or want >= item.count)
        end
    end
    local when = {}
    for i, note in ipairs(notes) do when[i] = note.where .. ": counted " .. Age(note.time) end
    win.when:SetText(table.concat(when, "\n"))
    win.when:SetHidden(folded)
    win.page:SetText(page .. " of " .. pages)
    win.page:SetHidden(folded)
    win.prev:SetHidden(folded)
    win.next:SetHidden(folded)
    win.prev:SetEnabled(page > 1)
    win.next:SetEnabled(page < pages)
    win.fold:SetText(folded and "Show the list" or "Fold up")
    win.mine:SetText(mine and "< Back to all" or "My list (" .. #HQ.Fetch.List() .. ")")
    win:SetHeight(folded and 124 or 124 + ROWS * ROW_H + 18 * #notes + 8)
end

local function Label(name, parent, font, width, ...)
    local l = WINDOW_MANAGER:CreateControl(EV .. name, parent, CT_LABEL)
    l:SetFont(font)
    if width then l:SetWidth(width) end
    l:SetAnchor(...)
    return l
end

local function Button(name, width, onClick, ...)
    local b = CreateControlFromVirtual(EV .. name, win, "ZO_DefaultButton")
    b:SetDimensions(width, 28)
    b:ClearAnchors()
    b:SetAnchor(...)
    b:SetHandler("OnClicked", onClick)
    return b
end

local function Sign(name, row, text, x, onClick, hint)
    local b = WINDOW_MANAGER:CreateControl(EV .. name, row, CT_BUTTON)
    b:SetDimensions(26, ROW_H)
    b:SetAnchor(RIGHT, row, RIGHT, x, 0)
    b:SetFont("ZoFontWinH2")
    b:SetNormalFontColor(0.77, 0.64, 0.35, 1)
    b:SetMouseOverFontColor(1, 1, 1, 1)
    b:SetText(text)
    b:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
    b:SetHandler("OnClicked", function(_, button) onClick(button == MOUSE_BUTTON_INDEX_RIGHT) end)
    b:SetHandler("OnMouseEnter", function()
        InitializeTooltip(InformationTooltip, b, BOTTOM, 0, -4)
        SetTooltipText(InformationTooltip, hint)
    end)
    b:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    return b
end

local function Build()
    win = WINDOW_MANAGER:CreateTopLevelWindow(EV)
    E.win = win
    win:SetDimensions(WIDTH, 124)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    -- in front of the game's panels: dropped on one of them he would end up behind it, out of reach
    win:SetDrawTier(DT_HIGH)
    win:SetHidden(true)
    local place = HQ.sv.elsewhere
    -- always held by the screen itself, never by one of the game's panels
    if place.left then win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, place.left, place.top)
    else      -- left of the editor's own panel, low enough to leave the house's name and numbers in sight
        win:SetAnchor(RIGHT, GuiRoot, RIGHT, -950, 120)
    end
    win:SetHandler("OnMoveStop", function(self)
        place.left, place.top = self:GetLeft(), self:GetTop()
        self:ClearAnchors()
        self:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, place.left, place.top)
    end)
    win:SetHandler("OnMouseEnter", function() WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_PAN) end)
    win:SetHandler("OnMouseExit", function() WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end)
    local back = WINDOW_MANAGER:CreateControl(EV .. "Back", win, CT_BACKDROP)
    back:SetAnchorFill(win)
    back:SetCenterColor(0.02, 0.02, 0.03, 1)
    back:SetEdgeColor(0, 0, 0, 0)
    CreateControlFromVirtual(EV .. "BG", win, "ZO_DefaultBackdrop"):SetAnchorFill(win)
    local head = Label("Head", win, "ZoFontWinH3", nil, TOP, win, TOP, 0, 8)
    head:SetColor(0.77, 0.64, 0.35, 1)
    head:SetText("Houser's Quartermaster")
    win.line = Label("Line", win, "ZoFontGame", WIDTH - 32, TOPLEFT, win, TOPLEFT, 16, 38)
    win.line:SetMaxLineCount(2)

    for i = 1, ROWS do
        local row = WINDOW_MANAGER:CreateControl(EV .. "Row" .. i, win, CT_CONTROL)
        row:SetDimensions(WIDTH - 32, ROW_H)
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 84 + (i - 1) * ROW_H)
        row:SetMouseEnabled(true)
        row.count = Label("Count" .. i, row, "ZoFontGame", 40, LEFT, row, LEFT, 0, 0)
        row.name = Label("Name" .. i, row, "ZoFontGame", 300, LEFT, row, LEFT, 42, 0)
        row.where = Label("Where" .. i, row, "ZoFontGameSmall", 130, LEFT, row, LEFT, 350, 0)
        row.where:SetColor(0.77, 0.64, 0.35, 1)
        for _, l in ipairs({ row.name, row.where }) do
            l:SetMaxLineCount(1)
            l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        -- the lines cover most of the window, so he can be dragged by them as well
        row:SetHandler("OnMouseDown", function(_, button) if button == MOUSE_BUTTON_INDEX_LEFT then win:StartMoving() end end)
        row:SetHandler("OnMouseUp", function() win:StopMovingOrResizing() end)
        -- point at it to see the piece itself
        row:SetHandler("OnMouseEnter", function()
            if row.item and type(row.item.id) == "number" then
                InitializeTooltip(ItemTooltip, row, RIGHT, -8, 0, LEFT)
                ItemTooltip:SetLink("|H1:item:" .. row.item.id .. ":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h")
            end
        end)
        row:SetHandler("OnMouseExit", function() ClearTooltip(ItemTooltip) end)
        -- how many of it he should bring
        row.less = Sign("Less" .. i, row, "-", -58, function(all) Change(row.item, false, all) end, "One fewer. Right-click: none of them.")
        row.want = Label("Want" .. i, row, "ZoFontGame", 30, RIGHT, row, RIGHT, -26, 0)
        row.want:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        row.want:SetColor(0.5, 0.84, 0.5, 1)
        row.more = Sign("More" .. i, row, "+", 0, function(all) Change(row.item, true, all) end, "Fetch this for me. Right-click: all of them. A guild bank only hands over whole stacks.")
        rows[i] = row
    end
    win.when = Label("When", win, "ZoFontGameSmall", WIDTH - 32, BOTTOMLEFT, win, BOTTOMLEFT, 16, -46)
    win.when:SetColor(0.6, 0.6, 0.6, 1)
    win.fold = Button("Fold", 120, function()
        HQ.sv.elsewhere.folded = not HQ.sv.elsewhere.folded or nil
        E.Refresh()
    end, BOTTOMLEFT, win, BOTTOMLEFT, 16, -12)
    win.mine = Button("Mine", 140, function()
        mine, page = not mine, 1
        HQ.sv.elsewhere.folded = nil
        E.Refresh()
    end, BOTTOMLEFT, win, BOTTOMLEFT, 146, -12)
    win.prev = Button("Prev", 90, function() page = page - 1; E.Refresh() end, BOTTOMRIGHT, win, BOTTOMRIGHT, -166, -12)
    win.next = Button("Next", 90, function() page = page + 1; E.Refresh() end, BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -12)
    win.prev:SetText("Previous")
    win.next:SetText("Next")
    win.page = Label("Page", win, "ZoFontGameSmall", nil, BOTTOM, win, BOTTOMRIGHT, -136, -18)
end

-- worth showing? only once he has notes of a storehouse or a guild warehouse
function E.Knows()
    if not HQ.Setup.IsDone() then return false end
    if HQ.Warehouse.Notes() or #HQ.Fetch.List() > 0 then return true end
    for house in pairs(HQ.sv.catalogue or {}) do
        if HQ.sv.storehouses[house] and house ~= GetCurrentZoneHouseId() then return true end
    end
    return false
end

function E.Rows() return rows end

function E.Start()
    HQ.sv.elsewhere = HQ.sv.elsewhere or {}
    local scene = SCENE_MANAGER:GetScene("keyboard_housing_furniture_scene")
    if not scene then return end                    -- playing with a controller
    Build()
    fragment = ZO_SimpleSceneFragment:New(win)
    fragment:SetConditional(E.Knows)
    scene:AddFragment(fragment)
    scene:RegisterCallback("StateChange", function(_, new)
        if new == SCENE_SHOWING then
            mine, page = nil, 1          -- always opens on the full list
            E.Refresh()
            -- follow the editor's search box, also when you change to another tab with a search of its own
            EVENT_MANAGER:RegisterForUpdate(EV, 300, function() if Typed() ~= words then E.Refresh() end end)
        elseif new == SCENE_HIDDEN then
            EVENT_MANAGER:UnregisterForUpdate(EV)
        end
    end)
end
