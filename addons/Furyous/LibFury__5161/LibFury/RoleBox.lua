-- What the boxes and windows of Fury's role toolsets are made of, and which toolset shows a box that more than
-- one of them wants.

local L = LibFury

local RoleBox = { want = {}, claims = {} }
L.RoleBox = RoleBox
local BOX_ROLES = { "tank", "healer", "dps" }
local BOX_LFG = { tank = LFG_ROLE_TANK, healer = LFG_ROLE_HEAL, dps = LFG_ROLE_DPS }

function RoleBox.Claim(kind, role, fn)
    RoleBox.claims[kind] = RoleBox.claims[kind] or {}
    RoleBox.claims[kind][role] = fn
end

local function Wants(kind, role)
    local list = RoleBox.want[kind]
    local fn = list and list[role]
    return fn ~= nil and fn() == true
end

function RoleBox.Mine(kind, role)
    local claims = RoleBox.claims[kind]
    if claims then
        for _, key in ipairs(BOX_ROLES) do
            if claims[key] and claims[key]() == true then return key == role end
        end
    end
    local mine = L.Roles.Selected()
    for _, key in ipairs(BOX_ROLES) do
        if BOX_LFG[key] == mine and Wants(kind, key) then return key == role end
    end
    for _, key in ipairs(BOX_ROLES) do
        if Wants(kind, key) then return key == role end
    end
    return true
end

-- fn() says whether the toolset of `role` would show its box of this kind now (Mine picks one of them).
function RoleBox.Want(kind, role, fn)
    RoleBox.want[kind] = RoleBox.want[kind] or {}
    RoleBox.want[kind][role] = fn
end

