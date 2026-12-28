RotationHelper = RotationHelper or {}
RotationHelper.Catalog = {}

local Catalog = RotationHelper.Catalog
local T = RotationHelper.T or function(text) return text end
local definitions = {}
local byId = {}
local byName

-- Reference IDs are checked against the installed LuiData ability tables and
-- FAB+ config.lua. Names are obtained from ESO, so ranks and skill styles do
-- not require an English client or a particular icon.
-- https://github.com/DakJaniels/FancyActionBarPlus/blob/main/FancyActionBar%2B/config.lua
local function Define(key, ids, names, rule)
    rule.key = key
    rule.known = true
    rule.prebuff = rule.prebuff == true
    rule.requiresTarget = rule.requiresTarget == true
    rule.requiresCorpse = rule.requiresCorpse == true
    local definition = { ids = ids, names = names, rule = rule }
    definitions[#definitions + 1] = definition
    for _, id in ipairs(ids) do byId[id] = definition end
end

-- This policy belongs only to Power Overload, not Energy/base Overload or
-- ordinary ultimates. The 21 points are spent by attacks, not by toggling.
Define("power_overload", {24806}, {"Power Overload"}, {
    kind = "ultimate", priority = 90, toggle = true, requiresTarget = false,
    overload = {openAbove = 490, closeBelow = 150, attackCost = 21, reserve = 133, openGcd = 1,
        -- 0.11.121 (user request): what a reset or a first use starts with.
        -- Settings and codes made before keep their own values.
        start = {openAt = 400, reopenLock = true, dump = true, dumpPercent = 15}},
})

-- Preserve the existing saved ultimate key. This timing preference belongs
-- only to Pummeling Goliath, not the base or Ravenous transformation.
Define("ability:118664", {118664}, {"Pummeling Goliath"}, {
    kind = "ultimate", priority = 90, duration = 20, minRecast = 1,
    requiresTarget = false, goliath = true,
})

-- The transformed ultimate is Rampage, not the normal Ultimate-funded
-- transformation. Its native resource bar is Fury (Update50 and later).
Define("werewolf_rampage", {267425}, {"Rampage", "Enduring Rampage"}, {
    kind = "ultimate", priority = 90, werewolfFury = true, furyRequired = 1000,
    duration = 0, preserveDuration = true, minRecast = 1, requiresTarget = false,
})

-- Keep the existing manual keys. Carnage refreshes the FULL duration at
-- its new stack (12/22/32), rather than appending10 to the remaining time.
Define("ability:137184", {137184, 137186}, {"Brutal Carnage"}, {
    kind = "dot", priority = 72, duration = 12, minRecast = 1, requiresTarget = true,
    targetEffectIds = {137184}, durationEffectId = 137184, preserveDuration = true,
    stackDurations = {12, 22, 32}, strictRefreshWindow = true,
})
Define("ability:58879", {58879}, {"Bloodclaws", "Claws of Life"}, {
    kind = "dot", priority = 71, duration = 10, minRecast = 1, requiresTarget = true,
    targetEffectIds = {58880}, durationEffectId = 58880, preserveDuration = true,
    directHitConfirmsCast = true, strictRefreshWindow = true,
})
Define("ability:58317", {58317}, {"Hircine's Rage"}, {
    kind = "buff", role = "heal", priority = 80, duration = 20, minRecast = 1,
    requiresTarget = false, autoRotation = false,
    durationEffectId = 58319, playerEffectIds = {58319}, playerEffectByName = true,
})

-- Roar's fear/off-balance and synergy registration are not its player buff.
-- IDs: installed Srendarr Major Courage family and LuiData Feeding Frenzy.
-- Keep these separate from playerEffectIds: receiving a synergy or another
-- player's Courage must never be counted as a new Roar cast.
Define("ability:39113", {39113}, {"Ferocious Roar"}, {
    kind = "buff", priority = 80, duration = 20, minRecast = 1,
    requiresTarget = false, preserveDuration = true, strictRefreshWindow = true,
    buffChoices = {
        courage = {duration = 20, effectIds = {66902, 109966, 109994, 110020, 120015,
            172867, 187904, 221536, 214431, 249158, 137295}},
        frenzy = {duration = 30, effectIds = {131353}, synergyId = 58775},
    },
})

-- Keep the existing manual key so the player's Sorcerer order and settings
-- survive recognition of this previously generic Direct skill.
Define("ability:24165", {24165}, {"Bound Armaments"}, {
    kind = "spammable", priority = 80, requiresTarget = true, minRecast = 1,
    stackEffectIds = {203447, 130293}, minStacks = 4, maxStacks = 8, consumeStacks = 4,
    lightAttackStacks = 1, maxOnlyStacks = 4,
})

-- 0.11.66 (user request): Molten Whip only with three Seething Fury stacks.
-- Each different Dragonknight class skill used in combat adds a stack (max 3,
-- the whip spends all). The buff's ID is learned from its name the first
-- time it appears; 122658 is a candidate only. Keep the existing manual key.
Define("ability:20805", {20805}, {"Molten Whip"}, {
    kind = "spammable", priority = 80, requiresTarget = true, minRecast = 1,
    stackEffectIds = {122658}, stackEffectNames = {"Seething Fury"},
    minStacks = 3, maxStacks = 3, consumeStacks = 3, classSkillStacks = 1, maxOnlyStacks = 3,
    stackDuration = 10, topWhenFull = true, -- 0.11.79: top of the list at 3 stacks -- "within 10 seconds"
})

-- 0.11.72: Arcanist Crux (up to 3). Generators below add one; Fatecarver and
-- Tentacular Dread consume all, +33% damage per Crux (game tooltips, 12.1.7).
-- "Yalnızca en yüksek yükte öner" (default on) holds them for 3 Crux. The
-- buff's ID is learned from its name "Crux" like Seething Fury.
-- 0.11.84: checked against every Arcanist tooltip (12.1.7). The buff's ID
-- (184220; the same in Combat Metronome and LUI) is also given directly, so
-- the count no longer waits for a name event; the other skills that consume Crux empty the pool in the forecast.
-- Not cast-driven, left to the live buff: Tome-Bearer's Inspiration and its
-- morphs (a pulse, only at 0 Crux), Cruxweaver Armor (when hit), Apocryphal
-- Gate (on teleport), Abyssal Emergence / Fate Realigned / Ink-Scribe's Verve.
Catalog.CruxEffectId = 184220
local CRUX_GENERATORS = {}
for _, id in ipairs({185794, 185803, 182977, -- Runeblades, Writhing, Escalating
    183006, -- Cephaliarch's Flail
    183165, 183430, 186531, -- Runic Jolt, Runic Sunder, Runic Embrace
    183261, 186189, 186191, -- Runemend, Evolving, Audacious
    186207, -- Chakram of Destiny (Tidal Chakram consumes instead)
    238169, 238238, 238429, 238545}) do CRUX_GENERATORS[id] = true end -- Vengeance Runeblades, Runic Jolt, Runemend, Gate
local CRUX_CONSUMERS = {}
for _, id in ipairs({185894, 185901, 183241, -- Runespite Ward, Spiteward of the Lucid Mind, Impervious Runeward
    186477, -- Unbreakable Fate
    183537, 186193, 186200, -- Remedy Cascade, Cascading Fortune, Curative Surge
    198309, 198330, 198537, -- the same three, Stamina-cost IDs (LUI's Crux map)
    186209, -- Tidal Chakram
    238249, 238482}) do CRUX_CONSUMERS[id] = 3 end -- Vengeance Runespite Ward, Remedy Cascade
for _, spender in ipairs({{{185805, 193331}, "Fatecarver"}, {{183122, 193397}, "Exhausting Fatecarver"},
    {{186366, 193398}, "Pragmatic Fatecarver"}, {{185823, 185825}, "Tentacular Dread"},
    {{238174}, "Vengeance Fatecarver"}}) do
    Define("ability:" .. spender[1][1], spender[1], {spender[2]}, {
        kind = "spammable", priority = 80, requiresTarget = true, minRecast = 1,
        stackEffectIds = {Catalog.CruxEffectId}, stackEffectNames = {"Crux"},
        minStacks = 3, maxStacks = 3, consumeStacks = 3,
        stackGainIds = CRUX_GENERATORS, stackSpendIds = CRUX_CONSUMERS,
        stackGroup = "crux", maxOnlyStacks = 3,
        -- 0.11.87: "Kanal sürerken bar değiştirmeyi engelle" offered (off by default).
        swapLockOption = spender[2] ~= "Tentacular Dread" or nil,
    })
end

-- 0.11.78 (user request): Claw Fury deals 25% more per Blood Hunger and
-- spends all of it when the channel ends; best at 4 stacks (the player's
-- figure; the tooltip names no cap). Roar and Deafening Roar add one,
-- Ferocious Roar two, Bloodclaws one; Gnash and its morphs spend one.
Define("ability:58864", {58864}, {"Claw Fury"}, {
    kind = "spammable", priority = 80, requiresTarget = true, minRecast = 1,
    stackEffectNames = {"Blood Hunger"}, minStacks = 1, maxStacks = 4, consumeStacks = 4,
    stackGainIds = {[32633] = 1, [39113] = 2, [39114] = 1, [58879] = 1},
    stackSpendIds = {[58405] = 1, [58742] = 1, [58798] = 1}, maxOnlyStacks = 4,
})

Define("ability:46324", {46324}, {"Crystal Fragments"}, {
    kind = "spammable", priority = 75, requiresTarget = true, minRecast = 1,
    procEffectIds = {46327}, normalCastDuration = 0.8, maxStacks = 1, consumeStacks = 1,
})

-- Slot trackers can expose only the3.5s first explosion or the8.5s tail.
-- Neither changes the full12s cycle. Preserve existing manual rotation keys.
Define("ability:24330", {24330, 24331}, {"Haunting Curse"}, {
    kind = "burst", priority = 70, requiresTarget = true, minRecast = 1, duration = 12,
    fullBurstDuration = 12, burstFirstPhase = 3.5, burstLastPhase = 8.5,
})

-- A queued Hurricane can see a GCD owned by a late Stampede. Its own buff,
-- success result or refreshed slot timer must prove the activation first.
Define("ability:23231", {23231}, {"Hurricane"}, {
    kind = "dot", priority = 70, prebuff = true, duration = 20, minRecast = 1,
    requiresOwnCastProof = true, playerEffectIds = {23231}, requiresTarget = false,
})

Define("sacrifice", {114860, 117330}, {"Sacrificial Bones"}, {
    kind = "buff", priority = 95, prebuff = true, duration = 10,
    minRecast = 3, activationDelay = 2.5, refreshLead = 2.5,
    effectIds = {114863},
})
Define("grave_lords_sacrifice", {117749}, {"Grave Lord's Sacrifice"}, {
    kind = "buff", priority = 95, prebuff = true, duration = 20,
    minRecast = 3, activationDelay = 2.5, refreshLead = 2.5,
    effectIds = {117750, 117757},
})
-- Blastbones rises after 2.5 s, leaps at the target and leaves a corpse when
-- it dies: a corpse is expected about 2,8 s after the cast (in game the
-- corpse skill became usable 2,7-2,8 s after Blastbones). It cannot be ready
-- before the skeleton rises (minRecast 2.5); after that the game's slot
-- cooldown (the skill is locked while its skeleton lives) decides.
Define("blastbones", {117690, 117693}, {"Blighted Blastbones"}, {
    kind = "blastbones", priority = 110, minRecast = 2.5, requiresTarget = true,
    -- A queued button can show a fresh GCD without ever summoning (178k
    -- parse,943.318). Its own summon/timer must prove the cast first.
    requiresOwnCastProof = true,
    effectIds = {117691}, activationEffectIds = {117691}, corpseDelay = 2.8,
    -- Its explosion reports as "Blighted Skeletal Detonation" (Combat Metrics).
    damageIds = {117715},
})
-- Skulls: every third cast (any Necromancer ability in combat counts) is
-- empowered and creates a corpse near the enemy, at most once per 3 s. The
-- slotted ability ID shows the charge: base, 1, 2 (FAB+ config.lua).
Define("flame_skull", {114108, 123683, 123685}, {"Flame Skull"}, {
    kind = "spammable", priority = 10, requiresTarget = true,
    skullStacks = {114108, 123683, 123685}, corpseOnEmpowered = true, corpseCooldown = 3,
})
Define("venom_skull", {117624, 123699, 123704}, {"Venom Skull"}, {
    kind = "spammable", priority = 10, requiresTarget = true,
    skullStacks = {117624, 123699, 123704}, corpseOnEmpowered = true, corpseCooldown = 3,
})
Define("ricochet_skull", {117637, 123718, 123719}, {"Ricochet Skull"}, {
    kind = "spammable", priority = 10, requiresTarget = true,
    skullStacks = {117637, 123718, 123719}, corpseOnEmpowered = true, corpseCooldown = 3,
})
-- Boneyard consumes a corpse on cast (for 30% more damage) when one is there.
-- It can be cast without one, so it is only suggested once a corpse will be
-- under it (wantsCorpse; the player can turn this off per skill).
Define("boneyard", {115252, 117805, 117850}, {"Boneyard", "Unnerving Boneyard", "Avid Boneyard"}, {
    kind = "dot", priority = 82, duration = 10, minRecast = 1,
    requiresTarget = true, effectIds = {115255, 117807, 117852}, consumesCorpse = true, wantsCorpse = true,
    -- A cancelled ground placement can share a frame/GCD with Skull's use
    -- callback. Only this skill's own success or fresh timer proves it landed.
    requiresOwnCastProof = true,
    -- Ground placement can deliver its own success just beyond the generic
    --450ms input window. This is a bounded wait for proof, never a cast.
    ownCastProofWindow = 0.6,
    -- Avid Boneyard's damage (Combat Metrics: 117854).
    damageIds = {117854},
})
Define("skeletal_mage", {114317, 118680, 118726}, {"Skeletal Mage", "Skeletal Archer", "Skeletal Arcanist"}, {
    kind = "summon", priority = 85, prebuff = true, duration = 20, minRecast = 1,
    effectIds = {114317, 118680, 118726},
    -- Skeletal Archer's arrows: "Deathbolt", every ~2 s, rising (Combat Metrics).
    damageIds = {122774},
})
Define("shocking_siphon", {115924}, {"Shocking Siphon"}, {
    kind = "dot", priority = 74, duration = 20, minRecast = 1,
    requiresTarget = true, requiresCorpse = true, effectIds = {116445},
})
Define("mystic_siphon", {118008}, {"Mystic Siphon"}, {
    kind = "dot", priority = 74, duration = 20, minRecast = 1,
    requiresTarget = true, requiresCorpse = true, effectIds = {118009},
})
Define("detonating_siphon", {118763}, {"Detonating Siphon"}, {
    kind = "dot", priority = 74, duration = 20, minRecast = 1,
    requiresTarget = true, requiresCorpse = true, effectIds = {118764},
    -- Ticks and the final detonation (Combat Metrics).
    damageIds = {118766, 123082},
})
Define("ghostly_embrace", {118308}, {"Ghostly Embrace"}, {
    kind = "dot", priority = 66, duration = 5, minRecast = 1,
    requiresTarget = true, effectIds = {118309},
})
Define("bone_armor", {115206}, {"Bone Armor"}, {
    kind = "buff", priority = 35, prebuff = true, duration = 20, minRecast = 1,
    effectIds = {115206, 115211},
})
-- Beckoning Armor taunts ranged enemies. It is recognized but excluded from
-- a damage rotation; recommending it can disrupt a group's tank.
Define("beckoning_armor", {118237}, {"Beckoning Armor"}, {kind = "ignore"})
Define("summoners_armor", {118244}, {"Summoner's Armor"}, {
    kind = "buff", priority = 40, prebuff = true, duration = 30, minRecast = 1,
    effectIds = {118244, 118246},
})
Define("spirit_mender", {115710, 118912}, {"Spirit Mender", "Spirit Guardian"}, {
    kind = "summon", priority = 32, prebuff = true, duration = 16, minRecast = 1,
    effectIds = {115710, 118912},
})
Define("intensive_mender", {118840}, {"Intensive Mender"}, {
    kind = "summon", priority = 30, prebuff = true, duration = 8, minRecast = 1,
    effectIds = {118840},
})
Define("scythe", {115115, 118226, 118223}, {"Death Scythe", "Ruinous Scythe", "Hungry Scythe"}, {
    kind = "spammable", priority = 8, requiresTarget = true,
})
Define("colossus", {122174, 122388, 122395}, {"Frozen Colossus", "Glacial Colossus", "Pestilent Colossus"}, {
    kind = "ultimate", priority = 90, minRecast = 3, requiresTarget = true,
})

-- Banner is a maintained toggle, not an expiring DoT. Script combinations
-- can have different bound names; the base and focus/effect IDs cover those
-- reported in the current FAB+ Banner family.
Define("banner", {
    217699, 217704, 217705, 217706, 227003, 227004, 227007, 227008,
    227009, 227029, 227030, 227066, 227067, 227069, 227070, 227071,
    227073, 227082, 227085, 227086, 227087, 227088, 227089, 227091,
    227092, 227093, 227094, 227095, 227096, 227101, 227102, 227103,
    227104, 227106, 227107, 227108, 227109, 227110, 227111, 227112,
    227113, 227115, 227116, 227120, 227123, 227600, 230289, 230293, 231753,
}, {"Banner Bearer", "Sundering Banner"}, {
    kind = "buff", priority = 120, prebuff = true, duration = 3600,
    minRecast = 1, toggle = true,
})

-- Common weapon skills used with Necromancer. Only explicitly understood
-- skills are eligible: an unknown skill is never guessed to be an attack.
Define("stampede", {38788}, {"Stampede"}, {
    kind = "dot", priority = 79, duration = 15, minRecast = 1,
    requiresTarget = true, requiresOwnCastProof = true, effectIds = {38791, 126475},
    -- The area's damage (Combat Metrics: 126474).
    damageIds = {126474},
    -- The maintained ground effect has its own duration. A slot can instead
    -- report a short impact/secondary effect (or Merciless Charge's timer).
    durationEffectId = 126475, preserveDuration = true, playerEffectIds = {126475},
    -- Srendarr AuraData.specialProcs[38792] starts the ground timer from
    -- EVENT_COMBAT_EVENT. 126475 supplies duration; it need not be a buff.
    combatEffectIds = {38792},
})
Define("carve", {38745}, {"Carve"}, {
    kind = "dot", priority = 72, duration = 12, minRecast = 1,
    defaultRefreshBefore = 2, -- 0.11.74: the only DoT that keeps 2 s by default
    requiresTarget = true, effectIds = {38747},
    -- 38745 is the initial hit; the existing bleed ticks use 38747.
    directHitConfirmsCast = true,
    -- The bleed (38747, as in FAB+ config.lua) lives on the target. A hit on a
    -- bleeding target extends it by 10 s up to 32 s, so its remaining time is
    -- read from the target's debuffs. The slot timer may show Carve's 6 s
    -- damage shield, so it cannot replace the bleed duration.
    targetEffectIds = {38747}, extendDuration = 10, maxDuration = 32,
    durationEffectId = 38747, preserveDuration = true,
})
Define("blade_cloak", {28613, 38901, 38906}, {"Blade Cloak", "Quick Cloak", "Deadly Cloak"}, {
    kind = "dot", priority = 73, prebuff = true, duration = 20, minRecast = 1,
    selfCast = true, -- 0.11.115: no target needed as a prebuff
    requiresTarget = true, effectIds = {62522, 62529, 62547},
})
Define("twin_slashes", {28379, 38839, 38845}, {"Twin Slashes", "Rending Slashes", "Blood Craze"}, {
    kind = "dot", priority = 71, duration = 20, minRecast = 1,
    requiresTarget = true, effectIds = {29293, 38841, 38848},
})
Define("flurry", {28607, 38857, 38846}, {"Flurry", "Rapid Strikes", "Bloodthirst"}, {
    kind = "spammable", priority = 9, requiresTarget = true,
})
Define("wrecking_blow", {38807, 38814}, {"Wrecking Blow", "Dizzying Swing"}, {
    kind = "spammable", priority = 9, requiresTarget = true,
})
Define("executioner", {28302, 38823, 36630}, {"Reverse Slash", "Reverse Slice", "Executioner"}, {
    kind = "execute", priority = 65, requiresTarget = true, executeThreshold = 25,
})
Define("barbed_trap", {35750, 40372, 40382}, {"Trap Beast", "Lightweight Beast Trap", "Barbed Trap"}, {
    kind = "dot", priority = 76, duration = 20, minRecast = 1, requiresTarget = true,
    -- Barbed Trap gives Minor Force (+10% critical damage) while it runs.
    critDamageBonus = 0.10,
})

local function Normalize(name)
    if type(name) ~= "string" then return "" end
    if zo_strformat and SI_ABILITY_NAME then name = zo_strformat(SI_ABILITY_NAME, name) end
    name = name:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%^[^%s]*", "")
    name = name:gsub("’", "'"):gsub("^%s+", ""):gsub("%s+$", "")
    return zo_strlower and zo_strlower(name) or string.lower(name)
end

local function BuildNameIndex()
    byName = {}
    for _, definition in ipairs(definitions) do
        for _, name in ipairs(definition.names) do byName[Normalize(name)] = definition end
        if GetAbilityName then
            for _, id in ipairs(definition.ids) do
                local name = Normalize(GetAbilityName(id, "player"))
                if name ~= "" then byName[name] = definition end
            end
        end
    end
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = Copy(item) end
    return copy
end

function Catalog.Resolve(id)
    id = tonumber(id)
    local definition = byId[id]
    if not definition and id and GetAbilityName then
        if not byName then BuildNameIndex() end
        definition = byName[Normalize(GetAbilityName(id, "player"))]
    end
    if not definition then
        local inferred = RotationHelper.SkillCatalog and RotationHelper.SkillCatalog.Resolve(id)
        return inferred or {kind = "ignore", known = false}
    end
    local rule = Copy(definition.rule)
    rule.role = rule.role or ({spammable = "direct", summon = "pet", blastbones = "burst"})[rule.kind] or rule.kind
    rule.classificationSource, rule.classificationConfidence = "policy", "high"
    local skills = RotationHelper.SkillCatalog
    if skills and skills.IsDefensive then rule.defensive = skills.IsDefensive(rule, id) or nil end
    -- Use live durations for maintainable effects. Sacrifice and Banner need
    -- explicit durations: their APIs can describe the temporary skeleton or
    -- toggle, rather than the buff being maintained.
    if GetAbilityDuration and rule.duration and not rule.toggle
        and not rule.activationDelay and not rule.fullBurstDuration and not rule.buffChoices and rule.kind ~= "blastbones" then
        local duration = GetAbilityDuration(rule.durationEffectId or id, nil, "player") or 0
        if duration > 0 then rule.duration = duration / 1000 end
    end
    return rule
end

function Catalog.BeginRefresh()
    if RotationHelper.SkillCatalog then RotationHelper.SkillCatalog.BeginRefresh() end
end

-- Stable set IDs checked in installed LibSets/Data/LibSets_Data_SetNames.lua.
local SET = {corpseburster = 777, signet = 848, merciless = 369,
    perfectedMerciless = 522, nullArca = 767, perfectedNullArca = 772, huntsmanWarmask = 845}
Catalog.SetIds = SET
-- Set845: installed LibSets names. Target Mark252048 differs from player
-- buff252050; the latter cannot prove that THIS enemy is marked.
-- Effect reference: github.com/brainsnorkel/WarMask/blob/master/WarMask.lua
Catalog.Warmask = {setId = SET.huntsmanWarmask, markId = 252048, refreshBefore = 5}

-- 0.11.116: the scribing script "Assassin's Misery" on Traveling Knife: for
-- 10 s status effects are twice as likely on its target. The debuff carries
-- the name of the skill that brought it, whoever cast it. (On Elemental
-- Explosion and Trample, the only others that take the script, it causes three
-- status effects at once and leaves no debuff.)
Catalog.Misery = {script = 29, name = "assassin's misery", grimoire = 7, grimoireName = "knife", effectId = 217353, seconds = 10.5}

local function SetCount(gear, id, bar)
    if not gear then return 0 end
    local bars = gear.setCountsByBar
    if bars and bar ~= nil and bars[bar] then return bars[bar][id] or 0 end
    if bars and bar == nil then
        local maximum = 0
        for _, counts in pairs(bars) do maximum = math.max(maximum, counts[id] or 0) end
        return maximum
    end
    local set = gear.sets and gear.sets[id]
    return set and (set.count or set.maxEquipped or 0) or 0
end

function Catalog.ApplyGear(skills, gear)
    for _, skill in ipairs(skills or {}) do
        -- Restore fresh base values so unequipping a set reverses its policy.
        local base = Catalog.Resolve(skill.id)
        if not base.known and skill.baseId then base = Catalog.Resolve(skill.baseId) end
        skill.kind, skill.priority, skill.role = base.kind, base.priority, base.role
        skill.gearReason, skill.directBonus = nil, nil
        -- Whatever sits in the ultimate slot is an ultimate, so an unlisted one
        -- (e.g. Flawless Dawnbreaker) is still recognized. Like every
        -- ultimate it is suggested only once ultimate suggestions are on.
        if not base.known and skill.slot == 8 then
            skill.kind, skill.known, skill.role = "ultimate", true, "ultimate"
        end
        if skill.key == "detonating_siphon" and SetCount(gear, SET.corpseburster, skill.bar) >= 5 then
            -- Below the upkeep DoTs (72-92): a corpse waits a GCD; a DoT or
            -- Maelstrom/Minor Force gap does not. Above it Siphon took every
            -- Blastbones corpse and Boneyard was never cast (0.5.1 trace).
            skill.kind, skill.priority, skill.role = "spammable", 70, "direct"
            skill.gearReason = "Corpseburster: kullanılabilir cesedi tüket"
        elseif skill.key == "stampede" and
            (SetCount(gear, SET.merciless, skill.bar) + SetCount(gear, SET.perfectedMerciless, skill.bar) >= 2) then
            skill.priority = 92
            skill.gearReason = "Maelstrom: Stampede alanını koru"
            -- While its area is up, direct damage is 12% higher (execute rule).
            skill.directBonus = 0.12
        end
    end
end

function Catalog.GetGearNotes(gear)
    local notes = {}
    if SetCount(gear, SET.signet) >= 1 then
        notes[#notes + 1] = T("Shattered Paths Signet: Ultimate biriktir; otomatik Ultimate önerisi varsayılan olarak kapalı.")
    end
    if SetCount(gear, SET.corpseburster) >= 5 then
        notes[#notes + 1] = T("Corpseburster: Detonating Siphon, setin 5 parçasının etkin olduğu barda ceset varsa tekrar önerilir.")
    end
    if SetCount(gear, SET.nullArca) + SetCount(gear, SET.perfectedNullArca) >= 5 then
        notes[#notes + 1] = T("Null Arca: Skill aralarına light attack eklemeyi sürdür.")
    end
    return notes
end
