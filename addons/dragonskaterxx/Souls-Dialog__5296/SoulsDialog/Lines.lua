-- Cuts an NPC's text into subtitle lines.

SoulsDialog = {}
local SD = SoulsDialog

local MERGE_LENGTH = 90     -- short sentences share a line up to this many characters
local MAX_LENGTH = 150      -- longer sentences are cut in two

local ABBREVIATIONS = { mr = true, mrs = true, ms = true, dr = true, st = true, lt = true, capt = true, sgt = true, etc = true, vs = true }
-- Quotes and brackets that still belong to the sentence before them.
local CLOSERS = { "\"", "'", ")", "\226\128\157", "\226\128\153", "\194\187" }

-- Counts characters, not bytes, so accents and Cyrillic do not make lines shorter.
local function Length(text)
    local _, count = text:gsub("[^\128-\191]", "")
    return count
end
SD.Length = Length

local function StartsLowercase(text, position)
    return text:find("^%l", position)
        or text:find("^\195[\160-\191]", position)      -- accented Latin
        or text:find("^\208[\176-\191]", position)      -- Cyrillic
        or text:find("^\209[\128-\143]", position)
end

local function SkipClosers(text, last)
    local found = true
    while found do
        found = false
        for i = 1, #CLOSERS do
            local closer = CLOSERS[i]
            if text:sub(last + 1, last + #closer) == closer then
                last = last + #closer
                found = true
            end
        end
    end
    return last
end

local function EndsWithAbbreviation(text)
    local word = text:match("(%a+)%.$")
    return word and ((#word == 1 and word ~= "I") or ABBREVIATIONS[word:lower()])
end

-- Cuts at the comma or space closest to the middle, commas first, until every part is short enough.
local function AddCut(sentence, out)
    if Length(sentence) <= MAX_LENGTH then
        out[#out + 1] = sentence
        return
    end
    local middle, best, bestScore = #sentence / 2, nil, nil
    for position in sentence:gmatch("()%s") do
        local score = math.abs(position - middle)
        if not sentence:find("^[,;:%-]", position - 1) then
            score = score + #sentence / 4
        end
        if not best or score < bestScore then
            best, bestScore = position, score
        end
    end
    if not best then        -- one unbroken word: the label wraps it
        out[#out + 1] = sentence
        return
    end
    AddCut(sentence:sub(1, best - 1), out)
    AddCut(sentence:sub(best + 1), out)
end

local function AddSentences(paragraph, out)
    local sentences = {}
    local start, from = 1, 1
    while start <= #paragraph do
        local _, last = paragraph:find("[%.!%?]+", from)
        if not last then
            sentences[#sentences + 1] = paragraph:sub(start)
            break
        end
        last = SkipClosers(paragraph, last)
        local _, gap = paragraph:find("^%s+", last + 1)
        if last >= #paragraph then
            sentences[#sentences + 1] = paragraph:sub(start)
            break
        elseif gap and not StartsLowercase(paragraph, gap + 1) and not EndsWithAbbreviation(paragraph:sub(start, last)) then
            sentences[#sentences + 1] = paragraph:sub(start, last)
            start = gap + 1
        end
        from = (gap or last) + 1
    end

    local line
    for i = 1, #sentences do
        local joined = line and (line .. " " .. sentences[i])
        if joined and Length(joined) <= MERGE_LENGTH then
            line = joined
        else
            if line then AddCut(line, out) end
            line = sentences[i]
        end
    end
    if line then AddCut(line, out) end
end

-- A color that starts in one line and ends in a later one has to be closed and opened again.
local function CarryColors(lines)
    local open = ""
    for i = 1, #lines do
        local line = open .. lines[i]
        for tag in lines[i]:gmatch("|[cr]%x?%x?%x?%x?%x?%x?") do
            open = tag:sub(2, 2) == "c" and tag or ""
        end
        lines[i] = open ~= "" and line .. "|r" or line
    end
end

function SD.SplitLines(text)
    text = text:gsub("\r", ""):gsub("\226\128\166", "...")
    text = text:gsub("%s*(<[^<>]+>)%s*", "\n%1\n")          -- <stage directions> get their own line
    for _, stop in ipairs({ "\227\128\130", "\239\188\129", "\239\188\159" }) do    -- Japanese and Chinese . ! ?
        text = text:gsub(stop, stop .. "\n")
    end
    text = text:gsub("\n+(\227\128\141)", "%1\n")           -- and their closing quote

    local lines = {}
    for paragraph in text:gmatch("[^\n]+") do
        paragraph = paragraph:match("^%s*(.-)%s*$")
        if paragraph:sub(1, 1) == "<" then
            lines[#lines + 1] = paragraph
        elseif paragraph ~= "" then
            AddSentences(paragraph, lines)
        end
    end
    if text:find("|", 1, true) then CarryColors(lines) end
    return lines
end
