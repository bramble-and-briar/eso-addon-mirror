-- TravelWheelGameEntryActions.lua: have the game's own next frame call one of the game's functions.
--
-- The engine counts a call as the game's or an add-on's by the entry it came in through, not by the functions
-- on the stack (eso-addon-dev docs/console/running-game-code-as-the-game.md). A wheel entry's callback is an
-- add-on's entry, so a game prompt opened from it is set up on an add-on's stack: the button objects every
-- gamepad prompt shares (ZO_GenericDialog_Gamepad.lua:23-33) are built there, untrusted, and the Get Me Unstuck
-- prompt's Accept then fails at its private call ("Attempt to access a private function 'SendPlayerStuck' from
-- insecure code ... untrusted 1 stack frame(s) from the top", untrusted frame ZO_GenericDialog_Gamepad.lua:25,
-- console log 2026-12-11).
--
-- So the add-on calls nothing itself: it lists a table of its own with DIRECTIONAL_INPUT, whose update the game
-- runs every frame (zo_directionalinput.lua:152-176), with the game's ZO_MostRecentEventHandler.OnUpdate as the
-- table's UpdateDirectionalInput (zo_mostrecenteventhandler.lua:38-43). The game's next frame then calls the
-- named game function once per list of arguments and empties the list; an add-on update of ours sees the list
-- empty, takes the table out again and says whether the call ran. Proven on the console for guild history
-- requests (2026-12-10): the game counted them its own.
local GameEntry = {}

local WATCH = TravelWheel.name .. "_GameEntry_"
local DEFAULT_TIMEOUT_MS = 1000
local nextWatch = 0

---Takes an object out of DIRECTIONAL_INPUT's lists by hand; safe at any time. The game's own Deactivate only
---queues while its update runs, and its update never ends where an object's update threw (:88-92, :152-176).
---@param object table
function GameEntry.Pull(object)
    local input = DIRECTIONAL_INPUT
    local objects, controls, queued = input.inputObjects, input.inputControls, input.queuedActivationOperations
    for i = #objects, 1, -1 do
        if objects[i] == object then
            table.remove(objects, i)
            table.remove(controls, i)
        end
    end
    for i = #queued, 1, -1 do
        if queued[i].object == object then
            table.remove(queued, i)
        end
    end
end

---@return string|nil missing in words what this client lacks for it, nil where all is there
function GameEntry.Missing()
    local input = rawget(_G, "DIRECTIONAL_INPUT")
    if type(input) ~= "table" or type(input.Activate) ~= "function" or type(input.inputObjects) ~= "table" then
        return "the game has no DIRECTIONAL_INPUT"
    end
    local handler = rawget(_G, "ZO_MostRecentEventHandler")
    if type(handler) ~= "table" or type(handler.OnUpdate) ~= "function" then
        return "the game has no ZO_MostRecentEventHandler.OnUpdate"
    end
    if rawget(_G, "GuiRoot") == nil then
        return "the game has no GuiRoot"
    end
    return nil
end

---The game's next frame calls gameFunction(unpack(argumentLists[k])) for each k, once.
---@param gameFunction function a function of the game's
---@param argumentLists table[]
---@param onDone fun(ran: boolean)|nil called from an add-on update afterwards; ran is false when the game's frame did not make the call within timeoutMs, and the table was taken out by hand
---@param timeoutMs number|nil
---@return boolean listed false where the client lacks what it needs (GameEntry.Missing)
function GameEntry.CallOnNextFrame(gameFunction, argumentLists, onDone, timeoutMs)
    if GameEntry.Missing() then
        return false
    end
    local caller = {
        UpdateDirectionalInput = ZO_MostRecentEventHandler.OnUpdate,
        handlerFunction = gameFunction,
        events = argumentLists,
    }
    DIRECTIONAL_INPUT:Activate(caller, GuiRoot)

    nextWatch = nextWatch + 1
    local name = WATCH .. nextWatch
    local startedMs = GetFrameTimeMilliseconds()
    local limitMs = timeoutMs or DEFAULT_TIMEOUT_MS
    EVENT_MANAGER:RegisterForUpdate(name, 0, function()
        local ran = #caller.events == 0
        if ran or GetFrameTimeMilliseconds() - startedMs > limitMs then
            EVENT_MANAGER:UnregisterForUpdate(name)
            GameEntry.Pull(caller)
            if onDone then
                onDone(ran)
            end
        end
    end)
    return true
end

TravelWheel.GameEntry = GameEntry
