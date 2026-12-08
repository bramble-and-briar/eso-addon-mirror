-- BSD Zero Clause License
--
-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local ADDON = "LFGroupFrames"
local hud = LFGroupFramesHUD
local HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH
local SHIELD = ATTRIBUTE_VISUAL_POWER_SHIELDING
local TRAUMA = ATTRIBUTE_VISUAL_TRAUMA
local NO_HEALING = ATTRIBUTE_VISUAL_NO_HEALING
local healingReductionAbilities = {
    [61726] = true, -- Minor Defile
    [61727] = true, -- Major Defile
    [150078] = true, -- Death's Touch (Rockgrove)
}
-- Minor Defile variants identified in LuiData. Group effects can arrive without a caster tag.
for _, id in ipairs({
    21927, 38686, 78606, 79851, 79854, 79856, 79857, 79858, 79860, 79861,
    79862, 85637, 88470, 114206, 117885, 117890, 134427, 134445, 183391, 213342,
    217914, 223923, 238253,
}) do healingReductionAbilities[id] = true end
-- Major Defile variants identified in LuiData. Group effects can arrive without a caster tag.
for _, id in ipairs({
    24686, 29230, 32949, 32961, 34527, 34876, 36515, 44229, 63148, 80838,
    81017, 83955, 85944, 91312, 91332, 93375, 97531, 99786, 105100, 117727,
    133060, 133703, 154897, 163066, 168764, 186134, 196728, 212606, 214635, 217788,
    230314, 237628, 246315,
}) do healingReductionAbilities[id] = true end
local FONT_DROPDOWN = ADDON .. "FontDropdown"
local FONT_ENTRY_TEMPLATE = ADDON .. "FontEntry"
local MAX_PLAYERS = 12
local DEFAULT_PREVIEW_COUNT = 7
local MIN_WIDTH, MAX_WIDTH = 120, 400
local MIN_HEIGHT, MAX_HEIGHT = 16, 36
local MAX_SATURATION, MAX_OPACITY = 150, 100
local roleOrder = { [LFG_ROLE_TANK] = 1, [LFG_ROLE_HEAL] = 2, [LFG_ROLE_DPS] = 3 }

-- ESO gives assistants the same unit tags and combat unit type as summoned pets.
-- Unit names cross-checked against the LuiData pet lists and Pet Health reports.
local combatPetNames = {
    en = {
        "Familiar", "Clannfear", "Volatile Familiar", "Winged Twilight", "Twilight Tormentor", "Twilight Matriarch",
        "Summoned Storm Atronach", "Greater Storm Atronach", "Charged Atronach",
        "Feral Guardian", "Eternal Guardian", "Wild Guardian",
        "Skeletal Mage", "Skeletal Archer", "Skeletal Arcanist", "Spirit Mender", "Spirit Guardian", "Intensive Mender",
        "Dwarven Sphere", "Daedroth", "Shadowrend", "Dwemer Spider", "Morkuldin Sword",
    },
    de = {
        "Begleiter", "Clannbann", "Explosiver Begleiter", "Zwielichtschwinge",
        "Zwielichtpeinigerin", "Zwielichtmatriarchin",
        "Beschworener Sturmatronach", "Größerer Sturmatronach", "Geladener Atronach",
        "Ungezähmter Wächter", "Ewiger Wächter", "Wilder Wächter",
        "Skelett-Magier", "Skelett-Schütze", "Skelett-Arkanist", "Geistpfleger", "Geisterbeschützer", "Intensivpfleger",
    },
    fr = {
        "Familier", "Familier Instable", "Faucheclan", "Faucheclan Instable", "Familier Explosif", "Crépuscule Ailé",
        "Tourmenteur Crépusculaire", "Matriarche Crépusculaire",
        "Atronach de Foudre", "Atronach de Foudre Supérieur", "Atronach Chargé",
        "Gardien Féroce", "Gardien Éternel", "Gardien Eternel", "Gardien Sauvage",
        "Mage Squelette", "Archer Squelette", "Arcaniste Squelette",
        "Soigneur Spirituel", "Gardien Spirituel", "Soigneur Intensif",
    },
    ru = {
        "Слуга", "Призванный слуга", "Кланфир", "Взрывной призванный слуга", "Крылатый сумрак",
        "Сумрак-мучитель", "Сумрак-матриарх",
        "Призванный грозовой атронах", "Усиленный грозовой атронах", "Заряженный атронах",
        "Хищный страж", "Вечный защитник", "Вечный страж", "Дикий страж", "Дикий защитник",
        "Скелет-маг", "Скелет-лучник", "Скелет-колдун", "Призрачный лекарь", "Призрачный страж", "Усиленный лекарь",
        "Двемерская сфера", "Даэдрот", "Теневик", "Двемерский паук", "Меч моркулдин",
    },
}
-- These effects also supply localized names where they match the unit name.
local combatPetNameAbilities = {
    88933, 24741, 24742, 23665, -- Volatile Familiar, Twilight Tormentor, Twilight Matriarch, Greater Storm Atronach
    85982, 85986, 85990, -- Feral, Eternal and Wild Guardian
    114317, 118680, 118726, -- Skeletal Mage, Archer and Arcanist
    115710, 118912, 118840, -- Spirit Mender, Spirit Guardian and Intensive Mender
    80990, -- Shadowrend
}
local combatPetNameSet = {}

