-- Fury's Tank Tools - the tank page (/ftank)
-- One window with what your gear gives you right now: how much of each kind of hit you take,
-- blocking and not blocking, what a 100,000 hit becomes, the caps, effective health, how many
-- blocks a full bar holds, your defensive buffs, the debuffs on your last target, a summary of
-- your last fight, and a saved set of numbers to compare gear against. Written from scratch.
--
-- The damage numbers are an estimate from the game's own stats: resistance (as the character
-- screen shows it), block mitigation (advanced stats) and Major/Minor Protection. Champion
-- points, passives and set bonuses that cut damage some other way are not in it, so the real
-- number is usually a little better. Mobs in PvE have 100 penetration, which the formula uses.

local TT = FurysTankTools

local RESIST_CAP = 33100        -- 50% less damage
local RESIST_PER_PCT = 660      -- resistance per 1% less damage
local MOB_PEN = 100             -- penetration every PvE mob has
local RESIST_MAX_PCT = 50
local BLOCK_CAP = 90            -- block mitigation cap, percent
local MAJOR_PROTECTION = 0.10
local MINOR_PROTECTION = 0.05
local HIT = 100000
local TICK = 500
local NAME = "FurysTankTools_Page"

-- Columns of the page body (x, width).
-- The scroll area is about 730 wide once its scroll bar is counted; everything stays inside 720.
local WIDTH    = 720
local COL_NAME = { 0, 270 }
local COL_1    = { 280, 110 }
local COL_2    = { 400, 110 }
local COL_3    = { 520, 200 }
local LINE_H, GAP_SECTION = 24, 14

-- Buffs a tank wants on, as the game names them.
local BUFFS = {
    { name = "Major Resolve",    tip = "More physical and spell resistance. Already in your resistance numbers." },
    { name = "Minor Resolve",    tip = "More physical and spell resistance. Already in your resistance numbers." },
    { name = "Major Protection", tip = "10% less damage taken. Counted in the damage numbers above." },
    { name = "Minor Protection", tip = "5% less damage taken. Counted in the damage numbers above." },
    { name = "Major Evasion",    tip = "Less damage from area attacks. Not counted in the numbers above." },
    { name = "Minor Evasion",    tip = "Less damage from area attacks. Not counted in the numbers above." },
}

-- Debuffs a tank (or the group) puts on a boss.
local DEBUFFS = {
    { name = "Major Breach",        tip = "Less resistance on the target: more damage for your group." },
    { name = "Minor Breach",        tip = "Less resistance on the target: more damage for your group." },
    { name = "Major Vulnerability", tip = "The target takes more damage." },
    { name = "Minor Vulnerability", tip = "The target takes more damage." },
    { name = "Major Maim",          tip = "The target does less damage." },
    { name = "Minor Maim",          tip = "The target does less damage." },
    { name = "Off Balance",         tip = "The target takes more damage; heavy attacks can stun it." },
    { name = "Minor Brittle",       tip = "The target takes more critical damage." },
    { name = "Minor Lifesteal",     tip = "Your group heals a little when it hits the target." },
    { name = "Minor Magickasteal",  tip = "Your group gets magicka back when it hits the target." },
}

local win, child
local labels = {}
local used = 0
local running = false
local saveButton, clearButton

-- The last hostile target seen in combat, sampled for the debuff section.
local lastTarget = nil         -- { name, ms, has = { [name] = true } }

-- Uptime in the current (or last) fight, from the same half-second samples: how many samples
-- had you in combat, how many of those had each buff on you, how many had an enemy to read
-- (the boss, or else the enemy under your crosshair) and how many of those had each debuff.
local FIGHT_GAP = 2000         -- ms out of combat that ends a fight
local uptime = { over = true, samples = 0, buffs = {}, targetSamples = 0, debuffs = {}, startMs = 0, lastMs = 0 }
local sampling = false

local function Fmt(n)
    return ZO_CommaDelimitNumber(zo_round(n or 0))
end

local function Pct(fraction)
    return string.format("%.1f%%", (fraction or 0) * 100)
end

------------------------------------------------------------------------------
-- Numbers
------------------------------------------------------------------------------
local function EffectNames(unit)
    local has = {}
    for index = 1, GetNumBuffs(unit) do
        local buffName = GetUnitBuffInfo(unit, index)
        has[zo_strformat(SI_ABILITY_NAME, buffName)] = true
    end
    return has
end

-- Resistance as a fraction of damage stopped, after the mob's 100 penetration, capped at 50%.
local function ResistFraction(resist)
    return zo_clamp((resist - MOB_PEN) / RESIST_PER_PCT, 0, RESIST_MAX_PCT) / 100
end

