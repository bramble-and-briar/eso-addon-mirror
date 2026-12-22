--[[
    Tech - Reposition.lua
    ------------------------------------------------------------------
    "Reposition with controller": move and scale every Tech frame with
    the gamepad, then lock it back in place.

    How it works
      * A small gamepad dialog (the same kind the game's own colour picker
        uses) shows the controls and owns the buttons. It sets
        blockDirectionalInput so the dialog does not eat the sticks.
      * This module registers itself with DIRECTIONAL_INPUT while the
        dialog is open and reads the sticks every frame:
          left stick      move the selected frame. Speed follows a cubic
                          curve: a light push moves 1-2 units a second for
                          exact placement, a full push crosses the screen.
          right stick     scale up / down
      * The D-pad is NOT read. DIRECTIONAL_INPUT reads it with IsKeyDown,
        a private function: called from add-on code it raises a UI error
        every frame (the 1.2.0 bug, error code 294ACB61 on PS5). The D-pad
        is only marked as used (Consume sets a flag and calls nothing), so
        the menu under the dialog does not scroll.
      * The per-frame handler runs through Tech.RunGuarded: if anything
        ever fails, the mode closes with one chat message instead of an
        error every frame.
      * Every change is written straight to the same SavedVariables keys
        the X / Y / Scale sliders use (Tech.sv.<frame>.offsetX / offsetY /
        scale), so sliders and joystick always agree.
      * Buttons: Done (keep), Cancel (restore the positions from when the
        dialog opened), Next frame, Reset frame.
      * Keyboard / mouse mode (PC) falls back to "Unlock frames": drag
        them with the mouse, then lock again.
]]

local Tech = Tech
Tech.Reposition = Tech.Reposition or {}
local R = Tech.Reposition

local WM = WINDOW_MANAGER

local DIALOG_NAME   = "TECH_REPOSITION"
local MOVE_SPEED    = 700   -- UI units per second at full left stick
local SCALE_SPEED   = 0.5   -- scale change per second at full right stick
local STICK_MIN     = 0.08  -- ignore tiny stick drift
local MIN_SCALE     = 0.5
local MAX_SCALE     = 2.0
local LAYOUT_DELAY  = 0.08  -- seconds between full re-layouts while scaling
local TEXT_DELAY    = 0.1   -- seconds between dialog text refreshes

local inputObject = {}      -- the object DIRECTIONAL_INPUT updates
local inputControl          -- gives the object its draw order (top-most)
local dialog                -- the open dialog, or nil
local selected = 1
local snapshot              -- positions when the dialog opened (Cancel)
local carryX, carryY = 0, 0 -- sub-unit movement carried to the next frame
local layoutDue, textDue = 0, 0
local layoutPending = false
local lastText

local function Now()
    return GetFrameTimeSeconds()
end

