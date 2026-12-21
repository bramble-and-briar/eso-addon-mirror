-- Fury's Tank Toolset - Qualification test and Qualification Card (1.0.43; page 2 Tank stats 2026.12.10.01)
-- A tank test: hold the boss in veteran Asylum Sanctorium for 10 minutes, alone, with your taunt
-- up the whole time and without dying. Pass and you get a card to show (a window made for a
-- screenshot, and text to copy for Discord), with a code anyone with Tank Toolset can check.
--
-- Nothing here runs until you press "Start qualification test" (/ftank test). No events, no
-- timers, no controls before that. When the test ends (pass, fail or Stop), everything is
-- unregistered again.
--
-- Tiers:
--   Basic     you passed: 10:00, taunt up the whole time, no death
--   Advanced  and 3 of your buffs/debuffs were up 50% or more of the time they could be up
--   Expert    and 5 of them were up 80% or more
-- Counted effects are only the ones YOU put up: Major and Minor debuffs, Crusher and Off Balance
-- on the boss, the effects of the sets you wear (by the set's name) on the boss, and buffs on you
-- that reach the group (1.0.48): a Major/Minor named in a slotted skill's or worn set's text that
-- says group/allies, or a group set's own buff. Self-only buffs don't count. English text only.
-- When a worn set's active bonus says "for N seconds ... once every M seconds", the effects it
-- names are judged against the most they can be up (N/M of the fight). From the game's own set
-- text (GetItemLinkSetBonusInfo), so no list of sets is kept here. English text only.
--
-- The verify code: the card's numbers packed into 18 letters and digits, with a check worked out
-- from them and your @account. /ftank verify CODE @account unpacks it and shows what it says.
-- It catches an edited picture. It can't stop someone who reads this code: the code is public.
-- The encounter log, on for every test, is the real proof.

local TT = FurysTankTools
local Q = {}
TT.Qualify = Q

local NAME       = "FurysTankTools_Qualify"
local ZONE_AS    = 1000          -- Asylum Sanctorium
local NEED_MS    = 600000        -- 10:00
local DROP_MAX   = 500           -- a taunt gap longer than this fails the test
local TICK       = 100           -- ms between checks while the test runs
local SAMPLE_EVERY = 5           -- effects are read every 5th check (half a second)
local OUT_MAX    = 2000          -- out of combat this long ends the fight
local SYNERGY_MS = 20000         -- 2026.12.20.02 (Albert, H2): a synergy you cast counts as up this long
                                 -- (each player can take a synergy once every 20 seconds)
local ADV_N, ADV_PCT = 3, 0.5
local EXP_N, EXP_PCT = 5, 0.8
local TAUNT = { [38254] = true, [38541] = true }
local TIERS = { GetString(FURYSTANKTOOLS_BASIC), GetString(FURYSTANKTOOLS_ADVANCED), GetString(FURYSTANKTOOLS_EXPERT) }
local KEEP_CARDS = 10            -- newest cards you did not keep
local KEEP_MAX = 5               -- 2026.12.10.08 (Albert): cards you keep; new passes never push them out
local ART = "FurysTankTools/Art/"

local T                          -- TT.Theme, set at first use
local run                        -- the test in progress (nil when none)

local function SV() return TT.SV() end

-- 2026.12.10.08: kept cards (card.keep) always stay; of the rest, the KEEP_CARDS newest stay.
-- The list is newest first.
function Q.TrimCards(cards)
    local loose = 0
    for i = 1, #cards do
        if not cards[i].keep then loose = loose + 1 end
    end
    for i = #cards, 1, -1 do
        if loose <= KEEP_CARDS then break end
        if not cards[i].keep then
            table.remove(cards, i)
            loose = loose - 1
        end
    end
end

local function KeptCount()
    local n = 0
    for _, card in ipairs(SV().qualifyCards or {}) do
        if card.keep then n = n + 1 end
    end
    return n
end
local function Say(text) TT.Msg(text) end

local function Clock(ms)
    local s = math.floor(math.max(ms, 0) / 1000)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

------------------------------------------------------------------------------
-- The checks before Start (also watched while the test runs)
------------------------------------------------------------------------------
local function ZoneId()
    return GetZoneId(GetUnitZoneIndex("player"))
end

function Q.Checks()
    return {
        zone = ZoneId() == ZONE_AS,
        vet = GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN,
        solo = not IsUnitGrouped("player") and not HasActiveCompanion(),
        log = IsEncounterLogEnabled(),
    }
end

local function AllPass(c)
    return c.zone and c.vet and c.solo and c.log
end

------------------------------------------------------------------------------
-- The verify code
------------------------------------------------------------------------------
local ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"   -- no I, L, O, U: nothing to mix up
local KEY = "FurysTankTools-Qualify-1"
local BASE_TIME = 1767225600                         -- 2026-01-01 00:00 UTC

local function Hash(text, mod)
    local h = 7
    for i = 1, #text do h = (h * 131 + string.byte(text, i)) % mod end
    return h
end

local function Encode(n, chars)
    local out = {}
    for i = chars, 1, -1 do
        local d = n % 32
        out[i] = string.sub(ALPHABET, d + 1, d + 1)
        n = (n - d) / 32
    end
    return table.concat(out)
end

local function Decode(text)
    local n = 0
    for i = 1, #text do
        local at = string.find(ALPHABET, string.sub(text, i, i), 1, true)
        if not at then return nil end
        n = n * 32 + at - 1
    end
    return n
end

local function Check(a, b0, account)
    return Hash(KEY .. ":" .. a .. ":" .. b0 .. ":" .. zo_strlower(account), 1048573)
end

-- card: { time, permille, tier, count, number, account }
local function MakeCode(card)
    local minutes = math.max(math.floor((card.time - BASE_TIME) / 60), 0) % 4194304
    local a = ((minutes * 1024 + card.permille) * 4 + card.tier) * 16 + math.min(card.count, 15)
    local b0 = (card.number % 4096) * 65536 + Hash(zo_strlower(card.account), 65521)
    local b = b0 * 1048576 + Check(a, b0, card.account)
    local text = Encode(a, 8) .. Encode(b, 10)
    return string.sub(text, 1, 6) .. "-" .. string.sub(text, 7, 12) .. "-" .. string.sub(text, 13, 18)
end

-- Returns the card the code says, or nil and why not.
local function ReadCode(code, account)
    code = zo_strupper(code or "")
    code = string.gsub(code, "[%s%-]", "")
    code = string.gsub(code, "O", "0")
    code = string.gsub(code, "[IL]", "1")
    if #code ~= 18 then return nil, GetString(FURYSTANKTOOLS_A_CODE_HAS_18_LETTERS_AND) end
    local a, b = Decode(string.sub(code, 1, 8)), Decode(string.sub(code, 9, 18))
    if not a or not b then return nil, GetString(FURYSTANKTOOLS_THAT_CODE_HAS_A_LETTER_A) end
    local check = b % 1048576
    local b0 = (b - check) / 1048576
    if Check(a, b0, account) ~= check then return nil, "mismatch" end
    local count = a % 16; a = (a - count) / 16
    local tier = a % 4; a = (a - tier) / 4
    local permille = a % 1024; a = (a - permille) / 1024
    local number = math.floor(b0 / 65536)
    if tier < 1 or tier > 3 or permille > 1000 then return nil, "mismatch" end
    return { time = BASE_TIME + a * 60, permille = permille, tier = tier, count = count, number = number, account = account }
end

------------------------------------------------------------------------------
-- The test
------------------------------------------------------------------------------
local function Plain(name) return TT.PlainName(name) end

local majorMinor = {}
local function Counts(name, sets)
    if sets[name] then return true end
    local known = majorMinor[name]
    if known == nil then
        known = string.find(name, "^Major ") ~= nil or string.find(name, "^Minor ") ~= nil
            or name == "Crusher" or name == "Off Balance"
        majorMinor[name] = known
    end
    return known
end

local WORN_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}

