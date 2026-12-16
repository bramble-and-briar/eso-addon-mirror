-- BetterCharacterOverviewHeldActions.lua: where every copy of one item is, as a row of counts on every item tooltip.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local CharacterId = I.CharacterId
local Guard = I.Guard
local HeldLog = I.HeldLog
local LogOn = I.LogOn
local Now = I.Now
local TooltipLog = I.TooltipLog
-- @imports end

-- ---------------------------------------------------------------------
-- Held counts: where every copy is, on every item tooltip
-- ---------------------------------------------------------------------
-- ESO's item tooltips count an item in this character's bag, the bank, the
-- Craft Bag, housing storage and the Furnishing Vault (see
-- ZO_Tooltip:AddTopLinesToTopSection), but those counts cannot be relied
-- on: the game sees storage chests and the Furnishing Vault only inside a
-- house, and it showed nothing for a set amulet with 7 copies in the bank
-- and 22 in a storage chest. So BCO counts every place itself: this
-- character's bag, the bank, housing storage, the Furnishing Vault,
-- characters (equipped on this one; backpack and equipped on the others),
-- furnishings placed in owned houses, and the account's guild store
-- listings. All of it is drawn in the game's own count row, so the counts
-- stand side by side with the game's Craft Bag count (BCO keeps no
-- snapshot of the Craft Bag): the game draws its lines for the first four
-- from BCO's numbers (see CaptureItemLinkStacks), and BCO adds the last
-- three to that row as the game hands it to the tooltip (see
-- AddRowWithHeldLines).
--
-- Where the numbers come from, per place:
--   bag, bank          the game sees these everywhere and live, so its
--                      number is used when it has one; the snapshot
--                      otherwise (gear the game does not count).
--   storage, vault     the snapshot when it has one; the game's number
--                      only where no snapshot holds the item.
--   everything else    the snapshots; the game does not count them.
--
-- The counts come from a small resident index, separate from the All
-- Inventories aggregate (which is released whenever Inventory closes): one
-- { item key -> count } map per snapshot source, under the source keys the
-- aggregate uses. It is built once per session in chunks; after that a
-- rescanned source recounts just itself. A tooltip costs one string match
-- plus one hash lookup per source and no API calls of its own.
--
-- A row of All Inventories groups copies by its own rule (see RowKey:
-- bound and unbound copies are separate rows there), so the tooltip BCO
-- lays out for a row takes its counts from that row's own locations
-- instead (see GetRowHeldCounts): its icons always add up to ITEM
-- LOCATIONS above them.
local HELD_BAG = 1
local HELD_BANK = 2
local HELD_STORAGE = 3
local HELD_VAULT = 4
local HELD_CHARACTERS = 5
local HELD_HOUSES = 6
local HELD_LISTED = 7
local HELD_PLACE_COUNT = 7

-- Drawn in this order. The first four are the places the game counts too,
-- under the game's own icons.
local HELD_LINES = {
    [HELD_BAG] = {
        icon = "EsoUI/Art/Tooltips/icon_bag.dds",
        label = "Bag",
    },
    [HELD_BANK] = {
        icon = "EsoUI/Art/Tooltips/icon_bank.dds",
        label = "Bank",
    },
    [HELD_STORAGE] = {
        icon = "EsoUI/Art/Tooltips/icon_house_bank.dds",
        label = "Housing storage",
    },
    [HELD_VAULT] = {
        icon = "EsoUI/Art/Tooltips/icon_furniture_vault.dds",
        label = "Furnishing Vault",
    },
    [HELD_CHARACTERS] = {
        icon = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_social.dds",
        label = "Characters",
        tinted = true,
    },
    [HELD_HOUSES] = {
        icon = "EsoUI/Art/Icons/mapKey/mapKey_housing.dds",
        label = "Houses",
        tinted = true,
    },
    [HELD_LISTED] = {
        icon = "EsoUI/Art/Guild/Gamepad/gp_ownership_icon_guildTrader.dds",
        label = "Guild store listings",
        tinted = true,
    },
}

