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
local MARGIN = 28  -- windows stand this far off the screen's edge, so the border shows all round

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
    local side = sideOf[control]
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
        if unitSide == side and width > 60 and height > 60 and width < screenWidth * WIDE and not Gone(control) then
            local l, t, r, b = control:GetLeft(), control:GetTop(), control:GetRight(), control:GetBottom()
            if l and t and r and b then
                left, top = zo_min(left or l, l), zo_min(top or t, t)
                right, bottom = zo_max(right or r, r), zo_max(bottom or b, b)
                local frame = frames[control]
                if frame and not frame:IsHidden() then top = zo_min(top, frame:GetTop() - 20) end -- the grip sits above the crest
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
    local frame = HUD.DressBorder(FRAMES .. made .. "_", parent, at)
    frame:SetExcludeFromResizeToFitExtents(true)
    return frame
end

local function AddGround(frame, at)
    local ground = WINDOW_MANAGER:CreateControl(frame:GetName() .. "Ground", frame, CT_TEXTURE)
    ground:SetTexture("BlackmoonHerald/media/fr_flat.dds")
    local b = HUD.BORDER - 1 -- a little under the border, so that no gap can open between them
    ground:SetAnchor(TOPLEFT, frame, TOPLEFT, b, b)
    ground:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -b, -b)
    ground:SetMouseEnabled(false)
    ground:SetDrawLayer(at.layer)
    ground:SetDrawLevel(zo_max(at.level - 1, 0))
    HUD.Tone(ground, "map_line", { 0.03, 0.026, 0.022, 0.9 })
end

local function FitCrest(frame) -- too wide for a narrow window
    local narrow = frame:GetWidth() < 374
    frame.crest:SetHidden(narrow)
    frame.foot:SetHidden(narrow)
end

-- "picture" is the panel's large background picture. Where it can be seen: from 30 to 1018 of its
-- 1024 units across; down, half of each fading edge is kept. Sides past the panel are cut there.
local function DressPicture(panel, picture)
    if frames[panel] then return end
    local b = HUD.BORDER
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
    frames[panel] = frame
end

local function DressBox(box)
    if frames[box] then return end
    local b = HUD.BORDER - 1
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
    frame:SetAnchor(TOPLEFT, head, TOPLEFT, -HUD.BORDER - 14, 70 - HUD.BORDER)
    frame:SetAnchor(BOTTOMRIGHT, corner, BOTTOMRIGHT, HUD.BORDER, HUD.BORDER)
    AddGround(frame, at)
    for _, picture in ipairs({ head, foot, line }) do picture:SetAlpha(0) end
    frames[head] = frame
    talk = { corner = corner, middle = middle }
end

local function DressLoot()
    local holder = ZO_LootAlphaContainer
    local picture = ZO_LootAlphaContainerBG
    if not holder or not picture then return end
    local at = Near(picture)
    local frame = NewBorder(holder, at)
    frame:SetAnchor(TOPLEFT, picture, TOPLEFT, 7 - HUD.BORDER, 34 - HUD.BORDER)
    frame:SetAnchor(BOTTOMRIGHT, picture, TOPLEFT, 467 + HUD.BORDER, 408 + HUD.BORDER)
    AddGround(frame, at)
    picture:SetAlpha(0)
    frames[ZO_Loot] = frame
end

-- The panel of the furniture list: two pictures of another kind, upper and lower half.
local function DressShort(panel)
    local upper, lower = panel and panel:GetNamedChild("Top"), panel and panel:GetNamedChild("Bottom")
    if not (upper and lower) then return end
    local at = Near(upper)
    local frame = NewBorder(panel, at)
    frame:SetAnchor(TOPLEFT, panel, TOPLEFT, -8 - HUD.BORDER, 22 - HUD.BORDER)
    frame:SetAnchor(BOTTOMRIGHT, panel, TOPLEFT, 374 + HUD.BORDER, 548 + HUD.BORDER)
    AddGround(frame, at)
    upper:SetAlpha(0)
    lower:SetAlpha(0)
    frames[panel] = frame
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

local function Wanted(control)
    if control:IsHidden() or not control.GetNumChildren or control:GetType() == CT_TOOLTIP or control:GetWidth() < 200 then return false end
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

function HUD.OnWindowFramesCommand()
    HUD.sv.windowFrames = not HUD.sv.windowFrames
    BlackmoonHerald.Reload()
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
end

function HUD.InitWindowFrames()
    HUD.sv.windowFrameError = nil
    if not HUD.sv.windowFrames then return end
    -- The windows of gamepad mode fill the screen in the game's own way and stay as they are.
    if HUD.IsPad() then
        HUD.OnSwitch("windowFrames", function(pad) if not pad then HUD.Guarded("windowFrameError", nil, DressAll)() end end)
        return
    end
    -- Once everything is laid out: the panels are measured.
    EVENT_MANAGER:RegisterForEvent(FRAMES, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(FRAMES, EVENT_PLAYER_ACTIVATED)
        zo_callLater(function() HUD.Guarded("windowFrameError", nil, DressAll)() end, 500)
    end)
end