local function SelectedFrame()
    local frames = Tech.UI.GetFrames()
    if #frames == 0 then
        return nil
    end
    selected = zo_clamp(selected, 1, #frames)
    return frames[selected]
end

----------------------------------------------------------------------
-- Snapshot / restore (Cancel)
----------------------------------------------------------------------
local function TakeSnapshot()
    snapshot = {}
    local keys = Tech.FRAME_KEYS
    for i = 1, #keys do
        local cfg = Tech.sv[keys[i]]
        snapshot[keys[i]] = { x = cfg.offsetX, y = cfg.offsetY, scale = cfg.scale }
    end
end

local function RestoreSnapshot()
    if not snapshot then
        return
    end
    for key, saved in pairs(snapshot) do
        local cfg = Tech.sv[key]
        cfg.offsetX, cfg.offsetY, cfg.scale = saved.x, saved.y, saved.scale
    end
    Tech.UI.ApplyLayout()
end

----------------------------------------------------------------------
-- Dialog text
----------------------------------------------------------------------
local TITLE = "Tech: Reposition"

local function BuildText()
    local frame = SelectedFrame()
    if not frame then
        return "No frames to move."
    end
    local cfg = Tech.sv[frame.key]
    return string.format(
        "Moving: %s  (%d / %d)\nX %d    Y %d    Scale %.2f\n\nLeft stick: move (push lightly for fine moves)\nRight stick up / down: scale",
        frame.label, selected, #Tech.UI.GetFrames(), zo_round(cfg.offsetX), zo_round(cfg.offsetY), cfg.scale or 1)
end

local function RefreshText(force)
    if not dialog then
        return
    end
    local text = BuildText()
    if force or text ~= lastText then
        lastText = text
        ZO_GenericGamepadDialog_RefreshText(dialog, TITLE, text)
    end
end

----------------------------------------------------------------------
-- Moving and scaling
----------------------------------------------------------------------
-- Stick value -> speed factor, 0..1 past a small dead zone, raised to
-- a power so light pushes are slow.
local function Curve(v, power)
    local a = math.abs(v)
    if a < STICK_MIN then
        return 0
    end
    a = ((a - STICK_MIN) / (1 - STICK_MIN)) ^ power
    return v < 0 and -a or a
end

-- Keeps the whole frame on screen (the window is clamped anyway; this
-- stops the saved offset from running away past the edge). The limits
-- depend on the frame's anchor point (centre, or the bottom-left corner
-- for the FPS / ping readout).
local function ClampOffsets(frame, cfg)
    local minX, maxX, minY, maxY = Tech.UI.GetOffsetRange(frame)
    -- Whole numbers, like the sliders.
    cfg.offsetX = zo_round(zo_clamp(cfg.offsetX, minX, maxX))
    cfg.offsetY = zo_round(zo_clamp(cfg.offsetY, minY, maxY))
end

local function Close()
    ZO_Dialogs_ReleaseDialog(DIALOG_NAME)
end

local function UpdateInput(deltaS)
    -- Both sticks are read with public functions. GetXY also marks them
    -- as used, so nothing under the dialog reacts to them.
    local stickX, stickY = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    local _, rightY = DIRECTIONAL_INPUT:GetXY(ZO_DI_RIGHT_STICK)
    -- Never GetXY(ZO_DI_DPAD) here: see the note at the top of this file.
    DIRECTIONAL_INPUT:Consume(ZO_DI_DPAD)

    local frame = SelectedFrame()
    if not frame or not dialog then
        return
    end
    local cfg = Tech.sv[frame.key]
    local dt = math.min(deltaS or 0, 0.1)
    local now = Now()

    -- Stick up is positive; screen offsets grow downward.
    local moveX = Curve(stickX, 3) * MOVE_SPEED * dt + carryX
    local moveY = -Curve(stickY, 3) * MOVE_SPEED * dt + carryY
    local stepX = moveX >= 0 and math.floor(moveX) or math.ceil(moveX)
    local stepY = moveY >= 0 and math.floor(moveY) or math.ceil(moveY)
    carryX, carryY = moveX - stepX, moveY - stepY
    if stepX ~= 0 or stepY ~= 0 then
        cfg.offsetX = cfg.offsetX + stepX
        cfg.offsetY = cfg.offsetY + stepY
        ClampOffsets(frame, cfg)
        Tech.UI.AnchorFrame(frame.key)
    end

    local scaleRate = Curve(rightY, 2)
    if scaleRate ~= 0 then
        local newScale = zo_clamp((cfg.scale or 1) + scaleRate * SCALE_SPEED * dt, MIN_SCALE, MAX_SCALE)
        -- Two decimals, like the slider.
        newScale = zo_round(newScale * 100) / 100
        if newScale ~= cfg.scale then
            cfg.scale = newScale
            layoutPending = true
        end
    end

    -- Scaling rebuilds fonts and sizes; do it a few times a second, not
    -- every frame.
    if layoutPending and now >= layoutDue then
        layoutPending = false
        layoutDue = now + LAYOUT_DELAY
        Tech.UI.ApplyLayout()
    end

    if now >= textDue then
        textDue = now + TEXT_DELAY
        RefreshText(false)
    end
end

function inputObject:UpdateDirectionalInput(deltaS)
    if not Tech.RunGuarded("Tech reposition mode", UpdateInput, deltaS) then
        -- Stop reading input at once, then close the dialog (which also
        -- runs the normal clean-up). Frames keep the positions saved so far.
        DIRECTIONAL_INPUT:Deactivate(inputObject)
        Close()
    end
end

----------------------------------------------------------------------
-- Selection
----------------------------------------------------------------------
local function Select(index)
    local frames = Tech.UI.GetFrames()
    if #frames == 0 then
        return
    end
    selected = ((index - 1) % #frames) + 1
    carryX, carryY = 0, 0
    Tech.UI.SetHighlightedFrame(frames[selected].key)
    RefreshText(true)
end

local function ResetSelected()
    local frame = SelectedFrame()
    if frame then
        Tech.ResetFramePosition(frame.key)
        Tech.UI.ApplyLayout()
        RefreshText(true)
    end
end

----------------------------------------------------------------------
-- Open / close
----------------------------------------------------------------------
local function OnDialogSetup(dialogControl)
    dialog = dialogControl
    lastText = nil
    Tech.state.repositioning = true
    Tech.UI.RefreshLayoutMode()
    Select(selected)
    DIRECTIONAL_INPUT:Activate(inputObject, inputControl)
end

-- Runs however the dialog closes (Done, Cancel, a scene change ...).
local function OnDialogClosed()
    DIRECTIONAL_INPUT:Deactivate(inputObject)
    dialog = nil
    snapshot = nil
    carryX, carryY = 0, 0
    if layoutPending then
        layoutPending = false
        Tech.UI.ApplyLayout()
    end
    Tech.state.repositioning = false
    Tech.UI.SetHighlightedFrame(nil)
    Tech.UI.RefreshLayoutMode()
    -- Let open settings sliders show the new values.
    if Tech.Settings.Refresh then
        Tech.Settings.Refresh()
    end
end

local function RegisterDialog()
    ZO_Dialogs_RegisterCustomDialog(DIALOG_NAME, {
        gamepadInfo = {
            dialogType = GAMEPAD_DIALOGS.BASIC,
            allowShowOnNextScene = true,
        },
        title = { text = TITLE },
        mainText = { text = "" },
        canQueue = true,
        blockDialogReleaseOnPress = true, -- buttons decide when to close
        blockDirectionalInput = true,     -- the sticks are ours
        setup = Tech.Guard("Tech reposition mode", OnDialogSetup),
        finishedCallback = Tech.Guard("Tech reposition mode", OnDialogClosed),
        noChoiceCallback = Tech.Guard("Tech reposition mode", OnDialogClosed),
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = "Done (lock)",
                callback = Tech.Guard("Tech reposition mode", Close),
            },
            {
                keybind = "DIALOG_SECONDARY",
                text = "Next frame",
                callback = Tech.Guard("Tech reposition mode", function()
                    Select(selected + 1)
                end),
            },
            {
                keybind = "DIALOG_TERTIARY",
                text = "Reset frame",
                callback = Tech.Guard("Tech reposition mode", ResetSelected),
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = "Cancel",
                callback = Tech.Guard("Tech reposition mode", function()
                    RestoreSnapshot()
                    Close()
                end),
            },
        },
    })
