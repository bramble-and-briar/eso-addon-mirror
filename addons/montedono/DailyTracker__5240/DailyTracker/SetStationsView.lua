-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- SetStationsView.lua: Account Set Stations summary evaluator and dedicated
-- Set Stations tab matrix builder.

local DT = DailyTracker

DT.RowBuilder = DT.RowBuilder or {}
local RowBuilder = DT.RowBuilder
local Internal = RowBuilder._internal

local TEXT_NORMAL = Internal.TEXT_NORMAL
local TEXT_DIM = Internal.TEXT_DIM
local EMPTY_TABLE = Internal.EMPTY_TABLE
local RESEARCH_STATION_ORDER = Internal.RESEARCH_STATION_ORDER
local MakeNoticeRow = Internal.MakeNoticeRow

local function EvalAccountSetStationsSummary(acctRec)
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }
    if not acctRec then return cell end

    local ss = acctRec.setStations or EMPTY_TABLE
    local stations = ss.stations or EMPTY_TABLE

    local anyScanned = false
    local allComplete = true
    local maxTotal = 0
    local segments = {}

    for _, spec in ipairs(RESEARCH_STATION_ORDER) do
        local st = stations[spec.key] or EMPTY_TABLE
        local scanned = (st.lastScanned or 0) > 0
        local have = st.unlockedCount or 0
        local total = st.totalCount or 0
        if total > maxTotal then maxTotal = total end
        if scanned then
            anyScanned = true
            local complete = (total > 0 and have >= total)
            if not complete then allComplete = false end
            table.insert(segments, {
                text = spec.short,
                bg = complete and RowBuilder.COLORS.MAX or (have > 0 and RowBuilder.COLORS.STARTED_NOW or RowBuilder.COLORS.NEUTRAL),
                fg = TEXT_NORMAL,
            })
        else
            allComplete = false
            table.insert(segments, { text = "", bg = RowBuilder.COLORS.NA, fg = TEXT_DIM })
        end
    end

    if not anyScanned then
        cell.text = "Unscanned"
        cell.fg = TEXT_DIM
    elseif allComplete and maxTotal > 0 then
        cell.text = string.format("ALL (%d)", maxTotal)
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
    else
        cell.segments = segments
    end

    cell.tooltipFunc = function()
        local acctLabel = acctRec.displayName or acctRec.account or ""
        local srvLabel = acctRec.server or ""
        local houseStr = (ss.primaryHouseName and ss.primaryHouseName ~= "") and ("Primary Home: " .. ss.primaryHouseName) or "Primary Home: Not set / not scanned"
        local tipLines = { string.format("%s (%s) - Grand Master Set Stations", acctLabel, srvLabel), houseStr }
        for _, spec in ipairs(RESEARCH_STATION_ORDER) do
            local st = stations[spec.key] or EMPTY_TABLE
            if (st.lastScanned or 0) > 0 then
                table.insert(tipLines, string.format("  %s: %d/%d sets attuned", spec.label, st.unlockedCount or 0, st.totalCount or 0))
            else
                table.insert(tipLines, string.format("  %s: Not yet scanned (open station in Primary Home)", spec.label))
            end
        end
        if not anyScanned then
            table.insert(tipLines, "\nVisit your Primary Home and open each Grand Master station to scan.")
        elseif not (allComplete and maxTotal > 0) then
            table.insert(tipLines, "\nOpen the 'Set Stations' tab for the full set-by-set checklist.")
        end
        return table.concat(tipLines, "\n")
    end
    return cell
end

Internal.EvalAccountSetStationsSummary = EvalAccountSetStationsSummary

--------------------------------------------------------------------------------
-- Dedicated Set Stations Tab Matrix Builder
--------------------------------------------------------------------------------

