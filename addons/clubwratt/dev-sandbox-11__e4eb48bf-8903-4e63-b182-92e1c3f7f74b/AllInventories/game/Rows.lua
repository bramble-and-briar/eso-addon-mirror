-- Rows: the tab's list, the game's own vertical list of a gamepad screen, and its buttons on the keybind strip.
-- One list serves every view of the tab; a view fills it anew. The row data the game's list asks for (one table a
-- row, zo_parametricscrolllist.lua:222-240) is kept and written again at the next filling, so a filling makes
-- tables only for rows beyond the most filled before; Rows.Trim lets all but KEEP of them go.
--
--   Rows.Make(control)              the list, on the control the tab gives
--   Rows.Begin()                    the list emptied
--   Rows.Add(text, icon, count, quality, header, item)   a row, numbered from 1 in the order added. icon: a
--                                   texture path or nil; count: nil for none; quality: the game's display quality,
--                                   nil for the plain colour; header: text that opens a section above the row;
--                                   item: true for an item's row (the game's item template), else a menu row,
--                                   whose icon is white on the row the list is on and grey on the others, as
--                                   the Inventory's own categories are (gamepadinventory.lua:1185)
--   Rows.End(select, none)          the list drawn with row `select` selected (1 unless given); `none` is the
--                                   text shown where no row was added
--   Rows.Selected() -> index | nil  the row the list is on
--   Rows.Count() -> rows            the rows of the last End
--   Rows.OnSelected(fn)             fn(index | nil) whenever the list goes to another row, and after each End
--   Rows.Search(header, leave, enter)   the search above the rows: header, the game's ZO_TextSearch_Header_Gamepad
--                                   on its box (lit while the cursor is on it); leave() as Down leaves it, enter() as
--                                   Up on the first row enters it. Both are the d-pad's and the left stick's
--   Rows.Steer(on)                  the d-pad and the left stick over the rows and the search, from the tab's entering
--                                   (true) to its leaving (false)
--   Rows.Activate(); Rows.Deactivate()   the cursor on the rows (the list drawn active, moved by the d-pad), or off
--                                   them (on the search)
--   Rows.Trim()
--   Rows.Group(buttons, back, plain) -> group   buttons: { { key = "PRIMARY", name = text or fn, press = fn,
--                                   visible = fn or nil, ethereal = true for a button with no place on the strip,
--                                   up = true for press(up) at the key's going down (false) and coming up (true)
--                                   }, ... }; back: a function for a Back of the tab's own, nil for the game's own
--                                   Back button, which closes the Inventory. A group carries the triggers, which
--                                   jump from section to section as in the game's lists, unless `plain`
--   Rows.Show(group)                the group on the strip, in place of the one shown (nil: none)
--   Rows.Refresh()                  the shown group's names asked again
local AI = AllInventories

local Rows = {}

-- Row data kept across the Inventory's closings: the size of a long category, so only ALL ITEMS on a large account
-- makes tables again at its next filling. A named parameter, not a measurement.
Rows.KEEP = 300

local MENU, ITEM = "ZO_GamepadItemEntryTemplate", "ZO_GamepadItemSubEntryTemplate"

local list, entries, count, filling, onSelected, shown = nil, {}, 0, false, nil, nil

-- The d-pad and the left stick over the rows and the search above them: one poll for both, made as the game makes
-- its own for a screen with a search in its header (zo_gamepadparametricscrolllistscreen.lua:404-411), its list's own
-- poll off (:115-122). So a held direction is one hold across the two: Down's first move leaves the search, the same
-- hold goes on down the rows at the controller's repeat, and Up held from a lower row climbs into the search
-- (:499-514). The poll is the game's own function on this table, called by the game's directional input each frame
-- (zo_directionalinput.lua:152-176), so the d-pad's private IsKeyDown runs under no function of the add-on's
-- (console-facts, "Directional input"); the add-on's leave and enter are called only on a move, after the poll.
-- _currentList is the list while the cursor is on it and nil while it is on the search, as the game's own
-- deactivated list is left alone there: Up on the search moves no row (Jump to Search enters it from any row).
local steer = {}

local function Told(index)
  if onSelected and not filling then
    onSelected(index)
  end
