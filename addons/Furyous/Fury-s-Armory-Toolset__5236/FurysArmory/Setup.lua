-- Fury's Armory Toolset: Set up my bases (2026.12.19.16, Albert: "Armory Toolset's purpose in life is
-- to save and load builds, why are we having the user make all the base builds?").
--   A guide window that makes the bases for the player. The addon does every step the game lets an
--   addon do; the player only does what it can't: walk to a mundus stone, do a curse quest, and
--   answer the yes/no questions for gold or for overwriting an armory slot.
--   Steps (each ticks by itself):
--     1. Back up: a written copy of the armory, a variation from each armory build, and a variation
--        "Before base setup" of what you have on now.
--     2. (only when you carry a curse no armory build holds) that curse's base first, while you
--        still have it: loading the other builds would take it away.
--     3. Passives: each armory build is loaded once at the armory; A.KeepArmoryFull copies its
--        passives into its variation.
--     4. The bases your variations use, one armory slot each (curses first, Clean last).
--     5. A curse no armory build holds and you don't have: how to get it (Update 49 shrines).
--     6. Each base: curse (loads the armory build that holds it), mundus (guild hall stone),
--        points cleared with the game's respec where you stand, then saved to its armory slot.
--   The place is kept per character (c.setup); /farmory setup and Start here open it again.
local A = FurysArmory

