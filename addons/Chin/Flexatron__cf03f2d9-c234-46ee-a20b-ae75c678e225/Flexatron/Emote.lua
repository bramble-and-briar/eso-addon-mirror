local FT = Flexatron
local Emote = {}
FT.Emote = Emote
local NEW_TITLE_WAIT_MS = 5 * 60000
local TICK_MS = 1000
local IDLE_MS = 5000
local ARRIVAL_MS = 10000
local TRAVEL_MAX_MS = 60000
local PLAYER_EMOTE_MS = 15000
local OWN_REFUSAL_MS = 2000
local REFUSED_WAIT_MS = 30000
local playEmote = PlayEmoteByIndex
local lastPlayed
local lastRefused
local timerFrom
local newTitleDue
local idleSince
local arrivedAt
local travelUntil
local waitUntil
local waitWhy
local posing
local ownAttemptAt
local checked
local function Unlocked(index)
    local collectibleId = GetEmoteCollectibleId(index)
    return not collectibleId or IsCollectibleUnlocked(collectibleId)
end
local function Loops(category)
    return category == EMOTE_CATEGORY_PERPETUAL or category == EMOTE_CATEGORY_POSES_AND_FIDGETS
end
function Emote.Owned()
    local list = {}
    for index = 1, GetNumEmotes() do
        local slashName, category, emoteId, displayName, showInGamepadUI = GetEmoteInfo(index)
        if slashName and slashName ~= "" and showInGamepadUI and Unlocked(index) then
            list[#list + 1] = { index = index, id = emoteId, name = zo_strformat("<<1>>", displayName), category = category }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end
local function IsFlex(emote)
    return string.find(string.lower(emote.name), "flex", 1, true) ~= nil
end
function Emote.Choices()
    local list = {}
    for _, emote in ipairs(Emote.Owned()) do
        if not Loops(emote.category) and (emote.category == EMOTE_CATEGORY_CHEERS_AND_JEERS
                or emote.id == FT.sv.emoteId or IsFlex(emote)) then
            list[#list + 1] = emote
        end
    end
    return list
end
function Emote.DefaultId()
    local choices = Emote.Choices()
    for _, emote in ipairs(choices) do
        if IsFlex(emote) then
            return emote.id
        end
    end
    return choices[1] and choices[1].id
end
function Emote.ChosenId()
    local id = FT.sv.emoteId
    local index = id and id ~= 0 and GetEmoteIndex(id)
    if not index or not Unlocked(index) or Loops(select(2, GetEmoteInfo(index))) then
        return Emote.DefaultId()
    end
    return id
end
local function InGameView()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
local function Blocker(now)
    if (travelUntil ~= nil and now < travelUntil) or not IsPlayerActivated() then
        return "TRAVEL"
    elseif not InGameView() then
        return "SCENE"
    elseif IsUnitInCombat("player") then
        return "COMBAT"
    elseif IsUnitDeadOrReincarnating("player") or IsUnitBeingResurrected("player") then
        return "DEAD"
    elseif IsPlayerMoving() then
        return "MOVING"
    elseif IsMounted() then
        return "MOUNTED"
    elseif IsUnitSwimming("player") then
        return "SWIMMING"
    elseif GetUnitStealthState("player") ~= STEALTH_STATE_NONE then
        return "CROUCHED"
    elseif IsBlockActive() or IsPlayerStunned() or IsPlayerGroundTargeting() then
        return "ACTION"
    elseif IsPlayerControllingSiegeWeapon() or IsPlayerEscortingRam() then
        return "SIEGE"
    elseif IsPlayerInWerewolfForm() then
        return "WEREWOLF"
    elseif not ArePlayerWeaponsSheathed() then
        return "WEAPONS"
    elseif IsInteracting() or IsInteractionPending() or IsPlayerInteractingWithObject()
            or GetInteractionType() ~= INTERACTION_NONE or IsLooting() then
        return "USING"
    elseif GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then
        return "HOUSING"
    elseif IsCutsceneActive() then
        return "CUTSCENE"
    end
    return nil
end
local function PoseEnded()
    return IsPlayerMoving() or IsMounted() or IsUnitInCombat("player")
end
local function Ready(now)
    if posing and PoseEnded() then
        posing = false
    end
    local fine, blocker = pcall(Blocker, now)
    if not fine then
        idleSince = nil
        return false, "ERROR", tostring(blocker)
    elseif blocker then
        idleSince = nil
        return false, blocker
    end
    idleSince = idleSince or now
    if posing then
        return false, "POSE"
    elseif waitUntil ~= nil and now < waitUntil then
        return false, waitWhy
    elseif now - idleSince < IDLE_MS then
        return false, "SETTLING"
    elseif arrivedAt ~= nil and now - arrivedAt < ARRIVAL_MS then
        return false, "ARRIVING"
    end
    return true
end
function Emote.Play(newTitle)
    local sv = FT.sv
    if not sv.active or not sv.emoteOn then
        return false
    end
    local now, every = GetGameTimeMilliseconds(), sv.emoteEvery
    if not newTitle and (type(every) ~= "number" or every < 0 or (lastPlayed and now - lastPlayed < every * 1000)) then
        return false
    end
    if not Ready(now) then
        if newTitle then
            newTitleDue = now + NEW_TITLE_WAIT_MS
        end
        return false
    end
    newTitleDue = nil
    local id = Emote.ChosenId()
    local index = id and GetEmoteIndex(id)
    if not index or not Unlocked(index) then
        return false
    end
    ownAttemptAt, lastPlayed, lastRefused = now, now, false
    playEmote(index)
    return true
end
local function OnTick()
    local sv = FT.sv
    if not sv.active or not sv.emoteOn then
        idleSince = nil
        return
    end
    local now = GetGameTimeMilliseconds()
    local ready, why, err = Ready(now)
    if why ~= "SCENE" or SCENE_MANAGER:IsShowingBaseScene() then
        checked = checked or {}
        checked.why = why
        checked.detail = why == "SCENE" and (SCENE_MANAGER:GetCurrentSceneName() or "?") or err
    end
    if not ready then
        return
    end
    if newTitleDue then
        if now <= newTitleDue then
            Emote.Play(true)
            return
        end
        newTitleDue = nil
    end
    local every = sv.emoteEvery
    if not timerFrom or type(every) ~= "number" or every <= 0 then
        return
    end
    if now - (lastPlayed or timerFrom) < every * 1000 then
        return
    end
    if not FT.Rotation.IsChangingTitles() then
        Emote.Play(false)
    end
end
local function OnPlayerActivated()
    local now = GetGameTimeMilliseconds()
    timerFrom = timerFrom or now
    arrivedAt, travelUntil, posing, idleSince = now, nil, false, nil
end
local function OnTravelling()
    travelUntil = GetGameTimeMilliseconds() + TRAVEL_MAX_MS
    idleSince = nil
end
local function OnJumpFailed()
    travelUntil = nil
end
local function OnTeleportedLocally()
    arrivedAt, posing, idleSince = GetGameTimeMilliseconds(), false, nil
end
local function OnCollectibleUsed(_, result)
    if result == COLLECTIBLE_USAGE_BLOCK_REASON_NOT_BLOCKED then
        waitUntil = math.max(waitUntil or 0, GetGameTimeMilliseconds() + PLAYER_EMOTE_MS)
        waitWhy = "PLAYER"
        idleSince = nil
    end
end
local function OnPlayerEmote(index)
    posing = type(index) == "number" and Loops(select(2, GetEmoteInfo(index)))
    waitUntil = math.max(waitUntil or 0, GetGameTimeMilliseconds() + PLAYER_EMOTE_MS)
    waitWhy = "PLAYER"
    ownAttemptAt = nil
    idleSince = nil
end
local function OwnRefusal()
    return ownAttemptAt ~= nil and GetGameTimeMilliseconds() - ownAttemptAt <= OWN_REFUSAL_MS
end
local function OnEmoteRefused()
    if OwnRefusal() then
        waitUntil = GetGameTimeMilliseconds() + REFUSED_WAIT_MS
        waitWhy = "REFUSED"
        lastRefused = true
        idleSince = nil
    else
        posing = false
    end
end
local function HideOwnRefusals()
    local handlers = type(ZO_AlertText_GetHandlers) == "function" and ZO_AlertText_GetHandlers()
    local show = type(handlers) == "table" and handlers[EVENT_PLAYER_EMOTE_FAILED_PLAY]
    if type(show) ~= "function" then
        return
    end
    handlers[EVENT_PLAYER_EMOTE_FAILED_PLAY] = function(...)
        if OwnRefusal() then
            return
        end
        return show(...)
    end
end
local function Ago(ms)
    local seconds = math.floor(ms / 1000)
    if seconds < 120 then
        return string.format(FT.L.EMOTE_SECONDS, seconds)
    end
    return string.format(FT.L.EMOTE_MINUTES, math.floor(seconds / 60))
end
function Emote.Status()
    local sv, L = FT.sv, FT.L
    if not sv.active or not sv.emoteOn then
        return nil
    end
    local lines = {}
    if checked and checked.why then
        local reason = L.EMOTE_WAIT[checked.why] or checked.why
        if checked.detail then
            reason = string.format(reason, checked.detail)
        end
        lines[1] = string.format(L.EMOTE_STATUS_WAITING, reason)
    elseif checked then
        lines[1] = L.EMOTE_STATUS_READY
    end
    if lastPlayed then
        local ago = Ago(GetGameTimeMilliseconds() - lastPlayed)
        lines[#lines + 1] = string.format(lastRefused and L.EMOTE_LAST_REFUSED or L.EMOTE_LAST, ago)
    else
        lines[#lines + 1] = L.EMOTE_LAST_NONE
    end
    return table.concat(lines, "\n")
end
function Emote.Init()
    local name = FT.name .. "Emote"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PREPARE_FOR_JUMP, OnTravelling)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, OnTravelling)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_JUMP_FAILED, OnJumpFailed)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_TELEPORTED_LOCALLY, OnTeleportedLocally)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_COLLECTIBLE_USE_RESULT, OnCollectibleUsed)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_EMOTE_FAILED_PLAY, OnEmoteRefused)
    EVENT_MANAGER:RegisterForUpdate(name, TICK_MS, OnTick)
    ZO_PreHook("PlayEmoteByIndex", function(index) OnPlayerEmote(index) end)
    HideOwnRefusals()
end
