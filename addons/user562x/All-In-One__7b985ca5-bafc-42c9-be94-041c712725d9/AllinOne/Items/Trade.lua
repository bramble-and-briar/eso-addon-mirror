local ME = AllinOne
local Trade = {}
ME.Trade = Trade

--------------------------------------------------
-- Config
--------------------------------------------------
local FEATURE     = "Trade"
local EVENT_NAME  = "AllinOne_Trade"
local MAX_MESSAGE = 345

local linked = {}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Say(text)
    ME:Chat(ME:ChatPrefix(FEATURE) .. text)
end

--------------------------------------------------
-- Trade List
--------------------------------------------------
local function TradeData()
    local cv = ME.charVariables
    if type(cv.lootTradeIds) ~= "table" then cv.lootTradeIds = {} end
    return cv
end

local function UniqueKey(bagId, slotIndex)
    local id = GetItemUniqueId(bagId, slotIndex)
    if not id then return nil end
    return Id64ToString(id)
end

local function InGroupInstance()
    if not (IsUnitInDungeon("player") or (IsPlayerInRaid and IsPlayerInRaid())) then return false end
    local difficulty = GetCurrentZoneDungeonDifficulty()
    return difficulty ~= nil and difficulty ~= DUNGEON_DIFFICULTY_NONE
end

local function CheckZone()
    if not InGroupInstance() then return end
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    local data = TradeData()
    if data.lootTradeZone ~= zoneId then
        data.lootTradeZone = zoneId
        data.lootTradeIds = {}
        linked = {}
    end
end

local function OnNewItem(_, bagId, slotIndex, isNewItem)
    if not isNewItem or not IsItemBoPAndTradeable(bagId, slotIndex) then return end
    local key = UniqueKey(bagId, slotIndex)
    if key then TradeData().lootTradeIds[key] = true end
end

local function IsEligible(bagId, slotIndex)
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual("player", tag) and IsUnitOnline(tag) then
            local displayName = GetUnitDisplayName(tag)
            if IsDisplayNameInItemBoPAccountTable then
                if IsDisplayNameInItemBoPAccountTable(bagId, slotIndex, UndecorateDisplayName(displayName)) then return true end
            else
                for n = 1, GetItemBoPTradeableNumEligibleNames(bagId, slotIndex) do
                    local name = GetItemBoPTradeableEligibleNameByIndex(bagId, slotIndex, n)
                    if name == displayName or name == UndecorateDisplayName(displayName) then return true end
                end
            end
        end
    end
    return false
end

local function TradeCandidates()
    local ids = TradeData().lootTradeIds
    local found, seen = {}, {}
    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local key = UniqueKey(BAG_BACKPACK, slotIndex)
        if key and ids[key] then
            seen[key] = true
            if IsItemBoPAndTradeable(BAG_BACKPACK, slotIndex)
                and (GetItemBoPTimeRemainingSeconds(BAG_BACKPACK, slotIndex) or 0) > 0
                and not IsItemPlayerLocked(BAG_BACKPACK, slotIndex) then
                local itemLink = GetItemLink(BAG_BACKPACK, slotIndex, LINK_STYLE_BRACKETS)
                if IsItemLinkSetCollectionPiece(itemLink) and not IsItemLinkLockedSetPiece(itemLink)
                    and IsEligible(BAG_BACKPACK, slotIndex) then
                    found[#found + 1] = { key = key, itemLink = itemLink }
                end
            else
                ids[key] = nil
            end
        end
    end
    for key in pairs(ids) do
        if not seen[key] then ids[key] = nil end
    end
    return found
end

function Trade:LinkUnwanted()
    if not IsUnitGrouped("player") then
        Say("You're not in a group.")
        return
    end
    local candidates = TradeCandidates()
    local fresh = {}
    for i = 1, #candidates do
        if not linked[candidates[i].key] then fresh[#fresh + 1] = candidates[i] end
    end
    if #fresh == 0 then
        linked = {}
        Say("Nothing left to link.")
        return
    end
    local parts, length, used = {}, 0, 0
    for i = 1, #fresh do
        local itemLink = fresh[i].itemLink
        local added = #itemLink + (#parts > 0 and 1 or 0)
        if #parts > 0 and length + added > MAX_MESSAGE then break end
        parts[#parts + 1] = itemLink
        length = length + added
        linked[fresh[i].key] = true
        used = i
    end
    local left = #fresh - used
    if left > 0 then
        Say(left .. " more to link. Type /tuw again.")
    end
    local text = table.concat(parts, " ")
    zo_callLater(function()
        if type(StartChatInput) == "function" then
            StartChatInput(text, CHAT_CHANNEL_PARTY)
        else
            ZO_GetChatSystem():StartTextEntry(text, CHAT_CHANNEL_PARTY)
        end
    end, 100)
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function Trade:Init()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnNewItem)
    EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_BAG_ID, BAG_BACKPACK, REGISTER_FILTER_IS_NEW_ITEM, true)
end

function Trade:OnPlayerActivated()
    CheckZone()
end

ME:RegisterFeature(Trade)
