-- Text helpers every Fury addon can use. Rule for this file: only add.

local Text = {}
LibFury.Text = Text

-- The game colors the numbers in its texts: this is the text without color codes.
function Text.Plain(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Any value as text without spaces at either end; nil gives "".
function Text.Trimmed(value)
    return zo_strtrim(tostring(value or ""))
end

-- Without color codes, icons and links (a link becomes its name), on one line.
function Text.Bare(text)
    text = tostring(text or ""):gsub("|H[^|]*|h(.-)|h", "%1")
    text = Text.Plain(text):gsub("|t[^|]*|t", ""):gsub("[\r\n\t]+", " ")
    return zo_strtrim(text)
end

-- A name as the game sends it ("Name^Mx") without its grammar marks, made once and remembered:
-- fight events send the same few names over and over.
local names = {}
function Text.Clean(raw)
    raw = raw or ""
    local name = names[raw]
    if name == nil then
        name = zo_strformat("<<1>>", raw)
        names[raw] = name
    end
    return name
end

-- The words of a text id that lists them with commas (the MATCH_* ids), in lower case.
local lists = {}
function Text.Words(id)
    local list = lists[id]
    if list then return list end
    list = {}
    for word in string.gmatch(GetString(id), "[^,]+") do list[#list + 1] = word end
    lists[id] = list
    return list
end

-- Does a lower-case text hold one of those words?
function Text.HasWord(low, id)
    for _, word in ipairs(Text.Words(id)) do
        if string.find(low, word, 1, true) then return true end
    end
    return false
end