end

-- Settings button / "/tech move".
function R.Start()
    if not Tech.sv then
        return
    end
    if not IsInGamepadPreferredMode() then
        -- Keyboard and mouse: drag the frames instead.
        Tech.SetUnlocked(true)
        Tech.Print("Frames unlocked: drag them with the mouse, then use \"Lock frames\" (or /tech lock).")
        return
    end
    if dialog or ZO_Dialogs_IsShowing(DIALOG_NAME) then
        return
    end
    -- The mouse-drag mode and the preview are not needed while the dialog
    -- is open; outlines and sample content come from the reposition mode.
    Tech.SetUnlocked(false)
    TakeSnapshot()
    ZO_Dialogs_ShowGamepadDialog(DIALOG_NAME)
end

function R.IsActive()
    return dialog ~= nil
end

function R.Initialize()
    -- An empty top-most window: DIRECTIONAL_INPUT updates objects in draw
    -- order, so this makes the reposition handler read the sticks first.
    inputControl = WM:CreateTopLevelWindow("TechRepositionInput")
    inputControl:SetDrawTier(DT_HIGH)
    inputControl:SetDrawLayer(DL_OVERLAY)
    inputControl:SetDimensions(1, 1)
    inputControl:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
    inputControl:SetMouseEnabled(false)
    RegisterDialog()
end
