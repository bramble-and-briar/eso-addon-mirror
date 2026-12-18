--[[
    Arena - 1v1 ranked and unranked duels, queued from the Group menu.

    How it works
      * Matchmaking uses the game's own Group Finder as a lobby. A queued player either
        hosts a 2-player Custom listing or applies to someone else's listing. The listing
        description and the application note carry a small tag with the player's rating,
        so both sides can pick a fair opponent without any server of our own.
      * Once the two players are grouped, the match is played with the game's duel
        system: the joiner travels to the host, the host challenges, and both clients
        read the same duel results.
      * Ranked matches are best of 3 and move an Elo rating. Unranked matches are best of 1.

    Files
      Core.lua        namespace, saved variables, helpers, start-up, slash commands
      Protocol.lua    the "[AR1:...]" tag carried by listings and applications
      Sync.lua        optional authenticated sync for the official website ladder
      Rating.lua      Elo maths and tiers
      Ladder.lua      leaderboard built from players seen in the queue and in matches
      Matchmaker.lua  queueing through the Group Finder
      Match.lua       the match itself (travel, duels, rounds, results)
      UI.lua          the Arena page in the Group menu and the floating HUD
]]

ArenaAddon = ArenaAddon or {}
local A = ArenaAddon

A.name = "Arena"
A.version = "0.3.0"

-- Matchmaking protocol. Bump PROTOCOL only if the tag format changes incompatibly.
A.PROTOCOL = 1
A.TAG = "AR" .. A.PROTOCOL
A.SEARCH_STRING = "Arena"

A.MODE_RANKED = "R"
A.MODE_UNRANKED = "U"
A.MODES = {
    R = { key = "R", name = "Ranked", firstTo = 2, format = "Best of 3" },
    U = { key = "U", name = "Unranked", firstTo = 1, format = "Best of 1" },
}

-- Colours as hex (chat text); controls convert them with A.HexToRGB.
A.C = {
    title = "FFDB8C",
    gold = "FFD24D",
    edge = "B87D2E",
    text = "E8E1D0",
    muted = "9A927F",
    win = "7BE07B",
    loss = "F0675A",
    info = "8FC7FF",
}

A.defaults = {
    rating = 1500,
    peak = 1500,
    wins = 0,
    losses = 0,
    streak = 0,
    unrankedWins = 0,
    unrankedLosses = 0,
    roundsWon = 0,
    roundsLost = 0,
    history = {},
    players = {},
    -- Sync (optional, see Sync.lua): the identity this client signs results with,
    -- and the queue of records waiting for Arena Companion to upload. Gameplay
    -- never depends on either.
    identity = nil,
    outbox = {},
    outboxSeq = 0,
    settings = {
        autoTravel = true,
        autoAcceptDuel = true,
        autoChallenge = true,
        autoLeaveGroup = true,
        showHud = true,
        announcements = true,
        sounds = true,
        hudLocked = false,
    },
    debug = false,
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

function A.HexToRGB(hex)
    hex = hex or "FFFFFF"
    local r = tonumber(string.sub(hex, 1, 2), 16) or 255
    local g = tonumber(string.sub(hex, 3, 4), 16) or 255
    local b = tonumber(string.sub(hex, 5, 6), 16) or 255
    return r / 255, g / 255, b / 255
end

function A.Colorize(hex, text)
    return "|c" .. hex .. tostring(text) .. "|r"
end

function A.Print(message)
    d("|c" .. A.C.title .. "[Arena]|r " .. tostring(message))
end

function A.Debug(message)
    if A.sv and A.sv.debug then
        d("|c" .. A.C.muted .. "[Arena debug] " .. tostring(message) .. "|r")
    end
end

-- Red alert text in the top right corner, plus a chat line.
function A.Alert(message)
    if ZO_Alert and A.sv and A.sv.settings.sounds then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, message)
    elseif ZO_Alert then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, message)
    end
    A.Print(message)
end

function A.PlaySound(sound)
    if sound and A.sv and A.sv.settings.sounds then
        PlaySound(sound)
    end
end

