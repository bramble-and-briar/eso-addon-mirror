-- ZenModeGameEntryActions.lua: have the game's own next frame call one of the game's functions.
--
-- The engine counts a call as the game's or an add-on's by the entry it came in through: the handler the engine
-- itself invoked (eso-addon-dev docs/console/running-game-code-as-the-game.md). An add-on's update is an add-on's
-- entry, and from it a private function such as SetSetting cannot even be named.
--
-- So the add-on calls nothing itself. It lists a table of its own with DIRECTIONAL_INPUT, whose update the game
-- runs every frame from its own handler (zo_directionalinput.lua:59, 152-176), with the game's
-- ZO_MostRecentEventHandler.OnUpdate as the table's UpdateDirectionalInput (zo_mostrecenteventhandler.lua:38-43).
-- The game's next frame then calls the named game function once per list of arguments and empties the list. An
-- update of the add-on's sees the list empty, takes the table out again and says whether the call ran.
--
-- Proven on a PlayStation for guild history requests (2026-12-10): the game counted them its own. Whether a
-- private function is let through on this entry is what this add-on's first console run shows.

local ZenModeGameEntryActions = {}

-- Each call is watched by an update under a name of its own, as each zo_callLater of the game's has one
-- (globalapi.lua). A call is often asked for from inside the watch of the one before (the read, then the write):
-- under one shared name that is an update unregistered and registered again inside its own run. The engine holds
-- a registration made inside an update back to the end of the frame (ZeniMax, esoui.com forums, thread 10280),
-- and nothing says the unregistration beside it leaves the new one standing. Where it does not, the call is made
-- and nobody hears of it: the nameplates go with the UI and never come back.
local WATCH_NAME = ZenMode.name .. "_GameEntry"
local watches = 0
-- The call is made on the next frame, or the one after where the listing had to queue. One that threw is thrown
-- again every frame, and holds up the objects listed behind it, until the table is taken out: so the wait is a
-- few frames and no longer. Frames are counted, not time: the game's update and the add-on's run once a frame
-- each, and a frame can take seconds at a loading screen.
local FRAMES_TO_WAIT = 5

---Takes an object out of DIRECTIONAL_INPUT's lists by hand; safe at any time. The game's own Deactivate only
---queues while its update runs, and its update never ends where an object's update threw.
---@param object table
local function Pull(object)
    local input = DIRECTIONAL_INPUT
    local objects, controls, queued = input.inputObjects, input.inputControls, input.queuedActivationOperations
    for index = #objects, 1, -1 do
        if objects[index] == object then
            table.remove(objects, index)
            table.remove(controls, index)
        end
    end
    for index = #queued, 1, -1 do
        if queued[index].object == object then
            table.remove(queued, index)
        end
    end
end

---@return string|nil missing In words what this client lacks for it; nil where all is there
function ZenModeGameEntryActions.Missing()
    local input = rawget(_G, "DIRECTIONAL_INPUT")
    if type(input) ~= "table" or type(input.Activate) ~= "function" or type(input.inputObjects) ~= "table"
        or type(input.inputControls) ~= "table" or type(input.queuedActivationOperations) ~= "table" then
        return "the game has no DIRECTIONAL_INPUT as this add-on knows it"
    end
    local handler = rawget(_G, "ZO_MostRecentEventHandler")
    if type(handler) ~= "table" or type(handler.OnUpdate) ~= "function" then
        return "the game has no ZO_MostRecentEventHandler.OnUpdate"
    end
    return nil
end

---The game's next frame calls gameFunction(unpack(argumentLists[k])) for each k in turn, once. One call at a
---time: the caller waits for onDone before asking again.
---@param gameFunction function A function of the game's
---@param argumentLists table[]
---@param onDone fun(ran: boolean) Called from an add-on update afterwards; ran is false when the game's frame did not finish the calls in time, and the table was taken out by hand
function ZenModeGameEntryActions.CallOnNextFrame(gameFunction, argumentLists, onDone)
    local caller = {
        UpdateDirectionalInput = ZO_MostRecentEventHandler.OnUpdate,
        handlerFunction = gameFunction,
        events = argumentLists,
    }
    DIRECTIONAL_INPUT:Activate(caller, GuiRoot)

    watches = watches + 1
    local watchName = WATCH_NAME .. watches
    local frames = 0
    EVENT_MANAGER:RegisterForUpdate(watchName, 0, function()
        local ran = #caller.events == 0
        frames = frames + 1
        if ran or frames > FRAMES_TO_WAIT then
            EVENT_MANAGER:UnregisterForUpdate(watchName)
            Pull(caller)
            onDone(ran)
        end
    end)
end

ZenMode.GameEntryActions = ZenModeGameEntryActions
