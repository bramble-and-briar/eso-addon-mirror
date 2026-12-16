-- The station loop: re-plan, spend a point if one is due, craft one batch, wait for the result,
-- record the XP it gave, repeat. Pauses on anything unexpected.
--
-- The addon provides NS.Game with:
--   Game.NextAction() -> action | nil, reason
--     action.kind = "spend": { skillData, name }        -- buy the next passive rank
--     action.kind = "craft": { key, label, iterations, Craft = function(n), xpKey, predictedXp }
--     action.kind = "wait":  { ms }                    -- something is in progress; step again later
--     action.kind = "done"
--   Game.OnCraftCompleted(action, iterations, totalInspiration)
--   Game.DescribeCraft(...)  -- optional: same arguments as the game's craft function; returns
--                            -- { xpKey, iterations, discovering } so crafts made by hand are measured too
-- A craft action may carry after(iterations, totalInspiration), called once it completes.

local NS = TrainerCore_Target
NS.Runner = NS.Runner or {}
local Runner = NS.Runner
local Core = NS.Core

local EVENT_NS
local STEP_DELAY_MS = 350
local SPEND_TIMEOUT_MS = 5000

local state = { running = false }

local function atStation()
    return GetCraftingInteractionType() == NS.craftingType
end

local function busy()
    if ZO_CraftingUtils_IsPerformingCraftProcess then return ZO_CraftingUtils_IsPerformingCraftProcess() end
    return IsAwaitingCraftingProcessResponse()
end

function Runner.IsRunning() return state.running end

-- A start/stop button on the station's own keybind strip, beside the game's Craft button. Its key is
-- one the station leaves free (NS.stationKey, default UI_SHORTCUT_TERTIARY).
local stationButtons

local function refreshButton()
    if stationButtons and KEYBIND_STRIP then KEYBIND_STRIP:UpdateKeybindButtonGroup(stationButtons) end
end

function Runner.RefreshButton() refreshButton() end

local function buttonName()
    if state.running then return "Stop levelling" end
    if NS.targetRank then return string.format("Start levelling to rank %d", NS.targetRank) end
    return "Start levelling"
end

-- The skill line is at its top rank: nothing left to level, so the button is greyed out.
local function maxedOut()
    local progress = NS.Skill.Progress()
    return progress ~= nil and progress.rank >= progress.maxRank
end

local function addStationButton()
    if not (NS.stationScene and KEYBIND_STRIP and SCENE_MANAGER) then return end
    local scene = SCENE_MANAGER:GetScene(NS.stationScene)
    if not scene then return end
    stationButtons = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        {
            name = buttonName,
            keybind = NS.stationKey or "UI_SHORTCUT_TERTIARY",
            callback = function() Runner.Toggle() end,
            enabled = function() return state.running or not maxedOut() end,
        },
    }
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            KEYBIND_STRIP:AddKeybindButtonGroup(stationButtons)
        elseif newState == SCENE_HIDDEN then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(stationButtons)
        end
    end)
end

function Runner.Stop(reason)
    if state.running and reason then Core.Print("Stopped: %s", reason) end
    state.running = false
    state.waiting = nil
    state.action = nil
    refreshButton()
end

local function later(fn, ms)
    zo_callLater(fn, ms or STEP_DELAY_MS)
end

function Runner.Step()
    if not state.running then return end
    if not atStation() then return Runner.Stop("left the station") end
    if state.waiting then return end
    if busy() then return later(Runner.Step) end

    local action, reason = NS.Game.NextAction()
    if not action then return Runner.Stop(reason or "nothing to do") end

    if action.kind == "done" then
        Core.Print(action.message or "Done: nothing left to craft.")
        return Runner.Stop()
    end

    if action.kind == "wait" then
        return later(Runner.Step, action.ms)
    end

    if action.kind == "spend" then
        if not NS.settings.spendPoints then
            Core.Print("A skill point is due: %s. Spend it in the Skills window (or %s set spendPoints true), then %s start.",
                action.name, NS.slash, NS.slash)
            return Runner.Stop()
        end
        local ok, why = NS.Skill.BuyNextRank(action.skillData)
        if not ok then return Runner.Stop("could not spend a point on " .. action.name .. ": " .. tostring(why)) end
        Core.Print("Spent a skill point: %s.", action.name)
        state.waiting = "spend"
        state.spendToken = (state.spendToken or 0) + 1
        local token = state.spendToken
        later(function()
            if state.waiting == "spend" and state.spendToken == token then
                state.waiting = nil
                Runner.Stop("the skill point purchase was not confirmed by the server")
            end
        end, SPEND_TIMEOUT_MS)
        return
    end

    if action.kind == "craft" then
        local n = action.iterations
        if not n or n < 1 then return Runner.Stop("nothing craftable right now") end
        state.action = action
        state.iterations = n
        state.waiting = "craft"
        state.inFlight = { action = action, n = n } -- kept by Stop: a batch finishes even if the player leaves
        Core.Print("Crafting %d x %s", n, action.label)
        action.Craft(n)
        return
    end

    Runner.Stop("unexpected action")