------------------------------------------------------------------------------
-- A name for a base in an armory slot: "B3 Vamp Thief". (Until 2026.12.22.01 this sat in
-- ArmoryStyle.lua; Armory style itself lives in Fury's Quality of Life, which asks for this name
-- when both addons are on.)
------------------------------------------------------------------------------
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
    for _, stone in ipairs({ GetArmoryBuildPrimaryMundusStone(buildIndex), GetArmoryBuildSecondaryMundusStone(buildIndex) }) do
        if stone and stone ~= MUNDUS_STONE_INVALID then
            local name = string.gsub(A.StoneName(stone), "^[Tt]he ", "")
            stones[#stones + 1] = name
        end
    end
    if #stones > 0 then parts[#parts + 1] = table.concat(stones, "/") end
    local text = table.concat(parts, " ")
    if ZoUTF8StringLength(text) > limit then text = string.sub(text, 1, limit) end
    return text
end
local function T() return A.Theme end
local function Clean(text) return zo_strformat("<<1>>", text or "") end

local EVENTS = A.name .. "Setup"
local GUILD_HALL_OWNER, GUILD_HALL_HOUSE = "@Furyous", 129   -- nUber Guild Hall
local CURE_SEARCH = GetString(SI_FURYSARMORY_VAMPIRE_WEREWOLF_CURE)
local RESPEC_GAP_MS = 7000     -- the same gap Load.lua waits after a respec or an armory load
-- 2026.12.19.18 (Albert: "the first attribute respec gives the error the attribute respec is not
-- ready yet but it does try again"): 7 s after the skill respec the game still answers "Attribute
-- respec is currently on cooldown"; the retry 7 s later worked, so the attributes wait 15 s.
local ATTR_GAP_MS = 15000
local PASSIVE_WAIT_MS = 4000   -- A.KeepArmoryFull copies the passives 3 s after a load
local MAX_STEPS = 16
local MAX_BUTTONS = 5
local W, LEFT_W = 900, 270

local win, built, stepLabels, header, body, lines, buttonBar
local buttons = {}
local listening = false
local busy        -- what the addon is doing right now: "restore", "save" or "clear"
local restoreSlot, saveSlot, restoreTries = nil, nil, 0
local checkSlot   -- slot just saved as a base, read back for points
local job         -- the running clear of points
local autoFailed = {}   -- armory slots the game refused to load: no more tries by itself (the button still works)

local function S() return A.Char().setup end
local function Hex(color) return "|c" .. color:ToHex() end
local function Paint(text, color) return Hex(color) .. text .. "|r" end

local function CooldownLeft(gap)
    -- 2026.12.19.20 (Albert: "Equip failed: You are on cooldown" right after a save): the game's
    -- own armory cooldown counts too (a save starts it)
    local armory = GetArmoryOperationsCooldownRemaining()
    local last = A.SV().lastRespecMs
    if not last then return armory end
    local since = GetGameTimeMilliseconds() - last
    if since < 0 then return armory end
    return zo_max(armory, (gap or RESPEC_GAP_MS) - since)
end

-- 2026.12.19.22 (Albert: "Save failed: not interacting with an armory" at an open armory; closing
-- and opening it again worked): the respec's Skills window ends the armory interaction while the
-- armory list can still show, so the armory counts as open only while the game still links you to it.
local function ArmoryOpen() return ARMORY_KEYBOARD_FRAGMENT:IsShowing() and GetInteractionType() == INTERACTION_ARMORY end
local function ArmoryStale() return ARMORY_KEYBOARD_FRAGMENT:IsShowing() and GetInteractionType() ~= INTERACTION_ARMORY end
local function SlotName(b)
    local name = Clean(GetArmoryBuildName(b))
    if name == "" then name = GetString(SI_FURYSARMORY_ARMORY) .. b end
    return name
end

-- Mundus names in a fixed order, so two lists compare (the Twice-Born Star gives two).
local function MundusKey(list)
    local copy = {}
    for i, name in ipairs(list or {}) do copy[i] = name end
    table.sort(copy)
    return A.MundusText(copy)
end

local function SlotMundus(b)
    local list = {}
    for _, stone in ipairs({ GetArmoryBuildPrimaryMundusStone(b), GetArmoryBuildSecondaryMundusStone(b) }) do
        if stone and stone ~= MUNDUS_STONE_INVALID then list[#list + 1] = A.StoneName(stone) end
    end
    table.sort(list)
    return list
end

-- An armory slot never saved: no curse, no mundus, no skills, no attributes, no gear.
local function IsBlankSlot(b)
    if GetArmoryBuildCurseType(b) ~= CURSE_TYPE_NONE or #SlotMundus(b) > 0 then return false end
    if GetArmoryBuildSkillsTotalSpentPoints(b) > 0 then return false end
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

-- An armory slot with this curse and this mundus (loading it gives both), or nil.
local function BothSource(base)
    if #(base.mundus or {}) == 0 then return nil end
    local want = MundusKey(base.mundus)
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if GetArmoryBuildCurseType(b) == base.curse and MundusKey(SlotMundus(b)) == want then return b end
    end
end

-- 2026.12.21.09 (Albert: "If it has me load the Clean Lady base, all my points will be wiped for
-- free"): an armory slot with this curse and nothing spent. Loading it clears skills, attributes
-- and champion points at no cost (a respec from the addon costs gold for champion points).
local function EmptySource(curse)
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if GetArmoryBuildCurseType(b) == curse and GetArmoryBuildSkillsTotalSpentPoints(b) == 0 then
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

-- 2026.12.21.16 (Albert: "make sure you check that everything is clear"): points saved in an
-- armory slot (skills, attributes, champion)
local function SlotSpent(b)
    local attr, cp = 0, 0
    for _, a in ipairs(A.ATTRS) do attr = attr + GetArmoryBuildAttributeSpentPoints(b, a) end
    for i = 1, GetNumChampionDisciplines() do cp = cp + GetArmoryBuildChampionSpentPointsByDiscipline(b, GetChampionDisciplineId(i)) end
    return GetArmoryBuildSkillsTotalSpentPoints(b), attr, cp
end

------------------------------------------------------------------------------
-- The plan: the bases the variations use, one armory slot each
------------------------------------------------------------------------------
local function MakePlan()
    local needed, order, noStone = {}, {}, {}
    for _, var in pairs(A.Char().vars) do
        local snap = var.snap
        -- a variation made from a never saved armory slot ("Blank") needs no base
        local empty = var.fromArmory and #(snap and snap.skills or {}) == 0
        -- 2026.12.19.18 (Albert: "it also built me two clean lady bases"): a variation saved with
        -- no mundus doesn't get a base of its own (a mundus can't be taken off, so that base was
        -- saved with the stone you had on and doubled another one); it joins a base with its curse.
        if snap and not snap.anyBase and snap.curse ~= nil and not empty then
            if #(snap.mundus or {}) == 0 then
                noStone[#noStone + 1] = { curse = snap.curse, name = var.name }
            else
                local key = A.BaseText(snap)
                if not needed[key] then
                    needed[key] = { curse = snap.curse, mundus = snap.mundus, names = {} }
                    order[#order + 1] = needed[key]
                end
                table.insert(needed[key].names, var.name)
            end
        end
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
    -- 2026.12.19.18 (Albert: "it never offered to make me a WW and a Vamp build for the first two
    -- slots. this should be the first recommendation as it give the most possibilities"): with two or
    -- more armory slots, a Vampire and a Werewolf base are always in the plan, on the mundus your
    -- variations use most (or the one you have on).
    if GetNumUnlockedArmoryBuilds() >= 2 then
        for _, curse in ipairs({ CURSE_TYPE_VAMPIRE, CURSE_TYPE_WEREWOLF }) do
            local have = false
            for _, base in ipairs(order) do
                if base.curse == curse then have = true break end
            end
            if not have then
                order[#order + 1] = { curse = curse, mundus = stone, names = {}, suggested = true }
            end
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
        Take(base, function(b) return GetArmoryBuildCurseType(b) == base.curse and MundusKey(SlotMundus(b)) == MundusKey(base.mundus) end)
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

------------------------------------------------------------------------------
-- What each step needs, and whether it is done
------------------------------------------------------------------------------
local function PassiveSlots()
    local s = S()
    local list = {}
    for b = 1, GetNumUnlockedArmoryBuilds() do
        -- a slot with no skill points has no passives to read (never saved, or already a base)
        if GetArmoryBuildSkillsTotalSpentPoints(b) > 0 and not (s.early and s.early.slot == b and s.early.made) then list[#list + 1] = b end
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
    -- 2026.12.19.17 (Albert: "I already have a build in the armory with that mundus"): a slot with
    -- the curse and the mundus both is loaded for both
    local both = not early and BothSource(base)
    local mundusOk = early or #(base.mundus or {}) == 0 or MundusKey(A.LiveMundus()) == MundusKey(base.mundus)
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
            -- 2026.12.19.18 (Albert: "you can't get WW as long as you are vamp ... get curse, save to
            -- game armory, cleanse, get second curse"): the curse you have goes first; an armory slot
            -- with no curse takes it off for free
            local clean = CurseSource(CURSE_TYPE_NONE)
            if clean then
                out[#out + 1] = { key = "curse", src = clean, text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_CURSE_SWAP), A.CurseName(live), clean) }
            else
                out[#out + 1] = { key = "curse", cure = true, text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_CURSE_CURE_FIRST), A.CurseName(live)) }
            end
        else
            out[#out + 1] = { key = "curse", need = base.curse, text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_CURSE_NEED), curseName) }
        end
    end
    -- on the curse already, points spent: load the empty base first, then the mundus (loading it
    -- brings that slot's mundus), then save
    if live == base.curse and empty then
        out[#out + 1] = { key = "points", src = empty, text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_POINTS_LOAD), empty, SlotName(empty)) }
    end
    if not early then
        local want = A.MundusText(base.mundus)
        if mundusOk then
            out[#out + 1] = { key = "mundus", done = true, text = zo_strformat(GetString(SI_ARMORY_MUNDUS_STONE_LABEL), want) }
        elseif both then
            out[#out + 1] = { key = "mundus", src = both, text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_MUNDUS_LOAD), want, both) }
        else
            out[#out + 1] = { key = "mundus", text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_L_MUNDUS_GO), want) }
        end
    end
    if live == base.curse and empty then
        -- the points line is above, before the mundus
    elseif s.keep and not early then
        out[#out + 1] = { key = "points", done = true, text = GetString(SI_FURYSARMORY_SETUP_L_POINTS_KEEP) }
    -- 2026.12.19.25 (Albert: "it keeps asking me to clear ... even after loading a clean base ...
    -- put in a check to see if they are already clear"): nothing spent counts, however it got there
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

-- Every step, with done or not. key, name, base (for base steps).
local function Steps()
    local s = S()
    local list = {}
    local function Add(step) list[#list + 1] = step end
    Add({ key = "backup", name = GetString(SI_FURYSARMORY_SETUP_S_BACKUP), done = s ~= nil and s.started })
    if s and s.early then
        Add({ key = "early", name = zo_strformat(GetString(SI_FURYSARMORY_SETUP_S_EARLY), A.CurseName(s.early.curse)),
              base = s.early, done = s.early.made or s.early.skip })
    end
    -- 2026.12.21.05: one new base (from the load checklist) doesn't read the other slots' passives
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

local function Current(steps)
    for i, step in ipairs(steps) do
        if not step.done then return i, step end
    end
    return #steps, steps[#steps]
end

------------------------------------------------------------------------------
-- What the addon does by itself
------------------------------------------------------------------------------
local function ResultText(prefix, result)
    local text = GetString(prefix, result)
    if text == nil or text == "" then text = tostring(result) end
    return Clean(text)
end

local Refresh

local function Restore(b)
    if busy or not ArmoryOpen() or IsUnitInCombat("player") then return end
    if ZO_ARMORY_MANAGER:IsBuildOperationInProgress() or CooldownLeft() > 0 then return end
    busy, restoreSlot = "restore", b
    RestoreArmoryBuild(b)
    -- no answer at all: let go, so the next try can start
    zo_callLater(function()
        if busy == "restore" and restoreSlot == b then
            busy = nil
            local s = S()
            if s then s.passWait = nil end
            Refresh()
        end
    end, 15000)
end

local function OnRestored(_, result, b)
    if busy ~= "restore" or b ~= restoreSlot then return end
    busy = nil
    local s = S()
    if result == ARMORY_BUILD_RESTORE_RESULT_SUCCESS then
        restoreTries = 0
        s.cleared = nil   -- a load brings that build's points back
        -- the game's "Build Equipped" pop-up opens right after this event: close it
        local tries = 0
        local function Close()
            tries = tries + 1
            if not ZO_Dialogs_ReleaseDialog("ARMORY_BUILD_RESTORE_SUCCESS_DIALOG") and tries < 10 then zo_callLater(Close, 300) end
        end
        zo_callLater(Close, 300)
        if s.passWait == b then
            -- A.KeepArmoryFull copies the passives 3 s after the load
            zo_callLater(function()
                local now = S()
                if now then now.passDone[b], now.passWait = true, nil end
                Refresh()
            end, PASSIVE_WAIT_MS)
        end
    elseif (result == ARMORY_BUILD_RESTORE_RESULT_BUSY or result == ARMORY_BUILD_RESTORE_RESULT_COOLDOWN) and restoreTries < 4 then
        restoreTries = restoreTries + 1
        s.passWait = nil   -- tried again by itself once the gap is over
        -- the game's "Equip failed" pop-up opens right after this event: close it
        local tries = 0
        local function CloseFailed()
            tries = tries + 1
            if not ZO_Dialogs_ReleaseDialog("ARMORY_BUILD_RESTORE_FAILED_DIALOG") and tries < 10 then zo_callLater(CloseFailed, 300) end
        end
        CloseFailed()
        A.SV().lastRespecMs = GetGameTimeMilliseconds()   -- wait a full gap before trying again
    else
        restoreTries = 0
        s.passWait = nil
        autoFailed[b] = true
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_FAIL), b, ResultText("SI_ARMORYBUILDRESTORERESULT", result)))
    end
    Refresh()
end

local function OnSaved(_, result, b)
    if busy ~= "save" or b ~= saveSlot then return end
    busy = nil
    local s = S()
    if result == ARMORY_BUILD_SAVE_RESULT_SUCCESS then
        for _, base in ipairs(s.plan or {}) do
            if base.slot == b and base.saving then base.made, base.saving = true, nil end
        end
        if s.early and s.early.slot == b and s.early.saving then s.early.made, s.early.saving = true, nil end
        -- 2026.12.21.16: read the saved slot back; a base with points in it is not made
        if checkSlot == b then
            checkSlot = nil
            zo_callLater(function()
                local sk, at, cp = SlotSpent(b)
                if sk + at + cp > 0 then
                    for _, base in ipairs(s.plan or {}) do if base.slot == b then base.made = nil end end
                    if s.early and s.early.slot == b then s.early.made = nil end
                    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVED_NOT_CLEAR), b, sk, at, cp))
                    Refresh()
                end
            end, 1000)
        end
        local name = A.SuggestBuildName(b)
        -- 2026.12.19.21 (Albert: "Save failed: You can't save builds when you are not interacting
        -- with an armory" right after "Saved B2 Clean Thief"): the rename looks like the cause when the
        -- slot already had that name, so a slot keeps a name that is already right
        if Clean(GetArmoryBuildName(b)) ~= name and #{ IsValidArmoryBuildName(name) } == 0 then   -- no naming errors
            SetArmoryBuildName(b, name)
            -- 2026.12.21.54 (Albert: "it doesn't show right away, I had to open and close it"): the
            -- game's open list is not told about a new name (its own rename window redraws the
            -- list itself), so it is redrawn a moment later
            zo_callLater(function()
                if ARMORY_KEYBOARD_FRAGMENT:IsShowing() then ARMORY_KEYBOARD:RefreshBuilds() end
            end, 500)
        end
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVED_BASE), name, b))
    else
        for _, base in ipairs(s.plan or {}) do base.saving = nil end
        if s.early then s.early.saving = nil end
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVE_FAIL), ResultText("SI_ARMORYBUILDSAVERESULT", result)))
    end
    Refresh()
end

local function SaveBase(base)
    if busy then return end
    local s = S()
    local clear = not s.keep or (s.early == base)
    if not ArmoryOpen() then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, GetString(SI_FURYSARMORY_SETUP_SAVE_NEED_ARMORY))
        return
    end
    T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVE_ASK), base.slot, SlotName(base.slot)),
        zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVE_BTN), base.slot), function()
            if busy or not ArmoryOpen() then return end
            -- 2026.12.19.17 (Albert: "It didn't take off all the gear"): a base holds no gear, so
            -- every worn piece goes into the bag first
            local worn = {}
            for _, slot in ipairs(A.GEAR) do
                if GetItemLink(BAG_WORN, slot) ~= "" then worn[#worn + 1] = slot end
            end
            if #worn > GetNumBagFreeSlots(BAG_BACKPACK) then
                ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, zo_strformat(GetString(SI_FURYSARMORY_SETUP_GEAR_NO_ROOM), #worn))
                return
            end
            busy, saveSlot, base.saving = "save", base.slot, true
            local function Save()
                if not ArmoryOpen() then
                    busy, base.saving = nil, nil
                    ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, GetString(SI_FURYSARMORY_SETUP_SAVE_NEED_ARMORY))
                    Refresh()
                    return
                end
                -- 2026.12.19.20: wait out the game's armory cooldown (a load just before starts it)
                local wait = GetArmoryOperationsCooldownRemaining()
                if wait > 0 then zo_callLater(Save, wait + 200) return end
                -- 2026.12.21.16 (Albert: "make sure you check that everything is clear"): a base
                -- holds no points; nothing is saved while any are spent (unless you chose to keep them)
                if clear then
                    local sk, at, cp = SpentSkills(), SpentAttributes(), SpentChampion()
                    if sk + at + cp > 0 then
                        busy, base.saving = nil, nil
                        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, zo_strformat(GetString(SI_FURYSARMORY_SETUP_NOT_CLEAR), sk, at, cp))
                        Refresh()
                        return
                    end
                end
                checkSlot = clear and base.slot or nil
                SaveArmoryBuild(base.slot)
            end
            if #worn == 0 then
                Save()
            else
                T().Paced(worn, function(slot) RequestUnequipItem(BAG_WORN, slot) end, 250, function() zo_callLater(Save, 800) end)
            end
            zo_callLater(function()
                if busy == "save" and saveSlot == base.slot then
                    busy, base.saving = nil, nil
                    Refresh()
                end
            end, 15000 + #worn * 250 + GetArmoryOperationsCooldownRemaining())
        end)
end

-- Clearing points: skills (class lines back to your own), then attributes, then champion points.
local function Unlisten(event) EVENT_MANAGER:UnregisterForEvent(EVENTS .. "Clear", event) end
local function Listen(event, fn) EVENT_MANAGER:RegisterForEvent(EVENTS .. "Clear", event, fn) end

local ClearNext

local function ClearFail(id, result)
    A.Msg(zo_strformat(GetString(id), result))
    job = nil
    busy = nil
    Refresh()
end

local function OwnClassLines()
    local typeData = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if not typeData then return end
    -- out first, so there is room for your own lines
    for _, line in typeData:SkillLineIterator() do
        if line.IsPlayerClassSkillLine and line:IsActive() and not line:IsPlayerClassSkillLine()
           and line.CanDeactivateForRespec and line:CanDeactivateForRespec() then
            line:DeactivateForRespec(true)
        end
    end
    for _, line in typeData:SkillLineIterator() do
        if line.IsPlayerClassSkillLine and line:IsPlayerClassSkillLine() and not line:IsActive()
           and line.CanActivateForRespec and line:CanActivateForRespec() then
            line:ActivateForRespec(true)
        end
    end
end

local function OnSkillStart()
    Unlisten(EVENT_START_SKILL_RESPEC)
    if not job or job.wait ~= "skillStart" then return end
    job.wait = "skillResult"
    zo_callLater(function()
        if not job or job.wait ~= "skillResult" then return end
        SKILL_POINT_ALLOCATION_MANAGER:ClearPointsOnAllSkillLines()
        OwnClassLines()
        local function Apply() SKILLS_AND_ACTION_BAR_MANAGER:ApplyChanges() end
        local cost = 0
        if SKILLS_AND_ACTION_BAR_MANAGER:DoPendingChangesIncurCost() then
            cost = GetSkillRespecCost(SKILLS_AND_ACTION_BAR_MANAGER:GetSkillPointAllocationMode())
        end
        if cost > 0 then
            T().Confirm(GetString(SI_FURYSARMORY_SKILL_RESPEC), zo_strformat(GetString(SI_FURYSARMORY_THIS_RESPEC_COSTS_GOLD_PAY_IT), LibFury.Num(cost)),
                GetString(SI_FURYSARMORY_PAY), Apply, function()
                    Unlisten(EVENT_SKILL_RESPEC_RESULT)
                    if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end
                    ClearFail(SI_FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL, GetString(SI_FURYSARMORY_SETUP_CANCELED))
                end)
        else
            Apply()
        end
    end, 300)
end

local function OnSkillResult(_, result)
    if not job or (job.wait ~= "skillStart" and job.wait ~= "skillResult") then return end
    Unlisten(EVENT_START_SKILL_RESPEC)
    Unlisten(EVENT_SKILL_RESPEC_RESULT)
    zo_callLater(function() if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end end, 300)
    if result == RESPEC_RESULT_SUCCESS then
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        job.wait = nil
        job.skills = true
        ClearNext()
    elseif result == RESPEC_RESULT_ON_COOLDOWN_SKILLS and (job.tries or 0) < 3 then
        job.tries = (job.tries or 0) + 1
        job.wait = nil
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        ClearNext()
    else
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL, ResultText("SI_RESPECRESULT", result))
    end
end

local function EndAttributeRespec()
    STATS.resetAddedPoints = true
    STATS:SetAttributePointAllocationMode(ATTRIBUTE_POINT_ALLOCATION_MODE_PURCHASE_ONLY)
    STATS:UpdateSpendablePoints()
    if SCENE_MANAGER:IsShowing("stats") then SCENE_MANAGER:Hide("stats") end
end

local function OnAttrStart(_, _, paymentType)
    Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
    if not job or job.wait ~= "attrStart" then return end
    job.wait = "attrResult"
    zo_callLater(function()
        if not job or job.wait ~= "attrResult" then return end
        local d = {}
        for i, attr in ipairs(A.ATTRS) do d[i] = -GetAttributeSpentPoints(attr) end
        local function Send() SendAttributePointAllocationRequest(paymentType, d[1], d[2], d[3]) end
        local cost = GetAttributeRespecGoldCost()
        if paymentType == RESPEC_PAYMENT_TYPE_GOLD and cost > 0 then
            T().Confirm(GetString(SI_FURYSARMORY_CHANGE_ATTRIBUTES), zo_strformat(GetString(SI_FURYSARMORY_THE_GAME_ASKS_GOLD_TO_MOVE), LibFury.Num(cost)),
                GetString(SI_FURYSARMORY_PAY), Send, function()
                    Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
                    EndAttributeRespec()
                    ClearFail(SI_FURYSARMORY_SETUP_CLEAR_ATTR_FAIL, GetString(SI_FURYSARMORY_SETUP_CANCELED))
                end)
        else
            Send()
        end
    end, 300)
end

local function OnAttrResult(_, result)
    if not job or (job.wait ~= "attrStart" and job.wait ~= "attrResult") then return end
    Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
    Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
    zo_callLater(EndAttributeRespec, 300)
    if result == RESPEC_RESULT_SUCCESS then
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        job.wait = nil
        job.attr = true
        ClearNext()
    elseif result == RESPEC_RESULT_ON_COOLDOWN_ATTRIBUTES and (job.tries or 0) < 3 then
        job.tries = (job.tries or 0) + 1
        job.wait = nil
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        ClearNext()
    else
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_ATTR_FAIL, ResultText("SI_RESPECRESULT", result))
    end
end

local function OnChampionResult(_, result)
    if not job or job.wait ~= "cp" then return end
    Unlisten(EVENT_CHAMPION_PURCHASE_RESULT)
    if result == CHAMPION_PURCHASE_SUCCESS then
        job.wait = nil
        job.cp = true
        ClearNext()
    else
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_CP_FAIL, ResultText("SI_CHAMPIONPURCHASERESULT", result))
    end
