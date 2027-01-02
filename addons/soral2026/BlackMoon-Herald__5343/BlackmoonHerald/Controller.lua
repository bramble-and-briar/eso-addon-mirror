-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Our windows with a controller. The left stick or the directional pad moves a bright frame from one
-- thing that can be clicked to the next, and the buttons at the bottom of the screen click it.
-- The windows themselves stay as they are: everything goes through the handlers the mouse uses.
local HUD = BlackmoonHerald
local WM = WINDOW_MANAGER
local SCENE, MOVE_SCENE = "BlackmoonHeraldPad", "BlackmoonHeraldPadMove"
local STRIP = 86 -- height of the game's row of buttons at the bottom, with a little air

local roots -- the windows that the frame moves in, the first one is the main one
local popup, menu -- the list that takes the place of the mouse's menu, and what is in it now
local focus, focusAt -- the control in the frame, and where it was
local ring, vertical, horizontal, wheel
local scene, current, wantedBack
local listening = {}

local function Guard(func) return function(...)
    local ok, result = pcall(func, ...)
    if ok then return result end
    HUD.sv.padErrors = HUD.sv.padErrors or {}
    HUD.sv.padErrors.controller = tostring(result):sub(1, 1000)
end end
local function Sound(name) if SOUNDS and SOUNDS[name] then PlaySound(SOUNDS[name]) end end

-- What the frame can go to ------------------------------------------------------------------------

local function Rect(control) return { control:GetLeft(), control:GetTop(), control:GetRight(), control:GetBottom() } end

-- A row that only lights up under the mouse counts only when nothing in it can be clicked.
local function Gather(control, found)
    if control:IsControlHidden() or control.padSkip then return false end
    local inside = false
    for i = 1, control:GetNumChildren() do inside = Gather(control:GetChild(i), found) or inside end
    local edit = control:GetType() == CT_EDITBOX
    local able = control.padStep or control:IsMouseEnabled() and (edit or control:GetHandler("OnMouseUp")
        or not inside and (control:GetHandler("OnMouseEnter") or control:GetType() == CT_SCROLL and control:GetHandler("OnMouseWheel")))
    if able then found[#found + 1] = control end
    return able and true or inside
end

local function Targets()
    local found = {}
    if menu then
        Gather(popup, found)
    else
        for _, root in ipairs(roots or {}) do
            if not root:IsHidden() then for i = 1, root:GetNumChildren() do Gather(root:GetChild(i), found) end end
        end
    end
    return found
end

local function EachParent(control, run)
    local parent = control:GetParent()
    while parent and parent ~= GuiRoot do
        if run(parent) then return parent end
        parent = parent:GetParent()
    end
end

local strip
local function UpdateStrip() if strip and KEYBIND_STRIP:HasKeybindButtonGroup(strip) then KEYBIND_STRIP:UpdateKeybindButtonGroup(strip) end end

local function Hover(control, event)
    local handler = control:GetHandler(event)
    if handler then handler(control) end
    EachParent(control, function(parent)
        for _, root in ipairs(roots or {}) do if parent == root then return true end end
        local over = parent:GetHandler(event)
        if over then over(parent) end
    end)
end

local function SetFocus(control)
    if focus and focus ~= control then
        Guard(Hover)(focus, "OnMouseExit")
        if focus:GetType() == CT_EDITBOX and focus:HasFocus() then focus:LoseFocus() end
    end
    local changed = focus ~= control
    focus = control
    if not ring then
        ring = WM:CreateTopLevelWindow("BlackmoonHeraldPadRing")
        ring:SetDrawTier(DT_HIGH)
        ring:SetDrawLayer(DL_OVERLAY)
        ring:SetMouseEnabled(false)
        local edge = WM:CreateControl("BlackmoonHeraldPadRingEdge", ring, CT_BACKDROP)
        edge:SetAnchorFill(ring)
        edge:SetCenterColor(1, 0.8, 0.4, 0.07)
        edge:SetEdgeTexture("", 1, 1, 3)
        edge:SetEdgeColor(1, 0.93, 0.7, 1) -- lighter than any bronze it can lie on
        edge:SetDrawLayer(DL_OVERLAY)
    end
    ring:SetHidden(not control)
    if control then
        focusAt = Rect(control)
        ring:ClearAnchors()
        ring:SetAnchor(TOPLEFT, control, TOPLEFT, -3, -2)
        ring:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, 3, 2)
        if changed then Guard(Hover)(control, "OnMouseEnter") end
    end
    UpdateStrip()
