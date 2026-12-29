---@diagnostic disable: undefined-field, inject-field -- the ESO Control/ZO_* API stubs are too incomplete for field checking in UI code
-----------------------------------------------------------
-- Effects Renderer
-- Standalone renderer for effects stats tab
--
-- All functions receive a JournalRenderContext and operate
-- on the list without needing a class instance.
-----------------------------------------------------------

if not BattleScrollsEnvironment.enabled then
    return
end

local journal = BattleScrolls.journal
local utils = journal.utils
local tooltips = journal.tooltips
local EntryBuilder = journal.EntryBuilder
local FilterConstants = journal.FilterConstants
local ROW_CONTENT = journal.ROW_CONTENT
local SECTION_GAP = journal.SECTION_GAP
local Q3_INSET = journal.Q3_INSET

local EffectsRenderer = {}

-- Yield frequency for loops (yield every N iterations)
local YIELD_INTERVAL = 20

-- Special display name marker for self in effects filter
local SELF_DISPLAY_NAME = FilterConstants.SELF_DISPLAY_NAME

---Filters a sorted effects array by ability name against a search term
---@param sortedEffects { abilityId: number }[] Sorted array with abilityId field
---@param searchText string Search text from the header edit box
---@return { abilityId: number }[] filtered Filtered array (same reference if no filter)
local function filterBySearch(sortedEffects, searchText)
    if not searchText or searchText == "" then return sortedEffects end
    local lowerSearch = searchText:lower()
    local filtered = {}
    for _, entry in ipairs(sortedEffects) do
        if zo_plainstrfind(utils.getEffectDisplayName(entry.abilityId):lower(), lowerSearch) then
            filtered[#filtered + 1] = entry
        end
    end
    return filtered
end

-------------------------
-- Effects Display Helpers
-------------------------

local calculateUptime = tooltips.calculateUptime

---Formats the value of a row about one unit, the player or a single enemy: "85.3% uptime (40.1% yours)", or
---"45.0% avg ×2 (40.1% yours)" when several instances ran at once
---@param stats EffectStatsStorage
---@param durationMs number
---@return string
local function formatEffectValueBrief(stats, durationMs)
    local text = tooltips.formatInstanceUptime(stats, durationMs)
    if (stats.peakConcurrentInstances or 1) <= 1 then
        text = text .. " " .. GetString(BATTLESCROLLS_EFFECT_UPTIME)
    end
    if (stats.playerActiveTimeMs or 0) <= 0 then return text end
    return string.format("%s (%.1f%% %s)", text, calculateUptime(stats.playerActiveTimeMs, durationMs),
        GetString(BATTLESCROLLS_EFFECT_YOURS))
end

---Gets the favorites table from settings
---@return table<number, boolean>
local function getFavorites()
    local storage = BattleScrolls.storage
    return storage and storage.savedVariables and storage.savedVariables.settings and storage.savedVariables.settings.favoriteEffects or {}
end

---Sorts rows by favorites first, then uptime descending
---@param rows { abilityId: number, uptime: number }[]
local function sortRows(rows)
    local favorites = getFavorites()
    table.sort(rows, function(a, b)
        local aFav = favorites[a.abilityId] or false
        local bFav = favorites[b.abilityId] or false
        if aFav ~= bFav then return aFav end
        if a.uptime ~= b.uptime then return a.uptime > b.uptime end
        return a.abilityId < b.abilityId
    end)
end

---Adds one effect row. The tooltip text is built when the row is selected, since a fight has far
---more rows than anybody looks at.
---@param list any The parametric list
---@param abilityId number
---@param valueText string
---@param headerText string|nil Section header, on the first row of a section
---@param buildTooltipLines fun(): string[]
local function addEffectRow(list, abilityId, valueText, headerText, buildTooltipLines)
    local abilityName = utils.getEffectDisplayName(abilityId)
    EntryBuilder.addEntry(list, {
        label = abilityName,
        sublabel = valueText,
        icon = utils.getAbilityIcon(abilityId),
        frame = true,
        header = headerText,
        tooltip = {
            type = "text",
            title = abilityName,
            buildText = function()
                local lines = buildTooltipLines()
                table.insert(lines, "")
                utils.appendAbilityIdLine(lines, abilityId)
                return table.concat(lines, "\n")
            end,
        },
        isFavorite = getFavorites()[abilityId] or false,
        onFavoriteToggle = function()
            local favs = BattleScrolls.storage.savedVariables.settings.favoriteEffects
            if favs[abilityId] then
                favs[abilityId] = nil
            else
                favs[abilityId] = true
            end
        end,
    })
end

---Displays a list of effect entries with consistent formatting (async with yields)
---@param list any The parametric list
---@param sortedEffects table[] Array of {abilityId, stats, ...}
---@param durationMs number Duration for uptime/tooltip calculations
---@param headerText string Header for the section
---@param formatValueFn function(stats, durationMs): string
---@return Effect
local function displayEffectEntriesAsync(list, sortedEffects, durationMs, headerText, formatValueFn)
    return LibEffect.Async(function()
        for i, entry in ipairs(sortedEffects) do
            addEffectRow(list, entry.abilityId, formatValueFn(entry.stats, durationMs), i == 1 and headerText or nil, function()
                return tooltips.buildEffectTooltipLines(entry.stats, durationMs)
            end)

            if i % YIELD_INTERVAL == 0 then
                LibEffect.Yield():Await()
            end
        end
    end)
end

---Separates effects into buffs and debuffs, sorted by uptime descending (async with yields)
---@param effects table<number, EffectStatsStorage>
---@param durationMs number Reference duration for uptime calculation
---@return Effect<{ buffs: table[], debuffs: table[] }>
local function separateBuffsAndDebuffsAsync(effects, durationMs)
    return LibEffect.Async(function()
        local buffs = {}
        local debuffs = {}
        local count = 0
        for abilityId, stats in pairs(effects) do
            local uptime = durationMs > 0 and (stats.totalActiveTimeMs / durationMs * 100) or 0
            if stats.effectType == BUFF_EFFECT_TYPE_BUFF then
                table.insert(buffs, { abilityId = abilityId, stats = stats, uptime = uptime })
            else
                table.insert(debuffs, { abilityId = abilityId, stats = stats, uptime = uptime })
            end
            count = count + 1
            if count % YIELD_INTERVAL == 0 then
                LibEffect.Yield():Await()
            end
        end
        sortRows(buffs)
        sortRows(debuffs)
        return { buffs = buffs, debuffs = debuffs }
    end)
end

-------------------------
-- Averages over several units (Enemy Effects and Group Effects)
-------------------------

-- FIXME: Move the effect aggregation and uptime/contribution metrics
-- into Arithmancer, preserving alive-time weighting and concurrent-instance handling.

---One enemy or group member whose effects enter the averages
---@class EffectUnit
---@field key string Key in the encounter's tables (SELF_DISPLAY_NAME for the player)
---@field name string Display name
---@field effects table<number, EffectStatsStorage>
---@field aliveTimeMs number

---@class EffectAggregation
---@field totalActiveTimeMs number Sum of active time across the units
---@field totalAliveTimeMs number Sum of alive time across the units
---@field totalEffectiveAliveTimeMs number Sum of alive time × peak instances, the base of the average uptime
---@field timeAtMaxStacksMs number Sum of time at max stacks
---@field applications number Total applications
---@field maxStacks number Maximum stacks observed
---@field unitCount number Number of units that had this effect
---@field playerActiveTimeMs number Player's contribution to active time
---@field playerTimeAtMaxStacksMs number Player's contribution to max stacks time
---@field playerApplications number Player's applications

---What differs between the Enemy Effects and Group Effects rows
---@class AggregatedEffectsView
---@field countString number String id of the unit count in a row
---@field playerTimeField string EffectAggregation field the player's own times are measured against
---@field tooltipLabels AggregatedEffectLabels
---@field formatUnitLine fun(unit: EffectUnit, stats: EffectStatsStorage): string Tooltip line of one unit

---The player's own effect on an enemy is one timeline however many copies other players keep up, so it
---is measured against plain alive time, like in the row of a single enemy.
---@type AggregatedEffectsView
local ENEMY_VIEW = {
    countString = BATTLESCROLLS_EFFECT_ENEMIES,
    playerTimeField = "totalAliveTimeMs",
    tooltipLabels = {
        avgUptime = BATTLESCROLLS_TOOLTIP_AVG_UPTIME_PER_ENEMY,
        unitsAffected = BATTLESCROLLS_TOOLTIP_ENEMIES_AFFECTED,
        perUnit = BATTLESCROLLS_TOOLTIP_PER_ENEMY,
    },
    formatUnitLine = function(unit, stats)
        return tooltips.formatEnemyEffectLine(unit.name, stats, unit.aliveTimeMs)
    end,
}

---@type AggregatedEffectsView
local GROUP_VIEW = {
    countString = BATTLESCROLLS_EFFECT_MEMBERS,
    playerTimeField = "totalEffectiveAliveTimeMs",
    tooltipLabels = {
        avgUptime = BATTLESCROLLS_TOOLTIP_AVG_UPTIME_PER_MEMBER,
        unitsAffected = BATTLESCROLLS_TOOLTIP_MEMBERS_AFFECTED,
        perUnit = BATTLESCROLLS_TOOLTIP_PER_MEMBER,
    },
    formatUnitLine = function(unit, stats)
        return string.format("%s: %.1f%%", unit.name, tooltips.calculateInstanceUptime(stats, unit.aliveTimeMs))
    end,
}

---Alive time of an enemy or group member, the fight duration when none was recorded
---@param encounter DecodedEncounter
---@param key string
---@return number
local function getAliveTimeMs(encounter, key)
    return encounter.unitAliveTimeMs and encounter.unitAliveTimeMs[key] or encounter.durationMs
end

---Display name of an enemy. Several keys can share one: a boss tag that was reused, adds of one kind.
---@param encounter DecodedEncounter
---@param key string Key in effectsOnBosses
---@return string
function EffectsRenderer.getEnemyName(encounter, key)
    local rawName = encounter.bossNames and encounter.bossNames[key] or GetString(BATTLESCROLLS_UNKNOWN_BOSS)
    return zo_strformat(SI_UNIT_NAME, rawName)
end

---Enemies with recorded effects that pass the filter
---@param encounter DecodedEncounter
---@param bossFilter table<string, boolean>|nil nil for the default: the bosses if there are any
---@return EffectUnit[]
local function collectEnemies(encounter, bossFilter)
    bossFilter = bossFilter or utils.getDefaultEffectTargets(encounter)
    local units = {}
    for key, effects in pairs(encounter.effectsOnBosses or {}) do
        if (not bossFilter or bossFilter[key]) and not ZO_IsTableEmpty(effects) then
            units[#units + 1] = {
                key = key,
                name = EffectsRenderer.getEnemyName(encounter, key),
                effects = effects,
                aliveTimeMs = getAliveTimeMs(encounter, key),
            }
        end
    end
    return units
end

---Group members that pass the filter, the player included
---@param encounter DecodedEncounter
---@param groupFilter table<string, boolean>|nil
---@return EffectUnit[]
local function collectGroupMembers(encounter, groupFilter)
    local units = {}
    if encounter.effectsOnPlayer and (not groupFilter or groupFilter[SELF_DISPLAY_NAME]) then
        units[1] = {
            key = SELF_DISPLAY_NAME,
            name = tooltips.formatMemberName(SELF_DISPLAY_NAME, true),
            effects = encounter.effectsOnPlayer,
            aliveTimeMs = encounter.playerAliveTimeMs or encounter.durationMs,
        }
    end
    for displayName, effects in pairs(encounter.effectsOnGroup or {}) do
        if not groupFilter or groupFilter[displayName] then
            units[#units + 1] = {
                key = displayName,
                name = tooltips.formatMemberName(displayName, false),
                effects = effects,
                aliveTimeMs = getAliveTimeMs(encounter, displayName),
            }
        end
    end
    return units
end

---Whether the fight has debuffs recorded for any group member besides the player
---@param encounter DecodedEncounter
---@return boolean
local function hasGroupDebuffs(encounter)
    for _, effects in pairs(encounter.effectsOnGroup or {}) do
        for _, stats in pairs(effects) do
            if stats.effectType == BUFF_EFFECT_TYPE_DEBUFF then return true end
        end
    end
    return false
end

---Adds up the buffs or the debuffs of several units, keyed by abilityId. A unit that never had an
---effect stays out of that effect's average; unitCount says how many had it.
---@param units EffectUnit[]
---@param effectType number BUFF_EFFECT_TYPE_BUFF or BUFF_EFFECT_TYPE_DEBUFF
---@return table<number, EffectAggregation>
local function aggregateEffects(units, effectType)
    local aggregatedByAbility = {}
    for _, unit in ipairs(units) do
        for abilityId, stats in pairs(unit.effects) do
            if stats.effectType == effectType then
                local agg = aggregatedByAbility[abilityId]
                if not agg then
                    agg = {
                        totalActiveTimeMs = 0,
                        totalAliveTimeMs = 0,
                        totalEffectiveAliveTimeMs = 0,
                        timeAtMaxStacksMs = 0,
                        applications = 0,
                        maxStacks = 0,
                        unitCount = 0,
                        playerActiveTimeMs = 0,
                        playerTimeAtMaxStacksMs = 0,
                        playerApplications = 0,
                    }
                    aggregatedByAbility[abilityId] = agg
                end
                agg.totalActiveTimeMs = agg.totalActiveTimeMs + stats.totalActiveTimeMs
                agg.totalAliveTimeMs = agg.totalAliveTimeMs + unit.aliveTimeMs
                agg.totalEffectiveAliveTimeMs = agg.totalEffectiveAliveTimeMs
                    + unit.aliveTimeMs * (stats.peakConcurrentInstances or 1)
                agg.timeAtMaxStacksMs = agg.timeAtMaxStacksMs + (stats.timeAtMaxStacksMs or 0)
                agg.applications = agg.applications + (stats.applications or 0)
                agg.maxStacks = math.max(agg.maxStacks, stats.maxStacks or 1)
                agg.unitCount = agg.unitCount + 1
                agg.playerActiveTimeMs = agg.playerActiveTimeMs + (stats.playerActiveTimeMs or 0)
                agg.playerTimeAtMaxStacksMs = agg.playerTimeAtMaxStacksMs + (stats.playerTimeAtMaxStacksMs or 0)
                agg.playerApplications = agg.playerApplications + (stats.playerApplications or 0)
            end
        end
    end
    return aggregatedByAbility
end

---Average uptime in percent: units weigh by their alive time, and an effect that ran in several
---instances at once is averaged per instance
---@param agg EffectAggregation
---@return number
local function computeAverageUptime(agg)
    return calculateUptime(agg.totalActiveTimeMs, agg.totalEffectiveAliveTimeMs)
end

---Formats the value of an averaged row: "85.3% avg (40.1% yours, 2 enemies)"
---@param agg EffectAggregation
---@param view AggregatedEffectsView
---@return string
local function formatAggregatedValue(agg, view)
    local notes = {}
    local playerUptimePercent = calculateUptime(agg.playerActiveTimeMs, agg[view.playerTimeField])
    if playerUptimePercent > 0 then
        notes[1] = zo_strformat(GetString(BATTLESCROLLS_EFFECT_YOURS_PERCENT), string.format("%.1f", playerUptimePercent))
    end
    notes[#notes + 1] = zo_strformat(GetString(view.countString), agg.unitCount)
    return string.format("%.1f%% %s (%s)", computeAverageUptime(agg), GetString(BATTLESCROLLS_EFFECT_AVG), table.concat(notes, ", "))
end

---Builds the tooltip lines of the units behind an averaged row, highest uptime first
---@param units EffectUnit[]
---@param abilityId number
---@param effectType number
---@param formatUnitLine fun(unit: EffectUnit, stats: EffectStatsStorage): string
---@return string[]
local function buildUnitLines(units, abilityId, effectType, formatUnitLine)
    local affected = {}
    for _, unit in ipairs(units) do
        local stats = unit.effects[abilityId]
        if stats and stats.effectType == effectType then
            affected[#affected + 1] = {
                unit = unit,
                stats = stats,
                uptime = tooltips.calculateInstanceUptime(stats, unit.aliveTimeMs),
            }
        end
    end
    table.sort(affected, function(a, b)
        if a.uptime ~= b.uptime then return a.uptime > b.uptime end
        return a.unit.key < b.unit.key
    end)
    local lines = {}
    for i, entry in ipairs(affected) do
        lines[i] = formatUnitLine(entry.unit, entry.stats)
    end
    return lines
end

---Renders one section of averaged rows, or nothing when the units have no such effects (async with yields)
---@param ctx JournalRenderContext
---@param units EffectUnit[]
---@param effectType number BUFF_EFFECT_TYPE_BUFF or BUFF_EFFECT_TYPE_DEBUFF
---@param headerText string
---@param view AggregatedEffectsView
---@return Effect
local function displayAggregatedEffectsAsync(ctx, units, effectType, headerText, view)
    return LibEffect.Async(function()
        local rows = {}
        for abilityId, agg in pairs(aggregateEffects(units, effectType)) do
            rows[#rows + 1] = { abilityId = abilityId, agg = agg, uptime = computeAverageUptime(agg) }
        end
        LibEffect.Yield():Await()

        sortRows(rows)
        rows = filterBySearch(rows, ctx.searchText)
        for i, row in ipairs(rows) do
            local agg = row.agg
            addEffectRow(ctx.list, row.abilityId, formatAggregatedValue(agg, view), i == 1 and headerText or nil, function()
                return tooltips.buildAggregatedEffectTooltipLines(agg, agg[view.playerTimeField], view.tooltipLabels,
                    buildUnitLines(units, row.abilityId, effectType, view.formatUnitLine))
            end)

            if i % YIELD_INTERVAL == 0 then
                LibEffect.Yield():Await()
            end
        end
    end)
end

-------------------------
-- Public API
-------------------------

---Renders the Effects Player sub-view (buffs + debuffs on player)
---@param ctx JournalRenderContext
---@return Effect
function EffectsRenderer.renderEffectsPlayer(ctx)
    return LibEffect.Async(function()
        local list = ctx.list
        local encounter = ctx.encounter
        local durationMs = encounter.durationMs
        local playerAliveTimeMs = encounter.playerAliveTimeMs or durationMs

        if encounter.effectsOnPlayer and not ZO_IsTableEmpty(encounter.effectsOnPlayer) then
            local result = separateBuffsAndDebuffsAsync(encounter.effectsOnPlayer, playerAliveTimeMs):Await()
            result.buffs = filterBySearch(result.buffs, ctx.searchText)
            result.debuffs = filterBySearch(result.debuffs, ctx.searchText)

            if #result.buffs > 0 then
                displayEffectEntriesAsync(list, result.buffs, playerAliveTimeMs, GetString(BATTLESCROLLS_HEADER_YOUR_BUFFS), formatEffectValueBrief):Await()
            end

            if #result.debuffs > 0 then
                displayEffectEntriesAsync(list, result.debuffs, playerAliveTimeMs, GetString(BATTLESCROLLS_HEADER_DEBUFFS_ON_YOU), formatEffectValueBrief):Await()
            end
        end
    end)
end

---Renders the Effects Boss sub-view (debuffs and buffs on enemies). A single enemy, in the fight or
---in the filter, gets its own numbers; several are averaged.
---@param ctx JournalRenderContext
---@return Effect
function EffectsRenderer.renderEffectsBoss(ctx)
    return LibEffect.Async(function()
        local enemies = collectEnemies(ctx.encounter, ctx.filters.bossFilter)

        if #enemies == 1 then
            local enemy = enemies[1]
            local result = separateBuffsAndDebuffsAsync(enemy.effects, enemy.aliveTimeMs):Await()
            displayEffectEntriesAsync(ctx.list, filterBySearch(result.debuffs, ctx.searchText), enemy.aliveTimeMs,
                zo_strformat(GetString(BATTLESCROLLS_HEADER_DEBUFFS_ON), enemy.name), formatEffectValueBrief):Await()
            displayEffectEntriesAsync(ctx.list, filterBySearch(result.buffs, ctx.searchText), enemy.aliveTimeMs,
                zo_strformat(GetString(BATTLESCROLLS_HEADER_BUFFS_ON), enemy.name), formatEffectValueBrief):Await()
            return
        end

        displayAggregatedEffectsAsync(ctx, enemies, BUFF_EFFECT_TYPE_DEBUFF,
            GetString(BATTLESCROLLS_HEADER_DEBUFFS_ON_ENEMIES), ENEMY_VIEW):Await()
        displayAggregatedEffectsAsync(ctx, enemies, BUFF_EFFECT_TYPE_BUFF,
            GetString(BATTLESCROLLS_HEADER_BUFFS_ON_ENEMIES), ENEMY_VIEW):Await()
    end)
end

---Renders the Effects Group sub-view (buffs and debuffs on group members, includes self)
---@param ctx JournalRenderContext
---@return Effect
function EffectsRenderer.renderEffectsGroup(ctx)
    return LibEffect.Async(function()
        local members = collectGroupMembers(ctx.encounter, ctx.filters.groupFilter)
        displayAggregatedEffectsAsync(ctx, members, BUFF_EFFECT_TYPE_BUFF,
            GetString(BATTLESCROLLS_HEADER_BUFFS_ON_GROUP), GROUP_VIEW):Await()

        -- Fights recorded without group debuffs still have the player's own, which are in Your Effects
        if hasGroupDebuffs(ctx.encounter) then
            displayAggregatedEffectsAsync(ctx, members, BUFF_EFFECT_TYPE_DEBUFF,
                GetString(BATTLESCROLLS_HEADER_DEBUFFS_ON_GROUP), GROUP_VIEW):Await()
        end
    end)
end

-------------------------
-- Overview Panel Refresh Function
-------------------------

-- Uptime thresholds for progressive fallback
local UPTIME_THRESHOLD_GAPS = 95     -- First pass: show effects with gaps (< 95%)
local UPTIME_THRESHOLD_IMPERFECT = 100 -- Second pass: show non-perfect effects (< 100%)

---Builds a PanelSpec for the Effects tab overview panel
---Q2: Player buffs (< 95% uptime)
---Q3: Group buffs (sorted by uptime x members)
---Q4: Boss debuffs (combined across all bosses)
---@param ctx { arithmancer: table, encounter: table, durationS: number, unitNames: table, filters: table }
---@return PanelSpec
function EffectsRenderer.buildEffectsPanelSpec(ctx)
    return {
        layout = "three-column",
        build = function(q2, q3, q4)
            local encounter = ctx.encounter
            local durationS = ctx.durationS
            local durationMs = encounter.durationMs or (durationS * 1000)
            local filters = ctx.filters or {}
            local groupFilter = filters.groupFilter

            if durationMs <= 0 then
                return
            end

            -- Player alive time (stored separately from unit alive times)
            local playerAliveTimeMs = encounter.playerAliveTimeMs or durationMs

            ---Collect effects with progressive filtering:
            ---1. First try: effects with uptime < 95% (showing gaps)
            ---2. Second try: effects with uptime < 100% (anything not perfect)
            ---3. Fallback: all effects (when all are at 100%)
            ---@param effectsTable table|nil Effects data
            ---@param effectType number|nil Filter by effect type (BUFF_EFFECT_TYPE_BUFF, etc)
            ---@param referenceDurationMs number Duration for uptime calculation
            ---@return table[] effects Sorted effects array (descending by uptime)
            local function collectEffectsWithFallback(effectsTable, effectType, referenceDurationMs)
                if not effectsTable or ZO_IsTableEmpty(effectsTable) then
                    return {}
                end

                local favorites = getFavorites()

                -- First pass: collect all effects of the specified type with their uptimes
                local allEffects = {}
                for abilityId, stats in pairs(effectsTable) do
                    if stats.effectType == effectType or effectType == nil then
                        local peakInstances = stats.peakConcurrentInstances or 1
                        local effectiveDurationMs = referenceDurationMs * peakInstances
                        local uptime = effectiveDurationMs > 0 and (stats.totalActiveTimeMs / effectiveDurationMs) * 100 or 0
                        local entry = {
                            abilityId = abilityId,
                            uptime = uptime,
                            stats = stats,
                            isFavorite = favorites[abilityId] or false,
                        }
                        table.insert(allEffects, entry)
                    end
                end

                if #allEffects == 0 then
                    return {}
                end

                -- Sort by favorites first, then uptime descending
                table.sort(allEffects, function(a, b)
                    if a.isFavorite ~= b.isFavorite then return a.isFavorite end
                    if a.uptime ~= b.uptime then return a.uptime > b.uptime end
                    return a.abilityId < b.abilityId
                end)

                -- Try progressive thresholds, but always include favorites regardless of threshold
                local gapEffects = {}     -- < 95%
                local imperfectEffects = {} -- < 100%

                for _, effect in ipairs(allEffects) do
                    if effect.isFavorite or effect.uptime < UPTIME_THRESHOLD_IMPERFECT then
                        table.insert(imperfectEffects, effect)
                    end
                    if effect.isFavorite or effect.uptime < UPTIME_THRESHOLD_GAPS then
                        table.insert(gapEffects, effect)
                    end
                end

                -- Return based on what we found (prefer showing gaps, then imperfect, then all)
                -- If only favorites matched a threshold, still use that result
                if #gapEffects > 0 then
                    return gapEffects
                end
                if #imperfectEffects > 0 then
                    return imperfectEffects
                end
                return allEffects
            end

            -- Q2: Player buffs (with icons, no bar for narrow space)
            local playerBuffs = collectEffectsWithFallback(
                encounter.effectsOnPlayer, BUFF_EFFECT_TYPE_BUFF, playerAliveTimeMs)
            local maxQ2Effects = q2:maxItems(ROW_CONTENT.EFFECT_ROW, 10)

            if #playerBuffs > 0 then
                local effectRows = {}
                for i = 1, math.min(maxQ2Effects, #playerBuffs) do
                    local effect = playerBuffs[i]
                    local stats = effect.stats
                    local effectStats = {
                        applications = stats.applications,
                        maxStacks = stats.maxStacks,
                        peakInstances = stats.peakConcurrentInstances,
                    }
                    effectRows[#effectRows + 1] = q2:EffectRow(effect.abilityId, effect.uptime, effectStats, effect.isFavorite)
                end
                local q2Section = q2:Section(GetString(BATTLESCROLLS_OVERVIEW_KEY_BUFFS), unpack(effectRows))
                q2:mount(SECTION_GAP, 0, q2Section)
            else
                -- No player buff effects recorded at all
                local noEffectsRow = q2:StatRow(GetString(BATTLESCROLLS_OVERVIEW_NO_EFFECTS), "")
                local q2Section = q2:Section(GetString(BATTLESCROLLS_OVERVIEW_KEY_BUFFS), noEffectsRow)
                q2:mount(SECTION_GAP, 0, q2Section)
            end

            LibEffect.YieldWithGC():Await()

            -- Detect if only self is selected (solo mode) - skip group buffs to avoid duplication with Q2
            local hasGroupEffects = encounter.effectsOnGroup and not ZO_IsTableEmpty(encounter.effectsOnGroup)
            local hasPlayerEffects = encounter.effectsOnPlayer and not ZO_IsTableEmpty(encounter.effectsOnPlayer)
            local includeSelf = hasPlayerEffects and (not groupFilter or groupFilter[SELF_DISPLAY_NAME] == true)

            local onlySelfInGroup = includeSelf
            if onlySelfInGroup and hasGroupEffects then
                for displayName in pairs(encounter.effectsOnGroup) do
                    if not groupFilter or groupFilter[displayName] == true then
                        onlySelfInGroup = false
                        break
                    end
                end
            end

            ---Collect aggregated effects with progressive filtering (for group/boss data)
            ---@param aggregatedData table<number, table> Aggregated effect data keyed by abilityId
            ---@param buildEntry function(abilityId, agg, avgUptime): table Function to build result entry
            ---@return table[] effects Sorted effects array
            local function collectAggregatedWithFallback(aggregatedData, buildEntry)
                if not aggregatedData or ZO_IsTableEmpty(aggregatedData) then
                    return {}
                end

                local favorites = getFavorites()
                local allEffects = {}
                for abilityId, agg in pairs(aggregatedData) do
                    local avgUptime = computeAverageUptime(agg)
                    local entry = buildEntry(abilityId, agg, avgUptime)
                    entry.isFavorite = favorites[abilityId] or false
                    table.insert(allEffects, entry)
                end

                if #allEffects == 0 then
                    return {}
                end

                -- Sort by favorites first, then score (if present) descending, otherwise avgUptime descending
                table.sort(allEffects, function(a, b)
                    if a.isFavorite ~= b.isFavorite then return a.isFavorite end
                    if a.score and b.score and a.score ~= b.score then
                        return a.score > b.score
                    end
                    if a.avgUptime ~= b.avgUptime then return a.avgUptime > b.avgUptime end
                    return a.abilityId < b.abilityId
                end)

                -- Try progressive thresholds, but always include favorites regardless of threshold
                local gapEffects = {}     -- < 95%
                local imperfectEffects = {} -- < 100%

                for _, effect in ipairs(allEffects) do
                    if effect.isFavorite or effect.avgUptime < UPTIME_THRESHOLD_IMPERFECT then
                        table.insert(imperfectEffects, effect)
                    end
                    if effect.isFavorite or effect.avgUptime < UPTIME_THRESHOLD_GAPS then
                        table.insert(gapEffects, effect)
                    end
                end

                -- Return based on what we found (prefer showing gaps, then imperfect, then all)
                if #gapEffects > 0 then
                    return gapEffects
                end
                if #imperfectEffects > 0 then
                    return imperfectEffects
                end
                return allEffects
            end

            -- Compute group buffs using shared helper (skip if solo mode)
            local groupScores = {}
            if not onlySelfInGroup then
                local groupAggregated = aggregateEffects(
                    collectGroupMembers(encounter, groupFilter), BUFF_EFFECT_TYPE_BUFF)

                groupScores = collectAggregatedWithFallback(
                    groupAggregated,
                    function(abilityId, agg, avgUptime)
                        return {
                            abilityId = abilityId,
                            score = avgUptime * agg.unitCount, -- for sorting
                            avgUptime = avgUptime,
                            memberCount = agg.unitCount,
                            applications = agg.applications,
                            maxStacks = agg.maxStacks,
                        }
                    end
                )
            end

            LibEffect.YieldWithGC():Await()

            -- Compute boss debuffs using shared helper
            local bossAggregated = aggregateEffects(
                collectEnemies(encounter, filters.bossFilter), BUFF_EFFECT_TYPE_DEBUFF)

            local bossDebuffs = collectAggregatedWithFallback(
                bossAggregated,
                function(abilityId, agg, avgUptime)
                    return {
                        abilityId = abilityId,
                        avgUptime = avgUptime,
                        bossCount = agg.unitCount,
                        applications = agg.applications,
                        playerPercent = calculateUptime(agg.playerActiveTimeMs, agg.totalActiveTimeMs),
                        maxStacks = agg.maxStacks,
                    }
                end
            )

            -- Q3: Group buffs OR boss debuffs (if no group buffs)
            local maxQ3Effects = q3:maxItems(ROW_CONTENT.EFFECT_BAR, 10)

            if #groupScores > 0 then
                -- Show group buffs in Q3
                local bars = {}
                for i = 1, math.min(maxQ3Effects, #groupScores) do
                    local effect = groupScores[i]
                    local effectStats = {
                        suffix = string.format("(%d)", effect.memberCount),
                        applications = effect.applications,
                        maxStacks = effect.maxStacks,
                    }
                    bars[#bars + 1] = q3:EffectBar(effect.abilityId, effect.avgUptime, effectStats, effect.isFavorite)
                end
                local q3Section = q3:Section(GetString(BATTLESCROLLS_OVERVIEW_GROUP_BUFFS), unpack(bars))
                q3:mount(SECTION_GAP, Q3_INSET, q3Section)
            elseif #bossDebuffs > 0 then
                -- No group buffs - show boss debuffs in Q3 (wider space, with bar)
                local bars = {}
                for i = 1, math.min(maxQ3Effects, #bossDebuffs) do
                    local effect = bossDebuffs[i]
                    local effectStats = {
                        applications = effect.applications,
                        playerPercent = effect.playerPercent,
                        maxStacks = effect.maxStacks,
                    }
                    if effect.bossCount > 1 then
                        effectStats.suffix = string.format("(%d)", effect.bossCount)
                    end
                    bars[#bars + 1] = q3:EffectBar(effect.abilityId, effect.avgUptime, effectStats, effect.isFavorite)
                end
                local q3Section = q3:Section(GetString(BATTLESCROLLS_OVERVIEW_BOSS_DEBUFFS), unpack(bars))
                q3:mount(SECTION_GAP, Q3_INSET, q3Section)
            end

            LibEffect.YieldWithGC():Await()

            -- Q4: Boss debuffs (only if group buffs shown in Q3, otherwise already in Q3)
            if #groupScores > 0 and #bossDebuffs > 0 then
                local maxQ4Effects = q4:maxItems(ROW_CONTENT.EFFECT_ROW, 10)

                local rows = {}
                for i = 1, math.min(maxQ4Effects, #bossDebuffs) do
                    local effect = bossDebuffs[i]
                    local effectStats = {
                        applications = effect.applications,
                        playerPercent = effect.playerPercent,
                        maxStacks = effect.maxStacks,
                    }
                    if effect.bossCount > 1 then
                        effectStats.suffix = string.format("(%d)", effect.bossCount)
                    end
                    rows[#rows + 1] = q4:EffectRow(effect.abilityId, effect.avgUptime, effectStats, effect.isFavorite)
                end
                local q4Section = q4:Section(GetString(BATTLESCROLLS_OVERVIEW_BOSS_DEBUFFS), unpack(rows))
                q4:mount(SECTION_GAP, Q3_INSET, q4Section)
            end
        end,
    }
end

-- Export to namespace
journal.renderers.effects = EffectsRenderer