end

local function SendChampionClear()
    PrepareChampionPurchaseRequest(true)
    for d = 1, GetNumChampionDisciplines() do
        for k = 1, GetNumChampionDisciplineSkills(d) do
            local id = GetChampionSkillId(d, k)
            if GetNumPointsSpentOnChampionSkill(id) > 0 then AddSkillToChampionPurchaseRequest(id, 0) end
        end
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        if GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) ~= 0 then AddHotbarSlotToChampionPurchaseRequest(slot, 0) end
    end
    local expected = GetExpectedResultForChampionPurchaseRequest()
    if expected ~= CHAMPION_PURCHASE_SUCCESS then
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_CP_FAIL, ResultText("SI_CHAMPIONPURCHASERESULT", expected))
        return
    end
    job.wait = "cp"
    Listen(EVENT_CHAMPION_PURCHASE_RESULT, OnChampionResult)
    SendChampionPurchaseRequest()
end

ClearNext = function()
    if not job then return end
    if IsUnitInCombat("player") then
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL, GetString(SI_FURYSARMORY_LOAD_AFTER_THE_FIGHT))
        return
    end
    local wait = CooldownLeft()
    if not job.skills and SpentSkills() == 0 then job.skills = true end   -- already clear
    if not job.skills then
        if wait > 0 then
            job.waitUntil = GetGameTimeMilliseconds() + wait
            zo_callLater(function() ClearNext() end, wait + 100)
            Refresh()
            return
        end
        job.waitUntil = nil
        job.wait = "skillStart"
        Listen(EVENT_START_SKILL_RESPEC, OnSkillStart)
        Listen(EVENT_SKILL_RESPEC_RESULT, OnSkillResult)
        StartSkillRespecFromUI()
        local mine = job
        zo_callLater(function()
            if job == mine and job.wait == "skillStart" then
                Unlisten(EVENT_START_SKILL_RESPEC)
                Unlisten(EVENT_SKILL_RESPEC_RESULT)
                ClearFail(SI_FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL, GetString(SI_FURYSARMORY_SETUP_NO_ANSWER))
            end
        end, 15000)
        Refresh()
    elseif not job.attr and SpentAttributes() > 0 then
        wait = CooldownLeft(ATTR_GAP_MS)
        if wait > 0 then
            job.waitUntil = GetGameTimeMilliseconds() + wait
            zo_callLater(function() ClearNext() end, wait + 100)
            Refresh()
            return
        end
        job.waitUntil = nil
        job.wait = "attrStart"
        Listen(EVENT_START_ATTRIBUTE_RESPEC, OnAttrStart)
        Listen(EVENT_ATTRIBUTE_RESPEC_RESULT, OnAttrResult)
        StartAttributeRespecFromUI()
        local mine = job
        zo_callLater(function()
            if job == mine and job.wait == "attrStart" then
                Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
                Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
                EndAttributeRespec()
                ClearFail(SI_FURYSARMORY_SETUP_CLEAR_ATTR_FAIL, GetString(SI_FURYSARMORY_SETUP_NO_ANSWER))
            end
        end, 15000)
        Refresh()
    elseif not job.cp and SpentChampion() > 0 then
        SendChampionClear()
        Refresh()
    else
        job = nil
        busy = nil
        S().cleared = true
        S().freeSkill = GetAvailableSkillPoints()   -- fewer later = skill points spent again
        A.Msg(GetString(SI_FURYSARMORY_SETUP_CLEAR_DONE))
        Refresh()
    end