end

local function onSpendConfirmed()
    if state.waiting == "spend" then
        state.waiting = nil
        later(Runner.Step)
    end
end

local function onCraftCompleted(_, craftSkill)
    if craftSkill ~= NS.craftingType then return end
    local inspiration = GetLastCraftingResultTotalInspiration and GetLastCraftingResultTotalInspiration() or 0
    local flight = state.inFlight
    state.inFlight = nil
    if state.waiting ~= "craft" and flight then
        -- Our batch, completed after the runner stopped (the player left the station): still measure it.
        if NS.Game.OnCraftCompleted then NS.Game.OnCraftCompleted(flight.action, flight.n, inspiration) end
        return
    end
    if state.waiting ~= "craft" then
        -- A craft made by hand (or by another addon): measure it too.
        local manual = state.manual
        state.manual = nil
        if manual and NS.Game.OnCraftCompleted then
            NS.Game.OnCraftCompleted(manual, manual.iterations, inspiration)
        end
        return
    end
    state.waiting = nil
    local action, n = state.action, state.iterations
    state.action = nil
    if action and action.after then action.after(n, inspiration) end
    if action and NS.Game.OnCraftCompleted then
        NS.Game.OnCraftCompleted(action, n, inspiration)
    end
    if not atStation() then return Runner.Stop("left the station") end
    later(Runner.Step)
end

local function onCraftFailed(_, result)
    if state.waiting ~= "craft" then return end
    state.waiting = nil
    local text = result and GetString("SI_TRADESKILLRESULT", result) or ""
    Runner.Stop("the craft failed" .. (text ~= "" and (": " .. text) or ""))
end

local function onStationEnd(_, craftSkill)
    if craftSkill == NS.craftingType or craftSkill == nil then
        if state.running then Runner.Stop("left the station") end
    end
end

local function onStationOpen(_, craftSkill)
    if craftSkill ~= NS.craftingType then return end
    if NS.Game.OnStationOpen then NS.Game.OnStationOpen() end
    if NS.settings.autoStart then
        later(function() Runner.Start(true) end, 600)
    end
end

function Runner.Start(quiet)
    if state.running then
        if not quiet then Core.Print("Already running.") end
        return
    end
    if not atStation() then
        Core.Print("Open a %s station first; %s plan shows the plan from anywhere.", NS.stationName, NS.slash)
        return
    end
    if LibLazyCrafting and LibLazyCrafting.isCurrentlyCrafting and LibLazyCrafting.isCurrentlyCrafting[1] then
        Core.Print("Another addon is crafting here; try again when it has finished.")
        return
    end
    state.running = true
    state.waiting = nil
    if not quiet then Core.Print("Started. Leaving the station (or Stop levelling) stops it.") end
    refreshButton()
    Runner.Step()
end

function Runner.Toggle()
    if state.running then Runner.Stop("stopped by you") else Runner.Start() end
end

-- Watches the game's craft function so crafts made by hand are measured as well. The hook only
-- reads its arguments; it never blocks or changes the craft.
local function hookManualCrafts()
    if not (NS.craftFunctionName and NS.Game.DescribeCraft and ZO_PreHook) then return end
    ZO_PreHook(NS.craftFunctionName, function(...)
        if state.waiting == "craft" then return end -- our own craft, already tracked
        local ok, description = pcall(NS.Game.DescribeCraft, ...)
        state.manual = ok and description or nil
    end)
end

function Runner.Init()
    hookManualCrafts()
    addStationButton()
    EVENT_NS = NS.name .. "Runner"
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CRAFTING_STATION_INTERACT, onStationOpen)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_END_CRAFTING_STATION_INTERACT, onStationEnd)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CRAFT_COMPLETED, onCraftCompleted)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CRAFT_FAILED, onCraftFailed)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_NON_COMBAT_BONUS_CHANGED, onSpendConfirmed)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_SKILL_POINTS_CHANGED, onSpendConfirmed)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Respec", EVENT_SKILL_RESPEC_RESULT, function(_, result)
        if state.waiting == "spend" and result ~= RESPEC_RESULT_SUCCESS then
            state.waiting = nil
            Runner.Stop("the skill point purchase failed")
        end
    end)
end