local defaults = {
    width = 192, height = 22, showMyPets = true, showSelfWithPets = true, showCompanions = "always",
    material = "matte", palette = "light", saturation = 130, trackOpacity = 100, fillOpacity = 100,
    showShields = "off", font = "$(BOLD_FONT)",
}
local buffOptions = {
    { key = "showRegeneration", name = "Regeneration", tooltip = "Show Rapid or Radiating Regeneration.",
        effects = { [40076] = 40076, [40079] = 40079 } },
    { key = "showEchoingVigor", name = "Echoing Vigor", effects = { [61506] = 61505 } },
    -- Keep the saved key from the original Combat Prayer checkbox.
    { key = "showCombatPrayer", name = "Minor Berserk", effects = { [61744] = 40094, [62636] = 40094 } },
    { key = "showMajorCourage", name = "Major Courage",
        effects = { [66902] = 109966, [109966] = 109966, [109994] = 109966, [110020] = 109966,
            [120015] = 109966, [172867] = 109966, [187904] = 109966, [214431] = 109966, [221536] = 109966 } },
    { key = "showPowerfulAssault", name = "Powerful Assault",
        effects = { [61771] = "/esoui/art/icons/crownstore_skillline_alliancewar_assault.dds" } },
}
local buffOptionsByEffect, buffIcons = {}, {}
for _, option in ipairs(buffOptions) do
    defaults[option.key] = false
    for abilityId in pairs(option.effects) do buffOptionsByEffect[abilityId] = option end
end
local majorCourage = buffOptionsByEffect[109966]

-- The first three players exercise the three exceptional states at small sizes.
local samples = {
    { "Nera Varo", "@AshAndInk", LFG_ROLE_HEAL, 0, "Offline" },
    { "Holds-the-Door", "@BastionReed", LFG_ROLE_TANK, 0, "Dead" },
    { "Mazhir Softstep", "@QuietPaws", LFG_ROLE_DPS, 70, nil, true, noHealing = true,
        companion = { name = "Mirri", role = "follower", health = 91, maximum = 100, companion = true },
        buffs = { { 40076, 5, 2 }, { 61744, 10, 3 } } },
    { "Yrsa Snowmend", "@Snowmend", LFG_ROLE_HEAL, 88, nil, nil, 25,
        buffs = { { 40079, 10, 0 }, { 61506, 16, 4 }, { 61744, 10, 1 }, { 109966, 5, 3 }, { 61771, 15, 6 } } },
    { "Tavian Reed", "@PaperShield", LFG_ROLE_TANK, 100, buffs = { { 61506, 16, 8 }, { 109966, 5, 1 } } },
    { "Sings-to-Silt", "@SiltSong", LFG_ROLE_DPS, 48, nil, nil, 125, trauma = 55,
        companion = { name = "Ember", role = "follower", health = 76, maximum = 100, companion = true },
        buffs = { { 40079, 10, 6 }, { 61771, 15, 2 } } },
    { "Drelas Saren", "@CinderLamp", LFG_ROLE_DPS, 100, reducedHealing = true },
    { "Mariel Duskwatch", "@Duskwatch", LFG_ROLE_DPS, 63, noHealing = true },
    { "Kharza Flinthand", "@FlintHand", LFG_ROLE_DPS, 93, trauma = 30 },
    { "Rulen Mosscloak", "@Mosscloak", LFG_ROLE_DPS, 25, reducedHealing = true },
    { "Ilyra Cloudrest", "@CloudCairn", LFG_ROLE_DPS, 100, noHealing = true },
    { "Renart Sedgewick", "@SedgeAndSparrow", LFG_ROLE_DPS, 78, trauma = 15 },
}
local samplePets = {
    { name = "Volatile Familiar", role = "follower", health = 100, maximum = 100, pet = true },
    { name = "Twilight Matriarch", role = "follower", health = 61, maximum = 100, pet = true },
}

local settings, savedStockHidden
local preview, previewCount = false, DEFAULT_PREVIEW_COUNT
local previewFollowers = false
local previewStarted
local refreshQueued = false
local playerGroupTag
local unitRows = {}
local statesByOwner, statesByTag = {}, {}
local expiryTime
local EXPIRY_UPDATE = ADDON .. "HealingExpiry"

