-- Fury's Healer Toolset - Alerts box
-- One box with what needs you right now, most urgent first:
--   heavy hit     an enemy starts a long cast at you or a group member: its name and a countdown.
--                 A warning only: what to do about it (block, dodge, walk out) is your call.
--   low health    you, the tank, then the others, under their own % of max health
--   cleanse       a group member has a harmful effect a cleanse can take off (a timed debuff with
--                 a status type: poison, disease, magic and the like). Only when you have a
--                 cleanse slotted, unless you turn that off.
--   dead          a group member is dead
--   running dry   your magicka or stamina is low
--   drops soon    one of your heals over time or buffs has 3 seconds left
--   out of range  how many group members are out of your heal range
-- Nothing here runs until Alerts is turned on.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Alerts"
local TICK = 200
local ROWS, ROW_H, WIDTH, PAD = 8, 22, 330, 6
local DROP_MS = 3000
local HEAVY_MAX = 10000      -- longer "casts" are channels and the like, not a hit coming

local b                      -- the box (built at first use)
local rows = {}
local looping = false
local heavyOn = false
local heavy = {}             -- { text, endsAt, self, key }
local ticks = 0
local cleanseCache = {}      -- tag -> list of effect names, read every 3rd tick
local skills, skillsAt = nil, -100000
local seenDebug = {}

local function SV() return HT.SV() end

local function Clock(ms)
    return string.format(GetString(SI_FURYSHEALERTOOLSET_SECONDS_SHORT), tostring(zo_round(math.max(ms, 0) / 100) / 10))
end

local function Build()
    local T = HT.Theme
    b = HT.MakeBox(NAME, "alertsX", "alertsY", "alertsScale")
    b.win:SetDimensions(WIDTH, PAD * 2 + ROWS * ROW_H)
    for i = 1, ROWS do
        local row = {}
        row.mark = T.Rect(NAME .. "Mark" .. i, b.box, T.VIOLET, DL_CONTROLS, 2)
        row.mark:SetDimensions(3, ROW_H - 4)
        row.mark:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, PAD + (i - 1) * ROW_H + 2)
        row.text = HT.Label(NAME .. "Text" .. i, b.box, 17, T.TEXT)
        row.text:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD + 10, PAD + (i - 1) * ROW_H)
        row.text:SetDimensions(WIDTH - 110, ROW_H)
        row.text:SetMaxLineCount(1)
        row.tag = HT.Label(NAME .. "Tag" .. i, b.box, 15, T.SUB, TEXT_ALIGN_RIGHT)
        row.tag:SetAnchor(TOPRIGHT, b.box, TOPRIGHT, -PAD, PAD + (i - 1) * ROW_H + 1)
        row.tag:SetDimensions(100, ROW_H)
        rows[i] = row
    end
end

-- The player's display name for a character name from a combat event.
local function WhoByName(name)
    for _, tag in ipairs(HT.GroupTags()) do
        if zo_strformat("<<1>>", GetUnitName(tag)) == name then return HT.Who(tag) end
    end
    return name
end

