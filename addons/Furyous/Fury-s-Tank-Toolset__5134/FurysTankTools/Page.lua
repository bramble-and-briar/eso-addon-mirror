-- Fury's Tank Toolset - the tank page (/ftank)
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
    { name = "Major Resolve",    tip = GetString(SI_FURYSTANKTOOLS_MORE_PHYSICAL_AND_SPELL_RESISTANCE_ALREADY) },
    { name = "Minor Resolve",    tip = GetString(SI_FURYSTANKTOOLS_MORE_PHYSICAL_AND_SPELL_RESISTANCE_ALREADY) },
    { name = "Major Protection", tip = GetString(SI_FURYSTANKTOOLS_N10_LESS_DAMAGE_TAKEN_COUNTED_IN) },
    { name = "Minor Protection", tip = GetString(SI_FURYSTANKTOOLS_N5_LESS_DAMAGE_TAKEN_COUNTED_IN) },
    { name = "Major Evasion",    tip = GetString(SI_FURYSTANKTOOLS_LESS_DAMAGE_FROM_AREA_ATTACKS_NOT) },
    { name = "Minor Evasion",    tip = GetString(SI_FURYSTANKTOOLS_LESS_DAMAGE_FROM_AREA_ATTACKS_NOT) },
}

-- Debuffs a tank (or the group) puts on a boss.
local DEBUFFS = {
    { name = "Major Breach",        tip = GetString(SI_FURYSTANKTOOLS_LESS_RESISTANCE_ON_THE_TARGET_MORE) },
    { name = "Minor Breach",        tip = GetString(SI_FURYSTANKTOOLS_LESS_RESISTANCE_ON_THE_TARGET_MORE) },
    { name = "Major Vulnerability", tip = GetString(SI_FURYSTANKTOOLS_THE_TARGET_TAKES_MORE_DAMAGE) },
    { name = "Minor Vulnerability", tip = GetString(SI_FURYSTANKTOOLS_THE_TARGET_TAKES_MORE_DAMAGE) },
    { name = "Major Maim",          tip = GetString(SI_FURYSTANKTOOLS_THE_TARGET_DOES_LESS_DAMAGE) },
    { name = "Minor Maim",          tip = GetString(SI_FURYSTANKTOOLS_THE_TARGET_DOES_LESS_DAMAGE) },
    { name = "Off Balance",         tip = GetString(SI_FURYSTANKTOOLS_THE_TARGET_TAKES_MORE_DAMAGE_HEAVY) },
    { name = "Minor Brittle",       tip = GetString(SI_FURYSTANKTOOLS_THE_TARGET_TAKES_MORE_CRITICAL_DAMAGE) },
    { name = "Minor Lifesteal",     tip = GetString(SI_FURYSTANKTOOLS_YOUR_GROUP_HEALS_A_LITTLE_WHEN) },
    { name = "Minor Magickasteal",  tip = GetString(SI_FURYSTANKTOOLS_YOUR_GROUP_GETS_MAGICKA_BACK_WHEN) },
    { name = "Crusher",             tip = GetString(SI_FURYSTANKTOOLS_LESS_RESISTANCE_ON_THE_TARGET_FROM) },
}

-- 1.0.32: tips by name, and which Battle Box line already shows which debuff.
local DEBUFF_TIP = {}
for _, entry in ipairs(DEBUFFS) do DEBUFF_TIP[entry.name] = entry.tip end
local LINE_DEBUFF = { majorBreach = "Major Breach", minorBreach = "Minor Breach",
                      minorVuln = "Minor Vulnerability", offBalance = "Off Balance" }

local win, child
local labels = {}
local used = 0
local running = false
local saveButton, clearButton
-- 2026.12.21.07: the window has the same five tabs as every Fury role toolset.
local tabUi = { tab = "overview", tabs = {}, test = {} }

-- The last hostile target seen in combat, sampled for the debuff section.
local lastTarget = nil         -- { name, ms, has = { [name] = true } }

-- Uptime in the current (or last) fight, from the same half-second samples: how many samples
-- had you in combat, how many of those had each buff on you, how many had an enemy to read
-- (the boss, or else the enemy under your crosshair) and how many of those had each debuff.
local FIGHT_GAP = 3000         -- ms out of combat that ends a fight
local uptime = { over = true, samples = 0, buffs = {}, targetSamples = 0, debuffs = {}, startMs = 0, lastMs = 0 }
local sampling = false

local function Fmt(n)
    return LibFury.Num(zo_round(n or 0))
end

local function Pct(fraction)
    return TT.Theme.Fmt("%.1f%%", (fraction or 0) * 100)
end

------------------------------------------------------------------------------
-- Numbers
------------------------------------------------------------------------------
-- 1.0.17: the effects come from the shared reader (Effects.lua), which reads them once for
-- every part of the addon and remembers the cleaned names.
local function EffectNames(unit)
    return TT.Effects(unit)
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
-- 1.0.17: your champion points are read when they can have changed, not every 2 seconds:
-- when you commit points or change the champion bar, load an Armory build or arrive somewhere,
-- and every 10 seconds out of combat as a safety net. Never during a fight (the game does not
-- let you change them in combat).
local CP_WAIT = 10000          -- ms between two safety reads out of combat
local cpCache, cpReadAt = nil, -CP_WAIT

local function ChampionChanged()
    cpCache = nil
end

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
    local jumps = { GetChampionSkillJumpPoints(id) }
    local stages = 0
    for _, jump in ipairs(jumps) do
        if jump > 0 and jump <= points then stages = stages + 1 end
    end
    return stages, table.concat(jumps, ",")
end

local function ReadChampion()
    local now = GetFrameTimeMilliseconds()
    if cpCache and (now - cpReadAt < CP_WAIT or IsUnitInCombat("player")) then return cpCache end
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
                local description = GetChampionSkillDescription(id)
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

-- 1.0.17: one table, filled at most once per frame. The meter, the Battle Box and the page
-- often ask in the same frame, and none of them keeps the table.
local readInto, readAt = {}, nil
local function Read()
    local frame = GetFrameTimeMilliseconds()
    if readAt == frame then return readInto end
    readAt = frame
    local s = readInto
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

-- 2026.12.10.01: for the Qualification Card's page 2 (QualifyStats.lua). The table is reused: read it, don't keep it.
function TT.ReadStats()
    return Read()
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

-- What is left of a hit after your active mitigation only (not resistance), per kind: after
-- damage reduction (Protection and champion stars) and after block. For the Battle Box's
-- "If base only" line, which divides the damage you took by these to get back to resistance only.
local activeLeft = { physical = 1, spell = 1, block = 1 }   -- 1.0.17: filled again, not made new
function TT.ActiveLeft()
    local s = Read()
    local base = s.protection + s.cp.hit
    activeLeft.physical = 1 - math.min(base + s.cp.physical, 0.95)
    activeLeft.spell = 1 - math.min(base + s.cp.spell, 0.95)
    activeLeft.block = 1 - math.min(s.block, BLOCK_CAP) / 100
    return activeLeft
end

-- The damage stopped, not blocking and blocking, for the meter's Mitigation part.
local mitigation = {}          -- 1.0.17: filled again, not made new
function TT.Mitigation()
    local s = Read()
    mitigation.physOpen, mitigation.physBlock = Taken("physical", s, false), Taken("physical", s, true)
    mitigation.spellOpen, mitigation.spellBlock = Taken("spell", s, false), Taken("spell", s, true)
    return mitigation
end

------------------------------------------------------------------------------
-- Drawing: a pool of labels, placed fresh on every refresh.
------------------------------------------------------------------------------
local y = 0

-- 1.0.17: the page is drawn again twice a second while it is open, but most of it does not
-- change between two draws. Each label remembers what it was last given (labelState), and only
-- what is different is sent to the game. The hover tip is one handler per label, set when the
-- label is made, that shows whatever tip the label has now.
local labelState = {}
local labelShown = 0           -- labels showing after the last draw

local function Label()
    used = used + 1
    local label = labels[used]
    if not label then
        label = WINDOW_MANAGER:CreateControl(NAME .. "Label" .. used, child, CT_LABEL)
        labels[used] = label
        local state = { hidden = false }
        labelState[used] = state
        TT.Theme.Tip(label, function()
            local tip = state.tip
            if type(tip) == "function" then return tip() end
            return tip
        end)
    end
    local state = labelState[used]
    if state.hidden then
        state.hidden = false
        label:SetHidden(false)
    end
    return label, state
end

-- oneLine: never wrap; text too long for the column ends in "..." instead of running into the next row.
local measureLabel
local function Cell(col, text, font, color, align, tip, oneLine)
    local T = TT.Theme
    local label, state = Label()
    font, align, color, oneLine = font or T.FONT_BODY, align or TEXT_ALIGN_LEFT, color or T.TEXT, oneLine == true
    -- 1.0.25: a number too wide for its column in the header font steps down a size.
    if oneLine and align == TEXT_ALIGN_RIGHT and type(text) == "string" and text ~= "" then
        if not measureLabel then
            measureLabel = WINDOW_MANAGER:CreateControl("FurysTankTools_PageMeasure", child, CT_LABEL)
            measureLabel:SetHidden(true)
        end
        measureLabel:SetFont(TT.Theme.Font(font))
        if measureLabel:GetStringWidth(text) > col[2] then font = LibFury.FONT_16_THICK end
    end
    if state.font ~= font then
        state.font = font
        label:SetFont(TT.Theme.Font(font))
    end
    if state.width ~= col[2] then
        state.width = col[2]
        label:SetWidth(col[2])
    end
    if state.align ~= align then
        state.align = align
        label:SetHorizontalAlignment(align)
    end
    if state.oneLine ~= oneLine then
        state.oneLine = oneLine
        label:SetMaxLineCount(oneLine and 1 or 0)
        label:SetWrapMode(oneLine and TEXT_WRAP_MODE_ELLIPSIS or TEXT_WRAP_MODE_TRUNCATE)
    end
    if state.text ~= text then
        state.text = text
        label:SetText(text)
    end
    if state.color ~= color then
        state.color = color
        T.Paint(label, color)
    end
    if state.x ~= col[1] or state.y ~= y then
        state.x, state.y = col[1], y
        label:ClearAnchors()
        label:SetAnchor(TOPLEFT, child, TOPLEFT, col[1], y)
    end
    local mouse = tip ~= nil
    if state.mouse ~= mouse then
        state.mouse = mouse
        label:SetMouseEnabled(mouse)
    end
    state.tip = tip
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
    local label = Cell({ 0, WIDTH }, text, LibFury.FONT_16, T.MUTED)
    y = y + math.max(label:GetTextHeight(), 18) + 4
end

-- A line of plain text in the normal text color.
local function Plain(text)
    local label = Cell({ 0, WIDTH }, text, LibFury.FONT_16, TT.Theme.TEXT)
    y = y + math.max(label:GetTextHeight(), 18) + 4
end

-- One row: a name and up to three values on the right.
local function Row(name, v1, v2, v3, tip)
    local T = TT.Theme
    Cell(COL_NAME, name, T.FONT_BODY, T.SUB, nil, tip, true)
    if v1 then Cell(COL_1, v1[1], LibFury.FONT_18_THICK, v1[2], TEXT_ALIGN_RIGHT, nil, true) end
    if v2 then Cell(COL_2, v2[1], LibFury.FONT_18_THICK, v2[2], TEXT_ALIGN_RIGHT, nil, true) end
    if v3 then Cell(COL_3, v3[1], LibFury.FONT_18_THICK, v3[2], TEXT_ALIGN_RIGHT, nil, true) end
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
        return { string.format(GetString(SI_FURYSTANKTOOLS_N_OVER_WASTED), fmt(over)), color }
    elseif value == cap then
        return { GetString(SI_FURYSTANKTOOLS_AT_THE_CAP), T.GOOD }
    end
    return { string.format(GetString(SI_FURYSTANKTOOLS_N_UNDER), fmt(cap - value)), T.TEXT }
