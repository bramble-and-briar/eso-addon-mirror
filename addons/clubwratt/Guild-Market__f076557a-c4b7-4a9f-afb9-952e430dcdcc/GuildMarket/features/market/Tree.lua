-- MarketTree: the Market's Category filter, the trader's own categories as a tree (game/TradeSearch.Tree: a header,
-- its categories, a category's subcategories), every one shown at first (James, 2026-12-19: "move [the category]
-- into filters, even though there will be a discrepancy in a way, because on an actual trader search, you can't
-- negate a category, but in our browser, you will be able to negate one"; asked how, he chose the tree, everything
-- shown by default, a saved search narrowing it to its one category, and "if there's a negation, just do an all
-- search"). Its value is one text, the filter "category" of the Market's panel (ui/Filters: a panel's filter):
--   ""                    every category shown
--   "+id,id"              only the nodes named, each with all under it
--   "-id,id"              every node but those named
-- An id is a node's (TradeSearch.Tree): "#" and a header's number, a category's key, a category's key, a slash and
-- a subcategory's key. A value is written in the shorter of its two forms, the named nodes each the highest whole
-- one, so a category a patch of the game adds shows unless a "+" names none above it. Every function takes the
-- value and gives one back; nothing is kept but the tree's scratch.
--
--   Tree.Present()               whether the game's model of the categories is there (else every category shows)
--   Tree.Nodes() -> nodes        the tree (TradeSearch.Tree)
--   Tree.Count(value, at) -> shown, all   of the leaves under the node at `at` (nil: the whole tree), how many
--                                the value shows, and how many there are
--   Tree.Toggle(value, at)       the node shown whole where it was not, else hidden whole; the value as it was
--                                where that would hide every category
--   Tree.Only(value, at)         the node alone shown
--   Single(value) -> at     the node the value shows alone, so one trader search can ask for it: 0 for every
--                                category; nil where no one node stands for what it shows (a category left out, a
--                                header no one category stands for)
--   Tree.Search(value) -> key, sub   the category and subcategory a trader's search sets for the value (nil, nil
--                                for the whole store); and false where no one category stands for it
--   Tree.FromSearch(search) -> value   the value a saved search narrows to: its own kept categories
--                                (search.GuildMarketCategories, Tree.KEY), else its category and subcategory
--   Tree.KEY                     "GuildMarketCategories": where a saved search keeps a value no one category stands
--                                for (the trader runs it as a search of the whole store, and ignores the key)
--   Tree.Filed(value, ok, cats) -> on   fills ok[code] (emptied first) with true for each facts/Answers filing code a
--                                shown node's items are kept by, and for each filing no node has whose category's
--                                own node is shown (its subcategory one the category made none for), and
--                                cats[1..n] with the Market's categories its headers may hold (TradeSearch.Holds),
--                                for an item not yet filed or filed nowhere: each header not hidden whole under a
--                                "-" value, each shown whole under a "+". False, both left empty, where every
--                                category shows
--   Tree.Words(value) -> text    the value in a few words: "All", the path of the one node ("Weapons / One-Handed"),
--                                "All but Furnishings", "Glyphs + Motifs", "12 of 140"
local GM = GuildMarket
local Text = GM.Text
local Answers = GM.Answers
local TradeSearch = GM.TradeSearch

local Tree = {}

Tree.KEY = "GuildMarketCategories"

local shown, named = {}, {}      -- scratch: by node, whether a leaf is shown; the ids a value names
local leaves, full, empty = {}, {}, {}   -- scratch: by node, its leaves; whether all or none of them are shown
local ids = {}
local noded, whole = {}, {}     -- scratch: the filings a node has; by category key, whether its own node is shown

function Tree.Present()
  return TradeSearch.Present()
end

function Tree.Nodes()
  return TradeSearch.Tree()
end

-- Whether the node at `at` lies under (or is) the node at `top`.
local function Under(nodes, at, top)
  while at do
    if at == top then
      return true
    end
    at = nodes[at].parent
  end
  return false
end

