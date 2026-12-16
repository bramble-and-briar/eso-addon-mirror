-- TravelWheelTravelActions.lua: Makes the trip a destination names: a
-- wayshrine, a house, a campaign queue, a battleground queue or the game's
-- Get Me Unstuck.

local TravelWheelTravelActions = {}

local Log = TravelWheel.Log
local Alert = TravelWheel.Alert
local Utils = TravelWheel.TravelUtils
local CatalogUtils = TravelWheel.CatalogUtils
local Catalog = TravelWheel.CatalogActions

---@param id string
---@return TravelWheelDestination|nil
local function FindDestination(id)
    for _, destination in ipairs(TravelWheel.state.savedVars.destinations) do
        if destination.id == id then
            return destination
        end
    end
    return nil
end

-- ---------------------------------------------------------------- wayshrine

---Pay the recall fee and travel to the exact node.
---@param destination TravelWheelDestination
---@return boolean sent
local function GoNode(destination)
    local known = GetFastTravelNodeInfo(destination.nodeIndex)
    local cost = GetRecallCost(destination.nodeIndex)
    local blocked = Utils.NodeBlock({
        dead = IsUnitDead("player"),
        canLeave = CanLeaveCurrentLocationViaTeleport(),
        known = known,
        cost = cost,
        gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER),
    })
    Log(string.format("node %d known=%s cost=%d blocked=%s", destination.nodeIndex, tostring(known), cost, tostring(blocked)))
    if blocked then
        Alert(string.format("%s: %s", destination.name, blocked))
        return false
    end
    Alert(string.format("%s for %d gold", destination.name, cost))
    FastTravelToNode(destination.nodeIndex)
    return true
end

-- ---------------------------------------------------------------- house

---@param destination TravelWheelDestination
---@return boolean sent
local function GoHouse(destination)
    local houseId = destination.houseId
    if houseId == 0 then
        houseId = GetHousingPrimaryHouse()
        if houseId == 0 then
            Alert("no primary residence is set")
            return false
        end
    end
    if not CanJumpToHouseFromCurrentLocation() then
        Alert(string.format("%s: you cannot travel to a house from here", destination.name))
        return false
    end
    if destination.owner and destination.owner ~= GetDisplayName() then
        -- Another player's house, favorited in House Tours: visited the way
        -- House Tours visits it, which is inside.
        local FROM_HOUSE_TOURS = true
        Log(string.format("house %d of %s", houseId, destination.owner))
        JumpToSpecificHouse(destination.owner, houseId, FROM_HOUSE_TOURS)
        return true
    end
    -- The player's own house. One not owned would open as a preview, which
    -- this addon does not travel to: an entry saved for one says so.
    local owned = IsCollectibleUnlocked(GetCollectibleIdForHouse(houseId))
    local outside = destination.outside == true
    Log(string.format("house %d owned=%s outside=%s", houseId, tostring(owned), tostring(outside)))
    if not owned then
        Alert(string.format("%s: you do not own this house", destination.name))
        return false
    end
    RequestJumpToHouse(houseId, outside)
    return true
end

-- ---------------------------------------------------------------- campaign

-- What the game's own queue flow stops for before it queues.
local STOP_NOT_UNLOCKED = "the Imperial City is not unlocked"
local STOP_LOCKED = "locked to another alliance"
local STOP_ABOUT_TO_LOCK = "about to lock the account to this alliance"

---What the game's own queue flow would stop for before it queues: the
---Imperial City not unlocked, a campaign locked to another alliance, or one
---about to lock the account to this alliance.
---@param data table The campaign browser's data for the campaign
---@return string|nil stop
local function GameFlowStop(data)
    if data.isImperialCityCampaign then
        local collectible = ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(GetImperialCityCollectibleId())
        if not (collectible and collectible:IsUnlocked()) then
            return STOP_NOT_UNLOCKED
        end
    end
    if not ZO_CampaignBrowser_DoesPlayerMatchAllianceLock(data) then
        return STOP_LOCKED
    end
    if ZO_CampaignBrowserDialogs_ShouldShowAllianceLockWarning(data) then
        return STOP_ABOUT_TO_LOCK
    end
    return nil
end

---The game's reason it would refuse a group queue from this player now, as
---its own solo or group prompt reads it; nil when it would take one.
---@param expected integer GetExpectedGroupQueueResult
---@return string|nil refusal
local function GroupRefusal(expected)
    if expected == QUEUE_FOR_CAMPAIGN_RESULT_SUCCESS then
        return nil
    end
    local reason = GetString("SI_QUEUEFORCAMPAIGNRESPONSETYPE", expected)
    return reason ~= "" and reason or "the game takes no group queue from you now"
