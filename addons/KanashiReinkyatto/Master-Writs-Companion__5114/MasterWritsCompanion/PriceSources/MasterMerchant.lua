-- Price source: Master Merchant (MM), sales in the player's guilds.
local MasterWritsCompanion = MasterWritsCompanion
MasterWritsCompanion.Price.Register({
  key = "mm", name = "Master Merchant", short = "MM", rank = 30,
  installed = function() return MasterMerchant ~= nil and MasterMerchant.GetTooltipStats ~= nil end,
  -- MM reads its sales after the addons load.
  ready = function() return MasterMerchant.isInitialized == true end,
  -- The average of the guilds' sales over MM's own time range, else the Bonanza listing price. As MM does itself:
  -- the average alone first (cheap); the Bonanza price is worked out only when asked for (averageOnly false).
  price = function(link)
    if not MasterMerchant.isInitialized then return nil end
    local stats = MasterMerchant:GetTooltipStats(link, true, false)
    if stats and stats.avgPrice then return stats.avgPrice end
    stats = MasterMerchant:GetTooltipStats(link, false, false)
    return stats and stats.bonanzaPrice
  end,
})