end

local function ClearPoints()
    if busy or job then return end
    local text = GetString(SI_FURYSARMORY_SETUP_CLEAR_ASK)
    if SpentChampion() > 0 then
        text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_CLEAR_ASK_CP), LibFury.Num(GetChampionRespecCost()))
    end
    T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), text, GetString(SI_FURYSARMORY_SETUP_CLEAR_YES), function()
        if busy or job then return end
        busy, job = "clear", {}
        ClearNext()
    end)
end

------------------------------------------------------------------------------
-- Starting, and the variation of what you had on
------------------------------------------------------------------------------
-- oneBase (2026.12.21.48, Save as a new base): an unfinished guide is put aside and comes back
-- when this one base is done (s.resume), and no new "Before base setup" copy is made when a
-- variation you saved already holds exactly what you have on.
local function Start(oneBase)
    local c = A.Char()
    local old = c.setup
    local s = { started = true, passDone = {}, passSkip = {} }
    c.setup = s
    if oneBase and old then
        if old.oneBase then s.resume = old.resume elseif old.started and not old.finished then s.resume = old end
        if old.oneBase then old.resume = nil end
    end
    A.BackupArmory(true)
    A.ArmoryToVariations()
    if oneBase then
        local now = A.Capture()
        for id, var in pairs(c.vars) do
            local snap = var.snap
            if snap and not snap.partial and not snap.hubGear and not snap.anyBase and #A.Changes(snap, now) == 0 then
                s.beforeId = id
                break
            end
        end
    end
    if not s.beforeId then
        -- what you have on now, every passive included
        -- an earlier "Before base setup" is never replaced (a second run would overwrite it with a
        -- character that has no points left): the new one gets a number
        local name = GetString(SI_FURYSARMORY_SETUP_BEFORE_NAME)
        local taken = {}
        for _, var in pairs(c.vars) do taken[var.name] = true end
        local try, n = name, 1
        while taken[try] do
            n = n + 1
            try = name .. " " .. n
        end
        local id = c.nextId
        c.nextId = id + 1
        c.vars[id] = { name = try, snap = A.Capture(), at = os.time(), keep = "bag" }
        s.beforeId = id
    end
    -- a curse you carry that no armory build holds: its base comes first
    local live = GetPlayerCurseType()
    if live ~= CURSE_TYPE_NONE and not CurseSource(live) then
        local slot
        for b = 1, GetNumUnlockedArmoryBuilds() do
            if IsBlankSlot(b) then slot = b break end
        end
        if not slot and c.lastArmory then
            for b = 1, GetNumUnlockedArmoryBuilds() do
                if SlotName(b) == c.lastArmory then slot = b break end
            end
        end
        slot = slot or GetNumUnlockedArmoryBuilds()
        s.early = { curse = live, mundus = A.LiveMundus(), slot = slot }
    end
    A.RefreshWindow()
end

local function UsePlan()
    local s = S()
    s.plan = MakePlan()
    s.cleared = nil
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local function SetButtons(list)
    for i = 1, MAX_BUTTONS do
        local b, spec = buttons[i], list[i]
        if spec then
            b:SetText(spec.text)
            b.furyTip = spec.tip
            b.furyClick = spec.click
            b:SetEnabled(spec.enabled ~= false)
            T().FitButton(b, 120)
            b:SetHidden(false)
        else
            b:SetHidden(true)
        end
    end
    -- 2026.12.19.19: buttons wrap to a new row when the row is full
    local x, y, maxW = 0, 0, buttonBar:GetWidth()
    for i = 1, MAX_BUTTONS do
        local b = buttons[i]
        if not b:IsHidden() then
            local w = b:GetWidth()
            if x > 0 and x + w > maxW then x, y = 0, y + 38 end
            b:ClearAnchors()
            b:SetAnchor(TOPLEFT, buttonBar, TOPLEFT, x, y)
            x = x + w + 8
        end
    end
