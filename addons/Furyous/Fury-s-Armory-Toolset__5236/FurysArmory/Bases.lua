-- Fury's Armory Toolset: bases (2026.12.14.11, Albert; champion stars 2026.12.15.02).
--   A base is a curse and mundus pair. Clean needs no armory slot (the Crown Store cure is free and
--   any mundus stone sets the mundus), so only Vampire and Werewolf bases take a slot.
--   - A.ArmoryBases(): what your armory slots hold now, read fresh each time.
--   - A.BaseHint(snap): where to get a variation's base.
--   - A.BasesText(): the fewest bases that cover every saved variation, and which ones your
--     armory already has.
local A = FurysArmory

local function Clean(text) return zo_strformat("<<1>>", text or "") end

function A.ArmoryBases()
    local list = {}
    for b = 1, GetNumUnlockedArmoryBuilds() do
        local mundus = {}
        for _, stone in ipairs({ GetArmoryBuildPrimaryMundusStone(b), GetArmoryBuildSecondaryMundusStone(b) }) do
            if stone and stone ~= MUNDUS_STONE_INVALID then mundus[#mundus + 1] = A.StoneName(stone) end
        end
        table.sort(mundus)
        local name = Clean(GetArmoryBuildName(b))
        list[#list + 1] = { slot = b, name = name ~= "" and name or (GetString(SI_FURYSARMORY_ARMORY) .. b), curse = GetArmoryBuildCurseType(b), mundus = mundus }
    end
    return list
end

local function FindInArmory(snap, armory)
    for _, base in ipairs(armory) do
        if A.SameBase(base, snap) then return base end
    end
end

-- 2026.12.21.19 (Albert: "the addon knows what the bases are and what isn't a base"): the armory
-- slots the Bases list shows for your variations' bases. Every other slot is room for a new base.
function A.ProtectedSlots()
    local armory, out = A.ArmoryBases(), {}
    for _, var in pairs(A.Char().vars) do
        local base = var.snap and not var.snap.anyBase and FindInArmory(var.snap, armory)
        if base then out[base.slot] = true end
    end
    return out
end

-- 2026.12.15.05 (Albert): any base, Clean too, loads from the armory when a slot holds it. The
-- Crown Store cure and mundus stones are only for when there aren't enough armory slots.
function A.BaseHint(snap)
    local base = FindInArmory(snap, A.ArmoryBases())
    if base then return zo_strformat(GetString(SI_FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_FOR_IT), base.name, base.slot) end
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

------------------------------------------------------------------------------
-- Champion stars per base (2026.12.15.02, Albert: the armory keeps your champion points, so a
-- base can hold the stars its variations slot. Never a block: players with few points are told
-- what it costs and how to avoid the cost.)
------------------------------------------------------------------------------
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

-- The stars grouped by tree, trees in the game's order, stars A to Z (2026.12.15.06, Albert).
-- Returns { { name = "Warfare", stars = "A, B", fits = true }, ... }
function A.StarsByTree(need)
    local byTree, trees = {}, {}
    for _, st in ipairs(need.stars) do
        local tree = st.tree or 0
        if not byTree[tree] then
            byTree[tree] = {}
            trees[#trees + 1] = tree
        end
        table.insert(byTree[tree], st.name)
    end
    table.sort(trees, function(a, b) return (treeOrder[a] or 99) < (treeOrder[b] or 99) end)
    local out = {}
    for _, tree in ipairs(trees) do
        table.sort(byTree[tree])
        local t = need.trees[tree]
        out[#out + 1] = { name = t and t.name or GetString(SI_FURYSARMORY_OTHER), stars = table.concat(byTree[tree], ", "), fits = not t or t.need <= t.free }
    end
    return out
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
                if tree then
                    local t = out.trees[tree]
                    if not t then
                        t = { need = 0, free = GetNumUnspentChampionPoints(tree), name = Clean(GetChampionDisciplineName(tree)) }
                        out.trees[tree] = t
                    end
                    t.need = t.need + cost
                end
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

-- Every base saved with no champion points spent (2026.12.15.28, Albert: "we are all about pushing
-- all the bases to have no champion points spent so we can assign them as needed without cost").
-- Loading it at the armory gives every point back unspent (free), and a load spends them on what
-- the variation needs (free). Only removing points costs gold.
function A.ZeroBaseAdvice()
    return zo_strformat(GetString(SI_FURYSARMORY_SAVE_EVERY_BASE_AT_THE_ARMORY),
        LibFury.Num(GetChampionRespecCost()))
end

-- Champion points spent in an armory build, all trees (2026.12.15.28).
function A.ArmoryCpSpent(slot)
    local total = 0
    for d = 1, GetNumChampionDisciplines() do
        total = total + GetArmoryBuildChampionSpentPointsByDiscipline(slot, GetChampionDisciplineId(d))
    end
    return total
end

-- 2026.12.17.15 (Albert: "make the base check also check to insure nothing but curse and mundus
-- are there"): what else an armory build holds, as short phrases ({} when only curse + mundus).
function A.ArmoryExtras(slot)
    local out = {}
    local skills = GetArmoryBuildSkillsTotalSpentPoints(slot)
    if skills > 0 then out[#out + 1] = zo_strformat(GetString(SI_FURYSARMORY_SKILL_POINTS_4), tostring(skills)) end
    local cp = A.ArmoryCpSpent(slot)
    if cp > 0 then out[#out + 1] = zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_POINTS_5), tostring(cp)) end
    local attrs = 0
    for _, a in ipairs(A.ATTRS) do attrs = attrs + GetArmoryBuildAttributeSpentPoints(slot, a) end
    if attrs > 0 then out[#out + 1] = zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTE_POINTS_2), tostring(attrs)) end
    local gear = 0
    for _, e in ipairs(A.GEAR) do
        if GetArmoryBuildEquipSlotInfo(slot, e) ~= ARMORY_BUILD_EQUIP_SLOT_STATE_EMPTY then gear = gear + 1 end
    end
    if gear > 0 then out[#out + 1] = gear == 1 and (GetString(SI_FURYSARMORY_N1_PIECE_OF_GEAR)) or (zo_strformat(GetString(SI_FURYSARMORY_PIECES_OF_GEAR_2), tostring(gear))) end
    return out
end

-- One line for the checklist when a base holds more than curse and mundus, or nil.
function A.ArmoryExtrasText(slot)
    local extras = A.ArmoryExtras(slot.slot)
    if #extras == 0 then return nil end
    return zo_strformat(GetString(SI_FURYSARMORY_A_BASE_SHOULD_HOLD_ONLY_CURSE),
        slot.name, table.concat(extras, ", "))
end

-- 2026.12.17.16 (Albert: "have it check the skill point ... first"): what a saved skill costs,
-- the way the game counts it (auto granted ranks free, morph one more, class mastery apart).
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

-- 2026.12.16.16 (Albert, AP2-AP5): every star the variation spent points on, tree by tree,
-- against what you have unspent. stuck = points on stars the variation doesn't use (or more than
-- it uses); an armory load of a base saved with no points spent gives them back for free.
-- Returns { trees = { { name, need, free, stuck, full, total, reset } }, short, reset }.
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
        if byTree[tree] then
            for k = 1, GetNumChampionDisciplineSkills(d) do
                local id = GetChampionSkillId(d, k)
                local now = GetNumPointsSpentOnChampionSkill(id)
                if now > (want[id] or 0) then byTree[tree].stuck = byTree[tree].stuck + now - (want[id] or 0) end
            end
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

-- 2026.12.18.13 (Albert: "always prefer the mundus if both bases are cursed and the build needs a
-- clean build"): for a Clean base with no Clean slot, the armory slot with the same mundus. Loading
-- it sets the mundus; the free Crown Store cure then takes the curse off.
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
        if t.need > t.free then short[#short + 1] = zo_strformat(GetString(SI_FURYSARMORY_NEEDS_ABOUT_FREE), t.name, t.need, t.free) end
    end
    table.sort(short)
    return zo_strformat(GetString(SI_FURYSARMORY_NOT_ENOUGH_UNSPENT_POINTS_FOR_YOUR),
        A.StarNames(need), table.concat(short, "; "), LibFury.Num(GetChampionRespecCost()))
end

function A.BasesText()
    local armory = A.ArmoryBases()
    local needed, order = {}, {}
    for _, var in pairs(A.Char().vars) do
        local key = A.BaseText(var.snap)
        if not needed[key] then
            needed[key] = { snap = var.snap, names = {} }
            order[#order + 1] = key
        end
        table.insert(needed[key].names, var.name)
    end
    table.sort(order)
    if #order == 0 then return GetString(SI_FURYSARMORY_NO_VARIATIONS_SAVED_YET) end

    local have, add, clean, curses = {}, {}, {}, {}
    local tooFew
    for _, key in ipairs(order) do
        local n = needed[key]
        table.sort(n.names)
        local line = key .. "  (" .. table.concat(n.names, ", ") .. ")"
        -- stars its variations slot that you haven't bought (2026.12.15.02)
        local snaps = {}
        for _, var in pairs(A.Char().vars) do
            if A.BaseText(var.snap) == key then snaps[#snaps + 1] = var.snap end
        end
        local stars = A.StarsNeeded(snaps)
        if #stars.stars > 0 and not stars.fits then tooFew = true end
        if n.snap.curse == CURSE_TYPE_NONE then
            clean[#clean + 1] = line
        else
            curses[n.snap.curse] = true
            local base = FindInArmory(n.snap, armory)
            if base then
                have[#have + 1] = zo_strformat(GetString(SI_FURYSARMORY_SLOT_2), line, base.slot, base.name)
            else
                add[#add + 1] = line
            end
        end
    end
    local slots = #have + #add
    local lines = {
        zo_strformat(GetString(SI_FURYSARMORY_YOUR_VARIATIONS_USE_OF_THEM_NEED),
            #order, #order == 1 and (GetString(SI_FURYSARMORY_BASE_2)) or GetString(SI_FURYSARMORY_BASES_2), slots, GetNumUnlockedArmoryBuilds()),
        "",
    }
    local function Section(title, list)
        if #list == 0 then return end
        lines[#lines + 1] = title
        for _, l in ipairs(list) do lines[#lines + 1] = "   " .. l end
        lines[#lines + 1] = ""
    end
    Section(GetString(SI_FURYSARMORY_ADD_TO_YOUR_ARMORY), add)
    Section(GetString(SI_FURYSARMORY_ALREADY_IN_YOUR_ARMORY), have)
    Section(GetString(SI_FURYSARMORY_CLEAN_NO_SLOT_NEEDED_FREE_CURE), clean)
    -- the fewest slots of all: one per curse, setting the mundus at a mundus stone each time
    local curseCount = 0
    for _ in pairs(curses) do curseCount = curseCount + 1 end
    if curseCount < slots then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_FEWEST_SLOTS_POSSIBLE_ONE_PER_CURSE), curseCount)
        lines[#lines + 1] = ""
    end
    -- armory slots no variation uses
    local unused = {}
    for _, base in ipairs(armory) do
        local used = false
        for _, key in ipairs(order) do
            if A.SameBase(base, needed[key].snap) then used = true break end
        end
        if not used then unused[#unused + 1] = zo_strformat(GetString(SI_FURYSARMORY_SLOT_3), base.slot, base.name, A.BaseText(base)) end
    end
    if tooFew then
        lines[#lines + 1] = A.ZeroBaseAdvice()
        lines[#lines + 1] = ""
    end
    if #unused > 0 then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_NOT_USED_BY_ANY_VARIATION_3), table.concat(unused, "; "))
    end
    return table.concat(lines, "\n")
end

-- Bases as copy text (2026.12.15.04, Albert: "make bases a copy/paste window like the back up
-- armory list"): one block per base, lines "Part:<tab>Value", a blank line between bases.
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
    -- which bases get a slot (2026.12.15.05, Albert: spare slots go to Clean too, the store cure
    -- only when slots run out): the ones already in your armory, then Vampire and Werewolf, then Clean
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
        -- 2026.12.15.28: bases hold no champion points; each variation's stars are bought on load
        if type(w) == "table" then
            local spent = A.ArmoryCpSpent(w.slot)
            if spent > 0 then
                Add(GetString(SI_FURYSARMORY_CHAMPION_POINTS_4), zo_strformat(GetString(SI_FURYSARMORY_SPENT_IN_THIS_ARMORY_BUILD_SAVE), spent))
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
        Add(GetString(SI_FURYSARMORY_NOT_ENOUGH_SLOTS), zo_strformat(GetString(SI_FURYSARMORY_BASES_SLOTS_FEWEST_POSSIBLE_ONE_PER), #order, total, curseCount))
    end
    local unused = {}
    for _, base in ipairs(armory) do
        local used = false
        for _, key in ipairs(order) do
            if A.SameBase(base, needed[key].snap) then used = true break end
        end
        if not used then unused[#unused + 1] = zo_strformat(GetString(SI_FURYSARMORY_SLOT_3), base.slot, base.name, A.BaseText(base)) end
    end
    if #unused > 0 then Add(GetString(SI_FURYSARMORY_NOT_USED_BY_ANY_VARIATION_2), table.concat(unused, "; ")) end
    Add(GetString(SI_FURYSARMORY_CHAMPION_POINTS_4), A.ZeroBaseAdvice())
    blocks[#blocks + 1] = table.concat(rows, "\n")
    return table.concat(blocks, "\n\n")
end
