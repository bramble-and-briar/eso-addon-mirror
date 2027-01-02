-- Fury's Armory Toolset: bases.
--   A base is a curse and mundus pair. Clean needs no armory slot (the Crown Store cure is free and
--   any mundus stone sets the mundus), so only Vampire and Werewolf bases take a slot.
--   - A.ArmoryBases(): what your armory slots hold now, read fresh each time.
--   - A.BaseHint(snap): where to get a variation's base.
local A = FurysArmory

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- Mundus stones are kept by the game's own number. Names differ per game language, and the name of the
-- boon you carry need not hold the name of its stone.
local FIRST_BOON, LAST_BOON = 13900, 14000   -- every boon's ability id sits in this block

-- The game's name of a mundus stone ("The Thief"), the same words the armory uses.
function A.StoneName(stone) return Clean(GetString("SI_MUNDUSSTONE", stone)) end

-- The stone a boon comes from, or nil.
function A.BoonStone(abilityId)
    local stone = GetAbilityMundusStoneType(abilityId)
    return stone ~= MUNDUS_STONE_INVALID and stone or nil
end

local boonIds   -- [stone] = the boon's ability id
function A.BoonIds()
    if boonIds then return boonIds end
    boonIds = {}
    for id = FIRST_BOON, LAST_BOON do
        local stone = A.BoonStone(id)
        if stone and not boonIds[stone] then boonIds[stone] = id end
    end
    return boonIds
end

-- Earlier versions saved a name: the stone's, or the boon's when no stone name was found in it.
local stoneByName
local function StoneByName(name)
    if not stoneByName then
        stoneByName = {}
        for stone, id in pairs(A.BoonIds()) do
            stoneByName[Clean(GetAbilityName(id))] = stone
            stoneByName[A.StoneName(stone)] = stone
        end
    end
    return stoneByName[name]
end

-- A name nothing is known about (saved in another game language) stays as it is.
local function StoneNumbers(list)
    for i, stone in ipairs(list or {}) do
        if type(stone) == "string" then list[i] = StoneByName(stone) or stone end
    end
end

