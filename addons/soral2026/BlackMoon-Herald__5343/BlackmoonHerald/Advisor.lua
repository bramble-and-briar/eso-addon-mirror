-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- The skill advisor: which skills, morphs, weapons and armour fit a way of playing, in which order the
-- skill points are best spent, and what still keeps a line from leveling. It only advises. It never
-- spends a point and never changes a bar. What it knows about builds is in AdvisorData.lua, what a morph
-- does and which one fits is in MorphsData.lua, so this window and the morph advice always agree.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local NAME = "BlackmoonHeraldAdvisor"

local MAX_RANK, SECOND_BAR = 50, 15 -- where a line ends; the level that opens the second weapon bar
local STYLES = {
    { key = "solo", name = "Questing", about = "questing alone, a bit of everything" },
    { key = "one", name = "One enemy", about = "damage on one strong enemy" },
    { key = "many", name = "Many enemies", about = "damage on many enemies at once" },
    { key = "tank", name = "Tank", about = "tank, you hold the enemies" },
    { key = "heal", name = "Healer", about = "healer, you keep the group alive" },
}
local BUILD_NAMES = { stamina = "stamina", magicka = "magicka", health = "health" }
local TAGS = {
    burst = "big hit", spam = "main attack", exec = "finisher", dot = "damage over time", area = "area damage", jump = "jump to the enemy", boost = "makes you stronger", guard = "protection",
    taunt = "makes the enemy attack you", stop = "stops enemies", heal = "heal", gain = "gives you resources back", pet = "helper that fights for you", form = "changes your shape",
}
local TWO = { [WEAPONTYPE_TWO_HANDED_SWORD or -1] = true, [WEAPONTYPE_TWO_HANDED_AXE or -2] = true, [WEAPONTYPE_TWO_HANDED_HAMMER or -3] = true }
local STAFF = { [WEAPONTYPE_FIRE_STAFF or -4] = true, [WEAPONTYPE_FROST_STAFF or -5] = true, [WEAPONTYPE_LIGHTNING_STAFF or -6] = true }
local WEIGHTS = { { "Light Armor", ARMORTYPE_LIGHT, "light" }, { "Medium Armor", ARMORTYPE_MEDIUM, "medium" }, { "Heavy Armor", ARMORTYPE_HEAVY, "heavy" } }
local ARMOUR_SLOTS = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET }
local GUILDS = { "Fighters Guild", "Mages Guild", "Undaunted", "Psijic Order" }
local CRAFTS = {
    { "Blacksmithing", CRAFTING_TYPE_BLACKSMITHING, "Millenith" }, { "Clothing", CRAFTING_TYPE_CLOTHIER, "Millenith" }, { "Woodworking", CRAFTING_TYPE_WOODWORKING, "Millenith" },
    { "Jewelry Crafting", CRAFTING_TYPE_JEWELRYCRAFTING }, { "Enchanting", CRAFTING_TYPE_ENCHANTING, "Danel" }, { "Alchemy", CRAFTING_TYPE_ALCHEMY, "Danel" }, { "Provisioning", CRAFTING_TYPE_PROVISIONING, "Danel" },
}

local function Guard(run)
    return function(...)
        local ok, message = pcall(run, ...)
        if not ok then HUD.sv.advisorError = tostring(message):sub(1, 1000) end
    end
end
local function Plain(name) return (zo_strlower(zo_strformat("<<1>>", name or "")):gsub("[^%a]", "")) end
local function Nice(name) return zo_strformat("<<1>>", name or "") end
local function Points(n) return n == 1 and "1 point" or n .. " points" end

-- The way of playing ------------------------------------------------------------------------------
-- Chosen for each character. Without a choice: tank when the build is health, else questing alone.

local function Chosen() return HUD.sv.advisorStyle and HUD.sv.advisorStyle[GetCurrentCharacterId()] end

local function Resource(style, build)
    if style == "tank" then return "health" end
    if style == "heal" then return "magicka" end
    if build == "stamina" or build == "magicka" then return build end
    local _, stamina = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
    local _, magicka = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
    return magicka > stamina and "magicka" or "stamina"
end

-- For the morph advice: the build that goes with a chosen way of playing, and whether it heals.
function HUD.AdvisorBuild(build)
    local style = Chosen()
    if HUD.sv.advisor == false or not HUD.advisorReady or not style then return end
    if style ~= "tank" and style ~= "heal" and build ~= "health" then return end -- the build itself is known better
    return Resource(style, build), "from the way you play, in our skill advisor", style == "heal"
end

function HUD.AdvisorHeals(id) return HUD.ADVICE and HUD.ADVICE.HEAL[id] end

-- What the game knows ------------------------------------------------------------------------------

local entries -- the morph advice by the number of either morph
local tagOf, lineOf -- by the number of the first morph
local function Prepare()
    if entries then return end
    entries, tagOf, lineOf = {}, {}, {}
    for _, e in ipairs(HUD.MORPHS or {}) do entries[e[1]], entries[e[5]] = e, e end
    for tag, list in pairs(HUD.ADVICE.TAGS) do for _, id in ipairs(list) do tagOf[id] = tag end end
    for line, list in pairs(HUD.ADVICE.LINES) do for _, id in ipairs(list) do lineOf[id] = line end end
end

local S -- all that is worked out for the page, new at every look

local function LineByKey(key)
    if S.lines[key] == nil then
        local found = false
        for _, id in ipairs(HUD.ADVICE.LINES[key] or {}) do
            local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(id)
            if progression then
                found = progression:GetSkillData():GetSkillLineData()
                break
            end
        end
        S.lines[key] = found
    end
    return S.lines[key] or nil
end

-- One skill of the game, by the number of any morph, with the morph that we advise.
local function Skill(id)
    local entry = entries[id]
    if not entry then return end
    local known = S.skills[entry[1]]
    if known ~= nil then return known or nil end
    local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(entry[1]) or SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(entry[5])
    local data = progression and progression:GetSkillData()
    if not data then
        S.skills[entry[1]] = false
        return
    end
    local points, line = data:GetPointAllocator(), data:GetSkillLineData()
    local pick, why = entry[S.at], entry[S.at + 1]
    local heal = S.style == "heal" and HUD.ADVICE.HEAL[entry[1]]
    if heal then pick, why = heal[1] == entry[1] and 1 or 2, heal[2] end
    local want = pick == 0 and id or pick == 1 and entry[1] or entry[5]
    local one = data:GetMorphData(MORPH_SLOT_MORPH_1)
    -- The texts of the morph advice compare, so the advisor has some of its own that stand alone.
    local function What(morph) return HUD.ADVICE.TEXTS and HUD.ADVICE.TEXTS[morph] or morph == entry[1] and entry[3] or entry[7] end
    local slot = one and one:GetAbilityId() == want and MORPH_SLOT_MORPH_1 or MORPH_SLOT_MORPH_2
    local s = {
        id = entry[1], data = data, line = line, key = lineOf[entry[1]], tag = tagOf[entry[1]], ultimate = data:IsUltimate(),
        bought = points:IsPurchased(), open = data:MeetsLinePurchaseRequirement(), morphed = points:IsPurchased() and points:GetMorphSlot() ~= MORPH_SLOT_BASE,
        ready = data:IsAtMorph(), slot = slot, why = why, what = What(want),
        name = Nice(data:GetMorphData(MORPH_SLOT_BASE):GetName()), better = Nice(data:GetMorphData(slot):GetName()),
        icon = data:GetMorphData(slot):GetIcon(), number = data:GetMorphData(slot):GetAbilityId(), cost = data:GetSkillPointCostMultiplier() or 1,
    }
    local names = { Nice(one and one:GetName()), Nice(data:GetMorphData(MORPH_SLOT_MORPH_2):GetName()) }
    local turned = one and one:GetAbilityId() == entry[5]
    local function Words(text) return (text:gsub("{(%d)}", function(n) return names[turned and 3 - n or tonumber(n)] end)) end
    s.why, s.what = Words(s.why), Words(s.what)
    s.of = "morph of " .. s.name .. (pick == 0 and " beside " or " instead of ") .. names[slot == MORPH_SLOT_MORPH_1 and 2 or 1]
    s.can = s.bought or s.open
    if s.morphed then
        local now = data:GetMorphData(points:GetMorphSlot())
        s.now, s.other = Nice(now:GetName()), points:GetMorphSlot() ~= slot
        s.icon, s.number = now:GetIcon(), now:GetAbilityId()
        if s.other then s.what = Words(What(want == entry[1] and entry[5] or entry[1])) end
    end
    S.skills[entry[1]] = s
    return s
