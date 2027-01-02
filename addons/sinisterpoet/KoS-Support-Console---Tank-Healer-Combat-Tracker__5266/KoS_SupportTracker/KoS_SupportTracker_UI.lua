KoS_SupportTracker = KoS_SupportTracker or {}
local K = KoS_SupportTracker
local Num = K.Num
local state = K.state

-- KoS Gaming Hub exact palette
-- Dark charcoal: (0.06, 0.06, 0.08, 0.90-0.92)
-- Gold accent:   #E0B229 (0.88, 0.70, 0.16)
-- Crimson/red:   #A90102 / #C90D0E (0.66, 0.00, 0.01)
local COL_GOLD    = "|cE0B229"
local COL_CRIMSON = "|cA90102"
local COL_RED     = "|cC90D0E"
local COL_OK   = "|c5BB988"
local COL_WHT  = "|cEAE4D8"
local COL_GRAY = "|cA8A49B"

local SKILL_LABEL_SHORT = {
    ["concentrated barrier"] = "Conc. Barrier",
    ["replenishing barrier"] = "Repl. Barrier",
    ["aggressive war horn"] = "Aggressive Horn",
    ["regenerating barrier"] = "Regen. Barrier",
    ["inner beast"] = "Inner Beast",
    ["piercing mark"] = "Piercing Mark",
    ["elemental blockade"] = "Elem. Blockade",
    ["unstable wall of elements"] = "Unstable Wall",
    ["blockade of storms"] = "Storm Blockade",
    ["blockade of frost"] = "Frost Blockade",
    ["blockade of fire"] = "Fire Blockade",
    ["radiating regeneration"] = "Rad. Regen",
    ["illustrious healing"] = "Illustrious Heal",
    ["healing springs"] = "Healing Springs",
}

local function SmartTruncate(str, maxLen)
    local s = tostring(str or "")
    s = string.gsub(s, "%s+", " ")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    if string.len(s) <= maxLen then return s end
    local cut = string.sub(s, 1, maxLen)
    -- Prefer breaking on a word boundary within the last 6 chars
    local lastSpace = string.match(cut, "^(.*)%s+%S*$")
    if lastSpace and string.len(lastSpace) >= (maxLen - 6) then
        cut = lastSpace
    end
    -- Strip dangling short connectors/prepositions like " of", " the", " and", " to"
    cut = string.gsub(cut, "%s+[Oo][Ff]$", "")
    cut = string.gsub(cut, "%s+[Tt][Hh][Ee]$", "")
    cut = string.gsub(cut, "%s+[Aa][Nn][Dd]$", "")
    cut = string.gsub(cut, "%s+[Tt][Oo]$", "")
    cut = string.gsub(cut, "%s+[Ii][Nn]$", "")
    cut = string.gsub(cut, "%s+[Ff][Oo][Rr]$", "")
    cut = string.gsub(cut, "[%s,.:;%-]+$", "")
    return cut
end

local function ShortenSkillLabel(name, maxLen)
    local s = tostring(name or "")
    local mapped = SKILL_LABEL_SHORT[string.lower(s)]
    if mapped and string.len(mapped) <= maxLen then
        return mapped
    end
    return SmartTruncate(mapped or s, maxLen)
end

function K.ComputeGroupBuffStats(enc, buffDisplayName, selfPct)
    local lower = string.lower(buffDisplayName or "")
    local groupSize = math.max(1, K.GetActiveGroupSize(enc))
    local denom = math.max(1, Num(enc and enc.activeTimeMs, 0))
    local timeMap = enc and enc.groupBuffUnitTimeMs and enc.groupBuffUnitTimeMs[lower]
    local activeMap = enc and enc.groupBuffUnits and enc.groupBuffUnits[lower]
    local activeNow = K.CountTableEntries(activeMap)
    local coveredEver = 0
    local sumMs = 0
    if type(timeMap) == "table" then
        for _, ms in pairs(timeMap) do
            local v = Num(ms, 0)
            if v > 0 then
                coveredEver = coveredEver + 1
                sumMs = sumMs + math.min(denom, v)
            end
        end
    end
    local grpAvgPct = 0
    if groupSize > 1 and coveredEver > 0 then
        grpAvgPct = math.min(100, (sumMs / (groupSize * denom)) * 100)
    else
        grpAvgPct = Num(selfPct, 0)
    end
    local isSelfOnly = (groupSize > 1) and (coveredEver <= 1) and (Num(selfPct, 0) > 0)
    return grpAvgPct, coveredEver, groupSize, isSelfOnly, activeNow
end

-- v3.2.0 Formatters
function K.ApplyHudScale()
    local hud = KoS_SupportTracker_LiveHUD
    if not hud then return end
    local sc = Num(K.savedVars and K.savedVars.hudScale, 1.0)
    sc = math.max(0.7, math.min(1.4, sc))
    if K.savedVars then K.savedVars.hudScale = sc end
    if hud.SetScale then hud:SetScale(sc) end
end

function K.ApplyDetailWindowScale()
    local win = KoS_SupportTracker_DetailWindow
    if not win then return end
    local scale = Num(K.savedVars and K.savedVars.detailScale, 1.0)
    scale = math.max(0.7, math.min(1.4, scale))
    if K.savedVars then K.savedVars.detailScale = scale end
    if win.SetScale then win:SetScale(scale) end
    local label = KoS_SupportTracker_DetailWindow_ScaleBtn_Label
    if label then label:SetText(COL_GOLD .. string.format("Size: %d%%", math.floor(scale * 100 + 0.5)) .. "|r") end
end

function K.AdjustDetailWindowScale(direction)
    local current = Num(K.savedVars and K.savedVars.detailScale, 1.0)
    -- Snap to nearest 0.1 step to avoid floating-point drift (e.g. 1.399999)
    local step = math.floor(current * 10 + 0.5)
    local nextStep
    if direction == 0 then
        nextStep = 10
    elseif direction > 0 then
        nextStep = step + 1
        if nextStep > 14 then nextStep = 7 end
    else
        nextStep = step - 1
        if nextStep < 7 then nextStep = 14 end
    end
    if K.savedVars then K.savedVars.detailScale = nextStep / 10 end
    K.ApplyDetailWindowScale()
end

function K.FormatBossDebuffAudit(enc, maxRows)
    local rows = K.GetTopBossDebuffs(enc, maxRows or 8)
    if #rows == 0 then
        return COL_GRAY .. "No boss debuffs tracked yet.|r"
    end
    local out = {}
    for _, db in ipairs(rows) do
        local col = (db.pct >= 85) and COL_OK or ((db.pct >= 60) and COL_GOLD or COL_RED)
        local shortN = SmartTruncate(db.name, 16)
        local gapStr = (db.pct < 98 and db.maxGapSec >= 1.0) and string.format(" %s(%.1fs/%dd)|r", COL_GRAY, db.maxGapSec, db.drops) or ""
        table.insert(out, string.format("%s%-16s|r %s%3.0f%%|r%s", COL_WHT, shortN, col, db.pct, gapStr))
    end
    return table.concat(out, "\n")
end

function K.FormatMetaSetLines(enc, maxRows)
    local sets = K.GetTopMetaSets(enc, maxRows or 6)
    if #sets == 0 then
        return COL_GRAY .. "No meta set procs triggered yet.|r"
    end
    local fightEndMs = Num(enc and enc.endTimeMs, 0)
    local isLiveActive = state.inCombat and (enc == state.current)
    local refNow = isLiveActive and K.NowMs() or ((fightEndMs > 0) and fightEndMs or K.NowMs())
    local fightElapsedSec = math.max(1, Num(enc and enc.activeTimeMs, 0) / 1000)
    local out = {}
    for _, ms in ipairs(sets) do
        local col = (ms.pct >= 75) and COL_OK or ((ms.pct >= 40) and COL_GOLD or COL_RED)
        local shortL = SmartTruncate(ms.label, 16)
        local stateTag
        if ms.active and isLiveActive then
            stateTag = COL_OK .. "ON|r"
        elseif ms.lastProcMs > 0 then
            local agoSec = math.max(0, (refNow - ms.lastProcMs) / 1000)
            if not isLiveActive and (fightEndMs <= 0 or agoSec > fightElapsedSec) then
                stateTag = COL_GRAY .. "pull|r"
            else
                stateTag = string.format("%s%.0fs ago|r", COL_GRAY, agoSec)
            end
        else
            stateTag = COL_GRAY .. "--|r"
        end
        local srcSuffix = (ms.sourceTag == "Grp") and (" " .. COL_GOLD .. "[Grp]|r") or ((ms.sourceTag == "S+G") and (" " .. COL_GRAY .. "[S+G]|r") or "")
        table.insert(out, string.format("%s%-14s|r %s%3.0f%%|r %s(%dx)|r%s %s",
            COL_WHT, shortL, col, ms.pct, COL_GRAY, ms.procs, srcSuffix, stateTag))
    end
    return table.concat(out, "\n")
end

function K.FormatLowestAllyLine(enc)
    local name, pct, buff = K.GetLowestCoveredAlly(enc)
    if not name then
        return COL_GRAY .. "Lowest Ally:|r Waiting for group buff data"
    end
    local col = (pct >= 80) and COL_OK or ((pct >= 60) and COL_GOLD or COL_RED)
    local shortB = SmartTruncate(buff or "buff", 14)
    local dispName = SmartTruncate(tostring(name or ""), 22)
    return string.format("%sLowest:|r %s%s|r (%s%.0f%%|r %s)", COL_GRAY, COL_WHT, dispName, col, pct, shortB)
end

