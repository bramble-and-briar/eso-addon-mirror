local ACUR = AntiquityCurator

-- Decisions about a lead that need no game API: what kind of reward it is, how
-- urgent it is, and whether a filter keeps it. Model.lua reads the game and
-- hands plain values to these, so they can be tested outside the client.
local Classify = {}
ACUR.Classify = Classify

--------------------------------------------------------------------------------
-- Reward kind
--------------------------------------------------------------------------------

-- `reward` is what Model.DescribeReward made of a reward id:
--   { source = "item" | "collectible" | "currency" | "list" | "none",
--     itemKind = "furnishing" | "treasure" | "gear" | "motif" | "recipe" | "other",  -- items only
--     mythic = true/false }                                      -- items only
function Classify.RewardKind(reward)
    if not reward or reward.source == "none" then
        return ACUR.REWARD_NONE
    end
    if reward.source == "collectible" then
        return ACUR.REWARD_COLLECTIBLE
    end
    if reward.source == "currency" then
        return ACUR.REWARD_CURRENCY
    end
    if reward.source == "item" then
        if reward.mythic then return ACUR.REWARD_MYTHIC end
        if reward.itemKind == "furnishing" then return ACUR.REWARD_FURNISHING end
        if reward.itemKind == "treasure" then return ACUR.REWARD_TREASURE end
        if reward.itemKind == "gear" then return ACUR.REWARD_GEAR end
        if reward.itemKind == "motif" then return ACUR.REWARD_MOTIF end
        if reward.itemKind == "recipe" then return ACUR.REWARD_RECIPE end
    end
    return ACUR.REWARD_OTHER
end

-- Sorting the reward column groups like with like, most sought-after first.
local REWARD_ORDER = {
    [ACUR.REWARD_MYTHIC]      = 1,
    [ACUR.REWARD_COLLECTIBLE] = 2,
    [ACUR.REWARD_FURNISHING]  = 3,
    [ACUR.REWARD_MOTIF]       = 4,
    [ACUR.REWARD_RECIPE]      = 5,
    [ACUR.REWARD_GEAR]        = 6,
    [ACUR.REWARD_TREASURE]    = 7,
    [ACUR.REWARD_CURRENCY]    = 8,
    [ACUR.REWARD_OTHER]       = 9,
    [ACUR.REWARD_NONE]        = 10,
}

function Classify.RewardOrder(kind)
    return REWARD_ORDER[kind] or REWARD_ORDER[ACUR.REWARD_OTHER]
end

--------------------------------------------------------------------------------
-- Text
--------------------------------------------------------------------------------

-- The game's German and Chinese countdowns leave doubled and trailing spaces
-- where a unit is zero: "33 Tage  12 h   ". Some are no-break spaces, which
-- are the two bytes 194 160.
function Classify.TidySpaces(text)
    return (text:gsub("\194\160", " "):gsub(" +", " "):gsub("^ ", ""):gsub(" $", ""))
end

--------------------------------------------------------------------------------
-- Sort keys
--------------------------------------------------------------------------------

-- For ZO_TableOrderingFunction. On a tie it moves to the key's tiebreaker
-- with a Lua tail call, so a loop of tiebreakers (a -> b -> a) never errors:
-- it spins forever and freezes the game. Every chain must end on a key with
-- no tiebreaker, and that last key must be unique per entry.
--
-- Chains: any column -> expiresAt -> name -> antiquityId (unique, stops).
Classify.SORT_KEYS = {
    zoneName     = { tiebreaker = "expiresAt" },
    rewardOrder  = { tiebreaker = "expiresAt", isNumeric = true },
    numRecovered = { tiebreaker = "expiresAt", isNumeric = true },
    expiresAt    = { tiebreaker = "name", isNumeric = true },
    name         = { tiebreaker = "antiquityId" },
    antiquityId  = { isNumeric = true },
}

--------------------------------------------------------------------------------
-- Codex progress
--------------------------------------------------------------------------------

function Classify.CodexProgress(numRecovered, numEntries)
    if numRecovered == 0 then
        return ACUR.CODEX_NEW
    end
    if not numEntries or numEntries == 0 then
        return ACUR.CODEX_NONE
    end
    if numRecovered >= numEntries then
        return ACUR.CODEX_COMPLETE
    end
    return ACUR.CODEX_PARTIAL
end

--------------------------------------------------------------------------------
-- Urgency
--------------------------------------------------------------------------------

