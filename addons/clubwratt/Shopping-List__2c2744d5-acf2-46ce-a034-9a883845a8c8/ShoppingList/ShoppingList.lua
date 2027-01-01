-- ShoppingList.lua: the add-on's one global table, its error guard and its change event.
--
-- Every other file adds a part to this table (Store, Search, Trader, Screen, Settings). Other add-ons call
-- the public functions documented in README.md, "API" (ShoppingList.AddItem and the rest, defined
-- in ShoppingListStore.lua), and subscribe to the change event below.

ShoppingList = ShoppingList or {}
local SL = ShoppingList

SL.name = "ShoppingList"            -- the add-on's folder and manifest name, as EVENT_ADD_ON_LOADED reports it
SL.displayName = "Shopping List"
SL.version = "1.5.0"
SL.savedVarsName = "ShoppingListSavedVars"
SL.savedVarsVersion = 1
-- The API's number: raised whenever a function or the change event changes what it takes or gives
-- (README.md, "API"). A caller tests it before use.
SL.API = 4

-- Saved variables, set in ShoppingListMain.lua once the game has loaded them. Until then a read
-- sees no lists and a change is refused (ShoppingListStore.lua).
SL.state = { savedVars = nil, errors = {} }

---string.format that never throws: a line with a wrong argument must not break the caller.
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

-- The star of an entry on the Short List: the game's own favorite star, tinted green. The gamepad
-- list rows draw it themselves (zo_gamepadtemplatescommon.lua:23), so the console has the file.
local STAR = "|c33FF33|t28:28:EsoUI/Art/Collections/Favorite_StarOnly.dds:inheritcolor|t|r "

---A row's text with the Short List's star before it, where it has one.
---@param text string
---@param isShort boolean
---@return string
function SL.Starred(text, isShort)
    return isShort and STAR .. text or text
end

local function RecordError(label, err)
    local line = SL.Fmt("%s: %s", tostring(label), tostring(err))
    local errors = SL.state.errors
    errors[#errors + 1] = line
    -- Keep the last few only: an error repeated by a callback must not grow the add-on's memory.
    if #errors > 20 then
        table.remove(errors, 1)
    end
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

-- ---------------------------------------------------------------- the change event
-- A plain list of listeners per event rather than ZO_CallbackObject: each listener is called in
-- its own protected call, so another add-on's error cannot stop this add-on or the listeners
-- after it.
local listeners = {}

-- The one change event (README.md, "The change event"): fn(change, listId, itemLink); a search's
-- change gives its search id in itemLink's place.
SL.EVENT_CHANGED = "Changed"

---Call fn on an event. The same fn registered twice is called once.
---@param event string
---@param fn function
function SL.RegisterCallback(event, fn)
    assert(type(event) == "string" and type(fn) == "function", "ShoppingList.RegisterCallback(event, fn)")
    local list = listeners[event] or {}
    listeners[event] = list
    for _, known in ipairs(list) do
        if known == fn then
            return
        end
    end
    list[#list + 1] = fn
end

---Stop calling fn on an event.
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
    if not list or #list == 0 then
        return
    end
    -- A copy, so a listener that unregisters itself does not make the loop skip the next one.
    local copy = { unpack(list) }
    for _, fn in ipairs(copy) do
        SL.SafeCall("callback " .. event, fn, ...)
    end
end
