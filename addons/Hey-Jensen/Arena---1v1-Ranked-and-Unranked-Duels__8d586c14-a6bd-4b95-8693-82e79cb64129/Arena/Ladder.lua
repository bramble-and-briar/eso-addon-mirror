--[[
    Arena - Ladder

    Two leaderboards:
      * Official: downloaded from the Arena website by Arena Companion into
        Data/LeaderboardData.lua (ArenaAddon_GlobalLadder). The website works these ratings out
        itself, only from matches that BOTH players reported, so one player can't fake them.
      * Seen in game: built from what this client sees - every Arena lobby found while
        searching, every Arena application received while hosting, every opponent actually
        played. These ratings are reported by each player's own Arena addon.
]]

local A = ArenaAddon
local L = {}
A.Ladder = L

local MAX_PLAYERS = 1000
local FORGET_AFTER_DAYS = 90

function L.Init()
    L.Prune()
end

---------------------------------------------------------------------------
-- Seen in game
---------------------------------------------------------------------------

-- fields: rating, wins, losses, characterName (any may be missing)
function L.Observe(displayName, fields, source)
    if type(displayName) ~= "string" or displayName == "" or displayName == GetDisplayName() then
        return
    end
    fields = fields or {}
    local players = A.sv.players
    local p = players[displayName]
    if not p then
        p = { rating = A.Rating.START, wins = 0, losses = 0, played = 0 }
        players[displayName] = p
    end
    if fields.rating then
        p.rating = fields.rating
    end
    if fields.wins then
        p.wins = fields.wins
    end
    if fields.losses then
        p.losses = fields.losses
    end
    if fields.characterName and fields.characterName ~= "" then
        p.char = fields.characterName
    end
    if source == "match" then
        p.played = (p.played or 0) + 1
    end
    p.seen = GetTimeStamp()
end

function L.ObserveLobby(listings)
    for _, listing in ipairs(listings) do
        if not listing.isMine then
            L.Observe(listing.displayName, listing, "lobby")
        end
    end
end

function L.CountPlayers()
    local count = 0
    for _ in pairs(A.sv.players) do
        count = count + 1
    end
    return count
end

-- Forget players not seen for a long time (unless we played them) and cap the list size.
function L.Prune()
    local players = A.sv.players
    local cutoff = GetTimeStamp() - FORGET_AFTER_DAYS * 86400
    local names = {}
    for name, p in pairs(players) do
        if type(p) ~= "table" or ((p.seen or 0) < cutoff and (p.played or 0) == 0) then
            players[name] = nil
        else
            names[#names + 1] = name
        end
    end
    if #names > MAX_PLAYERS then
        table.sort(names, function(a, b)
            return (players[a].seen or 0) > (players[b].seen or 0)
        end)
        for i = MAX_PLAYERS + 1, #names do
            players[names[i]] = nil
        end
    end
end

---------------------------------------------------------------------------
-- Official ladder (Data/LeaderboardData.lua, written by Arena Companion)
---------------------------------------------------------------------------

-- This megaserver's part of the snapshot (or nil), and the whole snapshot (or nil).
local function Official()
    local g = ArenaAddon_GlobalLadder
    if type(g) ~= "table" then
        return nil, nil
    end
    local server = GetWorldName()
    if type(g.servers) == "table" then
        local s = g.servers[server]
        if type(s) == "table" and type(s.players) == "table" then
            return s, g
        end
        return nil, g
    end
    -- Older single-server layout
    if type(g.players) == "table" and (not g.server or g.server == "" or g.server == server) then
        return g, g
    end
    return nil, g
end

function L.HasOfficial()
    local s = Official()
    return s ~= nil and next(s.players) ~= nil
end

-- updated: when the website last changed this ladder; downloaded: when Arena Companion
-- last wrote the file (0 = never); site: the website's address; count: players listed.
function L.OfficialInfo()
    local s, g = Official()
    local count = 0
    if s then
        for _ in pairs(s.players) do
            count = count + 1
        end
    end
    return {
        updated = tonumber(s and s.updated) or tonumber(g and g.updated) or 0,
        downloaded = tonumber(g and g.downloaded) or 0,
        site = (g and type(g.site) == "string") and g.site or "",
        count = count,
    }
end

-- A player's official entry ({ rank, rating, wins, losses, ... }) or nil.
function L.OfficialEntry(displayName)
    local s = Official()
    local p = s and s.players[displayName]
    if type(p) ~= "table" then
        return nil
    end
    return p
end

-- "confirmed", "pending" or "disputed" for one of my matches; nil if the website hasn't seen it.
function L.MatchStatus(matchId)
    if not matchId then
        return nil
    end
    local s = Official()
    local mine = s and type(s.status) == "table" and s.status[GetDisplayName()]
    if type(mine) ~= "table" then
        return nil
    end
    return mine[matchId]
end

local function BuildOfficial()
    local rows = {}
    local s = Official()
    if not s then
        return rows
    end
    local me = GetDisplayName()
    for name, p in pairs(s.players) do
        if type(name) == "string" and type(p) == "table" then
            local rank = tonumber(p.rank)
            rows[#rows + 1] = {
                name = name,
                rank = (rank and rank > 0) and rank or nil,
                rating = tonumber(p.rating) or A.Rating.START,
                peak = tonumber(p.peak),
                wins = tonumber(p.wins) or 0,
                losses = tonumber(p.losses) or 0,
                unrankedWins = tonumber(p.uw) or 0,
                unrankedLosses = tonumber(p.ul) or 0,
                seen = tonumber(p.last) or 0,
                isMe = name == me,
                official = true,
            }
        end
    end
    -- Ranked players by rank, then players who have only played unranked matches.
    table.sort(rows, function(a, b)
        if a.rank and b.rank then
            return a.rank < b.rank
        elseif a.rank or b.rank then
            return a.rank ~= nil
        elseif a.rating ~= b.rating then
            return a.rating > b.rating
        end
        return a.name < b.name
    end)
    return rows
end

local function BuildSeen(filter)
    local sv = A.sv
    local me = GetDisplayName()
    local rows = {
        { name = me, rating = sv.rating, wins = sv.wins, losses = sv.losses, seen = GetTimeStamp(), isMe = true },
    }
    for name, p in pairs(sv.players) do
        if name ~= me and type(p) == "table" and (filter ~= "played" or (p.played or 0) > 0) then
            rows[#rows + 1] = {
                name = name,
                char = p.char,
                rating = p.rating or A.Rating.START,
                wins = p.wins or 0,
                losses = p.losses or 0,
                seen = p.seen or 0,
                played = p.played or 0,
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.rating ~= b.rating then
            return a.rating > b.rating
        end
        return a.name < b.name
    end)
    for i, row in ipairs(rows) do
        row.rank = i
    end
    return rows
end

-- filter: "official", "all" (everyone seen in game) or "played" (opponents only).
-- Returns fresh row tables, sorted, each with .rank (nil for unranked official entries).
function L.Build(filter)
    if filter == "official" then
        return BuildOfficial()
    end
    return BuildSeen(filter)
end
