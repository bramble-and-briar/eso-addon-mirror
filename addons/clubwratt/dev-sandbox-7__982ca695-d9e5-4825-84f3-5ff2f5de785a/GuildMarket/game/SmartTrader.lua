-- SmartTrader: where each guild's trader stands this trader week, as the add-on Smart Trader (2.2.0 and later)
-- gives it through its API, SmartTrader.API (its README, "API for other add-ons"): read-only functions called with
-- a dot, a record filled into a table of the caller's, plain values.
--
--   SmartTrader.Present()      its API (version 1 or later) is there and its saved data loaded (IsReady)
--   SmartTrader.Next(guildId) -> guildId     a walk over every guild it holds: nothing begins it, nothing comes
--                              back at its end. A walk is finished within one step (its order may change between
--                              frames)
--   SmartTrader.Stand(guildId) -> known, city, zone, untilTime
--                              known false (and nothing else) where it holds no trader of this week for the guild:
--                              never last week's place. Else the city (or landmark) and the zone, false each where
--                              it cannot tell, and when the week ends (its validUntil: the coming flip)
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

function SmartTrader.Stand(guildId)
  local api = Api()
  if not api or not api.GetGuildById(guildId, record) or record.traderKnown ~= true then
    return false
  end
  local untilTime = record.validUntil
  if type(untilTime) ~= "number" then
    return false
  end
  return true, Text(record.city), Text(record.zone), untilTime
end

function SmartTrader.OnChange(fn)
  local api = Api()
  if not api then
    return false
  end
  return api.RegisterCallback("GuildMarket", Guard.Wrap("smart trader", fn)) == true
end

GM.SmartTrader = SmartTrader
