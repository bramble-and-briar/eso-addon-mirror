-- Fury's Tank Toolset - missed blocks
-- Counts the big hits you took without blocking. The game has no "heavy attack" flag, and a list
-- of boss abilities would need upkeep, so a hit counts as big when the damage you took is more
-- than a share of your max health picked in the settings. That number is worked out once when a
-- fight starts (from your max health then) and stays the same for the whole fight. Shown as a line on the meter and/or the Battle Box (with a
-- short red flash on each miss), and in "Your last fight" on the tank page. Written from scratch.
--
-- A hit counts as missed when the game reports it as full damage (not blocked) on you, from an
-- enemy, while you are not holding block. A hit that lands while you hold block is unblockable,
-- so it is not counted, unless you have blocked that same attack before: then the block came too
-- late, and it counts. A hit that lands after you died (the killing blow) counts. Damage over time ticks are not hits and are not counted. The damage is
-- what you took after resistances; a part a damage shield soaks up is not in it.

local TT = FurysTankTools

local NAME = "FurysTankTools_Missed"
local FLASH_MS = 2000      -- how long the line stays red after a miss
local KEEP = 5             -- how many recent misses the hover tip lists

local miss = { count = 0, biggest = 0, last = 0, lastMs = 0, recent = {} }
local limit = 0            -- damage a hit must pass to count, fixed for the fight
local listening = false
local debugOn = false

local function Short(n)
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(zo_round(n))
end
TT.ShortNumber = Short

-- The share of max health picked in the settings, as damage.
local function LimitNow()
    local _, maxHealth = GetUnitPower("player", POWERTYPE_HEALTH)
    return maxHealth * TT.SV().missPercent / 100
end

-- Attacks you have blocked at least once (this session). One of these that hits you for full damage
-- while you hold block was blocked too late, so it is a missed block, not an unblockable attack.
local blockable = {}

local function Reset()
    miss = { count = 0, biggest = 0, last = 0, lastMs = 0, recent = {} }
    limit = LimitNow()
end

local function OnHit(_, result, isError, abilityName, _, _, sourceName, sourceType, _, _, hitValue)
    if isError then return end
    if TT.SV().fightTankOnly and not TT.IsTankRole() then return end
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then return end
    -- 1.0.17: the name is cleaned once and remembered (Effects.lua), and a small hit is dropped
    -- before its name is looked at.
    if result == ACTION_RESULT_BLOCKED_DAMAGE then
        blockable[TT.PlainName(abilityName)] = true
        return
    end
    if limit <= 0 then limit = LimitNow() end
    if hitValue < limit then return end
    local name = TT.PlainName(abilityName)
    -- The killing hit often arrives just after the game marks you dead, and block can still read as
    -- held then. You can't block while dead, so that hit is a plain missed block.
    local blocking = IsBlockActive() and not IsUnitDead("player")
    local late = blocking and blockable[name]
    if debugOn then
        local note = " -> missed block"
        if late then
            note = " (you held block, but you have blocked this attack before: too late, counted)"
        elseif blocking then
            note = " (you held block: unblockable, not counted)"
        end
        TT.Msg(string.format("Big hit: %s %s from %s%s", name, Short(hitValue), TT.PlainName(sourceName), note))
    end
    if blocking and not late then return end
    local now = GetFrameTimeMilliseconds()
    miss.count = miss.count + 1
    miss.last = hitValue
    miss.lastMs = now
    miss.biggest = math.max(miss.biggest, hitValue)
    table.insert(miss.recent, 1, { name = late and (name .. " (late block)") or name, value = hitValue })
    if #miss.recent > KEEP then table.remove(miss.recent) end
end

local function OnCombatState(_, inCombat)
    if inCombat then Reset() end
end

-- True while the Battle Box shows the line, or fights are tracked for the tank page.
-- 2026.12.10.07 (Albert): not on the Tank meter any more; the meter shows only your own stats.
function TT.MissedTracking()
    local sv = TT.SV()
    return (sv.miniOn and sv.miniMissed) or sv.fightOn
end

-- Starts or stops listening to hits. Out of combat a changed setting applies at once; in a
-- fight it applies from the next fight.
function TT.RefreshMissed()
    if not IsUnitInCombat("player") then limit = LimitNow() end
    local want = TT.MissedTracking() or debugOn
    if want == listening then return end
    listening = want
    local results = { ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_BLOCKED_DAMAGE }
    for index, result in ipairs(results) do
        local name = NAME .. index
        if want then
            EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnHit)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        else
            EVENT_MANAGER:UnregisterForEvent(name, EVENT_COMBAT_EVENT)
        end
    end
    if want then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE)
    end
end

-- The line's text and color, for the meter and the Battle Box. `short` leaves out "last".
function TT.MissedLine(short)
    local T = TT.Theme
    if miss.count == 0 then return "0", T.GOOD end
    local color = GetFrameTimeMilliseconds() - miss.lastMs < FLASH_MS and T.BAD or T.WARN
    local text = short and string.format("%d, %s", miss.count, Short(miss.last))
        or string.format("%d, last %s", miss.count, Short(miss.last))
    return text, color
end

-- The hover tip: what the line means, and the last few misses.
function TT.MissedTip()
    local lines = {
        string.format("Big hits you took without blocking, this fight (it starts over when a fight starts). A hit counts as big when you took more than %d%% of your max health from it: %s this fight (set when the fight started). Change the %% under Missed blocks in the settings. The second number is the damage of the last one. Red for 2 seconds after a miss.", TT.SV().missPercent, ZO_CommaDelimitNumber(zo_round(limit))),
    }
    if #miss.recent > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Last missed:"
        for _, entry in ipairs(miss.recent) do
            lines[#lines + 1] = string.format("%s  %s", entry.name, ZO_CommaDelimitNumber(zo_round(entry.value)))
        end
    end
    return table.concat(lines, "\n")
end

-- For the tank page: the last few misses, newest first ({ name, value }).
function TT.MissedRecent()
    return miss.recent
end

-- For the tank page: count and biggest in the current (or last) fight.
function TT.MissedSummary()
    return miss.count, miss.biggest
end

-- /ftank missdebug: one chat line for every hit on you above the number, blocked or not.
function TT.MissedDebug()
    debugOn = not debugOn
    TT.RefreshMissed()
    if debugOn then
        TT.Msg(string.format("Missed-block debug on: every hit on you over %d%% of your max health (%s now) is printed. Type /ftank missdebug again to stop.", TT.SV().missPercent, ZO_CommaDelimitNumber(zo_round(limit))))
    else
        TT.Msg("Missed-block debug off.")
    end
end

function TT.InitMissed()
    TT.RefreshMissed()
end
