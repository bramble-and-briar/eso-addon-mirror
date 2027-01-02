-- runtime DB build

local LFC = LibFurnitureCatalogue
local FC = FurC

local this = {}
LFC.Internal.Build = this

local db = LFC.Internal.DB
local src = LFC.Internal.Constants.ItemSources
local SOURCE_PRIORITY = LFC.Internal.Constants.SOURCE_PRIORITY
local apiEvents = LFC.Internal.Constants.ApiEvents
local lifecycle = LFC.Internal.Lifecycle
local state = lifecycle.State

local getItemId = LFC.Internal.Format.GetItemId
local getItemLink = LFC.Internal.Format.GetItemLink

--[[
  A row's `sources` is a bitmask: bit (source 1) is set when the row has that source.

  Bit positions come from ItemSources, numbered in declaration order. Inserting a source in the middle renumbers everything below it, so the mask is built per session.

  Lua 5.1 number holds an exact integer up to 2^53, so there is room to spare.
]]
local MAX_SOURCE = 0
for _, id in pairs(src) do
  if id > MAX_SOURCE then
    MAX_SOURCE = id
  end
end

local function bitFor(source)
  return 2 ^ (source - 1)
end

---@param mask integer|nil
---@param source integer
---@return boolean
local function hasSource(mask, source)
  if not mask or mask == 0 or not source then
    return false
  end
  local bit = bitFor(source)
  return mask % (bit + bit) >= bit
end
this.HasSource = hasSource

---@return integer mask unchanged when the source was already there
local function addSource(mask, source)
  mask = mask or 0
  if hasSource(mask, source) then
    return mask
  end
  return mask + bitFor(source)
end
this.AddSource = addSource

---@return integer mask unchanged when the source was not there
local function removeSource(mask, source)
  if not hasSource(mask, source) then
    return mask or 0
  end
  return mask - bitFor(source)
end
this.RemoveSource = removeSource

---Iterate a mask's sources, lowest id first
---@param mask integer|nil
---@return fun(): integer|nil
local function eachSource(mask)
  local source = 0
  return function()
    while source < MAX_SOURCE do
      source = source + 1
      if hasSource(mask, source) then
        return source
      end
    end
  end
end
this.EachSource = eachSource

---Mask -> the `[id] = true` set shape the API hands out
---@param mask integer|nil
---@return table<integer, boolean>
local function sourceSet(mask)
  local set = {}
  for source in eachSource(mask) do
    set[source] = true
  end
  return set
end
this.SourceSet = sourceSet

---Set -> mask. Takes a mask through unchanged, so a caller may pass either
---@param sources table<integer, boolean>|integer|nil
---@return integer
local function sourceMask(sources)
  if sources == nil then
    return 0
  end
  if type(sources) == "number" then
    return sources
  end
  local mask = 0
  for source, present in pairs(sources) do
    if present then
      mask = addSource(mask, source)
    end
  end
  return mask
end
this.SourceMask = sourceMask

--- Maps recipe id onto furnishing it crafts
--- Plain furnishings pass through unchanged
---@param recipeId integer
---@return integer? itemId to store under, nil to skip
---@return integer? blueprintId set only when recipeId was a resolved recipe
local function resolveRecipe(recipeId)
  local recipeLink = getItemLink(recipeId)
  if nil == recipeLink or not IsItemLinkFurnitureRecipe(recipeLink) then
    return recipeId, nil
  end
  -- game returns "" when recipe has no result
  local resultLink = GetItemLinkRecipeResultItemLink(recipeLink, LINK_STYLE_BRACKETS)
  if nil == resultLink or #resultLink == 0 then
    return nil, nil
  end
  local resultId = getItemId(resultLink)
  if nil == resultId or resultId == recipeId then
    return nil, nil
  end
  return resultId, recipeId
end
this.ResolveRecipe = resolveRecipe

---Furniture category and subcategory the game holds for an item
---@param itemId integer
---@return integer categoryId 0 when the game knows no furnishing for it
---@return integer subcategoryId
local function furnishingCategory(itemId)
  local itemLink = itemId and getItemLink(itemId)
  local dataId = itemLink and GetItemLinkFurnitureDataId(itemLink)
  if not dataId or dataId == 0 then
    return 0, 0
  end
  local categoryId, subcategoryId = GetFurnitureDataCategoryInfo(dataId)
  return categoryId or 0, subcategoryId or 0
