-- Filters: the row of a view's filters above the table: ticks, choices, sets and the search box. It keeps each
-- filter's value, words the row, and tells each change once; what a value means is the view's reading's.
--
--   Filters.New({ screen = name })   the filter row of the screen control of that name (its Filters child)
--   filters:Show(list, values)       the filters a view declared (Views.Declare) with the values chosen so
--                                    far, by id; a filter with none takes its default. Returns what gives back
--                                    what the row took (the box's handlers, the keyboard)
--   filters:Value(id)                a tick: true or false; a choice: the id of its option; a set: the ids of the
--                                    options left out (Filters.LeftOut reads it); words: the text; a panel's: its
--                                    text ("" for none)
--   filters:Set(id, value)           sets a filter's value as a press would, told to no one (the caller asks
--                                    once): the row drawn again, the box's text where it is the words
--   filters:Values()                 every value by id: one table, kept by the row and changed in place
--   filters:Count()                  how many filters the row holds
--   filters:Focus(on)                the cursor is on the row, or has left it (an open list closes)
--   filters:Under()                  the declaration of the filter the cursor is on; nil off the row
--   filters:Side(n)                  the cursor to the next filter, right or left (an open list closes). True
--                                    where it moved
--   filters:Tick(id)                 toggles the tick of that id, told as a press on it is (the view's stick:
--                                    ui/Page.lua). False where the row holds no such tick
--   filters:Press()                  on a tick: toggles it. On a choice or a set: opens its list. In a choice's
--                                    list: picks the option under the cursor and closes the list, the box then
--                                    showing the pick; in a set's: leaves the option under the cursor out or puts
--                                    it back. On the search box: opens the keyboard on it
--   Filters.LeftOut(value, id)       whether a set's value leaves the option of that id out (no garbage)
--   Filters.LABELS, Filters.LINES    the places of the row, and the lines of a set's list
--   filters:Reset()                  the right stick's click: every filter back to its default but one declared to
--                                    stay (Views: stays), and the box emptied, told to no one (the caller asks
--                                    once). True where anything changed
--   filters:Resets()                 whether Reset would change anything now
--   filters:Searches()               whether the row holds a search box
--   filters:Search(typing)           the cursor to the search box; with `typing`, the keyboard open on it (else
--                                    a press there opens it). False where the row has no box
--   filters:Listing()                whether a set's list is open
--   filters:Vertical(n)              in an open list: the cursor down, or up for n below 0; up from the first
--                                    option closes the list. True where something moved; false with no list
--   filters:Picked()                 in an open list: whether the option under the cursor is left out
--   filters:Choosing()               whether the open list is a choice's (a press picks one and closes it)
--   filters:Close()                  closes an open list. True where one was open
--   filters:Listed(fn)               fn(open) as a list opens and closes
--   filters:Said()                   every filter's choice in a few words, for the log ("Deals on, Seen Any,
--                                    Category without Motifs + Other, Search 4 letters")
--   filters:Heard(fn)                fn(id, value, off) once for each change; off is the id of a tick alone that
--                                    the change turned off (Views: alone), nil for none
--   filters:Counted(id, text)        a count drawn after a tick's label or a choice's option: "Sales (3)",
--                                    "Last 7 Days (12 of 40)" for the text "3" or "12 of 40"; nil takes it off
--   filters:Uncounted()              takes every count off (a new reading is asked)
--
-- Two kinds stand beside the row's own: a panel's filter (kind "panel") is kept, reset and handed on as any is, and
-- drawn nowhere on the row, a panel of the view's setting it (filters:Set); an opener (kind "open") is drawn as a
-- dropdown is, its label and words(values) after it, and a press on it runs its open(): it holds no value.
-- A tick is drawn by its short words where it declares them (the Market's "Fast" for Fast Sellers), so the row has
-- room; the log (Said) and every sentence name it by its label. While a tick declared alone is on, every other
-- filter, the search included, is drawn at ASIDE's alpha, its value as it was (Views: alone); turning one alone tick
-- on turns another off, and words typed turn it off.
-- A choice declared with no label is drawn as its option alone ("All Categories"); with one, as "Seen: 1d". The
-- filter the cursor is on is boxed (ui/FocusBox.lua: the row's Box round its label; round the box typed in and
-- its mark, for the search). The search is the game's own shape: no label, its word as the box's grey hint, the
-- search mark at its right. The first box of a showing
-- writes one line for the export (FocusBox.Said).
-- A choice is a dropdown (James: "when I choose a selection, that's the selection that's displayed on the
-- dropdown"): its box shows the option chosen beside the game's down arrow, a press opens the list of its options
-- with the cursor on that one, a press picks and closes, Back closes with nothing changed, as the game's
-- ZO_ComboBox_Gamepad does. Its list, like a set's, is the add-on's own control (Screen.xml's List) in the game's
-- dropdown's look, not the game's dropdown, which builds its closures on the caller's stack.
-- The words are told only where they differ from the words last told, and a search runs once a search, not once a
-- letter (James, backlog item 8: wait for a pause of 1 s): a change of the text is told PAUSE_MS after the last one;
-- at once when the box is left, or when one change adds or takes off JUMP letters or more (James: "a
-- multi-character jump means search now"), as the PlayStation's keyboard hands the whole text over in one change
-- as it closes, where a key typed adds or takes off one. The text alone tells which: no platform call. A wait still pending as the row is given back (the page hidden) is dropped, told to no one.
-- The box shows its text from the start whenever it is not typed in, however the text came (set by the page, as the
-- lookup's item name, or typed and the keyboard closed): the engine leaves an edit box's cursor at the end of a text
-- and draws the stretch that keeps the cursor in sight, so a text wider than the box showed its tail (his console,
-- 2026-12-16: "used Necklace" for Exemplary Infused Necklace), which the game's own keyboard search mends the same
-- way (tradinghousenamesearchautocomplete_keyboard.lua:102-104). While it is typed in, the cursor is the game's.
local GM = GuildMarket
local Guard = GM.Guard
local Controls = GM.Controls
local Events = GM.Events
local FocusBox = GM.FocusBox

local Filters = {}
Filters.__index = Filters

Filters.LABELS = 8              -- the places of the row (Screen.xml's F1..F8)
Filters.LINES = 14              -- the lines of a set's list (Screen.xml's List, O1..O14): the Market's 14
                                -- categories, 632 px under the filter row, which stands 74 px from the screen's top
local LABELS, LINES = Filters.LABELS, Filters.LINES
local COMMA = string.byte(",")
local find, byte = string.find, string.byte
local LINE, PAD = 44, 8         -- a list's line (Screen.xml's O1..O14: 40 high, 4 apart) and its edge
local BOX_GAP, ROW_EDGE = 10, 10   -- the search box from its mark, and the mark from the row's right edge
-- The search box's width, the same on every page: shorter than the game's own (ZO_GamepadInteractiveFilterSearch's
-- Search, 262 wide: libraries/zo_sortfilterlist/gamepad/zo_interactivesortfilterlist_gamepad.xml:59) so the
-- Market's row holds one more tick (James: "You can potentially make the search box a little bit shorter too").
-- Derived from that row at its longest with a further tick "Shopping List (12)": 68 letters, and 262 of gaps,
-- arrows and its left edge. His console drew "Deals" 41 wide in the row's font (8.2 a letter: console.log:64049);
-- at 10 a letter, room for capitals and digits wider than those, the row ends at 942, the box after a gap of 28,
-- and the box's right end at 1183 (the row's 1230 less the mark and its edges) leaves 213: 210.
Filters.SEARCH_WIDTH = 210
local OUT = "|cFF6060Not "      -- an option left out: the old add-on's red "Not <name>"
-- An open list's options as the game's own dropdown draws them (libraries/zo_combobox/gamepad/zo_combobox_gamepad.lua:
-- 1-2, 26-29): the one under the cursor larger and in the selected colour, the rest in the disabled grey.
local FONT, CURSOR_FONT = "ZoFontGamepad27", "ZoFontGamepad36"
local ARROW, BESIDE = 24, 4     -- a dropdown's down arrow at its label's right (Screen.xml's F1Arrow..F8Arrow)
-- A filter set aside while a tick alone is on: dimmer than the off tick's grey alone says, so a tick left on reads
-- as kept and not applied; the table's own alpha for rows not yet final (ui/TableDraw.lua's DIM).
local ASIDE = 0.55
local PAUSE_MS = 1000           -- the search's pause after the last letter: James's 1 s (backlog item 8)
local JUMP = 2                  -- letters one change moves at least to be told at once: a key moves one
local Told                      -- (below: the words in the box told)

function Filters.New(options)
  local row = Controls.Named(options.screen):GetNamedChild("Filters")
  local self = setmetatable({ row = row, labels = {}, edit = row:GetNamedChild("Words"), mark = row:GetNamedChild("Box"),
    icon = row:GetNamedChild("WordsIcon"),
    list = {}, all = {}, count = 0, values = {}, at = 1, focused = false, marked = nil, heard = nil, counts = {},
    counted = 0, box = row:GetNamedChild("List"), lines = {}, open = nil, pick = 1, listed = nil, told = false,
    arrows = {}, under = {}, words = nil, typed = "" }, Filters)
  -- The search's pause: one timer, begun again at each letter (Events.Timer makes nothing at a start)
  self.wait, self.unwait = Events.Timer("the search box's pause", function() Told(self) end)
  for i = 1, LABELS do
    self.labels[i] = row:GetNamedChild("F" .. i)
    self.arrows[i] = row:GetNamedChild("F" .. i .. "Arrow")
  end
  for i = 1, LINES do
    self.lines[i] = self.box:GetNamedChild("O" .. i)
  end
  return self
end

local function Default(filter)
  if filter.default ~= nil then
    return filter.default
  end
  if filter.kind == "tick" then
    return false
  elseif filter.kind == "choice" then
    return filter.options[1].id
  end
  return ""             -- a set with nothing left out; no words; a panel's with nothing set
end

-- How many options a set's value leaves out.
local function LeftOut(filter, value)
  local n = 0
  for i = 1, #filter.options do
    if Filters.LeftOut(value, filter.options[i].id) then
      n = n + 1
    end
  end
  return n
end

-- A set's value in the row: "All", or how many options are left out, "-2" (James: "category could say just -2 or
-- -1"); its list and the log name them.
local function SetWords(filter, value)
  local n = LeftOut(filter, value)
  return n == 0 and "All" or "-" .. n
end

local function OptionLabel(filter, id)
  for i = 1, #filter.options do
    if filter.options[i].id == id then
      return filter.options[i].label
    end
  end
  return ""
end

-- Whether a tick alone is on: every other filter, the search included, is set aside.
local function Alone(self)
  for i = 1, self.count do
    local filter = self.list[i]
    if filter.alone and self.values[filter.id] == true then
      return filter.id
    end
  end
  return nil
end

local function Draw(self, i)
  local filter, label = self.list[i], self.labels[i]
  local value = self.values[filter.id]
  local aside = self.alone ~= nil and filter.id ~= self.alone
  label:SetAlpha(aside and ASIDE or 1)
  self.arrows[i]:SetAlpha(aside and ASIDE or 1)
  local count = self.counts[filter.id]
  count = count and " (" .. count .. ")" or ""
  if filter.kind == "tick" then
    label:SetText((filter.short or filter.label) .. count)
    Controls.Color(label, value and "selected" or "dim")
  elseif filter.kind == "choice" then
    local option = OptionLabel(filter, value)
    label:SetText((filter.label and filter.label .. ": " .. option or option) .. count)
    Controls.Color(label, "normal")
  elseif filter.kind == "set" then
    label:SetText(filter.label .. ": " .. SetWords(filter, value) .. count)
    Controls.Color(label, "normal")
  elseif filter.kind == "open" then
    local words = filter.words and filter.words(self.values) or ""
    label:SetText(filter.label .. (words ~= "" and ": " .. words or "") .. count)
    Controls.Color(label, "normal")
  else
    label:SetText("")             -- the search's word is the box's grey hint, its mark the icon at its right
    self.edit:SetAlpha(aside and ASIDE or 1)
    self.icon:SetAlpha(aside and ASIDE or 1)
  end
end

-- The box round the filter the cursor is on (round its label, and the box typed in for the search); none off the
-- row. Placed only where the cursor moved; the first of a showing writes its line.
local function DrawCursor(self)
  local at = self.focused and self.count > 0 and self.at or nil
  if at == self.marked then
    return
  end
  self.marked = at
  if not at then
    self.mark:SetHidden(true)
    return
  end
  local label, kind = self.labels[at], self.list[at].kind
  local words, last = kind == "words", (kind == "choice" or kind == "set" or kind == "open") and self.arrows[at] or label
  FocusBox.Round(self.mark, words and self.edit or label, words and self.icon or last, self.row:GetHeight())
  if not self.told then
    self.told = true
    FocusBox.Said(self.mark, words and self.edit or label, "the filter " .. tostring(self.list[at].label or self.list[at].id))
  end
end

function Filters.LeftOut(value, id)
  local from = 1
  while true do
    local first, last = find(value, id, from, true)
    if not first then
      return false
    end
    if (first == 1 or byte(value, first - 1) == COMMA) and (last == #value or byte(value, last + 1) == COMMA) then
      return true
    end
    from = last + 1
  end
end

-- The open list: each option's line, "Not <name>" where a set leaves it out; the line under the cursor in the
-- game's larger font and selected colour, the rest grey (each set only where it changed). A choice's list opens on
-- the option chosen now, as the game's does: that is its mark.
local function DrawList(self)
  local filter = self.open and self.list[self.open]
  self.box:SetHidden(filter == nil)
  if not filter then
    return
  end
  local value = self.values[filter.id]
  for i = 1, LINES do
    local option, line = filter.options[i], self.lines[i]
    line:SetHidden(option == nil)
    if option and filter.kind == "choice" then
      line:SetText(option.label)
    elseif option then
      line:SetText(Filters.LeftOut(value, option.id) and OUT .. option.label .. "|r" or option.label)
    end
    local under = i == self.pick
    if option and self.under[i] ~= under then
      self.under[i] = under
      line:SetFont(under and CURSOR_FONT or FONT)
      Controls.Color(line, under and "selected" or "dim")
    end
  end
end

local function Listed(self, open)
  if self.listed then
    Guard.Call("a filter's list", self.listed, open)
  end
end

local function Open(self)
  local filter = self.list[self.at]
  self.open, self.pick = self.at, 1
  for i = 1, filter.kind == "choice" and #filter.options or 0 do
    if filter.options[i].id == self.values[filter.id] then
      self.pick = i               -- a choice's list opens on the option chosen now
    end
  end
  self.box:ClearAnchors()
  self.box:SetAnchor(TOPLEFT, self.labels[self.at], BOTTOMLEFT, -PAD, PAD)
  self.box:SetHeight(#filter.options * LINE + 2 * PAD)
  DrawList(self)
  Listed(self, true)
end

-- A set's value with the option of that id left out or put back: nil where that would leave every option out.
local function Toggled(filter, value, id)
  local ids, n = {}, 0
  for i = 1, #filter.options do
    local option = filter.options[i].id
    if (option == id) ~= Filters.LeftOut(value, option) then
      n = n + 1
      ids[n] = option
    end
  end
  if n == #filter.options then
    return nil
  end
  return table.concat(ids, ",")
end

local function Tell(self, id, value, off)
  if self.heard then
    Guard.Call("a filter's change", self.heard, id, value, off)
  end
end

-- Every filter drawn again where a tick alone went on or off: the others are set aside or back.
local function Aside(self)
  local alone = Alone(self)
  if alone ~= self.alone then
    self.alone = alone
    for i = 1, self.count do
      Draw(self, i)
    end
  end
end

-- The tick at i toggled, and told; on, a tick alone turns any other alone tick off.
local function Toggle(self, i)
  local filter = self.list[i]
  local value, off = not self.values[filter.id], nil
  if value and filter.alone then
    for k = 1, self.count do
      local other = self.list[k]
      if k ~= i and other.alone and self.values[other.id] == true then
        self.values[other.id], off = false, other.id
        Draw(self, k)
      end
    end
  end
  self.values[filter.id] = value
  Draw(self, i)
  Aside(self)
  Tell(self, filter.id, value, off)
end

-- The words in the box now, told where they differ from the words last told; a pending wait is over. Words typed
-- while a tick alone is on turn it off, so the search they ask for is shown (Views: alone).
function Told(self)
  self.unwait()
  local text, id = self.edit:GetText() or "", self.words.id
  if text ~= self.values[id] then
    local off = self.alone
    self.values[id] = text
    if off then
      self.values[off] = false
      Aside(self)
    end
    Tell(self, id, text, off)
  end
end

-- The box's cursor to the start of its text, where it is not typed in (the header's rule).
local function FromStart(self)
  if not self.edit:HasFocus() then
    self.edit:SetCursorPosition(0)
  end
end

-- A change of the box's text: told at once where it adds or takes off JUMP letters or more, else once the pause
-- has passed.
local function Changed(self)
  FromStart(self)
  local text = self.edit:GetText() or ""
  local moved = math.abs(#text - #self.typed)
  self.typed = text
  if moved >= JUMP then
    Told(self)
  else
    self.wait(PAUSE_MS)
  end
end

-- A set's value with each option left out whose id, or the id it was split from (its `was`), the value leaves out:
-- a choice kept before a category was split leaves out every part of it. The value itself where nothing changes.
local function Carried(filter, value)
  local ids, n, moved = {}, 0, false
  for i = 1, #filter.options do
    local option = filter.options[i]
    local out = Filters.LeftOut(value, option.id)
    if not out and option.was and Filters.LeftOut(value, option.was) then
      out, moved = true, true
    end
    if out then
      n = n + 1
      ids[n] = option.id
    end
  end
  return moved and n < #filter.options and table.concat(ids, ",") or value
end

-- The values a showing opens with: those chosen so far, else each filter's default; and whether a tick alone is on.
local function Opened(self, values)
  for i = 1, #self.all do
    local filter = self.all[i]
    local value = values and values[filter.id]
    if value == nil then
      value = Default(filter)
    elseif filter.kind == "set" then
      value = Carried(filter, value)
    end
    self.values[filter.id] = value
  end
  self.alone = Alone(self)
end

-- The row's own filters of a view's list (a panel's kept apart), in self.list; the whole list in self.all.
local function Row(self, list)
  for i = #self.list, 1, -1 do
    self.list[i] = nil
  end
  for i = 1, #list do
    if list[i].kind ~= "panel" then
      self.list[#self.list + 1] = list[i]
    end
  end
  self.all = list
  return math.min(#self.list, LABELS)
end

function Filters:Show(list, values)
  self:Close()
  self.count, self.at, self.marked, self.told = Row(self, list), 1, nil, false
  self.mark:SetHidden(true)
  for id in pairs(self.values) do
    self.values[id] = nil
  end
  for id in pairs(self.counts) do
    self.counts[id] = nil
  end
  self.counted = 0
  local words = nil
  Opened(self, values)
  for i = 1, LABELS do
    local filter = i <= self.count and self.list[i] or nil
    local dropdown = filter ~= nil and (filter.kind == "choice" or filter.kind == "set" or filter.kind == "open")
    self.labels[i]:SetHidden(filter == nil)
    self.arrows[i]:SetHidden(not dropdown)          -- a choice or a set: the game's down arrow at its right
    self.arrows[i]:SetWidth(dropdown and ARROW or 0)
    self.arrows[i]:ClearAnchors()
    self.arrows[i]:SetAnchor(LEFT, self.labels[i], RIGHT, dropdown and BESIDE or 0, 0)
    if filter then
      Draw(self, i)
      if filter.kind == "words" then
        words = filter
      end
    end
  end
  self.words = words
  self.edit:SetHidden(words == nil)
  self.icon:SetHidden(words == nil)
  DrawCursor(self)
  if not words then
    return function() end
  end
  -- The game's search (ZO_GamepadInteractiveFilterSearch): the box typed in, of the game's width, then its mark
  -- at its right, 10 between, at the right end of the row whatever room the filters leave (James: "it should be a
  -- box on just the right side of the screen"); both centred on the row's height.
  self.icon:ClearAnchors()
  self.icon:SetAnchor(RIGHT, self.row, RIGHT, -ROW_EDGE, 0)
  self.icon:SetTextureCoords(1, 0, 0, 1)
  Controls.Color(self.icon, "dim")
  self.edit:ClearAnchors()
  self.edit:SetAnchor(RIGHT, self.icon, LEFT, -BOX_GAP, 0)
  self.edit:SetWidth(Filters.SEARCH_WIDTH)
  self.edit:SetDefaultText(words.label)
  self.typed = self.values[words.id]
  self.edit:SetText(self.typed)
  FromStart(self)
  local offChanged = Controls.On(self.edit, "OnTextChanged", "the search box", function()
    Changed(self)
  end)
  local offLost = Controls.On(self.edit, "OnFocusLost", "the search box", function()
    Told(self)
    FromStart(self)
  end)
  return function()
    offChanged()
    offLost()
    self.unwait()
    self.edit:LoseFocus()
  end
end

-- The place of the filter of that id in the row; nil for none.
local function At(self, id)
  for i = 1, self.count do
    if self.list[i].id == id then
      return i
    end
  end
  return nil
end

function Filters:Counted(id, text)
  local at = At(self, id)
  if at and self.counts[id] ~= text then
    self.counted = self.counted + (text and 1 or 0) - (self.counts[id] and 1 or 0)
    self.counts[id] = text
    Draw(self, at)
  end
end

function Filters:Uncounted()
  if self.counted > 0 then
    for i = 1, self.count do
      self:Counted(self.list[i].id, nil)
    end
  end
end

function Filters:Value(id)
  return self.values[id]
end

function Filters:Values()
  return self.values
end

function Filters:Count()
  return self.count
end

function Filters:Heard(fn)
  self.heard = fn
end

-- The value the right stick's click gives a filter: its default, or the value it has where it is declared to stay.
local function Reset(self, filter)
  if filter.stays then
    return self.values[filter.id]
  end
  return Default(filter)
end

function Filters:Resets()
  for i = 1, #self.all do
    local filter = self.all[i]
    if self.values[filter.id] ~= Reset(self, filter) then
      return true
    end
  end
  return false
end

function Filters:Reset()
  self:Close()
  local changed = false
  for i = 1, #self.all do
    local filter = self.all[i]
    local value = Reset(self, filter)
    if self.values[filter.id] ~= value then
      self.values[filter.id] = value
      changed = true
    end
    if filter.kind == "words" then
      -- The value first: the box's own handlers then find the words already told, and tell nothing.
      self.typed = value
      self.edit:SetText(value)
      self.unwait()
      self.edit:LoseFocus()
      FromStart(self)
    end
  end
  for i = 1, self.count do
    Draw(self, i)
  end
  Aside(self)
  return changed
end

function Filters:Set(id, value)
  -- (words set turn a tick alone off, as words typed do: Told)
  local off = self.words and id == self.words.id and value ~= (self.values[id] or "") and self.alone or nil
  self.values[id] = value
  if off then
    self.values[off] = false
  end
  if self.words and id == self.words.id then
    self.typed = value
    self.edit:SetText(value)
    FromStart(self)
  end
  for i = 1, self.count do
    Draw(self, i)            -- (an opener's words may read the value)
  end
  Aside(self)
  return off
end

function Filters:Searches()
  for i = 1, self.count do
    if self.list[i].kind == "words" then
      return true
    end
  end
  return false
end

function Filters:Search(typing)
  for i = 1, self.count do
    if self.list[i].kind == "words" then
      self:Close()
      self.at = i
      DrawCursor(self)
      if typing then
        self.edit:TakeFocus()
      end
      return true
    end
  end
  return false
end

function Filters:Tick(id)
  local at = At(self, id)
  if not at or self.list[at].kind ~= "tick" then
    return false
  end
  Toggle(self, at)
  return true
end

function Filters:Listed(fn)
  self.listed = fn
end

function Filters:Listing()
  return self.open ~= nil
end

function Filters:Close()
  if not self.open then
    return false
  end
  self.open = nil
  DrawList(self)
  Listed(self, false)
  return true
end

function Filters:Vertical(n)
  if not self.open then
    return false
  end
  local to = self.pick + (n > 0 and 1 or -1)
  if to < 1 then
    return self:Close()
  elseif to > #self.list[self.open].options then
    return false
  end
  self.pick = to
  DrawList(self)
  return true
end

function Filters:Picked()
  local filter = self.open and self.list[self.open]
  return filter ~= nil and filter.kind == "set" and Filters.LeftOut(self.values[filter.id], filter.options[self.pick].id)
end

function Filters:Choosing()
  local filter = self.open and self.list[self.open]
  return filter ~= nil and filter.kind == "choice"
end

function Filters:Said()
  local said = {}
  for i = 1, #self.all do
    local filter = self.all[i]
    local value = self.values[filter.id]
    if filter.kind == "open" then
      local words = filter.words and filter.words(self.values) or ""
      said[i] = filter.label .. (words ~= "" and " " .. words or "")
    elseif filter.kind == "panel" then
      said[i] = filter.label .. " " .. (value ~= "" and value or "none")
    elseif filter.kind == "tick" then
      said[i] = filter.label .. (value and " on" or " off")
    elseif filter.kind == "choice" then
      said[i] = (filter.label or filter.id) .. " " .. OptionLabel(filter, value)
    elseif filter.kind == "set" then
      local names = {}
      for k = 1, #filter.options do
        if Filters.LeftOut(value, filter.options[k].id) then
          names[#names + 1] = filter.options[k].label
        end
      end
      said[i] = filter.label .. (names[1] and " without " .. table.concat(names, " + ") or " all")
    else
      said[i] = filter.label .. " " .. #value .. " letters"
    end
  end
  return table.concat(said, ", ")
end

function Filters:Focus(on)
  self.focused = on == true
  if not self.focused then
    self:Close()
  end
  DrawCursor(self)
end

function Filters:Under()
  return self.focused and self.at <= self.count and self.list[self.at] or nil
end

function Filters:Side(n)
  self:Close()
  local to = self.at + (n > 0 and 1 or -1)
  if to < 1 or to > self.count then
    return false
  end
  self.at = to
  DrawCursor(self)
  return true
end

function Filters:Press()
  local filter = self.list[self.at]
  if not filter or self.at > self.count then
    return
  end
  if filter.kind == "words" then
    self.edit:TakeFocus()
    return
  elseif filter.kind == "open" then
    Guard.Call("a filter's opener", filter.open)
    return
  end
  local value = self.values[filter.id]
  if filter.kind == "tick" then
    Toggle(self, self.at)
    return
  elseif not self.open then
    Open(self)
    return
  elseif filter.kind == "set" then
    value = Toggled(filter, value, filter.options[self.pick].id)
    if value == nil then
      return
    end
  else
    self:Close()
    if filter.options[self.pick].id == value then
      return                      -- the option chosen already: the list closes, nothing is told
    end
    value = filter.options[self.pick].id
  end
  self.values[filter.id] = value
  Draw(self, self.at)
  DrawList(self)
  Tell(self, filter.id, value)
end

GM.Filters = Filters