local function getHealthVisual(tag, visual)
    return GetUnitAttributeVisualizerEffectInfo(tag, visual, STAT_MITIGATION, ATTRIBUTE_HEALTH, HEALTH) or 0
end

local function healingUnitTag(tag)
    return tag == playerGroupTag and "player" or tag
end

local function isHealingReduction(caster, effectType, abilityId)
    if healingReductionAbilities[abilityId] then return true end
    if caster and effectType == BUFF_EFFECT_TYPE_DEBUFF and abilityId and abilityId > 0 then
        local buffType = GetAbilityBuffType(abilityId, caster)
        return buffType == BUFF_TYPE_MINOR_DEFILE or buffType == BUFF_TYPE_MAJOR_DEFILE
    end
    return false
end

local function hasHealingReductionVisual(tag)
    -- The API returns six fields per visual, including its type and the affected stat.
    local visuals = { GetAllUnitAttributeVisualizerEffectInfo(tag) }
    for index = 1, #visuals, 6 do
        if visuals[index] == ATTRIBUTE_VISUAL_DECREASED_STAT and visuals[index + 1] == STAT_HEALING_TAKEN then
            return true
        end
    end
    return false
end

local function healerBuffOption(caster, effectType, abilityId)
    if effectType ~= BUFF_EFFECT_TYPE_BUFF or not abilityId or abilityId <= 0 then return end
    local option = buffOptionsByEffect[abilityId]
    if not option and caster and settings[majorCourage.key] and GetAbilityBuffType(abilityId, caster) == BUFF_TYPE_MAJOR_COURAGE then
        option = majorCourage
    end
    if option and settings[option.key] then return option end
end

local function makeBuff(option, abilityId, started, ending, repeats)
    local icon = option.effects[abilityId] or 109966
    if type(icon) == "number" then icon = buffIcons[icon] end
    return { key = option.key, icon = icon, started = started, ending = ending, repeats = repeats }
end

local function selectBuffs(effects)
    local visible, now = {}, GetGameTimeSeconds()
    for id, effect in pairs(effects) do
        if effect.ending <= now or not settings[effect.key] then
            effects[id] = nil
        else
            local other = visible[effect.key]
            if not other or effect.ending > other.ending then visible[effect.key] = effect end
        end
    end
    return visible
end

local function hasReducedHealing(state)
    return state.visual or next(state.reductions) ~= nil
end

-- Schedule only the next timed reduction. Untimed reductions last until a fade
-- or a full effect update. Neither kind needs a per-frame poll.
local function scheduleExpiry(ending)
    if expiryTime and expiryTime <= ending then return end
    if expiryTime then EVENT_MANAGER:UnregisterForUpdate(EXPIRY_UPDATE) end
    expiryTime = ending
    local delay = math.max(1, math.ceil((ending - GetGameTimeSeconds()) * 1000))
    EVENT_MANAGER:RegisterForUpdate(EXPIRY_UPDATE, delay, function()
        EVENT_MANAGER:UnregisterForUpdate(EXPIRY_UPDATE)
        expiryTime = nil
        local now, earliest = GetGameTimeSeconds(), nil
        for _, state in pairs(statesByOwner) do
            local expired = false
            for id, deadline in pairs(state.reductions) do
                if deadline > 0 then
                    if deadline <= now then
                        state.reductions[id] = nil
                        expired = true
                    elseif not earliest or deadline < earliest then
                        earliest = deadline
                    end
                end
            end
            local row = unitRows[state.tag]
            if expired and row and not refreshQueued then hud.SetReducedHealing(row, hasReducedHealing(state)) end
        end
        if earliest then scheduleExpiry(earliest) end
    end)
end

local function recordEffect(state, caster, effectType, abilityId, slot, started, ending, onlyOptions)
    local reduction = not onlyOptions and isHealingReduction(caster, effectType, abilityId)
    local option = state.allowBuffs and healerBuffOption(caster, effectType, abilityId)
    if onlyOptions and option and not onlyOptions[option.key] then return end
    if not reduction and not option then return end
    local id = abilityId .. ":" .. slot
    local now = GetGameTimeSeconds()
    if reduction then
        if not ending or ending <= (started or 0) then
            state.reductions[id] = 0
        elseif ending > now then
            state.reductions[id] = ending
            scheduleExpiry(ending)
        else
            state.reductions[id] = nil
        end
    elseif started and ending and ending > started and ending > now then
        state.buffs[id] = makeBuff(option, abilityId, started, ending)
    else
        state.buffs[id] = nil
    end
    return reduction, option
end