end

---Send the queue request and say so on screen: the game's flow from the
---step after its solo or group prompt, the call that prompt's own button makes.
---@param data table The campaign browser's data for the campaign
---@param grouped boolean
---@param asGroup boolean
---@param reason string|nil Why a player in a group can only queue alone
local function SendQueue(data, grouped, asGroup, reason)
    Log(string.format("campaign %d queue: as %s reason=%s", data.id, asGroup and "group" or "solo", tostring(reason)))
    Alert(Utils.CampaignQueueMessage(data.name, grouped, asGroup, reason))
    CAMPAIGN_BROWSER_MANAGER:ContinueQueueForCampaignFlow(data, ZO_CAMPAIGN_QUEUE_STEP_SELECT_QUEUE_TYPE,
        asGroup and CAMPAIGN_QUEUE_TYPE_GROUP or CAMPAIGN_QUEUE_TYPE_INDIVIDUAL)
end

-- The solo or group prompt. The game has one of its own
-- (GAMEPAD_CAMPAIGN_QUEUE_DIALOG), but registers it only when its campaign
-- screen is first opened after the interface loads; asked for before that it
-- shows nothing and says nothing. This one is the addon's own, in the game's
-- words, so it is there from the first press.
local QUEUE_DIALOG = "TRAVEL_WHEEL_CAMPAIGN_QUEUE"
local queueDialogRegistered = false

local function EnsureQueueDialog()
    if queueDialogRegistered then
        return
    end
    queueDialogRegistered = true
    ---@param queueType integer
    ---@param text string
    local function Choice(queueType, text)
        return {
            template = "ZO_GamepadMenuEntryTemplate",
            templateData = {
                text = text,
                setup = ZO_SharedGamepadEntry_OnSetup,
                queueType = queueType,
            },
        }
    end
    ZO_Dialogs_RegisterCustomDialog(QUEUE_DIALOG, {
        canQueue = true,
        gamepadInfo = {
            dialogType = GAMEPAD_DIALOGS.PARAMETRIC,
            -- Asked for while one screen is closing, as from the settings'
            -- Travel now, it opens once the next screen is up.
            allowShowOnNextScene = true,
        },
        setup = function(dialog)
            dialog:setupFunc()
        end,
        title = {
            text = SI_CAMPAIGN_BROWSER_QUEUE_DIALOG_TITLE,
        },
        mainText = {
            text = SI_CAMPAIGN_BROWSER_QUEUE_DIALOG_PROMPT,
        },
        parametricList = {
            Choice(CAMPAIGN_QUEUE_TYPE_GROUP, GetString(SI_CAMPAIGN_BROWSER_QUEUE_GROUP)),
            Choice(CAMPAIGN_QUEUE_TYPE_INDIVIDUAL, GetString(SI_CAMPAIGN_BROWSER_QUEUE_SOLO)),
        },
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_GAMEPAD_SELECT_OPTION,
                callback = function(dialog)
                    local targetData = dialog.entryList:GetTargetData()
                    if targetData then
                        local GROUPED = true
                        SendQueue(dialog.data.campaignData, GROUPED, targetData.queueType == CAMPAIGN_QUEUE_TYPE_GROUP, nil)
                    end
                end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
            },
        },
    })
end

---Ask solo or group, and say so on screen when the prompt is not up at once.
---@param data table The campaign browser's data for the campaign
---@return boolean asked The prompt is up or on its way
local function AskSoloOrGroup(data)
    EnsureQueueDialog()
    local scene = SCENE_MANAGER:GetCurrentScene()
    local sceneShowing = scene ~= nil and scene:IsShowing()
    local nextScene = SCENE_MANAGER:GetNextScene() ~= nil
    local otherPrompt = ZO_Dialogs_IsShowingDialog()
    ZO_Dialogs_ShowGamepadDialog(QUEUE_DIALOG, { campaignData = data },
        { mainTextParams = { GetString("SI_CAMPAIGNRULESETTYPE", data.rulesetType), data.name } })
    local shown = ZO_Dialogs_IsShowing(QUEUE_DIALOG)
    Log(string.format("campaign %d queue: asking solo or group, shown=%s scene showing=%s next scene=%s other prompt up=%s",
        data.id, tostring(shown), tostring(sceneShowing), tostring(nextScene), tostring(otherPrompt)))
    if shown then
        return true
    end
    if sceneShowing and otherPrompt then
        -- The game holds it in line behind the prompt on screen.
        Alert(string.format("%s: solo or group is asked once the prompt on screen is closed", data.name))
        return true
    end
    if not sceneShowing and nextScene then
        -- The game opens it once the next screen is up.
        return true
    end
    Alert(string.format("%s: the solo or group prompt could not open, press the entry again", data.name))
    return false
