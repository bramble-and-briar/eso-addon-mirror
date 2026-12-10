local KelaPadUI = KelaPadUI

-- Searchable products for the alchemy and enchanting stations. The game has no list of
-- every product a station can make, so the list is built from the items in the bags:
-- each combination of a solvent (or potency rune) with reagents (or essence and aspect
-- runes) is asked of the game's own result call, and the combinations that give a known
-- product are kept, one row per product. Every combination is checked; the checks run
-- for a few milliseconds a frame, so the screen keeps moving while a build runs.
--
-- A build is slow, so a finished one is saved per character (a known product depends on
-- the character's learned traits): KelaPadUIEnhanced_SV.craftProducts[station][characterId].
-- Only item IDs are saved, as text records of at most CHUNK_BYTES each (the game cuts
-- long saved strings). A record is the product's link (its first three numbers, plus a
-- tail shared by all products), its level and champion point requirement, the item IDs of
-- the mix, the indexes of its effects and, for a glyph, its aspect rune. The saved list is shown as it
-- is until the player asks for a refresh; it is never rebuilt on its own.
local Favorites = KelaPadUI.CraftFavorites
local ProductSearch = {}
KelaPadUI.CraftProductSearch = ProductSearch

-- The time one frame may spend on checks, and how many checks run between clock reads.
local STEP_BUDGET_MS = 8
local CLOCK_EVERY = 64
-- While a build runs, the list hears of progress at most this often (milliseconds), and
-- only when the number of checks or the products found has changed.
local PROGRESS_INTERVAL_MS = 500
-- The most bytes in one saved text record chunk, and the most characters kept per station.
local CHUNK_BYTES = 900
local MAX_SAVED_CHARACTERS = 10
-- Saved lists of another version are not read; the list is built again. Version 2 keeps
-- every level of a product (version 1 kept one product per item ID); version 3 adds the
-- effects and the aspect rune; version 4 keeps every set of effects of a potion or poison.
local SAVED_VERSION = 4

-- The build in progress per station, and the last finished or saved result per station.
local jobs = {}
local cache = {}
-- Item names by item ID, for the ingredient text of rows.
local ingredientNames = {}

-- ---------------------------------------------------------------------------
-- Counting and enumerating combinations
-- ---------------------------------------------------------------------------

-- Number of ways to pick k items out of n (zero when n is smaller than k).
local function Choose(n, k)
    if n < k then
        return 0
    end
    local total = 1
    for i = 1, k do
        total = total * (n - k + i) / i
    end
    return math.floor(total + 0.5)
end

local function CountCombos(options, roles)
    if options.shape == "enchanting" then
        return #roles[1] * #roles[2] * #roles[3]
    end
    local reagentCount = #roles[2]
    local pairs2 = Choose(reagentCount, 2)
    local triples = options.reagentLimit() >= 3 and Choose(reagentCount, 3) or 0
    return #roles[1] * (pairs2 + triples)
end

-- The item IDs in the bags for each role the station gives, sorted, so the order and
-- the signature do not depend on bag order or on pairs order.
local function CollectRoles(options, index)
    local roles = {}
    for role = 1, options.roleCount do
        roles[role] = {}
    end
    for itemId, place in pairs(index) do
        local role = options.classify(place.bagId, place.slotIndex)
        if role then
            table.insert(roles[role], itemId)
        end
    end
    for role = 1, options.roleCount do
        table.sort(roles[role])
    end
    return roles
end

-- Identifies the bag contents a build was made from. The reagent limit is part of it,
-- because a locked third slot changes which combinations exist.
local function Signature(options, roles)
    local parts = {}
    for role = 1, options.roleCount do
        parts[role] = table.concat(roles[role], ",")
    end
    return table.concat(parts, "|") .. "#" .. options.reagentLimit()
end