-- When a lead runs out, from GetAntiquityLeadTimeRemainingSeconds read at
-- `now`. The game returns 0 for a lead that never expires and hides its expiry
-- line then (antiquityjournal_keyboard.lua, antiquitymanager.lua), so 0 or less
-- means never: expiresAt is math.huge, which sorts after every real time
-- ascending and leaves math.huge - now infinite, so Urgency says OK.
-- Returns expiresAt, noExpiry.
function Classify.ExpiresAt(now, secondsRemaining)
    if not secondsRemaining or secondsRemaining <= 0 then
        return math.huge, true
    end
    return now + secondsRemaining, false
end

-- `secondsLeft` is expiresAt - now: 0 or less once a lead with a real expiry
-- time has run out while the list is open, infinite for one that never expires.
function Classify.Urgency(secondsLeft, urgentDays, soonDays)
    if not secondsLeft or secondsLeft <= 0 then
        return ACUR.URGENCY_EXPIRED
    end
    if secondsLeft <= urgentDays * ACUR.DAY then
        return ACUR.URGENCY_URGENT
    end
    if secondsLeft <= soonDays * ACUR.DAY then
        return ACUR.URGENCY_SOON
    end
    return ACUR.URGENCY_OK
end

--------------------------------------------------------------------------------
-- Filters
--------------------------------------------------------------------------------

-- An antiquity with zone 0 can be scryed anywhere, so it is in every zone.
function Classify.IsInZone(entry, zoneId)
    return entry.zoneId == 0 or entry.zoneId == zoneId
end

-- `context` = { zoneId = current zone, soonDays = n, now = timestamp }
function Classify.PassesFilter(entry, filterId, context)
    if filterId == ACUR.FILTER_CURRENT_ZONE then
        return Classify.IsInZone(entry, context.zoneId)
    elseif filterId == ACUR.FILTER_EXPIRING then
        return (entry.expiresAt - context.now) <= context.soonDays * ACUR.DAY
    elseif filterId == ACUR.FILTER_FURNISHING then
        return entry.rewardKind == ACUR.REWARD_FURNISHING
    elseif filterId == ACUR.FILTER_TREASURE then
        return entry.rewardKind == ACUR.REWARD_TREASURE
    elseif filterId == ACUR.FILTER_MOTIFS then
        return entry.rewardKind == ACUR.REWARD_MOTIF
    elseif filterId == ACUR.FILTER_FRAGMENTS then
        return entry.isFragment == true
    elseif filterId == ACUR.FILTER_NEVER_DONE then
        return entry.numRecovered == 0
    end
    return true
end

-- Plain-text search across what the row shows.
function Classify.MatchesSearch(entry, needle)
    if not needle or needle == "" then return true end
    local haystack = string.lower(table.concat({
        entry.name or "", entry.zoneName or "", entry.rewardName or "", entry.setName or "",
    }, "\n"))
    return string.find(haystack, string.lower(needle), 1, true) ~= nil
end

