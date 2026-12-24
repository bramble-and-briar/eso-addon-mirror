-- The character's lesson: the banner, the training at the stablemaster, the gold from the bank.

local NS = RidingTrainer
NS.Game = {}
local Game = NS.Game
local Core, Logic, Characters, Banner = NS.Core, NS.Logic, NS.Characters, NS.Banner

local GOLD, SHORT = "|cE6C65C", "|cE08A5A"
local REFRESH_MS = 5000
local SETTLE_MS = 300  -- after an increase, in case the points arrive one by one
local BANK_MS = 3000   -- the bank's answer should be here by then

local TYPES = {
    carry = RIDING_TRAIN_CARRYING_CAPACITY,
    speed = RIDING_TRAIN_SPEED,
    stamina = RIDING_TRAIN_STAMINA,
}

local training   -- { type, from, to } while a lesson we asked for is under way
local withdrawal -- gold asked from the bank, until it arrives
local active     -- the character is in the world, so its riding stats are real

local function skillName(skill) return GetString("SI_RIDINGTRAINTYPE", TYPES[skill]) end

local function carried() return GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) end

-- The skill to train now, or nil when no lesson is due (on cooldown, or fully trained).
local function due()
    if GetTimeUntilCanBeTrained() ~= 0 then return nil end
    return Logic.Next(Characters.Stats(), NS.settings.order)
end

local function lessonsLeft()
    return Logic.Lessons(Characters.Stats(), GetNumUpgradesPerStablemasterTraining())
end

local function bannerText()
    local skill = due()
    if not skill then return nil end
    local cost = GetTrainingCost()
    if carried() < cost then
        return string.format("Riding lesson ready: bring %s%s|r (you have %s)", SHORT,
            Core.FormatGold(cost), Core.FormatGold(carried()))
    end
    local s = Characters.Stats()[skill]
    return string.format("Riding lesson ready: %s %s%d to %d|r", skillName(skill), GOLD, s.cur,
        math.min(s.max, s.cur + GetNumUpgradesPerStablemasterTraining()))
end

function Game.Refresh()
    if not active then return end
    Characters.SaveCurrent()
    Banner.Set(bannerText())
end

-- Stablemaster ------------------------------------------------------------------------------

local function canTrain() return due() ~= nil and carried() >= GetTrainingCost() end

-- Talking to a stablemaster: pick "View Stable" when a lesson can be taken. A frame later, once the
-- game has set up its own dialogue window.
local function onChatter()
    if not canTrain() then return end
    zo_callLater(function()
        for i = 1, GetChatterOptionCount() do
            local _, optionType = GetChatterOption(i)
            if optionType == CHATTER_START_STABLE then
                SelectChatterOption(i)
                return
            end
        end
    end, 0)
end

local function onStableOpen()
    if not canTrain() then return end
    training = { type = TYPES[due()] }
    TrainRiding(training.type)
end

local function finishTraining(lesson)
    if training ~= lesson then return end
    training = nil
    local left = lessonsLeft()
    Core.Print("%s %d to %d for %s. %s", GetString("SI_RIDINGTRAINTYPE", lesson.type), lesson.from,
        lesson.to, Core.FormatGold(GetTrainingCost()),
        left == 0 and "This character is fully trained." or string.format("%d lesson%s left.", left, left == 1 and "" or "s"))
    if GetInteractionType() == INTERACTION_STABLE then SCENE_MANAGER:ShowBaseScene() end
    Game.Refresh()
end

local function onImprovement(_, skillType, previous, current, source)
    if training and source == RIDING_TRAIN_SOURCE_STABLES and skillType == training.type then
        local lesson = training
        if not lesson.from then
            lesson.from = previous
            zo_callLater(function() finishTraining(lesson) end, SETTLE_MS)
        end
        lesson.to = current
    end
    Game.Refresh()
end

