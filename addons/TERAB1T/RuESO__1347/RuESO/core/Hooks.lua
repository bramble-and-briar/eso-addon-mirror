--[[
    Hooking tools.

    All wrappers work the same way: wrapper(original, ...) receives the original
    function as its first argument and decides when and how to call it.
    Temporary overrides (of global functions or game strings) are always
    reverted, even if the original function raises an error.
]]

local RuESO = RuESO

local Hooks = {}
RuESO.Hooks = Hooks

local TRACEBACK_MARK = "stack traceback:"

-- Adds the stack of the failing code to the message. The error is re-raised
-- after cleanup, and without this the stack shown to the player would point
-- at this file instead of the code that actually failed. Nested wrappers keep
-- the first (innermost) traceback, and non-string errors (tables thrown by
-- other add-ons) pass through unchanged.
local function AddTraceback(message)
    if type(message) == "string" and not string.find(message, TRACEBACK_MARK, 1, true) then
        return debug.traceback(message, 2)
    end
    return message
end

-- pcall that keeps the stack of the failing code in the error message.
local function protectedCall(func, ...)
    local count = select("#", ...)
    local args = { ... }
    return xpcall(function()
        return func(unpack(args, 1, count))
    end, AddTraceback)
end
Hooks.ProtectedCall = protectedCall

-- Returns the call results after running cleanup; errors are re-raised.
local function finalize(cleanup, cleanupArg, ok, ...)
    cleanup(cleanupArg)
    if not ok then
        error((...), 0)
    end
    return ...
end

-- Runs func(...), then cleanup(cleanupArg) even if func raises an error.
function Hooks.Finally(cleanup, cleanupArg, func, ...)
    return finalize(cleanup, cleanupArg, protectedCall(func, ...))
end

---------------------------------------------------------------------------
-- Function and method wrappers
---------------------------------------------------------------------------

-- Wraps target[name]. A missing target or method is an error: optional
-- targets (other add-ons) are checked by the caller.
function Hooks.Wrap(target, name, wrapper)
    local original = target[name]
    if type(original) ~= "function" then
        error("RuESO: cannot hook " .. name .. ": not a function", 2)
    end
    target[name] = function(...)
        return wrapper(original, ...)
    end
    return true
end

function Hooks.WrapGlobal(name, wrapper)
    return Hooks.Wrap(_G, name, wrapper)
end

-- Runs hook(...) after target[name], with the same arguments. Uses the game's
-- SecurePostHook: the original keeps running as trusted code.
--
-- Taint: while a function of an add-on is on the call stack, everything the
-- game creates is untrusted, including the closures it stores for later (slot
-- actions, keybind callbacks). Such a closure fails later when it calls a
-- private function (PickupInventoryItem from a bank keybind). So game code
-- that can create them (list refresh, scroll list commit, keybind updates)
-- must never run inside Hooks.Wrap or Hooks.Around: use PostHook, or hook a
-- leaf function (a getter, a comparison, a tooltip layout) instead.
function Hooks.PostHook(target, name, hook)
    if type(target[name]) ~= "function" then
        error("RuESO: cannot hook " .. name .. ": not a function", 2)
    end
    SecurePostHook(target, name, hook)
end

-- Calls before() and after() around the method (after() is guaranteed to run).
-- Only for leaf functions (see Hooks.PostHook).
function Hooks.Around(target, name, before, after)
    return Hooks.Wrap(target, name, function(original, ...)
        local state = before(...)
        return finalize(after, state, protectedCall(original, ...))
    end)
end

---------------------------------------------------------------------------
-- Text search results
---------------------------------------------------------------------------

-- Callbacks that add results to a finished text search before the game merges
-- them: callback(contextSearch, filterTarget). ZO_TextSearchManager cannot be
-- wrapped (its merge refreshes the lists, see Hooks.PostHook), so the task is
-- recorded when it starts and the callbacks run from the result count getter,
-- which the merge calls once before reading the results. Errors are reported
-- after the merge, which must finish or the search never completes.
local searchCallbacks = {}
local searchTasks = {}

local function RaiseLater(err)
    zo_callLater(function()
        error(err, 0)
    end, 0)
end

function Hooks.BeforeSearchMerge(callback)
    if #searchCallbacks == 0 then
        Hooks.WrapGlobal("StartBackgroundListFilter", function(original, taskId, ...)
            local context, filterTarget = TEXT_SEARCH_MANAGER:GetInProgressTaskInfoById(taskId)
            -- Also clears a stale entry if the id is reused by another task.
            searchTasks[taskId] = context and { context = context, filterTarget = filterTarget } or nil
            return original(taskId, ...)
        end)
        -- A new search cancels the tasks of the previous one.
        Hooks.WrapGlobal("DestroyBackgroundListFilter", function(original, taskId, ...)
            searchTasks[taskId] = nil
            return original(taskId, ...)
        end)
        Hooks.WrapGlobal("GetNumBackgroundListFilterResults", function(original, taskId, ...)
            local task = searchTasks[taskId]
            if task then
                searchTasks[taskId] = nil
                local contextSearch = TEXT_SEARCH_MANAGER.contextSearches[task.context]
                if contextSearch then
                    for _, searchCallback in ipairs(searchCallbacks) do
                        local ok, err = protectedCall(searchCallback, contextSearch, task.filterTarget)
                        if not ok then
                            RaiseLater(err)
                        end
                    end
                end
            end
            return original(taskId, ...)
        end)
    end
    searchCallbacks[#searchCallbacks + 1] = callback
end

---------------------------------------------------------------------------
-- Temporary override of global functions for the duration of a method call
---------------------------------------------------------------------------

local function restoreGlobals(saved)
    for globalName, value in pairs(saved) do
        _G[globalName] = value
    end
end

-- While target[name] runs, the globals listed in replacements are swapped;
-- the previous values are restored after the call.
function Hooks.ScopeGlobals(target, name, replacements)
    return Hooks.Wrap(target, name, function(original, ...)
        local saved = {}
        for globalName, replacement in pairs(replacements) do
            saved[globalName] = _G[globalName]
            _G[globalName] = replacement
        end
        return finalize(restoreGlobals, saved, protectedCall(original, ...))
    end)
end

---------------------------------------------------------------------------
-- Temporary override of game strings (SafeAddString)
---------------------------------------------------------------------------

local STRING_VERSION = 10

local function restoreStrings(saved)
    for stringId, text in pairs(saved) do
        SafeAddString(stringId, text, STRING_VERSION)
    end
end

-- Applies string overrides and returns a table for restoring them.
-- Previous values are taken from the current ones, so nested overrides
-- correctly restore the outer ones.
function Hooks.ApplyStrings(overrides)
    local saved = {}
    for stringId, text in pairs(overrides) do
        saved[stringId] = GetString(stringId)
        SafeAddString(stringId, text, STRING_VERSION)
    end
    return saved
end

-- Runs func(...) with the strings overridden.
function Hooks.WithStrings(overrides, func, ...)
    if overrides == nil or next(overrides) == nil then
        return func(...)
    end
    local saved = Hooks.ApplyStrings(overrides)
    return finalize(restoreStrings, saved, protectedCall(func, ...))
end