------------------------------------------------------------------------------
-- Champion points: the defensive stars you have points in. The value of each comes from the
-- game's own text for that star at your points (the number before the last "%"), never from a
-- table here. A slottable star only counts while it is slotted. A star whose text says it works
-- against players only is not counted (this page is about PvE).
--   kind physical / spell: that damage type only;  hit: every direct single-target hit from a
--   mob, like the 100,000 hit below;  area / overtime: area or damage-over-time attacks only (not
--   in the 100,000 hit);  stat: already inside your resistance or crit resistance numbers.
------------------------------------------------------------------------------
local CP_STARS = {
    { name = "Hardy",            kind = "physical" },
    { name = "Elemental Aegis",  kind = "spell" },
    { name = "Ironclad",         kind = "hit" },
    { name = "Duelist's Rebuff", kind = "hit" },
    { name = "Preparation",      kind = "hit" },
    { name = "Unassailable",     kind = "area" },
    { name = "Enduring Resolve", kind = "overtime" },
    { name = "Bulwark",          kind = "stat" },
    { name = "Resilience",       kind = "stat" },
}
-- Last resort when the game's texts give no number: value per stage and points per stage, from
-- the star descriptions on ESO-Hub (checked 2026-11-29). Used only when the two ways above fail.
local CP_FALLBACK = {
    ["Hardy"]            = { 0.01, 10 },
    ["Elemental Aegis"]  = { 0.01, 10 },
    ["Duelist's Rebuff"] = { 0.03, 25 },
    ["Ironclad"]         = { 0.03, 25 },
}
local CP_WAIT = 2000           -- ms between two reads of your champion points
local cpCache, cpReadAt = nil, -CP_WAIT

local function SlottedStars()
    local slotted = {}
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
        if id and id ~= 0 then slotted[id] = true end
    end
    return slotted
end

-- The number before the last "%" in a text, as a fraction (0.08 for "8%"), or 0.
local function LastPercent(text)
    -- The game colors the numbers ("|cffffff3|r%"), so the color codes go first.
    local plain = string.gsub(text or "", "|c%x%x%x%x%x%x", "")
    plain = string.gsub(plain, "|r", "")
    local found
    for number in string.gmatch(plain, "([%d%.]+)%s*%%") do found = number end
    return (tonumber(found or "") or 0) / 100
end

-- The value per stage in a star's description ("by 1% per stage"), as a fraction, or 0.
local function PerStage(text)
    local plain = string.gsub(text or "", "|c%x%x%x%x%x%x", "")
    plain = string.gsub(plain, "|r", "")
    local number = string.match(plain, "([%d%.]+)%s*%%%s*per stage") or string.match(plain, "([%d%.]+)%s*%%")
    return (tonumber(number or "") or 0) / 100
end

-- How many stages your points have reached: the star's jump points (0, 10, 20 ...) you passed.
local function Stages(id, points)
    if type(GetChampionSkillJumpPoints) ~= "function" then return 0, "" end
    local jumps = { GetChampionSkillJumpPoints(id) }
    local stages = 0
    for _, jump in ipairs(jumps) do
        if jump > 0 and jump <= points then stages = stages + 1 end
    end
    return stages, table.concat(jumps, ",")
end

local function ReadChampion()
    local now = GetFrameTimeMilliseconds()
    if cpCache and now - cpReadAt < CP_WAIT then return cpCache end
    cpReadAt = now
    local wanted = {}
    for _, star in ipairs(CP_STARS) do wanted[star.name] = star end
    local slotted = SlottedStars()
    local cp = { stars = {}, physical = 0, spell = 0, hit = 0 }
    for discipline = 1, GetNumChampionDisciplines() do
        for index = 1, GetNumChampionDisciplineSkills(discipline) do
            local id = GetChampionSkillId(discipline, index)
            local name = zo_strformat(SI_ABILITY_NAME, GetChampionSkillName(id))
            local star = wanted[name]
            local points = GetNumPointsSpentOnChampionSkill(id)
            if star and points > 0 then
                -- The second number is the points to show the bonus for: your points (0 gives "0%").
                local text = GetChampionSkillCurrentBonusText(id, points)
                local description = type(GetChampionSkillDescription) == "function" and GetChampionSkillDescription(id) or ""
                local slottable = CanChampionSkillTypeBeSlotted(GetChampionSkillType(id))
                local entry = { name = name, kind = star.kind, points = points, text = text, description = description,
                                slottable = slottable, slotted = slotted[id] == true, value = LastPercent(text), source = "game bonus text",
                                bonusRaw = text or "" }
                -- Way 2: value per stage from the description, times the stages your points reached.
                local stages, jumps = Stages(id, points)
                entry.stages, entry.jumps = stages, jumps
                if entry.value <= 0 then
                    local per = PerStage(description)
                    if per > 0 and stages > 0 then entry.value, entry.source = per * stages, "description x stages" end
                end
                -- Way 3: the numbers kept here.
                local fallback = CP_FALLBACK[name]
                if entry.value <= 0 and fallback then
                    entry.value = fallback[1] * math.floor(points / fallback[2])
                    entry.source = "built-in table"
                end
                if entry.value <= 0 then entry.source = "not read" end
                if entry.text == "" then entry.text = description end
                local lower = zo_strlower((text or "") .. " " .. description)
                entry.pvpOnly = string.find(lower, "player", 1, true) ~= nil and string.find(lower, "non-player", 1, true) == nil
                entry.active = (not slottable or entry.slotted) and not entry.pvpOnly
                -- A star whose value could not be read is listed, but not counted as 0%.
                entry.unread = entry.value <= 0
                entry.counted = entry.active and not entry.unread and (star.kind == "physical" or star.kind == "spell" or star.kind == "hit")
                if entry.counted then cp[star.kind] = cp[star.kind] + entry.value end
                cp.stars[#cp.stars + 1] = entry
            end
        end
    end
    cpCache = cp
    return cp
end

local function Read()
    local s = {}
    s.physical = GetPlayerStat(STAT_PHYSICAL_RESIST)
    s.spell = GetPlayerStat(STAT_SPELL_RESIST)
    s.critResist = GetPlayerStat(STAT_CRITICAL_RESISTANCE)
    local _, _, block = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_MITIGATION)
    local _, cost = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_COST)
    s.block = block or 0
    s.blockCost = cost or 0
    local _, health = GetUnitPower("player", POWERTYPE_HEALTH)
    local _, stamina = GetUnitPower("player", POWERTYPE_STAMINA)
    local _, magicka = GetUnitPower("player", POWERTYPE_MAGICKA)
    s.health, s.stamina, s.magicka = health, stamina, magicka
    s.buffs = EffectNames("player")
    local protection = 0
    if s.buffs["Major Protection"] then protection = protection + MAJOR_PROTECTION end
    if s.buffs["Minor Protection"] then protection = protection + MINOR_PROTECTION end
    s.protection = protection
    s.cp = ReadChampion()
    return s
