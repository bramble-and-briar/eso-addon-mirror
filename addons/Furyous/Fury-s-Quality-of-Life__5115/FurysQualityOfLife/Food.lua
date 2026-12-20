-- Fury's Quality of Life - food: eat again before the food buff runs out, and reminders to eat
-- when you arrive somewhere without one.
-- Idea for the auto eat from Wizard's Wardrobe by STUDLETON, ownedbynico and JN_Slevin
-- (credited on the ESOUI page and README). Our own code.
--
-- 2026.12.11.02: Auto eat never picks a food for you. It follows your food buff: when the buff
-- gets low (or has run out), it eats the food that gives that same buff, a food it saw you eat.
-- Eat a different food and it follows the new buff. With no buff it knows of, it reminds you to
-- eat (3 times at most after each load screen) instead of guessing. "Instances only" forgets the
-- buff when you leave the dungeon or trial, so each run starts fresh.
--
-- Which buffs count as food: LibFoodDrinkBuff (a required library since 1.0.40) knows nearly every
-- food and drink. A food the addon saw you eat counts too.
--
-- Experience drinks and buffs (Psijic, Aetherial and Mythic Aetherial Ambrosia, experience
-- scrolls, event experience buffs) are never food. A food is only learned from really eating it
-- (one left the bag while you were not at a merchant, bank, mailbox or the like).
--
-- Eating uses the game's UseItem, which addons may only call outside combat. So it never eats
-- in combat, while dead, or more than once every 5 seconds; after a fight it eats at once.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Food"
local TICK_NAME = QOL.name .. "FoodTick"
local NAG_NAME = QOL.name .. "FoodNag"   -- the reminders to eat
local REMINDERS = 3            -- reminders at most after each load screen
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
    return LIB_FOOD_DRINK_BUFF:IsAbilityAFoodOrDrinkBuff(abilityId)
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
    QOL.Msg(text, "food", "imp")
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
    sv.foodLinks[eaten.id] = eaten.link
    if triedAt > 0 and GetGameTimeMilliseconds() - triedAt < MATCH_MS + 2000 then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_ATE) .. eaten.link .. ".", "food", "minor")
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
-- Which buff to keep up
------------------------------------------------------------------------------
-- Per character, saved so a reload keeps it: the food buff auto eat keeps up, and (with
-- "Instances only") the dungeon or trial it was in, so leaving forgets it.
local function Keep()
    return QOL.SV().foodKeep[CharKey()]
end

local function ZoneNow()
    return GetZoneId(GetUnitZoneIndex("player"))
end

-- Called while auto eat runs: the buff you have now is the one to keep up.
local function RememberBuff(abilityId)
    local sv = QOL.SV()
    local keep = sv.foodKeep[CharKey()]
    local zone = QOL.InInstance() and ZoneNow() or nil
    if not keep then
        sv.foodKeep[CharKey()] = { buff = abilityId, zone = zone }
    else
        keep.buff = abilityId
        keep.zone = zone or keep.zone
    end
end

-- After a load screen: with "Instances only", leaving the dungeon or trial forgets the buff.
local function ForgetOnLeave()
    local sv = QOL.SV()
    local keep = sv.foodKeep[CharKey()]
    if keep and sv.foodWhere == "instance" and keep.zone and keep.zone ~= ZoneNow() then
        sv.foodKeep[CharKey()] = nil
    end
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

-- 1.0.16: an ability name fit for chat. Crown foods carry the game's internal names, such as
-- "_CRWN Food: HSM, Meal": drop the underscore, spell out CRWN and the H/S/M letters.
local STAT_WORDS = { H = GetString(FURYSQUALITYOFLIFE_HEALTH), S = GetString(FURYSQUALITYOFLIFE_STAMINA), M = GetString(FURYSQUALITYOFLIFE_MAGICKA) }

