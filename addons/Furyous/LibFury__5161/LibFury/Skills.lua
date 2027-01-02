-- What your slotted skills, class passives and worn sets give, for the role toolsets.
-- Read from the game's own texts: no list of skills or sets is kept here. CODE-NOTES.md has the fields.

local L = LibFury
local Roles = L.Roles
local S = {}
Roles.Skills = S
local Plain, Words, HasWord = L.Text.Plain, L.Text.Words, L.Text.HasWord

local ENGLISH = L.LANG == "en"
local SYNERGY_MS = 20000
local KEEP_MIN_MS = 8000
local ENCHANT_CD = 4000
local GCD_MS = 1000
local HORNS = { [38563] = true, [40223] = true, [40220] = true }   -- War Horn, Aggressive Horn, Sturdy Horn
local DEBUFF_WORDS = {
    Breach = true, Vulnerability = true, Maim = true, Brittle = true, Defile = true, Cowardice = true,
    Lifesteal = true, Enervation = true, Uncertainty = true, Magickasteal = true, Timidity = true, Hindrance = true,
}

-- Major and Minor effects (and Powerful Assault): English name, an ability id that carries it, is it a debuff.
Roles.EFFECTS = {
    { "Major Aegis", 93123 }, { "Minor Aegis", 76618 },
    { "Major Berserk", 61745 }, { "Minor Berserk", 61744 },
    { "Major Brutality", 61665 }, { "Minor Brutality", 61662 },
    { "Major Courage", 109966 }, { "Minor Courage", 121878 },
    { "Major Endurance", 61705 }, { "Minor Endurance", 61704 },
    { "Major Evasion", 63015 }, { "Minor Evasion", 61715 },
    { "Major Expedition", 101161 }, { "Minor Expedition", 61735 },
    { "Major Force", 61747 }, { "Minor Force", 103521 },
    { "Major Fortitude", 61803 }, { "Minor Fortitude", 61697 },
    { "Major Heroism", 61709 }, { "Minor Heroism", 61708 },
    { "Major Intellect", 61707 }, { "Minor Intellect", 61706 },
    { "Major Mending", 61711 }, { "Minor Mending", 61710 },
    { "Major Prophecy", 61689 }, { "Minor Prophecy", 61691 },
    { "Major Protection", 61722 }, { "Minor Protection", 61721 },
    { "Major Resolve", 86224 }, { "Minor Resolve", 185913 },
    { "Major Savagery", 61667 }, { "Minor Savagery", 61666 },
    { "Major Slayer", 93109 }, { "Minor Slayer", 76617 },
    { "Major Sorcery", 92507 }, { "Minor Sorcery", 61685 },
    { "Major Vitality", 61713 }, { "Minor Vitality", 61549 },
    { "Minor Toughness", 88490 }, { "Powerful Assault", 61771 },
    { "Major Breach", 53881, true }, { "Minor Breach", 61742, true },
    { "Major Vulnerability", 106754, true }, { "Minor Vulnerability", 79717, true },
    { "Major Maim", 61725, true }, { "Minor Maim", 61723, true },
    { "Major Brittle", 145977, true }, { "Minor Brittle", 145975, true },
    { "Major Cowardice", 147643, true }, { "Minor Cowardice", 79069, true },
    { "Minor Lifesteal", 88606, true }, { "Minor Magickasteal", 88401, true },
    { "Minor Enervation", 79907, true }, { "Minor Uncertainty", 79117, true },
    { "Minor Timidity", 140699, true },
}

local effectIds = {}
for _, e in ipairs(Roles.EFFECTS) do effectIds[e[1]] = e[2] end

local function AbilityName(id) return zo_strformat(SI_ABILITY_NAME, GetAbilityName(id)) end

-- The effect's name as the game client shows it (English when the id gives no name).
local effectNames = {}
function Roles.EffectName(english)
    local name = effectNames[english]
    if name then return name end
    name = effectIds[english] and AbilityName(effectIds[english]) or ""
    if name == "" then name = english end
    effectNames[english] = name
    return name
end

-- The same as a function, for a name in a list of lines.
function Roles.Effect(english) return function() return Roles.EffectName(english) end end

