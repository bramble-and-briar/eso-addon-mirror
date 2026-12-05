-- Fury's Quality of Life - food: eat again before the food buff runs out, and a warning when
-- you arrive in a dungeon, trial, arena, the Endless Archive or a battleground without one.
-- Idea for the auto eat from Wizard's Wardrobe by STUDLETON, ownedbynico and JN_Slevin
-- (credited in the settings, README and ESOUI page). Our own code.
--
-- Which food: the one whose buff is running out, found in the bag the way Wizard's Wardrobe
-- does it (each food and drink in the bag is matched to the running buff), so there is nothing
-- to set up. With no buff at all it eats the food this character ate last. It also remembers
-- each food it sees you eat, in case the game's item data doesn't name the buff.
--
-- Which buffs count as food: LibFoodDrinkBuff (an optional library) knows nearly every food and
-- drink; without it, only the foods the addon saw you eat count.
--
-- 1.0.9: experience drinks and buffs (Psijic, Aetherial and Mythic Aetherial Ambrosia, experience
-- scrolls, event experience buffs) are never food: such a drink is not learned, not counted as
-- your food buff and never drunk by Auto eat. A food is also only learned from really eating it
-- (one left the bag while you were not at a merchant, bank, mailbox or the like).
--
-- Eating uses the game's UseItem, which addons may only call outside combat. So it never eats
-- in combat, while dead, or more than once every 5 seconds; after a fight it eats at once.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Food"
local TICK_NAME = QOL.name .. "FoodTick"
local NAG_NAME = QOL.name .. "FoodNag"   -- 1.0.16: the no-food warning again every few minutes
local LONG_BUFF = 600          -- seconds; a food buff lasts 30 minutes or more
local MATCH_MS = 3000          -- the bag change and the buff start must be this close
local TRY_EVERY_MS = 5000

local foodSlots = {}           -- backpack slot -> { id, link } of the food or drink in it
local eaten                    -- { id, link, at }: a food or drink just left the bag
local gained                   -- { abilityId, at }: a long buff just started
local triedAt = 0              -- when we last called UseItem
local said = {}                -- chat lines already said in this zone

-- Buffs that raise experience gained. They last as long as a food buff and some come from a
-- drink (the Ambrosias), but they are not food. The numbers are the game's ability ids for:
-- Psijic Ambrosia, experience scroll, anniversary cake, the three Crown experience scrolls,
-- Mythic Aetherial Ambrosia, Aetherial Ambrosia, and the Jester's Festival experience pie.
local XP_BUFFS = {
    [64210] = true, [66776] = true, [77123] = true,
    [85501] = true, [85502] = true, [85503] = true,
    [88445] = true, [89683] = true, [91369] = true,
}
local XP_WORD = "experience"   -- English game text; other languages rely on the list above
local xpBuffSeen = {}          -- abilityId -> true/false, so the text is only read once
local xpItemSeen = {}          -- itemId -> true/false

local function SaysExperience(text)
    return text ~= nil and string.find(zo_strlower(text), XP_WORD, 1, true) ~= nil
end

-- Is this buff an experience boost (not food)?
local function IsXpBuff(abilityId)
    if XP_BUFFS[abilityId] then return true end
    local seen = xpBuffSeen[abilityId]
    if seen == nil then
        seen = SaysExperience(GetAbilityDescription(abilityId))
        xpBuffSeen[abilityId] = seen
    end
    return seen
end

-- Is this drink an experience drink (not food)? Its use text says what it gives.
local function IsXpItem(itemId, link)
    local seen = xpItemSeen[itemId]
    if seen == nil then
        local _, _, useText = GetItemLinkOnUseAbilityInfo(link)
        seen = XP_BUFFS[GetItemLinkOnUseAbilityId(link)] == true or SaysExperience(useText)
        xpItemSeen[itemId] = seen
    end
    return seen
end

local function IsFoodItem(bag, slot)
    local itemType = GetItemType(bag, slot)
    if itemType ~= ITEMTYPE_FOOD and itemType ~= ITEMTYPE_DRINK then return false end
    return not IsXpItem(GetItemId(bag, slot), GetItemLink(bag, slot))
end

local function CharKey()
    return GetCurrentCharacterId()
end

