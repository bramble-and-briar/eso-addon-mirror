-- Price source: ESO-Hub Trading (LibEsoHubPrices), ESO-Hub's sales and listings shipped with the library.
local MasterWritsCompanion = MasterWritsCompanion

-- ESO-Hub keys its prices by ten link fields ("64489:30:1:0:0:0:0:0:0:0": id, subtype, level, fields 7-12 and 21),
-- so a link built from an item id alone ("64489:0:0:...") misses. The library keeps, per item id with a single
-- entry, that entry's key: the full link is rebuilt from it. nil when the id has none or several entries.
local function FullLink(link)
  local internal = LibEsoHubPrices.internal
  local key = internal and internal.fallbackStrings and internal.fallbackStrings[GetItemLinkItemId(link)]
  if type(key) ~= "string" then return nil end
  local f = {}
  for number in string.gmatch(key, "%d+") do table.insert(f, number) end
  if #f ~= 10 then return nil end
  return string.format("|H0:item:%s:%s:%s:0:0:0:%s:%s:%s:%s:%s:%s:0:0:0:0:0:0:0:0:%s|h|h",
    f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8], f[9], f[10])
end

MasterWritsCompanion.Price.Register({
  key = "esohub", name = "ESO-Hub Trading", short = "ESO-Hub", rank = 20,
  installed = function() return LibEsoHubPrices ~= nil and LibEsoHubPrices.GetSimpleItemPrice ~= nil end,
  -- The item keys are read once the library has loaded its tables.
  ready = function() return LibEsoHubPrices.internal ~= nil and LibEsoHubPrices.internal.fallbackStrings ~= nil end,
  -- The library's own pick: the suggested price of real sales, else of listings, else the averages.
  price = function(link)
    local price = LibEsoHubPrices.GetSimpleItemPrice(link)
    if price then return price end
    local full = FullLink(link)
    return full and LibEsoHubPrices.GetSimpleItemPrice(full)
  end,
  -- The link ESO-Hub knows the item by: its tooltip section reads it from the row under the mouse.
  fullLink = function(link) return FullLink(link) end,
})