end

-- 2026.12.19.19 (Albert: "this step should offer you the choice to go to a guild hall for the
-- armory or explain that they can set up their own armory in their own home"): every way to an
-- armory station: your armory assistant (if you have one) and the nUber guild hall.
local function ArmoryWays(specs)
    local id = A.ArmoryHelperOwned()
    if id then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SUMMON_ARMORY_ASSISTANT), tip = GetString(SI_FURYSARMORY_SETUP_SUMMON_TIP),
                              click = function() A.CallAssistant(id) end }
    end
    specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_TRAVEL_TO_NUBER_GUILD_HALL), tip = GetString(SI_FURYSARMORY_SETUP_HALL_ARMORY_TIP),
                          click = function() HOUSING_SOCIAL_MANAGER:VisitHouse(GUILD_HALL_HOUSE, GUILD_HALL_OWNER) end }
end

local function LineText(list)
    local out = {}
    for _, l in ipairs(list) do
        if l.done then
            out[#out + 1] = Paint("|t18:18:EsoUI/Art/Buttons/checkbox_checked.dds|t " .. l.text, T().GOOD)
        elseif l.now then
            out[#out + 1] = Paint("|t18:18:EsoUI/Art/Buttons/checkbox_unchecked.dds|t " .. l.text, T().TEXT)
        else
            out[#out + 1] = Paint("|t18:18:EsoUI/Art/Buttons/checkbox_unchecked.dds|t " .. l.text, T().MUTED)
        end
    end
    return table.concat(out, "\n")
end

local function DrawBackup()
    header:SetText(GetString(SI_FURYSARMORY_SETUP_S_BACKUP))
    body:SetText(GetString(SI_FURYSARMORY_SETUP_BACKUP_TEXT))
    lines:SetText("")
    SetButtons({ { text = GetString(SI_FURYSARMORY_SETUP_START), tip = GetString(SI_FURYSARMORY_SETUP_START_TIP), click = function() Start() Refresh() end } })
end

local function DrawBase(step)
    local base, early = step.base, step.key == "early"
    if early then
        header:SetText(step.name)
        local text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_EARLY_TEXT), A.CurseName(base.curse), base.slot, SlotName(base.slot))
        if not IsBlankSlot(base.slot) then text = text .. " " .. GetString(SI_FURYSARMORY_SETUP_EARLY_LOST) end
        body:SetText(text)
    else
        header:SetText(step.name)
        body:SetText(zo_strformat(GetString(SI_FURYSARMORY_SETUP_BASE_TEXT), base.slot))
    end
    local list = BaseLines(base, early)
    local now
    for _, l in ipairs(list) do if l.now then now = l break end end
    local text = LineText(list)
    if now and now.need == CURSE_TYPE_VAMPIRE then
        text = text .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_VAMP_HOW)
    elseif now and now.need == CURSE_TYPE_WEREWOLF then
        text = text .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_WW_HOW)
    end
    local specs = {}
    if now and now.key == "curse" then
        if now.src then
            if ArmoryOpen() then
                specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_BTN), now.src), tip = GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_TIP),
                                      click = function() autoFailed[now.src] = nil Restore(now.src) end, enabled = not busy }
            else
                ArmoryWays(specs)
                text = text .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_ARMORY_WHERE)
            end
        elseif now.cure then
            specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_OPEN_CROWN_STORE), tip = GetString(SI_FURYSARMORY_OPENS_THE_CROWN_STORE_SEARCHED_FOR),
                                  click = function() ShowMarketAndSearch(CURE_SEARCH, MARKET_OPEN_OPERATION_DIRECT) end }
        end
    elseif now and now.key == "mundus" and now.src then
        if ArmoryOpen() then
            specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_BTN), now.src), tip = GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_TIP),
                                  click = function() autoFailed[now.src] = nil Restore(now.src) end, enabled = not busy }
        else
            ArmoryWays(specs)
            text = text .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_ARMORY_WHERE)
        end
    elseif now and now.key == "mundus" then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_TRAVEL_TO_NUBER_GUILD_HALL), tip = GetString(SI_FURYSARMORY_TRAVELS_TO_FURY_S_GUILD_HALL),
                              click = function() HOUSING_SOCIAL_MANAGER:VisitHouse(GUILD_HALL_HOUSE, GUILD_HALL_OWNER) end }
    elseif now and now.key == "points" and now.src then
        if ArmoryOpen() then
            specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_BTN), now.src), tip = GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_TIP),
                                  click = function() autoFailed[now.src] = nil Restore(now.src) end, enabled = not busy }
        else
            ArmoryWays(specs)
            text = text .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_ARMORY_WHERE)
        end
    elseif now and now.key == "points" then
        local label = GetString(SI_FURYSARMORY_SETUP_CLEAR_BTN)
        if job and job.waitUntil then label = GetString(SI_FURYSARMORY_SETUP_CLEAR_WAIT) end
        specs[#specs + 1] = { text = label, tip = GetString(SI_FURYSARMORY_SETUP_CLEAR_TIP), click = ClearPoints, enabled = not busy and not job }
    elseif now and now.key == "save" then
        specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVE_BTN), base.slot), tip = GetString(SI_FURYSARMORY_SETUP_SAVE_TIP),
                              click = function() SaveBase(base) end, enabled = not busy and ArmoryOpen() }
        if not ArmoryOpen() then
            ArmoryWays(specs)
            text = text .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_ARMORY_WHERE)
        end
    end
    specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_SKIP_BASE), tip = GetString(SI_FURYSARMORY_SETUP_SKIP_BASE_TIP),
                          click = function() base.skip = true Refresh() end }
    lines:SetText(text)
    SetButtons(specs)
end

local function DrawPassives()
    local s = S()
    header:SetText(GetString(SI_FURYSARMORY_SETUP_S_PASSIVES))
    local text = GetString(SI_FURYSARMORY_SETUP_PASS_TEXT)
    local nextSlot = NextPassive()
    if nextSlot then
        if s.passWait then
            text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_READING), s.passWait)
        elseif not ArmoryOpen() then
            text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_OPEN), nextSlot)
        elseif CooldownLeft() > 0 then
            text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_COOLDOWN), nextSlot)
        end
    end
    body:SetText(text)
    local list = {}
    for _, b in ipairs(PassiveSlots()) do
        local l = { text = SlotName(b) }
        if s.passDone[b] then
            l.done, l.text = true, zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_ROW_DONE), b, SlotName(b))
        elseif s.passSkip[b] then
            l.done, l.text = true, zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_ROW_SKIP), b, SlotName(b))
        elseif b == nextSlot then
            l.now, l.text = true, zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_ROW_NEXT), b, SlotName(b))
        else
            l.text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_ROW_WAIT), b, SlotName(b))
        end
        list[#list + 1] = l
    end
    local specs = {}
    if nextSlot and not ArmoryOpen() then
        ArmoryWays(specs)
        lines:SetText(LineText(list) .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_ARMORY_WHERE))
    else
        lines:SetText(LineText(list))
    end
    if nextSlot and ArmoryOpen() and autoFailed[nextSlot] then
        specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_BTN), nextSlot), tip = GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_TIP),
                              click = function() autoFailed[nextSlot] = nil Refresh() end, enabled = not busy }
    end
    if nextSlot then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_SKIP_BUILD), tip = GetString(SI_FURYSARMORY_SETUP_SKIP_BUILD_TIP),
                              click = function() s.passSkip[nextSlot] = true Refresh() end, enabled = s.passWait == nil }
    end
    SetButtons(specs)
end

