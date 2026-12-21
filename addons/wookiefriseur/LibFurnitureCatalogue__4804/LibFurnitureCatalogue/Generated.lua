-- Reads and decodes GeneratedDatabase.lua + GeneratedConstants.lua

local LFC = LibFurnitureCatalogue
local data, vocabulary = assert(LFCGeneratedDatabase), assert(LFCGeneratedConstants)
local constants = LFC.Internal.Constants
local src = constants.ItemSources
local generated = {}
local containers = {}
LFC.Internal.Generated = generated

local currencies = {
  GOLD = CURT_MONEY,
  AP = CURT_ALLIANCE_POINTS,
  TEL_VAR = CURT_TELVAR_STONES,
  WRIT_VOUCHERS = CURT_WRIT_VOUCHERS,
  CROWNS = CURT_CROWNS,
  CROWN_GEMS = CURT_CROWN_GEMS,
  SEALS = CURT_ENDEAVOR_SEALS,
  UNDAUNTED_KEYS = CURT_UNDAUNTED_KEYS,
  ARCHIVAL_FORTUNES = CURT_ARCHIVAL_FORTUNES,
  TRADE_BARS = CURT_TRADE_BARS,
}
local kinds = {
  recipe = src.CRAFTING,
  luxury = src.LUXURY,
  writ_vendor = src.ROLIS,
  pvp_vendor = src.PVP,
  event_drop = src.FESTIVAL_DROP,
  event_vendor = src.FESTIVAL_DROP,
  crown_crate = src.CROWN,
  crown_store = src.CROWN,
  drop = src.DROP,
  quest_reward = src.QUEST,
  dungeon_drop = src.DUNGEON,
  housing = src.CROWN,
  companion = src.QUEST,
  guild_gift = src.DROP,
  tome_pack = src.TOMES,
  ignored = src.IGNORED,
}
local drops = {
  chest = src.CHEST,
  dark_brotherhood = src.DROP,
  tales_of_tribute = src.QUEST,
  wardrobe = src.STEAL_CONTAINER,
  cabinet = src.STEAL_CONTAINER,
  safebox = src.STEAL_CONTAINER,
  fish = src.FISHING,
  steal = src.STEAL_CONTAINER,
  pickpocket = src.PICKPOCKET,
  harvest = src.HARVEST,
  scryable = src.ANTIQUITY,
}
local categories = {
  chest = SI_FURC_SRC_CHESTS,
  safebox = SI_FURC_SRC_SAFEBOX,
  fish = SI_FURC_SRC_FISH,
  steal = SI_FURC_SRC_STEAL,
  pickpocket = SI_FURC_SRC_PICK,
  harvest = SI_FURC_SRC_HARVEST,
  scryable = SI_FURC_SRC_SCRYING,
  tales_of_tribute = SI_FURC_SRC_TOT,
  dark_brotherhood = SI_FURC_DB,
  wardrobe = SI_FURC_SRC_WARDROBE,
  cabinet = SI_FURC_SRC_CABINET,
}
local enumFields = vocabulary.sourceVocabularies
local fieldNames = {
  skill_line = "skillLine",
  skill_rank = "skillRank",
  part_of = "partOf",
  npc_class = "npcClass",
  npc_group = "note",
  tome = "itemPack",
}
local function symbol(group, id)
  return assert(vocabulary.symbols[group][id], "unknown generated vocabulary id")
end
local function resolve(group, id)
  if type(id) == "table" then
    local result = {}
    for i, member in ipairs(id) do
      result[i] = resolve(group, member)
    end
    return result
  end
  local meta = assert(vocabulary.metadata[group][id], "missing generated game identifier")
  return meta.zone or meta.item or meta.crate or meta.skill_line or assert(_G[meta.si], meta.si)
end
local function placements(values)
  if not values then
    return
  end
  local result = {}
  for i, value in ipairs(values) do
    result[i] = {
      location = value[1] and resolve("locations", value[1]),
      place = value[2] and resolve("places", value[2]),
      note = value[3],
    }
  end
  return result
end
local noteIds = {}
for id, key in ipairs(vocabulary.symbols.note_strings or {}) do
  noteIds[id] = assert(_G[key], key)
