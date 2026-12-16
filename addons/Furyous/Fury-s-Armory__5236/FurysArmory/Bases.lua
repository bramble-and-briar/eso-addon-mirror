-- Fury's Armory: bases (2026.12.14.11, Albert; champion stars 2026.12.15.02).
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
        list[#list + 1] = { slot = b, name = name ~= "" and name or ("Armory " .. b), curse = GetArmoryBuildCurseType(b), mundus = mundus }
    end
    return list
end

local function FindInArmory(snap, armory)
    for _, base in ipairs(armory) do
        if A.SameBase(base, snap) then return base end
    end
end

-- 2026.12.15.05 (Albert): any base, Clean too, loads from the armory when a slot holds it. The
-- Crown Store cure and mundus stones are only for when there aren't enough armory slots.
function A.BaseHint(snap)
    local base = FindInArmory(snap, A.ArmoryBases())
    if base then return zo_strformat("Load armory build <<1>> (slot <<2>>) for it.", base.name, base.slot) end
    if snap.curse == CURSE_TYPE_NONE then
        return "Not in your armory: if you have a spare slot, save this base there (Bases shows it). Otherwise cure at the Crown Store (free), then set the mundus at a mundus stone."
    end
    return "None of your armory builds has this base yet. Bases shows what to add."
end

-- A few words on where to get a base, for the list's base headings.
function A.BaseShort(snap, armory)
    local base = FindInArmory(snap, armory or A.ArmoryBases())
    if base then return zo_strformat("armory slot <<1>> (<<2>>)", base.slot, base.name) end
    if snap.curse == CURSE_TYPE_NONE then return "not in your armory: spare slot, or free cure + mundus stone" end
    return "not in your armory yet: see Bases"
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
        out[#out + 1] = { name = t and t.name or "Other", stars = table.concat(byTree[tree], ", "), fits = not t or t.need <= t.free }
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
    return zo_strformat("Save every base at the armory with no champion points spent (a new character starts that way; otherwise one Redistribute, <<1>> gold, before you save it). Loading a base then gives you every point back unspent, for free, and Fury's Armory spends them on the stars each variation uses, also free. After that setup: no champion point respec fees, ever. To change to a variation with other stars, load its base at the armory again first.",
        ZO_CommaDelimitNumber(GetChampionRespecCost()))
end

-- Champion points spent in an armory build, all trees (2026.12.15.28).
function A.ArmoryCpSpent(slot)
    local total = 0
    for d = 1, GetNumChampionDisciplines() do
        total = total + GetArmoryBuildChampionSpentPointsByDiscipline(slot, GetChampionDisciplineId(d))
    end
    return total
end

-- One line on what buying them takes: free from unspent points, or a cost.
function A.StarsAdvice(need)
    if #need.stars == 0 then return nil end
    if need.fits then
        return "Bought for you from your unspent points when you load (free): " .. A.StarNames(need) .. "."
    end
    local short = {}
    for _, t in pairs(need.trees) do
        if t.need > t.free then short[#short + 1] = zo_strformat("<<1>> needs about <<2>>, <<3>> free", t.name, t.need, t.free) end
    end
    table.sort(short)
    return zo_strformat("Not enough unspent points for <<1>> (<<2>>). Your bar still works without them; the slot stays empty. To get your points back for free, load your base at the armory (saved with no points spent), then load this variation again. Otherwise Redistribute in Champion Points costs <<3>> gold each time.",
        A.StarNames(need), table.concat(short, "; "), ZO_CommaDelimitNumber(GetChampionRespecCost()))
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
    if #order == 0 then return "No variations saved yet." end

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
                have[#have + 1] = zo_strformat("<<1>>  - slot <<2>>, <<3>>", line, base.slot, base.name)
            else
                add[#add + 1] = line
            end
        end
    end
    local slots = #have + #add
    local lines = {
        zo_strformat("Your variations use <<1>> <<2>>. <<3>> of them need an armory slot; you have <<4>> slots.",
            #order, #order == 1 and "base" or "bases", slots, GetNumUnlockedArmoryBuilds()),
        "",
    }
    local function Section(title, list)
        if #list == 0 then return end
        lines[#lines + 1] = title
        for _, l in ipairs(list) do lines[#lines + 1] = "   " .. l end
        lines[#lines + 1] = ""
    end
    Section("Add to your armory:", add)
    Section("Already in your armory:", have)
    Section("Clean, no slot needed (free cure at the Crown Store, then a mundus stone):", clean)
    -- the fewest slots of all: one per curse, setting the mundus at a mundus stone each time
    local curseCount = 0
    for _ in pairs(curses) do curseCount = curseCount + 1 end
    if curseCount < slots then
        lines[#lines + 1] = zo_strformat("Fewest slots possible: <<1>>, one per curse, if you set the mundus at a mundus stone instead of keeping it in the armory.", curseCount)
        lines[#lines + 1] = ""
    end
    -- armory slots no variation uses
    local unused = {}
    for _, base in ipairs(armory) do
        local used = false
        for _, key in ipairs(order) do
            if A.SameBase(base, needed[key].snap) then used = true break end
        end
        if not used then unused[#unused + 1] = zo_strformat("slot <<1>> (<<2>>, <<3>>)", base.slot, base.name, A.BaseText(base)) end
    end
    if tooFew then
        lines[#lines + 1] = A.ZeroBaseAdvice()
        lines[#lines + 1] = ""
    end
    if #unused > 0 then
        lines[#lines + 1] = "Not used by any variation: " .. table.concat(unused, "; ") .. "."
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
    if #order == 0 then return "No variations saved yet." end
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
        Add("Base", key)
        Add("Variations", table.concat(n.names, ", "))
        if n.snap.curse ~= CURSE_TYPE_NONE then curses[n.snap.curse] = true end
        local w = where[key]
        if type(w) == "table" then
            slots = slots + 1
            Add("Armory", zo_strformat("slot <<1>> (<<2>>)", w.slot, w.name))
        elseif w == "add" then
            slots = slots + 1
            Add("Armory", "add it to your armory (a slot is free for it)")
        elseif n.snap.curse == CURSE_TYPE_NONE then
            Add("Armory", "no slot left: free cure at the Crown Store, then a mundus stone")
        else
            Add("Armory", "no slot left for it")
        end
        -- 2026.12.15.28: bases hold no champion points; each variation's stars are bought on load
        if type(w) == "table" then
            local spent = A.ArmoryCpSpent(w.slot)
            if spent > 0 then
                Add("Champion points", zo_strformat("<<1>> spent in this armory build. Save it again with none spent, so every variation gets its stars for free", spent))
            else
                Add("Champion points", "none spent (good: each variation gets its stars for free)")
            end
        end
        blocks[#blocks + 1] = table.concat(rows, "\n")
    end
    local rows = {}
    local function Add(part, value) rows[#rows + 1] = part .. ":\t" .. value end
    Add("Bases", tostring(#order))
    Add("Armory slots used", zo_strformat("<<1>> of your <<2>>", slots, total))
    -- only when slots run short: one slot per curse, mundus at a mundus stone, Clean by the store cure
    if #order > total then
        local curseCount = 0
        for _ in pairs(curses) do curseCount = curseCount + 1 end
        Add("Not enough slots", zo_strformat("<<1>> bases, <<2>> slots. Fewest possible: <<3>> (one per curse, mundus set at a mundus stone, Clean by the free cure)", #order, total, curseCount))
    end
    local unused = {}
    for _, base in ipairs(armory) do
        local used = false
        for _, key in ipairs(order) do
            if A.SameBase(base, needed[key].snap) then used = true break end
        end
        if not used then unused[#unused + 1] = zo_strformat("slot <<1>> (<<2>>, <<3>>)", base.slot, base.name, A.BaseText(base)) end
    end
    if #unused > 0 then Add("Not used by any variation", table.concat(unused, "; ")) end
    Add("Champion points", A.ZeroBaseAdvice())
    blocks[#blocks + 1] = table.concat(rows, "\n")
    return table.concat(blocks, "\n\n")
end
