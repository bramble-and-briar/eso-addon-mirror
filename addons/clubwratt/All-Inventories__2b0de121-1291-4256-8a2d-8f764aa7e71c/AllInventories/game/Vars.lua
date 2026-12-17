-- Vars: the saved variable, AllInventoriesSaved (the manifest's `## SavedVariables`), as the game hands it over
-- at the add-on's load: the root src/data/Saved.lua opens. It is the game's own table: the game writes it whole at
-- each save, whatever it holds then.
--
--   Vars.Root() -> root
local AI = AllInventories

local Vars = {}

function Vars.Root()
  if type(AllInventoriesSaved) ~= "table" then
    AllInventoriesSaved = {}
  end
  return AllInventoriesSaved
end

AI.Vars = Vars
