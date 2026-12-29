-- Move my windows
-- One screen to place every Fury window on the game screen against each other, whichever addon
-- it belongs to. Each addon hands over its windows once while it loads (T.AddMover).

local L = LibFury

L.movers = {}     -- { id, set } per addon, in load order
L.moveButtons = {} -- { id, text, onClick, tip, width } per added banner button, in load order

local MOVE = "LibFuryMoveMode"
local moving = false
local moveBack            -- what runs after Done or Esc (reopens the settings you came from)
local moveBackNow = false -- true when the screen closed by Done, Esc or the cursor key
local moveBanner, moveFragment
-- The three key hooks and the scene callback are only in place while the move screen is up (they
-- stayed for the rest of the session, so every later Esc ran through a function made by addon code).
local MOVE_KEYS = { "OnToggleGameMenuBinding", "OnToggleHUDUIBinding", "OnToggleUIModeBinding" }  -- Esc, ".", the other cursor key
local moveHooks = {}      -- [name] = { before = what the scene manager held (nil = its class method), mine = our hook }
local UnwatchMoving

function L:AddMover(id, set)
    for i = 1, #L.movers do
        if L.movers[i].id == id then
            L.movers[i].set = set
            return
        end
    end
    L.movers[#L.movers + 1] = { id = id, set = set }
end

-- onClick(button) runs on a click; it may change the button's text with button:SetText(...).
-- Add buttons while the addon loads: the banner is built the first time the screen opens.
function L:AddMoveButton(id, text, onClick, tip, width)
    for i = 1, #L.moveButtons do
        if L.moveButtons[i].id == id then return end
    end
    L.moveButtons[#L.moveButtons + 1] = { id = id, text = text, onClick = onClick, tip = tip, width = width or 160 }
end

local function SetMovers(on)
    for i = 1, #L.movers do L.movers[i].set(on) end
end

local function MakeMoveBanner(T)
    if moveBanner then return end
    moveBanner = WINDOW_MANAGER:CreateTopLevelWindow(MOVE)
    moveBanner:SetDimensions(560, 44)
    moveBanner:SetAnchor(TOP, GuiRoot, TOP, 0, 60)
    moveBanner:SetMouseEnabled(true)
    moveBanner:SetHidden(true)
    -- Above every box on the screen (the game windows' boxes covered Done)
    moveBanner:SetDrawTier(DT_HIGH)
    moveBanner:SetDrawLevel(100)
    local hud = T.Hud(MOVE, moveBanner)
    hud.Set(true, false)
    local label = WINDOW_MANAGER:CreateControl(MOVE .. "Text", moveBanner, CT_LABEL)
    label:SetFont(T.Font(L.FONT_18))
    T.Paint(label, T.TEXT)
    label:SetAnchor(LEFT, moveBanner, LEFT, 14, 0)
    label:SetText(GetString(SI_LIBFURY_MOVING_WINDOWS_DRAG_ANY_OF_THEM))
    local done = T.Button(MOVE .. "Done", moveBanner, GetString(SI_LIBFURY_DONE),
        -- leaving cursor mode is what Esc does too; on the game screen with the cursor, "hudui"
        -- is the base scene, so ShowBaseScene would do nothing
        function() L:StopMoving() end,
        GetString(SI_LIBFURY_LOCKS_EVERY_WINDOW_WHERE_IT_IS), "main")
    done:SetDimensions(90, 28)
    done:SetAnchor(RIGHT, moveBanner, RIGHT, -10, 0)
    -- The buttons addons added (LibFury:AddMoveButton), right to left before Done
    local width = zo_ceil(label:GetTextWidth()) + 14 + 24 + 90 + 10
    local last = done
    for i = #L.moveButtons, 1, -1 do
        local def = L.moveButtons[i]
        local button
        button = T.Button(MOVE .. "Extra" .. i, moveBanner, def.text, function() def.onClick(button) end, def.tip)
        button:SetDimensions(def.width, 28)
        button:SetAnchor(RIGHT, last, LEFT, -8, 0)
        last = button
        width = width + def.width + 8
    end
    moveBanner:SetWidth(width)
    moveFragment = ZO_SimpleSceneFragment:New(moveBanner)
end

-- Cause, in the game's own scene manager (ingamescenemanager.lua): leaving a menu for the cursor
-- screen ("hudui", the base scene while the cursor is on) counts as going back to the game, so
-- ConsiderExitingUIMode turns the cursor off and shows "hud".
local savedHidesAutomatically

local function KeepCursor(on)
    if on then
        if savedHidesAutomatically == nil then
            savedHidesAutomatically = SCENE_MANAGER.hudUISceneHidesAutomatically
        end
        SCENE_MANAGER.hudUISceneHidesAutomatically = false
    elseif savedHidesAutomatically ~= nil then
        SCENE_MANAGER.hudUISceneHidesAutomatically = savedHidesAutomatically
        savedHidesAutomatically = nil
    end
end

local function StopMoving()
    if not moving then return end
    moving = false
    UnwatchMoving()
    KeepCursor(false)
    HUD_UI_SCENE:RemoveFragment(moveFragment)
    moveBanner:SetHidden(true)
    SetMovers(false)
    local back = moveBackNow and moveBack
    moveBack, moveBackNow = nil, false
    if back then zo_callLater(function() back() end, 100) end
end

-- The game handles Esc and the cursor key on the game screen in more than one way, and some of them
-- never close "hudui" the normal way, so the screen could end half way.
local function TakeKey()
    if not moving then return false end
    if ZO_Dialogs_IsShowingDialog() then return false end
    L:StopMoving()
    return true
end

local function OnMoveScene(_, newState)
    if not moving then return end
    if newState == SCENE_HIDING then
        -- Done, Esc and the cursor key all go back to the plain game screen ("hud"). Ends right here
        -- (it waited for SCENE_HIDDEN)
        moveBackNow = SCENE_MANAGER:IsShowingNext("hud")
        StopMoving()
    elseif newState == SCENE_HIDDEN then
        StopMoving()
    end
end

local function WatchMoving()
    for i = 1, #MOVE_KEYS do
        local name = MOVE_KEYS[i]
        -- Still ours from last time (another addon hooked on top, so it could not be taken out):
        -- never hook a second time.
        if not moveHooks[name] then
            local before = rawget(SCENE_MANAGER, name)
            ZO_PreHook(SCENE_MANAGER, name, TakeKey)
            moveHooks[name] = { before = before, mine = rawget(SCENE_MANAGER, name) }
        end
    end
    HUD_UI_SCENE:RegisterCallback("StateChange", OnMoveScene)
end

-- Puts back what the scene manager held before. When another addon hooked the same key after us,
-- ours stays (taking it out would remove theirs too); TakeKey does nothing while not moving.
UnwatchMoving = function()
    for i = 1, #MOVE_KEYS do
        local name = MOVE_KEYS[i]
        local hook = moveHooks[name]
        if hook and rawget(SCENE_MANAGER, name) == hook.mine then
            SCENE_MANAGER[name] = hook.before
            moveHooks[name] = nil
        end
    end
    HUD_UI_SCENE:UnregisterCallback("StateChange", OnMoveScene)
end

function L:StartMoving(T, back)
    if moving then return end
    MakeMoveBanner(T)
    WatchMoving()
    moving, moveBackNow = true, false
    KeepCursor(true)
    -- An open Tank, Healer or DPS Toolset window would cover the boxes. It comes back after Done or Esc.
    local reopen = L.Roles.StepAside()
    moveBack = back or reopen
    SetMovers(true)
    HUD_UI_SCENE:AddFragment(moveFragment)
    SCENE_MANAGER:Show("hudui")
    -- From some menus the game landed on the game screen WITHOUT the cursor, so nothing showed until
    -- you pressed the cursor key. Turn the cursor on ourselves, once now and once more after the menu
    -- has closed.
    SCENE_MANAGER:SetInUIMode(true)
    zo_callLater(function()
        if moving and not SCENE_MANAGER:IsInUIMode() then
            SCENE_MANAGER:SetInUIMode(true)
            SCENE_MANAGER:Show("hudui")
        end
    end, 300)
end

function L:IsMoving()
    return moving
end

-- Done (and an addon's own "move" command a second time) ends the screen itself: everything locks and
-- back() runs at once, then the cursor goes away. Before, Done only asked the game to leave cursor
-- mode and waited for the screen to close, which could leave you stuck.
function L:StopMoving()
    if not moving then return end
    local back = moveBack
    moveBackNow = false
    moveBack = nil
    StopMoving()
    if back then
        zo_callLater(function() back() end, 100)
    else
        SCENE_MANAGER:SetInUIMode(false)
        if SCENE_MANAGER:IsShowing("hudui") then SCENE_MANAGER:Show("hud") end
    end
end