-- 1.0.47: an active set bonus that says "for N seconds ... once every M seconds" limits the
-- effects it names (the set's own name, and any Major/Minor it applies): they can be up at most
-- N/M of the time. Stonehulk Domination: Major Vulnerability 12 s, once every 15 s = 80%.
local function PlainText(text)
    return (string.gsub(string.gsub(text or "", "|c%x%x%x%x%x%x", ""), "|r", ""))
end

-- 1.0.48: a skill or set text that reaches the group ("you and your grouped allies", "group
-- members", "allies") gives a buff that counts on you; a self-only one does not.
local function ReachesGroup(text)
    local low = string.lower(text)
    return string.find(low, "group", 1, true) ~= nil or string.find(low, "allies", 1, true) ~= nil
        or string.find(low, " ally", 1, true) ~= nil
end

local function AddMajorMinor(text, into)
    for _, kind in ipairs({ "Major %u%a+", "Minor %u%a+" }) do
        for name in string.gmatch(text, kind) do into[name] = true end
    end
end

-- 1.0.48: the Major and Minor buffs your slotted skills (both bars) give the group.
local function SkillGroupBuffs(into)
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = 3, 8 do
            local kind, id = GetSlotType(slot, bar), GetSlotBoundId(slot, bar)
            if kind == ACTION_TYPE_CRAFTED_ABILITY then id = GetAbilityIdForCraftedAbilityId(id)
            elseif kind ~= ACTION_TYPE_ABILITY then id = 0 end
            if id and id > 0 then
                local text = PlainText(GetAbilityDescription(id, nil, "player"))
                if ReachesGroup(text) then AddMajorMinor(text, into) end
            end
        end
    end
end

local function BonusCooldowns(text, setName, into)
    text = PlainText(text)
    local cd = tonumber(string.match(text, "once every (%d+%.?%d*) second"))
    local dur = tonumber(string.match(text, "for (%d+%.?%d*) second"))
    if not cd or not dur or dur >= cd then return end
    into[setName] = { dur = dur, cd = cd }
    for _, kind in ipairs({ "Major %u%a+", "Minor %u%a+" }) do
        for name in string.gmatch(text, kind) do into[name] = { dur = dur, cd = cd } end
    end
end

-- 1.0.49: pieces are counted per set over both bars (body and jewelry + the better bar's weapons,
-- a two-handed weapon = 2), so a set finished by a back bar weapon counts its bonuses even when
-- the clock starts on the front bar. Perfected and normal pieces of a set are counted together.
local FRONT = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BACK = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

local function WornSets()
    local sets, limits, group = {}, {}, {}
    local found, order = {}, {}
    for _, slot in ipairs(WORN_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local hasSet, setName, numBonuses, _, _, setId = GetItemLinkSetInfo(link, true)
            if hasSet then
                local base = GetItemSetUnperfectedSetId(setId)
                local perfected = base > 0
                local key = perfected and base or setId
                local f = found[key]
                if not f then
                    f = { link = link, bonuses = numBonuses, n = { body = 0, front = 0, back = 0 },
                          p = { body = 0, front = 0, back = 0 } }
                    found[key] = f; order[#order + 1] = f
                end
                sets[Plain(setName)] = true
                if perfected then sets[Plain(GetItemSetName(base))] = true end
                if not f.name then
                    if perfected then f.name = Plain(GetItemSetName(base)) else f.name = Plain(setName) end
                end
                local weight = GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1
                local part = FRONT[slot] and "front" or BACK[slot] and "back" or "body"
                f.n[part] = f.n[part] + weight
                if perfected then f.p[part] = f.p[part] + weight end
            end
        end
    end
    for _, f in ipairs(order) do
        local all = f.n.body + math.max(f.n.front, f.n.back)
        local perf = f.p.body + math.max(f.p.front, f.p.back)
        for index = 1, f.bonuses do
            local need, text, perfectedBonus = GetItemLinkSetBonusInfo(f.link, true, index)
            if text and (perfectedBonus and perf or all) >= need then
                BonusCooldowns(text, f.name, limits)
                local plain = PlainText(text)
                if ReachesGroup(plain) then
                    group[f.name] = true
                    AddMajorMinor(plain, group)
                end
            end
        end
    end
    SkillGroupBuffs(group)
    return sets, limits, group
end

-- The boss tag whose name is `name`, or nil.
local function BossTag(name)
    for _, tag in ipairs(TT.BOSS_TAGS) do
        if DoesUnitExist(tag) and Plain(GetUnitName(tag)) == name then return tag end
    end
    return nil
end

local function HasMyTaunt(tag)
    for index = 1, GetNumBuffs(tag) do
        local _, _, _, _, _, _, _, _, _, _, abilityId, _, byMe = GetUnitBuffInfo(tag, index)
        if byMe and TAUNT[abilityId] then return true end
    end
    return false
end

-- The first boss your taunt is on, or nil.
local function TauntedBoss()
    for _, tag in ipairs(TT.BOSS_TAGS) do
        if DoesUnitExist(tag) and not IsUnitDead(tag) and HasMyTaunt(tag) then return tag end
    end
    return nil
end

local Stop, Pass, Fail, ShowHud, HideHud, RefreshTest, ShowCard, Show, Hide
local test                       -- the test window (built at first /ftank test)

-- Your counted effects on a unit: name -> icon.
-- Your counted effects on a unit: name -> { icon, start } (start: when this one began, seconds).
local function ReadMine(tag, sets, setsOnly, into)
    for index = 1, GetNumBuffs(tag) do
        local name, started, _, _, _, icon, _, _, _, _, _, _, byMe = GetUnitBuffInfo(tag, index)
        if byMe then
            name = Plain(name)
            if (setsOnly and sets[name]) or (not setsOnly and Counts(name, sets)) then
                into[name] = { icon = icon, start = started }
            end
        end
    end
end

-- 2026.12.20.02 (Albert): synergies you give count like buffs and debuffs. A slotted skill whose
-- text offers a synergy is up for SYNERGY_MS after each cast of it (from your own casts: who
-- takes it is not reported). 100% = a fresh one every 20 seconds. English text only, as above.
local synergyGiver = {}          -- ability id -> true/false, worked out once per id
local function GivesSynergy(id)
    local known = synergyGiver[id]
    if known == nil then
        known = string.find(string.lower(PlainText(GetAbilityDescription(id, nil, "player"))), "synergy", 1, true) ~= nil
        synergyGiver[id] = known
    end
    return known
end

local function OnSlotUsed(_, slot)
    if not run or not run.startMs or slot < 3 or slot > 8 then return end
    local bar = GetActiveHotbarCategory()
    local kind, id = GetSlotType(slot, bar), GetSlotBoundId(slot, bar)
    if kind == ACTION_TYPE_CRAFTED_ABILITY then id = GetAbilityIdForCraftedAbilityId(id)
    elseif kind ~= ACTION_TYPE_ABILITY then return end
    if not id or id == 0 or not GivesSynergy(id) then return end
    local name = Plain(GetAbilityName(id))
    run.synergies[name] = { icon = GetAbilityIcon(id), last = GetFrameTimeMilliseconds() }
end

-- Every half second: which of your effects are up. Kept per sample, so the judging at the end
-- can use what the whole fight showed (1.0.47).
local function Sample(tag, now)
    run.samples = run.samples + 1
    local seen = {}
    ReadMine(tag, run.sets, false, seen)
    ReadMine("player", run.group, true, seen)
    for name, s in pairs(run.synergies) do
        if now - s.last <= SYNERGY_MS then seen[name] = { icon = s.icon } end
    end
    for name, info in pairs(seen) do
        local e = run.effects[name]
        if not e then
            e = { name = name, icon = info.icon, up = 0 }
            run.effects[name] = e
        end
        e.up = e.up + 1
    end
end

-- 1.0.47: share of the time an effect could be up that it was up (0 to 1). An effect a worn set
-- limits (BonusCooldowns) is judged against its most possible: up 12 s of every 15 s is 100%.
local function Judge(e, samples, limits)
    local share = samples > 0 and e.up / samples or 0
    local limit = limits and limits[e.name]
    if not limit then return share, nil end
    return math.min(1, share / (limit.dur / limit.cd)), limit
end

local function Tick()
    if not run then return end
    local now = GetFrameTimeMilliseconds()
    local c = Q.Checks()
    if not c.zone then return Fail(GetString(FURYSTANKTOOLS_YOU_LEFT_ASYLUM_SANCTORIUM)) end
    if not c.solo then return Fail(GetString(FURYSTANKTOOLS_SOMEONE_JOINED_YOU_A_GROUP_MEMBER)) end
    if not c.log then return Fail(GetString(FURYSTANKTOOLS_THE_ENCOUNTER_LOG_WAS_TURNED_OFF)) end

    if not run.startMs then
        -- Waiting for your first taunt on the boss: that starts the clock.
        local tag = TauntedBoss()
        if not tag then return end
        run.startMs = now
        run.boss = Plain(GetUnitName(tag))
        run.lastSeen = now
        run.sets, run.limits, run.group = WornSets()
        Q.StatsBegin(now)   -- 2026.12.10.01: page 2 of the card
        T.Alert(GetString(FURYSTANKTOOLS_QUALIFICATION_TEST_THE_CLOCK_IS_RUNNING), "info", 3000, run.boss, true)
        Say(string.format(GetString(FURYSTANKTOOLS_THE_CLOCK_STARTED_ON_HOLD_IT_FOR_10_00), run.boss))
        return
    end

    local at = now - run.startMs
    local tag = BossTag(run.boss)
    if not tag or IsUnitDead(tag) then return Fail(string.format(GetString(FURYSTANKTOOLS_BOSS_LEFT_THE_FIGHT_AT), run.boss, Clock(at))) end
    if HasMyTaunt(tag) then
        if run.downAt then
            local gap = now - run.downAt
            run.downMs = run.downMs + gap
            if gap > run.longest then run.longest = gap end
            run.downAt = nil
        end
        run.lastSeen = now
    else
        -- Down since the last check that saw it (the gap can be up to one check longer).
        run.downAt = run.downAt or run.lastSeen
        if now - run.downAt > DROP_MAX then
            return Fail(string.format(GetString(FURYSTANKTOOLS_YOUR_TAUNT_ON_WAS_DOWN_FOR), run.boss, Clock(run.downAt - run.startMs)))
        end
    end
    if IsUnitInCombat("player") then
        run.outAt = nil
    else
        run.outAt = run.outAt or now
        if now - run.outAt > OUT_MAX then return Fail(string.format(GetString(FURYSTANKTOOLS_THE_FIGHT_ENDED_AT_TIME), Clock(run.outAt - run.startMs))) end
    end
    Q.StatsTick(now, tag, TAUNT)
    run.ticks = run.ticks + 1
    if run.ticks % SAMPLE_EVERY == 0 then
        Sample(tag, now)
        Q.StatsSample()
    end
    if run.ticks % 10 == 0 then ShowHud(at) end
    if at >= NEED_MS then Pass(now) end
end

local function OnDeath(_, unitTag, isDead)
    if not run or unitTag ~= "player" or not isDead then return end
    if run.startMs then
        Fail(string.format(GetString(FURYSTANKTOOLS_YOU_DIED_AT_TIME), Clock(GetFrameTimeMilliseconds() - run.startMs)))
    else
        Fail(GetString(FURYSTANKTOOLS_YOU_DIED_BEFORE_THE_CLOCK_STARTED))
    end
end

-- 2026.12.10.01: for QualifyStats.lua (page 2)
function Q.TierName(tier) return TIERS[tier] end
Q.ClockText = Clock

function Q.Running()
    return run ~= nil
end

function Q.Start()
    if run then return end
    local c = Q.Checks()
    if not AllPass(c) then
        RefreshTest()
        return
    end
    run = { ticks = 0, samples = 0, effects = {}, sets = {}, limits = {}, group = {}, synergies = {}, downMs = 0, longest = 0 }
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Tick)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, OnSlotUsed)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED, OnDeath)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    Q.StatsArm()
    Say(GetString(FURYSTANKTOOLS_QUALIFICATION_TEST_STARTED_TAUNT_THE_BOSS))
    ShowHud(nil)
    RefreshTest(GetString(FURYSTANKTOOLS_STARTED_TAUNT_THE_BOSS_YOUR_FIRST))
    if test then Hide(test.win) end
end

Stop = function()
    if not run then return end
    run = nil
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED)
    Q.StatsStop()
    HideHud()