end

-- The nearest one that way: first how far, then how much to the side.
local function Best(targets, from, dx, dy)
    local best, least
    local fx, fy = (from[1] + from[3]) / 2, (from[2] + from[4]) / 2
    for _, control in ipairs(targets) do
        if control ~= focus then
            local r = Rect(control)
            local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
            local ahead, gap, aside, off
            if dy ~= 0 then
                ahead, gap = (cy - fy) * dy, dy > 0 and r[2] - from[4] or from[2] - r[4]
                aside, off = zo_max(r[1] - from[3], from[1] - r[3], 0), zo_abs(cx - fx)
            else
                ahead, gap = (cx - fx) * dx, dx > 0 and r[1] - from[3] or from[1] - r[3]
                aside, off = zo_max(r[2] - from[4], from[2] - r[4], 0), zo_abs(cy - fy)
            end
            if ahead > 8 then
                local score = zo_max(gap, 0) + ahead * 0.1 + aside * 3 + off * (dy ~= 0 and 0.02 or 0.3)
                if not least or score < least then best, least = control, score end
            end
        end
    end
    return best
end

local function Nearest(targets, at)
    local best, least
    for _, control in ipairs(targets) do
        local r = Rect(control)
        local off = zo_abs(r[1] - at[1]) + zo_abs(r[2] - at[2]) * 2
        if not least or off < least then best, least = control, off end
    end
    return best
end

-- Where to begin: the picked entry of the list at the left, else the first thing at the top.
local function First()
    if menu then return popup.rows[menu.at - menu.first] end
    local main = roots and roots[1]
    if not main then return end
    if main.choices and main.chosen and main.choices[main.chosen] then return main.choices[main.chosen] end
    return Nearest(Targets(), { main:GetLeft(), main:GetTop() })
end

local function StillThere() return focus and not focus:IsHidden() end
local function CheckFocus()
    if not StillThere() then
        local at = focusAt
        SetFocus(at and Nearest(Targets(), at) or First())
    end
end

-- What the buttons do -----------------------------------------------------------------------------------

local function Main() return roots and roots[1] end
local function Click(control)
    local handler = control:GetHandler("OnMouseUp")
    if handler then handler(control, MOUSE_BUTTON_INDEX_LEFT, true, false, false, false, false) end
end

-- The one button of a window that matters most, when it is there.
local function Important()
    local main = Main()
    if menu or not main then return end
    for _, key in ipairs({ "go", "apart", "reload" }) do
        local button = main[key]
        if button and not button:IsHidden() then return button end
    end
end
local function Typing() return focus and focus:GetType() == CT_EDITBOX and focus:HasFocus() end

local function Press()
    CheckFocus()
    if not focus then return end
    if focus:GetType() == CT_EDITBOX then
        if focus:HasFocus() then focus:LoseFocus() else focus:TakeFocus() end
    elseif focus.padStep and not focus:GetHandler("OnMouseUp") then
        focus.padStep(1)
    else
        Sound("DEFAULT_CLICK")
        Click(focus)
    end
    if roots then
        CheckFocus()
        if focus then SetFocus(focus) end
    end
end

local function CloseMenu()
    if not menu then return end
    local before = menu.before
    menu = nil
    popup:SetHidden(true)
    focus, focusAt = nil, focusAt
    if before and not before:IsHidden() then SetFocus(before) elseif roots and #roots > 0 then SetFocus(First()) else SetFocus(nil) end
end

local function Back()
    if Typing() then
        focus:LoseFocus()
        UpdateStrip()
    elseif menu and #roots > 0 then
        CloseMenu()
    elseif Main() and Main().padBack and Main().padBack() then
        CheckFocus()
        UpdateStrip()
    else
        wantedBack()
    end
end

