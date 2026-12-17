-- ZenModeVisibilityActions.lua: Reads the game, hides and shows the UI.
--
-- The game's own Screenshot Mode stops the drawing with an engine call,
-- SetGuiHidden("ingame", true) (ingame/screenshotmode/gamepad/screenshotmode_gamepad.lua),
-- and swaps the HUD scene for an empty one under a key layer that allows only
-- moving and jumping. This add-on leaves the scene and the keys alone, so
-- every action keeps working, and hides in one of two ways the player picks:
--   - fade: the root control's alpha goes to 0. To the engine the UI is still
--     up, so it keeps running it and keeps saying what is under the reticle.
--   - engine: the game's SetGuiHidden. On a PlayStation X only jumped with it
--     (field, 2026-12-15): interacting worked for an instant as the UI came
--     back for a wheel and stopped as it hid again.
--
-- Two things on the HUD work through controls that may not update while the
-- UI is not drawn (the engine way), so the add-on does not rest on them:
--   - X interacts only when the reticle's prompt control is unhidden
--     (GAMEPAD_JUMP_OR_INTERACT in bindings.xml reads RETICLE:GetInteractPromptVisible()),
--     and the reticle's own update keeps that current. While the UI is hidden
--     the add-on runs that same update each tick.
--   - A wheel opens from its control's update after a hold. The add-on reads
--     the hold itself and brings the UI back before the wheel is due.
--
-- What still draws while the UI is faded (the interact prompt, kept; the chat
-- bubble and the quest name, taken) is AlphaActions' to say; the chat lines
-- drawn over it are ChatLineActions'.

local ZenModeVisibilityActions = {}

local Utils = ZenMode.VisibilityUtils

local GUI = "ingame"
local HUD_SCENE_NAME = "hud"
local UPDATE_NAME = ZenMode.name .. "_Tick"
-- 20 times a second: a menu, a wheel or a fight has the UI within three
-- frames, and X follows what is under the reticle as closely.
local TICK_MS = 50

-- A console keeps some functions private that the PC's documentation lists as
-- public, and touching one raises an error pcall cannot catch. So each engine
-- function called here is asked about once, at load, by name.

-- Called every tick: without one of these the add-on does not start.
local TICK_FUNCTIONS = {
    "GetFrameTimeMilliseconds", "IsPlayerActivated", "IsUnitDead", "IsUnitInCombat", "IsPlayerInAvAWorld",
    "IsActiveWorldBattleground", "IsActionLayerActiveByName",
}
-- The engine's own way to stop drawing the UI.
local ENGINE_HIDE_FUNCTIONS = { "SetGuiHidden", "GetGuiHidden" }
-- What the reticle's update calls (ZO_Reticle:UpdateInteractText and the
-- functions it runs, ingame/reticle/reticle.lua).
local RETICLE_FUNCTIONS = {
    "GetFrameTimeSeconds", "IsGameCameraActive", "IsGameCameraUIModeActive", "GetInteractionType",
    "IsPlayerGroundTargeting", "GetGroundTargetingError", "GetGameCameraInteractableInfo",
    "GetGameCameraInteractableActionInfo", "GetGameCameraNonInteractableName", "GetQuestToolInfo",
    "GetNameOfGameCameraQuestToolTarget", "DoesPlayerHaveLockpickingCompanionBonus",
    "GetLockpickingCompanionBonusName", "GetFishingLure", "GetFishingLureInfo", "GetItemLinkName",
    "GetGameCameraPickpocketingBonusInfo", "TriggerTutorial", "PlaySound", "IsOwnerOfCurrentHouse",
    "GetCollectibleForBag", "IsInGamepadPreferredMode", "IsBlockActive",
}

---@param names string[]
---@return string|nil closed The first name add-on code may not call; nil when all may be
local function FirstClosedFunction(names)
    for index = 1, #names do
        if IsPrivateFunction(names[index]) or IsProtectedFunction(names[index]) then
            return names[index]
        end
    end
    return nil
end

-- The ways to hide the UI, by the name saved in the settings.
---@class ZenModeHider
---@field name string
---@field IsHidden fun(): boolean
---@field SetHidden fun(hidden: boolean)

---@type table<string, ZenModeHider>
local HIDERS = {}

HIDERS.engine = {
    name = "SetGuiHidden",
    IsHidden = function()
        return GetGuiHidden(GUI)
    end,
    SetHidden = function(hidden)
        SetGuiHidden(GUI, hidden)
    end,
}

HIDERS.fade = {
    name = "GuiRoot alpha",
    IsHidden = function()
        return GuiRoot:GetAlpha() == 0
    end,
    SetHidden = function(hidden)
        GuiRoot:SetAlpha(hidden and 0 or 1)
    end,
}

