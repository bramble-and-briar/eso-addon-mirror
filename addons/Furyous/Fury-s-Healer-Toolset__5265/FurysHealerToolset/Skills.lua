-- Fury's Healer Toolset - what your slotted skills and worn sets give
-- Read from the game's own skill and set text (English text for now), so no list of skills or
-- sets is kept here. From both bars:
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
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }

local function Plain(text)
    return (string.gsub(string.gsub(text or "", "|c%x%x%x%x%x%x", ""), "|r", ""))
end
S.Plain = Plain

local function ReachesGroup(low)
    return string.find(low, "group", 1, true) ~= nil or string.find(low, "allies", 1, true) ~= nil
        or string.find(low, " ally", 1, true) ~= nil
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
    row.fromSkill = true   -- a slotted skill gives it (a set's limit no longer applies)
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
    if dur <= 0 then dur = Seconds(low, "over (%d+%.?%d*) second") or Seconds(low, "for (%d+%.?%d*) second") or 0 end
    if string.find(low, "negative effect", 1, true) or string.find(low, "harmful effect", 1, true) then
        sk.hasCleanse = true
    end
    if string.find(low, "synergy", 1, true) then
        Link(sk, id, NewRow(sk, "syn:" .. name, name, "synergy", SYNERGY_MS, icon))
    end
    if string.find(low, "heal", 1, true) and dur > 0
        and (string.find(low, " over %d") or string.find(low, "every %d")) then
        Link(sk, id, NewRow(sk, "hot:" .. name, name, "hot", dur, icon))
    end
    local group = ReachesGroup(low)
    for _, pattern in ipairs({ "Major (%u%a+)", "Minor (%u%a+)" }) do
        for word in string.gmatch(text, pattern) do
            local effect = (string.sub(pattern, 1, 5)) .. " " .. word
            local isDebuff = DEBUFF_WORDS[word] == true
            if isDebuff or group then
                Link(sk, id, NewRow(sk, effect, effect, isDebuff and "debuff" or "buff", dur, icon))
            end
        end
    end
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
                    f = { link = link, bonuses = numBonuses, name = zo_strformat("<<1>>", name),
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
        local all = f.n.body + math.max(f.n.front, f.n.back)
        local perf = f.p.body + math.max(f.p.front, f.p.back)
        for index = 1, f.bonuses do
            local need, text, perfectedBonus = GetItemLinkSetBonusInfo(f.link, true, index)
            if text and (perfectedBonus and perf or all) >= need then
                text = Plain(text)
                local low = zo_strlower(text)
                local cd = tonumber(string.match(low, "once every (%d+%.?%d*) second"))
                local dur = tonumber(string.match(low, "for (%d+%.?%d*) second"))
                local limit = (cd and dur and dur < cd) and { dur = dur, cd = cd } or nil
                if limit then sk.limits[f.name] = limit end
                if ReachesGroup(low) then
                    NewRow(sk, f.name, f.name, "set", 0, nil)
                    for _, pattern in ipairs({ "Major (%u%a+)", "Minor (%u%a+)" }) do
                        for word in string.gmatch(text, pattern) do
                            local effect = (string.sub(pattern, 1, 5)) .. " " .. word
                            NewRow(sk, effect, effect, DEBUFF_WORDS[word] and "debuff" or "buff", 0, nil)
                            if limit then sk.limits[effect] = limit end
                        end
                    end
                end
            end
        end
    end
end

-- Everything your bars and gear give right now.
function S.Scan()
    local sk = { rows = {}, byKey = {}, byAbility = {}, setNames = {}, worn = {}, limits = {}, hasCleanse = false }
    for _, bar in ipairs(BARS) do
        for slot = 3, 8 do
            local id = S.SlotAbility(slot, bar)
            if id and id > 0 then
                ReadSkill(sk, id)
                if slot == 8 and HORNS[id] then sk.horn = { id = id, bar = bar } end
            end
        end
    end
    ReadSets(sk)
    return sk
end

-- Wears at least `pieces` of the set `name`.
function S.Wears(sk, name, pieces)
    return (sk.worn[name] or 0) >= pieces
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
    for index = 1, GetNumBuffs(tag) do
        local name, _, ends, _, _, _, _, _, _, _, _, _, byMe = GetUnitBuffInfo(tag, index)
        if byMe then into[zo_strformat(SI_ABILITY_NAME, name)] = ends end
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
    HT.Msg(GetString(FURYSHEALERTOOLSET_SKILLS_READ))
    for _, row in ipairs(sk.rows) do
        local limit = sk.limits[row.name]
        HT.Msg(string.format("%s: %s (%s s)%s", row.kind, row.name, tostring(zo_round(row.dur / 100) / 10),
            limit and string.format(" [%s/%s]", limit.dur, limit.cd) or ""))
    end
    HT.Msg(sk.hasCleanse and GetString(FURYSHEALERTOOLSET_SKILLS_CLEANSE_YES) or GetString(FURYSHEALERTOOLSET_SKILLS_CLEANSE_NO))
end
