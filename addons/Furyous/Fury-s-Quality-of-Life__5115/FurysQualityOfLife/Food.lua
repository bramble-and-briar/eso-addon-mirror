-- Fury's Quality of Life - food: eat again before the food buff runs out, and reminders to eat when
-- you arrive somewhere without one. Idea for the auto eat from Wizard's Wardrobe by STUDLETON,
-- ownedbynico and JN_Slevin (credited on the ESOUI page and README). Our own code. Auto eat only eats
-- the food you ate yourself or the default food you picked for your role.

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
local hungryFight = false      -- a fight started without a food buff, and you still have none

-- Group Finder role -> the saved field of its default food (an item id, 0 = none).
QOL.FOOD_ROLES = { [LFG_ROLE_TANK] = "foodTank", [LFG_ROLE_HEAL] = "foodHealer", [LFG_ROLE_DPS] = "foodDps" }

-- Kind of place (QOL.PlaceSwitch) -> its check box under Where to eat. Any other place is foodElsewhere.
local PLACE_BOX = { logDungeons = "foodDungeons", logTrials = "foodTrials", logArenas = "foodArenas",
    logEndless = "foodEndless", logBGs = "foodBGs" }

-- Buffs that raise experience gained. They last as long as a food buff and some come from a drink (the
-- Ambrosias), but they are not food.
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

-- Is this place ticked under Where to eat?
local function WhereOk()
    return QOL.SV()[PLACE_BOX[QOL.PlaceSwitch()] or "foodElsewhere"]
end

-- Learning which food gives which buff
local function Match()
    if not eaten or not gained then return end
    if math.abs(eaten.at - gained.at) > MATCH_MS then return end
    local sv = QOL.SV()
    sv.foodLearned[gained.abilityId] = eaten.id
    sv.foodLinks[eaten.id] = eaten.link
    local keep = sv.foodKeep[CharKey()]
    if keep then keep.role = GetSelectedLFGRole() end
    if triedAt > 0 and GetGameTimeMilliseconds() - triedAt < MATCH_MS + 2000 then
        QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_ATE_FOOD), eaten.link), "food", "minor")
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
    -- Only really eating counts: exactly one left the bag, and not while at a merchant, bank, mailbox,
    -- trade or any other such window (selling or storing food is not eating).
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
    if IsFoodBuff(abilityId) then QOL.EndFoodOffer(true) end
    Match()
end

-- Which buff to keep up
-- Per character, saved so a reload keeps it: the food buff auto eat keeps up, the role you ate it in, and
-- the dungeon or trial it was in (0 = outside), so leaving can forget it.
local function Keep()
    return QOL.SV().foodKeep[CharKey()]
end

local function ZoneNow()
    if not QOL.InInstance() then return 0 end
    return GetZoneId(GetUnitZoneIndex("player"))
end

-- The default food you picked for the role you have now: its item id, or nil.
local function DefaultFood()
    local field = QOL.FOOD_ROLES[GetSelectedLFGRole()]
    local itemId = field and QOL.SV()[field] or 0
    return itemId ~= 0 and itemId or nil
end

-- Called while auto eat runs: the buff you have now is the one to keep up.
local function RememberBuff(abilityId)
    local sv = QOL.SV()
    local keep = sv.foodKeep[CharKey()]
    if not keep or keep.buff ~= abilityId then
        keep = { buff = abilityId, role = GetSelectedLFGRole() }
        sv.foodKeep[CharKey()] = keep
    end
    keep.zone = ZoneNow()
end

-- After a load screen: going in or out of a dungeon or trial forgets the buff, so each run starts fresh.
-- With Everywhere else ticked it is only forgotten when your role has a default food to eat instead.
local function ForgetOnLeave()
    local sv = QOL.SV()
    local keep = sv.foodKeep[CharKey()]
    if not keep or not keep.zone or keep.zone == ZoneNow() then return end
    if not sv.foodElsewhere or DefaultFood() then sv.foodKeep[CharKey()] = nil end
end

-- Eating
local function FindInBag(itemId)
    for slot, food in pairs(foodSlots) do
        -- the slot is read again: the list can be a moment old
        local same = food.id == itemId and GetItemId(BAG_BACKPACK, slot) == itemId
        if same and IsItemUsable(BAG_BACKPACK, slot) then return slot end
    end
    return nil
