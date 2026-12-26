-- Asks the game's own guild finder which guilds have a trader. Only when the player types /scout finder: one search
-- for each kind of guild, each after the game's own wait. It holds only guilds that list themselves there.
TradeScout = TradeScout or {}
local TS = TradeScout
local Finder = {}
TS.Finder = Finder

local NAME = "TradeScoutFinder"
local TICK, ANSWER, BETWEEN, IN_ALL = 500, 30000, 5000, 600000
local KINDS = { "TRADING", "SOCIAL", "GROUP_PVE", "PVP", "QUESTING", "CRAFTING", "ROLEPLAYING" }
local run = nil

function Finder.Running() return run ~= nil end

local function Plain(s) return (string.gsub(TS.Clean(s), "[:]", " ")) end

---Put what was found in the queue, several guilds to a line.
local function Save()
    local now, line = GetTimeStamp(), nil
    local head = "F|" .. now .. "|" .. TS.Spots.HireEnds(now) .. "|"
    for _, pair in ipairs(run.found) do
        if line and #line + #pair + 1 > TS.MAX_LINE then
            TS.Queue(line)
            line = nil
        end
        line = line and line .. ";" .. pair or head .. pair
    end
    if line then TS.Queue(line) end
end

local function End(text)
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_FINDER_SEARCH_COMPLETE)
    if run then
        Save()
        local n = #run.found
        if n > 0 then text = string.format("%s The guild finder gave %d guild%s with a trader. Type /scout send.", text, n, n == 1 and "" or "s")
        else text = text .. string.format(" The guild finder named no trader (%d guilds looked at).", run.looked) end
    end
    run = nil
    SetGuildFinderHasTradersSearchFilter(false)
    TS.Show(text, 12)
    TS.Say(text)
end

local function Read()
    for i = 1, GuildFinderGetNumSearchResults() do
        local id = GuildFinderGetSearchResultGuildId(i)
        local key = tostring(id)
        if not run.seen[key] and DoesGuildDataHaveInitializedAttributes(id, GUILD_META_DATA_ATTRIBUTE_NAME, GUILD_META_DATA_ATTRIBUTE_KIOSK) then
            run.seen[key] = true
            run.looked = run.looked + 1
            local guild, where = Plain(GetGuildNameAttribute(id)), Plain(GetGuildKioskAttribute(id))
            if guild ~= "" and where ~= "" and #guild + #where < 400 then run.found[#run.found + 1] = guild .. ":" .. where end
        end
    end
end

local function Free()
    return SCENE_MANAGER:IsShowingBaseScene() and not SCENE_MANAGER:GetNextScene() and GetInteractionType() == INTERACTION_NONE
end

local function Step()
    local now = GetGameTimeMilliseconds()
    -- the game's own guild finder shares these filters, so it is left alone as soon as a menu opens
    if not Free() then return End("Stopped, because a menu or trader was opened.") end
    if now - run.began > IN_ALL then return End("Stopped after ten minutes.") end
    if run.id then
        if now - run.asked < ANSWER then return end
        run.id, run.mute = nil, run.mute + 1
        if run.mute == 2 then return End("The guild finder is not answering.") end
    end
    if now < run.next or GuildFinderIsSearchOnCooldown() or not TS.MayAsk() then return end
    run.at = run.at + 1
    local kind = KINDS[run.at]
    if not kind then return End("Done.") end
    SetGuildFinderHasTradersSearchFilter(true)
    SetGuildFinderChampionPointsFilterValues(0, ZO_GuildFinder_Manager.GetMaxCPAllowedForInput())
    SetGuildFinderFocusSearchFilter(_G["GUILD_FOCUS_ATTRIBUTE_VALUE_" .. kind])
    TS.Asked("the guild finder")
    run.id, run.asked = GuildFinderRequestSearch(), now
    if not run.id then
        run.at, run.next, run.refused = run.at - 1, now + ANSWER, run.refused + 1
        if run.refused == 3 then return End("The game turned the search down.") end
    end
    TS.Show(string.format("Asking the guild finder, %d of %d. You can keep walking, but don't open a menu.", run.at, #KINDS))
end

function Finder.Start()
    if run then return End("Stopped.") end
    if not Free() then return TS.Say("Close every menu first, then type /scout finder again.") end
    local now = GetGameTimeMilliseconds()
    run = { at = 0, next = now, began = now, asked = now, mute = 0, refused = 0, looked = 0, seen = {}, found = {} }
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_FINDER_SEARCH_COMPLETE, TS.Guard(function(_, id)
        if not run or id ~= run.id then return end
        run.id, run.mute, run.next = nil, 0, GetGameTimeMilliseconds() + BETWEEN
        Read()
    end))
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, TS.Guard(function()
        local ok, err = pcall(Step)
        if not ok then
            EVENT_MANAGER:UnregisterForUpdate(NAME)
            EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_FINDER_SEARCH_COMPLETE)
            run = nil
            error(err, 0)
        end
    end))
end