-- The Major and Minor debuffs the game names, by one ability id each (the name comes from the
-- game client, so it is in the player's language).
local DEBUFF_IDS = { 53881, 61742, 106754, 79717, 61725, 61723, 145977, 145975, 147643, 79069, 88606, 88401,
    79907, 79117, 140699 }
local debuffNames
function RoleBox.DebuffNames()
    if not debuffNames then
        debuffNames = {}
        for _, id in ipairs(DEBUFF_IDS) do
            local name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
            if name ~= "" then debuffNames[name] = true end
        end
    end
    return debuffNames
end

-- Your worn sets whose bonus runs on a timer: { name, cd } (cd only from English set text).
function RoleBox.WornTimedSets()
    local list = {}
    for _, set in ipairs(L.Loadout.Sets()) do
        if set.timed then list[#list + 1] = { name = set.name, cd = set.cd } end
    end
    return list
end

-- The pieces a role toolset's own boxes and windows are made of. T is the addon's theme; Saved()
-- returns its saved table.
function RoleBox.Label(T, name, parent, size, color, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(T.Font("$(ANTIQUE_FONT)|" .. (size or 16) .. "|soft-shadow-thin"))
    label:SetColor((color or T.TEXT):UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    return label
end

-- Making controls in a fight costs frames. So as many parts as a box ever used are made ahead, out of combat:
-- Make(i) makes part i, hidden, unless it is there. Returns Note(i): the box uses i parts now.
function RoleBox.Ahead(name, Make)
    L.sv.boxParts = L.sv.boxParts or {}
    local parts, i = L.sv.boxParts, 0
    L.Prebuild({ function()
        i = i + 1
        if i > (parts[name] or 0) then return end
        Make(i)
        return true
    end })
    return function(count)
        if count > (parts[name] or 0) then parts[name] = count end
    end
end

-- A bar: a dim back and a fill. bar.Set(share, color, aim); aim = a thin mark at that share.
function RoleBox.Bar(T, name, parent, w, h)
    local bar = { w = w }
    bar.back = T.Rect(name .. "Back", parent, T.STRIPE, DL_CONTROLS, 1)
    bar.back:SetDimensions(w, h)
    bar.fill = T.Rect(name .. "Fill", parent, T.GOOD, DL_CONTROLS, 2)
    bar.fill:SetHeight(h)
    bar.fill:SetAnchor(TOPLEFT, bar.back, TOPLEFT, 0, 0)
    local function SetAim(aim)
        if not bar.tick then
            if not aim then return end
            bar.tick = T.Rect(name .. "Tick", parent, T.TEXT, DL_CONTROLS, 3)
            bar.tick:SetDimensions(2, h + 6)
        end
        bar.tick:SetHidden(aim == nil)
        if not aim then return end
        bar.tick:ClearAnchors()
        bar.tick:SetAnchor(LEFT, bar.back, LEFT, zo_round(bar.w * aim), 0)
    end
    function bar.Set(share, color, aim)
        share = zo_clamp(share or 0, 0, 1)
        bar.fill:SetWidth(math.max(1, zo_round(bar.w * share)))
        bar.fill:SetHidden(share <= 0)
        if color then T.Paint(bar.fill, color) end
        SetAim(aim)
    end
    function bar.SetHidden(hidden)
        bar.back:SetHidden(hidden)
        bar.fill:SetHidden(hidden)
        if hidden then SetAim(nil) end
    end
    return bar
end

-- The corner you drag to size a box while it is being moved. o: low, high and step of the size,
-- get() and set(size); topLeft = true (or a function that says so) when the box keeps its top left
-- corner, else its middle. The caller shows it while moving (grip:SetHidden).
function RoleBox.SizeGrip(T, win, o)
    local name = win:GetName() .. "FurySizeGrip"
    local grip = WINDOW_MANAGER:CreateControl(name, win, CT_CONTROL)
    grip:SetDimensions(16, 16)
    grip:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 0, 0)
    grip:SetDrawLayer(DL_OVERLAY)
    grip:SetMouseEnabled(true)
    grip:SetHidden(true)
    T.Rect(name .. "Fill", grip, T.VIOLET, DL_OVERLAY, 5):SetAnchorFill(grip)
    T.Tip(grip, GetString(SI_LIBFURY_SIZE_GRIP_TIP))
    local drag   -- while dragging: the fixed point, the size at the start and the mouse's way from the point

    local function Away(x, y)
        local mx, my = GetUIMousePosition()
        return (mx - x) + (my - y)
    end
    local function Follow()
        local size = drag.size * Away(drag.x, drag.y) / drag.away
        size = zo_clamp(zo_round(size / o.step) * o.step, o.low, o.high)
        if size ~= o.get() then o.set(size) end
    end
    local function Stop()
        if not drag then return end
        drag = nil
        EVENT_MANAGER:UnregisterForUpdate(name)
        WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
    end

    grip:SetHandler("OnMouseDown", function(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local x, y = win:GetCenter()
        local corner = o.topLeft
        if type(corner) == "function" then corner = corner() end
        if corner then x, y = win:GetLeft(), win:GetTop() end
        drag = { x = x, y = y, size = o.get(), away = zo_max(Away(x, y), 10) }
        -- check-ok timer-every-frame: follows the mouse only while the grip is held down
        EVENT_MANAGER:RegisterForUpdate(name, 0, Follow)
    end)
    grip:SetHandler("OnMouseUp", Stop)
    grip:SetHandler("OnEffectivelyHidden", Stop)
    grip:SetHandler("OnMouseEnter", function() WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_RESIZE_NWSE) end, "FuryGrip")
    grip:SetHandler("OnMouseExit", function()
        if not drag then WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end
    end, "FuryGrip")
    return grip
end

-- Where a box is and how big, in Saved(): keys = { x, y, scale, corner }, from the middle of the screen to its
-- top left corner (corner = true) or its middle. rule (LibFury/Places.lua makes it): low and high of the size,
-- middle = always the middle, Spot() = a place more boxes share or nil, Moved() after a change of it, Yields().
function RoleBox.Place(Saved, keys, rule)
    local p = { low = rule.low or 50, high = rule.high or 150, middle = rule.middle }
    local function Spot() return rule.Spot and rule.Spot(p) end
    local function OwnCorner() return keys[4] ~= nil and Saved()[keys[4]] == true end

    function p.Corner() return Spot() ~= nil or OwnCorner() end
    function p.Yields() return rule.Yields ~= nil and rule.Yields() end

    function p.Size()
        local spot = Spot()
        return zo_clamp(spot and spot.size or Saved()[keys[3]] or 100, p.low, p.high)
    end
    function p.SetSize(size)
        local spot = Spot()
        if not spot then
            Saved()[keys[3]] = size
            return
        end
        spot.size = size
        rule.Moved()
    end

    local function Point()
        local spot, sv = Spot(), Saved()
        return spot and spot.x or sv[keys[1]], spot and spot.y or sv[keys[2]]
    end

    -- Puts the box in its place, or `slide` below it.
    function p.Anchor(win, slide)
        local x, y = Point()
        p.win = win
        win:ClearAnchors()
        win:SetAnchor(p.Corner() and TOPLEFT or CENTER, GuiRoot, CENTER, x, y + (slide or 0))
    end

    -- The top left corner of its place, from the middle of the screen, for a box this big.
    function p.TopLeft(w, h)
        local x, y = Point()
        if p.Corner() then return x, y end
        return x - w / 2, y - h / 2
    end

    local function Put(spot, x, y)
        if not spot then
            local sv = Saved()
            sv[keys[1]], sv[keys[2]] = x, y
            return
        end
        spot.x, spot.y = x, y
        rule.Moved()
    end

    -- After a drag.
    function p.Save(win)
        local spot, sv = Spot(), Saved()
        if keys[4] and not spot then sv[keys[4]] = not rule.middle end
        local x, y = win:GetCenter()
        if p.Corner() then x, y = win:GetLeft(), win:GetTop() end
        local cx, cy = GuiRoot:GetCenter()
        Put(spot, zo_round(x - cx), zo_round(y - cy))
    end

    -- A move made away from the box itself: its top left corner goes to x, y from the middle of the screen. w, h =
    -- how big the box is.
    function p.MoveTo(x, y, w, h)
        local spot = Spot()
        if keys[4] and not spot then Saved()[keys[4]] = not rule.middle end
        if not p.Corner() then x, y = x + w / 2, y + h / 2 end
        Put(spot, zo_round(x), zo_round(y))
    end

    -- Its own place as a shared one: always the top left corner, because the boxes differ in size.
    function p.Own()
        local sv = Saved()
        local x, y, size = sv[keys[1]], sv[keys[2]], sv[keys[3]] or 100
        if OwnCorner() then return { x = x, y = y, size = size } end
        local w, h = 260 * size / 100, size     -- a box that was not made yet: about the usual size
        if p.win then w, h = p.win:GetDimensions() end
        return { x = zo_round(x - w / 2), y = zo_round(y - h / 2), size = size }
    end
    return p
end

-- Boxes under each other: a box that grows over the one below it moves that one down, on the screen only. The saved
-- places stay, and while boxes are being moved each one is in its own place.
local STACK_GAP = 4
local BACK_MS = 2000           -- a box goes back up only after it had room this long, so it does not jump about
local stack = {}               -- every box that takes part
local waiting = false

-- Do they cover each other, with at least half of the narrower one under the other? Side by side is no stack.
local function Covers(above, b, y)
    local shared = math.min(above.x + above.w, b.x + b.w) - math.max(above.x, b.x)
    return shared * 2 >= math.min(above.w, b.w) and above.top < y + b.h and above.top + above.h > y
end

-- Where box i of the list has room: its own place, or under the boxes that cover it.
local function Room(list, i)
    local b = list[i]
    local y, moved = b.y, true
    while moved do
        moved = false
        for j = 1, i - 1 do
            if Covers(list[j], b, y) then y, moved = list[j].top + list[j].h + STACK_GAP, true end
        end
    end
    return y
end

local function Slide(b, slide)
    if slide == b.slide then return end
    b.slide, b.backAt = slide, nil
    b.place.Anchor(b.win, slide)
end

-- Runs only when a box changed its size or place, or came or went.
local function Arrange()
    local list, moving, now, later = {}, false, GetFrameTimeMilliseconds(), false
    for _, b in ipairs(stack) do
        moving = moving or b.moving
        if b.up then
            b.x, b.y = b.place.TopLeft(b.w, b.h)
            list[#list + 1] = b
        else
            Slide(b, 0)
        end
    end
    table.sort(list, function(a, b)
        if a.y ~= b.y then return a.y < b.y end
        return a.order < b.order
    end)
    for i, b in ipairs(list) do
        local slide = moving and 0 or Room(list, i) - b.y
        if slide < b.slide and not moving then
            b.backAt = b.backAt or now + BACK_MS
            if now < b.backAt then slide, later = b.slide, true end
        else
            b.backAt = nil
        end
        Slide(b, slide)
        b.top = b.y + slide
    end
    if not later or waiting then return end
    waiting = true
    zo_callLater(function()
        waiting = false
        Arrange()
    end, BACK_MS)
end

-- A box on the HUD that remembers its place and size: b.Size(w, h), b.Place(), b.Show(shown); b.plain = true for
-- one without a background. Only the box is scaled, never the window: that would move with its size.
function RoleBox.Frame(T, name, Saved, place)
    local b = { place = place, slide = 0, up = false, moving = false, order = #stack + 1 }
    local width, height = 200, 40
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", place.Save)
    local box = WINDOW_MANAGER:CreateControl(name .. "Box", win, CT_CONTROL)
    box:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    b.win, b.box = win, box
    b.hud = T.Hud(name, box, true)
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    b.fragment = fragment

    local function Changed()
        if b.up and not place.middle then Arrange() end
    end
    local function Fit()
        local scale = place.Size() / 100
        b.w, b.h = width * scale, height * scale
        box:SetDimensions(width, height)
        win:SetDimensions(b.w, b.h)
    end
    function b.Size(w, h)
        width, height = w or width, h or height
        Fit()
        Changed()
    end
    function b.Place()
        box:SetScale(place.Size() / 100)
        Fit()
        place.Anchor(win, b.slide)
        Changed()
    end
    local grip   -- made the first time the box is being moved
    local function ShowGrip(moving)
        if moving and not grip then
            grip = RoleBox.SizeGrip(T, win, { low = place.low, high = place.high, step = 5, get = place.Size, topLeft = place.Corner,
                set = function(size)
                    place.SetSize(size)
                    b.Place()
                end })
        end
        if grip then grip:SetHidden(not moving) end
    end
    local wasMoving, wasBack   -- the boxes ask with every redraw: the game is told only what is new
    -- Returns true when another role's box has the place.
    function b.Show(shown)
        local yields, saved = place.Yields(), Saved()
        local moving = saved.moving == true and not yields
        local back = not b.plain and saved.boxBg ~= false
        if moving ~= wasMoving then
            ShowGrip(moving)
            win:SetMouseEnabled(moving)
            win:SetMovable(moving)
        end
        if moving ~= wasMoving or back ~= wasBack then b.hud.Set(back, moving) end
        local up = not yields and (shown or moving) == true
        local changed = up ~= b.up or moving ~= wasMoving
        wasMoving, wasBack = moving, back
        b.up, b.moving = up, moving
        box:SetHidden(not up)
        if changed and not place.middle then Arrange() end
        return yields
    end
    if not place.middle then stack[#stack + 1] = b end
    b.Place()
    return b
end

-- Lines of text (RoleBox.Lines) inside a page that draws the rest itself, `width` wide. Draw(y, Fill) puts them y
-- under the top, filled by Fill(lines), and returns where they end.
function RoleBox.View(T, parent, name, width)
    local view = { child = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL), lineWidth = width, lineCount = 0 }
    view.child:SetWidth(width)
    function view:GetName() return name end
    function view.Hide() view.child:SetHidden(true) end
    function view.Draw(y, Fill)
        view.child:ClearAnchors()
        view.child:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y)
        view.child:SetHidden(false)
        local lines = RoleBox.Lines(T, view)
        Fill(lines)
        lines.Done()
        local height = lines.Height()
        view.child:SetHeight(height)
        return y + height
    end
    return view
end

-- A Fury window with a title and a close button; Esc closes it. With `scroll`, win.child is a
-- scrolling body that ends `scroll` above the bottom.
function RoleBox.Window(T, name, w, h, title, scroll)
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(w, h)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local label = RoleBox.Label(T, name .. "Title", win, 26, T.TEXT)
    label:SetFont(T.Font(T.FONT_TITLE))
    label:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14)
    label:SetText(title)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:HideTopLevel(win) end)
    T.Window(win)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    if scroll then
        local body = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Body", win, "ZO_ScrollContainer")
        body:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 62)
        body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -(scroll or 20))
        win.child = body:GetNamedChild("ScrollChild")
        win.lineWidth = w - 64
        win.lineCount = 0
    end
    return win
