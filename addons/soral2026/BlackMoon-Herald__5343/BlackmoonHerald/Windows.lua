-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Movable windows. A game window is several separate panels (background, title, tabs,
-- list), so the panels of the open screen are sorted into left, centre and right, and each
-- side moves as one. Only anchors change, by a grip of our own above the window, so
-- clicking and dragging items works as before. Positions are remembered per screen.
local HUD = BlackmoonHerald
local NAME = "BlackmoonHeraldWindows"
local SIDES = { "left", "center", "right" }
local WIDE = 0.5        -- a panel wider than this share of the screen is only a holder: use what is in it
local MAX_DEPTH = 3
local GRIP_HEIGHT = HUD.GRIP_HEIGHT
local KEEP_VISIBLE = 120

-- Screens left alone: the game world, the map (it can already be dragged by its title when
-- small), full-screen views, and the store screens that another part of the game draws.
local SKIP_SCENES = {
    hud = true, hudui = true, worldMap = true, championPerks = true, housingEditorHud = true, housingEditorHudUI = true,
    gammaAdjust = true, screenAdjust = true, crownCrateKeyboard = true, siegeBar = true, siegeBarUI = true,
}
local SKIP_CONTROLS = {
    ZO_PlayerProgress = true, ZO_TopBar = true, ZO_TopBarBackground = true, ZO_MainMenu = true,
    ZO_ChatWindow = true, ZO_PerformanceMeters = true, ZO_ActionBar1 = true, ZO_CompassFrame = true, ZO_Compass = true,
    ZO_CompanionProgress_Keyboard_TopLevel = true, HelpOverlayModal = true,
}
local SKIP_PREFIXES = { "^ZO_KeybindStrip", "^ZO_UICombatOverlay", "^ZO_Compass", "^LUIE", "^BlackmoonHerald" }
-- Parts of a window that the game does not list with it.
local EXTRA = { "ZO_MainMenuSceneGroupBar" }

local tracked = {} -- control -> { stock = anchors, set = anchors or nil }
local units = {}   -- control -> side, for the open screen
local sideOf = {}
local grips = {}
local drag
local frames = {}  -- control that holds a window's background -> our border around that window
local BORDER, HEAVY, CREST = 22, 1.25, 57 -- how far the frame reaches out, its size, and how far the wolf stands above it
local MARGIN = 36  -- windows stand this far off the screen's edge, so the border shows all round

