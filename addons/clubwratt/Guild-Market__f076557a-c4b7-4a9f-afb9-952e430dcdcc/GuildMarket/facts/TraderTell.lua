-- TraderTell: the traders' table's lines in the log, worded from the arrays it hands in (facts/TraderTable), each
-- written only where its text moved, so a table made with nothing moved makes no line.
--
--   TraderTell.Scales(count, place, trafficSum, realSum, real, measured, scaled, pooled)
--                        scan S05: each district scaled, its scale, the traders of his it rests on
--   TraderTell.Sources(count, source, traffic, measured, line, busy, voters)
--                        scan S08: how many traders hold each kind of figure (TraderTable.Source), how many
--                        measured ones scans stopped early raised, and the busy line (TraderScale.Line: the line,
--                        nil for none; how many are busy of how many vote), written once the figures are settled
--   TraderTell.Reset()   a world opened: the next of each is written whatever it says
local GM = GuildMarket
local Log = GM.Log
local Text = GM.Text
local Traders = GM.Traders

local TraderTell = {}

local told, toldSources = "", ""
local counts = {}            -- scratch: traders by source, 0 for none

-- One line where the scales moved: each district scaled, its scale, the traders of his it rests on. Made only
-- where a figure it words moved, so a table made with nothing moved makes no text.
function TraderTell.Scales(count, place, trafficSum, realSum, real, measured, scaled, pooled)
  if not Log.On() then
    return
  end
  local text = ""
  for d = 1, count do
    if place[d] == d and trafficSum[d] then
      local by, others = "", 0
      for t = d, count do
        if place[t] == d and real[t] then
          by = Text.Format("%s%s%s ~%s against %s", by, by == "" and "" or ", ", select(2, Traders.Guild(t)) or "",
            Text.Gold(measured[t]), Text.Gold(real[t]))
        elseif place[t] == d and scaled[t] then
          others = others + 1
        end
      end
      text = Text.Format("%s%s%s x%.2f (%s a day in the same hours; %.0f other trader(s) scaled)", text,
        text == "" and "" or "; ", Traders.Place(d) or "", realSum[d] / trafficSum[d], by, others)
    end
  end
  if pooled then
    local others = 0
    for t = 1, count do
      others = others + ((scaled[t] and (place[t] == 0 or not trafficSum[place[t]])) and 1 or 0)
    end
    text = Text.Format("%s%severy other town x%.2f (all his guilds pooled; %.0f trader(s) scaled)", text,
      text == "" and "" or "; ", pooled, others)
  end
  if text ~= told then
    told = text
    Log.Add("scan S05", "districts: estimates scaled by his guilds' sales in the same hours: %s",
      text ~= "" and text or "none now")
  end
end

-- The busy line's words: the line and how many of the voters are busy, or how many vote where none stands (too
-- few to split, or all selling the same: TraderScale says when).
local function Busy(line, busy, voters)
  if line then
    return Text.Format("busy from %s a day: %.0f of %.0f", Text.Gold(line), busy, voters)
  end
  return Text.Format("no busy line: %.0f with a figure scans saw", voters)
end

function TraderTell.Sources(count, source, traffic, measured, line, busy, voters)
  if not Log.On() then
    return
  end
  for k = 0, 4 do
    counts[k] = 0
  end
  local raised = 0
  for t = 1, count do
    local k = source[t] or 0
    counts[k] = counts[k] + 1
    raised = raised + ((k == 1 and traffic[t] ~= measured[t]) and 1 or 0)
  end
  local text = Text.Format("%.0f measured (%.0f raised by scans stopped early), %.0f at least from scans stopped "
    .. "early, %.0f a guess from their town, %.0f ranked by size alone, %.0f none; %s", counts[1], raised, counts[2],
    counts[3], counts[4], counts[0], Busy(line, busy, voters))
  if text ~= toldSources then
    toldSources = text
    Log.Add("scan S08", "traders' figures: %s", text)
  end
end

function TraderTell.Reset()
  told, toldSources = "", ""
end

GM.TraderTell = TraderTell
