-- The shared /train command: which Trainer addon a line is for. Pure Lua.
--
-- entries = { { name, words = { "alch", "alchemy" }, craftingType, handle, slash } }, one per
-- installed Trainer addon. A line goes to:
--   1. the addon named by its first word ("/train alch plan"), with that word removed;
--   2. the only addon, when just one is installed ("/train plan");
--   3. the addon of the station the player is at ("/train start" at an alchemy station);
--   otherwise nobody: the caller asks which craft.

local NS = TrainerCore_Target
NS.SharedSlash = NS.SharedSlash or {}
local SharedSlash = NS.SharedSlash

-- Returns entry, the text to hand it; or nil.
function SharedSlash.Pick(entries, text, stationType)
    text = text or ""
    local first, rest = text:match("^%s*(%S+)%s*(.-)%s*$")
    if first then
        local word = first:lower()
        for _, e in ipairs(entries) do
            for _, w in ipairs(e.words or {}) do
                if word == w then return e, rest end
            end
        end
    end
    if #entries == 1 then return entries[1], text end
    for _, e in ipairs(entries) do
        if stationType and stationType ~= 0 and e.craftingType == stationType then return e, text end
    end
    return nil
end
