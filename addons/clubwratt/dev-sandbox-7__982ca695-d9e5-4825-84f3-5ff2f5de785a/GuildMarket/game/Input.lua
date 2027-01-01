-- Input: the pad. Buttons go through the game's keybind strip; the sticks and the D-pad through the game's own
-- directional input.
--
--   Input.BUTTONS                      a button's plain word -> the game's keybind
--   Input.ORDER                        a button's plain word -> its place on the strip, the same on every page
--   Input.Buttons(label, specs, layer) puts a group of buttons on the strip; returns what takes it off and what
--                                      refreshes it (each button asks its name, shown and enabled again). A spec:
--                                        button   a word of Input.BUTTONS
--                                        name     text, or a function returning it; "back" left unnamed
--                                                 takes the game's own word for Back
--                                        shown    optional function: the button is in sight while it is true
--                                        enabled  optional function: the button is greyed and takes no press
--                                                 while it is false (the strip's own descriptor.enabled)
--                                        run      the press
--                                        silent   true: no button is drawn, the press still runs (the tabs'
--                                                 shoulders, the triggers)
--                                        among    true: the button goes among the game's own on one of its
--                                                 screens, and stands where the game's order puts its keybind
--                                                 (Input.ORDER is the add-on's pages' order: its Square held
--                                                 ties with the game's Triangle, and a tie stands in the order
--                                                 the buttons were added, which a cover's giving back changes)
--                                      Every name, shown and run is entered through Guard. Two buttons on one
--                                      keybind is a fault of the caller: the strip keeps the later one
--   Input.Join(group, label, spec)     puts one button (a spec as above) into a group of the game's own, once and
--                                      for good: the game's screen shows it and takes it off with that group, at
--                                      its own scene's changes, and the add-on never adds or removes it. Returns
--                                      what says whether the strip's button on that keybind is this one now
--                                      (another's added after the group takes the keybind: the strip keeps the
--                                      later of two, zo_keybindstrip.lua:342-343)
--   Input.Share(group, label, spec)    puts one button (a spec as above) into a group of the game's own, once and
--                                      for good (a second call for the same group and button changes nothing), on
--                                      the left in the game's order (`among`). Where no button of the group sits on its
--                                      keybind it joins the group, as Input.Join's does (the group taken off the
--                                      strip and put back round the change where it is on it). Where one of the
--                                      game's does, the strip having room for one button a keybind, that button
--                                      doubles as the add-on's: wherever the game's own is in sight (its `visible`;
--                                      always, where it names none) every field answers as the game's and the press
--                                      is the game's own callback; elsewhere the button is the spec's: its name, its
--                                      `shown`, its `run`. So a hold the game keeps for one kind of row (the
--                                      Inventory's Preview on an item that can be previewed, the furnishing vault's
--                                      Stow All) is the add-on's on every other, and nothing of the game's is lost.
--                                      Returns what refreshes the button where it is on the strip now
--   Input.BackLeaves(layer)            puts the game's own Back on the strip, alone: its press hides the scene on
--                                      show from the game's own code. Returns what takes it off. This is every
--                                      screen's way out that changes the scene; the add-on never hides a scene
--   Input.Shown()                      whether the game's button strip is in sight: a screen of gamepad
--                                      buttons is up, so a button put on the strip can be pressed
--   Input.Taken(button)                whether a button on the strip now holds that keybind, the game's or
--                                      anyone's: a held button is put only where its hold is free
--   Input.Layer()                      sets every button now on the strip aside, as a dialog of the game's
--                                      does, and returns the layer and what brings them back. Buttons for a
--                                      panel over the screen are added with that layer; whatever the screen
--                                      under it adds or refreshes meanwhile waits for the layer to go
--   Input.Layers()                     how many times the strip's buttons are set aside now, by anyone. The
--                                      strip keeps them as a stack that whoever pops takes the top of: a layer
--                                      taken while another's is up is taken off by that other's pop (the
--                                      trader's screen sets the strip aside from each request to its answer),
--                                      so a panel is put up only on a strip nobody has set aside
--   Input.Clear(lone)                  takes every group of buttons on the strip now off it, the game's and any
--                                      add-on's, for a cover: the add-on's screen inside a game scene then puts
--                                      its own on a strip that holds no keybind of theirs (the strip drops the
--                                      older of two buttons on one keybind: zo_keybindstrip.lua:322-344); and
--                                      lone, a button the game screen puts on the strip alone (AddKeybindButton,
--                                      in no group), where it is there. Returns what puts each back that is not
--                                      on the strip by then, lone where its keybind is free; a group set aside
--                                      under a layer stays where it is
--   Input.Pad(control, way, label, next, previous)   steps of the left stick and the D-pad: way "vertical"
--                                      (next is down) or "horizontal" (next is right). next() and previous()
--                                      return true where something moved (the game's menu sound plays then).
--                                      Returns what stops it. control is the caller's control on show: the game
--                                      polls the pad for the control last activated first
--   Input.Mark()                       a mark of now: the claims made after it are the ones Input.Held counts
--   Input.Held(mark)                   what the add-on still holds of the game's since the mark, read from the
--                                      game's own tables, as short words: a pad the game still polls ("the
--                                      pad of <label>"), a group of buttons still on the strip or set aside
--                                      under a layer ("the buttons of <label>", "..., set aside under a layer":
--                                      the strip brings a set-aside group back when that layer goes), a layer
--                                      still pushed. Empty where everything made since was given back
--
-- Why the pad is a ZO_GamepadFocus: the game polls the D-pad with IsKeyDown, a private function, so a poll with
-- any add-on function on its stack throws every frame. The game's own focus object polls inside its own
-- UpdateDirectionalInput and only then calls MoveNext or MovePrevious, which a subclass may define; so the
-- add-on's code runs after the poll, never around it.
local GM = GuildMarket
local Guard = GM.Guard
local Log = GM.Log
local Events = GM.Events

local Input = {}

-- Every claim made and not yet seen gone from the game's tables, by its serial: { kind, label, object, given }.
-- A claim leaves as its undo finds the game holding it no more; one the game still holds after its undo stays,
-- for Input.Held to name. So the table holds what is up now and what leaked, a few entries at a time.
local claims, serial = {}, 0

local function GroupOnStrip(group)
  if KEYBIND_STRIP.keybindGroups[group] ~= nil then
    return "on the strip"
  end
  local stack = KEYBIND_STRIP.keybindStateStack
  for i = 1, #stack do
    if stack[i].keybindGroups[group] ~= nil then
      return "set aside under a layer"
    end
  end
  return nil
end

local function PadPolled(pad)
  local queued = DIRECTIONAL_INPUT.queuedActivationOperations
  local polled = false
  for _, object in ipairs(DIRECTIONAL_INPUT.inputObjects) do
    if object == pad then
      polled = true
    end
  end
  for i = 1, queued and #queued or 0 do
    if queued[i].object == pad then
      polled = queued[i].activate == true
    end
  end
  return polled
end

-- Where the game still holds the claim: words, or nil where it holds it no more.
local function Holding(claim)
  if claim.kind == "pad" then
    return PadPolled(claim.object) and "the pad of " .. claim.label or nil
  elseif claim.kind == "group" then
    local where = GroupOnStrip(claim.object)
    return where and "the buttons of " .. claim.label .. (where == "on the strip" and "" or ", " .. where) or nil
  end
  if claim.given then
    return nil
  end
  return "a layer of " .. claim.label
end

local function Claim(kind, label, object)
  serial = serial + 1
  local claim = { kind = kind, label = label, object = object, given = false }
  claims[serial] = claim
  return serial
end

local function Given(at)
  local claim = claims[at]
  claim.given = true
  if Holding(claim) == nil then
    claims[at] = nil
  end
end

function Input.Mark()
  return serial
end

function Input.Held(mark)
  local held = {}
  for at, claim in pairs(claims) do
    local words = at > mark and Holding(claim)
    if words then
      held[#held + 1] = words
    elseif claim.given then
      claims[at] = nil
    end
  end
  table.sort(held)
  return held
end

-- The add-on's Back taken off the strip under it, said once for each group of buttons: the strip drops the older of two
-- buttons on one keybind (zo_keybindstrip.lua:322-344) and does not bring it back. No cover should let it happen; the
-- line names whose group came, by its first button but Back whose name is a text (a function of the game's may need a
-- row to name). Not heard: a button the strip swaps as it asks a group's names again (UpdateKeybindButton, :487-488).
local BACK = "UI_SHORTCUT_NEGATIVE"

local function First(taker)
  local group = taker.keybindButtonGroupDescriptor or {}
  for i = 1, #group do
    if type(group[i].name) == "string" and group[i].keybind ~= BACK then
      return group[i].name
    end
  end
  return "none named, of " .. #group
end

local function AfterDuplicate(_, _, taker, state)
  if state or (taker.keybind ~= BACK and taker.gamepadPreferredKeybind ~= BACK) then
    return
  end
  for _, claim in pairs(claims) do
    if claim.kind == "group" and not claim.lost and KEYBIND_STRIP.keybindGroups[claim.object] then
      for i = 1, #claim.object do
        if claim.object[i].keybind == BACK and claim.object[i] ~= taker then
          claim.lost = true
          Log.Add("ui U31", "the Back of %s was taken off the strip by another group's, whose first button is \"%s\"", claim.label,
            First(taker))
        end
      end
    end
  end
end

Events.Hook(KEYBIND_STRIP, "HandleDuplicateAddKeybind", "the strip: a button taken by another", AfterDuplicate)

Input.BUTTONS = {
  primary = "UI_SHORTCUT_PRIMARY", secondary = "UI_SHORTCUT_SECONDARY", tertiary = "UI_SHORTCUT_TERTIARY",
  quaternary = "UI_SHORTCUT_QUATERNARY", quinary = "UI_SHORTCUT_QUINARY",
  ["left stick"] = "UI_SHORTCUT_LEFT_STICK", ["right stick"] = "UI_SHORTCUT_RIGHT_STICK",
  back = "UI_SHORTCUT_NEGATIVE",
  ["left shoulder"] = "UI_SHORTCUT_LEFT_SHOULDER", ["right shoulder"] = "UI_SHORTCUT_RIGHT_SHOULDER",
  ["left trigger"] = "UI_SHORTCUT_LEFT_TRIGGER", ["right trigger"] = "UI_SHORTCUT_RIGHT_TRIGGER",
  -- D-pad Left as a button of the strip, as the game's own zone story screen has it
  -- (worldmapzonestory_gamepad.lua:214; the binding hands the press to the strip: ingame/globals/bindings.xml:664).
  ["d-pad left"] = "UI_SHORTCUT_INPUT_LEFT",
}

-- Where each button stands on the strip, left to right: one order on every page (James, 2026-12-11 21:35: "The order
-- of the buttons on that page is not the same as the order of the buttons on other pages, so please make it
-- consistent", and his lists: X, Back, Square, its hold, Triangle, its hold, D-pad Left, L3, R3). The game orders a
-- gamepad strip by its own table of keybinds (zo_keybindstrip.lua:1010-1045), which puts Square's hold after
-- Triangle and has no place for the D-pad (it comes first); a descriptor's gamepadOrder outranks that table (:1032).
-- The game's own Back (BackLeaves) stands at 2 by that table.
Input.ORDER = { primary = 1, back = 2, secondary = 3, quaternary = 4, tertiary = 5, quinary = 6, ["d-pad left"] = 7,
  ["left stick"] = 8, ["right stick"] = 9 }

local function Descriptor(label, spec)
  local keybind = Input.BUTTONS[spec.button]
  if not keybind then
    error("Input.Buttons: \"" .. tostring(spec.button) .. "\" is no button of Input.BUTTONS", 3)
  end
  local descriptor = {
    keybind = keybind,
    gamepadOrder = not spec.among and Input.ORDER[spec.button] or nil,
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
  if spec.enabled then
    local enabled = Guard.Wrap(label .. " button's enabling, " .. spec.button, spec.enabled)
    descriptor.enabled = function()
      return enabled() == true
    end
  end
  return descriptor
end

-- Whether the strip's button on the descriptor's keybind is that descriptor's now.
local function OnStrip(descriptor)
  local held = KEYBIND_STRIP.keybinds[descriptor.keybind]
  return held ~= nil and (held == descriptor or held.keybindButtonDescriptor == descriptor)
end

function Input.Buttons(label, specs, layer)
  local group = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
  for i = 1, #specs do
    group[i] = Descriptor(label, specs[i])
  end
  KEYBIND_STRIP:AddKeybindButtonGroup(group, layer)
  local live, at = true, Claim("group", label, group)
  local function Undo()
    if live then
      live = false
      KEYBIND_STRIP:RemoveKeybindButtonGroup(group, layer)
      Given(at)
    end
  end
  local function Refresh()
    if live then
      KEYBIND_STRIP:UpdateKeybindButtonGroup(group, layer)
    end
  end
  return Undo, Refresh
end

function Input.Join(group, label, spec)
  local descriptor = Descriptor(label, spec)
  group[#group + 1] = descriptor
  return function()
    return OnStrip(descriptor)
  end
end

local placed = {}               -- by group of the game's, by keybind: what refreshes the button put there (Input.Share)

-- A field of a descriptor as the strip reads it (GetValueFromRawOrFunction, zo_keybindstrip.lua:242-253): the
-- descriptor's own, else its group's; a function is asked with the descriptor and its group.
local function Theirs(own, key, descriptor)
  local group = descriptor.keybindButtonGroupDescriptor
  local value = own
  if value == nil and group then
    value = group[key]
  end
  if type(value) == "function" then
    return value(descriptor, group)
  end
  return value
end

-- A button of the game's made to double as the add-on's `mine`: each field the strip reads answers as the game's
-- own wherever the game's button is in sight, and as mine's elsewhere.
local function Double(descriptor, mine)
  local name, visible, enabled, callback = descriptor.name, descriptor.visible, descriptor.enabled, descriptor.callback
  local alignment = descriptor.alignment
  local function Game()
    return visible == nil or Theirs(visible, "visible", descriptor) == true
  end
  descriptor.name = function()
    if Game() then
      return Theirs(name, "name", descriptor)
    end
    return Theirs(mine.name, "name", mine)
  end
  descriptor.visible = function()
    return Game() or mine.visible == nil or mine.visible()
  end
  if enabled ~= nil then
    descriptor.enabled = function()
      if Game() then
        return Theirs(enabled, "enabled", descriptor)
      end
      return true
    end
  end
  descriptor.callback = function(...)
    if Game() then
      return callback(...)
    end
    return mine.callback()
  end
  descriptor.alignment = function()
    if Game() then
      return Theirs(alignment, "alignment", descriptor)
    end
    return KEYBIND_STRIP_ALIGN_LEFT
  end
end

function Input.Share(group, label, spec)
  local keybind = Input.BUTTONS[spec.button]
  placed[group] = placed[group] or {}
  if placed[group][keybind] then
    return placed[group][keybind]
  end
  local mine = Descriptor(label, spec)
  mine.gamepadOrder = nil
  local descriptor = nil
  for i = 1, #group do
    if group[i].keybind == keybind then
      descriptor = group[i]
    end
  end
  if descriptor then
    Double(descriptor, mine)
  else
    descriptor = mine
    descriptor.alignment = KEYBIND_STRIP_ALIGN_LEFT
    local on = KEYBIND_STRIP:HasKeybindButtonGroup(group)
    if on then
      KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
    end
    group[#group + 1] = descriptor
    if on then
      KEYBIND_STRIP:AddKeybindButtonGroup(group)
    end
  end
  placed[group][keybind] = function()
    if OnStrip(descriptor) then
      KEYBIND_STRIP:UpdateKeybindButton(descriptor)
    end
  end
  return placed[group][keybind]
end

function Input.BackLeaves(layer)
  -- Read anew each time: the descriptor and its callback are the game's own, made as its UI loaded.
  local group = { alignment = KEYBIND_STRIP_ALIGN_LEFT, KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor() }
  KEYBIND_STRIP:AddKeybindButtonGroup(group, layer)
  local live, at = true, Claim("group", "the game's Back", group)
  return function()
    if live then
      live = false
      KEYBIND_STRIP:RemoveKeybindButtonGroup(group, layer)
      Given(at)
    end
  end
end

function Input.Shown()
  return not ZO_KeybindStripControl:IsHidden()
end

function Input.Taken(button)
  local keybind = Input.BUTTONS[button]
  local preferred = KEYBIND_STRIP.keybindsByGamepadPreferredKeybind
  return KEYBIND_STRIP.keybinds[keybind] ~= nil or (type(preferred) == "table" and preferred[keybind] ~= nil)
end

function Input.Layers()
  return KEYBIND_STRIP:GetTopKeybindStateIndex() - 1
end

function Input.Clear(lone)
  local off = {}
  for _, group in pairs(KEYBIND_STRIP.keybindGroups) do
    off[#off + 1] = group
  end
  for i = 1, #off do
    KEYBIND_STRIP:RemoveKeybindButtonGroup(off[i])
  end
  local held = lone and KEYBIND_STRIP.keybinds[lone.keybind]
  local single = held and held.keybindButtonDescriptor == lone and lone or nil
  if single then
    KEYBIND_STRIP:RemoveKeybindButton(single)
  end
  return function()
    for i = 1, #off do
      if not KEYBIND_STRIP:HasKeybindButtonGroup(off[i]) then
        KEYBIND_STRIP:AddKeybindButtonGroup(off[i])
      end
    end
    if single and not KEYBIND_STRIP:HasKeybindButton(single) then
      KEYBIND_STRIP:AddKeybindButton(single)
    end
  end
end

function Input.Layer()
  local layer = KEYBIND_STRIP:PushKeybindGroupState()
  local live, at = true, Claim("layer", "the add-on's", layer)
  return layer, function()
    if live then
      live = false
      KEYBIND_STRIP:PopKeybindGroupState()
      Given(at)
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
  local live, at = true, Claim("pad", label, pad)
  return function()
    if live then
      live = false
      DIRECTIONAL_INPUT:Deactivate(pad)
      Given(at)
    end
  end
end

GM.Input = Input
