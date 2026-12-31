-- AttunableStationChecklistStationActions.lua: which sets exist and what is done for each. The game answers only
-- while a Grand Master station is open, and for that station alone (ConsolidatedSmithingSetData_Manager.lua:275),
-- so each of the four is read when opened and remembered. Attuned stations carried in the bags count as well.
local ASC = AttunableStationChecklist
local Stations = {}

-- The four crafts, each with its bit in a saved mask. icon: part of the texture every station of that craft has,
-- blank or attuned; the game has no function that gives a carried station's craft.
Stations.CRAFTS = {
    { bit = 1, type = CRAFTING_TYPE_BLACKSMITHING, name = "Blacksmithing", icon = "crf_portableblacksmith" },
    { bit = 2, type = CRAFTING_TYPE_CLOTHIER, name = "Clothing", icon = "crf_portabletableleatherworking" },
    { bit = 4, type = CRAFTING_TYPE_WOODWORKING, name = "Woodworking", icon = "crf_portabletablewoodworking" },
    { bit = 8, type = CRAFTING_TYPE_JEWELRYCRAFTING, name = "Jewelry", icon = "crf_portabletablejewelry" },
}

---@param mask integer
---@param bit integer a power of two
---@return boolean
local function Has(mask, bit)
    return mask % (bit * 2) >= bit
end
Stations.Has = Has

---The craft of a carried station, blank or attuned, by its icon.
---@param icon string
---@return table|nil craft one of Stations.CRAFTS
function Stations.CraftOf(icon)
    icon = zo_strlower(icon)
    for _, craft in ipairs(Stations.CRAFTS) do
        if string.find(icon, craft.icon, 1, true) then
            return craft
        end
    end
    return nil
end

---The names of the crafts a mask lacks: "Clothing, Jewelry"; "" when it lacks none.
---@param mask integer
---@return string
function Stations.Missing(mask)
    local names = {}
    for _, craft in ipairs(Stations.CRAFTS) do
        if not Has(mask, craft.bit) then
            names[#names + 1] = craft.name
        end
    end
    return table.concat(names, ", ")
end

---Read the Grand Master station that is open, if one of the player's own is.
local function ReadOpenStation()
    if GetCraftingInteractionMode() ~= CRAFTING_INTERACTION_MODE_CONSOLIDATED_STATION or not IsOwnerOfCurrentHouse() then
        return
    end
    local craftingType = GetCraftingInteractionType()
    local saved = ASC.savedVars
    for _, craft in ipairs(Stations.CRAFTS) do
        if craft.type == craftingType then
            local numSets = GetNumConsolidatedSmithingSets()
            for setIndex = 1, numSets do
                local setId = GetConsolidatedSmithingItemSetIdByIndex(setIndex)
                local mask = saved.masks[setId] or 0
                local had, has = Has(mask, craft.bit), IsConsolidatedSmithingSetIndexUnlocked(setIndex)
                if had ~= has then
                    mask = mask + (has and craft.bit or -craft.bit)
                end
                saved.masks[setId] = mask
            end
            if numSets > 0 and not Has(saved.read, craft.bit) then
                saved.read = saved.read + craft.bit
            end
        end
    end
end

---The attuned stations in the backpack and the bank, as a mask of crafts by set id.
---@return table<integer, integer> masks
---@return integer count how many different ones are carried
local function ReadBags()
    local masks, count = {}, 0
    for _, bagId in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        for slotIndex = 0, GetBagSize(bagId) - 1 do
            if IsItemPlaceableFurniture(bagId, slotIndex) then
                local setId = GetSmithingStationItemSetIdFromItem(bagId, slotIndex)
                if setId and setId ~= 0 then
                    local craft = Stations.CraftOf((GetItemInfo(bagId, slotIndex)))
                    local mask = masks[setId] or 0
                    if craft and not Has(mask, craft.bit) then
                        masks[setId] = mask + craft.bit
                        count = count + 1
                    end
                end
            end
        end
    end
    return masks, count
end

---What is done, craft by craft: unlocked at the player's Grand Master stations when last read, or carried now.
---Marks made by hand are left out: they are for a whole set.
---@return table<integer, integer> masks crafts done, by set id
---@return integer carried attuned stations in the bags
function Stations.Masks()
    local masks, carried = ReadBags()
    for setId, saved in pairs(ASC.savedVars.masks) do
        local mask = masks[setId] or 0
        for _, craft in ipairs(Stations.CRAFTS) do
            if Has(saved, craft.bit) and not Has(mask, craft.bit) then
                mask = mask + craft.bit
            end
        end
        masks[setId] = mask
    end
    return masks, carried
end

---Every craftable set with what is done for it: the sets the game listed at a station, or the table's until
---one has been read.
---@return AscSet[] sets each also with mask (crafts done or carried) and manual
---@return integer carried attuned stations in the bags
function Stations.Sets()
    local saved = ASC.savedVars
    local masks, carried = Stations.Masks()
    local sets, seen = {}, {}
    local function Add(setId)
        if seen[setId] then
            return
        end
        seen[setId] = true
        local mask = masks[setId] or 0
        local manual = saved.manual[setId] == true
        sets[#sets + 1] = {
            id = setId,
            name = zo_strformat(SI_ITEM_SET_NAME_FORMATTER, GetItemSetName(setId)),
            mask = mask,
            manual = manual,
            done = manual or Stations.Missing(mask) == "",
        }
    end
    if next(saved.masks) then
        for setId in pairs(saved.masks) do
            Add(setId)
        end
    else
        for _, row in ipairs(ASC.Data.SITES) do
            Add(row[1])
        end
    end
    return sets, carried
end

---The crafts whose Grand Master station has not been read yet: "Clothing, Jewelry"; "" when all have.
---@return string
function Stations.Unread()
    return Stations.Missing(ASC.savedVars.read)
end

---@param setId integer
---@param done boolean
function Stations.SetManual(setId, done)
    ASC.savedVars.manual[setId] = done or nil
end

function Stations.Initialize()
    local OnStation = ASC.Guard(ReadOpenStation)
    EVENT_MANAGER:RegisterForEvent(ASC.name, EVENT_CRAFTING_STATION_INTERACT, OnStation)
    -- A set was just added to the station that is open.
    EVENT_MANAGER:RegisterForEvent(ASC.name, EVENT_CONSOLIDATED_STATION_SETS_UPDATED, OnStation)
end

ASC.Stations = Stations
