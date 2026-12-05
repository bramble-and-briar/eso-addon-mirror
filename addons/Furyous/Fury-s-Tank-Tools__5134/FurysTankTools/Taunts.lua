-- Fury's Tank Tools - taunt list
-- One row per mob you taunted: its name, a bar with the time left on your taunt, the taunt
-- counter (how close it is to taunt immunity) and, when it is immune, how long that lasts.
-- When your taunt drops (runs out, or is lost early) the row flashes red for a few seconds,
-- then goes away. Dead mobs leave the list at once. Written from scratch.
--
-- How it knows: the game sends an event when an effect starts, refreshes or ends on any unit,
-- with that unit's ID and name. We listen only for the Taunt effect you applied, and for the
-- Taunt Counter and Taunt Immunity effects (from anyone), so the cost in a big fight stays small.
-- Numbers (how long a taunt lasts, how many stacks, how long immunity lasts) come from the game
-- each time, never from this file, so a game change needs no update here.

local TT = FurysTankTools

local TAUNT_IDS   = { 38254, 38541 }
local COUNTER_ID  = 52790
local IMMUNE_ID   = 52788
local LOST_SHOW   = 3000      -- ms a dropped taunt stays on the list, flashing red
local DEATH_WAIT  = 1000      -- ms to wait after a taunt ends before calling it lost: a dying mob
                              -- loses its taunt a moment before the game says it died
local WARN_AT     = 5000      -- ms left when a bar turns orange
local TICK        = 100
local NAME        = "FurysTankTools_Taunts"
-- 1.0.25: 290 wide (was 260) for the wider digits of the header font.
local ROW_H, WIDTH, PAD, BAR_H = 24, 290, 6, 20

local win, box, hud, title
local rowControls = {}       -- index -> controls
local mobs = {}              -- unitId -> { name, endMs, lenMs, lostAt, stacks, immuneEnd, difficulty, seen }
local running = false
local StartLoop, StopLoop    -- defined below Update
local debugOn = false     -- /ftank tauntdebug

-- Fight summary for the tank page (Page.lua) and the Battle Box, kept only while "Track fights for
-- the page" or the Battle Box is on.
-- One entry per mob you taunted in the fight: when you first taunted it, how long your taunt was
-- up, how often it dropped early and how often the mob went immune.
local fight = { startMs = 0, endMs = nil, taunts = 0, mobs = {} }
local fightOver = true

-- Starts a new summary when the last fight is over. Called when combat starts, and when you
-- taunt (the taunt can reach us a moment before the game says you are in combat).
local function NewFightIfOver()
    if not fightOver then return end
    fight = { startMs = GetFrameTimeMilliseconds(), endMs = nil, taunts = 0, mobs = {} }
    fightOver = false
end

local function FightMob(unitId, name)
    local entry = fight.mobs[unitId]
    if not entry then
        entry = { name = name, firstMs = GetFrameTimeMilliseconds(), upMs = 0, since = nil, losses = 0, immunes = 0,
                  drops = {}, downAt = nil }
        fight.mobs[unitId] = entry
    end
    return entry
end

local DROP_MIN_MS = 250       -- shorter gaps are a taunt being refreshed, not a drop
local DROP_END_MS = 3000      -- a drop this close to the end of the fight is the wipe or reset