-- Big center-screen message, falling back to chat if the announcement system refuses.
function A.Announce(title, subtitle, sound)
    local settings = A.sv and A.sv.settings
    local useSound = settings and settings.sounds and sound or nil
    if settings and settings.announcements then
        local ok = pcall(function()
            local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, useSound)
            params:SetText(title, subtitle)
            if CENTER_SCREEN_ANNOUNCE_TYPE_DISPLAY_ANNOUNCEMENT then
                params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_DISPLAY_ANNOUNCEMENT)
            end
            params:MarkShowImmediately()
            CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
        end)
        if ok then
            return
        end
    end
    if subtitle and subtitle ~= "" then
        A.Print(title .. " - " .. subtitle)
    else
        A.Print(title)
    end
    A.PlaySound(useSound)
end

function A.ModeName(mode)
    local m = A.MODES[mode]
    return m and m.name or "?"
end

-- 75 -> "1:15"
function A.FormatClock(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- unix time -> "just now", "5m ago", "3h ago", "2d ago"
function A.FormatAgo(timestamp)
    if not timestamp or timestamp <= 0 then
        return "-"
    end
    local delta = GetTimeStamp() - timestamp
    if delta < 60 then
        return "just now"
    elseif delta < 3600 then
        return math.floor(delta / 60) .. "m ago"
    elseif delta < 86400 then
        return math.floor(delta / 3600) .. "h ago"
    end
    return math.floor(delta / 86400) .. "d ago"
end

function A.CleanName(name)
    if not name or name == "" then
        return ""
    end
    return zo_strformat("<<1>>", name)
end

-- Plain byte-by-byte "a < b". Lua's own string "<" follows the system locale, which could
-- order names differently on two players' PCs; anything both clients must agree on uses this.
function A.ByteLess(a, b)
    local length = math.min(#a, #b)
    for i = 1, length do
        local x, y = string.byte(a, i), string.byte(b, i)
        if x ~= y then
            return x < y
        end
    end
    return #a < #b
end

function A.WinRate(wins, losses)
    local games = (wins or 0) + (losses or 0)
    if games == 0 then
        return "-"
    end
    return string.format("%d%%", math.floor(100 * wins / games + 0.5))
end

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------

function A.LeaveAll()
    if A.Match.IsActive() then
        A.Match.Forfeit()
    elseif A.MM.IsQueued() then
        A.MM.StopQueue()
    else
        A.Print("You're not in an Arena queue or match.")
    end
end

function A.PrintStatus()
    local sv = A.sv
    local tier, tierHex = A.Rating.Tier(sv.rating, sv.wins + sv.losses)
    A.Print(string.format("Rating %d (%s) - ranked %d-%d, unranked %d-%d, peak %d.",
        sv.rating, A.Colorize(tierHex, tier), sv.wins, sv.losses, sv.unrankedWins, sv.unrankedLosses, sv.peak))
    if A.Match.IsActive() then
        local m = A.Match.m
        A.Print(string.format("In a %s match vs %s, score %d-%d. %s",
            A.ModeName(m.mode), m.opponent.displayName, m.myScore, m.oppScore, A.Match.StatusText()))
    elseif A.MM.IsQueued() then
        A.Print(string.format("In the %s queue for %s. %s",
            A.ModeName(A.MM.mode), A.FormatClock(A.MM.QueueTime()), A.MM.StatusText()))
    else
        A.Print("Not queued. Type /arena ranked or /arena unranked to queue.")
    end
end

function A.PrintHelp()
    A.Print("Commands:")
    d("  /arena - open the Arena page in the Group menu")
    d("  /arena ranked | unranked - join a queue")
    d("  /arena leave - leave the queue, or forfeit the current match")
    d("  /arena status - your rating and what Arena is doing")
    d("  /arena travel | duel - travel to / challenge your opponent")
    d("  /arena hud - show or hide the HUD")
    d("  /arena sync - sync identity and outbox status (informational only)")
    d("  /arena demo - preview the HUD and announcements (nothing is recorded)")
    d("  /arena debug - toggle debug messages")
    d("  /arena resetstats - wipe your rating and match history")
end

local resetArmedUntil = 0

function A.ResetStats(confirmed)
    if A.Match.IsActive() or A.MM.IsQueued() then
        A.Print("Leave the queue or finish your match before resetting.")
        return
    end
    local now = GetGameTimeMilliseconds() / 1000
    if not confirmed and now > resetArmedUntil then
        resetArmedUntil = now + 15
        A.Print("This wipes your rating, record and match history. Type /arena resetstats again within 15 seconds to confirm.")
        return
    end
    resetArmedUntil = 0
    local sv = A.sv
    sv.rating, sv.peak = A.Rating.START, A.Rating.START
    sv.wins, sv.losses, sv.streak = 0, 0, 0
    sv.unrankedWins, sv.unrankedLosses = 0, 0
    sv.roundsWon, sv.roundsLost = 0, 0
    sv.history = {}
    -- Deliberately NOT wiped: sv.identity and sv.outbox. The identity is this
    -- client's sync key (resetting it would orphan every result it signed), and
    -- the outbox may hold match records the companion has not uploaded yet.
    A.Print("Your Arena stats were reset.")
    A.UI.Refresh()
end

function A.SlashCommand(text)
    local args = {}
    for word in string.gmatch(string.lower(text or ""), "%S+") do
        args[#args + 1] = word
    end
    local cmd = args[1] or ""
    if cmd == "q" or cmd == "queue" then
        cmd = args[2] or ""
    end

    if cmd == "" or cmd == "show" or cmd == "open" then
        A.UI.ShowPanel()
    elseif cmd == "ranked" or cmd == "r" then
        A.MM.StartQueue(A.MODE_RANKED)
    elseif cmd == "unranked" or cmd == "u" or cmd == "casual" then
        A.MM.StartQueue(A.MODE_UNRANKED)
    elseif cmd == "leave" or cmd == "stop" or cmd == "cancel" or cmd == "forfeit" then
        A.LeaveAll()
    elseif cmd == "status" then
        A.PrintStatus()
    elseif cmd == "sync" then
        if A.Sync then
            A.Sync.PrintStatus()
        else
            A.Print("Sync is not loaded.")
        end
    elseif cmd == "travel" then
        A.Match.TravelToOpponent(false)
    elseif cmd == "duel" or cmd == "challenge" then
        A.Match.ChallengeNow()
    elseif cmd == "hud" then
        A.sv.settings.showHud = not A.sv.settings.showHud
        A.Print(A.sv.settings.showHud and "HUD shown." or "HUD hidden.")
        A.UI.OnSettingChanged("showHud")
    elseif cmd == "demo" then
        A.UI.RunDemo()
    elseif cmd == "debug" then
        A.sv.debug = not A.sv.debug
        A.Print(A.sv.debug and "Debug messages on." or "Debug messages off.")
        A.UI.Refresh()
    elseif cmd == "resetstats" then
        A.ResetStats(args[2] == "confirm")
    else
        A.PrintHelp()
    end
end

---------------------------------------------------------------------------
-- Start-up
---------------------------------------------------------------------------

local function OnPlayerActivated(_, initial)
    if A.activated then
        A.MM.OnZoneChanged()
        A.Match.OnZoneChanged()
        return
    end
    A.activated = true
    -- Group and Group Finder data need a moment after a load screen.
    zo_callLater(function()
        A.UI.EnsureCategory()
        A.Match.ResumeAfterReload()
        A.MM.ResumeAfterReload()
        A.UI.Refresh()
    end, 2000)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= A.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)

    -- Account-wide, kept separately per megaserver (NA / EU / PTS).
    A.sv = ZO_SavedVars:NewAccountWide("ArenaSV", 1, nil, A.defaults, GetWorldName())
    A.sv.addonVersion = A.version   -- read by Arena Companion when it uploads results

    A.Ladder.Init()
    -- Sync is optional: a failure here must never stop the addon starting.
    if A.Sync then
        local ok, err = pcall(A.Sync.Init)
        if not ok then
            A.Debug("Sync init failed: " .. tostring(err))
        end
    end
    A.UI.Init()
    A.MM.Init()
    A.Match.Init()

    SLASH_COMMANDS["/arena"] = A.SlashCommand
    EVENT_MANAGER:RegisterForEvent(A.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
