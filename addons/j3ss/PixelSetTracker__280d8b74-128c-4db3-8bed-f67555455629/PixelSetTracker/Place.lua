-- Pixel Set Tracker: moving and sizing the boxes with a controller.
local P = PixelSetTracker
local SCENE = "PixelSetTrackerPlace"

local own = false       -- which box is being moved: false = group, true = solo
local before            -- positions to go back to on cancel
local hadPreview = false
local scene, buttons, marks, hint
local mover = {}

local function KeyX() return own and "soloX" or "x" end
local function KeyY() return own and "soloY" or "y" end
local function KeySize() return own and "soloSize" or "size" end

local function Clamp()
    local w, h = P.WindowSize(own)
    local x, y = KeyX(), KeyY()
    P.sv[x] = zo_clamp(P.sv[x], 0, math.max(0, GuiRoot:GetWidth() - w))
    P.sv[y] = zo_clamp(P.sv[y], 0, math.max(0, GuiRoot:GetHeight() - h))
end

local function ShowMarks()
    local w, h = P.WindowSize(own)
    local x, y = P.sv[KeyX()], P.sv[KeyY()]
    local spots = { { x - 12, y - 12, w + 24, 3 }, { x - 12, y + h + 9, w + 24, 3 }, { x - 12, y - 12, 3, h + 24 }, { x + w + 9, y - 12, 3, h + 24 } }
    for i, s in ipairs(spots) do
        marks[i]:ClearAnchors()
        marks[i]:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, s[1], s[2])
        marks[i]:SetDimensions(s[3], s[4])
    end
    hint:SetText(string.format("%s   %d%%", own and "My own sets" or "Group sets", P.sv[KeySize()]))
    hint:ClearAnchors()
    -- Under the box when it sits at the very top of the screen.
    if y > 60 then
        hint:SetAnchor(BOTTOMLEFT, GuiRoot, TOPLEFT, x - 12, y - 16)
    else
        hint:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - 12, y + h + 16)
    end
end

local function Refresh()
    P.Layout()
    Clamp()
    P.PlaceWindow(own)
    ShowMarks()
end

-- Left stick glides, faster the further it is pushed. The d-pad creeps for exact placing.
function mover:UpdateDirectionalInput(dt)
    local dx, dy = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    local speed = 900
    if dx == 0 and dy == 0 then
        dx, dy = DIRECTIONAL_INPUT:GetXY(ZO_DI_DPAD)
        speed = 60
    end
    if dx == 0 and dy == 0 then return end
    dt = math.min(dt or 0, 0.1)
    local push = math.min(1, math.sqrt(dx * dx + dy * dy))
    P.sv[KeyX()] = P.sv[KeyX()] + dx * push * speed * dt
    P.sv[KeyY()] = P.sv[KeyY()] - dy * push * speed * dt
    Clamp()
    P.PlaceWindow(own)
    ShowMarks()
end

local function Resize(step)
    local key = KeySize()
    P.sv[key] = zo_clamp(P.sv[key] + step, 60, 200)
    Refresh()
end

local KEYS = { "x", "y", "size", "soloX", "soloY", "soloSize" }

local function Leave(keep)
    if not keep and before then
        for _, key in ipairs(KEYS) do P.sv[key] = before[key] end
    end
    for _, key in ipairs(KEYS) do P.sv[key] = zo_round(P.sv[key]) end
    before = nil
    SCENE_MANAGER:HideCurrentScene()
end

local function Create()
    local layer = WINDOW_MANAGER:CreateTopLevelWindow("PixelSetTrackerPlacing")
    layer:SetHidden(true)
    layer:SetDrawTier(DT_HIGH)
    marks = {}
    for i = 1, 4 do
        marks[i] = WINDOW_MANAGER:CreateControl(nil, layer, CT_TEXTURE)
        marks[i]:SetColor(1, 0.85, 0.35, 0.9)
    end
    hint = WINDOW_MANAGER:CreateControl(nil, layer, CT_LABEL)
    hint:SetFont("$(BOLD_FONT)|24|soft-shadow-thick")
    hint:SetColor(1, 0.85, 0.35, 1)

    buttons = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { name = "Save", keybind = "UI_SHORTCUT_PRIMARY", callback = function() Leave(true) end },
        { name = "Cancel", keybind = "UI_SHORTCUT_NEGATIVE", callback = function() Leave(false) end },
        { name = "Other box", keybind = "UI_SHORTCUT_SECONDARY",
          visible = function() return P.sv.solo end,
          callback = function() own = not own Refresh() end },
        { name = "Smaller", keybind = "UI_SHORTCUT_LEFT_SHOULDER", callback = function() Resize(-5) end },
        { name = "Bigger", keybind = "UI_SHORTCUT_RIGHT_SHOULDER", callback = function() Resize(5) end },
    }

    scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    for _, fragment in ipairs({ MOUSE_UI_MODE_FRAGMENT, GAMEPAD_UI_MODE_FRAGMENT, UI_SHORTCUTS_ACTION_LAYER_FRAGMENT,
        STOP_MOVEMENT_FRAGMENT, HIDE_MOUSE_FRAGMENT, KEYBIND_STRIP_GAMEPAD_FRAGMENT, KEYBIND_STRIP_GAMEPAD_BACKDROP_FRAGMENT }) do
        scene:AddFragment(fragment)
    end
    scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            before = {}
            for _, key in ipairs(KEYS) do before[key] = P.sv[key] end
            hadPreview = P.preview
            layer:SetHidden(false)
            P.SetPreview(true)
            Refresh()
            KEYBIND_STRIP:RemoveDefaultExit()
            KEYBIND_STRIP:AddKeybindButtonGroup(buttons)
            DIRECTIONAL_INPUT:Activate(mover, layer)
        elseif state == SCENE_HIDDEN then
            DIRECTIONAL_INPUT:Deactivate(mover)
            KEYBIND_STRIP:RemoveKeybindButtonGroup(buttons)
            KEYBIND_STRIP:RestoreDefaultExit()
            layer:SetHidden(true)
            P.SetPreview(hadPreview)
        end
    end)
end

function P.StartPlacing()
    own = false
    if not IsInGamepadPreferredMode() then
        -- Mouse and keyboard: the preview comes up and the boxes can be dragged.
        P.sv.locked = false
        P.SetPreview(true)
        return
    end
    if not scene then Create() end
    SCENE_MANAGER:Push(SCENE)
end
