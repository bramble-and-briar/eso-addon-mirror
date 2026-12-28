RotationHelper = RotationHelper or {}
local RH = RotationHelper
local Profile = {}
RH.Profile = Profile
local T = RH.T or function(text) return text end
local F = RH.F or string.format

local kinds = {buff = true, dot = true, summon = true, blastbones = true,
    spammable = true, execute = true, ultimate = true, ignore = true, burst = true, heal = true, hot = true}
local priorities = {blastbones = 100, ultimate = 90, heal = 85, hot = 85, buff = 80, summon = 75,
    dot = 70, burst = 70, execute = 60, spammable = 10, ignore = 0}
local TIMED_KINDS = {dot = true, buff = true, summon = true, hot = true}
local DIRECT_KINDS = {spammable = true, blastbones = true, execute = true, ultimate = true}

-- The priority list has sections: the prebuff list (before the fight), the
-- rotation (in combat) and up to four execute rotations (in combat, under a
-- target health percent). Each section is an ordered list of skill keys; a
-- skill that is in no section is not suggested there. A skill's rules (type,
-- timings, corpse) are its own and the same in every section.
local PREBUFF, MAIN = -1, 0
Profile.PREBUFF, Profile.MAIN = PREBUFF, MAIN
local MAX_PHASES = 4
Profile.MAX_PHASES = MAX_PHASES
local PHASE_HYSTERESIS = 1 -- a percent; a heal by a hair does not flip back

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = copy(item) end
    return result
end

local function number(value, minimum, maximum, integer)
    value = tonumber(value)
    if not value or value ~= value then return nil end
    value = math.max(minimum, math.min(maximum, value))
    return integer and math.floor(value) or value
end

local function indexIn(list, key)
    for index, item in ipairs(list or {}) do if item == key then return index end end
end

local function removeFrom(list, key)
    for index = #list, 1, -1 do if list[index] == key then table.remove(list, index) end end
end

