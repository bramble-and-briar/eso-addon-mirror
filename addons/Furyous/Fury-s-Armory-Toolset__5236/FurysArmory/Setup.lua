-- Fury's Armory Toolset: Set up my bases.
--   A guide window that makes the bases for the player. The addon does every step the game lets an
--   addon do; the player only does what it can't: walk to a mundus stone, do a curse quest, and
--   answer the yes/no questions for gold or for overwriting an armory slot.

local A = FurysArmory
A.setupInner = {}   -- what the Setup files share
local I = A.setupInner

-- A name for a base in an armory slot: "B3 Vamp Thief". (Until this sat in ArmoryStyle.lua, Armory
-- style itself lives in Fury's Quality of Life, which asks for this name when both addons are on.)
local CURSE_SHORT = { [CURSE_TYPE_VAMPIRE] = GetString(SI_FURYSARMORY_VAMP), [CURSE_TYPE_WEREWOLF] = "WW" }
local function BaseNumber(buildIndex)
    local own = tonumber(string.match(GetArmoryBuildName(buildIndex) .. " ", "^B(%d+) "))
    if own then return own end
    local used = {}
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if b ~= buildIndex then
            local n = tonumber(string.match(GetArmoryBuildName(b) .. " ", "^B(%d+) "))
            if n then used[n] = true end
        end
    end
    local n = 1
    while used[n] do n = n + 1 end
    return n
end

function A.SuggestBuildName(buildIndex)
    local limit = MAX_ARMORY_BUILD_NAME_LENGTH or 20
    local parts = { "B" .. BaseNumber(buildIndex), CURSE_SHORT[GetArmoryBuildCurseType(buildIndex)] or GetString(SI_FURYSARMORY_CLEAN) }
    local stones = {}
    for i, stone in ipairs(A.SlotMundus(buildIndex)) do
        stones[i] = string.gsub(A.StoneName(stone), "^[Tt]he ", "")
    end
    if #stones > 0 then parts[#parts + 1] = table.concat(stones, "/") end
    return LibFury.Cut(table.concat(parts, " "), limit)
end

local function T() return A.Theme end
local function Clean(text) return zo_strformat("<<1>>", text or "") end

local EVENTS = A.name .. "Setup"
local RESPEC_GAP_MS = 7000     -- the same gap Load.lua waits after a respec or an armory load
local MAX_BUTTONS = 5
local buttons = {}
-- I.busy: what the addon is doing right now: "restore", "save" or "clear"
-- I.job: the running clear of points
local autoFailed = {}   -- armory slots the game refused to load: no more tries by itself (the button still works)

local function S() return A.Char().setup end

local function CooldownLeft(gap)
    -- The game's own armory cooldown counts too (a save starts it)
    local armory = GetArmoryOperationsCooldownRemaining()
    local last = A.SV().lastRespecMs
    if not last then return armory end
    local since = GetGameTimeMilliseconds() - last
    if since < 0 then return armory end
    return zo_max(armory, (gap or RESPEC_GAP_MS) - since)
end

-- The respec's Skills window ends the armory interaction while the armory list can still show, so the
-- armory counts as open only while the game still links you to it.
local function ArmoryOpen() return ARMORY_KEYBOARD_FRAGMENT:IsShowing() and GetInteractionType() == INTERACTION_ARMORY end
local function SlotName(b)
    local name = Clean(GetArmoryBuildName(b))
    if name == "" then name = GetString(SI_FURYSARMORY_ARMORY) .. b end
    return name
end

-- An armory slot never saved: no curse, no mundus, no skills, no attributes, no gear.
local function IsBlankSlot(b)
    if GetArmoryBuildCurseType(b) ~= CURSE_TYPE_NONE or #A.SlotMundus(b) > 0 then return false end
    if A.SlotSkillPoints(b) > 0 then return false end
    for _, attr in ipairs(A.ATTRS) do
        if GetArmoryBuildAttributeSpentPoints(b, attr) > 0 then return false end
    end
    for _, slot in ipairs(A.GEAR) do
        if GetArmoryBuildEquipSlotInfo(b, slot) == ARMORY_BUILD_EQUIP_SLOT_STATE_VALID then return false end
    end
    return true
end

-- An armory slot that holds this curse now (nil when none does).
-- (A never saved slot counts for Clean: loading it takes everything off, the curse too.)
local function CurseSource(curse)
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if GetArmoryBuildCurseType(b) == curse then return b end
    end
end

local function HoldsBase(b, base)
    return GetArmoryBuildCurseType(b) == base.curse and A.MundusText(A.SlotMundus(b)) == A.MundusText(base.mundus)
end

-- An armory slot with this curse and this mundus (loading it gives both), or nil.
local function BothSource(base)
    if #(base.mundus or {}) == 0 then return nil end
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if HoldsBase(b, base) then return b end
    end
end

-- An armory slot with this curse and nothing spent (and this mundus, when one is given). Loading it
-- clears skills, attributes and champion points at no cost (a respec from the addon costs gold).
local function EmptySource(curse, mundus)
    local want = mundus and A.MundusText(mundus)
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if GetArmoryBuildCurseType(b) == curse and A.SlotSkillPoints(b) == 0
           and (not want or A.MundusText(A.SlotMundus(b)) == want) then
            local spent = 0
            for _, attr in ipairs(A.ATTRS) do spent = spent + GetArmoryBuildAttributeSpentPoints(b, attr) end
            for i = 1, GetNumChampionDisciplines() do
                spent = spent + GetArmoryBuildChampionSpentPointsByDiscipline(b, GetChampionDisciplineId(i))
            end
            if spent == 0 then return b end
        end
    end
end

local function SpentAttributes()
    local n = 0
    for _, attr in ipairs(A.ATTRS) do n = n + GetAttributeSpentPoints(attr) end
    return n
end

-- Skill points spent now (class mastery apart, as the game counts it).
local function SpentSkills()
    local n = 0
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, line in typeData:SkillLineIterator() do
            if not line:IsClassMastery() then n = n + line:GetNumPointsAllocated() end
        end
    end
    return n
end

local function SpentChampion()
    local n = 0
    for i = 1, GetNumChampionDisciplines() do n = n + GetNumSpentChampionPoints(GetChampionDisciplineId(i)) end
    return n
end

-- Points saved in an armory slot (skills, attributes, champion)
local function SlotSpent(b)
    local attr, cp = 0, 0
    for _, a in ipairs(A.ATTRS) do attr = attr + GetArmoryBuildAttributeSpentPoints(b, a) end
    for i = 1, GetNumChampionDisciplines() do cp = cp + GetArmoryBuildChampionSpentPointsByDiscipline(b, GetChampionDisciplineId(i)) end
    return A.SlotSkillPoints(b), attr, cp
end

-- The plan: the bases the variations use, one armory slot each
local function MakePlan()
    local needed, order, noStone = {}, {}, {}
    for _, var in pairs(A.Char().vars) do
        local snap = var.snap
        -- a variation made from a never saved armory slot ("Blank") needs no base
        local empty = var.fromArmory and #(snap and snap.skills or {}) == 0
        -- A variation saved with no mundus doesn't get a base of its own (a mundus can't be taken off,
        -- so that base was saved with the stone you had on and doubled another one); it joins a base
        -- with its curse.
        local wanted = snap and not snap.anyBase and snap.curse ~= nil and not empty
        local stoneless = wanted and #(snap.mundus or {}) == 0
        if stoneless then noStone[#noStone + 1] = { curse = snap.curse, name = var.name } end
        local key = wanted and not stoneless and A.BaseText(snap)
        if key and not needed[key] then
            needed[key] = { curse = snap.curse, mundus = snap.mundus, names = {} }
            order[#order + 1] = needed[key]
        end
        if key then table.insert(needed[key].names, var.name) end
    end
    -- the mundus the variations use most (or the one you have on)
    local stone, most = nil, -1
    for _, base in ipairs(order) do
        if #base.names > most then stone, most = base.mundus, #base.names end
    end
    stone = stone or A.LiveMundus()
    for _, v in ipairs(noStone) do
        local home
        for _, base in ipairs(order) do
            if base.curse == v.curse and (not home or #base.names > #home.names) then home = base end
        end
        if not home then
            home = { curse = v.curse, mundus = stone, names = {} }
            order[#order + 1] = home
        end
        table.insert(home.names, v.name)
    end
    -- With two or more armory slots, a Vampire and a Werewolf base are always in the plan, on the
    -- mundus your variations use most (or the one you have on).
    local hasCurse = {}
    for _, base in ipairs(order) do hasCurse[base.curse] = true end
    for _, curse in ipairs(GetNumUnlockedArmoryBuilds() >= 2 and { CURSE_TYPE_VAMPIRE, CURSE_TYPE_WEREWOLF } or {}) do
        if not hasCurse[curse] then
            order[#order + 1] = { curse = curse, mundus = stone, names = {}, suggested = true }
        end
    end
    -- Vampire, then Werewolf (only the armory gives a curse back), then the most used first
    table.sort(order, function(a, b)
        local ac, bc = a.curse ~= CURSE_TYPE_NONE, b.curse ~= CURSE_TYPE_NONE
        if ac ~= bc then return ac end
        if ac and a.curse ~= b.curse then return a.curse == CURSE_TYPE_VAMPIRE end
        if #a.names ~= #b.names then return #a.names > #b.names end
        return A.BaseText(a) < A.BaseText(b)
    end)
    local count = GetNumUnlockedArmoryBuilds()
    local taken = {}
    local function Take(base, test)
        if base.slot then return end
        for b = 1, count do
            if not taken[b] and test(b) then
                base.slot, taken[b] = b, true
                return
            end
        end
    end
    local plan = {}
    for i, base in ipairs(order) do
        table.sort(base.names)
        plan[i] = base
    end
    -- a slot that already holds the base, then one with its curse, then a Clean one, then any
    for _, base in ipairs(plan) do
        Take(base, function(b) return HoldsBase(b, base) end)
    end
    for _, base in ipairs(plan) do
        Take(base, function(b) return GetArmoryBuildCurseType(b) == base.curse end)
    end
    for _, base in ipairs(plan) do
        Take(base, function(b) return GetArmoryBuildCurseType(b) == CURSE_TYPE_NONE end)
    end
    for _, base in ipairs(plan) do
        Take(base, function() return true end)
    end
    return plan
end

-- What each step needs, and whether it is done
local function PassiveSlots()
    local s = S()
    local list = {}
    for b = 1, GetNumUnlockedArmoryBuilds() do
        -- a slot with no skill points has no passives to read (never saved, or already a base)
        if A.SlotSkillPoints(b) > 0 and not (s.early and s.early.slot == b and s.early.made) then
            list[#list + 1] = b
        end
    end
    return list
end

local function NextPassive()
    local s = S()
    for _, b in ipairs(PassiveSlots()) do
        if not s.passDone[b] and not s.passSkip[b] then return b end
    end
end

-- The lines of a base step, in the order they are done.
local function BaseLines(base, early)
    local s = S()
    local out = {}
    local live = GetPlayerCurseType()
    local curseName = A.CurseName(base.curse)
    -- A slot with the curse and the mundus both is loaded for both
    local both = not early and BothSource(base)
    local mundusOk = early or #(base.mundus or {}) == 0 or A.MundusText(A.LiveMundus()) == A.MundusText(base.mundus)
    local spent = not (s.keep and not early) and (SpentSkills() > 0 or SpentAttributes() > 0 or SpentChampion() > 0)
    local empty = spent and EmptySource(base.curse) or nil
    -- a slot that would bring spent points back is not loaded for its mundus while an empty slot
    -- clears them: the two loads would undo each other for ever
    if both and empty and both ~= empty then
        local sk, at, cp = SlotSpent(both)
        if (sk or 0) + (at or 0) + (cp or 0) > 0 then both = nil end
    end
    if live == base.curse then
        out[#out + 1] = { key = "curse", done = true, text = zo_strformat(GetString(SI_ARMORY_CURSE_TYPE_LABEL), curseName) }
    else
        -- a slot with this curse and nothing spent first: it clears the points for free too
        local src = empty or both or CurseSource(base.curse)
        if src then
            out[#out + 1] = { key = "curse", src = src, text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_CURSE_LOAD), curseName, src) }
        elseif base.curse == CURSE_TYPE_NONE then
            out[#out + 1] = { key = "curse", cure = true, text = GetString(SI_FURYSARMORY_SETUP_L_CURSE_CURE) }
        elseif live ~= CURSE_TYPE_NONE then
            -- The curse you have goes first; an armory slot with no curse takes it off for free
            local clean = CurseSource(CURSE_TYPE_NONE)
            if clean then
                out[#out + 1] = { key = "curse", src = clean,
                    text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_CURSE_SWAP), A.CurseName(live), clean) }
            else
                out[#out + 1] = { key = "curse", cure = true,
                    text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_CURSE_CURE_FIRST), A.CurseName(live)) }
            end
        else
            out[#out + 1] = { key = "curse", need = base.curse,
                text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_CURSE_NEED), curseName) }
        end
    end
    -- on the curse already, points spent: load the empty base first, then the mundus (loading it
    -- brings that slot's mundus), then save
    if live == base.curse and empty then
        out[#out + 1] = { key = "points", src = empty,
            text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_POINTS_LOAD), empty, SlotName(empty)) }
    end
    if not early then
        local want = A.MundusText(base.mundus)
        if mundusOk then
            out[#out + 1] = { key = "mundus", done = true, text = zo_strformat(GetString(SI_ARMORY_MUNDUS_STONE_LABEL), want) }
        elseif both then
            out[#out + 1] = { key = "mundus", src = both, text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_MUNDUS_LOAD), want, both) }
        else
            out[#out + 1] = { key = "mundus", text = zo_strformat(GetString(A.HallHere() and SI_FURYSARMORY_SETUP_L_MUNDUS_GO
                or SI_FURYSARMORY_SETUP_L_MUNDUS_GO_AWAY), want) }
        end
    end
    if live == base.curse and empty then
        -- the points line is above, before the mundus
    elseif s.keep and not early then
        out[#out + 1] = { key = "points", done = true, text = GetString(SI_FURYSARMORY_SETUP_L_POINTS_KEEP) }
    -- Nothing spent counts, however it got there
    elseif SpentSkills() == 0 and SpentAttributes() == 0 and SpentChampion() == 0 then
        out[#out + 1] = { key = "points", done = true, text = GetString(SI_FURYSARMORY_SETUP_L_POINTS_OK) }
    else
        out[#out + 1] = { key = "points", text = GetString(SI_FURYSARMORY_SETUP_L_POINTS_DO) }
    end
    if base.made then
        out[#out + 1] = { key = "save", done = true, text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_SAVE_OK), base.slot) }
    else
        out[#out + 1] = { key = "save", text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_SAVE), base.slot) }
    end
    -- the first line not done is the one being worked on
    for _, l in ipairs(out) do
        if not l.done then l.now = true break end
    end
    return out
end

-- The slot this plan base is saved in. A plan base that wanted that slot gets this one's old slot.
local function KeepIn(plan, base, b)
    for _, other in ipairs(plan) do
        if other ~= base and other.slot == b then
            other.slot, other.made = base.slot, nil
        end
    end
    base.slot, base.made = b, true
end

-- A base is made when any armory slot holds it with nothing spent, also one saved by hand at the
-- station.
local function TickSaved(s)
    if I.busy then return end
    local early = s.early
    local slot = early and not early.made and EmptySource(early.curse)
    if slot then
        early.slot, early.made = slot, true
    end
    for _, base in ipairs(s.plan or {}) do
        local b = not base.made and #(base.mundus or {}) > 0 and EmptySource(base.curse, base.mundus)
        if b then KeepIn(s.plan, base, b) end
    end
end

-- Every step, with done or not. key, name, base (for base steps).
local function Steps()
    local s = S()
    if s then TickSaved(s) end
    local list = {}
    local function Add(step) list[#list + 1] = step end
    Add({ key = "backup", name = GetString(SI_FURYSARMORY_SETUP_S_BACKUP), done = s ~= nil and s.started })
    if s and s.early then
        Add({ key = "early", name = zo_strformat(GetString(SI_FURYSARMORY_SETUP_S_EARLY), A.CurseName(s.early.curse)),
              base = s.early, done = s.early.made or s.early.skip })
    end
    -- One new base (from the load checklist) doesn't read the other slots' passives
    local passDone = s and s.started and (s.oneBase or NextPassive() == nil)
    Add({ key = "passives", name = GetString(SI_FURYSARMORY_SETUP_S_PASSIVES), done = passDone })
    Add({ key = "plan", name = GetString(SI_FURYSARMORY_SETUP_S_PLAN), done = s and s.plan ~= nil })
    if s and s.plan then
        for i, base in ipairs(s.plan) do
            if base.slot then
                Add({ key = "base", index = i, base = base, done = base.made or base.skip,
                      name = zo_strformat(GetString(SI_FURYSARMORY_SETUP_S_BASE), A.BaseText(base)) })
            end
        end
    end
    Add({ key = "done", name = GetString(SI_FURYSARMORY_SETUP_S_DONE), done = s and s.finished })
    return list
end

I.T, I.Clean, I.EVENTS, I.MAX_BUTTONS, I.buttons, I.autoFailed, I.S = T, Clean, EVENTS, MAX_BUTTONS, buttons, autoFailed, S
I.CooldownLeft, I.ArmoryOpen, I.SlotName, I.IsBlankSlot = CooldownLeft, ArmoryOpen, SlotName, IsBlankSlot
I.CurseSource, I.SpentAttributes, I.SpentSkills, I.SpentChampion = CurseSource, SpentAttributes, SpentSkills, SpentChampion
I.SlotSpent, I.MakePlan, I.PassiveSlots, I.NextPassive, I.BaseLines = SlotSpent, MakePlan, PassiveSlots, NextPassive, BaseLines
I.Steps = Steps
