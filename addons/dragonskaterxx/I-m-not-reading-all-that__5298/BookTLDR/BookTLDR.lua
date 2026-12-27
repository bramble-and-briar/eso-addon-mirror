-- Book TLDR: puts a short summary at the top of the books, notes and letters you read.
-- Display only: the book itself is not changed.
-- Data.lua is generated from source/tldr/*.txt by source/build.py.

local ADDON_NAME = "BookTLDR"
local TLDR = BookTLDR
local settings = { enabled = true }

local HEADING_ON_LIGHT_PAGES = "8C1C13"
local HEADING_ON_DARK_PAGES = "E8C56A"

local shownBookId, shownAt

-- Summaries are packed as "\nid=text\n", many books to a string, so there is no table entry per book.
function TLDR.Find(bookId)
    local pack = TLDR.packs[math.floor(bookId / TLDR.booksPerPack) + 1]
    if not pack then return end
    local _, keyEnd = pack:find("\n" .. bookId .. "=", 1, true)
    if not keyEnd then return end
    return pack:sub(keyEnd + 1, pack:find("\n", keyEnd + 1, true) - 1)
end

-- The heading must be readable on paper (dark ink) as well as on stone and metal (light ink).
local function HeadingColor(medium)
    local _, _, _, _, _, _, r, g, b = GetBookMediumFontInfo(medium, IsInGamepadPreferredMode())
    return (r + g + b) / 3 > 0.5 and HEADING_ON_DARK_PAGES or HEADING_ON_LIGHT_PAGES
end

-- The game asks for a book's picture right before it shows the book. That is the only place where the id
-- passes by for every way to open one: in the world, from the lore library, or from another addon.
local function RememberBookId()
    local original = GetLoreBookOverrideImageFromBookId
    GetLoreBookOverrideImageFromBookId = function(bookId, ...)
        shownBookId, shownAt = bookId, GetFrameTimeMilliseconds()
        return original(bookId, ...)
    end
end

local function AddSummaryToPages()
    local original = LORE_READER.SetupBook
    LORE_READER.SetupBook = function(self, title, body, medium, ...)
        -- An id from an earlier frame belongs to another book: letters and other addons' texts come without one.
        local bookId = shownAt == GetFrameTimeMilliseconds() and shownBookId
        shownBookId = nil
        local summary = settings.enabled and bookId and TLDR.Find(bookId)
        if summary then
            body = string.format("|c%sTL;DR|r\n%s\n\n* * *\n\n%s", HeadingColor(medium), summary, body)
        end
        return original(self, title, body, medium, ...)
    end
end

local function OnSlashCommand()
    settings.enabled = not settings.enabled
    d(settings.enabled and "Book TLDR: on." or "Book TLDR: off.")
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    settings = ZO_SavedVars:NewAccountWide("BookTLDR_SavedVariables", 1, nil, { enabled = true })
    RememberBookId()
    AddSummaryToPages()
    SLASH_COMMANDS["/tldr"] = OnSlashCommand
end)