end

local function PctPoints(n)
    return TT.Theme.Fmt("%.1f%%", n)
end

------------------------------------------------------------------------------
-- Sections
------------------------------------------------------------------------------
local function DrawCaps(s)
    local T = TT.Theme
    Section(GetString(SI_FURYSTANKTOOLS_YOUR_NUMBERS_AND_THE_CAPS))
    Heads(GetString(SI_FURYSTANKTOOLS_NOW), GetString(SI_FURYSTANKTOOLS_CAP), "")
    Row(GetString(SI_FURYSTANKTOOLS_PHYSICAL_RESISTANCE), { Fmt(s.physical), T.TEXT }, { Fmt(RESIST_CAP), T.MUTED }, CapText(s.physical, RESIST_CAP, Fmt),
        GetString(SI_FURYSTANKTOOLS_STOPS_PHYSICAL_BLEED_POISON_AND_DISEASE))
    Row(GetString(SI_FURYSTANKTOOLS_SPELL_RESISTANCE), { Fmt(s.spell), T.TEXT }, { Fmt(RESIST_CAP), T.MUTED }, CapText(s.spell, RESIST_CAP, Fmt),
        GetString(SI_FURYSTANKTOOLS_STOPS_FLAME_FROST_SHOCK_AND_MAGIC))
    Row(GetString(SI_FURYSTANKTOOLS_BLOCK_MITIGATION), { PctPoints(s.block), T.TEXT }, { PctPoints(BLOCK_CAP), T.MUTED }, CapText(s.block, BLOCK_CAP, PctPoints),
        GetString(SI_FURYSTANKTOOLS_HOW_MUCH_OF_A_HIT_YOUR_2))
    Row(GetString(SI_FURYSTANKTOOLS_CRITICAL_RESISTANCE), { Fmt(s.critResist), T.TEXT }, { GetString(SI_FURYSTANKTOOLS_NONE), T.MUTED }, { GetString(SI_FURYSTANKTOOLS_PVP_ONLY), T.MUTED },
        GetString(SI_FURYSTANKTOOLS_LESS_DAMAGE_FROM_CRITICAL_HITS_IT))
    Row(GetString(SI_FURYSTANKTOOLS_MAX_HEALTH), { Fmt(s.health), T.TEXT }, nil, nil, GetString(SI_FURYSTANKTOOLS_YOUR_MAXIMUM_HEALTH_RIGHT_NOW_BUFFS))
end