-- A set's name in the client's language, and the ids of the overheal sets.
Roles.SET_SPELL_POWER_CURE, Roles.SET_MALIGALIG = 185, 619
function Roles.SetName(setId) return zo_strformat("<<1>>", GetItemSetName(setId)) end

-- Each sentence of a text (Japanese and Chinese end theirs with their own full stop).
local function Sentences(text) return string.gmatch(string.gsub(text, "。", "."), "[^%.]+") end

local function ReachesGroup(low) return HasWord(low, SI_LIBFURY_MATCH_GROUP) end

-- The first "N seconds" in a text (in the client's own word for seconds), in ms.
local function AnySeconds(low)
    for _, word in ipairs(Words(SI_LIBFURY_BOX_MATCH_SECONDS)) do
        local s = string.match(low, "(%d+[%.,]?%d*)%s*" .. word)
        local n = s and tonumber((string.gsub(s, ",", ".")))
        if n then return n * 1000 end
    end
    return nil
end

local function Seconds(text, pattern)
    local n = tonumber(string.match(text, pattern))
    return n and n * 1000 or nil
end

-- Major and Minor effects an English text names that are not in the list above.
local function EachOtherEffect(text, seen, found)
    for _, size in ipairs({ "Major", "Minor" }) do
        for word in string.gmatch(text, size .. " (%u%a+)") do
            local effect = size .. " " .. word
            if not seen[effect] then
                seen[effect] = true
                found(effect, DEBUFF_WORDS[word] == true)
            end
        end
    end
end

-- The Major and Minor effects a text names: calls found(name, isDebuff).
local function EachEffect(text, found)
    local seen = {}
    for _, e in ipairs(Roles.EFFECTS) do
        local own = Roles.EffectName(e[1])
        if string.find(text, own, 1, true) and not seen[own] then
            seen[own] = true
            found(own, e[3] == true)
        end
    end
    if ENGLISH then EachOtherEffect(text, seen, found) end
end

-- Words that give an effect to you alone, words that do so when nobody else is named before them, and words that name
-- others. "Members within 12 meters of you gain" is about the members.
local YOURS = { "you gain ", "you also gain ", ", gain ", "gaining ", "grants? you ", "granting you ", "while slotted" }
local YOURS_ALONE = { "%.%s*gain ", " and gain ", " to gain " }
local THEIRS = { "group", "allies", " ally" }
local NOT_YOU = { "of you gain ", "near you gain ", "around you gain " }

-- Where the last of these words ends, or 0.
local function LastOf(low, words)
    local last = 0
    for _, word in ipairs(words) do
        local _, at = string.find(low, "^.*" .. word)
        last = math.max(last, at or 0)
    end
    return last
end

-- Who gets an effect named after this part of its sentence: "yours", "theirs" (the group too) or nil when it does not
-- say. The nearest word decides: "you gain Major X, and you and group members gain Minor Y".
local function WhoGets(before)
    local low = "." .. zo_strlower(before)
    for _, word in ipairs(NOT_YOU) do low = string.gsub(low, word, "allies ") end
    local theirs = LastOf(low, THEIRS)
    local yours = LastOf(low, YOURS)
    if theirs == 0 then yours = math.max(yours, LastOf(low, YOURS_ALONE)) end
    if yours > theirs then return "yours" end
    return theirs > 0 and "theirs" or nil
end

-- The Major and Minor effects a text gives to you alone, also when the rest of it helps the group: name -> true.
-- English only; empty in other languages.
function S.OnlyYours(text)
    local who, only = {}, {}
    if not ENGLISH then return only end
    for sentence in string.gmatch(text, "[^%.\n]+") do
        for at, name in string.gmatch(sentence, "()(M[ai][jn]or %u%a+)") do
            local gets = WhoGets(string.sub(sentence, 1, at - 1))
            who[name] = (who[name] == "theirs" and "theirs") or gets or who[name] or "unsaid"
        end
    end
    for name, gets in pairs(who) do
        if gets == "yours" then only[name] = true end
    end
    return only
end

-- Rows: what you can keep up
local function NewRow(sk, key, name, kind, dur, icon)
    local row = sk.byKey[key]
    if row then
        if dur > row.dur then row.dur = dur end
        return row
    end
    row = { key = key, name = name, kind = kind, dur = dur, untilMs = 0, icon = icon, givers = {} }
    sk.byKey[key] = row
    sk.rows[#sk.rows + 1] = row
    return row
end

local function Link(sk, id, row)
    row.fromSkill = true   -- a slotted skill or class passive gives it (a set's limit no longer applies)
    local list = sk.byAbility[id]
    if not list then
        list = {}
        sk.byAbility[id] = list
    end
    for _, r in ipairs(list) do
        if r == row then return end
    end
    list[#list + 1] = row
end

local function OverTime(low)
    if ENGLISH then return (string.find(low, " over %d") or string.find(low, "every %d")) ~= nil end
    return HasWord(low, SI_LIBFURY_MATCH_OVER_TIME)
end

S.OverTime = OverTime

-- Notes who gives a buff: givers = the skills (id) and sets (name) that give it to the group, sk.yours = something you
-- use gives it to you alone.
local function NoteGiver(sk, row, giver, onlyYours)
    if onlyYours[row.name] then
        sk.yours[row.name] = true
    else
        row.givers[giver] = true
    end
end

local function NoteYours(sk, text)
    EachEffect(text, function(effect, isDebuff)
        if not isDebuff then sk.yours[effect] = true end
    end)
end

local function ReadRows(sk, id, info, text)
    local low = zo_strlower(text)
    local dur = info.dur
    if dur <= 0 and ENGLISH then
        dur = Seconds(low, "over (%d+%.?%d*) second") or Seconds(low, "for (%d+%.?%d*) second") or 0
    elseif dur <= 0 then
        dur = AnySeconds(low) or 0
    end
    if HasWord(low, SI_LIBFURY_MATCH_CLEANSE) then sk.hasCleanse = true end
    if HasWord(low, SI_LIBFURY_MATCH_SYNERGY) then
        Link(sk, id, NewRow(sk, "syn:" .. info.name, info.name, "synergy", SYNERGY_MS, info.icon))
    end
    -- A channel (like Remedy Cascade) heals only while you hold it: not a heal over time to keep up.
    if HasWord(low, SI_LIBFURY_MATCH_HEAL) and dur > 0 and OverTime(low) and not info.channeled then
        Link(sk, id, NewRow(sk, "hot:" .. info.name, info.name, "hot", dur, info.icon))
    end
    local group, onlyYours = ReachesGroup(low), S.OnlyYours(text)
    if not group then NoteYours(sk, text) end
    EachEffect(text, function(effect, isDebuff)
        if not (isDebuff or group) then return end
        local row = NewRow(sk, effect, effect, isDebuff and "debuff" or "buff", dur, info.icon)
        Link(sk, id, row)
        NoteGiver(sk, row, id, onlyYours)
    end)
end

-- Skills: what each slotted skill is

-- A finisher's line: the share of health (10 to 60) named right next to a "below" word, in a sentence that is about an
-- enemy's health. A heal on a hurt ally or a shield for a hurt you has no enemy in that sentence. nil when none.
local PERCENT = "()(%d+)[%s\194\160\226\128\175]*%%()"     -- French and Russian may put a fixed space before the %
local BEFORE, AFTER = 30, 24    -- bytes around the number where the "below" word stands
local function SentenceLine(low)
    local best
    for s, num, e in string.gmatch(low, PERCENT) do
        local n = tonumber(num)
        local around = string.sub(low, math.max(1, s - BEFORE), s - 1) .. "|" .. string.sub(low, e, e + AFTER - 1)
        local fits = n >= 10 and n <= 60 and HasWord(around, SI_LIBFURY_MATCH_BELOW)
        if fits and n > (best or 0) then best = n end
    end
    return best
end

local function FinisherLine(low)
    local best
    for sentence in Sentences(low) do
        local fits = HasWord(sentence, SI_LIBFURY_MATCH_HEALTH) and HasWord(sentence, SI_LIBFURY_MATCH_ENEMY)
        local line = fits and SentenceLine(sentence)
        if line and line > (best or 0) then best = line end
    end
    return best
end

local function ReadSkill(id, slot, bar, text)
    local channeled, t1, t2 = GetAbilityCastInfo(id, nil, "player")
    local info = { id = id, bar = bar, slot = slot, name = AbilityName(id), icon = GetAbilityIcon(id), untilMs = 0,
        dur = GetAbilityDuration(id, nil, "player") or 0, castMs = math.max(t1 or 0, t2 or 0),
        channeled = channeled == true, ult = slot == L.ULT_SLOT }
    info.key, info.kind = "own:" .. info.name, "own"
    info.busyMs = math.max(GCD_MS, info.castMs)   -- until the next action can start
    info.line = FinisherLine(zo_strlower(text))
    info.keep = not info.ult and not info.channeled and info.dur >= KEEP_MIN_MS
    return info
end

-- What sk knows about an ability; one that is not on the bars (a skill can change while it runs)
-- is taken for the slotted skill of the same name.
function S.Info(sk, id, slot)
    local info = sk.info[id]
    if info then return info end
    info = ReadSkill(id, slot, nil, Plain(GetAbilityDescription(id, nil, "player")))
    info = sk.byName[info.name] or info
    sk.info[id] = info
    return info
end

local function NoteSkill(sk, id, slot, bar)
    if sk.info[id] then return end
    local text = Plain(GetAbilityDescription(id, nil, "player"))
    local info = ReadSkill(id, slot, bar, text)
    sk.info[id] = info
    sk.skills[#sk.skills + 1] = info
    if not sk.byName[info.name] then
        sk.byName[info.name] = info
        if info.keep then sk.timed[#sk.timed + 1] = info end
    end
    if info.line and info.line > (sk.line or 0) then sk.line = info.line end
    ReadRows(sk, id, info, text)
end

local function NoteSlot(sk, id, slot, bar)
    sk.slotted = sk.slotted + 1
    NoteSkill(sk, id, slot, bar)
    if slot ~= L.ULT_SLOT then return end
    sk.ults = sk.ults + 1
    sk.ultCost = math.max(sk.ultCost, GetSlotAbilityCost(slot, COMBAT_MECHANIC_FLAGS_ULTIMATE, bar))
    if HORNS[id] then sk.horn = { id = id, bar = bar } end
end

-- What kind of healing a slotted skill is, or nil when it neither heals nor shields. Kinds: burst (now),
-- hot (over time), ground (on a spot you pick), shield, area (more than one player), single.
local TARGET = {}
function S.Kinds(id)
    if not TARGET.ground then
        TARGET.ground = GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_GROUND)
        TARGET.area = GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_AREA)
        TARGET.cone = GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_CONE)
    end
    local low = zo_strlower(Plain(GetAbilityDescription(id, nil, "player")))
    local shield = HasWord(low, SI_LIBFURY_MATCH_SHIELD)
    if not HasWord(low, SI_LIBFURY_MATCH_HEAL) then return shield and { shield = true } or nil end
    local dur = GetAbilityDuration(id, nil, "player") or 0
    if dur <= 0 then
        dur = (ENGLISH and (Seconds(low, "over (%d+%.?%d*) second") or 0)) or AnySeconds(low) or 0
    end
    local k = { shield = shield, hot = dur > 0 and OverTime(low) and not GetAbilityCastInfo(id, nil, "player") }
    k.burst = not k.hot
    local target = GetAbilityTargetDescription(id, nil, "player") or ""
    k.ground = target == TARGET.ground
    k.area = k.ground or target == TARGET.area or target == TARGET.cone
        or (GetAbilityRadius(id, nil, "player") or 0) > 0 or ReachesGroup(low)
    k.single = not k.area
    return k
end

-- Class passives

-- One bought passive, sentence by sentence, so "when you heal an ally, you gain ..." stays yours alone.
local function ReadPassive(sk, id, icon)
    local text = Plain(GetAbilityDescription(id, nil, "player"))
    for sentence in Sentences(text) do
        local group, onlyYours = ReachesGroup(zo_strlower(sentence)), S.OnlyYours(sentence)
        EachEffect(sentence, function(effect, isDebuff)
            if not (isDebuff or group) then return end
            local row = NewRow(sk, effect, effect, isDebuff and "debuff" or "buff", 0, icon)
            if not row.fromSkill then row.passive = true end
            row.fromSkill = true
            if not onlyYours[effect] then row.givers[id] = true end
        end)
    end
end

-- The passives you bought in your class lines, subclass lines and class mastery. They have no cast,
-- so they count while the game shows their effect.
local function ReadPassives(sk)
    local classId = GetUnitClassId("player")
    for line = 1, GetNumSkillLines(SKILL_TYPE_CLASS) do
        local _, _, isActive, _, _, _, isClassMastery = GetSkillLineDynamicInfo(SKILL_TYPE_CLASS, line)
        local mine = isActive or (isClassMastery and GetSkillLineClassId(SKILL_TYPE_CLASS, line) == classId)
        local count = 0
        if mine then count = GetNumSkillAbilities(SKILL_TYPE_CLASS, line) end
        for index = 1, count do
            local _, icon, _, passive, _, purchased = GetSkillAbilityInfo(SKILL_TYPE_CLASS, line, index)
            if passive and purchased then
                ReadPassive(sk, GetSkillAbilityId(SKILL_TYPE_CLASS, line, index, false), icon)
            end
        end
    end
end

-- Worn sets and weapon enchants

-- One reached bonus of a worn set: its limit and the effects it gives the group.
local function ReadBonus(sk, set, bonus)
    local limited = bonus.every and bonus.lasts and bonus.lasts < bonus.every
    local limit = limited and { dur = bonus.lasts, cd = bonus.every } or nil
    if limit then sk.limits[set.name] = limit end
    if not ReachesGroup(bonus.low) then return NoteYours(sk, bonus.text) end
    -- A set that gives a named effect (Spell Power Cure: Major Courage) shows as that effect, never by its own name.
    local named = false
    EachEffect(bonus.text, function(effect) named = named or effect ~= set.name end)
    if not named then NewRow(sk, set.name, set.name, "set", 0, nil).givers[set.name] = true end
    local onlyYours = S.OnlyYours(bonus.text)
    EachEffect(bonus.text, function(effect, isDebuff)
        NoteGiver(sk, NewRow(sk, effect, effect, isDebuff and "debuff" or "buff", 0, nil), set.name, onlyYours)
        if limit then sk.limits[effect] = limit end
    end)
end

-- A bonus you reach on one bar only (the weapons make the difference).
local function OneBar(set)
    for _, bonus in ipairs(set.bonuses) do
        if not bonus.perfected and bonus.need > set.least and bonus.need <= set.worn then return true end
    end
    return false
end

local function ReadSets(sk)
    for _, set in ipairs(L.Loadout.Sets()) do
        sk.setNames[set.name] = true
        sk.wornById[set.id] = set.worn
        local bar = OneBar(set) and (set.all.front > set.all.back and "front" or "back") or nil
        if bar then sk.oneBarSets[#sk.oneBarSets + 1] = { name = set.name, bar = bar } end
        if set.active then
            sk.procSets[#sk.procSets + 1] = { name = set.name, names = set.names, every = set.cd, bar = bar }
        end
        for _, bonus in ipairs(set.bonuses) do
            if bonus.active then ReadBonus(sk, set, bonus) end
        end
    end
end

-- The enchant's cooldown; the Infused trait shortens it by the last number in its text.
local function EnchantCooldown(link)
    local traitType, traitText = GetItemLinkTraitInfo(link)
    if traitType ~= ITEM_TRAIT_TYPE_WEAPON_INFUSED then return ENCHANT_CD end
    local last
    for n in string.gmatch(Plain(traitText), "(%d+)") do last = tonumber(n) end
    return last and last > 0 and last < 100 and ENCHANT_CD * (1 - last / 100) or ENCHANT_CD
end

local function ReadEnchants(sk)
    for _, weapon in ipairs(L.Loadout.Weapons()) do
        if weapon.enchant ~= "" then
            sk.enchants[#sk.enchants + 1] = { bar = weapon.bar, name = weapon.enchant, low = zo_strlower(weapon.enchant),
                cd = EnchantCooldown(weapon.link), poison = weapon.poison }
        end
    end
end

-- The weapon enchant an ability name belongs to: the enchant's own name on the item holds it
-- (or the other way round). nil for anything else.
function S.EnchantFor(sk, abilityName)
    local low = zo_strlower(abilityName or "")
    if low == "" then return nil end
    for _, e in ipairs(sk.enchants) do
        if string.find(e.low, low, 1, true) or string.find(low, e.low, 1, true) then return e end
    end
    return nil
end

-- A set's effect often has only a part of the set's name (Relequen of Arms of Relequen): half of it is enough.
local function SetGives(setName, effect)
    if string.find(effect, setName, 1, true) then return true end
    return #effect * 2 >= #setName and string.find(setName, effect, 1, true) ~= nil
end

-- The worn set an effect belongs to by its name: { name, names, every = seconds, bar }, or nil. Never one of your skills.
function S.SetFor(sk, abilityName)
    local effect = zo_strformat("<<1>>", abilityName or "")
    if effect == "" or sk.byName[effect] then return nil end
    for _, set in ipairs(sk.procSets) do
        for name in pairs(set.names) do
            if SetGives(name, effect) then return set end
        end
    end
    return nil
end

-- Worn sets that help your group but never you, so no buff of theirs is ever on you to see. Read from the set's own text
-- (English): "While you have more than 50% Health, ... of any group members not wearing <the set>" (Lucent Echoes).
-- each: name, icon, need, pieces (worn on the body, front and back bar), above (works over this % of your health; 0 = always)
function S.SetsForOthers()
    local list = {}
    for _, set in ipairs(L.Loadout.Sets()) do
        for _, bonus in ipairs(set.bonuses) do
            if bonus.active and string.find(bonus.low, "group members not wearing", 1, true) then
                list[#list + 1] = { name = set.name, icon = GetItemLinkIcon(set.link), need = bonus.need,
                    pieces = bonus.perfected and set.perfected or set.all,
                    above = tonumber(string.match(bonus.low, "more than (%d+)%% health")) or 0 }
            end
        end
    end
    return list
end

-- Does such a set help your group right now: enough pieces on the bar you hold, and enough health?
function S.HelpsOthers(set)
    local bar = GetActiveWeaponPairInfo() == ACTIVE_WEAPON_PAIR_BACKUP and "back" or "front"
    local health, most = GetUnitPower("player", POWERTYPE_HEALTH)
    return set.pieces.body + set.pieces[bar] >= set.need and health * 100 > most * set.above
end

-- Everything your bars and gear give right now.
function S.Scan()
    local sk = { rows = {}, byKey = {}, byAbility = {}, setNames = {}, wornById = {}, limits = {}, oneBarSets = {}, procSets = {},
        yours = {}, hasCleanse = false, skills = {}, info = {}, byName = {}, timed = {}, enchants = {}, ultCost = 0, ults = 0, slotted = 0 }
    L.Loadout.EachSkill(function(id, slot, bar) NoteSlot(sk, id, slot, bar) end)
    ReadPassives(sk)
    ReadSets(sk)
    ReadEnchants(sk)
    sk.forOthers = S.SetsForOthers()
    return sk
end

-- One shared copy for read-only users, read again only when bars, worn gear or skill points changed.
-- A fight takes its own fresh Scan (S.Cast writes to it).
S.Cached = L.Loadout.Cached(S.Scan)

-- Wears at least `pieces` of the set with id `setId` (perfected pieces count too).
function S.WearsSet(sk, setId, pieces) return (sk.wornById[setId] or 0) >= pieces end

-- Your cast of ability `id`. Returns true when it was an early recast: a heal over time or buff
-- of yours that still had more than a third of its time left.
function S.Cast(sk, id, now)
    if not sk then return false end
    local info = S.Info(sk, id)
    if info.keep then info.untilMs = now + info.dur end
    local early = false
    for _, row in ipairs(sk.byAbility[id] or {}) do
        local renews = row.kind == "hot" or row.kind == "buff"
        if row.dur > 0 and renews and row.untilMs - now > row.dur / 3 then early = true end
        if row.dur > 0 then row.untilMs = now + row.dur end
        if row.givers[id] then row.groupUntil = info.dur > 0 and now + info.dur or math.huge end
    end
    return early
end

-- Your effects on a unit: name -> ends (game seconds).
local function Mine(tag, into)
    for _, e in ipairs(L.Fight.Buffs(tag)) do
        if e.byMe then into[e.name] = math.max(into[e.name] or 0, e.ending) end
    end
end

-- How long a row still runs, in ms: what your cast should give, or the game's own end when that is later (a skill's
-- text can name a shorter time first).
function S.Left(row, now) return math.max(row.untilMs, row.endsMs or 0) - now end

-- Which rows are up now: row key -> true, and your effects with their ends. Also adds rows for a worn
-- set's own effect on the boss.
function S.Up(sk, now, target)
    local seen = {}
    Mine("player", seen)
    if target then Mine(target, seen) end
    for name in pairs(seen) do
        if sk.setNames[zo_strformat("<<1>>", name)] and not sk.byKey[name] then
            NewRow(sk, name, name, "set", 0, nil)
        end
    end
    local up = {}
    for _, row in ipairs(sk.rows) do
        row.endsMs = row.kind ~= "synergy" and (seen[row.name] or 0) * 1000 or 0
        if row.untilMs > now or (row.kind ~= "synergy" and seen[row.name]) then up[row.key] = true end
    end
    for _, set in ipairs(sk.forOthers) do
        if S.HelpsOthers(set) then up[set.name] = true end
    end
    for _, info in ipairs(sk.timed) do
        if info.untilMs > now then up[info.key] = true end
    end
    return up, seen
end

-- For the tests: does a row that is up reach others? A buff only you get does not. When something else you use gives the
-- same buff to you alone, it counts only while your group skill lasts, from its cast. A set's own effect counts on the
-- boss, or when the set reaches the group.
function S.ForOthers(sk, row, now, target)
    local given = next(row.givers) ~= nil
    if row.kind == "set" then return given or (target ~= nil and L.Fight.Names(target)[row.name] ~= nil) end
    if row.kind ~= "buff" then return true end
    return given and (not sk.yours[row.name] or (row.groupUntil or 0) > now)
end

-- /ftank, /fheal and /fdps skills: what the addon read from your bars and gear.
function S.Print(Msg)
    local sk = S.Scan()
    local Say = function(id, ...) return string.format(GetString(id), ...) end
    Msg(GetString(SI_LIBFURY_SKILLS_READ))
    for _, row in ipairs(sk.rows) do
        local limit = sk.limits[row.name]
        Msg(string.format("%s: %s (%s s)%s", row.kind, row.name, tostring(zo_round(row.dur / 100) / 10),
            limit and string.format(" [%s/%s]", limit.dur, limit.cd) or ""))
    end
    for _, info in ipairs(sk.skills) do
        local tags = {}
        if info.keep then tags[#tags + 1] = Say(SI_LIBFURY_SKILLS_KEEP, zo_round(info.dur / 1000)) end
        if info.line then tags[#tags + 1] = Say(SI_LIBFURY_SKILLS_FINISHER, info.line) end
        if info.ult then tags[#tags + 1] = GetString(SI_LIBFURY_ULTIMATE) end
        Msg(info.name .. (#tags > 0 and (": " .. table.concat(tags, ", ")) or ""))
    end
    if sk.ults > 0 then Msg(Say(SI_LIBFURY_SKILLS_ULT_COST, sk.ultCost)) end
    for _, e in ipairs(sk.enchants) do
        Msg(Say(SI_LIBFURY_SKILLS_ENCHANT, e.name, L.Theme.Fmt("%.1f", e.cd / 1000)))
    end
    Msg(GetString(sk.hasCleanse and SI_LIBFURY_SKILLS_CLEANSE_YES or SI_LIBFURY_SKILLS_CLEANSE_NO))
end

-- /fheal ids (English client): each effect id with the name the game gives it, and whether it matches.
function S.PrintIds(Msg)
    local bad = 0
    for _, e in ipairs(Roles.EFFECTS) do
        local own = AbilityName(e[2])
        local ok = own == e[1]
        if not ok then bad = bad + 1 end
        Msg(string.format("%s %d = %s%s", ok and "OK" or "WRONG", e[2], own, ok and "" or (" (want " .. e[1] .. ")")))
    end
    Msg(string.format("%d of %d wrong", bad, #Roles.EFFECTS))
end
