-- Saved: the one account-wide saved table, keyed by megaserver, with a format number. No migration: a root with
-- another format number is emptied in place and begun again (design section 5).
--
--   root = { format = Saved.FORMAT, megaservers = { [megaserver] = server } }, and while the screen is on trial
--          (src/ui/Screen.lua) the three fields it keeps there: screen, trial, failed
--   server = { places = { [key] = place }, currencies = { [characterId] = { [currencyType] = amount } } }
--   a place is in one of the two forms of Forms
--
--   Saved.FORMAT
--   Saved.Open(root, megaserver) -> server     the root as the game handed it; made right in place
local AI = AllInventories

local Saved = {}

Saved.FORMAT = 1

function Saved.Open(root, megaserver)
  if root.format ~= Saved.FORMAT then
    for key in pairs(root) do
      root[key] = nil
    end
    root.format = Saved.FORMAT
  end
  local servers = root.megaservers
  if not servers then
    servers = {}
    root.megaservers = servers
  end
  local server = servers[megaserver]
  if not server then
    server = { places = {}, currencies = {} }
    servers[megaserver] = server
  end
  return server
end

AI.Saved = Saved
