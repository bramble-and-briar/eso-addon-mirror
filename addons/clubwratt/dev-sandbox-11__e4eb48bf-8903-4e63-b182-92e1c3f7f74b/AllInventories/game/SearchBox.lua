-- SearchBox: the tab's own search box, the game's gamepad header search made again for the tab: the game's template
-- ZO_Gamepad_TextSearch_HeaderEditbox (zo_gamepadparametricscrolllistscreen.xml:20-50) driven by the game's class
-- ZO_TextSearch_Header_Gamepad (zo_textsearch_header_gamepad.lua), as AddSearch makes the Inventory's own
-- (zo_gamepadparametricscrolllistscreen.lua:343-349). The tab gives the control (Tab.lua makes it in the Inventory's
-- header, where the Inventory's own box stands); the box's text is the tab's search text, kept by the box for the
-- UI load as the game keeps its own (textsearchmanager.lua:124-140).
--
--   SearchBox.Make(control, onText)   the box on that control; onText(text) whenever its text changes
--   SearchBox.Show(on)                the box in sight, or out of it
--   SearchBox.Focus(on)               the cursor on the box (lit, as the game lights its own when entered), or off;
--                                     off closes a keyboard open on it
--   SearchBox.Type()                  the keyboard opened on the box (the game's own Select on its search)
--   SearchBox.Text() -> text
--   SearchBox.Shown() -> true while the box is made and in sight
--   SearchBox.Lit() -> true while the cursor is on the box
--   SearchBox.Typing() -> true while the keyboard is open on the box (its edit box has the focus)
--   SearchBox.Header() -> the game's ZO_TextSearch_Header_Gamepad on the box, the object the game's own screens
--                         hold as their textSearchHeaderFocus and headerFocus; nil until the box is made
local AI = AllInventories

local SearchBox = {}

local box, focus = nil, nil

function SearchBox.Make(control, onText)
  box = control
  focus = ZO_TextSearch_Header_Gamepad:New(control, AI.Guard("search text", function(edit)
    onText(edit:GetText())
  end))
end

function SearchBox.Show(on)
  box:SetHidden(not on)
end

function SearchBox.Focus(on)
  if on then
    focus:Activate()
  else
    focus:Deactivate()
  end
end

function SearchBox.Type()
  focus:SetFocused(true)
end

function SearchBox.Text()
  return focus:GetText()
end

function SearchBox.Shown()
  return box ~= nil and not box:IsHidden()
end

function SearchBox.Lit()
  return focus ~= nil and focus:IsActive()
end

function SearchBox.Typing()
  return focus ~= nil and focus:HasFocus()
end

function SearchBox.Header()
  return focus
end

AI.SearchBox = SearchBox