end

function Q.Cancel()
    if not run then return end
    Stop()
    Say(GetString(FURYSTANKTOOLS_QUALIFICATION_TEST_STOPPED))
    RefreshTest(GetString(FURYSTANKTOOLS_STOPPED_NOTHING_WAS_RECORDED))
    if test then Show(test.win) end
end

Fail = function(why)
    Stop()
    Say(string.format(GetString(FURYSTANKTOOLS_QUALIFICATION_TEST_FAILED_WHY), why))
    T.Alert(GetString(FURYSTANKTOOLS_QUALIFICATION_TEST_FAILED_2), "bad", 5000, why, true)
    RefreshTest(string.format(GetString(FURYSTANKTOOLS_FAILED_WHY), why))
    if test then Show(test.win) end
end

local function ByPct(a, b)
    if a.pct ~= b.pct then return a.pct > b.pct end
    return a.name < b.name
end

Pass = function(now)
    local r = run
    if r.downAt then r.downMs = r.downMs + (now - r.downAt) end
    local stats = Q.StatsFinish(now - r.startMs)   -- 2026.12.10.01: page 2
    Stop()
    local span = now - r.startMs
    local permille = math.floor((span - r.downMs) * 1000 / span + 0.5)
    local list = {}
    for _, e in pairs(r.effects) do
        local pct, limit = Judge(e, r.samples, r.limits)
        list[#list + 1] = { name = e.name, icon = e.icon, pct = pct, isSet = limit ~= nil,
                            cd = limit and limit.cd or nil, dur = limit and limit.dur or nil }
    end
    table.sort(list, ByPct)
    local adv, exp = 0, 0
    for _, e in ipairs(list) do
        if e.pct >= ADV_PCT then adv = adv + 1 end
        if e.pct >= EXP_PCT then exp = exp + 1 end
    end
    local tier = (exp >= EXP_N and 3) or (adv >= ADV_N and 2) or 1
    local sv = SV()
    sv.qualifyCount = (sv.qualifyCount or 0) + 1
    local card = {
        number = sv.qualifyCount, time = os.time(), tier = tier, permille = math.min(permille, 1000),
        count = tier == 3 and exp or adv, need = tier == 3 and EXP_PCT or ADV_PCT,
        account = GetDisplayName(), character = Plain(GetUnitName("player")), world = GetWorldName(),
        boss = r.boss, lengthMs = span, longestMs = r.longest, effects = list,
        version = TT.version, stats = stats,
        synergies = true,   -- 2026.12.20.02: synergies you gave were counted (older cards keep their note)
    }
    card.code = MakeCode(card)
    sv.qualifyCards = sv.qualifyCards or {}
    table.insert(sv.qualifyCards, 1, card)
    Q.TrimCards(sv.qualifyCards)
    Say(string.format(GetString(FURYSTANKTOOLS_QUALIFICATION_TEST_PASSED_THE_TEST_IS), TIERS[tier]))
    T.Alert(string.format(GetString(FURYSTANKTOOLS_QUALIFICATION_TEST_PASSED_TIER), TIERS[tier]), "good", 6000, GetString(FURYSTANKTOOLS_THE_TEST_IS_DONE_YOU_CAN), true)
    RefreshTest(string.format(GetString(FURYSTANKTOOLS_PASSED_TIER_YOUR_CARD_IS_SAVED), TIERS[tier]))
    -- 2026.12.10.06 (Albert): the card opens at the pass itself, not when combat ends, so you
    -- know the test is done and you can quit.
    ShowCard(card)
end