-- Is this buff a food or drink buff?
local function IsFoodBuff(abilityId)
    if IsXpBuff(abilityId) then return false end
    if QOL.SV().foodLearned[abilityId] then return true end
    if LIB_FOOD_DRINK_BUFF then return LIB_FOOD_DRINK_BUFF:IsAbilityAFoodOrDrinkBuff(abilityId) end
    return false
end

-- The running food buff: abilityId and seconds left, or nil.
function QOL.CurrentFoodBuff()
    local now = GetGameTimeMilliseconds() / 1000
    for index = 1, GetNumBuffs("player") do
        local _, _, timeEnding, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", index)
        if IsFoodBuff(abilityId) then
            return abilityId, timeEnding - now
        end
    end
    return nil
end

local function SayOnce(key, text)
    if said[key] then return end
    said[key] = true
    QOL.Msg(text)
end

local function WhereOk()
    return QOL.SV().foodWhere == "always" or QOL.InInstance()
end

------------------------------------------------------------------------------
-- Learning which food gives which buff
------------------------------------------------------------------------------
local function Match()
    if not eaten or not gained then return end
    if math.abs(eaten.at - gained.at) > MATCH_MS then return end
    local sv = QOL.SV()
    sv.foodLearned[gained.abilityId] = eaten.id
    sv.foodLast[CharKey()] = eaten.id
    sv.foodLinks[eaten.id] = eaten.link
    if triedAt > 0 and GetGameTimeMilliseconds() - triedAt < MATCH_MS + 2000 then
        QOL.Msg("Ate " .. eaten.link .. ".")
        triedAt = 0
    end
    eaten, gained = nil, nil
end

local function ScanSlot(slot)
    if IsFoodItem(BAG_BACKPACK, slot) then
        foodSlots[slot] = { id = GetItemId(BAG_BACKPACK, slot), link = GetItemLink(BAG_BACKPACK, slot) }
    else
        foodSlots[slot] = nil
    end
end

local function ScanBag()
    foodSlots = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do ScanSlot(slot) end
end

local function OnSlotUpdate(_, _, slot, _, _, _, stackChange)
    local before = foodSlots[slot]
    -- 1.0.9: only really eating counts: exactly one left the bag, and not while at a merchant,
    -- bank, mailbox, trade or any other such window (selling or storing food is not eating).
    if before and stackChange == -1 and GetInteractionType() == INTERACTION_NONE then
        eaten = { id = before.id, link = before.link, at = GetGameTimeMilliseconds() }
        Match()
    end
    ScanSlot(slot)
end