end

-- Shows a window in front of the other Fury windows.
function RoleBox.Show(T, win)
    if win:IsHidden() then SCENE_MANAGER:ShowTopLevel(win) end
    T.OnTop(win)
end

local LINE_COLOR = { title = "BLUE", head = "VIOLET", sub = "SUB", good = "GOOD", bad = "BAD", warn = "WARN", low = "ORANGE",
    muted = "MUTED", blue = "BLUE", link = "BLUE" }
local ROW_H = 24
-- A row of numbers: its name, then up to three columns. Each is { its right edge, its width } in shares of the line.
local ROW_NAME, ROW_COLUMNS = 0.38, { { 0.54, 0.15 }, { 0.70, 0.15 }, { 0.99, 0.28 } }

local function OpenLink(label, button, upInside)
    if not (upInside and button == MOUSE_BUTTON_INDEX_LEFT and label.furyUrl) then return end
    RequestOpenUnsafeURL(label.furyUrl)
end

-- A name and up to three values to its right; each stays on its one line.
local function NewRow(T, name, win)
    local row = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
    row:SetDimensions(win.lineWidth, ROW_H)
    row.stripe = T.Rect(name .. "Stripe", row, T.STRIPE)
    row.stripe:SetAnchorFill(row)
    local function Cell(suffix, width, align)
        local label = RoleBox.Label(T, name .. suffix, row, 18, T.TEXT, align)
        label:SetFont(T.Font(L.FONT_18))
        label:SetDimensions(width * win.lineWidth, ROW_H)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        return label
    end
    row.label = Cell("Name", ROW_NAME)
    row.label:SetAnchor(LEFT, row, LEFT, 0, 0)
    for i, column in ipairs(ROW_COLUMNS) do
        row[i] = Cell("Value" .. i, column[2], TEXT_ALIGN_RIGHT)
        row[i]:SetAnchor(RIGHT, row, LEFT, column[1] * win.lineWidth, 0)
    end
    T.Tip(row, function() return row.furyTip end)
    row:SetHandler("OnMouseUp", function(_, button, upInside)
        if row.furyClick and upInside and button == MOUSE_BUTTON_INDEX_LEFT then row.furyClick() end
    end)
    return row