end

---Join a campaign's queue, or enter when its queue has already popped. A
---press asks solo or group only when there is a choice: the player leads a
---group and the game would take a group queue. Alone, in a group someone
---else leads, or with a group the game takes no queue from, the player is
---queued solo at once.
---@param campaignId integer
---@return boolean sent A request went out, or the prompt that sends one is up
local function QueueCampaign(campaignId)
    local data = CAMPAIGN_BROWSER_MANAGER:GetDataByCampaignId(campaignId)
    if not data then
        QueryCampaignSelectionData()
        Alert("the campaign list has not loaded yet, try again in a moment")
        return false
    end
    if GetCurrentCampaignId() == campaignId then
        Alert(string.format("you are in %s", data.name))
        return false
    end

    for _, isGroup in ipairs({ false, true }) do
        if IsQueuedForCampaign(campaignId, isGroup) then
            local queueState = GetCampaignQueueState(campaignId, isGroup)
            Log(string.format("campaign %d already queued group=%s state=%s", campaignId, tostring(isGroup), tostring(queueState)))
            if queueState == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
                ConfirmCampaignEntry(campaignId, isGroup, true)
                return true
            end
            Alert(string.format("already in the queue for %s", data.name))
            return false
        end
    end

    if not CAMPAIGN_BROWSER_MANAGER:CanQueueForCampaign(data) then
        Alert(string.format("you cannot queue for %s from here", data.name))
        return false
    end
    local grouped = IsUnitGrouped("player")
    local leader = grouped and IsUnitGroupLeader("player")
    local expected = grouped and GetExpectedGroupQueueResult() or nil
    local stop = GameFlowStop(data)
    local gamePrompt = ESO_Dialogs[ZO_GAMEPAD_CAMPAIGN_QUEUE_DIALOG] ~= nil
    Log(string.format("campaign %d queue: grouped=%s leader=%s expected group result=%s stop=%s the game's solo or group prompt registered=%s",
        campaignId, tostring(grouped), tostring(leader), tostring(expected), tostring(stop), tostring(gamePrompt)))
    if stop then
        if stop == STOP_ABOUT_TO_LOCK and grouped and not gamePrompt then
            -- The game's flow asks solo or group itself after its warning,
            -- with the prompt it has not registered yet: it would end in silence.
            Alert(string.format("%s is %s: open Alliance War, Campaigns once, then press the entry again", data.name, stop))
            return false
        end
        -- The game has something to say or ask first: its own flow does.
        CAMPAIGN_BROWSER_MANAGER:DoQueueForCampaign(data)
        return true
    end

    local canQueueGroup, reason = Utils.CanQueueGroup({
        grouped = grouped,
        leader = leader,
        refusal = expected and GroupRefusal(expected) or nil,
    })
    if canQueueGroup then
        return AskSoloOrGroup(data)
    end
    local SOLO = false
    SendQueue(data, grouped, SOLO, reason)
    return true
end

---@param destination TravelWheelDestination
---@return boolean sent
local function GoCampaign(destination)
    local campaignId = destination.campaignId
    if campaignId == 0 then
        campaignId = GetAssignedCampaignId()
        if campaignId == 0 then
            Alert("no home campaign is set")
            return false
        end
    end
    return QueueCampaign(campaignId)
end

-- ---------------------------------------------------------------- battleground

