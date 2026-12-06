-- ShoppingList.lua: the add-on's one global table, its log and its error guard.
--
-- Every other file adds a part to this table (Store, Search, Trader, Screen). Other add-ons call
-- the public functions documented in README.md (ShoppingList.AddItem and the rest, defined in
-- ShoppingListStore.lua and ShoppingListSearchActions.lua) behind rawget(_G, "ShoppingList").

ShoppingList = ShoppingList or {}
local SL = ShoppingList

SL.name = "ShoppingList"            -- the add-on's folder and manifest name, as EVENT_ADD_ON_LOADED reports it
SL.displayName = "Shopping List"
SL.version = "0.1.0"
SL.savedVarsName = "ShoppingListSavedVars"
SL.savedVarsVersion = 1

-- Saved variables, set in ShoppingListMain.lua once the game has loaded them. Until then the
-- defaults stand in, so a call made by another add-on before ours has loaded still works.
SL.state = { savedVars = nil, errors = {} }

---string.format that never throws: a log line with a wrong argument must not break the caller.
---@param fmt string
---@return string
function SL.Fmt(fmt, ...)
    if select("#", ...) == 0 then
        return tostring(fmt)
    end
    local ok, text = pcall(string.format, fmt, ...)
    if ok then
        return text
    end
    return tostring(fmt)
end

---LibConsoleLogger when it is installed and the Debug log setting is on; nil otherwise. The
---library is optional (## OptionalDependsOn), so it is looked up by rawget at every use.
local function Logger()
    local savedVars = SL.state.savedVars
    if not (savedVars and savedVars.debugLog) then
        return nil
    end
    local lib = rawget(_G, "LibConsoleLogger")
    if type(lib) ~= "table" or type(lib.For) ~= "function" then
        return nil
    end
    if not SL.logger then
        SL.logger = lib:For(SL.name)
    end
    return SL.logger
end

---One line in LibConsoleLogger's buffer (never in chat: the buffer is shared and chat is the
---player's). Lines are written per search and per change, never per frame.
---@param fmt string
function SL.Log(fmt, ...)
    local logger = Logger()
    if logger and logger.Buffer then
        logger:Buffer(SL.Fmt(fmt, ...))
    end
end

---A line in the player's chat, for what the player asked for (a search's summary).
---@param text string
function SL.Chat(text)
    local router = rawget(_G, "CHAT_ROUTER")
    if router and router.AddSystemMessage then
        router:AddSystemMessage(SL.displayName .. ": " .. tostring(text))
    end
end

---A short alert at the top of the screen, for the result of a button press.
---@param text string
function SL.Alert(text)
    local alert = rawget(_G, "ZO_Alert")
    if alert then
        alert(UI_ALERT_CATEGORY_ALERT, nil, SL.displayName .. ": " .. tostring(text))
    end
end

local function RecordError(label, err)
    local line = SL.Fmt("%s: %s", tostring(label), tostring(err))
    local errors = SL.state.errors
    errors[#errors + 1] = line
    -- Keep the last few only: an error repeated by a callback must not grow the add-on's memory.
    if #errors > 20 then
        table.remove(errors, 1)
    end
    SL.Log("ERROR %s", line)
end

---Run fn in a protected call, recording a failure. The console swallows Lua errors, and a throw
---inside one of the game's own callbacks aborts the game's call chain (a screen left stuck), so
---every entry point from the game into this add-on goes through here or SL.Guard.
---@param label string
---@param fn function
---@return boolean ok, any ...
function SL.SafeCall(label, fn, ...)
    local results = { pcall(fn, ...) }
    if not results[1] then
        RecordError(label, results[2])
    end
    return unpack(results)
end

---fn wrapped for use as a callback the game calls (a button, an event, a timer).
---@param label string
---@param fn function
---@return function
function SL.Guard(label, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            RecordError(label, err)
        end
    end
end

-- ---------------------------------------------------------------- callbacks for other add-ons
-- A plain list of listeners per event rather than ZO_CallbackObject: each listener is called in
-- its own protected call, so another add-on's error cannot stop this add-on's search or the
-- listeners after it.
local listeners = {}

---Register fn for an event (see README.md, "Callbacks", for the events and their arguments).
---@param event string
---@param fn function
function SL.RegisterCallback(event, fn)
    assert(type(event) == "string" and type(fn) == "function", "ShoppingList.RegisterCallback(event, fn)")
    listeners[event] = listeners[event] or {}
    table.insert(listeners[event], fn)
end

---Remove fn from an event's listeners.
---@param event string
---@param fn function
function SL.UnregisterCallback(event, fn)
    local list = listeners[event]
    if not list then
        return
    end
    for index = #list, 1, -1 do
        if list[index] == fn then
            table.remove(list, index)
        end
    end
end

---Call every listener of an event, each in its own protected call.
---@param event string
function SL.Fire(event, ...)
    local list = listeners[event]
    if not list then
        return
    end
    -- A copy, so a listener that unregisters itself does not make the loop skip the next one.
    local copy = { unpack(list) }
    for _, fn in ipairs(copy) do
        SL.SafeCall("callback " .. event, fn, ...)
    end
end

-- The names of the events, for callers that prefer a constant to a string.
SL.EVENT_LIST_CHANGED = "ListChanged"
SL.EVENT_ACTIVE_LIST_CHANGED = "ActiveListChanged"
SL.EVENT_ENTRY_SEARCHED = "EntrySearched"
SL.EVENT_SEARCH_FINISHED = "SearchFinished"
