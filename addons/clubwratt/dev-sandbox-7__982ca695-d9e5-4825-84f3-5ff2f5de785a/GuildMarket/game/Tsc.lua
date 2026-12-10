-- Tsc: TSC Price Fetcher's price table, read as its own files make it (TSCPriceFetcher2 version 120: API.lua and
-- its data files). Its API puts the table at TSCPriceDataAPI.priceData: a table that answers an item id and
-- cannot be listed. Until TSC has read its data (it begins at the first arrival) every id answers its loading
-- sentinel, TSCPriceDataAPI.LOADING; then an id answers nothing, or its entry: 18 fields joined by commas, five
-- triples of average, low and high (the qualities white to gold, 1st to 5th) and the item's triple over every
-- quality (fields 16 to 18), "-" where TSC holds none. On a world TSC has no data file for, its table is empty.
--
--   Tsc.State()      "absent" (TSC is not loaded), "loading" (its table answers the sentinel) or "ready"
--   Tsc.Read(itemId) -> found, q1, q2, q3, q4, q5, whole
--                    the averages of each quality's triple and the item's over every quality, false where TSC
--                    holds none; found false (and nothing else) where it holds no entry or is not ready. No garbage
--   Tsc.Date()       TSC's reference date (seconds since 1970), nothing where it gives none. Its author leaves it as
--                    it is from release to release: it tells one data file from another, not the data's age
--   Tsc.Version()    TSC's version in effect as the game's add-on manager gives it (its manifest's AddOnVersion,
--                    126 on James's console on 2026-12-10), and its title there; nothing where the manager lists no
--                    TSCPriceFetcher2. Walks the manager's list once a call: for a UI load's line, not a loop
--
-- An average with a decimal part is taken up to the next whole gold.
local GM = GuildMarket

local Tsc = {}

local byte = string.byte
local COMMA, POINT, ZERO, NINE = 44, 46, 48, 57

local function Api()
  local api = rawget(_G, "TSCPriceDataAPI")
  if type(api) == "table" and type(api.priceData) == "table" then
    return api
  end
  return nil
end

local function Index(data, key)
  return data[key]
end

-- The entry of an id: TSC's text, or nothing; and whether the table answered its sentinel.
local function Entry(api, itemId)
  local ok, entry = pcall(Index, api.priceData, itemId)
  if not ok then
    return nil, false
  end
  if entry ~= nil and (entry == api.LOADING or type(entry) == "table") then
    return nil, true
  end
  return type(entry) == "string" and entry or nil, false
end

function Tsc.State()
  local api = Api()
  if not api then
    return "absent"
  end
  local _, loading = Entry(api, 0)
  return loading and "loading" or "ready"
end

-- The average at the field beginning at `at`: a number, or false for "-" or a field of no digits. Returns it and
-- where the next field begins (past the comma), or nothing past the last.
local function Field(entry, at)
  local value, digits, c = 0, 0, byte(entry, at)
  while c and c >= ZERO and c <= NINE do
    value, digits, at = value * 10 + (c - ZERO), digits + 1, at + 1
    c = byte(entry, at)
  end
  if c == POINT and digits > 0 then
    value = value + 1
  end
  while c and c ~= COMMA do
    at = at + 1
    c = byte(entry, at)
  end
  if digits == 0 or value <= 0 then
    value = false
  end
  return value, c and at + 1 or nil
end

-- The averages of an entry: fields 1, 4, 7, 10 and 13, and 16.
local function Figures(entry)
  local q1, q2, q3, q4, q5, whole = false, false, false, false, false, false
  local at, value = 1, false
  for field = 1, 16 do
    if not at then
      break
    end
    if field % 3 == 1 then
      value, at = Field(entry, at)
      if field == 1 then q1 = value
      elseif field == 4 then q2 = value
      elseif field == 7 then q3 = value
      elseif field == 10 then q4 = value
      elseif field == 13 then q5 = value
      else whole = value
      end
    else
      local _
      _, at = Field(entry, at)
    end
  end
  return q1, q2, q3, q4, q5, whole
end

function Tsc.Read(itemId)
  local api = Api()
  if not api then
    return false
  end
  local entry = Entry(api, itemId)
  if not entry then
    return false
  end
  return true, Figures(entry)
end

function Tsc.Date()
  local api = Api()
  local date = api and api.referenceDate
  return type(date) == "number" and date > 0 and date or nil
end

function Tsc.Version()
  local ok, manager = pcall(GetAddOnManager)
  if not ok or manager == nil then return nil end
  local counted, count = pcall(manager.GetNumAddOns, manager)
  for index = 1, counted and tonumber(count) or 0 do
    local read, name, title = pcall(manager.GetAddOnInfo, manager, index)
    if read and name == "TSCPriceFetcher2" then
      local got, version = pcall(manager.GetAddOnVersion, manager, index)
      return got and type(version) == "number" and version or nil, title
    end
  end
end

GM.Tsc = Tsc
