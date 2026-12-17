-- AllInventories.lua: the add-on's namespace, its log and the guard every entry from the game goes through.
AllInventories = { name = "AllInventories" }
local AI = AllInventories

local logger = nil
local loadedCallbacks = {}

local function Format(fmt, ...)
    local ok, text = pcall(string.format, fmt, ...)
    return ok and text or tostring(fmt)
end

-- LibConsoleLogger is optional (the manifest's OptionalDependsOn): without it nothing is logged.
-- A line in LibConsoleLogger's buffer only, under the tag [AllInventories].
function AI.Log(fmt, ...)
    if logger then
        logger:Buffer(Format(fmt, ...))
    end
end

-- The answer to a command the player typed, or a word the player needs: in chat as the game's own slash commands
-- answer (CHAT_ROUTER:AddSystemMessage, slashcommands_shared.lua:3-5), and the same line in the buffer.
local CHAT_PREFIX = "All Inventories: "
function AI.Say(fmt, ...)
    local text = Format(fmt, ...)
    CHAT_ROUTER:AddSystemMessage(CHAT_PREFIX .. text)
    if logger then
        logger:Buffer(text)
    end
end

-- Whether LibConsoleLogger is installed: a command that serves only its log says it needs it.
function AI.Logging()
    return logger ~= nil
end

-- Faults: each label's texts logged the first time they occur in a UI load, then counted, so a fault that repeats
-- per event takes one line of the buffer every add-on shares (4,000 lines: eso-console-debugging, Model) and leaves
-- room for the lines this build exists to bring back. AI.Faults() gives the counts as one line, for /ai.
--   AI.Fault(label, text)   a line `<label>: <text>` the first time; a count after
--   AI.Faults() -> text     `faults this UI load: <label> xN (<text>); ...`, or `faults: none this UI load`
-- Texts a label keeps: a text that carries a number (an item, a slot) differs at each occurrence, so past these a
-- label's further texts are counted together, unlogged.
local FAULT_TEXTS = 5
-- Texts named on the /ai line, at most: it stays one line of the buffer.
local FAULTS_NAMED = 10
-- Text of a fault shown on the /ai line, in bytes: its first line already holds it whole.
local FAULT_HEAD = 80
local faults, faultLabels = {}, {}

function AI.Fault(label, text)
    local f = faults[label]
    if not f then
        f = { text = {}, count = {}, other = 0 }
        faults[label] = f
        faultLabels[#faultLabels + 1] = label
    end
    local texts, counts = f.text, f.count
    for i = 1, #texts do
        if texts[i] == text then
            counts[i] = counts[i] + 1
            return
        end
    end
    if #texts < FAULT_TEXTS then
        local i = #texts + 1
        texts[i], counts[i] = text, 1
        AI.Log("%s: %s", label, text)
    else
        f.other = f.other + 1
    end
end

function AI.Faults()
    if #faultLabels == 0 then
        return "faults: none this UI load"
    end
    local parts, unnamed = {}, 0
    for _, label in ipairs(faultLabels) do
        local f = faults[label]
        for i = 1, #f.text do
            if #parts < FAULTS_NAMED then
                parts[#parts + 1] = ("%s x%d (%s)"):format(label, f.count[i], string.sub(f.text[i], 1, FAULT_HEAD))
            else
                unnamed = unnamed + f.count[i]
            end
        end
        if f.other > 0 then
            parts[#parts + 1] = ("%s x%d more, of texts past the first %d"):format(label, f.other, FAULT_TEXTS)
        end
    end
    return "faults this UI load: " .. table.concat(parts, "; ")
        .. (unnamed > 0 and ("; %d more of other texts"):format(unnamed) or "")
end

-- Every function the game calls into goes through a guard: a throw inside the game's call chain would abort the
-- game's own work (console-facts, Events), so an error is logged (as a fault: once, then counted) and the call
-- returns nothing.
function AI.Guard(label, fn)
    local where = "error in " .. label
    return function(...)
        local ok, a, b = pcall(fn, ...)
        if not ok then
            AI.Fault(where, tostring(a))
            return nil
        end
        return a, b
    end
end

-- Runs fn once the add-on has loaded (LibConsoleLogger, where installed, has loaded before it).
function AI.OnLoaded(fn)
    loadedCallbacks[#loadedCallbacks + 1] = fn
end

local function OnAddOnLoaded(_, name)
    if name ~= AI.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(AI.name, EVENT_ADD_ON_LOADED)
    local library = rawget(_G, "LibConsoleLogger")
    logger = library and library:For(AI.name) or nil
    for index = 1, #loadedCallbacks do
        loadedCallbacks[index]()
    end
end

EVENT_MANAGER:RegisterForEvent(AI.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