end

local function Title(s) return s.now or s.name end

local function Wait(line, rank, level)
    if not line:IsAvailable() then
        local text = line.GetUnlockText and line:GetUnlockText() or ""
        return text ~= "" and Nice(text) or "you don't have " .. Nice(line:GetName()) .. " yet"
    end
    if rank and rank > line:GetCurrentRank() then return string.format("opens at %s %d, you have %d", Nice(line:GetName()), rank, line:GetCurrentRank()) end
    if level and level > S.level then return string.format("opens at level %d", level) end
    return "not open yet"
end
local function WaitOf(s) return Wait(s.line, s.data:GetLineRankNeededToPurchase(), s.data:GetCharacterLevelNeededToPurchase()) end

local function WeaponOn(main, off)
    local a, b = GetItemWeaponType(BAG_WORN, main), GetItemWeaponType(BAG_WORN, off)
    if a == WEAPONTYPE_NONE and b == WEAPONTYPE_NONE then return end
    if TWO[a] then return "Two Handed" elseif a == WEAPONTYPE_BOW then return "Bow" elseif a == WEAPONTYPE_HEALING_STAFF then return "Restoration Staff" elseif STAFF[a] then return "Destruction Staff" end
    return b == WEAPONTYPE_SHIELD and "One Hand and Shield" or "Dual Wield"
end

-- What stands on the real bars now, with the changes that wait in the game's window.
local function ReadBars()
    S.real, S.realLine = { {}, {} }, {}
    for bar, category in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(category)
        if hotbar then
            for _, slot in hotbar:SlotIterator() do
                local skill = slot.GetPlayerSkillData and slot:GetPlayerSkillData()
                if skill then
                    S.real[bar][skill], S.any = true, true
                    local id = skill:GetSkillLineData():GetId()
                    S.realLine[id] = S.realLine[id] or {}
                    S.realLine[id][bar] = true
                end
            end
        end
    end
end

-- The bars that we advise ----------------------------------------------------------------------------

local SUITS = {
    stamina = { ["Dual Wield"] = true, ["Two Handed"] = true, ["Bow"] = true, ["One Hand and Shield"] = true },
    magicka = { ["Destruction Staff"] = true, ["Restoration Staff"] = true },
}
local function Suits(weapon, other)
    if S.style == "tank" then return weapon == "One Hand and Shield" or other == "One Hand and Shield" end
    if S.style == "heal" then return weapon == "Restoration Staff" or other == "Restoration Staff" and weapon == "Destruction Staff" end
    return SUITS[S.resource][weapon]
end

local function PickBuild()
    local best, most, turned
    for _, b in ipairs(HUD.ADVICE.BUILDS) do
        if b[1] == S.class and b[2] == S.style and (S.style == "tank" or S.style == "heal" or b[3] == S.letter) then
            local straight = (b[5][1] == S.worn[1] and 1 or 0) + (b[6][1] == S.worn[2] and 1 or 0)
            local across = (b[5][1] == S.worn[2] and 1 or 0) + (b[6][1] == S.worn[1] and 1 or 0)
            local score = zo_max(straight, across)
            if not most or score > most then best, most, turned = b, score, across > straight end
        end
    end
    return best, turned
end

