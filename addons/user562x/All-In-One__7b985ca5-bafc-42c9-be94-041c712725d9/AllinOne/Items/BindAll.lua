local ME = AllinOne

--------------------------------------------------
-- Config
--------------------------------------------------
local FEATURE       = "Bind"
local BIND_STEP_MS  = 250
local BIND_CHECK_MS = 800

local binding = false

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Say(text)
    ME:Chat(ME:ChatPrefix(FEATURE) .. text)
end

local function Plural(count, word)
    if count == 1 then return "1 " .. word end
    return ZO_CommaDelimitNumber(count) .. " " .. word .. "s"
end

local function IsGearType(itemType)
    return itemType == ITEMTYPE_WEAPON or itemType == ITEMTYPE_ARMOR
end

local function UniqueKey(bagId, slotIndex)
    local id = GetItemUniqueId(bagId, slotIndex)
    if not id then return nil end
    return Id64ToString(id)
end

--------------------------------------------------
-- Bind All
--------------------------------------------------
local function BindCandidates()
    local found = {}
    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsGearType(GetItemType(BAG_BACKPACK, slotIndex))
            and not IsItemBound(BAG_BACKPACK, slotIndex)
            and not IsItemPlayerLocked(BAG_BACKPACK, slotIndex) then
            local itemLink = GetItemLink(BAG_BACKPACK, slotIndex, LINK_STYLE_BRACKETS)
            if IsItemLinkSetCollectionPiece(itemLink)
                and not IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(itemLink)) then
                found[#found + 1] = { slotIndex = slotIndex, itemId = GetItemLinkItemId(itemLink), uniqueId = UniqueKey(BAG_BACKPACK, slotIndex) }
            end
        end
    end
    return found
end

function ME:BindAll()
    if binding then return end
    if IsUnitInCombat("player") then
        Say("Can't bind in combat.")
        return
    end
    local list = BindCandidates()
    if #list == 0 then
        Say("Nothing to bind.")
        return
    end
    binding = true
    local index, bound = 0, {}
    local function Finish()
        zo_callLater(function()
            local count = 0
            for i = 1, #bound do
                local item = bound[i]
                if UniqueKey(BAG_BACKPACK, item.slotIndex) == item.uniqueId and IsItemBound(BAG_BACKPACK, item.slotIndex) then
                    count = count + 1
                end
            end
            binding = false
            if count == 0 then
                Say("Nothing to bind.")
            else
                Say("Bound " .. Plural(count, "item") .. ".")
            end
        end, BIND_CHECK_MS)
    end
    local function Step()
        index = index + 1
        local item = list[index]
        if not item or IsUnitInCombat("player") then
            Finish()
            return
        end
        if UniqueKey(BAG_BACKPACK, item.slotIndex) == item.uniqueId
            and not IsItemBound(BAG_BACKPACK, item.slotIndex)
            and not IsItemSetCollectionPieceUnlocked(item.itemId) then
            if ME:CallGame("BindItem", BAG_BACKPACK, item.slotIndex) then bound[#bound + 1] = item end
        end
        zo_callLater(Step, BIND_STEP_MS)
    end
    Step()
end