---@type ZenModeHider The one in use
local hider = HIDERS.fade
-- A console that keeps the engine's call from add-ons has only the fade.
local engineHideOpen = false
local canRefreshReticle = false

---@param state ZenModeState
---@return ZenModeHider
local function ChosenHider(state)
    if state.savedVars.hideMethod == "engine" and engineHideOpen then
        return HIDERS.engine
    end
    return HIDERS.fade
end

-- Key layers the game pushes over the HUD when something on it wants reading
-- or answering, each with the reason it gives. Names as the game pushes them.
local OVERLAY_LAYERS = {}
local function AddOverlayLayer(name)
    OVERLAY_LAYERS[#OVERLAY_LAYERS + 1] = { name = name, reason = "layer " .. name }
end

---@param nowMs number
---@return boolean up A wheel is open, or its button has been held long enough to open it
local function IsAnyWheelUp(nowMs)
    local manager = INTERACTIVE_WHEEL_MANAGER
    local wheelType = manager.currentWheelType
    if wheelType then
        local wheel = manager:GetPreferredWheel(wheelType)
        if Utils.IsWheelUp(wheel.beginHold, wheel.isInteracting == true, nowMs) then
            return true
        end
    end
    -- The wheel on another player (invite, trade, whisper) opens at once.
    return PLAYER_TO_PLAYER.isInteracting == true
end

---A request worth the UI: one that runs out (a ready check, a duel, a queue that popped; the game gives these an
---expiry, playertoplayer.lua TIMED_PROMPTS), or an invite to a group or a trade. The rest of the game's prompts
---(a reward to claim, a friend or guild invite) wait in the notifications menu, and would hold the UI up for hours.
---@return boolean
local function HasPressingRequest()
    local queue = PLAYER_TO_PLAYER.incomingQueue
    for index = 1, #queue do
        local entry = queue[index]
        local kind = entry.incomingType
        if entry.expiresAtS ~= nil or kind == ZO_INTERACT_TYPE.GROUP_INVITE or kind == ZO_INTERACT_TYPE.TRADE_INVITE then
            return true
        end
    end
    return false
end

---@return string|nil reason
local function ActiveOverlayLayer()
    for index = 1, #OVERLAY_LAYERS do
        local layer = OVERLAY_LAYERS[index]
        if IsActionLayerActiveByName(layer.name) then
            return layer.reason
        end
    end
    return nil
end

---@param state ZenModeState
---@param nowMs number
local function ReadWorld(state, nowMs)
    local world = state.world
    world.activated = IsPlayerActivated()
    world.onHud = SCENE_MANAGER:IsShowing(HUD_SCENE_NAME)
    world.dead = IsUnitDead("player")
    world.dialog = ZO_Dialogs_IsShowingDialog()
    world.request = HasPressingRequest()
    world.wheel = IsAnyWheelUp(nowMs)
    world.layer = ActiveOverlayLayer()
    world.inPvpArea = IsPlayerInAvAWorld() or IsActiveWorldBattleground()
    world.inCombat = IsUnitInCombat("player")
    if world.inCombat then
        state.lastCombatMs = nowMs
    end
    world.msSinceCombat = state.lastCombatMs and (nowMs - state.lastCombatMs) or nil
end

---Have what draws through a faded UI follow whether this add-on has it faded.
---@param state ZenModeState
local function FollowFade(state)
    local faded = state.hiddenByUs and hider == HIDERS.fade
    ZenMode.AlphaActions.Follow(faded)
    ZenMode.ChatLineActions.Follow(faded)
end

---@param state ZenModeState
local function Show(state)
    if not state.hiddenByUs then
        return
    end
    state.hiddenByUs = false
    hider.SetHidden(false)
end

---@param state ZenModeState
local function Hide(state)
    if hider.IsHidden() then
        -- Ours already, or hidden by someone else, whose it stays.
        return
    end
    if state.hiddenByUs then
        -- Ours, and shown again by someone else's call: the game's Screenshot
        -- Mode listener, run for the nameplates, ends in SetGuiHidden("ingame", false).
        hider.SetHidden(true)
        return
    end
    hider.SetHidden(true)
    state.hiddenByUs = true
end

---Run the reticle's own update, which decides whether X interacts or jumps.
local function RefreshReticle()
    RETICLE:UpdateInteractText(GetFrameTimeSeconds())
end

local function Evaluate()
    local state = ZenMode.state
    local nowMs = GetFrameTimeMilliseconds()
    ReadWorld(state, nowMs)
    if Utils.ShowReason(state.world, state.savedVars) then
        Show(state)
    else
        Hide(state)
    end
    FollowFade(state)
    ZenMode.NameplateActions.Follow()
    ZenMode.MarkerActions.Follow()
    if state.hiddenByUs and canRefreshReticle then
        RefreshReticle()
    end
end

---Stop for the session with the UI visible, and say why on screen: the
---console shows no error window.
---@param why string
local function Stop(why)
    local state = ZenMode.state
    state.failed = true
    if state.ticking then
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        state.ticking = false
    end
    if state.hiddenByUs then
        state.hiddenByUs = false
        hider.SetHidden(false)
    end
    FollowFade(state)
    -- Nameplates and quest markers back as the player has them: the tick that would do it is gone.
    pcall(ZenMode.NameplateActions.Follow)
    pcall(ZenMode.MarkerActions.Follow)
    ZenMode.Alert("stopped until the UI reloads. " .. why)
end

---Derive the UI's visibility from the game now. Safe to call from any event
---or callback: it never throws.
function ZenModeVisibilityActions.Update()
    if ZenMode.state.failed then
        return
    end
    local ok, err = pcall(Evaluate)
    if not ok then
        -- An error while the UI is hidden would leave the player without one.
        pcall(Stop, "Error: " .. string.sub(tostring(err), 1, 300))
    end
end

---Start or stop the tick to match the setting, then apply it at once.
function ZenModeVisibilityActions.ApplyEnabled()
    local state = ZenMode.state
    if state.failed then
        return
    end
    local enabled = state.savedVars.enabled
    if enabled and not state.ticking then
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, TICK_MS, ZenModeVisibilityActions.Update)
        state.ticking = true
    elseif not enabled and state.ticking then
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        state.ticking = false
    end
    ZenModeVisibilityActions.Update()
