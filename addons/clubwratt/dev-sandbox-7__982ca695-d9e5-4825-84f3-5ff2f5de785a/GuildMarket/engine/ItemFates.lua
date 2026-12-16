-- ItemFates: what became of each listing that went from a trader of one of his own guilds, told from that guild's
-- sales history: for an item's Sales (features/item/Sales.lua) and for a guild's Sales by item (engine/GuildItems.lua),
-- the one home of the rule. The game does not say whether a listing that a scan no longer finds was sold or taken
-- down; of his own guilds the add-on reads every sale, so there it is known (James, 2026-12-11: "if it's one of my
-- own guilds, we know whether it was sold or it was removed ... the rows that just say 'sold' or 'removed' are
-- definitely mistakes"). A sale names no listing, so the two are paired by what both hold: the guild, the item's
-- kind, the units, the price of the whole, and the sale's time inside the time the listing went in. A sale of his
-- own ends no going: his listings are never among the known listings (facts/Reads.lua), so a going his sale
-- matches is another seller's listing alike to his (James, 2026-12-15, of his sale marking it sold: "we'll plan to
-- fix it").
--
--   ItemFates.New() -> state      what one caller's settling leaves: two arrays, made once and used again. Each
--               caller keeps its own, so one's settling leaves another's answers as they were
--   ItemFates.Settle(state, S, G, covers) -> sold, removed, unknown
--       S, G    the sales and the goings of one item: holders with the columns of ItemReadings.Sales (n, order,
--               guild, kind, quantity, total, time, own, summed) and of ItemReadings.Goings (n, order, how, trader, kind,
--               stack, total, time, window), both whole
--       covers  function(guildId, from, to): whether the days read of the guild hold every sale of that time
--               (capture's HistoryHeld.Covers, handed in by the caller: the engine uses nothing of capture)
--       pairs each going of a trader of his own guilds, but one he bought, with a sale, in G's order (the newest
--       going first), each sale ending one listing (two listings alike and one sale: one sold); returns how many
--       were found sold, removed and not known. Good until the state's next Settle; nothing is made
--   ItemFates.Of(state, going) -> nil, ItemFates.SOLD, ItemFates.REMOVED or ItemFates.UNKNOWN     by the going's slot:
--       nil       another guild's trader, or one he bought: the going stands as it is
--       SOLD      a single sale of its guild, kind, units and price lies in the time it went in (SLACK_S either
--                 side: a going's time is kept to the hour): the going is that sale, which the sales' rows hold
--       REMOVED   no such sale, and the days read of the guild hold every sale of that time (covers): it did not
--                 sell; its seller took it down, or it ran out
--       UNKNOWN   no such sale, and either the guild's history is not read for that time, or a day's sum of that
--                 guild and kind, which keeps no single sale's units and price, lies in it and could hold its sale
--   ItemFates.Listing(state, sale) -> the slot of the going the sale ended, or nil     by the sale's slot
--
-- His own guilds' goings weigh nothing in the Fair Price and the pace (engine/rule/Price.lua AddGoings,
-- engine/rule/Pace.lua): their sales are counted as sales. So nothing is counted twice by this, and no figure moves.
local GM = GuildMarket
local Traders = GM.Traders
local TraderTable = GM.TraderTable

local ItemFates = {}

ItemFates.SOLD, ItemFates.REMOVED, ItemFates.UNKNOWN = 1, 2, 3
local SOLD, REMOVED, UNKNOWN = ItemFates.SOLD, ItemFates.REMOVED, ItemFates.UNKNOWN

local BOUGHT = GM.Goings.BOUGHT
local SLACK_S = 3600                  -- a going's time is kept to the hour (facts/Goings.lua)
local DAY = 86400

-- The sale that ended the going: the newest single sale of another seller of the guild, kind, units and price in
-- [from, to] that ended no other; then whether a day's sum of the guild and kind that could hold it lies in that time.
-- A sale of his own is passed over: it ended a listing of his, never a going.
local function Sale(S, ended, guildId, kind, units, total, from, to)
  local best, summed = nil, false
  for position = 1, S.n do
    local slot = S.order[position]
    if S.guild[slot] == guildId and S.kind[slot] == kind then
      local time = S.time[slot]
      if S.summed[slot] == 1 then
        summed = summed or (time <= to and from < time + DAY and S.quantity[slot] >= units and S.total[slot] >= total)
      elseif S.own[slot] == 0 and not ended[slot] and S.quantity[slot] == units and S.total[slot] == total and from <= time and time <= to
          and (not best or time > S.time[best]) then
        best = slot
      end
    end
  end
  return best, summed
end

function ItemFates.New()
  return { fate = {}, ended = {} }      -- by going slot; by sale slot: the going it ended
end

function ItemFates.Settle(state, S, G, covers)
  local fate, ended = state.fate, state.ended
  for slot in pairs(fate) do
    fate[slot] = nil
  end
  for slot in pairs(ended) do
    ended[slot] = nil
  end
  local own = select(6, TraderTable.Arrays())
  local sold, removed, unknown = 0, 0, 0
  for position = 1, G.n do
    local slot = G.order[position]
    local how, trader = G.how[slot], G.trader[slot]
    if own[trader] == 1 and how ~= BOUGHT then
      local guildId = Traders.Guild(trader)
      local to = G.time[slot]
      local from = to - G.window[slot]
      local sale, summed = Sale(S, ended, guildId, G.kind[slot], G.stack[slot], G.total[slot], from - SLACK_S, to + SLACK_S)
      if sale then
        fate[slot], ended[sale], sold = SOLD, slot, sold + 1
      elseif not summed and covers(guildId, from, to) then
        fate[slot], removed = REMOVED, removed + 1
      else
        fate[slot], unknown = UNKNOWN, unknown + 1
      end
    end
  end
  return sold, removed, unknown
end

function ItemFates.Of(state, going)
  return state.fate[going]
end

function ItemFates.Listing(state, sale)
  return state.ended[sale]
end

GM.ItemFates = ItemFates