-- The game's four count icons are painted in its normal text colour
-- (C5C29E, measured from the art). The three borrowed from other screens
-- are white art, so they are drawn tinted with that colour to match.
local HELD_ICON_TINT = "C5C29E"

-- The counts of the tooltip being laid out, one per place. Reused by every
-- lookup so a tooltip allocates nothing; valid until the next lookup.
local heldCounts = {}

local function ClearHeldCounts()
    for place = 1, HELD_PLACE_COUNT do
        heldCounts[place] = 0
    end
end

-- Snapshot entries counted per frame while the index builds. Each entry is
-- one question to the game (see HeldKey), one string match and one table
-- write; 500 a frame before the question was asked, halved with it.
local HELD_BUILD_CHUNK = 250

-- Identifies "the same item": every field of the link that makes the item
-- what it is (item id, subtype, level, enchantment, transmuted trait,
-- style, crafted, and the trailing field that tells crafted potions and
-- poisons apart) and none of the three that only describe one copy's
-- state, which sit just before that trailing field: bound, stolen, and
-- condition or charges. A copy with another enchantment or trait is a
-- different item, as it is a different row of All Inventories; a worn or
-- bound copy still matches a fresh one in a store. A link in any other
-- shape is its own key.
--
-- An item the Craft Bag can hold is its item id and nothing else: the
-- Craft Bag keeps one stack an item id (the id is its slot), so the game
-- itself tells no two copies of one apart, whatever their links say. A
-- material listed at a guild trader is then the material in the Craft
-- Bag, also where the listing carries another link than the Craft Bag's
-- copy.
local function HeldKey(itemLink)
    if CanItemLinkBeVirtual(itemLink) then
        local itemId = string.match(itemLink, "^|H%d:item:(%d+)")

        if itemId then
            return itemId
        end
    end

    local head, tail = string.match(
        itemLink,
        "^|H%d:item:([%d:]+):%d+:%d+:%d+:(%d+)|h"
    )

    if not head then
        return itemLink
    end

    if tail == "0" then
        return head
    end

    return head .. ":" .. tail
end

-- Adds one snapshot list into a { key -> count } map. Returns the number
-- of entries walked so the chunked build can budget itself.
local function AddHeldCounts(counts, items)
    for index = 1, #items do
        local snapshot = items[index]
        local itemLink = snapshot and snapshot.itemLink

        if type(itemLink) == "string" and itemLink ~= "" then
            local key = HeldKey(itemLink)
            counts[key] =
                (counts[key] or 0) + (snapshot.count or 1)
        end
    end

    return #items
end

local function CountHeldSource(source)
    local counts = {}
    local walked = AddHeldCounts(counts, source.items)

    source.counts = counts
    source.items = nil
    return walked
end

-- Which place a snapshot source counts under, from its source key (the
-- keys BCO:CollectSources gives the aggregate). The current character's
-- backpack is the bag; what it has equipped counts with the characters.
function BCO:HeldPlaceOfSource(sourceKey, currentId)
    if sourceKey == "bank" then
        return HELD_BANK
    end

    local prefix, id, part = string.match(
        sourceKey,
        "^(%a+):([^:]+):?(.*)$"
    )

    if prefix == "char" then
        if part == "backpack" and id == currentId then
            return HELD_BAG
        end

        return HELD_CHARACTERS
    elseif prefix == "storage" then
        local storage = (self.savedVars.shared.storage or {})[id]

        if type(storage) == "table"
            and storage.isFurnitureVault == true
            or BAG_FURNITURE_VAULT ~= nil
                and tonumber(id) == BAG_FURNITURE_VAULT
        then
            return HELD_VAULT
        end

        return HELD_STORAGE
    elseif prefix == "house" then
        return HELD_HOUSES
    elseif prefix == "guild" then
        return HELD_LISTED
    end

    return nil
end

