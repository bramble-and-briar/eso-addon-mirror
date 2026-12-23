-- Fury's Armory Toolset: ESO-Hub import and export (2026.12.16.01, Albert's "ok do it" on the mockup).
--   An ESO-Hub build string is fields joined by ";":
--     1 class id; 2 race id(s); 3 role; 4 attributes STAMINA:MAGICKA:HEALTH; 5 curse; 6 mundus
--     (the boon's ability id); 7 class skill line ids; 8 front bar and 9 back bar (6 ability ids
--     each, 0 = empty, a scribed skill is abilityId:script:script:script); 10 passives (ability
--     ids); 11 the 12 slotted champion stars (4 per tree, 0 = empty); 12 champion points
--     (starId:points); 13 gear (equipSlot:armorOrWeaponType:setId:traitId:enchant; a poison is
--     slot:itemId); 14 food; 15 potions.
--   ESO-Hub names a piece of gear by its description, not an item. An imported variation keeps
--   those descriptions (snap.hubGear) and picks matching pieces of yours each time it loads.
--   Our own code; the format was learned from Caro's Skill Point Saver and Combat Metrics
--   (credited on the ESOUI page).
local A = FurysArmory

local function Clean(text) return zo_strformat("<<1>>", text or "") end
local function Split(text, sep)
    local out = {}
    for part in (text .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = part end
    return out
end
local function Num(text) return tonumber(zo_strtrim(text or "")) end

local HUB_SLOTS = {}
for _, e in ipairs(A.GEAR) do HUB_SLOTS[e] = true end

------------------------------------------------------------------------------
-- Mundus: a stone's name to the boon's ability id and back, read from the game
------------------------------------------------------------------------------
local STONES = {
    MUNDUS_STONE_APPRENTICE, MUNDUS_STONE_ATRONACH, MUNDUS_STONE_LADY, MUNDUS_STONE_LORD, MUNDUS_STONE_LOVER,
    MUNDUS_STONE_MAGE, MUNDUS_STONE_RITUAL, MUNDUS_STONE_SERPENT, MUNDUS_STONE_SHADOW, MUNDUS_STONE_STEED,
    MUNDUS_STONE_THIEF, MUNDUS_STONE_TOWER, MUNDUS_STONE_WARRIOR,
}

-- The stone whose name is in an ability's name ("Boon: The Lady" -> "The Lady"), or nil.
local function StoneOf(abilityName)
    local low = zo_strlower(Clean(abilityName))
    if low == "" then return nil end
    for _, stone in ipairs(STONES) do
        local name = A.StoneName(stone)
        if name ~= "" and zo_plainstrfind(low, zo_strlower(name)) then return name end
    end
end

local boonIds   -- [stone name] = ability id
local function BoonIds()
    if boonIds then return boonIds end
    boonIds = {}
    -- the boons you have on now first: their ids come straight from the game
    for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
        local name = GetUnitBuffInfo("player", index)
        local abilityId = select(11, GetUnitBuffInfo("player", index))
        local stone = StoneOf(name)
        if stone and abilityId ~= 0 then boonIds[stone] = abilityId end
    end
    -- the other boons sit in one small block of ability ids
    for id = 13900, 14000 do
        local stone = StoneOf(GetAbilityName(id))
        if stone and not boonIds[stone] then boonIds[stone] = id end
    end
    return boonIds
end

------------------------------------------------------------------------------
-- Skills: ability ids to (line, skill, morph) and back
------------------------------------------------------------------------------
local scribed   -- [crafted ability id] = { l, i }
local function ScribedSkill(craftedId)
    if not scribed then
        scribed = {}
        for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
            for _, line in typeData:SkillLineIterator() do
                for _, skill in line:SkillIterator() do
                    if skill:IsCraftedAbility() then
                        scribed[skill:GetCraftedAbilityId()] = { l = line:GetId(), i = skill:GetSkillIndex() }
                    end
                end
            end
        end
    end
    return scribed[craftedId]
end

-- Can a skill line be used: yours now, or a class line you can switch to (subclassing).
-- 2026.12.16.08 (AH8): asks A.LineTrained; the game's own switch check says no outside a respec.
local function LineUsable(lineId)
    return A.LineTrained(lineId)
end

-- One skill from the string. Returns entry { l, i, k, p }, or nil and why.
local function ReadSkill(text)
    local parts = Split(text, ":")
    local abilityId = Num(parts[1])
    if not abilityId or abilityId == 0 then return nil end
    -- 2026.12.21.28 (Albert's card: "Rank in the code"): a passive may say its rank as "id:rank"
    -- (e.g. 39248:1 = Continuous Attack at one point); a plain id stays the top rank
    local wantRank
    if #parts == 2 and GetAbilityCraftedAbilityId(abilityId) == 0 then
        wantRank = Num(parts[2])
    elseif #parts > 1 then
        -- a scribed skill: the skill itself, and the scripts ESO-Hub has on it
        local craftedId = GetAbilityCraftedAbilityId(abilityId)
        local where = craftedId and craftedId ~= 0 and ScribedSkill(craftedId)
        if not where then return nil, Clean(GetAbilityName(abilityId)), "unknown" end
        local ok = LineUsable(where.l)
        if not ok then return nil, Clean(GetAbilityName(abilityId)), "line" end
        local e = { l = where.l, i = where.i, k = 0 }
        e.scripts = (Num(parts[2]) or 0) .. ":" .. (Num(parts[3]) or 0) .. ":" .. (Num(parts[4]) or 0)
        local have = { GetCraftedAbilityActiveScriptIds(craftedId) }
        for n = 1, 3 do
            local want = Num(parts[n + 1])
            if want and want ~= 0 and want ~= have[n] then e.scriptsDiffer = true end
        end
        e.name = Clean(GetCraftedAbilityDisplayName(craftedId))
        return e
    end
    local skillType, lineIndex, skillIndex, morph, rank = GetSpecificSkillAbilityKeysByAbilityId(abilityId)
    local name = Clean(GetAbilityName(abilityId))
    if not skillType or skillType == SKILL_TYPE_NONE then return nil, name, "unknown" end
    -- racial passives: your own race's line holds the same skills
    if skillType == SKILL_TYPE_RACIAL then lineIndex = 1 end
    local lineId = GetSkillLineId(skillType, lineIndex)
    local ok, line = LineUsable(lineId)
    if not ok then
        if line and line.IsClassSkillLine and line:IsClassSkillLine() then return nil, name, "class" end
        return nil, name, "line"
    end
    local skill = A.SkillData(lineId, skillIndex)
    if not skill then return nil, name, "unknown" end
    if skill:IsPassive() then
        -- passives at their top rank (ESO-Hub keeps no rank)
        local top = zo_max(skill:GetNumRanks(), rank)
        if wantRank and wantRank >= 1 then top = zo_min(top, wantRank) end
        return { l = lineId, i = skillIndex, k = top, p = true, name = name }
    end
    return { l = lineId, i = skillIndex, k = morph, name = name }
end

-- A saved skill as ESO-Hub's ability id (the morph you saved; a scribed skill with its scripts).
local function SkillText(l, i, k, scripts)
    local skill = A.SkillData(l, i)
    if not skill then return "0" end
    if skill:IsCraftedAbility() then
        local craftedId = skill:GetCraftedAbilityId()
        -- 2026.12.16.06: the scripts the build saved; what you have now only for older saves
        local saved = scripts and scripts[l .. ":" .. i]
        if saved then return GetAbilityIdForCraftedAbilityId(craftedId) .. ":" .. saved end
        local s1, s2, s3 = GetCraftedAbilityActiveScriptIds(craftedId)
        return table.concat({ GetAbilityIdForCraftedAbilityId(craftedId), s1, s2, s3 }, ":")
    end
    local skillType, lineIndex = GetSkillLineIndicesFromSkillLineId(l)
    if not skillType then return "0" end
    if skill:IsPassive() then
        -- 2026.12.16.03 (Albert's side by side with Combat Metrics): the passive at its rank
        -- the rank kept between 1 and the passive's top rank (2026.12.16.04)
        local rank = zo_min(zo_max(1, k or 1), zo_max(1, skill:GetNumRanks()))
        return tostring(GetSpecificSkillAbilityInfo(skillType, lineIndex, i, MORPH_SLOT_BASE, rank))
    end
    return tostring(GetSpecificSkillAbilityInfo(skillType, lineIndex, i, k or MORPH_SLOT_BASE, 1))
end

------------------------------------------------------------------------------
-- Gear by description
------------------------------------------------------------------------------
local function TypeOf(link)
    if GetItemLinkItemType(link) == ITEMTYPE_WEAPON then return GetItemLinkWeaponType(link) end
    return GetItemLinkArmorType(link)
end

local function SetOf(link) return (select(6, GetItemLinkSetInfo(link, false))) end

-- Same enchant? ESO-Hub's own exports name a glyph, Combat Metrics an enchant id: only enchant
-- ids the game knows are compared, by kind (Crushing, Prismatic Defense...).
-- 2026.12.21.26 (Albert: "it did not say anything about the enchantments"): ESO-Hub's own strings
-- name the GLYPH's item id (26845 = Glyph of Crushing), which is no enchant id, so those were never
-- read. A number that is no enchant id is now read as a glyph: its enchant comes from the glyph's
-- item link (as Caro's Skill Point Saver does).
local GLYPH_LINK = "|H0:item:%d:369:50:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
local kindCache = {}
local function EnchantKind(id)
    if not id or id == 0 then return nil end
    if kindCache[id] ~= nil then return kindCache[id] or nil end
    -- a worn piece with Prismatic Regeneration: its enchant id answers no category either
    if id == 179 then
        kindCache[id] = ENCHANTMENT_SEARCH_CATEGORY_PRISMATIC_REGEN
        return kindCache[id]
    end
    local kind = GetEnchantSearchCategoryType(id)
    if not kind or kind == ENCHANTMENT_SEARCH_CATEGORY_NONE then
        local enchantId = GetItemLinkDefaultEnchantId(string.format(GLYPH_LINK, id))
        kind = ENCHANTMENT_SEARCH_CATEGORY_NONE
        if enchantId ~= 0 then kind = GetEnchantSearchCategoryType(enchantId) end
        -- the Prismatic Regeneration glyph's enchant answers no category (Caro's finding)
        if enchantId == 179 then kind = ENCHANTMENT_SEARCH_CATEGORY_PRISMATIC_REGEN end
    end
    if not kind or kind == ENCHANTMENT_SEARCH_CATEGORY_NONE then
        kindCache[id] = false
        return nil
    end
    kindCache[id] = kind
    return kind
end

A.EnchantKind = EnchantKind   -- 2026.12.21.10: the transmute window compares enchants the same way

-- The description of a piece you have, the way ESO-Hub writes it.
function A.HubPiece(e, link)
    local trait = GetItemLinkTraitInfo(link)
    return { e = e, t = TypeOf(link), set = SetOf(link), tr = trait, en = GetItemLinkFinalEnchantId(link) }
end

-- A description's parts: set, weight or weapon, trait, enchant ("" where it names none).
-- 2026.12.21.01: one helper for the side panel text and the Missing gear list.
function A.HubPieceParts(d)
    local set = d.set ~= 0 and Clean(GetItemSetName(d.set)) or GetString(SI_FURYSARMORY_NO_SET)
    local typeName = ""
    if d.e == EQUIP_SLOT_MAIN_HAND or d.e == EQUIP_SLOT_OFF_HAND or d.e == EQUIP_SLOT_BACKUP_MAIN or d.e == EQUIP_SLOT_BACKUP_OFF then
        if d.t ~= 0 then typeName = Clean(GetString("SI_WEAPONTYPE", d.t)) end
    elseif d.t ~= 0 then
        typeName = zo_strlower(Clean(GetString("SI_ARMORTYPE", d.t)))
    end
    local trait = d.tr ~= 0 and Clean(GetString("SI_ITEMTRAITTYPE", d.tr)) or ""
    local kind = EnchantKind(d.en)
    local enchant = kind and Clean(GetString("SI_ENCHANTMENTSEARCHCATEGORYTYPE", kind)) or ""
    return set, typeName, trait, enchant
end

-- "Pearlescent Ward, heavy, Sturdy, Prismatic Defense"
function A.HubPieceText(d)
    local parts = {}
    for _, part in ipairs({ A.HubPieceParts(d) }) do
        if part ~= "" then parts[#parts + 1] = part end
    end
    return table.concat(parts, ", ")
end

-- How far a piece of yours is from a description: nil = no match (other slot or set), else the
-- list of what differs (empty = exact).
local function Differs(d, link)
    if not A.PieceFits(link, d.e) then return nil end
    local set = SetOf(link)
    if set ~= d.set then
        -- the perfected and plain versions of a set are close matches
        if d.set == 0 or set == 0 then return nil end
        local a, b = GetItemSetUnperfectedSetId(set), GetItemSetUnperfectedSetId(d.set)
        if (a > 0 and a or set) ~= (b > 0 and b or d.set) then return nil end
    end
    -- 2026.12.21.05 (Albert: yes): another weapon type is no match (an Ice Staff stood in for a
    -- Lightning Staff); it shows as missing in the Missing gear list instead
    local isWeapon = GetItemLinkItemType(link) == ITEMTYPE_WEAPON
    if isWeapon and d.t ~= 0 and TypeOf(link) ~= d.t then return nil end
    local why = {}
    if set ~= d.set then why[#why + 1] = GetString(SI_FURYSARMORY_PERFECTED_OR_NOT) end
    -- 2026.12.21.07 (Albert: "the close matches need to tell me what trait is different and what is
    -- called for"): "has Divines, wants Arcane", the same for weight and enchant
    local function HasWants(has, wants) why[#why + 1] = zo_strformat(GetString(SI_FURYSARMORY_DIFF_HAS_WANTS), has, wants) end
    if d.t ~= 0 and TypeOf(link) ~= d.t then
        HasWants(zo_strlower(Clean(GetString("SI_ARMORTYPE", TypeOf(link)))), zo_strlower(Clean(GetString("SI_ARMORTYPE", d.t))))
    end
    local trait = GetItemLinkTraitInfo(link)
    if d.tr ~= 0 and trait ~= d.tr then
        HasWants(trait ~= ITEM_TRAIT_TYPE_NONE and Clean(GetString("SI_ITEMTRAITTYPE", trait)) or GetString(SI_FURYSARMORY_NONE), Clean(GetString("SI_ITEMTRAITTYPE", d.tr)))
    end
    local want = EnchantKind(d.en)
    local has = EnchantKind(GetItemLinkFinalEnchantId(link))
    if want and has ~= want then
        HasWants(has and Clean(GetString("SI_ENCHANTMENTSEARCHCATEGORYTYPE", has)) or GetString(SI_FURYSARMORY_NONE), Clean(GetString("SI_ENCHANTMENTSEARCHCATEGORYTYPE", want)))
    end
    return why
end

local function Better(a, b)
    if #a.why ~= #b.why then return #a.why < #b.why end
    if a.q ~= b.q then return a.q > b.q end
    if a.cp ~= b.cp then return a.cp > b.cp end
    if a.lvl ~= b.lvl then return a.lvl > b.lvl end
    return a.here and not b.here
end

-- Picks a piece of yours for every described slot: an exact match first (best quality and level),
-- else a close one (same set and slot). Returns the gear list for a load ({ e, u, link } each) and
-- one row per description { d, item, why, where }.
-- noNear (2026.12.21.06): exact matches only (the variation's Near matches choice).
function A.HubMatch(hubGear, items, noNear)
    items = items or A.OwnedItems()
    local pool = {}
    for _, e in ipairs(A.GEAR) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then
            pool[#pool + 1] = { bag = BAG_WORN, slot = e, link = link, u = Id64ToString(GetItemUniqueId(BAG_WORN, e)), where = GetString(SI_FURYSARMORY_WHERE_WORN) }
        end
    end
    for _, it in ipairs(items) do
        if GetItemLinkEquipType(it.link) ~= EQUIP_TYPE_INVALID then pool[#pool + 1] = it end
    end
    local rows, gear = {}, {}
    -- exact matches first for every slot, then close ones, so a close pick never takes the
    -- piece another slot matches exactly
    local function Pass(exactOnly)
        for n, d in ipairs(hubGear or {}) do
            local row = rows[n] or { d = d }
            rows[n] = row
            if not row.item then
                local best
                for _, it in ipairs(pool) do
                    if not it.taken then
                        local why = Differs(d, it.link)
                        if why and (#why == 0 or not exactOnly) then
                            local c = { it = it, why = why, q = GetItemLinkFunctionalQuality(it.link),
                                        cp = GetItemLinkRequiredChampionPoints(it.link), lvl = GetItemLinkRequiredLevel(it.link),
                                        here = it.bag == BAG_WORN and it.slot == d.e }
                            if not best or Better(c, best) then best = c end
                        end
                    end
                end
                if best then
                    best.it.taken = true
                    row.item, row.why, row.where = best.it, best.why, best.it.where or GetString(SI_FURYSARMORY_BAG_2)
                end
            end
        end
    end
    Pass(true)
    if not noNear then Pass(false) end
    for _, row in ipairs(rows) do
        if row.item then gear[#gear + 1] = { e = row.d.e, u = row.item.u, link = row.item.link } end
    end
    return gear, rows
end

-- Before a load (or its checklist): an imported variation picks its pieces again from what you
-- have now. Returns the close matches and missing slots as one note (or nil).
function A.HubResolve(snap)
    if not snap or not snap.hubGear then return nil end
    local gear, rows = A.HubMatch(snap.hubGear, nil, snap.noNear)
    snap.gear = gear
    local close, missing = {}, {}
    for _, row in ipairs(rows) do
        local slot = A.SlotName(row.d.e)
        if not row.item then
            missing[#missing + 1] = slot
        elseif #row.why > 0 then
            close[#close + 1] = slot .. " (" .. table.concat(row.why, "; ") .. ")"
        end
    end
    local notes = {}
    if #close > 0 then notes[#notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_CLOSE_MATCHES_USED_2), table.concat(close, "; ")) end
    if #missing > 0 then notes[#notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_NO_PIECE_FOUND_FOR_LEFT_AS_IT), table.concat(missing, ", ")) end
    return #notes > 0 and table.concat(notes, " ") or nil
end

-- 2026.12.21.01 (Albert: "with any not found gear I want a list of what's missing in detail so I
-- can go make it"): every piece a variation still needs, described in full.
--   rows = { e, d (description), q (quality or nil), note }; missing = how many are not found at
--   all (the others are close matches in use: another trait, weapon or enchant).
function A.GearToMake(snap)
    local rows, missing = {}, 0
    if not snap then return rows, 0 end
    if snap.hubGear then
        local _, hubRows = A.HubMatch(snap.hubGear, nil, snap.noNear)
        for _, row in ipairs(hubRows) do
            if not row.item then
                missing = missing + 1
                rows[#rows + 1] = { e = row.d.e, d = row.d, missing = true }
            elseif #row.why > 0 then
                rows[#rows + 1] = { e = row.d.e, d = row.d, note = zo_strformat(GetString(SI_FURYSARMORY_GEAR_LIST_CLOSE), table.concat(row.why, "; "), Clean(GetItemLinkName(row.item.link))) }
            end
        end
    else
        for _, p in ipairs(A.GearPlan(snap)) do
            if p.src == "missing" and p.g.link then
                missing = missing + 1
                rows[#rows + 1] = { e = p.g.e, d = A.HubPiece(p.g.e, p.g.link), q = GetItemLinkFunctionalQuality(p.g.link), missing = true }
            end
        end
    end
    -- 2026.12.21.17: a missing piece says how to get it (craft, reconstruct, or why not)
    for _, r in ipairs(rows) do
        if r.missing then
            local how, station = A.GearHow(r.d)
            r.station = station
            r.note = how ~= "" and zo_strformat(GetString(SI_FURYSARMORY_GEAR_LIST_NOT_FOUND_HOW), how) or GetString(SI_FURYSARMORY_GEAR_LIST_NOT_FOUND)
        end
    end
    return rows, missing
end

-- The list as text: a header line, then one line per piece, TABS between the columns (pastes into
-- a spreadsheet); the copy window shows " · " in their place.
function A.GearToMakeText(rows)
    local lines = { GetString(SI_FURYSARMORY_GEAR_LIST_HEAD) }
    for _, r in ipairs(rows) do
        local set, typeName, trait, enchant = A.HubPieceParts(r.d)
        local quality = r.q and Clean(GetString("SI_ITEMQUALITY", r.q)) or ""
        lines[#lines + 1] = table.concat({ A.SlotName(r.e), set, typeName, trait, enchant, quality, r.note }, "\t")
    end
    return table.concat(lines, "\n")
end

------------------------------------------------------------------------------
-- Reading a string
------------------------------------------------------------------------------
-- Takes the string out of whatever was pasted: a full eso-hub.com link or the bare string.
local function Bare(text)
    text = zo_strtrim(text or "")
    local after = text:match("addondata=(.*)$")
    if after then text = after end
    text = text:gsub("%%3[Bb]", ";"):gsub("%%3[Aa]", ":"):gsub("%%2[Cc]", ",")
    return zo_strtrim(text)
end

-- Reads a pasted ESO-Hub string. Returns the build, or nil and why.
--   build = { snap (the new variation), class, race, role, skipped = { names }, scriptsDiffer,
--             barNames = { [cat] = names }, need (champion points), hubMundus }
function A.HubRead(text)
    local f = Split(Bare(text), ";")
    if #f < 14 or not Num(f[1]) or not (f[4] or ""):find(":") then
        return nil, GetString(SI_FURYSARMORY_THAT_ISN_T_AN_ESO_HUB)
    end
    local live = A.Capture()
    local b = { class = Num(f[1]) or 0, race = Num(Split(f[2], ",")[1]) or 0, role = Num(f[3]), skipped = {}, barNames = {}, lineSkips = 0 }
    -- 2026.12.16.01 EH3: the new variation goes on the base you are on now
    local s = { at = os.time(), curse = live.curse, mundus = live.mundus, skills = {}, lines = {}, bars = {}, attr = {}, gear = {}, cp = {},
                hub = true, cpFill = true }
    if b.role and b.role ~= LFG_ROLE_INVALID and GetString("SI_LFGROLE", b.role) ~= "" then s.role = b.role end
    -- attributes: stamina, magicka, health there; health, magicka, stamina here
    local at = Split(f[4], ":")
    s.attr = { Num(at[3]) or 0, Num(at[2]) or 0, Num(at[1]) or 0 }
    -- mundus: the boon's ability id(s)
    local stones = {}
    for _, id in ipairs(Split(f[6] or "", ",")) do
        local n = Num(id)
        if n and n ~= 0 then stones[#stones + 1] = StoneOf(GetAbilityName(n)) or Clean(GetAbilityName(n)) end
    end
    table.sort(stones)
    if #stones > 0 then
        s.hubMundus = stones
        -- 2026.12.21.03 (Albert: "it is listed under clean lady even though it should have the
        -- ritual"): the base is your curse with the build's mundus, so the import and the load
        -- checklist name the same stone
        s.mundus = {}
        for i, stone in ipairs(stones) do s.mundus[i] = stone end
    end
    -- class lines
    for _, id in ipairs(Split(f[7] or "", ",")) do
        local n = Num(id)
        if n and n ~= 0 then
            if LineUsable(n) then
                s.lines[#s.lines + 1] = n
            else
                b.skipped[#b.skipped + 1] = zo_strformat(GetString(SI_FURYSARMORY_SKILL_LINE_2), tostring(Clean(GetSkillLineNameById(n))))
            end
        end
    end
    table.sort(s.lines)
    -- skills: both bars, then passives; each skill once
    local seen = {}
    local function Keep(e)
        local key = e.l .. ":" .. e.i
        if seen[key] then return end
        seen[key] = true
        s.skills[#s.skills + 1] = { l = e.l, i = e.i, k = e.k, p = e.p }
        if e.scripts then s.scripts = s.scripts or {} s.scripts[key] = e.scripts end
    end
    local function Skip(name, why)
        if name and name ~= "" then
            local tail = why == "class" and (GetString(SI_FURYSARMORY_CLASS_SKILL_YOU_CAN_T_USE)) or why == "line" and (GetString(SI_FURYSARMORY_SKILL_LINE_NOT_UNLOCKED)) or GetString(SI_FURYSARMORY_NOT_FOUND_2)
            b.skipped[#b.skipped + 1] = name .. tail
        end
    end
    for n, cat in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local bar, names = {}, {}
        local entries = Split(f[7 + n] or "", ",")
        for k = 1, A.LAST_SLOT - A.FIRST_SLOT + 1 do
            local slot = A.FIRST_SLOT + k - 1
            local e, name, why = ReadSkill(entries[k] or "0")
            if e then
                Keep(e)
                if e.scriptsDiffer then b.scriptsDiffer = (b.scriptsDiffer or 0) + 1 end
                bar[#bar + 1] = { s = slot, l = e.l, i = e.i, n = e.name }
                names[#names + 1] = e.name
            else
                Skip(name, why)
                bar[#bar + 1] = { s = slot }
            end
        end
        s.bars[cat] = bar
        b.barNames[cat] = names
    end
    for _, text in ipairs(Split(f[10] or "", ",")) do
        if Num(Split(text, ":")[1]) then
            local e, name, why = ReadSkill(text)
            if e then Keep(e) else Skip(name, why) end
        end
    end
    -- champion: the 12 slotted stars, each in a slot of its own tree, then the points in order
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    local slotted = Split(f[11] or "", ",")
    local free, wanted = {}, {}
    for slot = first, last do
        s.cp[#s.cp + 1] = { s = slot, id = 0 }
        free[#free + 1] = slot
    end
    local function Place(id, slot)
        for n, c in ipairs(s.cp) do
            if c.s == slot then c.id = id end
        end
        for n, f2 in ipairs(free) do
            if f2 == slot then table.remove(free, n) break end
        end
    end
    for n, text in ipairs(slotted) do
        local id = Num(text)
        if id and id ~= 0 and CanChampionSkillTypeBeSlotted(GetChampionSkillType(id)) then wanted[#wanted + 1] = { id = id, slot = first + n - 1 } end
    end
    local function TreeOfSlot(slot) return GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION) end
    local later = {}
    for _, w in ipairs(wanted) do
        if w.slot <= last and TreeOfSlot(w.slot) == A.StarTree(w.id) then Place(w.id, w.slot) else later[#later + 1] = w end
    end
    for _, w in ipairs(later) do
        for _, slot in ipairs(free) do
            if TreeOfSlot(slot) == A.StarTree(w.id) then Place(w.id, slot) break end
        end
    end
    b.slotted = #wanted
    s.cpSpent, b.need = {}, 0
    for _, text in ipairs(Split(f[12] or "", ",")) do
        local parts = Split(text, ":")
        local id, p = Num(parts[1]), Num(parts[2])
        if id and id ~= 0 and p and p > 0 and A.StarTree(id) then
            s.cpSpent[#s.cpSpent + 1] = { id = id, p = zo_min(p, GetChampionSkillMaxPoints(id)) }
            b.need = b.need + p
        end
    end
    -- gear, by description (poisons left out: Armory doesn't keep them)
    s.hubGear = {}
    for _, text in ipairs(Split(f[13] or "", ",")) do
        local parts = Split(text, ":")
        local e = Num(parts[1])
        if e and HUB_SLOTS[e] and #parts >= 4 then
            s.hubGear[#s.hubGear + 1] = { e = e, t = Num(parts[2]) or 0, set = Num(parts[3]) or 0, tr = Num(parts[4]) or 0, en = Num(parts[5]) or 0 }
        end
    end
    b.snap = s
    return b
end

-- A name for an imported build: "ESO-Hub Dragonknight Tank", made unique.
function A.HubName(b)
    local parts = { "ESO-Hub" }
    local class = b.class ~= 0 and Clean(GetClassName(GetUnitGender("player"), b.class)) or ""
    if class ~= "" then parts[#parts + 1] = class end
    if b.snap.role then parts[#parts + 1] = A.RoleName(b.snap.role) end
    local base = table.concat(parts, " ")
    local name, n = base, 1
    local vars = A.Char().vars
    local function Taken(x)
        for _, var in pairs(vars) do if zo_strlower(var.name) == zo_strlower(x) then return true end end
        return false
    end
    while Taken(name) do
        n = n + 1
        name = base .. " " .. n
    end
    return name
end

-- EH10: every import makes a new variation.
function A.HubSave(b, name, example)
    local c = A.Char()
    local id = c.nextId
    c.nextId = id + 1
    c.vars[id] = { name = name, snap = b.snap, at = os.time(), hub = true, keep = "bag",   -- 2026.12.18.15
                   example = example or nil }   -- 2026.12.21.38: from the example builds (not kept up to date)
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SAVED_FROM_ESO_HUB_NOTHING_ON_YOUR), tostring(name)))
    A.RefreshWindow()
    return id
end

------------------------------------------------------------------------------
-- Writing a string (export)
------------------------------------------------------------------------------
function A.HubString(var)
    local s = var.snap
    local morph = {}
    for _, e in ipairs(A.Skills(s)) do morph[e.l .. ":" .. e.i] = e.k end
    local f = {}
    f[1] = GetUnitClassId("player")
    f[2] = GetUnitRaceId("player")
    f[3] = s.role or GetSelectedLFGRole()
    local at = s.attr or {}
    f[4] = table.concat({ at[3] or 0, at[2] or 0, at[1] or 0 }, ":")
    f[5] = s.curse or 0   -- 2026.12.16.03: the curse, as Combat Metrics sends it
    local boons, ids = BoonIds(), {}
    for _, stone in ipairs(s.hubMundus or s.mundus or {}) do
        if boons[stone] then ids[#ids + 1] = boons[stone] end
    end
    f[6] = #ids > 0 and table.concat(ids, ",") or "0"
    local lines = {}
    if s.partial then
        local seen = {}
        for _, e in ipairs(A.Skills(s)) do
            local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(e.l)
            if line and line:IsClassSkillLine() and not (line.IsClassMastery and line:IsClassMastery()) and not seen[e.l] then seen[e.l] = true lines[#lines + 1] = e.l end
        end
    else
        -- the three class lines only, not the Class Mastery line (2026.12.16.03, as Combat Metrics)
        for _, id in ipairs(s.lines or {}) do
            local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
            if not (line and line.IsClassMastery and line:IsClassMastery()) then lines[#lines + 1] = id end
        end
    end
    f[7] = #lines > 0 and table.concat(lines, ",") or "0"
    for n, cat in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local out, bySlot = {}, {}
        for _, e in ipairs((s.bars or {})[cat] or {}) do bySlot[e.s] = e end
        for slot = A.FIRST_SLOT, A.LAST_SLOT do
            local e = bySlot[slot]
            out[#out + 1] = (e and e.l) and SkillText(e.l, e.i, morph[e.l .. ":" .. e.i], s.scripts) or "0"
        end
        f[7 + n] = table.concat(out, ",")
    end
    local passives = {}
    for _, e in ipairs(A.Skills(s)) do
        -- crafting passives stay out, as in Combat Metrics' export
        local skillType = GetSkillLineIndicesFromSkillLineId(e.l)
        if e.p and skillType ~= SKILL_TYPE_TRADESKILL then
            local text = SkillText(e.l, e.i, e.k)
            -- 2026.12.21.28: below its top rank a passive says so ("id:rank"), so it comes back
            -- at the same rank; at its top rank it stays a plain id, as ESO-Hub writes it
            local skill = A.SkillData(e.l, e.i)
            if text ~= "0" and skill and (e.k or 1) < skill:GetNumRanks() then text = text .. ":" .. zo_max(1, e.k or 1) end
            if text ~= "0" then passives[#passives + 1] = text end
        end
    end
    f[10] = #passives > 0 and table.concat(passives, ",") or "0"
    -- 2026.12.16.03: the champion bar tree by tree in the game's tree order, 4 stars each (the
    -- order Combat Metrics sends), not in bar slot order
    local slotted = {}
    for d = 1, GetNumChampionDisciplines() do
        local tree = GetChampionDisciplineId(d)
        for _, c in ipairs(s.cp or {}) do
            if GetRequiredChampionDisciplineIdForSlot(c.s, HOTBAR_CATEGORY_CHAMPION) == tree then slotted[#slotted + 1] = c.id end
        end
    end
    f[11] = #slotted > 0 and table.concat(slotted, ",") or "0"
    local points = {}
    for _, e in ipairs(A.Spent(s) or {}) do points[#points + 1] = e.id .. ":" .. e.p end
    f[12] = #points > 0 and table.concat(points, ",") or "0"
    -- 2026.12.21.29: the enchant goes out as its GLYPH item id, the way ESO-Hub's own codes write
    -- it (was the enchant id, as Combat Metrics writes it; ESO-Hub and other readers want glyphs)
    local function Glyph(en)
        local glyph = A.GlyphFor(EnchantKind(en))
        return glyph or en or 0
    end
    local gear = {}
    if s.hubGear then
        for _, d in ipairs(s.hubGear) do gear[#gear + 1] = table.concat({ d.e, d.t, d.set, d.tr, Glyph(d.en) }, ":") end
    else
        for _, g in ipairs(s.gear or {}) do
            local d = A.HubPiece(g.e, g.link)
            gear[#gear + 1] = table.concat({ d.e, d.t, d.set, d.tr, Glyph(d.en) }, ":")
        end
    end
    f[13] = #gear > 0 and table.concat(gear, ",") or "0"
    f[14] = ""   -- food and potions: Armory doesn't keep them (empty, as Combat Metrics)
    f[15] = ""
    f[16] = ""
    for n = 1, 16 do f[n] = tostring(f[n]) end
    return table.concat(f, ";")
end

local LANGS = { en = true, de = true, fr = true, ru = true, es = true }
function A.HubLink(var)
    local lang = LibFury.LANG
    if not LANGS[lang] then lang = "en" end
    return string.format("https://eso-hub.com/%s/build-editor?addondata=%s", lang, A.HubString(var))
end

-- 2026.12.16.03 (Albert: the game's "open URL" question showed behind the window): the window
-- closes first, then the game asks
function A.HubOpen(var)
    if not var then return end
    local link = A.HubLink(var)
    A.CloseWindow()
    zo_callLater(function() RequestOpenUnsafeURL(link) end, 200)
end

-- 2026.12.16.03 (Albert: "it should only be the code"): the build string alone
function A.HubCopy(var)
    if not var then return end
    A.ShowCopyText(zo_strformat(GetString(SI_FURYSARMORY_FOR_ESO_HUB_2), tostring(var.name)),
        GetString(SI_FURYSARMORY_THE_BUILD_AS_ESO_HUB_S),
        A.HubString(var))
end

-- The top button's menu (EH1). Import stays on top; the two others name the picked variation.
function A.HubMenu(anchor, var)
    ClearMenu()
    AddMenuItem(GetString(SI_FURYSARMORY_IMPORT_A_BUILD_FROM_ESO_HUB_2), function() A.ShowHubImport() end)
    -- 2026.12.16.04 (Albert: "I assumed the one I was on was highlighted"): the picked variation,
    -- else the one you have on; with neither, a short note says what to do
    local name = var and var.name or GetString(SI_FURYSARMORY_A_VARIATION)
    local function Need() A.Msg(GetString(SI_FURYSARMORY_PICK_A_VARIATION_IN_THE_LIST)) end
    AddMenuItem(zo_strformat(GetString(SI_FURYSARMORY_COPY_AS_ESO_HUB_TEXT), tostring(name)), function() if var then A.HubCopy(var) else Need() end end)
    AddMenuItem(zo_strformat(GetString(SI_FURYSARMORY_OPEN_ON_ESO_HUB), tostring(name)), function() if var then A.HubOpen(var) else Need() end end)
    ShowMenu(anchor)
end
