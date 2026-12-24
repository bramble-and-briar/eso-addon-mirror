local MasterWritsCompanion = MasterWritsCompanion
MasterWritsCompanion.API = {}

-- For other addons: what a writ costs to craft, as its tooltip says. Bumped when a result field changes meaning.
MasterWritsCompanion.API.VERSION = 1

-- A guild store list asks for the same writs again on every scroll: answers are kept for a few seconds, so learning
-- a style or a price change shows soon without anything to listen to.
local KEEP_SECONDS = 10
local answers, answeredAt = {}, 0

local function Answer(link)
  local writ = MasterWritsCompanion.Writs.Describe(link)
  if not writ then return false end
  local recipe = MasterWritsCompanion.Plan.WritRecipe(writ)
  local problem = MasterWritsCompanion.Plan.CraftProblem(writ)
  return {
    type = writ.type,
    event = writ.event,
    cost = recipe and recipe.cost,
    partial = recipe and recipe.partial or false,
    vouchers = writ.vouchers,
    problem = problem and MasterWritsCompanion.CapitalFirst(problem),
  }
end

-- What crafting this writ takes, for this character, at the price source chosen in the addon's settings. Nil when
-- the link is not a master or holiday writ, or before this addon has loaded.
--   type     "blacksmithing", "clothier", "woodworking", "jewelry", "alchemy", "enchanting", "provisioning"
--   event    nil, or the holiday of a holiday writ: "witches", "newlife", "deepwinter", "imperial"
--   cost     gold for the materials, the cheapest ones (stock and Keep materials are not looked at); nil when no
--            material has a price
--   partial  true when some materials have no price: cost is then the least it costs
--   vouchers vouchers it gives, as its link says
--   problem  nil, or why this character can't craft it (style or trait not known, recipe not learned...), in the
--            game's language
-- The table is the caller's.
function MasterWritsCompanion.API.WritCost(link)
  if not MasterWritsCompanion.sv or type(link) ~= "string" or link == "" then return nil end
  local now = GetFrameTimeSeconds()
  if now - answeredAt > KEEP_SECONDS then answers, answeredAt = {}, now end
  if answers[link] == nil then answers[link] = Answer(link) end
  local answer = answers[link]
  if not answer then return nil end
  local copy = {}
  for key, value in pairs(answer) do copy[key] = value end
  return copy
end

-- True while this addon shows each writ's voucher price in AwesomeGuildStore's result list (a setting, on by
-- default): an addon drawing in those rows leaves writs alone then.
function MasterWritsCompanion.API.DrawsStoreRows()
  return MasterWritsCompanion.sv ~= nil and MasterWritsCompanion.GuildStore.IsOn()
end