local function DrawPlan()
    local s = S()
    header:SetText(GetString(SI_FURYSARMORY_SETUP_S_PLAN))
    local plan = MakePlan()
    if #plan == 0 then
        body:SetText(GetString(SI_FURYSARMORY_SETUP_PLAN_NONE))
        lines:SetText("")
        SetButtons({})
        return
    end
    body:SetText(GetString(SI_FURYSARMORY_SETUP_PLAN_TEXT))
    local rows = {}
    for _, base in ipairs(plan) do
        local who = base.suggested and GetString(SI_FURYSARMORY_SETUP_PLAN_SUGGESTED) or table.concat(base.names, ", ")
        if base.slot then
            rows[#rows + 1] = zo_strformat(GetString(SI_FURYSARMORY_SETUP_PLAN_ROW), A.BaseText(base), base.slot, SlotName(base.slot), who)
        else
            rows[#rows + 1] = Paint(zo_strformat(GetString(SI_FURYSARMORY_SETUP_PLAN_NOSLOT), A.BaseText(base), who), T().WARN)
        end
    end
    lines:SetText(table.concat(rows, "\n"))
    SetButtons({
        { text = GetString(SI_FURYSARMORY_SETUP_USE_BASES), tip = GetString(SI_FURYSARMORY_SETUP_USE_BASES_TIP), click = function() UsePlan() Refresh() end },
        { text = s.keep and GetString(SI_FURYSARMORY_SETUP_KEEP_ON) or GetString(SI_FURYSARMORY_SETUP_KEEP_OFF),
          tip = s.keep and GetString(SI_FURYSARMORY_SETUP_KEEP_ON_TIP) or GetString(SI_FURYSARMORY_SETUP_KEEP_OFF_TIP),
          click = function() s.keep = not s.keep or nil Refresh() end },
    })
end

-- 2026.12.21.48: one base made from the checklist is done: the guide it put aside comes back, with
-- that base ticked when it was in its plan
local function Finish(s)
    s.finished = true
    local old = s.resume
    if not (s.oneBase and old) then return end
    s.resume = nil
    local made = s.plan and s.plan[1]
    if made and made.made then
        for _, base in ipairs(old.plan or {}) do
            if base.curse == made.curse and A.BaseText(base) == A.BaseText(made) then
                base.slot, base.made = made.slot, made.made
            elseif base.slot == made.slot and not base.made then
                base.slot = nil   -- its slot now holds the new base: left out, as a skipped base is
            end
        end
        if old.early and old.early.slot == made.slot and not old.early.made then old.early = nil end
    end
    A.Char().setup = old
end

local function DrawDone()
    local s = S()
    header:SetText(GetString(SI_FURYSARMORY_SETUP_S_DONE))
    local skipped = {}
    for _, base in ipairs(s.plan or {}) do
        if base.slot and not base.made then skipped[#skipped + 1] = A.BaseText(base) end
    end
    local text = GetString(SI_FURYSARMORY_SETUP_DONE_TEXT)
    if #skipped > 0 then text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_DONE_SKIPPED), table.concat(skipped, "; ")) end
    body:SetText(text)
    lines:SetText("")
    local specs = {}
    -- 2026.12.21.05: one new base made from the load checklist: back to that load
    if s.oneBase and s.loadId and A.Var(s.loadId) then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_NEWBASE_LOAD), tip = zo_strformat(GetString(SI_FURYSARMORY_NEWBASE_LOAD_TIP), A.Var(s.loadId).name),
                              click = function() local loadId = s.loadId Finish(s) A.walkBack = nil A.HideSetup() A.TryLoad(loadId) end }
    end
    if s.beforeId and A.Var(s.beforeId) then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_LOAD_BEFORE), tip = GetString(SI_FURYSARMORY_SETUP_LOAD_BEFORE_TIP),
                              click = function() A.Load(s.beforeId) end }
    end
    specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_FINISH), tip = GetString(SI_FURYSARMORY_SETUP_FINISH_TIP),
                          click = function() Finish(s) A.HideSetup(true) end }
    specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_START_OVER), tip = GetString(SI_FURYSARMORY_SETUP_START_OVER_TIP),
                          click = function()
                              T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), GetString(SI_FURYSARMORY_SETUP_START_OVER_ASK), GetString(SI_FURYSARMORY_SETUP_START_OVER), function()
                                  A.Char().setup = nil
                                  Refresh()
                              end)
                          end }
    SetButtons(specs)
end

-- The armory opened or the step changed: what the addon can do by itself now.
local function AutoAct(step)
    local s = S()
    if not s or busy or job or not ArmoryOpen() then return end
    if step.key == "passives" then
        local b = NextPassive()
        if b and not autoFailed[b] and not s.passWait and CooldownLeft() == 0 and not ZO_ARMORY_MANAGER:IsBuildOperationInProgress() then
            s.passWait = b
            Restore(b)
            if busy ~= "restore" then s.passWait = nil end
        end
    elseif step.key == "base" or step.key == "early" then
        for _, l in ipairs(BaseLines(step.base, step.key == "early")) do
            if l.now and (l.key == "curse" or l.key == "mundus" or l.key == "points") and l.src and not autoFailed[l.src] then Restore(l.src) end
        end
    end
end

Refresh = function()
    if not built or win:IsHidden() then return end
    -- an armory list with no armory behind it: close it, so opening it again links it back
    if ArmoryStale() and not busy then
        SCENE_MANAGER:Hide("armoryKeyboard")
        A.Msg(GetString(SI_FURYSARMORY_SETUP_ARMORY_REOPEN))
    end
    local steps = Steps()
    local at, step = Current(steps)
    for i = 1, MAX_STEPS do
        local label, st = stepLabels[i], steps[i]
        if st then
            local mark = st.done and "|t18:18:EsoUI/Art/Buttons/checkbox_checked.dds|t " or "|t18:18:EsoUI/Art/Buttons/checkbox_unchecked.dds|t "
            label:SetText(mark .. i .. ". " .. st.name)
            label:SetColor((st.done and T().GOOD or (i == at and T().TEXT or T().MUTED)):UnpackRGBA())
            label:SetHidden(false)
        else
            label:SetHidden(true)
        end
    end
    if not S() or step.key == "backup" then DrawBackup()
    elseif step.key == "early" or step.key == "base" then DrawBase(step)
    elseif step.key == "passives" then DrawPassives()
    elseif step.key == "plan" then DrawPlan()
    else DrawDone() end
    AutoAct(step)
end

local function OnArmory(_, newState)
    if newState == SCENE_FRAGMENT_SHOWN then
        zo_callLater(Refresh, 800)   -- the armory is busy for a moment right as it opens
    elseif newState == SCENE_FRAGMENT_HIDDEN then
        Refresh()
    end
end

local function SetListening(on)
    if on == listening then return end
    listening = on
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, OnRestored)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_ARMORY_BUILD_SAVE_RESPONSE, OnSaved)
        EVENT_MANAGER:RegisterForUpdate(EVENTS, 1000, Refresh)
        ARMORY_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", OnArmory)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
        EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_ARMORY_BUILD_SAVE_RESPONSE)
        EVENT_MANAGER:UnregisterForUpdate(EVENTS)
        ARMORY_KEYBOARD_FRAGMENT:UnregisterCallback("StateChange", OnArmory)
    end
end

function A.SetupMoved()
    if built then A.SV().setupSpot = { x = zo_round(win:GetLeft()), y = zo_round(win:GetTop()) } end
end