local function unique(list)
    local result, seen = {}, {}
    for _, key in ipairs(list or {}) do
        if type(key) == "string" and not seen[key] then result[#result + 1], seen[key] = key, true end
    end
    return result
end

local function changed()
    if RH.ResetRecommendation then RH.ResetRecommendation() end
    if RH.Refresh then RH.Refresh() end
    if RH.UI and RH.UI.window and RH.Update then RH.Update() end
    if RH.Panel and RH.Panel.IsShown and RH.Panel.IsShown() then RH.Panel.Refresh() end
end

-- Only the manual order exists (the automatic order was removed in 0.7.0).
function Profile.GetMode()
    return "manual"
end

-- A skill's own rules. Membership in the sections is kept in the lists.
local function defaults(skill)
    local start = skill.overload and skill.overload.start
    return {
        refreshBefore = skill.kind == "dot" and (skill.defaultRefreshBefore or RH.saved.dotRefreshBefore or 0.5)
            or (RH.saved.refreshWindow or 0.25),
        everyNCasts = skill.castInterval or 0, castDefault = skill.castInterval and true,
        kind = skill.kind or "ignore", autoKind = true, duration = 0,
        trackDebuff = skill.miseryDebuff and true,
        needsCorpse = skill.wantsCorpse == true or skill.requiresCorpse == true,
        procOnly = skill.procEffectIds and false,
        overloadOpenAt = start and start.openAt, overloadReopenLock = start and start.reopenLock,
        overloadDump = start and start.dump, overloadDumpPercent = start and start.dumpPercent,
        boundMinStacks = skill.lightAttackStacks and 4,
        roarBuff = skill.buffChoices and "courage",
        goliathSameBar = skill.goliath and false,
        goliathTracker = skill.goliath and false,
        stackMaxOnly = skill.maxOnlyStacks and true,
        stackTop = skill.maxOnlyStacks and skill.topWhenFull == true,
        channelSwapLock = skill.swapLockOption and false,
    }
end

-- Where a skill goes the first time a character's lists are made.
-- 0.11.116: a buff without any damage in it (armor, shields) only when added
-- by hand; it would cost a GCD of damage every time.
-- 0.11.117: a scribed skill the game calls neither damage nor heal joins when
-- it was seen to hit or brings Assassin's Misery (Shattering Knife was left out).
local function joinsRotation(skill)
    local scribed = skill.craftedId and skill.role == "utility"
        and (skill.miseryDebuff or RH.Damage and RH.Damage.HasHit and RH.Damage.HasHit(skill.key))
    return (skill.autoRotation ~= false or scribed) and skill.kind ~= "ignore" and not skill.defensive
        and (skill.overload ~= nil or skill.werewolfFury or skill.kind ~= "ultimate" or RH.saved.useUltimate == true)
end

-- 0.10.0: up to 0.9 every skill had "in rotation" and "prebuff" ticks in
-- one order; they become the rotation and prebuff lists.
local function convertTicks()
    local saved = RH.saved
    if saved.rotationList ~= nil or #(saved.manualOrder or {}) == 0 then return end
    local main, prebuff = {}, {}
    for _, key in ipairs(saved.manualOrder) do
        local config = saved.manualSkills[key] or {}
        if config.enabled ~= false and config.kind ~= "ignore" then main[#main + 1] = key end
        if config.prebuff == true then prebuff[#prebuff + 1] = key end
    end
    saved.rotationList, saved.prebuffList = main, prebuff
    Profile.converted = true
end

function Profile.Initialize()
    local saved = RH.saved
    saved.mode = "manual"
    saved.manualSkills = saved.manualSkills or {}
    saved.manualOrder = saved.manualOrder or {}
    -- 0.11.74: DoTs are refreshed 0.5 s before the end by default (was 2 s);
    -- Carve keeps 2 s. Values still at the old 2 s default move once.
    if saved.dotRefreshVersion ~= 1 then
        if saved.dotRefreshBefore == nil or tonumber(saved.dotRefreshBefore) == 2 then saved.dotRefreshBefore = 0.5 end
        for key, config in pairs(saved.manualSkills) do
            if type(config) == "table" and config.kind == "dot" and key ~= "carve"
                and tonumber(config.refreshBefore) == 2 then
                config.refreshBefore = 0.5
            end
        end
        saved.dotRefreshVersion = 1
    end
    if saved.profileVersion ~= 1 and saved.profileVersion ~= 2 then
        -- Preserve the earlier /rh skill rules as manual settings.
        local migrated = false
        local migratedOrder, byKey = {}, {}
        for id, override in pairs(saved.overrides or {}) do
            local rule = RH.Catalog.Resolve(tonumber(id))
            local key = rule.key or ("ability:" .. tostring(id))
            local config = defaults(rule)
            for field, value in pairs(override) do
                if field == "kind" or field == "prebuff" or field == "duration" then config[field] = value end
            end
            config.enabled = config.kind ~= "ignore"
            local priority = override.priority or priorities[config.kind] or 0
            if not byKey[key] then
                byKey[key] = {key = key, priority = priority}
                migratedOrder[#migratedOrder + 1] = byKey[key]
                saved.manualSkills[key] = config
            elseif priority > byKey[key].priority then
                byKey[key].priority = priority
                saved.manualSkills[key] = config
            end
            migrated = true
        end
        if migrated then
            table.sort(migratedOrder, function(a, b)
                if a.priority ~= b.priority then return a.priority > b.priority end
                return a.key < b.key
            end)
            for _, entry in ipairs(migratedOrder) do saved.manualOrder[#saved.manualOrder + 1] = entry.key end
        end
        saved.overrides = {}
    end
    saved.manualOrder = unique(saved.manualOrder)
    convertTicks()
    if saved.rotationList then
        saved.rotationList = unique(saved.rotationList)
        saved.prebuffList = unique(saved.prebuffList)
    end
    saved.profileVersion = 2
end

local function automatic(skill)
    local rule = RH.Catalog.Resolve(skill.werewolfFury and 267425 or skill.id)
    if not rule.known and skill.baseId and skill.baseId ~= skill.id then
        local base = RH.Catalog.Resolve(skill.baseId)
        if base.known then rule = base end
    end
    rule.id, rule.baseId, rule.key = skill.id, skill.baseId, skill.key
    rule.name, rule.icon, rule.bar, rule.slot = skill.name, skill.icon, skill.bar, skill.slot
    rule.craftedId, rule.miseryDebuff = skill.craftedId, skill.miseryDebuff
    if rule.duration == nil then
        rule.duration = GetAbilityDuration and (GetAbilityDuration(skill.id, nil, "player") or 0) / 1000 or 0
    end
    RH.Catalog.ApplyGear({rule}, RH.State.gear)
    return rule
end

-- One row per slotted skill (a skill on both bars is one row), in catalog
-- priority order.
local function autoRows()
    local rows, byKey = {}, {}
    for _, skill in ipairs((RH.State or {}).skills or {}) do
        local key = skill.key
        local row = byKey[key]
        if not row then
            local auto = automatic(skill)
            row = {
                key = key, id = skill.id, name = skill.name, icon = skill.icon,
                kind = auto.kind, duration = auto.duration or 0, known = auto.known,
                role = auto.role, classificationSource = auto.classificationSource,
                classificationConfidence = auto.classificationConfidence,
                automatic = auto, locations = {},
            }
            rows[#rows + 1], byKey[key] = row, row
        end
        row.locations[#row.locations + 1] = {bar = skill.bar, slot = skill.slot}
    end
    table.sort(rows, function(a, b)
        local aPriority = a.automatic.priority or priorities[a.kind] or 0
        local bPriority = b.automatic.priority or priorities[b.kind] or 0
        if aPriority ~= bPriority then return aPriority > bPriority end
        return a.key < b.key
    end)
    for _, row in ipairs(rows) do
        table.sort(row.locations, function(a, b)
            if a.bar ~= b.bar then return a.bar < b.bar end
            return a.slot < b.slot
        end)
        local labels = {}
        for _, location in ipairs(row.locations) do
            labels[#labels + 1] = (HOTBAR_CATEGORY_WEREWOLF ~= nil and location.bar == HOTBAR_CATEGORY_WEREWOLF and T("Kurtadam")
                or location.bar == HOTBAR_CATEGORY_PRIMARY and T("Ön") or T("Arka")) .. " "
                .. (location.slot == 8 and "ULT" or tostring(location.slot - 2))
        end
        row.barLabels = table.concat(labels, " / ")
        row.keybind = RH.UI and RH.UI.KeyForAction and RH.UI.KeyForAction("ACTION_BUTTON_" .. row.locations[1].slot) or ""
    end
    return rows, byKey
end

-- 0.11.46: a skill this character has never had rules for (newly slotted,
-- a new morph, a new scribed skill) takes its own place: in the rotation
-- before the first slotted skill of a lower catalog priority (so a DoT goes
-- among the DoTs, a filler to the end), in the prebuff list when the catalog
-- prebuffs it, and a filler/execute skill also in every execute rotation.
-- Its rules existing is the memory: a skill taken out later is never put back.
local KIND_LABEL = {dot = "DoT", burst = "Burst", buff = "Buff", summon = "Pet", blastbones = "Blastbones",
    spammable = "Direct", execute = "Execute", ultimate = "Ulti", heal = "Heal", hot = "Heal over time"}
local function slottedPriorities()
    local result = {}
    for _, item in ipairs((RH.State or {}).skills or {}) do
        local manual = RH.saved.manualSkills[item.key]
        local kind = manual and manual.autoKind ~= true and kinds[manual.kind] and manual.kind or item.kind
        if result[item.key] == nil then result[item.key] = priorities[kind] or item.priority or 0 end
    end
    return result
end

-- 0.11.115: the order the addon itself gives the prebuff list: what lasts
-- longest first (toggles, pets, 30 s buffs), the short ones (Crystal Weapon's
-- 6 s, Shalks) last, so they still run when the fight starts. An order the
-- player made is never changed by it.
local function lasting(skill)
    for _, item in ipairs((RH.State or {}).skills or {}) do
        if item.key == skill.key then skill = item; break end
    end
    if skill.toggle or skill.permanentPet then return math.huge end
    if skill.kind == "blastbones" then return 0 end
    local config = (RH.saved.manualSkills or {})[skill.key]
    local own = config and number(config.duration, 0, 120, false) or 0
    return own > 0 and own or skill.duration or 0
end

local function insertByLength(list, skill)
    if indexIn(list, skill.key) then return nil end
    local at, own, known = #list + 1, lasting(skill), {}
    for _, item in ipairs((RH.State or {}).skills or {}) do known[item.key] = known[item.key] or lasting(item) end
    for index, other in ipairs(list) do
        if known[other] and known[other] < own then at = index; break end
    end
    table.insert(list, at, skill.key)
    return at
end

-- Lua's sort is not stable: equal lengths keep the order they came in.
local function sortByLength(entries)
    for index, entry in ipairs(entries) do entry.position = index end
    table.sort(entries, function(a, b)
        if a.lasting ~= b.lasting then return a.lasting > b.lasting end
        return a.position < b.position
    end)
    local keys = {}
    for _, entry in ipairs(entries) do keys[#keys + 1] = entry.key end
    return keys
end

-- 0.11.116: the order of the slotted skills by what they are worth
-- (Damage.Ranks): what loses most by waiting first, then the finishers, then
-- the fillers by damage per GCD. Returns the sorted entries and them by key.
-- "chosen" limits it to some skills; settings that only make sense together
-- (Crystal Fragments, an own buff on a Direct skill, Boneyard's corpse) are
-- reported in "tuned".
-- "quick" leaves out the rehearsed fights: a new build can bring ten new
-- skills in one frame, and each of them is placed on its own.
local LASTING = {brut = true, sav = true, courage = true, berserk = true, vuln = true, dmg = true, breach = true}
local function arranged(chosen, quick)
    local damage = RH.Damage
    if not (damage and damage.Ranks) then return nil end
    local skills, byKey, rows = {}, {}, select(2, autoRows())
    for _, item in ipairs((RH.State or {}).skills or {}) do
        local row = rows[item.key]
        if row and not byKey[item.key] and (chosen == nil or chosen[item.key]) then
            local skill, config = {}, RH.saved.manualSkills[item.key] or {}
            for field, value in pairs(item) do skill[field] = value end
            local kind = config.autoKind ~= true and kinds[config.kind] and config.kind or row.automatic.kind
            skill.kind, skill.rotationEnabled = kind, true
            skill.procOnly = skill.procEffectIds ~= nil and config.procOnly == true
            skill.everyNCasts = Profile.UsesCastInterval(kind, row.automatic)
                and number(config.everyNCasts or row.automatic.castInterval, 0, 30, true) or 0
            -- An interval the addon set earlier is worked out again.
            if config.tunedInterval and config.tunedInterval == config.everyNCasts then skill.everyNCasts = 0 end
            -- A pet's own ability, not the summoning.
            if skill.petActivation then
                skill.castDuration, skill.duration = 0, skill.petActivation.duration or 20
                if skill.kind == "summon" then skill.kind = skill.petActivation.kind or "dot" end
            end
            skills[#skills + 1], byKey[item.key] = skill, skill
        end
    end
    local tuned = {}
    for _, skill in ipairs(skills) do
        -- Crystal Fragments: only the proc when another filler deals at least
        -- as much as the 0.8 s cast without it.
        if skill.procEffectIds then
            local chosenBefore = skill.procOnly
            skill.procOnly = false
            local ranks, best = damage.Ranks(skills, nil, true), 0
            for key, info in pairs(ranks) do
                if key ~= skill.key and info.rank == 7 then best = math.max(best, info.perGcd or 0) end
            end
            skill.procOnly = skill.kind == "spammable" and best > 0 and best >= (ranks[skill.key].perGcd or 0) * 0.97
            if chosenBefore ~= skill.procOnly then tuned[skill.key] = {procOnly = skill.procOnly} end
        end
    end
    for _, skill in ipairs(skills) do
        -- Boneyard without waiting for a corpse, when these skills leave too
        -- few of them (only the player's "Ceset gerekli" at its default, or
        -- what was set here before).
        local config = RH.saved.manualSkills[skill.key] or {}
        if skill.consumesCorpse and not skill.requiresCorpse and (config.needsCorpse ~= false or config.tunedCorpse) then
            skill.wantsCorpse = true
            local with = select(4, damage.Ranks(skills, nil, true))
            skill.wantsCorpse = false
            local without = select(4, damage.Ranks(skills, nil, true))
            skill.wantsCorpse = without < with * 1.01
            if skill.wantsCorpse ~= (config.needsCorpse ~= false) then tuned[skill.key] = {needsCorpse = skill.wantsCorpse} end
        end
    end
    local ranks, context, plain = damage.Ranks(skills, nil, true)
    for _, skill in ipairs(skills) do
        -- A Direct skill with a buff of its own (Hidden Blade: Major
        -- Brutality for 20 s) that is not the filler is due once per buff.
        local config = RH.saved.manualSkills[skill.key] or {}
        local interval = 0
        if skill.kind == "spammable" and ranks[skill.key].rank == 7 and not ranks[skill.key].first then
            local value = damage.CastValue(skill, context)
            for _, buff in ipairs((damage.Facts(skill) or {}).buffs or {}) do
                if LASTING[buff.name] and buff.seconds >= 10 and value and value.full > plain * 1.1 then
                    interval = math.max(interval, math.min(30, buff.seconds - 2))
                end
            end
        end
        if interval > 0 or config.tunedInterval and config.tunedInterval == config.everyNCasts then
            skill.everyNCasts = interval
            tuned[skill.key] = tuned[skill.key] or {}
            tuned[skill.key].everyNCasts = interval
        end
    end
    ranks = damage.Ranks(skills, nil, quick)
    local entries = {}
    for _, skill in ipairs(skills) do
        local info, row = ranks[skill.key], rows[skill.key]
        entries[#entries + 1] = {key = skill.key, rank = info.rank, score = info.score or math.huge,
            priority = row.automatic.priority or priorities[skill.kind] or 0, row = row, name = skill.name}
    end
    table.sort(entries, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.score ~= b.score then return a.score > b.score end
        if a.priority ~= b.priority then return a.priority > b.priority end
        return a.key < b.key
    end)
    return entries, tuned
end

local function tune(config, values)
    if values.procOnly ~= nil then config.procOnly = values.procOnly end
    if values.needsCorpse ~= nil then config.needsCorpse, config.tunedCorpse = values.needsCorpse, not values.needsCorpse or nil end
    if values.everyNCasts then
        config.everyNCasts = values.everyNCasts
        config.tunedInterval = values.everyNCasts > 0 and values.everyNCasts or nil
    end
end

local function insertByPriority(list, key, priority, known)
    if indexIn(list, key) then return nil end
    local at = #list + 1
    for index, other in ipairs(list) do
        if known[other] ~= nil and known[other] < priority then at = index; break end
    end
    table.insert(list, at, key)
    return at
end

local function placeNew(skill)
    local saved, key = RH.saved, skill.key
    -- Lists just converted from the pre-0.10 ticks hold exactly what the
    -- player had ticked; their other skills are not "new".
    if Profile.converted then return end
    -- 0.11.116: a buff without damage in it only prepares a fight.
    if saved.rotationList and skill.defensive and skill.prebuff == true and skill.autoRotation ~= false then
        saved.prebuffList = saved.prebuffList or {}
        if insertByLength(saved.prebuffList, skill) and RH.Print then
            RH.Print(F("Yeni skill: %s → yalnız prebuff listesinde (hasara katkısı yok). İstersen /rh panelinden rotasyona sürükle.",
                tostring(skill.name or key)))
        end
        return
    end
    if not saved.rotationList or not joinsRotation(skill) then return end
    if indexIn(saved.rotationList, key) then return end
    local known = slottedPriorities()
    local priority = priorities[skill.kind] or skill.priority or 0
    -- 0.11.116: its place among the others by what each is worth.
    local order, tuned = arranged(nil, true)
    if order then
        if tuned[key] and saved.manualSkills[key] then tune(saved.manualSkills[key], tuned[key]) end
        known, priority = {}, nil
        for index, entry in ipairs(order) do
            known[entry.key] = -index
            if entry.key == key then priority = -index end
        end
        if not priority then return end
    end
    local at = insertByPriority(saved.rotationList, key, priority, known)
    saved.prebuffList = saved.prebuffList or {}
    local prebuff = skill.prebuff == true and insertByLength(saved.prebuffList, skill) ~= nil
    if skill.kind == "spammable" or skill.kind == "execute" then
        for _, phase in ipairs(saved.executePhases or {}) do
            insertByPriority(phase.order, key, priority, known)
        end
    end
    if at and RH.Print then
        RH.Print(F("Yeni skill: %s → rotasyonda %s. sıra (%s%s). Yerini /rh panelinden değiştirebilirsin.",
            tostring(skill.name or key), at, T(KIND_LABEL[skill.kind] or skill.kind), prebuff and T(", ön hazırlıkta da") or ""))
    end
end

local function ensure(skill)
    local saved, key = RH.saved, skill.key
    if not saved.manualSkills[key] then
        saved.manualSkills[key] = defaults(skill)
        -- Add the newly supported toggle once. Later manual exclusion is
        -- respected; refreshing bars must never reinsert a removed skill.
        if skill.overload and saved.rotationList and not indexIn(saved.rotationList, key) then
            saved.rotationList[#saved.rotationList + 1] = key
        elseif skill.werewolfFury and saved.rotationList and not indexIn(saved.rotationList, key) then
            table.insert(saved.rotationList, 1, key)
        else
            placeNew(skill)
        end
    end
    local config = saved.manualSkills[key]
    -- Backfill only the applicable new settings; older rotations retain
    -- their previous491-point opening and four-stack Bound behaviour.
    if skill.overload and config.overloadOpenAt == nil then config.overloadOpenAt = skill.overload.openAbove + 1 end
    if skill.overload and config.overloadDumpPercent == nil then config.overloadDumpPercent = 10 end
    if skill.lightAttackStacks and config.boundMinStacks == nil then config.boundMinStacks = 4 end
    if skill.goliath and config.goliathSameBar == nil then config.goliathSameBar = false end
    if skill.goliath and config.goliathTracker == nil then config.goliathTracker = false end
    if skill.maxOnlyStacks and config.stackMaxOnly == nil then config.stackMaxOnly = true end
    if skill.maxOnlyStacks and config.stackTop == nil then config.stackTop = skill.topWhenFull == true end
    if skill.swapLockOption and config.channelSwapLock == nil then config.channelSwapLock = false end
    if skill.miseryDebuff and config.trackDebuff == nil then config.trackDebuff = true end
    -- 0.11.116: Crystal Weapon was a Direct skill until now. Once per rule:
    -- its type follows the addon (Buff) and it is due as every third skill;
    -- another interval or type chosen from here on stays.
    if skill.castInterval and config.castDefault == nil then
        config.castDefault = true
        if config.kind == "spammable" then config.kind, config.autoKind = skill.kind, true end
        if (tonumber(config.everyNCasts) or 0) == 0 then config.everyNCasts = skill.castInterval end
    end
    if skill.buffChoices and not skill.buffChoices[config.roarBuff] then
        -- Preserve the intent of older manually configured30s Roar rules.
        config.roarBuff = (tonumber(config.duration) or 0) >= 29 and "frenzy" or "courage"
    end
    -- 0.11.52: a rule that names the type the addon reads anyway follows
    -- the addon ("Otomatik"), as if Otomatik had been chosen.
    if config.autoKind ~= true and config.kind ~= nil and config.kind == skill.kind then config.autoKind = true end
    -- Older versions saved an unlisted ultimate-slot skill as "ignore".
    if config.kind == "ignore" and skill.kind == "ultimate" and not skill.overload then config.kind = "ultimate" end
    return config
end

-- A character's first lists: every known skill in the rotation (catalog
-- priority order), the catalog's prebuffs in the prebuff list.
local function seed()
    local saved = RH.saved
    saved.manualSkills = saved.manualSkills or {}
    convertTicks()
    if Profile.converted then
        for _, row in ipairs(autoRows()) do ensure(row.automatic) end
        Profile.converted = nil
    end
    if saved.rotationList then return true end
    local rows = autoRows()
    if #rows == 0 then return false end
    local main, prebuff = {}, {}
    local chosen = {}
    for _, row in ipairs(rows) do if joinsRotation(row.automatic) then chosen[row.key] = true end end
    -- 0.11.116: the first list is already in the order of worth.
    local order, tuned = arranged(chosen)
    for _, entry in ipairs(order or {}) do main[#main + 1] = entry.key end
    for _, row in ipairs(rows) do
        if not order and joinsRotation(row.automatic) then main[#main + 1] = row.key end
        if row.automatic.prebuff == true and row.automatic.autoRotation ~= false then
            prebuff[#prebuff + 1] = {key = row.key, lasting = lasting(row.automatic)}
        end
    end
    saved.rotationList, saved.prebuffList = main, sortByLength(prebuff)
    for _, row in ipairs(rows) do if tuned and tuned[row.key] then tune(ensure(row.automatic), tuned[row.key]) end end
    return true
end

-- The phases are defined further down; this only needs the table.
local phaseList

-- The key list of a section, or nil (an execute rotation that does not exist,
-- or no lists yet because nothing is slotted).
local function listOf(section)
    local saved = RH.saved
    section = tonumber(section) or MAIN
    if section > MAIN then
        local phase = phaseList()[section]
        return phase and phase.order or nil
    end
    if not seed() then return nil end
    if section == PREBUFF then
        saved.prebuffList = saved.prebuffList or {}
        return saved.prebuffList
    end
    return saved.rotationList
end

-- The slotted skills of a section, in its order, each with its rules.
function Profile.GetRows(section)
    local rows, byKey = autoRows()
    for _, row in ipairs(rows) do ensure(row.automatic) end
    local result = {}
    for _, key in ipairs(listOf(section) or {}) do
        local row = byKey[key]
        if row and not row.listed then
            row.listed = true
            row.section = tonumber(section) or MAIN
            row.settings = copy(RH.saved.manualSkills[key])
            result[#result + 1] = row
            row.rank = #result
        end
    end
    return result
end

-- Every slotted skill once (catalog order) with its rules and the sections
-- it is in: row.member = {[PREBUFF] = true, [MAIN] = true, [1] = true, ...}.
function Profile.GetSkills()
    local rows = autoRows()
    local sections = {PREBUFF, MAIN}
    for index = 1, #phaseList() do sections[#sections + 1] = index end
    for _, row in ipairs(rows) do
        ensure(row.automatic)
        row.settings = copy(RH.saved.manualSkills[row.key])
        row.member = {}
        for _, section in ipairs(sections) do
            if indexIn(listOf(section), row.key) then row.member[section] = true end
        end
    end
    return rows
end

function Profile.GetConfig(key)
    Profile.GetSkills()
    return copy(RH.saved.manualSkills[key])
end

function Profile.IsAssigned(key, section)
    return indexIn(listOf(section), key) ~= nil
end

-- Phase lists change membership and priority. The skill's own settings and
-- live timers stay the same, including when this runs on a preview copy.
function Profile.ApplyPhaseMembership(skill, phase)
    local order = phase and phase.order or RH.saved.rotationList or {}
    local rank = indexIn(order, skill.key)
    skill.rotationEnabled, skill.manualRank = rank ~= nil, rank
    skill.allowUltimate = skill.kind == "ultimate" and rank ~= nil
end

function Profile.Apply(skill)
    if Profile.GetMode() ~= "manual" then return end
    seed()
    local saved = RH.saved
    local config = ensure(skill)
    local prebuffRank = indexIn(saved.prebuffList, skill.key)
    skill.prebuff, skill.manualPrebuff = prebuffRank ~= nil, prebuffRank ~= nil
    skill.prebuffRank = prebuffRank
    -- Older rules have no corpse choice yet; they keep the catalog default.
    -- Only a skill that uses a corpse when there is one (Boneyard) has the
    -- choice; a value saved on another skill by an older version is ignored.
    if config.needsCorpse ~= nil and skill.consumesCorpse and not skill.requiresCorpse then
        skill.wantsCorpse = config.needsCorpse == true
    end
    skill.procOnly = skill.procEffectIds ~= nil and config.procOnly == true
    -- 0.11.37: an upkeep skill can also be the last filler. Its own debuff
    -- on the target (same name as the skill, e.g. Sundering Knife) is then
    -- tracked, unless the catalog already names the target effect.
    skill.overloadReopenLock = skill.overload ~= nil and config.overloadReopenLock == true
    skill.bannerCombatLock = skill.key == "banner" and config.bannerCombatLock == true
    skill.ultimateBlock = Profile.CanBlockUltimate(skill) and config.ultimateBlock == true or nil
    skill.goliathSameBar = skill.goliath == true and config.goliathSameBar == true
    skill.goliathTracker = skill.goliath == true and config.goliathTracker == true
    skill.overloadOpenAt = skill.overload and (number(config.overloadOpenAt, 171, 500, true) or skill.overload.openAbove + 1)
    skill.overloadDump = skill.overload ~= nil and config.overloadDump == true
    skill.overloadDumpPercent = skill.overload and (number(config.overloadDumpPercent, 1, 50, true) or 10) or nil
    -- 0.11.72: "Yalnızca en yüksek yükte öner", on unless switched off. Off,
    -- Bound may be armed from one stack and the others need none.
    skill.stackMaxOnly = skill.maxOnlyStacks ~= nil and config.stackMaxOnly ~= false or nil
    -- 0.11.79: "Yük dolunca en üst öncelik": at full stacks the spender goes
    -- before every other skill, wherever it stands in the list.
    skill.stackTop = skill.maxOnlyStacks ~= nil and config.stackTop == true or nil
    -- 0.11.87: weapon swap held while this channel (Fatecarver's beam) runs.
    skill.channelSwapLocked = skill.swapLockOption == true and config.channelSwapLock == true or nil
    if skill.lightAttackStacks then
        skill.minStacks = (skill.maxOnlyStacks == nil or skill.stackMaxOnly)
            and (number(config.boundMinStacks, 4, 8, true) or 4) or 1
    elseif skill.maxOnlyStacks then
        skill.minStacks = skill.stackMaxOnly and skill.maxOnlyStacks or nil
    end
    -- 0.11.116: "Debuff'ı takip et" (Assassin's Misery), on unless switched off.
    skill.trackDebuff = skill.miseryDebuff and config.trackDebuff ~= false or nil
    skill.refreshBefore = number(config.refreshBefore, 0, 15, false)
    skill.everyNCasts = number(config.everyNCasts, 0, 30, true) or 0
    -- 0.11.56: an ultimate-slot skill is always an ultimate; an older
    -- hand-picked type for it is dropped.
    if Profile.CanBlockUltimate(skill) then config.kind, config.autoKind = "ultimate", true end
    if config.autoKind == true and not Profile.CanBlockUltimate(skill) then config.kind = skill.kind end
    skill.kind = kinds[config.kind] and config.kind or skill.kind
    -- 0.11.57: "Her kaç skillde bir" belongs to Direct and Burst only; a
    -- value saved earlier on a DoT, buff, pet or ultimate no longer applies.
    if not Profile.UsesCastInterval(skill.kind, skill) then skill.everyNCasts = 0 end
    -- 0.11.62: the health percent under which a heal is suggested.
    skill.healBelow = (skill.kind == "heal" or skill.kind == "hot") and (number(config.healBelow, 1, 99, true) or 60) or nil
    -- 0.11.63: a heal over time's separate buff (Vigor's Minor Resolve).
    local buffDuration = (skill.kind == "hot" or skill.kind == "heal") and number(config.buffDuration, 0, 120, false) or 0
    skill.buffDuration = buffDuration and buffDuration > 0 and buffDuration or nil
    Profile.ApplyPhaseMembership(skill, Profile.activePhase)
    if skill.kind ~= "ignore" then skill.known = true end
    local duration = number(config.duration, 0, 120, false) or 0
    if duration > 0 and not skill.toggle then
        skill.duration, skill.manualDuration = duration, true
    end
    if skill.buffChoices then
        skill.selectedBuffMode = config.roarBuff
        skill.selectedBuff = skill.buffChoices[config.roarBuff]
        skill.duration, skill.manualDuration = skill.selectedBuff.duration, nil
        -- This choice tracks an actual player buff, even with a legacy DoT
        -- or custom duration rule. Explicit exclusion is still respected.
        if skill.kind ~= "ignore" then skill.kind = "buff" end
    end
end

function Profile.SetMode(mode)
    if mode ~= "manual" then return end
    RH.saved.mode = mode
    changed()
end

local function assign(config, field, value)
    if field == "needsCorpse" or field == "procOnly" or field == "overloadReopenLock" or field == "bannerCombatLock" or field == "goliathSameBar"
        or field == "goliathTracker" or field == "stackMaxOnly" or field == "stackTop"
        or field == "channelSwapLock" or field == "trackDebuff"
        or field == "ultimateBlock"
        or field == "overloadDump" then
        config[field] = value == true
        if field == "needsCorpse" then config.tunedCorpse = nil end
    elseif field == "kind" and value == "auto" then
        -- 0.11.46: back to the addon's own reading of the skill.
        config.autoKind = true
    elseif field == "kind" and kinds[value] then
        config.kind, config.autoKind = value, false
    elseif field == "refreshBefore" then
        local parsed = number(value, 0, 15, false)
        if parsed then config[field] = parsed end
    elseif field == "buffDuration" then
        local parsed = number(value, 0, 120, false)
        if parsed then config[field] = parsed end
    elseif field == "healBelow" then
        local parsed = number(value, 1, 99, true)
        if parsed then config[field] = parsed end
    elseif field == "everyNCasts" then
        local parsed = number(value, 0, 30, true)
        if parsed then config[field] = parsed end
    elseif field == "duration" then
        local parsed = number(value, 0, 120, false)
        if parsed then config[field] = parsed end
    elseif field == "overloadOpenAt" then
        local parsed = number(value, 171, 500, true)
        if parsed then config[field] = parsed end
    elseif field == "overloadDumpPercent" then
        local parsed = number(value, 1, 50, true)
        if parsed then config[field] = parsed end
    elseif field == "boundMinStacks" then
        local parsed = number(value, 4, 8, true)
        if parsed then config[field] = parsed end
    elseif field == "roarBuff" and (value == "courage" or value == "frenzy") then
        config.roarBuff = value
    end
end

-- Puts a skill into a section at a position among the section's slotted
-- skills (moving it there if it is in already). Unslotted skills in the list
-- keep their places.
local function place(key, section, position)
    local list = listOf(section)
    if not list then return false end
    removeFrom(list, key)
    local shown = {}
    for _, row in ipairs(Profile.GetRows(section)) do shown[#shown + 1] = row.key end
    position = math.max(1, math.min(#shown + 1, math.floor(tonumber(position) or (#shown + 1))))
    local before = shown[position]
    local at
    if before then
        at = indexIn(list, before)
    else
        local last = shown[#shown]
        at = last and indexIn(list, last) + 1 or #list + 1
    end
    table.insert(list, at, key)
    return true
end

function Profile.Assign(key, section, position)
    if place(key, section, position) then changed() end
end

function Profile.Unassign(key, section)
    local list = listOf(section)
    if not list then return end
    removeFrom(list, key)
    changed()
end

-- Rules of a skill. The old per-skill "enabled" and "prebuff" ticks are
-- taken as joining or leaving the rotation (or the given section) and the
-- prebuff list, so the /rh skill command keeps working.
function Profile.Configure(key, values, section)
    Profile.GetSkills()
    local config = RH.saved.manualSkills[key]
    if not config then return end
    for field, value in pairs(values or {}) do
        if field == "enabled" or field == "prebuff" then
            local target = field == "prebuff" and PREBUFF or (tonumber(section) or MAIN)
            if value == true then
                if not Profile.IsAssigned(key, target) then place(key, target) end
            else
                local list = listOf(target)
                if list then removeFrom(list, key) end
            end
        else
            assign(config, field, value)
        end
    end
    RH.saved.mode = "manual"
    changed()
end

function Profile.Set(key, field, value, section)
    Profile.Configure(key, {[field] = value}, section)
end

function Profile.MoveTo(key, position, section)
    if not Profile.IsAssigned(key, section) then return end
    Profile.Assign(key, section, position)
end

function Profile.Move(key, direction, section)
    for index, row in ipairs(Profile.GetRows(section)) do
        if row.key == key then
            Profile.MoveTo(key, index + (direction < 0 and -1 or 1), section)
            return
        end
    end
end

-- 0.11.55: an ultimate-slot skill (not Power Overload, not a werewolf
-- transformation) can be kept from being pressed in combat, for one slotted
-- only for its passives.
function Profile.CanBlockUltimate(skill)
    if not skill or skill.overload or skill.werewolfFury then return false end
    if skill.slot == 8 or skill.kind == "ultimate" then return true end
    for _, location in ipairs(skill.locations or {}) do
        if location.slot == 8 then return true end
    end
    return false
end

-- 0.11.57: the types that have "Her kaç skillde bir"; 0.11.116: and a buff
-- that is counted in skills (Crystal Weapon).
function Profile.UsesCastInterval(kind, skill)
    local skillType = Profile.TypeOf(kind)
    return skillType == "direct" or skillType == "burst"
        or skillType == "buff" and skill ~= nil and skill.castInterval ~= nil
end

-- The panel's types. "dot" is a timed kind that deals damage (DoT, pet),
-- "buff" a timed effect on the player (0.11.52), "direct" an instant one.
function Profile.TypeOf(kind)
    if kind == "burst" then return "burst" end
    if kind == "buff" then return "buff" end
    if kind == "ultimate" then return "ultimate" end
    if kind == "heal" or kind == "hot" then return "heal" end
    if TIMED_KINDS[kind] then return "dot" end
    if DIRECT_KINDS[kind] then return "direct" end
    return nil
end

-- The kind a type choice stands for. The skill's own automatic kind is kept
-- when it already matches (a buff stays a buff, Blastbones stays Blastbones),
-- so their special handling is not lost; an ultimate-slot skill stays an
-- ultimate so its opt-in and ultimate points still apply.
function Profile.KindForType(row, choice)
    if choice == "burst" then return "burst" end
    if choice == "buff" then return "buff" end
    if choice == "ultimate" then return "ultimate" end
    if choice == "heal" then return row and row.automatic and row.automatic.kind == "hot" and "hot" or "heal" end
    local auto = row and row.automatic and row.automatic.kind
    if choice == "dot" then return auto == "summon" and auto or "dot" end
    if choice == "direct" then
        if DIRECT_KINDS[auto] then return auto end
        for _, location in ipairs(row and row.locations or {}) do
            if location.slot == 8 then return "ultimate" end
        end
        return "spammable"
    end
end

-- Back to the catalog's rules and first lists, without execute rotations.
function Profile.ResetManual()
    local saved = RH.saved
    saved.manualSkills, saved.manualOrder = {}, {}
    saved.rotationList, saved.prebuffList = nil, nil
    saved.executePhases, Profile.activePhase = {}, nil
    seed()
    changed()
end
Profile.CaptureDefaults = Profile.ResetManual

-- 0.11.117: what the game says about the slotted scribed skills, kept with the
-- diagnostics: their texts and roles cannot be looked up outside the game.
local function noteScribed(rows)
    local diagnostics = RH.saved.diagnostics
    if type(diagnostics) ~= "table" then return end
    diagnostics.scribed = {}
    for _, row in ipairs(rows) do
        local id = row.automatic.craftedId and row.id
        if id then
            local tank, heal, damage
            if GetAbilityRoles then tank, heal, damage = GetAbilityRoles(id) end
            diagnostics.scribed[row.key] = {role = row.role, crafted = row.automatic.craftedId, misery = row.automatic.miseryDebuff,
                roles = tostring(tank) .. "," .. tostring(heal) .. "," .. tostring(damage),
                text = tostring(GetAbilityDescription and GetAbilityDescription(id, nil, "player") or ""),
                scripts = tostring(RH.SkillCatalog and RH.SkillCatalog.ScribedText(id) or "")}
        end
    end
end

-- 0.11.46: "Otomatik sırala". Rebuilds the rotation and prebuff lists for the
-- slotted skills. 0.11.116: by what each cast is worth here (measured damage
-- or the tooltip's, status effects, buffs), see Damage.Ranks. Skill settings,
-- chosen types and execute rotations are kept, except the two that belong to
-- the order itself (arranged). A buff without damage leaves the rotation.
-- Skills of the old rotation that are not on the bars now keep a place at the
-- end. Returns the count, the names that were left out and those of the
-- skills behind the filler, which are never suggested.
function Profile.AutoArrange()
    local saved = RH.saved
    local rows, byKey = autoRows()
    if #rows == 0 then return nil end
    local old = saved.rotationList or {}
    local chosen, left, lengths = {}, {}, {}
    for _, row in ipairs(rows) do
        local config = ensure(row.automatic)
        local kind = config.autoKind ~= true and kinds[config.kind] and config.kind or row.automatic.kind
        local listed = indexIn(old, row.key) ~= nil
        if kind ~= "ignore" and (joinsRotation(row.automatic) or listed) then
            if row.automatic.defensive and kind == "buff" then
                if listed then left[#left + 1] = row.name end
            else chosen[row.key] = true end
        end
        lengths[row.key] = {key = row.key, lasting = lasting(row.automatic),
            prebuff = row.automatic.prebuff == true and row.automatic.autoRotation ~= false}
    end
    local main, prebuff = {}, {}
    local order, tuned = arranged(chosen)
    if not order then return nil end
    local idle = {}
    for _, entry in ipairs(order) do
        main[#main + 1] = entry.key
        if entry.rank == 8 then idle[#idle + 1] = entry.name end
    end
    for key, values in pairs(tuned) do tune(saved.manualSkills[key], values) end
    for _, row in ipairs(rows) do
        local entry = lengths[row.key]
        if entry.prebuff and (chosen[row.key] or row.automatic.defensive) or indexIn(saved.prebuffList, row.key) then
            prebuff[#prebuff + 1] = entry
        end
    end
    prebuff = sortByLength(prebuff)
    local count = #main
    for _, key in ipairs(old) do
        if not byKey[key] and not indexIn(main, key) then main[#main + 1] = key end
    end
    for _, key in ipairs(saved.prebuffList or {}) do
        if not byKey[key] and not indexIn(prebuff, key) then prebuff[#prebuff + 1] = key end
    end
    saved.rotationList, saved.prebuffList = main, prebuff
    noteScribed(rows)
    changed()
    return count, left, idle
end

-- Saved and shared rotations ---------------------------------------------------
-- A rotation travels as one line of text that can be copied out of and pasted
-- into an edit box:
--   RH2:<name>:<rules>/P:<keys>/M:<keys>/E<percent>:<keys>...
-- <rules> are "<key>=<type letter><settings>" entries, e.g. "carve=Dr1.5":
--   type letters: D dot, B buff, S summon, X Blastbones, P attack, E execute,
--                 U ultimate, R burst, I none
--   c only with a corpse (k: not needed), r<sec> refresh early, n<count>
--   every N skills, t<sec> own duration, g only the empowered/proc version.
-- P is the prebuff list, M the rotation, E<percent> an execute rotation, each
-- a comma-separated list of keys in order. An uncatalogued skill's key
-- "ability:12345" is written "#12345". The code has no "|" (ESO text markup)
-- and no spaces in its lists, so it survives copy and paste; spaces and line
-- breaks pasted into it are ignored. Codes of 0.8-0.9 ("RH1:", where each
-- entry carried e for "in rotation" and p for "prebuff") are still read.
local KIND_CODES = {dot = "D", buff = "B", summon = "S", blastbones = "X", spammable = "P",
    execute = "E", ultimate = "U", burst = "R", ignore = "I", heal = "H", hot = "O"}
local CODE_KINDS = {}
for kind, letter in pairs(KIND_CODES) do CODE_KINDS[letter] = kind end
local NAME_LIMIT = 32

local function codeNumber(value)
    local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
    return text
end

-- A rotation name without the code's separators or markup, at most
-- NAME_LIMIT (or limit) letters; a Turkish letter is never cut in half.
function Profile.CleanName(name, limit)
    name = tostring(name or ""):gsub("[%c:,/|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    local count, cut = 0, #name
    for start in name:gmatch("()[%z\1-\127\194-\244][\128-\191]*") do
        count = count + 1
        if count > (limit or NAME_LIMIT) then cut = start - 1; break end
    end
    name = name:sub(1, cut):gsub(" $", "")
    return name
end

local function encodeKey(key)
    local id = tostring(key):match("^ability:(%d+)$")
    if id then return "#" .. id end
    if tostring(key):match("^[%w_]+$") then return key end
end

local function decodeKey(text)
    local id = text:match("^#(%d+)$")
    if id then return "ability:" .. id end
    if text:match("^[%w_]+$") then return text end
end

local function encodeRules(config)
    local parts = {KIND_CODES[config.kind] or "I"}
    if config.needsCorpse == true then parts[#parts + 1] = "c"
    elseif config.needsCorpse == false then parts[#parts + 1] = "k" end
    if config.procOnly == true then parts[#parts + 1] = "g" end
    if config.overloadReopenLock == true then parts[#parts + 1] = "l" end
    if config.bannerCombatLock == true then parts[#parts + 1] = "b" end
    if config.ultimateBlock == true then parts[#parts + 1] = "x" end
    if (config.kind == "heal" or config.kind == "hot") and number(config.healBelow, 1, 99, true) then
        parts[#parts + 1] = "w" .. codeNumber(number(config.healBelow, 1, 99, true))
    end
    if (config.kind == "hot" or config.kind == "heal") and (number(config.buffDuration, 0, 120, false) or 0) > 0 then
        parts[#parts + 1] = "q" .. codeNumber(number(config.buffDuration, 0, 120, false))
    end
    if config.goliathSameBar == true then parts[#parts + 1] = "h" end
    if config.goliathTracker == true then parts[#parts + 1] = "y" end
    if config.stackMaxOnly == false then parts[#parts + 1] = "z" end
    if config.stackTop ~= nil then parts[#parts + 1] = config.stackTop and "j1" or "j0" end
    if config.channelSwapLock == true then parts[#parts + 1] = "m" end
    if config.trackDebuff == false then parts[#parts + 1] = "a" end
    -- Crystal Weapon with a type chosen by hand (older codes say P for it).
    if config.castDefault and config.autoKind == false then parts[#parts + 1] = "d" end
    if config.overloadDump == true then
        parts[#parts + 1] = "u" .. codeNumber(number(config.overloadDumpPercent, 1, 50, true) or 10)
    end
    if config.roarBuff == "courage" then parts[#parts + 1] = "v1"
    elseif config.roarBuff == "frenzy" then parts[#parts + 1] = "v2" end
    local openAt = number(config.overloadOpenAt, 171, 500, true)
    if openAt then parts[#parts + 1] = "o" .. codeNumber(openAt) end
    local stacks = number(config.boundMinStacks, 4, 8, true)
    if stacks then parts[#parts + 1] = "s" .. codeNumber(stacks) end
    local refresh = tonumber(config.refreshBefore) or 0
    if refresh > 0 then parts[#parts + 1] = "r" .. codeNumber(refresh) end
    local every = tonumber(config.everyNCasts) or 0
    if every > 0 or config.castDefault then parts[#parts + 1] = "n" .. codeNumber(every) end
    local duration = tonumber(config.duration) or 0
    if duration > 0 then parts[#parts + 1] = "t" .. codeNumber(duration) end
    return table.concat(parts)
end

local function encodeKeys(keys)
    local parts = {}
    for _, key in ipairs(keys or {}) do
        local text = encodeKey(key)
        if text then parts[#parts + 1] = text end
    end
    return table.concat(parts, ",")
end

-- rotation = {name, rules = {{key, config}, ...}, prebuff = {keys},
--             main = {keys}, phases = {{percent, keys}, ...}}
function Profile.Encode(rotation)
    local rules = {}
    for _, entry in ipairs(rotation.rules or {}) do
        local key = encodeKey(entry.key)
        if key then rules[#rules + 1] = key .. "=" .. encodeRules(entry.config or {}) end
    end
    local parts = {table.concat(rules, ","), "P:" .. encodeKeys(rotation.prebuff), "M:" .. encodeKeys(rotation.main)}
    for _, phase in ipairs(rotation.phases or {}) do
        parts[#parts + 1] = "E" .. tostring(phase.percent) .. ":" .. encodeKeys(phase.keys)
    end
    local name = Profile.CleanName(rotation.name)
    if name == "" then name = "Rotasyon" end
    return "RH2:" .. name .. ":" .. table.concat(parts, "/"), #rules
end

-- "<key>=<letter><flags>" entries; flags e and p only in RH1 codes.
local function decodeEntries(text)
    local entries, seen = {}, {}
    for item in text:gmatch("[^,]+") do
        local keyText, letter, rest = item:match("^([^=]+)=(%u)(.*)$")
        local key = keyText and decodeKey(keyText)
        local kind = letter and CODE_KINDS[letter]
        if key and kind and not seen[key] then
            local config = {kind = kind, refreshBefore = 0, everyNCasts = 0, duration = 0, procOnly = false,
                overloadReopenLock = false, bannerCombatLock = false, goliathSameBar = false}
            local flags = {}
            for flag, value in rest:gmatch("(%a)([%d%.]*)") do
                if flag == "e" or flag == "p" then flags[flag] = true
                elseif flag == "c" then config.needsCorpse = true
                elseif flag == "k" then config.needsCorpse = false
                elseif flag == "g" then config.procOnly = true
                elseif flag == "l" then config.overloadReopenLock = true
                elseif flag == "b" then config.bannerCombatLock = true
                elseif flag == "x" then config.ultimateBlock = true
                elseif flag == "w" then config.healBelow = number(value, 1, 99, true)
                elseif flag == "q" then config.buffDuration = number(value, 0, 120, false)
                elseif flag == "h" then config.goliathSameBar = true
                elseif flag == "y" then config.goliathTracker = true
                elseif flag == "z" then config.stackMaxOnly = false
                elseif flag == "j" then config.stackTop = value == "1"
                elseif flag == "m" then config.channelSwapLock = true
                elseif flag == "a" then config.trackDebuff = false
                elseif flag == "d" then config.castDefault, config.autoKind = true, false
                elseif flag == "f" then -- 0.11.52: "dolgu olarak da öner" was removed; old codes still load
                elseif flag == "u" then config.overloadDump, config.overloadDumpPercent = true, number(value, 1, 50, true) or 10
                elseif flag == "v" and (value == "1" or value == "2") then config.roarBuff = value == "1" and "courage" or "frenzy"
                elseif flag == "o" then config.overloadOpenAt = number(value, 171, 500, true)
                elseif flag == "s" then config.boundMinStacks = number(value, 4, 8, true)
                elseif flag == "r" then config.refreshBefore = number(value, 0, 15, false) or 0
                elseif flag == "n" then
                    config.everyNCasts = number(value, 0, 30, true) or 0
                    if config.everyNCasts == 0 then config.castDefault = true end -- switched off by hand
                elseif flag == "t" then config.duration = number(value, 0, 120, false) or 0 end
            end
            seen[key] = true
            entries[#entries + 1] = {key = key, config = config, flags = flags}
        end
    end
    return entries
end

local function decodeKeys(text)
    local keys, seen = {}, {}
    for item in text:gmatch("[^,]+") do
        local key = decodeKey(item)
        if key and not seen[key] then keys[#keys + 1], seen[key] = key, true end
    end
    return keys
end

-- Reads a code; returns the rotation, or nil and the reason.
function Profile.Decode(code)
    code = tostring(code or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local version, name, body = code:match("^RH([12]):([^:]*):(.*)$")
    if not version then return nil, T("Bu bir Rotation Helper kodu değil (RH2: ile başlamalı).") end
    local rotation = {name = Profile.CleanName(name), rules = {}, prebuff = {}, main = {}, phases = {}}
    if rotation.name == "" then rotation.name = T("Rotasyon") end
    body = body:gsub("%s", "")
    local first = true
    for part in (body .. "/"):gmatch("([^/]*)/") do
        if first then
            first = false
            for _, entry in ipairs(decodeEntries(part)) do
                rotation.rules[#rotation.rules + 1] = {key = entry.key, config = entry.config}
                if version == "1" and entry.flags.e and entry.config.kind ~= "ignore" then rotation.main[#rotation.main + 1] = entry.key end
                if version == "1" and entry.flags.p then rotation.prebuff[#rotation.prebuff + 1] = entry.key end
            end
        elseif version == "2" then
            local list = part:match("^P:(.*)$")
            if list then rotation.prebuff = decodeKeys(list) end
            list = part:match("^M:(.*)$")
            if list then rotation.main = decodeKeys(list) end
            local percent, keys = part:match("^E(%d+):(.*)$")
            if percent then
                rotation.phases[#rotation.phases + 1] = {percent = number(percent, 1, 99, true), keys = decodeKeys(keys)}
            end
        else
            -- RH1: "<percent>:<entries>" with each skill's own copy of rules.
            local percent, text = part:match("^(%d+):(.*)$")
            local entries = text and decodeEntries(text) or {}
            if percent and #entries > 0 then
                local keys = {}
                for _, entry in ipairs(entries) do
                    if entry.flags.e and entry.config.kind ~= "ignore" then keys[#keys + 1] = entry.key end
                end
                rotation.phases[#rotation.phases + 1] = {percent = number(percent, 1, 99, true), keys = keys}
            end
        end
    end
    if #rotation.rules == 0 and #rotation.main == 0 then return nil, T("Kodda okunabilir skill yok.") end
    if #rotation.phases > MAX_PHASES then
        return nil, F("En fazla %s execute rotasyonu içe aktarılabilir.", MAX_PHASES)
    end
    table.sort(rotation.phases, function(a, b) return a.percent > b.percent end)
    return rotation
end

-- The current lists and the rules of the slotted skills (and of any listed
-- skill), as a rotation.
function Profile.Current(name)
    local rotation = {name = Profile.CleanName(name), rules = {},
        prebuff = copy(listOf(PREBUFF) or {}), main = copy(listOf(MAIN) or {}), phases = {}}
    for index, phase in ipairs(phaseList()) do
        rotation.phases[#rotation.phases + 1] = {percent = phase.percent, keys = copy(phase.order)}
    end
    local seen = {}
    local function add(key, auto)
        local config = RH.saved.manualSkills[key]
        if seen[key] or not config then return end
        seen[key] = true
        config = copy(config)
        config.enabled, config.prebuff = nil, nil
        -- The corpse choice is written only for a skill where it means something.
        if auto and not (auto.consumesCorpse and not auto.requiresCorpse) then config.needsCorpse = nil end
        if auto and not auto.procEffectIds then config.procOnly = nil end
        if auto and not auto.overload then config.overloadReopenLock = nil end
        if auto and auto.key ~= "banner" then config.bannerCombatLock = nil end
        if auto and not Profile.CanBlockUltimate(auto) then config.ultimateBlock = nil end
        if auto and not auto.overload then config.overloadOpenAt, config.overloadDump, config.overloadDumpPercent = nil, nil, nil end
        if auto and not auto.lightAttackStacks then config.boundMinStacks = nil end
        if auto and not auto.buffChoices then config.roarBuff = nil end
        if auto and not auto.goliath then config.goliathSameBar, config.goliathTracker = nil, nil end
        if auto and not auto.maxOnlyStacks then config.stackMaxOnly, config.stackTop = nil, nil end
        if auto and not auto.swapLockOption then config.channelSwapLock = nil end
        if auto and not auto.miseryDebuff then config.trackDebuff = nil end
        if auto and not auto.castInterval then config.castDefault = nil end
        config.tunedInterval, config.tunedCorpse = nil, nil
        rotation.rules[#rotation.rules + 1] = {key = key, config = config}
    end
    for _, row in ipairs(Profile.GetSkills()) do add(row.key, row.automatic) end
    for _, list in ipairs({rotation.prebuff, rotation.main}) do
        for _, key in ipairs(list) do add(key) end
    end
    for _, phase in ipairs(rotation.phases) do
        for _, key in ipairs(phase.keys) do add(key) end
    end
    return rotation
end

function Profile.Export(name)
    return Profile.Encode(Profile.Current(name))
end

-- Applies a rotation: its rules, its prebuff list, its rotation and its
-- execute rotations (none if it has none) replace the current ones. Skills
-- of the rotation that are not slotted keep their places for when they are.
function Profile.ApplyRotation(rotation)
    local saved = RH.saved
    for _, entry in ipairs(rotation.rules or {}) do
        saved.manualSkills[entry.key] = copy(entry.config)
        saved.manualSkills[entry.key].enabled, saved.manualSkills[entry.key].prebuff = nil, nil
    end
    saved.rotationList = unique(rotation.main)
    saved.prebuffList = unique(rotation.prebuff)
    local phases = {}
    for _, part in ipairs(rotation.phases or {}) do
        phases[#phases + 1] = {percent = part.percent, order = unique(part.keys)}
    end
    table.sort(phases, function(a, b) return a.percent > b.percent end)
    saved.executePhases, Profile.activePhase = phases, nil
    local slotted, missing = {}, 0
    for _, row in ipairs(Profile.GetSkills()) do slotted[row.key] = true end
    for _, key in ipairs(saved.rotationList) do
        if not slotted[key] then missing = missing + 1 end
    end
    changed()
    return {name = rotation.name, count = #saved.rotationList, missing = missing, phases = #phases}
end

-- The saved rotations are account-wide, so any character can load them.
local function library()
    RH.account = RH.account or {}
    RH.account.rotations = RH.account.rotations or {}
    return RH.account.rotations
end

function Profile.GetRotations()
    return library()
end

local function findRotation(name)
    for index, entry in ipairs(library()) do
        if tostring(entry.name):lower() == name:lower() then return index end
    end
end

-- Saves the current rotation under a name; the same name is overwritten.
-- Returns its index and whether it replaced one, or nil and the reason.
function Profile.SaveRotation(name)
    name = Profile.CleanName(name)
    if name == "" then return nil, T("Önce rotasyona bir isim ver.") end
    local code, count = Profile.Export(name)
    if count == 0 then return nil, T("Barlarında kaydedilecek skill yok.") end
    local list = library()
    local index = findRotation(name)
    if index then
        list[index] = {name = name, code = code}
        return index, true
    end
    list[#list + 1] = {name = name, code = code}
    return #list, false
end

function Profile.LoadRotation(index)
    local entry = library()[index]
    if not entry then return nil, T("Rotasyon bulunamadı.") end
    local rotation, problem = Profile.Decode(entry.code)
    if not rotation then return nil, problem end
    return Profile.ApplyRotation(rotation)
end

function Profile.DeleteRotation(index)
    local list = library()
    if not list[index] then return false end
    table.remove(list, index)
    return true
end

-- A pasted code: applied at once and kept in the saved list. The same code
-- again reuses its entry; a different rotation with a taken name gets a
-- number after the name.
function Profile.ImportCode(code)
    local rotation, problem = Profile.Decode(code)
    if not rotation then return nil, problem end
    local list = library()
    local canonical = Profile.Encode(rotation)
    local body = canonical:match("^RH2:[^:]*:(.*)$")
    local renamedPrefix = Profile.CleanName(rotation.name, NAME_LIMIT - 4) .. " "
    local index
    for at, entry in ipairs(list) do
        local entryName = tostring(entry.name or "")
        -- A name collision renames an import ("Parse 2"). Reimporting the
        -- same original code must reuse that entry as well.
        local suffix = entryName:sub(1, #renamedPrefix) == renamedPrefix
            and tonumber(entryName:sub(#renamedPrefix + 1))
        if entry.code == canonical or (suffix and suffix >= 2
            and tostring(entry.code):match("^RH2:[^:]*:(.*)$") == body) then
            index = at
            break
        end
    end
    if not index then
        local base, count = rotation.name, 1
        while findRotation(rotation.name) do
            count = count + 1
            rotation.name = Profile.CleanName(base, NAME_LIMIT - 4) .. " " .. count
        end
        list[#list + 1] = {name = rotation.name, code = Profile.Encode(rotation)}
        index = #list
    else
        rotation.name = list[index].name
    end
    local result = Profile.ApplyRotation(rotation)
    result.index = index
    return result
end

-- Execute rotations -------------------------------------------------------------
-- In combat the one with the lowest percent that the target's health is
-- under applies; out of combat, and above every percent, the rotation does.
local function sortPhases()
    table.sort(RH.saved.executePhases, function(a, b) return a.percent > b.percent end)
end

phaseList = function()
    RH.saved.executePhases = RH.saved.executePhases or {}
    local phases = RH.saved.executePhases
    for index = #phases, 1, -1 do
        local phase = phases[index]
        local converted
        if type(phase) == "table" and type(phase.order) == "table" then
            converted = phase
            -- 0.9: each execute rotation had its own copy of every rule; the
            -- skills ticked "in rotation" there make up its list.
            if type(phase.skills) == "table" then
                local order = {}
                for _, key in ipairs(phase.order) do
                    local config = phase.skills[key]
                    if config and config.enabled ~= false and config.kind ~= "ignore" then order[#order + 1] = key end
                end
                phase.order, phase.skills = unique(order), nil
            end
        elseif type(phase) == "table" and phase.rotation then
            -- 0.8.2: a phase pointed at a saved rotation by name.
            local at = findRotation(tostring(phase.rotation))
            local rotation = at and Profile.Decode(library()[at].code)
            if rotation then converted = {percent = number(phase.percent, 1, 99, true) or 20, order = unique(rotation.main)} end
        end
        if converted then phases[index] = converted else table.remove(phases, index) end
    end
    return phases
end

function Profile.GetPhases()
    return phaseList()
end

local function phaseIndex(phase)
    for index, item in ipairs(phaseList()) do if item == phase then return index end end
end

-- Adds an execute rotation under the lowest one, as a copy of the list above
-- it (the rotation for the first). Returns its index, or nil and the reason.
function Profile.AddPhase()
    local phases = phaseList()
    if #phases >= MAX_PHASES then return nil, F("En fazla %s execute rotasyonu eklenebilir.", MAX_PHASES) end
    local above = listOf(#phases) or {}
    local lowest
    for _, phase in ipairs(phases) do lowest = math.min(lowest or 100, phase.percent) end
    local phase = {percent = lowest and math.max(1, lowest - 10) or 20, order = copy(above)}
    phases[#phases + 1] = phase
    sortPhases()
    changed()
    return phaseIndex(phase)
end

-- Copy the complete ordered section, including temporarily unslotted keys.
-- Main/prebuff have no health threshold; their combat copy begins at99%.
function Profile.CopySection(section)
    section = tonumber(section)
    if section == nil or section % 1 ~= 0 then return nil, T("Kopyalanacak bölüm bulunamadı.") end
    local phases = phaseList()
    if section ~= PREBUFF and section ~= MAIN and not phases[section] then return nil, T("Kopyalanacak bölüm bulunamadı.") end
    local source = listOf(section)
    if not source then return nil, T("Kopyalanacak bölüm bulunamadı.") end
    if #phases >= MAX_PHASES then return nil, F("En fazla %s execute rotasyonu eklenebilir.", MAX_PHASES) end
    local percent = section > MAIN and phases[section].percent - 1 or 99
    if percent < 1 then return nil, T("%1 altından daha düşük bir execute kopyası oluşturulamaz.") end
    for _, phase in ipairs(phases) do
        if phase.percent == percent then return nil, F("Can %%%s eşiğinde zaten bir execute var.", percent) end
    end
    local phase = {percent = percent, order = copy(source)}
    phases[#phases + 1] = phase
    sortPhases()
    changed()
    return phaseIndex(phase)
end

-- Changes an execute rotation's percent (1-99); returns its new index, as
-- the execute rotations stay sorted from the highest percent.
function Profile.SetPhase(index, field, value)
    local phase = phaseList()[index]
    if not phase then return end
    if field == "percent" then
        local parsed = number((tostring(value):gsub(",", ".")), 1, 99, true)
        if parsed then phase.percent = parsed end
    end
    sortPhases()
    changed()
    return phaseIndex(phase)
end

function Profile.RemovePhase(index)
    local phases = phaseList()
    if not phases[index] then return false end
    if Profile.activePhase == phases[index] then Profile.activePhase = nil end
    table.remove(phases, index)
    changed()
    return true
end

local function phaseAtHealth(health, current, phases)
    -- Looking away from the target for a moment keeps the phase.
    if health == nil then
        for _, phase in ipairs(phases) do if phase == current then return current end end
        return nil
    end
    local best
    for _, phase in ipairs(phases) do
        if type(phase) == "table" and type(phase.percent) == "number" and type(phase.order) == "table" then
            local limit = phase.percent + (phase == current and PHASE_HYSTERESIS or 0)
            if health < limit and (not best or phase.percent < best.percent) then best = phase end
        end
    end
    return best
end

-- Read the existing target samples once when a new tail is planned. A false
-- phase explicitly promises the main list. Nil means no execute plan at all.
function Profile.ForecastPhase(snapshot, at)
    local phases = RH.saved and RH.saved.executePhases
    if not snapshot.inCombat or not snapshot.hasTarget or type(phases) ~= "table" or #phases == 0 then return end
    local health = snapshot.targetHealth
    if type(health) == "number" and RH.Damage and RH.Damage.TargetInfo then
        local now = snapshot.now or 0
        local info = RH.Damage.TargetInfo(now)
        if info and info.rate > 0 and info.maximum > 0 then
            health = math.max(0, health - 100 * info.rate / info.maximum * math.max(0, at - now))
        end
    end
    return phaseAtHealth(health, Profile.activePhase, phases) or false, health
end

-- Called with every snapshot. Returns true when the phase changed, so the
-- caller rebuilds the skills with the new lists.
function Profile.UpdatePhase(snapshot)
    local want = snapshot and snapshot.inCombat and phaseAtHealth(snapshot.targetHealth, Profile.activePhase, phaseList()) or nil
    if want == Profile.activePhase then return false end
    Profile.activePhase = want
    return true
end

function Profile.ActivePhase()
    return Profile.activePhase
end