local function DrawMitigation(s)
    local T = TT.Theme
    Section(GetString(SI_FURYSTANKTOOLS_DAMAGE_YOU_TAKE), GetString(SI_FURYSTANKTOOLS_WORKED_OUT_FROM_YOUR_RESISTANCE_YOUR))
    Heads(GetString(SI_FURYSTANKTOOLS_NOT_BLOCKING), GetString(SI_FURYSTANKTOOLS_BLOCKING), "")
    local kinds = {
        { GetString(SI_FURYSTANKTOOLS_PHYSICAL_DAMAGE_STOPPED), s.physical, "physical", GetString(SI_FURYSTANKTOOLS_HOW_MUCH_OF_A_PHYSICAL_HIT_YOU_DON_T_TAKE),
          GetString(SI_FURYSTANKTOOLS_N100_000_PHYSICAL_HIT_BECOMES), GetString(SI_FURYSTANKTOOLS_WHAT_IS_LEFT_OF_A_100_000_PHYSICAL_HIT_AFTER) },
        { GetString(SI_FURYSTANKTOOLS_SPELL_DAMAGE_STOPPED), s.spell, "spell", GetString(SI_FURYSTANKTOOLS_HOW_MUCH_OF_A_SPELL_HIT_YOU_DON_T_TAKE),
          GetString(SI_FURYSTANKTOOLS_N100_000_SPELL_HIT_BECOMES), GetString(SI_FURYSTANKTOOLS_WHAT_IS_LEFT_OF_A_100_000_SPELL_HIT_AFTER) },
    }
    for _, kind in ipairs(kinds) do
        local open, guarded = Taken(kind[3], s, false), Taken(kind[3], s, true)
        Row(kind[1], { Pct(open), T.GOOD }, { Pct(guarded), T.GOOD }, nil, kind[4])
        Row("    " .. kind[5], { Fmt(HIT * (1 - open)), T.TEXT }, { Fmt(HIT * (1 - guarded)), T.TEXT }, nil, kind[6])
    end
    local protection = GetString(SI_FURYSTANKTOOLS_NONE)
    if s.protection > 0 then
        protection = string.format("%d%% (%s)", zo_round(s.protection * 100),
            (s.buffs["Major Protection"] and s.buffs["Minor Protection"]) and (GetString(SI_FURYSTANKTOOLS_MAJOR_AND_MINOR))
            or s.buffs["Major Protection"] and (GetString(SI_FURYSTANKTOOLS_MAJOR)) or GetString(SI_FURYSTANKTOOLS_MINOR))
    end
    local stars = {}
    for _, entry in ipairs(s.cp.stars) do
        if entry.counted then stars[#stars + 1] = string.format("%s %s", entry.name, Pct(entry.value)) end
    end
    Note(string.format(GetString(SI_FURYSTANKTOOLS_COUNTED_PROTECTION_CHAMPION_POINTS), protection,
        #stars > 0 and table.concat(stars, ", ") or GetString(SI_FURYSTANKTOOLS_NONE)))
end

local function DrawHealth(s)
    local T = TT.Theme
    Section(GetString(SI_FURYSTANKTOOLS_EFFECTIVE_HEALTH), GetString(SI_FURYSTANKTOOLS_HOW_BIG_A_HIT_YOU_COULD))
    Heads(GetString(SI_FURYSTANKTOOLS_NOT_BLOCKING), GetString(SI_FURYSTANKTOOLS_BLOCKING), "")
    local physOpen, physBlock = Taken("physical", s, false), Taken("physical", s, true)
    local spellOpen, spellBlock = Taken("spell", s, false), Taken("spell", s, true)
    Row(GetString(SI_FURYSTANKTOOLS_AGAINST_PHYSICAL_DAMAGE), { Fmt(s.health / (1 - physOpen)), T.TEXT }, { Fmt(s.health / (1 - physBlock)), T.TEXT }, nil,
        GetString(SI_FURYSTANKTOOLS_YOUR_MAX_HEALTH_DIVIDED_BY_THE))
    Row(GetString(SI_FURYSTANKTOOLS_AGAINST_SPELL_DAMAGE), { Fmt(s.health / (1 - spellOpen)), T.TEXT }, { Fmt(s.health / (1 - spellBlock)), T.TEXT }, nil,
        GetString(SI_FURYSTANKTOOLS_YOUR_MAX_HEALTH_DIVIDED_BY_THE_2))
end

local CP_STATUS = {
    stat = GetString(SI_FURYSTANKTOOLS_IN_YOUR_STATS), area = GetString(SI_FURYSTANKTOOLS_AREA_ATTACKS_ONLY), overtime = GetString(SI_FURYSTANKTOOLS_OVER_TIME_ONLY),
}

local function DrawChampion(s)
    local T = TT.Theme
    Section(GetString(SI_FURYSTANKTOOLS_CHAMPION_POINTS_DEFENSE), GetString(SI_FURYSTANKTOOLS_YOUR_DEFENSIVE_CHAMPION_STARS_WITH_POINTS))
    if #s.cp.stars == 0 then
        Note(GetString(SI_FURYSTANKTOOLS_NO_POINTS_IN_HARDY_ELEMENTAL_AEGIS))
        return
    end
    Heads(GetString(SI_FURYSTANKTOOLS_POINTS), GetString(SI_FURYSTANKTOOLS_SLOT), GetString(SI_FURYSTANKTOOLS_IN_THE_NUMBERS))
    for _, entry in ipairs(s.cp.stars) do
        local slot = entry.slottable and (entry.slotted and (GetString(SI_FURYSTANKTOOLS_SLOTTED)) or GetString(SI_FURYSTANKTOOLS_NOT_SLOTTED)) or GetString(SI_FURYSTANKTOOLS_PASSIVE)
        local slotColor = (entry.slottable and not entry.slotted) and T.MUTED or T.TEXT
        local status, color
        if entry.pvpOnly then
            status, color = GetString(SI_FURYSTANKTOOLS_PVP_ONLY), T.MUTED
        elseif entry.slottable and not entry.slotted then
            status, color = GetString(SI_FURYSTANKTOOLS_NO_NOT_SLOTTED), T.MUTED
        elseif entry.unread and (entry.kind == "physical" or entry.kind == "spell" or entry.kind == "hit") then
            status, color = GetString(SI_FURYSTANKTOOLS_VALUE_NOT_READ), T.WARN
        elseif entry.counted then
            status, color = string.format(GetString(SI_FURYSTANKTOOLS_YES_PCT), Pct(entry.value)), entry.source == "built-in table" and T.WARN or T.GOOD
        else
            status, color = CP_STATUS[entry.kind] or GetString(SI_FURYSTANKTOOLS_NO), T.SUB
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
    Section(GetString(SI_FURYSTANKTOOLS_BLOCK_SUSTAIN))
    Row(GetString(SI_FURYSTANKTOOLS_BLOCK_COST_PER_HIT), { Fmt(s.blockCost), T.TEXT }, nil, nil, GetString(SI_FURYSTANKTOOLS_WHAT_ONE_BLOCKED_HIT_COSTS_YOU_2))
    local cost = math.max(s.blockCost, 1)
    Row(GetString(SI_FURYSTANKTOOLS_BLOCKS_FROM_FULL_STAMINA), { Fmt(math.floor(s.stamina / cost)), T.TEXT }, nil, nil,
        GetString(SI_FURYSTANKTOOLS_YOUR_MAX_STAMINA_DIVIDED_BY_THE))
    Row(GetString(SI_FURYSTANKTOOLS_BLOCKS_FROM_FULL_MAGICKA), { Fmt(math.floor(s.magicka / cost)), T.TEXT }, nil, nil,
        GetString(SI_FURYSTANKTOOLS_YOUR_MAX_MAGICKA_DIVIDED_BY_THE))
    Note(GetString(SI_FURYSTANKTOOLS_NOT_COUNTING_REGEN_THE_REGEN_OF))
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
                    Cell({ x + 230, 110 }, string.format("%d%%", zo_round(fraction * 100)), LibFury.FONT_18_THICK, UptimeColor(fraction), TEXT_ALIGN_RIGHT, nil, true)
                else
                    Cell({ x + 230, 110 }, up and (GetString(SI_FURYSTANKTOOLS_UP)) or "-", LibFury.FONT_18_THICK, up and T.GOOD or T.MUTED, TEXT_ALIGN_RIGHT, nil, true)
                end
            end
        end
        y = y + LINE_H
    end
end

local function FightNote(total, now)
    local length = zo_round(math.max(uptime.lastMs - uptime.startMs, 0) / 1000)
    Note(string.format(GetString(SI_FURYSTANKTOOLS_UPTIME_IN_YOUR_FIGHT_BRIGHT_NAME),
        uptime.over and (GetString(SI_FURYSTANKTOOLS_LAST_2)) or GetString(SI_FURYSTANKTOOLS_CURRENT), math.floor(length / 60), length % 60))
end

local function DrawBuffs(sv, s, now)
    Section(GetString(SI_FURYSTANKTOOLS_YOUR_DEFENSIVE_BUFFS), GetString(SI_FURYSTANKTOOLS_THE_BUFFS_ON_YOU_WITH_TRACK))
    if sv.fightOn and uptime.samples > 0 then
        FightNote(uptime.samples, now)
        Grid(BUFFS, s.buffs, uptime.buffs, uptime.samples)
    else
        Grid(BUFFS, s.buffs)
    end
end

local function DrawTarget(sv, now)
    Section(GetString(SI_FURYSTANKTOOLS_DEBUFFS_ON_YOUR_TARGET), GetString(SI_FURYSTANKTOOLS_UPTIME_HOW_MUCH_OF_THE_FIGHT))
    if not sv.fightOn then
        Note(GetString(SI_FURYSTANKTOOLS_TURN_ON_TRACK_FIGHTS_FOR_THE))
        return
    end
    if not lastTarget or uptime.targetSamples == 0 then
        Note(GetString(SI_FURYSTANKTOOLS_NO_TARGET_YET_FIGHT_A_BOSS))
        Grid(DEBUFFS, nil)
        return
    end
    local ago = zo_round((now - lastTarget.ms) / 1000)
    Note(string.format(GetString(SI_FURYSTANKTOOLS_LAST_READ_UPTIME_IN_YOUR_FIGHT), lastTarget.name,
        ago <= 1 and (GetString(SI_FURYSTANKTOOLS_NOW_2)) or string.format(GetString(SI_FURYSTANKTOOLS_N_S_AGO), ago), uptime.over and (GetString(SI_FURYSTANKTOOLS_LAST_2)) or GetString(SI_FURYSTANKTOOLS_CURRENT)))
    Grid(DEBUFFS, lastTarget.has, uptime.debuffs, uptime.targetSamples)
end

local function Duration(ms)
    local seconds = zo_round(ms / 1000)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

------------------------------------------------------------------------------
-- Fights: the last fight (live) and saved fights. A fight is kept as a "snapshot": plain text
-- and color names only, so the same drawing works for both and saved fights stay small.
-- Saving fights is modeled on Combat Metrics by Solinur (idea only, written from scratch).
------------------------------------------------------------------------------
local TAUNT_TIP = GetString(SI_FURYSTANKTOOLS_TAUNT_UP_HOW_MUCH_OF_THE)
local viewIndex = 0            -- 0: the last fight (live); 1..n: FightList()
local fightDrop, keepButton, nameButton, postButton, deleteButton
local RefreshNow                -- Refresh, for code above it (2026.12.11.01)

-- The name of a theme color, so a saved fight can keep its colors.
local function ColorName(color)
    local T = TT.Theme
    for _, name in ipairs({ "GOOD", "WARN", "BAD", "MUTED", "TEXT", "BLUE", "SUB" }) do
        if T[name] == color then return name end
    end
    return "TEXT"
end

-- The last fight as a snapshot. nil while there is nothing yet.
local function Snapshot(now)
    local snap = { lines = {}, missed = {}, taunts = {} }
    for _, line in ipairs(TT.LiveLines(now)) do
        snap.lines[#snap.lines + 1] = { key = line.key, label = line.label, text = line.text, color = ColorName(line.color) }
    end
    for _, entry in ipairs(TT.MissedRecent()) do
        snap.missed[#snap.missed + 1] = string.format("%s %s", entry.name, Fmt(entry.value))
    end
    local count, biggest = TT.MissedSummary()
    snap.biggestMissed = count > 0 and biggest or nil
    local fight, going = TT.FightSummary()
    local list = {}
    for _, entry in pairs(fight.mobs) do list[#list + 1] = entry end
    table.sort(list, function(a, b) return a.firstMs < b.firstMs end)
    local stop = fight.endMs or now
    if #list > 0 then
        -- Whole sentences for 1 and for more taunts and mobs, so each language can say them its own way.
        local format = fight.taunts == 1
            and (#list == 1 and SI_FURYSTANKTOOLS_LONG_1_TAUNT_CAST_ON_1_MOB or SI_FURYSTANKTOOLS_LONG_1_TAUNT_CAST_ON_N_MOBS)
            or (#list == 1 and SI_FURYSTANKTOOLS_LONG_N_TAUNTS_CAST_ON_1_MOB or SI_FURYSTANKTOOLS_LONG_N_TAUNTS_CAST_ON_N_MOBS)
        snap.tauntNote = string.format(GetString(format), going and (GetString(SI_FURYSTANKTOOLS_GOING_ON)) or GetString(SI_FURYSTANKTOOLS_OVER),
            Duration(stop - fight.startMs), fight.taunts, #list)
        -- 1.0.37: taunt skills that hit and did not taunt (immune mob, or the game refused it).
        local misses = fight.misses or 0
        if misses > 0 then
            snap.tauntNote = snap.tauntNote .. string.format(GetString(SI_FURYSTANKTOOLS_MORE_DID_NOT_LAND), misses)
        end
    end
    for index = 1, math.min(#list, 12) do
        local entry = list[index]
        local up = entry.upMs + (entry.since and (now - entry.since) or 0)
        local span = math.max(TT.TauntSpan(entry, stop), 1)   -- 1.0.32: less the time a boss was away
        snap.taunts[#snap.taunts + 1] = { name = entry.name, dead = entry.dead, up = zo_clamp(up / span, 0, 1),
            losses = entry.losses, immunes = entry.immunes }
    end
    snap.moreMobs = math.max(#list - 12, 0)
    -- 1.0.32: every debuff from the page's list that was on your target, with its uptime, so a
    -- saved fight keeps them all (the Battle Box lines keep only the ones switched on there).
    local counts, total = TT.DebuffUptime()
    if total > 0 then
        snap.debuffs = {}
        for _, entry in ipairs(DEBUFFS) do
            local count = counts[entry.name] or 0
            if count > 0 then snap.debuffs[#snap.debuffs + 1] = { name = entry.name, up = count / total } end
        end
    end
    snap.details = TT.DetailsSnapshot(now)
    -- Taunt drops, in seconds from the start of the fight (for the graph and the list).
    local base = TT.DetailsStartMs()
    if snap.details and base > 0 then
        local first = TT.FirstTauntMs()
        snap.details.tauntFirst = first and math.max((first - base) / 1000, 0) or nil
        local drops = {}
        for _, drop in ipairs(TT.TauntDrops(now)) do
            drops[#drops + 1] = { name = drop.name, at = math.max((drop.fromMs - base) / 1000, 0),
                                  len = (drop.toMs - drop.fromMs) / 1000, open = drop.open }
        end
        snap.details.tauntDrops = drops
    end
    return snap
end

------------------------------------------------------------------------------
-- Fight details (FightDetails.lua): the deeper tables under Your last fight. Ideas from Combat
-- Metrics by Solinur; written from scratch.
------------------------------------------------------------------------------
local GRAPH_H = 150
local graphBox, graphBg
local graphLines, graphBars = {}, {}
local linesUsed, barsUsed = 0, 0

local function Short(n)
    n = n or 0
    if n >= 1000000 then return TT.Theme.Fmt("%.2fm", n / 1000000) end
    if n >= 1000 then return TT.Theme.Fmt("%.1fk", n / 1000) end
    return tostring(zo_round(n))
end

local function Clock(seconds)
    seconds = math.floor(seconds or 0)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- A small violet heading inside a section.
local function Sub(text, tip)
    local T = TT.Theme
    y = y + 6
    Cell({ 0, WIDTH }, text, T.FONT_HEADER, T.VIOLET, nil, tip, true)
    y = y + LINE_H
end

local function GraphLine(x1, y1, x2, y2, color)
    linesUsed = linesUsed + 1
    local line = graphLines[linesUsed]
    if not line then
        line = WINDOW_MANAGER:CreateControl(NAME .. "GraphLine" .. linesUsed, graphBox, CT_LINE)
        line:SetThickness(2)
        line:SetDrawLayer(DL_CONTROLS)
        graphLines[linesUsed] = line
    end
    line:SetColor(color:UnpackRGBA())
    line:ClearAnchors()
    line:SetAnchor(TOPLEFT, graphBox, TOPLEFT, x1, y1)
    line:SetAnchor(BOTTOMRIGHT, graphBox, TOPLEFT, x2, y2)
    line:SetHidden(false)
end

local function GraphBar(x, width, height, color)
    barsUsed = barsUsed + 1
    local bar = graphBars[barsUsed]
    if not bar then
        bar = TT.Theme.Rect(NAME .. "GraphBar" .. barsUsed, graphBox, color, DL_CONTROLS, 1)
        graphBars[barsUsed] = bar
    end
    bar:SetColor(color:UnpackRGBA())
    bar:SetAlpha(0.45)
    bar:ClearAnchors()
    height = math.max(height, 1)
    bar:SetAnchor(TOPLEFT, graphBox, TOPLEFT, x, GRAPH_H - height)
    bar:SetDimensions(math.max(width, 1), height)
    bar:SetHidden(false)
end

-- The taunt strip under the graph: one piece of it.
local BAND_H, BAND_GAP = 8, 4
local bandBars, bandsUsed = {}, 0
local function GraphBand(x, width, color)
    bandsUsed = bandsUsed + 1
    local bar = bandBars[bandsUsed]
    if not bar then
        bar = TT.Theme.Rect(NAME .. "GraphBand" .. bandsUsed, graphBox, color, DL_CONTROLS, 1)
        bandBars[bandsUsed] = bar
    end
    bar:SetColor(color:UnpackRGBA())
    bar:SetAlpha(0.9)
    bar:ClearAnchors()
    bar:SetAnchor(TOPLEFT, graphBox, TOPLEFT, x, GRAPH_H + BAND_GAP)
    bar:SetDimensions(math.max(width, 2), BAND_H)
    bar:SetHidden(false)
end

-- 1.0.17: a graph that is already on screen (a saved fight, or a fight that is over) is left as
-- it is instead of being taken down and put up again twice a second.
local graphKept = false        -- this draw wants the graph that is already up
local graphOf, graphAtY, graphDetails = nil, nil, nil
local childHeight = nil

local function HideGraph()
    graphOf, graphAtY, graphDetails = nil, nil, nil
    if not graphBox then return end
    graphBox:SetHidden(true)
    for _, line in ipairs(graphLines) do line:SetHidden(true) end
    for _, bar in ipairs(graphBars) do bar:SetHidden(true) end
    for _, bar in ipairs(bandBars) do bar:SetHidden(true) end
    linesUsed, barsUsed, bandsUsed = 0, 0, 0
end

-- Health, stamina, magicka and boss health as lines (0 to 100%), damage taken as bars.
local function DrawGraph(g, seconds, dd)
    local T = TT.Theme
    local n = #g.h
    if n < 2 then
        Note(GetString(SI_FURYSTANKTOOLS_NOT_ENOUGH_OF_THE_FIGHT_FOR))
        return
    end
    local maxDmg = 1
    for _, value in ipairs(g.dmg) do maxDmg = math.max(maxDmg, value) end
    local hasBand = dd and dd.tauntFirst ~= nil
    local same = graphOf == g and graphAtY == y and graphDetails == dd
    graphKept = true
    if not same then
    HideGraph()
    graphOf, graphAtY, graphDetails = g, y, dd
    graphBox:ClearAnchors()
    graphBox:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
    graphBox:SetDimensions(WIDTH, GRAPH_H)
    graphBox:SetHidden(false)
    local step = WIDTH / (n - 1)
    for index, value in ipairs(g.dmg) do
        GraphBar(math.max((index - 1) * step - step / 2 + 1, 0), step - 2, value / maxDmg * GRAPH_H, T.ORANGE)
    end
    local function Series(values, color)
        for index = 1, #values - 1 do
            local a, b = values[index], values[index + 1]
            if a and b and a >= 0 and b >= 0 then
                GraphLine((index - 1) * step, GRAPH_H - a / 100 * GRAPH_H,
                          index * step, GRAPH_H - b / 100 * GRAPH_H, color)
            end
        end
    end
    Series(g.boss, T.TEXT)
    Series(g.m, T.BLUE)
    Series(g.s, T.GOOD)
    Series(g.h, T.BAD)
    -- Taunts: a strip under the graph, green while your taunt was up, red while it was down, and
    -- a red line up the graph where each drop started.
    if hasBand then
        local function X(t) return zo_clamp(t / seconds * WIDTH, 0, WIDTH) end
        local first = X(dd.tauntFirst)
        if first > 0 then GraphBand(0, first, T.MUTED) end
        GraphBand(first, WIDTH - first, T.GOOD)
        for _, drop in ipairs(dd.tauntDrops or {}) do
            local x1, x2 = X(drop.at), X(drop.at + drop.len)
            GraphBand(x1, x2 - x1, T.BAD)
            GraphLine(x1, 0, x1 + 1, GRAPH_H, T.BAD)
        end
        graphBox:SetDimensions(WIDTH, GRAPH_H + BAND_GAP + BAND_H)
    end
    end   -- not same
    y = y + GRAPH_H + (hasBand and (BAND_GAP + BAND_H) or 0) + 6
    Note(string.format(GetString(SI_FURYSTANKTOOLS_RED_YOUR_HEALTH_GREEN_STAMINA_BLUE),
        Short(maxDmg), hasBand and (GetString(SI_FURYSTANKTOOLS_STRIP_BELOW_YOUR_TAUNT_GREEN_WHILE)) or "",
        Clock(seconds)))
end

-- 1.0.21: a player by @account or by character, as picked in Tank Toolset settings > Tank page and
-- fights > Show players as (1.0.22: Account is the default). A fight keeps the @account of each
-- group member it saw. 1.0.22: when a fight has none (fights saved before 1.0.21, or a healer
-- who left the group before the fight was read), the name is looked up in your group, your
-- guilds and your friends list as they are now. Pets, companions and anyone not found there keep
-- the name they had in the fight.
local ROSTER_MS = 60000        -- the guild and friends lookup is read again at most once a minute
local roster, rosterMs = {}, nil

local function ReadRoster()
    roster = {}
    rosterMs = GetFrameTimeMilliseconds()
    roster[TT.PlainName(GetUnitName("player"))] = GetUnitDisplayName("player")
    for index = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(index)
        if tag and DoesUnitExist(tag) then roster[TT.PlainName(GetUnitName(tag))] = GetUnitDisplayName(tag) end
    end
    for g = 1, GetNumGuilds() do
        local guildId = GetGuildId(g)
        for i = 1, GetNumGuildMembers(guildId) do
            local account = GetGuildMemberInfo(guildId, i)
            local hasCharacter, character = GetGuildMemberCharacterInfo(guildId, i)
            if hasCharacter and character and character ~= "" then roster[TT.PlainName(character)] = account end
        end
    end
    for i = 1, GetNumFriends() do
        local account = GetFriendInfo(i)
        local hasCharacter, character = GetFriendCharacterInfo(i)
        if hasCharacter and character and character ~= "" then roster[TT.PlainName(character)] = account end
    end
end

local function LookUpAccount(name)
    if not rosterMs or (roster[name] == nil and GetFrameTimeMilliseconds() - rosterMs > ROSTER_MS) then ReadRoster() end
    return roster[name]
end

local function Who(name, account)
    if TT.SV().namesAs ~= "account" or not name then return name end
    if type(account) ~= "string" or account == "" then account = LookUpAccount(name) end
    if type(account) == "string" and account ~= "" then return ZO_FormatUserFacingDisplayName(account) end
    return name
end

local function DrawDetails(dd)
    local T = TT.Theme
    local seconds = dd.seconds
    if dd.result then Note(string.format(GetString(SI_FURYSTANKTOOLS_BOSS_RESULT), dd.result)) end

    Sub(GetString(SI_FURYSTANKTOOLS_FIGHT_GRAPH), GetString(SI_FURYSTANKTOOLS_YOUR_HEALTH_STAMINA_AND_MAGICKA_THE))
    DrawGraph(dd.graph, seconds, dd)

    local h = dd.hit
    local total = h.normal + h.crit + h.blocked + h.dot + h.shielded
    Sub(GetString(SI_FURYSTANKTOOLS_HITS_ON_YOU), GetString(SI_FURYSTANKTOOLS_ALL_THE_DAMAGE_ON_YOU_SPLIT))
    Heads(GetString(SI_FURYSTANKTOOLS_DAMAGE), GetString(SI_FURYSTANKTOOLS_HITS), GetString(SI_FURYSTANKTOOLS_SHARE))
    local function Kind(label, amount, hits, tip)
        Row(label, { Short(amount), T.TEXT }, { hits and tostring(hits) or "", T.TEXT },
            { total > 0 and string.format("%d%%", zo_round(amount / total * 100)) or "-", T.SUB }, tip)
    end
    Kind(GetString(SI_FURYSTANKTOOLS_NORMAL_HITS), h.normal, h.normalN, GetString(SI_FURYSTANKTOOLS_HITS_YOU_DIDN_T_BLOCK))
    Kind(GetString(SI_FURYSTANKTOOLS_CRITICAL_HITS), h.crit, h.critN, GetString(SI_FURYSTANKTOOLS_CRITICAL_HITS_YOU_DIDN_T_BLOCK))
    Kind(GetString(SI_FURYSTANKTOOLS_BLOCKED_HITS), h.blocked, h.blockedN, GetString(SI_FURYSTANKTOOLS_HITS_YOU_BLOCKED_THE_DAMAGE_THAT))
    Kind(GetString(SI_FURYSTANKTOOLS_DAMAGE_OVER_TIME), h.dot, h.dotN, GetString(SI_FURYSTANKTOOLS_TICKS_OF_DAMAGE_OVER_TIME_CAN))
    Kind(GetString(SI_FURYSTANKTOOLS_SHIELDED), h.shielded, nil, GetString(SI_FURYSTANKTOOLS_DAMAGE_YOUR_DAMAGE_SHIELDS_SOAKED_UP))

    if #dd.abilities > 0 then
        Sub(GetString(SI_FURYSTANKTOOLS_DAMAGE_BY_ATTACK), GetString(SI_FURYSTANKTOOLS_EACH_ENEMY_ATTACK_THAT_HIT_YOU))
        Heads(GetString(SI_FURYSTANKTOOLS_BLOCKED), GetString(SI_FURYSTANKTOOLS_DAMAGE), GetString(SI_FURYSTANKTOOLS_BIGGEST))
        for _, entry in ipairs(dd.abilities) do
            local hits = entry.hits or 0
            local share = hits > 0 and (entry.blocked or 0) / hits or nil
            Row(entry.name, { share and string.format(GetString(SI_FURYSTANKTOOLS_OF), entry.blocked or 0, hits) or GetString(SI_FURYSTANKTOOLS_OVER_TIME),
                    share and (share >= 0.7 and T.GOOD or share >= 0.4 and T.WARN or T.BAD) or T.MUTED },
                { Short(entry.total), T.TEXT }, { Short(entry.max), T.TEXT })
        end
        if dd.moreAbilities > #dd.abilities then Note(string.format(GetString(SI_FURYSTANKTOOLS_AND_MORE), dd.moreAbilities - #dd.abilities)) end
    end

    if #dd.enemies > 0 then
        Sub(GetString(SI_FURYSTANKTOOLS_DAMAGE_BY_ENEMY), GetString(SI_FURYSTANKTOOLS_WHICH_ENEMIES_HURT_YOU_MOST))
        Heads(GetString(SI_FURYSTANKTOOLS_HITS), GetString(SI_FURYSTANKTOOLS_DAMAGE), GetString(SI_FURYSTANKTOOLS_SHARE))
        local all = h.normal + h.crit + h.blocked + h.dot
        for _, entry in ipairs(dd.enemies) do
            Row(entry.name, { tostring(entry.hits or 0), T.TEXT }, { Short(entry.total), T.TEXT },
                { all > 0 and string.format("%d%%", zo_round(entry.total / all * 100)) or "-", T.SUB })
        end
    end

    Sub(GetString(SI_FURYSTANKTOOLS_BIG_HITS), GetString(SI_FURYSTANKTOOLS_HITS_OF_10_OF_YOUR_MAX))
    if #dd.big == 0 then
        Note(GetString(SI_FURYSTANKTOOLS_NONE_2))
    else
        Heads(GetString(SI_FURYSTANKTOOLS_TIME), GetString(SI_FURYSTANKTOOLS_DAMAGE), GetString(SI_FURYSTANKTOOLS_BLOCKED))
        for _, entry in ipairs(dd.big) do
            Row(entry.name, { Clock(entry.t), T.SUB }, { Fmt(entry.value), T.TEXT },
                { entry.blocked and (GetString(SI_FURYSTANKTOOLS_YES_2)) or GetString(SI_FURYSTANKTOOLS_NO), entry.blocked and T.GOOD or T.BAD })
        end
    end

    Sub(GetString(SI_FURYSTANKTOOLS_YOUR_DEATHS), GetString(SI_FURYSTANKTOOLS_WHEN_YOU_DIED_AND_THE_LAST))
    if #dd.deaths == 0 then
        Note(GetString(SI_FURYSTANKTOOLS_YOU_DIDN_T_DIE))
    else
        Heads(GetString(SI_FURYSTANKTOOLS_TIME), GetString(SI_FURYSTANKTOOLS_LAST_HIT), GetString(SI_FURYSTANKTOOLS_FROM))
        for _, entry in ipairs(dd.deaths) do
            Row(entry.name, { Clock(entry.t), T.BAD }, { Fmt(entry.value), T.TEXT }, { entry.from, T.SUB })
        end
    end

    if #dd.healers > 0 then
        Sub(GetString(SI_FURYSTANKTOOLS_WHO_HEALED_YOU), GetString(SI_FURYSTANKTOOLS_HEALING_YOU_GOT_BY_WHO_CAST))
        Heads(GetString(SI_FURYSTANKTOOLS_HEALING), GetString(SI_FURYSTANKTOOLS_PER_SECOND), nil)
        for _, entry in ipairs(dd.healers) do
            Row(Who(entry.name, entry.account), { Short(entry.total), T.GOOD }, { Short(entry.total / seconds) .. "/s", T.TEXT })
        end
    end

    Sub(GetString(SI_LIBFURY_W_RESOURCES), GetString(SI_FURYSTANKTOOLS_STAMINA_AND_MAGICKA_YOU_SPENT_BLOCKS))
    Heads(GetString(SI_FURYSTANKTOOLS_SPENT), GetString(SI_FURYSTANKTOOLS_GOT_BACK), GetString(SI_FURYSTANKTOOLS_PER_SECOND))
    for _, entry in ipairs({ { GetString(SI_ATTRIBUTES3), dd.stamina }, { GetString(SI_ATTRIBUTES2), dd.magicka } }) do
        local net = (entry[2].gained - entry[2].spent) / seconds
        Row(entry[1], { Short(entry[2].spent), T.TEXT }, { Short(entry[2].gained), T.TEXT },
            { string.format("%s%s/s", net >= 0 and "+" or "-", Short(math.abs(net))), net >= 0 and T.GOOD or T.BAD })
    end

    if dd.tauntFirst then
        Sub(GetString(SI_FURYSTANKTOOLS_TAUNT_DROPS), GetString(SI_FURYSTANKTOOLS_EVERY_TIME_YOUR_TAUNT_FELL_OFF))
        local drops = dd.tauntDrops or {}
        if #drops == 0 then
            Note(GetString(SI_FURYSTANKTOOLS_YOUR_TAUNT_NEVER_DROPPED_THIS_FIGHT))
        else
            local downTotal = 0
            Heads(GetString(SI_FURYSTANKTOOLS_DROPPED_AT), GetString(SI_FURYSTANKTOOLS_DOWN_FOR), nil)
            for _, drop in ipairs(drops) do
                downTotal = downTotal + drop.len
                local long = drop.open and TT.Theme.Fmt(GetString(SI_FURYSTANKTOOLS_S_NEVER_BACK), drop.len) or TT.Theme.Fmt(GetString(SI_FURYSTANKTOOLS_S), drop.len)
                Row(drop.name, { Clock(drop.at), T.TEXT }, { long, drop.len >= 2 and T.BAD or T.WARN })
            end
            Note(TT.Theme.Fmt(GetString(#drops == 1 and SI_FURYSTANKTOOLS_N1_DROP_S_DOWN_IN_ALL or SI_FURYSTANKTOOLS_N_DROPS_S_DOWN_IN_ALL), #drops, downTotal))
        end
    end

    Sub(GetString(SI_FURYSTANKTOOLS_TAUNTS_AND_SKILLS), GetString(SI_FURYSTANKTOOLS_HOW_OFTEN_YOU_TAUNTED_THE_SKILLS))
    local perMinute = dd.taunts / (seconds / 60)
    Row(GetString(SI_FURYSTANKTOOLS_TAUNTS_2), { tostring(dd.taunts), T.TEXT }, { TT.Theme.Fmt(GetString(SI_FURYSTANKTOOLS_A_MINUTE), perMinute), T.TEXT },
        { dd.taunts > 1 and TT.Theme.Fmt(GetString(SI_FURYSTANKTOOLS_EVERY_S), seconds / dd.taunts) or "-", T.SUB },
        GetString(SI_FURYSTANKTOOLS_ALL_YOUR_TAUNTS_THIS_FIGHT_HOW))
    if #dd.casts > 0 then
        Heads(GetString(SI_FURYSTANKTOOLS_CASTS), GetString(SI_FURYSTANKTOOLS_A_MINUTE_2), nil)
        for _, entry in ipairs(dd.casts) do
            Row(entry.name, { tostring(entry.n), T.TEXT }, { TT.Theme.Fmt("%.1f", entry.n / (seconds / 60)), T.SUB })
        end
    end

    -- 1.0.51: stuns, break frees and synergies (saved fights from before 1.0.51 have none).
    if dd.cc ~= nil then
        local function PerMinute(n) return { TT.Theme.Fmt("%.1f", n / (seconds / 60)), T.SUB } end
        Sub(GetString(SI_FURYSTANKTOOLS_STUNS_AND_SYNERGIES), GetString(SI_FURYSTANKTOOLS_HOW_OFTEN_YOU_WERE_STUNNED_OR))
        Heads(GetString(SI_LIBFURY_W_COUNT), GetString(SI_FURYSTANKTOOLS_A_MINUTE_2), nil)
        Row(GetString(SI_FURYSTANKTOOLS_STUNNED_OR_KNOCKED_DOWN), { tostring(dd.cc), T.TEXT }, PerMinute(dd.cc), nil,
            GetString(SI_FURYSTANKTOOLS_STUNS_KNOCKBACKS_AND_KNOCKDOWNS_FEARS_LEVITATES))
        Row(GetString(SI_FURYSTANKTOOLS_BROKE_FREE), { tostring(dd.breaks), T.TEXT }, PerMinute(dd.breaks), nil,
            GetString(SI_FURYSTANKTOOLS_YOUR_BREAK_FREE_PRESSES_ALSO_THE))
        local sat = dd.cc - dd.breaks
        if sat > 0 then
            Note(string.format(GetString(SI_FURYSTANKTOOLS_YOU_DIDN_T_BREAK_WAITED_IT), sat))
        end
        local total = 0
        for _, entry in ipairs(dd.synergies) do total = total + entry.n end
        Row(GetString(SI_FURYSTANKTOOLS_SYNERGIES_TAKEN), { tostring(total), T.TEXT }, PerMinute(total), nil,
            GetString(SI_FURYSTANKTOOLS_SYNERGIES_YOU_TOOK_BY_THE_GAME))
        for _, entry in ipairs(dd.synergies) do
            Row("    " .. entry.name, { tostring(entry.n), T.TEXT }, PerMinute(entry.n))
        end
        -- 2026.12.20.02: synergies you gave (saved fights from before have none).
        if dd.given then
            local gave = 0
            for _, entry in ipairs(dd.given) do gave = gave + entry.n end
            Row(GetString(SI_FURYSTANKTOOLS_SYNERGIES_YOU_GAVE), { tostring(gave), T.TEXT }, PerMinute(gave), nil,
                GetString(SI_FURYSTANKTOOLS_SYNERGIES_YOU_GAVE_TIP))
            for _, entry in ipairs(dd.given) do
                Row("    " .. entry.name, { tostring(entry.n), T.TEXT }, PerMinute(entry.n))
            end
        end
    end

    if #dd.sets > 0 then
        Sub(GetString(SI_FURYSTANKTOOLS_YOUR_SETS), GetString(SI_FURYSTANKTOOLS_THE_SETS_YOU_WORE_READ_FROM))
        Heads(GetString(SI_FURYSTANKTOOLS_ON_TARGET), GetString(SI_FURYSTANKTOOLS_ON_YOU), GetString(SI_FURYSTANKTOOLS_ON_GROUP))
        local function Up(value)
            if not value or value == 0 then return { "-", T.MUTED } end
            return { string.format("%d%%", zo_round(value * 100)), value >= 0.9 and T.GOOD or value >= 0.7 and T.WARN or T.BAD }
        end
        for _, set in ipairs(dd.sets) do
            Row(string.format("%s (%d/%d)", set.name, set.worn or 0, set.max or 0), Up(set.onTarget), Up(set.onYou), Up(set.onGroup),
                GetString(SI_FURYSTANKTOOLS_HOW_MUCH_OF_THE_FIGHT_THIS))
        end
    end

    if #dd.group > 0 then
        Sub(string.format(GetString(SI_FURYSTANKTOOLS_MAJOR_AND_MINOR_ON_YOUR_GROUP), dd.groupSize or 0),
            GetString(SI_FURYSTANKTOOLS_EACH_MAJOR_AND_MINOR_BUFF_YOUR))
        Heads(GetString(SI_FURYSTANKTOOLS_AVERAGE), GetString(SI_FURYSTANKTOOLS_LOWEST), GetString(SI_FURYSTANKTOOLS_WHO))
        for _, entry in ipairs(dd.group) do
            Row(entry.name, { string.format("%d%%", zo_round(entry.avg * 100)), entry.avg >= 0.9 and T.GOOD or entry.avg >= 0.7 and T.WARN or T.TEXT },
                { string.format("%d%%", zo_round(entry.low * 100)), T.SUB }, { entry.lowName and Who(entry.lowName, entry.lowAccount) or "", T.SUB })
        end
    end
end

local function DrawSnapshot(snap, tips)
    local T = TT.Theme
    for _, line in ipairs(snap.lines) do
        local tip = tips[line.key]
        if type(tip) == "function" then tip = tip() end
        Row(line.label, nil, nil, { line.text, T[line.color] or T.TEXT }, tip)
    end
    if #snap.missed > 0 then Note(string.format(GetString(SI_FURYSTANKTOOLS_LAST_MISSED_BLOCKS_LIST), table.concat(snap.missed, ", "))) end
    if snap.biggestMissed then Note(string.format(GetString(SI_FURYSTANKTOOLS_BIGGEST_MISSED_BLOCK), Fmt(snap.biggestMissed))) end
    -- 1.0.32: the debuffs on your target, the ones not already shown as a line above.
    if snap.debuffs and #snap.debuffs > 0 then
        local shown = {}
        for _, line in ipairs(snap.lines) do
            if LINE_DEBUFF[line.key] then shown[LINE_DEBUFF[line.key]] = true end
        end
        local first = true
        for _, entry in ipairs(snap.debuffs) do
            if not shown[entry.name] then
                if first then
                    y = y + 8
                    Note(GetString(SI_FURYSTANKTOOLS_DEBUFFS_ON_YOUR_TARGET_UPTIME_IN))
                    first = false
                end
                Row(entry.name, nil, nil, { Pct(entry.up), UptimeColor(entry.up) }, DEBUFF_TIP[entry.name])
            end
        end
    end
    y = y + 8
    if #snap.taunts == 0 then
        Note(GetString(SI_FURYSTANKTOOLS_NO_TAUNTS_IN_THIS_FIGHT))
    else
        Note(snap.tauntNote)
        Heads(GetString(SI_FURYSTANKTOOLS_TAUNT_UP), GetString(SI_FURYSTANKTOOLS_DROPPED), GetString(SI_FURYSTANKTOOLS_IMMUNE))
        for _, entry in ipairs(snap.taunts) do
            local color = entry.up >= 0.9 and T.GOOD or entry.up >= 0.7 and T.WARN or T.BAD
            Row(entry.dead and string.format(GetString(SI_FURYSTANKTOOLS_NAME_DIED), entry.name) or entry.name, { Pct(entry.up), color },
                { tostring(entry.losses), entry.losses > 0 and T.BAD or T.TEXT },
                { tostring(entry.immunes), entry.immunes > 0 and T.BLUE or T.TEXT }, TAUNT_TIP)
        end
        if snap.moreMobs > 0 then Note(string.format(GetString(SI_FURYSTANKTOOLS_AND_MORE), snap.moreMobs)) end
    end
    if snap.details and snap.details.started then DrawDetails(snap.details) end
end

local miniTips = nil            -- 1.0.17: the Battle Box tips, fetched once (they never change)

local MAX_SAVED = 50

-- Adds what the fight was (boss, zone, date, length) to a snapshot.
local function Stamp(snap, info)
    snap.when = GetTimeStamp()
    snap.whenText = GetDateStringFromTimestamp(snap.when) .. " " .. GetTimeString()
    snap.zone = info.zone
    snap.boss = info.boss
    snap.duration = Duration(info.durationMs)
    snap.seconds = zo_round((info.durationMs or 0) / 1000)
    snap.build = LibFury.Roles.Build()   -- the Armory Toolset build that was loaded, if any
    return snap
end

-- Called by the Battle Box code once a fight is over (Mini.lua). info: boss, zone, durationMs.
-- Holds the last boss fight, and keeps the last fights when that is on. Saving for good is
-- only by hand (the Save button).
function TT.FightEnded(info)
    local sv = TT.SV()
    if not sv.fightOn then return end
    local snap
    if sv.holdBoss and info.boss then
        snap = Stamp(Snapshot(GetFrameTimeMilliseconds()), info)
        sv.lastBoss = snap
    end
    if sv.autoOn and (info.boss or not sv.autoBossOnly) and info.durationMs >= sv.autoMinSeconds * 1000 then
        snap = snap or Stamp(Snapshot(GetFrameTimeMilliseconds()), info)
        table.insert(sv.autoFights, 1, snap)
        while #sv.autoFights > sv.autoMax do table.remove(sv.autoFights) end
    end
end

-- Everything that can be looked at, in the order Older steps through it. Index 0 is the live
-- last fight, so this list starts at 1.
local function FightList()
    local sv = TT.SV()
    local list = {}
    if sv.lastBoss then list[#list + 1] = { snap = sv.lastBoss, kind = "boss" } end
    for index, snap in ipairs(sv.fights) do list[#list + 1] = { snap = snap, kind = "saved", index = index, count = #sv.fights } end
    for index, snap in ipairs(sv.autoFights) do list[#list + 1] = { snap = snap, kind = "auto", index = index, count = #sv.autoFights } end
    return list
end

local NAME_DIALOG = "FURYSTANKTOOLS_NAME_FIGHT"

-- One chat line about a fight (the Post button).
local function PostText(snap)
    local values = {}
    for _, line in ipairs(snap.lines) do values[line.key] = line.text end
    local parts = { "Tank Toolset:" }
    local what = snap.title or snap.boss
    if what then parts[#parts + 1] = what end
    if snap.details and snap.details.result then parts[#parts + 1] = "(" .. snap.details.result .. ")" end
    parts[#parts + 1] = (values.fight or snap.duration or "") .. ","
    local stats = {}
    local function Add(label, key)
        if values[key] and values[key] ~= "-" then stats[#stats + 1] = label .. " " .. values[key] end
    end
    Add(GetString(SI_FURYSTANKTOOLS_TAUNT_UP_2), "taunt")
    Add(GetString(SI_FURYSTANKTOOLS_BLOCK_UP_2), "block")
    Add(GetString(SI_FURYSTANKTOOLS_HITS_BLOCKED_2), "blocked")
    Add(GetString(SI_FURYSTANKTOOLS_MISSED_BLOCKS_2), "missed")
    if snap.details then stats[#stats + 1] = string.format(GetString(SI_FURYSTANKTOOLS_DEATHS_N), #snap.details.deaths) end
    parts[#parts + 1] = table.concat(stats, ", ")
    local text = table.concat(parts, " ")
    if #text > 340 then text = string.sub(text, 1, 340) end
    return text
end

-- One fight, every side (LibFury.Roles): the lines of a kept fight in a time window, for another
-- role toolset's Fights tab; and opening that fight on the tank page.
local function FightInWindow(from, to)
    local list = FightList()
    local snaps = {}
    for index, entry in ipairs(list) do snaps[index] = entry.snap end
    local snap = LibFury.Roles.Pick(snaps, from, to, "when")
    if not snap then return nil end
    for index, other in ipairs(snaps) do
        if other == snap then return snap, index end
    end
end

local function SideLines(from, to)
    local snap = FightInWindow(from, to)
    if not snap then return nil end
    local lines = {}
    for index, line in ipairs(snap.lines) do
        if index <= 14 then lines[#lines + 1] = line.label .. ": " .. line.text end
    end
    if snap.tauntNote and #snap.taunts > 0 then lines[#lines + 1] = snap.tauntNote end
    return lines
end

local function OpenFightInWindow(from, to)
    local snap, index = FightInWindow(from, to)
    if not snap then return false end
    viewIndex = index
    TT.ShowPage("fights")
    return true
end

-- Saves a snapshot for good (the Save button).
local function SaveForGood(snap)
    local sv = TT.SV()
    if #sv.fights >= MAX_SAVED then
        TT.Msg(string.format(GetString(SI_FURYSTANKTOOLS_YOU_HAVE_SAVED_FIGHTS_THE_MOST), MAX_SAVED))
        return false
    end
    local copy = ZO_DeepTableCopy(snap)
    table.insert(sv.fights, 1, copy)
    return true
end

function TT.DeleteAllFights()
    local sv = TT.SV()
    sv.fights, sv.autoFights, sv.lastBoss = {}, {}, nil
    viewIndex = 0
end

-- 2026.12.11.01 (list standard): the Fight drop-down takes the place of the Older and Newer
-- buttons. The last fight comes first, then the held boss fight, saved fights and recent fights,
-- newest first (by time, not A to Z: these are fights, not names).
local function FightChoices(list)
    local choices = { { id = 0, label = GetString(SI_FURYSTANKTOOLS_LAST_FIGHT_LIVE) } }
    for i, entry in ipairs(list) do
        local snap = entry.snap
        local what = snap.title or snap.boss or snap.zone or GetString(SI_FURYSTANKTOOLS_FIGHT)
        local label
        if entry.kind == "boss" then
            label = string.format(GetString(SI_FURYSTANKTOOLS_LAST_BOSS_FIGHT_NAME), what)
        elseif entry.kind == "saved" then
            label = string.format(GetString(SI_FURYSTANKTOOLS_SAVED_2), entry.index, what)
        else
            label = string.format(GetString(SI_FURYSTANKTOOLS_RECENT), entry.index, what)
        end
        choices[#choices + 1] = { id = i, label = label, text = snap.whenText and (label .. "  (" .. snap.whenText .. ")") or label }
    end
    return choices
end

local function PlaceFightButtons(show, entry, canSave)
    for _, button in ipairs({ fightDrop, keepButton, nameButton, postButton, deleteButton }) do
        button:SetHidden(not show)
    end
    if not show then return end
    -- The page redraws while a fight runs: the list is only made again when it changed.
    local list = FightList()
    local shown = list[viewIndex]
    local svNow = TT.SV()
    local sig = table.concat({ viewIndex, #list, tostring(svNow.lastBoss), tostring(svNow.fights[1]), tostring(svNow.autoFights[1]), shown and shown.snap.title or "" }, "|")
    fightDrop:ClearAnchors()
    fightDrop:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
    keepButton:ClearAnchors()
    keepButton:SetAnchor(LEFT, fightDrop, RIGHT, 10, 0)
    if sig ~= fightDrop.furySig then
    fightDrop.furySig = sig
    TT.Theme.SetDrop(fightDrop, { prefix = GetString(SI_FURYSTANKTOOLS_FIGHT_2), choices = FightChoices(list), value = viewIndex, allId = 0, min = 240,
        tip = GetString(SI_FURYSTANKTOOLS_WHICH_FIGHT_TO_LOOK_AT_YOUR),
        onPick = function(id)
            viewIndex = id
            RefreshNow()
        end })
    end
    nameButton:ClearAnchors()
    nameButton:SetAnchor(LEFT, keepButton, RIGHT, 10, 0)
    postButton:ClearAnchors()
    postButton:SetAnchor(LEFT, nameButton, RIGHT, 10, 0)
    deleteButton:ClearAnchors()
    deleteButton:SetAnchor(LEFT, postButton, RIGHT, 10, 0)
    keepButton:SetEnabled(canSave)
    nameButton:SetEnabled(entry ~= nil and entry.kind == "saved")
    postButton:SetEnabled(entry ~= nil or TT.LiveFightInfo() ~= nil)
    deleteButton:SetEnabled(entry ~= nil)
    y = y + 36
end

-- 1.0.17: once a fight has been over for a few seconds its numbers stand still, so its snapshot
-- is made once and shown until the next fight starts, instead of being worked out (sorted and
-- copied) again twice a second. Only for drawing: Save always takes a fresh one.
local SETTLE_MS = 6000
local settled, settledStart, settledEnd = nil, nil, nil
local function LiveSnapshot(now)
    local startMs, endMs = TT.LiveFightTimes()
    local _, going = TT.FightSummary()
    if endMs and not going and now - endMs > SETTLE_MS then
        if not settled or settledStart ~= startMs or settledEnd ~= endMs then
            settled, settledStart, settledEnd = Snapshot(now), startMs, endMs
        end
        return settled
    end
    settled = nil
    return Snapshot(now)
end

local function DrawFight(sv, now)
    local tips = miniTips or TT.MiniTips()
    miniTips = tips
    local list = FightList()
    if viewIndex > #list then viewIndex = #list end
    local entry = list[viewIndex]
    if entry then
        local snap = entry.snap
        if entry.kind == "boss" then
            Section(GetString(SI_FURYSTANKTOOLS_LAST_BOSS_FIGHT_2), GetString(SI_FURYSTANKTOOLS_YOUR_LAST_BOSS_FIGHT_HELD_SO))
        elseif entry.kind == "saved" then
            Section(snap.title and string.format(GetString(SI_FURYSTANKTOOLS_SAVED_FIGHT_OF), entry.index, entry.count, snap.title)
                or string.format(GetString(SI_FURYSTANKTOOLS_SAVED_FIGHT_OF_2), entry.index, entry.count), GetString(SI_FURYSTANKTOOLS_A_FIGHT_YOU_SAVED_IT_STAYS))
        else
            Section(string.format(GetString(SI_FURYSTANKTOOLS_RECENT_FIGHT_OF), entry.index, entry.count), GetString(SI_FURYSTANKTOOLS_ONE_OF_YOUR_LAST_FIGHTS_KEPT))
        end
        PlaceFightButtons(true, entry, entry.kind ~= "saved")
        Note(string.format(GetString(SI_FURYSTANKTOOLS_LONG), snap.boss and (snap.boss .. ", ") or "", snap.zone or "",
            snap.whenText or "", snap.duration or ""))
        if snap.build then Note(string.format(GetString(SI_LIBFURY_ARMORY_BUILD), snap.build)) end
        DrawSnapshot(snap, tips)
        -- What the other role toolsets you have saved about the same fight.
        for _, side in ipairs(LibFury.Roles.Sides("tank", snap.when)) do
            Section(side.title)
            for _, text in ipairs(side.lines) do Plain(text) end
        end
        return
    end
    Section(GetString(SI_FURYSTANKTOOLS_YOUR_LAST_FIGHT), GetString(SI_FURYSTANKTOOLS_EVERY_NUMBER_ABOUT_YOUR_LAST_FIGHT))
    if not sv.fightOn then
        PlaceFightButtons(#list > 0, nil, false)
        Note(GetString(#list > 0 and SI_FURYSTANKTOOLS_TURN_ON_TRACK_FIGHTS_THE_FIGHT_DROP_DOWN or SI_FURYSTANKTOOLS_TURN_ON_TRACK_FIGHTS_FOR_THE))
        return
    end
    local info = TT.LiveFightInfo()
    PlaceFightButtons(true, nil, info ~= nil)
    DrawSnapshot(LiveSnapshot(now), tips)
end

-- Compare: the numbers saved with the button, next to the ones now.
local COMPARE = {
    { key = "physical",   name = GetString(SI_FURYSTANKTOOLS_PHYSICAL_RESISTANCE), fmt = Fmt },
    { key = "spell",      name = GetString(SI_FURYSTANKTOOLS_SPELL_RESISTANCE),    fmt = Fmt },
    { key = "block",      name = GetString(SI_FURYSTANKTOOLS_BLOCK_MITIGATION),    fmt = PctPoints },
    { key = "blockCost",  name = GetString(SI_FURYSTANKTOOLS_BLOCK_COST),          fmt = Fmt, lowerBetter = true },
    { key = "health",     name = GetString(SI_FURYSTANKTOOLS_MAX_HEALTH),          fmt = Fmt },
    { key = "stamina",    name = GetString(SI_FURYSTANKTOOLS_MAX_STAMINA),         fmt = Fmt },
    { key = "magicka",    name = GetString(SI_FURYSTANKTOOLS_MAX_MAGICKA),         fmt = Fmt },
    { key = "critResist", name = GetString(SI_FURYSTANKTOOLS_CRITICAL_RESISTANCE), fmt = Fmt },
}

local function DrawCompare(sv, s)
    local T = TT.Theme
    Section(GetString(SI_LIBFURY_COMPARE_GEAR), GetString(SI_LIBFURY_COMPARE_INTRO))
    saveButton:ClearAnchors()
    saveButton:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
    clearButton:ClearAnchors()
    clearButton:SetAnchor(LEFT, saveButton, RIGHT, 10, 0)
    clearButton:SetEnabled(sv.compare ~= nil)
    y = y + 36
    local saved = sv.compare
    if not saved then
        Note(GetString(SI_LIBFURY_COMPARE_NONE))
        return
    end
    Note(string.format(GetString(SI_LIBFURY_COMPARE_SAVED_WHEN), saved.when or ""))
    Heads(GetString(SI_FURYSTANKTOOLS_SAVED_4), GetString(SI_FURYSTANKTOOLS_NOW), GetString(SI_FURYSTANKTOOLS_CHANGE))
    for _, entry in ipairs(COMPARE) do
        local old, new = saved[entry.key] or 0, s[entry.key] or 0
        local diff = new - old
        local better = (entry.lowerBetter and diff < 0) or (not entry.lowerBetter and diff > 0)
        -- More resistance past the cap is not better.
        if (entry.key == "physical" or entry.key == "spell") and diff > 0 and old >= RESIST_CAP then better = false end
        local color = math.abs(diff) < 0.05 and T.MUTED or better and T.GOOD or T.BAD
        local sign = diff > 0 and "+" or ""
        local change = math.abs(diff) < 0.05 and (GetString(SI_FURYSTANKTOOLS_SAME)) or sign .. entry.fmt(diff)
        if diff < 0 then change = "-" .. entry.fmt(-diff) end
        Row(entry.name, { entry.fmt(old), T.SUB }, { entry.fmt(new), T.TEXT }, { change, color })
    end
end

------------------------------------------------------------------------------
-- Setup check: your gear in general terms. Never a named set.
------------------------------------------------------------------------------
local function Para(text, color, font)
    local label = Cell({ 0, WIDTH }, text, font or LibFury.FONT_16, color or TT.Theme.TEXT)
    y = y + math.max(label:GetTextHeight(), 18) + 4
end

local GEAR_SLOTS = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

local function DrawGear()
    local T = TT.Theme
    Section(GetString(SI_FURYSTANKTOOLS_SETUP_GEAR))
    local cap = GetChampionPointsPlayerProgressionCap()
    local capped = GetPlayerChampionPointsEarned() >= cap
    local total, notGold, under, noEnchant, noTrait = 0, 0, 0, 0, 0
    for _, slot in ipairs(GEAR_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            total = total + 1
            if GetItemLinkFunctionalQuality(link) < ITEM_FUNCTIONAL_QUALITY_LEGENDARY then notGold = notGold + 1 end
            if capped and GetItemLinkRequiredChampionPoints(link) < cap then under = under + 1 end
            local _, header = GetItemLinkEnchantInfo(link)
            if header == "" then noEnchant = noEnchant + 1 end
            if GetItemLinkTraitInfo(link) == ITEM_TRAIT_TYPE_NONE then noTrait = noTrait + 1 end
        end
    end
    local any = false
    if notGold > 0 then any = true Para(string.format(GetString(SI_FURYSTANKTOOLS_GEAR_NOT_GOLD), notGold, total), T.WARN) end
    if under > 0 then any = true Para(string.format(GetString(SI_FURYSTANKTOOLS_GEAR_UNDER_LEVEL), under, total), T.WARN) end
    if noEnchant > 0 then any = true Para(string.format(GetString(SI_FURYSTANKTOOLS_GEAR_NO_ENCHANT), noEnchant, total), T.WARN) end
    if noTrait > 0 then any = true Para(string.format(GetString(SI_FURYSTANKTOOLS_GEAR_NO_TRAIT), noTrait, total), T.WARN) end
    if not any then Para(string.format(GetString(SI_FURYSTANKTOOLS_GEAR_GOOD), total), T.GOOD) end
end

------------------------------------------------------------------------------
-- Test tab: the Tank test and your cards (the test keeps its own window while it runs).
------------------------------------------------------------------------------
local function DrawTest()
    Section(GetString(SI_FURYSTANKTOOLS_TANK_TEST))
    Para(GetString(SI_FURYSTANKTOOLS_TEST_TAB_INTRO))
    y = y + 6
    local t = tabUi.test
    t.open:ClearAnchors()
    t.open:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
    t.last:ClearAnchors()
    t.last:SetAnchor(LEFT, t.open, RIGHT, 10, 0)
    t.cards:ClearAnchors()
    t.cards:SetAnchor(LEFT, t.last, RIGHT, 10, 0)
    local cards = TT.SV().qualifyCards
    t.last:SetEnabled(cards ~= nil and cards[1] ~= nil)
    y = y + 36
    -- With another role toolset installed: the newest card of every role.
    local all = LibFury.Roles.CardLines(TT.Theme, "/ftank verify")
    if all then
        Section(all.title)
        for _, text in ipairs(all.lines) do Plain(text) end
    end
end

------------------------------------------------------------------------------
-- Learn tab: outcomes in our own words, and where the addon shows each. No named skill or set.
------------------------------------------------------------------------------
local LEARN_GOALS = {
    SI_FURYSTANKTOOLS_GOAL_1, SI_FURYSTANKTOOLS_GOAL_2, SI_FURYSTANKTOOLS_GOAL_3, SI_FURYSTANKTOOLS_GOAL_4,
    SI_FURYSTANKTOOLS_GOAL_5, SI_FURYSTANKTOOLS_GOAL_6, SI_FURYSTANKTOOLS_GOAL_7, SI_FURYSTANKTOOLS_GOAL_8,
}
-- Where the addon shows each goal (none for the two it cannot read).
local LEARN_WHERE = {
    SI_FURYSTANKTOOLS_TAUNT_LIST, SI_FURYSTANKTOOLS_MISSED_BLOCKS, SI_FURYSTANKTOOLS_TAB_OVERVIEW, SI_FURYSTANKTOOLS_TAB_OVERVIEW,
    SI_FURYSTANKTOOLS_TIMERS, false, SI_FURYSTANKTOOLS_TAB_FIGHTS, false,
}
local LEARN_WHY = {
    { SI_FURYSTANKTOOLS_WHY_CAP_TITLE, SI_FURYSTANKTOOLS_WHY_CAP },
    { SI_FURYSTANKTOOLS_WHY_BLOCK_TITLE, SI_FURYSTANKTOOLS_WHY_BLOCK },
    { SI_FURYSTANKTOOLS_WHY_TAUNT_TITLE, SI_FURYSTANKTOOLS_WHY_TAUNT },
    { SI_FURYSTANKTOOLS_WHY_DEBUFF_TITLE, SI_FURYSTANKTOOLS_WHY_DEBUFF },
    { SI_FURYSTANKTOOLS_WHY_SUSTAIN_TITLE, SI_FURYSTANKTOOLS_WHY_SUSTAIN },
}

local function DrawLearn()
    local T = TT.Theme
    Para(GetString(SI_FURYSTANKTOOLS_LEARN_INTRO), T.MUTED)
    Section(GetString(SI_FURYSTANKTOOLS_GOALS_TITLE))
    Para(GetString(SI_FURYSTANKTOOLS_GOALS_INTRO), T.MUTED)
    for index, goal in ipairs(LEARN_GOALS) do
        Para(GetString(goal))
        local where = LEARN_WHERE[index]
        if where then Para(string.format(GetString(SI_FURYSTANKTOOLS_SHOWN_IN), GetString(where)), T.MUTED) end
        y = y + 4
    end
    Section(GetString(SI_FURYSTANKTOOLS_WHY_TITLE))
    for _, card in ipairs(LEARN_WHY) do
        Para(GetString(card[1]), T.GOOD, T.FONT_BODY)
        Para(GetString(card[2]))
        y = y + 8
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
    graphKept = false
    local tab = tabUi.tab
    -- Buttons that sit in the page belong to one tab each.
    if tab ~= "fights" then PlaceFightButtons(false) end
    saveButton:SetHidden(tab ~= "setup")
    clearButton:SetHidden(tab ~= "setup")
    for _, button in pairs(tabUi.test) do button:SetHidden(tab ~= "test") end
    if tab == "setup" then
        DrawChampion(s)
        DrawGear()
        DrawCompare(sv, s)
    elseif tab == "fights" then
        DrawFight(sv, now)
    elseif tab == "test" then
        DrawTest()
    elseif tab == "learn" then
        DrawLearn()
    else
        DrawCaps(s)
        DrawMitigation(s)
        DrawHealth(s)
        DrawSustain(s)
        DrawBuffs(sv, s, now)
        DrawTarget(sv, now)
    end
    if not graphKept then HideGraph() end
    for index = used + 1, labelShown do
        labelState[index].hidden = true
        labels[index]:SetHidden(true)
    end
    labelShown = used
    if childHeight ~= y + 10 then
        childHeight = y + 10
        child:SetHeight(childHeight)
    end
end
RefreshNow = Refresh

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
    return TT.TargetUnit()   -- 1.0.17: shared with the fight details (Effects.lua)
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
    -- "Only when my group role is Tank": no samples while you play another role.
    if not TT.FightTracking() then return end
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
    lastTarget = lastTarget or {}
    lastTarget.name, lastTarget.ms, lastTarget.has = TT.PlainName(GetUnitName(unit)), now, has
end

local sampleRunning = false
local function SampleGate(_, inCombat)
    if inCombat and not sampleRunning then
        sampleRunning = true
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Sample", TICK, Sample)
        Sample()
    elseif not inCombat and sampleRunning then
        sampleRunning = false
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Sample")
        TT.EffectsRest()
        -- The fight counts as over once you stay out of combat past the gap (same rule as before).
        zo_callLater(function()
            if not sampleRunning then Sample() end
        end, FIGHT_GAP + 100)
    end
end

-- Debuff counts on your target in the current (or last) fight and how many reads there were.
-- Read by the Battle Box.
function TT.DebuffUptime()
    return uptime.debuffs, uptime.targetSamples
end

function TT.RefreshPageTracking()
    TT.FightTrackingChanged()
    local on = TT.SV().fightOn or TT.SV().miniOn
    -- 1.0.28 (ESOUI best practice): the target sample runs only in combat. A combat listener
    -- starts it when a fight begins and stops it when the fight ends.
    if on and not sampling then
        sampling = true
        TT.Feed(NAME .. "SampleGate", "combat", SampleGate)
        SampleGate(nil, IsUnitInCombat("player"))
    elseif not on and sampling then
        sampling = false
        TT.FeedOff(NAME .. "SampleGate", "combat")
        SampleGate(nil, false)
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
    pinButton:SetText(TT.SV().pagePinned and (GetString(SI_FURYSTANKTOOLS_UNPIN)) or GetString(SI_FURYSTANKTOOLS_PIN))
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

local pageResize
local function Setup()
    if ready then return end
    ready = true
    local T = TT.Theme
    win = FurysTankTools_Page
    T.Window(win)
    T.SetTitle(win, TT.title, TT.version)
    local close = win:GetNamedChild("Close")
    T.CloseTip(close)
    T.StartButton(win, function() TT.ShowWalkthrough() end, GetString(SI_FURYSTANKTOOLS_NEW_HERE_A_SHORT_GUIDE_THROUGH))
    local gear = T.Gear(win, close, TT.OpenSettings, GetString(SI_FURYSTANKTOOLS_SETTINGS_TURN_FEATURES_ON_AND_OFF))
    pinButton = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Pin", win, "ZO_DefaultButton"))
    pinButton:SetDimensions(90, 28)
    pinButton:SetAnchor(RIGHT, gear, LEFT, -8, 0)
    pinButton:SetHandler("OnClicked", TogglePin)
    T.Tip(pinButton, GetString(SI_FURYSTANKTOOLS_PIN_THE_PAGE_STAYS_ON_SCREEN))
    PinText()
    -- 2026.12.21.07: the Tank test moved from a title bar button to the Test tab.
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneChanged)
    pageScene = ZO_Scene:New(PAGE_SCENE, SCENE_MANAGER)
    pageScene:AddFragment(ZO_SimpleSceneFragment:New(win))
    win:SetHandler("OnEffectivelyShown", function() ChampionChanged(); StartLoop(); Refresh() end)
    -- 1.0.17: read the champion points again when they can have changed.
    EVENT_MANAGER:RegisterForEvent(NAME .. "Champion", EVENT_CHAMPION_PURCHASE_RESULT, ChampionChanged)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Champion", EVENT_ARMORY_BUILD_RESTORE_RESPONSE, ChampionChanged)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Champion", EVENT_PLAYER_ACTIVATED, ChampionChanged)
    win:SetHandler("OnEffectivelyHidden", StopLoop)
    T.TitleIcons(win, pinButton)
    -- 1.0.26 (Albert, as in the Guild Toolset): drag the top or bottom edge to make the page
    -- taller, so more of it shows without scrolling. Never shorter than before; remembered.
    pageResize = T.Resizable(win, {
        minW = 800, minH = 760, sides = "height",
        get = function() return TT.SV().pageSize end,
        save = function(w, h) TT.SV().pageSize = { w = w, h = h } end,
    })
    pageResize:Fit()
    -- Tabs under the title bar; the page scrolls below them.
    local TABS = { { "overview", SI_FURYSTANKTOOLS_TAB_OVERVIEW }, { "setup", SI_FURYSTANKTOOLS_TAB_SETUP },
        { "fights", SI_FURYSTANKTOOLS_TAB_FIGHTS }, { "test", SI_FURYSTANKTOOLS_TAB_TEST },
        { "learn", SI_FURYSTANKTOOLS_TAB_LEARN } }
    local previous
    for _, t in ipairs(TABS) do
        local key = t[1]
        local button = T.Tab(NAME .. "Tab" .. key, win)
        button:SetText(GetString(t[2]))
        button:SetDimensions(button:GetLabelControl():GetTextWidth() + 24, 30)
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, 6, 0)
        else
            button:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 56)
        end
        button:SetHandler("OnClicked", function() TT.PageTab(key) end)
        tabUi.tabs[key] = button
        previous = button
    end
    T.TabLine(NAME .. "TabLine", tabUi.tabs.overview)
    T.TabActive(tabUi.tabs[tabUi.tab], true)
    local body = win:GetNamedChild("Body")
    body:ClearAnchors()
    body:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 98)
    body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -20)
    child = body:GetNamedChild("ScrollChild")
    child:SetWidth(WIDTH)

    local function TestButton(suffix, text, width, onClick, tip)
        local button = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(NAME .. suffix, child, "ZO_DefaultButton"))
        button:SetDimensions(width, 28)
        button:SetText(text)
        button:SetHandler("OnClicked", onClick)
        if tip then T.Tip(button, tip) end
        button:SetHidden(true)
        return button
    end
    tabUi.test.open = TestButton("TestOpen", GetString(SI_FURYSTANKTOOLS_TANK_TEST), 150, function() TT.Qualify.ShowTest() end,
        GetString(SI_FURYSTANKTOOLS_OPENS_THE_QUALIFICATION_TEST_HOLD_THE))
    tabUi.test.last = TestButton("TestLast", GetString(SI_FURYSTANKTOOLS_NEWEST_CARD), 150, function() TT.Qualify.ShowLastCard() end)
    tabUi.test.cards = TestButton("TestCards", GetString(SI_FURYSTANKTOOLS_MY_CARDS), 150, function() TT.Qualify.ShowCards() end)

    saveButton = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Save", child, "ZO_DefaultButton"))
    saveButton:SetDimensions(190, 28)
    saveButton:SetText(GetString(SI_LIBFURY_COMPARE_SAVE))
    saveButton:SetHandler("OnClicked", SaveCompare)
    T.Tip(saveButton, GetString(SI_LIBFURY_COMPARE_SAVE_TIP))
    clearButton = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Clear", child, "ZO_DefaultButton"))
    clearButton:SetDimensions(110, 28)
    clearButton:SetText(GetString(SI_LIBFURY_W_CLEAR))
    clearButton:SetHandler("OnClicked", ClearCompare)
    T.Tip(clearButton, GetString(SI_LIBFURY_COMPARE_CLEAR_TIP))

    -- Saved fights: step through, keep, delete.
    local function FightButton(suffix, text, width, onClick, tip)
        local button = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(NAME .. suffix, child, "ZO_DefaultButton"))
        button:SetDimensions(width, 28)
        button:SetText(text)
        button:SetHandler("OnClicked", onClick)
        T.Tip(button, tip)
        button:SetHidden(true)
        return button
    end
    graphBox = WINDOW_MANAGER:CreateControl(NAME .. "Graph", child, CT_CONTROL)
    graphBg = T.Rect(NAME .. "GraphBg", graphBox, T.PANEL, DL_BACKGROUND, 1)
    graphBg:SetAnchorFill(graphBox)
    graphBg:SetAlpha(0.9)
    graphBox:SetHidden(true)
    fightDrop = T.DropDown(NAME .. "FightDrop", child)
    fightDrop:SetHidden(true)
    keepButton = FightButton("Keep", GetString(SI_SAVE), 110, function()
        local entry = FightList()[viewIndex]
        local snap
        if entry then
            snap = entry.snap
        else
            local info = TT.LiveFightInfo()
            if not info then return end
            snap = Stamp(Snapshot(GetFrameTimeMilliseconds()), info)
        end
        if SaveForGood(snap) then
            TT.Msg(GetString(SI_FURYSTANKTOOLS_FIGHT_SAVED_FIND_IT_ON_THE))
        end
        Refresh()
    end, GetString(SI_FURYSTANKTOOLS_SAVES_THE_FIGHT_SHOWN_HERE_FOR))
    nameButton = FightButton("Name", GetString(SI_FURYSTANKTOOLS_NAME), 90, function()
        local entry = FightList()[viewIndex]
        if not entry or entry.kind ~= "saved" then return end
        ZO_Dialogs_ShowDialog(NAME_DIALOG, { snap = entry.snap })
    end, GetString(SI_FURYSTANKTOOLS_GIVES_THIS_SAVED_FIGHT_A_NAME))
    postButton = FightButton("Post", GetString(SI_LIBFURY_W_POST), 90, function()
        local entry = FightList()[viewIndex]
        local snap = entry and entry.snap or Snapshot(GetFrameTimeMilliseconds())
        if not entry then
            local info = TT.LiveFightInfo()
            if not info then return end
            Stamp(snap, info)
        end
        -- Puts the line in your chat box; you press Enter to send it.
        StartChatInput(PostText(snap), IsUnitGrouped("player") and CHAT_CHANNEL_PARTY or nil)
    end, GetString(SI_FURYSTANKTOOLS_PUTS_A_SHORT_SUMMARY_OF_THIS))
    if not ESO_Dialogs[NAME_DIALOG] then
        ZO_Dialogs_RegisterCustomDialog(NAME_DIALOG, {
            title = { text = GetString(SI_FURYSTANKTOOLS_NAME_THIS_FIGHT) },
            mainText = { text = GetString(SI_FURYSTANKTOOLS_TYPE_A_NAME_FOR_THIS_SAVED) },
            editBox = { maxInputCharacters = 40 },
            buttons = {
                { text = SI_DIALOG_ACCEPT, callback = function(dialog)
                    local text = ZO_Dialogs_GetEditBoxText(dialog) or ""
                    text = string.gsub(text, "^%s+", "")
                    text = string.gsub(text, "%s+$", "")
                    dialog.data.snap.title = text ~= "" and text or nil
                    Refresh()
                end },
                { text = SI_DIALOG_CANCEL },
            },
        })
    end
    deleteButton = FightButton("Delete", GetString(SI_MAIL_READ_DELETE), 110, function()
        local entry = FightList()[viewIndex]
        if not entry then return end
        T.Confirm(GetString(SI_FURYSTANKTOOLS_DELETE_FIGHT), GetString(SI_FURYSTANKTOOLS_DELETE_THIS_FIGHT_THIS_CAN_T), GetString(SI_MAIL_READ_DELETE), function()
            local sv = TT.SV()
            if entry.kind == "boss" then
                sv.lastBoss = nil
            else
                local from = entry.kind == "saved" and sv.fights or sv.autoFights
                for index, snap in ipairs(from) do
                    if snap == entry.snap then table.remove(from, index) break end
                end
            end
            viewIndex = math.min(viewIndex, #FightList())
            Refresh()
        end)
    end, GetString(SI_FURYSTANKTOOLS_DELETES_THE_FIGHT_SHOWN_HERE_ASKS))
    -- 2026.12.21.09: with another Fury role toolset installed, a row of role tabs on top.
    LibFury.Roles.Row(T, win, "tank")
end

-- 2026.12.21.04 (ESO Profiler: the page's first open took about 0.3 s, most of it making its
-- labels): the window and about 170 labels are made ahead of time, a few at a time, once you
-- stand idle after login (LibFury.Prebuild). They stay hidden until the page is drawn.
local PREWARM_LABELS = 170
local function PrewarmLabels(count)
    for _ = 1, count do
        if #labels >= PREWARM_LABELS then return end
        local saved = used
        used = #labels
        local label, state = Label()
        used = saved
        state.hidden = true
        label:SetHidden(true)
    end
end
-- 2026.12.22.02 (ESO Profiler after a /reloadui: 30 labels a step took about 50 ms): 10 a step.
local prebuild = { Setup }
for _ = 1, PREWARM_LABELS / 10 + 1 do prebuild[#prebuild + 1] = function() PrewarmLabels(10) end end
LibFury.Prebuild(prebuild)

local function IsOpen()
    return win and (pinShown or SCENE_MANAGER:IsShowing(PAGE_SCENE))
end

-- Switch the window to a tab: overview, setup, fights, test or learn.
function TT.PageTab(key)
    Setup()
    if not tabUi.tabs[key] then key = "overview" end
    tabUi.tab = key
    for k, button in pairs(tabUi.tabs) do TT.Theme.TabActive(button, k == key) end
    Refresh()
    ZO_Scroll_ResetToTop(win:GetNamedChild("Body"))
end

-- Opens the page, on the tab you name (overview, setup, fights, test, learn) or the one you were on.
function TT.ShowPage(key)
    Setup()
    if type(key) == "string" then TT.PageTab(key) end
    TT.HideStart()
    PinText()
    if TT.SV().pagePinned then
        pinShown = true
        ApplyPinned()
    else
        ShowMenu()
    end
    TT.WalkthroughIfPending()   -- 1.0.40: Start here, the first time on a new install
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

-- 2026.12.21.09: Fury's role toolsets know of each other through LibFury.
LibFury.Roles.Register("tank", {
    fight = SideLines,
    open = OpenFightInWindow,
    -- The newest card of the account that is logged in, for "Your cards in every role".
    card = function()
        local me = GetDisplayName()
        for _, card in ipairs(TT.SV().qualifyCards or {}) do
            if card.account == me then return { tier = card.tier, time = card.time, code = card.code, verify = "/ftank verify" } end
        end
    end,
    check = function(code, account) return TT.Qualify.CheckText(code, account) end,
    show = function() TT.ShowPage() end,
    hide = function() TT.HidePage() end,
    refresh = function()
        TT.FightTrackingChanged()
        TT.RefreshCrosshair()
        TT.RefreshMeter()
        TT.RefreshMini()
        TT.RefreshTimers()
        TT.RefreshMissed()
        TT.RefreshPageTracking()
    end,
})

function TT.InitPage()
    TT.RefreshPageTracking()
end