-- Moves a list of k ascending positions to the next combination of n. Returns false
-- after the last one.
local function AdvancePicks(picks, n)
    local size = #picks
    local i = size
    while i >= 1 and picks[i] == n - size + i do
        i = i - 1
    end
    if i < 1 then
        return false
    end
    picks[i] = picks[i] + 1
    for j = i + 1, size do
        picks[j] = picks[j - 1] + 1
    end
    return true
end

-- Every solvent with each set of two to `limit` distinct reagents, in list order. One
-- table is reused for every combination, so a caller copies what it keeps.
local function AlchemyEnumerator(solvents, reagents, limit)
    local scratch = { solvent = nil, reagents = {} }
    local largest = math.min(limit, #reagents)
    local solventIndex, size, picks = 1, 2, nil
    local function Load()
        scratch.solvent = solvents[solventIndex]
        for k = 1, size do
            scratch.reagents[k] = reagents[picks[k]]
        end
        scratch.reagents[size + 1] = nil
        return scratch
    end
    return function()
        while solventIndex <= #solvents do
            if size > largest then
                solventIndex = solventIndex + 1
                size = 2
                picks = nil
            elseif picks == nil then
                picks = {}
                for k = 1, size do
                    picks[k] = k
                end
                return Load()
            elseif AdvancePicks(picks, #reagents) then
                return Load()
            else
                size = size + 1
                picks = nil
            end
        end
        return nil
    end
end

-- Every potency, essence and aspect rune combination, in list order. The essence rune
-- is reagents[1] and the aspect rune reagents[2], as the station's own slots are.
local function EnchantingEnumerator(potency, essence, aspect)
    local scratch = { solvent = nil, reagents = {} }
    local ip, ie, ia = 1, 1, 1
    return function()
        if ip > #potency or ie > #essence or ia > #aspect then
            return nil
        end
        scratch.solvent = potency[ip]
        scratch.reagents[1] = essence[ie]
        scratch.reagents[2] = aspect[ia]
        ia = ia + 1
        if ia > #aspect then
            ia = 1
            ie = ie + 1
            if ie > #essence then
                ie = 1
                ip = ip + 1
            end
        end
        return scratch
    end
end

local function MakeEnumerator(options, roles)
    if options.shape == "enchanting" then
        return EnchantingEnumerator(roles[1], roles[2], roles[3])
    end
    return AlchemyEnumerator(roles[1], roles[2], options.reagentLimit())
end

-- ---------------------------------------------------------------------------
-- Products
-- ---------------------------------------------------------------------------

-- What makes two products the same product. One item ID is shared by every level of a
-- potion or poison (the solvent sets the level) and by every set of effects with the same
-- first effect, and the rest is in the link, so a product is its whole link; a potion or
-- poison is also told apart by its solvent. Keeping one product per item ID kept only the
-- lowest solvent and one set of effects.
function ProductSearch.Uid(shape, itemId, link, combo)
    if shape == "enchanting" or not link then
        return link or tostring(itemId)
    end
    return link .. "|" .. combo.solvent
end

-- Effect names carry numbers that change with the level ("Restore 4,000 Health"), so the
-- numbers are dropped and one effect is one filter entry at every level.
local function EffectKey(text)
    if type(text) ~= "string" or text == "" then
        return nil
    end
    local key = string.gsub(text, "[%d%.,%%]+", "#")
    key = string.gsub(key, "%s+", " ")
    return key
end

-- What a product link says about the item, read once: its item type, its level or
-- champion point requirement, its quality and the effects it has.
local function DescribeLink(link, shape)
    local itemType = GetItemLinkItemType(link)
    local level, championPoints = 0, 0
    local effects = {}
    if shape == "enchanting" then
        local minLevel, minChampionPoints = GetItemLinkGlyphMinLevels(link)
        if type(minChampionPoints) == "number" and minChampionPoints > 0 then
            championPoints = minChampionPoints
        elseif type(minLevel) == "number" then
            level = minLevel
        end
        local _, header = GetItemLinkEnchantInfo(link)
        local key = EffectKey(header)
        if key then
            effects[1] = "=" .. key
        end
    else
        -- The effects of a potion or poison come from the mix (effectsForCombo): the link
        -- names them only as one combined line.
        level = GetItemLinkRequiredLevel(link)
        championPoints = GetItemLinkRequiredChampionPoints(link)
    end
    return itemType, level, championPoints, effects
end

-- The level and champion point requirement of an item link, as two numbers.
local function RequirementOf(link)
    return GetItemLinkRequiredLevel(link), GetItemLinkRequiredChampionPoints(link)
end

-- A product: its item ID, link, name and the mix that makes it, with what the link says
-- about it. `combo` is normalized (sorted reagents), as a favorite's is. The level of a
-- potion or poison is the solvent's: the game's result link for a mix carries a placeholder
-- level (logged links read level 3 for every solvent), so the solvent's own link is asked
-- (`solventLink`, or the item ID's link). A glyph's level comes from its own link, and from
-- the potency rune only when the link has none. `extra` carries what a build or a saved
-- record knows besides the link: `solventLink`; the saved `level` and `championPoints`; the
-- `effects` (keys that start with "+" for a good effect, "-" for a bad one, "=" for a
-- glyph's one effect); and the `aspect` rune's item ID of a glyph.
local function NewProduct(itemId, link, combo, shape, extra)
    local itemType, level, championPoints, effects = DescribeLink(link, shape)
    if extra.level then
        level, championPoints = extra.level, extra.championPoints
    elseif shape ~= "enchanting" or (level == 0 and championPoints == 0) then
        level, championPoints = RequirementOf(extra.solventLink or Favorites.LinkForItemId(combo.solvent))
        if level == 0 and championPoints == 0 and extra.solventLink then
            level, championPoints = RequirementOf(Favorites.LinkForItemId(combo.solvent))
        end
    end
    if extra.effects then
        effects = extra.effects
    end
    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    return
    {
        itemId = itemId,
        shape = shape,
        uid = ProductSearch.Uid(shape, itemId, link, combo),
        link = link,
        name = name,
        sortKey = zo_strlower(name),
        combo = combo,
        itemType = itemType,
        level = level,
        championPoints = championPoints,
        quality = GetItemLinkDisplayQuality(link),
        effects = effects,
        aspect = extra.aspect,
    }
end

-- The names of a product's ingredients, joined for display and for searching. Read once.
function ProductSearch.IngredientsText(product)
    if not product.ingredients then
        local names = {}
        for position, itemId in ipairs(Favorites.ComboItemIds(product.combo)) do
            local name = ingredientNames[itemId]
            if not name then
                name = Favorites.ItemName(itemId)
                ingredientNames[itemId] = name
            end
            names[position] = name
        end
        product.ingredients = table.concat(names, " + ")
    end
    return product.ingredients
end

-- The order of rows: by name, then by requirement, then by item ID.
function ProductSearch.Less(a, b)
    if a.sortKey ~= b.sortKey then
        return a.sortKey < b.sortKey
    end
    local requirementA = a.championPoints * 1000 + a.level
    local requirementB = b.championPoints * 1000 + b.level
    if requirementA ~= requirementB then
        return requirementA < requirementB
    end
    if a.itemId ~= b.itemId then
        return a.itemId < b.itemId
    end
    return a.uid < b.uid
end

-- ---------------------------------------------------------------------------
-- Saved results
-- ---------------------------------------------------------------------------

local function CharacterKey()
    local id = GetCurrentCharacterId()
    if type(id) == "string" and id ~= "" then
        return id
    end
    return nil
end

local function GetStationStore(station, create)
    if type(KelaPadUIEnhanced_SV) ~= "table" then
        return nil
    end
    if type(KelaPadUIEnhanced_SV.craftProducts) ~= "table" then
        if not create then
            return nil
        end
        KelaPadUIEnhanced_SV.craftProducts = {}
    end
    local stations = KelaPadUIEnhanced_SV.craftProducts
    if type(stations[station]) ~= "table" then
        if not create then
            return nil
        end
        stations[station] = {}
    end
    return stations[station]
end

-- One record: "<link part>,<level>,<champion points>,<solvent>,<reagent>,<reagent>[,<reagent>]
-- [#<effect index>.<effect index>][@<aspect rune item ID>];".
-- The link part is
-- "a:b:c:t" (the link's first three numbers and the index of its tail in `tails`), or
-- just the item ID when the link has another shape.
local function EncodeRecord(product, tails, tailIndex, effectKeys, effectIndex)
    local style, a, b, c, rest = string.match(product.link, "^|H(%d):item:(%d+):(%d+):(%d+)(.*)|h|h$")
    local linkPart
    if style then
        local tail = style .. "|" .. rest
        local number = tailIndex[tail]
        if not number then
            number = #tails + 1
            tails[number] = tail
            tailIndex[tail] = number
        end
        linkPart = a .. ":" .. b .. ":" .. c .. ":" .. number
    else
        linkPart = tostring(product.itemId)
    end
    local combo = product.combo
    local record = linkPart .. "," .. product.level .. "," .. product.championPoints .. "," .. combo.solvent .. "," .. table.concat(combo.reagents, ",")
    if #product.effects > 0 then
        local numbers = {}
        for position, key in ipairs(product.effects) do
            local number = effectIndex[key]
            if not number then
                number = #effectKeys + 1
                effectKeys[number] = key
                effectIndex[key] = number
            end
            numbers[position] = number
        end
        record = record .. "#" .. table.concat(numbers, ".")
    end
    if product.aspect then
        record = record .. "@" .. product.aspect
    end
    return record .. ";"
end

local function DecodeRecord(record, tails, effectKeys, shape)
    local main, effectNumbers, aspect = string.match(record, "^([^#@]+)#?([%d%.]*)@?(%d*)$")
    if not main then
        return nil
    end
    local linkPart, level, championPoints, solvent, first, second, third = string.match(main, "^([%d:]+),(%d+),(%d+),(%d+),(%d+),(%d+),?(%d*)$")
    if not linkPart then
        return nil
    end
    local effects = {}
    for number in string.gmatch(effectNumbers, "%d+") do
        local key = effectKeys[tonumber(number)]
        if type(key) == "string" then
            effects[#effects + 1] = key
        end
    end
    local reagents = { tonumber(first), tonumber(second) }
    if third ~= "" then
        reagents[3] = tonumber(third)
    end
    local combo = Favorites.MakeCombo(tonumber(solvent), reagents)
    if not combo then
        return nil
    end
    local a, b, c, tailNumber = string.match(linkPart, "^(%d+):(%d+):(%d+):(%d+)$")
    local itemId, link
    if a then
        local style, rest = string.match(tails[tonumber(tailNumber)] or "", "^(%d)|(.*)$")
        if not style then
            return nil
        end
        itemId = tonumber(a)
        link = "|H" .. style .. ":item:" .. a .. ":" .. b .. ":" .. c .. rest .. "|h|h"
    else
        itemId = tonumber(linkPart)
        if not itemId then
            return nil
        end
        link = Favorites.LinkForItemId(itemId)
    end
    return NewProduct(itemId, link, combo, shape,
    {
        level = tonumber(level),
        championPoints = tonumber(championPoints),
        effects = effects,
        aspect = aspect ~= "" and tonumber(aspect) or nil,
    })
end

-- Keeps the newest few characters' lists for the station; the others are dropped.
local function PruneStore(store)
    local keys = {}
    for key, data in pairs(store) do
        keys[#keys + 1] = { key = key, builtAt = type(data) == "table" and tonumber(data.builtAt) or 0 }
    end
    if #keys <= MAX_SAVED_CHARACTERS then
        return
    end
    table.sort(keys, function(a, b)
        if a.builtAt ~= b.builtAt then
            return a.builtAt > b.builtAt
        end
        return a.key < b.key
    end)
    for position = MAX_SAVED_CHARACTERS + 1, #keys do
        store[keys[position].key] = nil
    end
end

local function SaveResult(station, products, builtAt, total)
    local key = CharacterKey()
    local store = key and GetStationStore(station, true)
    if not store then
        return
    end
    local tails, tailIndex = {}, {}
    local effectKeys, effectIndex = {}, {}
    local chunks, parts, size = {}, {}, 0
    for _, product in ipairs(products) do
        local record = EncodeRecord(product, tails, tailIndex, effectKeys, effectIndex)
        if size + #record > CHUNK_BYTES and #parts > 0 then
            chunks[#chunks + 1] = table.concat(parts)
            parts, size = {}, 0
        end
        parts[#parts + 1] = record
        size = size + #record
    end
    if #parts > 0 then
        chunks[#chunks + 1] = table.concat(parts)
    end
    store[key] = { version = SAVED_VERSION, builtAt = builtAt, total = total, rows = chunks, tails = tails, effects = effectKeys }
    PruneStore(store)
end

-- Reads the saved list for this character into memory, once per station and session.
-- Returns the result, or nil when nothing was saved.
local function LoadSaved(options)
    local station = options.station
    if cache[station] then
        return cache[station]
    end
    local key = CharacterKey()
    local store = key and GetStationStore(station, false)
    local data = store and store[key]
    if type(data) ~= "table" or data.version ~= SAVED_VERSION or type(data.rows) ~= "table" or type(data.tails) ~= "table" or type(data.effects) ~= "table" then
        return nil
    end
    local products = {}
    for _, chunk in ipairs(data.rows) do
        if type(chunk) == "string" then
            for record in string.gmatch(chunk, "[^;]+") do
                local product = DecodeRecord(record, data.tails, data.effects, options.shape)
                if product then
                    products[#products + 1] = product
                end
            end
        end
    end
    if #products == 0 and #data.rows > 0 then
        -- Nothing in it could be read (a list saved by an older version): build it again.
        return nil
    end
    cache[station] =
    {
        products = products,
        builtAt = tonumber(data.builtAt) or 0,
        total = tonumber(data.total) or 0,
    }
    return cache[station]
end

-- ---------------------------------------------------------------------------
-- The build
-- ---------------------------------------------------------------------------

-- Keeps a product the first time its uid is seen.
local function AddProduct(job, itemId, combo, knownLink)
    local normalized = Favorites.MakeCombo(combo.solvent, combo.reagents)
    if not normalized then
        return
    end
    local link = knownLink or job.options.productLinkForCombo(combo, job.index) or Favorites.LinkForItemId(itemId)
    local options = job.options
    local place = job.index[combo.solvent]
    local extra =
    {
        solventLink = place and GetItemLink(place.bagId, place.slotIndex) or nil,
        effects = options.effectsForCombo and options.effectsForCombo(normalized, job.index) or nil,
        -- The sorted combination loses which rune is which; the build's own order has the
        -- aspect rune last.
        aspect = options.shape == "enchanting" and combo.reagents[2] or nil,
    }
    job.products[#job.products + 1] = NewProduct(itemId, link, normalized, options.shape, extra)
end

local function Finish(job)
    jobs[job.station] = nil
    table.sort(job.products, ProductSearch.Less)
    local builtAt = GetTimeStamp()
    cache[job.station] = { products = job.products, builtAt = builtAt, total = job.total }
    SaveResult(job.station, job.products, builtAt, job.total)
    if job.onProgress then
        job.onProgress()
    end
end

-- Sends the list the build's progress and remembers what it was sent.
local function NotifyProgress(job)
    job.notifiedChecked = job.checked
    job.notifiedRows = #job.products
    job.lastNotifyMs = GetGameTimeMilliseconds()
    if job.onProgress then
        job.onProgress()
    end
end

local Step

-- Runs the job's next chunk later in this frame. There is at most one pending chunk per
-- job, so a paused job that resumes before its pending chunk runs does not get a second
-- chain of chunks.
local function ScheduleStep(job)
    if job.scheduled then
        return
    end
    job.scheduled = true
    zo_callLater(function()
        job.scheduled = false
        Step(job)
    end, 0)
end

Step = function(job)
    if jobs[job.station] ~= job or job.paused then
        return
    end
    if not job.options.isStationOpen() then
        job.paused = true
        return
    end
    local options = job.options
    local startMs = GetGameTimeMilliseconds()
    local sinceClock = 0
    while true do
        local combo = job.nextCombo()
        if not combo then
            Finish(job)
            return
        end
        job.checked = job.checked + 1
        -- The probe gives the product's item ID, and its link when it already has it.
        local itemId, link = options.probe(combo, job.index)
        if itemId then
            link = link or options.productLinkForCombo(combo, job.index)
            local uid = ProductSearch.Uid(options.shape, itemId, link, combo)
            if not job.seen[uid] then
                job.seen[uid] = true
                AddProduct(job, itemId, combo, link)
            end
        end
        sinceClock = sinceClock + 1
        if sinceClock >= CLOCK_EVERY then
            sinceClock = 0
            if GetGameTimeMilliseconds() - startMs >= STEP_BUDGET_MS then
                break
            end
        end
    end
    local changed = job.checked ~= job.notifiedChecked or #job.products ~= job.notifiedRows
    if changed and job.onProgress and GetGameTimeMilliseconds() - job.lastNotifyMs >= PROGRESS_INTERVAL_MS then
        NotifyProgress(job)
    end
    ScheduleStep(job)
end

-- Starts a build from the bags as they are now, dropping any build in progress.
local function StartJob(options, onProgress, index, roles)
    index = index or Favorites.IndexIngredientBags()
    roles = roles or CollectRoles(options, index)
    local job =
    {
        station = options.station,
        options = options,
        signature = Signature(options, roles),
        index = index,
        nextCombo = MakeEnumerator(options, roles),
        total = CountCombos(options, roles),
        checked = 0,
        products = {},
        seen = {},
        paused = false,
        lastNotifyMs = 0,
        onProgress = onProgress,
    }
    jobs[options.station] = job
    ScheduleStep(job)
end

-- Called each time the list opens. A paused build resumes where it stopped when the bags
-- are the same, and starts again when they are not. With no build, the saved list is
-- read, and only a station with nothing saved starts a first build. `onProgress` runs at
-- most every PROGRESS_INTERVAL_MS while the build runs, and when it finishes.
function ProductSearch.Open(options, onProgress)
    local station = options.station
    local job = jobs[station]
    if job then
        job.onProgress = onProgress
        if job.paused then
            local index = Favorites.IndexIngredientBags()
            local roles = CollectRoles(options, index)
            if Signature(options, roles) == job.signature then
                -- The same item IDs, but a stack may have moved slots: probe with this read.
                job.paused = false
                job.index = index
                job.options = options
                ScheduleStep(job)
            else
                StartJob(options, onProgress, index, roles)
            end
        end
        return
    end
    if LoadSaved(options) then
        return
    end
    StartJob(options, onProgress)
end

-- Throws the shown list away and builds it again from the bags as they are now.
function ProductSearch.Refresh(options, onProgress)
    StartJob(options, onProgress)
end

-- Stops the station's build where it is; Open resumes it. The list calls this when it
-- closes, so no bag checks run while nobody can see the list.
function ProductSearch.Pause(station)
    local job = jobs[station]
    if job then
        job.paused = true
    end
end

function ProductSearch.IsBuilding(station)
    return jobs[station] ~= nil
end

-- The list state for a station: { building, checked, total, products, builtAt }. While a
-- build runs, `products` are the ones found so far and `checked` counts the mixes tried;
-- otherwise they are the last finished or saved list, sorted, with the time it was built.
-- nil when nothing has been built or saved. Do not change the product list the caller gets.
function ProductSearch.Result(station)
    local job = jobs[station]
    if job then
        return { building = true, checked = job.checked, total = job.total, products = job.products, builtAt = 0 }
    end
    local done = cache[station]
    if done then
        return { building = false, checked = done.total, total = done.total, products = done.products, builtAt = done.builtAt }
    end
    return nil
end
