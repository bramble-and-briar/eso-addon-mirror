-- Optional signature at the end of a note: "[@Name 01-31 x7k2]".
-- The last part is a check code over the note text, the member, the editor and the date. When
-- someone without the addon edits the text and leaves the tag, the code no longer matches and
-- the tag is ignored. It catches stale tags. It is not proof against deliberate forgery.
local NF = Notefinder

local MAX_NOTE_BYTES = 254 -- the game's own edit box limit
local CODE_CHARS = "0123456789abcdefghijklmnopqrstuvwxyz"
local TAG_PATTERN = "^(.-)%s*%[([^%[%]]+) (%d%d%-%d%d) (%w%w%w%w)%]%s*$"

local function CheckCode(body, member, editor, date)
    local hash = 7
    local text = table.concat({ zo_strlower(member), editor, date, body }, "\n")
    for i = 1, #text do
        hash = (hash * 31 + text:byte(i)) % 1679616 -- 36 ^ 4
    end
    local code = ""
    for _ = 1, 4 do
        local digit = hash % 36
        code = CODE_CHARS:sub(digit + 1, digit + 1) .. code
        hash = (hash - digit) / 36
    end
    return code
end

local function StripTag(note)
    return NF.Trim(note:match(TAG_PATTERN) or note)
end

-- Returns the editor named by a valid tag, or nil.
function NF.ReadTag(note, member)
    local body, editor, date, code = note:match(TAG_PATTERN)
    if body and CheckCode(NF.Trim(body), member, editor, date) == code then
        return editor
    end
end

-- Returns the text to send, and true when the tag had to be left out for lack of room.
function NF.AddTag(newNote, oldNote, member)
    newNote = NF.Normalize(newNote)
    local body = StripTag(newNote)
    if body == StripTag(NF.Normalize(oldNote)) then
        return newNote -- confirmed without a change: do not re-sign someone else's text
    elseif body == "" then
        return "" -- clearing a note leaves it empty
    end
    local editor, date = GetDisplayName(), NF.FormatTime(GetTimeStamp()):sub(6)
    local tagged = string.format("%s [%s %s %s]", body, editor, date, CheckCode(body, member, editor, date))
    if #tagged > MAX_NOTE_BYTES then
        return body, true
    end
    return tagged
end
