-- Relevance: the filters the listings and sales pages share, and the one rule each of them hides a row by, so a row
-- hidden on one page is hidden on every page by the same function (pages-bar-design 3.1, invariant I3). In the
-- engine, below the features, since one feature never uses another's module. Makes no table.
--
--   Relevance.FILTERS            by id, the filters' declarations (Views.Declare's shape) a page lists in its order,
--                                each but Relevant with its sentence for the card beside the page (about):
--     relevant   tick, off until he ticks it, and left as he set it by the right stick's click (Views: stays;
--                James, 2026-12-16: 'R3 should not mess with the setting on any view where the user set it'): a
--                listing likely still there (Still.There), his own always. It hides by a page's own rows (a listing, an item's best
--                listing, a sale, an item's sales), so each page words its sentence: Relevance.Tick(about)
--     seen       choice Any, 6h, 24h, 3d, This Week: a listing last seen standing within that, his own always; This
--                Week: since this week's change of traders (Stands.Began; the last 7 days while no week is known), so
--                what was seen only at a guild that may hold no trader any more is hidden. Left as he set it by the
--                right stick's click (James, 2026-12-26: 'a seen filter that does not clear on the listings page')
--     age        choice Any, 1d, 3d, 7d, 14d: a listing put up within that
--     busy       tick "Busy Traders" ("Busy"): a listing or a sale at a busy trader (TraderTable.Busy)
--     seller     choice All, Others, Yours: whose listing or sale
--     status     set Sold, Likely Sold, Unlikely, Removed, Relisted, You Bought: a sale's or a going's status
--                (Relevance.Status)
--   Relevance.Tick(about) -> the Relevant tick's declaration with a page's sentence for it, and the sentence the
--                                Market's Category ends on, that Reset Search leaves it: a table made as the
--                                page's view is declared, once
--   Relevance.Shown(values, those) -> text   how to see again the rows of a page whose filters hide all of them:
--                                with Relevant on, untick it to show `those` (the rows it hides, in the page's
--                                words), with a Seen set, set it to Any, since the click leaves both; else the
--                                click shows them
--   Relevance.Listing(values, put, seen, now, trader, own) -> true or false
--                                whether a listing passes every filter in `values` (a page's filter values by id;
--                                a filter the page lacks is nil and hides nothing). `put` its put-up, `seen`
--                                when it was last seen standing, `now` the reading's clock, `trader` its number (0
--                                none), `own` true for his own listing
--   Relevance.LIKELY             0.5: a going is likely sold from this chance up, a definition (more likely sold than
--                                not), the one cut the item's Sales and a guild's Sales read
--   Relevance.Status(sale, bought, relisted, removed, chance) -> status
--                                a row's status on the sales pages, one of Relevance.SOLD (a confirmed sale or a
--                                day's sum), BOUGHT (a going he bought), RELISTED (relisted, or relisted and
--                                undercut), REMOVED (his guild's history says it was not sold), LIKELY (any other
--                                going of chance LIKELY or more), UNLIKELY (any other)
--   Relevance.Relevant(status) -> true or false   Sold, You Bought and Likely Sold are relevant
--   Relevance.Sale(values, status, listed, trader, own) -> true or false
--                                whether a sale or a going passes every filter in `values`: Relevant (its status),
--                                Status (`listed`: the page's set keeps its status in), Busy Traders, Seller (`own`:
--                                his sale as seller)
--   Relevance.Followed(followups) -> true or false
--                                whether a listing covered by `followups` proving reads (Still.Followups) was followed
--                                up: 2 or more, a read after the one that found it. The words beside a row read it
--   Relevance.Counted(shown, of) -> text   the Relevant tick's count, the rows the filters show of all the page's
--                                rows: "37 of 40"
local GM = GuildMarket
local Text = GM.Text
local Still = GM.Still
local Stands = GM.Stands
local TraderTable = GM.TraderTable

local Relevance = {}

local DAY = 86400
local AGES = { { id = "any", label = "Any" }, { id = "d1", label = "1d", seconds = DAY },
  { id = "d3", label = "3d", seconds = 3 * DAY }, { id = "d7", label = "7d", seconds = 7 * DAY },
  { id = "d14", label = "14d", seconds = 14 * DAY } }
local WEEK = 7 * DAY
local SEEN = { { id = "any", label = "Any" }, { id = "h6", label = "6h", seconds = 6 * 3600 },
  { id = "h24", label = "24h", seconds = DAY }, { id = "d3", label = "3d", seconds = 3 * DAY },
  { id = "week", label = "This Week", week = true } }
local SELLERS = { { id = "all", label = "All" }, { id = "others", label = "Others" }, { id = "yours", label = "Yours" } }
local FOLLOWED_LEAST = 2
Relevance.LIKELY = 0.5
Relevance.SOLD, Relevance.LIKELY_SOLD, Relevance.UNLIKELY = "sold", "likely", "unlikely"
Relevance.REMOVED, Relevance.RELISTED, Relevance.BOUGHT = "removed", "relisted", "bought"
local STATUSES = { { id = "sold", label = "Sold" }, { id = "likely", label = "Likely Sold" },
  { id = "unlikely", label = "Unlikely" }, { id = "removed", label = "Removed" }, { id = "relisted", label = "Relisted" },
  { id = "bought", label = "You Bought" } }         -- a proving read after the one that found it: two in all