local function FightUp(unitId, name)
    if not TT.FightTracking() then return end
    local entry = FightMob(unitId, name)
    local now = GetFrameTimeMilliseconds()
    if entry.downAt then
        if now - entry.downAt >= DROP_MIN_MS then
            entry.drops[#entry.drops + 1] = { fromMs = entry.downAt, toMs = now }
        end
        entry.downAt = nil
    end
    if not entry.since then entry.since = now end
end

local function FightDown(unitId, now)
    local entry = fight.mobs[unitId]
    if entry and entry.since then
        entry.upMs = entry.upMs + now - entry.since
        entry.since = nil
        entry.downAt = now
    end
end

-- Every time your taunt dropped this fight, on any mob: { name, fromMs, toMs, open }, oldest first.
-- `open` means it never came back (the mob died or the fight ended first). A drop that starts as
-- the mob dies, or in the last seconds of the fight (the wipe or reset), is left out.
function TT.TauntDrops(now)
    local list = {}
    local stop = fight.endMs or now
    for _, entry in pairs(fight.mobs) do
        for _, drop in ipairs(entry.drops or {}) do
            list[#list + 1] = { name = entry.name, fromMs = drop.fromMs, toMs = drop.toMs }
        end
        if entry.downAt and not entry.since then
            local finish = entry.deadMs or stop
            if finish - entry.downAt >= DROP_END_MS then
                list[#list + 1] = { name = entry.name, fromMs = entry.downAt, toMs = finish, open = true }
            end
        end
    end
    table.sort(list, function(a, b) return a.fromMs < b.fromMs end)
    return list
end

-- When your first taunt of the fight landed (ms), or nil.
function TT.FirstTauntMs()
    local first
    for _, entry in pairs(fight.mobs) do
        if not first or entry.firstMs < first then first = entry.firstMs end
    end
    return first
end

-- The last (or current) fight: the table and whether it is still going. Read by Page.lua.
function TT.FightSummary()
    return fight, not fightOver
end

-- All the mobs you taunted this fight together: how much of the time from your first taunt on
-- each until it died (or the fight ended) it was taunted by you. nil before the first taunt.
-- Read by the Battle Box.
function TT.TauntUptime(now)
    local up, span = 0, 0
    local stop = fight.endMs or now
    for _, entry in pairs(fight.mobs) do
        up = up + entry.upMs + (entry.since and (now - entry.since) or 0)
        span = span + math.max((entry.deadMs or stop) - entry.firstMs, 0)
    end
    if span <= 0 then return nil end
    return zo_clamp(up / span, 0, 1)
end

local function Now()
    return GetFrameTimeMilliseconds()
end

local function CleanName(name)
    return TT.PlainName(name)   -- 1.0.17: cleaned once and remembered (Effects.lua)
end

-- How big a mob is, read while it is under the crosshair or in the boss bar. Unknown is 0.
local function Difficulty(name)
    for index = 1, #TT.BOSS_TAGS do
        local tag = TT.BOSS_TAGS[index]
        if DoesUnitExist(tag) and CleanName(GetUnitName(tag)) == name then
            return MONSTER_DIFFICULTY_DEADLY
        end
    end
    if DoesUnitExist("reticleover") and CleanName(GetUnitName("reticleover")) == name then
        return GetUnitDifficulty("reticleover")
    end
    return 0
end

local function Mob(unitId, unitName)
    local mob = mobs[unitId]
    if not mob then
        mob = { name = CleanName(unitName), stacks = 0, immuneEnd = 0, difficulty = 0, endMs = 0, lenMs = 0 }
        mobs[unitId] = mob
        StartLoop()   -- 1.0.17: the list's clock runs only while there is a mob on it
    end
    if mob.difficulty == 0 then mob.difficulty = Difficulty(mob.name) end
    return mob
end

------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------
local function OnTaunt(_, changeType, _, _, _, beginTime, endTime, _, _, _, _, _, _, unitName, unitId)
    local now = Now()
    if changeType == EFFECT_RESULT_FADED then
        local mob = mobs[unitId]
        if mob and not mob.lostAt and not mob.fadedAt then
            if IsUnitInCombat("player") then
                mob.fadedAt = now
            else
                -- Out of combat the fight is over (a trial dummy resets and loses its effects):
                -- nothing was lost, the row just goes.
                if debugOn then TT.Msg("Taunt ended on " .. mob.name .. " after the fight -> removed") end
                mobs[unitId] = nil
            end
        end
        FightDown(unitId, now)
        return
    end
    local mob = Mob(unitId, unitName)
    mob.endMs = endTime * 1000
    mob.lenMs = (endTime - beginTime) * 1000
    mob.lostAt = nil
    mob.fadedAt = nil
    mob.warned = nil       -- a fresh taunt: the low-time sound may play again
    mob.mine = true
    if TT.FightTracking() then NewFightIfOver() end
    -- One taunt shows up as two effects (both ids), so count it once per mob within a second.
    if changeType == EFFECT_RESULT_GAINED and TT.FightTracking()
        and not (mob.countedAt and now - mob.countedAt < 1000) then
        fight.taunts = fight.taunts + 1
        mob.countedAt = now
    end
    FightUp(unitId, mob.name)
end

-- The taunt counter stays on a living mob for a while after a taunt ends, and when another tank
-- taunts it, it goes up. When a mob dies, all its effects end at once: the counter ends together
-- with the taunt. That is the death signal that works for any mob, also one that is not under
-- your crosshair and not a boss.
local function OnCounter(_, changeType, _, _, _, _, _, stackCount, _, _, _, _, _, unitName, unitId)
    local mob = mobs[unitId]
    if not mob then return end
    if changeType == EFFECT_RESULT_FADED then
        mob.stacks = 0
        mob.counterFadedAt = Now()
    else
        -- 1.0.15: the counter going up while your taunt is still on means someone else taunted
        -- it (one tank adds only one). Kept to tell a stolen taunt from one that just ran out.
        if stackCount > mob.stacks then mob.counterUpAt = Now() end
        mob.stacks = stackCount
        mob.counterFadedAt = nil
    end
end

-- /ftank tauntdebug: one chat line each time a taunt of yours ends, with what the list decided.
local MobLooksDeadCheck   -- set below, once MobLooksDead exists
function TT.TauntDebug()
    debugOn = not debugOn
    TT.Msg(debugOn and "Taunt debug on: a line shows each time one of your taunts ends. Type /ftank tauntdebug again to stop." or "Taunt debug off.")
end

local function Debug(mob, now, verdict)
    if not debugOn then return end
    TT.Msg(string.format("Taunt ended on %s: %.1f s before it would run out, counter ended %s, looks dead %s -> %s",
        mob.name, math.max(mob.endMs - (mob.fadedAt or now), 0) / 1000,
        mob.counterFadedAt and string.format("%.1f s apart", math.abs(mob.counterFadedAt - (mob.fadedAt or now)) / 1000) or "no",
        tostring(MobLooksDeadCheck(mob)), verdict))
end

local function OnImmune(_, changeType, _, _, _, _, endTime, _, _, _, _, _, _, unitName, unitId)
    local mob = mobs[unitId]
    if not mob then return end
    if changeType == EFFECT_RESULT_FADED then mob.immuneEnd = 0 else mob.immuneEnd = endTime * 1000 end
    local entry = fight.mobs[unitId]
    if entry and changeType == EFFECT_RESULT_GAINED then entry.immunes = entry.immunes + 1 end
end

local function OnDied(_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, targetUnitId)
    mobs[targetUnitId] = nil
    FightDown(targetUnitId, Now())
    local entry = fight.mobs[targetUnitId]
    if entry then entry.dead = true; entry.deadMs = entry.deadMs or Now() end
end

local function OnCombat(_, inCombat)
    if inCombat then
        -- A new fight starts a new summary; a short break inside one fight keeps it.
        if TT.FightTracking() then NewFightIfOver() end
        return
    end
    -- Out of combat for two seconds: the fight is over, empty the list. The fight ends when
    -- combat ended, not two seconds later (those seconds would count as taunt down).
    local leftAt = Now()
    zo_callLater(function()
        if IsUnitInCombat("player") then return end
        mobs = {}
        if not fightOver then
            for unitId in pairs(fight.mobs) do FightDown(unitId, leftAt) end
            fight.endMs = leftAt
            fightOver = true
        end
    end, 2000)
end

------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------
local function RowControls(index)
    local row = rowControls[index]
    if row then return row end
    local T = TT.Theme
    local prefix = NAME .. "Row" .. index
    row = {}
    row.back = T.Rect(prefix .. "Back", box, T.STRIPE, DL_BACKGROUND, 2)
    row.back:SetDimensions(WIDTH - 2 * PAD, BAR_H)
    row.fill = T.Rect(prefix .. "Fill", box, T.SELECT, DL_BACKGROUND, 3)
    row.fill:SetHeight(BAR_H)
    row.name = WINDOW_MANAGER:CreateControl(prefix .. "Name", box, CT_LABEL)
    row.name:SetFont("$(ANTIQUE_FONT)|16|soft-shadow-thin")
    row.name:SetDrawLayer(DL_TEXT)
    row.info = WINDOW_MANAGER:CreateControl(prefix .. "Info", box, CT_LABEL)
    row.info:SetFont("$(ANTIQUE_FONT)|18|soft-shadow-thick")
    row.info:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    row.info:SetDrawLayer(DL_TEXT)
    local y = PAD + 22 + (index - 1) * ROW_H
    row.back:SetAnchor(TOPLEFT, box, TOPLEFT, PAD, y)
    row.fill:SetAnchor(TOPLEFT, row.back, TOPLEFT, 0, 0)
    row.name:SetAnchor(LEFT, row.back, LEFT, 6, 0)
    row.info:SetAnchor(RIGHT, row.back, RIGHT, -6, 0)
    rowControls[index] = row
    return row
end

local function HideRows(from)
    for index = from, #rowControls do
        local row = rowControls[index]
        row.back:SetHidden(true)
        row.fill:SetHidden(true)
        row.name:SetHidden(true)
        row.info:SetHidden(true)
    end
end

local function ShowRow(index, text, info, fraction, color, textColor)
    local T = TT.Theme
    local row = RowControls(index)
    row.back:SetHidden(false)
    row.name:SetHidden(false)
    row.info:SetHidden(false)
    row.name:SetText(text)
    row.info:SetText(info)
    T.Paint(row.name, textColor or T.TEXT)
    T.Paint(row.info, textColor or T.TEXT)
    local width = (WIDTH - 2 * PAD) * zo_clamp(fraction, 0, 1)
    row.fill:SetHidden(width < 1)
    row.fill:SetWidth(math.max(width, 1))
    T.Paint(row.fill, color)
end

-- The rows to show, most urgent first: dropped taunts, then least time left.
-- Last check before calling a taunt lost: if the mob is under the crosshair or in the boss
-- bar, ask the game whether it is dead.
local function MobLooksDead(mob)
    for index = 1, MAX_BOSSES do
        local tag = "boss" .. index
        if DoesUnitExist(tag) and CleanName(GetUnitName(tag)) == mob.name then
            return IsUnitDead(tag) or GetUnitPower(tag, POWERTYPE_HEALTH) <= 0
        end
    end
    if DoesUnitExist("reticleover") and CleanName(GetUnitName("reticleover")) == mob.name then
        return IsUnitDead("reticleover")
    end
    return false
end

MobLooksDeadCheck = MobLooksDead

-- 1.0.17: one list and one sorting rule, used again each time (before, a new list and a new
-- rule were made ten times a second).
local sortedList, sortedCount = {}, 0
local function ByLostThenEnd(a, b)
    if (a.lostAt ~= nil) ~= (b.lostAt ~= nil) then return a.lostAt ~= nil end
    return a.endMs < b.endMs
end

local function Sorted(now)
    local sv = TT.SV()
    local list = sortedList
    for index = sortedCount, 1, -1 do list[index] = nil end
    for unitId, mob in pairs(mobs) do
        -- A taunt that ended counts as lost only when the mob did not die right after.
        if mob.fadedAt and now - mob.fadedAt > DEATH_WAIT then
            -- Dead: the game says so (boss bar or crosshair), or its taunt counter ended together
            -- with the taunt.
            local counterGone = mob.counterFadedAt and math.abs(mob.counterFadedAt - mob.fadedAt) <= DEATH_WAIT
            local dead = counterGone or MobLooksDead(mob)
            Debug(mob, now, dead and "died, removed" or "Lost")
            local fadedAt = mob.fadedAt
            mob.fadedAt = nil
            if dead then
                mobs[unitId] = nil
                local entry = fight.mobs[unitId]
                if entry then entry.dead = true; entry.deadMs = entry.deadMs or fadedAt or now end
            else
                mob.lostAt = now
                -- 1.0.15: taken by another taunt: the counter went up close to when yours ended.
                mob.stolen = mob.counterUpAt ~= nil and math.abs(mob.counterUpAt - fadedAt) <= DEATH_WAIT
                local entry = fight.mobs[unitId]
                if entry then entry.losses = entry.losses + 1 end
            end
        end
        if not mobs[unitId] then
            -- removed just above
        elseif mob.lostAt and now - mob.lostAt > LOST_SHOW then
            mobs[unitId] = nil
        elseif mob.mine then
            local big = mob.difficulty >= MONSTER_DIFFICULTY_HARD
            if not sv.listPriority or big then list[#list + 1] = mob end
        end
    end
    sortedCount = #list
    if sortedCount > 1 then table.sort(list, ByLostThenEnd) end
    return list
end

------------------------------------------------------------------------------
-- Sound when a taunt runs low: once per taunt, when one of your taunts on a living mob reaches
-- 5 seconds left (the moment its bar turns orange). Taunting it again re-arms it. The sounds are
-- the game's own; the list keeps only the ones this game version has.
------------------------------------------------------------------------------
local SOUND_CHOICES = {
    { "DUEL_BOUNDARY_WARNING",      "Duel boundary warning" },
    { "GENERAL_ALERT_ERROR",        "Error alert" },
    { "ABILITY_ULTIMATE_READY",     "Ultimate ready" },
    { "DUEL_START",                 "Duel start" },
    { "NEW_NOTIFICATION",           "New notification" },
    { "NEW_MAIL",                   "New mail" },
    { "CHAMPION_POINTS_COMMITTED",  "Champion points committed" },
    { "LEVEL_UP",                   "Level up" },
    { "QUEST_COMPLETED",            "Quest completed" },
    { "QUEST_ABANDONED",            "Quest abandoned" },
    { "ACHIEVEMENT_AWARDED",        "Achievement" },
    { "BOOK_ACQUIRED",              "Book found" },
    { "SKILL_GAINED",               "Skill gained" },
    { "LOCKPICKING_BREAK",          "Lockpick breaks" },
    { "LOCKPICKING_SUCCESS",        "Lockpick opens" },
    { "JUSTICE_STATE_CHANGED",      "Bounty" },
    { "ENLIGHTENED_STATE_GAINED",   "Enlightened" },
    { "RAID_TRIAL_COUNTER_UPDATE",  "Trial score" },
    { "BATTLEGROUND_COUNTDOWN_FINISH", "Battleground countdown" },
    { "COUNTDOWN_TICK",             "Countdown tick" },
    { "DEFAULT_CLICK",              "Click" },
}
TT.DEFAULT_TAUNT_SOUND = "DUEL_BOUNDARY_WARNING"

-- The choices this game has: names and keys, for the settings dropdown.
function TT.TauntSoundChoices()
    local names, keys = {}, {}
    for _, choice in ipairs(SOUND_CHOICES) do
        if SOUNDS[choice[1]] then
            names[#names + 1] = choice[2]
            keys[#keys + 1] = choice[1]
        end
    end
    return names, keys
end

function TT.PlayTauntSound(key)
    local sound = SOUNDS[key or TT.SV().tauntSound] or SOUNDS[TT.DEFAULT_TAUNT_SOUND] or SOUNDS.GENERAL_ALERT_ERROR
    if sound then PlaySound(sound) end
end

local function CheckSound(sv, now)
    if not sv.tauntSoundOn then return end
    local play = false
    for _, mob in pairs(mobs) do
        local left = mob.endMs - now
        local live = mob.mine and not mob.lostAt and not mob.fadedAt and left > 0
        local big = mob.difficulty >= MONSTER_DIFFICULTY_HARD
        if live and not mob.warned and left <= WARN_AT and mob.immuneEnd <= now
            and (not sv.listPriority or big) then
            mob.warned = true
            play = true
        end
    end
    -- One sound even when several taunts run low together.
    if play then TT.PlayTauntSound() end
end

local function Update()
    local sv = TT.SV()
    local T = TT.Theme
    local now = Now()

    if sv.moving then
        title:SetHidden(false)
        ShowRow(1, "Example mob", "x3  9s", 0.6, T.SELECT)
        ShowRow(2, "Taunt dropped", "Lost", 1, T.BAD)
        HideRows(3)
        win:SetHeight(PAD * 2 + 22 + 2 * ROW_H)
        box:SetHidden(false)
        return
    end

    local list = Sorted(now)
    CheckSound(sv, now)
    -- 1.0.17: nothing on the list: draw it empty once (below), then stop the clock until your
    -- next taunt starts it again. Before, it ran ten times a second all the time, in town too.
    if next(mobs) == nil then StopLoop() end
    if not sv.listOn then
        -- Only the fight summary is on: keep the bookkeeping, draw nothing (1.0.27: the list may
        -- not even be made yet).
        if box then box:SetHidden(true) end
        return
    end
    local count = math.min(#list, sv.listMax)
    for index = 1, count do
        local mob = list[index]
        local stacks = mob.stacks > 0 and string.format("x%d  ", mob.stacks) or ""
        if mob.immuneEnd > now then
            local left = (mob.immuneEnd - now) / 1000
            ShowRow(index, mob.name, string.format("Immune %ds", zo_ceil(left)), 1, T.EDGE, T.BLUE)
        elseif mob.lostAt then
            -- Flash: the red bar pulses on and off. 1.0.15: blue and "Taken" when another taunt
            -- took it (with "Flash blue when my taunt is taken" on).
            local on = math.floor((now - mob.lostAt) / 250) % 2 == 0
            local color, word = T.BAD, "Lost"
            if mob.stolen and sv.tauntStolenBlue then color, word = T.BLUE, "Taken" end
            ShowRow(index, mob.name, stacks .. word, 1, on and color or T.STRIPE, on and T.TEXT or color)
        else
            local left = math.max(mob.endMs - now, 0)
            local fraction = mob.lenMs > 0 and left / mob.lenMs or 0
            local color = left <= WARN_AT and T.ORANGE or T.SELECT
            ShowRow(index, mob.name, string.format("%s%ds", stacks, zo_ceil(left / 1000)), fraction, color)
        end
    end
    HideRows(count + 1)
    title:SetHidden(count == 0)
    win:SetHeight(PAD * 2 + 22 + math.max(count, 1) * ROW_H)
    box:SetHidden(count == 0)
end

StartLoop = function()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
end

StopLoop = function()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(NAME)
end

------------------------------------------------------------------------------
-- Switching on and off
------------------------------------------------------------------------------
local function Unregister()
    for _, id in ipairs(TAUNT_IDS) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Taunt" .. id, EVENT_EFFECT_CHANGED)
    end
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Counter", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Immune", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Died", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "DiedXP", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Killed", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE)
end

local function Register()
    for _, id in ipairs(TAUNT_IDS) do
        local name = NAME .. "Taunt" .. id
        EVENT_MANAGER:RegisterForEvent(name, EVENT_EFFECT_CHANGED, OnTaunt)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_ABILITY_ID, id,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    end
    EVENT_MANAGER:RegisterForEvent(NAME .. "Counter", EVENT_EFFECT_CHANGED, OnCounter)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Counter", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, COUNTER_ID)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Immune", EVENT_EFFECT_CHANGED, OnImmune)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Immune", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, IMMUNE_ID)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Died", EVENT_COMBAT_EVENT, OnDied)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Died", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED)
    EVENT_MANAGER:RegisterForEvent(NAME .. "DiedXP", EVENT_COMBAT_EVENT, OnDied)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "DiedXP", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Killed", EVENT_COMBAT_EVENT, OnDied)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Killed", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE, OnCombat)
end

local Build

function TT.RefreshTaunts()
    TT.FightTrackingChanged()
    local sv = TT.SV()
    -- 1.0.27: the list is made the first time it is turned on (or the boxes are unlocked). The
    -- taunt bookkeeping below also serves the sound, the tank page and the Battle Box without it.
    if not win and (sv.listOn or sv.moving) then Build() end
    if win then
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, CENTER, sv.listX, sv.listY)
        win:SetMouseEnabled(sv.moving)
        win:SetMovable(sv.moving)
        -- 1.0.20: the shared floating panel look (Theme.lua, T.Hud): violet line on top, thin frame,
        -- and a violet frame with "Unlocked: drag to move" above it while the boxes are unlocked.
        hud.Set(sv.meterBg, sv.moving)
    end

    Unregister()
    local tracking = sv.listOn or sv.fightOn or sv.tauntSoundOn or sv.miniOn
    if tracking then Register() else mobs = {} end
    if tracking or sv.moving then StartLoop() else StopLoop() end
    if not sv.listOn and not sv.moving and box then box:SetHidden(true) end
    Update()
end

local function OnMoveStop()
    local sv = TT.SV()
    local cx, cy = GuiRoot:GetCenter()
    sv.listX, sv.listY = zo_round(win:GetLeft() - cx), zo_round(win:GetTop() - cy)
end

-- Made the first time the list is turned on or the boxes are unlocked (1.0.27; before, at load).
Build = function()
    local T = TT.Theme
    win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetClampedToScreen(true)
    win:SetWidth(WIDTH)
    win:SetHandler("OnMoveStop", OnMoveStop)
    box = WINDOW_MANAGER:CreateControl(NAME .. "Box", win, CT_CONTROL)
    box:SetAnchorFill(win)
    hud = T.Hud(NAME, box)
    title = WINDOW_MANAGER:CreateControl(NAME .. "Title", box, CT_LABEL)
    title:SetFont(T.FONT_HEADER)
    T.Paint(title, T.VIOLET)
    title:SetText("Taunts")
    title:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, PAD)
    box:SetHidden(true)

    -- Only on the game screen (with or without the mouse cursor), never in menus.
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

function TT.InitTaunts()
    TT.RefreshTaunts()
end
