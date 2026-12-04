-- ErrorCatcherTrailActions.lua: what goes on the trail
--
-- Scenes as they show, the screens a talk leads to (bank, station, trader), and the calls that start a
-- journey, with the add-on that made them. Each is a few words in the record and no line in the log: the UI
-- load after words the trail it finds, which after a crash is what led up to the last save.
local TrailActions = {}

local GameUtils = ErrorCatcher.GameUtils
local TraceUtils = ErrorCatcher.TraceUtils
local SessionActions = ErrorCatcher.SessionActions

local EVENT_NAMESPACE = ErrorCatcher.name .. "_Trail"
-- The calls that start a loading screen. One the game protects or this client lacks is left alone.
local TRAVEL_CALLS = {
    "FastTravelToNode", "JumpToHouse", "JumpToSpecificHouse", "RequestJumpToHouse", "JumpToFriend",
    "JumpToGroupMember", "JumpToGroupLeader", "JumpToGuildMember", "TravelToKeep", "ExitInstanceImmediately",
}
-- Events worded as they are; one this client lacks is passed over.
local PLAIN_EVENTS = {
    { "EVENT_OPEN_BANK", "bank opened" },
    { "EVENT_CLOSE_BANK", "bank closed" },
    { "EVENT_OPEN_GUILD_BANK", "guild bank opened" },
    { "EVENT_CLOSE_GUILD_BANK", "guild bank closed" },
    { "EVENT_OPEN_TRADING_HOUSE", "guild trader opened" },
    { "EVENT_CLOSE_TRADING_HOUSE", "guild trader closed" },
    { "EVENT_END_CRAFTING_STATION_INTERACT", "crafting station closed" },
    { "EVENT_CHATTER_END", "talk ended" },
    { "EVENT_START_FAST_TRAVEL_INTERACTION", "wayshrine opened" },
    { "EVENT_END_FAST_TRAVEL_INTERACTION", "wayshrine closed" },
    { "EVENT_STABLE_INTERACT_START", "stable opened" },
    { "EVENT_PLAYER_DEAD", "died" },
    { "EVENT_RESUME_FROM_SUSPEND", "the console resumed from suspend" },
}

-- The ledger's handler of a scene's state, in a guard of its own; set when the hooks are placed.
local onScene = nil

---Who made the call under way: the add-ons on the stack, innermost first ("LibSeller < AutoInteract"), or the
---game. The whole chain, since the innermost alone may be a library or a wrapper another add-on put around
---the call.
---@return string
local function Caller()
    local frames = TraceUtils.Foreign(TraceUtils.Frames(GameUtils.Traceback()), ErrorCatcher.name)
    local addons = TraceUtils.Addons(frames)
    return #addons > 0 and table.concat(addons, " < ") or "the game"
end
TrailActions.Caller = Caller

---After ZO_SceneManager_Base:OnSceneStateChange, which every scene's every state goes through.
---@param _manager table
---@param scene any
---@param _oldState any
---@param newState any
local function OnSceneState(_manager, scene, _oldState, newState)
    if type(scene) ~= "table" then
        return
    end
    local shown = rawget(_G, "SCENE_SHOWN")
    local isShown = shown ~= nil and newState == shown
    -- The trail takes a scene once it is shown; the ledger follows it coming and leaving as well.
    local ledger = ErrorCatcher.state.ledger
    if not isShown and not (onScene and ledger.started and not ledger.arriving) then
        return
    end
    local ok, name = pcall(scene.GetName, scene)
    if not ok or type(name) ~= "string" then
        return
    end
    -- The HUD is two scenes, one with the cursor: they change places at every menu and say the same.
    if name == "hudui" then
        name = "hud"
    end
    if isShown then
        SessionActions.Note("scene " .. name)
        -- When and which, for DiskActions: a write of the saved variables that follows is counted to it.
        local session = ErrorCatcher.state.session
        session.sceneClock, session.sceneName = GameUtils.GameClock(), name
    end
    if onScene then
        onScene(name, newState)
    end
end

---Follow the scene changes and the travel calls. At file scope, with the other hooks.
---@return string[] installed Names of the functions followed
function TrailActions.Install()
    local installed = {}
    onScene = GameUtils.Guard("Ledger.OnScene", ErrorCatcher.LedgerActions.OnScene)
    if GameUtils.SecureHook(rawget(_G, "ZO_SceneManager_Base"), "OnSceneStateChange", "Trail.OnSceneState", OnSceneState) then
        installed[#installed + 1] = "ZO_SceneManager_Base.OnSceneStateChange"
    end
    for _, name in ipairs(TRAVEL_CALLS) do
        -- Asked in this order: a name the game keeps private is asked about first, by Global.
        local placed = GameUtils.Global(name) ~= nil and not GameUtils.IsProtected(name) and GameUtils.SecureHookGlobal(name, "Trail." .. name, function(first)
            -- A number says where to; a name (a friend's, a guild mate's) is left out.
            local call = type(first) == "number" and string.format("%s(%d)", name, first) or name
            SessionActions.Note(call .. " by " .. Caller())
        end)
        if placed then
            installed[#installed + 1] = name
        end
    end
    return installed
end

---At this add-on's own load event.
function TrailActions.Register()
    local function On(eventName, label, handler)
        local event = _G[eventName]
        if event ~= nil then
            EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, event, GameUtils.Guard(label, handler))
        end
    end
    for _, entry in ipairs(PLAIN_EVENTS) do
        local words = entry[2]
        On(entry[1], "Trail." .. entry[1], function()
            SessionActions.Note(words)
        end)
    end
    On("EVENT_CHATTER_BEGIN", "Trail.OnChatterBegin", function()
        SessionActions.Note("talking to " .. GameUtils.InteractName())
    end)
    On("EVENT_CRAFTING_STATION_INTERACT", "Trail.OnCraftingStation", function(_event, craftSkill)
        SessionActions.Note(string.format("crafting station opened (skill %s)", tostring(craftSkill)))
    end)
end

ErrorCatcher.TrailActions = TrailActions