end

-- Fraction of a hit stopped: resistance, then the "damage taken" bonuses (Major/Minor Protection
-- and the champion stars, added together as the game adds them), and block on top when blocking.
-- kind is "physical" or "spell".
local function Taken(kind, s, blocking)
    local reduction = s.protection + s.cp.hit + s.cp[kind]
    local left = (1 - ResistFraction(s[kind])) * (1 - math.min(reduction, 0.95))
    if blocking then left = left * (1 - math.min(s.block, BLOCK_CAP) / 100) end
    return 1 - left
end

-- The damage stopped, not blocking and blocking, for the meter's Mitigation part.
function TT.Mitigation()
    local s = Read()
    return {
        physOpen = Taken("physical", s, false), physBlock = Taken("physical", s, true),
        spellOpen = Taken("spell", s, false), spellBlock = Taken("spell", s, true),
    }
end

------------------------------------------------------------------------------
-- Drawing: a pool of labels, placed fresh on every refresh.
------------------------------------------------------------------------------
local y = 0

local function Label()
    used = used + 1
    local label = labels[used]
    if not label then
        label = WINDOW_MANAGER:CreateControl(NAME .. "Label" .. used, child, CT_LABEL)
        labels[used] = label
    end
    label:SetHidden(false)
    return label
end

-- oneLine: never wrap; text too long for the column ends in "..." instead of running into the next row.
local function Cell(col, text, font, color, align, tip, oneLine)
    local T = TT.Theme
    local label = Label()
    label:SetFont(font or T.FONT_BODY)
    label:SetWidth(col[2])
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    label:SetMaxLineCount(oneLine and 1 or 0)
    label:SetWrapMode(oneLine and TEXT_WRAP_MODE_ELLIPSIS or TEXT_WRAP_MODE_TRUNCATE)
    label:SetText(text)
    T.Paint(label, color or T.TEXT)
    label:ClearAnchors()
    label:SetAnchor(TOPLEFT, child, TOPLEFT, col[1], y)
    label:SetMouseEnabled(tip ~= nil)
    T.Tip(label, tip or "")
    return label
end

local function Section(text, tip)
    local T = TT.Theme
    if y > 0 then y = y + GAP_SECTION end
    Cell({ 0, WIDTH }, text, T.FONT_SECTION, T.BLUE, nil, tip, true)
    y = y + 32
end

local function Note(text)
    local T = TT.Theme
    local label = Cell({ 0, WIDTH }, text, "ZoFontGameSmall", T.MUTED)
    y = y + math.max(label:GetTextHeight(), 18) + 4
end

-- One row: a name and up to three values on the right.
local function Row(name, v1, v2, v3, tip)
    local T = TT.Theme
    Cell(COL_NAME, name, T.FONT_BODY, T.SUB, nil, tip, true)
    if v1 then Cell(COL_1, v1[1], "ZoFontGameBold", v1[2], TEXT_ALIGN_RIGHT, nil, true) end
    if v2 then Cell(COL_2, v2[1], "ZoFontGameBold", v2[2], TEXT_ALIGN_RIGHT, nil, true) end
    if v3 then Cell(COL_3, v3[1], "ZoFontGameBold", v3[2], TEXT_ALIGN_RIGHT, nil, true) end
    y = y + LINE_H
