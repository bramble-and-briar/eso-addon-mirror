-- Fury's Quality of Life - food, the key in a fight. Addons can't use items or fill the quickslot wheel in combat,
-- but they may change which wheel slot is the current one. So outside combat your role's default food goes on a free
-- slot, and when a fight starts without food it is your quickslot for five seconds, with a pop-up that names the key.

local QOL = FurysQualityOfLife

local OFFER_NAME = QOL.name .. "FoodKey"
local WHEEL = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
local OFFER_MS = 5000          -- how long the food stays your quickslot
local PLACE_AGAIN_MS = 10000   -- between two tries to put the same food on the wheel

local offer                    -- { wheel, back, text }: the food is your quickslot right now
local placed                   -- { id, at }: the food last sent to the wheel

-- The slot this addon filled for this character, while that same food is still in it. Any other slot is yours.
local function OurSlot()
    local put = QOL.SV().foodWheel[GetCurrentCharacterId()]
    if not put or not IsSlotUsed(put.slot, WHEEL) then return nil end
    return GetItemLinkItemId(GetSlotItemLink(put.slot, WHEEL)) == put.id and put.slot or nil
end

-- Your role's default food: where it is on the wheel, or else where it can go (both nil = the wheel is full).
local function Find(bagSlot)
    local slot = FindActionSlotMatchingItem(BAG_BACKPACK, bagSlot, WHEEL)
    if slot then return slot end
    return nil, OurSlot() or GetFirstFreeValidSlotForItem(BAG_BACKPACK, bagSlot, WHEEL)
end

local function Wanted()
    local sv = QOL.SV()
    if not sv.foodEat or not sv.foodFight then return nil end
    return QOL.RoleFood()
end

-- Puts the food on the wheel when it isn't there. The wheel is only known once the character is in the world.
function QOL.FoodToWheel()
    local itemId, bagSlot = Wanted()
    if not bagSlot or IsUnitInCombat("player") or not IsPlayerActivated() then return end
    local slot, free = Find(bagSlot)
    if slot or not free then return end
    local now = GetGameTimeMilliseconds()
    if placed and placed.id == itemId and now - placed.at < PLACE_AGAIN_MS then return end
    placed = { id = itemId, at = now }
    if CallSecureProtected("SelectSlotItem", BAG_BACKPACK, bagSlot, free, WHEEL) then
        QOL.SV().foodWheel[GetCurrentCharacterId()] = { slot = free, id = itemId }
    end
end

-- One line for the settings: is the food on the wheel?
function QOL.FoodWheelText()
    local _, bagSlot = Wanted()
    if not bagSlot then return GetString(SI_FURYSQUALITYOFLIFE_FOODKEY_NONE) end
    local name = zo_strformat("<<C:1>>", GetItemLinkName(GetItemLink(BAG_BACKPACK, bagSlot)))
    local slot, free = Find(bagSlot)
    if slot or free then return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_FOODKEY_ON), name) end
    return "|c" .. QOL.Theme.HEX.WARN .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_FOODKEY_FULL), name) .. "|r"
end

function QOL.FoodOffered()
    return offer ~= nil
end

-- Your own quickslot back, unless you picked another one in the meantime. The pop-up fades when you ate early.
function QOL.EndFoodOffer(ate)
    if not offer then return end
    EVENT_MANAGER:UnregisterForUpdate(OFFER_NAME)
    if GetCurrentQuickslot() == offer.wheel then SetCurrentQuickslot(offer.back) end
    if ate then QOL.Theme.Alert(offer.text, "warn", 0) end
    offer = nil
end

-- A fight started and you have no food buff.
function QOL.OfferFood()
    local _, bagSlot = Wanted()
    if offer or not bagSlot then return end
    local slot = Find(bagSlot)
    local key = LibFury.Roles.Rotation.ExtraKey("potion")   -- the quickslot key, as you bound it
    if not slot or not key then return end
    offer = { wheel = slot, back = GetCurrentQuickslot(), text = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_FOODKEY_HIT), key) }
    SetCurrentQuickslot(slot)
    QOL.Theme.Alert(offer.text, "warn", OFFER_MS)
    EVENT_MANAGER:RegisterForUpdate(OFFER_NAME, OFFER_MS, function() QOL.EndFoodOffer() end)
end
