-- Display.lua
-- Draws the panel (holder, timers, swap order) and the big call text.

local FC = FluctuatingCurrent
local WM = WINDOW_MANAGER

local WIDTH, ROW = 290, 23
local GREEN, YELLOW, RED = { 0.35, 0.9, 0.45 }, { 1, 0.82, 0.25 }, { 1, 0.3, 0.25 }
local BLUE, WHITE, GREY  = { 0.45, 0.8, 1 }, { 1, 1, 1 }, { 0.6, 0.6, 0.6 }

-- Colour and sound for each kind of call that FC.GetCall can return.
local CALLS = {
    ready     = { color = BLUE,   sound = SOUNDS.NEW_TIMED_NOTIFICATION },
    gained    = { color = BLUE,   sound = SOUNDS.OBJECTIVE_DISCOVERED },
    next      = { color = BLUE,   sound = SOUNDS.NEW_TIMED_NOTIFICATION },
    countdown = { color = YELLOW, sound = SOUNDS.COUNTDOWN_TICK, eachNumber = true },
    pass      = { color = RED,    sound = SOUNDS.DUEL_START, repeats = true },
    take      = { color = GREEN,  sound = SOUNDS.DUEL_START, repeats = true },
    danger    = { color = RED,    sound = SOUNDS.DUEL_BOUNDARY_WARNING, repeats = true },
}

local panel, call
local panelHeight = 102
local rows = {}

local function Label(parent, size, align)
    local label = WM:CreateControl(nil, parent, CT_LABEL)
    label:SetFont("$(BOLD_FONT)|" .. size .. "|soft-shadow-thick")
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local function Box(parent, r, g, b, a)
    local box = WM:CreateControl(nil, parent, CT_BACKDROP)
    box:SetCenterColor(r, g, b, a)
    box:SetEdgeColor(0, 0, 0, 0)
    return box
end

local function Set(label, text, color)
    label:SetText(text)
    label:SetColor(color[1], color[2], color[3], 1)
end

-- A window you can drag while it is unlocked. It remembers where you left it.
-- Everything is drawn on win.content, so the size setting only scales that part
-- and never shifts the window's position.
local function Window(name, saved)
    local win = WM:CreateTopLevelWindow(name)
    win.content = WM:CreateControl(nil, win, CT_CONTROL)
    win.content:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetHidden(true)
    win:SetHandler("OnMoveStop", function(self)
        -- Saved as the middle of the top edge, measured from the screen's centre.
        local x = self:GetCenter()
        local cx, cy = GuiRoot:GetCenter()
        saved.x, saved.y = x - cx, self:GetTop() - cy
    end)
    return win
end

local function Resize(win, width, height, percent)
    win.content:SetDimensions(width, height)
    win.content:SetScale(percent / 100)
    win:SetDimensions(width * percent / 100, height * percent / 100)
end

local function Place(win, saved)
    win:ClearAnchors()
    win:SetAnchor(TOP, GuiRoot, CENTER, saved.x, saved.y)
end

function FC.ApplyLayout()
    Resize(panel, WIDTH, panelHeight, FC.sv.panelScale)
    Resize(call, 900, 60, FC.sv.callScale)
    Place(panel, FC.sv.panelPos)
    Place(call, FC.sv.callPos)
    for _, win in ipairs({ panel, call }) do
        win:SetMouseEnabled(FC.moving == true)
        win:SetMovable(FC.moving == true)
    end
    call.background:SetHidden(not FC.moving)
end

function FC.CreateDisplay()
    panel = Window("FluctuatingCurrentPanel", FC.sv.panelPos)
    panel.background = Box(panel.content, 0, 0, 0, 0.6)
    panel.background:SetAnchorFill(panel.content)

    panel.holder = Label(panel.content, 22)
    panel.holder:SetAnchor(TOPLEFT, panel.content, TOPLEFT, 10, 6)
    panel.holder:SetDimensions(WIDTH - 80, 28)
    panel.holder:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    panel.time = Label(panel.content, 22, TEXT_ALIGN_RIGHT)
    panel.time:SetAnchor(TOPRIGHT, panel.content, TOPRIGHT, -10, 6)
    panel.time:SetDimensions(60, 28)

    panel.track = Box(panel.content, 1, 1, 1, 0.15)
    panel.track:SetAnchor(TOPLEFT, panel.content, TOPLEFT, 10, 38)
    panel.track:SetDimensions(WIDTH - 20, 8)
    panel.fill = Box(panel.content, 1, 1, 1, 1)
    panel.fill:SetAnchor(TOPLEFT, panel.track, TOPLEFT, 0, 0)
    panel.fill:SetDimensions(1, 8)

    panel.next = Label(panel.content, 18)
    panel.next:SetAnchor(TOPLEFT, panel.content, TOPLEFT, 10, 50)
    panel.next:SetDimensions(WIDTH - 20, 24)
    panel.next:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    panel.window = Label(panel.content, 16)
    panel.window:SetAnchor(TOPLEFT, panel.content, TOPLEFT, 10, 74)
    panel.window:SetDimensions(WIDTH - 20, 22)

    for i = 1, FC.SLOTS do
        local y = 102 + (i - 1) * ROW
        local row = { name = Label(panel.content, 16), status = Label(panel.content, 16, TEXT_ALIGN_RIGHT) }
        row.name:SetAnchor(TOPLEFT, panel.content, TOPLEFT, 10, y)
        row.name:SetDimensions(WIDTH - 110, ROW)
        row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        row.status:SetAnchor(TOPRIGHT, panel.content, TOPRIGHT, -10, y)
        row.status:SetDimensions(90, ROW)
        rows[i] = row
    end

    call = Window("FluctuatingCurrentCall", FC.sv.callPos)
    call.background = Box(call.content, 0, 0, 0, 0.5)
    call.background:SetAnchorFill(call.content)
    call.text = Label(call.content, 44, TEXT_ALIGN_CENTER)
    call.text:SetAnchorFill(call.content)

    FC.ApplyLayout()