-- The Busy Traders tick's sentence: the rule in a player's words, then the busy line as it stands now and how many
-- it makes busy (and that it will move a little, while his guilds' sales are still being read), or why none stands
-- (TraderTable.BusyLine: too few traders measured, or every one selling the same): worded as the card is laid, one
-- text a laying.
local function BusyAbout()
  local line, busy, voters, settled = TraderTable.BusyLine()
  local now
  if line then
    now = Text.Format("Right now a trader is busy from %s sold a day: %s of the %s traders measured.", Text.Gold(line),
      Text.Count(busy), Text.Count(voters))
      .. (settled and "" or " The line settles once your guilds' sales are read.")
  elseif voters < TraderTable.BUSY_FROM then
    now = Text.Format("No trader is busy until scans have measured %s traders.", Text.Count(TraderTable.BUSY_FROM))
  else
    now = Text.Format("No trader is busy now: the %s traders measured all sell the same.", Text.Count(voters))
  end
  return "Shows only what is at a busy trader. The traders your scans have measured split into two groups by what each sells a day (the Scans' Sold/Day; your own guilds' by their real sales), each group as alike inside as it can be: the upper group is busy, and its guilds are teal on these pages. "
    .. now
end

Relevance.FILTERS = {
  relevant = { id = "relevant", kind = "tick", label = "Relevant", default = false, stays = true },
  seen = { id = "seen", kind = "choice", label = "Seen", default = "any", options = SEEN, stays = true,
    about = "Shows only listings seen standing within that long, by a scan of their trader or a search. This Week: since traders last changed hands, so nothing seen only before that. Your own listings always show. Reset Search leaves your choice here as it is." },
  age = { id = "age", kind = "choice", label = "Age", default = "any", options = AGES,
    about = "Shows only listings put up within that long: a day, 3, 7 or 14 days. Any shows every age." },
  busy = { id = "busy", kind = "tick", label = "Busy Traders", short = "Busy", default = false, about = BusyAbout },
  seller = { id = "seller", kind = "choice", label = "Seller", default = "all", options = SELLERS,
    about = "Whose rows show: everyone's (All), other players' (Others) or your own (Yours)." },
  status = { id = "status", kind = "set", label = "Status", options = STATUSES,
    about = "Which rows show, by what became of the listing. Sold: a sale your guild's history holds. Likely Sold and Unlikely: a listing that vanished between two scans, by whether it more likely sold or was taken down. Removed: your guild's history shows it did not sell. Relisted: put up again. You Bought: you bought it. Press one to leave it out." },
}

function Relevance.Tick(about)
  local relevant = Relevance.FILTERS.relevant
  return { id = relevant.id, kind = relevant.kind, label = relevant.label, default = relevant.default,
    stays = relevant.stays, about = about .. " Reset Search leaves your choice here as it is." }
end

function Relevance.Shown(values, those)
  local seen = values.seen ~= nil and values.seen ~= "any"
  if values.relevant and seen then
    return "Untick Relevant or set Seen to Any to show more; R3 puts the other filters back."
  elseif values.relevant then
    return "Untick Relevant to show " .. those .. "; R3 puts the other filters back."
  elseif seen then
    return "Set Seen to Any to show those last seen before that; R3 puts the other filters back."
  end
  return "R3 shows them again."
end

local function Within(id)
  for i = 2, #AGES do
    if AGES[i].id == id then
      return AGES[i].seconds
    end
  end
  return nil
end

-- Whether a listing last seen at `seen` passes the Seen filter's choice `id`.
local function SeenSince(id, seen, now)
  for i = 2, #SEEN do
    local option = SEEN[i]
    if option.id == id then
      return seen >= (option.week and Stands.Began(now) or now - (option.seconds or WEEK))
    end
  end
  return true
end

function Relevance.Listing(values, put, seen, now, trader, own)
  local relevant = own or Still.There(put, seen, now)
  local within = Within(values.age)
  local shown = (values.relevant ~= true or relevant) and (own or SeenSince(values.seen, seen, now)) and (not within or now - put <= within)
    and (values.busy ~= true or (trader > 0 and TraderTable.Busy(trader) == true))
    and (values.seller ~= "others" or not own) and (values.seller ~= "yours" or own)
  return shown and true or false
end

function Relevance.Status(sale, bought, relisted, removed, chance)
  if sale then
    return Relevance.SOLD
  elseif bought then
    return Relevance.BOUGHT
  elseif relisted then
    return Relevance.RELISTED
  elseif removed then
    return Relevance.REMOVED
  end
  return chance >= Relevance.LIKELY and Relevance.LIKELY_SOLD or Relevance.UNLIKELY
end

function Relevance.Relevant(status)
  return status == Relevance.SOLD or status == Relevance.BOUGHT or status == Relevance.LIKELY_SOLD
end

function Relevance.Sale(values, status, listed, trader, own)
  return (values.relevant ~= true or Relevance.Relevant(status)) and listed
    and (values.busy ~= true or (trader > 0 and TraderTable.Busy(trader) == true))
    and (values.seller ~= "others" or not own) and (values.seller ~= "yours" or own)
end

function Relevance.Followed(followups)
  return followups >= FOLLOWED_LEAST
end

function Relevance.Counted(shown, of)
  return Text.Count(shown) .. " of " .. Text.Count(of)
end

GM.Relevance = Relevance