end
this.FurnishingCategory = furnishingCategory

---@param sources integer a source mask
local function primarySource(sources)
  local best, bestRank
  for s in eachSource(sources) do
    local rank = SOURCE_PRIORITY[s] or math.huge
    if not bestRank or rank < bestRank or (rank == bestRank and s < best) then
      best, bestRank = s, rank
    end
  end
  return best
end
this.PrimarySource = primarySource

-- Metatable shared by every stored row
--
-- `pairs` does not see these fields, so a shallow copy of a row does not carry them
local rowMeta = {
  __index = function(row, key)
    if key == "furnCategory" then
      return (furnishingCategory(rawget(row, "id")))
    end
    if key == "furnSubcategory" then
      local _, subcategoryId = furnishingCategory(rawget(row, "id"))
      return subcategoryId
    end
    return nil
  end,
}
this.RowMeta = rowMeta

-- DB revision is a change counter and starts at 1,  writes outside a build bump straight away
local pendingChange = false

local function markDatabaseChanged()
  if lifecycle.current == state.BUILDING then
    pendingChange = true
  else
    LFC.Internal.DBRevision = LFC.Internal.DBRevision + 1
  end
end

local function flushDatabaseChange()
  if pendingChange then
    pendingChange = false
    LFC.Internal.DBRevision = LFC.Internal.DBRevision + 1
  end
end

-- Fields a row actually keeps. `origin` is an input here, not a field
-- Anything not named here can already be looked up by the game
local STORED_FIELDS = {
  version = true,
  blueprint = true,
}

-- partial update or full overwrite
local function addDatabaseEntry(recipeKey, partial)
  if not (recipeKey and partial and next(partial) ~= nil) then
    return
  end

  local stored = db[recipeKey]
  if stored == nil then
    stored = setmetatable({ id = recipeKey }, rowMeta)
    db[recipeKey] = stored
  end
  for k, v in pairs(partial) do
    if STORED_FIELDS[k] and v ~= nil then
      stored[k] = v -- last writer wins
    end
  end

  local sources = stored.sources or 0
  if partial.sources then
    -- a caller may hand over either shape
    for s in eachSource(sourceMask(partial.sources)) do
      sources = addSource(sources, s)
    end
  end
  if partial.origin ~= nil then
    sources = addSource(sources, partial.origin)
  end
  -- RUMOUR is fallback: datamined but unknown src
  -- Sometimes we have leftover rumour items in DB
  -- We should auto drop rumour category if a src exists
  if sources ~= bitFor(src.RUMOUR) then
    sources = removeSource(sources, src.RUMOUR)
  end
  if LFC.Internal.IgnoredItems[recipeKey] then
    sources = bitFor(src.IGNORED)
  end
  stored.sources = sources

  markDatabaseChanged()
end
this.Upsert = addDatabaseEntry

-- Wipes runtime DB in place
local function clear()
  for itemId in pairs(db) do
    db[itemId] = nil
  end
  markDatabaseChanged()
end
this.Clear = clear

local function logDebug(...)
  LFC.Internal.Log("Debug", ...)
end

local function logError(...)
  LFC.Internal.Log("Error", ...)
end

local function setState(value, err)
  lifecycle.current = value
  lifecycle.error = err ~= nil and tostring(err) or nil
  LFC.Internal.DBReady = value == state.READY
end

local function publish(eventName, ...)
  local publisher = LFC.Internal.PublishEvent
  if publisher then
    publisher(eventName, ...)
  end
end

local function publishLifecycleSuccess(revision)
  local publishReady = LFC.Internal.PublishReady
  if publishReady then
    publishReady(revision)
  end
end

local function notify(callback)
  local wasNotifying = lifecycle.notifying
  lifecycle.notifying = true
  callback()
  lifecycle.notifying = wasNotifying
end

local function parseFurnitureItem(itemLink, override) -- saves to DB, returns recipeArray
  if
    not (override or IsItemLinkPlaceableFurniture(itemLink) or GetItemLinkItemType(itemLink) == ITEMTYPE_FURNISHING)
  then
    return
  end

  local recipeKey = GetItemLinkItemId(itemLink)
  local recipeArray = db[recipeKey]
  if nil ~= recipeArray then
    return recipeArray, recipeKey
  end

  recipeArray = {}

  addDatabaseEntry(recipeKey, recipeArray)

  return recipeArray, recipeKey
