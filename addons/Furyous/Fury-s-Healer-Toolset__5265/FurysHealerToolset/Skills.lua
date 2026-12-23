-- Fury's Healer Toolset - what your slotted skills and worn sets give
-- Read from the game's own skill and set text, so no list of skills or sets is kept here. Major
-- and Minor effects are found by their names in the game client's own language (HT.EFFECTS gives
-- one ability id per effect; the game names it). The other words looked for (heal, group,
-- synergy...) are in the language files (MATCH_* ids). From both bars:
--   heals over time   a skill whose text heals "over N seconds" or "every N seconds"
--   buffs             a Major or Minor buff the text gives your group ("group", "allies")
--   debuffs           a Major or Minor debuff the text puts on enemies
--   synergies         a skill whose text offers a synergy; up 20 seconds after each cast
--                     (the game's synergy cooldown for each player is 20 seconds)
--   sets              a worn set whose active bonus reaches the group, or puts its own effect on
--                     the boss; an effect limited by "for N seconds ... once every M seconds" is
--                     judged against the most it can be up (N/M of the time)
-- An effect counts as up when it is on you or on the boss and you cast it, or (for effects that
-- never land on you) for the skill's own duration after your cast.

local HT = FurysHealerToolset
local S = {}
HT.Skills = S

local SYNERGY_MS = 20000
local HORNS = { [38563] = true, [40223] = true, [40220] = true }   -- War Horn, Aggressive Horn, Sturdy Horn
local DEBUFF_WORDS = {
    Breach = true, Vulnerability = true, Maim = true, Brittle = true, Defile = true, Cowardice = true,
    Lifesteal = true, Enervation = true, Uncertainty = true, Magickasteal = true, Timidity = true, Hindrance = true,
}

-- Major and Minor effects (and Powerful Assault): English name, one ability id that carries it,
-- and whether it is a debuff. The game gives the name in the client's language from the id.
-- /fheal ids checks each id against its English name (run it on an English client).
HT.EFFECTS = {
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
    { "Major Slayer", 93109 }, { "Minor Slayer", 76618 },
    { "Major Sorcery", 92507 }, { "Minor Sorcery", 61685 },
    { "Major Vitality", 61713 }, { "Minor Vitality", 61549 },
    { "Minor Toughness", 88490 }, { "Powerful Assault", 61771 },
    { "Major Breach", 53881, true }, { "Minor Breach", 61742, true },
    { "Major Vulnerability", 106754, true }, { "Minor Vulnerability", 79717, true },
    { "Major Maim", 61725, true }, { "Minor Maim", 61723, true },
    { "Major Brittle", 145977, true }, { "Minor Brittle", 145975, true },
    { "Major Cowardice", 147643, true }, { "Minor Cowardice", 79069, true },
    { "Minor Lifesteal", 88606, true }, { "Minor Magickasteal", 26220, true },
    { "Minor Enervation", 79907, true }, { "Minor Uncertainty", 79117, true },
    { "Minor Timidity", 140699, true },
}

-- The effect's name as the game client shows it (English when the id gives no name).
local effectNames = {}
function HT.EffectName(english)
    local name = effectNames[english]
    if name then return name end
    name = english
    for _, e in ipairs(HT.EFFECTS) do
        if e[1] == english then
            local own = zo_strformat(SI_ABILITY_NAME, GetAbilityName(e[2]))
            if own ~= "" then name = own end
        end
    end
    effectNames[english] = name
    return name
end

-- /fheal ids: each effect id with the name the game gives it, and whether it matches.
function HT.CheckEffectIds()
    local bad = 0
    for _, e in ipairs(HT.EFFECTS) do
        local own = zo_strformat(SI_ABILITY_NAME, GetAbilityName(e[2]))
        local ok = own == e[1]
        if not ok then bad = bad + 1 end
        HT.Msg(string.format("%s %d = %s%s", ok and "OK" or "WRONG", e[2], own, ok and "" or (" (want " .. e[1] .. ")")))
    end
    HT.Msg(string.format("%d of %d wrong", bad, #HT.EFFECTS))
end

-- The match words for this client (MATCH_* ids in the language files): comma-separated, lower case.
local words = {}
local function Words(id)
    local list = words[id]
    if list then return list end
    list = {}
    for word in string.gmatch(GetString(id), "[^,]+") do list[#list + 1] = word end
    words[id] = list
    return list
end

local function HasWord(low, id)
    for _, word in ipairs(Words(id)) do
        if string.find(low, word, 1, true) then return true end
    end
    return false
end

local ENGLISH = LibFury.LANG == "en"
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }

local function Plain(text)
    return (string.gsub(string.gsub(text or "", "|c%x%x%x%x%x%x", ""), "|r", ""))
end
S.Plain = Plain

S.HasWord = HasWord

local function ReachesGroup(low)
    return HasWord(low, SI_FURYSHEALERTOOLSET_MATCH_GROUP)
end

-- The first "N seconds" in a text (in the client's own word for seconds), in ms.
local function AnySeconds(low)
    for _, word in ipairs(Words(SI_FURYSHEALERTOOLSET_MATCH_SECONDS)) do
        local n = tonumber(string.match(low, "(%d+[%.,]?%d*)%s*" .. word))
        if not n then
            local s = string.match(low, "(%d+[%.,]%d+)%s*" .. word)
            n = s and tonumber((string.gsub(s, ",", ".")))
        end
        if n then return n * 1000 end
    end
    return nil
end

-- The Major and Minor effects a text names: calls found(englishName, localName, isDebuff).
local function EachEffect(text, found)
    local seen = {}
    for _, e in ipairs(HT.EFFECTS) do
        local own = HT.EffectName(e[1])
        if string.find(text, own, 1, true) and not seen[own] then
            seen[own] = true
            found(own, e[3] == true)
        end
    end
    if ENGLISH then
        -- English client: also any Major or Minor effect not in the list.
        for _, pattern in ipairs({ "Major (%u%a+)", "Minor (%u%a+)" }) do
            for word in string.gmatch(text, pattern) do
                local effect = (string.sub(pattern, 1, 5)) .. " " .. word
                if not seen[effect] then
                    seen[effect] = true
                    found(effect, DEBUFF_WORDS[word] == true)
                end
            end
        end
    end
end

local function Seconds(text, pattern)
    local n = tonumber(string.match(text, pattern))
    return n and n * 1000 or nil
end

-- The ability on a slot, or 0 (scribed skills give their real ability).
function S.SlotAbility(slot, bar)
    local kind, id = GetSlotType(slot, bar), GetSlotBoundId(slot, bar)
    if kind == ACTION_TYPE_CRAFTED_ABILITY then return GetAbilityIdForCraftedAbilityId(id) end
    if kind ~= ACTION_TYPE_ABILITY then return 0 end
    return id
end

local function NewRow(sk, key, name, kind, dur, icon)
    local row = sk.byKey[key]
    if row then
        if dur and dur > (row.dur or 0) then row.dur = dur end
        return row
    end
    row = { key = key, name = name, kind = kind, dur = dur or 0, untilMs = 0, icon = icon }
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
    for _, r in ipairs(list) do if r == row then return end end
    list[#list + 1] = row
end

local function ReadSkill(sk, id)
    local name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
    local icon = GetAbilityIcon(id)
    local text = Plain(GetAbilityDescription(id, nil, "player"))
    local low = zo_strlower(text)
    local dur = GetAbilityDuration(id, nil, "player") or 0
    if dur <= 0 then
        if ENGLISH then
            dur = Seconds(low, "over (%d+%.?%d*) second") or Seconds(low, "for (%d+%.?%d*) second") or 0
        else
            dur = AnySeconds(low) or 0
        end
    end
    if HasWord(low, SI_FURYSHEALERTOOLSET_MATCH_CLEANSE) then sk.hasCleanse = true end
    if HasWord(low, SI_FURYSHEALERTOOLSET_MATCH_SYNERGY) then
        Link(sk, id, NewRow(sk, "syn:" .. name, name, "synergy", SYNERGY_MS, icon))
    end
    local overTime
    if ENGLISH then
        overTime = string.find(low, " over %d") or string.find(low, "every %d")
    else
        overTime = HasWord(low, SI_FURYSHEALERTOOLSET_MATCH_OVER_TIME)
    end
    -- A channel (like Remedy Cascade) heals only while you hold it: not a heal over time to keep up.
    local channeled = GetAbilityCastInfo(id, nil, "player")
    if HasWord(low, SI_FURYSHEALERTOOLSET_MATCH_HEAL) and dur > 0 and overTime and not channeled then
        Link(sk, id, NewRow(sk, "hot:" .. name, name, "hot", dur, icon))
    end
    local group = ReachesGroup(low)
    EachEffect(text, function(effect, isDebuff)
        if isDebuff or group then
            Link(sk, id, NewRow(sk, effect, effect, isDebuff and "debuff" or "buff", dur, icon))
        end
    end)
end

-- Class passives you bought (your class lines, subclass lines and class mastery) that give your
-- group a Major or Minor effect, or put one on enemies. They have no cast, so they count while
-- the game shows them up.
local function ReadPassives(sk)
    local classId = GetUnitClassId("player")
    for line = 1, GetNumSkillLines(SKILL_TYPE_CLASS) do
        local _, _, isActive, _, _, _, isClassMastery = GetSkillLineDynamicInfo(SKILL_TYPE_CLASS, line)
        if isActive or (isClassMastery and GetSkillLineClassId(SKILL_TYPE_CLASS, line) == classId) then
            for index = 1, GetNumSkillAbilities(SKILL_TYPE_CLASS, line) do
                local _, icon, _, passive, _, purchased = GetSkillAbilityInfo(SKILL_TYPE_CLASS, line, index)
                if passive and purchased then
                    local id = GetSkillAbilityId(SKILL_TYPE_CLASS, line, index, false)
                    -- Sentence by sentence, so "when you heal an ally, you gain ..." stays yours alone.
                    local text = Plain(GetAbilityDescription(id, nil, "player"))
                    for sentence in string.gmatch(text, "[^%.。]+") do
                        local group = ReachesGroup(zo_strlower(sentence))
                        EachEffect(sentence, function(effect, isDebuff)
                            if isDebuff or group then
                                local row = NewRow(sk, effect, effect, isDebuff and "debuff" or "buff", 0, icon)
                                if not row.fromSkill then row.passive = true end
                                row.fromSkill = true
                            end
                        end)
                    end
                end
            end
        end
    end
end

-- What kind of healing a slotted skill is (Setup check), from its own text and the game's
-- target type, or nil when it neither heals nor shields. Kinds: burst (heals now), hot (heal over
-- time), ground (on a spot you pick), shield (damage shield), area (reaches more than one), single.
local TARGET = {}
function S.Kinds(id)
    if not TARGET.ground then
        TARGET.ground = GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_GROUND)
        TARGET.area = GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_AREA)
        TARGET.cone = GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_CONE)
    end
    local low = zo_strlower(Plain(GetAbilityDescription(id, nil, "player")))
    local heal = HasWord(low, SI_FURYSHEALERTOOLSET_MATCH_HEAL)
    local shield = HasWord(low, SI_FURYSHEALERTOOLSET_MATCH_SHIELD)
    if not heal and not shield then return nil end
    local k = { shield = shield }
    if heal then
        local dur = GetAbilityDuration(id, nil, "player") or 0
        if dur <= 0 then dur = (ENGLISH and (Seconds(low, "over (%d+%.?%d*) second") or 0)) or AnySeconds(low) or 0 end
        local overTime
        if ENGLISH then
            overTime = string.find(low, " over %d") or string.find(low, "every %d")
        else
            overTime = HasWord(low, SI_FURYSHEALERTOOLSET_MATCH_OVER_TIME)
        end
        k.hot = dur > 0 and overTime and not GetAbilityCastInfo(id, nil, "player") and true or false
        k.burst = not k.hot
        local target = GetAbilityTargetDescription(id, nil, "player") or ""
        k.ground = target == TARGET.ground
        k.area = k.ground or target == TARGET.area or target == TARGET.cone or (GetAbilityRadius(id, nil, "player") or 0) > 0
            or ReachesGroup(low)
        k.single = not k.area
    end
    return k
end

------------------------------------------------------------------------------
-- Worn sets (pieces counted over both bars, perfected and normal together), as Tank Toolset does.
------------------------------------------------------------------------------
local WORN_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local FRONT = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BACK = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

local function ReadSets(sk)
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
                    local name = setName
                    if perfected then name = GetItemSetName(base) end
                    f = { link = link, bonuses = numBonuses, name = zo_strformat("<<1>>", name), id = key,
                          n = { body = 0, front = 0, back = 0 }, p = { body = 0, front = 0, back = 0 } }
                    found[key] = f
                    order[#order + 1] = f
                end
                local weight = GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1
                local part = FRONT[slot] and "front" or BACK[slot] and "back" or "body"
                f.n[part] = f.n[part] + weight
                if perfected then f.p[part] = f.p[part] + weight end
            end
        end
    end
    for _, f in ipairs(order) do
        sk.setNames[f.name] = true
        sk.worn[f.name] = f.n.body + math.max(f.n.front, f.n.back)
        sk.wornById[f.id] = sk.worn[f.name]
        local all = f.n.body + math.max(f.n.front, f.n.back)
        local perf = f.p.body + math.max(f.p.front, f.p.back)
        local least = f.n.body + math.min(f.n.front, f.n.back)
        for index = 1, f.bonuses do
            local need, text, perfectedBonus = GetItemLinkSetBonusInfo(f.link, true, index)
            -- Setup check: a bonus you reach on one bar only (the weapons make the difference).
            if need and not perfectedBonus and need > least and need <= all and not f.oneBar then
                f.oneBar = true
                sk.oneBarSets[#sk.oneBarSets + 1] = { name = f.name, bar = f.n.front > f.n.back and "front" or "back" }
            end
            if text and (perfectedBonus and perf or all) >= need then
                text = Plain(text)
                local low = zo_strlower(text)
                -- The "for N seconds, once every M seconds" limit is read from English text only.
                local cd = ENGLISH and tonumber(string.match(low, "once every (%d+%.?%d*) second"))
                local dur = ENGLISH and tonumber(string.match(low, "for (%d+%.?%d*) second"))
                local limit = (cd and dur and dur < cd) and { dur = dur, cd = cd } or nil
                -- Set timers: a bonus with a cooldown (other clients: any bonus that names seconds).
                if not f.timed and (cd or (not ENGLISH and AnySeconds(low))) then
                    f.timed = true
                    sk.timedSets[#sk.timedSets + 1] = { name = f.name, cd = cd }
                end
                if limit then sk.limits[f.name] = limit end
                if ReachesGroup(low) then
                    NewRow(sk, f.name, f.name, "set", 0, nil)
                    EachEffect(text, function(effect, isDebuff)
                        NewRow(sk, effect, effect, isDebuff and "debuff" or "buff", 0, nil)
                        if limit then sk.limits[effect] = limit end
                    end)
                end
            end
        end
    end
end

-- Everything your bars and gear give right now.
function S.Scan()
    local sk = { rows = {}, byKey = {}, byAbility = {}, setNames = {}, worn = {}, wornById = {}, limits = {}, oneBarSets = {}, timedSets = {}, hasCleanse = false }
    for _, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do
            local id = S.SlotAbility(slot, bar)
            if id and id > 0 then
                ReadSkill(sk, id)
                if slot == LibFury.ULT_SLOT and HORNS[id] then sk.horn = { id = id, bar = bar } end
            end
        end
    end
    ReadPassives(sk)
    ReadSets(sk)
    return sk
end

-- 2026.12.21.06 (profiler: Alerts and Resources each ran the full 7 ms Scan every 10 s):
-- one shared copy for read-only users, read again only when bars, worn gear or skill points
-- changed. Fight start still takes its own fresh Scan (S.Cast writes to it).
local cache, cacheSig = nil, nil
local sigParts = {}
function S.Cached()
    local n = 0
    for _, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do
            n = n + 1; sigParts[n] = GetSlotBoundId(slot, bar)
        end
    end
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        n = n + 1; sigParts[n] = GetItemId(BAG_WORN, slot)
    end
    n = n + 1; sigParts[n] = GetAvailableSkillPoints()
    for i = #sigParts, n + 1, -1 do sigParts[i] = nil end
    local sig = table.concat(sigParts, ",")
    if not cache or sig ~= cacheSig then cache, cacheSig = S.Scan(), sig end
    return cache
end

-- Wears at least `pieces` of the set `name`.
function S.Wears(sk, name, pieces)
    return (sk.worn[name] or 0) >= pieces
end

-- Wears at least `pieces` of the set with id `setId` (perfected pieces count too).
function S.WearsSet(sk, setId, pieces)
    return (sk.wornById[setId] or 0) >= pieces
end

-- A set's name in the client's language.
HT.SET_SPELL_POWER_CURE = 185
HT.SET_MALIGALIG = 619
function HT.SetName(setId)
    return zo_strformat("<<1>>", GetItemSetName(setId))
end

-- Your cast of ability `id`. Returns true when it was an early recast: a heal over time or buff
-- of yours that still had more than a third of its time left.
function S.Cast(sk, id, now)
    local list = sk and sk.byAbility[id]
    if not list then return false end
    local early = false
    for _, row in ipairs(list) do
        if row.dur > 0 then
            if (row.kind == "hot" or row.kind == "buff") and row.untilMs - now > row.dur / 3 then early = true end
            row.untilMs = now + row.dur
        end
    end
    return early
end

-- Your effects on a unit: name -> ends (game seconds).
local function Mine(tag, into)
    for _, e in ipairs(LibFury.Fight.Buffs(tag)) do
        if e.byMe then into[e.name] = e.ending end
    end
end

-- Which rows are up now: row key -> true. Also adds rows for a worn set's own effect on the boss.
function S.Up(sk, now, target)
    local seen = {}
    Mine("player", seen)
    if target then Mine(target, seen) end
    for name in pairs(seen) do
        if sk.setNames[zo_strformat("<<1>>", name)] and not sk.byKey[name] then NewRow(sk, name, name, "set", 0, nil) end
    end
    local up = {}
    for _, row in ipairs(sk.rows) do
        if row.untilMs > now or (row.kind ~= "synergy" and seen[row.name]) then up[row.key] = true end
    end
    return up, seen
end

-- /fheal skills: what the addon read from your bars and gear.
function HT.PrintSkills()
    local sk = S.Scan()
    HT.Msg(GetString(SI_FURYSHEALERTOOLSET_SKILLS_READ))
    for _, row in ipairs(sk.rows) do
        local limit = sk.limits[row.name]
        HT.Msg(string.format("%s: %s (%s s)%s", row.kind, row.name, tostring(zo_round(row.dur / 100) / 10),
            limit and string.format(" [%s/%s]", limit.dur, limit.cd) or ""))
    end
    HT.Msg(sk.hasCleanse and GetString(SI_FURYSHEALERTOOLSET_SKILLS_CLEANSE_YES) or GetString(SI_FURYSHEALERTOOLSET_SKILLS_CLEANSE_NO))
end
