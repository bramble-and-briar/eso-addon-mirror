local lib = LibTimsUtilities
lib.Text = {}

function lib.Text.UnCamelCase(str)
    str = str:gsub("(%l)(%u)", "%1 %2")
    str = str:gsub("(%u)(%u%l)", "%1 %2")
    str = str:gsub("(%a)(%d)", "%1 %2")
    return str
end

function lib.Text.FormatTime(seconds)
    seconds = math.floor(seconds)
    if seconds < 60 then
        return seconds .. "s"
    end
    local minutes = math.floor(seconds / 60)
    local remaining = seconds % 60
    if remaining == 0 then
        return minutes .. "m"
    end
    return string.format("%dm %ds", minutes, remaining)
end

local function RemoveTrailingZeros(number)
    return (number:gsub("%.?0+$", ""))
end

function lib.Text.FormatBigNumber(value)
    if not value then return "0" end
    if value < 1000 then return tostring(value) end
    if value < 1000000 then
        local thousands = string.format("%.1f", value / 1000)
        if thousands ~= "1000.0" then return RemoveTrailingZeros(thousands) .. "k" end
    end
    return RemoveTrailingZeros(string.format("%.2f", value / 1000000)) .. "m"
end

function lib.Text.EscapeEsoMarkup(text)
    return text:gsub("|", "||")
end

-- Removes the spaces at both ends, then the control characters. "|" stays: see EscapeEsoMarkup.
function lib.Text.Clean(text)
    assert(type(text) == "string", "Expected text")
    return (text:match("^%s*(.-)%s*$"):gsub("[%z\1-\31\127]", ""))
end

-- Returns at most characterCount characters from the start, and never part of a UTF-8 character.
function lib.Text.Shorten(text, characterCount)
    assert(type(text) == "string" and type(characterCount) == "number", "Expected text and a number of characters")
    local byteIndex, count = 1, 0
    while byteIndex <= #text and count < characterCount do
        local firstByte = text:byte(byteIndex)
        local byteCount = firstByte >= 0xF0 and 4
            or firstByte >= 0xE0 and 3
            or firstByte >= 0xC0 and 2
            or 1
        byteIndex = byteIndex + byteCount
        count = count + 1
    end
    return text:sub(1, byteIndex - 1)
end

-- Prepares patterns for MatchesWildcards, once for many texts. Empty patterns are left out.
-- "*" stands for any text, also none. A pattern with "*" has to fit the whole text, and one without it can be
-- anywhere in the text. Every other character stands for itself, and capitals don't matter.
function lib.Text.PrepareWildcards(patterns)
    assert(type(patterns) == "table", "Expected a list of patterns")
    local prepared = {}
    for _, pattern in ipairs(patterns) do
        assert(type(pattern) == "string", "Expected a pattern")
        if pattern ~= "" then
            local escaped = pattern:lower():gsub("[%^%$%(%)%%%.%[%+%-%?]", "%%%0")
            if escaped:find("*", 1, true) then escaped = "^" .. escaped:gsub("%*", ".*") .. "$" end
            prepared[#prepared + 1] = escaped
        end
    end
    return prepared
end

-- An addon often checks one text against many lists of patterns in a row. Remembering the last text saves
-- making it lower case each time, which took about half the time of such a scan.
local lastText, lastLowerText

-- Returns whether the text fits at least one of the patterns that PrepareWildcards returned.
function lib.Text.MatchesWildcards(text, prepared)
    assert(type(text) == "string" and type(prepared) == "table", "Expected text and prepared patterns")
    if text ~= lastText then lastText, lastLowerText = text, text:lower() end
    for _, pattern in ipairs(prepared) do
        if lastLowerText:find(pattern) then return true end
    end
    return false
end
