-- Choices: every choice the player makes on a screen (the tab, a sort, a tick, an option), kept by name so
-- that a new column or a new filter never moves an older choice.
--
--   Choices.Bind(saved)             hands over the saved table (the `choices` part of the saved tree, given by
--                                   whoever owns that tree, once it is loaded). Choices made before then are
--                                   carried into it
--   Choices.Get(screen, name, default)   the choice, or default where none was made
--   Choices.Set(screen, name, value)     keeps it at once; nil takes it back
--
-- screen is a place's name ("market") or a part's ("shell"); value is text, a number or a boolean. A text is
-- kept to TEXT_MOST bytes, cut at a whole character (Text.Cut), as it is set and as the saved choices are bound.
-- Until a table is bound the choices live for the session only.
local GM = GuildMarket
local Text = GM.Text

local Choices = {}

-- The most bytes of a text choice: what the Market's search box, the longest text a player gives here, can make:
-- 60 characters (its maxInputCharacters, ui/Screen.xml) of at most 4 bytes each in UTF-8; 480 as the saved file
-- writes them at most, under Text.LONGEST. The code's own texts (a tab, a sort, the ids of a set left out: under 100
-- bytes with every category but one) are shorter.
local TEXT_MOST = 240

local kept = {}

-- A choice's value as it is kept.
local function Kept(value)
  if type(value) == "string" then
    return Text.Cut(value, TEXT_MOST)
  end
  return value
end

function Choices.Bind(saved)
  if type(saved) ~= "table" then
    error("Choices.Bind takes the saved table of choices", 2)
  end
  for _, names in pairs(saved) do
    if type(names) == "table" then
      for name, value in pairs(names) do
        names[name] = Kept(value)
      end
    end
  end
  for screen, names in pairs(kept) do
    local into = saved[screen]
    if type(into) ~= "table" then
      into = {}
      saved[screen] = into
    end
    for name, value in pairs(names) do
      into[name] = value
    end
  end
  kept = saved
end

function Choices.Get(screen, name, default)
  local names = kept[screen]
  if type(names) ~= "table" or names[name] == nil then
    return default
  end
  return names[name]
end

function Choices.Set(screen, name, value)
  local names = kept[screen]
  if type(names) ~= "table" then
    names = {}
    kept[screen] = names
  end
  names[name] = Kept(value)
end

GM.Choices = Choices
