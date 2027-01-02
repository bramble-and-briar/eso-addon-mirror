-- DB read path: Find, ingredient/material queries, per-source description renderers

local FC = FurC
FC.DBQuery = FC.DBQuery or {}
local this = FC.DBQuery
LibFurnitureCatalogue.Internal.Query = this

local LFC = LibFurnitureCatalogue
local src = LFC.Internal.Constants.ItemSources

local getItemId = LFC.Internal.Format.GetItemId
local getItemLink = LFC.Internal.Format.GetItemLink
local getItemName = LFC.Internal.Format.GetItemName
local stripText = LFC.Internal.Format.stripTxt
local strPrice = LFC.Internal.Format.FormatPrice
local STRIP_CONTROL = LFC.Internal.Format.STRIP_CONTROL

local resolvers = LFC.Internal.Constants.Resolvers
local resolveEvent = resolvers.Event
local resolveNpc = resolvers.Npc
local resolveNpcClass = resolvers.NpcClass
local resolveNpcGroup = resolvers.NpcGroup
local resolvePlace = resolvers.Place
local resolveSkillLine = resolvers.SkillLine
local resolveZone = resolvers.Zone
local resolveCrate = resolvers.Crate

local db = LFC.Internal.DB
local ensureDB = LFC.Internal.Build.EnsureDB
local parseFurnitureItem = LFC.Internal.Build.ParseFurnitureItem
local parseBlueprint = LFC.Internal.Build.ParseBlueprint
local primarySource = LFC.Internal.Build.PrimarySource
local eachSource = LFC.Internal.Build.EachSource
local sourceMask = LFC.Internal.Build.SourceMask

---The row's best-ranked source, for ordering records and picking the line that describes an item
---@param recipeArray FurCEntry|table
---@return integer? origin
local function originOf(recipeArray)
  local sources = recipeArray and recipeArray.sources
  return (sources and primarySource(sourceMask(sources))) or nil
end
this.OriginOf = originOf
local SOURCE_PRIORITY = LFC.Internal.Constants.SOURCE_PRIORITY

-- single-entry memo for find
local lastLink = nil
local recipeArray = nil
local lastKey = nil
local memoRevision = nil

---Same lookup as `find`, but also hands back the id the entry is stored under (only worth calling when you need that id)
--- A blueprint resolves to the crafted item's entry
---@param itemOrBlueprintLink string|integer item link, blueprint link, or itemId
---@return FurCEntry entry the entry, or `{}` if unknown
---@return integer? key the crafted item's id (not the blueprint). nil when unknown
local function findWithKey(itemOrBlueprintLink)
  ensureDB()
  if tonumber(itemOrBlueprintLink) == itemOrBlueprintLink then
    itemOrBlueprintLink = getItemLink(itemOrBlueprintLink)
  end
  if nil == itemOrBlueprintLink or #itemOrBlueprintLink == 0 then
    return {}
  end

  if itemOrBlueprintLink == lastLink and nil ~= recipeArray and memoRevision == LFC.Internal.DBRevision then
    return recipeArray, lastKey
  else
    recipeArray, lastKey = nil, nil
    lastLink = itemOrBlueprintLink
  end

  local generatedKey = LFC.Internal.Generated.Key(getItemId(itemOrBlueprintLink))
  if generatedKey then
    recipeArray, lastKey = db[generatedKey], generatedKey
  elseif IsItemLinkFurnitureRecipe(itemOrBlueprintLink) then
    recipeArray, lastKey = parseBlueprint(itemOrBlueprintLink)
  elseif IsItemLinkPlaceableFurniture(itemOrBlueprintLink) then
    recipeArray, lastKey = parseFurnitureItem(itemOrBlueprintLink)
  else
    local itemId = getItemId(itemOrBlueprintLink)
    if itemId ~= nil and tonumber(itemId) > 0 then
      recipeArray = db[itemId]
      lastKey = recipeArray and itemId or nil
    end
  end

  memoRevision = LFC.Internal.DBRevision
  return recipeArray or {}, lastKey
