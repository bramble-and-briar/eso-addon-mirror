-- Low INT Dialog: swaps the text of your replies in NPC conversations.
-- Only the label changes. The option index, type and cost go through untouched.
-- Data.lua is generated from source/*.txt by source/build.py.

local ADDON_NAME = "LowIntDialog"
local LID = LowIntDialog
local settings = { enabled = true }

-- Must stay identical to line_hash() in source/build.py.
local function Hash(text)
    local h = 0
    for i = 1, #text do
        h = (h * 263 + text:byte(i)) % 4294967291
    end
    return h
end

-- "a~b~c" holds several versions. The NPC's name picks one, so each NPC always gets the same version.
local function PickVariant(packed, text)
    local _, separators = packed:gsub("~", "")
    if separators == 0 then return packed end
    local skip = Hash((GetUnitName("interact") or "") .. text) % (separators + 1)
    for variant in packed:gmatch("[^~]+") do
        if skip == 0 then return variant end
        skip = skip - 1
    end
    return packed
end

-- How picky a template is about what it catches (build.py decides): "Are you <<1>>?" must not catch "Are you ready?".
local ANYTHING, THING = 0, 1    -- 2 = names only
local STARTS_A_THING = { the = true, a = true, an = true, this = true, that = true, these = true, those = true,
    your = true, my = true, our = true, his = true, their = true, its = true }

-- False when a template swallowed more than a name, which would leave half the line in normal English.
local function IsName(captured, mode)
    if captured:find(". ", 1, true) or captured:find(", and ", 1, true) or captured:find("%f[%w]I%f[%W]") then return false end
    if mode == ANYTHING then return true end
    if captured:find(" and %l") then return false end    -- "find Renmus and see if..."
    return not captured:find("^%l") or (mode == THING and STARTS_A_THING[captured:match("^%l+")] == true)
end

local function Translate(text)
    if not settings.enabled or type(text) ~= "string" or text == "" then return text end

    -- Lines are packed as "\nkey=rewrite\n" inside a few big strings, so there is no table per line.
    local h = Hash(text)
    local bucket = LID.buckets[h % #LID.buckets + 1]
    local key = string.format("\n%04x%04x=", math.floor(h / 65536), h % 65536)
    local _, keyEnd = bucket:find(key, 1, true)
    if keyEnd then
        return PickVariant(bucket:sub(keyEnd + 1, bucket:find("\n", keyEnd + 1, true) - 1), text)
    end

    -- Lines with a name filled in by the game: pattern, rewrite, mode, pattern, rewrite, mode...
    local templates = LID.templates
    for i = 1, #templates, 3 do
        local first, second = text:match(templates[i])
        if first and IsName(first, templates[i + 2]) and (not second or IsName(second, templates[i + 2])) then
            return (text:gsub(templates[i], (PickVariant(templates[i + 1], text))))
        end
    end
    return text
end
LID.Translate = Translate

local function Wrap(interaction)
    if not interaction then return end
    local original = interaction.PopulateChatterOption
    interaction.PopulateChatterOption = function(self, controlID, optionIndex, optionText, ...)
        return original(self, controlID, optionIndex, Translate(optionText), ...)
    end
end

local function OnSlashCommand(argument)
    argument = argument:lower()
    if argument == "on" then
        settings.enabled = true
    elseif argument == "off" then
        settings.enabled = false
    else
        settings.enabled = not settings.enabled
    end
    d(settings.enabled and "Low INT Dialog: on. Me talk good now." or "Low INT Dialog: off. Your vocabulary has been restored.")
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    -- Saved per character, so only your dumb one is dumb.
    settings = ZO_SavedVars:NewCharacterIdSettings("LowIntDialog_SavedVariables", 1, nil, { enabled = true })
    Wrap(INTERACTION)
    Wrap(GAMEPAD_INTERACTION)
    SLASH_COMMANDS["/lowint"] = OnSlashCommand
end)
