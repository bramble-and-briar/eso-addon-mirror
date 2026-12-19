-- Fury's Armory Toolset: a written copy of every armory build, so a slot can be reused for testing and
-- put back by hand later. The game keeps armory builds on its servers and no addon can write one
-- back, so this is a record: name, curse, mundus, bars, champion bar, attributes, skill and
-- champion points, outfit and gear, as the armory itself lists them.
local A = FurysArmory

local function Clean(text) return zo_strformat("<<1>>", text or "") end

local ATTR_NAMES = { "Health", "Magicka", "Stamina" }

local function AbilityText(id)
    if not id or id == 0 then return "(empty)" end
    local name = GetAbilityName(id)
    if name == nil or name == "" then return "#" .. id end
    return Clean(name)
end

local function GearText(build, slot)
    local state, bag, index = GetArmoryBuildEquipSlotInfo(build, slot)
    if state == ARMORY_BUILD_EQUIP_SLOT_STATE_VALID then
        local link = GetItemLink(bag, index)
        if link ~= "" then return Clean(GetItemLinkName(link)), link end
        return "(in your bank)", nil
    elseif state == ARMORY_BUILD_EQUIP_SLOT_STATE_MISSING then
        return "(missing)", nil
    elseif state == ARMORY_BUILD_EQUIP_SLOT_STATE_INACCESSIBLE then
        return "(in your bank)", nil
    end
    return nil, nil
end

