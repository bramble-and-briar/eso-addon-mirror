-- MarketSearches: the Market's Saved Searches, under the Shopping List's items while its tick is on (James,
-- 2026-12-19: "L3 is already used to toggle the shopping list (where the searches will also be displayed)"; "they
-- should probably not exist in the same table bc they wont have a lot of the metrics"; asked how, he chose them
-- "Below the Shopping List's items, under a 'Saved Searches' heading: each search one full-width line (search icon,
-- its words, then 'Consumables > Motifs . Akaviri . Legendary . up to 5K'), no price or profit columns. A edits it,
-- D-pad Left removes it"); 2026-12-21, moved: "put the custom searches at the top, above the table"). They come
-- first, under the "Saved Searches" heading, and the list's items follow under an "Items" heading of their own
-- (ITEMS: the Market's view hands it to ShoppingRows.Read where a search stands above). They are the active
-- Shopping List's saved searches (game/ShoppingList), in its order,
-- each a span row (Views: span) of its words and what it narrows to (TradeSearch.Describe). A on a row sets the
-- Market's filters to the search and shows the regular Market (Nav's market `kinds`: market/Panel.lua's
-- applySearch), the cursor on the search box so he sees it is the search he would have typed, whose rows then
-- open their Listings and Sales as any row does; its Actions list (D-pad Left)
-- changes or removes it. Every search is shown, whatever words are typed (the tick is alone: ui/Views.lua).
--
--   Searches.Read(rows) -> n          hands the table the heading and a row a search, before the items; n searches
--   Searches.ITEMS                    the heading row over the list's items, below the searches
--   Searches.Heading(row)             a heading's words (the searches' or the items'), nil for any other row
--   Searches.Span(row) -> words, icon a search row's line and the search's mark; nil for any other row
--   Searches.Get(row, name)           what a search row answers: what "search", search (its id on the list), name
--                                     (its line)
--   Searches.Beside(row) -> nil, title, text   the panel beside a search row: its line, and how it runs
--
-- A row is a text: the heading's own, or "search " and the search's id. The searches are read once a Read (the
-- library hands each over as a copy) and held until the next.
local GM = GuildMarket
local ShoppingList = GM.ShoppingList
local TradeSearch = GM.TradeSearch

local Searches = {}

local HEADING = "Saved Searches"
Searches.ITEMS = "Items"
local ICON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_search_64.dds"   -- the game's own search mark
-- (no button named: the strip names each press, and a letter is no button on a PlayStation's pad; James,
-- 2026-12-21: "A isnt even a button on my controller")
local ABOUT = "Shows the items it finds in the Market, as if you had typed the search yourself. The Shopping List "
  .. "also searches for it at every trader, along with the list's items."

local held, lines, ids = {}, {}, {}   -- the last Read's searches; by row: its line and id

-- The line a search is shown by: its words, then what it narrows to.
local function Line(search)
  local words, rest = TradeSearch.Describe(search)
  if words and rest ~= "" then
    return words .. TradeSearch.DASH .. rest
  end
  return words or rest
end

function Searches.Read(rows)
  for row in pairs(lines) do
    lines[row], ids[row] = nil, nil
  end
  local n = ShoppingList.Searches(held)
  for i = 1, n do
    if i == 1 then
      rows:Add(HEADING)
    end
    local row = "search " .. tostring(held[i].searchId)
    lines[row], ids[row] = Line(held[i].search), held[i].searchId
    rows:Add(row)
  end
  return n
end

function Searches.Heading(row)
  return (row == HEADING or row == Searches.ITEMS) and row or nil
end

function Searches.Span(row)
  local line = lines[row]
  if line then
    return line, ICON
  end
  return nil
end

function Searches.Get(row, name)
  if not lines[row] then
    return nil
  elseif name == "what" then
    return "search"
  elseif name == "search" then
    return ids[row]
  elseif name == "name" then
    return lines[row]
  end
  return nil
end

function Searches.Beside(row)
  return nil, "Saved Search", lines[row] .. "\n\n" .. ABOUT
end

GM.MarketSearches = Searches
