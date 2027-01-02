-- Fury's Quality of Life - the game's own windows in Move my windows. Every window of the game's own
-- Edit HUD (Esc menu, Beta) shows as a box here too, read from the game's list (HUD_MANAGER). A drop
-- saves through the game's own Edit HUD save, the same way its editor does, so the two always agree.
-- Right-click a box: back where the game had it.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "GameWin"

-- The loot window (Take All): the game hangs it and its title on the crosshair's prompt at every
-- opening, so its place is put back after each one, and a moved window opens without its slide.
local LOOT_W, LOOT_H, LOOT_DX, LOOT_DY = 405, 350, 165, -37
local LOOT_TITLE_X, LOOT_TITLE_Y = 60, 37

-- where the game puts it, as the box's middle from the screen's middle
local function LootHome()
    local prompt = GetControl("ZO_ReticleContainerInteractContext")
    if not prompt then return 0, 0 end
    local x = prompt:GetLeft() + LOOT_DX + LOOT_W / 2 - GuiRoot:GetWidth() / 2
    local y = prompt:GetBottom() + LOOT_DY + LOOT_H / 2 - GuiRoot:GetHeight() / 2
    return zo_round(x), zo_round(y)
end

local function PlaceLoot(control, x, y)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, GuiRoot, CENTER, x - LOOT_W / 2, y - LOOT_H / 2)
    local title = control:GetNamedChild("Title")
    title:ClearAnchors()
    title:SetAnchor(BOTTOMLEFT, control, TOPLEFT, LOOT_TITLE_X, LOOT_TITLE_Y)
end

-- point: the game's own anchor point (against GuiRoot). x, y: the game's own spot.
-- w, h: the box drawn while moving. dy: where the game's point sits inside the box (prompts:
-- the name line ends at the point, the buttons hang under it).
local WINDOWS = {
    { key = "loot", point = CENTER, x = 0, y = 0, w = LOOT_W, h = LOOT_H, dy = 0,
      label = GetString(SI_FURYSQUALITYOFLIFE_GAME_LOOT_WINDOW), sample = GetString(SI_LOOT_TAKE_ALL),
      control = function() return ZO_Loot end, home = LootHome, place = PlaceLoot },
    { key = "prompts", point = BOTTOM, x = 0, y = -285, w = 600, h = 74, dy = -40,
      label = GetString(SI_FURYSQUALITYOFLIFE_GAME_PROMPTS_READY_CHECK_VOTES_INVITES),
      sample = GetString(SI_FURYSQUALITYOFLIFE_READY_CHECK_F_READY_G_NOT),
      control = function() return ZO_PlayerToPlayerAreaPromptContainer end },
    { key = "revive", point = CENTER, x = 0, y = 0, w = 128, h = 128, dy = 0,
      label = GetString(SI_FURYSQUALITYOFLIFE_GAME_REVIVE_BAR), sample = GetString(SI_DEATH_PROMPT_REVIVE_LABEL),
      control = function() return ZO_PlayerToPlayerResurrectProgress end },
    { key = "death", point = BOTTOM, x = 0, y = -16, w = 800, h = 116, dy = 0,
      label = GetString(SI_FURYSQUALITYOFLIFE_GAME_DEATH_PANEL), sample = GetString(SI_FURYSQUALITYOFLIFE_YOU_DIED_1_REVIVE_AT_WAYSHRINE),
      control = function() return ZO_Death end },
}

local boxes = {}
local TIP = GetString(SI_FURYSQUALITYOFLIFE_A_GAME_WINDOW_DRAG_IT_WHERE)
local listening = false

local function Places()
    return QOL.SV().gameWindows
end

-- the saved place, or the game's own
local function Spot(win)
    local places = Places()
    local place = places and places[win.key]
    if place then return place[1], place[2], true end
    if win.home then return win.home() end
    return win.x, win.y
end