local function StatList(letters)
    local words = {}
    for letter in string.gmatch(letters, ".") do words[#words + 1] = STAT_WORDS[letter] end
    if #words == 1 then return words[1] end
    return table.concat(words, ", ", 1, #words - 1) .. GetString(FURYSQUALITYOFLIFE_AND) .. words[#words]
end

local function NiceName(abilityId)
    local name = zo_strformat("<<1>>", GetAbilityName(abilityId))
    if name == "" then return GetString(FURYSQUALITYOFLIFE_UNKNOWN_ABILITY) end
    if string.sub(name, 1, 1) ~= "_" then return name end
    name = string.gsub(name, "^_+", "")
    name = string.gsub(name, "CRWN", "Crown")
    name = string.gsub(name, "%w+", function(word)
        if #word <= 3 and string.match(word, "^[HSM]+$") then return StatList(word) end
    end)
    return name
end

local function Tick()
    local sv = QOL.SV()
    if not sv.foodEat or not WhereOk() then return end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return end
    local abilityId, left = QOL.CurrentFoodBuff()
    if abilityId then
        RememberBuff(abilityId)
        if left > sv.foodMinutes * 60 then return end
    else
        local keep = Keep()
        abilityId = keep and keep.buff
        if not abilityId then return end   -- no food yet: the reminders ask you to eat
    end
    local now = GetGameTimeMilliseconds()
    if triedAt > 0 and now - triedAt < TRY_EVERY_MS then return end
    local itemId = sv.foodLearned[abilityId]
    if not itemId then
        SayOnce("unknown" .. abilityId, GetString(FURYSQUALITYOFLIFE_AUTO_EAT_IT_HASN_T_SEEN) .. NiceName(abilityId) ..
            GetString(FURYSQUALITYOFLIFE_SO_IT_WON_T_GUESS_EAT))
        return
    end
    local slot = FindInBag(itemId)
    if not slot then
        SayOnce("out" .. itemId, GetString(FURYSQUALITYOFLIFE_AUTO_EAT_NO) .. (sv.foodLinks[itemId] or NiceName(abilityId)) .. GetString(FURYSQUALITYOFLIFE_LEFT_IN_YOUR_BAG))
        return
    end
    triedAt = now
    CallSecureProtected("UseItem", BAG_BACKPACK, slot)
end

------------------------------------------------------------------------------
-- Reminders to eat
------------------------------------------------------------------------------
function QOL.NoFoodAlert()
    QOL.Alert(GetString(FURYSQUALITYOFLIFE_NO_FOOD_BUFF), QOL.SV().foodWarnSound, 1000, "warn")
end

-- /qol fooddebug: the running food buff, the one auto eat keeps up, and what each food in the bag gives.
function QOL.FoodDebug()
    ScanBag()
    local sv = QOL.SV()
    local abilityId, left = QOL.CurrentFoodBuff()
    if abilityId then
        QOL.Msg("Food buff: " .. NiceName(abilityId) .. " (" .. abilityId .. "), " .. zo_round(left / 60) .. " min left.")
    else
        QOL.Msg("No food buff found.")
    end
    if abilityId then
        local itemId = sv.foodLearned[abilityId]
        QOL.Msg(itemId and ("It saw you eat " .. (sv.foodLinks[itemId] or itemId) .. " for this buff, so Auto eat can eat it again.")
            or "It hasn't seen you eat the food for this buff yet, so Auto eat won't eat it again until you do.")
    end
    if not sv.foodEat then
        QOL.Msg("Auto eat is off.")
    elseif not WhereOk() then
        QOL.Msg("Auto eat is set to Instances only and you're not in one, so it does nothing here. Your food buff counts once you go in.")
    else
        local keep = Keep()
        if keep then
            local itemId = sv.foodLearned[keep.buff]
            QOL.Msg("Auto eat keeps up: " .. NiceName(keep.buff) .. " with " .. (itemId and (sv.foodLinks[itemId] or itemId) or "a food it hasn't seen you eat") ..
                (sv.foodWhere == "instance" and ", until you leave this place." or ", until you eat something else."))
        else
            QOL.Msg("Auto eat keeps up: nothing yet. Eat a food and it keeps that one going.")
        end
    end
    for _, food in pairs(foodSlots) do
        local useId = GetItemLinkOnUseAbilityId(food.link)
        QOL.Msg(food.link .. " gives " .. NiceName(useId) .. " (" .. useId .. ")")
    end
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

-- After each load screen, without a food buff: a reminder, then again every few minutes (you
-- pick how often), 3 at most, until you eat. Never in a fight or while dead: then it waits.
-- The No food warning gives them in dungeons, trials and the like, with a flash and sound;
-- Auto eat gives them wherever it eats, as a chat line.
local warnedAt = 0
local remindLeft = 0

local function StopNag()
    EVENT_MANAGER:UnregisterForUpdate(NAG_NAME)
end

local function RemindHere()
    local sv = QOL.SV()
    local warn = sv.foodWarn and QOL.InInstance()
    local eat = sv.foodEat and WhereOk()
    return warn or eat, warn, eat
end

local function Remind()
    local any, warn, eat = RemindHere()
    if not any or remindLeft <= 0 or QOL.CurrentFoodBuff() then
        StopNag()
        return false
    end
    remindLeft = remindLeft - 1
    warnedAt = GetGameTimeMilliseconds()
    if warn then QOL.NoFoodAlert() end
    QOL.Msg(GetString(FURYSQUALITYOFLIFE_YOU_HAVE_NO_FOOD_OR_DRINK) .. (eat and (GetString(FURYSQUALITYOFLIFE_EAT_ONE_AND_AUTO_EAT_KEEPS)) or ""), "food", "imp")
    return true
end

local function Nag()
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return end
    if GetGameTimeMilliseconds() - warnedAt < QOL.SV().foodWarnRepeat * 60000 then return end
    Remind()
end

local function CheckArrival()
    remindLeft = REMINDERS
    if not Remind() then return end
    if QOL.SV().foodWarnRepeat > 0 and remindLeft > 0 then
        StopNag()
        EVENT_MANAGER:RegisterForUpdate(NAG_NAME, 5000, Nag)
    end
end

local function OnActivated()
    said = {}
    StopNag()
    ForgetOnLeave()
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
    sv.foodLinks = sv.foodLinks or {}
    sv.foodKeep = sv.foodKeep or {}
    sv.foodLast = nil   -- 2026.12.11.02: "the food this character ate last" is no longer used
    -- forget anything an earlier version learned from an experience buff or drink
    for abilityId, itemId in pairs(sv.foodLearned) do
        local link = sv.foodLinks[itemId]
        if IsXpBuff(abilityId) or (link and IsXpItem(itemId, link)) then
            sv.foodLearned[abilityId] = nil
            sv.foodLinks[itemId] = nil
        end
    end
    QOL.RefreshFood()
end