local function scanEffects(state, tag, onlyOptions)
    for index = 1, GetNumBuffs(tag) do
        local _, started, ending, slot, _, _, _, effectType, _, _, id, _, mine = GetUnitBuffInfo(tag, index)
        recordEffect(state, mine and "player" or nil, effectType, id, slot, started, ending, onlyOptions)
    end
end

local function effectOwner(tag)
    local name = GetUnitName(tag)
    if name == "" then return tag end
    local owner = tag:match("^(group%d+)companion$")
    if owner then return "companion:" .. GetUnitName(owner) .. ":" .. name end
    if tag == "companion" then return "companion:" .. GetUnitName("player") .. ":" .. name end
    if tag:match("^playerpet") then return tag .. ":" .. name end
    return "player:" .. name
end

local function getEffectState(tag)
    local owner = effectOwner(tag)
    local state = statesByOwner[owner]
    if not state then
        state = { owner = owner, reductions = {}, buffs = {}, allowBuffs = not tag:match("^playerpet") }
        statesByOwner[owner] = state
        scanEffects(state, tag)
    elseif state.pendingOptions then
        scanEffects(state, tag, state.pendingOptions)
        state.pendingOptions = nil
    end
    return state
end

local function classIcon(index)
    if not index then return nil end
    local _, _, _, _, _, _, keyboard, gamepad = GetClassInfo(index)
    if IsInGamepadPreferredMode() and gamepad and gamepad ~= "" then return gamepad end
    if keyboard ~= "" then return keyboard end
end

local function unitEntry(tag, role)
    local health, maximum = GetUnitPower(tag, HEALTH)
    return { tag = tag, role = role, health = health, maximum = maximum }
end

local function playerEntry(tag, solo)
    local role = tag == "player" and GetSelectedLFGRole() or GetGroupMemberSelectedRole(tag)
    local entry = unitEntry(tag, role)
    local characterName = GetUnitName(tag)
    local name = ZO_GetPrimaryPlayerNameFromUnitTag(tag)
    if not name or name == "" then name = characterName end
    entry.name = name
    entry.icon = classIcon(GetClassIndexById(GetUnitClassId(tag)))
    entry.leader = solo or IsUnitGroupLeader(tag)
    local online = IsUnitOnline(tag)
    local isSelf = AreUnitsEqual(tag, "player")
    if online and not isSelf and characterName and characterName ~= "" then
        entry.whisperTarget = characterName
    end
    if not online then
        entry.status = "Offline"
    elseif IsUnitDead(tag) then
        entry.status = "Dead"
    elseif not isSelf then
        entry.outOfRange = not IsUnitInGroupSupportRange(tag)
    end
    return entry
end

local function followerEntry(tag)
    local entry = unitEntry(tag, "follower")
    entry.name = zo_strformat(SI_UNIT_NAME, GetUnitName(tag))
    if IsUnitDead(tag) then entry.status = "Dead" end
    return entry
end

