-- Filters: the row of a view's filters above the table: ticks, choices and the search box. It keeps each
-- filter's value, words the row, and tells each change once; what a value means is the view's reading's.
--
--   Filters.New({ screen = name })   the filter row of the screen control of that name (its Filters child)
--   filters:Show(list, values)       the filters a view declared (Views.Declare) with the values chosen so
--                                    far, by id; a filter with none takes its default. Returns what gives back
--                                    what the row took (the box's handlers, the keyboard)
--   filters:Value(id)                a tick: true or false; a choice: the id of its option; words: the text
--   filters:Values()                 every value by id: one table, kept by the row and changed in place
--   filters:Count()                  how many filters the row holds
--   filters:Focus(on)                the cursor is on the row, or has left it
--   filters:Side(n)                  the cursor to the next filter, right or left. True where it moved
--   filters:Press()                  on a tick: toggles it. On a choice: steps to its next option, round to the
--                                    first. On the search box: opens the keyboard on it
--   filters:Heard(fn)                fn(id, value) once for each change
--   filters:Counted(id, text)        a count drawn after a tick's label or a choice's option: "Sales (3)",
--                                    "Last 7 Days (12 of 40)" for the text "3" or "12 of 40"; nil takes it off
--   filters:Uncounted()              takes every count off (a new reading is asked)
--
-- A choice declared with no label is drawn as its option alone ("All Categories"); with one, as "Seen: 1d".
-- A choice is stepped by presses, not opened as a list: the game's own dropdown builds its closures on the
-- caller's stack. The words are told when the box is left or its text changes, whichever the console's
-- keyboard gives, and only where they differ from the words last told.
local GM = GuildMarket
local Guard = GM.Guard
local Controls = GM.Controls

local Filters = {}
Filters.__index = Filters

local LABELS = 8

function Filters.New(options)
  local row = Controls.Named(options.screen):GetNamedChild("Filters")
  local self = setmetatable({ row = row, labels = {}, edit = row:GetNamedChild("Words"),
    cursor = row:GetNamedChild("Cursor"), list = {}, count = 0, values = {}, at = 1, focused = false,
    heard = nil, counts = {}, counted = 0 }, Filters)
  for i = 1, LABELS do
    self.labels[i] = row:GetNamedChild("F" .. i)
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
  return ""
end

local function OptionLabel(filter, id)
  for i = 1, #filter.options do
    if filter.options[i].id == id then
      return filter.options[i].label
    end
  end
  return ""
end

local function Draw(self, i)
  local filter, label = self.list[i], self.labels[i]
  local value = self.values[filter.id]
  local count = self.counts[filter.id]
  count = count and " (" .. count .. ")" or ""
  if filter.kind == "tick" then
    label:SetText(filter.label .. count)
    Controls.Color(label, value and "selected" or "dim")
  elseif filter.kind == "choice" then
    local option = OptionLabel(filter, value)
    label:SetText((filter.label and filter.label .. ": " .. option or option) .. count)
    Controls.Color(label, "normal")
  else
    label:SetText(filter.label .. ":")
    Controls.Color(label, "normal")
  end
end

local function DrawCursor(self)
  local on = self.focused and self.count > 0
  self.cursor:SetHidden(not on)
  if on then
    self.cursor:ClearAnchors()
    self.cursor:SetAnchorFill(self.labels[self.at])
  end
end

local function Tell(self, id, value)
  if self.heard then
    Guard.Call("a filter's change", self.heard, id, value)
  end
end

-- The words in the box now, told where they differ from the words last told.
local function Commit(self, filter)
  local text = self.edit:GetText() or ""
  if text ~= self.values[filter.id] then
    self.values[filter.id] = text
    Tell(self, filter.id, text)
  end
end

function Filters:Show(list, values)
  self.list, self.count, self.at = list, math.min(#list, LABELS), 1
  for id in pairs(self.values) do
    self.values[id] = nil
  end
  for id in pairs(self.counts) do
    self.counts[id] = nil
  end
  self.counted = 0
  local words = nil
  for i = 1, LABELS do
    local filter = i <= self.count and list[i] or nil
    self.labels[i]:SetHidden(filter == nil)
    if filter then
      local value = values and values[filter.id]
      if value == nil then
        value = Default(filter)
      end
      self.values[filter.id] = value
      Draw(self, i)
      if filter.kind == "words" then
        words = filter
      end
    end
  end
  self.edit:SetHidden(words == nil)
  DrawCursor(self)
  if not words then
    return function() end
  end
  self.edit:SetText(self.values[words.id])
  local offChanged = Controls.On(self.edit, "OnTextChanged", "the search box", function()
    Commit(self, words)
  end)
  local offLost = Controls.On(self.edit, "OnFocusLost", "the search box", function()
    Commit(self, words)
  end)
  return function()
    offChanged()
    offLost()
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

function Filters:Focus(on)
  self.focused = on == true
  DrawCursor(self)
end

function Filters:Side(n)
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
  end
  local value = self.values[filter.id]
  if filter.kind == "tick" then
    value = not value
  else
    local next = 1
    for i = 1, #filter.options do
      if filter.options[i].id == value then
        next = i % #filter.options + 1
      end
    end
    value = filter.options[next].id
  end
  self.values[filter.id] = value
  Draw(self, self.at)
  Tell(self, filter.id, value)
end

GM.Filters = Filters