function RowBuilder.BuildSetStationsRows(cols, expandedSections)
    local rows = {}
    local sets = DT.DataStore.GetCraftableSetList()
    local filterMode = DT.DataStore.GetSetStationsFilterMode and DT.DataStore.GetSetStationsFilterMode() or "missing"
    local isGamepad = DT.IsGamepadMode and DT.IsGamepadMode() or false

    -- 1. Summary Section (Total / Have / Need across BS, CL, WW, JW)
    table.insert(rows, { id = "_ss_sec_summary", label = "PRIMARY HOME STATIONS", isSection = true })

    if not cols or #cols == 0 then
        table.insert(rows, MakeNoticeRow("_ss_no_cols",
            isGamepad and "All columns hidden (use Actions to restore)" or "All columns hidden (right-click to restore)",
            nil, "-", RowBuilder.COLORS.NA, TEXT_DIM,
            isGamepad and "Use Actions to show hidden Set Station columns." or "Right-click to show hidden Set Station columns.",
            "isSetStationRow"))
        return rows
    end

    table.insert(rows, {
        id = "_ss_total",
        label = "Total Craftable Sets",
        isSetStationRow = true,
        eval = function(col)
            local ss = col.acctRec and col.acctRec.setStations or EMPTY_TABLE
            local stations = ss.stations or EMPTY_TABLE
            local tot = #sets
            for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                local st = stations[spec.key]
                if st and (st.totalCount or 0) > tot then tot = st.totalCount end
            end
            return {
                text = tot > 0 and tostring(tot) or "-",
                bg = RowBuilder.COLORS.NEUTRAL,
                fg = TEXT_NORMAL,
                tooltipFunc = function()
                    return string.format("%s\nPrimary Home: %s\nTotal craftable sets: %d",
                        col.name or "", (ss.primaryHouseName and ss.primaryHouseName ~= "") and ss.primaryHouseName or "Unknown", tot)
                end,
            }
        end,
    })

    table.insert(rows, {
        id = "_ss_have",
        label = "Have (B/C/W/J)",
        isSetStationRow = true,
        eval = function(col)
            local ss = col.acctRec and col.acctRec.setStations or EMPTY_TABLE
            local stations = ss.stations or EMPTY_TABLE
            local counts = {}
            local anyScanned = false
            local allFull = true
            for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                local st = stations[spec.key] or EMPTY_TABLE
                if (st.lastScanned or 0) > 0 then
                    anyScanned = true
                    local have = st.unlockedCount or 0
                    local tot = (st.totalCount and st.totalCount > 0) and st.totalCount or #sets
                    if tot <= 0 or have < tot then allFull = false end
                    table.insert(counts, tostring(have))
                else
                    allFull = false
                    table.insert(counts, "-")
                end
            end
            return {
                text = anyScanned and table.concat(counts, "/") or "Unscanned",
                bg = (anyScanned and allFull) and RowBuilder.COLORS.MAX or RowBuilder.COLORS.NEUTRAL,
                fg = anyScanned and TEXT_NORMAL or TEXT_DIM,
                tooltipFunc = function()
                    local tipLines = { (col.name or "") .. " - Attuned Sets:" }
                    for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                        local st = stations[spec.key] or EMPTY_TABLE
                        if (st.lastScanned or 0) > 0 then
                            local tot = (st.totalCount and st.totalCount > 0) and st.totalCount or #sets
                            table.insert(tipLines, string.format("  %s: %d / %d", spec.label, st.unlockedCount or 0, tot))
                        else
                            table.insert(tipLines, string.format("  %s: Not scanned yet", spec.label))
                        end
                    end
                    return table.concat(tipLines, "\n")
                end,
            }
        end,
    })

    table.insert(rows, {
        id = "_ss_need",
        label = "Need (B/C/W/J)",
        isSetStationRow = true,
        eval = function(col)
            local ss = col.acctRec and col.acctRec.setStations or EMPTY_TABLE
            local stations = ss.stations or EMPTY_TABLE
            local needs = {}
            local anyScanned = false
            local totalNeed = 0
            for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                local st = stations[spec.key] or EMPTY_TABLE
                if (st.lastScanned or 0) > 0 then
                    anyScanned = true
                    local tot = (st.totalCount and st.totalCount > 0) and st.totalCount or #sets
                    local need = math.max(0, tot - (st.unlockedCount or 0))
                    totalNeed = totalNeed + need
                    table.insert(needs, tostring(need))
                else
                    table.insert(needs, "?")
                end
            end
            return {
                text = anyScanned and table.concat(needs, "/") or "-",
                bg = (anyScanned and totalNeed == 0) and RowBuilder.COLORS.DONE or (anyScanned and RowBuilder.COLORS.STARTED_NOW or RowBuilder.COLORS.NEUTRAL),
                fg = anyScanned and TEXT_NORMAL or TEXT_DIM,
                tooltipFunc = function()
                    local tipLines = { (col.name or "") .. " - Missing Sets:" }
                    for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                        local st = stations[spec.key] or EMPTY_TABLE
                        if (st.lastScanned or 0) > 0 then
                            local tot = (st.totalCount and st.totalCount > 0) and st.totalCount or #sets
                            local need = math.max(0, tot - (st.unlockedCount or 0))
                            table.insert(tipLines, string.format("  %s: %d needed", spec.label, need))
                        else
                            table.insert(tipLines, string.format("  %s: Not scanned yet", spec.label))
                        end
                    end
                    return table.concat(tipLines, "\n")
                end,
            }
        end,
    })

    -- 2. Craftable Sets Section (collapsible, collapsed by default)
    local modeLabel = (filterMode == "available") and "AVAILABLE ONLY"
        or ((filterMode == "all") and "ALL" or "MISSING ONLY")

    if #sets == 0 then
        table.insert(rows, {
            id = "_ss_sec_sets",
            label = string.format("CRAFTABLE SETS (%s)", modeLabel),
            tooltip = isGamepad
                and "Use Cycle Filter or Actions to change filter (Missing Only / Only Show Available / Show All) or restore hidden columns."
                or "Right-click to change filter (Missing Only / Only Show Available / Show All) or restore hidden columns.",
            isSection = true,
        })
        table.insert(rows, MakeNoticeRow("_ss_empty", "Visit Primary Home Grand Master Station to scan sets", nil,
            "-", RowBuilder.COLORS.NA, TEXT_DIM,
            "Open any Grand Master Crafting Station in your Primary Home to populate the craftable set catalog.", "isSetStationRow"))
        return rows
    end

    local matchedSets = {}
    for _, setEntry in ipairs(sets) do
        local setId = setEntry.id
        local includeRow = true

        if filterMode == "missing" then
            includeRow = false
            for _, col in ipairs(cols) do
                local stations = (col.acctRec and col.acctRec.setStations and col.acctRec.setStations.stations) or EMPTY_TABLE
                for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                    local st = stations[spec.key]
                    -- Only count a set as missing on an unhidden column if that station has been scanned and lacks the set
                    if st and (st.lastScanned or 0) > 0 and not (st.sets and st.sets[setId]) then
                        includeRow = true
                        break
                    end
                end
                if includeRow then break end
            end
        elseif filterMode == "available" then
            includeRow = false
            for _, col in ipairs(cols) do
                local stations = (col.acctRec and col.acctRec.setStations and col.acctRec.setStations.stations) or EMPTY_TABLE
                for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                    local st = stations[spec.key]
                    if st and (st.lastScanned or 0) > 0 and st.sets and st.sets[setId] then
                        includeRow = true
                        break
                    end
                end
                if includeRow then break end
            end
        end

        if includeRow then
            table.insert(matchedSets, setEntry)
        end
    end

    local expandedMap = (type(expandedSections) == "table" and (expandedSections.expandedSetStationSections or expandedSections))
        or (DT.UI and DT.UI.expandedSetStationSections)
        or EMPTY_TABLE
    local isExpanded = (expandedMap["_ss_sec_sets"] == true)
    local prefix = isExpanded and "[-]" or "[+]"
    table.insert(rows, {
        id = "_ss_sec_sets",
        label = string.format("%s CRAFTABLE SETS (%s, %d)", prefix, modeLabel, #matchedSets),
        tooltip = isGamepad
            and "Press Primary to expand/collapse; use Actions to change filter or restore hidden columns."
            or "Left-click to expand/collapse; right-click to change filter or restore hidden columns.",
        isSection = true,
        isCollapsibleSection = true,
        collapseKey = "_ss_sec_sets",
        isSetStationCollapsible = true,
    })

    if #matchedSets == 0 then
        local emptyMsg = (filterMode == "missing")
            and string.format("No missing sets on visible scanned stations (%d sets)", #sets)
            or "No matching craftable sets for current filter"
        table.insert(rows, MakeNoticeRow("_ss_none_matched", emptyMsg, nil,
            "OK", RowBuilder.COLORS.DONE, TEXT_NORMAL,
            isGamepad and "Use Cycle Filter or Actions to switch filter mode (Missing Only / Only Show Available / Show All)."
                or "Right-click to switch filter mode (Missing Only / Only Show Available / Show All).",
            "isSetStationRow"))
    elseif isExpanded then
        for _, setEntry in ipairs(matchedSets) do
            local setId = setEntry.id
            local setName = setEntry.name
            table.insert(rows, {
                id = "ss_set_" .. tostring(setId),
                label = setName,
                isSetStationRow = true,
                eval = function(col)
                    local stations = (col.acctRec and col.acctRec.setStations and col.acctRec.setStations.stations) or EMPTY_TABLE
                    local haveCount = 0
                    local scannedCount = 0
                    for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                        local st = stations[spec.key] or EMPTY_TABLE
                        if (st.lastScanned or 0) > 0 then
                            scannedCount = scannedCount + 1
                            if st.sets and st.sets[setId] then
                                haveCount = haveCount + 1
                            end
                        end
                    end

                    local tipFn = function()
                        local tipLines = { string.format("%s - %s", setName, col.name or "") }
                        for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                            local st = stations[spec.key] or EMPTY_TABLE
                            if (st.lastScanned or 0) > 0 then
                                if st.sets and st.sets[setId] then
                                    table.insert(tipLines, string.format("  |c88FF88%s|r: Present", spec.label))
                                else
                                    table.insert(tipLines, string.format("  |cFF8888%s|r: Missing", spec.label))
                                end
                            else
                                table.insert(tipLines, string.format("  |cAAAAAA%s|r: Station not scanned", spec.label))
                            end
                        end
                        return table.concat(tipLines, "\n")
                    end

                    if scannedCount == 4 and haveCount == 4 then
                        return {
                            text = "ALL",
                            bg = RowBuilder.COLORS.MAX,
                            fg = TEXT_NORMAL,
                            tooltipFunc = tipFn,
                        }
                    elseif scannedCount == 0 then
                        return {
                            text = "-",
                            bg = RowBuilder.COLORS.NA,
                            fg = TEXT_DIM,
                            tooltipFunc = tipFn,
                        }
                    end

                    local segments = {}
                    for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                        local st = stations[spec.key] or EMPTY_TABLE
                        if (st.lastScanned or 0) > 0 then
                            if st.sets and st.sets[setId] then
                                table.insert(segments, { text = spec.short, bg = RowBuilder.COLORS.DONE, fg = TEXT_NORMAL })
                            else
                                table.insert(segments, { text = "", bg = RowBuilder.COLORS.NA, fg = TEXT_DIM })
                            end
                        else
                            table.insert(segments, { text = "?", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_DIM })
                        end
                    end
                    return {
                        segments = segments,
                        tooltipFunc = tipFn,
                    }
                end,
            })
        end
    end

    return rows
end