local function addCompanion(entries, tag, ownerOutOfRange)
    local entry = followerEntry(tag)
    entry.companion = true
    entry.outOfRange = ownerOutOfRange
    entries[#entries + 1] = entry
end

local function isCombatPet(tag)
    return DoesUnitExist(tag) and GetUnitType(tag) == COMBAT_UNIT_TYPE_PLAYER_PET
        and combatPetNameSet[zo_strformat("<<z:1>>", GetUnitName(tag))]
end

local function sortPlayers(players)
    for index, player in ipairs(players) do player.rosterIndex = index end
    table.sort(players, function(a, b)
        local first, second = roleOrder[a.role] or 4, roleOrder[b.role] or 4
        if first ~= second then return first < second end
        return a.rosterIndex < b.rosterIndex
    end)
end

local function liveEntries()
    local entries = {}
    local size = GetGroupSize()
    if size > MAX_PLAYERS then return entries, false end

    local playerTag = playerGroupTag
    local companionMode = settings.showCompanions
    local replacesGroup = size >= 2
    if size >= 2 then
        local players = {}
        for index = 1, size do
            local tag = GetGroupUnitTagByIndex(index)
            if not tag then return {}, false end
            players[index] = playerEntry(tag, false)
        end
        sortPlayers(players)
        for _, player in ipairs(players) do
            entries[#entries + 1] = player
            if companionMode == "always" or (companionMode == "mine" and player.tag == playerTag) then
                local companion = GetCompanionUnitTagByGroupUnitTag(player.tag)
                if companion and DoesUnitExist(companion) then
                    addCompanion(entries, companion, player.outOfRange)
                end
            end
        end
    else
        local companion = "companion"
        if playerTag then companion = GetCompanionUnitTagByGroupUnitTag(playerTag) or companion end
        local hasCompanion = DoesUnitExist(companion)
        -- Keep ESO's solo Companion frame hidden even when its replacement row is disabled.
        replacesGroup = hasCompanion or (companionMode == "never" and HasPendingCompanion())
        if hasCompanion and companionMode ~= "never" then
            entries[1] = playerEntry("player", true)
            addCompanion(entries, companion)
        end
    end

    if not settings.showMyPets then return entries, replacesGroup end
    for index = 1, MAX_PET_UNIT_TAGS do
        local tag = "playerpet" .. index
        if isCombatPet(tag) then
            if #entries == 0 and settings.showSelfWithPets then
                entries[1] = playerEntry("player", false)
            end
            local entry = followerEntry(tag)
            entry.pet = true
            entries[#entries + 1] = entry
        end
    end
    return entries, replacesGroup
end

local function sampleEntries(count, withFollowers)
    local entries = {}
    local nameIndex = ZO_ShouldPreferUserId() and 2 or 1
    local started = previewStarted or GetGameTimeSeconds()
    -- Reserve both companion owners at small sizes and both companion slots at the cap.
    local remaining = withFollowers and math.max(0, math.min(count - 1, MAX_PLAYERS - 2) - 2) or count
    for index, sample in ipairs(samples) do
        local companion = withFollowers and sample.companion
        if companion or remaining > 0 then
            local buffs = {}
            for _, effect in ipairs(sample.buffs or {}) do
                local abilityId, duration, elapsed = unpack(effect)
                local option = buffOptionsByEffect[abilityId]
                if settings[option.key] then
                    buffs[option.key] = makeBuff(option, abilityId, started - elapsed, started - elapsed + duration, true)
                end
            end
            entries[#entries + 1] = {
                name = sample[nameIndex], role = sample[3], health = sample[4], maximum = 100,
                status = sample[5], outOfRange = sample[6], shield = sample[7], leader = index == 2,
                reducedHealing = sample.reducedHealing, noHealing = sample.noHealing, trauma = sample.trauma,
                icon = classIcon(1 + (index - 1) % GetNumClasses()), buffs = buffs, sampleCompanion = companion,
            }
            if not companion then remaining = remaining - 1 end
        end
    end
    sortPlayers(entries)
    if not withFollowers then return entries end

    local roster = {}
    for _, player in ipairs(entries) do
        roster[#roster + 1] = player
        if player.sampleCompanion then roster[#roster + 1] = player.sampleCompanion end
    end
    for _, pet in ipairs(samplePets) do roster[#roster + 1] = pet end
    return roster
end

local function hideStockGroup(hidden)
    -- Only the group container owns the small-group, raid, and companion frames.
    -- Hiding UNIT_FRAMES_FRAGMENT would also hide the reticle target frame.
    local stock = ZO_UnitFramesGroups
    if not stock then return end
    if hidden then
        if savedStockHidden == nil then savedStockHidden = stock:IsControlHidden() end
        stock:SetHidden(true)
    elseif savedStockHidden ~= nil then
        stock:SetHidden(savedStockHidden)
        savedStockHidden = nil
    end
end

local function addLocalUnitAliases(byTag, companionTag)
    local player = byTag[playerGroupTag] or byTag.player
    byTag.player, byTag[playerGroupTag] = player, player
    if companionTag then byTag.companion = byTag[companionTag] or byTag.companion end
end

local function refresh()
    playerGroupTag = GetLocalPlayerGroupUnitTag()
    local entries, replacesGroup = liveEntries()
    local present = {}
    statesByTag = {}
    local enabledBuffs = {}
    for _, option in ipairs(buffOptions) do
        if settings[option.key] then enabledBuffs[#enabledBuffs + 1] = option.key end
    end
    -- Some effects are only reported by events, so keep tracking the real roster during a preview.
    for _, entry in ipairs(entries) do
        if not entry.status and DoesUnitExist(entry.tag) then
            local tag = healingUnitTag(entry.tag)
            local state = getEffectState(tag)
            present[state.owner] = state
            state.tag = entry.tag
            statesByTag[entry.tag] = state
            if not preview then
                if settings.showShields ~= "off" then entry.shield = getHealthVisual(entry.tag, SHIELD) end
                state.visual = hasHealingReductionVisual(tag)
                entry.reducedHealing = hasReducedHealing(state)
                if state.allowBuffs and #enabledBuffs > 0 then entry.buffs = selectBuffs(state.buffs) end
                entry.noHealing = getHealthVisual(tag, NO_HEALING) > 0
                entry.trauma = getHealthVisual(tag, TRAUMA)
            end
        end
    end
    statesByOwner = present
    if preview then
        entries = sampleEntries(previewCount, previewFollowers)
    elseif #entries == 0 and hud.IsEditing() then
        entries = sampleEntries(3)
    end
    unitRows = hud.Draw(entries, settings, enabledBuffs)
    if playerGroupTag then
        local companionTag = GetCompanionUnitTagByGroupUnitTag(playerGroupTag)
        addLocalUnitAliases(statesByTag, companionTag)
        addLocalUnitAliases(unitRows, companionTag)
    end
    hideStockGroup(replacesGroup or preview)
end

local function queueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    zo_callLater(function()
        refreshQueued = false
        refresh()
    end, 0)
end

local function onUnitChanged(event, tag)
    if tag == "player" or tag == "companion" or tag:match("^group") or tag:match("^playerpet") then
        local state = statesByTag[tag]
        if state and (event == EVENT_UNIT_DESTROYED or event == EVENT_UNIT_DEATH_STATE_CHANGED) then
            statesByOwner[state.owner] = nil
        end
        queueRefresh()
    end
end

local function onHealthChanged(_, tag, _, _, value, maximum)
    local row = unitRows[tag]
    if row and not refreshQueued and not row.status and (row.health ~= value or row.maximum ~= maximum) then
        hud.SetHealth(row, value, maximum)
    end
end

local function liveRow(tag)
    if refreshQueued or not tag then return end
    local row = unitRows[tag]
    if row and not row.status and DoesUnitExist(row.tag) then return row end
end

local function onRangeChanged(_, tag, inRange)
    local row = unitRows[tag]
    if refreshQueued or not row or not row.tracksRange then return end
    hud.SetInRange(row, inRange)
    local companionRow = unitRows[GetCompanionUnitTagByGroupUnitTag(tag)]
    if companionRow then hud.SetInRange(companionRow, inRange) end
end

local function onVisualChanged(_, tag, visual, stat, attribute, power)
    local reducedHealing = visual == ATTRIBUTE_VISUAL_DECREASED_STAT and stat == STAT_HEALING_TAKEN
    if not reducedHealing then
        if stat ~= STAT_MITIGATION or attribute ~= ATTRIBUTE_HEALTH or power ~= HEALTH then return end
        if visual == SHIELD and settings.showShields == "off" then return end
        if visual ~= SHIELD and visual ~= TRAUMA and visual ~= NO_HEALING then return end
    end

    local row = liveRow(tag)
    if not row then return end
    local healingTag = healingUnitTag(row.tag)
    if reducedHealing then
        local state = statesByTag[row.tag]
        if state then
            state.visual = hasHealingReductionVisual(healingTag)
            hud.SetReducedHealing(row, hasReducedHealing(state))
        end
    elseif visual == SHIELD then
        -- Read the combined strength so overlapping shields stay visible when one fades.
        hud.SetShield(row, getHealthVisual(row.tag, SHIELD))
    elseif visual == TRAUMA then
        hud.SetTrauma(row, getHealthVisual(healingTag, TRAUMA))
    else
        hud.SetHealingBlocked(row, getHealthVisual(healingTag, NO_HEALING) > 0)
    end
end

local function onEffectChanged(_, changeType, slot, _, tag, started, ending, _, _, _, effectType, _, _, _, _, abilityId, sourceType)
    if not abilityId or not slot then return end
    local row = unitRows[tag]
    local state
    if refreshQueued then
        -- The old row may belong to somebody else. Record the event against
        -- the current unit and let the pending roster draw bind it to a row.
        if not DoesUnitExist(tag) or IsUnitDead(tag) then return end
        if tag == GetLocalPlayerGroupUnitTag() then tag = "player" end
        state = getEffectState(tag)
        row = nil
    else
        state = statesByTag[tag]
        if not state then return end
    end
    local reduction, buff
    if changeType == EFFECT_RESULT_FADED then
        local id = abilityId .. ":" .. slot
        reduction, buff = state.reductions[id], state.buffs[id]
        state.reductions[id], state.buffs[id] = nil, nil
    else
        local caster = sourceType == COMBAT_UNIT_TYPE_PLAYER and "player" or nil
        reduction, buff = recordEffect(state, caster, effectType, abilityId, slot, started, ending)
    end
    if row and reduction then hud.SetReducedHealing(row, hasReducedHealing(state)) end
    if row and buff then hud.SetBuffs(row, selectBuffs(state.buffs)) end
end

local function setupFontPreviews(panel)
    if panel:GetName() ~= ADDON .. "Settings" then return end
    local dropdown = _G[FONT_DROPDOWN].dropdown
    dropdown:AddCustomEntryTemplate(FONT_ENTRY_TEMPLATE, ZO_COMBO_BOX_ENTRY_TEMPLATE_HEIGHT, function(row, data, list)
        data.m_dropdownObject:SetupEntry(row, data, list)
        local face = data:GetDataSource().value
        row:GetNamedChild("Label"):SetFont(hud.FontDescriptor(face, 18, ZO_COMBO_BOX_ENTRY_TEMPLATE_HEIGHT - 2))
    end)
    for _, entry in ipairs(dropdown:GetItems()) do
        ZO_ComboBox.SetItemEntryCustomTemplate(entry, FONT_ENTRY_TEMPLATE)
    end
    CALLBACK_MANAGER:UnregisterCallback("LAM-PanelControlsCreated", setupFontPreviews)
end

local function registerSettings()
    local panel = ADDON .. "Settings"
    LibAddonMenu2:RegisterAddonPanel(panel, {
        type = "panel", name = ADDON, author = "@flyingparchment",
        registerForDefaults = true, registerForRefresh = true,
    })
    local function savedOption(kind, name, key, tooltip)
        return {
            type = kind, name = name, tooltip = tooltip, default = defaults[key],
            getFunc = function() return settings[key] end,
            setFunc = function(value)
                settings[key] = value
                queueRefresh()
            end,
        }
    end
    local function slider(name, key, min, max, step, tooltip)
        local option = savedOption("slider", name, key, tooltip)
        option.min, option.max, option.step = min, max, step
        return option
    end
    local material = savedOption("dropdown", "Bar material", "material", "Choose a texture for the health fill and empty track.")
    material.choices, material.choicesValues = hud.GetMaterialChoices()
    material.getFunc = function() return hud.ResolveMaterial(settings.material) end
    local palette = savedOption("dropdown", "Group colours", "palette", "Choose the colours for roles, companions, and pets.")
    palette.choices, palette.choicesValues = { "Light", "Deep" }, { "light", "deep" }
    palette.getFunc = function() return hud.ResolvePalette(settings.palette) end
    local font = savedOption("dropdown", "Font", "font", "Choose the font for names, health percentages, and status text.")
    font.reference = FONT_DROPDOWN
    font.choices, font.choicesValues = hud.GetFontChoices()
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", setupFontPreviews)
    local companions = savedOption("dropdown", "Show companions", "showCompanions",
        "Show all companions, just your own, or hide their rows.")
    companions.choices, companions.choicesValues = { "Always", "Only mine", "Never" }, { "always", "mine", "never" }
    local soloPetOwner = savedOption("checkbox", "Show my bar with solo pets", "showSelfWithPets",
        "Show your health bar above your combat pets when solo with no visible companion row.")
    soloPetOwner.disabled = function() return not settings.showMyPets end
    local shields = savedOption("dropdown", "Damage shields", "showShields",
        "Show a thin strip or a full-height overlay scaled to maximum health.")
    shields.choices = { "Don't show", "Thin overlay", "Full-height overlay" }
    shields.choicesValues = { "off", "thin", "full" }
    local options = {
        { type = "header", name = "Appearance" },
        slider("Bar width", "width", MIN_WIDTH, MAX_WIDTH, 1),
        slider("Bar height", "height", MIN_HEIGHT, MAX_HEIGHT, 1),
        font,
        material,
        palette,
        slider("Colour saturation (%)", "saturation", 0, MAX_SATURATION, 5,
            "At 100%, use the selected palette. Lower values mute the colours, and 0% makes them grey."),
        slider("Track opacity (%)", "trackOpacity", 0, MAX_OPACITY, 5, "Opacity of the empty health track."),
        slider("Fill opacity (%)", "fillOpacity", 0, MAX_OPACITY, 5, "Opacity of the coloured health fill."),
        { type = "header", name = "Display" },
        shields,
        savedOption("checkbox", "Show my pets", "showMyPets", "Show health bars for your summoned combat pets."),
        soloPetOwner,
        companions,
        {
            type = "checkbox", name = "Test mode", default = false,
            tooltip = "Show a fictional roster on the HUD and in Edit HUD until you turn this off or reload the UI.",
            getFunc = function() return preview end,
            setFunc = function(value)
                preview = value
                previewStarted = value and GetGameTimeSeconds() or nil
                queueRefresh()
            end,
        },
        {
            type = "slider", name = "Test group size", min = 2, max = MAX_PLAYERS, step = 1, default = DEFAULT_PREVIEW_COUNT,
            getFunc = function() return previewCount end,
            setFunc = function(value)
                previewCount = value
                queueRefresh()
            end,
            disabled = function() return not preview end,
        },
        {
            type = "checkbox", name = "Test companions and pets", default = false,
            tooltip = "Show your companion, another player's companion, and two sorcerer pets in Test mode. " ..
                "The group has room for up to 12 players and companions combined.",
            getFunc = function() return previewFollowers end,
            setFunc = function(value)
                previewFollowers = value
                queueRefresh()
            end,
            disabled = function() return not preview end,
        },
        { type = "header", name = "Healer buffs" },
    }
    for _, buff in ipairs(buffOptions) do
        local option = savedOption("checkbox", buff.name, buff.key, buff.tooltip)
        option.setFunc = function(enabled)
            if enabled == settings[buff.key] then return end
            for _, state in pairs(statesByOwner) do
                if enabled and state.allowBuffs then
                    state.pendingOptions = state.pendingOptions or {}
                    state.pendingOptions[buff.key] = true
                elseif not enabled then
                    for id, effect in pairs(state.buffs) do
                        if effect.key == buff.key then state.buffs[id] = nil end
                    end
                end
            end
            settings[buff.key] = enabled
            queueRefresh()
        end
        options[#options + 1] = option
    end
    LibAddonMenu2:RegisterOptionControls(panel, options)
end

local function initialize()
    settings = ZO_SavedVars:NewAccountWide("LFGroupFramesSavedVariables", 1, nil, defaults)
    for _, name in ipairs(combatPetNames.en) do
        combatPetNameSet[zo_strformat("<<z:1>>", name)] = true
    end
    local language = GetCVar("language.2")
    if language ~= "en" then
        for _, name in ipairs(combatPetNames[language] or {}) do
            combatPetNameSet[zo_strformat("<<z:1>>", name)] = true
        end
    end
    for _, abilityId in ipairs(combatPetNameAbilities) do
        local name = GetAbilityName(abilityId, "player")
        if name and name ~= "" then combatPetNameSet[zo_strformat("<<z:1>>", name)] = true end
    end
    for _, option in ipairs(buffOptions) do
        for _, icon in pairs(option.effects) do
            if type(icon) == "number" and not buffIcons[icon] then
                local texture = GetAbilityIcon(icon)
                buffIcons[icon] = (texture and texture ~= "") and texture or "/esoui/art/icons/icon_missing.dds"
            end
        end
    end
    local function clampSetting(key, min, max)
        settings[key] = math.max(min, math.min(max, tonumber(settings[key]) or defaults[key]))
    end
    clampSetting("width", MIN_WIDTH, MAX_WIDTH)
    clampSetting("height", MIN_HEIGHT, MAX_HEIGHT)
    clampSetting("saturation", 0, MAX_SATURATION)
    clampSetting("trackOpacity", 0, MAX_OPACITY)
    clampSetting("fillOpacity", 0, MAX_OPACITY)
    settings.font = hud.ResolveFont(settings.font)
    if settings.showCompanions ~= "mine" and settings.showCompanions ~= "never" then
        settings.showCompanions = defaults.showCompanions
    end
    if settings.showShields ~= "thin" and settings.showShields ~= "full" then
        settings.showShields = defaults.showShields
    end

    hud.Initialize(settings.width, settings.height, queueRefresh)
    registerSettings()

    for _, event in ipairs({
        EVENT_GROUP_UPDATE, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT,
        EVENT_GROUP_MEMBER_CONNECTED_STATUS, EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_LEADER_UPDATE,
        EVENT_ACTIVE_COMPANION_STATE_CHANGED, EVENT_INTERFACE_SETTING_CHANGED, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,
    }) do
        EVENT_MANAGER:RegisterForEvent(ADDON, event, queueRefresh)
    end
    local function resyncEffects()
        statesByOwner = {}
        queueRefresh()
    end
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, resyncEffects)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_EFFECTS_FULL_UPDATE, resyncEffects)
    for _, event in ipairs({
        EVENT_UNIT_CREATED, EVENT_UNIT_DESTROYED, EVENT_UNIT_DEATH_STATE_CHANGED,
        EVENT_UNIT_CHARACTER_NAME_CHANGED,
    }) do
        EVENT_MANAGER:RegisterForEvent(ADDON, event, onUnitChanged)
    end
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_GROUP_SUPPORT_RANGE_UPDATE, onRangeChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_POWER_UPDATE, onHealthChanged)
    EVENT_MANAGER:AddFilterForEvent(ADDON, EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, HEALTH)
    for _, prefix in ipairs({ "group", "player", "companion" }) do
        local namespace = ADDON .. "Effects_" .. prefix
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_EFFECT_CHANGED, onEffectChanged)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, prefix)
    end
    for _, event in ipairs({
        EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED,
    }) do
        EVENT_MANAGER:RegisterForEvent(ADDON, event, onVisualChanged)
    end
    CALLBACK_MANAGER:RegisterCallback("OnUnitFrameAnchorsUpdated", queueRefresh)
    if PREFERRED_ROLES then
        PREFERRED_ROLES:RegisterCallback("LFGRoleChanged", queueRefresh)
    end
    queueRefresh()
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    initialize()
end)
