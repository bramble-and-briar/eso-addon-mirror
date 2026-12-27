CombatCueDiagnostics = {}
local D = CombatCueDiagnostics
local coverageGear, coveragePassives, coverageEnglish, cachedCoverage
function D.BuildCoverage(gear, passives, english)
    if gear == coverageGear and passives == coveragePassives and english == coverageEnglish then return cachedCoverage end
    local result = { missing = #(gear.missing or {}), unknownSetBonuses = 0, unclassifiedPassives = 0,
        unmodeledEnchants = 0, poisons = 0, modeledPoisons = 0, inactivePoisons = 0, poisonDetails = {}, sets = {} }
    local unknown = {}
    for bar, data in pairs(gear.bars or {}) do
        for id, set in pairs(data.sets or {}) do
            local row = { id = id, name = set.name or tostring(id), bar = bar, count = set.total, bonuses = {} }
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active then
                    local status = CombatCueBonuses.BonusStatus(set, bonus, english)
                    row.bonuses[#row.bonuses + 1] = { required = bonus.required, status = status }
                    if status == "unknown" then
                        local key = tostring(id) .. ":" .. tostring(bonus.required) .. ":" .. tostring(bonus.perfected)
                        if not unknown[key] then
                            unknown[key], result.unknownSetBonuses = true, result.unknownSetBonuses + 1
                        end
                    end
                end
            end
            table.sort(row.bonuses, function(a, b) return a.required < b.required end)
            result.sets[#result.sets + 1] = row
        end
    end
    table.sort(result.sets, function(a, b)
        if a.bar ~= b.bar then return a.bar < b.bar end
        return a.id < b.id
    end)
    for _, passive in ipairs(passives.purchased or {}) do
        if passive.active and not passive.modeled then result.unclassifiedPassives = result.unclassifiedPassives + 1 end
    end
    local glyphs = CombatCueEnchants.Procs(gear, english, 0)
    for _, item in ipairs(gear.items or {}) do
        if item.poison and item.poison.present then
            local poison, status, reason = item.poison, nil, nil
            local effects = english and CombatCueEnchants.PoisonEffects(poison.description)
            if CombatCueEquipment.Suppressed(poison.suppression) then status = "suppressed"
            elseif poison.count and poison.count <= 0 then status = "empty"
            elseif poison.traitsIncomplete then status, reason = "unmodeled", "trait read failed"
            elseif not english then status, reason = "unmodeled", "unsupported tooltip language"
            elseif not poison.description or poison.description == "" then status, reason = "unmodeled", "description unavailable"
            elseif not effects then status, reason = "unmodeled", "unsupported description"
            else status = "estimated" end
            for _, effect in ipairs(effects or {}) do
                if effect.unscoredTargetMovement and status == "estimated" then reason = "target slow unscored" end
            end
            if status == "estimated" then
                result.modeledPoisons = result.modeledPoisons + 1
            elseif status == "unmodeled" then result.poisons = result.poisons + 1
            else result.inactivePoisons = result.inactivePoisons + 1 end
            result.poisonDetails[#result.poisonDetails + 1] = { slot = item.slotName or tostring(item.slot or "unknown"),
                name = poison.name or "Poison", status = status, reason = reason }
        end
        if item.bar and item.enchantDescription and item.enchantDescription ~= ""
            and not glyphs["enchant:" .. item.slotName] then result.unmodeledEnchants = result.unmodeledEnchants + 1 end
    end
    coverageGear, coveragePassives, coverageEnglish, cachedCoverage = gear, passives, english, result
    return result
end
function D.GearCoverageLines(coverage)
    local lines = {}
    for _, set in ipairs(coverage.sets) do
        local bonuses = {}
        for _, bonus in ipairs(set.bonuses) do
            bonuses[#bonuses + 1] = tostring(bonus.required) .. "pc " .. bonus.status
        end
        lines[#lines + 1] = "Bar " .. tostring(set.bar) .. " · " .. set.name .. " · " .. tostring(set.count)
            .. " pieces · " .. (#bonuses > 0 and table.concat(bonuses, ", ") or "no active bonuses")
    end
    for _, poison in ipairs(coverage.poisonDetails or {}) do
        lines[#lines + 1] = poison.slot .. " · " .. poison.name .. " · " .. poison.status
            .. (poison.reason and (" · " .. poison.reason) or "")
    end
    if #lines == 0 then lines[1] = "No equipped set information available." end
    return lines
end
function D.CompareHorizons(results)
    local first, sensitive, limited = nil, false, false
    for _, row in ipairs(results or {}) do
        local result = row.result
        if result then
            if result.first then
                if first and first ~= result.first then sensitive = true end
                first = first or result.first
            end
            limited = limited or result.truncated or not result.first
        else limited = true end
    end
    return sensitive, limited
end
-- Compare scores only within the same horizon. Scores from different windows
-- have different scales and cannot be subtracted directly.
function D.HorizonEvidence(results, fraction)
    fraction = math.max(0, math.min(0.1, fraction or 0.015))
    local report = { rows = {}, sensitive = false, meaningful = false, limited = false }
    local winners, seen = {}, {}
    for i = 1, math.min(8, #(results or {})) do
        local result = results[i].result
        if result and result.first then
            if not seen[result.first] then winners[#winners + 1], seen[result.first] = result.first, true end
        end
        if not result or not result.first or result.truncated then report.limited = true end
    end
    report.sensitive = #winners > 1
    for i = 1, math.min(8, #(results or {})) do
        local entry, row = results[i], { rivals = {} }
        local result = entry.result
        row.horizon, row.first = entry.horizon, result and result.first
        report.rows[#report.rows + 1] = row
        local chosen = result and result.alternatives and result.alternatives[row.first]
        local score = chosen and chosen.score or (result and result.score)
        local function finite(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end
        if not row.first or not finite(score) then report.limited = true
        else
            for _, rival in ipairs(winners) do
                if rival ~= row.first then
                    local alternative = result.alternatives and result.alternatives[rival]
                    if alternative and finite(alternative.score) then
                        local gap = score - alternative.score
                        local relative = gap / math.max(1, math.abs(score), math.abs(alternative.score))
                        local significant = relative > fraction and gap > 0
                        row.rivals[#row.rivals + 1] = { first = rival, gap = gap, relative = relative, meaningful = significant }
                        report.meaningful = report.meaningful or significant
                    else report.limited = true end
                end
            end
        end
    end
    if #report.rows < 2 then report.limited = true end
    return report
end
-- Urgency transitions should trigger a fresh forecast at the next update.
function D.HealthUrgency(previous, health, groupHealth)
    local urgent = health < 35 or groupHealth < 35
    return urgent, previous ~= nil and previous ~= urgent
end
-- A held highlight is comparable only within the same observed context.
function D.StabilityContext(fingerprint, targetId, bar, profile, health, groupHealth, canSwap, hostile)
    if not fingerprint or (hostile and not targetId) then return nil end
    local function band(value) return math.floor(math.max(0, math.min(100, value or 100)) / 10) end
    return table.concat({ fingerprint, tostring(targetId or "none"), tostring(bar), tostring(profile),
        tostring(band(health)), tostring(band(groupHealth)), tostring(canSwap == true) }, "/")
end
function D.Stabilize(result, previous, fraction, context)
    if not result or not previous or previous == result.first then return result end
    fraction = fraction or 0.015
    if fraction <= 0 then return result end
    if context and (context.urgent or not context.previousKey or not context.currentKey
        or context.previousKey ~= context.currentKey) then
        result.stabilityBypassed = context.urgent and "urgent health" or "context changed or unavailable"
        return result
    end
    local candidate = result.alternatives and result.alternatives[previous]
    local scenario = result.scenario and result.scenario.complete and result.scenario
    local chosenRow = scenario and scenario.candidates[result.first]
    local previousRow = scenario and scenario.candidates[previous]
    -- A plan outside the scenario comparison has no comparable adjusted score.
    if scenario and (not chosenRow or not previousRow) then return result end
    local chosenScore = chosenRow and chosenRow.adjusted or result.score
    local candidateScore = previousRow and previousRow.adjusted or (candidate and candidate.score)
    local gap = candidateScore and (chosenScore - candidateScore)
    if candidate and gap >= 0 and gap <= math.max(1, math.abs(chosenScore) * fraction) then
        result.rawFirst, result.first, result.sequence, result.score = result.first, previous, candidate.sequence, candidate.score
        result.stabilized = true
    end
    return result
end
-- Compare the two strongest distinct initial actions, independent of stabilization.
function D.Separation(result)
    local first, second
    local scenario = result and result.scenario and result.scenario.complete and result.scenario
    for key, alternative in pairs(result and result.alternatives or {}) do
        local score = scenario and scenario.candidates[key] and scenario.candidates[key].adjusted
            or (not scenario and alternative.score)
        if score and (not first or score > first) then second, first = first, score
        elseif score and (not second or score > second) then second = score end
    end
    if not first or not second then return nil end
    local gap = math.max(0, first - second)
    return gap, gap / math.max(1, math.abs(first))
end
function D.Confidence(result)
    if not result then return 0, { "No predictive result." } end
    local reasons, value = {}, 1
    local function reduce(amount, reason) value = value - amount; reasons[#reasons + 1] = reason end
    if not result.armor then reduce(0.20, "Target armor is unknown; equal-weight scenarios are assumptions.") end
    if (result.coverage or 0) < (result.eligible or 0) then reduce(0.15, "Some eligible abilities lack models.") end
    if result.truncated then reduce(0.10, "Search reached a processing limit.") end
    if result.stabilized then reduce(0.05, "Near-equal recommendations were stabilized.") end
    if result.meanFirst then reduce(0.05, "The recommendation depends on assumed target armor.") end
    if result.specialBar then reduce(0.10, "Special-bar equipment effects use the live baseline and remain incomplete.") end
    local _, separation = D.Separation(result)
    if separation and separation < 0.02 and not result.stabilized then
        reduce(0.05, "The strongest explored actions have similar scores.")
    end
    local selected = result.byKey and result.byKey[result.first]
    if selected and selected.estimatedGroupShield then
        reduce(0.05, "Group shield absorption uses observed net Health loss and estimated range.")
    end
    if selected and selected.estimatedManualTarget then
        reduce(0.05, "The support forecast assumes the lowest-health eligible recipient. Aim manually.")
    end
    if selected and selected.estimatedReturnPath then
        reduce(0.05, "The returning knife uses an estimated path through secondary enemies.")
    end
    if selected and selected.estimatedBounce then
        reduce(0.05, "Shield Throw bounce order and timing are estimated.")
    end
    if selected and selected.estimatedHealTicks then
        reduce(0.05, "Scribed healing tick phase is estimated.")
    end
    if selected and selected.estimatedDotTicks then
        reduce(0.05, "Scribed damage tick phase is estimated.")
    end
    if selected and selected.estimatedExplosion then
        reduce(0.05, "The knife explosion uses an estimated delay and area coverage.")
    end
    if selected and selected.estimatedSweeps then
        reduce(0.05, "Torchbearer sweep timing and area coverage are estimated.")
    end
    if selected and selected.estimatedContingency then
        reduce(0.05, "Contingency requires a later costly ability. Trigger timing is estimated.")
    end
    if selected and selected.partialControl then
        reduce(0.05, "Only selected-target hard control is valued. Roots, displacement and secondary control remain unscored.")
    end
    if selected and selected.partialTaunt then
        reduce(0.05, "Pulling is unscored. Existing observed taunts are preserved. Other players' taunts are unknown.")
    end
    if selected and selected.estimatedReturnHeal then
        reduce(0.05, "The returning shield's healing delay is estimated.")
    end
    if selected and selected.partialSnare then
        reduce(0.05, "Caltrop field coverage and tick phase are estimated. Movement reduction remains unscored.")
    end
    if selected and selected.partialReturnControl then
        reduce(0.05, "Return-path control is unscored. Only the initial hit is valued.")
    end
    if selected and selected.partialShieldRemoval then
        reduce(0.05, "Enemy player shield removal is unscored because their shield state is unknown.")
    end
    if selected and selected.dotScaling then
        if (selected.dotScaling.unknown or 0) > 0 then
            reduce(0.05, "Selected damage-over-time scaling is unknown and uses a dynamic estimate.")
        elseif (selected.dotScaling.snapshot or 0) > 0 then
            reduce(0.03, "Selected offensive-stat snapshot behavior is assumed.")
        end
    end
    if selected and selected.confidence and selected.confidence < value then
        value = math.max(0, selected.confidence)
        reasons[#reasons + 1] = "The selected ability model limits confidence."
    end
    if selected and selected.calibrationQuality and selected.calibrationQuality < 0.25 then
        reduce(0.03, "Calibration has limited or variable matching observations.")
    end
    if selected and selected.calibrationError and selected.calibrationError > 0.25 then
        reduce(0.05, "Recent out-of-sample calibration error is elevated.")
    end
    if selected and (selected.calibrationBandRisk or 0) > 0.25 then
        reasons[#reasons + 1] = "Recent hits fell outside their calibration bands frequently."
    end
    local targetSpread = result.externalRateUncertainty
    if targetSpread == nil then targetSpread = result.lifetimeUncertainty or 0 end
    if targetSpread > 0.5 then reduce(0.05, "Target health has an irregular trend.") end
    local chosen = result.alternatives and result.alternatives[result.first]
    if chosen and chosen.contributions and (chosen.contributions.groupHealing or 0) > 0 then
        reduce(0.05, "Group healing range and line of sight are estimated.")
    end
    if chosen and chosen.contributions and (chosen.contributions.zenGroup or 0) > 0 then
        reduce(0.05, "Z'en's Redress group benefit uses the estimated external damage rate.")
    end
    local coverage = result.buildCoverage
    if coverage then
        if coverage.missing > 0 then reduce(0.15, "Some equipped slots or item links are unavailable.") end
        if coverage.unknownSetBonuses > 0 then reduce(0.10, "Active set bonuses include unclassified effects.") end
        if coverage.unclassifiedPassives > 0 then reduce(0.05, "Some active passives rely on live stats or remain unclassified.") end
        if coverage.unmodeledEnchants > 0 or coverage.poisons > 0 then
            reduce(0.05, "Some weapon enchantments or poisons lack a proc model.")
        end
    end
    reduce(0.15, "Gear deltas, timing and hidden mechanics remain estimates.")
    return math.max(0, value), reasons
end
-- Compare explored plans on their original shared horizon. A stabilized or
-- scenario-selected highlight can have a lower raw score than another plan.
function D.OpportunityCosts(result)
    local function finite(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end
    local alternatives = result and result.alternatives or {}
    local selected = result and alternatives[result.first]
    if not selected or not finite(selected.score) then return {} end
    local rows = {}
    for key, alternative in pairs(alternatives) do
        if key ~= result.first and finite(alternative.score) then
            local differences = {}
            for name, value in pairs(selected.scoreParts or {}) do
                local other = (alternative.scoreParts or {})[name]
                if finite(value) and finite(other) then
                    differences[#differences + 1] = { name = name, value = value - other }
                end
            end
            table.sort(differences, function(a, b)
                if math.abs(a.value) == math.abs(b.value) then return a.name < b.name end
                return math.abs(a.value) > math.abs(b.value)
            end)
            rows[#rows + 1] = { key = key, gap = selected.score - alternative.score, differences = differences }
        end
    end
    table.sort(rows, function(a, b)
        if a.gap == b.gap then return tostring(a.key) < tostring(b.key) end
        return a.gap < b.gap
    end)
    return rows
end
function D.Lines(result, actions)
    if not result then return { "No predictive result. The legacy advisor is in use." } end
    local names, sources, lines, rows = {}, {}, {}, {}
    for _, a in ipairs(actions or {}) do
        names[a.key] = a.name or a.key
        if a.id then sources[a.id] = a.name or tostring(a.id) end
    end
    lines[#lines + 1] = string.format("Prediction %.0f points, %d nodes, %d events, %.1f ms%s.",
        result.score or 0, result.nodes or 0, result.events or 0, result.durationMs or 0,
        result.truncated and " (budget limited)" or "")
    if result.rootTotal then
        lines[#lines + 1] = string.format("Initial candidates evaluated · %d/%d.", result.rootEvaluated or 0, result.rootTotal)
    end
    if (result.deduplicated or 0) > 0 then
        lines[#lines + 1] = string.format("Equivalent future states pruned · %d.", result.deduplicated)
    end
    if (result.dominated or 0) > 0 then
        lines[#lines + 1] = string.format("Dominated exact-future prefixes pruned · %d.", result.dominated)
    end
    if (result.resourceDominated or 0) > 0 then
        lines[#lines + 1] = string.format("Dominated resource states pruned · %d.", result.resourceDominated)
    end
    if result.stabilized then lines[#lines + 1] = "Highlight held within the uncertainty margin." end
    if result.stabilityBypassed then lines[#lines + 1] = "Highlight hold skipped · " .. result.stabilityBypassed .. "." end
    if result.scenario then
        local scenario = result.scenario
        if scenario.complete then
            local selected = scenario.candidates[result.first]
            if selected then
                lines[#lines + 1] = string.format("Armor scenarios · mean %.0f · worst %.0f · adjusted %.0f%s.",
                    selected.mean, selected.worst, selected.adjusted, result.meanFirst and " · recommendation changed" or "")
            end
        else lines[#lines + 1] = "Armor scenarios · " .. tostring(scenario.reason) end
    end
    if result.coverage then
        lines[#lines + 1] = string.format("Modeled %d of %d eligible slots. Armor %s. Target lifetime %s.",
            result.coverage, result.eligible or 0, result.armor and tostring(result.armor) or "unknown",
            result.lifetime and string.format("%.1fs estimated", result.lifetime) or "unknown")
    end
    if result.externalRate then
        lines[#lines + 1] = string.format("Estimated external target Health loss %.1f%%/s%s.",
            result.externalRate * 100, result.externalRateUncertainty and
                string.format(" · relative spread %.0f%%", result.externalRateUncertainty * 100) or "")
    end
    if result.horizon then
        lines[#lines + 1] = string.format("%s · %.1fs · %s bar · target %.0f%% health.",
            result.profile or "solo", result.horizon, result.activeBar or "unknown", (result.targetHealth or 0) * 100)
        local confidence = D.Confidence(result)
        lines[#lines + 1] = "Heuristic confidence · " .. CombatCueConfidence.Label(confidence) .. "."
        if result.landingPercent then
            lines[#lines + 1] = string.format("Assumed ground and delayed-hit uptime · %.0f%%.", result.landingPercent)
        end
    end
    if result.fallback then lines[#lines + 1] = "HUD fallback: " .. result.fallback end
    local gap, fraction = D.Separation(result)
    if gap then lines[#lines + 1] = string.format("Top explored action gap · %.0f points (%.1f%%).", gap, 100 * fraction) end
    local selected = result.byKey and result.byKey[result.first]
    if selected and selected.dotScaling and ((selected.dotScaling.snapshot or 0) > 0 or (selected.dotScaling.unknown or 0) > 0) then
        lines[#lines + 1] = string.format("Selected DoT scaling · %d offensive snapshots · %d unknown (dynamic estimate).",
            selected.dotScaling.snapshot or 0, selected.dotScaling.unknown or 0)
    end
    if selected and selected.calibrationSamples then
        lines[#lines + 1] = string.format("Selected calibration · %d matching samples · %.2f shrinkage weight.",
            selected.calibrationSamples, selected.calibrationQuality or 0)
        if selected.calibrationError then
            lines[#lines + 1] = string.format("Estimated recent calibration error · %.1f%%.", selected.calibrationError * 100)
        end
        for _, hitClass in ipairs({ "normal", "critical" }) do
            local band = selected.calibrationBands and selected.calibrationBands[hitClass]
            if band then
                local scored = band.scored or 0
                lines[#lines + 1] = string.format("%s hit · recent error band %.2f–%.2f× calibrated class estimate · %d residuals%s.",
                    hitClass, band.lower, band.upper, band.n,
                    scored > 0 and string.format(" · %d/%d subsequent hits inside", band.covered, scored) or "")
            end
        end
    end
    for key, value in pairs(result.alternatives or {}) do
        rows[#rows + 1] = { key = key, name = names[key] or key, score = value.score, detail = value }
    end
    table.sort(rows, function(a, b)
        if a.key == result.first then return b.key ~= result.first end
        if b.key == result.first then return false end
        if a.score == b.score then return tostring(a.key) < tostring(b.key) end
        return a.score > b.score
    end)
    local opportunity = {}
    for _, comparison in ipairs(D.OpportunityCosts(result)) do opportunity[comparison.key] = comparison end
    for i = 1, math.min(6, #rows) do
        local row, detail = rows[i], rows[i].detail
        lines[#lines + 1] = string.format("%s %.0f points · damage %.0f · healing %.0f · prevented %.0f · risk %.0f",
            row.name, row.score, detail.damage or 0, detail.healing or 0, detail.prevented or 0, detail.penalty or 0)
        local comparison = opportunity[row.key]
        if comparison then
            local drivers = {}
            for j = 1, math.min(2, #comparison.differences) do
                local part = comparison.differences[j]
                if math.abs(part.value) >= 0.5 then drivers[#drivers + 1] = string.format("%s %+.0f", part.name, part.value) end
            end
            lines[#lines + 1] = string.format("Highlight minus this plan · raw gap %+.0f points%s.",
                comparison.gap, #drivers > 0 and (" · " .. table.concat(drivers, ", ")) or "")
        end
        if (detail.groupPrevented or 0) > 0 then
            lines[#lines + 1] = string.format("Estimated ally shield absorption %.0f.", detail.groupPrevented)
        end
        if detail.damagePerSecond then lines[#lines + 1] = string.format("Estimated damage per second %.0f.", detail.damagePerSecond) end
        if i == 1 and (detail.weaveDamage or 0) > 0 then
            lines[#lines + 1] = string.format("Estimated light-attack contribution %.0f.", detail.weaveDamage)
        end
        if i == 1 and (detail.uncertaintyCost or 0) > 0 then
            lines[#lines + 1] = string.format("Model uncertainty penalty %.0f points.", detail.uncertaintyCost)
        end
        if i == 1 and math.abs(detail.ultimateValue or 0) > 0 then
            lines[#lines + 1] = string.format("Estimated stored Ultimate value %+.0f points.", detail.ultimateValue)
        end
        if i == 1 and (detail.naturalUltimate or 0) > 0 then
            lines[#lines + 1] = string.format("Estimated natural Ultimate gain %.1f.", detail.naturalUltimate)
        end
        if i == 1 then
            local sequence = {}
            for _, key in ipairs(detail.sequence or {}) do sequence[#sequence + 1] = names[key] or key end
            lines[#lines + 1] = "Best explored sequence: " .. table.concat(sequence, " → ")
            local contributions = detail.contributions or {}
            lines[#lines + 1] = string.format("Estimated set %.0f · enchant %.0f · status %.0f · Bloodthirsty %.0f · terminal %.0f.",
                contributions.set or 0, contributions.enchantment or 0, contributions.status or 0,
                contributions.bloodthirsty or 0, detail.terminal or 0)
            if (contributions.zenDamage or 0) > 0 or (contributions.zenGroup or 0) > 0 then
                lines[#lines + 1] = string.format("Z'en's Redress · own damage %.0f · group estimate %.0f.",
                    contributions.zenDamage or 0, contributions.zenGroup or 0)
            end
            local parts = {}
            for _, part in pairs(detail.breakdown or {}) do parts[#parts + 1] = part end
            table.sort(parts, function(a, b)
                local av, bv = a.damage + a.healing, b.damage + b.healing
                if av == bv then return tostring(a.sourceId) .. tostring(a.category) < tostring(b.sourceId) .. tostring(b.category) end
                return av > bv
            end)
            for j = 1, math.min(4, #parts) do
                local part = parts[j]
                lines[#lines + 1] = string.format("%s · %s · damage %.0f · effective healing %.0f",
                    sources[part.sourceId] or tostring(part.sourceId or "?"), tostring(part.category or "?"),
                    part.damage, part.healing)
            end
            if (contributions.groupHealing or 0) > 0 then
                lines[#lines + 1] = string.format("Estimated effective group healing %.0f.", contributions.groupHealing)
            end
            local costs = {}
            for pool, cost in pairs(detail.spent or {}) do costs[#costs + 1] = pool .. " " .. string.format("%.0f", cost) end
            table.sort(costs)
            if #costs > 0 then lines[#lines + 1] = "Resource costs · " .. table.concat(costs, " / ") end
            if detail.damagePerResourcePercent then
                lines[#lines + 1] = string.format("%.0f damage per summed percentage point of Magicka/Stamina capacity spent.",
                    detail.damagePerResourcePercent)
            end
            for _, pool in ipairs({ "magicka", "stamina" }) do
                local p = detail.pools and detail.pools[pool]
                if p and p.max > 0 then
                    lines[#lines + 1] = string.format("%s at horizon · %.0f%%.", pool, 100 * p.current / p.max)
                    local forecast = detail.resourceForecasts and detail.resourceForecasts[pool]
                    if forecast and (forecast.netDrain > 0 or forecast.untilReserve == 0 or forecast.untilEmpty == 0) then
                        lines[#lines + 1] = string.format("%s at simulated net pace · reserve %s · empty %s.", pool,
                            forecast.untilReserve and string.format("%.1fs", forecast.untilReserve) or "not reached",
                            forecast.untilEmpty and string.format("%.1fs", forecast.untilEmpty) or "not reached")
                    end
                end
            end
        end
    end
    local rejected = 0
    for key, why in pairs(result.rejected or {}) do
        local wait = result.resourceWaits and result.resourceWaits[key]
        lines[#lines + 1] = string.format("%s rejected: %s%s", names[key] or key, why,
            wait and string.format(" · estimated additional recovery %.1fs", wait) or "")
        rejected = rejected + 1
        if rejected >= 6 then break end
    end
    return lines
end
function D.Coverage(gear, passives, prediction, english)
    local setCount, modeled, items = 0, 0, #(gear.items or {})
    local seen = {}
    for bar, data in pairs(gear.bars or {}) do
        local supported = CombatCueBonuses.Sets(bar, english)
        for id in pairs(data.sets or {}) do
            if not seen[id] then seen[id], setCount = true, setCount + 1 end
        end
        for _ in pairs(supported) do modeled = modeled + 1 end
    end
    local build = D.BuildCoverage(gear, passives, english)
    return {
        string.format("Equipment · %d items read, %d missing entries.", items, #(gear.missing or {})),
        string.format("Set effects · partial, %d distinct sets, %d modeled bar effects.", setCount, modeled),
        string.format("Unclassified active set bonuses · %d. Use /combatcue gear coverage for details.", build.unknownSetBonuses),
        "Traits and static bonuses · partial, English tooltip parsing and live-stat baseline.",
        string.format("Enchantments · partial. Poisons · %d estimated, %d unmodeled, %d inactive.",
            build.modeledPoisons, build.poisons, build.inactivePoisons),
        string.format("Passives · partial, %d purchased passives detected.", #(passives.purchased or {})),
        string.format("Active passives relying on live stats or unclassified · %d.", build.unclassifiedPassives),
        "Champion · partial, selected slotted stars. Scribing · " .. tostring(CombatCueLive.scribingStatus or "not queried"),
        "Incoming damage · estimated from recent observed hits.",
        prediction and string.format("Abilities · %d/%d eligible slots modeled.", prediction.coverage or 0, prediction.eligible or 0)
            or "Abilities · no recent forecast.",
    }
end
