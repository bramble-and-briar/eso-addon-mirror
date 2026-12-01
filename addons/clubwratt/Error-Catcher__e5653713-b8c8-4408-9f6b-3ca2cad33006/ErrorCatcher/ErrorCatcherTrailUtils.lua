-- ErrorCatcherTrailUtils.lua: the trail, the last things done in a UI load (pure)
--
-- A crash writes nothing, so what led up to it has to be in the saved variables already. The trail is a
-- short list of entries in the record, each a time and a few words ("1249 s scene gamepad_store"): the UI
-- load after reads it back. Entries are short strings: a saved string of 2000 bytes fails the whole save.
local TrailUtils = {}

-- Entries kept; the oldest goes first.
TrailUtils.MAX_ENTRIES = 12
-- An entry's words are cut at this length.
TrailUtils.MAX_CHARS = 90

---One entry.
---@param age number Seconds since the UI load began
---@param what string
---@return string
function TrailUtils.Entry(age, what)
    what = tostring(what)
    if #what > TrailUtils.MAX_CHARS then
        what = string.sub(what, 1, TrailUtils.MAX_CHARS) .. "..."
    end
    return string.format("%d s %s", age, what)
end

---Add an entry, letting go of the oldest past the cap.
---@param trail string[]
---@param entry string
---@param max number
function TrailUtils.Push(trail, entry, max)
    trail[#trail + 1] = entry
    while #trail > max do
        table.remove(trail, 1)
    end
end

---The trail as one line, newest first.
---@param trail any What a record held; anything but a list reads as nothing
---@param max number Entries worded
---@return string
function TrailUtils.Words(trail, max)
    local entries = {}
    if type(trail) == "table" then
        for index = #trail, 1, -1 do
            if type(trail[index]) == "string" then
                entries[#entries + 1] = trail[index]
            end
        end
    end
    if #entries == 0 then
        return "nothing"
    end
    local words = table.concat(entries, " < ", 1, math.min(#entries, max))
    if #entries > max then
        words = words .. string.format(" (+%d earlier)", #entries - max)
    end
    return words
end

ErrorCatcher.TrailUtils = TrailUtils