-- the game's window to its saved place (or back to the game's own spot)
local function Apply(win)
    local x, y, moved = Spot(win)
    local control = win.control()
    if win.place then
        -- the game places such a window itself at every opening: only a moved one is touched
        if moved then win.place(control, x, y) end
        return
    end
    control:ClearAnchors()
    control:SetAnchor(win.point, GuiRoot, win.point, x, y)
end

local function ApplyAll()
    for _, win in ipairs(WINDOWS) do Apply(win) end
end

local lootHooked = false

local function NoLootSlide(fragment)
    local places = Places()
    if places and places.loot then fragment.animateShow = nil end
end

-- Listens only once something was moved: after every loading screen and a keyboard/gamepad
-- switch the places are put back (the game sets its own at those times).
local function Listen()
    local places = Places()
    local want = places ~= nil and next(places) ~= nil
    if want == listening then return end
    listening = want
    if want and not lootHooked then
        lootHooked = true
        SecurePostHook(LOOT_WINDOW_FRAGMENT, "AnimateNextShow", NoLootSlide)
        SecurePostHook(LOOT_WINDOW_FRAGMENT, "Show", function() Apply(WINDOWS[1]) end)
    end
    if want then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, ApplyAll)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function() zo_callLater(ApplyAll, 100) end)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, ApplyAll)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_SCREEN_RESIZED)
    end
end

local function FY(point) return point == BOTTOM and 1 or 0.5 end

-- the box over the game's window, where the window is now
local function PlaceBox(win, box)
    local x, y = Spot(win)
    box:ClearAnchors()
    box:SetAnchor(win.point, GuiRoot, win.point, x, y - win.dy)
end

local function SaveBox(win, box)
    local sv = QOL.SV()
    sv.gameWindows = sv.gameWindows or {}
    local fy = FY(win.point)
    local px = box:GetLeft() + box:GetWidth() / 2 - GuiRoot:GetWidth() / 2
    local py = box:GetTop() + box:GetHeight() * fy - GuiRoot:GetHeight() * fy + win.dy
    sv.gameWindows[win.key] = { zo_round(px), zo_round(py) }
    Apply(win)
    Listen()
end

local function MakeBox(win)
    local T = QOL.Theme
    local name = NAME .. win.key
    local box = WINDOW_MANAGER:CreateTopLevelWindow(name)
    box:SetDimensions(win.w, win.h)
    box:SetClampedToScreen(true)
    box:SetDrawTier(DT_HIGH)
    box:SetHidden(true)
    local hud = T.Hud(name, box)
    hud.Set(false, true)
    hud.tag:SetText(win.label)
    local text = WINDOW_MANAGER:CreateControl(name .. "Text", box, CT_LABEL)
    text:SetFont(QOL.Theme.Font(LibFury.FONT_16))
    T.Paint(text, T.SUB)
    text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    text:SetAnchor(TOPLEFT, box, TOPLEFT, 6, 4)
    text:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -6, -4)
    text:SetText(win.sample)
    box:SetHandler("OnMoveStop", function() SaveBox(win, box) end)
    box:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
            local sv = QOL.SV()
            if sv.gameWindows then sv.gameWindows[win.key] = nil end
            Apply(win)
            PlaceBox(win, box)
            Listen()
        end
    end)
    T.Tip(box, TIP)
    box:SetHandler("OnMouseDown", function() T.HideTip() end)
    return box
end

-- The game's Edit HUD windows. Same steps as the game's own editor (hudeditor_keyboard.lua): the box
-- sits on the window's Edit HUD outline at its main anchor point; a drop hands the box's offset from
-- that point of the screen to the game.
local hudBoxes = {}    -- element -> box
local hudCount = 0

local function PlaceHudBox(element, box)
    local point, x, y, w, h = element:GetConvertedRefControlAnchorInfo()
    box.furyPoint = point
    box:ClearAnchors()
    box:SetAnchor(point, GuiRoot, point, x, y)
    box:SetDimensions(zo_max(w, 24), zo_max(h, 16))
end

