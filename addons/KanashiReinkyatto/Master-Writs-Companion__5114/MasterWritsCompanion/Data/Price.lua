local MasterWritsCompanion = MasterWritsCompanion
MasterWritsCompanion.Price = {}

-- Prices come from one price source at a time: a trade addon the player has installed (TTC, Master Merchant...).
-- Each source is a module of its own in PriceSources/ that registers itself here; nothing else in the addon knows
-- which sources exist. Adding one: a new file in PriceSources/ calling Register, listed in the manifest (and the
-- addon's folder name in OptionalDependsOn, so it loads first).
--
-- A source:
--   key        unique id, stored as the player's choice ("ttc")
--   name       shown in Settings ("Tamriel Trade Centre")
--   short      in column titles ("TTC" -> "TTC price")
--   rank       popularity: the lowest installed rank is the default and comes first in Settings
--   installed  function: the addon is loaded
--   ready      function (optional): its data is loaded; until then a miss means "not yet", not "no price"
--   price      function(link): gold per item, or nil; only called while installed
--   fullLink   function(link) (optional): the link the addon knows the item by, when a link built from the item id
--              alone isn't (see TooltipLink)
--
-- The player picks one in Settings, or Auto (the default): the most popular installed one. Prices come only from
-- that one addon (never mixed). A picked addon that is no longer installed switches the choice back to Auto, so
-- Settings never shows an addon the prices don't come from.
local SOURCES = {}

local function Always() return true end

function MasterWritsCompanion.Price.Register(source)
  assert(type(source.key) == "string" and type(source.name) == "string" and type(source.short) == "string"
    and type(source.rank) == "number" and type(source.installed) == "function" and type(source.price) == "function",
    "MasterWritsCompanion.Price.Register: key, name, short, rank, installed and price are required")
  source.ready = source.ready or Always
  for i, known in ipairs(SOURCES) do
    if known.key == source.key then
      table.remove(SOURCES, i)
      break
    end
  end
  table.insert(SOURCES, source)
  table.sort(SOURCES, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.key < b.key
  end)
end

-- Another addon's code: an error there is no answer.
local function Installed(source)
  local ok, yes = pcall(source.installed)
  return ok and yes == true
end

-- Every registered source, installed or not, most popular first.
function MasterWritsCompanion.Price.Known()
  return SOURCES
end

-- Installed sources, most popular first.
function MasterWritsCompanion.Price.Sources()
  local installed = {}
  for _, source in ipairs(SOURCES) do
    if Installed(source) then
      table.insert(installed, source)
    end
  end
  return installed
end

-- The source prices come from: the player's choice while it is installed, else (Auto) the most popular installed one.
function MasterWritsCompanion.Price.Current()
  local sv = MasterWritsCompanion.sv
  local chosen = sv and sv.priceSource
  local first
  for _, source in ipairs(SOURCES) do
    if Installed(source) then
      if source.key == chosen then return source end
      first = first or source
    end
  end
  -- The picked addon is gone: back to Auto (and Auto it stays if the addon comes back).
  if chosen then sv.priceSource = nil end
  return first
end

-- No addon picked: the most popular installed one is used.
function MasterWritsCompanion.Price.IsAuto()
  return not (MasterWritsCompanion.sv and MasterWritsCompanion.sv.priceSource)
end

function MasterWritsCompanion.Price.Available()
  return MasterWritsCompanion.Price.Current() ~= nil
end

-- Prices are cached for the session, per source. A miss is cached only once the source's data is loaded, so
-- prices of sources that load late show up once they have.
local cache, cacheKey = {}, nil

function MasterWritsCompanion.Price.SetSource(key)
  MasterWritsCompanion.sv.priceSource = key
  cache, cacheKey = {}, nil
end

function MasterWritsCompanion.Price.Of(link)
  local source = MasterWritsCompanion.Price.Current()
  if not source or not link then return nil end
  if cacheKey ~= source.key then
    cache, cacheKey = {}, source.key
  end
  local price = cache[link]
  if price == nil then
    local ok, value = pcall(source.price, link)
    if not ok then
      MasterWritsCompanion.Log("Price: %s failed for %s: %s", source.key, link, tostring(value))
      value = nil
    end
    price = type(value) == "number" and value > 0 and value or false
    local readyOk, ready = pcall(source.ready)
    if price or (readyOk and ready) then
      cache[link] = price
    end
  end
  return price or nil
end

-- The link to give price addons that add their lines to item tooltips, for an item the player has no copy of:
-- every installed addon shows its tooltip lines, whichever one the prices come from. The first full link one of
-- them knows the item by, else the link itself.
function MasterWritsCompanion.Price.TooltipLink(link)
  for _, source in ipairs(SOURCES) do
    if source.fullLink and Installed(source) then
      local ok, full = pcall(source.fullLink, link)
      if ok and type(full) == "string" and full ~= "" then return full end
    end
  end
  return link
end

-- "TTC price", "MM price"...; just "Price" without a source.
function MasterWritsCompanion.Price.ColumnTitle()
  local source = MasterWritsCompanion.Price.Current()
  local L = MasterWritsCompanion.L
  return source and string.format(L.COLUMN_PRICE_OF, source.short) or L.COLUMN_PRICE
end

-- The registered sources, most popular first, by name ("Tamriel Trade Centre, ESO-Hub Trading...") or short name
-- ("TTC, ESO-Hub..."), joined by `separator` (", " by default).
function MasterWritsCompanion.Price.KnownNames(short, separator)
  local names = {}
  for _, source in ipairs(SOURCES) do
    table.insert(names, short and source.short or source.name)
  end
  return table.concat(names, separator or ", ")
end