---The Activity Finder queues the player is in now, by name, as the finder
---itself reads them: a queue by its set, a single activity by its own id.
---@return string names "A, B"; "" when the game names none
local function FinderQueueNames()
    local names = {}
    for index = 1, GetNumActivityRequests() do
        local activityId, setId = GetActivityRequestIds(index)
        local rawName = setId ~= 0 and GetActivitySetInfo(setId) or GetActivityName(activityId)
        local name = CatalogUtils.CleanName(rawName)
        if name ~= "" then
            names[#names + 1] = name
        end
    end
    return table.concat(names, ", ")
end

---Join the battleground queues ticked for the entry, the way the Activity
---Finder does when several are ticked there: one search holding each of them.
---The finder runs one search at a time, so a press during one says which
---queues it holds. Only this kind of entry is held back by it: a campaign
---queue and every trip are separate from the finder.
---@param destination TravelWheelDestination
---@return boolean sent
local function GoActivity(destination)
    if IsCurrentlySearchingForGroup() then
        local names = FinderQueueNames()
        Log(string.format("battleground queue: the finder is searching requests=%d for=[%s]", GetNumActivityRequests(), names))
        Alert(names ~= "" and ("already queued for " .. names) or "already in an Activity Finder queue")
        return false
    end
    local queues = Catalog.Battlegrounds()
    local join, reason = Utils.QueuesToJoin(queues, destination.queues or {})
    if #join == 0 then
        Log(string.format("battleground queue: nothing to join offered=%d reason=%s", #queues, tostring(reason)))
        for _, line in ipairs(Catalog.DescribeBattlegroundFinder()) do
            Log(line)
        end
        Alert(string.format("%s: %s", destination.name, reason))
        return false
    end
    -- The finder's own three steps (ZO_ACTIVITY_FINDER_ROOT_MANAGER:StartSearch),
    -- made here so the result is in hand for the log.
    ClearActivityFinderSearch()
    for _, queue in ipairs(join) do
        AddActivityFinderSetSearchEntry(queue.setId)
    end
    local result = StartActivityFinderSearch()
    Log(string.format("battleground queue: offered=%d join=[%s] result=%s", #queues, Utils.QueueNames(join), tostring(result)))
    if result ~= ACTIVITY_QUEUE_RESULT_SUCCESS then
        -- The game's own words for why, as its finder shows them.
        ZO_AlertEvent(EVENT_ACTIVITY_QUEUE_RESULT, result)
        return false
    end
    Alert("queueing for " .. Utils.QueueNames(join))
    return true
end

-- ---------------------------------------------------------------- get me unstuck

-- The Help menu's own prompts for Get Me Unstuck, under the names the game
-- registers them by (help_root_gamepad.lua).
local UNSTUCK_CONFIRM_DIALOG = "GAMEPAD_UNSTUCK_CONFIRM_DIALOG"
local UNSTUCK_COOLDOWN_DIALOG = "GAMEPAD_UNSTUCK_COOLDOWN_DIALOG"

local WITNESS = TravelWheel.name .. "_UnstuckWitness"
local WITNESS_EVERY_MS, WITNESS_FOR_MS = 100, 3000

---Whether the game trusts the Accept button of the prompt now shown: the
---engine's own answer, read off the keybind strip once the prompt's buttons
---are in it (they are built as its fragment shows, frames after the call).
---@param dialogName string
---@return string|nil words nil until the prompt's Accept is in the strip
local function AcceptTrust(dialogName)
    local keybinds = KEYBIND_STRIP and KEYBIND_STRIP.keybinds
    local entry = keybinds and keybinds.DIALOG_PRIMARY
    local button = entry and entry.keybindButtonDescriptor
    local dialog = type(button) == "table" and button.dialog
    if type(dialog) ~= "table" or dialog.name ~= dialogName or type(button.callback) ~= "function" then
        return nil
    end
    local ok, trusted = pcall(IsTrustedFunction, button.callback)
    if not ok then
        return "unknown (IsTrustedFunction raised)"
    end
    return trusted and "trusted" or "UNTRUSTED"
end

---Logs the engine's answer for the prompt's Accept, a few seconds at most.
---@param dialogName string
local function WitnessAccept(dialogName)
    local startedMs = GetFrameTimeMilliseconds()
    EVENT_MANAGER:UnregisterForUpdate(WITNESS)
    EVENT_MANAGER:RegisterForUpdate(WITNESS, WITNESS_EVERY_MS, function()
        local trust = AcceptTrust(dialogName)
        if trust or GetFrameTimeMilliseconds() - startedMs > WITNESS_FOR_MS then
            EVENT_MANAGER:UnregisterForUpdate(WITNESS)
            Log(string.format("unstuck: %s's Accept is %s", dialogName, trust or "not seen in the keybind strip"))
        end
    end)
end

---Open the game's own Get Me Unstuck prompt, the one the Help menu opens.
---The player confirms there and the game does the rest: an addon may not
---send the unstuck request itself (SendPlayerStuck is private).
---
---The prompt is opened by the game's own next frame (TravelWheel.GameEntry),
---not from the wheel's callback: opened from an add-on's entry, its Accept
---button is built untrusted and the game refuses SendPlayerStuck behind it.
---@param destination TravelWheelDestination
---@return boolean sent The prompt was asked for
local function GoUnstuck(destination)
    if IsStuckFixPending() then
        Alert("the game is already getting you unstuck")
        return false
    end
    -- As the Help menu picks: the countdown while unstuck is on cooldown,
    -- which opens the confirm prompt itself when it runs out; else the
    -- confirm prompt.
    local cooldownMs = GetTimeUntilStuckAvailable()
    local dialogName = cooldownMs > 0 and UNSTUCK_COOLDOWN_DIALOG or UNSTUCK_CONFIRM_DIALOG
    local missing = TravelWheel.GameEntry.Missing()
    if missing then
        Log(string.format("unstuck: %s, so the prompt cannot be opened as the game's", missing))
        Alert("use Help, Get Me Unstuck: the wheel cannot open it on this client")
        return false
    end
    Log(string.format("unstuck: the game's next frame opens %s cooldownMs=%d", dialogName, cooldownMs))
    TravelWheel.state.unstuckAsked = true
    TravelWheel.GameEntry.CallOnNextFrame(ZO_Dialogs_ShowGamepadDialog, { { dialogName } }, function(ran)
        if not ran then
            TravelWheel.state.unstuckAsked = false
            Log(string.format("unstuck: the game's frame did not open %s within a second", dialogName))
            Alert("the Get Me Unstuck prompt did not open: use Help, Get Me Unstuck")
            return
        end
        Log(string.format("unstuck: the game's frame opened %s", dialogName))
        if dialogName == UNSTUCK_CONFIRM_DIALOG then
            WitnessAccept(UNSTUCK_CONFIRM_DIALOG)
        end
    end)
    return true
end

---The game raised a Lua error. After the prompt was opened from here, an
---error from the game's unstuck code means the game refused the request
---because an addon opened the prompt: close it and say so.
---@param errorText string
function TravelWheelTravelActions.OnLuaError(errorText)
    local state = TravelWheel.state
    if not state.unstuckAsked then
        return
    end
    local PLAIN = true
    if not (string.find(errorText, "SendPlayerStuck", 1, PLAIN) or string.find(errorText, "help_root_gamepad", 1, PLAIN)) then
        return
    end
    state.unstuckAsked = false
    ZO_Dialogs_ReleaseDialog(UNSTUCK_CONFIRM_DIALOG)
    Alert("the game refused Get Me Unstuck from the wheel: use Help, Get Me Unstuck")
end

-- ---------------------------------------------------------------- entry

local GO_BY_KIND = {
    node = GoNode,
    house = GoHouse,
    campaign = GoCampaign,
    activity = GoActivity,
    unstuck = GoUnstuck,
}

---Make the trip of one saved destination: what a wheel entry does.
---@param id string
---@return boolean sent A travel or queue request went out; when none did, the player was told why
function TravelWheelTravelActions.Go(id)
    local destination = FindDestination(id)
    if not destination then
        Alert("that destination was removed")
        return false
    end
    Log(string.format("go %s kind=%s name=%s", id, destination.kind, destination.name))
    return GO_BY_KIND[destination.kind](destination)
end

function TravelWheelTravelActions.Initialize()
    -- What the server answered to a queue request, whoever made it: the log
    -- shows why a battleground queue did not start.
    EVENT_MANAGER:RegisterForEvent(TravelWheel.name .. "_Travel", EVENT_ACTIVITY_QUEUE_RESULT, function(_, result)
        Log(string.format("activity queue result=%s %s", tostring(result), tostring(GetString("SI_ACTIVITYQUEUERESULT", result))))
    end)
    -- And to a campaign queue request; the game itself says a refusal on screen.
    EVENT_MANAGER:RegisterForEvent(TravelWheel.name .. "_Travel", EVENT_QUEUE_FOR_CAMPAIGN_RESPONSE, function(_, response, parameter)
        Log(string.format("campaign queue response=%s %s param=%s", tostring(response),
            tostring(GetString("SI_QUEUEFORCAMPAIGNRESPONSETYPE", response)), tostring(parameter)))
    end)
    EVENT_MANAGER:RegisterForEvent(TravelWheel.name .. "_Travel", EVENT_STUCK_BEGIN, function()
        Log(string.format("unstuck: the game began it, asked from the wheel=%s", tostring(TravelWheel.state.unstuckAsked)))
        TravelWheel.state.unstuckAsked = false
    end)
end

TravelWheel.TravelActions = TravelWheelTravelActions
