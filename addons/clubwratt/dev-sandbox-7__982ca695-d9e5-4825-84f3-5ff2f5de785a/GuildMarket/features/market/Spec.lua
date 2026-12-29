-- MarketSpec: what a reading of the Market is asked for by a set of the Market's filter values: the one way from those
-- values to a spec of Readings.Market. The Market on show reads by it (market/View.lua), the rows under each saved search
-- (market/Searches.lua) and the asterisk of what one finds (market/Finds.lua) by the same, from the values the search
-- sets on the Market (MarketSearch.Apply); so a saved search finds, wherever it is asked, what the Market shows for it.
--
--   Spec.Fill(spec, values, holder) -> narrows   fills the spec with what a row is held to: the words, Seen, the ticks,
--                                 and what MarketSearch.Spec holds it to (whose `holder` and whose answer these are)
--   Spec.Ask(spec, sort, order)   what one reading of a filled spec is asked besides: the order, by the Market's column
--                                 `sort`, "up" or "down"; and how many of the items with no filing it meets it lists to
--                                 be asked about, as many as the session may still ask, where the tree narrows
--   Spec.READ_MB                  the megabytes of room a reading is refused under (Room.For)
local GM = GuildMarket
local Questions = GM.Questions
local Search = GM.MarketSearch
local Words = GM.MarketWords

local Spec = {}

Spec.READ_MB = 1
local SORTS = { name = "name", conf = "conf", count = "count", age = "age", price = "lo", profit = "margin",
  percent = "return", sells = "sales", seen = "seen" }
local TICKS = { "deals", "fast", "scalp" }

function Spec.Fill(spec, values, holder)
  spec.words = values.words
  spec.seenWithin, spec.fresh = Words.SeenWithin(values.seen)
  spec.ticks = spec.ticks or {}
  local ticks = spec.ticks
  ticks[1], ticks[2], ticks[3] = nil, nil, nil
  for i = 1, #TICKS do
    if values[TICKS[i]] == true then
      ticks[#ticks + 1] = TICKS[i]
    end
  end
  return Search.Spec(values, spec, holder)
end

function Spec.Ask(spec, sort, order)
  spec.sort, spec.down = SORTS[sort] or "sales", order ~= "up"
  spec.bare = spec.filed and Questions.CategoriesLeft() or 0
end

GM.MarketSpec = Spec
