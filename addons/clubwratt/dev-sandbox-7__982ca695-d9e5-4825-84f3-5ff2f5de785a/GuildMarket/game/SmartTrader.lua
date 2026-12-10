-- SmartTrader: where each guild's trader stands this trader week, as the add-on Smart Trader (2.2.0 and later)
-- gives it through its API, SmartTrader.API (its README, "API for other add-ons"): read-only functions called with
-- a dot, a record filled into a table of the caller's, plain values.
--
--   SmartTrader.Present()      its API (version 1 or later) is there and its saved data loaded (IsReady)
--   SmartTrader.Next(guildId) -> guildId     a walk over every guild it holds: nothing begins it, nothing comes
--                              back at its end. A walk is finished within one step (its order may change between
--                              frames)
--   SmartTrader.Stand(guildId) -> known, city, zone, untilTime, map
--                              known false (and nothing else) where it holds no trader of this week for the guild:
--                              never last week's place. Else the city (or landmark) and the zone, false each where
--                              it cannot tell, when the week ends (its validUntil: the coming flip), and the name of
--                              the map its lookup tables pin the trader on (its mapName), false where no pin agrees
--                              with what it gathered. The city of a trader in a city's outlaws' refuge is the city's
--                              own ("Daggerfall"); his map is the refuge's ("Daggerfall Outlaws Refuge")
--   SmartTrader.Guild(guildId) -> name, members, trader
--                              what it holds of the guild, each nothing where it holds none: the guild's name
--                              (the game's "^" mark taken off), how many members it counted (it can be weeks
--                              old), and the name of the trader the guild hired this week
--   SmartTrader.OnChange(fn) -> true or false
--                              fn(reason, guildId) hears each change it tells of ("scan", "flip", "clear",
--                              "kiosk"), guarded; one function, under the key "GuildMarket"
--
-- Its absence reads as nothing: no guild, no stand.
local GM = GuildMarket
local Guard = GM.Guard

local SmartTrader = {}

local record = {}              -- the one table its API fills

local function Api()
  local addOn = rawget(_G, "SmartTrader")
  local api = type(addOn) == "table" and addOn.API or nil
  if type(api) == "table" and type(api.VERSION) == "number" and api.VERSION >= 1 then
    return api
  end
  return nil
end

function SmartTrader.Present()
  local api = Api()
  return api ~= nil and api.IsReady() == true
end

function SmartTrader.Next(guildId)
  local api = Api()
  if not api then
    return nil
  end
  return api.NextGuildId(guildId)
end

local function Text(value)
  return type(value) == "string" and value ~= "" and value or false
end

function SmartTrader.Guild(guildId)
  local api = Api()
  if not api or not api.GetGuildById(guildId, record) then
    return nil, nil, nil
  end
  local name = Text(record.guildName) or nil
  if name and string.find(name, "^", 1, true) then
    name = string.gsub(name, "%^.*$", "")
  end
  local members = type(record.memberCount) == "number" and record.memberCount > 0 and record.memberCount or nil
  return name, members, record.traderKnown == true and Text(record.traderName) or nil
end

function SmartTrader.Stand(guildId)
  local api = Api()
  if not api or not api.GetGuildById(guildId, record) or record.traderKnown ~= true then
    return false
  end
  local untilTime = record.validUntil
  if type(untilTime) ~= "number" then
    return false
  end
  return true, Text(record.city), Text(record.zone), untilTime, Text(record.mapName)
end

function SmartTrader.OnChange(fn)
  local api = Api()
  if not api then
    return false
  end
  return api.RegisterCallback("GuildMarket", Guard.Wrap("smart trader", fn)) == true
end

GM.SmartTrader = SmartTrader