function K.FormatHornOverlapLine(enc)
    local fightSec = math.max(0, Num(enc.activeTimeMs, 0) / 1000)
    local hornSec = math.min(fightSec, Num(enc.hornOverlapMs, 0) / 1000)
    local hornCnt = Num(enc.hornOverlapCount, 0)
    local synProv = Num(enc.synergyProvidedCount, 0)
    local synCons = Num(enc.synergyConsumedCount, Num(enc.synergyCount, 0))
    local hCol = (hornSec >= 5.0) and COL_RED or ((hornSec > 0) and COL_GOLD or COL_OK)
    local tsText = ""
    if type(enc.hornOverlapTimes) == "table" and #enc.hornOverlapTimes > 0 then
        local parts = {}
        for i = 1, math.min(3, #enc.hornOverlapTimes) do
            parts[#parts + 1] = "@" .. tostring(math.floor(Num(enc.hornOverlapTimes[i], 0))) .. "s"
        end
        tsText = " " .. table.concat(parts, ",")
    end
    return string.format("%sHorn Ovlp:|r %s%.1fs|r (%d%s)  -  %sSyn:|r %d prov / %d cons",
        COL_GRAY, hCol, hornSec, hornCnt, tsText, COL_GRAY, synProv, synCons)
end

function K.GetMemberShortLabel(enc, buffLower, uKey)
    local nMap = enc and enc.groupBuffUnitNames and enc.groupBuffUnitNames[buffLower]
    if type(nMap) == "table" and type(nMap[uKey]) == "string" and nMap[uKey] ~= "" then
        return nMap[uKey]
    end
    if uKey == "player" then
        return K.GetUnitDisplayLabel("player", nil)
    end
    return K.GetUnitDisplayLabel(uKey, nil)
end

function K.GetGroupCoverageText(enc, buffDisplayName)
    local _, coveredEver, groupSize, _, activeNow = K.ComputeGroupBuffStats(enc, buffDisplayName, 0)
    local count = (coveredEver > 0) and coveredEver or activeNow
    return tostring(count) .. "/" .. tostring(groupSize)
end

function K.FormatDeltaColored(enc)
    local d = K.ComputeLastPullDelta(enc)
    if not d then
        return COL_GRAY .. "Prev Pull: Complete another pull for +/- deltas.|r"
    end
    local function tag(val, fmt, invertGood)
        local good = invertGood and (val <= 0) or (val >= 0)
        local col = (math.abs(val) < 0.05) and COL_GRAY or (good and COL_OK or COL_RED)
        return col .. string.format(fmt, val) .. "|r"
    end
    if (enc.role or state.role) == "tank" then
        return string.format("%sDelta:|r %s DBF  %s B/S  %s Taunt events  %s",
            COL_GOLD,
            tag(d.debuffPct, "%+.1f%%", false),
            tag(d.mitigated, "%+.0f", false),
            tag(d.taunts, "%+d", false),
            tag(d.duration, "%+.1fs", true))
    else
        return string.format("%sDelta:|r %s HPS  %s OH  %s Buff  %s",
            COL_GOLD,
            tag(d.hps, "%+.0f", false),
            tag(d.ohPct, "%+.1f%%", true),
            tag(d.buffPct, "%+.1f%%", false),
            tag(d.duration, "%+.1fs", true))
    end
end

function K.FormatGroupBuffAttributionLines(enc, maxRows)
    local bTimes = enc.groupBuffUnitTimeMs or {}
    local activeUnits = enc.groupBuffUnits or {}
    local bDrops = enc.groupBuffUnitDrops or {}
    local bGaps = enc.groupBuffUnitMaxGapMs or {}
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local rosterCap = K.GetActiveGroupSize(enc)
    local rows = {}
    for buffLower, uMap in pairs(bTimes) do
        if type(uMap) == "table" then
            local parts = {}
            local sumPct = 0
            local countUnits = 0
            local worstGapSec = 0
            local totalDrops = 0
            for uKey, msVal in pairs(uMap) do
                local pct = math.min(100, (Num(msVal, 0) / denom) * 100)
                sumPct = sumPct + pct
                countUnits = countUnits + 1
                local isNow = (activeUnits[buffLower] and activeUnits[buffLower][uKey]) ~= nil
                local shortName = K.GetMemberShortLabel(enc, buffLower, uKey)
                local uDrop = Num(bDrops[buffLower] and bDrops[buffLower][uKey], 0)
                local uGapSec = Num(bGaps[buffLower] and bGaps[buffLower][uKey], 0) / 1000
                totalDrops = totalDrops + uDrop
                if uGapSec > worstGapSec then worstGapSec = uGapSec end
                local statusMark = isNow and "*" or ""
                table.insert(parts, string.format("%s:%.0f%%%s", shortName, pct, statusMark))
            end
            table.sort(parts)
            if #parts > 0 then
                local dispName = K.TitleCaseBuffName and K.TitleCaseBuffName(buffLower) or zo_strformat("<<C:1>>", buffLower)
                local obsAvgPct = sumPct / math.max(1, countUnits)
                local gapSuffix = (worstGapSec >= 1.0 or totalDrops > 0) and string.format(" (%.1fs/%dd)", worstGapSec, totalDrops) or ""
                local capNote = (countUnits < rosterCap and rosterCap > 1) and string.format(" [%d/%d]", countUnits, rosterCap) or ""
                local shownParts = {}
                for pIdx = 1, math.min(3, #parts) do
                    shownParts[#shownParts + 1] = parts[pIdx]
                end
                if #parts > 3 then
                    shownParts[#shownParts + 1] = "+" .. tostring(#parts - 3)
                end
                table.insert(rows, {
                    avg = obsAvgPct,
                    line = string.format("%s%-12s|r %s%.0f%%|r%s%s [%s]", COL_WHT, dispName, COL_GOLD, obsAvgPct, gapSuffix, capNote, table.concat(shownParts, ", ")),
                })
            end
        end
    end
    table.sort(rows, function(a, b) return a.avg > b.avg end)
    if #rows == 0 then
        return COL_GRAY .. "No named group buff data yet.|r"
    end
    local out = {}
    for i = 1, math.min(maxRows or 5, #rows) do
        table.insert(out, rows[i].line)
    end
    return table.concat(out, "\n")
end

function K.FormatHealingByPlayerLines(enc, maxRows)
    local rows = {}
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    for key, st in pairs(enc.healingByPlayer or {}) do
        if type(st) == "table" then
            local effective = Num(st.effective, 0)
            local overheal = Num(st.overheal, 0)
            local shields = Num(st.shields, 0)
            if effective > 0 or shields > 0 then
                local totalRaw = effective + overheal
                local ohPct = (totalRaw > 0) and ((overheal / totalRaw) * 100) or 0
                local sinceHeal = (Num(st.lastHealAtMs, 0) > 0)
                    and string.format("%.1fs", math.max(0, activeMs - st.lastHealAtMs) / 1000)
                    or "—"
                local sinceShield = (Num(st.lastShieldAtMs, 0) > 0)
                    and string.format("%.1fs", math.max(0, activeMs - st.lastShieldAtMs) / 1000)
                    or "—"
                local name = tostring(st.name or key)
                table.insert(rows, {
                    score = effective + shields,
                    line = string.format("%s%-14s|r Heal %s  OH %.0f%%  Shd %s  Last H/S %s/%s",
                        COL_WHT, SmartTruncate(name, 14), K.FormatCompactNumber(effective), ohPct,
                        K.FormatCompactNumber(shields), sinceHeal, sinceShield),
                })
            end
        end
    end
    table.sort(rows, function(a, b) return a.score > b.score end)
    if #rows == 0 then
        return COL_GRAY .. "No named group healing or shield data yet.|r"
    end
    local out = {}
    for i = 1, math.min(maxRows or 4, #rows) do
        out[#out + 1] = rows[i].line
    end
    return table.concat(out, "\n")
end

local SHORT_BUFF_LABELS = {
    ["combat prayer"] = "CP",
    ["minor resolve"] = "Resolve",
    ["minor berserk"] = "Berserk",
    ["major courage"] = "Courage",
    ["major force"] = "Force",
    ["aggressive horn"] = "Horn",
    ["powerful assault"] = "PA",
}

local function FormatMemberRoleBadge(enc, unitKey)
    local r = enc and enc.groupMemberRoles and enc.groupMemberRoles[unitKey] or nil
    if not r and unitKey == "player" then
        r = (enc and enc.role == "tank") and "T" or ((enc and enc.role == "healer") and "H" or nil)
    end
    if r == "T" then return "|c6DA6E8[T]|r "
    elseif r == "H" then return "|c5BB988[H]|r "
    elseif r == "D" then return COL_GRAY .. "[D]|r "
    end
    return ""
end

local function FormatMemberBuffCoverage(enc, unitKey)
    local known = enc.groupBuffUnitEverSeen or {}
    local times = enc.groupBuffUnitTimeMs or {}
    local maxGaps = enc.groupBuffUnitMaxGapMs or {}
    local tracked = K.CORE_GROUP_BUFFS or {}
    local observed, uptimeTotal, worstGapMs = 0, 0, 0
    local missingNames = {}
    local lowestBuffName, lowestBuffPct = nil, 101
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    for _, buffName in ipairs(tracked) do
        local shortLbl = SHORT_BUFF_LABELS[buffName] or SmartTruncate(buffName, 8)
        local unitTimeMs = Num(times[buffName] and times[buffName][unitKey], 0)
        if (known[buffName] and known[buffName][unitKey]) or unitTimeMs > 0 then
            observed = observed + 1
            local pct = math.min(100, (unitTimeMs / activeMs) * 100)
            uptimeTotal = uptimeTotal + pct
            if pct < lowestBuffPct then
                lowestBuffPct = pct
                lowestBuffName = shortLbl
            end
            local gapMs = Num(maxGaps[buffName] and maxGaps[buffName][unitKey], 0)
            if gapMs > worstGapMs then worstGapMs = gapMs end
        else
            missingNames[#missingNames + 1] = shortLbl
        end
    end
    if observed == 0 then
        return COL_GRAY .. "No tracked buffs logged|r"
    end
    local text = string.format("%d/%d %s%.0f%%|r",
        observed, #tracked, COL_GOLD, uptimeTotal / observed)
    if worstGapMs > 0 then
        local gapTag = (#missingNames > 0) and "g" or "gap "
        text = text .. string.format(" %s%s%.1fs|r", COL_GRAY, gapTag, worstGapMs / 1000)
    end
    if #missingNames > 0 then
        local shown = {}
        local cap = math.min(2, #missingNames)
        for i = 1, cap do shown[#shown + 1] = SmartTruncate(missingNames[i], 4) end
        local extra = (#missingNames > cap) and ("+" .. tostring(#missingNames - cap)) or ""
        text = text .. " " .. COL_GRAY .. "(-" .. table.concat(shown, ",") .. extra .. ")|r"
    elseif lowestBuffName and lowestBuffPct < 90 then
        text = text .. string.format(" %s(Low: %s %.0f%%)|r", COL_GRAY, lowestBuffName, lowestBuffPct)
    end
    return text
end

function K.FormatMemberDebuffLines(enc, maxRows)
    local stats = enc and enc.memberDebuffStats or {}
    local rows = {}
    for key, active in pairs(enc and enc.groupObservedUnits or {}) do
        if active then
            local name = tostring((enc.groupMemberNames and enc.groupMemberNames[key]) or K.GetUnitDisplayLabel(key, nil))
            local st = stats[key]
            local lineText
            if not st or (Num(st.observedCount, 0) == 0 and Num(st.observedFades, 0) == 0) then
                lineText = COL_GRAY .. "unknown (no debuffs observed)|r"
            else
                local keyList = {}
                for _, kn in pairs(st.keyDebuffs or {}) do
                    keyList[#keyList + 1] = SmartTruncate(kn, 12)
                end
                table.sort(keyList)
                local keyTxt = (#keyList > 0) and (" [" .. table.concat(keyList, ", ", 1, math.min(2, #keyList)) .. "]") or ""
                local cln = Num(st.bestEffortCleanseFades, 0)
                local clnTxt = (cln > 0) and string.format(" %s~%dcln|r", COL_OK, cln) or ""
                lineText = string.format("%s%d obs|r / %d fade%s%s",
                    COL_GOLD, Num(st.observedCount, 0), Num(st.observedFades, 0), clnTxt, keyTxt)
            end
            rows[#rows + 1] = {
                obs = st and Num(st.observedCount, 0) or -1,
                unitKey = key,
                nameLower = string.lower(name),
                line = string.format("%s%-14s|r %s", COL_WHT, SmartTruncate(name, 14), lineText),
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.obs == b.obs then return a.nameLower < b.nameLower end
        return a.obs > b.obs
    end)
    if #rows == 0 then
        return COL_GRAY .. "unknown (no group members observed)|r"
    end
    local out = {}
    local cap = math.min(maxRows or 6, #rows)
    for i = 1, cap do
        out[#out + 1] = rows[i].line
    end
    if #rows > cap then
        local remUnknown = 0
        for i = cap + 1, #rows do
            if not stats[rows[i].unitKey] then remUnknown = remUnknown + 1 end
        end
        if remUnknown > 0 then
            out[#out + 1] = string.format("%s+%d others: unknown (no debuffs observed)|r", COL_GRAY, remUnknown)
        else
            out[#out + 1] = string.format("%s+%d more observed members|r", COL_GRAY, #rows - cap)
        end
    end
    out[#out + 1] = COL_GRAY .. "Best-effort fade/cleanse; not guaranteed cause.|r"
    return table.concat(out, "\n")
end

function K.FormatPlayerBuffCoverageLines(enc, maxRows, startAt)
    local rows = {}
    for key, active in pairs(enc.groupObservedUnits or {}) do
        if active then
            local name = tostring((enc.groupMemberNames and enc.groupMemberNames[key]) or K.GetUnitDisplayLabel(key, nil))
            local summary = FormatMemberBuffCoverage(enc, key)
            local isSmall = (Num(maxRows, 6) <= 4)
            local sep = isSmall and "\n  " or " "
            local nameLim = isSmall and 31 or 14
            rows[#rows + 1] = {
                nameLower = string.lower(name),
                line = string.format("%s%s%s|r%s%s", FormatMemberRoleBadge(enc, key), COL_GOLD, SmartTruncate(name, nameLim), sep, summary),
            }
        end
    end
    table.sort(rows, function(a, b) return a.nameLower < b.nameLower end)
    if #rows == 0 then return COL_GRAY .. "No group roster observed yet.|r" end
    local out = {}
    local first = math.max(1, Num(startAt, 1))
    local last = math.min(#rows, first + math.max(1, Num(maxRows, 6)) - 1)
    for i = first, last do out[#out + 1] = rows[i].line end
    return table.concat(out, "\n")
end

function K.FormatPlayerRosterSupportLines(enc, maxRows, startAt)
    local rows = {}
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local keys = {}
    for key, active in pairs(enc.groupObservedUnits or {}) do
        if active then keys[key] = true end
    end
    -- The healing map can include targets that are not party members (for
    -- example, summoned pets). The roster itself must come from verified
    -- group-unit observations; healing stats are joined onto those rows only.
    for key in pairs(keys) do
        local st = (enc.healingByPlayer or {})[key]
        if type(st) ~= "table" then st = {} end
        local effective = Num(st.effective, 0)
        local overheal = Num(st.overheal, 0)
        local shields = Num(st.shields, 0)
        local totalRaw = effective + overheal
        local ohText = (totalRaw > 0) and string.format("%.0f%%", (overheal / totalRaw) * 100) or "-"
        local lastHeal = (Num(st.lastHealAtMs, 0) > 0)
            and string.format("%.1fs", math.max(0, activeMs - st.lastHealAtMs) / 1000) or "-"
        local lastShield = (Num(st.lastShieldAtMs, 0) > 0)
            and string.format("%.1fs", math.max(0, activeMs - st.lastShieldAtMs) / 1000) or "-"
        local name = tostring((enc.groupMemberNames and enc.groupMemberNames[key]) or st.name or K.GetUnitDisplayLabel(key, nil))
        local isCompact12 = (Num(maxRows, 4) > 4)
        name = SmartTruncate(name, isCompact12 and 26 or 31)
        local lastHealTxt = (lastHeal ~= "-") and (lastHeal .. " ago") or "-"
        local lastLbl = isCompact12 and "Last:" or "Last Heal:"
        rows[#rows + 1] = {
            score = effective + shields,
            nameLower = string.lower(name),
            line = string.format("%s%s%s|r\n  %sHeal: %s | OH: %s | Shd: %s | %s %s|r",
                FormatMemberRoleBadge(enc, key), COL_GOLD, name, COL_GRAY,
                K.FormatCompactNumber(effective), ohText, K.FormatCompactNumber(shields), lastLbl, lastHealTxt),
        }
    end
    table.sort(rows, function(a, b) return a.nameLower < b.nameLower end)
    if #rows == 0 then return COL_GRAY .. "No group roster observed yet.|r" end
    local out = {}
    local first = math.max(1, Num(startAt, 1))
    local last = math.min(#rows, first + math.max(1, Num(maxRows, 4)) - 1)
    for i = first, last do out[#out + 1] = rows[i].line end
    return table.concat(out, "\n")
end

function K.FormatDeathRecapLines(enc, maxRows)
    local recaps = enc.deathRecaps or {}
    if #recaps == 0 then return COL_GRAY .. "No group deaths recorded this fight.|r" end
    local out = {}
    local seenSig = {}
    for i = #recaps, 1, -1 do
        if #out >= (maxRows or 4) then break end
        local recap = recaps[i]
        local rName = tostring(recap.name or "Group member")
        local effects = (type(recap.activeEffects) == "string" and recap.activeEffects ~= "") and recap.activeEffects or "HoTs unknown"
        local sig = string.lower(rName) .. "::" .. effects .. "::" .. tostring(recap.shieldedTotal or "") .. "::" .. tostring(recap.lastHealAgoSec or "")
        if not seenSig[sig] then
            seenSig[sig] = true
            local hotsTxt = (effects == "HoTs unknown") and "No HoTs" or effects
            local prayerTxt = (recap.combatPrayer == true) and "Combat Prayer active" or "no Combat Prayer"
            local shdVal = (type(recap.shieldedTotal) == "number") and recap.shieldedTotal or 0
            local shieldTxt = (shdVal > 0) and (K.FormatCompactNumber(shdVal) .. " shield") or "no shield"
            local parts = { hotsTxt, prayerTxt, shieldTxt }
            if type(recap.lastHealAgoSec) == "number" then
                parts[#parts + 1] = string.format("last heal %.1fs ago", recap.lastHealAgoSec)
            end
            out[#out + 1] = string.format("%s%s|r - %s",
                COL_RED, SmartTruncate(rName, 24), table.concat(parts, ", "))
        end
    end
    local totalDeaths = math.max(Num(enc.deathCount, 0), #recaps)
    if totalDeaths > #out then
        out[#out + 1] = string.format("%s(%d of %d deaths shown)|r", COL_GRAY, #out, totalDeaths)
    end
    return table.concat(out, "\n")
end

function K.FormatGapCalloutLines(enc, maxRows)
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local callouts = {}

    for name, msVal in pairs(enc.buffUptimeMs or {}) do
        local pct = math.min(100, (Num(msVal, 0) / denom) * 100)
        local drops = Num(enc.buffDropCount and enc.buffDropCount[name], 0)
        local rawMaxGap = Num(enc.buffMaxGapMs and enc.buffMaxGapMs[name], 0) / 1000
        local downSec = math.max(0, (denom - Num(msVal, 0)) / 1000)
        local maxGapSec = math.max(rawMaxGap, downSec)
        if pct < 85 or maxGapSec >= 1.5 or drops > 0 then
            local severity = (pct < 60 or maxGapSec >= 3.0) and 3 or ((pct < 80 or maxGapSec >= 1.5) and 2 or 1)
            local color = (severity == 3) and COL_RED or ((severity == 2) and COL_GOLD or COL_GRAY)
            table.insert(callouts, {
                sev = severity,
                gap = maxGapSec,
                line = string.format("%sBuff Gap:|r %s%s|r %.0f%% (%.1fs, %dd)", color, COL_WHT, name, pct, maxGapSec, drops),
            })
        end
    end

    local gapRole = enc.role or state.role or "healer"
    if gapRole ~= "healer" then
    for name, msVal in pairs(enc.debuffUptimeMs or {}) do
        local pct = math.min(100, (Num(msVal, 0) / denom) * 100)
        local drops = Num(enc.debuffDropCount and enc.debuffDropCount[name], 0)
        local rawMaxGap = Num(enc.debuffMaxGapMs and enc.debuffMaxGapMs[name], 0) / 1000
        local downSec = math.max(0, (denom - Num(msVal, 0)) / 1000)
        local maxGapSec = math.max(rawMaxGap, downSec)
        if pct < 85 or maxGapSec >= 1.5 or drops > 0 then
            local severity = (pct < 60 or maxGapSec >= 3.0) and 3 or ((pct < 80 or maxGapSec >= 1.5) and 2 or 1)
            local color = (severity == 3) and COL_RED or ((severity == 2) and COL_GOLD or COL_GRAY)
            table.insert(callouts, {
                sev = severity,
                gap = maxGapSec,
                line = string.format("%sDebuff Gap:|r %s%s|r %.0f%% (%.1fs, %dd)", color, COL_WHT, name, pct, maxGapSec, drops),
            })
        end
    end

    local tDrops = Num(enc.tauntDropCount, 0)
    local tMaxGap = Num(enc.tauntMaxGapMs, 0) / 1000
    if tDrops > 0 or tMaxGap > 15.5 then
        table.insert(callouts, {
            sev = 3,
            gap = tMaxGap,
            line = string.format("%sTaunt Refresh Gap:|r %d observed gap(s) >15.5s; max %.1fs", COL_RED, tDrops, tMaxGap),
        })
    end
    end

    table.sort(callouts, function(a, b)
        if a.sev == b.sev then return a.gap > b.gap end
        return a.sev > b.sev
    end)

    if #callouts == 0 then
        return COL_OK .. "No significant buff, debuff, or taunt gaps.|r"
    end
    local out = {}
    for i = 1, math.min(maxRows or 4, #callouts) do
        table.insert(out, callouts[i].line)
    end
    return table.concat(out, "\n")
end

function K.FormatDebuffAttributionLines(enc, maxRows)
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local rows = {}
    for dName, sMap in pairs(enc.debuffSourceStats or {}) do
        if type(sMap) == "table" then
            local selfPct = 0
            local extPct = 0
            local srcList = {}
            for _, st in pairs(sMap) do
                if type(st) == "table" then
                    local pct = math.min(100, (Num(st.uptimeMs, 0) / denom) * 100)
                    if st.isSelf then
                        selfPct = math.min(100, selfPct + pct)
                    else
                        extPct = math.min(100, extPct + pct)
                    end
                    table.insert(srcList, { label = st.label, pct = pct, apps = Num(st.apps, 0), isSelf = st.isSelf })
                end
            end
            table.sort(srcList, function(a, b) return a.pct > b.pct end)
            if (selfPct + extPct) > 100 then
                extPct = math.max(0, 100 - selfPct)
            end
            local topDesc = {}
            for i = 1, math.min(2, #srcList) do
                table.insert(topDesc, string.format("%s:%.0f%%(%d)", srcList[i].label, srcList[i].pct, srcList[i].apps))
            end
            if #topDesc > 0 then
                local srcText = table.concat(topDesc, ", ")
                local plainHeader = string.format("%-14s S:%.0f%% E:%.0f%%", tostring(dName), selfPct, extPct)
                local sep = ((#plainHeader + 1 + #srcText) > 44 or #plainHeader > 26) and "\n  " or " "
                table.insert(rows, {
                    total = selfPct + extPct,
                    line = string.format("%s%-14s|r S:%s%.0f%%|r E:%s%.0f%%|r%s%s", COL_WHT, dName, COL_OK, selfPct, COL_GOLD, extPct, sep, srcText),
                })
            end
        end
    end
    table.sort(rows, function(a, b) return a.total > b.total end)
    if #rows == 0 then
        return COL_GRAY .. "No target debuff attribution yet.|r"
    end
    local out = {}
    for i = 1, math.min(maxRows or 4, #rows) do
        table.insert(out, rows[i].line)
    end
    return table.concat(out, "\n")
end

function K.FormatChecklistWithGaps(enc, checklist, kind, isBuffGroup)
    local rows = {}
    for _, itemName in ipairs(checklist) do
        local _, selfPct, isActive, selfActive, drops = K.LookupEffectTiming(enc, kind, itemName)
        local dispPct = selfPct
        local grpTag = ""
        local onTag = ""
        if isBuffGroup then
            local grpAvgPct, coveredEver, groupSize, isSelfOnly = K.ComputeGroupBuffStats(enc, itemName, selfPct)
            grpTag = " " .. COL_GRAY .. "[" .. tostring(coveredEver) .. "/" .. tostring(groupSize) .. "]|r"
            if groupSize > 1 and coveredEver == 0 and selfPct > 0 then
                dispPct = 0
                onTag = " " .. COL_GOLD .. "[Self " .. string.format("%.0f%%", selfPct) .. "]|r"
            elseif isSelfOnly then
                dispPct = grpAvgPct
                onTag = " " .. COL_GOLD .. "[S]|r"
            else
                dispPct = grpAvgPct
                onTag = isActive and (" " .. COL_OK .. "[ON]|r") or ""
            end
        else
            onTag = isActive and (selfActive and (" " .. COL_OK .. "[S]|r") or (" " .. COL_OK .. "[ON]|r")) or ""
        end
        local statusColor = (dispPct >= 85) and COL_OK or ((dispPct >= 50) and COL_GOLD or COL_RED)
        local dropTag = (drops > 0) and string.format(" %s[x%d]|r", COL_GOLD, drops) or ""
        local shortItem = SmartTruncate(itemName, 16)
        table.insert(rows, string.format("%s%-16s|r %s%3.0f%%|r%s%s%s", COL_WHT, shortItem, statusColor, dispPct, dropTag, grpTag, onTag))
    end
    return table.concat(rows, "\n")
end

function K.FormatEffectTable(enc, kind, maxRows, includeGroupCoverage)
    local uptimeMap = (kind == "buff") and enc.buffUptimeMs or enc.debuffUptimeMs
    local activeMap = (kind == "buff") and enc.activeBuffInstances or enc.activeDebuffInstances
    local dropMap = (kind == "buff") and enc.buffDropCount or enc.debuffDropCount
    local gapMap = (kind == "buff") and enc.buffMaxGapMs or enc.debuffMaxGapMs
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local activeByName = {}
    local selfByName = {}
    if type(activeMap) == "table" then
        for _, entry in pairs(activeMap) do
            local n = type(entry) == "table" and entry.name or entry
            if n and n ~= "" then
                activeByName[n] = true
                if type(entry) == "table" and entry.isSelf then
                    selfByName[n] = true
                end
            end
        end
    end
    local items = {}
    if type(uptimeMap) == "table" then
        for name, ms in pairs(uptimeMap) do
            local selfPct = math.min(100, (Num(ms, 0) / denom) * 100)
            local drops = Num(dropMap and dropMap[name], 0)
            local rawMaxGap = Num(gapMap and gapMap[name], 0) / 1000
            local downSec = math.max(0, (denom - Num(ms, 0)) / 1000)
            local maxGapSec = math.max(rawMaxGap, downSec)
            local dispPct = selfPct
            local tag = ""
            local grp = ""
            if includeGroupCoverage and enc then
                local grpAvgPct, coveredEver, groupSize, isSelfOnly = K.ComputeGroupBuffStats(enc, name, selfPct)
                grp = " " .. COL_GRAY .. "[" .. tostring(coveredEver) .. "/" .. tostring(groupSize) .. "]|r"
                if groupSize > 1 and coveredEver == 0 and selfPct > 0 then
                    dispPct = 0
                    tag = " " .. COL_GOLD .. "[Self " .. string.format("%.0f%%", selfPct) .. "]|r"
                elseif isSelfOnly then
                    dispPct = grpAvgPct
                    tag = " " .. COL_GOLD .. "[S]|r"
                else
                    dispPct = grpAvgPct
                    tag = activeByName[name] and (" " .. COL_OK .. "[ON]|r") or ""
                end
            else
                tag = activeByName[name] and (selfByName[name] and (" " .. COL_OK .. "[S]|r") or (" " .. COL_OK .. "[ON]|r")) or ""
            end
            local gapInfo = (drops > 0 or (dispPct < 98 and maxGapSec >= 1.0)) and string.format(" %s(%dd/%.1fs)|r", COL_GRAY, drops, maxGapSec) or ""
            table.insert(items, { name = name, pct = dispPct, tag = tag, grp = grp, gapInfo = gapInfo })
        end
    end
    table.sort(items, function(a, b)
        if a.pct == b.pct then return a.name < b.name end
        return a.pct > b.pct
    end)
    if #items == 0 then
        return COL_GRAY .. "No tracked effects recorded yet.|r"
    end
    local lines = {}
    for i = 1, math.min(maxRows or 7, #items) do
        local shortN = SmartTruncate(items[i].name, 16)
        table.insert(lines, string.format("%s%-16s|r %s%3.0f%%|r%s%s%s", COL_WHT, shortN, COL_GOLD, items[i].pct, items[i].grp, items[i].gapInfo, items[i].tag))
    end
    return table.concat(lines, "\n")
end

-- Top 5-6 Healing & Shield Skills with Eff total, OH%, hit count, and HoT/Dir/Shd/Mix tag
function K.FormatTopHealSkills(enc, maxRows)
    local top = K.GetTopSkillsData(enc, maxRows or 6)
    if #top == 0 then
        return COL_GRAY .. "No healing or shield skills logged yet.|r"
    end
    local out = {}
    for _, sk in ipairs(top) do
        local shortName = ShortenSkillLabel(sk.name, 20)
        local tagCol = (sk.tag == "Shd") and COL_GOLD or ((sk.tag == "HoT") and COL_OK or COL_GRAY)
        table.insert(out, string.format("%s%-17s|r %s%s|r %s%.0f%%OH|r %s%s(%d)|r",
            COL_WHT, shortName,
            COL_WHT, K.FormatCompactNumber(sk.score),
            COL_GRAY, sk.ohPct,
            tagCol, sk.tag, sk.hits))
    end
    return table.concat(out, "\n")
end

function K.FormatSkillBreakdownLines(enc, mode, maxRows)
    if mode == "heal" then
        return K.FormatTopHealSkills(enc, maxRows or 6)
    end
    local list = {}
    for _, st in pairs(enc.skillStats or {}) do
        if type(st) == "table" then
            local blockedDmg = Num(st.blockedDmg, 0)
            local blockedHits = Num(st.blockedHits, 0)
            local dodgedHits = Num(st.dodgedHits, 0)
            local tauntHits = Num(st.tauntHits, 0)
            local debuffApps = Num(st.debuffApps, 0)
            local shields = Num(st.shields, 0)
            if blockedHits > 0 or dodgedHits > 0 or tauntHits > 0 or debuffApps > 0 or shields > 0 then
                local sName = tostring(st.name or "Unknown")
                local isPureEffect = (K.TARGET_DEBUFF_NAMES and K.TARGET_DEBUFF_NAMES[string.lower(sName)])
                    and blockedHits == 0 and dodgedHits == 0 and tauntHits == 0 and shields == 0
                if not isPureEffect then
                    local shortN = ShortenSkillLabel(sName, 21)
                    local score = blockedDmg + shields + (dodgedHits * 4000) + (tauntHits * 10000) + (debuffApps * 2500)
                    local statTxt
                    if shields > 0 and blockedHits == 0 and dodgedHits == 0 and tauntHits == 0 and debuffApps == 0 then
                        statTxt = string.format("%sAbsorbed: %s|r", COL_GOLD, K.FormatCompactNumber(shields))
                    else
                        statTxt = string.format("%sblk:%s|r ddg:%d t:%d d:%d", COL_GRAY, K.FormatCompactNumber(blockedDmg), dodgedHits, tauntHits, debuffApps)
                    end
                    table.insert(list, {
                        score = score,
                        text = string.format("%s%-21s|r %s", COL_WHT, shortN, statTxt),
                    })
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    if #list == 0 then
        return COL_GRAY .. "No tank/support actions logged yet.|r"
    end
    local out = {}
    for i = 1, math.min(maxRows or 6, #list) do
        table.insert(out, list[i].text)
    end
    return table.concat(out, "\n")
end

function K.BuildBuildDiagnosis(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local buffPct = math.min(100, (Num(enc.buffActiveTimeMs, 0) / activeMs) * 100)
    local debuffPct = math.min(100, (Num(enc.debuffActiveTimeMs, 0) / activeMs) * 100)
    local stmNet = Num(enc.staminaRegained, 0) - Num(enc.staminaSpent, 0)
    local magNet = Num(enc.magickaRegained, 0) - Num(enc.magickaSpent, 0)
    local mr = K.GetEncounterMitigationRates(enc)
    local ultWasteSec = Num(enc.timeAtFullUltMs, 0) / 1000
    local tauntDrops = Num(enc.tauntDropCount, 0)
    local ps = enc.playerStats or {}
    local peakPR = Num(ps.peakPhysResist, 0)

    if (enc.role or state.role) == "tank" then
        if not mr.hasSample and debuffPct == 0 then
            return COL_GRAY .. "Note: No incoming hits, dodges, or target debuffs yet.|r"
        elseif tauntDrops > 0 then
            return string.format("%sFlag:|r %d taunt refresh gap(s) >15.5s — check swaps.", COL_RED, tauntDrops)
        elseif peakPR > 0 and peakPR < 27000 then
            return string.format("%sFlag:|r Peak Phys Resist %s below 33.1k cap.", COL_GOLD, K.FormatCompactNumber(peakPR))
        elseif debuffPct < 75 and stmNet < 0 then
            return COL_RED .. "Flag:|r Debuff gap + stamina deficit."
        elseif debuffPct < 75 then
            return COL_GOLD .. "Flag:|r Target debuff uptime trailing."
        elseif ultWasteSec >= 8 then
            return string.format("%sFlag:|r Sat at max Ultimate for %.1fs — fire Horn/Colossus earlier.", COL_GOLD, ultWasteSec)
        elseif stmNet < -4000 and mr.blockRatePct < 35 then
            return COL_RED .. "Flag:|r Heavy stam drain with low block hit rate."
        end
        return COL_OK .. "Flag:|r Taunts, resists, block/dodge rates & debuffs look solid."
    else
        local modeTag = K.GetEncounterMode and K.GetEncounterMode(enc) or "4-Man"
        local lowKeyBuff, lowKeyPct, lowKeyRatio = nil, nil, nil
        if (modeTag == "4-Man" or modeTag == "12-Man") and K.LookupEffectTiming then
            local keyTargets = {
                { name = "Major Courage", target = (modeTag == "4-Man") and 65 or 80 },
                { name = "Minor Berserk", target = (modeTag == "4-Man") and 60 or 80 },
                { name = "Major Force",   target = (modeTag == "4-Man") and 20 or 40 },
            }
            for _, kt in ipairs(keyTargets) do
                local _, kp = K.LookupEffectTiming(enc, "buff", kt.name)
                local rawP = math.max(0, math.min(100, Num(kp, 0)))
                if K.ComputeGroupBuffStats then
                    local grpAvg, coveredEver, grpSize = K.ComputeGroupBuffStats(enc, kt.name, rawP)
                    if grpSize > 1 and coveredEver > 0 then
                        rawP = math.max(0, math.min(100, Num(grpAvg, rawP)))
                    end
                end
                local ratio = rawP / kt.target
                if rawP < kt.target and (not lowKeyRatio or ratio < lowKeyRatio) then
                    lowKeyBuff = kt.name
                    lowKeyPct = rawP
                    lowKeyRatio = ratio
                end
            end
        end
        if buffPct < 75 then
            return COL_GOLD .. "Flag:|r Support buff uptime has gaps; overheal is context."
        elseif lowKeyBuff then
            local tip = (lowKeyBuff == "Major Courage") and "check SPC/Olorime uptime"
                or ((lowKeyBuff == "Minor Berserk") and "check Combat Prayer & stack"
                or "check Horn/Saxhleel timing")
            return string.format("%sFlag:|r %s at %.0f%% — %s.", COL_GOLD, lowKeyBuff, lowKeyPct, tip)
        elseif ultWasteSec >= 8 then
            return string.format("%sFlag:|r Sat at max Ultimate for %.1fs — cast Horn/Barrier sooner.", COL_GOLD, ultWasteSec)
        elseif magNet < -6000 then
            return COL_RED .. "Flag:|r Net magicka deficit — check sustain."
        end
        return COL_OK .. "Flag:|r Healing, buffs, Ult pacing & mag sustain look steady."
    end
end

function K.FormatBossBestProgress(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local hasBoss = tostring(enc.bossName or "") ~= ""
    local duration = Num(enc.activeTimeMs, 0) / 1000
    if not hasBoss or duration < 20 then
        return COL_GRAY .. "Boss best: requires a named boss and 20s+; grade uses tracked checklist uptime.|r"
    end
    local currentPct, currentGrade = K.GetTrackedCoverageSummary(enc)
    local best = K.GetBossBestRecord(enc)
    if not best then
        return string.format("%sCoverage:|r %s %.0f%%  %sBest:|r first qualifying pull saves on completion.",
            COL_GRAY, currentGrade, currentPct, COL_GRAY)
    end
    local bestPct = Num(best.coveragePct, 0)
    local bestGrade = K.GetTrackedCoverageGrade(bestPct)
    local delta = currentPct - bestPct
    local deltaColor = (delta >= 0) and COL_OK or COL_RED
    return string.format("%sCoverage:|r %s %.0f%%  %sBest:|r %s %.0f%% (%s%+.0f%%)|r",
        COL_GRAY, currentGrade, currentPct, COL_GRAY, bestGrade, bestPct, deltaColor, delta)
end

function K.FormatBossBestEffectLines(enc, showBest)
    enc = K.SanitizeEncounterSnapshot(enc)
    if tostring(enc.bossName or "") == "" or Num(enc.activeTimeMs, 0) < 20000 then
        return COL_GRAY .. "Requires a named boss and 20s+ encounter.|r"
    end
    local currentPct, currentGrade, currentUptimes, checklist = K.GetTrackedCoverageSummary(enc)
    local record = K.GetBossBestRecord(enc)
    if showBest and not record then return COL_GRAY .. "No qualifying best pull saved yet.|r" end
    local values = showBest and (record.checklistUptimes or {}) or currentUptimes
    local lines = {}
    if showBest then
        lines[#lines + 1] = string.format("%sBest tracked grade:|r %s %.0f%% (%.0fs)", COL_GOLD,
            K.GetTrackedCoverageGrade(Num(record.coveragePct, 0)), Num(record.coveragePct, 0), Num(record.durationSec, 0))
    else
        lines[#lines + 1] = string.format("%sCurrent tracked grade:|r %s %.0f%%", COL_GRAY, currentGrade, currentPct)
    end
    local modeTag = K.GetEncounterMode and K.GetEncounterMode(enc) or "4-Man"
    local roleName = (K.InferEffectiveRole and K.InferEffectiveRole(enc)) or enc.role or state.role or "healer"
    local _, chkKind = K.GetActiveChecklist(modeTag, roleName)
    for _, name in ipairs(checklist) do
        local lName = string.lower(tostring(name or ""))
        local isCastSkill = (lName == "combat prayer" or lName == "energy orb" or lName == "necrotic orb" or lName == "healing orb" or lName == "radiating regeneration")
        if chkKind == "buff" and isCastSkill then
            if showBest then
                local bestKey = (lName == "necrotic orb" or lName == "healing orb") and "energy orb" or lName
                local bestSk = record and type(record.checklistSkillCounts) == "table" and record.checklistSkillCounts[bestKey] or nil
                local bestVal = Num(values[name], 0)
                if type(bestSk) == "table" and Num(bestSk.casts, 0) > 0 then
                    lines[#lines + 1] = string.format("%s: %dc / %dh", name, Num(bestSk.casts, 0), Num(bestSk.hits, 0))
                elseif type(bestSk) == "table" and Num(bestSk.hits, 0) > 0 then
                    lines[#lines + 1] = string.format("%s: %dh", name, Num(bestSk.hits, 0))
                elseif bestVal >= 99 then
                    lines[#lines + 1] = string.format("%s: Cast (active)", name)
                else
                    lines[#lines + 1] = string.format("%s: %.0f%%", name, bestVal)
                end
            else
                local skCasts, skHits = 0, 0
                for skName, sk in pairs(enc.skillStats or {}) do
                    local sl = string.lower(tostring(skName or ""))
                    local match = (sl == lName) or (lName == "energy orb" and (sl == "necrotic orb" or sl == "healing orb"))
                    if match and type(sk) == "table" then
                        skCasts = skCasts + Num(sk.casts, 0)
                        skHits = skHits + Num(sk.healTicks, 0)
                    end
                end
                if skCasts > 0 then
                    lines[#lines + 1] = string.format("%s: %dc / %dh", name, skCasts, skHits)
                elseif skHits > 0 then
                    lines[#lines + 1] = string.format("%s: %dh", name, skHits)
                elseif Num(values[name], 0) == 0 and K.IsSkillSlottedOnPlayerBars and not K.IsSkillSlottedOnPlayerBars(name) then
                    lines[#lines + 1] = string.format("%s%s: [NS]|r", COL_GRAY, name)
                else
                    lines[#lines + 1] = string.format("%s: %.0f%%", name, Num(values[name], 0))
                end
            end
        else
            local pct = Num(values[name], 0)
            if not showBest and chkKind == "buff" and K.ComputeGroupBuffStats then
                local _, selfPct = K.LookupEffectTiming(enc, "buff", name)
                local grpAvgPct, coveredEver, grpSize = K.ComputeGroupBuffStats(enc, name, selfPct)
                if grpSize > 1 and coveredEver > 0 then
                    pct = grpAvgPct
                elseif grpSize <= 1 then
                    pct = selfPct
                end
            end
            lines[#lines + 1] = string.format("%s: %.0f%%", name, pct)
        end
    end
    return table.concat(lines, "\n")
end

local function ColorByThreshold(pct, goodThreshold, warnThreshold)
    local p = Num(pct, 0)
    if p >= goodThreshold then
        return COL_OK .. string.format("%.0f%%", p) .. "|r"
    elseif p >= warnThreshold then
        return COL_GOLD .. string.format("%.0f%%", p) .. "|r"
    else
        return COL_RED .. string.format("%.0f%%", p) .. "|r"
    end
end

local function ColorByInverseThreshold(pct, goodMax, warnMax)
    local p = Num(pct, 0)
    if p <= goodMax then
        return COL_OK .. string.format("%.0f%%", p) .. "|r"
    elseif p <= warnMax then
        return COL_GOLD .. string.format("%.0f%%", p) .. "|r"
    else
        return COL_RED .. string.format("%.0f%%", p) .. "|r"
    end
end

local function StyleBackdrop(ctrl, r, g, b, a, er, eg, eb, ea, edgeWidth)
    if not ctrl then return end
    if ctrl.SetCenterTexture then
        ctrl:SetCenterTexture("")
    end
    if ctrl.SetEdgeTexture then
        ctrl:SetEdgeTexture("", 1, 1, edgeWidth or 1, 0)
    end
    if ctrl.SetInsets then
        ctrl:SetInsets(0, 0, 0, 0)
    end
    if ctrl.SetCenterColor then
        ctrl:SetCenterColor(r, g, b, a)
    end
    if ctrl.SetEdgeColor then
        ctrl:SetEdgeColor(er or 0.88, eg or 0.70, eb or 0.16, ea or 0.88)
    end
end

-- KoS signature refined obsidian / antique-gold / crimson theme (zero external textures)
function K.ApplyThemeColors()
    StyleBackdrop(KoS_SupportTracker_LiveHUD_BG, 0.05, 0.05, 0.07, 0.93, 0.88, 0.70, 0.16, 0.90, 2)
    StyleBackdrop(KoS_SupportTracker_LiveHUD_TopRule, 0.66, 0.00, 0.01, 0.95, 0.66, 0.00, 0.01, 0.0, 1)
    StyleBackdrop(KoS_SupportTracker_SummaryCard_BG, 0.05, 0.05, 0.07, 0.94, 0.88, 0.70, 0.16, 0.90, 2)
    StyleBackdrop(KoS_SupportTracker_SummaryCard_TopRule, 0.66, 0.00, 0.01, 0.95, 0.66, 0.00, 0.01, 0.0, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_BG, 0.05, 0.05, 0.07, 0.94, 0.88, 0.70, 0.16, 0.92, 2)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_TopRule, 0.66, 0.00, 0.01, 0.95, 0.66, 0.00, 0.01, 0.0, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_HeaderBG, 0.08, 0.08, 0.11, 0.92, 0.88, 0.70, 0.16, 0.42, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_TabBarBG, 0.07, 0.07, 0.10, 0.92, 0.88, 0.70, 0.16, 0.34, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_HistoryBG, 0.07, 0.07, 0.10, 0.90, 0.66, 0.00, 0.01, 0.38, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_FightBrowserBtn_BG, 0.14, 0.12, 0.09, 0.92, 0.88, 0.70, 0.16, 0.65, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_BossFilterBtn_BG, 0.13, 0.10, 0.10, 0.92, 0.66, 0.00, 0.01, 0.68, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_CmpTargetBtn_BG, 0.13, 0.10, 0.10, 0.92, 0.88, 0.70, 0.16, 0.68, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_Col1BG, 0.07, 0.07, 0.09, 0.88, 0.44, 0.39, 0.28, 0.46, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_Col2BG, 0.07, 0.07, 0.09, 0.88, 0.44, 0.39, 0.28, 0.46, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_Col3BG, 0.07, 0.07, 0.09, 0.88, 0.44, 0.39, 0.28, 0.46, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_FooterBG, 0.08, 0.08, 0.11, 0.92, 0.88, 0.70, 0.16, 0.36, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_HudModeBtn_BG, 0.13, 0.11, 0.09, 0.92, 0.88, 0.70, 0.16, 0.55, 1)
    StyleBackdrop(KoS_SupportTracker_FightBrowser_BG, 0.05, 0.05, 0.07, 0.96, 0.88, 0.70, 0.16, 0.92, 2)
    StyleBackdrop(KoS_SupportTracker_FightBrowser_TopRule, 0.66, 0.00, 0.01, 0.95, 0.66, 0.00, 0.01, 0.0, 1)
    StyleBackdrop(KoS_SupportTracker_FightBrowser_HeaderRowBG, 0.10, 0.10, 0.13, 0.95, 0.88, 0.70, 0.16, 0.40, 1)
    StyleBackdrop(KoS_SupportTracker_FightBrowser_PrevPageBtn_BG, 0.11, 0.11, 0.14, 0.92, 0.88, 0.70, 0.16, 0.50, 1)
    StyleBackdrop(KoS_SupportTracker_FightBrowser_NextPageBtn_BG, 0.11, 0.11, 0.14, 0.92, 0.88, 0.70, 0.16, 0.50, 1)
    StyleBackdrop(KoS_SupportTracker_FightBrowser_BossOnlyBtn_BG, 0.11, 0.11, 0.14, 0.92, 0.88, 0.70, 0.16, 0.50, 1)
    StyleBackdrop(KoS_SupportTracker_FightBrowser_ClearTrashBtn_BG, 0.14, 0.08, 0.09, 0.92, 0.79, 0.05, 0.05, 0.60, 1)
    StyleBackdrop(KoS_SupportTracker_DiscordModal_BG, 0.05, 0.05, 0.07, 0.96, 0.88, 0.70, 0.16, 0.92, 2)
    StyleBackdrop(KoS_SupportTracker_DiscordModal_TopRule, 0.66, 0.00, 0.01, 0.95, 0.66, 0.00, 0.01, 0.0, 1)
    -- v3.5.0 Incoming & Timeline Panels
    StyleBackdrop(KoS_SupportTracker_DetailWindow_IncomingHost_LeftBG, 0.07, 0.07, 0.09, 0.90, 0.44, 0.39, 0.28, 0.46, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_IncomingHost_ColBarBG, 0.11, 0.10, 0.13, 0.95, 0.88, 0.70, 0.16, 0.36, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_IncomingHost_RightTopBG, 0.07, 0.07, 0.09, 0.90, 0.44, 0.39, 0.28, 0.46, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_IncomingHost_RightBotBG, 0.07, 0.07, 0.09, 0.90, 0.66, 0.00, 0.01, 0.50, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_TimelineHost_Chart1BG, 0.07, 0.07, 0.09, 0.90, 0.36, 0.56, 0.44, 0.46, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_TimelineHost_Chart2BG, 0.07, 0.07, 0.09, 0.90, 0.66, 0.00, 0.01, 0.46, 1)
    StyleBackdrop(KoS_SupportTracker_DetailWindow_TimelineHost_Chart3BG, 0.07, 0.07, 0.09, 0.90, 0.88, 0.70, 0.16, 0.46, 1)
end

local function UpdateTabLabels()
    local tabs = {
        { ctrl = "KoS_SupportTracker_DetailWindow_TabOverviewBtn_Label", key = "overview", text = "Overview" },
        { ctrl = "KoS_SupportTracker_DetailWindow_TabHealerBtn_Label", key = "healer", text = "Healer" },
        { ctrl = "KoS_SupportTracker_DetailWindow_TabTankBtn_Label", key = "tank", text = "Tank" },
        { ctrl = "KoS_SupportTracker_DetailWindow_TabGroupBtn_Label", key = "group", text = "Group" },
        { ctrl = "KoS_SupportTracker_DetailWindow_TabIncomingBtn_Label", key = "incoming", text = "Incoming" },
        { ctrl = "KoS_SupportTracker_DetailWindow_TabTimelineBtn_Label", key = "timeline", text = "Timeline" },
        { ctrl = "KoS_SupportTracker_DetailWindow_TabSkillsBtn_Label", key = "skills", text = "Skills" },
        { ctrl = "KoS_SupportTracker_DetailWindow_TabCompareBtn_Label", key = "compare", text = "Compare" },
    }
    for _, t in ipairs(tabs) do
        local lbl = _G[t.ctrl]
        if lbl then
            if state.consoleTab == t.key then
                lbl:SetText(COL_GOLD .. "[" .. t.text .. "]|r")
            else
                lbl:SetText(COL_GRAY .. t.text .. "|r")
            end
        end
    end
    if KoS_SupportTracker_DetailWindow_ClearBtn_Label then
        KoS_SupportTracker_DetailWindow_ClearBtn_Label:SetText(COL_RED .. "Clear Fights|r")
    end
    if KoS_SupportTracker_DetailWindow_ExportBtn_Label then
        KoS_SupportTracker_DetailWindow_ExportBtn_Label:SetText(COL_GOLD .. "Export Log|r")
    end
    if KoS_SupportTracker_DetailWindow_DiscordBtn_Label then
        KoS_SupportTracker_DetailWindow_DiscordBtn_Label:SetText(COL_OK .. "Discord Copy|r")
    end
end

function K.ComputeMetricsForEncounter(enc, isLive, isFrozenLast, roleOverride)
    enc = K.SanitizeEncounterSnapshot(enc)
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local elapsedSec = math.max(1, activeMs / 1000)
    local modeTag = isLive and K.DetectModeProfile() or K.GetEncounterMode(enc)
    local modeShort = K.GetModeShortTag(modeTag)
    local activeRole = roleOverride or (K.InferEffectiveRole and K.InferEffectiveRole(enc)) or (isLive and state.role or (enc.role or state.role))

    local selfEff = Num(enc.selfEffectiveHealing, 0)
    local allyEff = Num(enc.groupEffectiveHealing, 0)
    local totalSplit = math.max(1, selfEff + allyEff)
    local selfPct = (selfEff / totalSplit) * 100
    local allyPct = (allyEff / totalSplit) * 100
    local magNet = Num(enc.magickaRegained, 0) - Num(enc.magickaSpent, 0)
    local stmNet = Num(enc.staminaRegained, 0) - Num(enc.staminaSpent, 0)
    local ultInPerSec = Num(enc.ultimateGained, 0) / elapsedSec
    local ultOutPerSec = Num(enc.ultimateSpent, 0) / elapsedSec
    local ultWasteSec = Num(enc.timeAtFullUltMs, 0) / 1000
    local mr = K.GetEncounterMitigationRates(enc)

    if modeTag == "PvP" and activeRole == "healer" then
        local rawHeal = Num(enc.rawHealing, 0)
        local effHeal = Num(enc.effectiveHealing, 0)
        local hps = effHeal / elapsedSec
        local overhealVal = Num(enc.overhealing, math.max(0, rawHeal - effHeal))
        local overhealPct = (rawHeal > 0) and math.max(0, math.min(100, (overhealVal / rawHeal) * 100)) or 0
        local shdTotal = Num(enc.shieldedTotal, 0)
        return {
            modeTag = COL_RED .. "[" .. modeShort .. "]|r",
            tag = (isFrozenLast and (COL_RED .. "LAST|r ") or "") .. COL_GOLD .. "HEAL|r",
            s1Label = "HPS",
            s1Val = COL_WHT .. K.FormatCompactNumber(hps) .. "/s|r",
            s2Label = "OH",
            s2Val = COL_GRAY .. string.format("%.0f%%", overhealPct) .. "|r",
            s3Label = "SHD",
            s3Val = COL_GOLD .. K.FormatCompactNumber(shdTotal) .. "|r",
            s4Label = "CLN",
            s4Val = COL_WHT .. tostring(Num(enc.purgeCount, 0)) .. "|r/" .. tostring(Num(enc.ccBreakCount, 0)),
            summaryTitle = string.format("%sKoS|r %s[PvP] HEALER|r %s(%.1fs)|r", COL_CRIMSON, COL_WHT, COL_GRAY, elapsedSec),
            line1 = COL_GRAY .. enc.label .. "|r",
            line2 = string.format("%sEff HPS:|r %s%.0f/s|r  %sSelf/Ally:|r %.0f%%/%.0f%%  %sShd:|r %s",
                COL_GRAY, COL_WHT, hps, COL_GRAY, selfPct, allyPct, COL_GRAY, K.FormatCompactNumber(shdTotal)),
            line3 = string.format("%sPurges:|r %d  %sBF:|r %d  %sMag:|r %+.0f/s  %sStm:|r %+.0f/s  %sUlt:|r +%.2f/s",
                COL_GRAY, Num(enc.purgeCount, 0), COL_GRAY, Num(enc.ccBreakCount, 0),
                COL_GRAY, magNet / elapsedSec, COL_GRAY, stmNet / elapsedSec, COL_GRAY, ultInPerSec),
            deltaLine = K.FormatDeltaColored(enc),
            note = K.BuildBuildDiagnosis(enc),
        }
    elseif activeRole == "tank" then
        local debuffPct = math.min(100, (Num(enc.debuffActiveTimeMs, 0) / activeMs) * 100)
        local incTotal = mr.incTotal
        local shdTotal = mr.shdDmg
        local ps = enc.playerStats or {}
        local resPhys = Num(ps.peakPhysResist, 0)
        local ultCol = (ultWasteSec >= 5) and COL_RED or COL_GOLD
        return {
            modeTag = COL_GOLD .. "[" .. modeShort .. "]|r",
            tag = (isFrozenLast and (COL_GOLD .. "LAST|r ") or "") .. COL_RED .. "TANK|r",
            s1Label = "DBF",
            s1Val = ColorByThreshold(debuffPct, 85, 65),
            s2Label = "BLK",
            s2Val = mr.hasSample and ColorByThreshold(mr.blockRatePct, 65, 35) or (COL_GRAY .. "--|r"),
            s3Label = "TAUNT",
            s3Val = COL_WHT .. tostring(Num(enc.tauntHits, 0)) .. "|r" .. ((Num(enc.tauntDropCount, 0) > 0) and (COL_RED .. "(" .. tostring(enc.tauntDropCount) .. "g)|r") or ""),
            s4Label = "ULT",
            s4Val = ultCol .. string.format("+%.1f/s", ultInPerSec) .. "|r",
            summaryTitle = string.format("%sKoS|r %s[%s] TANK|r %s(%.1fs)|r", COL_CRIMSON, COL_WHT, modeTag, COL_GRAY, elapsedSec),
            line1 = COL_GRAY .. enc.label .. "|r",
            line2 = string.format("%sDebuff:|r %.1f%%  %sBlock:|r %.0f%% (%d)  %sDodge:|r %.0f%% (%d)  %sUlt:|r +%.2f/-%.2f/s",
                COL_GRAY, debuffPct, COL_GRAY, mr.blockRatePct, mr.blkHits,
                COL_GRAY, mr.dodgeRatePct, mr.ddgHits, COL_GRAY, ultInPerSec, ultOutPerSec),
            line3 = string.format("%sTaunts:|r %d (%dg)  %sTaken/s:|r %s  %sShd:|r %s  %sPeakPR:|r %s",
                COL_GRAY, Num(enc.tauntHits, 0), Num(enc.tauntDropCount, 0),
                COL_GRAY, K.FormatCompactNumber(incTotal / elapsedSec),
                COL_GRAY, K.FormatCompactNumber(shdTotal),
                COL_GRAY, (resPhys > 0) and K.FormatCompactNumber(resPhys) or "--"),
            deltaLine = K.FormatDeltaColored(enc),
            note = K.BuildBuildDiagnosis(enc),
        }
    else
        local rawHeal = Num(enc.rawHealing, 0)
        local effHeal = Num(enc.effectiveHealing, 0)
        local overhealVal = Num(enc.overhealing, math.max(0, rawHeal - effHeal))
        local hps = effHeal / elapsedSec
        local overhealPct = (rawHeal > 0) and math.max(0, math.min(100, (overhealVal / rawHeal) * 100)) or 0
        local s1Label = (modeTag == "Solo") and "SHD" or "ALLY"
        local s1Val = (modeTag == "Solo")
            and (COL_GOLD .. K.FormatCompactNumber(Num(enc.shieldedTotal, 0)) .. "|r")
            or (COL_WHT .. K.FormatCompactNumber(allyEff / elapsedSec) .. "/s|r")
        local ultCol = (ultWasteSec >= 5) and COL_RED or COL_GOLD
        return {
            modeTag = COL_GOLD .. "[" .. modeShort .. "]|r",
            tag = (isFrozenLast and (COL_RED .. "LAST|r ") or "") .. COL_GOLD .. "HEAL|r",
            s1Label = s1Label,
            s1Val = s1Val,
            s2Label = "HPS",
            s2Val = COL_WHT .. K.FormatCompactNumber(hps) .. "/s|r",
            s3Label = "OH",
            s3Val = COL_GRAY .. string.format("%.0f%%", overhealPct) .. "|r",
            s4Label = "ULT",
            s4Val = ultCol .. string.format("+%.1f/s", ultInPerSec) .. "|r",
            summaryTitle = string.format("%sKoS|r %s[%s] HEALER|r %s(%.1fs)|r", COL_CRIMSON, COL_WHT, modeTag, COL_GRAY, elapsedSec),
            line1 = COL_GRAY .. enc.label .. "|r",
            line2 = string.format("%sAlly HPS:|r %.0f/s  %sEff HPS:|r %.0f/s  %sOH:|r %.1f%%  %sMag:|r %+.0f/s",
                COL_GRAY, allyEff / elapsedSec, COL_GRAY, hps, COL_GRAY, overhealPct, COL_GRAY, magNet / elapsedSec),
            line3 = string.format("%sSelf/Ally:|r %s (%.0f%%) / %s (%.0f%%)  %sUlt:|r +%.2f/-%.2f/s (%d)",
                COL_GRAY, K.FormatCompactNumber(selfEff), selfPct, K.FormatCompactNumber(allyEff), allyPct,
                COL_GRAY, ultInPerSec, ultOutPerSec, Num(enc.ultimateCasts, 0)),
            deltaLine = K.FormatDeltaColored(enc),
            note = K.BuildBuildDiagnosis(enc),
        }
    end
end

local function FormatRecentFightsStrip()
    if KoS_SupportTracker_DetailWindow_PrevFightBtn_Label then
        KoS_SupportTracker_DetailWindow_PrevFightBtn_Label:SetText(COL_GOLD .. "< Prev Fight|r")
    end
    if KoS_SupportTracker_DetailWindow_NextFightBtn_Label then
        KoS_SupportTracker_DetailWindow_NextFightBtn_Label:SetText(COL_GOLD .. "Next Fight >|r")
    end
    if KoS_SupportTracker_DetailWindow_LiveFightBtn_Label then
        KoS_SupportTracker_DetailWindow_LiveFightBtn_Label:SetText(COL_OK .. "Live|r")
    end
    if KoS_SupportTracker_DetailWindow_FightBrowserBtn_Label then
        KoS_SupportTracker_DetailWindow_FightBrowserBtn_Label:SetText(string.format("%sFights (%d/%d)|r", COL_GOLD, #state.encounters, K.MAX_SAVED_FIGHTS or 50))
    end
    if #state.encounters == 0 then
        return COL_GRAY .. "Saved Fights: None yet — finish a fight to cycle history & deltas.|r"
    end
    local function ShortFightLabel(label, maxNameLen)
        local raw = tostring(label or "Fight")
        local mode = K.ExtractModeFromLabel(raw)
        local nameOnly = raw
        if mode then
            nameOnly = string.gsub(raw, "%s*%[" .. mode:gsub("%-", "%%-") .. "%]%s*", " ")
            nameOnly = string.gsub(nameOnly, "%s+", " ")
            nameOnly = string.gsub(nameOnly, "^%s+", "")
            nameOnly = string.gsub(nameOnly, "%s+$", "")
        end
        if string.len(nameOnly) > maxNameLen then
            nameOnly = string.sub(nameOnly, 1, maxNameLen - 3) .. "..."
        end
        if mode then
            return nameOnly .. " [" .. mode .. "]"
        end
        return nameOnly
    end
    local parts = {}
    local maxShown = 2
    local startIdx = math.max(1, #state.encounters - (maxShown - 1))
    for i = startIdx, #state.encounters do
        local e = K.SanitizeEncounterSnapshot(state.encounters[i])
        state.encounters[i] = e
        local selectedMark = (state.selectedEncounterIndex == i) and (COL_OK .. "*|r") or ""
        local rawLbl = (K.NormalizeEncounterLabelMode and K.GetEncounterMode) and K.NormalizeEncounterLabelMode(e.label, K.GetEncounterMode(e)) or tostring(e.label or "Fight")
        local pNum = string.match(rawLbl, "%- P(%d+)") or string.match(rawLbl, "%- Phase (%d+)")
        local dispShort
        if pNum then
            local baseName = string.gsub(rawLbl, "%s*%[.-%]", "")
            baseName = string.gsub(baseName, "%s*%-%s*P%d+.*$", "")
            baseName = string.gsub(baseName, "%s*%-%s*Phase %d+.*$", "")
            local firstWord = string.match(baseName, "^(%S+)") or baseName
            dispShort = string.format("%s P%s", SmartTruncate(firstWord, 12), pNum)
        else
            dispShort = ShortFightLabel(rawLbl, 18)
        end
        table.insert(parts, string.format("%s%s%s|r (%.0fs)", selectedMark, COL_GOLD, dispShort, math.max(1, Num(e.activeTimeMs, 0) / 1000)))
    end
    return table.concat(parts, "  /  ")
end

local function ApplyDetailTabLayout()
    local isGroup = state.consoleTab == "group"
    if state.detailGroupLayout == isGroup then return end
    -- Six roster entries use two text lines apiece. Give those columns room
    -- while shrinking the lower placeholder area; restore standard heights
    -- when leaving the Group tab.
    local rosterHeight, lowerHeight = isGroup and 166 or 180, isGroup and 166 or 152
    KoS_SupportTracker_DetailWindow_Row1:SetDimensions(286, rosterHeight)
    KoS_SupportTracker_DetailWindow_Row2:SetDimensions(286, lowerHeight)
    KoS_SupportTracker_DetailWindow_Row3:SetDimensions(278, rosterHeight)
    KoS_SupportTracker_DetailWindow_Row4:SetDimensions(278, lowerHeight)
    state.detailGroupLayout = isGroup
end


-- ============================================================================
-- v3.4.0 VISUAL UPTIME BARS (NATIVE CT_BACKDROP + REAL ESO ICONS, ZERO DEPS)
-- ============================================================================
local barPools = {}

local function GetBarFillRGBA(pct)
    local p = Num(pct, 0)
    if p >= 85 then return 0.24, 0.56, 0.40, 0.58 end
    if p >= 60 then return 0.88, 0.70, 0.16, 0.55 end
    return 0.66, 0.00, 0.01, 0.58
end

local function EnsureBarPool(poolKey, parentCtrl, anchorTopCtrl, width, maxRows, rowH, gapY)
    local pool = barPools[poolKey]
    if pool then return pool end
    if not WINDOW_MANAGER or not parentCtrl or not anchorTopCtrl then return nil end
    pool = { rows = {}, width = width, rowH = rowH or 19, gapY = gapY or 2 }
    barPools[poolKey] = pool
    for i = 1, maxRows do
        local rowName = "KoS_ST_Bar_" .. poolKey .. "_" .. tostring(i)
        local bg = WINDOW_MANAGER:CreateControl(rowName, parentCtrl, CT_BACKDROP)
        bg:SetDimensions(width, pool.rowH)
        if i == 1 then
            bg:SetAnchor(TOPLEFT, anchorTopCtrl, BOTTOMLEFT, 0, 5)
        else
            bg:SetAnchor(TOPLEFT, pool.rows[i - 1].bg, BOTTOMLEFT, 0, pool.gapY)
        end
        StyleBackdrop(bg, 0.11, 0.11, 0.14, 0.72, 0.28, 0.26, 0.22, 0.48, 1)
        bg:SetHidden(true)

        local fill = WINDOW_MANAGER:CreateControl(rowName .. "_Fill", bg, CT_BACKDROP)
        fill:SetAnchor(TOPLEFT, bg, TOPLEFT, 1, 1)
        fill:SetDimensions(1, pool.rowH - 2)
        StyleBackdrop(fill, 0.24, 0.56, 0.40, 0.58, 0, 0, 0, 0, 1)

        local icon = WINDOW_MANAGER:CreateControl(rowName .. "_Icon", bg, CT_TEXTURE)
        icon:SetDimensions(pool.rowH - 3, pool.rowH - 3)
        icon:SetAnchor(LEFT, bg, LEFT, 2, 0)
        icon:SetDrawLayer(DL_OVERLAY)

        local valW = (width >= 300) and 128 or 100
        local nameLbl = WINDOW_MANAGER:CreateControl(rowName .. "_Name", bg, CT_LABEL)
        nameLbl:SetFont("ZoFontGameSmall")
        nameLbl:SetAnchor(LEFT, icon, RIGHT, 4, 0)
        nameLbl:SetDimensions(math.max(88, width - valW - 28), pool.rowH)
        nameLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        nameLbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        nameLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        nameLbl:SetDrawLayer(DL_OVERLAY)

        local valLbl = WINDOW_MANAGER:CreateControl(rowName .. "_Val", bg, CT_LABEL)
        valLbl:SetFont("ZoFontGameSmall")
        valLbl:SetAnchor(RIGHT, bg, RIGHT, -5, 0)
        valLbl:SetDimensions(valW, pool.rowH)
        valLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        valLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        valLbl:SetDrawLayer(DL_OVERLAY)

        local rowRef = { bg = bg, fill = fill, icon = icon, nameLbl = nameLbl, valLbl = valLbl, tooltipLines = nil }
        bg:SetMouseEnabled(true)
        bg:SetHandler("OnMouseEnter", function()
            if rowRef.tooltipLines and #rowRef.tooltipLines > 0 and InitializeTooltip then
                InitializeTooltip(InformationTooltip, bg, RIGHT, -6, 0)
                for _, tLine in ipairs(rowRef.tooltipLines) do
                    InformationTooltip:AddLine(tLine, "ZoFontGameSmall")
                end
            end
        end)
        bg:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
        pool.rows[i] = rowRef
    end
    return pool
end

local function HideBarPool(poolKey, fallbackLabelCtrl)
    local pool = barPools[poolKey]
    if pool then
        for i = 1, #pool.rows do
            pool.rows[i].bg:SetHidden(true)
        end
    end
    if fallbackLabelCtrl then
        fallbackLabelCtrl:SetHidden(false)
    end
end

local function HideAllBarPools()
    HideBarPool("col1_bot", KoS_SupportTracker_DetailWindow_Row2)
    HideBarPool("col2_top", KoS_SupportTracker_DetailWindow_Row3)
    HideBarPool("col3_top", KoS_SupportTracker_DetailWindow_Row5)
    HideBarPool("col3_bot", KoS_SupportTracker_DetailWindow_Row6)
end

local function RenderBarPool(poolKey, parentCtrl, anchorTopCtrl, width, maxRows, rowH, gapY, items, fallbackLabelCtrl)
    if not items or #items == 0 then
        HideBarPool(poolKey, fallbackLabelCtrl)
        return false
    end
    local pool = EnsureBarPool(poolKey, parentCtrl, anchorTopCtrl, width, maxRows, rowH, gapY)
    if not pool then
        if fallbackLabelCtrl then fallbackLabelCtrl:SetHidden(false) end
        return false
    end
    if fallbackLabelCtrl then
        fallbackLabelCtrl:SetHidden(true)
    end
    local shown = math.min(#items, #pool.rows)
    for i = 1, #pool.rows do
        local r = pool.rows[i]
        if i <= shown then
            local it = items[i]
            local pct = math.max(0, math.min(100, Num(it.pct, 0)))
            local fillW = math.max(2, math.floor((pool.width - 2) * (pct / 100) + 0.5))
            if pct <= 0.1 then
                r.fill:SetHidden(true)
            else
                r.fill:SetHidden(false)
                r.fill:SetDimensions(fillW, pool.rowH - 2)
                local fr, fg, fb, fa = GetBarFillRGBA(it.colorPct or pct)
                if it.customColor then
                    fr, fg, fb, fa = it.customColor[1], it.customColor[2], it.customColor[3], it.customColor[4]
                end
                r.fill:SetCenterColor(fr, fg, fb, fa)
            end
            if it.icon and it.icon ~= "" then
                r.icon:SetTexture(it.icon)
                r.icon:SetHidden(false)
                r.nameLbl:ClearAnchors()
                r.nameLbl:SetAnchor(LEFT, r.icon, RIGHT, 4, 0)
            else
                r.icon:SetHidden(true)
                r.nameLbl:ClearAnchors()
                r.nameLbl:SetAnchor(LEFT, r.bg, LEFT, 6, 0)
            end
            r.nameLbl:SetText(COL_WHT .. tostring(it.label or "") .. "|r")
            r.valLbl:SetText(tostring(it.valueText or string.format("%.0f%%", pct)))
            r.tooltipLines = it.tooltipLines
            r.bg:SetHidden(false)
        else
            r.tooltipLines = nil
            r.bg:SetHidden(true)
        end
    end
    return true
end

local function BuildChecklistBarItems(enc, checklist, kind, isBuffGroup)
    local out = {}
    for _, itemName in ipairs(checklist or {}) do
        local lookupName = itemName
        local _, selfPct, isActive, selfActive, drops = K.LookupEffectTiming(enc, kind, lookupName)
        if kind == "debuff" and state.selectedBossFilter and state.selectedBossFilter ~= "" and enc and type(enc.bossDebuffByTarget) == "table" then
            local bEntry = enc.bossDebuffByTarget[state.selectedBossFilter]
            if type(bEntry) == "table" and Num(bEntry.activeMs, 0) > 0 then
                for dk, dv in pairs(bEntry.debuffUptimeMs or {}) do
                    if string.lower(tostring(dk)) == string.lower(tostring(lookupName)) then
                        selfPct = math.min(100, (Num(dv, 0) / math.max(1, Num(bEntry.activeMs, 0))) * 100)
                        break
                    end
                end
            end
        end
        local lowerItem = string.lower(tostring(itemName or ""))
        local customVal = nil
        local dispPct = selfPct
        local customBarColor = nil
        local suffix = ""
        local skillTips = nil
        if kind == "buff" and selfPct == 0 and (
            lowerItem == "energy orb"
            or lowerItem == "combat prayer"
            or lowerItem == "radiating regeneration"
            or lowerItem == "echoing vigor"
        ) then
            local skEff, skOvh, skTicks, skCasts, skCrits = 0, 0, 0, 0, 0
            for skName, sk in pairs(enc.skillStats or {}) do
                local sl = string.lower(tostring(skName or ""))
                local match = (lowerItem == "energy orb" and (sl == "energy orb" or sl == "necrotic orb" or sl == "healing orb"))
                    or (lowerItem == "combat prayer" and sl == "combat prayer")
                    or (lowerItem == "radiating regeneration" and (sl == "radiating regeneration" or sl == "rapid regeneration"))
                    or (lowerItem == "echoing vigor" and (sl == "echoing vigor" or sl == "resolving vigor"))
                if match and type(sk) == "table" then
                    skEff = skEff + Num(sk.effHeal, 0)
                    skOvh = skOvh + Num(sk.overHeal, 0)
                    skTicks = skTicks + Num(sk.healTicks, 0)
                    skCasts = skCasts + Num(sk.casts, 0)
                    skCrits = skCrits + Num(sk.healCrits, 0)
                end
            end
            if skCasts > 0 or skTicks > 0 or skEff > 0 or skOvh > 0 then
                local skRaw = skEff + skOvh
                local skOhPct = (skRaw > 0) and ((skOvh / skRaw) * 100) or 0
                dispPct = (skCasts > 0) and math.min(100, math.max(20, skCasts * 12)) or 18
                customBarColor = { 0.42, 0.44, 0.48, 0.55 }
                if skCasts > 0 and skTicks > 0 then
                    customVal = COL_WHT .. string.format("%dc / %dh", skCasts, skTicks) .. "|r"
                elseif skCasts > 0 then
                    customVal = COL_WHT .. string.format("%d cast%s", skCasts, (skCasts == 1) and "" or "s") .. "|r"
                else
                    customVal = COL_GRAY .. string.format("%d hits", skTicks) .. "|r"
                end
                skillTips = {
                    COL_GOLD .. tostring(itemName) .. "|r",
                    string.format("Casts: %d  |  Heal Hits: %d%s", skCasts, skTicks,
                        (skCasts > 0 and skTicks > 0) and string.format(" (%.1f/cast)", skTicks / skCasts) or ""),
                    string.format("Effective Heal: %s  |  OH: %.0f%%  |  Crits: %d", K.FormatCompactNumber(skEff), skOhPct, skCrits),
                }
                if lowerItem == "combat prayer" then
                    skillTips[#skillTips + 1] = COL_GRAY .. "Applies Minor Berserk & Minor Resolve (tracked separately)." .. "|r"
                elseif lowerItem == "energy orb" then
                    skillTips[#skillTips + 1] = COL_GRAY .. "Covers Energy, Necrotic & Healing Orb morphs." .. "|r"
                end
            end
        end
        if not customVal then
            if isBuffGroup then
                local grpAvgPct, coveredEver, groupSize = K.ComputeGroupBuffStats(enc, lookupName, selfPct)
                if groupSize > 1 and coveredEver == 0 and selfPct > 0 then
                    dispPct = 0
                    suffix = " " .. COL_GOLD .. "S|r"
                else
                    dispPct = grpAvgPct
                    if groupSize > 1 then
                        suffix = string.format(" %s%d/%d|r", COL_GRAY, coveredEver, groupSize)
                    end
                end
            elseif isActive and selfActive then
                suffix = " " .. COL_OK .. "S|r"
            elseif isActive then
                suffix = " " .. COL_OK .. "ON|r"
            end
        end
        local colTarget = nil
        if kind == "buff" then
            local mTag = K.GetEncounterMode and K.GetEncounterMode(enc) or "4-Man"
            if mTag == "4-Man" then
                if lowerItem == "major courage" then colTarget = 65
                elseif lowerItem == "minor berserk" then colTarget = 60
                elseif lowerItem == "major force" then colTarget = 20
                end
            elseif mTag == "12-Man" then
                if lowerItem == "major courage" then colTarget = 80
                elseif lowerItem == "minor berserk" then colTarget = 80
                elseif lowerItem == "major force" then colTarget = 40
                end
            end
        end
        local col
        if colTarget then
            local ratio = dispPct / colTarget
            col = (ratio >= 1.0) and COL_OK or ((ratio >= 0.7) and COL_GOLD or COL_RED)
        else
            col = (dispPct >= 85) and COL_OK or ((dispPct >= 60) and COL_GOLD or COL_RED)
        end
        local dropTxt = (drops > 0) and string.format(" %sx%d|r", COL_GOLD, drops) or ""
        local isSkillItem = (lowerItem == "combat prayer" or lowerItem == "energy orb" or lowerItem == "radiating regeneration")
        local dispItemName = (lowerItem == "radiating regeneration") and "Radiating Regen" or itemName
        local isUnslotted = isSkillItem and dispPct == 0 and not customVal and K.IsSkillSlottedOnPlayerBars and not K.IsSkillSlottedOnPlayerBars(itemName)
        local lblText = SmartTruncate(dispItemName, isUnslotted and 19 or 24)
        -- v3.9.3 Batch 2: Combat Prayer hit efficiency + dim unslotted active skills
        if lowerItem == "combat prayer" and K.GetBuffReachSummary and K.GetEncounterMode(enc) ~= "Solo" then
            local avgHit, allyCap = K.GetBuffReachSummary(enc, "combat prayer")
            if avgHit and allyCap > 0 then
                suffix = suffix .. string.format(" %s%.1f/%d|r", COL_GRAY, avgHit, allyCap)
            end
        end
        if isUnslotted then
            lblText = COL_GRAY .. lblText .. " [NS]|r"
            customBarColor = { 0.25, 0.25, 0.28, 0.45 }
            skillTips = {
                COL_GOLD .. tostring(itemName) .. " [NS]|r",
                COL_GRAY .. "Not Slotted on your active front or back bar.|r",
                COL_OK .. "Does not affect your support grade.|r",
                COL_GRAY .. "Optional checklist reminder for group optimization.|r",
            }
        end
        out[#out + 1] = {
            label = lblText,
            pct = dispPct,
            customColor = customBarColor,
            icon = K.ResolveDisplayIcon and K.ResolveDisplayIcon(itemName) or nil,
            valueText = customVal or (col .. string.format("%.0f%%", dispPct) .. "|r" .. dropTxt .. suffix),
            tooltipLines = skillTips,
        }
    end
    return out
end

local function BuildEffectBarItems(enc, kind, maxRows, includeGroupCoverage)
    local uptimeMap = (kind == "buff") and enc.buffUptimeMs or enc.debuffUptimeMs
    local dropMap = (kind == "buff") and enc.buffDropCount or enc.debuffDropCount
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local items = {}
    for name, ms in pairs(uptimeMap or {}) do
        local selfPct = math.min(100, (Num(ms, 0) / denom) * 100)
        local dispPct = selfPct
        local tag = ""
        if includeGroupCoverage then
            local isSolo = (K.GetEncounterMode(enc) == "Solo")
            local grpAvgPct, coveredEver, groupSize = K.ComputeGroupBuffStats(enc, name, selfPct)
            local avgReach, allyCap = nil, 0
            if not isSolo and K.GetBuffReachSummary then
                avgReach, allyCap = K.GetBuffReachSummary(enc, name)
            end
            if not isSolo and avgReach and allyCap > 0 then
                if groupSize > 1 and coveredEver > 0 then dispPct = grpAvgPct end
                tag = string.format(" %s%.1f/%d|r", COL_GRAY, avgReach, allyCap)
            elseif not isSolo and groupSize > 1 and coveredEver > 0 then
                dispPct = grpAvgPct
                tag = string.format(" %s%d/%d|r", COL_GRAY, coveredEver, groupSize)
            elseif not isSolo and groupSize > 1 and coveredEver == 0 and selfPct > 0 then
                dispPct = 0
                tag = " " .. COL_GOLD .. "Self|r"
            end
        end
        local drops = Num(dropMap and dropMap[name], 0)
        if drops > 0 then
            tag = tag .. string.format(" %s%dd|r", COL_GRAY, drops)
        end
        local col = (dispPct >= 85) and COL_OK or ((dispPct >= 60) and COL_GOLD or COL_RED)
        local dispName = name
        if string.lower(tostring(name or "")) == "radiating regeneration" then
            dispName = "Radiating Regen"
        end
        items[#items + 1] = {
            label = SmartTruncate(dispName, 17),
            pct = dispPct,
            icon = K.ResolveDisplayIcon and K.ResolveDisplayIcon(name) or nil,
            valueText = col .. string.format("%.0f%%", dispPct) .. "|r" .. tag,
        }
    end
    table.sort(items, function(a, b)
        if a.pct == b.pct then return a.label < b.label end
        return a.pct > b.pct
    end)
    local sliced = {}
    for i = 1, math.min(maxRows or 8, #items) do sliced[i] = items[i] end
    return sliced
end

local function BuildBossDebuffBarItems(enc, maxRows)
    local rows = K.GetFilteredBossDebuffs(enc, maxRows or 8, state.selectedBossFilter)
    local out = {}
    for _, db in ipairs(rows) do
        local col = (db.pct >= 85) and COL_OK or ((db.pct >= 60) and COL_GOLD or COL_RED)
        local extra = (db.pct < 98 and db.maxGapSec >= 1.0 and not db.bossScoped) and string.format(" %s%.0fs|r", COL_GRAY, db.maxGapSec) or ""
        out[#out + 1] = {
            label = SmartTruncate(db.name, 19),
            pct = db.pct,
            icon = K.ResolveDisplayIcon and K.ResolveDisplayIcon(db.name) or nil,
            valueText = col .. string.format("%.0f%%", db.pct) .. "|r" .. extra,
        }
    end
    return out
end

local function BuildMetaSetBarItems(enc, maxRows)
    local sets = K.GetTopMetaSets(enc, maxRows or 7)
    if #sets == 0 then return {} end
    local out = {}
    for _, ms in ipairs(sets) do
        local col = (ms.pct >= 75) and COL_OK or ((ms.pct >= 40) and COL_GOLD or COL_RED)
        local srcShort = (ms.sourceTag == "Grp") and (" " .. COL_GOLD .. "[G]|r") or ((ms.sourceTag == "S+G") and (" " .. COL_GRAY .. "[S+G]|r") or "")
        local srcDesc = (ms.sourceTag == "Grp") and "Group / Ally (e.g., Tank or Co-Healer)"
            or ((ms.sourceTag == "S+G") and string.format("Mixed (Self %dx / Group %dx)", Num(ms.selfProcs, 0), Num(ms.grpProcs, 0))
            or ((ms.sourceTag == "Self") and "Self (your equipped gear/skills)" or "Tracked set proc"))
        out[#out + 1] = {
            label = SmartTruncate(ms.label, (srcShort ~= "") and 15 or 18),
            pct = ms.pct,
            colorPct = (ms.pct >= 75) and 90 or ((ms.pct >= 40) and 70 or 30),
            valueText = string.format("%s%.0f%%|r %s(%dx)|r%s", col, ms.pct, COL_GRAY, ms.procs, srcShort),
            tooltipLines = {
                COL_GOLD .. tostring(ms.label) .. "|r",
                string.format("Uptime: %s%.0f%%|r  |  Procs: %d", col, ms.pct, Num(ms.procs, 0)),
                COL_GRAY .. "Source: " .. srcDesc .. "|r",
                COL_GRAY .. "[G] = group-sourced proc, [S+G] = self + group.|r",
            },
        }
    end
    return out
end

local function BuildTopHealSkillBarItems(enc, maxRows)
    local top = K.GetTopSkillsData(enc, maxRows or 6)
    if #top == 0 then return {} end
    local maxScore = math.max(1, Num(top[1].score, 1))
    local sumSkillShields = 0
    for _, st in pairs(enc.skillStats or {}) do
        if type(st) == "table" then
            sumSkillShields = sumSkillShields + Num(st.shields, 0)
        end
    end
    local totalEff = math.max(1, Num(enc.effectiveHealing, 0) + math.max(Num(enc.shieldedTotal, 0), sumSkillShields))
    local out = {}
    for _, sk in ipairs(top) do
        local barPct = math.max(4, math.min(100, (Num(sk.score, 0) / maxScore) * 100))
        local col = (sk.tag == "Shd") and { 0.72, 0.59, 0.28, 0.55 } or ((sk.tag == "HoT") and { 0.24, 0.56, 0.40, 0.56 } or { 0.36, 0.48, 0.62, 0.55 })
        local rawEntry = enc.skillStats and enc.skillStats[sk.name] or nil
        local hits = math.max(1, Num(sk.hits, 1))
        local crits = rawEntry and Num(rawEntry.healCrits, 0) or 0
        local critPct = (crits / hits) * 100
        local maxHit = rawEntry and Num(rawEntry.maxHealHit, 0) or 0
        local minHit = rawEntry and Num(rawEntry.minHealHit, 0) or 0
        local maxCrit = rawEntry and Num(rawEntry.maxHealCrit, 0) or 0
        local avgHit = Num(sk.score, 0) / hits
        local sharePct = (Num(sk.score, 0) / totalEff) * 100
        local tips = {
            COL_GOLD .. tostring(sk.name) .. "|r  " .. COL_GRAY .. "(" .. tostring(sk.tag) .. ")|r",
            string.format("Share: %s%.1f%%|r  |  Effective: %s%s|r  |  OH: %s%.1f%%|r", COL_WHT, sharePct, COL_OK, K.FormatCompactNumber(sk.score), COL_GRAY, Num(sk.ohPct, 0)),
            string.format("Hits: %d  |  Crits: %d (%.1f%%)", Num(sk.hits, 0), crits, critPct),
        }
        if maxHit > 0 then
            tips[#tips + 1] = string.format("Min / Avg / Max: %s / %s / %s%s",
                K.FormatCompactNumber(minHit), K.FormatCompactNumber(avgHit), K.FormatCompactNumber(maxHit),
                (maxCrit > 0) and (" (crit " .. K.FormatCompactNumber(maxCrit) .. ")") or "")
        end
        out[#out + 1] = {
            label = ShortenSkillLabel(sk.name, 24),
            pct = barPct,
            customColor = col,
            icon = K.ResolveDisplayIcon and K.ResolveDisplayIcon(sk.name) or nil,
            valueText = string.format("%s%s|r %s%.0f%%OH|r", COL_WHT, K.FormatCompactNumber(sk.score), COL_GRAY, sk.ohPct),
            tooltipLines = tips,
        }
    end
    return out
end

local function FormatCombatStatsBlock(enc, elapsedSec)
    local ps = enc.playerStats or {}
    local ultIn = Num(enc.ultimateGained, 0) / math.max(1, elapsedSec)
    local ultOut = Num(enc.ultimateSpent, 0) / math.max(1, elapsedSec)
    local ultWaste = Num(enc.timeAtFullUltMs, 0) / 1000
    local hpPeak = Num(ps.peakHealth, 0)
    local hpBase = Num(ps.maxHealth, 0)
    local prPeak = Num(ps.peakPhysResist, 0)
    local prBase = Num(ps.physResist, 0)
    local srPeak = Num(ps.peakSpellResist, 0)
    local srBase = Num(ps.spellResist, 0)
    local crPeak = Num(ps.peakCritResist, 0)
    local pwr = math.max(Num(ps.spellPower, 0), Num(ps.weaponPower, 0))
    local cap = K.PVE_RESIST_CAP or 33100

    local function resColor(v)
        if v <= 0 then return COL_GRAY end
        if v >= cap then return COL_OK end
        if v >= cap - 4000 then return COL_GOLD end
        return COL_RED
    end

    return table.concat({
        string.format("%sUlt/s:|r %s+%.2f|r / %s-%.2f|r  %s(%d casts, %.1fs @ cap)|r",
            COL_GRAY, COL_OK, ultIn, COL_GOLD, ultOut, (ultWaste >= 5) and COL_RED or COL_GRAY, Num(enc.ultimateCasts, 0), ultWaste),
        string.format("%sMax HP:|r %s%s|r (base %s)  %sPwr:|r %s%s|r",
            COL_GRAY, COL_WHT, hpPeak > 0 and K.FormatCompactNumber(hpPeak) or "--", hpBase > 0 and K.FormatCompactNumber(hpBase) or "--",
            COL_GRAY, COL_WHT, pwr > 0 and K.FormatCompactNumber(pwr) or "--"),
        string.format("%sPhys Res:|r %s%s|r %s(base %s)|r",
            COL_GRAY, resColor(prPeak), prPeak > 0 and K.GetResistCapTag(prPeak) or "--", COL_GRAY, prBase > 0 and K.FormatCompactNumber(prBase) or "--"),
        string.format("%sSpell Res:|r %s%s|r %s(base %s)|r",
            COL_GRAY, resColor(srPeak), srPeak > 0 and K.GetResistCapTag(srPeak) or "--", COL_GRAY, srBase > 0 and K.FormatCompactNumber(srBase) or "--"),
        string.format("%sCrit Res:|r %s%s|r  %sRegen M/S:|r %s/%s",
            COL_GRAY, COL_WHT, crPeak > 0 and K.FormatCompactNumber(crPeak) or "--",
            COL_GRAY, K.FormatCompactNumber(ps.magRegen or 0), K.FormatCompactNumber(ps.stmRegen or 0)),
    }, "\n")
end

function K.CycleBossDebuffFilter()
    local enc = K.GetViewedEncounter()
    local bosses = K.GetEncounterBossList(enc)
    if #bosses == 0 then
        state.selectedBossFilter = ""
        d(COL_GOLD .. "[KoS]|r No individual boss debuff records on this fight yet.")
        K.UpdateDetailWindow()
        return
    end
    if state.selectedBossFilter == "" then
        state.selectedBossFilter = bosses[1]
    else
        local nextIdx = 0
        for i, bn in ipairs(bosses) do
            if bn == state.selectedBossFilter then
                nextIdx = i + 1
                break
            end
        end
        if nextIdx == 0 or nextIdx > #bosses then
            state.selectedBossFilter = ""
        else
            state.selectedBossFilter = bosses[nextIdx]
        end
    end
    K.UpdateDetailWindow()
end

-- ============================================================================
-- v3.4.0 CLICKABLE FIGHT BROWSER OVERLAY (UP TO 50 SAVED FIGHTS)
-- ============================================================================
local fightBrowserRows = {}
local FIGHTS_PER_PAGE = 10

local function MakeRowColLabel(parent, name, offsetX, width, align)
    local lbl = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    lbl:SetFont("ZoFontGameSmall")
    lbl:SetAnchor(LEFT, parent, LEFT, offsetX, 0)
    lbl:SetDimensions(width, 23)
    lbl:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    lbl:SetDrawLayer(DL_OVERLAY)
    return lbl
end

local function EnsureFightBrowserRows()
    if #fightBrowserRows > 0 then return fightBrowserRows end
    local host = KoS_SupportTracker_FightBrowser_ListHost
    if not host or not WINDOW_MANAGER then return fightBrowserRows end
    for i = 1, FIGHTS_PER_PAGE do
        local name = "KoS_ST_FightRow_" .. tostring(i)
        local btn = WINDOW_MANAGER:CreateControl(name, host, CT_BUTTON)
        btn:SetDimensions(636, 27)
        btn:SetMouseEnabled(true)
        if i == 1 then
            btn:SetAnchor(TOPLEFT, host, TOPLEFT, 0, 0)
        else
            btn:SetAnchor(TOPLEFT, fightBrowserRows[i - 1].btn, BOTTOMLEFT, 0, 2)
        end

        local bg = WINDOW_MANAGER:CreateControl(name .. "_BG", btn, CT_BACKDROP)
        bg:SetAnchorFill()
        StyleBackdrop(bg, 0.09, 0.09, 0.12, 0.85, 0.25, 0.24, 0.22, 0.50, 1)

        local cIdx = MakeRowColLabel(bg, name .. "_Idx", 8, 34, TEXT_ALIGN_LEFT)
        local cMode = MakeRowColLabel(bg, name .. "_Mode", 44, 50, TEXT_ALIGN_LEFT)
        local cEnc = MakeRowColLabel(bg, name .. "_Enc", 96, 246, TEXT_ALIGN_LEFT)
        local cRole = MakeRowColLabel(bg, name .. "_Role", 344, 40, TEXT_ALIGN_CENTER)
        local cTime = MakeRowColLabel(bg, name .. "_Time", 386, 48, TEXT_ALIGN_RIGHT)
        local cMetric = MakeRowColLabel(bg, name .. "_Metric", 436, 96, TEXT_ALIGN_RIGHT)
        local cDth = MakeRowColLabel(bg, name .. "_Dth", 538, 42, TEXT_ALIGN_CENTER)
        local cGrd = MakeRowColLabel(bg, name .. "_Grd", 586, 42, TEXT_ALIGN_CENTER)

        btn:SetHandler("OnMouseEnter", function()
            bg:SetCenterColor(0.18, 0.16, 0.11, 0.94)
            bg:SetEdgeColor(0.88, 0.70, 0.16, 0.80)
        end)
        btn:SetHandler("OnMouseExit", function()
            local rowData = fightBrowserRows[i]
            if rowData and rowData.isSelected then
                bg:SetCenterColor(0.20, 0.17, 0.10, 0.94)
                bg:SetEdgeColor(0.88, 0.70, 0.16, 0.88)
            else
                bg:SetCenterColor(0.09, 0.09, 0.12, 0.85)
                bg:SetEdgeColor(0.25, 0.24, 0.22, 0.50)
            end
        end)
        btn:SetHandler("OnMouseUp", function(_, button, upInside)
            if not upInside then return end
            local rowData = fightBrowserRows[i]
            if not rowData or not rowData.encIdx then return end
            if button == MOUSE_BUTTON_INDEX_MIDDLE or (button == MOUSE_BUTTON_INDEX_RIGHT and IsShiftKeyDown and IsShiftKeyDown()) then
                if K.TogglePinEncounter then K.TogglePinEncounter(rowData.encIdx) end
            elseif button == MOUSE_BUTTON_INDEX_RIGHT then
                state.compareBaseIndex = rowData.encIdx
                K.SetConsoleTab("compare")
                K.HideFightBrowser()
                d(COL_GOLD .. "[KoS]|r Compare baseline set to Fight #" .. tostring(rowData.encIdx) .. ".")
            else
                state.selectedEncounterIndex = rowData.encIdx
                state.selectedBossFilter = ""
                K.HideFightBrowser()
                K.UpdateLiveHUD()
            end
        end)

        fightBrowserRows[i] = { btn = btn, bg = bg, cIdx = cIdx, cMode = cMode, cEnc = cEnc, cRole = cRole, cTime = cTime, cMetric = cMetric, cDth = cDth, cGrd = cGrd, encIdx = nil, isSelected = false }
    end
    return fightBrowserRows
end

function K.UpdateFightBrowser()
    local win = KoS_SupportTracker_FightBrowser
    if not win or win:IsHidden() then return end
    local rows = EnsureFightBrowserRows()
    local bossOnly = K.savedVars and K.savedVars.bossOnlyFilter == true
    local filteredIndices = {}
    for idx = 1, #state.encounters do
        local encItem = state.encounters[idx]
        if encItem and (not bossOnly or (K.IsBossEncounter and K.IsBossEncounter(encItem))) then
            filteredIndices[#filteredIndices + 1] = idx
        end
    end
    local total = #filteredIndices
    local maxPages = math.max(1, math.ceil(total / FIGHTS_PER_PAGE))
    state.fightBrowserPage = math.max(1, math.min(maxPages, Num(state.fightBrowserPage, 1)))

    if KoS_SupportTracker_FightBrowser_CountLabel then
        local bossCount, trashCount = 0, 0
        for idx = 1, #state.encounters do
            local it = state.encounters[idx]
            if it and K.IsBossEncounter and K.IsBossEncounter(it) then
                bossCount = bossCount + 1
            elseif it then
                trashCount = trashCount + 1
            end
        end
        KoS_SupportTracker_FightBrowser_CountLabel:SetText(string.format("%s%d/%d (%dB/%dT)%s|r",
            COL_GOLD, #state.encounters, K.MAX_SAVED_FIGHTS or 60, bossCount, trashCount, bossOnly and " Boss" or ""))
    end
    if KoS_SupportTracker_FightBrowser_BossOnlyBtn_Label then
        KoS_SupportTracker_FightBrowser_BossOnlyBtn_Label:SetText(bossOnly and (COL_OK .. "Boss Only: ON|r") or (COL_GRAY .. "Boss Only: OFF|r"))
    end
    if KoS_SupportTracker_FightBrowser_PageLabel then
        KoS_SupportTracker_FightBrowser_PageLabel:SetText(string.format("%sPage %d / %d|r", COL_GRAY, state.fightBrowserPage, maxPages))
    end

    local startOffset = (state.fightBrowserPage - 1) * FIGHTS_PER_PAGE
    for i = 1, #rows do
        local r = rows[i]
        local pos = total - startOffset - (i - 1)
        local encIdx = (pos >= 1 and pos <= total) and filteredIndices[pos] or nil
        if encIdx and state.encounters[encIdx] then
            local e = K.SanitizeEncounterSnapshot(state.encounters[encIdx])
            state.encounters[encIdx] = e
            local dur = math.max(1, Num(e.activeTimeMs, 0) / 1000)
            local modeShort = K.GetModeShortTag(K.GetEncounterMode(e))
            local effRole = (K.InferEffectiveRole and K.InferEffectiveRole(e)) or e.role
            local roleChar = (effRole == "tank") and (COL_RED .. "T|r") or (COL_GOLD .. "H|r")
            local cleanTitle = string.gsub(tostring(e.label or "Encounter"), "%s*%[%w+%-?%w*%]", "")
            cleanTitle = string.gsub(cleanTitle, "%s*%(<(%d+)%%%s*HP%)", " (<%1%%)")
            local outcomeTag = ""
            if e.outcome == "kill" then
                outcomeTag = " " .. COL_OK .. "[Kill]|r"
            elseif e.outcome == "wipe" then
                outcomeTag = " " .. COL_RED .. "[Wipe]|r"
            end
            cleanTitle = SmartTruncate(cleanTitle, (outcomeTag ~= "") and 30 or 38)
            local metricTxt
            if effRole == "tank" then
                local dbfPct = math.min(100, (Num(e.debuffActiveTimeMs, 0) / math.max(1, Num(e.activeTimeMs, 0))) * 100)
                metricTxt = string.format("DBF %3.0f%%", dbfPct)
            else
                local hps = Num(e.effectiveHealing, 0) / dur
                metricTxt = string.format("HPS %5s", K.FormatCompactNumber(hps))
            end
            local _, grade = K.GetTrackedCoverageSummary(e)
            local gCol = (grade == "N/A") and COL_GRAY or ((grade == "A") and COL_OK or ((grade == "B" or grade == "C") and COL_GOLD or COL_RED))
            local pinMark = (e.pinned == true) and (COL_OK .. "[P]|r ") or ""
            local baseMark = (state.compareBaseIndex == encIdx) and (COL_GOLD .. "[B] |r") or ""
            r.encIdx = encIdx
            r.isSelected = (state.selectedEncounterIndex == encIdx)
            if r.isSelected then
                r.bg:SetCenterColor(0.20, 0.17, 0.10, 0.94)
                r.bg:SetEdgeColor(0.88, 0.70, 0.16, 0.88)
            else
                r.bg:SetCenterColor(0.09, 0.09, 0.12, 0.85)
                r.bg:SetEdgeColor(0.25, 0.24, 0.22, 0.50)
            end
            r.cIdx:SetText(string.format("%s#%d|r", COL_GOLD, encIdx))
            r.cMode:SetText(string.format("%s[%s]|r", COL_GRAY, modeShort))
            r.cEnc:SetText(string.format("%s%s%s%s|r%s", pinMark, baseMark, COL_WHT, cleanTitle, outcomeTag))
            r.cRole:SetText(roleChar)
            r.cTime:SetText(string.format("%s%.0fs|r", COL_WHT, dur))
            local dthVal = Num(e.deathCount, #(e.deathRecaps or {}))
            local dthCol = (dthVal > 0) and COL_RED or COL_GRAY
            r.cMetric:SetText(COL_WHT .. metricTxt .. "|r")
            r.cDth:SetText(dthCol .. tostring(dthVal) .. "|r")
            r.cGrd:SetText(gCol .. grade .. "|r")
            r.btn:SetHidden(false)
        else
            r.encIdx = nil
            r.isSelected = false
            r.btn:SetHidden(true)
        end
    end
end

function K.HideFightBrowser()
    local win = KoS_SupportTracker_FightBrowser
    if win then win:SetHidden(true) end
end

function K.ToggleFightBrowser(forceOpen)
    local win = KoS_SupportTracker_FightBrowser
    if not win then return end
    if forceOpen == true then
        win:SetHidden(false)
    elseif forceOpen == false then
        win:SetHidden(true)
    else
        win:SetHidden(not win:IsHidden())
    end
    if not win:IsHidden() then
        if win.SetDrawTier and DT_HIGH then win:SetDrawTier(DT_HIGH) end
        if win.SetDrawLayer and DL_OVERLAY then win:SetDrawLayer(DL_OVERLAY) end
        if win.SetDrawLevel then win:SetDrawLevel(40) end
        if win.BringWindowToTop then win:BringWindowToTop() end
        K.UpdateFightBrowser()
    end
end

function K.StepFightBrowserPage(delta)
    local bossOnly = K.savedVars and K.savedVars.bossOnlyFilter == true
    local total = 0
    if bossOnly then
        for idx = 1, #state.encounters do
            if K.IsBossEncounter and K.IsBossEncounter(state.encounters[idx]) then
                total = total + 1
            end
        end
    else
        total = #state.encounters
    end
    local maxPages = math.max(1, math.ceil(total / FIGHTS_PER_PAGE))
    state.fightBrowserPage = math.max(1, math.min(maxPages, Num(state.fightBrowserPage, 1) + delta))
    K.UpdateFightBrowser()
end

-- ============================================================================
-- v3.5.0 WIDESCREEN INCOMING BREAKDOWN + PERSONAL DEATH RECAP + TIMELINE GRAPHS
-- ============================================================================
local incomingRowPool = {}
local incomingTypePool = {}
local incomingHdrBuilt = false
local MAX_INCOMING_ROWS = 12
local MAX_TYPE_ROWS = 5

local function EnsureIncomingHeaders()
    if incomingHdrBuilt then return end
    local bar = KoS_SupportTracker_DetailWindow_IncomingHost_ColBarBG
    if not bar or not WINDOW_MANAGER then return end
    if KoS_SupportTracker_DetailWindow_IncomingHost_ColBarText then
        KoS_SupportTracker_DetailWindow_IncomingHost_ColBarText:SetText("")
    end
    local cols = {
        { id = "Name",  anchor = LEFT,  x = 29,  w = 210, align = TEXT_ALIGN_LEFT,   text = "ABILITY" },
        { id = "Type",  anchor = LEFT,  x = 241, w = 44,  align = TEXT_ALIGN_CENTER, text = "TYPE" },
        { id = "Share", anchor = LEFT,  x = 287, w = 54,  align = TEXT_ALIGN_RIGHT,  text = "SHARE" },
        { id = "Tot",   anchor = LEFT,  x = 347, w = 66,  align = TEXT_ALIGN_RIGHT,  text = "TOTAL" },
        { id = "Hits",  anchor = LEFT,  x = 419, w = 42,  align = TEXT_ALIGN_RIGHT,  text = "HITS" },
        { id = "BD",    anchor = LEFT,  x = 467, w = 58,  align = TEXT_ALIGN_RIGHT,  text = "BLK/DDG" },
        { id = "Max",   anchor = RIGHT, x = -6,  w = 62,  align = TEXT_ALIGN_RIGHT,  text = "MAX" },
    }
    for _, c in ipairs(cols) do
        local lbl = WINDOW_MANAGER:CreateControl("KoS_ST_IncHdr_" .. c.id, bar, CT_LABEL)
        lbl:SetFont("ZoFontGameSmall")
        lbl:SetAnchor(c.anchor, bar, c.anchor, c.x, 0)
        lbl:SetDimensions(c.w, 18)
        lbl:SetHorizontalAlignment(c.align)
        lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetDrawLayer(DL_OVERLAY)
        lbl:SetText(COL_GOLD .. c.text .. "|r")
    end
    incomingHdrBuilt = true
end

local function EnsureIncomingRows()
    EnsureIncomingHeaders()
    if #incomingRowPool > 0 then return incomingRowPool end
    local host = KoS_SupportTracker_DetailWindow_IncomingHost_RowsHost
    if not host or not WINDOW_MANAGER then return incomingRowPool end
    local rowW, rowH, gapY = 596, 26, 2
    for i = 1, MAX_INCOMING_ROWS do
        local name = "KoS_ST_IncRow_" .. tostring(i)
        local bg = WINDOW_MANAGER:CreateControl(name, host, CT_BACKDROP)
        bg:SetDimensions(rowW, rowH)
        bg:SetMouseEnabled(true)
        if i == 1 then
            bg:SetAnchor(TOPLEFT, host, TOPLEFT, 0, 0)
        else
            bg:SetAnchor(TOPLEFT, incomingRowPool[i - 1].bg, BOTTOMLEFT, 0, gapY)
        end
        StyleBackdrop(bg, 0.10, 0.10, 0.13, 0.78, 0.25, 0.24, 0.22, 0.44, 1)
        bg:SetHidden(true)

        local fill = WINDOW_MANAGER:CreateControl(name .. "_Fill", bg, CT_BACKDROP)
        fill:SetAnchor(TOPLEFT, bg, TOPLEFT, 1, 1)
        fill:SetDimensions(2, rowH - 2)
        StyleBackdrop(fill, 0.66, 0.00, 0.01, 0.45, 0, 0, 0, 0, 1)

        local icon = WINDOW_MANAGER:CreateControl(name .. "_Icon", bg, CT_TEXTURE)
        icon:SetDimensions(20, 20)
        icon:SetAnchor(LEFT, bg, LEFT, 4, 0)
        icon:SetDrawLayer(DL_OVERLAY)

        local nameLbl = WINDOW_MANAGER:CreateControl(name .. "_Name", bg, CT_LABEL)
        nameLbl:SetFont("ZoFontGameSmall")
        nameLbl:SetAnchor(LEFT, icon, RIGHT, 5, 0)
        nameLbl:SetDimensions(210, rowH)
        nameLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        nameLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        nameLbl:SetDrawLayer(DL_OVERLAY)

        local typeLbl = WINDOW_MANAGER:CreateControl(name .. "_Type", bg, CT_LABEL)
        typeLbl:SetFont("ZoFontGameSmall")
        typeLbl:SetAnchor(LEFT, nameLbl, RIGHT, 2, 0)
        typeLbl:SetDimensions(44, rowH)
        typeLbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        typeLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        typeLbl:SetDrawLayer(DL_OVERLAY)

        local shareLbl = WINDOW_MANAGER:CreateControl(name .. "_Share", bg, CT_LABEL)
        shareLbl:SetFont("ZoFontGameSmall")
        shareLbl:SetAnchor(LEFT, typeLbl, RIGHT, 2, 0)
        shareLbl:SetDimensions(54, rowH)
        shareLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        shareLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        shareLbl:SetDrawLayer(DL_OVERLAY)

        local totLbl = WINDOW_MANAGER:CreateControl(name .. "_Tot", bg, CT_LABEL)
        totLbl:SetFont("ZoFontGameSmall")
        totLbl:SetAnchor(LEFT, shareLbl, RIGHT, 6, 0)
        totLbl:SetDimensions(66, rowH)
        totLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        totLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        totLbl:SetDrawLayer(DL_OVERLAY)

        local hitsLbl = WINDOW_MANAGER:CreateControl(name .. "_Hits", bg, CT_LABEL)
        hitsLbl:SetFont("ZoFontGameSmall")
        hitsLbl:SetAnchor(LEFT, totLbl, RIGHT, 6, 0)
        hitsLbl:SetDimensions(42, rowH)
        hitsLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        hitsLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        hitsLbl:SetDrawLayer(DL_OVERLAY)

        local bdLbl = WINDOW_MANAGER:CreateControl(name .. "_BD", bg, CT_LABEL)
        bdLbl:SetFont("ZoFontGameSmall")
        bdLbl:SetAnchor(LEFT, hitsLbl, RIGHT, 6, 0)
        bdLbl:SetDimensions(58, rowH)
        bdLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        bdLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        bdLbl:SetDrawLayer(DL_OVERLAY)

        local maxLbl = WINDOW_MANAGER:CreateControl(name .. "_Max", bg, CT_LABEL)
        maxLbl:SetFont("ZoFontGameSmall")
        maxLbl:SetAnchor(RIGHT, bg, RIGHT, -6, 0)
        maxLbl:SetDimensions(62, rowH)
        maxLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        maxLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        maxLbl:SetDrawLayer(DL_OVERLAY)

        local ref = { bg = bg, fill = fill, icon = icon, nameLbl = nameLbl, typeLbl = typeLbl, shareLbl = shareLbl, totLbl = totLbl, hitsLbl = hitsLbl, bdLbl = bdLbl, maxLbl = maxLbl, tips = nil }
        bg:SetHandler("OnMouseEnter", function()
            if ref.tips and InitializeTooltip then
                InitializeTooltip(InformationTooltip, bg, RIGHT, -6, 0)
                for _, l in ipairs(ref.tips) do
                    InformationTooltip:AddLine(l, "ZoFontGameSmall")
                end
            end
        end)
        bg:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
        incomingRowPool[i] = ref
    end
    return incomingRowPool
end

local function EnsureIncomingTypeBars()
    if #incomingTypePool > 0 then return incomingTypePool end
    local host = KoS_SupportTracker_DetailWindow_IncomingHost_TypeBarsHost
    if not host or not WINDOW_MANAGER then return incomingTypePool end
    for i = 1, MAX_TYPE_ROWS do
        local name = "KoS_ST_IncType_" .. tostring(i)
        local bg = WINDOW_MANAGER:CreateControl(name, host, CT_BACKDROP)
        bg:SetDimensions(300, 19)
        if i == 1 then
            bg:SetAnchor(TOPLEFT, host, TOPLEFT, 0, 2)
        else
            bg:SetAnchor(TOPLEFT, incomingTypePool[i - 1].bg, BOTTOMLEFT, 0, 3)
        end
        StyleBackdrop(bg, 0.11, 0.11, 0.14, 0.72, 0.25, 0.24, 0.22, 0.45, 1)
        bg:SetHidden(true)

        local fill = WINDOW_MANAGER:CreateControl(name .. "_Fill", bg, CT_BACKDROP)
        fill:SetAnchor(TOPLEFT, bg, TOPLEFT, 1, 1)
        fill:SetDimensions(2, 17)
        StyleBackdrop(fill, 0.66, 0.00, 0.01, 0.55, 0, 0, 0, 0, 1)

        local lLbl = WINDOW_MANAGER:CreateControl(name .. "_L", bg, CT_LABEL)
        lLbl:SetFont("ZoFontGameSmall")
        lLbl:SetAnchor(LEFT, bg, LEFT, 6, 0)
        lLbl:SetDimensions(120, 19)
        lLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        lLbl:SetDrawLayer(DL_OVERLAY)

        local rLbl = WINDOW_MANAGER:CreateControl(name .. "_R", bg, CT_LABEL)
        rLbl:SetFont("ZoFontGameSmall")
        rLbl:SetAnchor(RIGHT, bg, RIGHT, -6, 0)
        rLbl:SetDimensions(160, 19)
        rLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        rLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        rLbl:SetDrawLayer(DL_OVERLAY)

        incomingTypePool[i] = { bg = bg, fill = fill, lLbl = lLbl, rLbl = rLbl }
    end
    return incomingTypePool
end

local function RenderIncomingTab(enc, elapsedSec)
    local rows = EnsureIncomingRows()
    local items = K.GetTopIncomingAbilities(enc, MAX_INCOMING_ROWS)
    local mr = K.GetEncounterMitigationRates(enc)
    local sub = KoS_SupportTracker_DetailWindow_IncomingHost_TableSub
    if sub then
        sub:SetText(string.format("%sTotal:%s %s%s|r  (%s/s)",
            COL_GRAY, COL_GRAY, COL_WHT, K.FormatCompactNumber(mr.incTotal), K.FormatCompactNumber(mr.incTotal / math.max(1, elapsedSec))))
    end
    local emptyLbl = KoS_SupportTracker_DetailWindow_IncomingHost_EmptyLbl
    if emptyLbl then emptyLbl:SetHidden(#items > 0) end

    local maxDmg = (#items > 0) and math.max(1, Num(items[1].totalDmg, 1)) or 1
    for i = 1, #rows do
        local r = rows[i]
        local it = items[i]
        if it then
            local typeLbl, typeRGBA = K.GetDamageTypeInfo(it.damageType)
            local barW = math.max(3, math.floor(594 * math.min(1, Num(it.totalDmg, 0) / maxDmg) + 0.5))
            r.fill:SetDimensions(barW, 24)
            r.fill:SetCenterColor(typeRGBA[1], typeRGBA[2], typeRGBA[3], 0.34)
            local ico = K.ResolveDisplayIcon and K.ResolveDisplayIcon(it.name, it.abilityId) or nil
            if ico and ico ~= "" then
                r.icon:SetTexture(ico)
                r.icon:SetHidden(false)
            else
                r.icon:SetTexture("/esoui/art/icons/ability_warrior_014.dds")
                r.icon:SetHidden(false)
            end
            local killTag = (it.kills > 0) and (COL_RED .. " [K]|r") or ""
            r.nameLbl:SetText(COL_WHT .. SmartTruncate(it.name, 26) .. "|r" .. killTag)
            r.typeLbl:SetText(COL_GRAY .. typeLbl .. "|r")
            r.shareLbl:SetText(COL_GOLD .. string.format("%.1f%%", it.sharePct) .. "|r")
            r.totLbl:SetText(COL_WHT .. K.FormatCompactNumber(it.totalDmg) .. "|r")
            r.hitsLbl:SetText(COL_GRAY .. tostring(it.hits) .. "|r")
            r.bdLbl:SetText(string.format("%s%d|r/%s%d|r", COL_OK, it.blocked, COL_GOLD, it.dodged))
            r.maxLbl:SetText(COL_RED .. K.FormatCompactNumber(it.maxHit) .. "|r")
            r.tips = {
                COL_GOLD .. it.name .. "|r  " .. COL_GRAY .. "(" .. it.sourceName .. " - " .. typeLbl .. ")|r",
                string.format("Total: %s (%.1f%% share)  |  Avg: %s  |  Min/Max: %s / %s",
                    K.FormatCompactNumber(it.totalDmg), it.sharePct,
                    K.FormatCompactNumber(it.avgHit), K.FormatCompactNumber(it.minHit), K.FormatCompactNumber(it.maxHit)),
                string.format("Outcomes: %d Nrm  |  %d Crit  |  %d Blk (%s post-blk)  |  %d Shd (%s)  |  %d Ddg",
                    it.normal, it.crit, it.blocked, K.FormatCompactNumber(it.blockedDmgTaken),
                    it.shielded, K.FormatCompactNumber(it.shieldedDmg), it.dodged),
            }
            if it.kills > 0 then
                r.tips[#r.tips + 1] = COL_RED .. string.format("Killing blows on you: %d", it.kills) .. "|r"
            end
            r.bg:SetHidden(false)
        else
            r.tips = nil
            r.bg:SetHidden(true)
        end
    end

    -- Damage type bars
    local tBars = EnsureIncomingTypeBars()
    local types = K.GetIncomingDamageTypeBreakdown(enc)
    for i = 1, #tBars do
        local tb = tBars[i]
        local td = types[i]
        if td then
            tb.fill:SetDimensions(math.max(3, math.floor(298 * (td.pct / 100) + 0.5)), 17)
            tb.fill:SetCenterColor(td.color[1], td.color[2], td.color[3], 0.55)
            tb.lLbl:SetText(COL_WHT .. td.label .. "|r " .. COL_GRAY .. "(" .. tostring(td.hits) .. "h)|r")
            tb.rLbl:SetText(string.format("%s%s|r %s(%.0f%%)|r", COL_WHT, K.FormatCompactNumber(td.dmg), COL_GOLD, td.pct))
            tb.bg:SetHidden(false)
        else
            tb.bg:SetHidden(true)
        end
    end

    local mixLbl = KoS_SupportTracker_DetailWindow_IncomingHost_HitMixLbl
    if mixLbl then
        mixLbl:SetText(string.format("%sNrm:|r %d  %sCrt:|r %d  %sBlk:|r %d (%.0f%%)\n%sDdg:|r %d (%.0f%%)  %sShd:|r %d (%s)",
            COL_GRAY, mr.normHits, COL_GRAY, mr.critHits, COL_OK, mr.blkHits, mr.blockRatePct,
            COL_GOLD, mr.ddgHits, mr.dodgeRatePct, COL_GRAY, mr.shdHits, K.FormatCompactNumber(mr.shdDmg)))
    end

    local deathBody = KoS_SupportTracker_DetailWindow_IncomingHost_DeathBody
    if deathBody then
        local pRecaps = enc.playerDeathRecaps or {}
        if #pRecaps == 0 then
            deathBody:SetText(COL_OK .. "No personal deaths recorded this fight.|r\n\n" .. COL_GRAY .. "When you die in combat, the exact last 6 incoming hits appear here with [BLK], [DDG], [SHD], and [CRT] tags.|r")
        else
            local last = pRecaps[#pRecaps]
            local out = {
                string.format("%sDied @ %.1fs|r — %s%s|r (%s)", COL_RED, Num(last.atMs, 0) / 1000, COL_WHT, SmartTruncate(last.killer, 20), SmartTruncate(last.source, 16)),
            }
            for i = #last.hits, 1, -1 do
                local h = last.hits[i]
                local tagCol = (h.kind == "BLK") and COL_OK or ((h.kind == "DDG" or h.kind == "SHD") and COL_GOLD or COL_RED)
                out[#out + 1] = string.format("%s[%s]|r %s%-18s|r %s%s|r",
                    tagCol, h.kind, COL_WHT, SmartTruncate(h.name, 18),
                    (h.kind == "DDG") and COL_OK or COL_WHT, (h.kind == "DDG") and "DODGED" or K.FormatCompactNumber(h.val))
            end
            if #pRecaps > 1 then
                out[#out + 1] = COL_GRAY .. string.format("(%d total deaths this pull)", #pRecaps) .. "|r"
            end
            deathBody:SetText(table.concat(out, "\n"))
        end
    end
end

local timelineCols = { c1 = {}, c2 = {}, c3 = {}, t1 = {}, t2 = {} }
local TIMELINE_SLOTS = 60

local function FormatClock(sec)
    local s = math.max(0, math.floor(Num(sec, 0) + 0.5))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function EnsureTimelineBars()
    if #timelineCols.c1 > 0 then return timelineCols end
    local p1 = KoS_SupportTracker_DetailWindow_TimelineHost_Chart1Plot
    local p2 = KoS_SupportTracker_DetailWindow_TimelineHost_Chart2Plot
    local p3 = KoS_SupportTracker_DetailWindow_TimelineHost_Chart3Plot
    if not p1 or not p2 or not p3 or not WINDOW_MANAGER then return timelineCols end
    local plotW, plotH = 920, 84
    local step = plotW / TIMELINE_SLOTS
    local barW = math.max(4, math.floor(step - 2))

    local function MakeChartColumn(parentCtrl, prefix, i)
        local xOff = math.floor((i - 1) * step)
        local hit = WINDOW_MANAGER:CreateControl(prefix .. "_Hit_" .. i, parentCtrl, CT_CONTROL)
        hit:SetDimensions(math.floor(step), plotH)
        hit:SetAnchor(BOTTOMLEFT, parentCtrl, BOTTOMLEFT, xOff, 0)
        hit:SetMouseEnabled(true)

        local primary = WINDOW_MANAGER:CreateControl(prefix .. "_Pri_" .. i, hit, CT_BACKDROP)
        primary:SetAnchor(BOTTOMLEFT, hit, BOTTOMLEFT, 1, 0)
        primary:SetDimensions(barW, 1)
        StyleBackdrop(primary, 0.24, 0.62, 0.44, 0.85, 0, 0, 0, 0, 1)
        primary:SetHidden(true)

        local secondary = WINDOW_MANAGER:CreateControl(prefix .. "_Sec_" .. i, hit, CT_BACKDROP)
        secondary:SetAnchor(BOTTOMLEFT, primary, TOPLEFT, 0, 0)
        secondary:SetDimensions(barW, 1)
        StyleBackdrop(secondary, 0.55, 0.52, 0.42, 0.55, 0, 0, 0, 0, 1)
        secondary:SetHidden(true)

        local marker = WINDOW_MANAGER:CreateControl(prefix .. "_Mrk_" .. i, hit, CT_BACKDROP)
        marker:SetAnchor(BOTTOM, hit, BOTTOM, 0, 0)
        marker:SetDimensions(2, plotH)
        StyleBackdrop(marker, 0.95, 0.80, 0.35, 0.95, 0, 0, 0, 0, 1)
        marker:SetHidden(true)

        local ref = { hit = hit, primary = primary, secondary = secondary, marker = marker, tips = nil }
        hit:SetHandler("OnMouseEnter", function()
            if ref.tips and InitializeTooltip and InformationTooltip then
                InitializeTooltip(InformationTooltip, hit, TOP, 0, -6)
                for idx, l in ipairs(ref.tips) do
                    local font = (idx == 1) and "ZoFontGameBold" or "ZoFontGameSmall"
                    InformationTooltip:AddLine(l, font)
                end
            end
        end)
        hit:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then
                ClearTooltip(InformationTooltip)
            elseif InformationTooltip then
                InformationTooltip:ClearLines()
            end
        end)
        return ref
    end

    local function MakeAxisTicks(axisCtrl, prefix)
        local ticks = {}
        if not axisCtrl then return ticks end
        axisCtrl:SetText("")
        local specs = {
            { pt = LEFT,   ox = 0,    align = TEXT_ALIGN_LEFT },
            { pt = CENTER, ox = -230, align = TEXT_ALIGN_CENTER },
            { pt = CENTER, ox = 0,    align = TEXT_ALIGN_CENTER },
            { pt = CENTER, ox = 230,  align = TEXT_ALIGN_CENTER },
            { pt = RIGHT,  ox = 0,    align = TEXT_ALIGN_RIGHT },
        }
        for i, sp in ipairs(specs) do
            local lbl = WINDOW_MANAGER:CreateControl(prefix .. "_Tick_" .. i, axisCtrl, CT_LABEL)
            lbl:SetFont("ZoFontGameSmall")
            lbl:SetAnchor(sp.pt, axisCtrl, sp.pt, sp.ox, 0)
            lbl:SetDimensions(60, 14)
            lbl:SetHorizontalAlignment(sp.align)
            lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            lbl:SetDrawLayer(DL_OVERLAY)
            lbl:SetText("")
            ticks[i] = lbl
        end
        return ticks
    end

    timelineCols.t1 = MakeAxisTicks(KoS_SupportTracker_DetailWindow_TimelineHost_Chart1Axis, "KoS_ST_TL1")
    timelineCols.t2 = MakeAxisTicks(KoS_SupportTracker_DetailWindow_TimelineHost_Chart2Axis, "KoS_ST_TL2")

    for i = 1, TIMELINE_SLOTS do
        timelineCols.c1[i] = MakeChartColumn(p1, "KoS_ST_TL1", i)
        timelineCols.c2[i] = MakeChartColumn(p2, "KoS_ST_TL2", i)
        timelineCols.c3[i] = MakeChartColumn(p3, "KoS_ST_TL3", i)
    end
    return timelineCols
end

local function RenderTimelineTab(enc, elapsedSec)
    local cols = EnsureTimelineBars()
    local tl = enc.timeline or {}
    local bMs = math.max(1000, Num(enc.timelineBucketMs, 1000))
    local plotH = 84
    local nB = #tl

    -- Downsample timeline buckets cleanly into TIMELINE_SLOTS columns
    local slots = {}
    local maxH, maxEff, maxD = 1, 0, 1
    local sumEff, sumOvh, sumInc, hornCount, deathCount = 0, 0, 0, 0, 0
    if nB > 0 then
        local count = math.min(TIMELINE_SLOTS, nB)
        for s = 1, count do
            local iStart = math.floor(((s - 1) * nB) / count) + 1
            local iEnd = math.floor((s * nB) / count)
            if iEnd < iStart then iEnd = iStart end
            local effH, ovhH, incD, blkD, shdD, bTime, dTime, uGain = 0, 0, 0, 0, 0, 0, 0, 0
            local hasHorn, hasDeath, hasSelfDeath = false, false, false
            local tStart = Num(tl[iStart].t, 0) / 1000
            local tEnd = (Num(tl[iEnd].t, 0) + bMs) / 1000
            local spanMs = math.max(1, (iEnd - iStart + 1) * bMs)
            for j = iStart, iEnd do
                local b = tl[j]
                if b then
                    effH = effH + Num(b.effH, 0)
                    ovhH = ovhH + Num(b.ovhH, 0)
                    incD = incD + Num(b.incD, 0)
                    blkD = blkD + Num(b.blkD, 0)
                    shdD = shdD + Num(b.shdD, 0)
                    bTime = bTime + Num(b.buffMs, 0)
                    dTime = dTime + Num(b.debuffMs, 0)
                    uGain = uGain + Num(b.ultGain, 0)
                    if b.horn then hasHorn = true end
                    if b.death then hasDeath = true end
                    if b.selfDeath then hasSelfDeath = true; hasDeath = true end
                end
            end
            local spanSec = spanMs / 1000
            local hRate = effH / spanSec
            local oRate = ovhH / spanSec
            local dRate = incD / spanSec
            if (hRate + oRate) > maxH then maxH = hRate + oRate end
            if hRate > maxEff then maxEff = hRate end
            if dRate > maxD then maxD = dRate end
            sumEff = sumEff + effH
            sumOvh = sumOvh + ovhH
            sumInc = sumInc + incD
            if hasHorn then hornCount = hornCount + 1 end
            if hasDeath then deathCount = deathCount + 1 end
            slots[s] = {
                tStart = tStart, tEnd = tEnd,
                hRate = hRate, oRate = oRate, dRate = dRate,
                blkRate = blkD / spanSec, shdRate = shdD / spanSec,
                buffPct = math.min(100, (bTime / spanMs) * 100),
                debuffPct = math.min(100, (dTime / spanMs) * 100),
                uGain = uGain, horn = hasHorn, death = hasDeath, selfDeath = hasSelfDeath,
            }
        end
    end

    for i = 1, TIMELINE_SLOTS do
        local sl = slots[i]
        local c1, c2, c3 = cols.c1[i], cols.c2[i], cols.c3[i]
        if sl and c1 and c2 and c3 then
            local tip = {
                string.format("%s%s - %s|r", COL_GOLD, FormatClock(sl.tStart), FormatClock(sl.tEnd)),
                string.format("Real Heal: %s%s/s|r  |  Extra: %s%s/s|r", COL_OK, K.FormatCompactNumber(sl.hRate), COL_GRAY, K.FormatCompactNumber(sl.oRate)),
                string.format("Damage Taken: %s%s/s|r  (Blocked %s/s, Shielded %s/s)", COL_RED, K.FormatCompactNumber(sl.dRate), K.FormatCompactNumber(sl.blkRate), K.FormatCompactNumber(sl.shdRate)),
                string.format("Buffs Up: %s%.0f%%|r  |  Boss Debuffs: %s%.0f%%|r  |  Ult Gained: +%.0f", COL_GOLD, sl.buffPct, COL_RED, sl.debuffPct, sl.uGain),
            }
            if sl.horn then tip[#tip + 1] = COL_GOLD .. "Event: You Used an Ult|r" end
            if sl.selfDeath then
                tip[#tip + 1] = "|cFFF0B8Event: YOU DIED here|r"
            elseif sl.death then
                tip[#tip + 1] = COL_RED .. "Event: Teammate Died|r"
            end

            -- Chart 1: HPS (sage green) + Overheal stacked (muted gold-gray)
            local eh = math.floor((sl.hRate / maxH) * (plotH - 2) + 0.5)
            local oh = math.floor((sl.oRate / maxH) * (plotH - 2) + 0.5)
            local slotBarW = math.max(4, math.floor((920 / TIMELINE_SLOTS) - 2))
            if eh > 0 then
                c1.primary:SetDimensions(slotBarW, math.max(2, math.min(plotH - 2, eh)))
                c1.primary:SetCenterColor(0.26, 0.66, 0.46, 0.88)
                c1.primary:SetHidden(false)
            else
                c1.primary:SetHidden(true)
            end
            if oh > 0 then
                c1.secondary:ClearAnchors()
                if eh > 0 then
                    c1.secondary:SetAnchor(BOTTOMLEFT, c1.primary, TOPLEFT, 0, 0)
                else
                    c1.secondary:SetAnchor(BOTTOMLEFT, c1.hit, BOTTOMLEFT, 1, 0)
                end
                c1.secondary:SetDimensions(slotBarW, math.max(2, math.min(plotH - eh, oh)))
                c1.secondary:SetCenterColor(0.62, 0.58, 0.46, 0.46)
                c1.secondary:SetHidden(false)
            else
                c1.secondary:SetHidden(true)
            end
            c1.marker:SetHidden(not sl.horn)
            if sl.horn then c1.marker:SetCenterColor(0.95, 0.82, 0.36, 0.72) end
            c1.tips = tip

            -- Chart 2: Incoming Damage (crimson) + Blocked/Shielded indicator (gold base)
            local dh = math.floor((sl.dRate / maxD) * (plotH - 2) + 0.5)
            local mh = math.floor(((sl.blkRate + sl.shdRate) / maxD) * (plotH - 2) + 0.5)
            if dh > 0 then
                c2.primary:SetDimensions(slotBarW, math.max(2, math.min(plotH - 2, dh)))
                c2.primary:SetCenterColor(0.66, 0.00, 0.01, 0.86)
                c2.primary:SetHidden(false)
            else
                c2.primary:SetHidden(true)
            end
            if mh > 0 then
                c2.secondary:ClearAnchors()
                c2.secondary:SetAnchor(BOTTOMLEFT, c2.hit, BOTTOMLEFT, 1, 0)
                c2.secondary:SetDimensions(slotBarW, math.max(2, math.min(plotH - 2, mh)))
                c2.secondary:SetCenterColor(0.88, 0.70, 0.16, 0.78)
                c2.secondary:SetHidden(false)
            else
                c2.secondary:SetHidden(true)
            end
            c2.marker:SetHidden(not sl.death)
            if sl.selfDeath then
                c2.marker:SetCenterColor(1.0, 0.94, 0.72, 1.0)
            elseif sl.death then
                c2.marker:SetCenterColor(1.0, 0.22, 0.22, 0.95)
            end
            c2.tips = tip

            -- Chart 3: Dual-track coverage (top gold Buff %, bottom crimson Debuff %)
            -- Keep upward offset NEGATIVE (-38) so gold bar sits strictly above crimson track and inside chart bounds
            local bh = math.floor((sl.buffPct / 100) * 32 + 0.5)
            local dbh = math.floor((sl.debuffPct / 100) * 32 + 0.5)
            if dbh > 0 then
                c3.primary:SetDimensions(slotBarW, math.max(2, math.min(32, dbh)))
                c3.primary:SetCenterColor(0.66, 0.00, 0.01, 0.85)
                c3.primary:SetHidden(false)
            else
                c3.primary:SetHidden(true)
            end
            if bh > 0 then
                c3.secondary:ClearAnchors()
                c3.secondary:SetAnchor(BOTTOMLEFT, c3.hit, BOTTOMLEFT, 1, -38)
                c3.secondary:SetDimensions(slotBarW, math.max(2, math.min(32, bh)))
                c3.secondary:SetCenterColor(0.88, 0.70, 0.16, 0.88)
                c3.secondary:SetHidden(false)
            else
                c3.secondary:SetHidden(true)
            end
            if sl.selfDeath then
                c3.marker:SetCenterColor(1.0, 0.94, 0.72, 1.0)
                c3.marker:SetHidden(false)
            elseif sl.death then
                c3.marker:SetCenterColor(1.0, 0.22, 0.22, 0.95)
                c3.marker:SetHidden(false)
            elseif sl.horn then
                c3.marker:SetCenterColor(0.98, 0.86, 0.42, 0.90)
                c3.marker:SetHidden(false)
            else
                c3.marker:SetHidden(true)
            end
            c3.tips = tip
        else
            if c1 then c1.primary:SetHidden(true); c1.secondary:SetHidden(true); c1.marker:SetHidden(true); c1.tips = nil end
            if c2 then c2.primary:SetHidden(true); c2.secondary:SetHidden(true); c2.marker:SetHidden(true); c2.tips = nil end
            if c3 then c3.primary:SetHidden(true); c3.secondary:SetHidden(true); c3.marker:SetHidden(true); c3.tips = nil end
        end
    end

    local s1 = KoS_SupportTracker_DetailWindow_TimelineHost_Chart1Stats
    if s1 then
        s1:SetText(string.format("%sBest Real:|r %s%s/s|r  %sBiggest Total:|r %s%s/s|r  %sAvg:|r %s%s/s|r  %sExtra:|r %s",
            COL_GRAY, COL_OK, K.FormatCompactNumber(maxEff), COL_GRAY, COL_GOLD, K.FormatCompactNumber(maxH), COL_GRAY, COL_WHT, K.FormatCompactNumber(sumEff / math.max(1, elapsedSec)), COL_GRAY, K.FormatCompactNumber(sumOvh)))
    end
    local s2 = KoS_SupportTracker_DetailWindow_TimelineHost_Chart2Stats
    if s2 then
        s2:SetText(string.format("%sBiggest:|r %s%s/s|r   %sAvg:|r %s%s/s|r   %sDeaths:|r %s%d|r",
            COL_GRAY, COL_RED, K.FormatCompactNumber(maxD), COL_GRAY, COL_WHT, K.FormatCompactNumber(sumInc / math.max(1, elapsedSec)), COL_GRAY, (deathCount > 0) and COL_RED or COL_OK, deathCount))
    end
    local s3 = KoS_SupportTracker_DetailWindow_TimelineHost_Chart3Stats
    if s3 then
        local bPct = math.min(100, (Num(enc.buffActiveTimeMs, 0) / math.max(1, Num(enc.activeTimeMs, 0))) * 100)
        local dPct = math.min(100, (Num(enc.debuffActiveTimeMs, 0) / math.max(1, Num(enc.activeTimeMs, 0))) * 100)
        s3:SetText(string.format("%sBuffs Up:|r %s%.0f%%|r   %sBoss Debuffs Up:|r %s%.0f%%|r   %sUlts Used:|r %s%d|r",
            COL_GRAY, COL_GOLD, bPct, COL_GRAY, COL_RED, dPct, COL_GRAY, COL_WHT, hornCount))
    end
    local tickTexts = {
        COL_GRAY .. "0:00|r",
        COL_GRAY .. FormatClock(elapsedSec * 0.25) .. "|r",
        COL_GRAY .. FormatClock(elapsedSec * 0.50) .. "|r",
        COL_GRAY .. FormatClock(elapsedSec * 0.75) .. "|r",
        COL_GRAY .. FormatClock(elapsedSec) .. "|r",
    }
    for i = 1, 5 do
        if cols.t1[i] then cols.t1[i]:SetText(tickTexts[i]) end
        if cols.t2[i] then cols.t2[i]:SetText(tickTexts[i]) end
    end
    if KoS_SupportTracker_DetailWindow_TimelineHost_Chart1Axis then KoS_SupportTracker_DetailWindow_TimelineHost_Chart1Axis:SetText("") end
    if KoS_SupportTracker_DetailWindow_TimelineHost_Chart2Axis then KoS_SupportTracker_DetailWindow_TimelineHost_Chart2Axis:SetText("") end
end

local function SetDetailBodyPanelsVisible(showColumns, showIncoming, showTimeline)
    local cols = {
        KoS_SupportTracker_DetailWindow_Col1BG, KoS_SupportTracker_DetailWindow_Col1Hdr, KoS_SupportTracker_DetailWindow_Row1, KoS_SupportTracker_DetailWindow_Col1SubHdr, KoS_SupportTracker_DetailWindow_Row2,
        KoS_SupportTracker_DetailWindow_Col2BG, KoS_SupportTracker_DetailWindow_Col2Hdr, KoS_SupportTracker_DetailWindow_Row3, KoS_SupportTracker_DetailWindow_Col2SubHdr, KoS_SupportTracker_DetailWindow_Row4,
        KoS_SupportTracker_DetailWindow_Col3BG, KoS_SupportTracker_DetailWindow_Col3Hdr, KoS_SupportTracker_DetailWindow_Row5, KoS_SupportTracker_DetailWindow_Col3SubHdr, KoS_SupportTracker_DetailWindow_Row6,
    }
    for _, ctrl in ipairs(cols) do
        if ctrl then ctrl:SetHidden(not showColumns) end
    end
    if KoS_SupportTracker_DetailWindow_IncomingHost then
        KoS_SupportTracker_DetailWindow_IncomingHost:SetHidden(not showIncoming)
    end
    if KoS_SupportTracker_DetailWindow_TimelineHost then
        KoS_SupportTracker_DetailWindow_TimelineHost:SetHidden(not showTimeline)
    end
    if not showTimeline then
        if ClearTooltip and InformationTooltip then
            ClearTooltip(InformationTooltip)
        end
        for _, bucket in pairs(timelineCols) do
            for _, ref in ipairs(bucket) do
                if ref.primary then ref.primary:SetHidden(true) end
                if ref.secondary then ref.secondary:SetHidden(true) end
                if ref.marker then ref.marker:SetHidden(true) end
            end
        end
    end
end

function K.UpdateDetailWindow()
    local win = KoS_SupportTracker_DetailWindow
    if not win or win:IsHidden() then return end
    UpdateTabLabels()
    ApplyDetailTabLayout()
    local enc, isLive = K.GetViewedEncounter()
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local elapsedSec = math.max(1, activeMs / 1000)
    local modeTag = isLive and K.DetectModeProfile() or K.GetEncounterMode(enc)
    local modeChecklist, modeKind = K.GetActiveChecklist(modeTag, isLive and state.role or (enc.role or state.role))

    local debuffPct = math.min(100, (Num(enc.debuffActiveTimeMs, 0) / activeMs) * 100)
    local selfDebuffPct = math.min(100, (Num(enc.debuffSelfUptimeMs, 0) / activeMs) * 100)
    local extDebuffPct = math.min(100, (Num(enc.debuffExternalUptimeMs, 0) / activeMs) * 100)
    local rawHeal = Num(enc.rawHealing, 0)
    local effHeal = Num(enc.effectiveHealing, 0)
    local selfEffHeal = Num(enc.selfEffectiveHealing, 0)
    local selfOverHeal = Num(enc.selfOverhealing, 0)
    local grpEffHeal = Num(enc.groupEffectiveHealing, 0)
    local grpOverHeal = Num(enc.groupOverhealing, 0)
    local splitTotal = math.max(1, selfEffHeal + grpEffHeal)
    local selfSplitPct = (selfEffHeal / splitTotal) * 100
    local grpSplitPct = (grpEffHeal / splitTotal) * 100
    local hotHeal = Num(enc.hotHealing, 0)
    local directHeal = Num(enc.directHealing, 0)
    local overhealVal = Num(enc.overhealing, math.max(0, rawHeal - effHeal))
    local overhealPct = (rawHeal > 0) and ((overhealVal / rawHeal) * 100) or 0
    local effPct = (rawHeal > 0) and math.max(0, math.min(100, (effHeal / rawHeal) * 100)) or 0
    local hps = effHeal / elapsedSec
    local healTicks = Num(enc.healTicks, 0)
    local healCrits = Num(enc.healCrits, 0)
    local critPct = (healTicks > 0) and ((healCrits / healTicks) * 100) or 0
    local incTotal = Num(enc.incomingTotal, 0)
    local incHits = Num(enc.incomingHits, 0)
    local incDps = incTotal / elapsedSec
    local mr = K.GetEncounterMitigationRates(enc)
    local blkDmgTaken = mr.blkDmgTaken
    local blkHits = mr.blkHits
    local shdDmg = mr.shdDmg
    local shdHits = mr.shdHits
    local dodgedHits = mr.ddgHits
    local blkRatePct = mr.blockRatePct
    local ddgRatePct = mr.dodgeRatePct
    local shdPct = mr.shieldPct
    local magReg = Num(enc.magickaRegained, 0)
    local magSp = Num(enc.magickaSpent, 0)
    local stmReg = Num(enc.staminaRegained, 0)
    local stmSp = Num(enc.staminaSpent, 0)
    local magNet = magReg - magSp
    local stmNet = stmReg - stmSp
    local ultInPerSec = Num(enc.ultimateGained, 0) / elapsedSec
    local ultOutPerSec = Num(enc.ultimateSpent, 0) / elapsedSec
    local ultWasteSec = Num(enc.timeAtFullUltMs, 0) / 1000
    local tauntHits = Num(enc.tauntHits, 0)
    local tauntDrops = Num(enc.tauntDropCount, 0)
    local activeTaunts = K.GetActiveTauntCount(enc, K.NowMs())
    local synergies = Num(enc.synergyCount, 0)
    local ccBreaks = Num(enc.ccBreakCount, 0)
    local purges = Num(enc.purgeCount, 0)
    local rosterCap = K.GetActiveGroupSize(enc)
    local obsUnits = K.CountTableEntries(enc.groupObservedUnits)
    local liveOvr = (K.savedVars and K.savedVars.modeOverride) or "auto"
    local modeOverride = isLive and ((liveOvr ~= "auto") and ("LOCKED: " .. liveOvr) or "auto")
        or ((liveOvr ~= "auto") and ("saved | live LOCK: " .. liveOvr) or "saved")
    local gradeRoleOverride = (state.consoleTab == "tank" or state.consoleTab == "healer") and state.consoleTab or nil
    local effectiveRoleFallback = gradeRoleOverride or (K.InferEffectiveRole and K.InferEffectiveRole(enc)) or state.role or "healer"
    local covPct, covGrade = K.GetTrackedCoverageSummary(enc, effectiveRoleFallback)

    local isIdleStandby = isLive and (not state.inCombat) and (string.lower(tostring(enc.label or "")) == "standby")
    local statusText
    local statusPlain
    if isLive then
        if state.inCombat then
            statusText = COL_RED .. "LIVE|r"
            statusPlain = "LIVE"
        elseif isIdleStandby then
            statusText = ""
            statusPlain = ""
        else
            statusText = COL_OK .. "STANDBY|r"
            statusPlain = "STANDBY"
        end
    else
        statusPlain = string.format("#%d/%d", state.selectedEncounterIndex, #state.encounters)
        statusText = COL_GOLD .. statusPlain .. "|r"
    end
    local timerPlain = string.format("%.1fs", elapsedSec)
    local gradePlain = isIdleStandby and "[-]" or ((covGrade == "N/A") and "[N/A]" or string.format("[%s %.0f%%]", covGrade, covPct))
    local suffixPlain = ((statusPlain ~= "") and (" " .. statusPlain) or "") .. " " .. timerPlain .. " " .. gradePlain
    local maxBossChars = math.max(0, 32 - string.len(suffixPlain))
    local normLbl = (maxBossChars >= 4) and SmartTruncate(K.NormalizeEncounterLabelMode(enc.label, modeTag), maxBossChars) or ""

    local accountName = K.GetAccountDisplayName and K.GetAccountDisplayName() or ""
    local gradeCol = (isIdleStandby or covGrade == "N/A") and COL_GRAY or ((covGrade == "A") and COL_OK or ((covGrade == "B" or covGrade == "C") and COL_GOLD or COL_RED))
    local titleRole = (state.role == "tank") and (COL_RED .. "[Tank]|r") or (COL_GOLD .. "[Healer]|r")
    local modeBadgeCol = (isLive and liveOvr ~= "auto") and COL_GOLD or COL_WHT
    local modeBadgeTxt = (isLive and liveOvr ~= "auto") and (modeTag .. "*") or modeTag
    KoS_SupportTracker_DetailWindow_Title:SetText(string.format("%sKoS|r %sSupport Console|r %sv%s|r %s[%s]|r %s %s%s|r", COL_CRIMSON, COL_WHT, COL_GRAY, K.VERSION, modeBadgeCol, modeBadgeTxt, titleRole, COL_GRAY, accountName))
    K.ApplyDetailWindowScale()
    local lblPart = (normLbl ~= "") and (COL_GRAY .. normLbl .. "|r ") or ""
    local statusPart = (statusText ~= "") and (statusText .. " ") or ""
    KoS_SupportTracker_DetailWindow_Subtitle:SetText(string.format("%s%s%s%s|r %s%s|r", lblPart, statusPart, COL_WHT, timerPlain, gradeCol, gradePlain))
    KoS_SupportTracker_DetailWindow_HistoryLabel:SetText(FormatRecentFightsStrip())
    if KoS_SupportTracker_GradePopup and not KoS_SupportTracker_GradePopup:IsHidden() then
        if KoS_SupportTracker_DetailWindow and KoS_SupportTracker_DetailWindow.GetScale then
            KoS_SupportTracker_GradePopup:SetScale(KoS_SupportTracker_DetailWindow:GetScale())
        end
        if K.PopulateGradePopup then K.PopulateGradePopup(enc) end
    end

    HideAllBarPools()
    KoS_SupportTracker_DetailWindow_Col2BG:SetHidden(false)

    local isIncomingTab = (state.consoleTab == "incoming")
    local isTimelineTab = (state.consoleTab == "timeline")
    SetDetailBodyPanelsVisible(not isIncomingTab and not isTimelineTab, isIncomingTab, isTimelineTab)

    local bossFilterBtn = KoS_SupportTracker_DetailWindow_BossFilterBtn
    if bossFilterBtn then
        local showBossFilter = (state.consoleTab == "tank" or state.consoleTab == "skills")
        bossFilterBtn:SetHidden(not showBossFilter)
        if showBossFilter and KoS_SupportTracker_DetailWindow_BossFilterBtn_Label then
            local bLabel = (state.selectedBossFilter and state.selectedBossFilter ~= "") and SmartTruncate(state.selectedBossFilter, 11) or "All Bosses"
            KoS_SupportTracker_DetailWindow_BossFilterBtn_Label:SetText(COL_GOLD .. bLabel .. "|r")
        end
    end
    local cmpTargetBtn = KoS_SupportTracker_DetailWindow_CmpTargetBtn
    if cmpTargetBtn then
        local showCmpTarget = (state.consoleTab == "compare")
        cmpTargetBtn:SetHidden(not showCmpTarget)
        if showCmpTarget and KoS_SupportTracker_DetailWindow_CmpTargetBtn_Label then
            local mode = state.compareTargetMode or "prev"
            local modeLabel = (mode == "best") and "Best Pull" or ((mode == "cohealer") and "Co-Healer" or ((mode == "cotank") and "Co-Tank" or "Prev Pull"))
            KoS_SupportTracker_DetailWindow_CmpTargetBtn_Label:SetText(COL_GOLD .. modeLabel .. "|r")
        end
    end

    if isIncomingTab then
        RenderIncomingTab(enc, elapsedSec)
    elseif isTimelineTab then
        RenderTimelineTab(enc, elapsedSec)
    elseif state.consoleTab == "group" then
        local gCount = K.GetActiveGroupSize(enc)
        local isSoloGroup = (modeTag == "Solo" and gCount <= 1)
        local isFourMan = (not isSoloGroup and gCount <= 4)
        if isSoloGroup then
            KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. "SOLO SUPPORT SUMMARY|r")
            KoS_SupportTracker_DetailWindow_Row1:SetText(K.FormatPlayerRosterSupportLines(enc, 1, 1))
            KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "MY TRACKED BUFFS|r")
            KoS_SupportTracker_DetailWindow_Row2:SetText(K.FormatPlayerBuffCoverageLines(enc, 1, 1))
            KoS_SupportTracker_DetailWindow_Col2BG:SetHidden(true)
            KoS_SupportTracker_DetailWindow_Col2Hdr:SetText("")
            KoS_SupportTracker_DetailWindow_Row3:SetText("")
            KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText("")
            KoS_SupportTracker_DetailWindow_Row4:SetText("")
            KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_RED .. "DEATH RECAP|r")
            KoS_SupportTracker_DetailWindow_Row5:SetText(K.FormatDeathRecapLines(enc, 3))
        elseif isFourMan then
            KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. "HEALING RECEIVED (1-4)|r")
            KoS_SupportTracker_DetailWindow_Row1:SetText(K.FormatPlayerRosterSupportLines(enc, 4, 1))
            KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "TRACKED BUFFS (1-4)|r")
            KoS_SupportTracker_DetailWindow_Row2:SetText(K.FormatPlayerBuffCoverageLines(enc, 4, 1))
            KoS_SupportTracker_DetailWindow_Col2BG:SetHidden(false)
            KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. "SUPPORT OUTPUT (PEER SYNC)|r")
            KoS_SupportTracker_DetailWindow_Row3:SetText(K.FormatPeerOutputLines(enc, 4))
            KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_GOLD .. "PEER SYNC NOTE|r")
            KoS_SupportTracker_DetailWindow_Row4:SetText(COL_GRAY .. "Peer sync shares live HPS, OH%, and current Ult charge/cost (using the peer's actual Ult name when known, or Ult). Live Ult/s is not broadcast by LibGroupCombatStats.|r")
            KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_RED .. "GROUP DEATH RECAPS|r")
            KoS_SupportTracker_DetailWindow_Row5:SetText(K.FormatDeathRecapLines(enc, 5))
        else
            KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. "HEALING RECEIVED (1-6)|r")
            KoS_SupportTracker_DetailWindow_Row1:SetText(K.FormatPlayerRosterSupportLines(enc, 6, 1))
            KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "TRACKED BUFFS (1-6)|r")
            KoS_SupportTracker_DetailWindow_Row2:SetText(K.FormatPlayerBuffCoverageLines(enc, 6, 1))
            KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. "HEALING RECEIVED (7-12)|r")
            KoS_SupportTracker_DetailWindow_Row3:SetText(K.FormatPlayerRosterSupportLines(enc, 6, 7))
            KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_GOLD .. "TRACKED BUFFS (7-12)|r")
            KoS_SupportTracker_DetailWindow_Row4:SetText(K.FormatPlayerBuffCoverageLines(enc, 6, 7))
            KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_RED .. "GROUP DEATH RECAPS|r")
            KoS_SupportTracker_DetailWindow_Row5:SetText(K.FormatDeathRecapLines(enc, 5))
        end
        local peerHdr = (state.syncActive and (COL_OK .. "LIVE SUPPORT SYNC (@NAMES)|r")) or (COL_GOLD .. "SUPPORT SYNC (@NAMES)|r")
        KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(peerHdr)
        KoS_SupportTracker_DetailWindow_Row6:SetText(K.FormatSyncedPeersLines(enc, 4))
    elseif state.consoleTab == "skills" then
        KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. "META SETS & PROCS|r")
        KoS_SupportTracker_DetailWindow_Row1:SetText(K.FormatMetaSetLines(enc, 7))
        KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "PLAYER SUPPORT & DEATH RECAP|r")
        KoS_SupportTracker_DetailWindow_Row2:SetText(K.FormatPlayerRosterSupportLines(enc, 5) .. "\n" .. K.FormatDeathRecapLines(enc, 2))
        KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. "PER-PLAYER BUFF GAPS|r")
        KoS_SupportTracker_DetailWindow_Row3:SetText(K.FormatGroupBuffAttributionLines(enc, 4) .. "\n\n" .. K.FormatLowestAllyLine(enc))
        KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_RED .. "HORN OVERLAP & SYNERGIES|r")
        KoS_SupportTracker_DetailWindow_Row4:SetText(K.FormatHornOverlapLine(enc) .. "\n" .. K.FormatGapCalloutLines(enc, 3))
        KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_RED .. "BOSS DEBUFF AUDIT|r")
        KoS_SupportTracker_DetailWindow_Row5:SetText(COL_GRAY .. "No boss debuffs tracked yet.|r")
        RenderBarPool("col3_top", KoS_SupportTracker_DetailWindow_Col3BG, KoS_SupportTracker_DetailWindow_Col3Hdr, 304, 8, 19, 2, BuildBossDebuffBarItems(enc, 8), KoS_SupportTracker_DetailWindow_Row5)
        KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(COL_GOLD .. "TOP TANK / SUPPORT SKILLS|r")
        KoS_SupportTracker_DetailWindow_Row6:SetText(K.FormatSkillBreakdownLines(enc, "tank", 5))
    elseif state.consoleTab == "compare" then
        local cmpMode = state.compareTargetMode or "prev"
        if cmpMode == "cohealer" or cmpMode == "cotank" then
            local peerRole = (cmpMode == "cotank") and "tank" or "healer"
            local roleTitle = (peerRole == "tank") and "TANKS" or "HEALERS"
            local peerPkt, peerName = K.GetSyncedPeerByRole and K.GetSyncedPeerByRole(enc, peerRole)
            if not peerPkt then
                KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. roleTitle .. " SYNC|r")
                KoS_SupportTracker_DetailWindow_Row1:SetText(COL_GRAY .. "No synced " .. ((peerRole == "tank") and "co-tank" or "co-healer") .. " report for this pull.\nBoth players need KoS Support Console v4.0.0+." .. "|r")
                KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "STATUS|r")
                KoS_SupportTracker_DetailWindow_Row2:SetText(COL_GRAY .. "End-of-fight sync only (zero trial FPS overhead).\nPassive stats are never guessed or faked." .. "|r")
                KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. "UPTIME COMPARISON|r")
                KoS_SupportTracker_DetailWindow_Row3:SetText(COL_GRAY .. "Waiting for peer KOS4 packet...|r")
                KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_GOLD .. "HORN & OVERLAPS|r")
                KoS_SupportTracker_DetailWindow_Row4:SetText(K.FormatHornOverlapLine(enc))
                KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_GOLD .. "YOUR SUPPORT SETS|r")
                KoS_SupportTracker_DetailWindow_Row5:SetText((K.GetActiveSupportSetsLabel and K.GetActiveSupportSetsLabel(enc)) or (COL_GRAY .. "No sets detected|r"))
                KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(COL_GOLD .. "PEER SUPPORT SETS|r")
                KoS_SupportTracker_DetailWindow_Row6:SetText(COL_GRAY .. "Not received.|r")
            else
                local myPkt = K.BuildPostFightSummaryPacket and K.BuildPostFightSummaryPacket(enc) or {}
                local myU = myPkt.uptimes or {}
                local pU = peerPkt.uptimes or {}
                KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. roleTitle .. " (" .. SmartTruncate(peerName, 16) .. ")|r")
                if peerRole == "healer" then
                    KoS_SupportTracker_DetailWindow_Row1:SetText(table.concat({
                        string.format("%sEff HPS:|r %.0f vs %.0f (%+.0f/s)", COL_GRAY, Num(myPkt.effHps, 0), Num(peerPkt.effHps, 0), Num(myPkt.effHps, 0) - Num(peerPkt.effHps, 0)),
                        string.format("%sOH%%:|r %.0f%% vs %.0f%% (%+.0f%%)", COL_GRAY, Num(myPkt.overhealPct, 0), Num(peerPkt.overhealPct, 0), Num(myPkt.overhealPct, 0) - Num(peerPkt.overhealPct, 0)),
                        string.format("%sShields:|r %s vs %s", COL_GRAY, K.FormatCompactNumber(Num(myPkt.shields, 0)), K.FormatCompactNumber(Num(peerPkt.shields, 0))),
                        string.format("%sDeaths:|r %d vs %d", COL_GRAY, Num(myPkt.deathCount, 0), Num(peerPkt.deathCount, 0)),
                    }, "\n"))
                    KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. "BUFF UPTIME DELTA|r")
                    KoS_SupportTracker_DetailWindow_Row3:SetText(table.concat({
                        string.format("%sMajor Courage:|r %d%% vs %d%%", COL_GRAY, Num(myU.mc, 0), Num(pU.mc, 0)),
                        string.format("%sMinor Berserk:|r %d%% vs %d%%", COL_GRAY, Num(myU.mb, 0), Num(pU.mb, 0)),
                        string.format("%sMajor Force:|r %d%% vs %d%%", COL_GRAY, Num(myU.mf, 0), Num(pU.mf, 0)),
                        string.format("%sCombat Prayer:|r %d%% vs %d%%", COL_GRAY, Num(myU.cp, 0), Num(pU.cp, 0)),
                    }, "\n"))
                else
                    KoS_SupportTracker_DetailWindow_Row1:SetText(table.concat({
                        string.format("%sIn DPS:|r %.0f vs %.0f (%+.0f/s)", COL_GRAY, Num(myPkt.inDps, 0), Num(peerPkt.inDps, 0), Num(myPkt.inDps, 0) - Num(peerPkt.inDps, 0)),
                        string.format("%sDmg Taken:|r %s vs %s", COL_GRAY, K.FormatCompactNumber(Num(myPkt.damageTaken, 0)), K.FormatCompactNumber(Num(peerPkt.damageTaken, 0))),
                        string.format("%sBlock / Dodge:|r %d%%/%d%% vs %d%%/%d%%", COL_GRAY, Num(myPkt.blockRatePct, 0), Num(myPkt.dodgeRatePct, 0), Num(peerPkt.blockRatePct, 0), Num(peerPkt.dodgeRatePct, 0)),
                        string.format("%sShields:|r %s vs %s", COL_GRAY, K.FormatCompactNumber(Num(myPkt.shields, 0)), K.FormatCompactNumber(Num(peerPkt.shields, 0))),
                        string.format("%sTaunts:|r %d vs %d", COL_GRAY, Num(myPkt.tauntHits, 0), Num(peerPkt.tauntHits, 0)),
                    }, "\n"))
                    KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. "DEBUFF UPTIME DELTA|r")
                    KoS_SupportTracker_DetailWindow_Row3:SetText(table.concat({
                        string.format("%sMajor Breach:|r %d%% vs %d%%", COL_GRAY, Num(myU.majB, 0), Num(pU.majB, 0)),
                        string.format("%sMinor Breach:|r %d%% vs %d%%", COL_GRAY, Num(myU.minB, 0), Num(pU.minB, 0)),
                        string.format("%sMajor Vuln:|r %d%% vs %d%%", COL_GRAY, Num(myU.majV, 0), Num(pU.majV, 0)),
                        string.format("%sMinor Vuln:|r %d%% vs %d%%", COL_GRAY, Num(myU.minV, 0), Num(pU.minV, 0)),
                        string.format("%sOff Balance:|r %d%% vs %d%%", COL_GRAY, Num(myU.ob, 0), Num(pU.ob, 0)),
                    }, "\n"))
                end
                KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "SYNCED PEER INFO|r")
                KoS_SupportTracker_DetailWindow_Row2:SetText(string.format("%sYou:|r %s (%ds)\n%sPeer:|r %s (%ds, v%s)", COL_OK, SmartTruncate(tostring(myPkt.boss or ""), 18), Num(myPkt.durationSec, 0), COL_GOLD, SmartTruncate(tostring(peerName or ""), 18), Num(peerPkt.durationSec, 0), tostring(peerPkt.version or "")))
                KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_GOLD .. "HORN CASTS & OVERLAPS|r")
                KoS_SupportTracker_DetailWindow_Row4:SetText(string.format("%sHorn Casts:|r %d vs %d\n%sOverlap:|r %.1fs (%d) vs %.1fs (%d)", COL_GRAY, Num(myPkt.hornCasts, 0), Num(peerPkt.hornCasts, 0), COL_GRAY, Num(myPkt.hornOverlapSec, 0), Num(myPkt.hornOverlapCount, 0), Num(peerPkt.hornOverlapSec, 0), Num(peerPkt.hornOverlapCount, 0)))
                KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_GOLD .. "YOUR SUPPORT SETS|r")
                KoS_SupportTracker_DetailWindow_Row5:SetText((myPkt.sets and myPkt.sets ~= "") and myPkt.sets or (COL_GRAY .. "No sets detected|r"))
                KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(COL_GOLD .. "PEER SUPPORT SETS|r")
                KoS_SupportTracker_DetailWindow_Row6:SetText((peerPkt.sets and peerPkt.sets ~= "") and peerPkt.sets or (COL_GRAY .. "No sets detected|r"))
            end
        else
        local baseEnc, baseIdx = K.GetCompareBaseEncounter()
        if not baseEnc then
            KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. "FIGHT COMPARISON|r")
            KoS_SupportTracker_DetailWindow_Row1:SetText(COL_GRAY .. "Complete a fight or right-click a fight in Fights (" .. tostring(#state.encounters) .. "/50).|r")
            KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "LAST-PULL DELTA|r")
            KoS_SupportTracker_DetailWindow_Row2:SetText(K.FormatDeltaColored(enc) .. "\n" .. K.FormatBossBestProgress(enc))
            KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. "BUFF & DEBUFF DELTAS|r")
            KoS_SupportTracker_DetailWindow_Row3:SetText(COL_GRAY .. "No baseline fight yet.|r")
            KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_GOLD .. "SUSTAIN & ULT DELTAS|r")
            KoS_SupportTracker_DetailWindow_Row4:SetText(COL_GRAY .. "No baseline fight yet.|r")
            KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_GOLD .. "CURRENT CHECKLIST|r")
            KoS_SupportTracker_DetailWindow_Row5:SetText(K.FormatBossBestEffectLines(enc, false))
            KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(COL_GOLD .. "BEST FOR THIS BOSS|r")
            KoS_SupportTracker_DetailWindow_Row6:SetText(K.FormatBossBestEffectLines(enc, true))
        else
            local bActiveMs = math.max(1, Num(baseEnc.activeTimeMs, 0))
            local bElapsed = math.max(1, bActiveMs / 1000)
            local bBuff = math.min(100, (Num(baseEnc.buffActiveTimeMs, 0) / bActiveMs) * 100)
            local bDebuff = math.min(100, (Num(baseEnc.debuffActiveTimeMs, 0) / bActiveMs) * 100)
            local bRawHeal = Num(baseEnc.rawHealing, 0)
            local bEffHeal = Num(baseEnc.effectiveHealing, 0)
            local bEff = (bRawHeal > 0) and math.max(0, math.min(100, (bEffHeal / bRawHeal) * 100)) or 0
            local bMr = K.GetEncounterMitigationRates(baseEnc)
            local bMagNet = Num(baseEnc.magickaRegained, 0) - Num(baseEnc.magickaSpent, 0)
            local bStmNet = Num(baseEnc.staminaRegained, 0) - Num(baseEnc.staminaSpent, 0)
            local bUltIn = Num(baseEnc.ultimateGained, 0) / bElapsed
            local currentMode = K.GetEncounterMode(enc)
            local baselineMode = K.GetEncounterMode(baseEnc)
            local comparisonContext = (currentMode ~= baselineMode)
                and (COL_RED .. "Different modes (" .. currentMode .. " vs " .. baselineMode .. ") — compare cautiously.|r")
                or (COL_GRAY .. "Same mode: " .. currentMode .. "|r")
            KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. "HEAL & BLOCK RATE DELTA|r")
            local bAllyEff = Num(baseEnc.groupEffectiveHealing, 0)
            local allyHps = grpEffHeal / elapsedSec
            local bAllyHps = bAllyEff / bElapsed
            local cmpLines = {}
            local cmpRole = enc.role or state.role or "healer"
            if (state.compareTargetMode or "prev") == "cohealer" then
                cmpLines[#cmpLines + 1] = COL_GRAY .. "Co-Healer peer sync needs same add-on broadcast (showing Prev Pull).|r"
            end
            if cmpRole ~= "tank" then
                cmpLines[#cmpLines + 1] = string.format("%sEff Heal:|r %s vs %s (%+d)", COL_GRAY, K.FormatCompactNumber(effHeal), K.FormatCompactNumber(bEffHeal), effHeal - bEffHeal)
                cmpLines[#cmpLines + 1] = string.format("%sHeal Eff:|r %.1f%% vs %.1f%% (%+.1f%%)", COL_GRAY, effPct, bEff, effPct - bEff)
                cmpLines[#cmpLines + 1] = string.format("%sEff HPS:|r %.0f vs %.0f (%+.0f/s)", COL_GRAY, hps, bEffHeal / bElapsed, hps - (bEffHeal / bElapsed))
                cmpLines[#cmpLines + 1] = string.format("%sAlly HPS:|r %.0f vs %.0f (%+.0f/s)", COL_GRAY, allyHps, bAllyHps, allyHps - bAllyHps)
            else
                cmpLines[#cmpLines + 1] = string.format("%sBlock Rate:|r %.0f%% vs %.0f%% (%+.0f%%)", COL_GRAY, blkRatePct, bMr.blockRatePct, blkRatePct - bMr.blockRatePct)
                cmpLines[#cmpLines + 1] = string.format("%sDodge Rate:|r %.0f%% vs %.0f%% (%+.0f%%)", COL_GRAY, ddgRatePct, bMr.dodgeRatePct, ddgRatePct - bMr.dodgeRatePct)
            end
            cmpLines[#cmpLines + 1] = K.FormatDeltaColored(enc)
            KoS_SupportTracker_DetailWindow_Row1:SetText(table.concat(cmpLines, "\n"))
            KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "FIGHT LABELS|r")
            local viewedTitle = string.gsub(tostring(enc.label or "Encounter"), "%s*%[%w+%-?%w*%]", "")
            local baseTitle = string.gsub(tostring(baseEnc.label or "Encounter"), "%s*%[%w+%-?%w*%]", "")
            KoS_SupportTracker_DetailWindow_Row2:SetText(table.concat({
                string.format("%sYou (%s):|r %s (%.1fs)", COL_OK, (accountName ~= "") and SmartTruncate(accountName, 14) or "You", SmartTruncate(viewedTitle, 18), elapsedSec),
                string.format("%sBase (#%d):|r %s (%.1fs)", COL_GOLD, baseIdx or 0, SmartTruncate(baseTitle, 22), bElapsed),
                comparisonContext,
                K.FormatBossBestProgress(enc),
                COL_GOLD .. SmartTruncate(K.BuildNextPullCoachingLine(enc), 88) .. "|r",
            }, "\n"))
            KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. "UPTIME & TAUNT DELTA|r")
            KoS_SupportTracker_DetailWindow_Row3:SetText(table.concat({
                string.format("%sAny Buff:|r %.1f%% vs %.1f%% (%+.1f%%)", COL_GRAY, math.min(100, (Num(enc.buffActiveTimeMs, 0) / activeMs) * 100), bBuff, math.min(100, (Num(enc.buffActiveTimeMs, 0) / activeMs) * 100) - bBuff),
                string.format("%sAny Debuff:|r %.1f%% vs %.1f%% (%+.1f%%)", COL_GRAY, debuffPct, bDebuff, debuffPct - bDebuff),
                string.format("%sTaunt events:|r %d vs %d (%+d)", COL_GRAY, tauntHits, Num(baseEnc.tauntHits, 0), tauntHits - Num(baseEnc.tauntHits, 0)),
            }, "\n"))
            KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_GOLD .. "SUSTAIN & ULT DELTAS|r")
            KoS_SupportTracker_DetailWindow_Row4:SetText(table.concat({
                string.format("%sMag Net/s:|r %+.0f/s vs %+.0f/s (%+.0f/s)", COL_GRAY, magNet / elapsedSec, bMagNet / bElapsed, (magNet / elapsedSec) - (bMagNet / bElapsed)),
                string.format("%sStm Net/s:|r %+.0f/s vs %+.0f/s (%+.0f/s)", COL_GRAY, stmNet / elapsedSec, bStmNet / bElapsed, (stmNet / elapsedSec) - (bStmNet / bElapsed)),
                string.format("%sUlt/s In:|r %.2f vs %.2f (%+.2f/s)", COL_GRAY, ultInPerSec, bUltIn, ultInPerSec - bUltIn),
            }, "\n"))
            KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_GOLD .. "CURRENT CHECKLIST|r")
            KoS_SupportTracker_DetailWindow_Row5:SetText(K.FormatBossBestEffectLines(enc, false))
            KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(COL_GOLD .. "BEST FOR THIS BOSS|r")
            KoS_SupportTracker_DetailWindow_Row6:SetText(K.FormatBossBestEffectLines(enc, true))
        end
        end
    elseif state.consoleTab == "healer" then
        KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. "HEALING, SPLIT & OVERHEAL|r")
        KoS_SupportTracker_DetailWindow_Row1:SetText(table.concat({
            string.format("%sEff Heal:|r %s%s|r (%.0f/s)  OH: %.1f%%", COL_GRAY, COL_OK, K.FormatCompactNumber(effHeal), hps, overhealPct),
            string.format("%sDirect / HoT:|r %s / %s", COL_GRAY, K.FormatCompactNumber(directHeal), K.FormatCompactNumber(hotHeal)),
            string.format("%sSelf Eff:|r %s (%.0f%%)  OH %s", COL_GRAY, K.FormatCompactNumber(selfEffHeal), selfSplitPct, K.FormatCompactNumber(selfOverHeal)),
            string.format("%sAlly Eff:|r %s (%.0f%%)  OH %s", COL_GRAY, K.FormatCompactNumber(grpEffHeal), grpSplitPct, K.FormatCompactNumber(grpOverHeal)),
            string.format("%sCrits:|r %.1f%% (%d/%d)  Shd: %s", COL_GRAY, critPct, healCrits, healTicks, K.FormatCompactNumber(shdDmg)),
            string.format("%sUlt:|r +%.2f / -%.2f/s  (%.1fs @ cap)", COL_GRAY, ultInPerSec, ultOutPerSec, ultWasteSec),
            K.FormatDeltaColored(enc),
        }, "\n"))
        KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "TOP 6 HEALING & SHIELD SKILLS|r")
        KoS_SupportTracker_DetailWindow_Row2:SetText(COL_GRAY .. "No healing or shield skills logged yet.|r")
        RenderBarPool("col1_bot", KoS_SupportTracker_DetailWindow_Col1BG, KoS_SupportTracker_DetailWindow_Col1SubHdr, 286, 6, 20, 2, BuildTopHealSkillBarItems(enc, 6), KoS_SupportTracker_DetailWindow_Row2)
        KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. modeTag .. " CHECKLIST & GAPS|r")
        KoS_SupportTracker_DetailWindow_Row3:SetText(COL_GRAY .. "No checklist data yet.|r")
        local hChk, hKind = K.GetActiveChecklist(modeTag, "healer")
        RenderBarPool("col2_top", KoS_SupportTracker_DetailWindow_Col2BG, KoS_SupportTracker_DetailWindow_Col2Hdr, 278, 6, 22, 3, BuildChecklistBarItems(enc, hChk, hKind, hKind == "buff"), KoS_SupportTracker_DetailWindow_Row3)
        KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_GOLD .. "SUSTAIN, STATS & UTILITY|r")
        KoS_SupportTracker_DetailWindow_Row4:SetText(table.concat({
            string.format("%sMag Net:|r %+.0f/s (%.0f in / %.0f out)", COL_GRAY, magNet / elapsedSec, magReg / elapsedSec, magSp / elapsedSec),
            string.format("%sPurge/Syn/BF:|r %d / %d / %d", COL_GRAY, purges, synergies, ccBreaks),
            K.FormatHornOverlapLine(enc),
            K.FormatLowestAllyLine(enc),
            (K.DetectDuplicateSupportSets and (function() local d = K.DetectDuplicateSupportSets(enc); return (#d > 0) and (COL_RED .. "Duplicate Set: " .. table.concat(d, ", ") .. "|r") or "" end)()) or "",
            K.FormatGapCalloutLines(enc, 1),
        }, "\n"))
        KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_GOLD .. "SUPPORT BUFF UPTIMES|r")
        KoS_SupportTracker_DetailWindow_Row5:SetText(COL_GRAY .. "No tracked buffs recorded yet.|r")
        RenderBarPool("col3_top", KoS_SupportTracker_DetailWindow_Col3BG, KoS_SupportTracker_DetailWindow_Col3Hdr, 304, 8, 19, 2, BuildEffectBarItems(enc, "buff", 8, true), KoS_SupportTracker_DetailWindow_Row5)
        KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(COL_GOLD .. "META SETS & PROCS|r")
        KoS_SupportTracker_DetailWindow_Row6:SetText(K.FormatMetaSetLines(enc, 3) .. "\n" .. string.format("%sMode:|r %s%s|r (%s)  %sRoster:|r %d (%d obs)",
            COL_GRAY, COL_GOLD, modeTag, modeOverride, COL_GRAY, rosterCap, obsUnits))
        local metaBars = BuildMetaSetBarItems(enc, 6)
        if #metaBars > 0 then
            RenderBarPool("col3_bot", KoS_SupportTracker_DetailWindow_Col3BG, KoS_SupportTracker_DetailWindow_Col3SubHdr, 304, 6, 20, 2, metaBars, KoS_SupportTracker_DetailWindow_Row6)
        end
    elseif state.consoleTab == "tank" then
        local totalHitAttempts = math.max(1, mr.totalAttempts)
        local tauntName, tauntRemSec = nil, 0
        if K.GetPrimaryTauntTimerInfo then
            local tN, tR = K.GetPrimaryTauntTimerInfo(enc)
            tauntName = tN
            tauntRemSec = Num(tR, 0)
        end
        local tauntTimerStr = (tauntRemSec > 0) and string.format(" %s[%.1fs]|r", (tauntRemSec <= 3.0) and COL_RED or COL_OK, tauntRemSec) or ""
        local forceRemSec = K.GetActiveForceRemainingSec and K.GetActiveForceRemainingSec(enc) or 0
        local forceStr = (forceRemSec > 0) and string.format("  %sForce %.1fs|r", COL_GOLD, forceRemSec) or ""
        KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_RED .. "INCOMING, HIT MIX & BLOCK|r")
        KoS_SupportTracker_DetailWindow_Row1:SetText(table.concat({
            string.format("%sIncoming:|r %s%s|r (%.0f/s, %d hits)", COL_GRAY, COL_WHT, K.FormatCompactNumber(mr.incTotal), incDps, mr.incHits),
            string.format("%sBlock Rate:|r %s%.0f%%|r (%d hits, %s taken)", COL_GRAY, COL_OK, blkRatePct, blkHits, K.FormatCompactNumber(blkDmgTaken)),
            string.format("%sDodge Rate:|r %s%.0f%%|r (%d)  %sShd:|r %.0f%% (%s)", COL_GRAY, COL_OK, ddgRatePct, dodgedHits, COL_GOLD, shdPct, K.FormatCompactNumber(shdDmg)),
            string.format("%sHit Mix:|r Nrm %.0f%% Crt %.0f%% Blk %.0f%% Shd %.0f%% Ddg %.0f%%",
                COL_GRAY,
                (mr.normHits / totalHitAttempts) * 100,
                (mr.critHits / totalHitAttempts) * 100,
                (blkHits / totalHitAttempts) * 100,
                (mr.shdHits / totalHitAttempts) * 100,
                (dodgedHits / totalHitAttempts) * 100),
            string.format("%sTaunts:|r %d (%dg, %dow)%s%s", COL_GRAY, tauntHits, tauntDrops, Num(enc.tauntOverwriteCount, 0), tauntTimerStr, forceStr),
            K.FormatDeltaColored(enc),
        }, "\n"))
        KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_RED .. "RESIST CAP & ULTIMATE STATS|r")
        KoS_SupportTracker_DetailWindow_Row2:SetText(FormatCombatStatsBlock(enc, elapsedSec))
        KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_RED .. "TANK DEBUFF CHECKLIST|r")
        KoS_SupportTracker_DetailWindow_Row3:SetText(COL_GRAY .. "No debuff data yet.|r")
        RenderBarPool("col2_top", KoS_SupportTracker_DetailWindow_Col2BG, KoS_SupportTracker_DetailWindow_Col2Hdr, 278, 6, 22, 3, BuildChecklistBarItems(enc, K.TANK_CHECKLIST, "debuff", false), KoS_SupportTracker_DetailWindow_Row3)
        KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_RED .. "DEBUFF SOURCES & STAMINA|r")
        KoS_SupportTracker_DetailWindow_Row4:SetText(string.format("%sStm Net:|r %+.0f/s (%.0f in / %.0f out)\n", COL_GRAY, stmNet / elapsedSec, stmReg / elapsedSec, stmSp / elapsedSec) .. K.FormatDebuffAttributionLines(enc, 4))
        KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_RED .. "BOSS DEBUFF AUDIT|r")
        KoS_SupportTracker_DetailWindow_Row5:SetText(COL_GRAY .. "No boss debuffs tracked yet.|r")
        RenderBarPool("col3_top", KoS_SupportTracker_DetailWindow_Col3BG, KoS_SupportTracker_DetailWindow_Col3Hdr, 304, 8, 19, 2, BuildBossDebuffBarItems(enc, 8), KoS_SupportTracker_DetailWindow_Row5)
        KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(COL_GOLD .. "TOP TANK / SUPPORT SKILLS|r")
        KoS_SupportTracker_DetailWindow_Row6:SetText(K.FormatSkillBreakdownLines(enc, "tank", 5))
    else
        KoS_SupportTracker_DetailWindow_Col1Hdr:SetText(COL_GOLD .. "HEALING & SELF/ALLY SPLIT|r")
        KoS_SupportTracker_DetailWindow_Row1:SetText(table.concat({
            string.format("%sEff HPS:|r %s%.0f/s|r  OH: %.1f%%  Shd: %s", COL_GRAY, COL_OK, hps, overhealPct, K.FormatCompactNumber(shdDmg)),
            string.format("%sDirect / HoT:|r %s / %s", COL_GRAY, K.FormatCompactNumber(directHeal), K.FormatCompactNumber(hotHeal)),
            string.format("%sSelf / Ally:|r %s (%.0f%%) / %s (%.0f%%)", COL_GRAY, K.FormatCompactNumber(selfEffHeal), selfSplitPct, K.FormatCompactNumber(grpEffHeal), grpSplitPct),
            string.format("%sCrits:|r %.1f%% (%d ticks)  %sUlt:|r +%.2f/s", COL_GRAY, critPct, healTicks, COL_GRAY, ultInPerSec),
            string.format("%sBlock/Dodge:|r %.0f%% (%d) / %.0f%% (%d)", COL_GRAY, blkRatePct, blkHits, ddgRatePct, dodgedHits),
            K.FormatDeltaColored(enc),
        }, "\n"))
        KoS_SupportTracker_DetailWindow_Col1SubHdr:SetText(COL_GOLD .. "TOP 6 SKILLS (EFF / OH%)|r")
        KoS_SupportTracker_DetailWindow_Row2:SetText(COL_GRAY .. "No healing or shield skills logged yet.|r")
        RenderBarPool("col1_bot", KoS_SupportTracker_DetailWindow_Col1BG, KoS_SupportTracker_DetailWindow_Col1SubHdr, 286, 6, 20, 2, BuildTopHealSkillBarItems(enc, 6), KoS_SupportTracker_DetailWindow_Row2)
        KoS_SupportTracker_DetailWindow_Col2Hdr:SetText(COL_GOLD .. modeTag .. " CHECKLIST|r")
        KoS_SupportTracker_DetailWindow_Row3:SetText(COL_GRAY .. "No checklist data yet.|r")
        RenderBarPool("col2_top", KoS_SupportTracker_DetailWindow_Col2BG, KoS_SupportTracker_DetailWindow_Col2Hdr, 278, 6, 22, 3, BuildChecklistBarItems(enc, modeChecklist, modeKind, modeKind == "buff"), KoS_SupportTracker_DetailWindow_Row3)
        KoS_SupportTracker_DetailWindow_Col2SubHdr:SetText(COL_GOLD .. "RESOURCES, RESISTS & NOTES|r")
        KoS_SupportTracker_DetailWindow_Row4:SetText(table.concat({
            string.format("%sMag/Stm:|r %+.0f/s / %+.0f/s  %sUlt:|r +%.2f/-%.2f/s", COL_GRAY, magNet / elapsedSec, stmNet / elapsedSec, COL_GRAY, ultInPerSec, ultOutPerSec),
            string.format("%sTaunts:|r %d (%dg)  %sP/S/BF:|r %d/%d/%d", COL_GRAY, tauntHits, tauntDrops, COL_GRAY, purges, synergies, ccBreaks),
            K.FormatHornOverlapLine(enc),
            K.FormatLowestAllyLine(enc),
            COL_GOLD .. SmartTruncate(K.BuildNextPullCoachingLine(enc), 88) .. "|r",
        }, "\n"))
        KoS_SupportTracker_DetailWindow_Col3Hdr:SetText(COL_GOLD .. "SUPPORT BUFF UPTIMES|r")
        KoS_SupportTracker_DetailWindow_Row5:SetText(COL_GRAY .. "No tracked buffs recorded yet.|r")
        RenderBarPool("col3_top", KoS_SupportTracker_DetailWindow_Col3BG, KoS_SupportTracker_DetailWindow_Col3Hdr, 304, 8, 19, 2, BuildEffectBarItems(enc, "buff", 8, true), KoS_SupportTracker_DetailWindow_Row5)
        KoS_SupportTracker_DetailWindow_Col3SubHdr:SetText(COL_RED .. "BOSS DEBUFF & PEN AUDIT|r")
        KoS_SupportTracker_DetailWindow_Row6:SetText(COL_GRAY .. "No boss debuffs tracked yet.|r")
        RenderBarPool("col3_bot", KoS_SupportTracker_DetailWindow_Col3BG, KoS_SupportTracker_DetailWindow_Col3SubHdr, 304, 6, 20, 2, BuildBossDebuffBarItems(enc, 6), KoS_SupportTracker_DetailWindow_Row6)
    end

    if K.UpdateHudModeButtonLabel then K.UpdateHudModeButtonLabel() end
    KoS_SupportTracker_DetailWindow_FooterLabel:SetText(string.format(
        "%sMode:|r %s (%s)   %sCmds:|r /kost inc, /kost tl, /kost fights, /kost boss, /kosmode, /koshud, /kosdiscord",
        COL_GOLD, modeTag, modeOverride, COL_GOLD
    ))
end

local function BuildRoleSnapshotLine(enc, bd)
    enc = K.SanitizeEncounterSnapshot(enc)
    local elapsedSec = math.max(1, Num(enc.activeTimeMs, 0) / 1000)
    local ultInPerSec = Num(enc.ultimateGained, 0) / elapsedSec
    local mr = K.GetEncounterMitigationRates and K.GetEncounterMitigationRates(enc) or {}
    if bd and bd.role == "tank" then
        local ps = enc.playerStats or {}
        local physR = math.max(Num(ps.peakPhysResist, 0), Num(ps.physResist, 0))
        local spellR = math.max(Num(ps.peakSpellResist, 0), Num(ps.spellResist, 0))
        local resCap = K.PVE_RESIST_CAP or 33100
        local resTxt
        if physR <= 0 and spellR <= 0 then
            resTxt = "Res: -"
        elseif physR >= resCap and spellR >= resCap then
            resTxt = COL_OK .. "Res: CAP|r"
        else
            local lowR = math.min(physR, spellR)
            resTxt = string.format("%sRes: %s/%s|r", COL_GOLD, K.FormatCompactNumber(lowR), K.FormatCompactNumber(resCap))
        end
        local shdPct = Num(mr.shieldPct, 0)
        local shdPart = (shdPct > 0 or Num(enc.shieldedTotal, 0) > 0) and string.format("  |  Shd: %.0f%%", shdPct) or ""
        return string.format("%sBlock:|r %.0f%%%s  |  %s  |  %sUlt:|r +%.1f/s",
            COL_GRAY, Num(mr.blockRatePct, 0), shdPart, resTxt, COL_GRAY, ultInPerSec)
    else
        local rawH = Num(enc.rawHealing, 0)
        local effH = Num(enc.effectiveHealing, 0)
        local hps = effH / elapsedSec
        local ohPct = (rawH > 0) and ((Num(enc.overhealing, math.max(0, rawH - effH)) / rawH) * 100) or 0
        local hornCasts = 0
        for skName, sk in pairs(enc.skillStats or {}) do
            local sl = string.lower(tostring(skName or ""))
            if (sl == "aggressive horn" or sl == "war horn" or sl == "sturdy horn") and type(sk) == "table" then
                hornCasts = hornCasts + Num(sk.casts, 0)
            end
        end
        return string.format("%sEff HPS:|r %s/s  |  %sOH:|r %.0f%%  |  %sHorn:|r %d  |  %sUlt:|r +%.1f/s",
            COL_GRAY, K.FormatCompactNumber(hps), COL_GRAY, ohPct, COL_GRAY, hornCasts, COL_GRAY, ultInPerSec)
    end
end

function K.BuildGradeTooltipLines(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local gradeRoleOverride = (state.consoleTab == "tank" or state.consoleTab == "healer") and state.consoleTab or nil
    local bd = K.ComputeGradeBreakdown(enc, false, gradeRoleOverride)
    local rTitle = (bd.role == "healer") and "Healer" or "Tank"
    local modeTag = bd.modeTag or K.GetEncounterMode(enc)
    local lines = {
        string.format("%s%s Grade [%s]:|r %s", COL_GOLD, rTitle, modeTag, bd.noHealer and "N/A (No Healer / 3-DPS)" or string.format("%s (%.0f/100)", bd.grade, bd.finalPct)),
        COL_GRAY .. "Scale (out of 100 pts):|r",
        "  A 82+ (Excellent)  |  B 68+ (Solid)  |  C 52+ (Fair)",
        "  D 36+ (Needs work) |  F <36 (Major gaps)",
    }
    if bd.role == "tank" then
        lines[#lines + 1] = COL_GOLD .. "Tank Points Split:|r"
        lines[#lines + 1] = "  85 Core: Maj Breach (20), Min Breach (15), Crusher (20),"
        lines[#lines + 1] = "  Taunt Control (15), Survival self deaths (15)."
        lines[#lines + 1] = "  15 Bonus: Maj Vuln (5), Min Brittle (5), Off Bal (5)."
    elseif bd.role == "healer" then
        lines[#lines + 1] = COL_GOLD .. "Healer Points Split:|r"
        lines[#lines + 1] = "  90 Buffs/Casts: Courage (30), Berserk (25), Force (20),"
        lines[#lines + 1] = "  Combat Prayer cast (15).  10 Survival (self deaths)."
    end
    if bd.prevGrade and type(bd.deltaPct) == "number" and bd.prevEnc then
        local dCol = (bd.deltaPct >= 0) and COL_OK or COL_RED
        lines[#lines + 1] = string.format("%svs. Last Pull:|r %s -> %s (%s%+.0f pts|r)", COL_GOLD, bd.prevGrade, bd.grade, dCol, bd.deltaPct)
        local pEnc = bd.prevEnc
        if bd.role == "tank" then
            local _, crNow = K.LookupEffectTiming(enc, "debuff", "Crusher")
            local _, crPrev = K.LookupEffectTiming(pEnc, "debuff", "Crusher")
            local _, brNow = K.LookupEffectTiming(enc, "debuff", "Major Breach")
            local _, brPrev = K.LookupEffectTiming(pEnc, "debuff", "Major Breach")
            local tDiff = Num(enc.tauntHits, 0) - Num(pEnc.tauntHits, 0)
            lines[#lines + 1] = string.format("  Crusher %+.0f%% | Maj Breach %+.0f%% | Taunts %+d", crNow - crPrev, brNow - brPrev, tDiff)
        elseif bd.role == "healer" then
            local _, mcNow = K.LookupEffectTiming(enc, "buff", "Major Courage")
            local _, mcPrev = K.LookupEffectTiming(pEnc, "buff", "Major Courage")
            local _, mbNow = K.LookupEffectTiming(enc, "buff", "Minor Berserk")
            local _, mbPrev = K.LookupEffectTiming(pEnc, "buff", "Minor Berserk")
            local _, mfNow = K.LookupEffectTiming(enc, "buff", "Major Force")
            local _, mfPrev = K.LookupEffectTiming(pEnc, "buff", "Major Force")
            lines[#lines + 1] = string.format("  Courage %+.0f%% | Berserk %+.0f%% | Force %+.0f%%", mcNow - mcPrev, mbNow - mbPrev, mfNow - mfPrev)
        end
    end
    local combatSec = math.max(0, Num(enc.activeTimeMs, 0) / 1000)
    local actSec = (K.GetEncounterActionDurationSec and K.GetEncounterActionDurationSec(enc)) or combatSec
    lines[#lines + 1] = string.format("%sTimer:|r In-Combat %.1fs  |  Active %.1fs (CMX parity)", COL_GRAY, combatSec, actSec)
    lines[#lines + 1] = COL_GOLD .. "Click anywhere on timer/grade for full breakdown card.|r"
    return lines
end

function K.AttachControlTooltip(ctrl, linesOrFn, anchorSide, ox, oy)
    if not ctrl or not ctrl.SetHandler then return end
    if ctrl.SetMouseEnabled then ctrl:SetMouseEnabled(true) end
    local side = anchorSide or BOTTOM
    local offX = ox or 0
    local offY = oy or -4
    ctrl:SetHandler("OnMouseEnter", function(control)
        if not InitializeTooltip or not InformationTooltip then return end
        local lines = (type(linesOrFn) == "function") and linesOrFn() or linesOrFn
        if type(lines) ~= "table" or #lines == 0 then return end
        InitializeTooltip(InformationTooltip, control, side, offX, offY)
        for idx, line in ipairs(lines) do
            local font = (idx == 1) and "ZoFontWinH4" or "ZoFontGameSmall"
            InformationTooltip:AddLine(tostring(line), font)
        end
    end)
    ctrl:SetHandler("OnMouseExit", function()
        if ClearTooltip and InformationTooltip then
            ClearTooltip(InformationTooltip)
        elseif InformationTooltip then
            InformationTooltip:ClearLines()
        end
    end)
end

function K.ShowGradeTooltip(anchorCtrl, enc)
    if not InitializeTooltip or not InformationTooltip or not anchorCtrl then return end
    enc = enc or (state.selectedEncounterIndex and state.encounters[state.selectedEncounterIndex]) or state.current
    if not enc then return end
    InitializeTooltip(InformationTooltip, anchorCtrl, BOTTOM, 0, -4)
    if InformationTooltip.SetEdgeColor then
        InformationTooltip:SetEdgeColor(0.88, 0.70, 0.16, 0.95)
    end
    for _, line in ipairs(K.BuildGradeTooltipLines(enc)) do
        InformationTooltip:AddLine(line, "ZoFontGameSmall")
    end
end

function K.PopulateGradePopup(enc)
    if not KoS_SupportTracker_GradePopup or not K.ComputeGradeBreakdown then return end
    local gradeRoleOverride = (state.consoleTab == "tank" or state.consoleTab == "healer") and state.consoleTab or nil
    local bd = K.ComputeGradeBreakdown(enc, false, gradeRoleOverride)
    local rTitle = (bd.role == "healer") and "Healer" or "Tank"
    local modeTag = bd.modeTag or K.GetEncounterMode(enc)
    if bd.noHealer then
        KoS_SupportTracker_GradePopup_Title:SetText(string.format("%s%s Grade [%s]:|r %sN/A|r", COL_GOLD, rTitle, modeTag, COL_GRAY))
        local naLines = {
            COL_WHT .. "No Healer / 3-DPS detected for this 4-Man pull.|r",
            "",
            COL_GRAY .. "No group member had LFG_ROLE_HEAL assigned, and no Restoration Staff or Combat Prayer activity was logged.|r",
            "",
            COL_GOLD .. "Tip:|r",
            "  " .. COL_WHT .. "Switch to the [Tank] tab to inspect Tank grading for this fight.|r",
        }
        KoS_SupportTracker_GradePopup_Body:SetText(table.concat(naLines, "\n"))
        return
    end
    local gCol = (bd.grade == "A") and COL_OK or ((bd.grade == "B" or bd.grade == "C") and COL_GOLD or COL_RED)
    KoS_SupportTracker_GradePopup_Title:SetText(string.format("%s%s Grade [%s]:|r %s%s (%.0f%%)|r", COL_GOLD, rTitle, modeTag, gCol, bd.grade, bd.finalPct))
    local lines = {
        COL_GRAY .. "Scale: A 82+  |  B 68+  |  C 52+  |  D 36+  |  F <36|r",
        "",
        COL_GOLD .. "Points Breakdown (Actual vs. Goal):|r",
    }
    for _, it in ipairs(bd.items or {}) do
        local missTxt = (Num(it.missed, 0) >= 0.5) and string.format(" %s(-%.1f)|r", COL_RED, Num(it.missed, 0)) or ""
        local tgtTxt = (it.target and it.target ~= "") and (COL_GRAY .. " / " .. it.target .. "|r") or ""
        lines[#lines + 1] = string.format("  %s%-20s|r %s%s (%.1f/%.0f)%s",
            COL_WHT, SmartTruncate(it.label, 20), tostring(it.actual), tgtTxt, Num(it.score, 0), Num(it.weight, 0), missTxt)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = COL_GOLD .. "Biggest Fixes for Next Pull:|r"
    local fixes = bd.topFixes or {}
    for i = 1, math.min(3, #fixes) do
        lines[#lines + 1] = string.format("  %d. %s%s|r", i, COL_WHT, tostring(fixes[i]))
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = BuildRoleSnapshotLine(enc, bd)
    if bd.prevGrade and type(bd.deltaPct) == "number" then
        local dCol = (bd.deltaPct >= 0) and COL_OK or COL_RED
        lines[#lines + 1] = ""
        lines[#lines + 1] = string.format("%svs. Last Pull:|r %s -> %s%s|r (%s%+.0f%%|r)",
            COL_GRAY, bd.prevGrade, gCol, bd.grade, dCol, bd.deltaPct)
    end
    KoS_SupportTracker_GradePopup_Body:SetText(table.concat(lines, "\n"))
end

function K.ToggleGradePopup()
    if not KoS_SupportTracker_GradePopup then return end
    if KoS_SupportTracker_GradePopup:IsHidden() then
        local enc = (state.selectedEncounterIndex and state.encounters[state.selectedEncounterIndex]) or state.current
        if enc then K.PopulateGradePopup(enc) end
        if KoS_SupportTracker_GradePopup_BG then
            StyleBackdrop(KoS_SupportTracker_GradePopup_BG, 0.05, 0.05, 0.07, 1.0, 0.88, 0.70, 0.16, 0.95, 1)
        end
        if KoS_SupportTracker_GradePopup.SetDrawTier and DT_HIGH then KoS_SupportTracker_GradePopup:SetDrawTier(DT_HIGH) end
        if KoS_SupportTracker_GradePopup.SetDrawLayer and DL_OVERLAY then KoS_SupportTracker_GradePopup:SetDrawLayer(DL_OVERLAY) end
        if KoS_SupportTracker_GradePopup.SetDrawLevel then KoS_SupportTracker_GradePopup:SetDrawLevel(45) end
        if KoS_SupportTracker_DetailWindow and KoS_SupportTracker_DetailWindow.GetScale then
            KoS_SupportTracker_GradePopup:SetScale(KoS_SupportTracker_DetailWindow:GetScale())
        end
        KoS_SupportTracker_GradePopup:SetHidden(false)
        if KoS_SupportTracker_GradePopup.BringWindowToTop then KoS_SupportTracker_GradePopup:BringWindowToTop() end
    else
        KoS_SupportTracker_GradePopup:SetHidden(true)
    end
end

function K.ToggleDetailWindow(forceOpen)
    local win = KoS_SupportTracker_DetailWindow
    if not win then return end
    if forceOpen == true then
        win:SetHidden(false)
    elseif forceOpen == false then
        win:SetHidden(true)
    else
        win:SetHidden(not win:IsHidden())
    end
    K.UpdateDetailWindow()
end

function K.ShowExportText(text, title, hintText)
    local modal = KoS_SupportTracker_DiscordModal
    local box = KoS_SupportTracker_DiscordModal_EditBox
    if not modal or not box then return false, false end
    local titleLabel = KoS_SupportTracker_DiscordModal_Title
    local subHintLabel = KoS_SupportTracker_DiscordModal_SubHint
    local hintLabel = KoS_SupportTracker_DiscordModal_Hint
    local output = tostring(text or "")
    local maxSafeChars = 3600
    local truncated = #output > maxSafeChars
    if truncated then
        output = "This report is too long for ESO's copy box, so it was not shortened or copied.\n\n"
            .. "Choose a single fight or reduce the selected fight range, then export again."
    end
    if titleLabel then
        local warning = truncated and (COL_RED .. " - TOO LONG|r") or ""
        titleLabel:SetText(COL_CRIMSON .. "KoS|r " .. COL_WHT .. (title or "Report Export") .. "|r" .. warning .. " (Press Ctrl+C to Copy)")
    end
    if subHintLabel then
        if truncated then
            subHintLabel:SetText(COL_RED .. "Too long for ESO's copy box (over 3,600 chars). Export a single fight instead.|r")
        elseif hintText and hintText ~= "" then
            subHintLabel:SetText(COL_GRAY .. tostring(hintText) .. "|r")
        else
            subHintLabel:SetText(COL_GRAY .. "Press Ctrl+C to copy, then paste into Discord.|r")
        end
    end
    if hintLabel then
        hintLabel:SetText(COL_GRAY .. (truncated and "Not copied: export exceeded EditBox limit." or "Press Ctrl+C to copy, then paste into Discord. (Esc closes)") .. "|r")
    end
    -- Always lift copy modal strictly above DetailWindow
    if modal.SetDrawTier and DT_HIGH then modal:SetDrawTier(DT_HIGH) end
    if modal.SetDrawLayer and DL_OVERLAY then modal:SetDrawLayer(DL_OVERLAY) end
    if modal.SetDrawLevel then modal:SetDrawLevel(50) end
    modal:SetHidden(false)
    if modal.BringWindowToTop then modal:BringWindowToTop() end
    if box.SetEditEnabled then box:SetEditEnabled(true) end
    if box.SetMaxInputChars then box:SetMaxInputChars(4000) end
    box:SetText(output)
    local function focusAndSelect()
        if not modal:IsHidden() then
            box:TakeFocus()
            if box.SelectAll then box:SelectAll() end
        end
    end
    focusAndSelect()
    if zo_callLater then
        zo_callLater(focusAndSelect, 20)
    end
    return true, truncated
end

function K.ShowDiscordModal()
    local enc = K.GetViewedEncounter()
    enc = K.SanitizeEncounterSnapshot(enc)
    local block = K.BuildDiscordSummaryBlock(enc)
    local savedIdx = K.SaveExportRecord({
        timestamp = GetTimeString and GetTimeString() or "",
        version = K.VERSION,
        exportType = "discord",
        summary = tostring(enc.label or "Standby"),
        fullReport = block,
    })
    local hint = (savedIdx and savedIdx > 0)
        and string.format("Saved #%d in SavedVariables/KoS_SupportTracker.lua (press Ctrl+C to copy, then paste into Discord)", savedIdx)
        or "Press Ctrl+C to copy, then paste into Discord."
    local _, truncated = K.ShowExportText(block, "Discord Summary", hint)
    if truncated then
        d(COL_RED .. "[KoS Discord]|r Summary exceeded ESO copy box limit (3,600 chars) - choose a single fight and retry.")
    else
        d(COL_GOLD .. "[KoS Discord]|r Copy-ready summary opened (entry #" .. tostring(savedIdx or 0) .. ") - press Ctrl+C to copy, then paste into Discord.")
    end
end

function K.ShowNightBossesDiscordModal()
    local block = K.BuildNightBossSummaryBlock and K.BuildNightBossSummaryBlock() or ""
    local savedIdx = K.SaveExportRecord({
        timestamp = GetTimeString and GetTimeString() or "",
        version = K.VERSION,
        exportType = "discord_night",
        summary = "All Saved Boss Pulls",
        fullReport = block,
    })
    local hint = (savedIdx and savedIdx > 0)
        and string.format("Saved #%d (press Ctrl+C to copy all boss pulls for raid night)", savedIdx)
        or "Press Ctrl+C to copy all saved boss pulls."
    K.ShowExportText(block, "Night Boss Summary", hint)
end

function K.HideDiscordModal()
    local modal = KoS_SupportTracker_DiscordModal
    if modal then
        modal:SetHidden(true)
    end
end

function K.GetHudMode()
    local mode = K.savedVars and K.savedVars.hudMode or "auto"
    if mode ~= "auto" and mode ~= "on" and mode ~= "off" then
        mode = "auto"
    end
    return mode
end

function K.IsHudEffectivelyHidden()
    local mode = K.GetHudMode()
    if mode == "on" then return false end
    if mode == "off" then return true end
    if K.IsPlayerSupportRole then
        return not K.IsPlayerSupportRole()
    end
    return false
end

function K.UpdateHudModeButtonLabel()
    local lbl = KoS_SupportTracker_DetailWindow_HudModeBtn_Label
    if not lbl then return end
    local mode = K.GetHudMode()
    if mode == "on" then
        lbl:SetText(COL_OK .. "HUD: On|r")
    elseif mode == "off" then
        lbl:SetText(COL_RED .. "HUD: Off|r")
    else
        lbl:SetText(COL_GOLD .. "HUD: Auto|r")
    end
end

function K.ApplyVisibility()
    local hud = KoS_SupportTracker_LiveHUD
    local hidden = K.IsHudEffectivelyHidden()
    if K.savedVars then
        K.savedVars.hudHidden = hidden
    end
    if hud then
        hud:SetHidden(hidden)
    end
    -- Close the card only when the HUD first becomes hidden, so /kost summary stays open
    if hidden and not K._hudWasHidden and K.HideSummaryCard then
        K.HideSummaryCard()
    end
    K._hudWasHidden = hidden
    K.UpdateHudModeButtonLabel()
end

function K.SetHudMode(mode, announce)
    if not K.savedVars then return end
    local norm = string.lower(tostring(mode or "auto"))
    if norm ~= "auto" and norm ~= "on" and norm ~= "off" then
        norm = "auto"
    end
    K.savedVars.hudMode = norm
    K.ApplyVisibility()
    if norm == "off" and K.HideSummaryCard then K.HideSummaryCard() end
    if announce then
        local hidden = K.IsHudEffectivelyHidden()
        local modeTxt = (norm == "on") and (COL_OK .. "ON|r (forced shown)")
            or ((norm == "off") and (COL_RED .. "OFF|r (forced hidden)")
            or (COL_GOLD .. "AUTO|r (" .. (hidden and "hidden on DPS" or "shown for Tank/Healer") .. ")"))
        d(COL_GOLD .. "[KoS]|r Live HUD & summary card: " .. modeTxt .. ". Group tracking stays active.")
    end
end

function K.CycleHudMode(announce)
    local cur = K.GetHudMode()
    local nextMode = (cur == "auto") and "on" or ((cur == "on") and "off" or "auto")
    K.SetHudMode(nextMode, announce)
end

function K.UpdateLockButtonLabel()
    local lockLbl = KoS_SupportTracker_LiveHUD_LockBtn_Label
    if not lockLbl then return end
    if K.savedVars and K.savedVars.locked then
        lockLbl:SetText(COL_GOLD .. "[LCK]|r")
    else
        lockLbl:SetText(COL_RED .. "[MOV]|r")
    end
end

function K.UpdateLiveHUD()
    local hud = KoS_SupportTracker_LiveHUD
    if not hud then return end
    K.ApplyVisibility()
    K.UpdateLockButtonLabel()
    local enc, isLive = K.GetViewedEncounter()
    local isFrozenLast = false
    local hudRoleOverride = nil
    if not state.inCombat then
        if isLive then
            local candidate = nil
            if state.lastCompletedEncounter then
                candidate = state.lastCompletedEncounter
            elseif #state.encounters > 0 then
                candidate = K.SanitizeEncounterSnapshot(state.encounters[#state.encounters])
            end
            if candidate then
                local candRole = (K.InferEffectiveRole and K.InferEffectiveRole(candidate)) or candidate.role or state.role
                if candRole == state.role then
                    enc = candidate
                    isLive = false
                    isFrozenLast = true
                else
                    hudRoleOverride = state.role
                end
            else
                hudRoleOverride = state.role
            end
        else
            local viewedRole = (K.InferEffectiveRole and K.InferEffectiveRole(enc)) or (enc and enc.role) or state.role
            if viewedRole ~= state.role then
                enc = K.SanitizeEncounterSnapshot(state.current)
                enc.role = state.role
                isLive = true
                hudRoleOverride = state.role
            end
        end
    end
    local m = K.ComputeMetricsForEncounter(enc, isLive, isFrozenLast, hudRoleOverride)
    if KoS_SupportTracker_LiveHUD_ModeBtn_Label then
        local liveOvr = (K.savedVars and K.savedVars.modeOverride) or "auto"
        local isLocked = (liveOvr ~= "auto")
        local modeTxt = isLocked and (COL_GOLD .. tostring(m.modeTag) .. "*|r") or tostring(m.modeTag)
        KoS_SupportTracker_LiveHUD_ModeBtn_Label:SetText(modeTxt)
    end
    KoS_SupportTracker_LiveHUD_RoleBtn_Label:SetText(m.tag)
    KoS_SupportTracker_LiveHUD_Stat1:SetText(string.format("%s%s|r %s", COL_GRAY, m.s1Label, m.s1Val))
    KoS_SupportTracker_LiveHUD_Stat2:SetText(string.format("%s%s|r %s", COL_GRAY, m.s2Label, m.s2Val))
    KoS_SupportTracker_LiveHUD_Stat3:SetText(string.format("%s%s|r %s", COL_GRAY, m.s3Label, m.s3Val))
    KoS_SupportTracker_LiveHUD_Stat4:SetText(string.format("%s%s|r %s", COL_GRAY, m.s4Label, m.s4Val))

    local bg = KoS_SupportTracker_LiveHUD_BG
    if bg and bg.SetCenterColor then
        if state.inCombat then
            bg:SetCenterColor(0.06, 0.06, 0.08, 0.92)
            hud:SetAlpha(1.0)
        else
            bg:SetCenterColor(0.05, 0.05, 0.07, 0.84)
            hud:SetAlpha(0.90)
        end
    end
    K.UpdateDetailWindow()
    if KoS_SupportTracker_FightBrowser and not KoS_SupportTracker_FightBrowser:IsHidden() and K.UpdateFightBrowser then
        K.UpdateFightBrowser()
    end
end

function K.SetRole(newRole, announce)
    local role = (newRole == "tank") and "tank" or "healer"
    if K.savedVars then
        K.savedVars.role = role
        K.savedVars.roleMode = "manual"
    end
    state.role = role
    if state.current then state.current.role = role end
    K.UpdateLiveHUD()
    if announce then
        if role == "tank" then
            d(COL_GOLD .. "[KoS Support Tracker]|r Switched role to " .. COL_RED .. "Tank|r.")
        else
            d(COL_GOLD .. "[KoS Support Tracker]|r Switched role to " .. COL_GOLD .. "Healer|r.")
        end
    end
end

function K.ToggleRole(announce)
    if state.role == "healer" then
        K.SetRole("tank", announce)
    else
        K.SetRole("healer", announce)
    end
end

function K.SetModeOverride(modeKey, announce)
    local sv = K.savedVars
    if not sv then return end
    local valid = { auto = true, solo = true, dungeon = true, trial = true, pvp = true }
    local key = string.lower(tostring(modeKey or "auto"))
    if not valid[key] then
        d(COL_GOLD .. "[KoS]|r Usage: /kosmode auto/solo/dungeon/trial/pvp")
        return
    end
    sv.modeOverride = key
    local resolved = K.DetectModeProfile()
    if state.current then
        state.current.mode = resolved
        state.current.contextTag = resolved
        state.current.groupRosterCap = K.ComputeExpectedRosterCap(resolved)
    end
    K.UpdateLiveHUD()
    if announce then
        d(string.format("%s[KoS Mode]|r Profile set to %s%s|r (override: %s).", COL_GOLD, COL_WHT, resolved, key))
    end
end

function K.CycleModeOverride(announce)
    local order = { "auto", "solo", "dungeon", "trial", "pvp" }
    local cur = (K.savedVars and K.savedVars.modeOverride) or "auto"
    local nextKey = "auto"
    for i, k in ipairs(order) do
        if k == cur then
            nextKey = order[(i % #order) + 1]
            break
        end
    end
    K.SetModeOverride(nextKey, announce)
end

function K.SetConsoleTab(tabKey)
    state.consoleTab = tabKey or "overview"
    if K.savedVars then
        K.savedVars.consoleTab = state.consoleTab
    end
    K.UpdateDetailWindow()
end

function K.ApplyLockAndPosition()
    local hud = KoS_SupportTracker_LiveHUD
    if not hud or not K.savedVars then return end
    local isLocked = K.savedVars.locked == true
    hud:SetMovable(not isLocked)
    hud:ClearAnchors()
    hud:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, Num(K.savedVars.offsetX, 390), Num(K.savedVars.offsetY, 20))
    K.UpdateLockButtonLabel()
end

function K.SetLocked(locked, announce)
    if not K.savedVars then return end
    K.savedVars.locked = locked and true or false
    K.ApplyLockAndPosition()
    if announce then
        d(COL_GOLD .. "[KoS Support Tracker]|r HUD is now " .. (K.savedVars.locked and (COL_GOLD .. "LOCKED|r.") or (COL_RED .. "MOVABLE (drag anywhere)|r.")))
    end
end

function K.HideSummaryCard()
    local card = KoS_SupportTracker_SummaryCard
    if card then
        card:SetHidden(true)
    end
    state.summaryShownAtMs = 0
end

function K.ShowSummaryCard()
    local card = KoS_SupportTracker_SummaryCard
    if not card then return end
    local total = #state.encounters
    local selIdx = state.selectedEncounterIndex
    local encToShow = (selIdx and state.encounters[selIdx]) and state.encounters[selIdx] or nil
    local s = encToShow and K.ComputeMetricsForEncounter(encToShow) or state.lastSummary
    if not s then return end
    local idxTxt = ""
    if total > 0 then
        local dispIdx = selIdx or total
        idxTxt = string.format(" [%d/%d]", dispIdx, total)
    end
    if KoS_SupportTracker_SummaryCard_PrevBtn then
        local canPrev = (total > 0) and ((selIdx == nil) or (selIdx > 1))
        KoS_SupportTracker_SummaryCard_PrevBtn:SetEnabled(canPrev)
        if KoS_SupportTracker_SummaryCard_PrevBtn_Label then
            KoS_SupportTracker_SummaryCard_PrevBtn_Label:SetColor(canPrev and 0.88 or 0.40, canPrev and 0.70 or 0.38, canPrev and 0.16 or 0.34, 1)
        end
    end
    if KoS_SupportTracker_SummaryCard_NextBtn then
        local canNext = (total > 0) and (selIdx ~= nil)
        KoS_SupportTracker_SummaryCard_NextBtn:SetEnabled(canNext)
        if KoS_SupportTracker_SummaryCard_NextBtn_Label then
            KoS_SupportTracker_SummaryCard_NextBtn_Label:SetColor(canNext and 0.88 or 0.40, canNext and 0.70 or 0.38, canNext and 0.16 or 0.34, 1)
        end
    end
    local sumMode = encToShow and K.GetEncounterMode(encToShow) or K.DetectModeProfile()
    KoS_SupportTracker_SummaryCard_Title:SetText(K.NormalizeEncounterLabelMode(tostring(s.summaryTitle or ""), sumMode) .. idxTxt)
    KoS_SupportTracker_SummaryCard_Line1:SetText(s.line1)
    KoS_SupportTracker_SummaryCard_Line2:SetText(s.line2)
    if KoS_SupportTracker_SummaryCard_Line3 then
        KoS_SupportTracker_SummaryCard_Line3:SetText(s.line3 or "")
    end
    if KoS_SupportTracker_SummaryCard_DeltaLine then
        KoS_SupportTracker_SummaryCard_DeltaLine:SetText(s.deltaLine or "")
    end
    KoS_SupportTracker_SummaryCard_Note:SetText(s.note)
    state.summaryShownAtMs = K.NowMs()
    card:SetHidden(false)
end

function K.EvaluateSummaryAutoHide(nowMs)
    local card = KoS_SupportTracker_SummaryCard
    if not card or card:IsHidden() then return end
    if state.inCombat then
        K.HideSummaryCard()
        return
    end
    local sv = K.savedVars
    local autoSec = Num(sv and sv.autoHideSummarySec, 0)
    if autoSec > 0 and Num(state.summaryShownAtMs, 0) > 0 then
        if (nowMs - Num(state.summaryShownAtMs, 0)) >= (autoSec * 1000) then
            K.HideSummaryCard()
        end
    end
end

function K.GetAlertsMode()
    local sv = K.savedVars
    if not sv then return "off" end
    local m = string.lower(tostring(sv.alertsMode or "off"))
    if m == "minimal" or m == "full" then return m end
    return "off"
end

function K.EmitDropAlert(alertKey, message, nowMs)
    local mode = K.GetAlertsMode()
    if mode == "off" then return false end
    if mode == "minimal" and alertKey ~= "taunt_drop" and string.sub(tostring(alertKey or ""), 1, 12) ~= "taunt_early:" then
        return false
    end
    if not state.inCombat then return false end

    local ts = nowMs or K.NowMs()
    local lastTs = Num(state.alertCooldowns[alertKey], 0)
    if (ts - lastTs) < K.ALERT_COOLDOWN_MS then
        return false
    end
    state.alertCooldowns[alertKey] = ts

    local formatted = COL_RED .. "[KoS Alert]|r " .. COL_GOLD .. tostring(message) .. "|r"
    if type(d) == "function" then
        d(formatted)
    end
    if CENTER_SCREEN_ANNOUNCE and CENTER_SCREEN_ANNOUNCE.CreateMessageParams then
        local snd = (SOUNDS and (SOUNDS.CHAMPION_POINT_CHANGED or SOUNDS.NONE)) or nil
        local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_SMALL_TEXT, snd)
        if params and params.SetText then
            params:SetText(formatted)
            CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
        end
    end
    return true
end

function K.EvaluateCombatDropAlerts(enc, nowMs)
    local sv = K.savedVars
    local mode = K.GetAlertsMode()
    if not sv or mode == "off" then return end
    if not state.inCombat or not enc then return end

    local gapThresholdMs = math.max(1000, Num(sv.alertGapThresholdSec, 2.0) * 1000)

    local droppedBossName, droppedSinceMs, soonBossName, soonRemSec = nil, 0, nil, 999
    if type(enc.tauntTargets) == "table" then
        for _, info in pairs(enc.tauntTargets) do
            if type(info) == "table" and Num(info.lastTauntMs, 0) > 0 then
                local sinceMs = math.max(0, nowMs - Num(info.lastTauntMs, 0))
                local tLabel = tostring(info.name or "Boss")
                if sinceMs > 15500 and sinceMs <= 22000 and sinceMs > droppedSinceMs then
                    droppedBossName = tLabel
                    droppedSinceMs = sinceMs
                elseif sinceMs >= 12500 and sinceMs <= 14800 then
                    local remSec = math.max(0, 15.0 - (sinceMs / 1000))
                    if remSec > 0 and remSec <= 2.5 and remSec < soonRemSec then
                        soonBossName = tLabel
                        soonRemSec = remSec
                    end
                end
            end
        end
    end
    if droppedBossName then
        K.EmitDropAlert("taunt_drop", string.format("TAUNT DROPPED on %s (%.1fs since last)", droppedBossName, droppedSinceMs / 1000), nowMs)
    elseif mode == "full" and sv.tauntCountdownEnabled ~= false and soonBossName then
        K.EmitDropAlert("taunt_soon", string.format("REFRESH TAUNT on %s (%.1fs left)", soonBossName, soonRemSec), nowMs)
    else
        local lastTauntMs = Num(enc.tauntLastHitMs, 0)
        if Num(enc.tauntHits, 0) > 0 and lastTauntMs > 0 then
            local sinceTauntMs = math.max(0, nowMs - lastTauntMs)
            if sinceTauntMs > 15500 and K.GetActiveTauntCount(enc, nowMs) == 0 then
                K.EmitDropAlert("taunt_drop", string.format("TAUNT DROPPED (%.1fs since last)", sinceTauntMs / 1000), nowMs)
            elseif mode == "full" and sv.tauntCountdownEnabled ~= false and sinceTauntMs >= 12500 and sinceTauntMs <= 14800 then
                local tName, tRem = nil, 0
                if K.GetPrimaryTauntTimerInfo then
                    local _tn, _tr = K.GetPrimaryTauntTimerInfo(enc, nowMs)
                    tName = _tn
                    tRem = Num(_tr, 0)
                end
                if tName and tRem > 0 and tRem <= 2.5 then
                    K.EmitDropAlert("taunt_soon", string.format("REFRESH TAUNT on %s (%.1fs left)", tName, tRem), nowMs)
                end
            end
        end
    end

    if mode ~= "full" then
        return
    end

    -- Smart War Horn / Major Force overlap warning when player is holding >=250 Ult
    if sv.hornCalloutEnabled ~= false and K.GetActiveForceRemainingSec then
        local forceRem = K.GetActiveForceRemainingSec(enc, nowMs)
        if forceRem >= 3.5 and GetUnitPower and COMBAT_MECHANIC_FLAGS_ULTIMATE then
            local curUlt = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
            if Num(curUlt, 0) >= 250 then
                K.EmitDropAlert("horn_hold", string.format("MAJOR FORCE ACTIVE (%.1fs) — HOLD HORN", forceRem), nowMs)
            end
        end
    end

    local modeTag = enc.mode or enc.contextTag or "Solo"
    local activeChecklist, kind = K.GetActiveChecklist(modeTag, state.role)
    local everSeenMap = (kind == "buff") and enc.buffEverSeen or enc.debuffEverSeen
    local lastInactiveMap = (kind == "buff") and enc.buffLastInactiveMs or enc.debuffLastInactiveMs
    local activeMap = (kind == "buff") and enc.activeBuffInstances or enc.activeDebuffInstances

    for _, itemName in ipairs(activeChecklist) do
        local isCurrentlyActive = false
        local lowerItem = string.lower(itemName)
        for _, entry in pairs(activeMap or {}) do
            local n = type(entry) == "table" and entry.name or entry
            if n and string.lower(n) == lowerItem then
                isCurrentlyActive = true
                break
            end
        end
        if not isCurrentlyActive and everSeenMap[itemName] and lastInactiveMap[itemName] then
            local gapMs = math.max(0, nowMs - Num(lastInactiveMap[itemName], nowMs))
            if gapMs >= gapThresholdMs then
                K.EmitDropAlert(
                    kind .. "_gap:" .. lowerItem,
                    string.format("%s GAP (%.1fs)", itemName, gapMs / 1000),
                    nowMs
                )
            end
        end
    end
end

function K.FormatSyncedPeersLines(enc, maxRows)
    local rows = K.GetSyncedPeerRows and K.GetSyncedPeerRows(enc, true) or {}
    local repByLower = {}
    for pKey, rep in pairs(enc and enc.syncedPeerReports or {}) do
        if type(rep) == "table" then
            repByLower[string.lower(tostring(rep.sender or pKey))] = rep
        end
    end
    local out = {}
    if #rows > 0 then
        local cap = math.min(#rows, maxRows or 4)
        for i = 1, cap do
            local p = rows[i]
            local roleCol = (p.roleTag == "TANK") and COL_RED or ((p.roleTag == "HEAL") and COL_GOLD or COL_GRAY)
            local ohRaw = p.hps + p.overheal
            local ohTxt = (ohRaw > 0) and string.format("%.0f%%", (p.overheal / ohRaw) * 100) or "-"
            local ultTxt = K.FormatPeerHornUltText and K.FormatPeerHornUltText(p.ultValue, p.ultCost, p.hornReady, false, p.hasHorn, p.ultName) or string.format("Ult: %d", p.ultValue)
            local rep = repByLower[string.lower(tostring(p.accountName or ""))]
            local setsStr = (type(p.sets) == "string" and p.sets ~= "") and p.sets or ((rep and type(rep.sets) == "string") and rep.sets or "")
            local setsTxt = (setsStr ~= "") and (" " .. COL_GRAY .. "[" .. setsStr .. "]|r") or ""
            out[#out + 1] = string.format("%s[%s]|r %s%s|r HPS:%s/s OH:%s %s%s",
                roleCol, p.roleTag, COL_WHT, SmartTruncate(p.accountName, 14),
                K.FormatCompactNumber(p.hps), ohTxt, ultTxt, setsTxt)
        end
        return table.concat(out, "\n")
    end
    for pKey, rep in pairs(enc and enc.syncedPeerReports or {}) do
        if type(rep) == "table" and #out < (maxRows or 4) then
            local rTag = (rep.role == "tank") and "TANK" or "HEAL"
            local roleCol = (rTag == "TANK") and COL_RED or COL_GOLD
            local setsTxt = (type(rep.sets) == "string" and rep.sets ~= "") and (" " .. COL_GRAY .. "[" .. rep.sets .. "]|r") or ""
            out[#out + 1] = string.format("%s[%s]|r %s%s|r HPS:%s/s OH:%d%%%s",
                roleCol, rTag, COL_WHT, SmartTruncate(tostring(rep.sender or pKey), 14),
                K.FormatCompactNumber(Num(rep.effHps, 0)), Num(rep.overhealPct, 0), setsTxt)
        end
    end
    if #out > 0 then
        return table.concat(out, "\n")
    end
    if state.syncActive then
        return COL_GRAY .. "Sync active (LibGroupCombatStats) - awaiting peer packets.|r"
    end
    return COL_GRAY .. "Optional: Install LibGroupCombatStats for live teammate stats.|r"
end

function K.FormatPeerOutputLines(enc, maxRows)
    local rows = K.GetSyncedPeerRows and K.GetSyncedPeerRows(enc, true) or {}
    local out = {}
    if #rows > 0 then
        local sorted = {}
        for _, p in ipairs(rows) do sorted[#sorted + 1] = p end
        table.sort(sorted, function(a, b)
            local ra = (a.roleTag == "HEAL" and 1) or (a.roleTag == "TANK" and 2) or 3
            local rb = (b.roleTag == "HEAL" and 1) or (b.roleTag == "TANK" and 2) or 3
            if ra ~= rb then return ra < rb end
            return tostring(a.accountName or "") < tostring(b.accountName or "")
        end)
        local cap = math.min(#sorted, maxRows or 4)
        for i = 1, cap do
            local p = sorted[i]
            local roleCol = (p.roleTag == "HEAL") and COL_OK or ((p.roleTag == "TANK") and COL_RED or COL_GRAY)
            local ohRaw = Num(p.hps, 0) + Num(p.overheal, 0)
            local ohTxt = (ohRaw > 0) and string.format("%.0f%%", (Num(p.overheal, 0) / ohRaw) * 100) or "-"
            local peakPart = (Num(p.peakHps, 0) > Num(p.hps, 0)) and string.format(" (pk %s)", K.FormatCompactNumber(p.peakHps)) or ""
            local ultTxt = K.FormatPeerHornUltText and K.FormatPeerHornUltText(p.ultValue, p.ultCost, p.hornReady, false, p.hasHorn, p.ultName) or string.format("Ult: %d", Num(p.ultValue, 0))
            out[#out + 1] = string.format("%s[%s]|r %s%s|r\n  %sHPS:|r %s/s%s  %sOH:|r %s  %s",
                roleCol, p.roleTag, COL_GOLD, SmartTruncate(p.accountName, 22),
                COL_GRAY, K.FormatCompactNumber(p.hps), peakPart,
                COL_GRAY, ohTxt, ultTxt)
        end
        return table.concat(out, "\n")
    end
    for pKey, rep in pairs(enc and enc.syncedPeerReports or {}) do
        if type(rep) == "table" and #out < (maxRows or 4) then
            local rTag = (rep.role == "tank") and "TANK" or "HEAL"
            local roleCol = (rTag == "HEAL") and COL_OK or COL_RED
            out[#out + 1] = string.format("%s[%s]|r %s%s|r\n  %sHPS:|r %s/s  %sOH:|r %d%%  %s(post-fight)|r",
                roleCol, rTag, COL_GOLD, SmartTruncate(tostring(rep.sender or pKey), 22),
                COL_GRAY, K.FormatCompactNumber(Num(rep.effHps, 0)),
                COL_GRAY, Num(rep.overhealPct, 0), COL_GRAY)
        end
    end
    if #out > 0 then
        return table.concat(out, "\n")
    end
    return COL_GRAY .. "No peer healer synced. ESO hides other players' outgoing HPS unless they share peer sync (LibGroupCombatStats).|r"
end