local function Read(control)
    local list = {}
    for i = 0, 1 do
        local valid, point, target, relativePoint, x, y, constrains = control:GetAnchor(i)
        if valid then list[#list + 1] = { point, target, relativePoint, x, y, constrains } end
    end
    return list
end

local function Same(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do
        for j = 1, 3 do if a[i][j] ~= b[i][j] then return false end end
        if zo_abs(a[i][4] - b[i][4]) > 0.6 or zo_abs(a[i][5] - b[i][5]) > 0.6 then return false end
    end
    return true
end

local function Write(control, anchors)
    control:ClearAnchors()
    for _, a in ipairs(anchors) do control:SetAnchor(a[1], a[2], a[3], a[4], a[5], a[6]) end
end

local function OpenScene(forBorders)
    if IsInGamepadPreferredMode() or not (HUD.sv.windows or forBorders) then return end
    local scene = SCENE_MANAGER:GetCurrentScene()
    local name = scene and scene:GetName()
    if not name or SKIP_SCENES[name] or (scene.IsRemoteScene and scene:IsRemoteScene()) then return end
    if name:find("^gamepad") or name:find("^market") then return end
    return scene, name
end

local function Skipped(control)
    local name = control:GetName() or ""
    if SKIP_CONTROLS[name] then return true end
    for _, prefix in ipairs(SKIP_PREFIXES) do if name:find(prefix) then return true end end
    return false
end

local function Offset(name, side)
    local saved = HUD.sv.windowPositions
    local offset = (saved[name] and saved[name][side]) or saved.all[side]
    if offset then return offset[1], offset[2] end
    return 0, 0
end

local function Shift(name, side)
    local x, y = Offset(name, side)
    if HUD.sv.windowFrames then x = x + (side == "left" and MARGIN or side == "right" and -MARGIN or 0) end
    return x, y
end

-- How far a control has been moved by us right now, wherever that move came from.
local function MovedBy(target, name, depth)
    if not target or target == GuiRoot or depth > 12 then return 0, 0 end
    if units[target] then return Shift(name, units[target]) end
    local parent = target:GetParent()
    local valid, _, relative = target:GetAnchor(0)
    if valid and relative and relative ~= target then return MovedBy(relative, name, depth + 1) end
    return MovedBy(parent, name, depth + 1)
end

-- Parts of the windows on the right whose middle is near the middle of a small screen.
local RIGHT_PARTS = { ZO_SharedTitle = "right", ZO_SharedTreeUnderlay = "right" }

-- Sorts a panel by where the game itself put it, so a moved window keeps its side.
local function AddUnit(control, depth, found)
    if found[control] or Skipped(control) or control:IsControlHidden() then return end
    local screen = GuiRoot:GetWidth()
    if control:GetWidth() > screen * WIDE then
        if depth < MAX_DEPTH then
            for i = 1, control:GetNumChildren() do
                local child = control:GetChild(i)
                if child then AddUnit(child, depth + 1, found) end
            end
        end
        return
    end
    local side = sideOf[control] or RIGHT_PARTS[control:GetName() or ""]
    if not side then
        local left, right = control:GetLeft(), control:GetRight()
        if not left or not right then return end
        local middle = (left + right) / 2 / screen
        side = middle < 0.4 and "left" or middle > 0.6 and "right" or "center"
    end
    found[control] = side
end

local function Restore(control)
    local state = tracked[control]
    if state and state.set then
        if Same(Read(control), state.set) then Write(control, state.stock) end
        state.set = nil
    end
end

local function RestoreAll()
    for control in pairs(tracked) do Restore(control) end
    ZO_ClearTable(units)
    ZO_ClearTable(sideOf)
end

local function Place(name)
    for control in pairs(units) do
        local state = tracked[control]
        if not state then state = {} tracked[control] = state end
        local now = Read(control)
        -- Anything we did not write ourselves is the game's own position.
        if not state.set or not Same(now, state.set) then state.stock, state.set = now, nil end
        local x, y = Shift(name, units[control])
        local wanted, moved = {}, false
        for i, a in ipairs(state.stock) do
            local target = a[2] or control:GetParent()
            local tx, ty = MovedBy(target, name, 0)
            local dx, dy = x - tx, y - ty
            if dx ~= 0 or dy ~= 0 then moved = true end
            wanted[i] = { a[1], a[2], a[3], a[4] + dx, a[5] + dy, a[6] }
        end
        if #wanted > 0 and not Same(now, wanted) then Write(control, wanted) end
        state.set = moved and wanted or nil
    end
end

-- The shared background panels of the game.
local PANELS = {
    "ZO_SharedRightPanelBackground", "ZO_SharedLeftPanelBackground", "ZO_SharedStatsBackground", "ZO_SharedThinRightPanelBackground",
    "ZO_SharedThinLeftPanelBackground", "ZO_SharedThinTallRightPanelBackground", "ZO_SharedMediumRightPanelBackground",
    "ZO_SharedMediumLeftPanelBackground", "ZO_SharedMediumTallLeftPanelBackground", "ZO_SharedWideRightPanelBackground",
    "ZO_SharedWideLeftPanelBackground", "ZO_SharedWideTallLeftPanelBackground", "ZO_SharedRightBackground",
    "ZO_SharedThinRightBackground", "ZO_SharedWideRightBackground", "ZO_WorldMapInfoFootPrintBackground", "ZO_Keybindings",
}
local PANEL = {}
for _, name in ipairs(PANELS) do PANEL[name] = true end

-- Another addon can take over a screen: CraftStore hides what the game shows at the enchanting
-- table and the cooking fire and opens its own window, but the game's background panel stays.
-- Such a panel holds nothing that can be seen, and gets neither border nor grip.
local emptied, anyEmptied = {}, false
local LOOK_AROUND, MOST = 40, 4000
local looked

-- Is there anything drawn in this control, inside the rectangle if one is given?
-- Fading in and out changes the outermost control only, whose own alpha is not looked at.
local function Shows(control, left, top, right, bottom, inner)
    looked = looked + 1
    if looked > MOST then return true end
    if control:IsControlHidden() or inner and control:GetControlAlpha() < 0.02 then return false end
    local kind = control:GetType()
    local draws = inner and kind ~= CT_CONTROL and kind ~= CT_TOPLEVELCONTROL and kind ~= CT_SCROLL
    if draws and kind == CT_LABEL then draws = control:GetText() ~= "" end
    if draws and kind == CT_TEXTURE then draws = (control:GetTextureFileName() or "") ~= "" end
    if draws and control:GetWidth() > 2 and control:GetHeight() > 2 then
        if not left then return true end
        local x, y = control:GetCenter()
        if x and y and x > left and x < right and y > top and y < bottom then return true end
    end
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        if child and Shows(child, left, top, right, bottom, true) then return true end
    end
    return false
end

local function FindEmptied(scene)
    ZO_ClearTable(emptied)
    anyEmptied = false
    if not scene or scene:GetState() == SCENE_HIDING then return end
    local contents, panels = {}, {}
    for _, fragment in ipairs(scene:GetFragments()) do
        local control = (fragment.GetControl and fragment:GetControl()) or fragment.control
        if type(control) == "userdata" and fragment:IsShowing() then
            if PANEL[control:GetName() or ""] then panels[#panels + 1] = control
            elseif not Skipped(control) then contents[#contents + 1] = control end
        end
    end
    for _, panel in ipairs(panels) do
        local left, top, right, bottom = panel:GetLeft(), panel:GetTop(), panel:GetRight(), panel:GetBottom()
        local seen = #contents == 0 or not left
        looked = 0
        for _, control in ipairs(contents) do
            seen = seen or Shows(control, left - LOOK_AROUND, top - LOOK_AROUND, right + LOOK_AROUND, bottom + LOOK_AROUND)
        end
        if not seen then emptied[panel], anyEmptied = true, true end
    end
end

-- Only our own parts are hidden; what the game and the other addon show is left alone.
local function ShowBorders()
    for control, frame in pairs(frames) do
        if PANEL[control:GetName() or ""] and frame:IsControlHidden() ~= (emptied[control] or false) then
            frame:SetHidden(emptied[control] or false)
        end
    end
end

local function LookForEmptied()
    if not SCENE_MANAGER:IsInUIMode() then return end
    FindEmptied(OpenScene(true))
    ShowBorders()
end

local function Gone(control)
    if not anyEmptied then return false end
    looked = 0
    if emptied[control] then return true end
    if PANEL[control:GetName() or ""] then return false end
    return control:GetParent() ~= GuiRoot and control:GetControlAlpha() < 0.02 or not Shows(control)
end

local function Bounds(side)
    local screenWidth = GuiRoot:GetWidth()
    local left, top, right, bottom
    for control, unitSide in pairs(units) do
        local width, height = control:GetWidth(), control:GetHeight()
        if unitSide == side and width > 60 and height > 60 and width <= screenWidth * WIDE and not Gone(control) then
            local l, t, r, b = control:GetLeft(), control:GetTop(), control:GetRight(), control:GetBottom()
            if l and t and r and b then
                left, top = zo_min(left or l, l), zo_min(top or t, t)
                right, bottom = zo_max(right or r, r), zo_max(bottom or b, b)
                local frame = frames[control]
                if frame and not frame:IsHidden() then top = zo_min(top, frame:GetTop() - CREST) end -- the grip sits above the crest
            end
        end
    end
    return left, top, right, bottom
end

local function Refresh()
    local scene, name = OpenScene()
    if not scene then
        if next(units) then RestoreAll() end
        for _, grip in pairs(grips) do grip:SetHidden(true) end
        drag = nil
        return
    end
    if HUD.openWindow ~= name then
        RestoreAll() -- shared panels go home before the next screen is measured
        HUD.openWindow = name
        drag = nil
    end
    if scene:GetState() == SCENE_HIDING then return end

    local found = {}
    for _, fragment in ipairs(scene:GetFragments()) do
        local control = (fragment.GetControl and fragment:GetControl()) or fragment.control
        if type(control) == "userdata" and fragment:IsShowing() then AddUnit(control, 0, found) end
    end
    for _, extra in ipairs(EXTRA) do
        if _G[extra] then AddUnit(_G[extra], 0, found) end
    end
    for control in pairs(units) do
        if not found[control] then Restore(control) units[control] = nil end
    end
    for control, side in pairs(found) do units[control], sideOf[control] = side, side end
    Place(name)
    FindEmptied(scene)
    ShowBorders()

    for _, side in ipairs(SIDES) do
        local grip = grips[side]
        local left, top, right = Bounds(side)
        if left then
            grip:ClearAnchors()
            grip:SetAnchor(TOP, GuiRoot, TOPLEFT, (left + right) / 2, zo_max(top - GRIP_HEIGHT - 4, 0))
        end
        grip:SetHidden(not left)
    end
end

local function SafeRefresh()
    local ok, message = pcall(Refresh)
    if ok then return end
    -- A change in the game must never get in the way of using a window.
    HUD.sv.windowError = tostring(message)
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    pcall(RestoreAll)
    for _, grip in pairs(grips) do grip:SetHidden(true) end
end

local function Save(name, side, x, y)
    local saved = HUD.sv.windowPositions
    saved[name] = saved[name] or {}
    saved[name][side] = { x, y }
end

local function OnDrag()
    if not drag or HUD.openWindow ~= drag.name then return end
    local mouseX, mouseY = GetUIMousePosition()
    local dx, dy = mouseX - drag.mouseX, mouseY - drag.mouseY
    local width, height = GuiRoot:GetDimensions()
    -- The grip and a piece of the window always stay on the screen.
    dx = zo_clamp(dx, KEEP_VISIBLE - drag.right, width - KEEP_VISIBLE - drag.left)
    dy = zo_clamp(dy, zo_min(GRIP_HEIGHT + 4 - drag.top, 0), height - KEEP_VISIBLE - drag.top)
    Save(drag.name, drag.side, zo_round(drag.x + dx), zo_round(drag.y + dy))
    SafeRefresh()
end

local function MakeGrip(side)
    local grip = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. side)
    grip:SetDrawTier(DT_HIGH)
    grip:SetMouseEnabled(true)
    grip:SetHidden(true)
    HUD.DressGrip(grip, NAME .. side, function()
        if HUD.openWindow then Save(HUD.openWindow, side, 0, 0) end
        SafeRefresh()
    end)
    grip:SetHandler("OnMouseDown", function(_, button)
        local left, top, right = Bounds(side)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or not left or not HUD.openWindow then return end
        local mouseX, mouseY = GetUIMousePosition()
        local x, y = Offset(HUD.openWindow, side)
        drag = { name = HUD.openWindow, side = side, x = x, y = y, mouseX = mouseX, mouseY = mouseY, left = left, top = top, right = right }
    end)
    grip:SetHandler("OnUpdate", OnDrag)
    grip:SetHandler("OnMouseUp", function(_, button, _, _, _, shift)
        local saved, name = HUD.sv.windowPositions, HUD.openWindow
        if button == MOUSE_BUTTON_INDEX_LEFT and drag then
            drag = nil
            if IsShiftKeyDown() and saved[name] and saved[name][side] then
                -- Shift: every window on this side goes to the same place.
                local offset = saved[name][side]
                for key, sides in pairs(saved) do if key ~= "all" then sides[side] = nil end end
                saved.all[side] = offset
            end
        elseif button == MOUSE_BUTTON_INDEX_RIGHT and name then
            Save(name, side, 0, 0)
        end
        SafeRefresh()
    end)
    return grip
end

function HUD.OnWindowsCommand(value)
    if value == "reset" then
        HUD.sv.windowPositions = { all = {} }
        SafeRefresh()
        BlackmoonHerald.Print("Blackmoon Herald: all windows are back at the game's own positions.")
    else
        HUD.sv.windows = not HUD.sv.windows
        BlackmoonHerald.Reload()
    end
end

function HUD.InitWindows()
    HUD.sv.windowError = nil
    HUD.sv.windowPositions = HUD.sv.windowPositions or { all = {} }
    if not HUD.sv.windows then return end
    for _, side in ipairs(SIDES) do grips[side] = MakeGrip(side) end
    EVENT_MANAGER:RegisterForUpdate(NAME, 50, SafeRefresh)
end

-- Our border on the game's windows ----------------------------------------------------------
-- Most screens share a few background panels made from one picture that is larger than the panel
-- and fades out. That picture is made invisible (it still catches the mouse), and the border with
-- a dark ground of its own is drawn at the panel instead, as its child: it moves, fades and hides
-- with the window. Boxes with a drawn edge (dialogs, other addons) get the border around them.
local FRAMES = NAME .. "Frames"
local PICTURE = "centerscreen_left"
-- Not windows, or windows with painted art of their own.
local NO_BORDER = { "[Tt]ooltip", "Menu", "[Dd]ropdown", "ComboBox", "^ZO_Chat", "^BlackmoonHerald", "^LUIE", "Subtitle", "Announce", "Tracker",
    "^ZO_KeybindStrip", "^ZO_UnitFrame", "Reticle", "^ZO_HUD", "HUDEditor", "^ZO_LoreReader", "^ZO_DeathRecap", "^ZO_WorldMap$", "TamrielTomes",
    "LootHistory", "^ZO_Ram", "Champion", "IMECandidates" }
local tries = {}
local made = 0
local talk

local function Near(control)
    return { layer = control:GetDrawLayer(), level = control:GetDrawLevel() }
end

local function NewBorder(parent, at)
    made = made + 1
    local name = FRAMES .. made .. "_"
    local frame = HUD.Look.Border(name, parent, at, HEAVY)
    if not frame then return HUD.DressBorder(name, parent, at) end
    frame:SetExcludeFromResizeToFitExtents(true)
    frame.at = at
    return frame
end

local function AddGround(frame, at)
    local ground = WINDOW_MANAGER:CreateControl(frame:GetName() .. "Ground", frame, CT_TEXTURE)
    ground:SetTexture("BlackmoonHerald/media/st_ground.dds")
    local b = 12 -- a little under the border, so that no gap can open between them
    ground:SetAnchor(TOPLEFT, frame, TOPLEFT, b, b)
    ground:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -b, -b)
    ground:SetMouseEnabled(false)
    ground:SetDrawLayer(at.layer)
    ground:SetDrawLevel(zo_max(at.level - 1, 0))
    HUD.Tone(ground, "st_ground", HUD.Look.BLACK)
    local function Extra(name, file, level, colour)
        local t = WINDOW_MANAGER:CreateControl(frame:GetName() .. name, frame, CT_TEXTURE)
        t:SetTexture("BlackmoonHerald/media/" .. file .. ".dds")
        t:SetMouseEnabled(false)
        if at.tier then t:SetDrawTier(at.tier) end
        t:SetDrawLayer(at.layer)
        t:SetDrawLevel(at.level + level)
        HUD.Tone(t, file, colour)
        return t
    end
    local emblem = Extra("Emblem", "st_emblem", 1, { 0.62, 0.62, 0.6, 0.24 })
    emblem:SetDimensions(368, 377)
    emblem:SetAnchor(CENTER, frame, CENTER, 0, 24)
    frame.emblem = emblem
    return ground
end

local function FitCrest(frame) -- too wide for a narrow window
    if frame.pad then return end
    local narrow = frame:GetWidth() < 440
    frame.crest:SetHidden(narrow)
    if frame.foot then frame.foot:SetHidden(narrow) end
    if frame.emblem then frame.emblem:SetHidden(frame:GetWidth() < 410 or frame:GetHeight() < 430) end
end

-- "picture" is the panel's large background picture. Where it can be seen: from 30 to 1018 of its
-- 1024 units across; down, half of each fading edge is kept. Sides past the panel are cut there.
local function DressPicture(panel, picture)
    if frames[panel] then return end
    local b = BORDER
    local _, _, _, foot = picture:GetTextureCoords()
    local width, height = picture:GetWidth(), picture:GetHeight()
    local left, top = picture:GetLeft() - panel:GetLeft(), picture:GetTop() - panel:GetTop()
    local right = zo_min(left + width * 1018 / 1024, panel:GetWidth() + 8)
    top, height = top + height * 42 / 1024 / (foot or 1), height * 800 / 1024 / (foot or 1)
    left = zo_max(left + width * 30 / 1024, -8)
    if panel:GetName() == "ZO_WorldMapInfoFootPrintBackground" then right = panel:GetWidth() - 19 end -- fixed at the screen's edge
    if right - left < 100 or height < 100 then return end
    local at = Near(picture)
    local frame = NewBorder(panel, at)
    frame:SetAnchor(TOPLEFT, panel, TOPLEFT, left - b, top - b)
    frame:SetAnchor(BOTTOMRIGHT, panel, TOPLEFT, right + b, top + height + b)
    AddGround(frame, at)
    picture:SetAlpha(0)
    frame.page, frame.fresh, frame.leave = true, true, (panel:GetName() or ""):find("^ZO_") ~= nil
    frames[panel] = frame
end

local function DressBox(box)
    if frames[box] then return end
    local b = BORDER - 3
    local frame = NewBorder(box, Near(box))
    frame:SetAnchor(TOPLEFT, box, TOPLEFT, -b, -b)
    frame:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, b, b)
    box:SetEdgeColor(0, 0, 0, 0)
    box:SetInsets(0, 0, 0, 0) -- its dark middle ended where the game's own, wider edge began
    frames[box] = frame
    local window = box:GetParent()
    frames[window] = frames[window] or frame
end

-- The conversation: two pictures from its left edge to the screen's edge, as tall as the text.
local function DressTalk()
    local window = ZO_InteractWindow
    local head, foot = window and window:GetNamedChild("TopBG"), window and window:GetNamedChild("BottomBG")
    local line, middle = window and window:GetNamedChild("VerticalSeparator"), window and window:GetNamedChild("Divider")
    if not (head and foot and line and middle) then return end
    local corner = WINDOW_MANAGER:CreateControl(FRAMES .. "TalkCorner", window, CT_CONTROL)
    corner:SetHeight(1)
    corner:SetAnchor(BOTTOMLEFT, foot, BOTTOMLEFT, 0, -70)
    local at = Near(head)
    local frame = NewBorder(window, at)
    frame:SetAnchor(TOPLEFT, head, TOPLEFT, -BORDER - 14, 70 - BORDER)
    frame:SetAnchor(BOTTOMRIGHT, corner, BOTTOMRIGHT, BORDER, BORDER)
    AddGround(frame, at)
    for _, picture in ipairs({ head, foot, line }) do picture:SetAlpha(0) end
    frames[head] = frame
    frame.leave = true
    talk = { corner = corner, middle = middle }
end

local function DressLoot()
    local holder = ZO_LootAlphaContainer
    local picture = ZO_LootAlphaContainerBG
    if not holder or not picture then return end
    local at = Near(picture)
    local frame = NewBorder(holder, at)
    frame:SetAnchor(TOPLEFT, picture, TOPLEFT, 7 - BORDER, 34 - BORDER)
    frame:SetAnchor(BOTTOMRIGHT, picture, TOPLEFT, 467 + BORDER, 408 + BORDER)
    AddGround(frame, at)
    picture:SetAlpha(0)
    frames[ZO_Loot] = frame
    frame.leave = true
end

-- The panel of the furniture list: two pictures of another kind, upper and lower half.
local function DressShort(panel)
    local upper, lower = panel and panel:GetNamedChild("Top"), panel and panel:GetNamedChild("Bottom")
    if not (upper and lower) then return end
    local at = Near(upper)
    local frame = NewBorder(panel, at)
    frame:SetAnchor(TOPLEFT, panel, TOPLEFT, -8 - BORDER, 22 - BORDER)
    frame:SetAnchor(BOTTOMRIGHT, panel, TOPLEFT, 374 + BORDER, 548 + BORDER)
    AddGround(frame, at)
    upper:SetAlpha(0)
    lower:SetAlpha(0)
    frames[panel] = frame
    frame.leave = true
end

local function Covers(child, control)
    local width, height = child:GetWidth(), child:GetHeight()
    return width >= 260 and height >= 90 and width >= control:GetWidth() * 0.9 and height >= control:GetHeight() * 0.9
end

-- Looks for a background in a window that is not in the lists above. True once there is one.
local function DressUnknown(control, depth)
    local screen = GuiRoot:GetWidth()
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        local kind = child and not child:IsHidden() and child:GetType()
        if kind == CT_TEXTURE then
            local file = child:GetTextureFileName()
            if file and file:lower():find(PICTURE, 1, true) then
                DressPicture(control, child)
                return frames[control] ~= nil
            end
        elseif kind == CT_BACKDROP then
            if child:GetWidth() < screen * 0.9 and Covers(child, control) then
                DressBox(child)
                return true
            end
        elseif kind == CT_CONTROL and depth < 2 and DressUnknown(child, depth + 1) then
            return true
        end
    end
    return false
end

local function Wanted(control, least)
    if control:IsHidden() or not control.GetNumChildren or control:GetType() == CT_TOOLTIP or control:GetWidth() < (least or 200) then return false end
    local name = control:GetName() or ""
    for _, pattern in ipairs(NO_BORDER) do if name:find(pattern) then return false end end
    return true
end

local function LookForWindows()
    if not SCENE_MANAGER:IsInUIMode() then return end -- no window is open while the mouse steers the camera
    if talk and not ZO_InteractWindow:IsHidden() then talk.corner:SetWidth(talk.middle:GetWidth() + 30) end
    for _, frame in pairs(frames) do if not frame:IsHidden() then FitCrest(frame) end end
    for i = 1, GuiRoot:GetNumChildren() do
        local control = GuiRoot:GetChild(i)
        if control and (tries[control] or 0) < 8 and Wanted(control) then
            -- A window can be filled a moment after it opens, so it gets a few looks.
            tries[control] = DressUnknown(control, 1) and 99 or (tries[control] or 0) + 1
        end
    end
end

-- Only the game's own windows; what is in the windows of other addons stays as their authors made it.
local function Ours(name) return name:find("^ZO_") and not name:find("^ZO_Champion") end

-- The windows of the game that stand on one of our borders now, for the look of what is in them.
local function OpenWindows()
    local list = {}
    if not SCENE_MANAGER:IsInUIMode() then return list end
    for i = 1, GuiRoot:GetNumChildren() do
        local control = GuiRoot:GetChild(i)
        local name = control and control:GetName() or ""
        local row = name:find("^ZO_%w+Menu") and not control:IsHidden() -- a row of signs over a window: only kept above our stone
        if control and (row or Wanted(control, 150) and Ours(name)) then
            local left, top, right, bottom = control:GetLeft(), control:GetTop(), control:GetRight(), control:GetBottom()
            for _, frame in pairs(frames) do
                if not frame.pad and not frame:IsHidden() and left < frame:GetRight() and right > frame:GetLeft() and top < frame:GetBottom() and bottom > frame:GetTop() then
                    list[#list + 1] = { control, frame, row }
                    break
                end
            end
        end
    end
    return list
end

-- The same for a controller: the screens over our panels. Tooltips, the keys, the chat and what belongs to the HUD stay.
local NOT_PAD = { "Tooltip", "Keybind", "Quadrant", "Chat", "Champion", "^ZO_WorldMap$", "^ZO_HUD", "UnitFrame", "Compass", "Reticle", "Alert", "Tracker", "Subtitle", "Footer",
    "HousingEditor", "CrownCrate", "Market", "TamrielTomes", "LoreReader", "DeathRecap", "Tribute", "ActionBar", "LootHistory", "CenterScreen", "BackgroundFade" }
local function OpenPads()
    local list, open = {}, {}
    for _, frame in pairs(frames) do if frame.pad and not frame:IsHidden() then open[#open + 1] = frame end end
    if #open == 0 then return list end
    for i = 1, GuiRoot:GetNumChildren() do
        local control = GuiRoot:GetChild(i)
        local name = control and control:GetName() or ""
        if control and name:find("^ZO_") and not control:IsHidden() and control:GetType() ~= CT_TOOLTIP then
            local skip = false
            for _, pattern in ipairs(NOT_PAD) do skip = skip or name:find(pattern) ~= nil end
            if not skip then
                local left, top, right, bottom = control:GetLeft(), control:GetTop(), control:GetRight(), control:GetBottom()
                for _, frame in ipairs(open) do
                    if left < frame:GetRight() and right > frame:GetLeft() and top < frame:GetBottom() and bottom > frame:GetTop() then
                        list[#list + 1] = { control, frame }
                        break
                    end
                end
            end
        end
    end
    return list
end

local function DressInside()
    if HUD.IsPad() then HUD.Look.Pads(OpenPads, frames) else HUD.Look.Inside(OpenWindows, frames) end
end
local insideRuns
local function StartInside()
    if insideRuns or not HUD.sv.windowInside then return end
    insideRuns = true
    EVENT_MANAGER:RegisterForUpdate(FRAMES .. "Inside", 60, HUD.Guarded("windowInsideError", FRAMES .. "Inside", DressInside))
end

function HUD.OnWindowFramesCommand()
    HUD.sv.windowFrames = not HUD.sv.windowFrames
    BlackmoonHerald.Reload()
end

function HUD.OnWindowInsideCommand()
    HUD.sv.windowInside = not HUD.sv.windowInside
    BlackmoonHerald.Reload()
end

-- Gamepad mode: every screen stands on panels as tall as the screen, made from one template. Their
-- texts begin 40 units from the sides and 54 from the top, so the border fits inside. The keys below
-- the panels have a ground of their own, 125 units high. The panel's thin lines give way to our rails;
-- the arrow that points from one panel to the next stays.
local padMade = 0
local function DressPad(panel, picture)
    if frames[panel] then return end
    padMade = padMade + 1
    local at = { tier = picture:GetDrawTier(), layer = picture:GetDrawLayer(), level = picture:GetDrawLevel() + 1, plain = true }
    local name = FRAMES .. "Pad" .. padMade .. "_"
    local frame = HUD.Look.Border(name, panel, at, 1.1) or HUD.DressBorder(name, panel, at)
    frame:SetExcludeFromResizeToFitExtents(true)
    frame.pad, frame.at = true, at
    frame.crest:SetHidden(true) -- it would be cut off by the edge of the screen
    frame:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 4)
    frame:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, 0, -125)
    local ground = AddGround(frame, at)
    ground:SetDrawTier(at.tier)
    local own = picture:GetDrawLevel()
    if own >= 2 then
        picture:SetDrawLevel(own - 2)
        ground:SetDrawLevel(own - 1)
        if frame.emblem then frame.emblem:SetDrawLevel(own) end
    end
    HUD.Tone(ground, "st_ground", HUD.Look.BLACK)
    for _, side in ipairs({ "LeftDivider", "RightDivider" }) do
        local line = panel:GetNamedChild(side)
        if line and line:GetType() == CT_TEXTURE then line:SetColor(0, 0, 0, 0) end
        for _, part in ipairs({ "Top", "Bottom" }) do
            local piece = line and line:GetNamedChild(part)
            if piece then piece:SetColor(0, 0, 0, 0) end
        end
    end
    frames[panel] = frame
end

local function FindPads(control, depth)
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        local kind = child and child:GetType()
        if kind == CT_TEXTURE then
            local file = child:GetTextureFileName()
            if file and file:lower():find("gamepad/panelbg_", 1, true) then DressPad(control, child) return end
        elseif kind == CT_CONTROL and depth < 4 then
            FindPads(child, depth + 1)
        end
    end
end

local PAD_WINDOWS = { "Gamepad", "^ZO_HelpTutorials" }
local padDressed
local function DressPads()
    if padDressed then return end
    padDressed = true
    for i = 1, GuiRoot:GetNumChildren() do
        local control = GuiRoot:GetChild(i)
        local name = control and control:GetName() or ""
        for _, pattern in ipairs(PAD_WINDOWS) do
            if name:find(pattern) and not name:find("Champion") then FindPads(control, 1) break end
        end
    end
    StartInside()
end

local function DressAll()
    if made > 0 then return end
    for _, name in ipairs(PANELS) do
        local panel = _G[name]
        for i = 1, panel and panel:GetNumChildren() or 0 do
            local picture = panel:GetChild(i)
            local file = picture:GetType() == CT_TEXTURE and picture:GetTextureFileName()
            if file and file:lower():find(PICTURE, 1, true) then DressPicture(panel, picture) break end
        end
    end
    DressShort(ZO_SharedMediumShortRightPanelBackground)
    DressShort(ZO_SharedMediumShortLeftPanelBackground)
    DressTalk()
    DressLoot()
    if not HUD.sv.windows then EVENT_MANAGER:RegisterForUpdate(FRAMES .. "Empty", 50, HUD.Guarded("windowFrameError", FRAMES .. "Empty", LookForEmptied)) end
    EVENT_MANAGER:RegisterForUpdate(FRAMES, 200, HUD.Guarded("windowFrameError", FRAMES, LookForWindows))
    StartInside()
end

function HUD.InitWindowFrames()
    HUD.sv.windowFrameError, HUD.sv.windowInsideError = nil, nil
    if not HUD.sv.windowFrames then return end
    -- Each mode's windows are dressed the first time that mode is on.
    local function Dress() HUD.Guarded("windowFrameError", nil, HUD.IsPad() and DressPads or DressAll)() end
    HUD.OnSwitch("windowFrames", Dress)
    -- Once everything is laid out: the panels are measured.
    EVENT_MANAGER:RegisterForEvent(FRAMES, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(FRAMES, EVENT_PLAYER_ACTIVATED)
        zo_callLater(Dress, 500)
    end)
end

-- A way out with one click ------------------------------------------------------------------------------
-- With the mouse: a glowing X in the title bar of the game's windows, where the right rune is. It does what the key for "Exit" does there, so the
-- game itself asks before it loses something, and ends a talk or a trade. With two windows side by side only the
-- right one has it. With a controller the game has such a button already, but does not say so: a line below the
-- keys does.
local WAY = NAME .. "Way"
local cross, says
local crosses = {}

local function Leave()
    if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return end
    if KEYBIND_STRIP and KEYBIND_STRIP:TryHandlingKeybindDown("UI_SHORTCUT_EXIT") then return end
    SCENE_MANAGER:RequestShowLeaderBaseScene()
end

local function MakeCross()
    local holder = WINDOW_MANAGER:CreateTopLevelWindow(WAY .. "Cross")
    holder:SetDimensions(44, 44)
    holder:SetDrawTier(DT_MEDIUM) -- above the windows, below a question of the game
    holder:SetMouseEnabled(false)
    holder:SetHidden(true)
    holder.sign = HUD.Look.Cross(WAY .. "CrossSign", holder, holder, function() HUD.Guarded("windowCloseError", nil, Leave)() end)
    if not holder.sign then return nil end
    holder:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0) -- the X itself hangs on the window it closes
    return holder
end

local function ShowCross()
    local best
    if not HUD.IsPad() and SCENE_MANAGER:IsInUIMode() and not (ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog()) then
        local scene = SCENE_MANAGER:GetCurrentScene()
        if scene and scene:GetState() ~= SCENE_HIDING then
            for _, frame in pairs(frames) do
                if frame.leave and not frame:IsHidden() and (not best or frame:GetRight() > best:GetRight() + 1 or zo_abs(frame:GetRight() - best:GetRight()) <= 1 and frame:GetTop() < best:GetTop()) then best = frame end
            end
        end
    end
    if best then
        cross = cross or MakeCross()
        if cross then HUD.Look.PlaceCross(cross.sign, best) end
    end
    if cross then cross:SetHidden(best == nil) end
end

-- The X of one of our own windows.
function HUD.AddCross(window, run)
    local sign = HUD.Look.Cross(window:GetName() .. "Cross", window, window, run)
    if not sign then return end
    window.cross = sign
    crosses[#crosses + 1] = sign
    sign:SetHidden(HUD.IsPad() or not HUD.sv.windowClose)
end

local function KeyOut()
    local strip = KEYBIND_STRIP
    if not strip or not strip.GetButtonOrEtherealDescriptorForKeybind or ZO_KeybindStripControl:IsHidden() then return nil end
    if not strip:GetButtonOrEtherealDescriptorForKeybind("UI_SHORTCUT_EXIT") then return nil end
    return ZO_Keybindings_GetHighestPriorityBindingStringFromAction("UI_SHORTCUT_EXIT", KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP, true)
end

local function ShowHint()
    local key
    if HUD.sv.padClose and HUD.IsPad() and SCENE_MANAGER:IsInUIMode() and not (ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog()) then key = KeyOut() end
    if key and key ~= "" then
        if not says then
            says = WINDOW_MANAGER:CreateTopLevelWindow(WAY .. "Hint")
            says:SetDimensions(520, 32)
            says:SetAnchor(BOTTOMLEFT, GuiRoot, BOTTOMLEFT, 96, -14) -- the keys of the game end 53 above the edge
            says:SetDrawTier(DT_HIGH)
            says:SetMouseEnabled(false)
            says.text = WINDOW_MANAGER:CreateControl(WAY .. "HintText", says, CT_LABEL)
            says.text:SetAnchor(LEFT, says, LEFT, 0, 0)
            says.text:SetFont("$(GAMEPAD_MEDIUM_FONT)|25|soft-shadow-thick")
            says.text:SetColor(0.85, 0.72, 0.5, 1)
        end
        if says.key ~= key then
            says.key = key
            says.text:SetText(key .. " closes everything at once")
        end
    end
    if says then says:SetHidden(not key or key == "") end
end

local function LookForWays()
    if HUD.sv.windowClose then ShowCross() elseif cross then cross:SetHidden(true) end
    ShowHint()
    for _, sign in ipairs(crosses) do
        local hidden = HUD.IsPad() or not HUD.sv.windowClose
        sign:SetHidden(hidden)
    end
end

function HUD.InitWays()
    HUD.sv.windowCloseError = nil
    EVENT_MANAGER:RegisterForUpdate(WAY, 100, HUD.Guarded("windowCloseError", WAY, LookForWays))
end