-- What the list shows. `options` = { filterId, search, hideSkillTooLow, context }.
-- Returns the entries to show and how many hideSkillTooLow took out: those the
-- filter and the search keep, so the rows that turning it off would bring back.
function Classify.SelectEntries(entries, options)
    local shown, numHiddenBySkill = {}, 0
    for _, entry in ipairs(entries) do
        if Classify.PassesFilter(entry, options.filterId, options.context)
            and Classify.MatchesSearch(entry, options.search) then
            if options.hideSkillTooLow and entry.skillTooLow then
                numHiddenBySkill = numHiddenBySkill + 1
            else
                shown[#shown + 1] = entry
            end
        end
    end
    return shown, numHiddenBySkill
end

--------------------------------------------------------------------------------
-- Summary line
--------------------------------------------------------------------------------

-- Counts for the line under the list: how many leads, how many urgent, how
-- many soon. Each lead counts once, in its tightest bucket.
function Classify.Summarize(entries, now, urgentDays, soonDays)
    local summary = { total = 0, urgent = 0, soon = 0 }
    for _, entry in ipairs(entries) do
        summary.total = summary.total + 1
        local urgency = Classify.Urgency(entry.expiresAt - now, urgentDays, soonDays)
        if urgency == ACUR.URGENCY_URGENT or urgency == ACUR.URGENCY_EXPIRED then
            summary.urgent = summary.urgent + 1
        elseif urgency == ACUR.URGENCY_SOON then
            summary.soon = summary.soon + 1
        end
    end
    return summary
end

--------------------------------------------------------------------------------
-- Reminders
--------------------------------------------------------------------------------

-- Which reminder band a lead is in: very soon (urgent or already expired),
-- soon, or nil when it is further out than both thresholds.
function Classify.Band(secondsLeft, urgentDays, soonDays)
    local urgency = Classify.Urgency(secondsLeft, urgentDays, soonDays)
    if urgency == ACUR.URGENCY_EXPIRED or urgency == ACUR.URGENCY_URGENT then
        return ACUR.BAND_VERY_SOON
    elseif urgency == ACUR.URGENCY_SOON then
        return ACUR.BAND_SOON
    end
    return nil
end

local function NewCounts(zoneName)
    return { total = 0, verySoon = 0, soon = 0, zoneName = zoneName }
end

local function AddToCounts(counts, entry, band, secondsLeft)
    counts.total = counts.total + 1
    -- An expired lead has no time left to show.
    if band and secondsLeft > 0 then
        counts.earliestSeconds = math.min(counts.earliestSeconds or secondsLeft, secondsLeft)
    end
    if band == ACUR.BAND_VERY_SOON then
        counts.verySoon = counts.verySoon + 1
        -- Only read when verySoon is 1, to name the lead.
        counts.verySoonName = counts.verySoonName or entry.name
        if secondsLeft > 0 then
            counts.verySoonSeconds = math.min(counts.verySoonSeconds or secondsLeft, secondsLeft)
        end
    elseif band == ACUR.BAND_SOON then
        counts.soon = counts.soon + 1
    end
end

-- Band counts for every held lead, and per zone. Returns
--   overall = { total, verySoon, soon, verySoonName, earliestSeconds, verySoonSeconds }
--   byZone  = { [zoneId] = the same, plus zoneName }
-- earliestSeconds is the time left on the lead in a band that expires first,
-- nil when no lead is in one; verySoonSeconds the same for very-soon leads only.
-- A lead with zone 0 can be scryed anywhere: it counts overall but in no
-- zone, or every zone would announce it.
function Classify.ReminderCounts(entries, now, urgentDays, soonDays)
    local overall, byZone = NewCounts(), {}
    for _, entry in ipairs(entries) do
        local secondsLeft = entry.expiresAt - now
        local band = Classify.Band(secondsLeft, urgentDays, soonDays)
        AddToCounts(overall, entry, band, secondsLeft)
        if entry.zoneId ~= 0 then
            local zone = byZone[entry.zoneId]
            if not zone then
                zone = NewCounts(entry.zoneName)
                byZone[entry.zoneId] = zone
            end
            AddToCounts(zone, entry, band, secondsLeft)
        end
    end
    return overall, byZone
end

-- True when any lead is in either band: the login line has something to say.
function Classify.HasBandedLeads(counts)
    return counts ~= nil and (counts.verySoon + counts.soon) > 0
end

-- Whether arriving in a zone gets a chat line. `counts` is the zone's entry
-- from ReminderCounts (nil when no lead is there).
function Classify.ShouldAnnounceZone(counts, enabled, onlyExpiring)
    if not enabled or not counts or counts.total == 0 then
        return false
    end
    return not onlyExpiring or Classify.HasBandedLeads(counts)
end

-- The parts of a chat line after its lead count, in order. The soon part is
-- `short` when it follows a very-soon part: "2 ... very soon, 4 soon".
function Classify.ReminderClauses(counts)
    local clauses = {}
    if counts.verySoon > 0 then
        clauses[#clauses + 1] = { band = ACUR.BAND_VERY_SOON, count = counts.verySoon, short = false }
    end
    if counts.soon > 0 then
        clauses[#clauses + 1] = { band = ACUR.BAND_SOON, count = counts.soon, short = #clauses > 0 }
    end
    return clauses
end

-- How a centre-screen warning reads: nil when no lead is very soon, the lead
-- by name when there is one, a count when there are several.
function Classify.WarningShape(counts)
    if not counts or counts.verySoon == 0 then
        return nil
    elseif counts.verySoon == 1 then
        return ACUR.WARNING_ONE
    end
    return ACUR.WARNING_COUNT
end

-- At login, whether the centre-screen warning for the zone you log in to
-- already covers every very-soon lead. Then the login warning ("1 lead
-- expires very soon") would only repeat it, and the zone one ("Glenumbra:
-- Breton Well expires very soon") says more, so the login one is skipped.
-- `zoneCounts` is the login zone's entry from ReminderCounts, or nil.
function Classify.ZoneWarningCoversLogin(overall, zoneCounts)
    return zoneCounts ~= nil
        and zoneCounts.verySoon > 0
        and zoneCounts.verySoon == overall.verySoon
end

-- Whether a UI load at `now` is the /reloadui called at `reloadAt` (0 when
-- there was none) rather than a login. When in doubt it is a login: better a
-- reminder twice than none.
function Classify.IsReload(now, reloadAt, maxSeconds)
    if not reloadAt or reloadAt <= 0 then
        return false
    end
    local elapsed = now - reloadAt
    return elapsed >= 0 and elapsed <= maxSeconds
end