local function Build()
    if built then return end
    built = true
    win = FurysArmorySetup
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"), GetString(SI_FURYSARMORY_SETUP_CLOSE_TIP))
    local intro = win:GetNamedChild("Intro")
    stepLabels = {}
    for i = 1, MAX_STEPS do
        local label = WINDOW_MANAGER:CreateControl("FurysArmorySetupStep" .. i, win, CT_LABEL)
        label:SetFont(T().FONT_BODY)
        label:SetDimensions(LEFT_W - 10, 28)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetAnchor(TOPLEFT, intro, BOTTOMLEFT, 0, 14 + (i - 1) * 30)
        stepLabels[i] = label
    end
    header = WINDOW_MANAGER:CreateControl("FurysArmorySetupHeader", win, CT_LABEL)
    header:SetFont(T().FONT_SECTION)
    header:SetColor(T().BLUE:UnpackRGBA())
    -- 2026.12.19.17 (Albert's screenshot: the step title sat on the window title): one anchor and a width
    header:SetAnchor(TOPLEFT, intro, BOTTOMLEFT, LEFT_W + 10, 10)
    header:SetWidth(W - LEFT_W - 70)
    header:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    header:SetMaxLineCount(1)
    body = WINDOW_MANAGER:CreateControl("FurysArmorySetupBody", win, CT_LABEL)
    body:SetFont(T().FONT_BODY)
    body:SetColor(T().SUB:UnpackRGBA())
    body:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 8)
    body:SetWidth(W - LEFT_W - 70)
    lines = WINDOW_MANAGER:CreateControl("FurysArmorySetupLines", win, CT_LABEL)
    lines:SetFont(T().FONT_BODY)
    lines:SetColor(T().TEXT:UnpackRGBA())
    lines:SetAnchor(TOPLEFT, body, BOTTOMLEFT, 0, 14)
    lines:SetWidth(W - LEFT_W - 70)
    buttonBar = WINDOW_MANAGER:CreateControl("FurysArmorySetupButtons", win, CT_CONTROL)
    buttonBar:SetDimensions(W - LEFT_W - 70, 30)
    buttonBar:SetAnchor(TOPLEFT, lines, BOTTOMLEFT, 0, 16)
    for i = 1, MAX_BUTTONS do
        local b = T().Button("FurysArmorySetupButton" .. i, win, "", function(self) if self.furyClick then self.furyClick() end end)
        b:SetHeight(30)
        T().Tip(b, function() return b.furyTip end)
        buttons[i] = b
    end
    local close = T().Button("FurysArmorySetupLater", win, GetString(SI_FURYSARMORY_SETUP_CLOSE), function() A.HideSetup() end,
        GetString(SI_FURYSARMORY_SETUP_CLOSE_TIP))
    T().FitButton(close, 160)
    close:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -16)
    T().SkinAll(win)
    local spot = A.SV().setupSpot
    if spot then
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    end
end

------------------------------------------------------------------------------
-- 2026.12.21.05 (Albert: "I want to be able to save a new base if I import a new build that needs
-- a new base and I have the armory slots free for it (non base slots)"; "also slots holding a full
-- build, with a confirm naming what gets overwritten")
------------------------------------------------------------------------------
-- The armory slot a new base can go into: a never saved slot first, else one holding a full build
-- (skill points spent; a base holds none). Returns slot, full (true when it holds a build).
-- 2026.12.21.15 (Albert: "why is it trying to overwrite a base in use for one of my current
-- variations?"): a slot whose curse and mundus a variation uses as its base is never offered, even
-- when points were saved in it (B4 WW Thief had skill points).
-- 2026.12.21.19 (Albert: "the addon knows what the bases are and what isn't a base"): protected =
-- the slots the Bases list shows for your variations' bases (A.ProtectedSlots), nothing else.
local function UsedAsBase(b, protected)
    return (protected or A.ProtectedSlots())[b] == true
end

-- /farmory slots: what "Save as a new base" thinks of each armory slot.
function A.SlotReport()
    local protected = A.ProtectedSlots()
    for b = 1, GetNumUnlockedArmoryBuilds() do
        local what
        if IsBlankSlot(b) then what = GetString(SI_FURYSARMORY_SLOTS_BLANK)
        elseif UsedAsBase(b, protected) then what = GetString(SI_FURYSARMORY_SLOTS_USED)
        elseif GetArmoryBuildSkillsTotalSpentPoints(b) > 0 then what = GetString(SI_FURYSARMORY_SLOTS_BUILD)
        else what = GetString(SI_FURYSARMORY_SLOTS_SPARE) end
        local mundus = SlotMundus(b)
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SLOTS_LINE), b, SlotName(b), A.CurseName(GetArmoryBuildCurseType(b)),
            #mundus > 0 and A.MundusText(mundus) or GetString(SI_FURYSARMORY_NONE), GetArmoryBuildSkillsTotalSpentPoints(b), what))
    end
end

-- 2026.12.21.18 (Albert picked "Offer unused bases too"): last, a base slot (nothing spent) that
-- no variation uses, also after a confirm. Third return: "base" for such a slot.
function A.NewBaseSlot()
    local full, spare
    local protected = A.ProtectedSlots()
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if IsBlankSlot(b) then return b, false end
        if not UsedAsBase(b, protected) then
            if GetArmoryBuildSkillsTotalSpentPoints(b) > 0 then
                full = full or b
            else
                spare = spare or b
            end
        end
    end
    if full then return full, true, "build" end
    if spare then return spare, true, "base" end
end

-- Opens the base guide for this one base (curse + mundus), then back to loading the variation.
function A.SetupOneBase(curse, mundus, loadId)
    local slot, full, kind = A.NewBaseSlot()
    if not slot then return end
    local base = { curse = curse, mundus = mundus }
    local function Go()
        Start(true)
        local s = S()
        -- one base only: no extra "your curse first" save into the same slot or for the same curse
        if s.early and (s.early.curse == curse or s.early.slot == slot) then s.early = nil end
        s.oneBase, s.loadId = true, loadId
        s.plan = { { curse = curse, mundus = mundus, slot = slot, names = { (A.Var(loadId) or {}).name } } }
        A.ShowSetup()
    end
    if full then
        local ask = kind == "base" and GetString(SI_FURYSARMORY_NEWBASE_ASK_BASE) or GetString(SI_FURYSARMORY_NEWBASE_ASK)
        local text = zo_strformat(ask, slot, SlotName(slot), A.BaseText(base))
        -- 2026.12.21.33 (Albert: "warn"): the copy kept of a full build has no passives unless
        -- that build was loaded at the armory once (A.KeepArmoryFull). Say so before it is gone.
        if kind ~= "base" then
            local low, hasFull = zo_strlower(SlotName(slot)), false
            for _, var in pairs(A.Char().vars) do
                if var.fromArmory and var.snap and not var.snap.partial
                   and (zo_strlower(var.name) == low or zo_strlower(var.name) == low .. " (armory)") then
                    hasFull = true
                end
            end
            if not hasFull then text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_NEWBASE_ASK_PASSIVES), SlotName(slot)) end
        end
        T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), text, GetString(SI_FURYSARMORY_NEWBASE_BTN), Go)
    else
        Go()
    end
end

function A.ShowSetup()
    if not A.IsOn() then return end
    Build()
    -- a wait from before a reload is over
    local s = S()
    if s and not busy then s.passWait = nil end
    -- 2026.12.19.22 (Albert: "when the checklist starts, close all the other windows, there is too
    -- much on the screen"): the guide is the only Fury's Armory Toolset window left open (a load
    -- that is running keeps its checklist)
    A.HideWalkthrough()
    A.CloseWindowKeepMouse()
    A.HideBankSide()
    A.HideSetWindows()
    A.HideCopy()
    A.HideHubImport()
    A.HideLines()
    if not A.IsLoading() then A.HideChecklist() end
    win:SetHidden(false)
    SetListening(true)
    Refresh()
end

-- done (2026.12.21.57): the guide was finished, not just closed. Opened from Start here, that
-- window comes back: on its next step when the guide is done, else on the step it left.
function A.HideSetup(done)
    if not built then return end
    win:SetHidden(true)
    SetListening(false)
    local back = A.walkBack
    A.walkBack = nil
    if back then A.ShowWalkthrough(done == true and back + 1 or back) end
end

function A.SetupShowing() return built and not win:IsHidden() end

-- 2026.12.21.55 (Albert picked both): per character, not once per PC. The first time the window
-- opens on a character with no variations yet, Start here opens. The next time (or the first
-- time, on a character that has variations), the bases guide is offered once.
function A.OfferSetup()
    local c = A.Char()
    if not c.startShown then
        c.startShown = true
        if next(c.vars or {}) == nil then
            zo_callLater(function() A.ShowWalkthrough() end, 500)
            return
        end
    end
    if c.setupOffered or c.setup then return end
    c.setupOffered = true
    A.SV().setupOffered = true
    zo_callLater(function()
        T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), GetString(SI_FURYSARMORY_SETUP_OFFER_TEXT), GetString(SI_FURYSARMORY_SETUP_START), function() A.ShowSetup() end)
    end, 500)
end

