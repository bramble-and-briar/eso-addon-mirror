-- Main.lua: entry point; wires saved vars, slash command, and scene hooks
local ScreenUtils = JumpToSearch.ScreenUtils
local FocusActions = JumpToSearch.FocusActions

-- File scope so "/jts" answers even if Initialize fails part-way.
SLASH_COMMANDS["/jts"] = function(args)
    JumpToSearch.SlashCommandActions.HandleCommand(args)
end
SLASH_COMMANDS["/jumptosearch"] = SLASH_COMMANDS["/jts"]

-- Scenes listened to, by name. One listener a scene, however many targets share it: a scene's listeners are one
-- list every add-on shares, and the game sorts the whole list in no dependable order when one is added with a
-- priority (zo_callbackobject.lua:9-19, 54-60), so each listener more is a chance that another add-on's runs
-- ahead of the game's own on that scene.
local hookedScenes = {}

---Follow a target's scene: its one listener hands each state to every hooked target of that scene.
---@param target JumpToSearchScreenTarget
---@return boolean hooked
local function HookTargetScene(target)
    if target.hooked then
        return true
    end
    local sceneName = target.sceneName
    if not hookedScenes[sceneName] then
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if not scene then
            return false
        end
        scene:RegisterCallback("StateChange", function(_oldState, newState)
            for _, each in ipairs(ScreenUtils.TARGETS) do
                if each.sceneName == sceneName and each.hooked then
                    FocusActions.OnTargetSceneStateChanged(each, newState)
                end
            end
        end)
        hookedScenes[sceneName] = true
    end
    target.hooked = true
    return true
end

---Subscribe to every target scene via the scene manager so we never need the screen
---globals at load time (some are created lazily by their XML OnInitialized).
local function HookTargetScenes()
    local hooked = 0
    for _, target in ipairs(ScreenUtils.TARGETS) do
        if HookTargetScene(target) then
            hooked = hooked + 1
        end
    end
    return hooked
end

---Public: let another add-on's gamepad screen take the jump. The screen answers the stock search header's
---surface (ScreenUtils.AddTarget says which), as one built with ZO_Gamepad_ParametricList_Screen:AddSearch does,
---and its scene has to exist. The scene may be another target's: a tab of the game's Inventory registers on the
---Inventory's scene, its getScreen giving the screen only while the tab is in front.
---Call it once the scene is created; calling before this add-on has loaded works too.
---@param name string short label for logs
---@param sceneName string
---@param getScreen fun(): table|nil
---@param getList (fun(screen: table): table|nil)|nil default: screen:GetCurrentList()
---@return boolean registered
function JumpToSearch.RegisterScreen(name, sceneName, getScreen, getList)
    local target = ScreenUtils.AddTarget(name, sceneName, getScreen, getList)
    if not target then
        return false
    end
    -- Before Initialize the target is hooked with the built-in ones.
    if JumpToSearch.state then
        if not HookTargetScene(target) then
            -- No scene to follow: leave no target behind, so the caller can register again later.
            for index, candidate in ipairs(ScreenUtils.TARGETS) do
                if candidate == target then
                    table.remove(ScreenUtils.TARGETS, index)
                    break
                end
            end
            return false
        end
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if scene and scene:GetState() == SCENE_SHOWN then
            FocusActions.OnTargetSceneStateChanged(target, SCENE_SHOWN)
        end
    end
    return true
end

local function Initialize()
    local State = JumpToSearch.State

    JumpToSearch.state = State.Create()
    JumpToSearch.state.savedVars = ZO_SavedVars:NewAccountWide(
        JumpToSearch.savedVarsName,
        JumpToSearch.savedVarsVersion,
        nil,
        JumpToSearch.state.savedVars
    )

    HookTargetScenes()
end

EVENT_MANAGER:RegisterForEvent(JumpToSearch.name, EVENT_ADD_ON_LOADED, function(_eventId, addonName)
    if addonName == JumpToSearch.name then
        EVENT_MANAGER:UnregisterForEvent(JumpToSearch.name, EVENT_ADD_ON_LOADED)
        Initialize()
    end
end)
