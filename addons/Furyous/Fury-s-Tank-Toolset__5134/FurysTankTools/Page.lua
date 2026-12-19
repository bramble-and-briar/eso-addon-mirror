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
    { name = "Crusher",             tip = "Less resistance on the target, from the Crusher weapon enchantment." },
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
        measureLabel:SetFont(font)
        if measureLabel:GetStringWidth(text) > col[2] then font = "$(ANTIQUE_FONT)|16|soft-shadow-thick" end
    end
    if state.font ~= font then
        state.font = font
        label:SetFont(font)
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
    local label = Cell({ 0, WIDTH }, text, "$(ANTIQUE_FONT)|16|soft-shadow-thin", T.MUTED)
    y = y + math.max(label:GetTextHeight(), 18) + 4
end

-- One row: a name and up to three values on the right.
local function Row(name, v1, v2, v3, tip)
    local T = TT.Theme
    Cell(COL_NAME, name, T.FONT_BODY, T.SUB, nil, tip, true)
    if v1 then Cell(COL_1, v1[1], "$(ANTIQUE_FONT)|18|soft-shadow-thick", v1[2], TEXT_ALIGN_RIGHT, nil, true) end
    if v2 then Cell(COL_2, v2[1], "$(ANTIQUE_FONT)|18|soft-shadow-thick", v2[2], TEXT_ALIGN_RIGHT, nil, true) end
    if v3 then Cell(COL_3, v3[1], "$(ANTIQUE_FONT)|18|soft-shadow-thick", v3[2], TEXT_ALIGN_RIGHT, nil, true) end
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
                    Cell({ x + 230, 110 }, string.format("%d%%", zo_round(fraction * 100)), "$(ANTIQUE_FONT)|18|soft-shadow-thick", UptimeColor(fraction), TEXT_ALIGN_RIGHT, nil, true)
                else
                    Cell({ x + 230, 110 }, up and "Up" or "-", "$(ANTIQUE_FONT)|18|soft-shadow-thick", up and T.GOOD or T.MUTED, TEXT_ALIGN_RIGHT, nil, true)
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