------------------------------------------------------------------------------
-- 2026.12.21.34 (Albert, Command Center review A1-A6): this addon's tiles in Fury's Command
-- Center (an optional addon), registered once every addon has loaded. Each counts only while
-- Armory Toolset is on, for the character you are on.
--   A1 Build not fully on       steps of the last load you skipped or that couldn't be done
--   A2 Gear to put back         pieces you took off, waiting in your bag for the bank
--   A3 Pieces waiting to be made crafted pieces queued for a station, glyphs for an enchanting table
--   A4 Set up my bases          started and not finished
--   A5 Builds with no passives  "From armory" builds whose passives were never read (red: loading
--                               over them, or making a base from their slot, loses those passives)
--   A6 Enchants still wrong     worn pieces with another enchant than the build you are on wants
------------------------------------------------------------------------------
local ENCHANT_EVERY = 30   -- seconds between enchant checks (each one matches the whole build)

-- "From armory" builds that still have no passives (A.KeepArmoryFull fills them in when the
-- armory build is loaded once).
function A.PassivesUnread()
    local list = {}
    for _, var in pairs(A.Char().vars) do
        if var.fromArmory and var.snap and var.snap.partial then list[#list + 1] = var.name end
    end
    table.sort(list)
    return list
end

local function SetupOpen()
    local s = S()
    return s ~= nil and s.started == true and not s.finished
end

local enchantKept = { at = 0 }
local function WrongEnchants()
    if A.IsLoading() then return enchantKept.list or {}, enchantKept.name end
    local now = GetTimeStamp()
    local c = A.Char()
    if now - enchantKept.at >= ENCHANT_EVERY or enchantKept.id ~= c.current then
        local var = c.current and A.Var(c.current)
        enchantKept = { at = now, id = c.current, name = var and var.name, list = var and A.EnchantFixes(A.VarSnap(var)) or {} }
    end
    return enchantKept.list, enchantKept.name
end

function A.RegisterTiles(cc)
    if A.tilesDone then return end
    A.tilesDone = true
    local ADDON = A.Theme.MENU_NAME
    local function On() return A.IsOn() end

    cc:RegisterTile({
        id = "FurysArmory.gaps", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_GAPS_NAME), order = 10,
        glyph = "EsoUI/Art/Armory/newBuild_Icon.dds", essential = true,
        action = { name = GetString(SI_FURYSARMORY_CC_FINISH), tip = GetString(SI_FURYSARMORY_CC_FINISH_TIP) },
        count = function()
            local g = On() and A.Gaps()
            return g and #g.steps or 0, "warn"
        end,
        line = function()
            local g = On() and A.Gaps()
            if not g then return GetString(SI_FURYSARMORY_CC_GAPS_NONE) end
            local names = {}
            for _, step in ipairs(g.steps) do names[#names + 1] = step.name end
            return zo_strformat(GetString(SI_FURYSARMORY_CC_GAPS_LINE), g.name, table.concat(names, ", "))
        end,
        tip = function()
            local g = On() and A.Gaps()
            if not g then return GetString(SI_FURYSARMORY_CC_GAPS_TIP) end
            local lines = { g.name }
            for _, step in ipairs(g.steps) do
                lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_CC_GAPS_STEP), step.name, step.how or "")
            end
            lines[#lines + 1] = GetString(SI_FURYSARMORY_CC_GAPS_TIP)
            return table.concat(lines, "\n")
        end,
        open = function()
            local g = A.Gaps()
            if g then A.ShowChecklist(g.id) else A.ToggleWindow() end
        end,
        menu = function()
            if not A.Gaps() then return {} end
            return { { GetString(SI_FURYSARMORY_CC_DISMISS), function() A.ForgetGaps() cc:Changed("FurysArmory.gaps") end } }
        end,
    })

    cc:RegisterTile({
        id = "FurysArmory.putBack", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_BACK_NAME), order = 20,
        glyph = "EsoUI/Art/Icons/servicemappins/servicepin_bank.dds", essential = true,
        action = {
            name = function() return A.BankerOwned() and GetString(SI_FURYSARMORY_CC_CALL_BANKER) or GetString(SI_LIBFURY_W_OPEN) end,
            tip = GetString(SI_FURYSARMORY_CC_CALL_BANKER_TIP),
        },
        count = function() return On() and A.StorageOn() and A.BackWaiting() or 0, "warn" end,
        line = function()
            local n = On() and A.StorageOn() and A.BackWaiting() or 0
            if n == 0 then return GetString(SI_FURYSARMORY_CC_BACK_NONE) end
            return zo_strformat(GetString(SI_FURYSARMORY_CC_BACK_LINE), n)
        end,
        tip = GetString(SI_FURYSARMORY_CC_BACK_TIP),
        open = function()
            if A.BankerOwned() then A.SummonBanker() else A.ToggleWindow() end
        end,
    })

    local function MakeCounts()
        if not On() then return 0, 0 end
        return A.CraftPending(), #(A.Char().glyphs or {})
    end
    cc:RegisterTile({
        id = "FurysArmory.toMake", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_MAKE_NAME), order = 30,
        glyph = "EsoUI/Art/Inventory/inventory_tabIcon_crafting_up.dds",
        count = function()
            local craft, glyphs = MakeCounts()
            return craft + glyphs, "good"
        end,
        line = function()
            local craft, glyphs = MakeCounts()
            if craft + glyphs == 0 then return GetString(SI_FURYSARMORY_CC_MAKE_NONE) end
            local parts = {}
            if craft > 0 then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_CC_MAKE_CRAFT), craft) end
            if glyphs > 0 then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_CC_MAKE_GLYPHS), glyphs) end
            return table.concat(parts, "; ")
        end,
        tip = GetString(SI_FURYSARMORY_CC_MAKE_TIP),
    })

    cc:RegisterTile({
        id = "FurysArmory.setup", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_SETUP_NAME), order = 40,
        glyph = "EsoUI/Art/Armory/newBuild_Icon.dds", essential = true,
        action = { name = GetString(SI_FURYSARMORY_CC_RESUME), tip = GetString(SI_FURYSARMORY_CC_SETUP_TIP) },
        count = function() return (On() and SetupOpen()) and 1 or 0, "warn" end,
        line = function()
            if On() and SetupOpen() then return GetString(SI_FURYSARMORY_CC_SETUP_LINE) end
            return GetString(SI_FURYSARMORY_CC_SETUP_NONE)
        end,
        tip = GetString(SI_FURYSARMORY_CC_SETUP_TIP),
        open = function() A.ShowSetup() end,
    })

    cc:RegisterTile({
        id = "FurysArmory.passives", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_PASS_NAME), order = 5,
        glyph = "EsoUI/Art/Armory/newBuild_Icon.dds", essential = true,
        action = { name = GetString(SI_FURYSARMORY_CC_FIX), tip = GetString(SI_FURYSARMORY_CC_PASS_ACTION_TIP) },
        count = function() return On() and #A.PassivesUnread() or 0, "bad" end,
        line = function()
            local list = On() and A.PassivesUnread() or {}
            if #list == 0 then return GetString(SI_FURYSARMORY_CC_PASS_NONE) end
            return zo_strformat(GetString(SI_FURYSARMORY_CC_PASS_LINE), #list, table.concat(list, ", "))
        end,
        tip = GetString(SI_FURYSARMORY_CC_PASS_TIP),
        open = function() A.ShowSetup() end,
    })

    cc:RegisterTile({
        id = "FurysArmory.enchants", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_ENCH_NAME), order = 50,
        glyph = "EsoUI/Art/Crafting/enchantment_tabIcon_potency_up.dds",
        action = { name = GetString(SI_FURYSARMORY_ENCHANT_FIX_YES), tip = GetString(SI_FURYSARMORY_CC_ENCH_ACTION_TIP) },
        count = function()
            if not On() then return 0 end
            return #(WrongEnchants()), "good"
        end,
        line = function()
            local list, name = WrongEnchants()
            if not On() or #list == 0 then return GetString(SI_FURYSARMORY_CC_ENCH_NONE) end
            return zo_strformat(GetString(SI_FURYSARMORY_CC_ENCH_LINE), name or "", #list)
        end,
        tip = function()
            local list = WrongEnchants()
            if not On() or #list == 0 then return GetString(SI_FURYSARMORY_CC_ENCH_TIP) end
            return A.EnchantFixText(list) .. "\n" .. GetString(SI_FURYSARMORY_CC_ENCH_TIP)
        end,
        open = function()
            local list = WrongEnchants()
            if #list > 0 then
                A.FixEnchants(list)
                enchantKept.at = 0
            else
                A.ToggleWindow()
            end
        end,
    })
end