end

------------------------------------------------------------
-- Updating, ten times a second
------------------------------------------------------------
local function UpdateHeader(now)
    local s = FC.state
    local nextName = FC.NextUp()
    local fraction, color = 0, GREY

    if s.holder then
        local held, left = now - s.heldSince, math.max(0, s.windowEnd - now)
        if FC.NeedsSwap() then
            -- Counts up towards the hold that kills you.
            fraction = held / FC.MAX_HOLD
            color = held >= FC.sv.swapAfter and RED
                or held >= FC.sv.swapAfter - 3 and YELLOW or GREEN
        else
            local total = math.max(1, s.windowEnd - s.heldSince)
            fraction, color = left / total, BLUE
        end
        Set(panel.holder, FC.Short(s.holderName), color)
        Set(panel.time, string.format("%.1f", held), color)
        Set(panel.window, string.format("Current ends in %d", math.ceil(left)), GREY)
    else
        Set(panel.holder, "No current", GREY)
        Set(panel.time, "", GREY)
        local wait = s.nextCast and s.nextCast - now
        if wait and wait > 0 then
            Set(panel.window, string.format("Next current in about %d", math.ceil(wait)), GREY)
        else
            Set(panel.window, wait and "Next current any moment" or "Waiting for the first current", GREY)
        end
    end

    fraction = math.max(0, math.min(1, fraction))
    panel.fill:SetHidden(fraction <= 0)
    panel.fill:SetWidth(math.max(1, (WIDTH - 20) * fraction))
    panel.fill:SetCenterColor(color[1], color[2], color[3], 1)

    if #FC.GetOrder() == 0 then
        Set(panel.next, "No swap order set", GREY)
    elseif s.holder and not FC.NeedsSwap() then
        Set(panel.next, "No swap needed", GREY)
    elseif nextName then
        Set(panel.next, "Next: " .. FC.Short(nextName), WHITE)
    else
        Set(panel.next, "Next: nobody is clear!", RED)
    end
end

local function UpdateRows(now)
    local order = FC.sv.showOrder and FC.GetOrder() or {}
    local _, nextKey = FC.NextUp()
    local me, s = FC.MyKey(), FC.state
    if s.holder and not FC.NeedsSwap() then nextKey = nil end
    for i, row in ipairs(rows) do
        local name = order[i]
        row.name:SetHidden(not name)
        row.status:SetHidden(not name)
        if name then
            local key = FC.Key(name)
            local why = FC.WhyNot(key, now)
            local text, color = "clear", GREEN
            if key == s.holder then
                text, color = "holding", YELLOW
            elseif why == "locked" then
                text, color = string.format("%d", math.ceil(s.locked[key].ends - now)), RED
            elseif why then
                text, color = why, GREY
            elseif key == nextKey then
                text, color = "next", BLUE
            end
            Set(row.name, i .. ". " .. FC.Short(name), key == me and YELLOW or WHITE)
            Set(row.status, text, color)
        end
    end
    local count = math.min(#order, FC.SLOTS)
    local height = count > 0 and 110 + count * ROW or 102
    if height ~= panelHeight then
        panelHeight = height
        Resize(panel, WIDTH, height, FC.sv.panelScale)
    end
end

local lastKind, lastText, lastSound = nil, nil, 0
local function UpdateCall(now)
    local kind, text = FC.GetCall()
    local style = kind and CALLS[kind]
    if style then
        Set(call.text, text, style.color)
        local play = kind ~= lastKind
            or (style.eachNumber and text ~= lastText)
            or (style.repeats and now - lastSound >= 1)
        if play then
            if FC.sv.sounds then PlaySound(style.sound) end
            lastSound = now
        end
    end
    lastKind, lastText = kind, text
    return style ~= nil
end

function FC.UpdateDisplay(active)
    local now = FC.Now()
    if FC.moving then
        -- Example content, so there's something to see while dragging.
        panel:SetHidden(false)
        call:SetHidden(false)
        UpdateHeader(now)
        UpdateRows(now)
        -- Real calls still come through if you forget to lock it before a fight.
        if not (active and UpdateCall(now)) then
            Set(call.text, "CALLS SHOW HERE", YELLOW)
        end
        return
    end

    -- Hide behind menus, the map, the bank and so on.
    local onHud = SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    if not active then
        panel:SetHidden(true)
        call:SetHidden(true)
        lastKind, lastText = nil, nil
        return
    end
    UpdateHeader(now)
    UpdateRows(now)
    local hasCall = UpdateCall(now)
    panel:SetHidden(not onHud or not FC.sv.showPanel)
    call:SetHidden(not onHud or not hasCall)
end
