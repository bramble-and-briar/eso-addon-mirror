-- Error boxes come and go too quickly to read, so this writes down what they said and which add-on they came from.
-- It listens only; the game's own error box still works as it always did.
local PS = PixelSquad
local KEEP, LONGEST, MOST = 6, 220, 200      -- errors kept, letters kept of each, and how many are looked at per session
local looked = 0

local function AddOnOf(text)
    return text:match("[Aa][Dd][Dd][Oo][Nn][Ss][/\\]([^/\\:]+)[/\\]")
end

local function Note(text)
    text = tostring(text or ""):gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|r", "")
    local who = AddOnOf(text) or "the game itself, or unknown"
    local first = text:match("^[^\r\n]+") or "no message"
    first = first:gsub("^.-[Aa][Dd][Dd][Oo][Nn][Ss][/\\]", ""):sub(1, LONGEST)
    local list = PS.sv.errors
    for i, e in ipairs(list) do
        if e.text == first then
            e.count = e.count + 1
            table.insert(list, 1, table.remove(list, i))
            return
        end
    end
    table.insert(list, 1, { who = who, text = first, count = 1 })
    list[KEEP + 1] = nil
end

function PS.StartErrors()
    if type(PS.sv.errors) ~= "table" then PS.sv.errors = {} end
    EVENT_MANAGER:RegisterForEvent(PS.name .. "Errors", EVENT_LUA_ERROR, function(_, text)
        looked = looked + 1
        -- Anything going wrong in here must stay in here, or one error would cause the next.
        if looked <= MOST then pcall(Note, text) end
    end)
end

function PS.ShowErrors()
    local list = PS.sv.errors
    if #list == 0 then return PS.Say("no error messages have been seen.") end
    PS.Say("error messages seen, newest first. /squadclear empties this list.")
    for i, e in ipairs(list) do PS.Say(string.format("%d. %s (%d times): %s", i, e.who, e.count, e.text)) end
end

function PS.ClearErrors()
    PS.sv.errors = {}
    PS.Say("the list of error messages is empty again.")
end