-- Lists the snapshot sources that hold anything, uncounted, under the
-- source keys the All Inventories aggregate uses. With onlyKind, just the
-- sources of that place.
function BCO:CollectHeldSources(onlyKind)
    local sources = {}
    local currentId = CharacterId()
    local shared = self.savedVars.shared or {}

    local function Add(key, items)
        if type(items) ~= "table" or #items == 0 then
            return
        end

        local kind = BCO:HeldPlaceOfSource(key, currentId)

        if kind and (onlyKind == nil or kind == onlyKind) then
            sources[#sources + 1] = {
                key = key,
                kind = kind,
                items = items,
            }
        end
    end

    for characterId, character in pairs(
        self.savedVars.characters or {}
    ) do
        if type(character) == "table" then
            local key = "char:" .. tostring(characterId)

            Add(key .. ":backpack", character.backpack)
            Add(key .. ":worn", character.worn)
        end
    end

    Add("bank", shared.bank and shared.bank.items)

    for storageKey, storage in pairs(shared.storage or {}) do
        if type(storage) == "table" then
            Add(
                "storage:" .. tostring(storage.bagId or storageKey),
                storage.items
            )
        end
    end

    for houseKey, house in pairs(shared.houses or {}) do
        if type(house) == "table" then
            local houseId = house.houseId
                or tonumber(houseKey)
                or 0

            Add("house:" .. tostring(houseId), house.items)
        end
    end

    for listingKey, listing in pairs(
        shared.guildListings or {}
    ) do
        if type(listing) == "table" then
            local guildId = listing.guildId
                or tonumber(listingKey)
                or 0

            Add("guild:" .. tostring(guildId), listing.items)
        end
    end

    return sources
end

-- ---------------------------------------------------------------------
-- Debug lines, written only while /bcolog is on
-- ---------------------------------------------------------------------
local function ItemIdOfLink(itemLink)
    return string.match(itemLink, "^|H%d:item:(%d+)")
end

-- "building", "none", or the number of sources with a count per place in
-- the order drawn (bag/bank/storage/vault/characters/houses/listed).
local function IndexState()
    if BCO.heldBuilding then
        return "building"
    end

    local sources = BCO.heldSources

    if not sources then
        return "none"
    end

    local perPlace = {}

    for place = 1, HELD_PLACE_COUNT do
        perPlace[place] = 0
    end

    for index = 1, #sources do
        local kind = sources[index].kind

        perPlace[kind] = perPlace[kind] + 1
    end

    return string.format(
        "%d source(s) %s",
        #sources,
        table.concat(perPlace, "/")
    )
end

-- What the Craft Bag holds of a listed item, beside the listing's own
-- link and key: the Craft Bag keeps an item in the slot numbered by its
-- item id, so the two links can be told apart without a tooltip.
local function CraftBagCopy(itemLink)
    local itemId = tonumber(ItemIdOfLink(itemLink))

    if not itemId
        or type(CanItemLinkBeVirtual) ~= "function"
        or BAG_VIRTUAL == nil
    then
        return "Craft Bag not asked"
    end

    local okCan, can = pcall(CanItemLinkBeVirtual, itemLink)

    if not okCan or not can then
        return "not a Craft Bag item"
    end

    local okLink, bagLink = pcall(
        GetItemLink,
        BAG_VIRTUAL,
        itemId,
        LINK_STYLE_DEFAULT
    )

    if not okLink or type(bagLink) ~= "string" or bagLink == "" then
        return "the Craft Bag holds none"
    end

    local okCount, count = pcall(
        GetSlotStackSize,
        BAG_VIRTUAL,
        itemId
    )

    return string.format(
        "the Craft Bag holds %s x%s, key %s: %s",
        bagLink,
        tostring(okCount and count),
        HeldKey(bagLink),
        HeldKey(bagLink) == HeldKey(itemLink)
            and "the same key"
            or "ANOTHER KEY"
    )
end

