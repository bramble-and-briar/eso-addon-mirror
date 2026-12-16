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
--   Rows.OnSelected(fn)             fn(index | nil) whenever the list goes to another row, and after each End
--   Rows.Activate(); Rows.Deactivate()   the list takes the d-pad, or lets it go
--   Rows.Trim()
--   Rows.Group(buttons, back) -> group   buttons: { { key = "PRIMARY", name = text or fn, press = fn,
--                                   visible = fn or nil }, ... }; back: a function for a Back of the tab's own,
--                                   nil for the game's own Back button, which closes the Inventory. Every group
--                                   carries the triggers, which jump from section to section as in the game's lists
--   Rows.Show(group)                the group on the strip, in place of the one shown (nil: none)
--   Rows.Refresh()                  the shown group's names asked again
local AI = AllInventories

local Rows = {}

-- Row data kept across the Inventory's closings: the size of a long category, so only ALL ITEMS on a large account
-- makes tables again at its next filling. A named parameter, not a measurement.
Rows.KEEP = 300

local MENU, ITEM = "ZO_GamepadItemEntryTemplate", "ZO_GamepadItemSubEntryTemplate"

local list, entries, count, filling, onSelected, shown = nil, {}, 0, false, nil, nil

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
end

function Rows.OnSelected(fn)
  onSelected = fn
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
end

function Rows.Deactivate()
  list:Deactivate()
end

function Rows.Trim()
  for i = #entries, Rows.KEEP + 1, -1 do
    entries[i] = nil
  end
end

function Rows.Group(buttons, back)
  local group = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
  for i = 1, #buttons do
    local b = buttons[i]
    group[i] = { keybind = "UI_SHORTCUT_" .. b.key, name = b.name, visible = b.visible,
      callback = AI.Guard("button " .. b.key, b.press) }
  end
  ZO_Gamepad_AddListTriggerKeybindDescriptors(group, list)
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