local function onStableClosed()
    -- Closed by the player just after the lesson: finishTraining still reports it.
    if training and not training.from then training = nil end
    Game.Refresh()
end

-- Bank ----------------------------------------------------------------------------------------

-- Runs while the bank's window is closing: the last moment gold can still be moved, so it comes
-- after anything the player or another addon deposited during the visit.
local function onLeavingBank()
    if not IsBankOpen() or GetBankingBag() ~= BAG_BANK then return end
    local wanted = Logic.GoldWanted(NS.settings.bankGold, lessonsLeft(), GetTrainingCost())
    local inBank = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_BANK)
    if inBank == 0 and wanted > carried() then
        Core.Print("No gold in the bank for riding lessons: %s missing.", Core.FormatGold(wanted - carried()))
        return
    end
    local available = math.min(inBank,
        GetMaxCurrencyTransfer(CURT_MONEY, CURRENCY_LOCATION_BANK, CURRENCY_LOCATION_CHARACTER))
    local amount = Logic.Withdrawal(wanted, carried(), available)
    if amount == 0 then return end
    local request = { amount = amount, short = wanted - carried() - amount }
    withdrawal = request
    TransferCurrency(CURT_MONEY, amount, CURRENCY_LOCATION_BANK, CURRENCY_LOCATION_CHARACTER)
    zo_callLater(function()
        if withdrawal ~= request then return end
        withdrawal = nil
        Core.Print("The bank closed before giving %s for riding lessons.", Core.FormatGold(amount))
    end, BANK_MS)
end

local function onMoney(_, new, old)
    if withdrawal and new - old == withdrawal.amount then
        Core.Print("Took %s from the bank for riding lessons.%s", Core.FormatGold(withdrawal.amount),
            withdrawal.short > 0 and string.format(" The rest will need %s more.", Core.FormatGold(withdrawal.short)) or "")
        withdrawal = nil
    end
    Game.Refresh()
end

local function watchBank(sceneName)
    local scene = SCENE_MANAGER:GetScene(sceneName)
    if not scene then return end
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_HIDING then onLeavingBank() end
    end)
end

-- /ridetrain: the characters still training -----------------------------------------------------

function Game.PrintCharacters()
    Game.Refresh()
    local trained, cost = 0, GetTrainingCost()
    for _, c in ipairs(Characters.List()) do
        if not c.stats then
            Core.Print("%s: not known yet, log in once.", c.name)
        elseif c.lessons == 0 then
            trained = trained + 1
        else
            local parts = {}
            for skill in NS.settings.order:gmatch("%a+") do
                parts[#parts + 1] = string.format("%s %d", skillName(skill), c.stats[skill].cur)
            end
            Core.Print("%s: %s. %d lesson%s left (%s), %s.", c.name, table.concat(parts, ", "), c.lessons,
                c.lessons == 1 and "" or "s", Core.FormatGold(c.lessons * cost),
                c.ready and GOLD .. "ready now|r" or "trained today")
        end
    end
    Core.Print("%d character%s fully trained.", trained, trained == 1 and "" or "s")
end

function Game.Init()
    Banner.Init()
    local function on(event, fn) EVENT_MANAGER:RegisterForEvent(NS.name, event, fn) end
    on(EVENT_PLAYER_ACTIVATED, function() active = true Game.Refresh() end)
    on(EVENT_MOUNT_INFO_UPDATED, Game.Refresh)
    on(EVENT_MONEY_UPDATE, onMoney)
    on(EVENT_RIDING_SKILL_IMPROVEMENT, onImprovement)
    on(EVENT_CHATTER_BEGIN, onChatter)
    on(EVENT_STABLE_INTERACT_START, onStableOpen)
    on(EVENT_STABLE_INTERACT_END, onStableClosed)
    watchBank("bank")
    watchBank("gamepad_banking")
    -- The daily reset has no event.
    EVENT_MANAGER:RegisterForUpdate(NS.name, REFRESH_MS, Game.Refresh)
end