local function MakeHudBox(element)
    local T = QOL.Theme
    hudCount = hudCount + 1
    local name = NAME .. "Hud" .. hudCount
    local box = WINDOW_MANAGER:CreateTopLevelWindow(name)
    box:SetClampedToScreen(true)
    box:SetDrawTier(DT_HIGH)
    box:SetHidden(true)
    local hud = T.Hud(name, box)
    hud.Set(false, true)
    hud.tag:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_GAME_WINDOW_NAME), element:GetDisplayName()))
    box:SetHandler("OnMoveStop", function()
        local x, y = ZO_GetControlPointOffsetFromGuiRoot(box, box.furyPoint)
        element:ApplyOffset(x, y)
        PlaceHudBox(element, box)
    end)
    box:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
            element:ResetToDefaultAnchor()
            PlaceHudBox(element, box)
        end
    end)
    T.Tip(box, TIP)
    box:SetHandler("OnMouseDown", function() T.HideTip() end)
    return box
end

-- Each box is a fragment of the game screen with the cursor ("hudui"), like the Fury windows, so it
-- goes away with that screen whatever ends it (Esc left the game boxes up).
local function ShowBox(box, on)
    box:SetMovable(on)
    box:SetMouseEnabled(on)
    if not box.furyFragment then box.furyFragment = ZO_SimpleSceneFragment:New(box) end
    if on and not box.furyAdded then
        HUD_UI_SCENE:AddFragment(box.furyFragment)
        box.furyAdded = true
    elseif not on and box.furyAdded then
        HUD_UI_SCENE:RemoveFragment(box.furyFragment)
        box.furyAdded = false
    end
    if not on then box:SetHidden(true) end
end

local moving = false

local function ShowGameBoxes()
    local on = moving and not QOL.SV().moveGameHidden
    for _, win in ipairs(WINDOWS) do
        local box = boxes[win.key]
        if on and not box then
            box = MakeBox(win)
            boxes[win.key] = box
        end
        if box then
            if on then PlaceBox(win, box) end
            ShowBox(box, on)
        end
    end
    if on then
        local Elements = IsInGamepadPreferredMode() and HUD_MANAGER.GamepadElementIterator or HUD_MANAGER.KeyboardElementIterator
        for _, element in Elements(HUD_MANAGER, { ZO_HUDManager_Element.IsValid }) do
            local box = hudBoxes[element]
            if not box then
                box = MakeHudBox(element)
                hudBoxes[element] = box
            end
            PlaceHudBox(element, box)
            ShowBox(box, true)
        end
    else
        for _, box in pairs(hudBoxes) do ShowBox(box, false) end
    end
end

-- Move my windows: the boxes show and can be dragged (on), or go away (off)
function QOL.MoveGameWindows(on)
    moving = on
    ShowGameBoxes()
end

local function GameButtonText()
    return QOL.SV().moveGameHidden and (GetString(SI_FURYSQUALITYOFLIFE_GAME_WINDOWS_HIDDEN))
        or GetString(SI_FURYSQUALITYOFLIFE_GAME_WINDOWS_SHOWN)
end

-- the banner's switch, once at load
function QOL.AddGameWindowsButton()
    QOL.Theme.AddMoveButton(GameButtonText(), function(button)
        local sv = QOL.SV()
        sv.moveGameHidden = not sv.moveGameHidden
        button:SetText(GameButtonText())
        ShowGameBoxes()
    end, GetString(SI_FURYSQUALITYOFLIFE_SHOWS_OR_HIDES_THE_BOXES_OF), 190)
end

-- Reset places: the game's windows back to the game's own spots
function QOL.ResetGameWindows()
    local sv = QOL.SV()
    if sv.gameWindows == nil then return end
    sv.gameWindows = nil
    ApplyAll()
    Listen()
end

-- at load: nothing to do unless something was moved
function QOL.StartGameWindows()
    local places = Places()
    if places == nil or next(places) == nil then return end
    ApplyAll()
    Listen()
end