local function MakeBars()
    local build, turned = PickBuild()
    if not build then return end
    S.own = build[4]
    S.first = turned and { build[6], build[5] } or { build[5], build[6] }
    S.bars = {}
    local taken = {}
    local bars = S.level < SECOND_BAR and 1 or 2 -- how many can be used
    local function Take(id, i)
        local s = Skill(id)
        if s and i <= bars then taken[s.id] = true end
        return s
    end
    for i = 1, 2 do
        local plan = S.first[i]
        -- The weapon that is worn stays when it fits, because its line has to level as well.
        local weapon = S.worn[i] and Suits(S.worn[i], S.worn[3 - i]) and S.worn[i] or plan[1]
        S.bars[i] = { weapon = weapon, planned = plan[1], goal = {}, now = {} }
        local pool = HUD.ADVICE.POOLS[weapon] and HUD.ADVICE.POOLS[weapon][S.pool] or {}
        local wait = {}
        for n = 2, 6 do
            local entry = entries[plan[n]]
            local id = entry and entry[1]
            if weapon ~= plan[1] and lineOf[id] == plan[1] then wait[#wait + 1] = n - 1 else S.bars[i].goal[n - 1] = Take(plan[n], i) end
        end
        for _, n in ipairs(wait) do
            for _, id in ipairs(pool) do
                if not taken[id] and Skill(id) then
                    S.bars[i].goal[n] = Take(id, i)
                    break
                end
            end
        end
        S.bars[i].ult = Skill(plan.ult)
        if S.bars[i].ult and S.bars[i].ult.key == plan[1] and weapon ~= plan[1] then S.bars[i].ult = nil end
    end

    -- Skills of a class line that this character does not have now (subclassing) can't be on a bar.
    local function Mine(s) return s and (not s.line:IsClassSkillLine() or S.active[s.key]) end
    -- The best free skill of a line: first those that suit this way of playing, then any.
    local function Free(key, bar)
        local other = S.bars[3 - bar].weapon
        if key == other and key ~= S.bars[bar].weapon then return end
        for _, list in ipairs({ HUD.ADVICE.POOLS[key] and HUD.ADVICE.POOLS[key][S.pool] or {}, HUD.ADVICE.LINES[key] or {} }) do
            for _, id in ipairs(list) do
                local s = Skill(id)
                if s and s.can and Mine(s) and not taken[id] and not s.ultimate then return s end
            end
        end
    end
    local function StandIn(bar)
        local b, best, least = S.bars[bar], nil, nil
        -- First the line that has the fewest skills on this bar and still levels, the weapon among them.
        local counts = {}
        for n = 1, 5 do local s = b.now[n] if s then counts[s.key] = (counts[s.key] or 0) + 1 end end
        local lines = { b.weapon }
        for _, key in ipairs(S.classLines) do lines[#lines + 1] = key end
        for _, key in ipairs(lines) do
            local s = Free(key, bar)
            local count = (counts[key] or 0) + (S.rank[key] and S.rank[key] >= MAX_RANK and 0.5 or 0)
            if s and (not least or count < least) then best, least = s, count end
        end
        return best
    end
    S.bars[2].instead = {}
    for i = 1, bars do
        local b = S.bars[i]
        b.instead = {}
        for n = 1, 5 do
            local s = b.goal[n]
            if s and s.can and Mine(s) then b.now[n] = s end
        end
        for n = 1, 5 do
            if not b.now[n] then
                local s = StandIn(i)
                if s then
                    taken[s.id] = true
                    b.now[n], b.instead[n] = s, Mine(b.goal[n]) and b.goal[n] or nil
                end
            end
        end
    end

    -- Every line that still levels needs one skill on the bars. The least important one makes room.
    local function Counts()
        local count, weapon = {}, {}
        for i = 1, bars do
            for n = 1, 5 do
                local s = S.bars[i].now[n]
                if s then
                    count[s.key] = (count[s.key] or 0) + 1
                    if s.key == S.bars[i].weapon then weapon[i] = (weapon[i] or 0) + 1 end
                end
            end
        end
        -- An Ultimate counts as well, but only one that can be used now.
        for i = 1, bars do local u = S.bars[i].ult if u and u.can and Mine(u) then count[u.key] = (count[u.key] or 0) + 1 end end
        return count, weapon
    end
    local function MakeRoom(from, to, new)
        local count, weapon = Counts()
        for i = from, to, -1 do
            for n = 5, 1, -1 do
                local old = S.bars[i].now[n]
                local needed = old and (S.leveling[old.key] and count[old.key] == 1 or S.leveling[old.key] == nil and old.key == S.bars[i].weapon and (weapon[i] or 0) < 2)
                if not needed then
                    local b = S.bars[i]
                    b.instead[n] = b.instead[n] or old and b.goal[n] == old and old or b.instead[n]
                    b.now[n] = new
                    taken[new.id] = true
                    new.levels = true
                    return
                end
            end
        end
    end
    for _, key in ipairs(S.classLines) do
        if S.leveling[key] and (Counts())[key] == nil then
            local s = Free(key, bars)
            if s then MakeRoom(bars, 1, s) end
        end
    end
    for i = 1, bars do
        local _, weapon = Counts()
        local twice = bars == 2 and S.bars[1].weapon == S.bars[2].weapon and weapon[3 - i] -- the same line on both bars
        if not weapon[i] and not twice and (S.rank[S.bars[i].weapon] or 1) < MAX_RANK then
            local s = Free(S.bars[i].weapon, i)
            if s then MakeRoom(i, i, s) end
        end
    end
    -- The Ultimate: that of the build, else any that is open now.
    for i = 1, bars do
        local b = S.bars[i]
        local u = b.ult
        if not (u and u.can and Mine(u)) then
            b.ultLater = Mine(u) and u or nil
            b.ultNow = S.bars[3 - i].ult and S.bars[3 - i].ult.can and Mine(S.bars[3 - i].ult) and S.bars[3 - i].ult or nil
            for _, key in ipairs({ S.classLines[1] or "", S.classLines[2] or "", S.classLines[3] or "", b.weapon }) do
                for _, id in ipairs(HUD.ADVICE.LINES[key] or {}) do
                    local s = not b.ultNow and Skill(id)
                    if s and s.ultimate and s.can then b.ultNow = s end
                end
            end
        else
            b.ultNow = u
        end
    end
    S.usable = bars
end

-- Where the points go -----------------------------------------------------------------------------------

local function MakeSteps()
    local steps, later, seen, late = {}, {}, {}, {}
    local function Add(step) if step.cost > 0 then steps[#steps + 1] = step end end
    local function Later(name, icon, text, far, why)
        if late[name] then return end
        late[name] = true
        later[#later + 1] = { name = name, icon = icon, wait = text, far = far, why = why, at = #later }
    end
    local function Learn(s, why)
        if not s or seen[s.id] or s.bought then return end
        seen[s.id] = true
        if s.open then
            Add({ name = s.name, icon = s.icon, cost = s.cost, unit = s.cost, line = s.line, kind = (s.ultimate and "Ultimate" or TAGS[s.tag] or "skill") .. ", later " .. s.better, why = why or s.what, skill = s })
        else
            local far = s.line:IsAvailable() and zo_max(s.data:GetLineRankNeededToPurchase() - s.line:GetCurrentRank(), 0) or 60
            Later(s.name, s.icon, WaitOf(s), far - 10, s.what) -- a skill of the bars counts more than a passive
        end
    end
    local function Morph(s)
        if not s or not s.bought or s.morphed or seen["morph" .. s.id] then return end
        seen["morph" .. s.id] = true
        if s.ready then
            Add({ name = s.better, icon = s.data:GetMorphData(s.slot):GetIcon(), cost = s.cost, unit = s.cost, line = s.line, kind = s.of, why = s.why })
        else
            Later(s.better, s.data:GetMorphData(s.slot):GetIcon(), s.of .. ", once that has reached rank IV", 5 - (s.data:GetMorphData(MORPH_SLOT_BASE):GetCurrentRank() or 1), s.why)
        end
    end
    local spare = {}
    local function Passives(line, list, needs, quiet)
        if not line or not line:IsAvailable() then return end
        local byName, order, rest = {}, {}, {}
        for _, skill in line:SkillIterator() do if skill:IsPassive() then byName[Plain(skill:GetProgressionData(1):GetName())] = skill end end
        for _, p in ipairs(list or {}) do
            local skill = byName[Plain(p[2])]
            if skill then
                byName[Plain(p[2])] = nil
                local mine = p[1] == "*"
                for letter in pairs(S.letters) do mine = mine or p[1]:find(letter, 1, true) ~= nil end
                local group = mine and needs ~= false and order or rest
                group[#group + 1] = { skill, p[3] }
            end
        end
        local function Put(group, into)
            for _, pair in ipairs(group) do
                local skill = pair[1]
                local points = skill:GetPointAllocator()
                local have = points:IsPurchased() and points:GetSkillProgressionKey() or 0
                local to, unit = have, skill:GetSkillPointCostMultiplier() or 1
                while to < skill:GetNumRanks() and skill:GetRankData(to + 1):MeetsUnlockRequirement() and skill:MeetsLinePurchaseRequirement() do to = to + 1 end
                local show = skill:GetRankData(zo_max(to, 1))
                local name = Nice(show:GetName())
                if to > have then
                    into[#into + 1] = { name = name, icon = show:GetIcon(), cost = (to - have) * unit, unit = unit, line = line, why = pair[2],
                        kind = skill:GetNumRanks() == 1 and "passive" or to - have == 1 and string.format("passive, step %d of %d", to, skill:GetNumRanks()) or string.format("passive, step %d to %d of %d", have + 1, to, skill:GetNumRanks()) }
                elseif to < skill:GetNumRanks() and into == steps and not quiet then
                    local next = skill:GetRankData(to + 1)
                    local need = zo_max(next:GetLineRankNeededToUnlock(), to == 0 and skill:GetLineRankNeededToPurchase() or 0)
                    Later(name, next:GetIcon(), Wait(line, need, next:GetCharacterLevelNeededToUnlock()), zo_max(need - line:GetCurrentRank(), 1), pair[2])
                end
            end
        end
        Put(order, steps)
        for _, skill in line:SkillIterator() do -- passives that came after our list was made
            if skill:IsPassive() and byName[Plain(skill:GetProgressionData(1):GetName())] then rest[#rest + 1] = { skill, "We have no advice for this one yet. Read in the game's window what it does." } end
        end
        Put(rest, spare)
    end
    local P = HUD.ADVICE.PASSIVES
    -- 1. One skill of every class line and of every weapon, so that they all begin to level.
    for i = 1, S.usable do
        for n = 1, 5 do
            local s = S.bars[i].now[n]
            if s and not s.bought and (S.leveling[s.key] or s.key == S.bars[i].weapon) then
                local begun = false
                for _, skill in s.line:SkillIterator() do if not skill:IsPassive() and not skill:IsCraftedAbility() and skill:GetPointAllocator():IsPurchased() then begun = true end end
                if not begun and not seen["line" .. s.key] then
                    seen["line" .. s.key] = true
                    Learn(s, "Your first skill of " .. Nice(s.line:GetName()) .. ", so that this line begins to level. " .. s.what)
                end
            end
        end
    end
    -- 2. The skills of the bars, the most important first, then their morphs. Guild skills wait.
    local guild = {}
    local function Bar(run)
        for n = 1, 5 do
            for i = 1, S.usable do
                local s = S.bars[i].now[n]
                if s then run(s) end
            end
            if n == 2 then for i = 1, S.usable do if S.bars[i].ultNow then run(S.bars[i].ultNow) end end end
        end
    end
    local function Own(s) return s.line:IsClassSkillLine() or s.key == S.bars[1].weapon or s.key == S.bars[2].weapon end
    Bar(function(s) if Own(s) then Learn(s) else guild[#guild + 1] = s end end)
    Bar(function(s) if Own(s) then Morph(s) end end)
    for i = 1, S.usable do
        for n = 1, 5 do if S.bars[i].instead[n] and not S.bars[i].instead[n].can then Learn(S.bars[i].instead[n]) end end
        if S.bars[i].ultLater then Learn(S.bars[i].ultLater) end
    end
    -- 3. Passives of the class and of the weapons.
    for _, key in ipairs(S.classLines) do Passives(LineByKey(key), P[key]) end
    for i = 1, S.usable do if i == 1 or S.bars[2].weapon ~= S.bars[1].weapon then Passives(LineByKey(S.bars[i].weapon), P[S.bars[i].weapon]) end end
    -- 4. Armour: the weight that is worn most.
    Passives(LineByKey(S.weight), P[S.weight])
    -- 5. Race, because it always works, then the guilds.
    for _, line in SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_RACIAL):SkillLineIterator() do if line:IsAvailable() then Passives(line, P.Racial) end end
    Passives(LineByKey("Undaunted"), P["Undaunted"])
    for _, s in ipairs(guild) do Learn(s) end
    for _, s in ipairs(guild) do Morph(s) end
    for _, key in ipairs({ "Fighters Guild", "Mages Guild", "Psijic Order" }) do
        local used = false
        for i = 1, S.usable do for n = 1, 5 do if S.bars[i].now[n] and S.bars[i].now[n].key == key then used = true end end end
        Passives(LineByKey(key), P[key], used) -- they only work with a skill of the guild on the bar
    end
    -- 6. Crafting.
    for _, c in ipairs(CRAFTS) do Passives(SKILLS_DATA_MANAGER:GetCraftingSkillLineData(c[2]), HUD.ADVICE.CRAFTS[c[1]]) end
    -- 7. What is left: the two other weights of armour, and passives that hardly matter for this way of playing.
    for _, w in ipairs(WEIGHTS) do
        if w[1] ~= S.weight then
            local before = #steps
            Passives(LineByKey(w[1]), P[w[1]], nil, true)
            while #steps > before do table.insert(spare, 1, table.remove(steps)) end
        end
    end
    for _, step in ipairs(spare) do
        step.spare = true
        steps[#steps + 1] = step
    end
    table.sort(later, function(a, b) if a.far ~= b.far then return a.far < b.far end return a.at < b.at end)
    S.steps, S.later = steps, later
end

function HUD.AdvisorState() return S end -- for our tests

local function Look()
    Prepare()
    S = { lines = {}, skills = {}, active = {}, classLines = {}, rank = {}, leveling = {} }
    S.level, S.class = GetUnitLevel("player"), GetUnitClassId("player")
    local build, reason
    if HUD.MorphBuild then build, reason = HUD.MorphBuild(true) end
    S.style = Chosen() or build == "health" and "tank" or "solo"
    S.resource = Resource(S.style, build)
    S.reason = (S.style ~= "tank" and S.style ~= "heal" and build == S.resource) and reason or nil
    S.letter = S.resource == "magicka" and "M" or S.resource == "health" and "H" or "S"
    S.at = S.letter == "S" and 9 or S.letter == "M" and 11 or 13
    S.pool = S.style == "many" and 2 or S.style == "tank" and 3 or S.style == "heal" and 4 or 1
    S.letters = S.style == "tank" and { T = true } or S.style == "heal" and { H = true } or { D = true, [S.letter] = true }
    S.weight = S.style == "tank" and "Heavy Armor" or S.letter == "S" and "Medium Armor" or "Light Armor"
    for i = 1, SKILLS_DATA_MANAGER:GetNumActiveClassSkillLines() do
        local line = SKILLS_DATA_MANAGER:GetActiveClassSkillLine(i)
        for key in pairs(HUD.ADVICE.LINES) do
            if LineByKey(key) == line then
                S.active[key], S.rank[key], S.leveling[key] = true, line:GetCurrentRank(), line:GetCurrentRank() < MAX_RANK or nil
                S.classLines[#S.classLines + 1] = key
            end
        end
    end
    for _, key in ipairs({ "Dual Wield", "Two Handed", "One Hand and Shield", "Bow", "Destruction Staff", "Restoration Staff" }) do
        local line = LineByKey(key)
        S.rank[key] = line and line:GetCurrentRank() or 1
    end
    S.worn = { WeaponOn(EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND), nil }
    S.worn[2] = WeaponOn(EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF)
    S.pieces = { 0, 0, 0 }
    for _, slot in ipairs(ARMOUR_SLOTS) do
        local kind = GetItemArmorType(BAG_WORN, slot)
        for i, w in ipairs(WEIGHTS) do if kind == w[2] then S.pieces[i] = S.pieces[i] + 1 end end
    end
    S.free = SKILL_POINT_ALLOCATION_MANAGER:GetAvailableSkillPoints()
    ReadBars()
    MakeBars()
    if S.bars then MakeSteps() end
    S.missing = {}
    for _, c in ipairs(CRAFTS) do
        local line = SKILLS_DATA_MANAGER:GetCraftingSkillLineData(c[2])
        if line and not line:IsAvailable() then S.missing[#S.missing + 1] = { c, line } end
    end
end

-- The window -------------------------------------------------------------------------------------------------

local WIDTH, HEIGHT, EDGE, TOP_LIST = 760, 900, 30, 178
local ROOM, LIST = WIDTH - 2 * EDGE, HEIGHT - 178 - 76
local SOFT = 56 -- where the list goes on, it fades out over this height
local GOLD, CREAM, QUIET, GREEN, RED = { 0.96, 0.84, 0.56 }, { 0.93, 0.9, 0.82 }, { 0.68, 0.63, 0.54 }, { 0.6, 0.86, 0.5 }, { 0.95, 0.6, 0.42 }
local BIG, NORMAL, SMALL = "$(BOLD_FONT)|19|soft-shadow-thick", "$(MEDIUM_FONT)|17|soft-shadow-thin", "$(BOLD_FONT)|15|soft-shadow-thin"
local HEADING = "$(ANTIQUE_FONT)|22|soft-shadow-thick"
local window, opener
local at, rows = 1, {}
local Refresh

local function Label(parent, suffix, font, x, y, w, h, colour, align)
    HUD.Page.Own(window)
    local label = HUD.Page.Text(parent, suffix, font, x, y, w, h, align or TEXT_ALIGN_LEFT, colour[1], colour[2], colour[3])
    return label
end
local function Colour(label, c) label:SetColor(c[1], c[2], c[3], 1) end

local function Scroll(by)
    local room = zo_max(0, window.used - LIST)
    window.rolled = zo_clamp(window.rolled + by, 0, room)
    window.content:ClearAnchors()
    window.content:SetAnchor(TOPLEFT, window.view, TOPLEFT, 0, -window.rolled)
    window.thumb:SetHidden(room == 0)
    -- Soft edges where the list goes on, so that no line looks cut off.
    if window.view.SetFadeGradient then
        window.view:SetFadeGradient(1, 0, 1, zo_min(window.rolled, SOFT))
        window.view:SetFadeGradient(2, 0, -1, zo_min(room - window.rolled, SOFT))
    end
    if room > 0 then
        local size = zo_max(36, LIST * LIST / window.used)
        window.thumb:SetDimensions(4, size)
        window.thumb:ClearAnchors()
        window.thumb:SetAnchor(TOPLEFT, window.view, TOPRIGHT, 6, (LIST - size) * window.rolled / room)
    end
end

local function Row(n)
    if rows[n] then return rows[n] end
    local r = { box = WM:CreateControl(NAME .. "Row" .. n, window.content, CT_CONTROL) }
    r.back = HUD.Kit.Flat(window, r.box, "Back" .. n, ROOM, 20, { 0.85, 0.62, 0.3, 0.13 }, 3)
    r.back:SetAnchor(TOPLEFT, r.box, TOPLEFT, 0, 0)
    r.icon = WM:CreateControl(NAME .. "Icon" .. n, r.box, CT_TEXTURE)
    r.icon:SetDimensions(38, 38)
    r.icon:SetMouseEnabled(false)
    r.icon:SetDrawLayer(DL_CONTROLS)
    r.icon:SetAnchor(TOPLEFT, r.box, TOPLEFT, 8, 7)
    r.name = Label(r.box, "Name" .. n, BIG, 0, 0, 100, 24, CREAM)
    r.right = Label(r.box, "Right" .. n, SMALL, 0, 0, 100, 24, QUIET, TEXT_ALIGN_RIGHT)
    r.text = Label(r.box, "Text" .. n, NORMAL, 0, 0, 100, 0, CREAM)
    r.note = Label(r.box, "Note" .. n, SMALL, 0, 0, 100, 0, QUIET)
    for _, label in ipairs({ r.text, r.note }) do label:SetVerticalAlignment(TEXT_ALIGN_TOP) end
    rows[n] = r
    return r
end

-- lines: { head } a title, { icon, name, right, text, note, strong, colour, rightColour } an entry, { say } a sentence.
local function Fill(lines)
    local y = 0
    for n, l in ipairs(lines) do
        local r = Row(n)
        r.box:SetHidden(false)
        local x = l.icon and 56 or l.name and 8 or 2
        local wide = ROOM - x - 8
        local high = l.name and 5 or l.head and 8 or 0
        r.icon:SetHidden(not l.icon)
        if l.icon then r.icon:SetTexture(l.icon) end
        local title = l.name or l.head
        r.name:SetHidden(not title)
        r.right:SetHidden(not l.right)
        if title then
            r.name:SetFont(l.head and HEADING or BIG)
            r.name:SetText(title)
            Colour(r.name, l.head and GOLD or l.colour or CREAM)
            r.name:ClearAnchors()
            r.name:SetAnchor(TOPLEFT, r.box, TOPLEFT, x, high)
            local side = l.right and (l.head and 260 or 250) or 0
            r.name:SetDimensions(wide - side, l.head and 28 or 24)
            if l.right then
                r.right:SetText(l.right)
                Colour(r.right, l.rightColour or QUIET)
                r.right:ClearAnchors()
                r.right:SetAnchor(TOPRIGHT, r.box, TOPRIGHT, -8, high)
                r.right:SetDimensions(side - 6, l.head and 28 or 24)
            end
            high = high + (l.head and 32 or 25)
        end
        for _, part in ipairs({ { r.text, l.text or l.say, l.say and (l.colour or CREAM) or CREAM }, { r.note, l.note, l.noteColour or QUIET } }) do
            local label, text = part[1], part[2]
            label:SetHidden(not text)
            if text then
                label:ClearAnchors()
                label:SetAnchor(TOPLEFT, r.box, TOPLEFT, x, high)
                label:SetDimensions(wide, 0) -- free, so that the text decides
                label:SetText(text)
                Colour(label, part[3])
                local tall = zo_ceil(label:GetTextHeight())
                label:SetHeight(tall + 2)
                high = high + tall + 3
            end
        end
        high = zo_max(high + 4, l.icon and 52 or 0)
        r.back:SetHidden(not l.strong)
        r.back:SetDimensions(ROOM, high)
        r.box:SetDimensions(ROOM, high)
        r.box:ClearAnchors()
        r.box:SetAnchor(TOPLEFT, window.content, TOPLEFT, 0, y)
        y = y + high + (l.name and 5 or 3)
    end
    for n = #lines + 1, #rows do rows[n].box:SetHidden(true) end
    window.used = y
    window.content:SetDimensions(ROOM, zo_max(y, LIST))
    Scroll(0)
end

-- The pages --------------------------------------------------------------------------------------------------

local function Idle() -- lines that still level but have no skill on the real bars
    local out = {}
    if not S.any then return out end
    for _, key in ipairs(S.classLines) do
        local line = LineByKey(key)
        if S.leveling[key] and not S.realLine[line:GetId()] then out[#out + 1] = Nice(line:GetName()) .. " gets no experience: none of its skills is on your two bars." end
    end
    for i = 1, S.level < SECOND_BAR and 1 or 2 do
        local line = S.worn[i] and LineByKey(S.worn[i])
        if line and S.rank[S.worn[i]] < MAX_RANK and not (S.realLine[line:GetId()] and (S.realLine[line:GetId()][i] or S.worn[1] == S.worn[2])) then
            out[#out + 1] = string.format("%s: put one of its skills on your %s bar, where you carry it.", Nice(line:GetName()), i == 1 and "first" or "second")
        end
    end
    return out
end

local function PagePoints(L)
    local idle = Idle()
    for i, text in ipairs(idle) do
        if i == 1 then L[#L + 1] = { head = "Not leveling now" } end
        L[#L + 1] = { say = text, colour = RED }
    end
    if #S.missing > 0 then
        L[#L + 1] = { say = string.format("You have not picked up %s yet. The page Crafting says where.", #S.missing == 1 and Nice(S.missing[1][2]:GetName()) or #S.missing .. " of the seven professions"), colour = RED }
    end
    local left, shown, titled = S.free, 0, nil
    for _, step in ipairs(S.steps) do
        local now = left >= step.unit
        if not now and shown >= 8 then break end
        local group = now and "now" or "next"
        if step.spare and now then group = "spare" end
        if group ~= titled then
            titled = group
            L[#L + 1] = { head = group == "now" and "Put your points here now, from top to bottom" or group == "spare" and "Points to spare" or S.free > 0 and "After that" or "Your next points" }
        end
        shown = shown + 1
        local can = now and zo_min(zo_floor(left / step.unit), step.cost / step.unit) * step.unit or 0
        left = now and left - can or 0
        local cost = now and can < step.cost and string.format("%d of %s now", can, Points(step.cost)) or Points(step.cost)
        L[#L + 1] = { icon = step.icon, name = step.name, right = cost, rightColour = now and GREEN or QUIET, text = step.why, note = Nice(step.line:GetName()) .. ", " .. step.kind, strong = now and group == "now" }
        if shown >= 40 then break end
    end
    if #S.steps == 0 then L[#L + 1] = { say = "Nothing to buy at the moment. Play on, and the next skills open by themselves." } end
    for i = 1, zo_min(6, #S.later) do
        local l = S.later[i]
        if i == 1 then L[#L + 1] = { head = "Opens soon" } end
        L[#L + 1] = { icon = l.icon, name = l.name, colour = QUIET, text = l.why, note = l.wait:gsub("^%l", string.upper) }
    end
    L[#L + 1] = { say = "The order: skills of your class and weapons, then their passives, armour, race, guilds, crafting. You can take points back later, so nothing is final.", colour = QUIET }
end

local function PageBars(L)
    if next(S.leveling) then
        L[#L + 1] = { say = "A skill levels its line from either bar, even if you never press it. So one skill of each class line is enough, and one of each weapon on the bar of that weapon." }
    else
        L[#L + 1] = { say = "Your class lines are all at 50, so the bars no longer hold a skill only for leveling." }
    end
    for i = 1, 2 do
        local b = S.bars[i]
        local weapon = LineByKey(b.weapon)
        L[#L + 1] = { head = (i == 1 and "First bar: " or "Second bar: ") .. Nice(weapon and weapon:GetName() or b.weapon), right = i == 2 and S.level < SECOND_BAR and "opens at level 15" or nil }
        if i > S.usable then L[#L + 1] = { say = "Its skills show here once you have it. Until then the first bar holds one skill of each line." } end
        local function One(s, instead)
            local state, colour
            if S.real[i][s.data] then state, colour = "on this bar", GREEN
            elseif s.bought then state, colour = "learned, put it here", GOLD
            else state = "to learn: " .. Points(s.cost) end
            local notes = { Nice(s.line:GetName()) .. (TAGS[s.tag] and ", " .. (s.ultimate and "Ultimate" or TAGS[s.tag]) or "") }
            if not s.morphed then notes[#notes + 1] = "Later choose " .. s.better end
            if s.other then notes[#notes + 1] = "We would choose " .. s.better end
            if S.usable == 2 then
                local both = 0
                for k = 1, 2 do for m = 1, 5 do if S.bars[k].now[m] == s then both = both + 1 end end end
                if both == 2 then notes[#notes + 1] = "It has to be on both bars, or it goes away when you swap" end
            end
            if s.levels then notes[#notes + 1] = "Here so that its line levels" .. (instead and ". Later, use " .. instead.name or "")
            elseif instead then notes[#notes + 1] = "Until you have " .. instead.name .. ": " .. WaitOf(instead):gsub("%.$", "") end
            L[#L + 1] = { icon = s.icon, name = Title(s), right = state, rightColour = colour, text = s.what, note = table.concat(notes, ". ") .. "." }
        end
        for n = 1, 5 do if b.now[n] then One(b.now[n], b.instead[n]) end end
        if b.ultNow then One(b.ultNow, b.ultLater) end
    end
end

local function PageCombo(L)
    local groups = {}
    for i = S.usable, 1, -1 do -- the second bar first: that is where a fight begins
        for n = 1, 5 do
            local s = S.bars[i].now[n]
            if s then
                groups[s.tag] = groups[s.tag] or {}
                local known
                for _, have in ipairs(groups[s.tag]) do known = known or have.s == s end
                if not known then table.insert(groups[s.tag], { s = s, bar = i }) end
            end
        end
    end
    -- One main attack is enough: that of the first bar. The others only fill a place or level a line.
    local spare = {}
    local main = groups.spam
    if main and #main > 1 then
        local best = 1
        for i, g in ipairs(main) do if g.bar == 1 then best = i break end end
        for i, g in ipairs(main) do if i ~= best then spare[#spare + 1] = g end end
        groups.spam, groups.spare = { main[best] }, spare
    end
    local number = 0
    local function Step(title, tags, text)
        local list = {}
        for _, tag in ipairs(tags) do for _, g in ipairs(groups[tag] or {}) do list[#list + 1] = g end end
        if #list == 0 then return end
        number = number + 1
        L[#L + 1] = { head = number .. ". " .. title }
        L[#L + 1] = { say = text }
        for _, g in ipairs(list) do
            local long = GetAbilityDuration(g.s.number) or 0
            L[#L + 1] = { icon = g.s.icon, name = Title(g.s), right = (S.usable == 2 and (g.bar == 1 and "first bar" or "second bar") or "") .. (long >= 4000 and long < 120000 and string.format("%slasts %d s", S.usable == 2 and ", " or "", zo_round(long / 1000)) or "") }
        end
    end
    if S.style == "tank" then
        Step("Make them attack you", { "taunt" }, "Use it on the strongest enemy first, and again before it ends.")
        Step("Protect yourself", { "guard", "boost" }, "Press again when they run out. Block the heavy hits.")
        Step("Weaken and hold the enemies", { "jump", "area", "dot", "stop", "spam", "burst" }, "Keep them together in front of you, away from your friends.")
    elseif S.style == "heal" then
        Step("Before it gets dangerous", { "boost", "guard", "area", "dot", "pet" }, "Keep these running from the start of the fight.")
        Step("Heal", { "heal" }, "First the heals that last, on the ground where your group stands. Then the quick ones for whoever is hurt.")
        Step("When all are well", { "jump", "spam", "exec", "burst", "stop" }, "Help with the damage.")
    else
        Step("Make yourself stronger", { "boost", "pet", "guard" }, "Start with these, and press again when they run out.")
        Step("Reach the enemy", { "jump" }, "A good first hit, and later when an enemy is far away.")
        Step("Put lasting damage on the enemies", { "area", "dot" }, "It works on while you do other things. Renew it when it ends.")
        Step("Attack", { "spam" }, "A light attack, then the skill, again and again. This is what you do most of the time.")
        if not groups.spam then
            number = number + 1
            L[#L + 1] = { head = number .. ". Attack" }
            L[#L + 1] = { say = "Light attacks between your other skills." }
        end
        Step("Hit hard", { "burst" }, "Use these whenever they are ready.")
        for _, g in ipairs(groups.burst or {}) do
            if g.s.key == "Assassination" and not g.s.ultimate then L[#L + 1] = { say = "Your light attacks load " .. Title(g.s) .. ". When it glows, press it again, and it fires a strong arrow.", colour = QUIET } end
        end
        Step("Finish", { "exec" }, "Instead of your main attack, once the enemy has little health left.")
        Step("Stop them", { "stop", "taunt" }, "When you need a moment of air.")
    end
    if S.style ~= "heal" then Step("When you are hurt", { "heal" }, "Press it early, not at the last moment.") end
    Step("When you run dry", { "gain" }, "These give you Magicka or Stamina back. A full heavy attack does too.")
    Step("No need to press", { "spare" }, "They fill a free place for now, or are there so that their line levels.")
    local u = S.bars[1].ultNow
    if u then
        number = number + 1
        L[#L + 1] = { head = number .. ". Ultimate" }
        L[#L + 1] = { icon = u.icon, name = Title(u), text = u.what }
    end
end

local function PageGear(L)
    L[#L + 1] = { head = "Weapons" }
    for i = 1, 2 do
        local b = S.bars[i]
        local carry = S.worn[i]
        local text
        if not carry then text = "You carry nothing here yet."
        elseif carry ~= b.weapon then text = "You carry " .. carry .. ", which does not suit this way of playing."
        elseif b.weapon ~= b.planned then text = "You carry this, and it suits you. The builds we follow use " .. b.planned .. " here."
        else text = "You carry this, and it is what the builds use." end
        L[#L + 1] = { name = (i == 1 and "First bar: " or "Second bar: ") .. b.weapon, right = "line at " .. S.rank[b.weapon], text = text, note = i == 2 and S.level < SECOND_BAR and "The second bar opens at level 15." or nil }
    end
    local main
    for i, w in ipairs(WEIGHTS) do if w[1] == S.weight then main = i end end
    L[#L + 1] = { head = "Armour: five " .. WEIGHTS[main][3] .. ", one of each other weight" }
    L[#L + 1] = { say = "That way all three armour lines level. It stays good later: Undaunted Mettle gives more health, Magicka and Stamina for each weight you wear." }
    for i, w in ipairs(WEIGHTS) do
        local line, want = LineByKey(w[1]), i == main and 5 or 1
        local have, done = S.pieces[i], nil
        done = have == want or i ~= main and have > 0 and S.pieces[main] >= 5
        L[#L + 1] = { name = string.format("%s: %d of %d", (w[3]:gsub("^%l", string.upper)), have, want), right = line and "line at " .. line:GetCurrentRank() or nil, colour = done and GREEN or have < want and RED or CREAM,
            text = have < want and string.format("Put on %d more %s %s.", want - have, w[3], want - have == 1 and "piece" or "pieces") or have > want and string.format("Change %d of these for the weight that is missing.", have - want) or nil }
    end
    L[#L + 1] = { head = "Class lines" }
    for _, key in ipairs(S.classLines) do
        local line = LineByKey(key)
        local on = S.realLine[line:GetId()] ~= nil
        L[#L + 1] = { name = Nice(line:GetName()), right = "at " .. S.rank[key] .. (S.leveling[key] and "" or ", complete"), colour = (on or not S.leveling[key]) and GREEN or RED,
            text = S.leveling[key] and (on and "Levels, because a skill of it is on your bars." or "Put one of its skills on either bar, so that it levels.") or nil }
    end
    L[#L + 1] = { head = "Guilds and other lines" }
    local list = { S.style == "solo" and "Fighters Guild" or "Undaunted" }
    for _, key in ipairs(GUILDS) do if key ~= list[1] then list[#list + 1] = key end end
    list[#list + 1] = "Assault"
    local WHY = { ["Fighters Guild"] = "Gives damage and a strong Ultimate.", ["Mages Guild"] = "Good for builds with Magicka. Its books level it.", ["Undaunted"] = "Worth it for everyone, for Undaunted Mettle.", ["Psijic Order"] = "Needs its own story first. No hurry.", ["Assault"] = "Has Vigor, the best heal for Stamina, from the Alliance War." }
    for _, key in ipairs(list) do
        local line = LineByKey(key)
        if line then
            local have = line:IsAvailable()
            local how = not have and line:GetUnlockText() or ""
            L[#L + 1] = { name = Nice(line:GetName()), right = have and "at " .. line:GetCurrentRank() or "not yet", rightColour = have and GREEN or RED, text = not (have and key == "Psijic Order") and WHY[key] or nil, note = how ~= "" and Nice(how) or nil }
        end
    end
end

local function PageCraft(L)
    if #S.missing > 0 then
        L[#L + 1] = { head = "Still to pick up" }
        for _, m in ipairs(S.missing) do
            local c, line = m[1], m[2]
            local station = HUD.ADVICE.CRAFTS[c[1]].station
            local text = c[1] == "Jewelry Crafting" and "Use " .. station .. " once, for example in Alinor on Summerset. You need access to Summerset." or "Use " .. station .. " once. Every large city has one."
            local writs = c[3] == "Millenith" and "For daily writs: Millenith in the Fighters Guild teaches you, from level 6." or c[3] and "For daily writs: Danel Telleno in the Mages Guild teaches you, from level 6." or "For daily writs: Felarian in Alinor teaches you."
            local own = line:GetUnlockText() or ""
            L[#L + 1] = { name = Nice(line:GetName()), right = "you should pick this up", rightColour = RED, colour = RED, text = text, note = (own ~= "" and Nice(own):gsub("%.$", "") .. ". " or "") .. writs }
        end
    else
        L[#L + 1] = { say = "You have all seven professions.", colour = GREEN }
    end
    L[#L + 1] = { head = "Your professions" }
    L[#L + 1] = { say = "Points for crafting come after those for fighting. The first passive of each lets you use better materials, so take it when you reach that level." }
    for _, c in ipairs(CRAFTS) do
        local line = SKILLS_DATA_MANAGER:GetCraftingSkillLineData(c[2])
        if line and line:IsAvailable() then
            local step
            for _, s in ipairs(S.steps) do if s.line == line and not step then step = s end end
            L[#L + 1] = { icon = step and step.icon, name = Nice(line:GetName()), right = "at " .. line:GetCurrentRank(), text = step and "Next: " .. step.name .. ". " .. step.why or "No point to spend here now.", note = step and step.kind .. ", " .. Points(step.cost) or nil }
        end
    end
end

local PAGES = { { "Next points", PagePoints }, { "Bars", PageBars }, { "Combo", PageCombo }, { "Gear", PageGear }, { "Crafting", PageCraft } }

function Refresh(keep)
    if not window or window:IsHidden() then return end
    Look()
    for i, b in ipairs(window.styles) do b.mark:SetHidden(STYLES[i].key ~= S.style) end
    for i, b in ipairs(window.pages) do b.mark:SetHidden(i ~= at) end
    local style
    for _, s in ipairs(STYLES) do if s.key == S.style then style = s end end
    window.about:SetText(string.format("For %s%s. You have %s to spend.", style.about, S.style ~= "tank" and S.style ~= "heal" and ", " .. BUILD_NAMES[S.resource] .. " build" or "", S.free == 0 and "no skill point" or S.free == 1 and "1 skill point" or S.free .. " skill points"))
    local lines = {}
    if S.bars then PAGES[at][2](lines) else lines[1] = { say = "We have no advice for this class yet." } end
    if not keep then window.rolled = 0 end
    Fill(lines)
    local foot = S.own and "Skills: our own choice, made from what each skill does." or "Skills: from the builds of Alcast HQ. Reasons in our own words."
    if GetAPIVersion() > HUD.ADVICE.API then foot = foot .. " Written for Update 51, and the game has changed since." end
    window.foot:SetText(foot .. " It only advises, you decide.")
end

local waiting
local function RefreshSoon()
    if waiting or not window or window:IsHidden() then return end
    waiting = true
    zo_callLater(function()
        waiting = nil
        Guard(Refresh)(true)
    end, 150)
end

local function Mark(button, width)
    button.mark = HUD.Kit.Flat(window, button, button:GetName():gsub(NAME, "") .. "Mark", width - 30, 3, { 0.96, 0.72, 0.3, 1 }, 5)
    button.mark:SetAnchor(BOTTOM, button, BOTTOM, 0, 1)
    button.mark:SetHidden(true)
    if button.label then button.label:SetFont(SMALL) end -- the ends of the stone are pointed, and the words stay clear of them
end

local function Create()
    window = WM:CreateTopLevelWindow(NAME)
    window:SetHidden(true)
    window:SetMouseEnabled(true)
    window:SetDrawTier(DT_MEDIUM)
    window:SetDimensions(WIDTH, HEIGHT)
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    window.spot = WM:CreateControl(NAME .. "Spot", GuiRoot, CT_CONTROL)
    window.spot:SetDimensions(2, 2)
    window.rolled, window.used = 0, 0
    HUD.Page.Own(window)
    if HUD.Look then
        local place = { layer = DL_BACKGROUND, level = 0 }
        local border = HUD.Look.Border(NAME .. "Look", window, place, 0.8)
        border:SetAnchorFill(window)
        HUD.Look.Ground(border, NAME .. "LookGround", place, 0, 5)
        window.look = border
    else
        local ground = HUD.Kit.Flat(window, window, "Ground", WIDTH, HEIGHT, { 0.035, 0.032, 0.028, 0.97 }, 0)
        ground:SetAnchorFill(window)
    end
    Label(window, "Title", "$(ANTIQUE_FONT)|28|soft-shadow-thick", 0, 24, WIDTH, 34, GOLD, TEXT_ALIGN_CENTER):SetText("Skill advisor")
    window.about = Label(window, "About", SMALL, EDGE, 56, ROOM, 22, QUIET, TEXT_ALIGN_CENTER)
    window.styles, window.pages = {}, {}
    local wide, x = { 132, 140, 166, 121, 121 }, EDGE -- as wide as the words need
    for i, s in ipairs(STYLES) do
        local b = HUD.Kit.Button(window, window, "Style" .. i, s.name, wide[i], function()
            HUD.sv.advisorStyle = HUD.sv.advisorStyle or {}
            HUD.sv.advisorStyle[GetCurrentCharacterId()] = s.key
            Guard(Refresh)()
        end)
        b:SetAnchor(TOPLEFT, window, TOPLEFT, x, 86)
        x = x + wide[i] + 5
        if HUD.Look and HUD.Look.Button then HUD.Look.Button(b, true) end
        Mark(b, wide[i])
        window.styles[i] = b
    end
    for i, p in ipairs(PAGES) do
        local b = HUD.Kit.Button(window, window, "Page" .. i, p[1], 136, function()
            at = i
            Guard(Refresh)()
        end)
        b:SetAnchor(TOPLEFT, window, TOPLEFT, EDGE + (i - 1) * 141, 128)
        if HUD.Look and HUD.Look.Button then HUD.Look.Button(b) end
        Mark(b, 136)
        window.pages[i] = b
    end
    window.padTurn = function(by) -- the shoulder buttons of a controller turn the pages
        at = (at - 1 + by) % #PAGES + 1
        Guard(Refresh)()
    end
    window.view = WM:CreateControl(NAME .. "View", window, CT_SCROLL)
    window.view:SetDimensions(ROOM, LIST)
    window.view:SetAnchor(TOPLEFT, window, TOPLEFT, EDGE, TOP_LIST)
    window.view:SetMouseEnabled(true)
    window.view:SetHandler("OnMouseWheel", function(_, delta) Scroll(-delta * 60) end)
    window.content = WM:CreateControl(NAME .. "Content", window.view, CT_CONTROL)
    window.content:SetDimensions(ROOM, LIST)
    window.thumb = HUD.Kit.Flat(window, window, "Thumb", 4, 40, { 0.75, 0.58, 0.33, 0.8 }, 3)
    window.foot = Label(window, "Foot", SMALL, EDGE, HEIGHT - 62, ROOM, 40, QUIET, TEXT_ALIGN_CENTER)
    window.close = Label(window, "Close", "$(BOLD_FONT)|20|soft-shadow-thin", WIDTH - 52, 24, 28, 28, QUIET, TEXT_ALIGN_CENTER)
    window.close:SetText("X")
    window.close:SetMouseEnabled(true)
    HUD.Look.CloseSign(window.close, 36)
    window.close.padSkip = true
    window.close:SetHandler("OnMouseUp", function(_, _, inside)
        if not inside then return end
        HUD.sv.advisorOpen = false
        HUD.PlaceAdvisor()
    end)
end

-- With the mouse: beside the game's skills window ---------------------------------------------------------------

local over -- the button was pressed although there is no room beside the skills

local function CreateOpener()
    opener = WM:CreateTopLevelWindow(NAME .. "Opener")
    opener:SetHidden(true)
    opener:SetDrawTier(DT_MEDIUM)
    opener:SetDimensions(170, 32)
    opener.button = HUD.Kit.Button(opener, opener, "Button", "Skill advisor", 170, function()
        HUD.sv.advisorOpen, over = true, true
        HUD.PlaceAdvisor()
    end)
    opener.button:SetAnchor(TOPLEFT, opener, TOPLEFT, 0, 0)
    if HUD.Look and HUD.Look.Button then HUD.Look.Button(opener.button, true) end
end

local TOP_BAR, BOTTOM_BAR, GAP, BEST, LEAST = 75, 75, 26, 1, 0.7

-- Left and right end of what the game shows there, its own advisor included, and the height of the skills.
local function Taken()
    local left, right = ZO_Skills:GetLeft(), ZO_Skills:GetRight()
    for _, name in ipairs({ "ZO_SkillsAdvisor_Keyboard_TopLevel", "ZO_SkillsAdvisor_SkillBuildSelection_Keyboard_TopLevel" }) do
        local other = _G[name]
        if other and not other:IsHidden() then left, right = zo_min(left, other:GetLeft()), zo_max(right, other:GetRight()) end
    end
    return left, right, ZO_Skills:GetTop(), ZO_Skills:GetBottom()
end

-- Beside the skills, wherever they were dragged to: at the left, and at the right when the left has no
-- room. Never over the edge of the screen. Without room on either side only the button stays, and when it
-- is pressed, the window lies over the skills.
local function Put(left, right, top, bottom)
    local wide, high = GuiRoot:GetDimensions()
    local tall = (high - TOP_BAR - BOTTOM_BAR) / (HEIGHT + 40)
    local atLeft, atRight = zo_min(BEST, (left - GAP - 18) / WIDTH, tall), zo_min(BEST, (wide - right - GAP - 18) / WIDTH, tall)
    local onRight = atLeft < LEAST and atRight > atLeft
    local size = onRight and atRight or atLeft
    local room = size >= LEAST
    if not room then size = zo_min(BEST, tall) end
    window:SetScale(size)
    local x = onRight and right + GAP or left - GAP
    if not room then x = onRight and wide - 18 - WIDTH * size or 18 + WIDTH * size end
    -- As high as the skills are, as far as the screen allows. The crest stands above the window.
    local half = HEIGHT * size / 2
    local y = zo_clamp((top + bottom) / 2 - 32, zo_min(TOP_BAR + 20 * size + half, high / 2), zo_max(high - BOTTOM_BAR - half - 20 * size, high / 2))
    -- A distance would grow with the scale of the window, so it hangs on a point of its own.
    window.spot:ClearAnchors()
    window.spot:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
    window:ClearAnchors()
    window:SetAnchor(onRight and LEFT or RIGHT, window.spot, CENTER, 0, 0)
    -- The button, at the side with more room for it.
    local beside = left - GAP - 170
    if beside < 10 and wide - right > left then beside = right + GAP end
    opener:ClearAnchors()
    opener:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, zo_clamp(beside, 10, wide - 180), zo_clamp(top, 28, high - 110))
    local open = HUD.sv.advisorOpen ~= false and (room or over)
    local opened = open and window:IsHidden()
    window.close:SetHidden(false)
    window:SetHidden(not open)
    opener:SetHidden(open)
    return opened
end

-- Dragging the skills moves both along. Our own movable windows move the game's panels, so we look where they are.
local where = {}
local function Follow()
    local left, right, top, bottom = Taken()
    if not left or not top or left == where[1] and right == where[2] and top == where[3] and bottom == where[4] then return end
    where[1], where[2], where[3], where[4] = left, right, top, bottom
    local opened = Put(left, right, top, bottom)
    if opened then Refresh() end
    return opened
end

local function Place()
    if not HUD.advisorReady then return end
    local on = not HUD.IsPad() and HUD.sv.advisor ~= false and not ZO_Skills:IsHidden()
    if not on then
        over = nil
        if opener then opener:SetHidden(true) end
        if window then
            window.spot:SetHandler("OnUpdate", nil)
            if not (HUD.IsPad() and window.padBefore) then window:SetHidden(true) end
        end
        return
    end
    if not window then Create() end
    if not opener then CreateOpener() end
    where[1] = nil
    local fresh = Follow()
    window.spot:SetHandler("OnUpdate", Guard(Follow))
    if not fresh and not window:IsHidden() then Refresh() end
end
HUD.PlaceAdvisor = Guard(Place)

-- With a controller, or by the typed command ----------------------------------------------------------------------

function HUD.ShowAdvisor()
    Guard(function()
        if not HUD.advisorReady then return end
        if HUD.IsPad() then
            if not window then Create() end
            window.close:SetHidden(true)
            HUD.ShowWindow(window)
            Refresh()
        else
            HUD.sv.advisorOpen = true
            if ZO_Skills:IsHidden() then SCENE_MANAGER:Show("skills") else HUD.PlaceAdvisor() end
        end
    end)()
end

function HUD.OnAdvisorCommand()
    HUD.sv.advisor = HUD.sv.advisor == false
    HUD.PlaceAdvisor()
end

-- Called at the start, and safe to call twice.
function HUD.InitAdvisor()
    if HUD.advisorReady or not HUD.ADVICE or not SKILLS_DATA_MANAGER or not ZO_Skills then return end
    HUD.advisorReady = true
    -- The game sets its windows up while it shows them, so we wait a moment.
    local function Soon() zo_callLater(HUD.PlaceAdvisor, 30) end
    for _, control in ipairs({ ZO_Skills, ZO_SkillsAdvisor_Keyboard_TopLevel or false, ZO_SkillsAdvisor_SkillBuildSelection_Keyboard_TopLevel or false }) do
        if control then
            control:SetHandler("OnEffectivelyShown", Soon, NAME)
            control:SetHandler("OnEffectivelyHidden", Soon, NAME)
        end
    end
    for _, name in ipairs({ "FullSystemUpdated", "SkillLineUpdated", "SkillLineAdded", "SkillProgressionUpdated" }) do SKILLS_DATA_MANAGER:RegisterCallback(name, RefreshSoon) end
    for _, name in ipairs({ "SkillPointsChanged", "PurchasedChanged", "SkillProgressionKeyChanged" }) do SKILL_POINT_ALLOCATION_MANAGER:RegisterCallback(name, RefreshSoon) end
    ACTION_BAR_ASSIGNMENT_MANAGER:RegisterCallback("SlotUpdated", RefreshSoon)
    EM:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, RefreshSoon)
    EM:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    if GAMEPAD_SKILLS_ROOT_SCENE then
        local strip = { alignment = KEYBIND_STRIP_ALIGN_LEFT, { name = "Our skill advisor", keybind = "UI_SHORTCUT_QUINARY", callback = function() HUD.ShowAdvisor() end, visible = function() return HUD.sv.advisor ~= false end } }
        GAMEPAD_SKILLS_ROOT_SCENE:RegisterCallback("StateChange", Guard(function(_, state)
            if state == SCENE_SHOWING then KEYBIND_STRIP:AddKeybindButtonGroup(strip) elseif state == SCENE_HIDDEN then KEYBIND_STRIP:RemoveKeybindButtonGroup(strip) end
        end))
    end
end