------------------------------------------------------------------------------
-- Small helpers for building windows
------------------------------------------------------------------------------
local function Label(name, parent, font, color, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(TT.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    return label
end

local function Tex(name, parent, file, w, h)
    local t = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    t:SetTexture(ART .. file)
    t:SetDimensions(w, h)
    t:SetDrawLayer(DL_CONTROLS)
    return t
end

-- A thin outline: four lines of `color` around (x, y, w, h) inside `parent`.
local function Outline(name, parent, x, y, w, h, color, alpha, size)
    size = size or 1
    local r, g, b = color:UnpackRGB()
    local sides = {
        { x, y, w, size }, { x, y + h - size, w, size }, { x, y, size, h }, { x + w - size, y, size, h },
    }
    local lines = {}
    for i, s in ipairs(sides) do
        local line = WINDOW_MANAGER:CreateControl(name .. i, parent, CT_TEXTURE)
        line:SetDrawLayer(DL_BACKGROUND)
        line:SetDrawLevel(3)
        line:SetColor(r, g, b, alpha or 1)
        line:SetDimensions(s[3], s[4])
        line:SetAnchor(TOPLEFT, parent, TOPLEFT, s[1], s[2])
        lines[i] = line
    end
    return lines
end

local function ShowLines(lines, on)
    for _, line in ipairs(lines) do line:SetHidden(not on) end
end

local function Fill(name, parent, x, y, w, h, color, alpha)
    local t = T.Rect(name, parent, color, DL_BACKGROUND, 2)
    t:SetAlpha(alpha or 1)
    t:SetDimensions(w, h)
    t:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    return t
end

local function NewWindow(name, w, h)
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(w, h)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    return win
end

Show = function(win)
    if win:IsHidden() then SCENE_MANAGER:ShowTopLevel(win) end
    T.OnTop(win)
end

Hide = function(win)
    SCENE_MANAGER:HideTopLevel(win)
end

------------------------------------------------------------------------------
-- While a test runs (1.0.45, Albert): the test window shrinks to a small box with the clock and a
-- Stop the test button, out of the way. Drag it anywhere; the place is remembered.
------------------------------------------------------------------------------
local hud

ShowHud = function(at)
    if not hud then
        hud = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Hud")
        hud:SetDimensions(250, 84)
        hud:SetMouseEnabled(true)
        hud:SetMovable(true)
        hud:SetClampedToScreen(true)
        T.SoftBack(hud)
        local pos = SV().qualifyBoxPos
        if pos then
            hud:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
        else
            hud:SetAnchor(TOP, GuiRoot, TOP, 0, 90)
        end
        hud:SetHandler("OnMoveStop", function(self)
            SV().qualifyBoxPos = { x = self:GetLeft(), y = self:GetTop() }
        end)
        hud.label = Label(NAME .. "HudText", hud, T.FONT_BODY, T.VIOLET, TEXT_ALIGN_CENTER)
        hud.label:SetDimensions(234, 24)
        hud.label:SetAnchor(TOP, hud, TOP, 0, 8)
        hud.stop = T.Button(NAME .. "HudStop", hud, GetString(FURYSTANKTOOLS_STOP_THE_TEST), function() Q.Cancel() end,
            GetString(FURYSTANKTOOLS_STOPS_THE_QUALIFICATION_TEST_NOTHING_IS), "danger")
        hud.stop:SetDimensions(170, 30)
        hud.stop:SetAnchor(BOTTOM, hud, BOTTOM, 0, -10)
    end
    if at then
        hud.label:SetText(string.format(GetString(FURYSTANKTOOLS_QUALIFICATION_10_00), Clock(at)))
    else
        hud.label:SetText(GetString(FURYSTANKTOOLS_TAUNT_THE_BOSS_TO_START))
    end
    if hud:IsHidden() then
        hud:SetHidden(false)
        T.OnTop(hud)
    end
end

HideHud = function()
    if hud then hud:SetHidden(true) end
end

------------------------------------------------------------------------------
-- The test window (/ftank test)
------------------------------------------------------------------------------

local CHECKS = {
    { key = "zone", yes = GetString(FURYSTANKTOOLS_IN_ASYLUM_SANCTORIUM), no = GetString(FURYSTANKTOOLS_NOT_IN_ASYLUM_SANCTORIUM) },
    { key = "vet", yes = GetString(FURYSTANKTOOLS_VETERAN_DIFFICULTY), no = GetString(FURYSTANKTOOLS_NOT_ON_VETERAN_DIFFICULTY) },
    { key = "solo", yes = GetString(FURYSTANKTOOLS_ALONE_NO_GROUP_NO_COMPANION_OUT), no = GetString(FURYSTANKTOOLS_NOT_ALONE_LEAVE_YOUR_GROUP_AND) },
    { key = "log", yes = GetString(FURYSTANKTOOLS_ENCOUNTER_LOG_IS_ON), no = GetString(FURYSTANKTOOLS_ENCOUNTER_LOG_IS_OFF) },
}

local FOR_TEXT = GetString(FURYSTANKTOOLS_FOR_VETERAN_TRIALS_ONLY_HARD_MODES)

local function BuildTest()
    if test then return end
    local W, H = 580, 860   -- 2026.12.20.02: 800 -> 860 for the synergies line
    local win = NewWindow(NAME .. "Test", W, H)
    local bg = WINDOW_MANAGER:CreateControl(NAME .. "TestBg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local title = Label(NAME .. "TestTitle", win, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 12)
    title:SetText(GetString(FURYSTANKTOOLS_QUALIFICATION_TEST))
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "TestClose", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() Hide(win) end)
    T.CloseTip(close)
    T.Window(win)
    test = { win = win, rows = {} }

    local intro = Label(NAME .. "TestIntro", win, T.FONT_BODY, T.SUB)
    intro:SetDimensions(W - 48, 0)
    intro:SetAnchor(TOPLEFT, win, TOPLEFT, 24, 64)
    intro:SetText(GetString(FURYSTANKTOOLS_HOLD_THE_BOSS_IN_VETERAN_ASYLUM))
    -- 1.0.50: who the test is for, and what each tier says about you
    local forHead = Label(NAME .. "TestForHead", win, T.FONT_HEADER, T.BLUE)
    forHead:SetAnchor(TOPLEFT, intro, BOTTOMLEFT, 0, 14)
    forHead:SetText(GetString(FURYSTANKTOOLS_WHAT_IT_SHOWS))
    local forText = Label(NAME .. "TestFor", win, T.FONT_SMALL, T.SUB)
    forText:SetDimensions(W - 48, 0)
    forText:SetAnchor(TOPLEFT, forHead, BOTTOMLEFT, 0, 6)
    forText:SetText(FOR_TEXT .. "\n\n" .. GetString(FURYSTANKTOOLS_SYNERGIES_COUNT_TOO))
    local head = Label(NAME .. "TestHead", win, T.FONT_HEADER, T.BLUE)
    head:SetAnchor(TOPLEFT, forText, BOTTOMLEFT, 0, 14)
    head:SetText(GetString(FURYSTANKTOOLS_BEFORE_YOU_START))
    -- 1.0.50: each line wraps instead of being cut; the next line starts under it
    local last, lastIsHead = head, true
    for i, check in ipairs(CHECKS) do
        local text = Label(NAME .. "TestCheck" .. i, win, T.FONT_BODY, T.TEXT)
        text:SetDimensions(W - 48 - 52 - (check.key == "log" and 140 or 0), 0)
        text:SetAnchor(TOPLEFT, last, BOTTOMLEFT, lastIsHead and 52 or 0, 8)
        local mark = Label(NAME .. "TestMark" .. i, win, T.FONT_BOLD, T.GOOD)
        mark:SetDimensions(44, 24)
        mark:SetAnchor(TOPRIGHT, text, TOPLEFT, -8, 0)
        test.rows[i] = { mark = mark, text = text, check = check }
        last, lastIsHead = text, false
    end
    test.logButton = T.Button(NAME .. "TestLog", win, GetString(FURYSTANKTOOLS_TURN_IT_ON), function()
        SetEncounterLogEnabled(true)
        RefreshTest()
    end, GetString(FURYSTANKTOOLS_TURNS_THE_GAME_S_ENCOUNTER_LOG))
    test.logButton:SetDimensions(120, 28)
    test.logButton:SetAnchor(TOPRIGHT, test.rows[4].text, TOPRIGHT, 140, -3)

    local rules = Label(NAME .. "TestRules", win, T.FONT_SMALL, T.SUB)
    rules:SetDimensions(W - 48, 0)
    rules:SetAnchor(TOPLEFT, last, BOTTOMLEFT, -52, 16)
    rules:SetText(GetString(FURYSTANKTOOLS_THE_TEST_FAILS_WHEN_YOU_DIE))

    test.status = Label(NAME .. "TestStatus", win, T.FONT_BODY, T.TEXT)
    test.status:SetDimensions(W - 48, 0)
    test.status:SetAnchor(TOPLEFT, rules, BOTTOMLEFT, 0, 14)

    test.start = T.Button(NAME .. "TestStart", win, GetString(FURYSTANKTOOLS_START_QUALIFICATION_TEST), function()
        if run then Q.Cancel() else Q.Start() end
    end, GetString(FURYSTANKTOOLS_STARTS_THE_TEST_ONLY_AFTER_THIS), "main")
    test.start:SetDimensions(250, 32)
    test.start:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 24, -20)
    test.card = T.Button(NAME .. "TestCard", win, GetString(FURYSTANKTOOLS_MY_CARDS), function() Q.ShowCards() end,
        GetString(FURYSTANKTOOLS_THE_LIST_OF_YOUR_QUALIFICATION_CARDS))
    test.card:SetDimensions(190, 32)
    test.card:SetAnchor(LEFT, test.start, RIGHT, 12, 0)
end

RefreshTest = function(status)
    if not test then return end
    if status then test.lastStatus = status end
    local c = Q.Checks()
    for _, row in ipairs(test.rows) do
        local ok = c[row.check.key]
        row.mark:SetText(ok and (GetString(FURYSTANKTOOLS_YES_3)) or GetString(FURYSTANKTOOLS_NO_2))
        row.mark:SetColor((ok and T.GOOD or T.ORANGE):UnpackRGBA())
        row.text:SetText(ok and row.check.yes or row.check.no)
    end
    test.logButton:SetHidden(c.log)
    local text = test.lastStatus
    if run then
        test.start:SetText(GetString(FURYSTANKTOOLS_STOP_THE_TEST))
        test.start:SetEnabled(true)
        text = text or GetString(FURYSTANKTOOLS_RUNNING)
    else
        test.start:SetText(GetString(FURYSTANKTOOLS_START_QUALIFICATION_TEST))
        local ready = AllPass(c)
        test.start:SetEnabled(ready)
        if not ready and not text then
            text = c.zone and GetString(FURYSTANKTOOLS_START_IS_OFF_UNTIL_EVERY_LINE)
                or string.format(GetString(FURYSTANKTOOLS_START_IS_OFF_UNTIL_EVERY_LINE_ZONE), ZoneId())
        end
    end
    test.status:SetText(text or GetString(FURYSTANKTOOLS_READY))
    local cards = SV().qualifyCards
    test.card:SetEnabled(cards ~= nil and cards[1] ~= nil)
end

function Q.ShowTest()
    T = TT.Theme
    BuildTest()
    test.lastStatus = nil
    RefreshTest()
    Show(test.win)
end

------------------------------------------------------------------------------
-- The card window
------------------------------------------------------------------------------
local cardWin
local CW, CH = 780, 1050
local ROWS = 8           -- effect rows shown (2 columns x 4)

local function BuildCard()
    if cardWin then return end
    local win = NewWindow(NAME .. "Card", CW, CH)
    T.SoftBack(win)
    T.KeepOnTop(win)
    T.FadeIn(win)
    local G = ZO_ColorDef:New("E8C66A")
    local GDK = ZO_ColorDef:New("8A7232")
    local c = { win = win, G = G }
    cardWin = c

    -- A soft gold glow behind the crest (1.0.46: our own art; the drawn fade showed as a solid block).
    local glow = Tex(NAME .. "CardGlow", win, "QualifyGlow.dds", 620, 330)
    glow:SetDrawLayer(DL_BACKGROUND)
    glow:SetDrawLevel(2)
    glow:SetAnchor(TOP, win, TOP, 0, 36)

    -- The gold double frame and its corners.
    Outline(NAME .. "CardFrameA", win, 22, 22, CW - 44, CH - 44, G, 0.55)
    Outline(NAME .. "CardFrameB", win, 29, 29, CW - 58, CH - 58, G, 0.22)
    local flips = { { TOPLEFT, 0, 1, 0, 1 }, { TOPRIGHT, 1, 0, 0, 1 }, { BOTTOMLEFT, 0, 1, 1, 0 }, { BOTTOMRIGHT, 1, 0, 1, 0 } }
    for i, f in ipairs(flips) do
        local corner = Tex(NAME .. "CardCorner" .. i, win, "QualifyCorner.dds", 72, 72)
        corner:SetTextureCoords(f[2], f[3], f[4], f[5])
        local x = (f[1] == TOPLEFT or f[1] == BOTTOMLEFT) and 16 or -16
        local y = (f[1] == TOPLEFT or f[1] == TOPRIGHT) and 16 or -16
        corner:SetAnchor(f[1], win, f[1], x, y)
    end

    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "CardClose", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -40, 40)
    close:SetHandler("OnClicked", function() Hide(win) end)
    T.CloseTip(close)

    local small = "$(ANTIQUE_FONT)|15|soft-shadow-thin"
    c.brand = Label(NAME .. "CardBrand", win, small, T.SUB)
    c.brand:SetText("FURY'S TANK TOOLSET")
    c.number = Label(NAME .. "CardNumber", win, small, T.SUB, TEXT_ALIGN_RIGHT)
    c.number:SetAnchor(TOPRIGHT, win, TOPRIGHT, -80, 50)
    c.brand:SetAnchor(TOPRIGHT, c.number, BOTTOMRIGHT, 0, 2)
    -- 2026.12.10.01: two pages, the card and the tank stats (QualifyStats.lua)
    c.tab1 = T.Button(NAME .. "CardTab1", win, GetString(FURYSTANKTOOLS_N1_CARD), function() end, GetString(FURYSTANKTOOLS_PAGE_1_THE_QUALIFICATION_CARD_THIS))
    c.tab1:SetDimensions(90, 28)
    c.tab1:SetAnchor(TOPLEFT, win, TOPLEFT, 96, 42)
    c.tab1:SetEnabled(false)
    c.tab2 = T.Button(NAME .. "CardTab2", win, GetString(FURYSTANKTOOLS_N2_STATS), function() Q.ShowPage(2) end,
        GetString(FURYSTANKTOOLS_PAGE_2_YOUR_TANK_STATS_FROM))
    c.tab2:SetDimensions(90, 28)
    c.tab2:SetAnchor(LEFT, c.tab1, RIGHT, 6, 0)
    -- 2026.12.10.08 (Albert): keep your best cards, and open any of them.
    c.list = T.Button(NAME .. "CardList", win, GetString(FURYSTANKTOOLS_MY_CARDS), function() Q.ShowCards() end,
        GetString(FURYSTANKTOOLS_THE_LIST_OF_YOUR_QUALIFICATION_CARDS))
    c.list:SetDimensions(186, 28)
    c.list:SetAnchor(TOPLEFT, c.tab1, BOTTOMLEFT, 0, 6)
    c.keep = T.Button(NAME .. "CardKeep", win, GetString(FURYSTANKTOOLS_KEEP_THIS_CARD), function() Q.ToggleKeep(c.card) end)
    c.keep:SetDimensions(186, 28)
    c.keep:SetAnchor(TOPLEFT, c.list, BOTTOMLEFT, 0, 6)
    T.Tip(c.keep, function()
        local card = c.card
        if card and card.keep then return GetString(FURYSTANKTOOLS_KEPT_NEW_PASSES_NEVER_PUSH_THIS) end
        if KeptCount() >= KEEP_MAX then
            return string.format(GetString(FURYSTANKTOOLS_YOU_KEEP_CARDS_ALREADY_THE_MOST), KEEP_MAX)
        end
        return string.format(GetString(FURYSTANKTOOLS_KEEPS_THIS_CARD_NEW_PASSES_NEVER), KEEP_MAX, KEEP_CARDS)
    end)

    -- Crest with the tier's diamonds on the shield.
    c.crest = Tex(NAME .. "CardCrest", win, "QualifyCrest.dds", 190, 190)
    c.crest:SetAnchor(TOP, win, TOP, 0, 62)
    c.pips = {}
    for i = 1, 3 do
        local pip = Tex(NAME .. "CardPip" .. i, win, "QualifyPip.dds", 26, 26)
        pip:SetDrawLevel(2)
        c.pips[i] = pip
    end
    c.kind = Label(NAME .. "CardKind", win, "$(ANTIQUE_FONT)|22|soft-shadow-thick", T.SUB, TEXT_ALIGN_CENTER)
    c.kind:SetDimensions(CW - 120, 28)
    c.kind:SetAnchor(TOP, c.crest, BOTTOM, 0, 0)
    c.kind:SetText(GetString(FURYSTANKTOOLS_QUALIFICATION_CARD))
    c.tier = Label(NAME .. "CardTier", win, "$(ANTIQUE_FONT)|60|soft-shadow-thick", G, TEXT_ALIGN_CENTER)
    -- 1.0.46: sized by its text (a fixed width cut "ADVANCED" short).
    c.tier:SetAnchor(TOP, c.kind, BOTTOM, 0, 0)
    for i, side in ipairs({ -1, 1 }) do
        local rule = WINDOW_MANAGER:CreateControl(NAME .. "CardRule" .. i, win, CT_TEXTURE)
        rule:SetDrawLayer(DL_CONTROLS)
        rule:SetDimensions(110, 2)
        if side < 0 then
            rule:SetAnchor(RIGHT, c.tier, LEFT, -6, 4)
            T.Corners(rule, G, 0, 1, 0, 1)
        else
            rule:SetAnchor(LEFT, c.tier, RIGHT, 6, 4)
            T.Corners(rule, G, 1, 0, 1, 0)
        end
    end
    c.who = Label(NAME .. "CardWho", win, "$(ANTIQUE_FONT)|24|soft-shadow-thick", T.TEXT, TEXT_ALIGN_CENTER)
    c.who:SetDimensions(CW - 120, 30)
    c.who:SetAnchor(TOP, c.tier, BOTTOM, 0, 2)
    c.where = Label(NAME .. "CardWhere", win, "$(ANTIQUE_FONT)|16|soft-shadow-thin", T.SUB, TEXT_ALIGN_CENTER)
    c.where:SetDimensions(CW - 120, 22)
    c.where:SetAnchor(TOP, c.who, BOTTOM, 0, 2)

    -- Three framed numbers.
    local tileY, tileW, tileH, gap = 430, 204, 112, 18
    local left = (CW - 3 * tileW - 2 * gap) / 2
    c.tiles = {}
    for i = 1, 3 do
        local x = left + (i - 1) * (tileW + gap)
        Fill(NAME .. "CardTileBg" .. i, win, x, tileY, tileW, tileH, T.SELECT, 0.55)
        Outline(NAME .. "CardTileEdge" .. i, win, x, tileY, tileW, tileH, G, 0.45)
        local head = Label(NAME .. "CardTileHead" .. i, win, "$(ANTIQUE_FONT)|15|soft-shadow-thick", G, TEXT_ALIGN_CENTER)
        head:SetDimensions(tileW, 20)
        head:SetAnchor(TOPLEFT, win, TOPLEFT, x, tileY + 8)
        local value = Label(NAME .. "CardTileValue" .. i, win, "$(ANTIQUE_FONT)|42|soft-shadow-thick", T.TEXT, TEXT_ALIGN_CENTER)
        value:SetDimensions(tileW, 50)
        value:SetAnchor(TOPLEFT, win, TOPLEFT, x, tileY + 28)
        local note = Label(NAME .. "CardTileNote" .. i, win, "$(ANTIQUE_FONT)|15|soft-shadow-thin", T.SUB, TEXT_ALIGN_CENTER)
        note:SetDimensions(tileW, 20)
        note:SetAnchor(TOPLEFT, win, TOPLEFT, x, tileY + 82)
        c.tiles[i] = { head = head, value = value, note = note }
    end

    -- Your buffs and debuffs: two columns, icon, name, %, bar.
    local effY = tileY + tileH + 22
    c.effHead = Label(NAME .. "CardEffHead", win, T.FONT_HEADER, T.BLUE)
    c.effHead:SetAnchor(TOPLEFT, win, TOPLEFT, 64, effY)
    local effLine = WINDOW_MANAGER:CreateControl(NAME .. "CardEffLine", win, CT_TEXTURE)
    effLine:SetDrawLayer(DL_CONTROLS)
    effLine:SetDimensions(200, 1)
    effLine:SetAnchor(LEFT, c.effHead, RIGHT, 12, 2)
    T.FadeRight(effLine, T.BLUE, 0.5)
    c.rows = {}
    local colW, rowH = (CW - 128 - 30) / 2, 44
    for i = 1, ROWS do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = 64 + col * (colW + 30), effY + 34 + row * rowH
        local base = NAME .. "CardEff" .. i
        local icon = WINDOW_MANAGER:CreateControl(base .. "Icon", win, CT_TEXTURE)
        icon:SetDrawLayer(DL_CONTROLS)
        icon:SetDimensions(34, 34)
        icon:SetAnchor(TOPLEFT, win, TOPLEFT, x, y)
        local edge = Outline(base .. "IconEdge", win, x - 1, y - 1, 36, 36, GDK, 1)
        local name = Label(base .. "Name", win, "$(ANTIQUE_FONT)|17|soft-shadow-thin", T.TEXT)
        name:SetDimensions(colW - 44 - 56, 22)
        name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        name:SetAnchor(TOPLEFT, win, TOPLEFT, x + 44, y)
        local pct = Label(base .. "Pct", win, "$(ANTIQUE_FONT)|17|soft-shadow-thick", T.TEXT, TEXT_ALIGN_RIGHT)
        pct:SetDimensions(56, 22)
        pct:SetAnchor(TOPLEFT, win, TOPLEFT, x + colW - 56, y)
        local track = Fill(base .. "Track", win, x + 44, y + 26, colW - 44, 5, T.HOVER, 1)
        local bar = WINDOW_MANAGER:CreateControl(base .. "Bar", win, CT_TEXTURE)
        bar:SetDrawLayer(DL_CONTROLS)
        bar:SetAnchor(TOPLEFT, win, TOPLEFT, x + 44, y + 26)
        T.Corners(bar, T.ESO and T.SUB or T.VIOLET, 0.8, 1, 0.8, 1)   -- 2026.12.19.04: ESO accent is white
        c.rows[i] = { icon = icon, name = name, pct = pct, track = track, bar = bar, width = colW - 44, edge = edge }
    end
    c.effNote = Label(NAME .. "CardEffNote", win, "$(ANTIQUE_FONT)|14|soft-shadow-thin", T.MUTED)
    c.effNote:SetDimensions(CW - 128, 40)
    c.effNote:SetAnchor(TOPLEFT, win, TOPLEFT, 64, effY + 34 + 4 * rowH)

    -- The tier ladder.
    local ladY, ladW, ladH = effY + 34 + 4 * rowH + 44, 204, 58
    c.ladder = {}
    for i = 1, 3 do
        local x = left + (i - 1) * (ladW + gap)
        local bg = Fill(NAME .. "CardLadderBg" .. i, win, x, ladY, ladW, ladH, G, 0.08)
        local pips = {}
        for p = 1, i do
            local pip = Tex(NAME .. "CardLadderPip" .. i .. p, win, "QualifyPip.dds", 18, 18)
            pip:SetAnchor(TOP, win, TOPLEFT, x + ladW / 2 + (p - (i + 1) / 2) * 22, ladY + 8)
            pips[p] = pip
        end
        local text = Label(NAME .. "CardLadderText" .. i, win, "$(ANTIQUE_FONT)|16|soft-shadow-thin", T.MUTED, TEXT_ALIGN_CENTER)
        text:SetDimensions(ladW, 22)
        text:SetAnchor(TOPLEFT, win, TOPLEFT, x, ladY + 30)
        -- Two outlines: faint for the others, gold for this card's tier.
        local faint = Outline(NAME .. "CardLadderFaint" .. i, win, x, ladY, ladW, ladH, T.MUTED, 0.35)
        local gold = Outline(NAME .. "CardLadderGold" .. i, win, x, ladY, ladW, ladH, G, 1, 2)
        c.ladder[i] = { bg = bg, pips = pips, text = text, faint = faint, gold = gold }
    end

    -- 1.0.46: why this card is not the next tier up (nothing on an Expert card).
    c.why = Label(NAME .. "CardWhy", win, "$(ANTIQUE_FONT)|16|soft-shadow-thin", T.WARN, TEXT_ALIGN_CENTER)
    c.why:SetDimensions(CW - 128, 0)
    c.why:SetAnchor(TOP, win, TOP, 0, ladY + ladH + 8)

    -- Footer: seal, verify code, and the two buttons stacked on the right.
    local footY = ladY + ladH + 58
    c.seal = Tex(NAME .. "CardSeal", win, "QualifySeal.dds", 64, 64)
    c.seal:SetAnchor(TOPLEFT, win, TOPLEFT, 60, footY + 4)
    local verifyHead = Label(NAME .. "CardVerifyHead", win, "$(ANTIQUE_FONT)|14|soft-shadow-thin", T.MUTED)
    verifyHead:SetAnchor(TOPLEFT, c.seal, TOPRIGHT, 14, 0)
    verifyHead:SetText(GetString(FURYSTANKTOOLS_VERIFY_IN_GAME_FTANK_VERIFY_CODE))
    c.code = Label(NAME .. "CardCode", win, "$(ANTIQUE_FONT)|22|soft-shadow-thick", T.SUB)
    c.code:SetAnchor(TOPLEFT, verifyHead, BOTTOMLEFT, 0, 2)
    c.checks = Label(NAME .. "CardChecks", win, "$(ANTIQUE_FONT)|14|soft-shadow-thin", T.SUB)
    c.checks:SetAnchor(TOPLEFT, c.code, BOTTOMLEFT, 0, 2)
    c.copy = T.Button(NAME .. "CardCopy", win, GetString(FURYSTANKTOOLS_COPY_FOR_DISCORD), function() Q.CopyDiscord(c.card) end,
        GetString(FURYSTANKTOOLS_OPENS_ONE_DISCORD_POST_THAT_SUMS), "main")
    c.copy:SetDimensions(170, 30)
    c.copy:SetAnchor(TOPRIGHT, win, TOPRIGHT, -60, footY)
    c.done = T.Button(NAME .. "CardDone", win, GetString(SI_DIALOG_CLOSE), function() Hide(win) end, GetString(FURYSTANKTOOLS_CLOSES_THE_CARD_FTANK_CARD_OPENS))
    c.done:SetDimensions(130, 30)
    c.done:SetAnchor(TOP, c.copy, BOTTOM, 0, 6)