local function OnBegin(_, _, isError, abilityName, _, _, _, sourceType, targetName, targetType, hitValue, _, _, _, _, targetUnitId, abilityId)
    if isError or hitValue < SV().heavyMinMs or hitValue > HEAVY_MAX then return end
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
        or sourceType == COMBAT_UNIT_TYPE_GROUP or sourceType == COMBAT_UNIT_TYPE_PLAYER_COMPANION then return end
    local isSelf = targetType == COMBAT_UNIT_TYPE_PLAYER
    if isSelf and not SV().heavySelf then return end
    -- One heavy-hit warning: Tank Toolset's combat warning speaks for hits on you while it is on.
    if isSelf and not LibFury.RoleBox.Mine("heavy", "healer") then return end
    if not isSelf and (targetType ~= COMBAT_UNIT_TYPE_GROUP or not SV().heavyGroup) then return end
    local now = GetFrameTimeMilliseconds()
    -- 2026.12.21.08: the name comes as "Name^Mx" (zo_strformat drops the ending, like WhoByName
    -- does for the group's names) and can be empty; the same attack is told apart by the target's
    -- unit id, which the event always fills
    local target = zo_strformat("<<1>>", targetName)
    local key = abilityId .. ":" .. targetUnitId
    for _, h in ipairs(heavy) do
        if h.key == key and h.endsAt > now then return end
    end
    local attack = zo_strformat(SI_ABILITY_NAME, abilityName)
    local text
    if isSelf then
        text = string.format(GetString(SI_FURYSHEALERTOOLSET_HEAVY_ON_YOU), attack)
    elseif target == "" then
        text = zo_strformat(GetString(SI_FURYSHEALERTOOLSET_HEAVY_ON_GROUP), attack)
    else
        text = string.format(GetString(SI_FURYSHEALERTOOLSET_HEAVY_ON_OTHER), attack, WhoByName(target))
    end
    heavy[#heavy + 1] = { text = text, endsAt = now + hitValue, self = isSelf, key = key }
    if SV().heavySound and HT.RoleOk("alertsHealerOnly") then HT.PlayHeavySound() end
    if HT.Debug() then HT.Msg(string.format("%s (%d ms, id %d)", text, hitValue, abilityId)) end
end

local function Harmful(tag)
    local list = {}
    local now = GetFrameTimeSeconds()
    for _, e in ipairs(LibFury.Fight.Buffs(tag)) do
        if e.effectType == BUFF_EFFECT_TYPE_DEBUFF and e.statusType ~= STATUS_EFFECT_TYPE_NONE
            and e.ending > e.started and e.ending - now >= 2 then
            list[#list + 1] = e.name
        end
    end
    return list
end

local function Skills(now)
    local _, current = HT.Fight.Current()
    if current then return current end
    if not skills or now - skillsAt > 10000 then
        skills, skillsAt = HT.Skills.Cached(), now
    end
    return skills
end

local LEVEL_COLOR = { bad = "BAD", warn = "WARN", info = "BLUE", note = "VIOLET" }

local function Collect(now, inCombat)
    local sv = SV()
    local out = {}
    -- heavy hits
    for i = #heavy, 1, -1 do
        if heavy[i].endsAt <= now then table.remove(heavy, i) end
    end
    for _, h in ipairs(heavy) do
        out[#out + 1] = { text = h.text, tag = Clock(h.endsAt - now), level = "warn", order = h.self and 0 or 1 }
    end
    local tags = HT.GroupTags()
    local readCleanse = ticks % 3 == 0
    local sk = (sv.alertCleanse or sv.alertDrop) and Skills(now) or nil
    local outOfRange = 0
    for _, tag in ipairs(tags) do
        local isSelf = tag == "player" or AreUnitsEqual(tag, "player")
        if DoesUnitExist(tag) and IsUnitOnline(tag) then
            if IsUnitDead(tag) then
                if sv.alertDead and not isSelf then
                    out[#out + 1] = { text = string.format(GetString(SI_FURYSHEALERTOOLSET_IS_DEAD), HT.Who(tag)),
                        tag = GetString(SI_FURYSHEALERTOOLSET_TAG_DEAD), level = "bad", order = 4 }
                end
            else
                local inRange = isSelf or IsUnitInGroupSupportRange(tag)
                if not inRange then outOfRange = outOfRange + 1 end
                if sv.alertLow and inCombat and inRange then
                    local cur, max = GetUnitPower(tag, POWERTYPE_HEALTH)
                    local share = max > 0 and cur / max or 1
                    local limit = (isSelf and sv.lowSelf) or (HT.IsTank(tag) and sv.lowTank) or sv.lowOther
                    if share * 100 < limit then
                        local who = isSelf and GetString(SI_FURYSHEALERTOOLSET_YOU) or HT.Who(tag)
                        if not isSelf and HT.IsTank(tag) then who = string.format(GetString(SI_FURYSHEALERTOOLSET_WHO_TANK), who) end
                        out[#out + 1] = { text = string.format(GetString(SI_FURYSHEALERTOOLSET_AT_HEALTH), who, zo_round(share * 100)),
                            tag = GetString(SI_FURYSHEALERTOOLSET_TAG_LOW_HEALTH), level = "bad",
                            order = 2 + (isSelf and 0 or HT.IsTank(tag) and 0.3 or 0.6) + share / 10 }
                    end
                end
                if sv.alertCleanse and inRange and (not sv.cleanseNeedSkill or (sk and sk.hasCleanse)) then
                    if readCleanse then cleanseCache[tag] = Harmful(tag) end
                    local list = cleanseCache[tag]
                    if list and list[1] then
                        local text = isSelf and string.format(GetString(SI_FURYSHEALERTOOLSET_YOU_HAVE), list[1])
                            or string.format(GetString(SI_FURYSHEALERTOOLSET_WHO_HAS), HT.Who(tag), list[1])
                        out[#out + 1] = { text = text, tag = GetString(SI_FURYSHEALERTOOLSET_TAG_CLEANSE),
                            level = "info", order = 3 }
                        if HT.Debug() and not seenDebug[list[1]] then
                            seenDebug[list[1]] = true
                            HT.Msg(string.format(GetString(SI_FURYSHEALERTOOLSET_DEBUG_CLEANSE), list[1]))
                        end
                    end
                end
            end
        end
    end
    if sv.alertDry and inCombat and not IsUnitDead("player") then   -- 2026.12.23.04: dead is not dry
        for _, p in ipairs({ { POWERTYPE_MAGICKA, SI_FURYSHEALERTOOLSET_MAGICKA_AT }, { POWERTYPE_STAMINA, SI_FURYSHEALERTOOLSET_STAMINA_AT } }) do
            local cur, max = GetUnitPower("player", p[1])
            if max > 0 and cur * 100 / max < sv.dryPct then
                out[#out + 1] = { text = string.format(GetString(p[2]), zo_round(cur * 100 / max)),
                    tag = GetString(SI_FURYSHEALERTOOLSET_TAG_DRY), level = "warn", order = 5 }
            end
        end
    end
    if sv.alertDrop and inCombat and sk then
        for _, row in ipairs(sk.rows) do
            local left = row.untilMs - now
            if (row.kind == "hot" or row.kind == "buff") and row.dur >= 6000 and left > 0 and left <= DROP_MS then
                out[#out + 1] = { text = string.format(GetString(SI_FURYSHEALERTOOLSET_DROPS_IN), row.name, Clock(left)),
                    tag = GetString(SI_FURYSHEALERTOOLSET_TAG_DROPS), level = "note", order = 6 }
            end
        end
    end
    if sv.alertRange and outOfRange > 0 and inCombat then
        out[#out + 1] = { text = string.format(GetString(SI_FURYSHEALERTOOLSET_OUT_OF_RANGE), outOfRange),
            tag = GetString(SI_FURYSHEALERTOOLSET_TAG_RANGE), level = "note", order = 7 }
    end
    table.sort(out, function(a, c) return a.order < c.order end)
    return out
end

local function Update()
    ticks = ticks + 1
    local now = GetFrameTimeMilliseconds()
    local inCombat = IsUnitInCombat("player")
    local list
    if SV().moving then
        list = { { text = GetString(SI_FURYSHEALERTOOLSET_ALERTS), tag = "", level = "note" } }
    elseif HT.WhenOk("alerts") then
        list = Collect(now, inCombat)
    else
        list = {}
    end
    local T = HT.Theme
    for i = 1, ROWS do
        local row, a = rows[i], list[i]
        row.mark:SetHidden(a == nil)
        row.text:SetHidden(a == nil)
        row.tag:SetHidden(a == nil)
        if a then
            row.text:SetText(a.text)
            row.tag:SetText(a.tag)
            T.Paint(row.mark, T[LEVEL_COLOR[a.level]])
            T.Paint(row.tag, a.level == "warn" and T.WARN or T.SUB)
        end
    end
    local n = math.max(1, math.min(#list, ROWS))
    b.win:SetHeight(PAD * 2 + n * ROW_H)
    b.Show(#list > 0)
end

local function Refresh()
    local sv = SV()
    local on = sv.alertsOn == true
    if on and not b then Build() end
    if b then b.Place() end
    local wantHeavy = on and (sv.heavySelf or sv.heavyGroup) == true
    if wantHeavy ~= heavyOn then
        heavyOn = wantHeavy
        if wantHeavy then
            LibFury.Fight.On(NAME, "castBegin", function(...) OnBegin(nil, ...) end)
        else
            LibFury.Fight.Off(NAME, "castBegin")
            heavy = {}
        end
    end
    local wantLoop = on
    if wantLoop and not looping then
        looping = true
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
    elseif not wantLoop and looping then
        looping = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
    if b and not wantLoop then b.Show(false) elseif b then Update() end
end
HT.OnRefresh(Refresh)

------------------------------------------------------------------------------
-- Heavy-hit sound: the game's own sounds; the list keeps only the ones this game version has.
------------------------------------------------------------------------------
local SOUND_CHOICES = {
    { "DUEL_BOUNDARY_WARNING",         SI_LIBFURY_W_DUEL_BOUNDARY_WARNING },
    { "GENERAL_ALERT_ERROR",           SI_LIBFURY_W_ERROR_ALERT },
    { "ABILITY_ULTIMATE_READY",        SI_LIBFURY_W_ULTIMATE_READY },
    { "DUEL_START",                    SI_LIBFURY_W_DUEL_START },
    { "NEW_NOTIFICATION",              SI_LIBFURY_W_NEW_NOTIFICATION },
    { "NEW_MAIL",                      SI_LIBFURY_W_NEW_MAIL },
    { "CHAMPION_POINTS_COMMITTED",     SI_LIBFURY_W_CHAMPION_POINTS_COMMITTED },
    { "LEVEL_UP",                      SI_LIBFURY_W_LEVEL_UP },
    { "QUEST_COMPLETED",               SI_LIBFURY_W_QUEST_COMPLETED },
    { "QUEST_ABANDONED",               SI_LIBFURY_W_QUEST_ABANDONED },
    { "ACHIEVEMENT_AWARDED",           SI_LIBFURY_W_ACHIEVEMENT },
    { "BOOK_ACQUIRED",                 SI_LIBFURY_W_BOOK_FOUND },
    { "SKILL_GAINED",                  SI_LIBFURY_W_SKILL_GAINED },
    { "LOCKPICKING_BREAK",             SI_LIBFURY_W_LOCKPICK_BREAKS },
    { "LOCKPICKING_SUCCESS",           SI_LIBFURY_W_LOCKPICK_OPENS },
    { "JUSTICE_STATE_CHANGED",         SI_LIBFURY_W_BOUNTY },
    { "ENLIGHTENED_STATE_GAINED",      SI_LIBFURY_W_ENLIGHTENED },
    { "RAID_TRIAL_COUNTER_UPDATE",     SI_LIBFURY_W_TRIAL_SCORE },
    { "BATTLEGROUND_COUNTDOWN_FINISH", SI_LIBFURY_W_BATTLEGROUND_COUNTDOWN },
    { "COUNTDOWN_TICK",                SI_LIBFURY_W_COUNTDOWN_TICK },
    { "DEFAULT_CLICK",                 SI_LIBFURY_W_CLICK },
}
HT.DEFAULT_HEAVY_SOUND = "DUEL_BOUNDARY_WARNING"

-- Names and keys of the sounds this game has, for the dropdown.
function HT.HeavySoundChoices()
    local names, keys = {}, {}
    for _, choice in ipairs(SOUND_CHOICES) do
        if SOUNDS[choice[1]] then
            names[#names + 1] = GetString(choice[2])
            keys[#keys + 1] = choice[1]
        end
    end
    return names, keys
end

function HT.PlayHeavySound(key)
    local sound = SOUNDS[key or HT.SV().heavySoundKey] or SOUNDS[HT.DEFAULT_HEAVY_SOUND] or SOUNDS.GENERAL_ALERT_ERROR
    if sound then PlaySound(sound) end
end