end

local function Heads(h1, h2, h3)
    local T = TT.Theme
    if h1 then Cell(COL_1, h1, T.FONT_HEADER, T.VIOLET, TEXT_ALIGN_RIGHT) end
    if h2 then Cell(COL_2, h2, T.FONT_HEADER, T.VIOLET, TEXT_ALIGN_RIGHT) end
    if h3 then Cell(COL_3, h3, T.FONT_HEADER, T.VIOLET, TEXT_ALIGN_RIGHT) end
    y = y + LINE_H
end

-- "1,412 over (wasted)" or "688 under" against a cap.
local function CapText(value, cap, fmt)
    local T = TT.Theme
    if value > cap then
        local over = value - cap
        local color = (fmt == Fmt and over <= 1000) and T.GOOD or (fmt == Fmt and over <= 3000) and T.WARN or T.BAD
        return { fmt(over) .. " over (wasted)", color }
    elseif value == cap then
        return { "at the cap", T.GOOD }
    end
    return { fmt(cap - value) .. " under", T.TEXT }
end

local function PctPoints(n)
    return string.format("%.1f%%", n)
end

------------------------------------------------------------------------------
-- Sections
------------------------------------------------------------------------------
local function DrawCaps(s)
    local T = TT.Theme
    Section("Your numbers and the caps")
    Heads("Now", "Cap", "")
    Row("Physical resistance", { Fmt(s.physical), T.TEXT }, { Fmt(RESIST_CAP), T.MUTED }, CapText(s.physical, RESIST_CAP, Fmt),
        "Stops physical, bleed, poison and disease damage. 33,100 is the cap: 50% less damage against PvE mobs (they have 100 penetration). Anything past it is wasted.")
    Row("Spell resistance", { Fmt(s.spell), T.TEXT }, { Fmt(RESIST_CAP), T.MUTED }, CapText(s.spell, RESIST_CAP, Fmt),
        "Stops flame, frost, shock and magic damage. 33,100 is the cap: 50% less damage against PvE mobs. Anything past it is wasted.")
    Row("Block mitigation", { PctPoints(s.block), T.TEXT }, { PctPoints(BLOCK_CAP), T.MUTED }, CapText(s.block, BLOCK_CAP, PctPoints),
        "How much of a hit your block stops, as the game's advanced stats show it. The cap is 90%.")
    Row("Critical resistance", { Fmt(s.critResist), T.TEXT }, { "none", T.MUTED }, { "PvP only", T.MUTED },
        "Less damage from critical hits. It has no cap. Mobs in PvE don't land critical hits, so it only matters against players.")
    Row("Max health", { Fmt(s.health), T.TEXT }, nil, nil, "Your maximum health right now, buffs included.")
end