end

local function Pct(p)
    return string.format("%d%%", math.floor(p * 100 + 0.5))
end

local function TauntText(permille)
    if permille >= 1000 then return "100%" end
    return string.format("%.1f%%", permille / 10)
end

local function Who(card)
    local account = T.Account(card.account)
    if card.character and card.character ~= "" then return account .. "  ·  " .. card.character end
    return account
end

local function Kept(card)
    local list = {}
    for _, e in ipairs(card.effects or {}) do
        if e.pct >= ADV_PCT then list[#list + 1] = e end
    end
    return list
end

-- Why a card is not the next tier up: "" on an Expert card.
function Q.WhyNot(card)
    if card.tier >= 3 then return "" end
    local nextTier = card.tier + 1
    local need, pct = (nextTier == 3 and EXP_N or ADV_N), (nextTier == 3 and EXP_PCT or ADV_PCT)
    local have, close = 0, {}
    for _, e in ipairs(card.effects or {}) do
        if e.pct >= pct then
            have = have + 1
        elseif #close < 3 then
            close[#close + 1] = string.format("%s %s", e.name, Pct(e.pct))
        end
    end
    if #close > 0 then
        return string.format(GetString(FURYSTANKTOOLS_NOT_IT_NEEDS_EFFECTS_CLOSEST),
            TIERS[nextTier], need, Pct(pct), have, table.concat(close, ", "))
    end
    return string.format(GetString(FURYSTANKTOOLS_NOT_IT_NEEDS_EFFECTS),
        TIERS[nextTier], need, Pct(pct), have)
end

ShowCard = function(card)
    T = TT.Theme
    BuildCard()
    local c = cardWin
    c.card = card
    c.number:SetText(string.format(GetString(FURYSTANKTOOLS_CARD_NO_V), card.number, card.version or TT.version))
    for i = 1, 3 do
        local pip = c.pips[i]
        pip:SetHidden(i > card.tier)
        pip:ClearAnchors()
        pip:SetAnchor(CENTER, c.crest, CENTER, (i - (card.tier + 1) / 2) * 30, -8)
    end
    c.tier:SetText(zo_strupper(TIERS[card.tier]))
    c.who:SetText(Who(card))
    local world = string.gsub(card.world or "", " Megaserver$", "")
    c.where:SetText(string.format(GetString(FURYSTANKTOOLS_VETERAN_ASYLUM_SANCTORIUM), card.boss or "", world, T.DateTime(card.time)))
    local tiles = {
        { "HELD", Clock(card.lengthMs), GetString(FURYSTANKTOOLS_N10_00_NEEDED) },
        { "TAUNT", TauntText(card.permille), GetString(FURYSTANKTOOLS_NO_GAP_OVER_HALF_A_SECOND) },
        { "DEATHS", "0", GetString(FURYSTANKTOOLS_STOOD_THE_WHOLE_FIGHT) },
    }
    for i, t in ipairs(tiles) do
        c.tiles[i].head:SetText(t[1])
        c.tiles[i].value:SetText(t[2])
        c.tiles[i].note:SetText(t[3])
    end
    local kept = Kept(card)
    local ex, adv = 0, 0
    for _, e in ipairs(kept) do
        adv = adv + 1
        if e.pct >= EXP_PCT then ex = ex + 1 end
    end
    c.effHead:SetText(string.format(GetString(FURYSTANKTOOLS_KEPT_UP_BY_YOU_AT_80), ex, adv))
    local shown = card.effects or {}
    local anySet = false
    for i, row in ipairs(c.rows) do
        local e = shown[i]
        local on = e ~= nil
        row.icon:SetHidden(not on)
        row.name:SetHidden(not on)
        row.pct:SetHidden(not on)
        row.track:SetHidden(not on)
        row.bar:SetHidden(not on or e.pct <= 0)
        ShowLines(row.edge, on)
        if on then
            row.icon:SetTexture(e.icon or "")
            row.name:SetText(e.name .. (e.isSet and " *" or ""))
            if e.isSet then anySet = true end
            row.pct:SetText(Pct(e.pct))
            local color = e.pct >= EXP_PCT and T.TEXT or (e.pct >= ADV_PCT and T.SUB or T.MUTED)
            row.name:SetColor(color:UnpackRGBA())
            row.pct:SetColor(color:UnpackRGBA())
            row.bar:SetDimensions(math.max(1, row.width * math.min(e.pct, 1)), 5)
        end
    end
    local note = GetString(FURYSTANKTOOLS_ONLY_EFFECTS_YOU_PUT_UP_COUNT)
    if #shown == 0 then
        note = GetString(FURYSTANKTOOLS_NO_BUFFS_OR_DEBUFFS_ONLY_EFFECTS)   -- no effects shown, so no set either
    elseif anySet then
        note = GetString(FURYSTANKTOOLS_ONLY_EFFECTS_YOU_PUT_UP_COUNT_A_WORN_SET)
    end
    if card.synergies then   -- 2026.12.20.02: cards that counted the synergies you gave say so
        note = GetString(FURYSTANKTOOLS_ONLY_EFFECTS_SYN)
        if #shown == 0 then
            note = GetString(FURYSTANKTOOLS_NO_EFFECTS_SYN)
        elseif anySet then
            note = GetString(FURYSTANKTOOLS_ONLY_EFFECTS_SYN_WORN_SET)
        end
    end
    c.effNote:SetText(note)
    for i = 1, 3 do
        local l = c.ladder[i]
        local this = i == card.tier
        local earned = i <= card.tier
        ShowLines(l.gold, this)
        ShowLines(l.faint, not this)
        l.bg:SetAlpha(this and 0.10 or 0.03)
        l.text:SetText(string.format(GetString(this and FURYSTANKTOOLS_TIER_THIS_CARD or (earned and FURYSTANKTOOLS_TIER_EARNED or FURYSTANKTOOLS_TIER_NOT_EARNED)), TIERS[i]))
        l.text:SetColor((this and c.G or (earned and T.SUB or T.MUTED)):UnpackRGBA())
        for _, pip in ipairs(l.pips) do pip:SetAlpha(earned and 1 or 0.3) end
    end
    c.why:SetText(Q.WhyNot(card))
    c.code:SetText(card.code)
    c.checks:SetText(GetString(FURYSTANKTOOLS_VETERAN_SOLO_NO_COMPANION_ENCOUNTER_LOG))
    -- Cards from before 2026.12.10.01 have no page 2.
    c.tab2:SetEnabled(card.stats ~= nil)
    Q.RefreshKeep()
    Q.HideStats()
    Show(c.win)
end

-- 2026.12.10.08: the card's Keep button.
function Q.RefreshKeep()
    if not cardWin or not cardWin.card then return end
    local card = cardWin.card
    local n = KeptCount()
    if card.keep then
        cardWin.keep:SetText(string.format(GetString(FURYSTANKTOOLS_KEPT_OF), n, KEEP_MAX))
        cardWin.keep:SetEnabled(true)
    else
        cardWin.keep:SetText(GetString(FURYSTANKTOOLS_KEEP_THIS_CARD))
        cardWin.keep:SetEnabled(n < KEEP_MAX)
    end
end

function Q.ToggleKeep(card)
    if not card then return end
    if card.keep then
        card.keep = nil   -- trimmed at the next pass, not now (it may be the card on screen)
    elseif KeptCount() < KEEP_MAX then
        card.keep = true
    end
    Q.RefreshKeep()
    Q.RefreshCards()
end

-- 2026.12.10.01: turn the page. The new page opens where the old one was.
function Q.ShowPage(page)
    T = TT.Theme
    if page == 2 then
        if not cardWin or not cardWin.card then return end
        local x, y = cardWin.win:GetCenter()
        if Q.ShowStats(cardWin.card, x, y) then Hide(cardWin.win) end
    else
        local x, y = Q.StatsCenter()
        Q.HideStats()
        if cardWin and cardWin.card then
            ShowCard(cardWin.card)
            if x then
                cardWin.win:ClearAnchors()
                cardWin.win:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
            end
        end
    end
end

------------------------------------------------------------------------------
-- My cards (2026.12.10.08, Albert): the cards you keep, then your newest. Click one to open it.
------------------------------------------------------------------------------
local listWin
local LW = 640
local LROW = 30
local LCOLS = { { x = 20, w = 26 }, { x = 50, w = 110 }, { x = 160, w = 100 }, { x = 262, w = 70 },
                { x = 334, w = 120 }, { x = 456, w = 170 } }

local function BuildList()
    if listWin then return end
    local win = NewWindow(NAME .. "List", LW, 200)
    local bg = WINDOW_MANAGER:CreateControl(NAME .. "ListBg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local title = Label(NAME .. "ListTitle", win, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 12)
    title:SetText(GetString(FURYSTANKTOOLS_MY_QUALIFICATION_CARDS))
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "ListClose", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() Hide(win) end)
    T.CloseTip(close)
    T.Window(win)
    local hint = Label(NAME .. "ListHint", win, T.FONT_SMALL, T.SUB)
    hint:SetDimensions(LW - 40, 0)
    hint:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 60)
    hint:SetText(string.format(GetString(FURYSTANKTOOLS_CLICK_A_CARD_TO_OPEN_IT), KEEP_MAX, KEEP_CARDS))
    listWin = { win = win, hint = hint, rows = {}, heads = {} }
end

local function ListHead(index)
    local head = listWin.heads[index]
    if not head then
        head = Label(NAME .. "ListHead" .. index, listWin.win, T.FONT_HEADER, T.BLUE)
        listWin.heads[index] = head
    end
    return head
end

local function ListRow(index)
    local row = listWin.rows[index]
    if row then return row end
    local win = listWin.win
    local ctl = WINDOW_MANAGER:CreateControl(NAME .. "ListRow" .. index, win, CT_CONTROL)
    ctl:SetDimensions(LW - 40, LROW)
    ctl:SetMouseEnabled(true)
    local hover = T.Rect(NAME .. "ListRowHover" .. index, ctl, T.SUB, DL_BACKGROUND, 5)
    hover:SetAnchorFill(ctl)
    hover:SetAlpha(0.12)
    hover:SetHidden(true)
    row = { ctl = ctl, cells = {} }
    for i, col in ipairs(LCOLS) do
        local cell = Label(NAME .. "ListRow" .. index .. "C" .. i, ctl, T.FONT_BODY, T.TEXT)
        cell:SetDimensions(col.w, LROW)
        cell:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        cell:SetAnchor(TOPLEFT, ctl, TOPLEFT, col.x - 20, 0)
        row.cells[i] = cell
    end
    T.Tip(ctl, GetString(FURYSTANKTOOLS_OPENS_THIS_CARD))
    ctl:SetHandler("OnMouseEnter", function() hover:SetHidden(false) end, "FurysTankToolsHover")
    ctl:SetHandler("OnMouseExit", function() hover:SetHidden(true) end, "FurysTankToolsHover")
    ctl:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT and row.card then
            Hide(listWin.win)
            ShowCard(row.card)
        end
    end)
    listWin.rows[index] = row
    return row