local function ReadBuild(b)
    local build = {
        index = b,
        name = Clean(GetArmoryBuildName(b)),
        icon = GetArmoryBuildIconIndex(b),
        curse = GetArmoryBuildCurseType(b),
        mundus = {},
        outfit = GetArmoryBuildEquippedOutfitIndex(b),
        attr = {},
        skillPoints = GetArmoryBuildSkillsTotalSpentPoints(b),
        cpPoints = {},
        bars = {},
        cp = {},
        gear = {},
    }
    for _, stone in ipairs({ GetArmoryBuildPrimaryMundusStone(b), GetArmoryBuildSecondaryMundusStone(b) }) do
        if stone and stone ~= MUNDUS_STONE_INVALID then build.mundus[#build.mundus + 1] = Clean(GetString("SI_MUNDUSSTONE", stone)) end
    end
    for i, attr in ipairs(A.ATTRS) do build.attr[i] = GetArmoryBuildAttributeSpentPoints(b, attr) end
    for i = 1, GetNumChampionDisciplines() do
        local id = GetChampionDisciplineId(i)
        build.cpPoints[#build.cpPoints + 1] = { name = Clean(GetChampionDisciplineName(id)), points = GetArmoryBuildChampionSpentPointsByDiscipline(b, id) }
    end
    for _, cat in ipairs(A.BARS) do
        local bar = {}
        for slot = A.FIRST_SLOT, A.LAST_SLOT do
            local id = GetArmoryBuildSlotBoundId(b, slot, cat)
            bar[#bar + 1] = { id = id, n = AbilityText(id) }
        end
        if cat ~= HOTBAR_CATEGORY_WEREWOLF or A.BarHasAny(bar) then build.bars[cat] = bar end
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        local id = GetArmoryBuildSlotBoundId(b, slot, HOTBAR_CATEGORY_CHAMPION)
        build.cp[#build.cp + 1] = { id = id, n = (id and id ~= 0) and Clean(GetChampionSkillName(id)) or "(empty)" }
    end
    for _, slot in ipairs(A.GEAR) do
        local text, link = GearText(b, slot)
        if text then build.gear[#build.gear + 1] = { e = slot, n = text, link = link } end
    end
    return build
end

-- The backup as plain text, for the side panel (copy it out with Ctrl+A, Ctrl+C).
function A.BackupText(backup)
    if not backup then return "No backup yet. Press Back up armory." end
    local lines = { "Armory backup, " .. A.Theme.DateTime(backup.at) .. ", " .. (backup.who or ""), "" }
    for _, b in ipairs(backup.builds) do
        lines[#lines + 1] = zo_strformat("<<1>>. <<2>>", b.index, b.name ~= "" and b.name or "(no name)")
        lines[#lines + 1] = "   Curse: " .. A.CurseName(b.curse) .. ".  Mundus: " .. (#b.mundus > 0 and table.concat(b.mundus, " + ") or "none")
        local attr = {}
        for i, n in ipairs(ATTR_NAMES) do attr[i] = n .. " " .. (b.attr[i] or 0) end
        lines[#lines + 1] = "   Attributes: " .. table.concat(attr, ", ") .. ".  Skill points: " .. (b.skillPoints or 0)
        local cp = {}
        for _, d in ipairs(b.cpPoints) do cp[#cp + 1] = d.name .. " " .. d.points end
        lines[#lines + 1] = "   Champion points: " .. table.concat(cp, ", ")
        for _, cat in ipairs(A.BARS) do
            if b.bars[cat] then
                local names = {}
                for _, e in ipairs(b.bars[cat]) do names[#names + 1] = e.n end
                lines[#lines + 1] = "   " .. A.BAR_NAMES[cat] .. ": " .. table.concat(names, ", ")
            end
        end
        local stars = {}
        for _, e in ipairs(b.cp) do stars[#stars + 1] = e.n end
        lines[#lines + 1] = "   Champion bar: " .. table.concat(stars, ", ")
        lines[#lines + 1] = "   Outfit: " .. (b.outfit and Clean(GetOutfitName(GAMEPLAY_ACTOR_CATEGORY_PLAYER, b.outfit)) or "none")
        for _, g in ipairs(b.gear) do
            lines[#lines + 1] = "   " .. Clean(GetString("SI_EQUIPSLOT", g.e)) .. ": " .. g.n
        end
        lines[#lines + 1] = ""
    end
    return table.concat(lines, "\n")
end

-- Every press saves a new copy. The very first copy is also kept for good (c.firstBackup), so a
-- later press after you reused slots never loses the builds you started with.
function A.BackupArmory()
    local count = GetNumUnlockedArmoryBuilds()
    local builds = {}
    for b = 1, count do builds[#builds + 1] = ReadBuild(b) end
    local c = A.Char()
    local backup = { at = os.time(), who = GetUnitName("player"), builds = builds }
    -- 2026.12.15.46: the first copy is saved once; "latest" is kept apart only when it is a later one
    if c.firstBackup then c.backup = backup else c.firstBackup = backup end
    A.Msg(zo_strformat("Saved a written copy of your <<1>> armory builds; it shows in the side panel. Your first copy is always kept too: /farmory first.", count))
    A.ShowText(A.BackupText(backup))
end

function A.ShowFirstBackup()
    local c = A.Char()
    A.ShowText(A.BackupText(c.firstBackup))
end

------------------------------------------------------------------------------
-- Armory builds to variations (2026.12.14.04, Albert): one variation per armory build, so you
-- only keep bases in the armory and load the rest from here. Without loading a slot the game only
-- tells which skills sit on its bars (with their morphs), not every passive or skill bought, so
-- these variations are "partial": loading one buys and morphs the bar skills you lack and leaves
-- the rest of your skills alone. For a full copy, load the slot at the armory and press Save new.
------------------------------------------------------------------------------
local function ArmorySnap(b)
    local snap = { at = os.time(), partial = true, curse = GetArmoryBuildCurseType(b), mundus = {},
                   skills = {}, lines = {}, bars = {}, attr = {}, gear = {}, cp = {} }
    for _, stone in ipairs({ GetArmoryBuildPrimaryMundusStone(b), GetArmoryBuildSecondaryMundusStone(b) }) do
        if stone and stone ~= MUNDUS_STONE_INVALID then snap.mundus[#snap.mundus + 1] = A.StoneName(stone) end
    end
    table.sort(snap.mundus)
    local seen, unread = {}, 0
    for _, cat in ipairs(A.BARS) do
        local bar = {}
        for slot = A.FIRST_SLOT, A.LAST_SLOT do
            local id = GetArmoryBuildSlotBoundId(b, slot, cat)
            local progression = id ~= 0 and SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(id) or nil
            if progression then
                local skill = progression:GetSkillData()
                local lineId, index = skill:GetSkillLineData():GetId(), skill:GetSkillIndex()
                local name = Clean(progression:GetName())
                bar[#bar + 1] = { s = slot, l = lineId, i = index, n = name }
                if not seen[lineId .. ":" .. index] then
                    seen[lineId .. ":" .. index] = true
                    snap.skills[#snap.skills + 1] = { l = lineId, i = index, k = progression:GetSkillProgressionKey() or 0, n = name }
                end
            elseif id ~= 0 then
                unread = unread + 1
                bar[#bar + 1] = { s = slot, keep = true, n = AbilityText(id) }
            else
                bar[#bar + 1] = { s = slot }
            end
        end
        if cat ~= HOTBAR_CATEGORY_WEREWOLF or A.BarHasAny(bar) then snap.bars[cat] = bar end
    end
    for i, attr in ipairs(A.ATTRS) do snap.attr[i] = GetArmoryBuildAttributeSpentPoints(b, attr) end
    for _, slot in ipairs(A.GEAR) do
        local state, bag, index = GetArmoryBuildEquipSlotInfo(b, slot)
        if state == ARMORY_BUILD_EQUIP_SLOT_STATE_VALID then
            local link = GetItemLink(bag, index)
            if link ~= "" then
                snap.gear[#snap.gear + 1] = { e = slot, u = Id64ToString(GetItemUniqueId(bag, index)), link = link }
            end
        end
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        snap.cp[#snap.cp + 1] = { s = slot, id = GetArmoryBuildSlotBoundId(b, slot, HOTBAR_CATEGORY_CHAMPION) }
    end
    return snap, unread
end

-- An armory slot never saved: nothing on its bars, no gear, no champion stars.
local function IsBlank(snap)
    for _, bar in pairs(snap.bars or {}) do
        for _, e in ipairs(bar) do if e.l or e.keep then return false end end
    end
    if #(snap.gear or {}) > 0 then return false end
    for _, cp in ipairs(snap.cp or {}) do if cp.id and cp.id ~= 0 then return false end end
    return true
end

function A.ArmoryToVariations()
    local c = A.Char()
    -- 2026.12.15.26 (Albert: "if the armory is all blank, only save one copy ... and call it
    -- Blank"): empty slots make one variation named Blank, not one each
    local blankDone = false
    local count = GetNumUnlockedArmoryBuilds()
    local made, updated, unread, kept = 0, 0, 0, 0
    local bases, baseList = {}, {}
    for b = 1, count do
        local name = Clean(GetArmoryBuildName(b))
        if name == "" then name = "Armory " .. b end
        local snap, skipped = ArmorySnap(b)
        unread = unread + skipped
        -- the bases: each curse + mundus pair your armory holds, and the slots that hold it
        local key = A.BaseText(snap)
        if not bases[key] then
            bases[key] = { curse = snap.curse, mundus = snap.mundus, slots = {}, names = {} }
            baseList[#baseList + 1] = bases[key]
        end
        table.insert(bases[key].slots, b)
        table.insert(bases[key].names, name)
        local blank = IsBlank(snap)
        if blank then name = "Blank" end
        local found
        for id, var in pairs(c.vars) do
            if zo_strlower(var.name) == zo_strlower(name) then found = id break end
        end
        if blank and blankDone then
            -- one Blank is enough
        elseif found and c.vars[found].fromArmory and not c.vars[found].snap.partial then
            -- 2026.12.15.10: a full copy (every passive, saved after loading that armory build) is
            -- never swapped for the armory's partial one
            kept = kept + 1
        elseif found and c.vars[found].fromArmory then
            c.vars[found].snap, c.vars[found].at = snap, os.time()
            updated = updated + 1
        else
            if found then name = name .. " (armory)" end
            local id = c.nextId
            c.nextId = id + 1
            -- 2026.12.18.14 (Albert): gear of a variation made from the armory is kept in the bag
            c.vars[id] = { name = name, snap = snap, at = os.time(), fromArmory = true, keep = "bag" }
            made = made + 1
        end
        if blank then blankDone = true end
    end
    if kept > 0 then A.Msg(zo_strformat("<<1>> full <<2>> kept as they are (they hold every passive).", kept, kept == 1 and "variation" or "variations")) end
    local text = zo_strformat("Made <<1>> variations from your armory builds<<2>>. They hold both bars with their morphs, attributes, champion bar, gear and base; passives and skills not on the bars stay as you have them when you load one.",
        made, updated > 0 and zo_strformat(" (<<1>> updated)", updated) or "")
    if unread > 0 then text = text .. zo_strformat(" <<1>> bar slots (scribed skills) couldn't be read and are left as they are when loading.", unread) end
    A.Msg(text)
    -- the bases, and which slots could be freed (one slot per base is enough)
    c.bases = {}
    local lines, spare = {}, {}
    for _, base in ipairs(baseList) do
        c.bases[#c.bases + 1] = { curse = base.curse, mundus = base.mundus, slot = base.slots[1], name = base.names[1] }
        lines[#lines + 1] = zo_strformat("<<1>> (slot <<2>>)", A.BaseText(base), table.concat(base.slots, ", "))
        for i = 2, #base.slots do spare[#spare + 1] = base.slots[i] end
    end
    local baseText = zo_strformat("Your armory holds <<1>> <<2>>: <<3>>.", #baseList, #baseList == 1 and "base" or "bases", table.concat(lines, "; "))
    if #spare > 0 then
        baseText = baseText .. zo_strformat(" One slot per base is enough, so slot <<1>> could be reused once you have checked that their variations load right. Back up armory first.", table.concat(spare, ", "))
    end
    A.Msg(baseText)
    A.RefreshWindow()
end
