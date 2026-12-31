-- Catches every UI error and works out which add-on it belongs to.
local PAD = PixelAddonDoctor
PAD.GAME = "(the game itself)"

local MAX_ERRORS = 60
local MAX_TEXT = 1800
local seen = {}      -- error code -> saved entry, so a repeating error costs almost nothing
local queued = {}    -- errors that arrive before our saved data has loaded

local function Explain(message)
    local m = message:lower()
    if m:find("private function", 1, true) or m:find("insecure code", 1, true)
        or m:find("protected function", 1, true) then
        return "taint", "It tried to use a function only the game may use."
    elseif m:find("savedvariables/", 1, true) then
        return "savefile", "Its saved settings file is damaged and could not be read."
    elseif m:find("not enough memory", 1, true) or m:find("out of memory", 1, true) then
        return "memory", "It ran out of add-on memory."
    elseif m:find("attempt to index", 1, true) or m:find("attempt to call", 1, true)
        or m:find("got nil", 1, true) then
        return "code", "It looked for something that is not there. Common after a game update or a missing library."
    elseif m:find("unexpected symbol", 1, true) or m:find("expected near", 1, true)
        or m:find("unfinished", 1, true) or m:find("to close", 1, true) then
        return "code", "One of its files has a typo or is damaged. Reinstall it."
    elseif m:find("stack overflow", 1, true) or m:find("too long", 1, true) then
        return "code", "It got stuck in a loop."
    end
    return "code", "Something in its code failed."
end

-- Returns the add-on to blame, the library it broke inside (if any), and whether it is a guess.
function PAD.Blame(text)
    text = text:gsub("<Locals>.-</Locals>", "")
    local save = text:match("[Ss]aved[Vv]ariables/([^/:\n]+)%.lua")
    if save then return save end

    local first
    for path in text:gmatch("user:/[^:\n]+") do
        local owner = PAD.OwnerOfFile(path)
        if owner then
            if not first then
                if not PAD.IsLibrary(owner) then return owner end
                first = owner
            elseif owner ~= first and not PAD.IsLibrary(owner) then
                return owner, first
            end
        end
    end
    if first then return first end

    -- No file named: errors inside window scripts only show a control name.
    local best
    for script in text:gmatch('%[string "([^"\n]+)') do
        for name in pairs(PAD.addons) do
            if #name >= 5 and script:sub(1, #name) == name and (not best or #name > #best) then best = name end
        end
    end
    if best then return best, nil, true end
    return PAD.GAME
end

local function Record(text, code, count)
    local entry = code and seen[code]
    if entry then
        entry.count = entry.count + count
        return
    end
    local message = PAD.Clean((text:gsub("<Locals>.-</Locals>\n?", "")))
    local head = message:match("^[^\n]*") or message
    local owner, via, guess = PAD.Blame(text)
    for _, e in ipairs(PAD.sv.errors) do
        if e.session == PAD.sv.session and e.head == head and e.owner == owner then
            e.count = e.count + count
            if code then seen[code] = e end
            return
        end
    end
    local kind, plain = Explain(head)
    entry = { owner = owner, via = via, guess = guess, kind = kind, plain = plain, head = head,
        text = message:sub(1, MAX_TEXT), count = count, session = PAD.sv.session, time = GetTimeString() }
    table.insert(PAD.sv.errors, entry)
    if #PAD.sv.errors > MAX_ERRORS then
        local gone = table.remove(PAD.sv.errors, 1)
        for c, e in pairs(seen) do if e == gone then seen[c] = nil end end
    end
    if code then seen[code] = entry end
end

local dirty = false
local function OnError(_, text, code)
    if not text then return end
    if not PAD.sv then
        if #queued < 200 then queued[#queued + 1] = { text, code, 1 } end
        return
    end
    -- pcall so a bug in here can never cause an endless loop of errors.
    pcall(Record, text, code, 1)
    PAD.AutoClosePopup()
    if not dirty then
        dirty = true
        zo_callLater(function() dirty = false; PAD.Changed() end, 500)
    end
end
EVENT_MANAGER:RegisterForEvent(PAD.name, EVENT_LUA_ERROR, OnError)

-- Errors from add-ons that loaded before this one are still sitting in the game's error window.
if ZO_ERROR_FRAME and ZO_ERROR_FRAME.currentErrors then
    for _, e in ipairs(ZO_ERROR_FRAME.currentErrors) do
        queued[#queued + 1] = { e.errorString, e.errorCode, e.count or 1 }
    end
end

function PAD.FlushQueuedErrors()
    for _, q in ipairs(queued) do pcall(Record, q[1], q[2], q[3]) end
    queued = {}
end

---------------------------------------------------------------------------
-- Error clearer
---------------------------------------------------------------------------
-- Closes the game's own error popup if it is open.
local function ClosePopup()
    if ZO_ERROR_FRAME and ZO_ERROR_FRAME.displayingError and ZO_UIErrors_Dismiss then ZO_UIErrors_Dismiss() end
end

-- Clears one add-on's errors, or everyone's if no name is given. Lag results stay.
-- Returns how many errors were cleared. If the add-on is still broken, new errors will show up again.
function PAD.ClearErrors(name)
    local keep, cleared = {}, 0
    for _, e in ipairs(PAD.sv.errors) do
        if name and e.owner ~= name then
            keep[#keep + 1] = e
        else
            cleared = cleared + e.count
        end
    end
    PAD.sv.errors = keep
    for code, e in pairs(seen) do
        if not name or e.owner == name then seen[code] = nil end
    end
    if not name then PAD.freezes = 0 end
    ClosePopup()
    PAD.Changed()
    return cleared
end

function PAD.ApplyPopup()
    if not ZO_ERROR_FRAME or not ZO_UIErrors_ToggleSuppressDialog then return end
    if (ZO_ERROR_FRAME.suppressErrorDialog or false) ~= (PAD.sv.popup == "off") then
        ZO_UIErrors_ToggleSuppressDialog()
    end
    if PAD.sv.popup == "auto" then PAD.AutoClosePopup() end
end

-- In "auto" mode the popup closes itself after 3 seconds. The error stays listed in /doctor.
local closing = false
function PAD.AutoClosePopup()
    if closing or not PAD.sv or PAD.sv.popup ~= "auto" then return end
    closing = true
    zo_callLater(function()
        closing = false
        if PAD.sv.popup == "auto" then ClosePopup() end
    end, 3000)
end