local function DrawMitigation(s)
    local T = TT.Theme
    Section("Damage you take", "Worked out from your resistance, your block and Major/Minor Protection. Layers multiply, so there is no overall cap.")
    Heads("Not blocking", "Blocking", "")
    local kinds = {
        { "Physical damage stopped", s.physical, "physical", "Physical, bleed, poison and disease damage." },
        { "Spell damage stopped", s.spell, "spell", "Flame, frost, shock and magic damage." },
    }
    for _, kind in ipairs(kinds) do
        local open, guarded = Taken(kind[3], s, false), Taken(kind[3], s, true)
        Row(kind[1], { Pct(open), T.GOOD }, { Pct(guarded), T.GOOD }, nil,
            "How much of a " .. kind[3] .. " hit you don't take. " .. kind[4])
        Row("    100,000 " .. kind[3] .. " hit becomes", { Fmt(HIT * (1 - open)), T.TEXT }, { Fmt(HIT * (1 - guarded)), T.TEXT }, nil,
            "What is left of a 100,000 " .. kind[3] .. " hit after your mitigation.")
    end
    local protection = "none"
    if s.protection > 0 then
        protection = string.format("%d%% (%s)", zo_round(s.protection * 100),
            (s.buffs["Major Protection"] and s.buffs["Minor Protection"]) and "Major and Minor"
            or s.buffs["Major Protection"] and "Major" or "Minor")
    end
    local stars = {}
    for _, entry in ipairs(s.cp.stars) do
        if entry.counted then stars[#stars + 1] = string.format("%s %s", entry.name, Pct(entry.value)) end
    end
    Note("Counted: protection " .. protection .. ", champion points " .. (#stars > 0 and table.concat(stars, ", ") or "none") ..
        ". The 100,000 hit is one direct single-target hit from a mob. Class and armor passives and sets that cut damage some other way are not counted, so the real number can be a little better. Oblivion damage and mechanics that ignore mitigation are not covered.")
end

local function DrawHealth(s)
    local T = TT.Theme
    Section("Effective health", "How big a hit you could take from full health before you die.")
    Heads("Not blocking", "Blocking", "")
    local physOpen, physBlock = Taken("physical", s, false), Taken("physical", s, true)
    local spellOpen, spellBlock = Taken("spell", s, false), Taken("spell", s, true)
    Row("Against physical damage", { Fmt(s.health / (1 - physOpen)), T.TEXT }, { Fmt(s.health / (1 - physBlock)), T.TEXT }, nil,
        "Your max health divided by the part of a physical hit you still take.")
    Row("Against spell damage", { Fmt(s.health / (1 - spellOpen)), T.TEXT }, { Fmt(s.health / (1 - spellBlock)), T.TEXT }, nil,
        "Your max health divided by the part of a spell hit you still take.")
end

local CP_STATUS = {
    stat = "in your stats", area = "area attacks only", overtime = "over-time only",
}

local function DrawChampion(s)
    local T = TT.Theme
    Section("Champion points (defense)", "Your defensive champion stars with points in them. Hover a name for the game's own text at your points.")
    if #s.cp.stars == 0 then
        Note("No points in Hardy, Elemental Aegis, Ironclad, Duelist's Rebuff, Preparation, Unassailable, Enduring Resolve, Bulwark or Resilience.")
        return
    end
    Heads("Points", "Slot", "In the numbers")
    for _, entry in ipairs(s.cp.stars) do
        local slot = entry.slottable and (entry.slotted and "slotted" or "not slotted") or "passive"
        local slotColor = (entry.slottable and not entry.slotted) and T.MUTED or T.TEXT
        local status, color
        if entry.pvpOnly then
            status, color = "PvP only", T.MUTED
        elseif entry.slottable and not entry.slotted then
            status, color = "no (not slotted)", T.MUTED
        elseif entry.unread and (entry.kind == "physical" or entry.kind == "spell" or entry.kind == "hit") then
            status, color = "value not read", T.WARN
        elseif entry.counted then
            status, color = "yes, " .. Pct(entry.value), entry.source == "built-in table" and T.WARN or T.GOOD
        else
            status, color = CP_STATUS[entry.kind] or "no", T.SUB
        end
        Row(entry.name, { tostring(entry.points), T.TEXT }, { slot, slotColor }, { status, color }, entry.text)
    end
end

-- /ftank cpinfo: each defensive star as the page reads it, with the game's text, for checking.
function TT.ChampionInfo()
    cpCache = nil
    local cp = ReadChampion()
    TT.Msg(string.format("Champion stars counted: physical %s, spell %s, every hit %s.", Pct(cp.physical), Pct(cp.spell), Pct(cp.hit)))
    if #cp.stars == 0 then TT.Msg("No points in any of the defensive stars the page knows.") end
    for _, entry in ipairs(cp.stars) do
        TT.Msg(string.format("%s: %d points, %s, value %s (from %s), counted %s%s. Stages %d (jump points %s).", entry.name, entry.points,
            entry.slottable and (entry.slotted and "slotted" or "not slotted") or "passive", Pct(entry.value), entry.source,
            tostring(entry.counted), entry.pvpOnly and ", PvP only" or "", entry.stages, entry.jumps ~= "" and entry.jumps or "not available"))
        TT.Msg("  Bonus text: " .. (entry.bonusRaw ~= "" and entry.bonusRaw or "(none)"))
        TT.Msg("  Description: " .. (entry.description ~= "" and entry.description or "(none)"))
    end
end

local function DrawSustain(s)
    local T = TT.Theme
    Section("Block sustain")
    Row("Block cost (per hit)", { Fmt(s.blockCost), T.TEXT }, nil, nil, "What one blocked hit costs you, as the game's advanced stats show it.")
    local cost = math.max(s.blockCost, 1)
    Row("Blocks from full stamina", { Fmt(math.floor(s.stamina / cost)), T.TEXT }, nil, nil,
        "Your max stamina divided by the block cost: how many hits you can block from full when you block with stamina.")
    Row("Blocks from full magicka", { Fmt(math.floor(s.magicka / cost)), T.TEXT }, nil, nil,
        "Your max magicka divided by the block cost: for blocking with a destruction staff and Tri Focus, which blocks with magicka.")
    Note("Not counting regen: the regen of the resource you block with stops while you block.")
end

-- Two names per line, green when up.
local function UptimeColor(fraction)
    local T = TT.Theme
    if fraction >= 0.9 then return T.GOOD end
    if fraction >= 0.5 then return T.WARN end
    if fraction > 0 then return T.ORANGE end
    return T.MUTED
end

-- Two names per line. The name is bright while the effect is up now. The number is its uptime
-- in the fight (counts[name] / total) when there is one, otherwise just Up or -.
local function Grid(list, has, counts, total)
    local T = TT.Theme
    for index = 1, #list, 2 do
        for offset = 0, 1 do
            local entry = list[index + offset]
            if entry then
                local up = has and has[entry.name]
                local x = offset * 370
                Cell({ x, 230 }, entry.name, T.FONT_BODY, up and T.TEXT or T.MUTED, nil, entry.tip, true)
                if counts and total and total > 0 then
                    local fraction = (counts[entry.name] or 0) / total
                    Cell({ x + 230, 110 }, string.format("%d%%", zo_round(fraction * 100)), "ZoFontGameBold", UptimeColor(fraction), TEXT_ALIGN_RIGHT, nil, true)
                else
                    Cell({ x + 230, 110 }, up and "Up" or "-", "ZoFontGameBold", up and T.GOOD or T.MUTED, TEXT_ALIGN_RIGHT, nil, true)
                end
            end
        end
        y = y + LINE_H
    end
end

local function FightNote(total, now)
    local length = zo_round(math.max(uptime.lastMs - uptime.startMs, 0) / 1000)
    Note(string.format("Uptime in your %s fight (%d:%02d). Bright name: up right now.",
        uptime.over and "last" or "current", math.floor(length / 60), length % 60))
end

local function DrawBuffs(sv, s, now)
    Section("Your defensive buffs", "The buffs on you. With \"Track fights for the page\" on: how much of the fight each one was up (green 90% or more, yellow 50% or more).")
    if sv.fightOn and uptime.samples > 0 then
        FightNote(uptime.samples, now)
        Grid(BUFFS, s.buffs, uptime.buffs, uptime.samples)
    else
        Grid(BUFFS, s.buffs)
    end
end

local function DrawTarget(sv, now)
    local T = TT.Theme
    Section("Debuffs on your target", "Uptime: how much of the fight each debuff was on the boss (or, with no boss, on the enemy under your crosshair). Read every half second while you fight. Green 90% or more, yellow 50% or more.")
    if not sv.fightOn then
        Note("Turn on \"Track fights for the page\" in the settings to see this.")
        return
    end
    if not lastTarget or uptime.targetSamples == 0 then
        Note("No target yet: fight a boss, or look at an enemy in a fight.")
        Grid(DEBUFFS, nil)
        return
    end
    local ago = zo_round((now - lastTarget.ms) / 1000)
    Note(string.format("Last read: %s, %s. Uptime in your %s fight.", lastTarget.name,
        ago <= 1 and "now" or (ago .. " s ago"), uptime.over and "last" or "current"))
    Grid(DEBUFFS, lastTarget.has, uptime.debuffs, uptime.targetSamples)
end

local function Duration(ms)
    local seconds = zo_round(ms / 1000)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function DrawFight(sv, now)
    local T = TT.Theme
    Section("Your last fight", "Your taunts in the last fight (or this one, while it lasts).")
    if not sv.fightOn then
        Note("Turn on \"Track fights for the page\" in the settings to see this.")
        return
    end
    local fight, going = TT.FightSummary()
    local list = {}
    for _, entry in pairs(fight.mobs) do list[#list + 1] = entry end
    if #list == 0 then
        Note("No taunts yet. Taunt something and come back.")
        return
    end
    local stop = fight.endMs or now
    Note(string.format("%s, %s long, %d %s cast on %d %s.", going and "Going on" or "Over",
        Duration(stop - fight.startMs), fight.taunts, fight.taunts == 1 and "taunt" or "taunts",
        #list, #list == 1 and "mob" or "mobs"))
    table.sort(list, function(a, b) return a.firstMs < b.firstMs end)
    Heads("Taunt up", "Dropped", "Immune")
    for index = 1, math.min(#list, 12) do
        local entry = list[index]
        local up = entry.upMs + (entry.since and (now - entry.since) or 0)
        local span = math.max(stop - entry.firstMs, 1)
        local uptime = zo_clamp(up / span, 0, 1)
        local color = uptime >= 0.9 and T.GOOD or uptime >= 0.7 and T.WARN or T.BAD
        Row(entry.name .. (entry.dead and "  (died)" or ""), { Pct(uptime), color },
            { tostring(entry.losses), entry.losses > 0 and T.BAD or T.TEXT },
            { tostring(entry.immunes), entry.immunes > 0 and T.BLUE or T.TEXT },
            "Taunt up: how much of the time from your first taunt on it until it died (or the fight ended) it was taunted by you. Dropped: how often your taunt ended while it was alive. Immune: how often it went taunt immune.")
    end
    if #list > 12 then Note(string.format("And %d more.", #list - 12)) end
end

-- Compare: the numbers saved with the button, next to the ones now.
local COMPARE = {
    { key = "physical",   name = "Physical resistance", fmt = Fmt },
    { key = "spell",      name = "Spell resistance",    fmt = Fmt },
    { key = "block",      name = "Block mitigation",    fmt = PctPoints },
    { key = "blockCost",  name = "Block cost",          fmt = Fmt, lowerBetter = true },
    { key = "health",     name = "Max health",          fmt = Fmt },
    { key = "stamina",    name = "Max stamina",         fmt = Fmt },
    { key = "magicka",    name = "Max magicka",         fmt = Fmt },
    { key = "critResist", name = "Critical resistance", fmt = Fmt },
}

local function DrawCompare(sv, s)
    local T = TT.Theme
    Section("Compare gear", "Save your numbers, change gear (or champion points, or skills), and see what changed.")
    saveButton:ClearAnchors()
    saveButton:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
    clearButton:ClearAnchors()
    clearButton:SetAnchor(LEFT, saveButton, RIGHT, 10, 0)
    clearButton:SetEnabled(sv.compare ~= nil)
    y = y + 36
    local saved = sv.compare
    if not saved then
        Note("Nothing saved yet.")
        return
    end
    Note("Saved " .. (saved.when or "") .. ".")
    Heads("Saved", "Now", "Change")
    for _, entry in ipairs(COMPARE) do
        local old, new = saved[entry.key] or 0, s[entry.key] or 0
        local diff = new - old
        local better = (entry.lowerBetter and diff < 0) or (not entry.lowerBetter and diff > 0)
        -- More resistance past the cap is not better.
        if (entry.key == "physical" or entry.key == "spell") and diff > 0 and old >= RESIST_CAP then better = false end
        local color = math.abs(diff) < 0.05 and T.MUTED or better and T.GOOD or T.BAD
        local sign = diff > 0 and "+" or ""
        local change = math.abs(diff) < 0.05 and "same" or sign .. entry.fmt(diff)
        if diff < 0 then change = "-" .. entry.fmt(-diff) end
        Row(entry.name, { entry.fmt(old), T.SUB }, { entry.fmt(new), T.TEXT }, { change, color })
    end
end

------------------------------------------------------------------------------
-- Refresh
------------------------------------------------------------------------------
local function Refresh()
    if not win or win:IsHidden() then return end
    local sv = TT.SV()
    local now = GetFrameTimeMilliseconds()
    local s = Read()
    used, y = 0, 0
    DrawCaps(s)
    DrawMitigation(s)
    DrawHealth(s)
    DrawChampion(s)
    DrawSustain(s)
    DrawBuffs(sv, s, now)
    DrawTarget(sv, now)
    DrawFight(sv, now)
    DrawCompare(sv, s)
    for index = used + 1, #labels do labels[index]:SetHidden(true) end
    child:SetHeight(y + 10)
end

local function SaveCompare()
    local s = Read()
    local saved = { when = GetDateStringFromTimestamp(GetTimeStamp()) .. " " .. GetTimeString() }
    for _, entry in ipairs(COMPARE) do saved[entry.key] = s[entry.key] end
    TT.SV().compare = saved
    Refresh()
end

local function ClearCompare()
    TT.SV().compare = nil
    Refresh()
end

------------------------------------------------------------------------------
-- Last target sampling (only with "Track fights for the page" on, only in combat)
------------------------------------------------------------------------------
-- The enemy to read debuffs from: the first living boss, or else a hostile enemy under the crosshair.
local function TargetUnit()
    for index = 1, MAX_BOSSES do
        local tag = "boss" .. index
        if DoesUnitExist(tag) and not IsUnitDead(tag) then return tag end
    end
    local unit = "reticleover"
    if not DoesUnitExist(unit) or IsUnitPlayer(unit) or IsUnitDead(unit) then return nil end
    if GetUnitReaction(unit) ~= UNIT_REACTION_HOSTILE then return nil end
    return unit
end

local function Count(counts, has)
    for name in pairs(has) do counts[name] = (counts[name] or 0) + 1 end
end

local function Sample()
    local now = GetFrameTimeMilliseconds()
    if not IsUnitInCombat("player") then
        if not uptime.over and now - uptime.lastMs > FIGHT_GAP then uptime.over = true end
        return
    end
    if uptime.over then
        uptime = { over = false, samples = 0, buffs = {}, targetSamples = 0, debuffs = {}, startMs = now, lastMs = now }
    end
    uptime.lastMs = now
    uptime.samples = uptime.samples + 1
    Count(uptime.buffs, EffectNames("player"))
    local unit = TargetUnit()
    if not unit then return end
    local has = EffectNames(unit)
    uptime.targetSamples = uptime.targetSamples + 1
    Count(uptime.debuffs, has)
    lastTarget = { name = zo_strformat("<<1>>", GetUnitName(unit)), ms = now, has = has }
end

function TT.RefreshPageTracking()
    local on = TT.SV().fightOn
    if on and not sampling then
        sampling = true
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Sample", TICK, Sample)
    elseif not on and sampling then
        sampling = false
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Sample")
        lastTarget = nil
    end
    Refresh()
end

------------------------------------------------------------------------------
-- Window
------------------------------------------------------------------------------
local function StartLoop()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Refresh)
end

local function StopLoop()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(NAME)
end

local ready = false
local pinButton
local PAGE_SCENE = "FurysTankToolsPage"
local pageScene
local pinShown = false     -- the page is open in its pinned form

-- Two forms, kept fully apart:
--   Menu (unpinned): the page is its own scene, like the game's menus. The cursor comes on,
--     and Esc (or the X) goes back to the game.
--   Pinned: the page is not a scene at all. This file shows it on the game screen (with or
--     without the mouse cursor) and hides it in any menu. Pressing "." only switches the cursor.
-- (0.4.2 to 0.4.4 used one window registered as a game "top level" for both, and the game
-- closed or re-opened it on its own when the cursor or Esc changed: the broken pin.)
local function OnGameScreen()
    local scene = SCENE_MANAGER:GetCurrentScene()
    return scene == HUD_SCENE or scene == HUD_UI_SCENE
end

local function ApplyPinned()
    if not pinShown then return end
    win:SetHidden(not OnGameScreen())
end

local function OnSceneChanged(scene, _, newState)
    if pinShown and newState == SCENE_SHOWN then ApplyPinned() end
end

local function ShowMenu()
    SCENE_MANAGER:Show(PAGE_SCENE)
end

local function HideMenu()
    if SCENE_MANAGER:IsShowing(PAGE_SCENE) then SCENE_MANAGER:ShowBaseScene() end
end

local function PinText()
    pinButton:SetText(TT.SV().pagePinned and "Unpin" or "Pin")
end

local function TogglePin()
    local sv = TT.SV()
    sv.pagePinned = not sv.pagePinned
    PinText()
    if sv.pagePinned then
        -- Leave the menu (the cursor goes away); the game screen showing brings the page back.
        pinShown = true
        if SCENE_MANAGER:IsShowing(PAGE_SCENE) then SCENE_MANAGER:ShowBaseScene() else ApplyPinned() end
    else
        pinShown = false
        win:SetHidden(true)
        ShowMenu()
    end
end

local function Setup()
    if ready then return end
    ready = true
    local T = TT.Theme
    win = FurysTankTools_Page
    T.Window(win)
    T.SetTitle(win, TT.title, TT.version)
    local close = win:GetNamedChild("Close")
    T.CloseTip(close)
    T.StartButton(win, TT.ShowStart, "Start here: what each feature does and how to turn it on (also /ftank start)")
    local gear = T.Gear(win, close, TT.OpenSettings, "Settings: turn features on and off (also /ftank settings)")
    pinButton = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Pin", win, "ZO_DefaultButton")
    pinButton:SetDimensions(90, 28)
    pinButton:SetAnchor(RIGHT, gear, LEFT, -8, 0)
    pinButton:SetHandler("OnClicked", TogglePin)
    T.Tip(pinButton, "Pin: the page stays on screen while you play, like the meter: you can move and look around. Press the mouse-cursor key to click or scroll it. Close it with the X, /ftank or its key.\nUnpin: it opens like a menu again (the cursor comes on, Esc closes it).")
    PinText()
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneChanged)
    pageScene = ZO_Scene:New(PAGE_SCENE, SCENE_MANAGER)
    pageScene:AddFragment(ZO_SimpleSceneFragment:New(win))
    win:SetHandler("OnEffectivelyShown", function() StartLoop(); Refresh() end)
    win:SetHandler("OnEffectivelyHidden", StopLoop)
    T.TitleIcons(win, pinButton)
    child = win:GetNamedChild("Body"):GetNamedChild("ScrollChild")
    child:SetWidth(WIDTH)

    saveButton = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Save", child, "ZO_DefaultButton")
    saveButton:SetDimensions(190, 28)
    saveButton:SetText("Save for compare")
    saveButton:SetHandler("OnClicked", SaveCompare)
    T.Tip(saveButton, "Saves the numbers you have now. Then change gear, and the page shows what got better or worse. Kept after a reload.")
    clearButton = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Clear", child, "ZO_DefaultButton")
    clearButton:SetDimensions(110, 28)
    clearButton:SetText("Clear")
    clearButton:SetHandler("OnClicked", ClearCompare)
    T.Tip(clearButton, "Forgets the saved numbers.")
end

local function IsOpen()
    return win and (pinShown or SCENE_MANAGER:IsShowing(PAGE_SCENE))
end

function TT.ShowPage()
    Setup()
    TT.HideStart()
    PinText()
    if TT.SV().pagePinned then
        pinShown = true
        ApplyPinned()
    else
        ShowMenu()
    end
end

function TT.HidePage()
    if not win then return end
    if pinShown then
        pinShown = false
        win:SetHidden(true)
    else
        HideMenu()
    end
end

function TT.TogglePage()
    if IsOpen() then TT.HidePage() else TT.ShowPage() end
end

-- /ftank pageinfo: what the page thinks it is doing, for bug reports.
function TT.PageInfo()
    local scene = SCENE_MANAGER:GetCurrentScene()
    TT.Msg(string.format("Page: pin setting %s, open pinned %s, menu open %s, window shown %s, screen %s.",
        tostring(TT.SV().pagePinned), tostring(pinShown), tostring(win ~= nil and SCENE_MANAGER:IsShowing(PAGE_SCENE)),
        tostring(win ~= nil and not win:IsHidden()), scene and scene:GetName() or "none"))
end

function TT.InitPage()
    TT.RefreshPageTracking()
end