end

---@param enabled boolean
function ZenModeVisibilityActions.SetEnabled(enabled)
    local state = ZenMode.state
    state.savedVars.enabled = enabled
    ZenModeVisibilityActions.ApplyEnabled()
end

---Change how the UI is hidden. What is hidden now comes back the way it went.
---@param method string "fade" or "engine"
function ZenModeVisibilityActions.SetHideMethod(method)
    local state = ZenMode.state
    if state.failed then
        return
    end
    Show(state)
    state.savedVars.hideMethod = method
    hider = ChosenHider(state)
    ZenModeVisibilityActions.Update()
end

function ZenModeVisibilityActions.Toggle()
    ZenModeVisibilityActions.SetEnabled(not ZenMode.state.savedVars.enabled)
end

function ZenModeVisibilityActions.Initialize()
    local closed = FirstClosedFunction(TICK_FUNCTIONS)
    if closed then
        Stop("This console does not let an add-on call " .. closed .. ".")
        return
    end
    closed = FirstClosedFunction(ENGINE_HIDE_FUNCTIONS)
    engineHideOpen = closed == nil
    hider = ChosenHider(ZenMode.state)
    closed = FirstClosedFunction(RETICLE_FUNCTIONS)
    canRefreshReticle = closed == nil

    AddOverlayLayer("RadialMenu")
    AddOverlayLayer(GetString(SI_KEYBINDINGS_LAYER_INSTANCE_KICK_WARNING))
    AddOverlayLayer("BattlegroundScoreboard")
    AddOverlayLayer("BattlegroundRoundRecap")
    AddOverlayLayer("GamepadChatSystem")

    -- The tick alone decides. These bring a change forward to the moment it
    -- happens, and still reach the add-on should updates stop while the UI is
    -- not drawn. Each has its own name: the game keeps one handler per name
    -- and event.
    local Update = ZenModeVisibilityActions.Update
    local name = ZenMode.name
    EVENT_MANAGER:RegisterForEvent(name .. "_Activated", EVENT_PLAYER_ACTIVATED, Update)
    EVENT_MANAGER:RegisterForEvent(name .. "_Deactivated", EVENT_PLAYER_DEACTIVATED, Update)
    EVENT_MANAGER:RegisterForEvent(name .. "_Combat", EVENT_PLAYER_COMBAT_STATE, Update)
    EVENT_MANAGER:RegisterForEvent(name .. "_Dead", EVENT_PLAYER_DEAD, Update)
    EVENT_MANAGER:RegisterForEvent(name .. "_Alive", EVENT_PLAYER_ALIVE, Update)
    EVENT_MANAGER:RegisterForEvent(name .. "_LayerPushed", EVENT_ACTION_LAYER_PUSHED, Update)
    EVENT_MANAGER:RegisterForEvent(name .. "_LayerPopped", EVENT_ACTION_LAYER_POPPED, Update)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", Update)

    ZenModeVisibilityActions.ApplyEnabled()
end

ZenMode.VisibilityActions = ZenModeVisibilityActions