end
this.FindWithKey = findWithKey

---DB entry for an item/blueprint, builds DB on first use. The normal lookup to reach for
---@param itemOrBlueprintLink string|integer item link, blueprint link, or itemId
---@return FurCEntry entry the entry, or `{}` if unknown
local function find(itemOrBlueprintLink)
  return (findWithKey(itemOrBlueprintLink))
end
this.Find = find

---Which crafting-station recipe a blueprint grants
---@param recipeArray FurCEntry
---@return integer? listIndex nil when the client cannot resolve the link as a recipe
---@return integer? index
local function grantedRecipeIndices(recipeArray)
  local blueprintId = recipeArray and (recipeArray.blueprint or recipeArray.id)
  if not blueprintId then
    return nil, nil
  end
  return GetItemLinkGrantedRecipeIndices(getItemLink(blueprintId))
end
this.GrantedRecipeIndices = grantedRecipeIndices

local function getIngredients(itemLink, recipeArray)
  recipeArray = recipeArray or find(itemLink)
  local ingredients = {}
  if not recipeArray or next(recipeArray) == nil then
    return ingredients
  end
  if recipeArray.blueprint then
    local blueprintLink = getItemLink(recipeArray.blueprint)
    local numIngredients = GetItemLinkRecipeNumIngredients(blueprintLink)
    for ingredientIndex = 1, numIngredients do
      local name, _, qty = GetItemLinkRecipeIngredientInfo(blueprintLink, ingredientIndex)
      local ingredientLink = GetItemLinkRecipeIngredientItemLink(blueprintLink, ingredientIndex, LINK_STYLE_DEFAULT)
      ingredients[ingredientLink] = qty
    end
  else
    -- for non valid blueprints "ingredients" just returns "1x Fish". We have to catch it before it passes the fish.
    local listIndex, index = grantedRecipeIndices(recipeArray)
    if not (listIndex and index) then
      return ingredients
    end
    local _, name, numIngredients = GetRecipeInfo(listIndex, index)
    for ingredientIndex = 1, numIngredients do
      local name, _, qty = GetRecipeIngredientItemInfo(listIndex, index, ingredientIndex)
      local ingredientLink = GetRecipeIngredientItemLink(listIndex, index, ingredientIndex, LINK_STYLE_DEFAULT)
      ingredients[ingredientLink] = qty
    end
  end
  return ingredients
end
this.GetIngredients = getIngredients

local function makeMaterial(recipeKey, recipeArray, tryPlaintext, forcePlaintext)
  if nil == recipeArray or not (recipeArray.blueprint or grantedRecipeIndices(recipeArray)) then
    return "couldn't get material list, please re-scan character knowledge"
  end
  local ret = ""
  local ingredients = getIngredients(recipeKey, recipeArray)
  forcePlaintext = forcePlaintext or tryPlaintext and NonContiguousCount(ingredients) > 4
  for ingredientLink, qty in pairs(ingredients) do
    -- auto-capitalize because for some reason the ZOS API doesn't
    local itemText = (
      forcePlaintext and string.gsub(" " .. GetItemLinkName(ingredientLink), "%W%l", string.upper):sub(2)
    ) or ingredientLink
    ret = zo_strformat("<<1>> <<2>>x <<3>>, ", ret, qty, itemText)
  end
  return ret:sub(0, -3)
end
this.GetMats = makeMaterial

---Resolve one note value: a string id, a literal, or a tagged NPC, item, zone or craft reference
---@param value string|integer|table
---@return string
local function resolveNote(value)
  if type(value) == "table" then
    if value.npc then
      return resolveNpc(value.npc)
    end
    if value.npcClass ~= nil then
      return resolveNpcClass(value.npcClass)
    end
    if value.npcGroup then
      return resolveNpcGroup(value.npcGroup)
    end
    if value.zone then
      return resolveZone(value.zone)
    end
    if value.craft then
      return GetCraftingSkillName(value.craft)
    end
    if value.item then
      return getItemName(value.item)
    end
    return ""
  end
  if type(value) == "string" then
    return value
  end
  return GetString(value)