end

function Rows.Make(control)
  -- As the game's own screens make a list (zo_gamepadparametricscrolllistscreen.lua:704-712).
  list = ZO_GamepadVerticalItemParametricScrollList:New(control)
  list:SetAlignToScreenCenter(true)
  for _, template in ipairs({ MENU, ITEM }) do
    list:AddDataTemplate(template, ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
    list:AddDataTemplateWithHeader(template, ZO_SharedGamepadEntry_OnSetup,
      ZO_GamepadMenuEntryTemplateParametricListFunction, nil, "ZO_GamepadMenuEntryHeaderTemplate")
  end
  list:SetOnTargetDataChangedCallback(AI.Guard("row selected", function(_, _, _, _, index)
    Told(index)
  end))
  list:SetDirectionalInputEnabled(false)
  steer.UpdateDirectionalInput = ZO_Gamepad_ParametricList_Screen.UpdateDirectionalInput
  steer.movementController = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
end

function Rows.OnSelected(fn)
  onSelected = fn
end

function Rows.Search(header, leave, enter)
  steer.headerFocus = header
  steer.RequestLeaveHeader = AI.Guard("search leave", leave)
  steer.RequestEnterHeader = AI.Guard("search enter", enter)
end

function Rows.Steer(on)
  if on and not DIRECTIONAL_INPUT:IsListening(steer) then
    DIRECTIONAL_INPUT:Activate(steer, list.control)
  elseif not on and DIRECTIONAL_INPUT:IsListening(steer) then
    DIRECTIONAL_INPUT:Deactivate(steer)
  end
end

function Rows.Count()
  return count
end

function Rows.Begin()
  filling, count = true, 0
  list:Clear()
end

function Rows.Add(text, icon, stack, quality, header, item)
  count = count + 1
  local entry = entries[count]
  if not entry then
    entry = ZO_GamepadEntryData:New(text)
    entries[count] = entry
  end
  entry:SetText(text)
  entry:ClearIcons()
  entry.numIcons = 0
  entry:AddIcon(icon)
  entry:SetStackCount(stack)
  entry:SetHeader(header)
  entry:SetFontScaleOnSelection(not item)
  entry:SetIconTintOnSelection(not item)
  if quality then
    entry:SetNameColors(entry:GetColorsBasedOnQuality(quality))
  else
    entry:SetNameColors(nil, nil)
  end
  list:AddEntry((item and ITEM or MENU) .. (header and "WithHeader" or ""), entry)
end

function Rows.End(select, none)
  list:SetNoItemText(none or "")
  list:SetDefaultSelectedIndex(select or 1)
  list:CommitWithoutReselect()
  filling = false
  Told(Rows.Selected())
end

function Rows.Selected()
  if count > 0 then
    return list:GetTargetIndex()
  end
end

function Rows.Activate()
  list:Activate()
  steer._currentList = list
end

function Rows.Deactivate()
  list:Deactivate()
  steer._currentList = nil
end

function Rows.Trim()
  for i = #entries, Rows.KEEP + 1, -1 do
    entries[i] = nil
  end
end

function Rows.Group(buttons, back, plain)
  local group = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
  for i = 1, #buttons do
    local b = buttons[i]
    group[i] = { keybind = "UI_SHORTCUT_" .. b.key, name = b.name, visible = b.visible, ethereal = b.ethereal,
      handlesKeyUp = b.up, callback = AI.Guard("button " .. b.key, b.press) }
  end
  if not plain then
    ZO_Gamepad_AddListTriggerKeybindDescriptors(group, list)
  end
  if back then
    ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(group, GAME_NAVIGATION_TYPE_BUTTON,
      AI.Guard("button back", back))
  else
    group[#group + 1] = KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor()
  end
  return group
end

function Rows.Show(group)
  if shown == group then
    return
  end
  if shown then
    KEYBIND_STRIP:RemoveKeybindButtonGroup(shown)
  end
  shown = group
  if group then
    KEYBIND_STRIP:AddKeybindButtonGroup(group)
  end
end

function Rows.Refresh()
  if shown then
    KEYBIND_STRIP:UpdateKeybindButtonGroup(shown)
  end
end

AI.Rows = Rows