local function Turn(by)
    local main = Main()
    if menu or not main then return end
    if main.padTurn then
        main.padTurn(by)
    elseif main.choices and main.Choose and #main.choices > 0 then
        local to = main.chosen or 1
        repeat to = (to - 1 + by) % #main.choices + 1 until not (main.padLeave and main.padLeave[to])
        main.Choose(to)
        SetFocus(main.choices[main.chosen] or First())
    end
    Sound("DEFAULT_CLICK")
    CheckFocus()
end

local function Wheel(delta)
    if menu then return popup.Turn(-delta) end
    local function Roll(control)
        local handler = control:GetHandler("OnMouseWheel")
        if handler then handler(control, delta) end
        return handler ~= nil
    end
    CheckFocus()
    if focus and (Roll(focus) or EachParent(focus, Roll)) then return SetFocus(focus) end
    local main = Main()
    if main and not Roll(main) then
        for _, control in ipairs(Targets()) do Roll(control) end
    end
end

local function Move(dx, dy)
    CheckFocus()
    if not focus then return end
    if dx ~= 0 and focus.padStep then
        focus.padStep(dx)
        Sound("DEFAULT_CLICK")
        return CheckFocus()
    end
    -- At the end of a list that goes on, the list moves instead.
    local list = menu and popup or Main()
    if dy ~= 0 and list and list.padScroll and list.padScroll(focus, dy) then
        Guard(Hover)(focus, "OnMouseExit")
        Guard(Hover)(focus, "OnMouseEnter")
        return UpdateStrip()
    end
    local to = Best(Targets(), Rect(focus), dx, dy)
    if to then
        SetFocus(to)
        Sound(dy > 0 and "GAMEPAD_MENU_DOWN" or dy < 0 and "GAMEPAD_MENU_UP" or "GAMEPAD_MENU_FORWARD")
    end
end

local function Way(controller)
    local way = controller:CheckMovement()
    return way == MOVEMENT_CONTROLLER_MOVE_NEXT and 1 or way == MOVEMENT_CONTROLLER_MOVE_PREVIOUS and -1 or 0
end

function listening:UpdateDirectionalInput()
    Guard(function()
        local dx, dy = Way(horizontal), Way(vertical)
        if dy ~= 0 then Move(0, dy) elseif dx ~= 0 then Move(dx, 0) end
        local roll = Way(wheel)
        if roll ~= 0 then Wheel(-roll) end
        if roots and not StillThere() then CheckFocus() end
    end)()
    DIRECTIONAL_INPUT:ConsumeAll()
end

local function MakeStrip()
    local function Button(key, name, run, visible, hidden)
        return { keybind = key, name = name, callback = Guard(run), visible = visible, ethereal = hidden or nil }
    end
    local function CanTurn() local main = Main() return not menu and main ~= nil and (main.padTurn ~= nil or main.choices ~= nil and #main.choices > 1) end
    return {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        Button("UI_SHORTCUT_PRIMARY", function() return Typing() and "Done" or focus and focus:GetType() == CT_EDITBOX and "Type" or "Select" end, Press),
        Button("UI_SHORTCUT_NEGATIVE", function() return Typing() and "Done" or "Back" end, Back),
        Button("UI_SHORTCUT_SECONDARY", function() local b = Important() return b and b.label:GetText() or "" end, function() local b = Important() if b then Click(b) CheckFocus() UpdateStrip() end end, function() return Important() ~= nil end),
        Button("UI_SHORTCUT_TERTIARY", "Search", function() SetFocus(Main().search) Press() end, function() local main = Main() return not menu and main ~= nil and main.search ~= nil and not main.search:IsHidden() end),
        Button("UI_SHORTCUT_LEFT_SHOULDER", "Previous", function() Turn(-1) end, CanTurn),
        Button("UI_SHORTCUT_RIGHT_SHOULDER", "Next", function() Turn(1) end, CanTurn),
        Button("UI_SHORTCUT_LEFT_TRIGGER", nil, function() for _ = 1, 3 do Wheel(1) end end, nil, true),
        Button("UI_SHORTCUT_RIGHT_TRIGGER", nil, function() for _ = 1, 3 do Wheel(-1) end end, nil, true),
    }
end

-- windows: what the frame may move in. back: what the back button does.
local attached = false
local function Attach(windows, back)
    if not strip then
        strip = MakeStrip()
        vertical = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
        horizontal = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL)
        wheel = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL, nil, function() return DIRECTIONAL_INPUT:GetY(ZO_DI_RIGHT_STICK) end)
    end
    if focus then SetFocus(nil) end
    roots, wantedBack, focusAt = windows, back, nil
    if not attached then
        attached = true
        KEYBIND_STRIP:AddKeybindButtonGroup(strip)
        DIRECTIONAL_INPUT:Activate(listening, GuiRoot)
    end
    SetFocus(First())