end

-- The default food of your role and its slot in the bag; both can be nil.
function QOL.RoleFood()
    local itemId = DefaultFood()
    return itemId, itemId and FindInBag(itemId)
end

-- The food you ate yourself, while you still have the role you ate it in: its buff, or nil. In another role
-- that role's default food comes first.
local function OwnBuff()
    local keep = Keep()
    if not keep then return nil end
    local sameRole = not keep.role or keep.role == GetSelectedLFGRole()
    return (sameRole or not DefaultFood()) and keep.buff or nil
end

-- An ability name fit for chat. Crown foods carry the game's internal names, such as "_CRWN Food: HSM,
-- Meal": drop the underscore, spell out CRWN and the H/S/M letters.
local STAT_WORDS = { H = GetString(SI_ATTRIBUTES1), S = GetString(SI_ATTRIBUTES3), M = GetString(SI_ATTRIBUTES2) }

local function StatList(letters)
    local words = {}
    for letter in string.gmatch(letters, ".") do words[#words + 1] = STAT_WORDS[letter] end
    if #words == 1 then return words[1] end
    return table.concat(words, ", ", 1, #words - 1) .. GetString(SI_LIST_AND_SEPARATOR) .. words[#words]
end

local function NiceName(abilityId)
    local name = zo_strformat("<<1>>", GetAbilityName(abilityId))
    if name == "" then return GetString(SI_FURYSQUALITYOFLIFE_UNKNOWN_ABILITY) end
    if string.sub(name, 1, 1) ~= "_" then return name end
    name = string.gsub(name, "^_+", "")
    name = string.gsub(name, "CRWN", "Crown")
    name = string.gsub(name, "%w+", function(word)
        if #word <= 3 and string.match(word, "^[HSM]+$") then return StatList(word) end
    end)
    return name
end

-- Nothing in the bag to eat: say why, once in each place.
local function SayNothingToEat(buffId, itemId)
    if itemId then
        SayOnce("out" .. itemId, zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_EAT_NO_FOOD_LEFT_IN_YOUR_BAG),
            QOL.SV().foodLinks[itemId] or NiceName(buffId)))
    elseif buffId then
        SayOnce("unknown" .. buffId,
            zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_EAT_IT_HASN_T_SEEN_YOU_EAT), NiceName(buffId)))
    elseif hungryFight then
        SayOnce("none", GetString(SI_FURYSQUALITYOFLIFE_YOU_HAVE_NO_FOOD_OR_DRINK_EAT_ONE))
    end
end

-- Your own food first, then the default food of your role.
local function Eat()
    local buffId, default = OwnBuff(), DefaultFood()
    local own = buffId and QOL.SV().foodLearned[buffId]
    local slot = own and FindInBag(own) or default and FindInBag(default)
    if not slot then
        SayNothingToEat(buffId, own or default)
        return
    end
    triedAt = GetGameTimeMilliseconds()
    CallSecureProtected("UseItem", BAG_BACKPACK, slot)
end

-- Is it time to eat? In a ticked place: with the buff low or gone. Elsewhere: after a fight that started
-- without food, when that box is ticked.
local function TimeToEat()
    local sv = QOL.SV()
    local here = WhereOk()
    if not here and not sv.foodFight then return false end
    local abilityId, left = QOL.CurrentFoodBuff()
    if not abilityId then return here or hungryFight end
    hungryFight = false
    RememberBuff(abilityId)
    return here and left <= sv.foodMinutes * 60
end

local function Tick()
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") or QOL.FoodOffered() then return end
    if not IsGameCameraUIModeActive() then QOL.FoodToWheel() end   -- not while you may be sorting your wheel
    if triedAt > 0 and GetGameTimeMilliseconds() - triedAt < TRY_EVERY_MS then return end
    if TimeToEat() then Eat() end
end

local function OnCombat(_, inCombat)
    if not inCombat or QOL.CurrentFoodBuff() then return end
    hungryFight = true
    QOL.OfferFood()
end

