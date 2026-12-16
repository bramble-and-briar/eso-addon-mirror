--[[
    Shared utilities: key normalization, composing bilingual names, string
    handling (including UTF-8) without applying Lua patterns to user data.
]]

local RuESO = RuESO
local MODE = RuESO.MODE

local Util = {}
RuESO.Util = Util

local string_find = string.find
local string_sub = string.sub
local string_byte = string.byte
local string_format = string.format

-- Normalized lookup key: grammatical markers (^m, ^f, etc.) removed,
-- lowercase. Returns nil for empty values.
function Util.Key(text)
    if text == nil or text == "" then
        return nil
    end
    return ZO_CachedStrFormat("<<z:1>>", text)
end

-- Same key without the game's string cache: for one-off bulk work (the
-- database dump), where caching every name would only hold memory.
function Util.KeyUncached(text)
    if text == nil or text == "" then
        return nil
    end
    return zo_strformat("<<z:1>>", text)
end

-- String formatted for display (markers removed).
function Util.Display(text, formatter)
    if text == nil or text == "" then
        return text
    end
    return ZO_CachedStrFormat(formatter, text)
end

-- Join templates: the first argument is the primary name, the second one is secondary.
Util.STYLE = {
    PAREN = "%s (%s)",
    NEWLINE = "%s\n%s",
    DIM = "%s\n|ca99e83%s|r",
}

-- Builds the final name according to the display mode.
--   mode  - one of RuESO.MODE;
--   ru    - Russian (already formatted) name;
--   en    - English name or nil;
--   style - template from Util.STYLE (PAREN by default).
function Util.Compose(mode, ru, en, style)
    if en == nil or en == "" or mode == MODE.RU or mode == nil then
        return ru
    end
    if mode == MODE.EN or ru == nil or ru == "" then
        return en
    end
    if ru == en then
        return ru
    end
    if mode == MODE.ENRU then
        return string_format(style or Util.STYLE.PAREN, en, ru)
    end
    return string_format(style or Util.STYLE.PAREN, ru, en)
end

-- Whether translation is enabled for an option value (mode string or checkbox).
function Util.IsEnabled(value)
    if type(value) == "boolean" then
        return value
    end
    return value ~= nil and value ~= MODE.RU
end

function Util.StartsWith(text, prefix)
    return prefix ~= "" and string_sub(text, 1, #prefix) == prefix
end

-- Substring search without interpreting special characters.
function Util.Contains(text, what)
    return string_find(text, what, 1, true)
end

-- Replaces all occurrences of a substring without interpreting special characters.
function Util.PlainReplace(text, what, with)
    if text == nil or what == nil or what == "" then
        return text
    end
    local result = {}
    local position = 1
    while true do
        local startIndex, endIndex = string_find(text, what, position, true)
        if not startIndex then
            break
        end
        result[#result + 1] = string_sub(text, position, startIndex - 1)
        result[#result + 1] = with
        position = endIndex + 1
    end
    if position == 1 then
        return text
    end
    result[#result + 1] = string_sub(text, position)
    return table.concat(result)
end

-- Adjective stem: the name without its two-letter gender ending
-- (e.g. "steel" adjectives in masculine and feminine forms share one stem).
-- Must be applied identically when dumping and when looking up.
function Util.Stem(text)
    -- Drops the last two UTF-8 characters.
    local index = #text
    for _ = 1, 2 do
        if index <= 0 then
            break
        end
        -- Skip continuation bytes (10xxxxxx), then the lead byte itself.
        local byte = string_byte(text, index)
        while index > 1 and byte >= 0x80 and byte < 0xC0 do
            index = index - 1
            byte = string_byte(text, index)
        end
        index = index - 1
    end
    return string_sub(text, 1, index)
end

-- Substitutes ready-made text for argument index in an ESO format string
-- ("<<1>>", "<<t:1>>", "<<C:1>>", etc.).
function Util.InjectArgument(formatString, index, literal)
    local escaped = literal:gsub("%%", "%%%%")
    local result = formatString:gsub("<<[%a,]*:?" .. index .. ">>", escaped)
    return result
end

-- Small three-level cache (e.g. mode -> style -> name). Lookups allocate
-- nothing; the whole cache is dropped once it reaches its size limit.
local Memo = {}
Memo.__index = Memo

function Util.NewMemo(limit)
    return setmetatable({ store = {}, size = 0, limit = limit or 2000 }, Memo)
end

function Memo:Get(key1, key2, key3)
    local level = self.store[key1]
    level = level and level[key2]
    return level and level[key3]
end

function Memo:Set(key1, key2, key3, value)
    if self.size >= self.limit then
        self:Clear()
    end
    local level1 = self.store[key1]
    if not level1 then
        level1 = {}
        self.store[key1] = level1
    end
    local level2 = level1[key2]
    if not level2 then
        level2 = {}
        level1[key2] = level2
    end
    level2[key3] = value
    self.size = self.size + 1
    return value
end

function Memo:Clear()
    self.store = {}
    self.size = 0
end

-- Builds an item link from an id (and optional extra fields given as
-- an "id:subtype:level" string).
local ITEM_LINK_TAIL = ":0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
local ITEM_LINK_FULL_TAIL = ":0:0" .. ITEM_LINK_TAIL

function Util.ItemLink(itemId)
    return "|H1:item:" .. itemId .. ITEM_LINK_FULL_TAIL
end

function Util.ItemLinkFromSpec(spec)
    return "|H1:item:" .. spec .. ITEM_LINK_TAIL
end

-- Item link with the given enchantment subtype (used for affixes).
function Util.ItemLinkWithEnchant(itemId, enchantId)
    return string_format("|H1:item:%d:0:0:%d:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId, enchantId)
end
