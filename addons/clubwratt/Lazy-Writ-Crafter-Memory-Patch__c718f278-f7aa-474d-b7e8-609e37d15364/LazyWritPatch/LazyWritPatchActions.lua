-- LazyWritPatchActions.lua: the two changes to Dolgubon's Lazy Writ Crafter
--
-- 1. Its debug text. Every add-on of Dolgubon's sends its debug lines to the global
--    DolgubonGlobalDebugOutput, which for every player but its author appends the line to a running string
--    and cuts that back to its last 2,100 bytes. Nothing ever reads the string. The writ crafter calls it on
--    every inventory slot update (LootHandler.lua's slot handler, through MasterWrits.lua's
--    checkIfMasterWritWasStarted), and LibLazyCrafting while crafting, so each change to the bags makes two
--    strings of about 2 KB: the size the console's add-on memory pool hands back least once freed. The
--    global is replaced with a function that does nothing; every caller looks it up at the call.
--
-- 2. Its hook on the inventory's primary action. The writ crafter registers delayHooks for every
--    EVENT_PLAYER_ACTIVATED under the namespace "WritCreaterLootUpdated", and each time it places
--    SecurePostHook(ZO_InventorySlotActions, "DoPrimaryAction", ...) again; a hook cannot be taken off, so
--    each loading screen adds one more closure for the rest of the UI load and one more call per item used.
--    After the first arrival of a UI load has run its handler, that registration is taken off, so the
--    hook it placed is the only one. A UI reload loads the writ crafter anew and it places its hook again.
local Actions = {}

Actions.DEBUG_GLOBAL = "DolgubonGlobalDebugOutput"
Actions.HOOK_NAMESPACE = "WritCreaterLootUpdated"

local function Nothing() end
Actions.Nothing = Nothing

---Replaces the Dolgubon debug sink with one that keeps nothing.
---@return boolean replaced false when the writ crafter did not define it (another version)
function Actions.SilenceDebugText()
    if type(rawget(_G, Actions.DEBUG_GLOBAL)) ~= "function" then
        return false
    end
    rawset(_G, Actions.DEBUG_GLOBAL, Nothing)
    return true
end

---After the first arrival of this UI load, takes the writ crafter's per-arrival hook registration off.
---Done on the next frame, so the writ crafter's own handler has run for that arrival whatever order the
---game calls the two handlers in.
---@param name string this add-on's event namespace
function Actions.HookOncePerLoad(name)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_ACTIVATED)
        zo_callLater(function()
            EVENT_MANAGER:UnregisterForEvent(Actions.HOOK_NAMESPACE, EVENT_PLAYER_ACTIVATED)
        end, 1)
    end)
end

LazyWritPatch.Actions = Actions
