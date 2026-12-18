-- YourGuilds: the words of his guilds' sales and of an estimate, which the rows of the Scans, of the Districts and of
-- a district's Stalls say, and the action back from the Districts to the Scans.
--
--   YourGuilds.Marked(text, source) -> text   a figure's words marked by where it came from (TraderTable.Source): the
--                         one place that says the marks, for a sold a day and for a sell rate alike
--   YourGuilds.Sold(estimate, rate, source) -> text or nil   a sales a day in words, by where the estimate came
--                         from (TraderTable.Source): "~E" measured by his full scans, "E+" at least what his scans
--                         stopped early found, "E?" a guess from its town; with his guild's real rate R, "~E (R)"
--                         where measured and "R" alone otherwise (a guess beside the truth adds nothing); nil where
--                         neither. The Scans' Sold/Day is worded by it
--   YourGuilds.Words(S, slot) -> text   what a guild's sales history holds, from a slot of the engine's reading of
--                         the guilds' sales (GuildSales.Reading): its sales and gold in the days counted (up to 7),
--                         a day, and in all kept; of the slot of all his guilds (guild 0) the same, as "All your
--                         guilds". The words beside his guild's row say its own, then all of them where he has more
--                         than one (James, 2026-12-12: "It was nice seeing my guilds total \"take\" ... maybe on the
--                         tooltip cards now?")
--   action "traderScans"  left stick (L3), "Trader Scans", rowless, on the Districts: Shell.Back()
local GM = GuildMarket
local Text = GM.Text
local Actions = GM.Actions
local Shell = GM.Shell

local YourGuilds = {}

local WORDS = "%s: %s sold in the last %s for %s gold, about %s a day and %s gold a day.\n"
  .. "In all Guild Market has kept %s sold for %s gold, your own sales among them."

-- An estimate in words, marked by its source, the same for every trader: "~" measured (James: "keep the tilde for
-- the estimates"), "+" at least (the mark the Scans' counts use for a figure that can only grow), "?" a guess. Each
-- mark is here alone, so a change to one is one line.
local MEASURED, ATLEAST, GUESSED = GM.TraderTable.MEASURED, GM.TraderTable.ATLEAST, GM.TraderTable.GUESSED
local BEFORE = { [MEASURED] = "~", [ATLEAST] = "", [GUESSED] = "" }
local AFTER = { [MEASURED] = "", [ATLEAST] = "+", [GUESSED] = "?" }
function YourGuilds.Marked(text, source)
  return BEFORE[source] .. text .. AFTER[source]
end

local function Estimated(estimate, source)
  return YourGuilds.Marked(Text.Gold(estimate), source)
end

-- What a trader sells a day in words, in the Scans' Sold/Day: the estimate, then his guild's real rate in
-- parentheses where both are known (James, 2026-12-09 20:47: "the tilde with the approximate amount and then
-- parentheses around the real number that we know"; it reverses his "just say the concrete number, no parentheses
-- or anything" of earlier that day); the one known alone; nil where neither. Made at each wording: the words of
-- each figure and, with both, the one text of the two; nothing is kept.
function YourGuilds.Sold(estimate, rate, source)
  if rate then
    return estimate and source == MEASURED and Estimated(estimate, source) .. " (" .. Text.Gold(rate) .. ")" or Text.Gold(rate)
  end
  return estimate and Estimated(estimate, source) or nil
end

function YourGuilds.Words(S, slot)
  return Text.Format(WORDS, S.guild[slot] == 0 and "All your guilds" or "Its sales history", Text.Count(S.sales[slot]), Text.Span(S.days[slot] * 86400), Text.Gold(S.gold[slot]),
    Text.Gold(S.salesDay[slot]), Text.Gold(S.goldDay[slot]), Text.Count(S.salesKept[slot]), Text.Gold(S.goldKept[slot]))
end

Actions.Declare({ id = "traderScans", label = "Trader Scans", button = "left stick", rowless = true,
  run = function() Shell.Back() end })

GM.YourGuilds = YourGuilds