end
this.ParseFurnitureItem = parseFurnitureItem

local function parseBlueprint(blueprintLink) -- saves to DB, returns recipeArray
  local itemLink = GetItemLinkRecipeResultItemLink(blueprintLink, LINK_STYLE_BRACKETS)
  local blueprintId = getItemId(blueprintLink)
  local recipeKey = getItemId(itemLink)
  if
    nil == recipeKey -- we don't have a key to access the database
    or nil == itemLink -- we don't have an item link to parse
    or nil == GetItemLinkName(itemLink) -- we didn't find an item result for our recipe
  then
    return
  end

  local stored = db[recipeKey]
  if stored ~= nil and stored.blueprint ~= nil and hasSource(stored.sources, src.CRAFTING) then
    -- Already carries everything a blueprint contributes (otherwise we would just wastefully rewrite the data while happily bumping revision and invalidating cache)
    return stored, recipeKey
  end

  addDatabaseEntry(recipeKey, { origin = src.CRAFTING, blueprint = blueprintId })
  return db[recipeKey], recipeKey
end
this.ParseBlueprint = parseBlueprint

---@param blocking? boolean scan inline instead of yielding through LibAsync
local function scanFromFiles(blocking)
  local async = rawget(_G, "LibAsync")
  lifecycle.task = lifecycle.task or (async and async:Create("LibFurnitureCatalogue_ScanDataFiles"))
  local task = lifecycle.task

  local buildStarted = GetGameTimeMilliseconds()
  local function finish()
    flushDatabaseChange()
    setState(state.READY)
    logDebug("DB build finished: %d entries in %d ms", NonContiguousCount(db), GetGameTimeMilliseconds() - buildStarted)
    notify(function()
      local revision = LFC.Internal.DBRevision
      publishLifecycleSuccess(revision)
      publish(apiEvents.SCAN_COMPLETE, revision)
    end)
  end

  local function fail(err)
    -- a failed build still leaves partial writes behind
    flushDatabaseChange()
    setState(state.FAILED, err)
    logError("DB build failed: %s", lifecycle.error)
    notify(function()
      publish(apiEvents.SCAN_FAILED, lifecycle.error)
    end)
  end

  local install = LFC.Internal.Generated.Install
  setState(state.BUILDING)
  publish(apiEvents.SCAN_STARTED)

  if nil ~= task and not blocking then
    task:Call(install):Then(finish):OnError(function(asyncTask)
      if lifecycle.current ~= state.READY then
        fail(asyncTask.Error)
      else
        -- this should never be reached, unless we broke the lifecycle code
        logError("Post-build callback failed: %s", tostring(asyncTask.Error))
      end
    end)
  else
    -- Protect sync build lifecycle so we don't get stuck during it (like OnError does in LibAsync)
    local ok, err = pcall(function()
      install()
      finish()
    end)
    if not ok then
      if lifecycle.current ~= state.READY then
        fail(err)
      else
        logError("Post-build callback failed: %s", tostring(err))
      end
      error(err, 0)
    end
  end
end

---Starts the initial runtime DB build from bundled data files
---@param blocking? boolean build inline, so the DB is populated on return
local function ensureDB(blocking)
  if lifecycle.current ~= state.UNINITIALIZED then
    return
  end
  logDebug("Scanning data files")
  scanFromFiles(blocking)
end
this.EnsureDB = ensureDB

--- Applies bundled data files over current DB again
local function rescanFiles()
  if lifecycle.current == state.BUILDING or lifecycle.current == state.FAILED or lifecycle.notifying then
    return
  end
  logDebug("Scanning data files")
  scanFromFiles()
end
this.RescanFiles = rescanFiles

--- Wipes runtime DB and rebuilds it from bundled data
---@param blocking? boolean true=build immediately
local function rebuildDB(blocking)
  if lifecycle.current == state.BUILDING or lifecycle.notifying then
    return
  end
  clear()
  logDebug("Scanning data files")
  scanFromFiles(blocking)
end
this.RebuildDB = rebuildDB

-- Legacy aliases
FC.DBQuery = FC.DBQuery or {}
FC.DBQuery.ResolveRecipe = resolveRecipe
FC.Upsert = addDatabaseEntry
FC.EnsureDB = ensureDB
FC.RescanFiles = rescanFiles
FC.RebuildDB = rebuildDB
