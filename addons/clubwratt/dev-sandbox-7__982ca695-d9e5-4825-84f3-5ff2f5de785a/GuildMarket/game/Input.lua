-- Input: the pad. Buttons go through the game's keybind strip; the sticks and the D-pad through the game's own
-- directional input.
--
--   Input.BUTTONS                      a button's plain word -> the game's keybind
--   Input.Buttons(label, specs, layer) puts a group of buttons on the strip; returns what takes it off, and
--                                      what refreshes it (each button asks its name and shown again). A spec:
--                                        button   a word of Input.BUTTONS
--                                        name     text, or a function returning it; "back" left unnamed
--                                                 takes the game's own word for Back
--                                        shown    optional function: the button is in sight while it is true
--                                        run      the press
--                                        silent   true: no button is drawn, the press still runs (the tabs'
--                                                 shoulders, the triggers)
--                                      Every name, shown and run is entered through Guard. Two buttons on one
--                                      keybind is a fault of the caller: the strip keeps the later one
--   Input.BackLeaves(layer)            puts the game's own Back on the strip, alone: its press hides the scene on
--                                      show from the game's own code. Returns what takes it off. This is every
--                                      screen's way out that changes the scene; the add-on never hides a scene
--   Input.Shown()                      whether the game's button strip is in sight: a screen of gamepad
--                                      buttons is up, so a button put on the strip can be pressed
--   Input.Layer()                      sets every button now on the strip aside, as a dialog of the game's
--                                      does, and returns the layer and what brings them back. Buttons for a
--                                      panel over the screen are added with that layer; whatever the screen
--                                      under it adds or refreshes meanwhile waits for the layer to go
--   Input.Pad(control, way, label, next, previous)   steps of the left stick and the D-pad: way "vertical"
--                                      (next is down) or "horizontal" (next is right). next() and previous()
--                                      return true where something moved (the game's menu sound plays then).
--                                      Returns what stops it. control is the caller's control on show: the game
--                                      polls the pad for the control last activated first
--
-- Why the pad is a ZO_GamepadFocus: the game polls the D-pad with IsKeyDown, a private function, so a poll with
-- any add-on function on its stack throws every frame. The game's own focus object polls inside its own
-- UpdateDirectionalInput and only then calls MoveNext or MovePrevious, which a subclass may define; so the
-- add-on's code runs after the poll, never around it.
local GM = GuildMarket
local Guard = GM.Guard

local Input = {}

Input.BUTTONS = {
  primary = "UI_SHORTCUT_PRIMARY", secondary = "UI_SHORTCUT_SECONDARY", tertiary = "UI_SHORTCUT_TERTIARY",
  quaternary = "UI_SHORTCUT_QUATERNARY", quinary = "UI_SHORTCUT_QUINARY",
  ["left stick"] = "UI_SHORTCUT_LEFT_STICK", ["right stick"] = "UI_SHORTCUT_RIGHT_STICK",
  back = "UI_SHORTCUT_NEGATIVE",
  ["left shoulder"] = "UI_SHORTCUT_LEFT_SHOULDER", ["right shoulder"] = "UI_SHORTCUT_RIGHT_SHOULDER",
  ["left trigger"] = "UI_SHORTCUT_LEFT_TRIGGER", ["right trigger"] = "UI_SHORTCUT_RIGHT_TRIGGER",
}

local function Descriptor(label, spec)
  local keybind = Input.BUTTONS[spec.button]
  if not keybind then
    error("Input.Buttons: \"" .. tostring(spec.button) .. "\" is no button of Input.BUTTONS", 3)
  end
  local descriptor = {
    keybind = keybind,
    ethereal = spec.silent == true,
    callback = Guard.Wrap(label .. " button, " .. spec.button, function()
      spec.run()
    end),
  }
  if type(spec.name) == "function" then
    local named = Guard.Wrap(label .. " button's name, " .. spec.button, spec.name)
    descriptor.name = function()
      return named() or ""
    end
  elseif spec.button == "back" and spec.name == nil then
    descriptor.name = GetString(SI_GAMEPAD_BACK_OPTION)
  else
    descriptor.name = spec.name or ""
  end
  if spec.shown then
    local shown = Guard.Wrap(label .. " button's showing, " .. spec.button, spec.shown)
    descriptor.visible = function()
      return shown() == true
    end
  end
  return descriptor
end

function Input.Buttons(label, specs, layer)
  local group = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
  for i = 1, #specs do
    group[i] = Descriptor(label, specs[i])
  end
  KEYBIND_STRIP:AddKeybindButtonGroup(group, layer)
  local live = true
  local function Undo()
    if live then
      live = false
      KEYBIND_STRIP:RemoveKeybindButtonGroup(group, layer)
    end
  end
  local function Refresh()
    if live then
      KEYBIND_STRIP:UpdateKeybindButtonGroup(group, layer)
    end
  end
  return Undo, Refresh
end

function Input.BackLeaves(layer)
  -- Read anew each time: the descriptor and its callback are the game's own, made as its UI loaded.
  local group = { alignment = KEYBIND_STRIP_ALIGN_LEFT, KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor() }
  KEYBIND_STRIP:AddKeybindButtonGroup(group, layer)
  local live = true
  return function()
    if live then
      live = false
      KEYBIND_STRIP:RemoveKeybindButtonGroup(group, layer)
    end
  end
end

function Input.Shown()
  return not ZO_KeybindStripControl:IsHidden()
end

function Input.Layer()
  local layer = KEYBIND_STRIP:PushKeybindGroupState()
  local live = true
  return layer, function()
    if live then
      live = false
      KEYBIND_STRIP:PopKeybindGroupState()
    end
  end
end

-- The game's focus object, with the two steps the game calls after its own poll.
local Pad = ZO_GamepadFocus:Subclass()

function Pad:MoveNext()
  if self.next() == true then
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
  end
end

function Pad:MovePrevious()
  if self.previous() == true then
    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
  end
end

function Input.Pad(control, way, label, next, previous)
  local direction = way == "horizontal" and MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL or MOVEMENT_CONTROLLER_DIRECTION_VERTICAL
  local pad = Pad:New(control, nil, direction)
  pad.next = Guard.Wrap(label .. ", a step on", next)
  pad.previous = Guard.Wrap(label .. ", a step back", previous)
  DIRECTIONAL_INPUT:Activate(pad, control)
  local live = true
  return function()
    if live then
      live = false
      DIRECTIONAL_INPUT:Deactivate(pad)
    end
  end
end

GM.Input = Input