end

local function Detach()
    if menu then
        menu = nil
        popup:SetHidden(true)
    end
    if focus then SetFocus(nil) end
    roots, focusAt = nil, nil
    if not attached then return end
    attached = false
    KEYBIND_STRIP:RemoveKeybindButtonGroup(strip)
    DIRECTIONAL_INPUT:Deactivate(listening)
end
HUD.PadAttach, HUD.PadDetach = Attach, Detach
function HUD.PadRefresh()
    if attached and roots then
        -- The writ panel may come while the station's window is already up.
        local panel = HUD.WritPanel()
        if HUD.PadStationWindow() and roots[1] == HUD.PadStationWindow() then roots[2] = panel end
        CheckFocus()
        UpdateStrip()
    end
    HUD.PadWritChanged()
end

-- A list to choose from -------------------------------------------------------------------------------

local LINES, LINE = 14, 40
local function CreatePopup()
    popup = WM:CreateTopLevelWindow("BlackmoonHeraldPadMenu")
    popup:SetHidden(true)
    popup:SetMouseEnabled(true)
    popup:SetDrawTier(DT_HIGH)
    popup:SetDrawLayer(DL_OVERLAY)
    popup:SetClampedToScreen(true)
    local ground = WM:CreateControl("BlackmoonHeraldPadMenuGround", popup, CT_BACKDROP)
    ground:SetAnchorFill(popup)
    ground:SetCenterColor(0.035, 0.032, 0.028, 1)
    ground:SetEdgeTexture("", 1, 1, 2)
    ground:SetEdgeColor(0.62, 0.45, 0.22, 1)
    popup.title = WM:CreateControl("BlackmoonHeraldPadMenuTitle", popup, CT_LABEL)
    popup.title:SetFont("$(ANTIQUE_FONT)|26|soft-shadow-thick")
    popup.title:SetColor(0.96, 0.84, 0.56, 1)
    popup.title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    popup.title:SetDimensions(440, 34)
    popup.title:SetAnchor(TOP, popup, TOP, 0, 14)
    popup.rows = {}
    for i = 1, LINES do
        local row = WM:CreateControl("BlackmoonHeraldPadMenuRow" .. i, popup, CT_LABEL)
        row:SetFont("$(BOLD_FONT)|20|soft-shadow-thin")
        row:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        row:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        row:SetDimensions(440, LINE - 4)
        row:SetMouseEnabled(true)
        row:SetHandler("OnMouseUp", function()
            local entry = menu and menu.list[menu.first + i]
            if not entry then return end
            CloseMenu()
            entry[2]()
        end)
        popup.rows[i] = row
    end
    popup.more = WM:CreateControl("BlackmoonHeraldPadMenuMore", popup, CT_LABEL)
    popup.more:SetFont("$(MEDIUM_FONT)|15|soft-shadow-thin")
    popup.more:SetColor(0.75, 0.72, 0.65, 1)
    popup.more:SetAnchor(BOTTOM, popup, BOTTOM, 0, -8)
    function popup.Draw()
        for i, row in ipairs(popup.rows) do
            local entry = menu.list[menu.first + i]
            row:SetHidden(entry == nil)
            if entry then
                row:SetText(entry[1])
                row:SetColor(entry[3] and 1 or 0.93, entry[3] and 0.78 or 0.88, entry[3] and 0.36 or 0.76, 1)
            end
        end
        popup.more:SetText(#menu.list > LINES and string.format("%d to %d of %d", menu.first + 1, zo_min(menu.first + LINES, #menu.list), #menu.list) or "")
    end
    function popup.Turn(by)
        menu.first = zo_clamp(menu.first + by, 0, zo_max(#menu.list - LINES, 0))
        popup.Draw()
        CheckFocus()
    end
    function popup.padScroll(control, dy)
        local first = menu.first
        if control == popup.rows[dy > 0 and LINES or 1] then popup.Turn(dy) end
        return menu.first ~= first
    end
end

-- list: { text, what it does, true for the one chosen now }. In keyboard mode it is the game's own menu.
function HUD.ShowMenu(owner, list, title)
    if not HUD.IsPad() then
        ClearMenu()
        for _, entry in ipairs(list) do AddMenuItem(entry[1], entry[2]) end
        ShowMenu(owner)
        return
    end
    if not popup then CreatePopup() end
    local at = 1
    for i, entry in ipairs(list) do if entry[3] then at = i end end
    menu = { list = list, first = zo_clamp(at - 7, 0, zo_max(#list - LINES, 0)), at = at, before = focus }
    local head = title and 56 or 14
    popup.title:SetText(title or "")
    popup:SetDimensions(470, head + zo_min(#list, LINES) * LINE + (#list > LINES and 34 or 12))
    popup:ClearAnchors()
    popup:SetAnchor(CENTER, GuiRoot, CENTER, 0, -STRIP / 2)
    for i, row in ipairs(popup.rows) do
        row:ClearAnchors()
        row:SetAnchor(TOP, popup, TOP, 0, head + (i - 1) * LINE)
    end
    popup.Draw()
    popup:SetHidden(false)
    SetFocus(First())
end

function HUD.MoreHint() return HUD.IsPad() and "Use the right stick for more." or "Turn the mouse wheel for more." end

-- Our windows in the game's gamepad mode ------------------------------------------------------------------

-- Above the row of buttons, and small enough for it. Free() puts the window back as it was.
local function Fit(window, aside)
    if window.padBefore then return end
    local height = window:GetHeight()
    local anchors = {}
    for i = 0, window:GetNumAnchors() - 1 do
        local valid, point, to, toPoint, x, y = window:GetAnchor(i)
        if valid then anchors[#anchors + 1] = { point, to, toPoint, x, y } end
    end
    window.padBefore = { scale = window:GetScale(), anchors = anchors, hint = window.hint and window.hint:GetText() }
    local above = window.look and HUD.Look.ABOVE or 0 -- a crest over the frame
    local scale = zo_min(1, (GuiRoot:GetHeight() - STRIP - 16) / (height + above))
    window:SetScale(scale)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, aside or 0, (above * scale - STRIP) / 2)
    if window.hint then window.hint:SetText("Move with the left stick or the directional pad. The row of buttons below says what they do.") end
end
local function Free(window)
    local before = window.padBefore
    if not before then return end
    window.padBefore = nil
    window:SetScale(before.scale)
    if #before.anchors > 0 then window:ClearAnchors() end
    for _, a in ipairs(before.anchors) do window:SetAnchor(a[1], a[2], a[3], a[4], a[5]) end
    if before.hint then window.hint:SetText(before.hint) end
end
HUD.PadFit, HUD.PadFree = Fit, Free

local launcher -- only the list, with no window behind it
local function CloseScene() SCENE_MANAGER:Hide(SCENE) end
local function ShowCurrent()
    if launcher then
        Attach({}, CloseScene)
        HUD.ShowMenu(nil, launcher, "Blackmoon Herald")
    elseif current then
        Fit(current)
        current:SetHidden(false)
        Attach({ current }, function() HUD.HideWindow(current) end)
    end
end
local function HideCurrent()
    local window = current
    current, launcher = nil, nil
    Detach()
    if window then
        window:SetHidden(true)
        Free(window)
    end
end

local function Create()
    scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:RegisterCallback("StateChange", Guard(function(_, state)
        if state == SCENE_SHOWING then ShowCurrent() elseif state == SCENE_HIDDEN then HideCurrent() end
    end))
end

local function Open()
    if not scene then Create() end
    if SCENE_MANAGER:IsShowing(SCENE) then
        ShowCurrent()
    elseif SCENE_MANAGER:IsShowing("mainMenuGamepad") or SCENE_MANAGER:IsShowing("gamepad_skills_root") then
        SCENE_MANAGER:Push(SCENE)
    else
        SCENE_MANAGER:Show(SCENE)
    end
end

function HUD.ShowWindow(window)
    if not HUD.IsPad() then return SCENE_MANAGER:ShowTopLevel(window) end
    if current ~= window then HideCurrent() end
    launcher, current = nil, window
    Open()
end

-- Another window often follows at once, so the screen behind it waits a moment before it goes.
function HUD.HideWindow(window)
    if current ~= window then return SCENE_MANAGER:HideTopLevel(window) end
    HideCurrent()
    zo_callLater(function() if not current and not launcher and SCENE_MANAGER:IsShowing(SCENE) then CloseScene() end end, 400)
end

function HUD.OpenPadMenu()
    HideCurrent()
    launcher = {
        { "Settings", function() HUD.ToggleSettings(0) end },
        { "Crafting materials", function() HUD.ToggleMaterials(0) end },
        { "Zone progress", function() HUD.OnProgressCommand() end },
        { "Potion planner", function() HUD.TogglePotions(0) end },
        { "Champion points", function() HUD.OnChampionCommand() end },
        { "Skill advisor", function() if HUD.ShowAdvisor then HUD.ShowAdvisor() end end },
        { "Move the frames", function() HUD.PadMove() end },
        { "Typed commands", function() HUD.ToggleHelp() end },
        { "Bugs and suggestions", function() HUD.ToggleReport(0) end },
    }
    Open()
end

-- Moving the frames ----------------------------------------------------------------------------------------

local movables, picked, carried, moveScene
local mover = {}
local moveStrip
local function Outline(control)
    focus = nil
    SetFocus(nil)
    if not control then return end
    ring:ClearAnchors()
    ring:SetAnchor(TOPLEFT, control, TOPLEFT, -3, -3)
    ring:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, 3, 3)
    ring:SetHidden(false)
end
local function UpdateMove() if KEYBIND_STRIP:HasKeybindButtonGroup(moveStrip) then KEYBIND_STRIP:UpdateKeybindButtonGroup(moveStrip) end end

local function Drop()
    if not carried then return end
    carried = nil
    picked.drop()
    UpdateMove()
end

local function PickNext(dx, dy)
    local controls, of = {}, {}
    for _, m in ipairs(movables) do
        if not m.control:IsHidden() then
            controls[#controls + 1] = m.control
            of[m.control] = m
        end
    end
    focus = picked and picked.control
    local to = focus and Best(controls, Rect(focus), dx, dy) or not focus and controls[1]
    if to then picked = of[to] end
    Outline(picked and picked.control)
    UpdateMove()
end

function mover:UpdateDirectionalInput(seconds)
    Guard(function()
        if not carried then
            local dx, dy = Way(horizontal), Way(vertical)
            if dx ~= 0 or dy ~= 0 then PickNext(dy == 0 and dx or 0, dy) end
            return
        end
        -- The stick moves it fast or slowly, the directional pad only slowly.
        local x, y = DIRECTIONAL_INPUT:GetX(ZO_DI_LEFT_STICK), DIRECTIONAL_INPUT:GetY(ZO_DI_LEFT_STICK)
        local fine = 50 * (seconds or 0)
        local step = 1100 * (seconds or 0)
        carried.x = carried.x + x * zo_abs(x) * step + DIRECTIONAL_INPUT:GetX(ZO_DI_DPAD) * fine
        carried.y = carried.y - y * zo_abs(y) * step - DIRECTIONAL_INPUT:GetY(ZO_DI_DPAD) * fine
        local control = picked.control
        carried.x = zo_clamp(carried.x, 0, zo_max(GuiRoot:GetWidth() - (control:GetRight() - control:GetLeft()), 0))
        carried.y = zo_clamp(carried.y, 0, zo_max(GuiRoot:GetHeight() - (control:GetBottom() - control:GetTop()), 0))
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, carried.x, carried.y)
    end)()
    DIRECTIONAL_INPUT:ConsumeAll()
end

local function CreateMove()
    moveScene = ZO_Scene:New(MOVE_SCENE, SCENE_MANAGER)
    moveScene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    for _, m in ipairs(HUD.Movables()) do moveScene:AddFragment(m.fragment) end
    for _, fragment in ipairs({ COMPASS_FRAME_FRAGMENT or false, ACTION_BAR_FRAGMENT or false }) do if fragment then moveScene:AddFragment(fragment) end end
    moveStrip = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { keybind = "UI_SHORTCUT_PRIMARY", name = function() return carried and "Put it here" or "Pick up " .. (picked and picked.name or "") end, visible = function() return picked ~= nil end, callback = Guard(function()
            if carried then return Drop() end
            if picked then carried = { x = picked.control:GetLeft(), y = picked.control:GetTop() } end
            UpdateMove()
        end) },
        { keybind = "UI_SHORTCUT_NEGATIVE", name = function() return carried and "Leave it where it was" or "Done" end, callback = Guard(function()
            if not carried then return SCENE_MANAGER:Hide(MOVE_SCENE) end
            carried = nil
            picked.place()
            UpdateMove()
        end) },
        { keybind = "UI_SHORTCUT_SECONDARY", name = "Back to its first place", visible = function() return picked ~= nil and not carried end, callback = Guard(function()
            if picked and not carried then picked.reset() end
        end) },
    }
    moveScene:RegisterCallback("StateChange", Guard(function(_, state)
        if state == SCENE_SHOWING then
            movables, picked, carried = HUD.Movables(), nil, nil
            HUD.SetFramesUnlocked(true)
            if not vertical then
                vertical = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
                horizontal = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL)
                wheel = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL, nil, function() return DIRECTIONAL_INPUT:GetY(ZO_DI_RIGHT_STICK) end)
            end
            KEYBIND_STRIP:AddKeybindButtonGroup(moveStrip)
            DIRECTIONAL_INPUT:Activate(mover, GuiRoot)
        elseif state == SCENE_SHOWN then
            PickNext(0, 0)
        elseif state == SCENE_HIDDEN then
            if carried then
                carried = nil
                picked.place()
            end
            KEYBIND_STRIP:RemoveKeybindButtonGroup(moveStrip)
            DIRECTIONAL_INPUT:Deactivate(mover)
            Outline(nil)
            HUD.SetFramesUnlocked(false)
        end
    end))
end

function HUD.PadMove()
    if SCENE_MANAGER:IsShowing(MOVE_SCENE) then return SCENE_MANAGER:Hide(MOVE_SCENE) end
    if not moveScene then CreateMove() end
    HideCurrent()
    SCENE_MANAGER:Show(MOVE_SCENE)
end

-- The guild trader's own gamepad screen ------------------------------------------------------------------------

-- The game starts a search with one button only and calls it "Submit", far from the list. So the list gets an
-- entry of ours that does the same, and the button gets a name that says what it does. An empty page says why.
local function TraderWanted() return HUD.sv.traderSearch ~= false end

local function KeyIcon(action)
    local ok, icon = pcall(function() return ZO_Keybindings_GetHighestPriorityBindingStringFromAction(action, KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP, true) end)
    return ok and icon and icon .. " " or ""
end

-- One table for each place in the list, because the list tells its entries apart by their table.
local function SearchEntry()
    return { isSelectableEntry = true, labelText = function() return KeyIcon("UI_SHORTCUT_SECONDARY") .. "|cE8C15AStart search|r" end,
        onSelectedCallback = function() TRADING_HOUSE_GAMEPAD:EnterBrowseResults() end,
        narrationText = function() return SCREEN_NARRATION_MANAGER:CreateNarratableObject("Start search") end }
end

-- What the search asked for, in the game's words, under the reason.
local function TraderSays(reason)
    local lines = { reason }
    local ok, asked = pcall(function() return TRADING_HOUSE_SEARCH:GenerateSearchTableDescription(TRADING_HOUSE_SEARCH:CreateSearchTable()) end)
    if ok and asked and asked ~= "" then
        lines[#lines + 1] = "\nYou searched for:\n" .. asked
        lines[#lines + 1] = "\n" .. KeyIcon("UI_SHORTCUT_RIGHT_STICK") .. GetString(SI_TRADING_HOUSE_RESET_SEARCH)
    end
    GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS:SetEmptyText(table.concat(lines, "\n"))
end

local traderDressed
local function TraderGuard(func) return function(...)
    local ok, err = pcall(func, ...)
    if not ok then HUD.sv.traderError = tostring(err):sub(1, 1000) end
end end

local function DressTrader()
    local browse, results = GAMEPAD_TRADING_HOUSE_BROWSE, GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS
    if traderDressed or not (browse and browse.features and results) then return end
    traderDressed = true
    for _, button in ipairs(browse.keybindStripDescriptor or {}) do
        if button.keybind == "UI_SHORTCUT_SECONDARY" then
            local old = button.name
            button.name = function()
                if TraderWanted() then return "Start search" end
                if type(old) == "function" then return old() end
                return old
            end
        end
    end
    local listed -- whether the list was last filled with our entries
    local function AddTo(feature)
        local entry = SearchEntry()
        SecurePostHook(feature, "AddEntries", TraderGuard(function(_, list)
            listed = TraderWanted()
            if listed then list:AddEntry("ZO_GamepadGuildStoreBrowseSelectableEntryTemplate", entry) end
        end))
    end
    AddTo(browse.features.nameSearchFeature) -- right under the name
    AddTo(browse.features.qualityFeature) -- and at the end of the list
    ZO_PreHook(browse, "OnShowing", function()
        if browse.isInitialized and listed ~= TraderWanted() then browse.isInitialized = false end -- the game then fills it again
    end)
    SecurePostHook(results, "OnSearchStateChanged", TraderGuard(function(_, state, outcome)
        if TraderWanted() and state == TRADING_HOUSE_SEARCH_STATE_COMPLETE and outcome ~= TRADING_HOUSE_SEARCH_OUTCOME_HAS_RESULTS
            and outcome ~= TRADING_HOUSE_SEARCH_OUTCOME_ALL_RESULTS_PURCHASED then
            TraderSays(GetString("SI_TRADINGHOUSESEARCHOUTCOME", outcome))
        end
    end))
    -- After a refusal or no answer at all the game goes on saying that it waits for results.
    SecurePostHook(results, "OnResponseReceived", TraderGuard(function(_, kind, result)
        if TraderWanted() and kind == TRADING_HOUSE_RESULT_SEARCH_PENDING and result ~= TRADING_HOUSE_RESULT_SUCCESS then
            TraderSays("The search was refused. " .. GetString("SI_TRADINGHOUSERESULT", result))
        end
    end))
    TRADING_HOUSE_SEARCH:RegisterCallback("OnResponseTimeout", TraderGuard(function()
        if TraderWanted() and HUD.IsPad() and TRADING_HOUSE_SEARCH:GetSearchState() == TRADING_HOUSE_SEARCH_STATE_WAITING then
            TraderSays("The trader did not answer. Start the search again.")
        end
    end))
end

local function InitTrader()
    if not (TRADING_HOUSE_GAMEPAD and TRADING_HOUSE_GAMEPAD.PerformDeferredInitialization and SecurePostHook) then return end
    -- The game makes these lists when a trader is first opened.
    SecurePostHook(TRADING_HOUSE_GAMEPAD, "PerformDeferredInitialization", TraderGuard(DressTrader))
    DressTrader()
end

-- A place in the game's own menu ------------------------------------------------------------------------------

function HUD.InitController()
    TraderGuard(InitTrader)()
    Guard(function()
        if ZO_MENU_ENTRIES and ZO_GamepadEntryData and FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then
            local entry = ZO_GamepadEntryData:New("Blackmoon Herald", "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds")
            entry:SetIconTintOnSelection(true)
            entry:SetIconDisabledTintOnSelection(true)
            entry.data = { name = "Blackmoon Herald", activatedCallback = function() Guard(HUD.OpenPadMenu)() end }
            entry.id = "BlackmoonHerald"
            table.insert(ZO_MENU_ENTRIES, entry)
        end
        -- What is open closes when the game changes between keyboard and gamepad.
        local was = HUD.IsPad()
        HUD.OnSwitch("controller", function(pad)
            if pad == was then return end
            was = pad
            if pad then HUD.HideOpenWindows() elseif current then HUD.HideWindow(current) end
        end)
    end)()
end