-- The counts of every node from `shown`: its leaves, and whether all or none of them are shown (children come
-- after their parent, so one walk from the end has each node's whole count by the time it is reached).
local function Counts(nodes)
  for i = 1, #nodes do
    leaves[i], full[i], empty[i] = 0, true, true
  end
  for i = #nodes, 1, -1 do
    if nodes[i].leaf then
      leaves[i], full[i], empty[i] = 1, shown[i] == true, shown[i] ~= true
    end
    local parent = nodes[i].parent
    if parent then
      leaves[parent] = leaves[parent] + leaves[i]
      full[parent], empty[parent] = full[parent] and full[i], empty[parent] and empty[i]
    end
  end
end

-- Reads a value into `shown` (by node: true for a leaf it shows), and the counts of every node.
local function Read(value)
  local nodes = Tree.Nodes()
  for id in pairs(named) do
    named[id] = nil
  end
  local sign = string.sub(value or "", 1, 1)
  for id in string.gmatch(string.sub(value or "", 2), "[^,]+") do
    named[id] = true
  end
  for i = 1, #nodes do
    local inNamed, at = false, i
    while at and not inNamed do
      inNamed, at = named[nodes[at].id] == true, nodes[at].parent
    end
    shown[i] = nodes[i].leaf and (sign == "+" and inNamed or sign ~= "+" and not inNamed)
  end
  Counts(nodes)
  return nodes
end

-- The value of `shown`: the shorter of the highest whole shown nodes and the highest whole hidden ones.
local function Write(nodes)
  Counts(nodes)
  local plus, minus, all = {}, {}, true
  for i = 1, #nodes do
    local parent = nodes[i].parent
    all = all and (parent ~= nil or full[i])
    if full[i] and not (parent and full[parent]) then
      plus[#plus + 1] = nodes[i].id
    elseif empty[i] and not (parent and empty[parent]) then
      minus[#minus + 1] = nodes[i].id
    end
  end
  if all then
    return ""
  elseif #plus < #minus then
    return "+" .. table.concat(plus, ",")
  end
  return "-" .. table.concat(minus, ",")
end

function Tree.Count(value, at)
  local nodes = Read(value)
  local on, all = 0, 0
  for i = 1, #nodes do
    if nodes[i].leaf and (at == nil or Under(nodes, i, at)) then
      all, on = all + 1, on + (shown[i] and 1 or 0)
    end
  end
  return on, all
end

function Tree.Toggle(value, at)
  local nodes = Read(value)
  local to = not full[at]
  for i = 1, #nodes do
    if nodes[i].leaf and Under(nodes, i, at) then
      shown[i] = to
    end
  end
  local any = false
  for i = 1, #nodes do
    any = any or shown[i] == true
  end
  return any and Write(nodes) or value
end

function Tree.Only(value, at)
  local nodes = Read(value)
  for i = 1, #nodes do
    shown[i] = nodes[i].leaf and Under(nodes, i, at)
  end
  return Write(nodes)
end

local function Single(value)
  if (value or "") == "" then
    return 0
  end
  local nodes = Read(value)
  local on, single = 0, nil
  for i = 1, #nodes do
    on = on + (nodes[i].leaf and shown[i] and 1 or 0)
  end
  for i = #nodes, 1, -1 do
    if full[i] and leaves[i] == on and nodes[i].key then
      single = i                -- (the highest such node: a header before its one category)
    end
  end
  return single
end

function Tree.Search(value)
  local at = Single(value)
  if at == 0 then
    return nil, nil
  elseif not at then
    return false
  end
  return Tree.Nodes()[at].key, Tree.Nodes()[at].sub
end

function Tree.FromSearch(search)
  if type(search[Tree.KEY]) == "string" then
    return search[Tree.KEY]
  end
  local nodes, key = Tree.Nodes(), search.SearchCategory
  for i = 1, #nodes do
    if nodes[i].key == key and (nodes[i].sub == search.SearchSubcategory or search.SearchSubcategory == nil) then
      return "+" .. nodes[i].id
    end
  end
  return ""
end

local function Clear(t)
  for key in pairs(t) do
    t[key] = nil
  end
end

-- Fills ok with the filings shown: each shown node's, and each no node has whose category's own node is shown (the
-- game's test names the subcategory of an item's type where its category made none for that type, its one type
-- making its one subcategory All: a bow, a restoration staff, a food or a drink recipe;
-- tradinghousecategories_shared.lua:282-285, :378, :726).
local function Shown(nodes, ok)
  Clear(noded)
  Clear(whole)
  for i = 1, #nodes do
    local node = nodes[i]
    if node.filing then
      local code = Answers.FilingCode(node.filing)
      ok[code or 0], noded[node.filing] = code and not empty[i] or nil, true
      if not (node.parent and nodes[node.parent].key == node.key) then
        whole[node.key] = not empty[i]          -- (a category's own node: under it, all its subcategories')
      end
    end
  end
  local code, text = 1, Answers.Filing(1)
  while text do
    local slash = not noded[text] and string.find(text, "/", 1, true)
    if slash and whole[string.sub(text, 1, slash - 1)] then
      ok[code] = true
    end
    code, text = code + 1, Answers.Filing(code + 1)
  end
end

-- Fills cats with the Market's categories of the headers an item the tree cannot place goes by (its filing never
-- asked, or none: the game's test of every consumable takes nothing): under a "-" each header not hidden whole,
-- under a "+" each shown whole, so what is not known keeps the value's sign.
local function Held(nodes, value, cats)
  local plus, seen = string.sub(value, 1, 1) == "+", {}
  for i = 1, #nodes do
    if nodes[i].depth == 1 and (plus and full[i] or not plus and not empty[i]) then
      local holds = TradeSearch.Holds(nodes[i].header)
      for k = 1, #holds do
        if not seen[holds[k]] then
          seen[holds[k]], cats[#cats + 1] = true, holds[k]
        end
      end
    end
  end
end

function Tree.Filed(value, ok, cats)
  Clear(ok)
  for i = #cats, 1, -1 do
    cats[i] = nil
  end
  if (value or "") == "" or not Tree.Present() then
    return false
  end
  local nodes = Read(value)
  Shown(nodes, ok)
  Held(nodes, value, cats)
  return true
end

-- A node's path: its header's words, its category's, its own.
local function Path(nodes, at)
  local path = nodes[at].label
  local parent = nodes[at].parent
  while parent do
    path = nodes[parent].label .. " / " .. path
    parent = nodes[parent].parent
  end
  return path
end

function Tree.Words(value)
  if (value or "") == "" or not Tree.Present() then
    return "All"
  end
  local at = Single(value)
  local nodes = Tree.Nodes()
  if at and at > 0 then
    return Path(nodes, at)
  end
  for i = #ids, 1, -1 do
    ids[i] = nil
  end
  for id in string.gmatch(string.sub(value, 2), "[^,]+") do
    ids[#ids + 1] = id
  end
  if #ids <= 2 then
    for i = 1, #ids do
      for k = 1, #nodes do
        if nodes[k].id == ids[i] then
          ids[i] = nodes[k].label
        end
      end
    end
    return (string.sub(value, 1, 1) == "-" and "All but " or "") .. table.concat(ids, " + ")
  end
  local on, all = Tree.Count(value)
  return Text.Count(on) .. " of " .. Text.Count(all)
end

GM.MarketTree = Tree