end
local function note(value)
  if type(value) == "table" then
    if value[1] then
      local parts = {}
      for i, part in ipairs(value) do
        parts[i] = note(part)
      end
      return parts
    end
    if value.zone then
      return { zone = resolve("locations", value.zone) }
    elseif value.npc then
      return { npc = resolve("vendors", value.npc) }
    elseif value.event then
      return resolve("events", value.event)
    elseif value.craft then
      return { craft = value.craft }
    end
    return { item = assert(value.item, "unknown note reference") }
  end
  if type(value) == "number" then
    return assert(noteIds[value], "unknown generated note")
  end
  if value == "LEVELUP_REWARD" then
    return SI_FURC_SRC_LVLUP
  end
  if constants.NpcIds[value] then
    return { npc = constants.NpcIds[value] }
  end

  -- Keep the plaintext' name out of your xhuthing mouth! 🙂👏
  if type(value) == "string" and value:find("^SI_") then
    return rawget(_G, value) or value
  end
  return value
end

local ROW = { sources = 1, version = 2, blueprint = 3 }
local FIRST_RECORD = 4

local RECORD = { type = 1, version = 2, cost = 3, last_seen = 4, rarity = 5, container = 6, blueprint = 7 }

-- Must fit the layout published by the generator (just in case someone changes the order without changing it here too)
local function assertLayout(columns, names, what)
  assert(names, "generated constants lack the " .. what .. " layout")
  local count = 0
  for name, column in pairs(columns) do
    count = count + 1
    assert(names[column] == name, "generated " .. what .. " layout mismatch at " .. name)
  end
  assert(#names == count, "generated " .. what .. " layout mismatch")
end
assertLayout(ROW, vocabulary.rowFields, "row")
assertLayout(RECORD, vocabulary.recordFields, "record")
assert(
  FIRST_RECORD == #vocabulary.rowFields + 1 and vocabulary.sourceFieldOffset == #vocabulary.recordFields,
  "generated source fields do not follow the record head"
)
local sourceColumn = {}
for i, name in ipairs(vocabulary.sourceFields) do
  sourceColumn[name] = vocabulary.sourceFieldOffset + i
end
local function decode(record)
  local kind = symbol("source_types", record[RECORD.type])
  local fields = {}
  for name, column in pairs(sourceColumn) do
    fields[name] = record[column]
  end
  local subtype = fields.subtype and symbol(kind .. "_subtypes", fields.subtype)
  local source = { type = kinds[kind] }
  if kind == "vendor" then
    source.type = subtype == "home_goods" and src.HOME_GOODS
      or subtype == "achievement" and src.ACHIEVEMENT
      or src.VENDOR
  elseif kind == "drop" then
    source.type = drops[subtype] or src.DROP
    if subtype == "wardrobe" or subtype == "cabinet" or subtype == "safebox" then
      source.containerKind = categories[subtype]
    else
      source.category = categories[subtype]
    end
  elseif kind == "crown_store" and subtype == "housing_editor" then
    source.type = src.EDITOR
  elseif kind == "quest_reward" and subtype == "daily" then
    source.category = SI_FURC_SRC_QUEST_DAILY
  end
  for field, value in pairs(fields) do
    local target = fieldNames[field] or field
    if enumFields[field] and field ~= "companion" then
      source[target] = resolve(enumFields[field], value)
    elseif field == "locations" then
      source.locations = placements(value)
    elseif field == "note" then
      source.note = note(value)
    elseif field ~= "subtype" and field ~= "companion" then
      source[target] = type(value) == "table" and ZO_DeepTableCopy(value) or value
    end
  end
  if source.packs and type(source.packs) ~= "table" then
    source.packs = { source.packs }
  end
  if not source.locations and fields.vendor then
    source.locations = placements(vocabulary.vendorLocations[fields.vendor])
  end
  if kind == "guild_gift" then
    source.category = SI_FURC_SRC_PLAYER_GUILD
  end
  if kind == "companion" then
    local names = {
      AZANDAR = "Azandar",
      EMBER = "Ember",
      ISOBEL = "Isobel",
      SHARP_AS_NIGHT = "Sharp-as-Night",
      TANLORIN = "Tanlorin",
      ZERITH_VAR = "Zerith-var",
    }
    source.note = assert(names[symbol("companions", fields.companion)]) .. " rapport"
  end
  if record[RECORD.rarity] then
    local rarity = symbol("rarities", record[RECORD.rarity])
    source.rarity = rarity == "rare" and SI_FURC_RARITY_RARE
      or rarity == "extremely_rare" and SI_FURC_RARITY_EXTREMELYRARE
      or nil
  end
  return source, kind
end

-- A blueprint this client cannot resolve is not in this game version yet/anymore (PTS data on live / removed item)
local blueprintsExist = {}
local function blueprintExists(blueprintId)
  local exists = blueprintsExist[blueprintId]
  if exists == nil then
    local _, resolved = LFC.Internal.Build.ResolveRecipe(blueprintId)
    exists = resolved ~= nil
    blueprintsExist[blueprintId] = exists
  end
  return exists
end

---@return integer? blueprintId nil when the row has none or this client does not have it
local function rowBlueprint(row)
  local blueprint = row[ROW.blueprint]
  return blueprint ~= 0 and blueprintExists(blueprint) and blueprint or nil
end

local function recordsFor(id, active)
  local row = data.items[id]
  if not row then
    return data.rumours[id] and { { source = { type = src.RUMOUR } } } or {}
  end
  active = active or {}
  assert(not active[id], "generated container cycle")
  active[id] = true
  local result, crafting = {}, {}
  local itemBlueprint = row[ROW.blueprint] ~= 0 and row[ROW.blueprint]
  for i = FIRST_RECORD, #row do
    local record = row[i]
    local first = #result + 1
    local source, kind = decode(record)
    local blueprint = record[RECORD.blueprint] or (kind == "recipe" and itemBlueprint)
    if blueprint and kind ~= "container" and not blueprintExists(blueprint) then
    elseif kind == "container" then
      for _, parent in ipairs(recordsFor(source.partOf, active)) do
        parent.source.partOf = source.partOf
        result[#result + 1] = parent
      end
    else
      assert(source.type, "unknown generated source")
      if #record[RECORD.cost] == 0 then
        result[#result + 1] = { source = source, lastSeen = record[RECORD.last_seen] }
      else
        for _, cost in ipairs(record[RECORD.cost]) do
          local currency = assert(currencies[symbol("currencies", cost[1])], "unsupported game currency")
          local origin = ZO_DeepTableCopy(source)
          if kind == "crown_store" and currency == CURT_TRADE_BARS then
            origin.type = src.BAZAAR
          end
          result[#result + 1] =
            { source = origin, cost = { currency = currency, amount = cost[2] }, lastSeen = record[RECORD.last_seen] }
        end
      end
    end
    if record[RECORD.blueprint] and kind ~= "recipe" then
      for j = first, #result do
        local copy = ZO_DeepTableCopy(result[j])
        copy.source.type = src.CRAFTING
        crafting[#crafting + 1] = copy
      end
    end
  end
  if #crafting > 0 then
    for i = #result, 1, -1 do
      if result[i].source.type == src.CRAFTING then
        table.remove(result, i)
      end
    end
    for _, offer in ipairs(crafting) do
      result[#result + 1] = offer
    end
  end
  active[id] = nil
  table.sort(result, function(a, b)
    return (constants.SOURCE_PRIORITY[a.source.type] or math.huge)
      < (constants.SOURCE_PRIORITY[b.source.type] or math.huge)
  end)
  return result
end
generated.Records = recordsFor
-- A rumour with a blueprint is keyed by the blueprint in the data, but listed under its furnishing like any other row
local rumourFurnishings = {}
for blueprint in pairs(data.rumours) do
  local furnishing = data.blueprints[blueprint]
  if furnishing and furnishing ~= 0 then
    rumourFurnishings[furnishing] = blueprint
  end
end

function generated.Key(id)
  if data.items[id] or rumourFurnishings[id] then
    return id
  end
  local target = data.blueprints[id]
  if target and target ~= 0 then
    return target
  end
  if data.rumours[id] then
    return id
  end
end

local function bucket(table_, version, source)
  table_[version] = table_[version] or {}
  if source then
    table_[version][source] = table_[version][source] or {}
    return table_[version][source]
  end
  return table_[version]
end
function generated.Install()
  local build = LFC.Internal.Build
  blueprintsExist = {}
  LFC.Internal.IgnoredItems = {}
  FurC.MiscItemSources, FurC.LuxuryFurnisher, FurC.Rolis, FurC.Faustina = {}, {}, {}, {}
  containers = {}
  FurC.Books = {}
  FurC.AchievementVendors, FurC.HomeGoodsFurnisher, FurC.PVP = {}, {}, {}
  FurC.CrownStore, FurC.Antiquities, FurC.Justice, FurC.Fishing = {}, {}, {}, {}
  for id, row in pairs(data.items) do
    local mask = 0
    local records = recordsFor(id)
    for _, record in ipairs(records) do
      mask = build.AddSource(mask, record.source.type)
      if record.source.type == src.IGNORED then
        LFC.Internal.IgnoredItems[id] = true
      end
      local compatibility = ZO_DeepTableCopy(record.source)
      compatibility.type = nil
      if compatibility.locations then
        local zones = {}
        for _, place in ipairs(compatibility.locations) do
          if place.location then
            zones[#zones + 1] = place.location
          end
          compatibility.place = compatibility.place or place.place
        end
        compatibility.locations = #zones > 1 and zones or nil
        compatibility.location = #zones == 1 and zones[1] or nil
      end
      if record.cost then
        compatibility.itemPrice, compatibility.currency = record.cost.amount, record.cost.currency
      end
      compatibility.itemDate = record.lastSeen
      if record.source.vendor == constants.NpcIds.MAGES_MYSTIC and not record.source.achievement then
        bucket(FurC.Books, row[ROW.version])[id] = compatibility
      end
      if
        record.source.vendor
        and record.source.locations
        and (
          record.source.type == src.VENDOR
          or record.source.type == src.ACHIEVEMENT
          or record.source.type == src.HOME_GOODS
        )
      then
        local vendors = record.source.type == src.HOME_GOODS and FurC.HomeGoodsFurnisher or FurC.AchievementVendors
        for _, place in ipairs(record.source.locations) do
          local zone = place.location or place.place
          if zone then
            local locations = bucket(vendors, row[ROW.version], zone)
            locations[record.source.vendor] = locations[record.source.vendor] or {}
            locations[record.source.vendor][id] = compatibility
          end
        end
      end
      local view = bucket(FurC.MiscItemSources, row[ROW.version], record.source.type)
      view[id] = view[id] or compatibility
      if record.source.type == src.LUXURY then
        bucket(FurC.LuxuryFurnisher, row[ROW.version])[id] = compatibility
      end
      if record.source.type == src.ROLIS then
        local vendor = record.source.vendor == constants.NpcIds.FAUSTINA and FurC.Faustina or FurC.Rolis
        bucket(vendor, row[ROW.version])[row[ROW.blueprint] ~= 0 and row[ROW.blueprint] or id] = compatibility
      end
    end
    local blueprint = rowBlueprint(row)
    if blueprint then
      mask = build.AddSource(mask, src.CRAFTING)
    end
    if mask ~= 0 or row[ROW.blueprint] == 0 then
      build.Upsert(id, { sources = mask, version = row[ROW.version], blueprint = blueprint })
    else
      -- keep rumour item, even if its blueprint is gone
      build.Upsert(id, { origin = src.RUMOUR, version = row[ROW.version] })
    end
    for i = FIRST_RECORD, #row do
      if row[i][RECORD.container] then
        containers[id] = { kind = vocabulary.containerKinds[row[i][RECORD.container]], contents = {} }
      end
    end
  end
  for id, row in pairs(data.items) do
    for i = FIRST_RECORD, #row do
      local parent = row[i][sourceColumn.part_of]
      local container = parent and containers[parent]
      if container then
        table.insert(container.contents, row[i][RECORD.blueprint] or id)
      end
    end
  end
  for _, container in pairs(containers) do
    table.sort(container.contents)
  end
  FurC.BookCollections, FurC.FurnishingFolios = {}, {}
  local byKind = { books = FurC.BookCollections, folio = FurC.FurnishingFolios }
  for id, container in pairs(containers) do
    local target = byKind[container.kind]
    if target then
      target[id] = { contents = ZO_DeepTableCopy(container.contents) }
    end
  end
  for id, version in pairs(data.rumours) do
    local furnishing = data.blueprints[id]
    if furnishing and furnishing ~= 0 then
      -- blueprint paired with furnishing only when this client has it, without it the furnishing is still a rumour
      build.Upsert(
        furnishing,
        { origin = src.RUMOUR, version = version, blueprint = blueprintExists(id) and id or nil }
      )
    else
      build.Upsert(id, { origin = src.RUMOUR, version = version })
    end
  end
end

function generated.Container(id)
  local container = containers[id]
  return container and ZO_DeepTableCopy(container) or nil
end