end

-- values = up to three, each a text, { text, kind } or false for none; tip = what the name means; onClick = the
-- row can be clicked.
local function FillRow(T, row, name, values, tip, onClick)
    row.label:SetText(name)
    for i = 1, #ROW_COLUMNS do
        local value = values[i] or ""
        local text, kind = value, nil
        if type(value) == "table" then text, kind = value[1], value[2] end
        row[i]:SetText(text)
        T.Paint(row[i], T[LINE_COLOR[kind] or "TEXT"])
    end
    row.furyTip, row.furyClick = tip, onClick
    T.Paint(row.label, onClick and T.BLUE or T.TEXT)
    row:SetMouseEnabled(tip ~= nil or onClick ~= nil)
end

-- Fills a RoleBox.Window's scrolling body from the top: lines.Add(text, kind, gap, url) for a text
-- (kind = a name in LINE_COLOR or nil, url = the line opens a page), lines.Row and lines.Heads for numbers in
-- columns, lines.Control(control, gap) for your own control, and lines.Done() to hide what an earlier fill left over.
function RoleBox.Lines(T, win)
    local prefix = win:GetName() .. "Line"
    local index, rows, previous = 0, 0, nil
    local run = 0   -- rows in a row so far: every second one is shaded, so the eye can follow a line across
    local lines, placed = { win = win }, {}
    win.extras = win.extras or {}
    win.lineRun = (win.lineRun or 0) + 1

    local function Place(control, gap)
        control:SetHidden(false)
        control:ClearAnchors()
        if previous then
            control:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, gap)
        else
            control:SetAnchor(TOPLEFT, win.child, TOPLEFT, 0, 0)
        end
        placed[#placed + 1] = { control, previous and gap or 0 }
        previous = control
    end

    function lines.Control(control, gap)
        run = 0
        Place(control, gap or 8)
        win.extras[control] = index
        control.furyLineRun = win.lineRun
    end

    -- tip = what the line means, shown when you point at it.
    function lines.Add(text, kind, gap, url, tip)
        index, run = index + 1, 0
        local label = WINDOW_MANAGER:GetControlByName(prefix .. index)
            or WINDOW_MANAGER:CreateControl(prefix .. index, win.child, CT_LABEL)
        label:SetWidth(win.lineWidth)
        label:SetFont(T.Font(kind == "title" and T.FONT_SECTION or kind == "head" and T.FONT_HEADER or L.FONT_18))
        T.Paint(label, T[LINE_COLOR[url and "link" or kind] or "TEXT"])
        label:SetText(text)
        if url and not label.furyUrl then label:SetHandler("OnMouseUp", OpenLink, "FuryOpenLink") end
        label.furyUrl = url
        if tip or label.libFuryTip then T.Tip(label, tip) end
        label:SetMouseEnabled(url ~= nil or tip ~= nil)
        Place(label, gap or (kind == "title" and 16 or kind == "head" and 10 or 4))
    end

    function lines.Row(name, values, tip, onClick)
        rows, run = rows + 1, run + 1
        local row = WINDOW_MANAGER:GetControlByName(prefix .. "Row" .. rows) or NewRow(T, prefix .. "Row" .. rows, win)
        FillRow(T, row, name, values, tip, onClick)
        row.stripe:SetHidden(run % 2 == 1)
        Place(row, 0)
        return row
    end
    -- What the columns of the rows under it are.
    function lines.Heads(...)
        local values = { ... }
        for i, text in ipairs(values) do values[i] = { text, "head" } end
        lines.Row("", values).stripe:SetHidden(true)
        run = 0
    end

    -- From the top of the first line to the bottom of the last one. Added up: the game places the controls
    -- only after this frame.
    function lines.Height()
        local height = 0
        for _, line in ipairs(placed) do
            local control = line[1]
            height = height + line[2] + (control:GetType() == CT_LABEL and control:GetTextHeight() or control:GetHeight())
        end
        return height
    end

    function lines.Done()
        for control in pairs(win.extras) do
            if control.furyLineRun ~= win.lineRun then control:SetHidden(true) end
        end
        for i = index + 1, win.lineCount do
            WINDOW_MANAGER:GetControlByName(prefix .. i):SetHidden(true)
        end
        win.lineCount = math.max(win.lineCount, index)
        for i = rows + 1, win.rowCount or 0 do
            WINDOW_MANAGER:GetControlByName(prefix .. "Row" .. i):SetHidden(true)
        end
        win.rowCount = math.max(win.rowCount or 0, rows)
    end
    return lines
end

-- A window with a text to copy or to read. Returns its Show(title, hint, text, selectable): with
-- selectable the text is marked, ready for Ctrl+C.
function RoleBox.TextWindow(T, name)
    local win = RoleBox.Window(T, name, 640, 520, "")
    local hintLabel = RoleBox.Label(T, name .. "Hint", win, 16, T.SUB)
    hintLabel:SetDimensions(600, 0)
    hintLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 60)
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name .. "BoxBg", win, "ZO_MultiLineEditBackdrop_Keyboard")
    back:SetAnchor(TOPLEFT, hintLabel, BOTTOMLEFT, 0, 8)
    back:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -60)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Box", back, "ZO_DefaultEditMultiLineForBackdrop")
    box:SetFont(T.Font(T.FONT_BODY))
    box:SetMultiLine(true)
    box:SetNewLineEnabled(true)
    box:SetMaxInputChars(20000)
    T.SkinEdit(back, box)
    local function SelectAll()
        box:TakeFocus()
        box:SelectAll()
    end
    local select = T.Button(name .. "Select", win, GetString(SI_LIBFURY_W_SELECT_ALL), SelectAll,
        GetString(SI_LIBFURY_W_SELECTS_ALL_THE_TEXT_THEN_PRESS))
    select:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -18)
    T.KeepSize(win)
    return function(title, hint, text, selectable)
        win:GetNamedChild("Title"):SetText(title)
        hintLabel:SetText(hint)
        box:SetText(text)
        select:SetHidden(not selectable)
        RoleBox.Show(T, win)
        if selectable then SelectAll() end
    end
end
