-- The root table. Every other file takes it as `local GM = GuildMarket` and ends by publishing one module on it.
-- API is the number of the interface other add-ons call (README.md, "For other add-ons"): raised whenever a public
-- function changes what it takes or gives. A caller tests it before use.
GuildMarket = {
  name = "GuildMarket",
  version = "1.0.112",
  savedName = "GuildMarketSavedVars",
  API = 1,
}