end

local function FillRow(row, card)
    row.card = card
    local need = card.need or ADV_PCT
    local values = {
        card.keep and "*" or "",
        string.format(GetString(FURYSTANKTOOLS_NO_3), card.number or 0),
        TIERS[card.tier] or "",
        TauntText(card.permille or 0),
        string.format("%d at %d%%", card.count or 0, math.floor(need * 100 + 0.5)),
        T.DateTime(card.time),
    }
    for i, cell in ipairs(row.cells) do
        cell:SetText(values[i])
        cell:SetColor(((i == 1 and card.keep) and T.WARN or T.TEXT):UnpackRGBA())
    end
end

function Q.RefreshCards()
    if not listWin or listWin.win:IsHidden() then return end
    local cards = SV().qualifyCards or {}
    local kept, recent = {}, {}
    for _, card in ipairs(cards) do
        if card.keep then kept[#kept + 1] = card else recent[#recent + 1] = card end
    end
    for _, row in ipairs(listWin.rows) do row.ctl:SetHidden(true) row.card = nil end
    for _, head in ipairs(listWin.heads) do head:SetHidden(true) end
    local y = 60 + listWin.hint:GetTextHeight() + 12
    local rowIndex, headIndex = 0, 0
    local function Group(title, list)
        if #list == 0 then return end
        headIndex = headIndex + 1
        local head = ListHead(headIndex)
        head:ClearAnchors()
        head:SetAnchor(TOPLEFT, listWin.win, TOPLEFT, 20, y)
        head:SetText(title)
        head:SetHidden(false)
        y = y + 32
        for _, card in ipairs(list) do
            rowIndex = rowIndex + 1
            local row = ListRow(rowIndex)
            row.ctl:ClearAnchors()
            row.ctl:SetAnchor(TOPLEFT, listWin.win, TOPLEFT, 20, y)
            row.ctl:SetHidden(false)
            FillRow(row, card)
            y = y + LROW
        end
        y = y + 8
    end
    Group(string.format(GetString(FURYSTANKTOOLS_KEPT_OF_2), #kept, KEEP_MAX), kept)
    Group(GetString(FURYSTANKTOOLS_NEWEST), recent)
    if #cards == 0 then
        headIndex = headIndex + 1
        local head = ListHead(headIndex)
        head:ClearAnchors()
        head:SetAnchor(TOPLEFT, listWin.win, TOPLEFT, 20, y)
        head:SetText(GetString(FURYSTANKTOOLS_NO_CARDS_YET_FTANK_TEST_OPENS))
        head:SetHidden(false)
        y = y + 32
    end
    listWin.win:SetDimensions(LW, y + 20)
end

function Q.ShowCards()
    T = TT.Theme
    BuildList()
    Show(listWin.win)
    Q.RefreshCards()
end

function Q.ShowLastCard()
    T = TT.Theme
    local cards = SV().qualifyCards
    if not cards or not cards[1] then
        Say(GetString(FURYSTANKTOOLS_NO_QUALIFICATION_CARD_YET_FTANK_TEST))
        return
    end
    ShowCard(cards[1])
end

------------------------------------------------------------------------------
-- Copy text (for Discord) and the verify result: one text window
------------------------------------------------------------------------------
local textWin

local function BuildText()
    if textWin then return end
    local W, H = 640, 520
    local win = NewWindow(NAME .. "Text", W, H)
    local bg = WINDOW_MANAGER:CreateControl(NAME .. "TextBg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local title = Label(NAME .. "TextTitle", win, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 12)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "TextClose", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() Hide(win) end)
    T.CloseTip(close)
    T.Window(win)
    local hint = Label(NAME .. "TextHint", win, T.FONT_SMALL, T.SUB)
    hint:SetDimensions(W - 40, 0)
    hint:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 60)
    local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "TextBoxBg", win, "ZO_MultiLineEditBackdrop_Keyboard")
    boxBg:SetAnchor(TOPLEFT, hint, BOTTOMLEFT, 0, 8)
    boxBg:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -60)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "TextBox", boxBg, "ZO_DefaultEditMultiLineForBackdrop")
    box:SetFont(T.FONT_BODY)
    box:SetMultiLine(true)
    box:SetNewLineEnabled(true)
    box:SetMaxInputChars(4000)
    T.SkinEdit(boxBg, box)
    local select = T.Button(NAME .. "TextSelect", win, GetString(FURYSTANKTOOLS_SELECT_ALL), function()
        box:TakeFocus()
        box:SelectAll()
    end, GetString(FURYSTANKTOOLS_SELECTS_ALL_THE_TEXT_THEN_PRESS))
    select:SetDimensions(140, 30)
    select:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -18)
    textWin = { win = win, title = title, hint = hint, box = box, select = select }
