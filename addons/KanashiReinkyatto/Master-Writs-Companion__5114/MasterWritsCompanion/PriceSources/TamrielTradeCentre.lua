-- Price source: Tamriel Trade Centre (TTC), listings on every guild trader, updated by the TTC client.
local MasterWritsCompanion = MasterWritsCompanion
MasterWritsCompanion.Price.Register({
  key = "ttc", name = "Tamriel Trade Centre", short = "TTC", rank = 10,
  installed = function() return TamrielTradeCentrePrice ~= nil and TamrielTradeCentrePrice.GetPriceInfo ~= nil end,
  -- The suggested price (as WritWorthy reads it), else the listing average.
  price = function(link)
    local info = TamrielTradeCentrePrice:GetPriceInfo(link)
    return info and (info.SuggestedPrice or info.Avg)
  end,
})