-- Every guild's listings as saved, each beside what the index counts for
-- it and what the Craft Bag holds of it.
function BCO:LogHeldState(reason)
    if not LogOn() then
        return
    end

    HeldLog(
        "state (%s), v%s: tooltip hook %s, listing hook %s, index %s",
        tostring(reason),
        tostring(self.version),
        self.heldHookInstalled and "in place" or "NOT in place",
        self.listingPostHookInstalled
            and "in place"
            or "not placed yet (placed as a trader opens)",
        IndexState()
    )

    local indexed = {}

    for index = 1, #(self.heldSources or {}) do
        local source = self.heldSources[index]

        indexed[source.key] = source.counts
    end

    local now = Now()
    local guilds = 0

    for listingKey, listing in pairs(
        self.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table" then
            guilds = guilds + 1

            local entries = listing.entries or {}
            local counts = indexed[
                "guild:" .. tostring(
                    listing.guildId or tonumber(listingKey) or 0
                )
            ]

            HeldLog(
                "  guild %s (%s): %d listing(s) saved, %d item(s) to count, read %s s ago, %s",
                tostring(listing.name),
                tostring(listingKey),
                #entries,
                #(listing.items or {}),
                tostring(now - (tonumber(listing.updated) or 0)),
                counts and "in the index" or "NOT in the index"
            )

            for index = 1, math.min(#entries, 30) do
                local link = entries[index].itemLink

                if type(link) == "string" then
                    HeldLog(
                        "    %s x%s, key %s, index counts %s; %s",
                        link,
                        tostring(entries[index].count),
                        HeldKey(link),
                        tostring(counts and counts[HeldKey(link)]),
                        CraftBagCopy(link)
                    )
                end
            end
        end
    end

    if guilds == 0 then
        HeldLog("  no guild's listings are saved")
    end
end

-- The listings saved of one item id, whatever their links: said on the
-- tooltip line of an item that shows no guild trader count.
local function ListingsOfItem(itemLink)
    local itemId = ItemIdOfLink(itemLink)
    local key = HeldKey(itemLink)
    local guilds, saved, found = 0, 0, {}

    for listingKey, listing in pairs(
        BCO.savedVars.shared.guildListings or {}
    ) do
        if type(listing) == "table" then
            guilds = guilds + 1

            local entries = listing.entries or {}

            saved = saved + #entries

            for index = 1, #entries do
                local link = entries[index].itemLink

                if type(link) == "string"
                    and itemId ~= nil
                    and ItemIdOfLink(link) == itemId
                    and #found < 8
                then
                    found[#found + 1] = string.format(
                        "  %s (%s) lists %s x%s, key %s: %s",
                        tostring(listing.name),
                        tostring(listingKey),
                        link,
                        tostring(entries[index].count),
                        HeldKey(link),
                        HeldKey(link) == key
                            and "the same key"
                            or "ANOTHER KEY"
                    )
                end
            end
        end
    end

    return string.format(
        "%d listing(s) of item id %s among %d saved in %d guild(s)",
        #found,
        tostring(itemId),
        saved,
        guilds
    ), found
end

-- One line per item per change of what its tooltip shows: the link the
-- tooltip was given, its key, the count per place, what the game counted
-- and the state of the index.
local loggedTooltips, loggedTooltipCount = {}, 0

local function LogTooltip(itemLink, counts, isRow, gameCounts)
    local signature = table.concat(counts, "/", 1, HELD_PLACE_COUNT)
        .. " | " .. gameCounts
        .. " | " .. IndexState()

    if loggedTooltips[itemLink] == signature then
        return
    end

    if loggedTooltips[itemLink] == nil then
        if loggedTooltipCount >= 300 then
            loggedTooltips, loggedTooltipCount = {}, 0
        end

        loggedTooltipCount = loggedTooltipCount + 1
    end

    loggedTooltips[itemLink] = signature

    local listings, found = "", nil

    if counts[HELD_LISTED] == 0 then
        listings, found = ListingsOfItem(itemLink)
        listings = "; no guild trader count: " .. listings
    end

    TooltipLog(
        "%s, key %s%s: bag/bank/storage/vault/characters/houses/listed %s | the game's bag/bank/craft bag/storage/vault %s | index %s%s",
        itemLink,
        HeldKey(itemLink),
        isRow and ", a row of All Inventories" or "",
        table.concat(counts, "/", 1, HELD_PLACE_COUNT),
        gameCounts,
        IndexState(),
        listings
    )

    for index = 1, #(found or {}) do
        TooltipLog("%s", found[index])
    end
end

-- Builds the whole index from SavedVariables, a chunk per frame. Tooltips
-- keep reading the previous index (none on the first build) until the new
-- one is complete.
function BCO:StartHeldBuild()
    self.heldToken = (self.heldToken or 0) + 1
    local token = self.heldToken

    local sources = self:CollectHeldSources()
    local sourceIndex = 1

    self.heldBuilding = true

    local function ProcessChunk()
        if token ~= BCO.heldToken then
            return
        end

        local walked = 0

        while sourceIndex <= #sources
            and walked < HELD_BUILD_CHUNK
        do
            walked = walked
                + CountHeldSource(sources[sourceIndex])
            sourceIndex = sourceIndex + 1
        end

        if sourceIndex <= #sources then
            zo_callLater(ProcessChunk, 0)
            return
        end

        BCO.heldSources = sources
        BCO.heldBuilding = false
        BCO:LogHeldState("index built")
    end

    ProcessChunk()
end

-- Once per session, shortly after the first load screen settles.
function BCO:ScheduleHeldBuild()
    if self.heldBuildScheduled then
        return
    end

    self.heldBuildScheduled = true

    zo_callLater(function()
        BCO:StartHeldBuild()
    end, 1500)
end

-- Recounts the sources of one place from SavedVariables. With onlyKey, the
-- other sources of that place keep the counts they have and just that one
-- is recounted; sources that no longer hold anything drop out either way.
function BCO:RefreshHeldKind(kind, onlyKey)
    local current = self.heldSources
    local refreshed = {}
    local previousCounts = {}

    for index = 1, #current do
        local source = current[index]

        if source.kind == kind then
            previousCounts[source.key] = source.counts
        else
            refreshed[#refreshed + 1] = source
        end
    end

    local sources = self:CollectHeldSources(kind)

    for index = 1, #sources do
        local source = sources[index]
        local kept = onlyKey
            and source.key ~= onlyKey
            and previousCounts[source.key]

        if kept then
            source.counts = kept
            source.items = nil
        else
            CountHeldSource(source)
        end

        refreshed[#refreshed + 1] = source
    end

    self.heldSources = refreshed
end

-- Called for every snapshot source that was rescanned: this character's
-- backpack and equipped items after an inventory change, the bank or a
-- storage chest while it is open, a house, a guild's listings.
function BCO:NoteHeldSourceChanged(sourceKey)
    local kind = self:HeldPlaceOfSource(sourceKey, CharacterId())

    if not kind then
        return
    end

    -- A listing scan also drops guilds the account has left, so every
    -- guild is recounted (a guild holds at most 30 listings). Any other
    -- rescan recounts its own source and leaves the rest as they were.
    local onlyKey = kind ~= HELD_LISTED and sourceKey or nil

    if self.heldBuilding then
        -- The running build captured the snapshot lists as they were;
        -- start over from the current ones.
        self:StartHeldBuild()
    elseif self.heldSources then
        self:RefreshHeldKind(kind, onlyKey)
    end

    if kind == HELD_LISTED and LogOn() then
        HeldLog(
            "listings changed (%s): index %s",
            tostring(sourceKey),
            IndexState()
        )
    end
end

-- Counts the item per place across the index: the copies with the same
-- trait and enchantment, bound or worn or not (see HeldKey). Returns the shared counts array and its sum.
function BCO:GetHeldCounts(itemLink)
    ClearHeldCounts()

    local sources = self.heldSources
    local total = 0

    if not sources or #sources == 0 then
        return heldCounts, total
    end

    local key = HeldKey(itemLink)

    for index = 1, #sources do
        local source = sources[index]
        local count = source.counts[key]

        if count then
            heldCounts[source.kind] =
                heldCounts[source.kind] + count
            total = total + count
        end
    end

    return heldCounts, total
end

-- Counts one All Inventories row per place from the row's own locations,
-- so the icons on its tooltip are the ITEM LOCATIONS list summed by place:
-- the copies in that row and no others. Returns the shared counts array
-- and its sum.
function BCO:GetRowHeldCounts(item)
    local namesByKey = self.sourceNamesByKey

    if not namesByKey or not item.locations then
        return self:GetHeldCounts(item.itemLink)
    end

    ClearHeldCounts()

    local currentId = CharacterId()
    local total = 0

    for sourceKey, name in pairs(namesByKey) do
        local count = item.locations[name]

        if count then
            local kind =
                self:HeldPlaceOfSource(sourceKey, currentId)

            if kind then
                heldCounts[kind] = heldCounts[kind] + count
                total = total + count
            end
        end
    end

    return heldCounts, total
end

local function AddHeldLine(section, quantity, line)
    if quantity <= 0 then
        return
    end

    local narration = SI_GAMEPAD_INVENTORY_STACK_COUNT_NARRATION_FORMATTER
        and zo_strformat(
            SI_GAMEPAD_INVENTORY_STACK_COUNT_NARRATION_FORMATTER,
            line.label,
            quantity
        )
        or string.format("%s: %d", line.label, quantity)

    -- Same markup and size as the game's own bag and bank counts.
    local text

    if line.tinted then
        text = string.format(
            "|c%s|t24:24:%s:inheritcolor|t|r %d",
            HELD_ICON_TINT,
            line.icon,
            quantity
        )
    else
        text = zo_iconTextFormat(line.icon, 24, 24, quantity)
    end

    section:AddLineWithCustomNarration(text, narration)
end

-- What the game counted, for the tooltip being laid out, in the four
-- places BCO counts too.
local gameBag, gameBank, gameStorage, gameVault = 0, 0, 0, 0
-- And in the Craft Bag, which stays the game's own count: kept for the
-- debug log alone.
local gameCraftBag = 0
local realGetItemLinkStacks

-- The tooltip being laid out. laidCounts: its count per place (the shared
-- counts array) once made. laidIsRow: they are a row's of All Inventories.
-- laidThrough: the last place already drawn in the game's row, in the
-- order of HELD_LINES; LAID_NOTHING where BCO draws nothing on this
-- tooltip (no item link, or its count failed).
local LAID_NOTHING = -1
local laidCounts, laidIsRow, laidThrough = nil, false, 0
-- The top section's own AddSectionEvenIfEmpty while the game's call runs.
local realAddRow

-- Counts the item of the tooltip being laid out, per place.
local function MakeLaidCounts(itemLink)
    local rowItem = BCO.tooltipRowItem

    if rowItem and rowItem.itemLink == itemLink then
        -- A row of All Inventories: exactly its ITEM LOCATIONS.
        laidCounts, laidIsRow = (BCO:GetRowHeldCounts(rowItem)), true
        return
    end

    local counts = BCO:GetHeldCounts(itemLink)

    -- The game sees the bag and the bank everywhere, live.
    if gameBag > 0 then
        counts[HELD_BAG] = gameBag
    end

    if gameBank > 0 then
        counts[HELD_BANK] = gameBank
    end

    -- It sees storage and the vault only inside a house.
    if counts[HELD_STORAGE] == 0 then
        counts[HELD_STORAGE] = gameStorage
    end

    if counts[HELD_VAULT] == 0 then
        counts[HELD_VAULT] = gameVault
    end

    laidCounts, laidIsRow = counts, false
end

local GuardedMakeLaidCounts = Guard(
    "an item tooltip's counts",
    MakeLaidCounts
)

-- Stands in for GetItemLinkStacks while the game adds its own count row
-- (see InstallHeldTooltipHook): records what the game counts and gives it
-- BCO's numbers for the bag, the bank, housing storage and the Furnishing
-- Vault, so the game draws those four lines itself, in its own row and
-- order, from what BCO counts. The Craft Bag and Vengeance bag counts pass
-- through. Where BCO has no count to give, the game's numbers pass as they
-- are and the tooltip is the game's own.
local function CaptureItemLinkStacks(itemLink)
    local bag, bank, craftBag, houseBanks, vault, vengeance =
        realGetItemLinkStacks(itemLink)

    gameBag = bag or 0
    gameBank = bank or 0
    gameStorage = houseBanks or 0
    gameVault = vault or 0
    gameCraftBag = craftBag or 0

    if type(itemLink) == "string" and itemLink ~= "" then
        GuardedMakeLaidCounts(itemLink)
    end

    local counts = laidCounts

    if not counts then
        laidThrough = LAID_NOTHING
        return bag, bank, craftBag, houseBanks, vault, vengeance
    end

    laidThrough = HELD_VAULT

    return counts[HELD_BAG], counts[HELD_BANK], craftBag or 0,
        counts[HELD_STORAGE], counts[HELD_VAULT], vengeance or 0
end

local function AddHeldLines(section, counts, firstPlace)
    for place = firstPlace, HELD_PLACE_COUNT do
        AddHeldLine(section, counts[place], HELD_LINES[place])
    end
end

local GuardedAddHeldLines = Guard(
    "an item tooltip's lines",
    AddHeldLines
)

-- Stands in for the top section's AddSectionEvenIfEmpty while the game
-- adds its own count row: the game calls it once, to hand that row over
-- right after its own count lines, and the places the game has no line
-- for (characters, houses, guild store listings) are added to the row
-- first. So every count is in the one row; the game wraps it where it is
-- wider than the tooltip.
local function AddRowWithHeldLines(topSection, row)
    if laidThrough == HELD_VAULT then
        laidThrough = HELD_PLACE_COUNT
        GuardedAddHeldLines(row, laidCounts, HELD_CHARACTERS)
    end

    return realAddRow(topSection, row)
end

-- Runs after the game has added its own row to an item tooltip's top
-- section: the debug line, and whatever the game's call left undrawn. The
-- game's method of this version leaves nothing; one that asks for no stack
-- counts, or hands its row over another way, leaves places that go in a
-- row of BCO's own, the way the game adds its extra-data row.
local function FinishHeldLines(tooltip, topSection, itemLink)
    if laidThrough == LAID_NOTHING
        or type(itemLink) ~= "string"
        or itemLink == ""
    then
        return
    end

    if not laidCounts then
        MakeLaidCounts(itemLink)
    end

    local counts = laidCounts

    if LogOn() then
        -- A line that cannot be written leaves the tooltip as it was.
        pcall(
            LogTooltip,
            itemLink,
            counts,
            laidIsRow,
            string.format(
                "%d/%d/%d/%d/%d",
                gameBag,
                gameBank,
                gameCraftBag,
                gameStorage,
                gameVault
            )
        )
    end

    local undrawn = 0

    for place = laidThrough + 1, HELD_PLACE_COUNT do
        undrawn = undrawn + counts[place]
    end

    if undrawn == 0 then
        return
    end

    local section = topSection:AcquireSection(
        tooltip:GetStyle("topSubsectionItemDetails")
    )

    AddHeldLines(section, counts, laidThrough + 1)
    topSection:AddSection(section)
end

local GuardedFinishHeldLines = Guard(
    "an item tooltip's row",
    FinishHeldLines
)

-- Crafting stations lay their result out in tooltips of their own rather
-- than in GAMEPAD_TOOLTIPS; these are the ones created by name when the UI
-- loads.
local HELD_STATION_TOOLTIP_NAMES = {
    "ZO_GamepadProvisionerTopLevelTooltip",
    "ZO_GamepadAlchemyTopLevelTooltip",
    "ZO_GamepadEnchantingTopLevelTooltip",
    "ZO_RetraitStation_Reconstruct_GamepadTopLevelResultTooltip",
}

-- A tooltip copies ZO_Tooltip's methods into itself when it initializes
-- (zo_mixin in ZO_Tooltip:Initialize), so the hook goes on ZO_Tooltip for
-- every tooltip that initializes from here on, and on each tooltip that
-- already holds its own copy. Tooltip layout runs no protected functions,
-- and a tooltip control is not a table, so this wraps the method the way
-- ZO_PostHook does rather than through SecurePostHook. For the length of
-- the game's call the wrap stands in for two things the game's method
-- calls: GetItemLinkStacks, to give the game BCO's numbers for its own
-- lines, and the top section's AddSectionEvenIfEmpty, to add BCO's lines
-- to the game's row before the game hands it over.
function BCO:InstallHeldTooltipHook()
    local METHOD = "AddTopLinesToTopSection"

    local settings = self.savedVars and self.savedVars.settings

    if settings and settings.tooltipCounts == false then
        return false
    end

    if self.heldHookInstalled
        or type(ZO_Tooltip) ~= "table"
        or type(ZO_Tooltip[METHOD]) ~= "function"
    then
        return false
    end

    self.heldHookInstalled = true

    local function Hook(object)
        local existing = object[METHOD]

        object[METHOD] = function(tooltip, topSection, itemLink, ...)
            gameBag, gameBank, gameStorage, gameVault = 0, 0, 0, 0
            gameCraftBag = 0
            laidCounts, laidIsRow, laidThrough = nil, false, 0

            -- The game's method reads the global at call time, so the
            -- stand-in is in place for exactly this call and the engine's
            -- function is back before anything else runs, error or not.
            local engine = GetItemLinkStacks

            if engine ~= CaptureItemLinkStacks then
                realGetItemLinkStacks = engine
            end

            GetItemLinkStacks = CaptureItemLinkStacks

            -- A section holds its methods as fields of its own (the game
            -- mixes them into each pooled control), so the stand-in is put
            -- on this top section alone and its own method is back on it
            -- with the engine's function.
            local sectionType = type(topSection)
            local sectionAddRow = (
                    sectionType == "userdata"
                    or sectionType == "table"
                )
                and topSection.AddSectionEvenIfEmpty

            if type(sectionAddRow) == "function"
                and sectionAddRow ~= AddRowWithHeldLines
            then
                realAddRow = sectionAddRow
                topSection.AddSectionEvenIfEmpty = AddRowWithHeldLines
            else
                sectionAddRow = nil
            end

            local ok, failure = pcall(
                existing,
                tooltip,
                topSection,
                itemLink,
                ...
            )

            GetItemLinkStacks = engine

            if sectionAddRow then
                topSection.AddSectionEvenIfEmpty = sectionAddRow
                realAddRow = nil
            end

            if not ok then
                error(failure, 0)
            end

            GuardedFinishHeldLines(tooltip, topSection, itemLink)
        end
    end

    -- A tooltip that has not initialized yet has no method of its own; it
    -- will copy the hooked one from ZO_Tooltip.
    local function HookInitializedTooltip(tooltip)
        if tooltip and type(tooltip[METHOD]) == "function" then
            Hook(tooltip)
        end
    end

    Hook(ZO_Tooltip)

    for _, info in pairs(
        GAMEPAD_TOOLTIPS and GAMEPAD_TOOLTIPS.tooltips or {}
    ) do
        local tip = info.control
            and info.control.container
            and info.control.container.tip

        HookInitializedTooltip(tip and tip.tooltip)
    end

    for index = 1, #HELD_STATION_TOOLTIP_NAMES do
        local control = _G[HELD_STATION_TOOLTIP_NAMES[index]]

        HookInitializedTooltip(control and control.tip)
    end

    return true
end
