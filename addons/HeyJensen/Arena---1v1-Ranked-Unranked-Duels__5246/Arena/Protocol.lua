--[[
    Arena - Protocol

    Arena players find each other through ordinary Group Finder listings. What makes a
    listing an Arena lobby is a tag at the end of its description, and an Arena
    application carries the same tag as its note:

        [AR1:R:1512:12:3:1765900000]
         |   | |    |  | |
         |   | |    |  | +-- when the player joined the queue (unix seconds)
         |   | |    |  +---- ranked losses
         |   | |    +------- ranked wins
         |   | +------------ ranked rating
         |   +-------------- mode: R = ranked, U = unranked
         +------------------ protocol version

    The "|" character is never used in the tag itself: the game treats it as text markup.
    Newer versions may append extra ":fields" before the "]"; older readers ignore them.
]]

local A = ArenaAddon
local P = {}
A.Protocol = P

local PATTERN = "%[AR(%d+):([RU]):(%d+):(%d+):(%d+):(%d+)[^%]]*%]"

P.TITLES = {
    R = { "Arena 1v1 Ranked", "Arena Ranked Duel", "Arena Ranked" },
    U = { "Arena 1v1 Unranked", "Arena Casual Duel", "Arena Casual" },
}

function P.Encode(mode, rating, wins, losses, queuedAt)
    return string.format("[%s:%s:%d:%d:%d:%d]",
        A.TAG,
        mode,
        math.max(0, math.floor((rating or 0) + 0.5)),
        math.max(0, math.floor(wins or 0)),
        math.max(0, math.floor(losses or 0)),
        math.max(0, math.floor(queuedAt or 0)))
end

-- Our own tag for the current queue.
function P.MyTag(mode, queuedAt)
    local sv = A.sv
    return P.Encode(mode, sv.rating, sv.wins, sv.losses, queuedAt)
end

-- Returns a table, or nil when the text carries no Arena tag.
function P.Decode(text)
    if type(text) ~= "string" or text == "" then
        return nil
    end
    local version, mode, rating, wins, losses, queuedAt = string.match(text, PATTERN)
    if not version then
        return nil
    end
    version = tonumber(version)
    if not version or version < 1 then
        return nil
    end
    return {
        version = version,
        mode = mode,
        rating = tonumber(rating) or 1500,
        wins = tonumber(wins) or 0,
        losses = tonumber(losses) or 0,
        queuedAt = tonumber(queuedAt) or 0,
    }
end

-- The id both players' Arenas give the same match, so the website can pair their two reports.
-- Each side knows both names and both queue times (its own, and the other's from the tag).
-- Example: "@alice:1765900000/@bob:1765900042"
function P.MatchId(nameA, queuedA, nameB, queuedB)
    queuedA, queuedB = tonumber(queuedA) or 0, tonumber(queuedB) or 0
    if type(nameA) ~= "string" or type(nameB) ~= "string" or nameA == "" or nameB == ""
        or queuedA <= 0 or queuedB <= 0 then
        return nil
    end
    local a = string.format("%s:%d", string.lower(nameA), queuedA)
    local b = string.format("%s:%d", string.lower(nameB), queuedB)
    if A.ByteLess(b, a) then
        a, b = b, a
    end
    return a .. "/" .. b
end

-- First title in the list that passes the game's title rules.
function P.PickTitle(mode)
    local titles = P.TITLES[mode] or P.TITLES.U
    for _, title in ipairs(titles) do
        local violations = { IsValidGroupFinderListingTitle(title) }
        if #violations == 0 then
            return title
        end
    end
    return titles[#titles]
end

function P.Description(mode, tag)
    local m = A.MODES[mode]
    local text = string.format("1v1 %s duel, %s. Needs the Arena addon. %s",
        string.lower(m.name), string.lower(m.format), tag)
    local maxLength = GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH or 300
    if string.len(text) > maxLength then
        text = tag
    end
    return text
end