local function OnEffect(_, changeType, _, _, _, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_UPDATED then return end
    if endTime - beginTime < LONG_BUFF then return end
    if IsXpBuff(abilityId) then return end
    gained = { abilityId = abilityId, at = GetGameTimeMilliseconds() }
    Match()
end

------------------------------------------------------------------------------
-- Eating
------------------------------------------------------------------------------
local function FindInBag(itemId)
    for slot, food in pairs(foodSlots) do
        if food.id == itemId and IsItemUsable(BAG_BACKPACK, slot) then return slot end
    end
    return nil
end

-- The food in the bag that gives this buff, as Wizard's Wardrobe does it: look at every food and
-- drink in the bag and pick the one whose buff is the running one. Three ways, first match wins:
-- a pair the addon already saw (you ate it before), the item's own on-use ability being the buff,
-- or the item's on-use ability having the buff's name.
-- A name with only its letters and digits, lower case, "&" read as "and": so the buff
-- "Lava Foot Soup & Saltrice" and the item "Lava Foot Soup-and-Saltrice" come out the same.
local function Plain(text)
    text = zo_strlower(zo_strformat("<<1>>", text or ""))
    text = string.gsub(text, "&", "and")
    return (string.gsub(text, "[^%w]", ""))
end

-- 1.0.16: an ability name fit for chat. Crown foods carry the game's internal names, such as
-- "_CRWN Food: HSM, Meal": drop the underscore, spell out CRWN and the H/S/M letters.
local STAT_WORDS = { H = "Health", S = "Stamina", M = "Magicka" }

local function StatList(letters)
    local words = {}
    for letter in string.gmatch(letters, ".") do words[#words + 1] = STAT_WORDS[letter] end
    if #words == 1 then return words[1] end
    return table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words]
end

local function NiceName(abilityId)
    local name = zo_strformat("<<1>>", GetAbilityName(abilityId))
    if name == "" then return "unknown ability" end
    if string.sub(name, 1, 1) ~= "_" then return name end
    name = string.gsub(name, "^_+", "")
    name = string.gsub(name, "CRWN", "Crown")
    name = string.gsub(name, "%w+", function(word)
        if #word <= 3 and string.match(word, "^[HSM]+$") then return StatList(word) end
    end)
    return name
end

local function Description(text)
    return Plain(string.gsub(text or "", "|c%x%x%x%x%x%x", ""))
end

local function SlotForBuff(abilityId)
    local sv = QOL.SV()
    local learned = sv.foodLearned[abilityId]
    if learned then
        local slot = FindInBag(learned)
        if slot then return slot, "seen" end
    end
    local buffName = Plain(GetAbilityName(abilityId))
    local buffText = Description(GetAbilityDescription(abilityId))
    local byName, byText
    for slot, food in pairs(foodSlots) do
        if IsItemUsable(BAG_BACKPACK, slot) then
            local useId = GetItemLinkOnUseAbilityId(food.link)
            if useId == abilityId then return slot, "id" end
            if not byName and buffName ~= "" and Plain(GetItemLinkName(food.link)) == buffName then byName = slot end
            if not byText and buffText ~= "" then
                local _, _, useText = GetItemLinkOnUseAbilityInfo(food.link)
                if Description(useText) == buffText then byText = slot end
            end
        end
    end
    if byName then return byName, "name" end
    if byText then return byText, "description" end
    -- the food this character ate last, if it is in the bag
    local last = sv.foodLast[CharKey()]
    if last then
        local slot = FindInBag(last)
        if slot then return slot, "last eaten" end
    end
    return nil
end

-- What to eat now: the food of the running buff, else the food this character ate last.
-- Returns the bag slot, or nil and why not.
local function FoodToEat(abilityId)
    local sv = QOL.SV()
    if abilityId then
        local slot = SlotForBuff(abilityId)
        if slot then return slot end
        return nil, "none", NiceName(abilityId)
    end
    local last = sv.foodLast[CharKey()]
    if not last then return nil, "unknown" end
    local slot = FindInBag(last)
    if slot then return slot end
    return nil, "out", sv.foodLinks[last] or "of your food"
end

local function Tick()
    local sv = QOL.SV()
    if not sv.foodEat or not WhereOk() then return end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return end
    local abilityId, left = QOL.CurrentFoodBuff()
    if abilityId and left > sv.foodMinutes * 60 then return end
    local now = GetGameTimeMilliseconds()
    if triedAt > 0 and now - triedAt < TRY_EVERY_MS then return end
    local slot, why, what = FoodToEat(abilityId)
    if not slot then
        if why == "unknown" then
            SayOnce("unknown", "Auto eat: you have no food buff and this character hasn't eaten with it on yet, so it doesn't know which food you want. Eat one by hand.")
        elseif why == "none" then
            SayOnce("none" .. abilityId, "Auto eat: no food in your bag gives " .. what .. ".")
        else
            SayOnce("out" .. what, "Auto eat: no " .. what .. " left in your bag.")
        end
        return
    end
    triedAt = now
    CallSecureProtected("UseItem", BAG_BACKPACK, slot)
end

------------------------------------------------------------------------------
-- Warning when you arrive without food
------------------------------------------------------------------------------
function QOL.NoFoodAlert()
    QOL.Alert("No food buff!", QOL.SV().foodWarnSound, 1000, "warn")
end

-- /qol fooddebug: the running food buff and what each food in the bag gives, to check the match.
function QOL.FoodDebug()
    ScanBag()
    local abilityId, left = QOL.CurrentFoodBuff()
    if abilityId then
        QOL.Msg("Food buff: " .. NiceName(abilityId) .. " (" .. abilityId .. "), " .. zo_round(left / 60) .. " min left.")
        local slot, how = SlotForBuff(abilityId)
        QOL.Msg("It would eat: " .. (slot and (foodSlots[slot].link .. " (matched by " .. how .. ")") or "nothing (no match)"))
    else
        QOL.Msg("No food buff found.")
    end
    for _, food in pairs(foodSlots) do
        local useId = GetItemLinkOnUseAbilityId(food.link)
        QOL.Msg(food.link .. " gives " .. NiceName(useId) .. " (" .. useId .. ")")
    end
    -- 1.0.9: what is left alone because it gives experience, not food
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemType = GetItemType(BAG_BACKPACK, slot)
        if (itemType == ITEMTYPE_FOOD or itemType == ITEMTYPE_DRINK) and not foodSlots[slot] then
            local link = GetItemLink(BAG_BACKPACK, slot)
            QOL.Msg(link .. " is an experience drink (" .. GetItemLinkOnUseAbilityId(link) .. "): Auto eat leaves it alone.")
        end
    end
    local now = GetGameTimeMilliseconds() / 1000
    for index = 1, GetNumBuffs("player") do
        local _, _, timeEnding, _, _, _, _, _, _, _, buffId = GetUnitBuffInfo("player", index)
        if timeEnding - now > 60 then
            if IsXpBuff(buffId) then
                QOL.Msg("Experience buff, not food: " .. NiceName(buffId) .. " (" .. buffId .. ").")
            elseif not IsFoodBuff(buffId) then
                QOL.Msg("Other timed buff, not counted as food: " .. NiceName(buffId) .. " (" .. buffId .. ").")
            end
        end
    end
end

-- 1.0.16: after the arrival warning, it comes back every few minutes (you pick how many) until
-- you have a food buff or leave the place. Never in a fight or while dead: if the time comes
-- then, it waits for the fight to end.
local warnedAt = 0

local function StopNag()
    EVENT_MANAGER:UnregisterForUpdate(NAG_NAME)
end

local function Nag()
    local sv = QOL.SV()
    if not sv.foodWarn or sv.foodWarnRepeat <= 0 or not QOL.InInstance() or QOL.CurrentFoodBuff() then
        StopNag()
        return
    end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return end
    if GetGameTimeMilliseconds() - warnedAt < sv.foodWarnRepeat * 60000 then return end
    warnedAt = GetGameTimeMilliseconds()
    QOL.NoFoodAlert()
    QOL.Msg("You still have no food or drink buff.")
end

local function CheckArrival()
    local sv = QOL.SV()
    if not sv.foodWarn or not QOL.InInstance() then return end
    if QOL.CurrentFoodBuff() then return end
    QOL.NoFoodAlert()
    QOL.Msg("You have no food or drink buff.")
    warnedAt = GetGameTimeMilliseconds()
    if sv.foodWarnRepeat > 0 then
        StopNag()
        EVENT_MANAGER:RegisterForUpdate(NAG_NAME, 5000, Nag)
    end
end

local function OnActivated()
    said = {}
    StopNag()
    -- give the game a moment to show your buffs, and Auto eat a chance to eat first
    zo_callLater(CheckArrival, 4000)
end

------------------------------------------------------------------------------
-- Switching on and off
------------------------------------------------------------------------------
function QOL.RefreshFood()
    local sv = QOL.SV()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForUpdate(TICK_NAME)
    StopNag()
    if sv.foodEat or sv.foodWarn then
        ScanBag()
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_EFFECT_CHANGED, OnEffect)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnActivated)
    end
    if sv.foodEat then
        EVENT_MANAGER:RegisterForUpdate(TICK_NAME, 2000, Tick)
    end
end

function QOL.InitFood()
    local sv = QOL.SV()
    sv.foodLearned = sv.foodLearned or {}
    sv.foodLast = sv.foodLast or {}
    sv.foodLinks = sv.foodLinks or {}
    -- 1.0.9: forget anything an earlier version learned from an experience buff or drink
    for abilityId, itemId in pairs(sv.foodLearned) do
        local link = sv.foodLinks[itemId]
        if IsXpBuff(abilityId) or (link and IsXpItem(itemId, link)) then
            sv.foodLearned[abilityId] = nil
            for charId, lastId in pairs(sv.foodLast) do
                if lastId == itemId then sv.foodLast[charId] = nil end
            end
            sv.foodLinks[itemId] = nil
        end
    end
    for charId, lastId in pairs(sv.foodLast) do
        local link = sv.foodLinks[lastId]
        if link and IsXpItem(lastId, link) then
            sv.foodLast[charId] = nil
            sv.foodLinks[lastId] = nil
        end
    end
    QOL.RefreshFood()
end
