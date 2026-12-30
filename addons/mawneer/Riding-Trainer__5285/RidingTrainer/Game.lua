-- The character's lesson: the banner, the training at the stablemaster, the gold from the bank.

local NS = RidingTrainer
NS.Game = {}
local Game = NS.Game
local Core, Logic, Characters, Banner, Say = NS.Core, NS.Logic, NS.Characters, NS.Banner, NS.Say

local GOLD, SHORT = "|cE6C65C", "|cE08A5A"
local REFRESH_MS = 5000
local SETTLE_MS = 300  -- after an increase, in case the points arrive one by one
local BANK_MS = 3000   -- the bank's answer should be here by then
local ALERT_MS = 3000  -- after the loading screen, so the alert is not missed
local ALERT_SHOWN_MS = 6000

local TYPES = {
    carry = RIDING_TRAIN_CARRYING_CAPACITY,
    speed = RIDING_TRAIN_SPEED,
    stamina = RIDING_TRAIN_STAMINA,
}

local training   -- { type, from, to } while a lesson we asked for is under way
local withdrawal -- gold asked from the bank, until it arrives
local active     -- the character is in the world, so its riding stats are real

-- The game's own names, in its language.
function Game.SkillName(skill) return GetString("SI_RIDINGTRAINTYPE", TYPES[skill]) end

local function gold(amount) return Say("gold", ZO_CommaDelimitNumber(amount)) end

local function carried() return GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) end

-- The skill to train now, or nil when no lesson is due (on cooldown, or fully trained).
local function due()
    if GetTimeUntilCanBeTrained() ~= 0 then return nil end
    return Logic.Next(Characters.Stats(), NS.settings.order)
end

local function lessonsLeft()
    return Logic.Lessons(Characters.Stats(), GetNumUpgradesPerStablemasterTraining())
end

-- What the character can train now, or the gold it needs for it; nil when no lesson is due.
local function lessonText()
    local skill = due()
    if not skill then return nil end
    local cost = GetTrainingCost()
    if carried() < cost then
        return Say("bring", SHORT .. gold(cost) .. "|r", gold(carried()))
    end
    local s = Characters.Stats()[skill]
    local to = math.min(s.max, s.cur + GetNumUpgradesPerStablemasterTraining())
    return string.format("%s %s%s|r", Game.SkillName(skill), GOLD, Say("fromTo", s.cur, to))
end

function Game.Refresh()
    if not active then return end
    Characters.SaveCurrent()
    local text = lessonText()
    Banner.Set(text and Say("banner", text))
end

-- Login alert ---------------------------------------------------------------------------------

local function showAlert()
    if not NS.settings.loginAlert then return end
    Game.Refresh()
    local others = {}
    for _, c in ipairs(Characters.List()) do
        if c.ready and not c.current then others[#others + 1] = c.name end
    end
    local large, small = Logic.Alert(lessonText(), others)
    if not large then return end
    Core.Log("Login alert: " .. large .. " / " .. small)
    local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, SOUNDS.DISPLAY_ANNOUNCEMENT)
    params:SetText(large, small)
    params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_DISPLAY_ANNOUNCEMENT)
    params:SetLifespanMS(ALERT_SHOWN_MS)
    CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
end

-- After every loading screen; the first one is the login (or a /reloadui).
local function onActivated()
    if not active then zo_callLater(showAlert, ALERT_MS) end
    active = true
    Game.Refresh()
    Banner.Refresh() -- the combat state may have changed on the way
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
    Core.Print(Say("trained", GetString("SI_RIDINGTRAINTYPE", lesson.type), Say("fromTo", lesson.from, lesson.to),
        gold(GetTrainingCost()), left == 0 and Say("fullyTrained") or Say("lessonsLeft", left)))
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
        Core.Print(Say("bankEmpty", gold(wanted - carried())))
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
        Core.Print(Say("bankClosed", gold(amount)))
    end, BANK_MS)
end

local function onMoney(_, new, old)
    if withdrawal and new - old == withdrawal.amount then
        Core.Print(Say("bankTook", gold(withdrawal.amount))
            .. (withdrawal.short > 0 and " " .. Say("bankShort", gold(withdrawal.short)) or ""))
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
            Core.Print(Say("unknown", c.name))
        elseif c.lessons == 0 then
            trained = trained + 1
        else
            local parts = {}
            for skill in NS.settings.order:gmatch("%a+") do
                parts[#parts + 1] = string.format("%s %d", Game.SkillName(skill), c.stats[skill].cur)
            end
            Core.Print(Say("character", c.name, table.concat(parts, NS.Text.comma), Say("lessonsLeft", c.lessons),
                gold(c.lessons * cost), c.ready and GOLD .. Say("readyNow") .. "|r" or Say("trainedToday")))
        end
    end
    Core.Print(Say("charactersDone", trained))
end

function Game.Init()
    Banner.Init()
    local function on(event, fn) EVENT_MANAGER:RegisterForEvent(NS.name, event, fn) end
    on(EVENT_PLAYER_ACTIVATED, onActivated)
    on(EVENT_PLAYER_COMBAT_STATE, Banner.Refresh)
    on(EVENT_ALL_GUI_SCREENS_RESIZED, Banner.Refresh)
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
