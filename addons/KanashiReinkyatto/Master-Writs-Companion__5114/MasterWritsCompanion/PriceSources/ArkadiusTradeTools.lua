-- Price source: Arkadius' Trade Tools (ATT), sales in the player's guilds.
local MasterWritsCompanion = MasterWritsCompanion
local function Sales()
  return ArkadiusTradeTools and ArkadiusTradeTools.Modules and ArkadiusTradeTools.Modules.Sales
end

MasterWritsCompanion.Price.Register({
  key = "att", name = "Arkadius' Trade Tools", short = "ATT", rank = 40,
  installed = function()
    local sales = Sales()
    return sales ~= nil and sales.InventoryExtensions ~= nil and sales.InventoryExtensions.GetPrice ~= nil
  end,
  -- ATT loads its sales after the addons load; addMenuItems is set once it has (as LibPrice checks).
  ready = function() return Sales().addMenuItems ~= nil end,
  -- The average of the guilds' sales over the days set for ATT's own tooltips.
  price = function(link)
    local sales = Sales()
    if not sales.addMenuItems then return nil end
    return sales.InventoryExtensions:GetPrice(link)
  end,
})
