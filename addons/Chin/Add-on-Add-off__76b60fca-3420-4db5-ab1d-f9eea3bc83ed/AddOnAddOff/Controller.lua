local A = AddOnAddOff
local C = { generation = 0 }
A.Controller = C
local COVER_FALLBACK, COVER_PICTURE_WAIT, COVER_FADE, COVER_FADE_IN, RELOAD_SAFETY = 1000, 300, 500, 300, 8000
function C.Safe()
    if not IsUnitInCombat or not IsUnitDeadOrReincarnating then return false end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return false end
    if GetInteractionType and INTERACTION_NONE and GetInteractionType() ~= INTERACTION_NONE then return false end
    if A.UI and A.UI.showing then return false end
    return true
end
function C.Evaluate()
    if not A.engine.active then return end
    local snapshot = A.Content.Snapshot()
    local profileName = A.Content.Classify(snapshot, A.store:Config())
    C.arrivalProfile = profileName
    if profileName then
        C.unknownChecks = 0
        A.engine:Evaluate(profileName)
        C.UpdateListening()
    elseif (C.unknownChecks or 0) < 2 then
        C.unknownChecks = (C.unknownChecks or 0) + 1
        C.Schedule(1500)
    end
    if A.UI then A.UI.Refresh() end
end
function C.Schedule(delay)
    C.generation = C.generation + 1
    local token = C.generation
    zo_callLater(function()
        if token == C.generation then C.Evaluate() end
    end, delay or 100)
end
local function retryPending()
    if A.store.runtime.phase == "pending" then C.Schedule() end
end
function C.CancelReload()
    if not C.reloadToken then return end
    C.reloadToken = nil
    A.engine:CancelSwitch()
    if A.UI then A.UI.Uncover() end
end
function C.Load(profileName)
    C.arrivalZone = A.Content.Snapshot().zone
    C.arrivalProfile = profileName
    local result = A.engine:Load(profileName)
    if result == "switching" then return end
    local text = result == "loaded" and "Already loaded" or "Not now"
    if ZO_Alert and UI_ALERT_CATEGORY_ALERT then ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text) end
end
function C.Recover()
    C.generation = C.generation + 1
    if A.UI then A.UI.ToGame() end
    zo_callLater(function() A.engine:Recover() end, 1500)
end
function C.Init()
    local manager = GetAddOnManager()
    local runtime = A.store.runtime
    local exitFade = runtime.phase == "reload_requested" and runtime.exitFade
    runtime.exitFade = nil
    if type(exitFade) ~= "table" or type(exitFade.at) ~= "number"
        or GetTimeStamp() < exitFade.at or GetTimeStamp() - exitFade.at > 120 then exitFade = nil end
    if exitFade then
        A.UI.Cover(exitFade.art, { fallback = COVER_FALLBACK, pictureWait = COVER_PICTURE_WAIT, fade = COVER_FADE })
    end
    local env = {
        inventory = function()
            local inventory = A.Discovery.Read(manager)
            if inventory then
                A.inventory = inventory
                A.Profiles.Reconcile(A.store:Config(), inventory)
            end
            return inventory
        end,
        safe = C.Safe,
        apply = function(inventory, plan) return A.Application.Apply(manager, inventory, plan) end,
        reload = function()
            local token = {}
            C.reloadToken = token
            local art = C.arrivalZone and A.store.account.loadingArt[C.arrivalZone]
            local function go()
                if C.reloadToken ~= token then return end
                C.reloadToken = nil
                A.store.runtime.exitFade = {art = art, zone = C.arrivalZone, at = GetTimeStamp()}
                ReloadUI()
            end
            A.UI.Cover(nil, { fallback = COVER_FALLBACK, fadeIn = COVER_FADE_IN, done = go })
            zo_callLater(function()
                if C.reloadToken == token then C.CancelReload() end
            end, RELOAD_SAFETY)
        end,
        uncover = function() if A.UI then A.UI.Uncover() end end,
        notify = A.Diagnostics.Notify,
        watchdog = function(callback) zo_callLater(callback, 10000) end,
    }
    A.engine = A.Coordinator.New(A.store, env)
    local function register(event, callback, suffix)
        if event then EVENT_MANAGER:RegisterForEvent(A.name .. (suffix or tostring(event)), event, callback) end
    end
    register(EVENT_PLAYER_ACTIVATED, function()
        A.engine.active = true
        if not C.started then
            C.started = true
            A.engine:Startup()
            C.UpdateListening()
            return
        end
        C.arrivalZone = A.Content.Snapshot().zone
        if C.jumpArt and C.arrivalZone then A.store.account.loadingArt[C.arrivalZone] = C.jumpArt end
        C.jumpArt = nil
        C.generation = C.generation + 1
        C.Evaluate()
    end)
    register(EVENT_PREPARE_FOR_JUMP, function(_, _, _, texture)
        A.UI.Uncover()
        C.CancelReload()
        if type(texture) == "string" and texture ~= "" then
            C.jumpArt = texture
        end
    end)
    register(EVENT_JUMP_FAILED, function() C.jumpArt = nil end)
    register(EVENT_PLAYER_DEACTIVATED, function()
        A.UI.Uncover()
        C.CancelReload()
        C.generation = C.generation + 1
        A.engine:Deactivate()
        if A.UI and A.UI.showing then A.UI.ToGame() end
        C.UpdateListening()
    end)
end
local waitEvents = {
    EVENT_PLAYER_COMBAT_STATE = function(_, combat)
        if combat then
            C.generation = C.generation + 1
            if A.UI and A.UI.showing then A.UI.ToGame() end
        else
            retryPending()
        end
    end,
    EVENT_PLAYER_ALIVE = retryPending,
    EVENT_PLAYER_REINCARNATED = retryPending,
    EVENT_END_CRAFTING_STATION_INTERACT = retryPending,
}
function C.UpdateListening()
    local wanted = A.store ~= nil and (A.store.runtime.phase == "pending" or (A.UI and A.UI.showing) == true)
    if wanted == (C.listening == true) then return end
    C.listening = wanted
    for eventName, handler in pairs(waitEvents) do
        local event = _G[eventName]
        if event then
            if wanted then EVENT_MANAGER:RegisterForEvent(A.name .. eventName, event, handler)
            else EVENT_MANAGER:UnregisterForEvent(A.name .. eventName, event) end
        end
    end
end
