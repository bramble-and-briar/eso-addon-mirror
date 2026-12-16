-- TraderOpen: a trader's open window, the line its next full scan will write, unfinished: what scans stopped early
-- (each over the range it proved) and his guild's sales read from its history took out since its last full scan,
-- and the hours that took. Read from facts/Traders as it stands; nothing is kept or made.
--
--   TraderOpen.Figure(trader, lineOf, hours, likely, since) -> traffic, source, from, at, share
--       a trader's traffic and its source (TraderTable.MEASURED or ATLEAST; nothing with neither) from its lines'
--       figure (lineOf, nil with none taken; their hours and likely sold) and its open window, and the window's
--       span and share (Of). The window speaks for the stall the guild stands at only where it opened at or after
--       `since` (TraderTable's week rule), as a line does; it counts only where scans found something gone, and
--       its hours are held at LEAST_H at the least, so minutes cannot claim a day's rate. Beside lines it is one
--       more window, taken only where its own rate is above theirs: then the two pooled are higher, and a stopped
--       scan never lowers a measured figure
--   TraderOpen.Of(trader) -> likely, from, at, share, since   or nothing where no span was found since its last
--                                 full scan; since: the deepest cover of its stopped scans, the oldest time from
--                                 which one showed every listing put up (0 where none proved a range)
--       likely  the tally's likely sold (Traders.Ranged), each going counted one: what the scans did not reach is
--               not multiplied up (James), so a rate from it is at least the true one over its hours
--       from    when its counts were found from: the last full scan, else the oldest read that could have shown
--               what went (the tally's span, facts/Reads)
--       at      when its newest count was found, or the newest stopped scan that proved its range ended, found
--               anything or not: the count and the hours are one span
--       share   the most of its store one of those stopped scans showed: what it showed over the trader's
--               listings, at most 1 (0 where none showed any: the hours were watched by sales alone)
-- A full scan's line absorbs the window (its likely holds the tally) and lets it go (Traders.Whole).
local GM = GuildMarket
local Traders = GM.Traders

local TraderOpen = {}

function TraderOpen.Of(trader)
  local _, _, likely, from, at = Traders.Ranged(trader)
  if not at then
    return nil
  end
  local _, _, listings = Traders.Info(trader)
  local share, cover = 0, 0
  for i = 1, Traders.Partials(trader) do
    local _, since, shown = Traders.Partial(trader, i)
    if since > 0 and listings > 0 and shown / listings > share then
      share = shown / listings
    end
    cover = since > 0 and (cover == 0 or since < cover) and since or cover
  end
  return likely, from, at, share < 1 and share or 1, cover
end

local MEASURED, ATLEAST = 1, 2              -- (TraderTable's, which loads after this file)
local LEAST_H = 3                            -- hours: TraderTable's least window for a traffic

function TraderOpen.Figure(t, lineOf, hours, likely, since)
  local oLikely, oFrom, oAt, oShare = TraderOpen.Of(t)
  local h = oAt and (oAt - oFrom) / 3600
  h = h and (h > LEAST_H and h or LEAST_H)
  local open = oAt and oLikely > 0 and not (since and oFrom < since)
  if lineOf then
    if open and oLikely / h > likely / hours then
      return 24 * (likely + oLikely) / (hours + h), MEASURED, oFrom, oAt, oShare
    end
    return lineOf, MEASURED, oFrom, oAt, oShare
  elseif open then
    return 24 * oLikely / h, ATLEAST, oFrom, oAt, oShare
  end
  return nil, nil, oFrom, oAt, oShare
end

GM.TraderOpen = TraderOpen
