-- Share the build card through a chat link (/kbs). The link carries the whole card, and LibChatMessage
-- keeps it clickable. Whoever clicks it needs this addon.
local KEBP = KozyEsoBuildPort

local LINK_TYPE = "kzbuild"
-- The number changes only when old versions can no longer read the link. New fields go at the end (see walk).
local VERSION = 3
local CHAT_LIMIT = 350
local SHORT = "|H%d:" .. LINK_TYPE .. ":share|h.-|h"
local pending -- the build waiting in the chat input
local CHARS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
-- Health, recovery, magicka, recovery, stamina, recovery, weapon and spell damage, weapon and spell
-- critical (tenths of a percent), physical and spell penetration, spell and physical resistance.
local STAT_BITS = { 17, 14, 17, 14, 17, 14, 15, 15, 10, 10, 16, 16, 17, 17, 9 }

-- Numbers as a bit stream, six bits per character.
local function writer()
  local out, value, size = {}, 0, 0
  local function bit(b)
    value, size = value * 2 + b, size + 1
    if size == 6 then
      out[#out + 1] = CHARS:sub(value + 1, value + 1)
      value, size = 0, 0
    end
  end
  local function put(number, width)
    number = math.max(0, math.min(math.floor(number), 2 ^ width - 1))
    for i = width - 1, 0, -1 do bit(math.floor(number / 2 ^ i) % 2) end
    return number
  end
  local function done()
    while size > 0 do bit(0) end
    return table.concat(out)
  end
  return put, done
end

local function reader(text)
  local position, complete = 0, true
  local function get(_, width)
    local number = 0
    for _ = 1, width do
      local at = math.floor(position / 6) + 1
      local char = text:sub(at, at)
      local index = char ~= "" and CHARS:find(char, 1, true)
      local b = 0
      if index then b = math.floor((index - 1) / 2 ^ (5 - position % 6)) % 2 else complete = false end
      number, position = number * 2 + b, position + 1
    end
    return number
  end
  return get, function() return complete end, function() return position < #text * 6 end
end

local function itemFields(link)
  local fields = {}
  for number in (link:match("|H%d:item:([^|]*)|h") or ""):gmatch("%d+") do fields[#fields + 1] = tonumber(number) end
  return fields
end

-- Only the fields that change what a piece or a potion is: id, quality, level, enchant, trait, style, effects.
local function itemLink(f)
  return string.format("|H1:item:%d:%d:%d:%d:%d:%d:%d:0:0:0:0:0:0:0:0:%d:0:0:0:10000:%d|h|h",
    f[1], f[2], f[3], f[4] or 0, f[5] or 0, f[6] or 0, f[7] or 0, f[16] or 0, f[21] or 0)
end

-- One description of the format for both ways: io(value, width) writes the value, or ignores it and reads one.
local function walk(card, io, extended)
  local function optional(value, width)
    value = value or 0
    if io(value ~= 0 and 1 or 0, 1) == 0 then return 0 end
    return io(value, width)
  end

  card.classId = io(card.classId or 0, 8)
  card.raceId = io(card.raceId or 0, 5)
  card.gender = io(card.gender or 0, 2)
  card.cp = io(card.cp or 0, 12)
  card.rank = io(card.rank or 0, 6)
  card.back = io(card.back and 1 or 0, 1) == 1
  card.mundus = optional(card.mundus, 19)

  -- Gear repeats itself: the same quality, style and glyphs from one piece to the next cost a few bits.
  local quality, style, glyphs = { 0, 0 }, 0, {}
  local function enchant(f)
    local seen
    for i, g in ipairs(glyphs) do
      if g[1] == f[4] and g[2] == f[5] and g[3] == f[6] then seen = i end
    end
    if io(seen and 1 or 0, 1) == 1 then
      local g = glyphs[io((seen or 1) - 1, 4) + 1] or { 0, 0, 0 }
      f[4], f[5], f[6] = g[1], g[2], g[3]
    else
      f[4], f[5], f[6] = io(f[4] or 0, 19), io(f[5] or 0, 10), io(f[6] or 0, 7)
      glyphs[#glyphs + 1] = { f[4], f[5], f[6] }
    end
  end
  for i = 1, 14 do
    local f = itemFields(card.gear[i] or "")
    if io(f[1] and 1 or 0, 1) == 1 then
      f[1] = io(f[1] or 0, 19)
      if io((f[2] == quality[1] and f[3] == quality[2]) and 1 or 0, 1) == 1 then
        f[2], f[3] = quality[1], quality[2]
      else
        f[2], f[3] = io(f[2] or 0, 10), io(f[3] or 0, 7)
        quality = { f[2], f[3] }
      end
      if io((f[4] or 0) > 0 and 1 or 0, 1) == 1 then enchant(f) else f[4], f[5], f[6] = 0, 0, 0 end
      f[7] = optional(f[7], 6)
      if io(f[16] == style and 1 or 0, 1) == 0 then style = io(f[16] or 0, 10) end
      f[16], f[21] = style, 0
      card.gear[i] = itemLink(f)
    else
      card.gear[i] = ""
    end
  end

  for b = 1, 2 do
    card.bars[b] = card.bars[b] or {}
    for i = 1, 6 do
      local entry = card.bars[b][i] or {}
      local kind = io(entry.crafted and 2 or ((entry.id or 0) > 0 and 1 or 0), 2)
      if kind == 2 then
        local scripts = entry.scripts or {}
        card.bars[b][i] = {
          crafted = io(entry.crafted or 0, 6),
          scripts = { io(scripts[1] or 0, 8), io(scripts[2] or 0, 8), io(scripts[3] or 0, 8) },
        }
      else
        card.bars[b][i] = { id = kind == 1 and io(entry.id or 0, 19) or 0 }
      end
    end
  end

  for i, width in ipairs(STAT_BITS) do card.stats[i] = io(card.stats[i] or 0, width) end

  -- A potion or a poison: the item and the effects it was crafted with.
  local function consumable(link)
    local f = itemFields(link or "")
    if io(f[1] and 1 or 0, 1) == 0 then return "" end
    f[1], f[2], f[3] = io(f[1] or 0, 19), io(f[2] or 0, 10), io(f[3] or 0, 7)
    f[21] = optional(f[21], 24)
    f[16] = optional(f[16], 10)
    f[4], f[5], f[6], f[7] = 0, 0, 0, 0
    return itemLink(f)
  end
  card.potion = consumable(card.potion)
  card.food = optional(card.food, 19)

  for i = 1, 8 do
    local star = card.stars[i] or {}
    local id = optional(star.id, 10)
    card.stars[i] = id > 0 and { id = id, points = io(star.points or 0, 8) } or nil
  end
  for i = 1, 3 do
    local id = optional(card.masteries[i], 19)
    card.masteries[i] = id > 0 and id or nil
  end
  for i = 1, 3 do
    local id = optional(card.lines[i], 10)
    card.lines[i] = id > 0 and id or nil
  end

  -- Added in 0.13.3, after everything 0.13.2 reads: it stops here and ignores the rest, so both versions open
  -- each other's links. Later additions go at the end.
  if not extended() then return end
  local attributes = card.attributes or {}
  card.attributes = { io(attributes[1] or 0, 7), io(attributes[2] or 0, 7), io(attributes[3] or 0, 7) }
  local poisons = card.poisons
  -- The same poison on both bars is common: one bit instead of the whole item. Compared before either is rewritten.
  local same = io(poisons[1] == poisons[2] and 1 or 0, 1) == 1
  poisons[1] = consumable(poisons[1])
  poisons[2] = same and poisons[1] or consumable(poisons[2])
end

local function encode(card)
  local put, done = writer()
  put(VERSION, 4)
  walk(card, put, function() return put(1, 1) == 1 end)
  return done()
end

-- The card, or nil and what to tell the reader: the text comes from another player.
local function decode(text)
  local get, complete, left = reader(text)
  local version = get(0, 4)
  if version < VERSION then return nil, "this link comes from an old version of the addon: ask the sender to update it." end
  if version > VERSION then return nil, "this link comes from a newer version: update your addon." end
  local card = { gear = {}, bars = {}, stats = {}, stars = {}, masteries = {}, lines = {}, poisons = { "", "" } }
  -- A link from 0.13.2 ends before the additions: nothing left, or only the zeros that fill the last character.
  walk(card, get, function() return left() and get(0, 1) == 1 end)
  if not complete() then return nil, "this build link is incomplete, ask for it again." end
  return card
end

local function makeLink(card, limit)
  local function name(value) return value and value ~= "" and (value:gsub("[|:]", "")) or "_" end
  local names = { name(card.character), name(card.account), name(card.build) }
  -- A copy: dropping the styles to make room must not change the build for a later try.
  local copy = {}
  for key, value in pairs(card) do copy[key] = value end
  copy.gear = {}
  for i, item in ipairs(card.gear) do copy.gear[i] = item end
  copy.poisons = { card.poisons[1], card.poisons[2] } -- rewritten while encoding
  card = copy
  local payload = encode(card)
  local function link()
    return ZO_LinkHandler_CreateLink("Build", nil, LINK_TYPE, payload, names[1], names[2], names[3])
  end
  local function fits() return #link() <= limit end
  -- A message holds 350 characters, your text included. If the build does not fit, drop in this order: the sender's @ (the chat
  -- already shows it), the item styles (some icons turn generic), the build name, the character name.
  if not fits() then names[2] = "_" end
  if not fits() then
    for i, item in ipairs(card.gear) do
      local f = itemFields(item)
      if f[1] then
        f[16] = 0
        card.gear[i] = itemLink(f)
      end
    end
    payload = encode(card)
  end
  if not fits() then names[3] = "_" end
  if not fits() then names[1] = "_" end
  return fits() and link() or nil
end

-- The game cuts a link on screen after about 250 characters and a build is longer. The message arrives whole,
-- so the chat shows a short numbered link instead, and the data is kept here (saved, for the chat history).
local KEPT = 30
local function remember(data)
  local saved = KEBP.SavedVars()
  saved.links = saved.links or { last = 0 }
  local links = saved.links
  for key = links.last, math.max(1, links.last - KEPT + 1), -1 do
    if links[key] == data then return key end
  end
  links.last = links.last + 1
  links[links.last] = data
  links[links.last - KEPT] = nil
  return links.last
end

local function onLinkClicked(link, button)
  local data = link:match("|H%d:" .. LINK_TYPE .. ":([^|]*)|h")
  if not data or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
  local key = tonumber(data)
  if key then
    local links = KEBP.SavedVars().links
    data = links and links[key]
    if not data then
      KEBP.Say("this build link is too old, ask for it again.")
      return true
    end
  end
  local parts = {}
  for part in data:gmatch("[^:]+") do parts[#parts + 1] = part end
  local card, problem = decode(parts[1] or "")
  if not card then
    KEBP.Say(problem)
    return true
  end
  local function name(value) return value ~= "_" and value or nil end
  card.character, card.account, card.build = name(parts[2]), name(parts[3]), name(parts[4])
  KEBP.ShowCard(card, true)
  return true
end

-- The input box cannot draw a link that long either: it gets a short one, swapped for the real one on Enter.
local function beforeSend(chat)
  local text = chat.textEntry:GetText()
  local short = text:match(SHORT)
  if not short then return end
  local link = pending and makeLink(pending, CHAT_LIMIT - (#text - #short))
  local full = link and text:gsub(SHORT, function() return link end)
  if not full or #full > CHAT_LIMIT then
    KEBP.Say(pending and "no room left for the build: shorten your message." or "type /kbs again.")
    return true -- nothing is sent, the text stays in the input box
  end
  chat.textEntry:SetText(full)
end

function KEBP.ShareCard(saved)
  local card = saved or KEBP.CollectCard() -- /kbs and the live card send the character as it is now
  if not makeLink(card, CHAT_LIMIT) then
    KEBP.Say("this build is too long for a chat message.")
    return
  end
  pending = card
  CHAT_SYSTEM.textEntry:InsertLink(ZO_LinkHandler_CreateLink("Build", nil, LINK_TYPE, "share"))
end

function KEBP.InitShare()
  ZO_PreHook(SharedChatSystem, "SubmitTextEntry", beforeSend)
  LibChatMessage:RegisterCustomChatLink(LINK_TYPE, function(_, linkType, data, displayText)
    return "|c8b5cf6" .. ZO_LinkHandler_CreateLinkWithoutBrackets(displayText, nil, linkType, remember(data)) .. "|r"
  end)
  LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_CLICKED_EVENT, onLinkClicked)
  LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, onLinkClicked)
end
