-- The root table. Every other file takes it as `local GM = GuildMarket` and ends by publishing one module on it.
-- API is the number of the interface other add-ons call (README.md, "For other add-ons"): raised whenever a public
-- function changes what it takes or gives. A caller tests it before use. poolAtFirst is the add-on pool in MB as the
-- game gave it before any of the add-on's code took of it (features/diag/Meter, code K02): this file is the first of them, and
-- what is asked a file later has that file in it. Nothing where the game gives no pool.
local ran, pool = pcall(GetTotalUserAddOnMemoryPoolUsageMB)

GuildMarket = {
  name = "GuildMarket",
  version = "1.0.104",
  savedName = "GuildMarketSavedVars",
  API = 1,
  poolAtFirst = ran and type(pool) == "number" and pool or nil,
}