end
-- Published through the API
this.ResolveNote = resolveNote

local emptyString = GetString(SI_FURC_SRC_EMPTY)

local strLeads = GetString(SI_FURC_SRC_LEADS)

-- The category word a row renders under when it does not name its own category
local MISC_CATEGORY = {
  [src.DROP] = SI_FURC_SRC_DROP,
  [src.DUNGEON] = SI_FURC_SRC_DUNG,
  [src.HARVEST] = SI_FURC_SRC_HARVEST,
  [src.CHEST] = SI_FURC_SRC_CHESTS,
  [src.QUEST] = SI_FURC_SRC_QUEST,
  [src.BAZAAR] = SI_FURC_SRC_BAZAAR,
  [src.FISHING] = SI_FURC_SRC_FISH,
  [src.PICKPOCKET] = SI_FURC_SRC_PICK,
  [src.STEAL_CONTAINER] = SI_FURC_SRC_STEAL,
  [src.ANTIQUITY] = SI_FURC_SRC_SCRYING,
}

---Vocabulary carries the grammar suffix a formatter needs (`Summerset^N,in`), and this one has no formatter
---@param text any
---@return string
local function plain(text)
  return stripText(tostring(text or ""), STRIP_CONTROL)
end

---Adds a qualifier: a single value, or a list of alternatives. A value that resolves to nothing adds no part.
---@param parts string[] parts, appended to in place
---@param value any a vocabulary value, a `{ npc = }`-style note part, or a list of either
---@param resolve fun(value: any): string
local function addQualifier(parts, value, resolve)
  if value == nil then
    return
  end
  -- A list of ids the client does not define is an empty table, nothing to resolve
  if type(value) == "table" and next(value) == nil then
    return
  end
  if type(value) ~= "table" or value[1] == nil then
    local resolved = plain(resolve(value))
    if resolved ~= "" then
      parts[#parts + 1] = resolved
    end
    return
  end
  local alternatives = {}
  for _, part in ipairs(value) do
    local resolved = plain(resolve(part))
    if resolved ~= "" then
      alternatives[#alternatives + 1] = resolved
    end
  end
  if #alternatives > 0 then
    parts[#parts + 1] = table.concat(alternatives, " / ")
  end
end

local function getCraftingSkillType(recipeKey, recipeArray)
  local itemLink = getItemLink(recipeKey)
  local craftingSkillType = GetItemLinkCraftingSkillType(itemLink)

  if 0 == craftingSkillType and recipeArray.blueprint then
    craftingSkillType = GetItemLinkRecipeCraftingSkillType(getItemLink(recipeArray.blueprint))
  elseif 0 == craftingSkillType then
    local listIndex, index = grantedRecipeIndices(recipeArray)
    if listIndex and index then
      craftingSkillType = select(7, GetRecipeInfo(listIndex, index))
    end
  end

  return craftingSkillType
end
this.GetCraftingSkillType = getCraftingSkillType

---A source type whose row states several ways to obtain the item yields one record each, kept together in rank order
---`cost` is one record or absent, never a list (2 currencies is modelled as two sources)
---@param itemOrLink string|integer
---@return LFCSourceRecord[] records one per source the row names, ranked best first
local function getSourceRecords(itemOrLink)
  local recipeArray, resolvedKey = findWithKey(itemOrLink)
  local sources = recipeArray and recipeArray.sources
  if nil == next(recipeArray) or not sources then
    return {}
  end
  -- The key find resolved: a blueprint link resolves to the crafted item's entry, and every data table below is keyed by that item
  local recipeKey = resolvedKey or getItemId(itemOrLink)

  local records = LFC.Internal.Generated.Records(recipeKey)
  local present = {}
  for _, record in ipairs(records) do
    present[record.source.type] = true
  end
  for source in eachSource(sourceMask(sources)) do
    if not present[source] then
      records[#records + 1] = { source = { type = source } }
    end
  end
  table.sort(records, function(a, b)
    return (SOURCE_PRIORITY[a.source.type] or math.huge) < (SOURCE_PRIORITY[b.source.type] or math.huge)
  end)
  return records
end
this.GetSourceRecords = getSourceRecords

--[[_______________________
    |                     |
    | RUDIMENTARY RENDER  |
    |_____________________|]]
-- One renderer over the published records. It resolves the ids a record carries and joins them in a fixed order
-- no grammar forms, no prepositions, no colours, no truncation (use FC or custom renderers for that)

local SOURCE_LABEL = LFC.Internal.Constants.SourceLabels

---What a record says the item comes from
---@param source table
---@return string
local function whatOf(source)
  if source.type == src.IGNORED then
    return GetString(SI_FURC_SRC_IGNORED)
  end
  if source.vendor then
    return plain(resolveNpc(source.vendor))
  end
  if source.category then
    return plain(GetString(source.category))
  end
  local category = MISC_CATEGORY[source.type]
  if category then
    return plain(GetString(category))
  end
  return SOURCE_LABEL[source.type] or tostring(source.type)
end

---Where a record says the item is, every place it names
---@param source table
---@return string
local function whereOf(source)
  local places = {}
  for _, placement in ipairs(source.locations or {}) do
    if placement.location then
      places[#places + 1] = plain(resolveZone(placement.location))
    end
    if placement.place then
      places[#places + 1] = plain(resolvePlace(placement.place))
    end
  end
  if source.event then
    places[#places + 1] = plain(resolveEvent(source.event))
  end
  return table.concat(places, ", ")
end

---Everything else a record carries, each id resolved to a name
---@param record table
---@return string
local function detailsOf(record)
  local source = record.source
  local parts = {}
  if source.achievement then
    if type(source.achievement) == "string" then
      parts[#parts + 1] = source.achievement
    elseif source.achievement ~= 0 then
      parts[#parts + 1] = GetAchievementLink(source.achievement, LINK_STYLE_DEFAULT)
    end
  end
  if source.quest then
    parts[#parts + 1] = plain(GetQuestName(source.quest))
  end
  if source.collectible then
    parts[#parts + 1] = plain(GetCollectibleName(source.collectible))
  end
  if source.skillRank then
    parts[#parts + 1] = string.format("%s %d", plain(resolveSkillLine(source.skillLine)), source.skillRank)
  end
  if source.partOf then
    parts[#parts + 1] = getItemLink(source.partOf)
  end
  if source.container then
    parts[#parts + 1] = getItemLink(source.container)
  end
  if source.itemPack then
    parts[#parts + 1] = plain(GetString(source.itemPack))
  end
  for _, packId in ipairs(source.packs or {}) do
    parts[#parts + 1] = getItemLink(packId)
  end
  if source.bundle then
    parts[#parts + 1] = plain(GetString(source.bundle))
  end
  if source.crate then
    parts[#parts + 1] = plain(resolveCrate(source.crate))
  end
  -- an empty list means it comes furnished with a house, but we don't know which
  if source.houses and #source.houses == 0 then
    parts[#parts + 1] = plain(GetString(SI_FURC_SRC_MISCHOUSE))
  end
  for _, houseId in ipairs(source.houses or {}) do
    parts[#parts + 1] = plain(GetCollectibleName(houseId))
  end
  if source.leads then
    parts[#parts + 1] = plain(strLeads)
  end
  addQualifier(parts, source.npcClass, resolveNpcClass)
  addQualifier(parts, source.containerKind, resolveNote)
  addQualifier(parts, source.note, resolveNote)
  if source.rarity then
    parts[#parts + 1] = plain(GetString(source.rarity))
  end
  local lastSeen = record.lastSeen
  if lastSeen then
    parts[#parts + 1] = tostring(lastSeen)
  end
  return table.concat(parts, ", ")
end

---One record as a line: `<what>: <where> (<price>) - <details>`
---@param record LFCSourceRecord
---@return string
local function renderRecord(record)
  local text = whatOf(record.source)
  local where = whereOf(record.source)
  if where ~= "" then
    text = string.format("%s: %s", text, where)
  end
  local cost = record.cost
  if cost and cost.amount then
    text = string.format("%s (%s)", text, strPrice(cost.amount, cost.currency))
  end
  local details = detailsOf(record)
  if details ~= "" then
    text = string.format("%s - %s", text, details)
  end
  return text
end
this.RenderRecord = renderRecord

---A record that names nothing but its own type: a craftable says what it is made of instead
---@param record table
---@return boolean
local function isBare(record)
  if record.cost then
    return false
  end
  for key in pairs(record.source) do
    if key ~= "type" then
      return false
    end
  end
  return true
end

---One named source of an item as a line
---@param recipeKey string|integer item link or id
---@param recipeArray? FurCEntry looked up via Find if omitted
---@param source integer source type constant
---@param stripColor? boolean strip colour control chars
---@return string
local function describeSource(recipeKey, recipeArray, source, stripColor)
  local crafted = source == src.CRAFTING or source == src.WRIT_VENDOR
  for _, record in ipairs(getSourceRecords(recipeKey)) do
    -- a craftable's line names where its blueprint comes from
    if record.source.type == source and not (crafted and isBare(record)) then
      local text = renderRecord(record)
      return (stripColor and stripText(text)) or text
    end
  end
  if crafted then
    return makeMaterial(recipeKey, recipeArray or find(recipeKey), stripColor)
  end
  return emptyString
end
this.DescribeSource = describeSource

---Is it a recipe rather than the furnishing itself
---@param itemOrLink string|integer
---@return boolean
local function isBlueprintArgument(itemOrLink)
  local link = (tonumber(itemOrLink) == itemOrLink and getItemLink(itemOrLink)) or itemOrLink
  return type(link) == "string" and #link > 0 and IsItemLinkFurnitureRecipe(link)
end

---Single-string description for the item's primary origin (by ranking)
---@param recipeKey string|integer item link or id
---@param recipeArray? FurCEntry looked up via Find if omitted
---@param stripColor? boolean strip colour control chars
---@return string
local function getItemDescription(recipeKey, recipeArray, stripColor)
  local resolvedKey
  if nil == recipeArray then
    recipeArray, resolvedKey = findWithKey(recipeKey)
  elseif isBlueprintArgument(recipeKey) then
    resolvedKey = select(2, findWithKey(recipeKey))
  end
  if nil == next(recipeArray) then
    return ""
  end
  -- The key find resolved, so a blueprint argument still uses the crafted item id
  recipeKey = resolvedKey or getItemId(recipeKey)
  return describeSource(recipeKey, recipeArray, originOf(recipeArray), stripColor)
end
this.GetItemDescription = getItemDescription

---Every non-crafting source of an item, ranked, one line per source type
---@param recipeKey string|integer item link or id
---@param recipeArray? FurCEntry unused, the records are looked up by key
---@param stripColor? boolean strip colour control chars
---@return { source: FurCItemSource, text: string }[] ranked best-first, empty renders omitted
local function getRankedSources(recipeKey, recipeArray, stripColor)
  local lines, byType = {}, {}
  for _, record in ipairs(getSourceRecords(recipeKey)) do
    local sourceType = record.source.type
    if sourceType ~= src.CRAFTING then
      local text = renderRecord(record)
      if text ~= "" then
        text = (stripColor and stripText(text)) or text
        local line = byType[sourceType]
        if line then
          -- one source type, several ways to obtain it: one line
          line.text = string.format("%s + %s", line.text, text)
        else
          line = { source = sourceType, text = text }
          byType[sourceType] = line
          lines[#lines + 1] = line
        end
      end
    end
  end
  return lines
end
this.GetRankedSources = getRankedSources