-- Saved builds of earlier versions: names to numbers, once per store (a character or the shared builds).
function A.StonesToNumbers(store)
    if store.stoneNumbers then return end
    store.stoneNumbers = true
    local snaps = { store.undo and store.undo.snap }
    for _, var in pairs(store.vars or {}) do snaps[#snaps + 1] = var.snap end
    for _, snap in ipairs(snaps) do
        StoneNumbers(snap.mundus)
        StoneNumbers(snap.hubMundus)
    end
end

-- The mundus stones you have on now: one, or two with the Twice-Born Star.
function A.LiveMundus()
    local stones = {}
    for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
        stones[#stones + 1] = A.BoonStone((select(11, GetUnitBuffInfo("player", index))))
    end
    return stones
end

-- The mundus stones an armory slot holds.
function A.SlotMundus(b)
    local stones = {}
    for _, stone in ipairs({ GetArmoryBuildPrimaryMundusStone(b), GetArmoryBuildSecondaryMundusStone(b) }) do
        if stone ~= MUNDUS_STONE_INVALID then stones[#stones + 1] = stone end
    end
    return stones
end

-- The stones' names in a fixed order, so two lists compare by this text.
function A.MundusText(list)
    if not list or #list == 0 then return GetString(SI_FURYSARMORY_NO_MUNDUS) end
    local names = {}
    for i, stone in ipairs(list) do
        stone = type(stone) == "string" and StoneByName(stone) or stone
        names[i] = type(stone) == "number" and A.StoneName(stone) or stone
    end
    table.sort(names)
    return table.concat(names, " + ")
end

function A.ArmoryBases()
    local list = {}
    for b = 1, GetNumUnlockedArmoryBuilds() do
        local name = Clean(GetArmoryBuildName(b))
        list[#list + 1] = { slot = b, name = name ~= "" and name or (GetString(SI_FURYSARMORY_ARMORY) .. b),
            curse = GetArmoryBuildCurseType(b), mundus = A.SlotMundus(b) }
    end
    return list
end

local function FindInArmory(snap, armory)
    for _, base in ipairs(armory) do
        if A.SameBase(base, snap) then return base end
    end
end

-- The armory slots the Bases list shows for your variations' bases. Every other slot is room for a new
-- base.
function A.ProtectedSlots()
    local armory, out = A.ArmoryBases(), {}
    for _, var in pairs(A.Char().vars) do
        local base = var.snap and not var.snap.anyBase and FindInArmory(var.snap, armory)
        if base then out[base.slot] = true end
    end
    return out
end

-- Any base, Clean too, loads from the armory when a slot holds it. The Crown Store cure and mundus
-- stones are only for when there aren't enough armory slots.
function A.BaseHint(snap)
    local base = FindInArmory(snap, A.ArmoryBases())
    if base then
        return zo_strformat(GetString(SI_FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_FOR_IT), base.name, base.slot)
    end
    if snap.curse == CURSE_TYPE_NONE then
        return GetString(SI_FURYSARMORY_NOT_IN_YOUR_ARMORY_IF_YOU)
    end
    return GetString(SI_FURYSARMORY_NONE_OF_YOUR_ARMORY_BUILDS_HAS)
end

-- A few words on where to get a base, for the list's base headings.
function A.BaseShort(snap, armory)
    local base = FindInArmory(snap, armory or A.ArmoryBases())
    if base then return zo_strformat(GetString(SI_FURYSARMORY_ARMORY_SLOT), base.slot, base.name) end
    if snap.curse == CURSE_TYPE_NONE then return GetString(SI_FURYSARMORY_NOT_IN_YOUR_ARMORY_SPARE_SLOT) end
    return GetString(SI_FURYSARMORY_NOT_IN_YOUR_ARMORY_YET_SEE)
end

-- Champion stars per base
local starTree   -- star id -> its tree (discipline id), made once
local treeOrder = {}   -- tree -> its place in the game's own order

local function StarTree(id)
    return A.StarTree(id)
end

function A.StarTree(id)
    if not starTree then
        starTree = {}
        for d = 1, GetNumChampionDisciplines() do
            local tree = GetChampionDisciplineId(d)
            treeOrder[tree] = d
            for k = 1, GetNumChampionDisciplineSkills(d) do starTree[GetChampionSkillId(d, k)] = tree end
        end
    end
    return starTree[id]
end

-- Points a star needs before it can go on the bar (its first step), less what it has now.
local function StarCost(id)
    local need = 1
    if DoesChampionSkillHaveJumpPoints(id) then
        for _, p in ipairs({ GetChampionSkillJumpPoints(id) }) do
            if p > 0 then need = p break end
        end
    end
    return zo_max(0, need - GetNumPointsSpentOnChampionSkill(id))
end

-- A star's cost added to what its tree needs (a star with no tree adds nothing).
local function AddTreeNeed(trees, tree, cost)
    if not tree then return end
    local t = trees[tree]
    if not t then
        t = { need = 0, free = GetNumUnspentChampionPoints(tree), name = Clean(GetChampionDisciplineName(tree)) }
        trees[tree] = t
    end
    t.need = t.need + cost
end

-- The stars a list of snapshots put on the champion bar that you haven't bought.
-- Returns { stars = { {id, name, tree, cost} }, trees = { [tree] = { need, free, name } }, fits }
-- fits = every tree has enough unspent points to buy them now (free).
function A.StarsNeeded(snaps)
    local out = { stars = {}, trees = {}, fits = true }
    if not IsChampionSystemUnlocked() then return out end
    local seen = {}
    for _, snap in ipairs(snaps) do
        for _, c in ipairs(snap.cp or {}) do
            if c.id ~= 0 and not seen[c.id] and not A.OwnsStar(c.id) then
                seen[c.id] = true
                local tree, cost = StarTree(c.id), StarCost(c.id)
                out.stars[#out.stars + 1] = { id = c.id, name = Clean(GetChampionSkillName(c.id)), tree = tree, cost = cost }
                AddTreeNeed(out.trees, tree, cost)
            end
        end
    end
    table.sort(out.stars, function(a, b) return a.name < b.name end)
    for _, t in pairs(out.trees) do
        if t.need > t.free then out.fits = false end
    end
    return out
end

function A.StarNames(need)
    local names = {}
    for _, st in ipairs(need.stars) do names[#names + 1] = st.name end
    return table.concat(names, ", ")
end

-- Every base saved with no champion points spent. Loading it at the armory gives every point back
-- unspent (free), and a load spends them on what the variation needs (free). Only removing points
-- costs gold.
function A.ZeroBaseAdvice()
    return zo_strformat(GetString(SI_FURYSARMORY_SAVE_EVERY_BASE_AT_THE_ARMORY),
        LibFury.Num(GetChampionRespecCost()))
end

-- Skill points spent in an armory build. The game answered -2147483648 for one slot holding only a
-- Werewolf base; below zero counts as none.
function A.SlotSkillPoints(slot) return zo_max(0, GetArmoryBuildSkillsTotalSpentPoints(slot)) end

-- Champion points spent in an armory build, all trees.
function A.ArmoryCpSpent(slot)
    local total = 0
    for d = 1, GetNumChampionDisciplines() do
        total = total + GetArmoryBuildChampionSpentPointsByDiscipline(slot, GetChampionDisciplineId(d))
    end
    return total
end

-- What else an armory build holds, as short phrases ({} when only curse + mundus).
function A.ArmoryExtras(slot)
    local out = {}
    local skills = A.SlotSkillPoints(slot)
    if skills > 0 then
        out[#out + 1] = zo_strformat(GetString(SI_FURYSARMORY_SKILL_POINTS_4), tostring(skills))
    end
    local cp = A.ArmoryCpSpent(slot)
    if cp > 0 then out[#out + 1] = zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_POINTS_5), tostring(cp)) end
    local attrs = 0
    for _, a in ipairs(A.ATTRS) do attrs = attrs + GetArmoryBuildAttributeSpentPoints(slot, a) end
    if attrs > 0 then
        out[#out + 1] = zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTE_POINTS_2), tostring(attrs))
    end
    local gear = 0
    for _, e in ipairs(A.GEAR) do
        if GetArmoryBuildEquipSlotInfo(slot, e) ~= ARMORY_BUILD_EQUIP_SLOT_STATE_EMPTY then
            gear = gear + 1
        end
    end
    if gear > 0 then
        out[#out + 1] = gear == 1 and (GetString(SI_FURYSARMORY_N1_PIECE_OF_GEAR))
            or (zo_strformat(GetString(SI_FURYSARMORY_PIECES_OF_GEAR_2), tostring(gear)))
    end
    return out
end

-- One line for the checklist when a base holds more than curse and mundus, or nil.
function A.ArmoryExtrasText(slot)
    local extras = A.ArmoryExtras(slot.slot)
    if #extras == 0 then return nil end
    return zo_strformat(GetString(SI_FURYSARMORY_A_BASE_SHOULD_HOLD_ONLY_CURSE),
        slot.name, table.concat(extras, ", "))
end

-- What a saved skill costs, the way the game counts it (auto granted ranks free, morph one more, class
-- mastery apart).
local function EntryCost(e)
    local skill = A.SkillData(e.l, e.i)
    if not skill or skill:IsCraftedAbility() then return 0 end
    local line = skill:GetSkillLineData()
    if not line or line:IsClassMastery() then return 0 end
    local n
    if e.p then
        n = (e.k or 0) - (skill:IsAutoGrant() and 1 or 0)
    else
        n = (skill:IsAutoGrant() and 0 or 1) + (((e.k or 0) ~= MORPH_SLOT_BASE) and 1 or 0)
    end
    return zo_max(n, 0) * skill:GetSkillPointCostMultiplier()
end

-- Skill points: does the variation fit in all the points you have? { total, need, short }
function A.SkillFit(target)
    local total = GetAvailableSkillPoints()
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, line in typeData:SkillLineIterator() do
            if not line:IsClassMastery() then total = total + line:GetNumPointsAllocated() end
        end
    end
    local need = 0
    for _, e in ipairs(A.Skills(target)) do need = need + EntryCost(e) end
    return { total = total, need = need, short = zo_max(0, need - total) }
end

-- Every star the variation spent points on, tree by tree, against what you have unspent. stuck =
-- points on stars the variation doesn't use (or more than it uses); an armory load of a base saved
-- with no points spent gives them back for free.
function A.CpCheck(target)
    local out = { trees = {}, short = false, reset = false }
    if not IsChampionSystemUnlocked() then return out end
    local spent = A.Spent(target)
    if not spent or #spent == 0 then return out end
    local want, byTree, order = {}, {}, {}
    local function Tree(tree)
        if not byTree[tree] then
            byTree[tree] = { name = Clean(GetChampionDisciplineName(tree)), need = 0, full = 0, stuck = 0,
                free = GetNumUnspentChampionPoints(tree), total = GetNumUnspentChampionPoints(tree) + GetNumSpentChampionPoints(tree) }
            order[#order + 1] = tree
        end
        return byTree[tree]
    end
    for _, e in ipairs(spent) do want[e.id] = e.p end
    for id, p in pairs(want) do
        local tree = StarTree(id)
        if tree then
            local t = Tree(tree)
            t.need = t.need + zo_max(0, p - GetNumPointsSpentOnChampionSkill(id))
            t.full = t.full + p
        end
    end
    for d = 1, GetNumChampionDisciplines() do
        local tree = GetChampionDisciplineId(d)
        local skills = 0
        if byTree[tree] then skills = GetNumChampionDisciplineSkills(d) end
        for k = 1, skills do
            local id = GetChampionSkillId(d, k)
            local now = GetNumPointsSpentOnChampionSkill(id)
            if now > (want[id] or 0) then byTree[tree].stuck = byTree[tree].stuck + now - (want[id] or 0) end
        end
    end
    table.sort(order, function(a, b) return (treeOrder[a] or 99) < (treeOrder[b] or 99) end)
    for _, tree in ipairs(order) do
        local t = byTree[tree]
        if t.need > t.free then
            out.short = true
            t.reset = t.full <= t.total and t.stuck > 0
            if t.reset then out.reset = true end
            out.trees[#out.trees + 1] = t
        end
    end
    return out
end

-- The armory slot that holds a base (curse and mundus), or nil.
function A.ArmorySlotFor(snap)
    for _, b in ipairs(A.ArmoryBases()) do
        if b.curse == snap.curse and A.MundusText(b.mundus) == A.MundusText(snap.mundus) then return b end
    end
end

-- For a Clean base with no Clean slot, the armory slot with the same mundus. Loading it sets the
-- mundus; the free Crown Store cure then takes the curse off.
function A.ArmoryMundusSlotFor(snap)
    if snap.curse ~= CURSE_TYPE_NONE or #(snap.mundus or {}) == 0 then return nil end
    for _, b in ipairs(A.ArmoryBases()) do
        if A.MundusText(b.mundus) == A.MundusText(snap.mundus) then return b end
    end
end

-- One line on what buying them takes: free from unspent points, or a cost.
function A.StarsAdvice(need)
    if #need.stars == 0 then return nil end
    if need.fits then
        return GetString(SI_FURYSARMORY_BOUGHT_FOR_YOU_FROM_YOUR_UNSPENT) .. A.StarNames(need) .. "."
    end
    local short = {}
    for _, t in pairs(need.trees) do
        if t.need > t.free then
            short[#short + 1] = zo_strformat(GetString(SI_FURYSARMORY_NEEDS_ABOUT_FREE), t.name, t.need, t.free)
        end
    end
    table.sort(short)
    return zo_strformat(GetString(SI_FURYSARMORY_NOT_ENOUGH_UNSPENT_POINTS_FOR_YOUR),
        A.StarNames(need), table.concat(short, "; "), LibFury.Num(GetChampionRespecCost()))
end

local function SlotsForBases(armory, needed, order)
    -- which bases get a slot: the ones already in your armory, then Vampire and Werewolf, then Clean
    local total = GetNumUnlockedArmoryBuilds()
    local where, free = {}, total
    for _, key in ipairs(order) do
        local base = FindInArmory(needed[key].snap, armory)
        if base then where[key], free = base, free - 1 end
    end
    for pass = 1, 2 do
        for _, key in ipairs(order) do
            local clean = needed[key].snap.curse == CURSE_TYPE_NONE
            if not where[key] and ((pass == 1) ~= clean) and free > 0 then
                where[key], free = "add", free - 1
            end
        end
    end
    return total, where
end

-- The armory builds no variation's base needs, as words.
local function UnusedBases(armory, needed, order)
    local unused = {}
    for _, base in ipairs(armory) do
        local used = false
        for _, key in ipairs(order) do
            if A.SameBase(base, needed[key].snap) then used = true break end
        end
        if not used then
            unused[#unused + 1] = zo_strformat(GetString(SI_FURYSARMORY_SLOT_3), base.slot, base.name, A.BaseText(base))
        end
    end
    return unused
end

-- Bases as copy text: one block per base, lines "Part:<tab>Value", a blank line between bases.
function A.BasesCopyText()
    local armory = A.ArmoryBases()
    local needed, order = {}, {}
    for _, var in pairs(A.Char().vars) do
        local key = A.BaseText(var.snap)
        if not needed[key] then
            needed[key] = { snap = var.snap, names = {}, snaps = {} }
            order[#order + 1] = key
        end
        table.insert(needed[key].names, var.name)
        table.insert(needed[key].snaps, var.snap)
    end
    if #order == 0 then return GetString(SI_FURYSARMORY_NO_VARIATIONS_SAVED_YET) end
    table.sort(order)
    local total, where = SlotsForBases(armory, needed, order)
    local blocks, slots, curses = {}, 0, {}
    for _, key in ipairs(order) do
        local n = needed[key]
        table.sort(n.names)
        local rows = {}
        local function Add(part, value) rows[#rows + 1] = part .. ":\t" .. value end
        Add(GetString(SI_FURYSARMORY_BASE_3), key)
        Add(GetString(SI_FURYSARMORY_VARIATIONS_2), table.concat(n.names, ", "))
        if n.snap.curse ~= CURSE_TYPE_NONE then curses[n.snap.curse] = true end
        local w = where[key]
        if type(w) == "table" then
            slots = slots + 1
            Add(GetString(SI_ARMORY_TITLE), zo_strformat(GetString(SI_FURYSARMORY_SLOT_4), w.slot, w.name))
        elseif w == "add" then
            slots = slots + 1
            Add(GetString(SI_ARMORY_TITLE), GetString(SI_FURYSARMORY_ADD_IT_TO_YOUR_ARMORY_A))
        elseif n.snap.curse == CURSE_TYPE_NONE then
            Add(GetString(SI_ARMORY_TITLE), GetString(SI_FURYSARMORY_NO_SLOT_LEFT_FREE_CURE_AT))
        else
            Add(GetString(SI_ARMORY_TITLE), GetString(SI_FURYSARMORY_NO_SLOT_LEFT_FOR_IT))
        end
        -- Bases hold no champion points; each variation's stars are bought on load
        if type(w) == "table" then
            local spent = A.ArmoryCpSpent(w.slot)
            if spent > 0 then
                Add(GetString(SI_FURYSARMORY_CHAMPION_POINTS_4),
                    zo_strformat(GetString(SI_FURYSARMORY_SPENT_IN_THIS_ARMORY_BUILD_SAVE), spent))
            else
                Add(GetString(SI_FURYSARMORY_CHAMPION_POINTS_4), GetString(SI_FURYSARMORY_NONE_SPENT_GOOD_EACH_VARIATION_GETS))
            end
        end
        blocks[#blocks + 1] = table.concat(rows, "\n")
    end
    local rows = {}
    local function Add(part, value) rows[#rows + 1] = part .. ":\t" .. value end
    Add(GetString(SI_FURYSARMORY_BASES), tostring(#order))
    Add(GetString(SI_FURYSARMORY_ARMORY_SLOTS_USED), zo_strformat(GetString(SI_FURYSARMORY_OF_YOUR), slots, total))
    -- only when slots run short: one slot per curse, mundus at a mundus stone, Clean by the store cure
    if #order > total then
        local curseCount = 0
        for _ in pairs(curses) do curseCount = curseCount + 1 end
        Add(GetString(SI_FURYSARMORY_NOT_ENOUGH_SLOTS),
            zo_strformat(GetString(SI_FURYSARMORY_BASES_SLOTS_FEWEST_POSSIBLE_ONE_PER), #order, total, curseCount))
    end
    local unused = UnusedBases(armory, needed, order)
    if #unused > 0 then
        Add(GetString(SI_FURYSARMORY_NOT_USED_BY_ANY_VARIATION_2), table.concat(unused, "; "))
    end
    Add(GetString(SI_FURYSARMORY_CHAMPION_POINTS_4), A.ZeroBaseAdvice())
    blocks[#blocks + 1] = table.concat(rows, "\n")
    return table.concat(blocks, "\n\n")
end