------------------------------------------------------------------------------
-- Fights: the last fight (live) and saved fights. A fight is kept as a "snapshot": plain text
-- and color names only, so the same drawing works for both and saved fights stay small.
-- Saving fights is modeled on Combat Metrics by Solinur (idea only, written from scratch).
------------------------------------------------------------------------------
local TAUNT_TIP = "Taunt up: how much of the time from your first taunt on it until it died (or the fight ended) it was taunted by you. Not counted: time a boss was away (its health stood still for 15 seconds or more and it did not hit you), time another tank's taunt held it, and time you were dead. Dropped: how often your taunt ended while it was alive and nobody took it. Immune: how often it went taunt immune (that time is not counted either)."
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
        snap.tauntNote = string.format("%s, %s long, %d %s cast on %d %s.", going and "Going on" or "Over",
            Duration(stop - fight.startMs), fight.taunts, fight.taunts == 1 and "taunt" or "taunts",
            #list, #list == 1 and "mob" or "mobs")
        -- 1.0.37: taunt skills that hit and did not taunt (immune mob, or the game refused it).
        local misses = fight.misses or 0
        if misses > 0 then
            snap.tauntNote = snap.tauntNote .. string.format(" %d more did not land.", misses)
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
    if n >= 1000000 then return string.format("%.2fm", n / 1000000) end
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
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
        Note("Not enough of the fight for a graph yet (a point every 2 seconds).")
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
    Note(string.format("Red: your health. Green: stamina. Blue: magicka. White: boss health. Orange bars: damage you took (highest %s/s).%s From 0:00 to %s.",
        Short(maxDmg), hasBand and " Strip below: your taunt, green while up, red while it dropped (red lines mark each drop)." or "",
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
    if dd.result then Note("Boss: " .. dd.result .. ".") end

    Sub("Fight graph", "Your health, stamina and magicka, the boss's health, and the damage you took, over the fight.")
    DrawGraph(dd.graph, seconds, dd)

    local h = dd.hit
    local total = h.normal + h.crit + h.blocked + h.dot + h.shielded
    Sub("Hits on you", "All the damage on you, split by kind. Shielded: what your damage shields soaked up.")
    Heads("Damage", "Hits", "Share")
    local function Kind(label, amount, hits, tip)
        Row(label, { Short(amount), T.TEXT }, { hits and tostring(hits) or "", T.TEXT },
            { total > 0 and string.format("%d%%", zo_round(amount / total * 100)) or "-", T.SUB }, tip)
    end
    Kind("Normal hits", h.normal, h.normalN, "Hits you didn't block.")
    Kind("Critical hits", h.crit, h.critN, "Critical hits you didn't block. Critical resistance lowers these.")
    Kind("Blocked hits", h.blocked, h.blockedN, "Hits you blocked: the damage that still got through.")
    Kind("Damage over time", h.dot, h.dotN, "Ticks of damage over time (can't be blocked).")
    Kind("Shielded", h.shielded, nil, "Damage your damage shields soaked up.")

    if #dd.abilities > 0 then
        Sub("Damage by attack", "Each enemy attack that hit you: how much of its hits you blocked, all its damage, and its biggest hit. Attacks you rarely block are the ones to watch.")
        Heads("Blocked", "Damage", "Biggest")
        for _, entry in ipairs(dd.abilities) do
            local hits = entry.hits or 0
            local share = hits > 0 and (entry.blocked or 0) / hits or nil
            Row(entry.name, { share and string.format("%d of %d", entry.blocked or 0, hits) or "over time",
                    share and (share >= 0.7 and T.GOOD or share >= 0.4 and T.WARN or T.BAD) or T.MUTED },
                { Short(entry.total), T.TEXT }, { Short(entry.max), T.TEXT })
        end
        if dd.moreAbilities > #dd.abilities then Note(string.format("And %d more.", dd.moreAbilities - #dd.abilities)) end
    end

    if #dd.enemies > 0 then
        Sub("Damage by enemy", "Which enemies hurt you most.")
        Heads("Hits", "Damage", "Share")
        local all = h.normal + h.crit + h.blocked + h.dot
        for _, entry in ipairs(dd.enemies) do
            Row(entry.name, { tostring(entry.hits or 0), T.TEXT }, { Short(entry.total), T.TEXT },
                { all > 0 and string.format("%d%%", zo_round(entry.total / all * 100)) or "-", T.SUB })
        end
    end

    Sub("Big hits", "Hits of 10% of your max health or more, newest first.")
    if #dd.big == 0 then
        Note("None.")
    else
        Heads("Time", "Damage", "Blocked")
        for _, entry in ipairs(dd.big) do
            Row(entry.name, { Clock(entry.t), T.SUB }, { Fmt(entry.value), T.TEXT },
                { entry.blocked and "yes" or "no", entry.blocked and T.GOOD or T.BAD })
        end
    end

    Sub("Your deaths", "When you died, and the last hit before it.")
    if #dd.deaths == 0 then
        Note("You didn't die.")
    else
        Heads("Time", "Last hit", "From")
        for _, entry in ipairs(dd.deaths) do
            Row(entry.name, { Clock(entry.t), T.BAD }, { Fmt(entry.value), T.TEXT }, { entry.from, T.SUB })
        end
    end

    if #dd.healers > 0 then
        Sub("Who healed you", "Healing you got, by who cast it (only what actually healed you).")
        Heads("Healing", "Per second", nil)
        for _, entry in ipairs(dd.healers) do
            Row(Who(entry.name, entry.account), { Short(entry.total), T.GOOD }, { Short(entry.total / seconds) .. "/s", T.TEXT })
        end
    end

    Sub("Resources", "Stamina and magicka you spent (blocks, rolls, skills, sprinting) and got back (regen and restores) over the fight.")
    Heads("Spent", "Got back", "Per second")
    for _, entry in ipairs({ { "Stamina", dd.stamina }, { "Magicka", dd.magicka } }) do
        local net = (entry[2].gained - entry[2].spent) / seconds
        Row(entry[1], { Short(entry[2].spent), T.TEXT }, { Short(entry[2].gained), T.TEXT },
            { string.format("%s%s/s", net >= 0 and "+" or "-", Short(math.abs(net))), net >= 0 and T.GOOD or T.BAD })
    end

    if dd.tauntFirst then
        Sub("Taunt drops", "Every time your taunt fell off a mob before you taunted it again: when it dropped (fight time), which mob, and how long it stayed down. Keeping taunt up is the tank's first job.")
        local drops = dd.tauntDrops or {}
        if #drops == 0 then
            Note("Your taunt never dropped this fight.")
        else
            local downTotal = 0
            Heads("Dropped at", "Down for", nil)
            for _, drop in ipairs(drops) do
                downTotal = downTotal + drop.len
                local long = drop.open and string.format("%.1f s (never back)", drop.len) or string.format("%.1f s", drop.len)
                Row(drop.name, { Clock(drop.at), T.TEXT }, { long, drop.len >= 2 and T.BAD or T.WARN })
            end
            Note(string.format("%d %s, %.1f s down in all.", #drops, #drops == 1 and "drop" or "drops", downTotal))
        end
    end

    Sub("Taunts and skills", "How often you taunted, the skills you cast, and your light attacks, heavy attacks, bashes and roll dodges (attacks and bashes counted from the hits that landed).")
    local perMinute = dd.taunts / (seconds / 60)
    Row("Taunts", { tostring(dd.taunts), T.TEXT }, { string.format("%.1f a minute", perMinute), T.TEXT },
        { dd.taunts > 1 and string.format("every %.1f s", seconds / dd.taunts) or "-", T.SUB },
        "All your taunts this fight, how many a minute, and the time between them on average.")
    if #dd.casts > 0 then
        Heads("Casts", "A minute", nil)
        for _, entry in ipairs(dd.casts) do
            Row(entry.name, { tostring(entry.n), T.TEXT }, { string.format("%.1f", entry.n / (seconds / 60)), T.SUB })
        end
    end

    -- 1.0.51: stuns, break frees and synergies (saved fights from before 1.0.51 have none).
    if dd.cc ~= nil then
        local function PerMinute(n) return { string.format("%.1f", n / (seconds / 60)), T.SUB } end
        Sub("Stuns and synergies", "How often you were stunned or knocked down, how often you broke free, and the synergies you took. A stun that lands several times in the same second counts once.")
        Heads("Count", "A minute", nil)
        Row("Stunned or knocked down", { tostring(dd.cc), T.TEXT }, PerMinute(dd.cc), nil,
            "Stuns, knockbacks and knockdowns, fears, levitates and charms on you, each counted once.")
        Row("Broke free", { tostring(dd.breaks), T.TEXT }, PerMinute(dd.breaks), nil,
            "Your Break Free presses (also the ones that got you out just as the stun ended).")
        local sat = dd.cc - dd.breaks
        if sat > 0 then
            Note(string.format("%d you didn't break: waited it out, were immune, or it could not be broken.", sat))
        end
        local total = 0
        for _, entry in ipairs(dd.synergies) do total = total + entry.n end
        Row("Synergies taken", { tostring(total), T.TEXT }, PerMinute(total), nil,
            "Synergies you took, by the game's name for each. A synergy that hits or heals several times counts once.")
        for _, entry in ipairs(dd.synergies) do
            Row("    " .. entry.name, { tostring(entry.n), T.TEXT }, PerMinute(entry.n))
        end
    end

    if #dd.sets > 0 then
        Sub("Your sets", "The sets you wore, read from your gear. Each buff or debuff with the set's name is tracked: on the boss (or the enemy under your crosshair), on you, and on your group.")
        Heads("On target", "On you", "On group")
        local function Up(value)
            if not value or value == 0 then return { "-", T.MUTED } end
            return { string.format("%d%%", zo_round(value * 100)), value >= 0.9 and T.GOOD or value >= 0.7 and T.WARN or T.BAD }
        end
        for _, set in ipairs(dd.sets) do
            Row(string.format("%s (%d/%d)", set.name, set.worn or 0, set.max or 0), Up(set.onTarget), Up(set.onYou), Up(set.onGroup),
                "How much of the fight this set's own effect was up. A dash: the game showed no effect with this set's name there (many sets don't show one, or name it differently).")
        end
    end

    if #dd.group > 0 then
        Sub(string.format("Major and Minor on your group (%d people)", dd.groupSize or 0),
            "Each Major and Minor buff your group had: the average over all members, and who had it least.")
        Heads("Average", "Lowest", "Who")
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
    if #snap.missed > 0 then Note("Last missed blocks: " .. table.concat(snap.missed, ", ") .. ".") end
    if snap.biggestMissed then Note(string.format("Biggest missed block: %s.", Fmt(snap.biggestMissed))) end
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
                    Note("Debuffs on your target (uptime in this fight):")
                    first = false
                end
                Row(entry.name, nil, nil, { Pct(entry.up), UptimeColor(entry.up) }, DEBUFF_TIP[entry.name])
            end
        end
    end
    y = y + 8
    if #snap.taunts == 0 then
        Note("No taunts in this fight.")
    else
        Note(snap.tauntNote)
        Heads("Taunt up", "Dropped", "Immune")
        for _, entry in ipairs(snap.taunts) do
            local color = entry.up >= 0.9 and T.GOOD or entry.up >= 0.7 and T.WARN or T.BAD
            Row(entry.name .. (entry.dead and "  (died)" or ""), { Pct(entry.up), color },
                { tostring(entry.losses), entry.losses > 0 and T.BAD or T.TEXT },
                { tostring(entry.immunes), entry.immunes > 0 and T.BLUE or T.TEXT }, TAUNT_TIP)
        end
        if snap.moreMobs > 0 then Note(string.format("And %d more.", snap.moreMobs)) end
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
    Add("taunt up", "taunt")
    Add("block up", "block")
    Add("hits blocked", "blocked")
    Add("missed blocks", "missed")
    if snap.details then stats[#stats + 1] = "deaths " .. #snap.details.deaths end
    parts[#parts + 1] = table.concat(stats, ", ")
    local text = table.concat(parts, " ")
    if #text > 340 then text = string.sub(text, 1, 340) end
    return text
end

-- Saves a snapshot for good (the Save button).
local function SaveForGood(snap)
    local sv = TT.SV()
    if #sv.fights >= MAX_SAVED then
        TT.Msg(string.format("You have %d saved fights, the most there can be. Delete one on the tank page first.", MAX_SAVED))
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
    local choices = { { id = 0, label = "Last fight (live)" } }
    for i, entry in ipairs(list) do
        local snap = entry.snap
        local what = snap.title or snap.boss or snap.zone or "Fight"
        local label
        if entry.kind == "boss" then
            label = "Last boss fight: " .. what
        elseif entry.kind == "saved" then
            label = string.format("Saved %d: %s", entry.index, what)
        else
            label = string.format("Recent %d: %s", entry.index, what)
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
    local sig = table.concat({ viewIndex, #list, tostring(list[1] and list[1].snap), shown and shown.snap.title or "" }, "|")
    fightDrop:ClearAnchors()
    fightDrop:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
    keepButton:ClearAnchors()
    keepButton:SetAnchor(LEFT, fightDrop, RIGHT, 10, 0)
    if sig ~= fightDrop.furySig then
    fightDrop.furySig = sig
    TT.Theme.SetDrop(fightDrop, { prefix = "Fight: ", choices = FightChoices(list), value = viewIndex, allId = 0, min = 240,
        tip = "Which fight to look at: your last fight (live), your held boss fight, your saved fights or your recent fights.",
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
            Section("Last boss fight", "Your last boss fight, held so you can look at it later. The next boss fight takes its place; Save keeps it for good.")
        elseif entry.kind == "saved" then
            Section(snap.title and string.format("Saved fight %d of %d: %s", entry.index, entry.count, snap.title)
                or string.format("Saved fight %d of %d", entry.index, entry.count), "A fight you saved. It stays until you delete it. Name gives it a name.")
        else
            Section(string.format("Recent fight %d of %d", entry.index, entry.count), "One of your last fights, kept by \"Keep my last fights\". The oldest drops off when a new one comes in; Save keeps it for good.")
        end
        PlaceFightButtons(true, entry, entry.kind ~= "saved")
        Note(string.format("%s%s, %s, %s long.", snap.boss and (snap.boss .. ", ") or "", snap.zone or "",
            snap.whenText or "", snap.duration or ""))
        DrawSnapshot(snap, tips)
        return
    end
    Section("Your last fight", "Every number about your last fight (or this one, while it lasts), also the ones you turned off in the Battle Box and the meter. Hover a line for what it means. Save keeps it; the Fight drop-down shows your saved and held fights.")
    if not sv.fightOn then
        PlaceFightButtons(#list > 0, nil, false)
        Note("Turn on \"Track fights for the page\" in the settings to see this." .. (#list > 0 and " The Fight drop-down shows your saved fights." or ""))
        return
    end
    local info = TT.LiveFightInfo()
    PlaceFightButtons(true, nil, info ~= nil)
    DrawSnapshot(LiveSnapshot(now), tips)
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
    graphKept = false
    DrawCaps(s)
    DrawMitigation(s)
    DrawHealth(s)
    DrawChampion(s)
    DrawSustain(s)
    DrawBuffs(sv, s, now)
    DrawTarget(sv, now)
    DrawFight(sv, now)
    DrawCompare(sv, s)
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
        EVENT_MANAGER:RegisterForEvent(NAME .. "SampleGate", EVENT_PLAYER_COMBAT_STATE, SampleGate)
        SampleGate(nil, IsUnitInCombat("player"))
    elseif not on and sampling then
        sampling = false
        EVENT_MANAGER:UnregisterForEvent(NAME .. "SampleGate", EVENT_PLAYER_COMBAT_STATE)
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
    T.StartButton(win, function() TT.ShowWalkthrough() end, "New here? A short guide through the first setup: the crosshair warning, taunt list, meter, Battle Box and fight tracking.\n(also /ftank start)")
    local gear = T.Gear(win, close, TT.OpenSettings, "Settings: turn features on and off (also /ftank settings)")
    pinButton = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Pin", win, "ZO_DefaultButton"))
    pinButton:SetDimensions(90, 28)
    pinButton:SetAnchor(RIGHT, gear, LEFT, -8, 0)
    pinButton:SetHandler("OnClicked", TogglePin)
    T.Tip(pinButton, "Pin: the page stays on screen while you play, like the meter: you can move and look around. Press the mouse-cursor key to click or scroll it. Close it with the X, /ftank or its key.\nUnpin: it opens like a menu again (the cursor comes on, Esc closes it).")
    PinText()
    -- 1.0.44 (Albert): the Qualification test, one click from the tank page.
    local testButton = T.Button(NAME .. "Test", win, "Tank test", function() TT.Qualify.ShowTest() end,
        "Opens the Qualification test: hold the boss in veteran Asylum Sanctorium for 10 minutes, alone, with your taunt up the whole time and without dying, and get a Qualification Card to show for it. Nothing runs until you press Start in its window.\n(also /ftank test)")
    testButton:SetDimensions(110, 28)
    testButton:SetAnchor(RIGHT, pinButton, LEFT, -8, 0)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneChanged)
    pageScene = ZO_Scene:New(PAGE_SCENE, SCENE_MANAGER)
    pageScene:AddFragment(ZO_SimpleSceneFragment:New(win))
    win:SetHandler("OnEffectivelyShown", function() ChampionChanged(); StartLoop(); Refresh() end)
    -- 1.0.17: read the champion points again when they can have changed.
    EVENT_MANAGER:RegisterForEvent(NAME .. "Champion", EVENT_CHAMPION_PURCHASE_RESULT, ChampionChanged)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Champion", EVENT_ARMORY_BUILD_RESTORE_RESPONSE, ChampionChanged)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Champion", EVENT_PLAYER_ACTIVATED, ChampionChanged)
    win:SetHandler("OnEffectivelyHidden", StopLoop)
    T.TitleIcons(win, testButton)
    -- 1.0.26 (Albert, as in the Guild Toolset): drag the top or bottom edge to make the page
    -- taller, so more of it shows without scrolling. Never shorter than before; remembered.
    pageResize = T.Resizable(win, {
        minW = 800, minH = 760, sides = "height",
        get = function() return TT.SV().pageSize end,
        save = function(w, h) TT.SV().pageSize = { w = w, h = h } end,
    })
    pageResize:Fit()
    child = win:GetNamedChild("Body"):GetNamedChild("ScrollChild")
    child:SetWidth(WIDTH)

    saveButton = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Save", child, "ZO_DefaultButton"))
    saveButton:SetDimensions(190, 28)
    saveButton:SetText("Save for compare")
    saveButton:SetHandler("OnClicked", SaveCompare)
    T.Tip(saveButton, "Saves the numbers you have now. Then change gear, and the page shows what got better or worse. Kept after a reload.")
    clearButton = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Clear", child, "ZO_DefaultButton"))
    clearButton:SetDimensions(110, 28)
    clearButton:SetText("Clear")
    clearButton:SetHandler("OnClicked", ClearCompare)
    T.Tip(clearButton, "Forgets the saved numbers.")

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
    keepButton = FightButton("Keep", "Save", 110, function()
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
            TT.Msg("Fight saved. Find it on the tank page in the Fight drop-down.")
        end
        Refresh()
    end, "Saves the fight shown here for good (up to 50). Saved fights stay until you delete them; find them in the Fight drop-down.")
    nameButton = FightButton("Name", "Name", 90, function()
        local entry = FightList()[viewIndex]
        if not entry or entry.kind ~= "saved" then return end
        ZO_Dialogs_ShowDialog(NAME_DIALOG, { snap = entry.snap })
    end, "Gives this saved fight a name of your own, like \"vDSR last boss, hard mode\".")
    postButton = FightButton("Post", "Post", 90, function()
        local entry = FightList()[viewIndex]
        local snap = entry and entry.snap or Snapshot(GetFrameTimeMilliseconds())
        if not entry then
            local info = TT.LiveFightInfo()
            if not info then return end
            Stamp(snap, info)
        end
        -- Puts the line in your chat box; you press Enter to send it.
        StartChatInput(PostText(snap), IsUnitGrouped("player") and CHAT_CHANNEL_PARTY or nil)
    end, "Puts a short summary of this fight in your chat box (group chat when you are in a group). Nothing is sent until you press Enter.")
    if not ESO_Dialogs[NAME_DIALOG] then
        ZO_Dialogs_RegisterCustomDialog(NAME_DIALOG, {
            title = { text = "Name this fight" },
            mainText = { text = "Type a name for this saved fight. Leave it empty to remove the name." },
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
    deleteButton = FightButton("Delete", "Delete", 110, function()
        local entry = FightList()[viewIndex]
        if not entry then return end
        T.Confirm("Delete fight", "Delete this fight? This can't be undone.", "Delete", function()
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
    end, "Deletes the fight shown here (asks first).")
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

function TT.InitPage()
    TT.RefreshPageTracking()
end
