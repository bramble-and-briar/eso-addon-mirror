-- Choices: every choice the player makes on a screen (the tab, a sort, a tick, an option), kept by name so
-- that a new column or a new filter never moves an older choice.
--
--   Choices.Bind(saved)             hands over the saved table (the `choices` part of the saved tree, given by
--                                   whoever owns that tree, once it is loaded). Choices made before then are
--                                   carried into it
--   Choices.Get(screen, name, default)   the choice, or default where none was made
--   Choices.Set(screen, name, value)     keeps it at once; nil takes it back
--
-- screen is a place's name ("market") or a part's ("shell"); value is text, a number or a boolean. Until a
-- table is bound the choices live for the session only.
local GM = GuildMarket

local Choices = {}

local kept = {}

function Choices.Bind(saved)
  if type(saved) ~= "table" then
    error("Choices.Bind takes the saved table of choices", 2)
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
  names[name] = value
end

GM.Choices = Choices