-- The default food drop-downs: every food and drink in your bag, A to Z, and the ones already picked even when
-- the bag has none left. The two lists are shared tables, filled again each time the settings open.
QOL.foodChoices = { names = { GetString(SI_FURYSQUALITYOFLIFE_NONE) }, values = { 0 } }

function QOL.FillFoodChoices()
    ScanBag()
    local sv, links, foods = QOL.SV(), {}, {}
    for _, field in pairs(QOL.FOOD_ROLES) do links[sv[field]] = sv.foodLinks[sv[field]] end
    for _, food in pairs(foodSlots) do links[food.id] = food.link end
    for id, link in pairs(links) do
        foods[#foods + 1] = { id = id, name = zo_strformat("<<C:1>>", GetItemLinkName(link)) }
    end
    table.sort(foods, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
    local names, values = QOL.foodChoices.names, QOL.foodChoices.values
    for i = #names, 2, -1 do names[i], values[i] = nil, nil end
    for i, food in ipairs(foods) do names[i + 1], values[i + 1] = food.name, food.id end
end

-- A default food was picked: it takes the place of what a character ate before in that role.
function QOL.FoodPicked(role)
    local sv = QOL.SV()
    local itemId = sv[QOL.FOOD_ROLES[role]]
    if itemId == 0 then return end
    for _, food in pairs(foodSlots) do
        if food.id == itemId then sv.foodLinks[itemId] = food.link end
    end
    for character, keep in pairs(sv.foodKeep) do
        if not keep.role or keep.role == role then sv.foodKeep[character] = nil end
    end
    QOL.FoodToWheel()
end

-- Reminders to eat
function QOL.NoFoodAlert()
    QOL.Alert(GetString(SI_FURYSQUALITYOFLIFE_NO_FOOD_BUFF), QOL.SV().foodWarnSound, 1000, "warn")
end

local function SayWhatItEats()
    local sv = QOL.SV()
    local buffId, default = OwnBuff(), DefaultFood()
    if buffId then
        local itemId = sv.foodLearned[buffId]
        QOL.Msg("Auto eat keeps up: " .. NiceName(buffId) .. " with "
            .. (itemId and (sv.foodLinks[itemId] or itemId) or "a food it hasn't seen you eat") .. ".")
    end
    QOL.Msg("Default food for your role (" .. GetString("SI_LFGROLE", GetSelectedLFGRole()) .. "): "
        .. (default and (sv.foodLinks[default] or default) or "none picked") .. ".")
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
        QOL.Msg(sv.foodFight and "This place isn't ticked under Where to eat: Auto eat only eats after a fight that started without food."
            or "This place isn't ticked under Where to eat, so Auto eat does nothing here.")
    end
    SayWhatItEats()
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

-- After each load screen, without a food buff: a reminder, then again every few minutes (you pick how
-- often), 3 at most, until you eat. Never in a fight or while dead: then it waits.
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
    QOL.Msg(GetString(eat and SI_FURYSQUALITYOFLIFE_YOU_HAVE_NO_FOOD_OR_DRINK_EAT_ONE or SI_FURYSQUALITYOFLIFE_YOU_HAVE_NO_FOOD_OR_DRINK),
        "food", "imp")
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
    hungryFight = false
    StopNag()
    ForgetOnLeave()
    -- give the game a moment to show your buffs, and Auto eat a chance to eat first
    zo_callLater(CheckArrival, 4000)
end

-- Switching on and off
function QOL.RefreshFood()
    local sv = QOL.SV()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE)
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
    hungryFight = false
    if sv.foodEat and sv.foodFight then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombat)
        QOL.FoodToWheel()
    end
end

function QOL.InitFood()
    local sv = QOL.SV()
    sv.foodLearned = sv.foodLearned or {}
    sv.foodLinks = sv.foodLinks or {}
    sv.foodKeep = sv.foodKeep or {}
    sv.foodWheel = sv.foodWheel or {}   -- per character: the wheel slot this addon filled, and with what
    sv.foodLast = nil   -- "the food this character ate last" is no longer used
    -- Where to eat was one choice, "instance" or "always", before it became check boxes
    if sv.foodWhere == "always" then sv.foodElsewhere = true end
    sv.foodWhere = nil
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
