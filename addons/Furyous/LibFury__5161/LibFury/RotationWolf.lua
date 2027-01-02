-- The rotation bar as a werewolf. The game keeps a third bar for that time, so it has its own skills, jobs and order
-- here, and the rotation bar takes them by itself. The jobs are filled in at first; the player can change every one.

local L = LibFury
local Rot = L.Roles.Rotation
local Track = Rot.Track
local Wolf = {}
Rot.Wolf = Wolf

local BAR = HOTBAR_CATEGORY_WEREWOLF
local LOOK_MS = 100             -- between two looks at what is on the bar
local RAMPAGE_MS = 20000        -- Rampage runs this long
local RAMPAGE_COST = 250        -- only the preview counts up to it: in the game the slot itself tells when it is ready
local ULT = 32455               -- one place for all three ultimates and for what they turn into

-- At a full Fury bar the slot holds Rampage, under an id of its own. With these it still turns you back.
local TURNS_BACK = { [32455] = true, [39075] = true, [39076] = true }
-- Close to the enemy Pounce is another skill, with the damage over time. From afar it has none.
local NEAR = { [137156] = 32632, [137164] = 39104, [137184] = 39105 }
local FAR = { [32632] = true, [39104] = true, [39105] = true }

-- The first job of each skill, and the seconds its text names (Jan 2027): five skills with two morphs each, and ULT.
local FIRST = {
    [32632] = { "dot", 12 }, [39104] = { "dot", 12 }, [39105] = { "dot", 12 },      -- Pounce, Feral, Brutal
    [58310] = { "heal" }, [58317] = { "buff", 20 }, [58325] = { "heal" },           -- Hircine's Bounty, Rage, Fortitude
    [32633] = { "buff", 30 }, [39113] = { "buff", 20 }, [39114] = { "buff", 15 },   -- Roar, Ferocious, Deafening
    [58405] = { "spam" }, [58742] = { "spam" }, [58798] = { "spam" },               -- Gnash, Rip and Tear, Bloody Gnash
    [58855] = { "dot", 10 }, [58864] = { "spam" }, [58879] = { "dot", 10 },         -- Rending Claws, Claw Fury, Bloodclaws
    [ULT] = { "ult" },
}

-- The id a skill is kept under: the one you bought, also while the game has another one in the slot.
function Wolf.KeyOf(id, slot)
    if slot == L.ULT_SLOT then return ULT end
    if FIRST[id] then return id end
    if NEAR[id] then return NEAR[id] end
    local bought = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(id)
    local key = bought and bought:GetAbilityId()
    return FIRST[key] and key or id
end

function Wolf.IsFar(id) return FAR[id] == true end

local function NewSkill(sk, id, slot)
    local skill = Track.NewSkill(sk, id, slot, BAR)
    skill.key, skill.where = Wolf.KeyOf(id, slot), { [BAR] = slot }
    local first = FIRST[skill.key]
    if first then
        skill.preset = first[1]
        if first[2] then skill.dur, skill.ownDur = first[2] * 1000, first[2] * 1000 end
    end
    if skill.ult then skill.cost, skill.shut = RAMPAGE_COST, TURNS_BACK[id] == true end
    return skill
end

-- The skills on the werewolf bar, as Track.Skills gives those of the other two. Empty when you are no werewolf.
-- Made again when a slot holds another skill, so name and picture are the ones of this moment.
local ids, list, sign, lookedAt = {}, {}, nil, nil
function Wolf.Skills()
    local now = GetFrameTimeMilliseconds()
    if lookedAt and now - lookedAt < LOOK_MS then return list end
    lookedAt = now
    for slot = L.FIRST_SKILL_SLOT, L.ULT_SLOT do ids[slot] = L.Loadout.Slot(slot, BAR) end
    local newest = table.concat(ids, ",", L.FIRST_SKILL_SLOT, L.ULT_SLOT)
    if newest == sign then return list end
    sign, list = newest, {}
    local sk = L.Roles.Skills.Cached()
    for slot = L.FIRST_SKILL_SLOT, L.ULT_SLOT do
        if ids[slot] > 0 then list[#list + 1] = NewSkill(sk, ids[slot], slot) end
    end
    return list
end

-- Is there more than the ultimate, which everybody who was bitten once may have on that bar?
function Wolf.Has()
    local skills = Wolf.Skills()
    return #skills > 1 or (#skills == 1 and not skills[1].ult)
end

-- The ultimate counts as full when the slot holds Rampage (skill.shut), but not while one still runs.
function Wolf.Ult(now)
    local cast = Track.CastAt(ULT)
    return cast and now - cast < RAMPAGE_MS and 0 or math.huge
end

function Wolf.NewSaved()
    local saved = Rot.NewSaved()
    saved.own = { rotUlt = "ready" }    -- the settings that count for the werewolf alone
    return saved
end