end

local function ShowText(title, hint, text, selectable)
    T = TT.Theme
    BuildText()
    textWin.title:SetText(title)
    textWin.hint:SetText(hint)
    textWin.box:SetText(text)
    textWin.select:SetHidden(not selectable)
    Show(textWin.win)
    if selectable then
        textWin.box:TakeFocus()
        textWin.box:SelectAll()
    end
end

Q.ShowText = ShowText

-- 2026.12.10.04: the card's copy is the one Discord post (QualifyStats.lua).
function Q.CopyCard(card)
    Q.CopyDiscord(card)
end

function Q.Verify(args)
    T = TT.Theme
    local code, account = string.match(args or "", "^%s*(%S+)%s+(@%S+)%s*$")
    if not code then
        Say(GetString(FURYSTANKTOOLS_TYPE_FTANK_VERIFY_CODE_ACCOUNT_WITH))
        return
    end
    local card, why = ReadCode(code, account)
    if not card then
        local text = why == "mismatch"
            and string.format(GetString(FURYSTANKTOOLS_THIS_CODE_DOES_NOT_MATCH_THE_CARD_WAS_CHANGED), account)
            or why
        ShowText(GetString(FURYSTANKTOOLS_VERIFY_A_CARD), GetString(FURYSTANKTOOLS_WHAT_THE_CODE_SAYS), text, false)
        return
    end
    local text = table.concat({
        string.format(GetString(FURYSTANKTOOLS_THIS_CODE_MATCHES_IT_SAYS), account),
        "",
        string.format(GetString(FURYSTANKTOOLS_CARD_NO), TIERS[card.tier], card.number),
        string.format(GetString(FURYSTANKTOOLS_PASSED_TIME_YOUR_CLOCK), T.DateTime(card.time)),
        string.format(GetString(FURYSTANKTOOLS_TAUNT_UP_HELD_10_00_NO_DEATHS), TauntText(card.permille)),
        string.format(GetString(FURYSTANKTOOLS_OF_THEIR_EFFECTS_AT), card.count, card.tier == 3 and "80%" or "50%"),
        "",
        GetString(FURYSTANKTOOLS_IF_THE_CARD_YOU_WERE_SHOWN),
        GetString(FURYSTANKTOOLS_A_CODE_CAN_ONLY_CATCH_AN),
    }, "\n")
    ShowText(GetString(FURYSTANKTOOLS_VERIFY_A_CARD), GetString(FURYSTANKTOOLS_WHAT_THE_CODE_SAYS), text, false)
end

function Q.Init()
    -- Nothing to do until /ftank test: no events, no controls.
end
