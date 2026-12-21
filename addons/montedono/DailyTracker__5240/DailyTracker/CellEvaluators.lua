-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- CellEvaluators.lua: Color palette, shared row-builder constants/helpers,
-- manual override application, and character/account cell evaluators.

local DT = DailyTracker

DT.RowBuilder = DT.RowBuilder or {}
local RowBuilder = DT.RowBuilder
RowBuilder._internal = RowBuilder._internal or {}
local Internal = RowBuilder._internal

-- Color palette matching the spreadsheet's Legend & conditional formatting
RowBuilder.COLORS = {
    DONE          = { 0.12, 0.52, 0.16, 0.85 }, -- Green: completed today / clean mail
    READY_TURN_IN = { 0.80, 0.36, 0.07, 0.88 }, -- Orange: objectives complete, ready to turn in
    STARTED_NOW   = { 0.72, 0.58, 0.12, 0.85 }, -- Yellow/Gold: started today
    STARTED_OLD   = { 0.56, 0.34, 0.48, 0.85 }, -- Mauve: started on an earlier day (e.g. banked pledge)
    MAX           = { 0.10, 0.54, 0.62, 0.85 }, -- Cyan: max level / class mastery unlocked
    ENOUGH        = { 0.22, 0.38, 0.48, 0.92 }, -- Darker slate-blue (eso!D6 #76A5AF): all required traits done (only optional remain)
    LOW_LEVEL     = { 0.56, 0.14, 0.56, 0.80 }, -- Magenta: below required level / skill line not maxed
    DO_THIS       = { 0.68, 0.28, 0.30, 0.85 }, -- Pink/Coral: manual "do this" priority highlight
    MAIL_WARN     = { 0.74, 0.62, 0.10, 0.90 }, -- Yellow: mail expiring <= 7 days
    MAIL_CRIT     = { 0.74, 0.14, 0.14, 0.92 }, -- Red: mail expiring <= 3 days
    NA            = { 0.14, 0.14, 0.16, 0.55 }, -- Dim gray: N/A / locked
    NEUTRAL       = { 0.18, 0.19, 0.22, 0.75 }, -- Default cell background
    SECTION       = { 0.10, 0.14, 0.22, 0.95 }, -- Section header row
}
RowBuilder.COLORS.NIRNHONED = RowBuilder.COLORS.ENOUGH

local TEXT_NORMAL = { 0.95, 0.95, 0.95, 1.0 }
local TEXT_DIM    = { 0.58, 0.58, 0.62, 1.0 }
local TEXT_READY  = { 0.95, 0.92, 0.55, 1.0 }
local TEXT_NA     = { RowBuilder.COLORS.LOW_LEVEL[1], RowBuilder.COLORS.LOW_LEVEL[2], RowBuilder.COLORS.LOW_LEVEL[3], 1.0 }
local BLANK_CELL  = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_DIM, tooltip = "", isBlank = true }
local EMPTY_TABLE = {}

-- Explicit BCWJAEP segment order matching QuestCatalog.lua exact craft keys
local CRAFT_SEGMENTS_ORDER = {
    { key = "blacksmithing", letter = "B" },
    { key = "clothing",      letter = "C" },
    { key = "woodworking",   letter = "W" },
    { key = "jewelry",       letter = "J" },
    { key = "alchemy",       letter = "A" },
    { key = "enchanting",    letter = "E" },
    { key = "provisioning",  letter = "P" },
}

local RESEARCH_STATION_ORDER = {
    { key = "blacksmithing", short = "B", label = "Blacksmithing" },
    { key = "clothing",      short = "C", label = "Clothing"      },
    { key = "woodworking",   short = "W", label = "Woodworking"   },
    { key = "jewelry",       short = "J", label = "Jewelry"       },
}

Internal.TEXT_NORMAL = TEXT_NORMAL
Internal.TEXT_DIM = TEXT_DIM
Internal.TEXT_READY = TEXT_READY
Internal.TEXT_NA = TEXT_NA
Internal.BLANK_CELL = BLANK_CELL
Internal.EMPTY_TABLE = EMPTY_TABLE
Internal.RESEARCH_STATION_ORDER = RESEARCH_STATION_ORDER

--------------------------------------------------------------------------------
-- Shared Cell Evaluators
--------------------------------------------------------------------------------

local function AppendCellTooltip(cell, suffix)
    if cell.tooltipFunc then
        local prevFn = cell.tooltipFunc
        cell.tooltipFunc = function()
            return (prevFn() or "") .. suffix
        end
    else
        cell.tooltip = (cell.tooltip or "") .. suffix
    end
end

local function ApplyManualOverrides(cell, charRec, rowId, todayKey)
    local ov = DT.DataStore.GetOverride(charRec, rowId, todayKey)
    if not ov then return cell end

    if ov.manualNA then
        cell.text = "N/A"
        cell.bg = RowBuilder.COLORS.NA
        cell.fg = TEXT_NA
        cell.segments = nil
        AppendCellTooltip(cell, (DT.IsGamepadMode and DT.IsGamepadMode())
            and "\n|cAAAAAA(Manual N/A override - use Actions to clear)|r"
            or "\n|cAAAAAA(Manual N/A override - right-click to clear)|r")
        cell.isDoneToday = false
        cell.isMaxed = false
        cell.isReadyTurnIn = false
        return cell
    end

    if type(ov.manualDoneDay) == "number" and ov.manualDoneDay >= todayKey then
        cell.text = DT.ResetTime.FormatDayKey(ov.manualDoneDay)
        cell.bg = RowBuilder.COLORS.DONE
        cell.fg = TEXT_NORMAL
        cell.segments = nil
        AppendCellTooltip(cell, "\n|c88FF88(Manually marked done today)|r")
        cell.isDoneToday = true
        cell.isMaxed = false
        cell.isReadyTurnIn = false
        return cell
    end

    local isAvailableForDoThis = (not cell.isDoneToday)
        and (not cell.isMaxed)
        and (not cell.isUnavailable)
        and (cell.bg ~= RowBuilder.COLORS.NA)
    if ov.doThis and isAvailableForDoThis then
        cell.bg = RowBuilder.COLORS.DO_THIS
        cell.isDoThisActive = true
        if not cell.segments then
            cell.fg = TEXT_NORMAL
        end
        AppendCellTooltip(cell, (DT.IsGamepadMode and DT.IsGamepadMode())
            and "\n|cFFAAAAFlagged: DO THIS (toggle or use Actions to clear)|r"
            or "\n|cFFAAAAFlagged: DO THIS (right-click to clear)|r")
    end

    return cell
end

local function HasActiveQuestEntry(entry)
    if type(entry) ~= "table" then return false end
    if entry.hasActiveQuest == true then return true end
    return type(entry.activeQuests) == "table" and next(entry.activeQuests) ~= nil
end

local function IsQuestReadyToTurnIn(entry)
    if type(entry) ~= "table" then return false end
    if entry.readyToTurnIn == true then return true end
    return type(entry.readyQuests) == "table" and next(entry.readyQuests) ~= nil
end

local function FormatActiveQuestStatus(startedDay, todayKey, isReady)
    local dayStr = DT.ResetTime.FormatDayKey(startedDay)
    if isReady then
        if startedDay >= todayKey then
            return string.format("Ready to turn in for reward! (Started today, %s)", dayStr)
        end
        return string.format("Ready to turn in for reward! (Started earlier, %s - banked in journal)", dayStr)
    elseif startedDay >= todayKey then
        return string.format("Started today (%s)", dayStr)
    end
    return string.format("Started earlier (%s) - banked in journal!", dayStr)
end

local function MakeNoticeRow(id, label, rowTooltip, cellText, cellBg, cellFg, cellTooltip, extraFlag)
    local noticeCell = { text = cellText, bg = cellBg, fg = cellFg, tooltip = cellTooltip }
    local row = {
        id = id,
        label = label,
        tooltip = rowTooltip,
        isFullWidthNotice = true,
        eval = function() return noticeCell end,
    }
    if extraFlag then
        row[extraFlag] = true
    end
    return row
end

local function EvalStandardDailyTask(charRec, taskRec, rowId, todayKey, opts, todayStr)
    opts = opts or EMPTY_TABLE
    local title = opts.title or rowId
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    -- Level gate check (e.g. Undaunted Pledges require Lv 45)
    if opts.minLevel and (charRec.level or 1) < opts.minLevel then
        local lvl = charRec.level or 1
        cell.text = "Lv " .. tostring(lvl)
        cell.bg = RowBuilder.COLORS.LOW_LEVEL
        cell.isUnavailable = true
        cell.tooltipFunc = function()
            return string.format("%s\nRequires Level %d (currently %d)", title, opts.minLevel, lvl)
        end
        return ApplyManualOverrides(cell, charRec, rowId, todayKey)
    end

    local isActive = HasActiveQuestEntry(taskRec)
    local isReady = isActive and IsQuestReadyToTurnIn(taskRec)
    local startedDay = (isActive and type(taskRec.startedDay) == "number") and taskRec.startedDay or nil
    local doneDay = (taskRec and type(taskRec.doneDay) == "number") and taskRec.doneDay or nil

    -- Unlock gate check (e.g. Shadowy Supplier, Dragonguard, Tales of Tribute)
    if opts.unlockKey and not opts.isUnlocked and not (charRec.unlocks and charRec.unlocks[opts.unlockKey]) then
        if not startedDay and not doneDay then
            cell.text = "N/A"
            cell.bg = RowBuilder.COLORS.NA
            cell.fg = TEXT_NA
            cell.tooltipFunc = function()
                return string.format("%s\nNot unlocked on %s", title, charRec.name or "")
            end
            return ApplyManualOverrides(cell, charRec, rowId, todayKey)
        end
    end

    if doneDay and doneDay >= todayKey then
        local dayStr = (doneDay == todayKey and todayStr) or DT.ResetTime.FormatDayKey(doneDay)
        cell.bg = RowBuilder.COLORS.DONE
        cell.isDoneToday = true
        if isActive then
            cell.text = dayStr .. "+"
            cell.fg = TEXT_READY
        else
            cell.text = dayStr
        end
        cell.tooltipFunc = function()
            local questLabel = (taskRec and taskRec.questName) and ("\nQuest: " .. taskRec.questName) or ""
            if isActive then
                if isReady then
                    return string.format("%s\nCompleted today (%s) + quest ready to turn in!%s", title, dayStr, questLabel)
                end
                return string.format("%s\nCompleted today (%s) + active quest in journal!%s", title, dayStr, questLabel)
            end
            return string.format("%s\nCompleted today (%s)%s", title, dayStr, questLabel)
        end
    elseif startedDay then
        cell.text = (startedDay == todayKey and todayStr) or DT.ResetTime.FormatDayKey(startedDay)
        if isReady and opts.isAvailable ~= false then
            cell.bg = RowBuilder.COLORS.READY_TURN_IN
            cell.fg = TEXT_NORMAL
            cell.isReadyTurnIn = true
        elseif startedDay >= todayKey then
            cell.bg = RowBuilder.COLORS.STARTED_NOW
        else
            cell.bg = RowBuilder.COLORS.STARTED_OLD
        end
        cell.tooltipFunc = function()
            local questLabel = (taskRec and taskRec.questName) and ("\nQuest: " .. taskRec.questName) or ""
            local offSeasonNote = (opts.isAvailable == false) and "\nSeasonal event is not currently active" or ""
            return string.format("%s\n%s%s%s", title, FormatActiveQuestStatus(startedDay, todayKey, isReady), questLabel, offSeasonNote)
        end
    elseif opts.isAvailable == false then
        cell.text = "N/A"
        cell.bg = RowBuilder.COLORS.NA
        cell.fg = TEXT_NA
        cell.isUnavailable = true
        cell.tooltipFunc = function()
            if doneDay then
                return string.format("%s\nSeasonal event (not currently active)\nLast completed: %s",
                    title, DT.ResetTime.FormatDayKey(doneDay))
            end
            return string.format("%s\nSeasonal event (not currently active)", title)
        end
    else
        cell.text = "AVAIL"
        cell.bg = RowBuilder.COLORS.NEUTRAL
        cell.fg = TEXT_READY
        cell.tooltipFunc = function()
            if doneDay then
                return string.format("%s\nAvailable today (not yet completed)\nLast completed: %s",
                    title, DT.ResetTime.FormatDayKey(doneDay))
            end
            return string.format("%s\nAvailable today (not yet completed)", title)
        end
    end

    return ApplyManualOverrides(cell, charRec, rowId, todayKey)
end

local function EvalRiding(charRec, todayKey, now, server, todayStr, secsUntilReset)
    local r = (type(charRec) == "table" and type(charRec.riding) == "table") and charRec.riding or nil
    local hasRidingData = (r ~= nil) and (r.speed ~= nil or r.stamina ~= nil or r.capacity ~= nil or r.maxed ~= nil)
    local speed = (r and type(r.speed) == "number") and r.speed or 0
    local stamina = (r and type(r.stamina) == "number") and r.stamina or 0
    local capacity = (r and type(r.capacity) == "number") and r.capacity or 0
    local maxSpeed = (r and type(r.maxSpeed) == "number" and r.maxSpeed > 0) and r.maxSpeed or 60
    local maxStamina = (r and type(r.maxStamina) == "number" and r.maxStamina > 0) and r.maxStamina or 60
    local maxCapacity = (r and type(r.maxCapacity) == "number" and r.maxCapacity > 0) and r.maxCapacity or 60
    local isMaxed = (r ~= nil) and (r.maxed == true or (speed >= maxSpeed and stamina >= maxStamina and capacity >= maxCapacity))

    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }
    local compactStats = hasRidingData and string.format("%02d/%02d/%02d", speed, stamina, capacity) or nil

    local isTrainedToday = (r ~= nil) and (
        (type(r.trainedDay) == "number" and r.trainedDay >= todayKey)
        or (type(r.nextTrainTime) == "number" and r.nextTrainTime > now)
    )

    if isMaxed then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
        cell.tooltip = "Riding Skills - MAXED (60/60/60)"
    elseif isTrainedToday then
        local displayDay = (type(r.trainedDay) == "number" and r.trainedDay >= todayKey) and r.trainedDay or todayKey
        local dayStr = (displayDay == todayKey and todayStr) or DT.ResetTime.FormatDayKey(displayDay)
        local hasNextTrain = (type(r.nextTrainTime) == "number" and r.nextTrainTime > now)
        local nextTrainTime = hasNextTrain and r.nextTrainTime or nil
        cell.text = compactStats and string.format("%s %s", dayStr, compactStats) or dayStr
        cell.bg = RowBuilder.COLORS.DONE
        cell.isDoneToday = true
        cell.tooltipFunc = function()
            local statsStr = string.format("Speed %d/%d | Stamina %d/%d | Carry %d/%d",
                speed, maxSpeed, stamina, maxStamina, capacity, maxCapacity)
            local secs = nextTrainTime and (nextTrainTime - now) or (secsUntilReset or DT.ResetTime.GetSecondsUntilNextReset(server))
            local countdownLabel = nextTrainTime and "Next training in" or "Resets in"
            return string.format("Riding - Trained today (%s)\n%s\n%s %s",
                dayStr, statsStr, countdownLabel, DT.ResetTime.FormatDetailedCountdown(secs))
        end
    else
        cell.text = compactStats and string.format("AVAIL %s", compactStats) or "AVAIL"
        cell.bg = RowBuilder.COLORS.NEUTRAL
        cell.fg = TEXT_READY
        cell.tooltipFunc = function()
            local statsStr = string.format("Speed %d/%d | Stamina %d/%d | Carry %d/%d",
                speed, maxSpeed, stamina, maxStamina, capacity, maxCapacity)
            return string.format("Riding - Available to train\n%s", statsStr)
        end
    end

    cell = ApplyManualOverrides(cell, charRec, "riding", todayKey)
    if (not isMaxed) and compactStats then
        local ov = DT.DataStore.GetOverride(charRec, "riding", todayKey)
        if ov and (not ov.manualNA) and type(ov.manualDoneDay) == "number" and ov.manualDoneDay >= todayKey then
            cell.text = string.format("%s %s", cell.text, compactStats)
        end
    end
    return cell
end

local function EvalCrafting(charRec, todayKey, hasJewelry, todayStr)
    local c = charRec.crafting or EMPTY_TABLE
    local jewelryAllowed = (hasJewelry ~= false)
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    local certCount = 0
    local doneToday = 0
    local startedToday = 0
    local startedEarlier = nil
    local startedEarlierCount = 0
    local readyInActive = 0

    for _, spec in ipairs(CRAFT_SEGMENTS_ORDER) do
        local key = spec.key
        if c.certified and c.certified[key] == true and (key ~= "jewelry" or jewelryAllowed) then
            certCount = certCount + 1
            local dDay = c.done and c.done[key]
            local sDay = c.started and c.started[key]
            if type(dDay) == "number" and dDay >= todayKey then
                doneToday = doneToday + 1
            end
            if type(sDay) == "number" then
                if sDay >= todayKey then
                    startedToday = startedToday + 1
                else
                    startedEarlierCount = startedEarlierCount + 1
                    startedEarlier = startedEarlier and math.min(startedEarlier, sDay) or sDay
                end
                if c.ready and c.ready[key] == true then
                    readyInActive = readyInActive + 1
                end
            end
        end
    end

    if certCount == 0 then
        cell.text = "N/A"
        cell.bg = RowBuilder.COLORS.NA
        cell.fg = TEXT_NA
        cell.segments = nil
        if c.certified and c.certified.jewelry and not jewelryAllowed then
            cell.tooltip = "Daily Crafting Writs\nOnly Jewelry is certified, which requires Summerset / ESO+."
        else
            cell.tooltip = "Daily Crafting Writs\nNo crafting certifications detected yet."
        end
        return ApplyManualOverrides(cell, charRec, "crafting", todayKey)
    end

    local activeCount = startedToday + startedEarlierCount
    local effectiveReadyCount = (activeCount > 0) and math.min(readyInActive, activeCount) or 0

    local lastDoneDay = c.lastCompletedDay
    if not lastDoneDay and c.done then
        for _, d in pairs(c.done) do
            if type(d) == "number" and (not lastDoneDay or d > lastDoneDay) then
                lastDoneDay = d
            end
        end
    end

    local fmtToday = todayStr or DT.ResetTime.FormatDayKey(todayKey)
    if doneToday >= certCount and activeCount == 0 then
        cell.text = fmtToday
        cell.bg = RowBuilder.COLORS.DONE
        cell.fg = TEXT_NORMAL
        cell.isDoneToday = true
        cell.segments = nil
    else
        local segments = {}
        for _, spec in ipairs(CRAFT_SEGMENTS_ORDER) do
            local key = spec.key
            local short = spec.letter
            local isCert = (c.certified and c.certified[key] == true)
            local isLockedJewelry = (key == "jewelry" and not jewelryAllowed)
            if not isCert or isLockedJewelry then
                table.insert(segments, { text = short, bg = RowBuilder.COLORS.NA, fg = TEXT_DIM })
            else
                local dDay = c.done and c.done[key]
                local sDay = c.started and c.started[key]
                local isReady = (c.ready and c.ready[key] == true)
                if type(sDay) == "number" then
                    if isReady then
                        table.insert(segments, { text = short, bg = RowBuilder.COLORS.READY_TURN_IN, fg = TEXT_NORMAL })
                    elseif sDay >= todayKey then
                        table.insert(segments, { text = short, bg = RowBuilder.COLORS.STARTED_NOW, fg = TEXT_NORMAL })
                    else
                        table.insert(segments, { text = short, bg = RowBuilder.COLORS.STARTED_OLD, fg = TEXT_NORMAL })
                    end
                elseif type(dDay) == "number" and dDay >= todayKey then
                    table.insert(segments, { text = short, bg = RowBuilder.COLORS.DONE, fg = TEXT_NORMAL })
                else
                    table.insert(segments, { text = short, bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_DIM })
                end
            end
        end
        cell.segments = segments
        cell.bg = RowBuilder.COLORS.NEUTRAL
        cell.isDoneToday = false
        if effectiveReadyCount > 0 then
            cell.isReadyTurnIn = true
        end
        if startedToday > 0 or doneToday > 0 then
            cell.text = string.format("%d/%d %s", doneToday, certCount, fmtToday)
        elseif startedEarlier then
            cell.text = string.format("%d/%d %s", doneToday, certCount, DT.ResetTime.FormatDayKey(startedEarlier))
        elseif type(lastDoneDay) == "number" then
            cell.text = DT.ResetTime.FormatDayKey(lastDoneDay)
            cell.fg = TEXT_DIM
        else
            cell.text = "--"
            cell.fg = TEXT_DIM
        end
    end

    cell.tooltipFunc = function()
        local breakdown = {}
        for _, spec in ipairs(CRAFT_SEGMENTS_ORDER) do
            local key = spec.key
            local short = spec.letter
            local isCert = (c.certified and c.certified[key] == true)
            local isLockedJewelry = (key == "jewelry" and not jewelryAllowed)
            if not isCert or isLockedJewelry then
                if isLockedJewelry and isCert then
                    if c.started and type(c.started.jewelry) == "number" then
                        table.insert(breakdown, "|c888888J: Locked (requires Summerset/ESO+; active writ cannot be completed)|r")
                    else
                        table.insert(breakdown, "|c888888J: Locked (requires Summerset/ESO+)|r")
                    end
                end
            else
                local dDay = c.done and c.done[key]
                local sDay = c.started and c.started[key]
                local bDay = c.bankedDone and c.bankedDone[key]
                local isDone = (type(dDay) == "number" and dDay >= todayKey)
                local isBankedDoneToday = (type(bDay) == "number" and bDay >= todayKey)
                local isReady = (c.ready and c.ready[key] == true)
                if type(sDay) == "number" then
                    local doneNote = isDone and " (already turned in once today)"
                        or (isBankedDoneToday and " (banked writ turned in today)" or "")
                    if isReady then
                        if sDay < todayKey then
                            table.insert(breakdown, string.format("|cF08228%s: Turn In (%s)%s|r", short, DT.ResetTime.FormatDayKey(sDay), doneNote))
                        else
                            table.insert(breakdown, string.format("|cF08228%s: Turn In%s|r", short, doneNote))
                        end
                    elseif sDay >= todayKey then
                        table.insert(breakdown, string.format("|cFFDD66%s: In Progress%s|r", short, doneNote))
                    else
                        table.insert(breakdown, string.format("|cDD99CC%s: Started %s%s|r", short, DT.ResetTime.FormatDayKey(sDay), doneNote))
                    end
                elseif isDone then
                    if isBankedDoneToday then
                        table.insert(breakdown, string.format("|c88FF88%s: Done today (banked writ matched today's cycle)|r", short))
                    else
                        table.insert(breakdown, string.format("|c88FF88%s: Done|r", short))
                    end
                elseif isBankedDoneToday then
                    table.insert(breakdown, string.format("|cAAAAAA%s: Available (banked writ turned in today)|r", short))
                else
                    table.insert(breakdown, string.format("|cAAAAAA%s: Pending|r", short))
                end
            end
        end
        local tip = string.format("Daily Crafting Writs (%d/%d certified)\n%s", doneToday, certCount, table.concat(breakdown, "  "))
        if activeCount > 0 and effectiveReadyCount > 0 then
            tip = tip .. string.format("\n|cF08228Ready to turn in: %d/%d|r", effectiveReadyCount, activeCount)
        end
        if doneToday < certCount and type(lastDoneDay) == "number" and lastDoneDay < todayKey then
            tip = tip .. string.format("\n|cAAAAAALast completed: %s|r", DT.ResetTime.FormatDayKey(lastDoneDay))
        end
        return tip
    end
    return ApplyManualOverrides(cell, charRec, "crafting", todayKey)
end

local function EvalLFG(charRec, fieldPrefix, rowId, title, todayKey, server, todayStr, secsUntilReset)
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if (charRec.level or 1) < 10 then
        local lvl = charRec.level or 1
        cell.text = "Lv " .. tostring(lvl)
        cell.bg = RowBuilder.COLORS.LOW_LEVEL
        cell.isUnavailable = true
        cell.tooltipFunc = function()
            return string.format("%s\nRequires Level 10 (currently %d)", title, lvl)
        end
        return ApplyManualOverrides(cell, charRec, rowId, todayKey)
    end

    local lfg = charRec.lfg or EMPTY_TABLE
    local rawDoneDay = lfg[fieldPrefix .. "DoneDay"]
    local doneDay = (type(rawDoneDay) == "number") and rawDoneDay or nil
    if doneDay and doneDay >= todayKey then
        local dayText = (doneDay == todayKey and todayStr) or DT.ResetTime.FormatDayKey(doneDay)
        cell.text = dayText
        cell.bg = RowBuilder.COLORS.DONE
        cell.isDoneToday = true
        cell.tooltipFunc = function()
            local secs = secsUntilReset or DT.ResetTime.GetSecondsUntilNextReset(server)
            return string.format("%s\nDaily transmute reward claimed today (%s).\nResets in %s",
                title, dayText, DT.ResetTime.FormatDetailedCountdown(secs))
        end
    else
        cell.text = "AVAIL"
        cell.bg = RowBuilder.COLORS.NEUTRAL
        cell.fg = TEXT_READY
        cell.tooltipFunc = function()
            local lastStr = doneDay and ("\nLast claimed: " .. DT.ResetTime.FormatDayKey(doneDay)) or ""
            return string.format("%s\nDaily transmute reward available today!%s", title, lastStr)
        end
    end

    return ApplyManualOverrides(cell, charRec, rowId, todayKey)
end

local function EvalCharacterLevel(charRec, todayKey)
    local lvl = charRec.level or 1
    local cp = charRec.cp or 0
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if lvl >= 50 then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.fg = TEXT_NORMAL
        cell.isMaxed = true
        cell.tooltipFunc = function()
            return string.format("Character Level\nLevel 50 (CP %d)", cp)
        end
    else
        cell.text = "Lv " .. tostring(lvl)
        cell.bg = RowBuilder.COLORS.LOW_LEVEL
        cell.fg = TEXT_NORMAL
        cell.tooltipFunc = function()
            return string.format("Character Level\nLevel %d/50", lvl)
        end
    end

    return ApplyManualOverrides(cell, charRec, "char_level", todayKey)
end

local function EvalClassSkills(charRec, todayKey)
    local s = charRec.skills or EMPTY_TABLE
    local lines = s.classLines or EMPTY_TABLE
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if s.classMasteryUnlocked then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
    elseif #lines > 0 then
        local ranks = {}
        for _, line in ipairs(lines) do
            table.insert(ranks, tostring(line.rank or 0))
        end
        cell.text = table.concat(ranks, "/")
        cell.bg = RowBuilder.COLORS.LOW_LEVEL
    else
        cell.text = ""
    end

    cell.tooltipFunc = function()
        local tipParts = { "Class Skill Lines (" .. (charRec.className or "") .. ")" }
        for _, line in ipairs(lines) do
            table.insert(tipParts, string.format("  %s: Lv %d/%d%s",
                line.name or "?", line.rank or 0, line.maxRank or 50, line.mastered and " |c66EEFF(Mastered)|r" or ""))
        end
        if s.subclasses and #s.subclasses > 0 then
            table.insert(tipParts, "Active Subclass Lines:")
            for _, sub in ipairs(s.subclasses) do
                table.insert(tipParts, string.format("  %s: Lv %d%s", sub.name or "?", sub.rank or 0, sub.mastered and " |c66EEFF(Mastered)|r" or ""))
            end
        end
        if s.classMasteryUnlocked then
            table.insert(tipParts, "|c66EEFFClass Mastery Unlocked!|r")
        end
        return table.concat(tipParts, "\n")
    end
    return ApplyManualOverrides(cell, charRec, "skill_class", todayKey)
end

local function EvalDualSkillLine(charRec, keyA, shortA, keyB, shortB, rowId, title, todayKey)
    local lines = (charRec.skills and charRec.skills.lines) or EMPTY_TABLE
    local a = lines[keyA]
    local b = lines[keyB]
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    local anyDiscovered = (a and a.discovered) or (b and b.discovered)
    if not anyDiscovered then
        cell.text = "N/A"
        cell.bg = RowBuilder.COLORS.NA
        cell.fg = TEXT_NA
        cell.tooltipFunc = function() return title .. "\nNot unlocked" end
        return ApplyManualOverrides(cell, charRec, rowId, todayKey)
    end

    local bothMax = (a and a.maxed) and (b and b.maxed)
    if bothMax then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
    else
        cell.text = string.format("%s:%d %s:%d", shortA, (a and a.rank) or 0, shortB, (b and b.rank) or 0)
        cell.bg = RowBuilder.COLORS.LOW_LEVEL
    end
    cell.tooltipFunc = function()
        return string.format("%s\n%s: Lv %d/%d | %s: Lv %d/%d",
            title,
            shortA, (a and a.rank) or 0, (a and a.maxRank) or 10,
            shortB, (b and b.rank) or 0, (b and b.maxRank) or 10)
    end

    return ApplyManualOverrides(cell, charRec, rowId, todayKey)
end

local function EvalLegerdemain(charRec, todayKey, todayStr)
    local lines = (charRec.skills and charRec.skills.lines) or EMPTY_TABLE
    local line = lines.legerdemain
    local leg = charRec.legerdemain or EMPTY_TABLE
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if not line or not line.discovered then
        cell.text = "N/A"
        cell.bg = RowBuilder.COLORS.NA
        cell.fg = TEXT_NA
        cell.tooltip = "Legerdemain\nNot unlocked"
        return ApplyManualOverrides(cell, charRec, "skill_legerdemain", todayKey)
    end

    local sameDay = (leg.dayKey == todayKey)
    local fUsed = sameDay and (leg.fenceUsed or 0) or 0
    local fMax  = (leg.fenceMax and leg.fenceMax > 0) and leg.fenceMax or 50
    local lUsed = sameDay and (leg.launderUsed or 0) or 0
    local lMax  = (leg.launderMax and leg.launderMax > 0) and leg.launderMax or 50
    local doneToday = (type(leg.doneDay) == "number" and leg.doneDay >= todayKey)
    local startedToday = sameDay and (fUsed > 0 or lUsed > 0) and not doneToday

    if doneToday then
        local dayStr = todayStr or DT.ResetTime.FormatDayKey(todayKey)
        cell.text = line.maxed and dayStr or string.format("L%d %s", line.rank or 0, dayStr)
        cell.bg = RowBuilder.COLORS.DONE
        cell.isDoneToday = true
    elseif line.maxed then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
    elseif startedToday then
        cell.text = string.format("L%d %d/%d", line.rank or 0, fUsed + lUsed, fMax + lMax)
        cell.bg = RowBuilder.COLORS.STARTED_NOW
    else
        cell.text = string.format("Lv %d", line.rank or 0)
        cell.bg = RowBuilder.COLORS.LOW_LEVEL
    end

    cell.tooltipFunc = function()
        return string.format("Legerdemain - Lv %d/%d\nFenced today: %d/%d | Laundered today: %d/%d",
            line.rank or 0, line.maxRank or 20, fUsed, fMax, lUsed, lMax)
    end
    return ApplyManualOverrides(cell, charRec, "skill_legerdemain", todayKey)
end

local function EvalSkillWithOptionalDaily(charRec, skillKey, taskKey, rowId, title, todayKey, todayStr)
    local lines = (charRec.skills and charRec.skills.lines) or EMPTY_TABLE
    local line = lines[skillKey]
    local task = taskKey and charRec.tasks and charRec.tasks[taskKey] or nil
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if not line or not line.discovered then
        cell.text = "N/A"
        cell.bg = RowBuilder.COLORS.NA
        cell.fg = TEXT_NA
        cell.tooltipFunc = function() return title .. "\nNot unlocked" end
        return ApplyManualOverrides(cell, charRec, rowId, todayKey)
    end

    local doneToday = task and type(task.doneDay) == "number" and task.doneDay >= todayKey
    local isActive = HasActiveQuestEntry(task)
    local isReady = isActive and IsQuestReadyToTurnIn(task)
    local startedDay = (isActive and type(task.startedDay) == "number") and task.startedDay or nil

    if doneToday then
        local dayStr = todayStr or DT.ResetTime.FormatDayKey(todayKey)
        local activeSuffix = isActive and "+" or ""
        cell.text = line.maxed and string.format("MAX %s%s", dayStr, activeSuffix) or string.format("L%d %s%s", line.rank or 0, dayStr, activeSuffix)
        cell.bg = RowBuilder.COLORS.DONE
        if isActive then
            cell.fg = TEXT_READY
        end
        cell.isDoneToday = true
    elseif startedDay then
        local dayStr = (startedDay == todayKey and todayStr) or DT.ResetTime.FormatDayKey(startedDay)
        if line.maxed then
            cell.text = string.format("MAX %s", dayStr)
        else
            cell.text = string.format("L%d %s", line.rank or 0, dayStr)
        end
        if isReady then
            cell.bg = RowBuilder.COLORS.READY_TURN_IN
            cell.fg = TEXT_NORMAL
            cell.isReadyTurnIn = true
        else
            cell.bg = (startedDay >= todayKey) and RowBuilder.COLORS.STARTED_NOW or RowBuilder.COLORS.STARTED_OLD
        end
    elseif line.maxed then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
    else
        cell.text = string.format("Lv %d", line.rank or 0)
        cell.bg = RowBuilder.COLORS.LOW_LEVEL
    end

    cell.tooltipFunc = function()
        local extra = ""
        if task and task.questName then
            extra = "\nDaily Quest: " .. task.questName
        end
        if not doneToday and startedDay then
            extra = extra .. "\n" .. FormatActiveQuestStatus(startedDay, todayKey, isReady)
        end
        if task and task.doneDay then
            extra = extra .. "\nLast daily done: " .. DT.ResetTime.FormatDayKey(task.doneDay)
        end
        if doneToday and isActive then
            if isReady then
                extra = extra .. "\nActive daily quest ready to turn in!"
            else
                extra = extra .. "\nActive daily quest also in journal!"
            end
        end
        return string.format("%s - Lv %d/%d%s", title, line.rank or 0, line.maxRank or 10, extra)
    end
    return ApplyManualOverrides(cell, charRec, rowId, todayKey)
end

--------------------------------------------------------------------------------
-- Account-Level Evaluators (Daily Login & Mail Expiration)
--------------------------------------------------------------------------------

local function IsFiniteNumber(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function GetEffectiveMailExpiry(acctRec)
    if type(acctRec) ~= "table" then return nil, false, nil, false end
    local realExp = IsFiniteNumber(acctRec.mailEarliestExpiresAt) and acctRec.mailEarliestExpiresAt or nil
    local infExp = IsFiniteNumber(acctRec.mailInferredExpiresAt) and acctRec.mailInferredExpiresAt or nil
    local subDay = (acctRec.mailSubDayAtScan == true)

    if realExp and infExp then
        if infExp < realExp then
            return infExp, true, acctRec.mailInferredFromChar, false
        end
        return realExp, false, acctRec.mailEarliestSubject, subDay
    elseif realExp then
        return realExp, false, acctRec.mailEarliestSubject, subDay
    elseif infExp then
        return infExp, true, acctRec.mailInferredFromChar, false
    end
    return nil, false, nil, false
end

-- Shared mail-expiry formatter so grid cells and top alert bar always agree on text and severity.
-- Returns: label (string), level ("crit" | "warn" | "ok")
local function FormatMailExpiry(daysLeft, isInferred, isSubDayAtScan, critDays, warnDays)
    if not IsFiniteNumber(daysLeft) then
        return "", "ok"
    end
    local prefix = isInferred and "~" or ""
    if daysLeft <= 0 then
        return prefix .. "EXP!", "crit"
    end
    if daysLeft < 1 or isSubDayAtScan then
        return prefix .. "<1d", "crit"
    end
    local displayDays = math.ceil(daysLeft)
    local label = string.format("%s%dd", prefix, displayDays)
    if displayDays <= critDays then
        return label, "crit"
    elseif displayDays <= warnDays then
        return label, "warn"
    end
    return label, "ok"
end

local function FormatFullDayKey(dayKey)
    if type(dayKey) ~= "number" or dayKey < 10000101 then
        return DT.ResetTime.FormatDayKey(dayKey)
    end
    local year = math.floor(dayKey / 10000)
    local month = math.floor((dayKey % 10000) / 100)
    local day = dayKey % 100
    return string.format("%04d-%02d-%02d", year, month, day)
end

local function IsAccountTalesOfTributeUnlocked(acctRec)
    if type(acctRec) ~= "table" then return false end
    if acctRec.talesOfTributeUnlocked then return true end
    if type(acctRec.characters) == "table" then
        for _, otherChar in pairs(acctRec.characters) do
            if type(otherChar) == "table" and otherChar.unlocks and otherChar.unlocks.talesOfTribute then
                return true
            end
        end
    end
    return false
end

local function EvalAccountLogin(acctRec, todayKey, todayStr)
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }
    if not acctRec or type(acctRec.lastLoginDay) ~= "number" then
        cell.text = "Never"
        cell.fg = TEXT_DIM
        cell.tooltip = "Account Daily Login\nNo login recorded yet."
        return cell
    end

    local lastLoginDay = acctRec.lastLoginDay
    cell.text = (lastLoginDay == todayKey and todayStr) or DT.ResetTime.FormatDayKey(lastLoginDay)

    local isToday = (lastLoginDay >= todayKey)
    if isToday then
        cell.bg = RowBuilder.COLORS.DONE
        cell.isDoneToday = true
    end
    cell.tooltipFunc = function()
        local acctLabel = acctRec.displayName or acctRec.account or ""
        local srvLabel = acctRec.server or ""
        local fullDate = FormatFullDayKey(lastLoginDay)
        if isToday then
            return string.format("%s (%s)\nLast logged in on %s (today).", acctLabel, srvLabel, fullDate)
        end
        return string.format("%s (%s)\nLast logged in on %s.", acctLabel, srvLabel, fullDate)
    end
    return cell
end

local function EvalAccountMail(acctRec, now, warnDays, critDays)
    if not warnDays or not critDays then
        local settings = DT.DataStore.GetSettings() or EMPTY_TABLE
        warnDays = warnDays or settings.mailWarnDays or 7
        critDays = critDays or settings.mailCriticalDays or 3
    end
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if not acctRec then
        cell.text = "?"
        cell.fg = TEXT_DIM
        return cell
    end

    local expTs, isInferred, detail, isSubDayAtScan = GetEffectiveMailExpiry(acctRec)
    if not expTs then
        local unread = acctRec.mailUnreadCount or 0
        if unread > 0 then
            cell.text = string.format("Mail(%d)", unread)
            cell.bg = RowBuilder.COLORS.MAIL_WARN
            cell.tooltipFunc = function()
                local acctLabel = acctRec.displayName or acctRec.account or ""
                local srvLabel = acctRec.server or ""
                return string.format("%s (%s)\n%d unread mail(s) detected.\nOpen your mailbox to scan expiration dates.",
                    acctLabel, srvLabel, unread)
            end
        elseif acctRec.mailLastScanTime ~= nil or acctRec.mailCount == 0 then
            cell.text = "Clean"
            cell.bg = RowBuilder.COLORS.DONE
            cell.tooltipFunc = function()
                local acctLabel = acctRec.displayName or acctRec.account or ""
                local srvLabel = acctRec.server or ""
                return string.format("%s (%s)\nNo expiring mail in inbox.", acctLabel, srvLabel)
            end
        else
            cell.text = "Unchecked"
            cell.fg = TEXT_DIM
            cell.tooltipFunc = function()
                local acctLabel = acctRec.displayName or acctRec.account or ""
                local srvLabel = acctRec.server or ""
                return string.format("%s (%s)\nOpen your mailbox once to scan mail expiration.", acctLabel, srvLabel)
            end
        end
        return cell
    end

    local daysLeft = DT.ResetTime.GetDaysRemaining(expTs, now)
    local label, level = FormatMailExpiry(daysLeft, isInferred, isSubDayAtScan, critDays, warnDays)
    cell.text = label
    if level == "crit" then
        cell.bg = RowBuilder.COLORS.MAIL_CRIT
    elseif level == "warn" then
        cell.bg = RowBuilder.COLORS.MAIL_WARN
    else
        cell.bg = RowBuilder.COLORS.DONE
    end

    cell.tooltipFunc = function()
        local acctLabel = acctRec.displayName or acctRec.account or ""
        local srvLabel = acctRec.server or ""
        if isInferred then
            if daysLeft <= 0 then
                return string.format("%s (%s)\nInferred hireling mail from %s - EXPIRED (check mailbox immediately!).",
                    acctLabel, srvLabel, detail or "alt")
            end
            return string.format("%s (%s)\nInferred hireling mail from %s (~%.1f days until expiry)\nOpen mailbox to verify & clear.",
                acctLabel, srvLabel, detail or "alt", daysLeft)
        elseif daysLeft <= 0 then
            return string.format("%s (%s)\n%d mail(s) in inbox - earliest mail EXPIRED (check mailbox immediately!)\nSubject: %s",
                acctLabel, srvLabel, acctRec.mailCount or 1, detail or "")
        elseif isSubDayAtScan then
            return string.format("%s (%s)\n%d mail(s) in inbox - earliest expires in <1 day!\nSubject: %s",
                acctLabel, srvLabel, acctRec.mailCount or 1, detail or "")
        end
        return string.format("%s (%s)\n%d mail(s) in inbox - earliest expires in %.1f days\nSubject: %s",
            acctLabel, srvLabel, acctRec.mailCount or 1, daysLeft, detail or "")
    end
    return cell
end

local function EvalDragonguardChest(charRec, acctRec, todayKey, server, todayStr, secsUntilReset)
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }
    local reqLine = 'Requires the "Dragonguard Operative" achievement on this character (complete 30 Dragonguard quests in Southern Elsweyr / Tideholm).'
    local u = (charRec and charRec.unlocks) or EMPTY_TABLE
    local unlocked = (u.dragonguardChest == true)

    if not unlocked then
        cell.text = "N/A"
        cell.bg = RowBuilder.COLORS.NA
        cell.fg = TEXT_NA
        cell.isUnavailable = true
        cell.tooltipFunc = function()
            local prog = u.dragonguardChestProgress
            local req = u.dragonguardChestRequired
            local progressLine = (type(prog) == "number" and type(req) == "number" and req > 0)
                and string.format("Current progress: %d / %d", prog, req)
                or "Log in on this character to check achievement progress."
            return string.format("Dragonguard Sanctum Supply Chest\n%s\n%s", reqLine, progressLine)
        end
        return ApplyManualOverrides(cell, charRec, "dragonguard_chest", todayKey)
    end

    local doneDay = (acctRec and type(acctRec.dragonguardChestDoneDay) == "number") and acctRec.dragonguardChestDoneDay or nil
    local lootedBy = acctRec and acctRec.dragonguardChestLootedBy or nil

    if doneDay and doneDay >= todayKey then
        local dayText = (doneDay == todayKey and todayStr) or DT.ResetTime.FormatDayKey(doneDay)
        cell.text = dayText
        cell.bg = RowBuilder.COLORS.DONE
        cell.isDoneToday = true
        cell.tooltipFunc = function()
            local secs = secsUntilReset or DT.ResetTime.GetSecondsUntilNextReset(server)
            return string.format("Dragonguard Sanctum Supply Chest\nLooted today (%s, account-wide)%s\nResets in %s",
                dayText, lootedBy and (" by " .. lootedBy) or "", DT.ResetTime.FormatDetailedCountdown(secs))
        end
    else
        cell.text = "AVAIL"
        cell.bg = RowBuilder.COLORS.NEUTRAL
        cell.fg = TEXT_READY
        cell.tooltipFunc = function()
            local lastStr = doneDay and string.format("\nLast looted: %s%s", DT.ResetTime.FormatDayKey(doneDay), lootedBy and (" by " .. lootedBy) or "") or ""
            return string.format("Dragonguard Sanctum Supply Chest\nAvailable once per day (account-wide) in Dragonguard Sanctum (Tideholm)!%s", lastStr)
        end
    end

    return ApplyManualOverrides(cell, charRec, "dragonguard_chest", todayKey)
end

--------------------------------------------------------------------------------
-- Crafting Leveled (BCWJAEP), Trait Research, Research Scrolls, Companions,
-- and Account Companion Buffs
--------------------------------------------------------------------------------

local function EvalCraftingLeveled(charRec, todayKey, hasJewelry)
    local cl = charRec.craftingLeveled or EMPTY_TABLE
    local jewelryAllowed = (hasJewelry ~= false)
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if next(cl) == nil then
        cell.text = ""
        cell.fg = TEXT_DIM
        cell.tooltip = "Crafting Leveled (BCWJAEP)\nLog in on this character to snapshot crafting levels."
        return ApplyManualOverrides(cell, charRec, "craft_leveled", todayKey)
    end

    local allFullyLeveled = true
    for _, spec in ipairs(CRAFT_SEGMENTS_ORDER) do
        if spec.key ~= "jewelry" or jewelryAllowed then
            local info = cl[spec.key] or EMPTY_TABLE
            local rank = info.rank or 0
            local passive = info.passive or 0
            local maxPassive = info.maxPassive or 10
            local skillMaxed = (info.skillMaxed == true) or (rank >= 50)
            local fullyLeveled = (info.fullyLeveled == true) or (skillMaxed and passive >= maxPassive)
            if not fullyLeveled then
                allFullyLeveled = false
                break
            end
        end
    end

    if allFullyLeveled then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
    else
        local segments = {}
        for _, spec in ipairs(CRAFT_SEGMENTS_ORDER) do
            local info = cl[spec.key] or EMPTY_TABLE
            local rank = info.rank or 0
            local passive = info.passive or 0
            local maxPassive = info.maxPassive or 10
            local skillMaxed = (info.skillMaxed == true) or (rank >= 50)
            local fullyLeveled = (info.fullyLeveled == true) or (skillMaxed and passive >= maxPassive)
            if spec.key == "jewelry" and not jewelryAllowed then
                table.insert(segments, { text = "", bg = RowBuilder.COLORS.NA, fg = TEXT_DIM })
            elseif fullyLeveled then
                table.insert(segments, { text = "", bg = RowBuilder.COLORS.MAX, fg = TEXT_NORMAL })
            elseif skillMaxed then
                table.insert(segments, { text = spec.letter:lower(), bg = RowBuilder.COLORS.STARTED_NOW, fg = TEXT_NORMAL })
            else
                table.insert(segments, { text = spec.letter, bg = RowBuilder.COLORS.LOW_LEVEL, fg = TEXT_NORMAL })
            end
        end
        cell.segments = segments
    end

    cell.tooltipFunc = function()
        local tipLines = { "Crafting Leveled (BCWJAEP):" }
        for _, spec in ipairs(CRAFT_SEGMENTS_ORDER) do
            local info = cl[spec.key] or EMPTY_TABLE
            local rank = info.rank or 0
            local passive = info.passive or 0
            local maxPassive = info.maxPassive or 10
            local skillMaxed = (info.skillMaxed == true) or (rank >= 50)
            local fullyLeveled = (info.fullyLeveled == true) or (skillMaxed and passive >= maxPassive)
            if spec.key == "jewelry" and not jewelryAllowed then
                table.insert(tipLines, string.format("  |c888888J|r: Lv %d/50 (Locked - requires Summerset / ESO+)", rank))
            elseif fullyLeveled then
                table.insert(tipLines, string.format("  |c66EEFF%s|r: Lv %d/50 (Passive %d/%d - MAX)", spec.letter, rank, passive, maxPassive))
            elseif skillMaxed then
                table.insert(tipLines, string.format("  |cFFDD66%s|r: Lv %d/50 (Passive %d/%d - needs passive)", spec.letter:lower(), rank, passive, maxPassive))
            else
                table.insert(tipLines, string.format("  |cEE88EE%s|r: Lv %d/50 (Passive %d/%d)", spec.letter, rank, passive, maxPassive))
            end
        end
        return table.concat(tipLines, "\n")
    end
    return ApplyManualOverrides(cell, charRec, "craft_leveled", todayKey)
end

local function ComputeCraftTraitSummary(c, now, collectActive, optionalTraits)
    optionalTraits = (type(optionalTraits) == "table") and optionalTraits or EMPTY_TABLE
    local stillActive = collectActive and {} or nil
    local latestFinish = nil
    local completedSinceSnap = 0
    local completedRequiredSinceSnap = 0
    local activeTraits = type(c.activeFinishTraits) == "table" and c.activeFinishTraits or nil

    for idx, finTs in ipairs(c.activeFinishes or EMPTY_TABLE) do
        if type(finTs) == "number" then
            if finTs > now then
                if stillActive then
                    table.insert(stillActive, finTs)
                    if not latestFinish or finTs > latestFinish then
                        latestFinish = finTs
                    end
                end
            else
                completedSinceSnap = completedSinceSnap + 1
                if activeTraits then
                    local tKey = activeTraits[idx]
                    if not (type(tKey) == "string" and tKey ~= "" and optionalTraits[tKey] == true) then
                        completedRequiredSinceSnap = completedRequiredSinceSnap + 1
                    end
                end
            end
        end
    end
    if stillActive and #stillActive > 1 then
        table.sort(stillActive)
    end

    local unstarted = c.unstarted or 0
    local totalMissingSnap = c.totalMissing or 0
    local craftMissingNow = math.max(0, totalMissingSnap - completedSinceSnap)
    local reqUnstarted
    local craftReqMissingNow

    if type(c.missingByTrait) == "table" and type(c.unstartedByTrait) == "table" then
        local optMissingSnap = 0
        local optUnstarted = 0
        for traitKey, isOpt in pairs(optionalTraits) do
            if isOpt == true then
                optMissingSnap = optMissingSnap + (tonumber(c.missingByTrait[traitKey]) or 0)
                optUnstarted = optUnstarted + (tonumber(c.unstartedByTrait[traitKey]) or 0)
            end
        end
        local reqMissingSnap = math.max(0, totalMissingSnap - optMissingSnap)
        reqUnstarted = math.max(0, unstarted - optUnstarted)
        if activeTraits then
            craftReqMissingNow = math.min(craftMissingNow, math.max(0, reqMissingSnap - completedRequiredSinceSnap))
        else
            local activeOptMax = math.max(0, optMissingSnap - optUnstarted)
            local minReqCompleted = math.max(0, completedSinceSnap - activeOptMax)
            craftReqMissingNow = math.min(craftMissingNow, math.max(0, reqMissingSnap - minReqCompleted))
        end
    else
        -- Graceful fallback for pre-update snapshots (only nirnhoned counts were recorded)
        if optionalTraits.nirnhoned == true then
            local unstartedNonNirn = c.unstartedNonNirnhoned or 0
            local nonNirnMissingSnap = c.nonNirnhonedMissing or 0
            local nirnMissingSnap = math.max(0, totalMissingSnap - nonNirnMissingSnap)
            local unstartedNirn = math.max(0, unstarted - unstartedNonNirn)
            local activeNirnMax = math.max(0, nirnMissingSnap - unstartedNirn)
            local minNonNirnCompleted = math.max(0, completedSinceSnap - activeNirnMax)
            reqUnstarted = unstartedNonNirn
            craftReqMissingNow = math.min(craftMissingNow, math.max(0, nonNirnMissingSnap - minNonNirnCompleted))
        else
            reqUnstarted = unstarted
            craftReqMissingNow = craftMissingNow
        end
    end

    return craftMissingNow, craftReqMissingNow, unstarted, reqUnstarted, stillActive, latestFinish
end

local function FormatOptionalTraitsSummary(charRec, optionalTraits, isFirstPrimaryOrAlt)
    local list = (DT.DataStore and DT.DataStore.RESEARCH_OPTIONAL_TRAITS) or EMPTY_TABLE
    local names = {}
    for _, spec in ipairs(list) do
        if optionalTraits and optionalTraits[spec.key] == true then
            table.insert(names, spec.shortLabel or spec.label)
        end
    end
    local hasCustom = DT.DataStore and DT.DataStore.HasCustomResearchOptionalTraits
        and DT.DataStore.HasCustomResearchOptionalTraits(charRec) == true
    local sourceTag = hasCustom and " (custom)"
        or (isFirstPrimaryOrAlt and " (col 1 default)" or " (default)")
    if #names == 0 then
        return "Optional traits: None (all required)" .. sourceTag
    end
    return "Optional traits: " .. table.concat(names, ", ") .. sourceTag
end

local function BuildTraitResearchTooltip(charRec, tr, now, jewelryAllowed, allAccessibleMaxed, onlyOptional, optionalTraits, isFirstPrimaryOrAlt)
    local tipLines = { "Trait Research:" }
    local needsRescanForJewelry = false
    local hasJewelryOptional = optionalTraits and (
        optionalTraits.triune or optionalTraits.swift or optionalTraits.protective
        or optionalTraits.bloodthirsty or optionalTraits.harmony or optionalTraits.infused
    )

    for _, spec in ipairs(RESEARCH_STATION_ORDER) do
        local c = tr.crafts[spec.key]
        if spec.key == "jewelry" and not jewelryAllowed then
            table.insert(tipLines, "  Jewelry: |c888888Locked (requires Summerset / ESO+)|r")
        elseif type(c) == "table" then
            if spec.key == "jewelry" and hasJewelryOptional and type(c.missingByTrait) ~= "table" then
                needsRescanForJewelry = true
            end
            local maxSlots = c.maxSlots or 1
            local craftMissingNow, craftReqMissingNow, unstarted, reqUnstarted, stillActive =
                ComputeCraftTraitSummary(c, now, true, optionalTraits)
            local optMissingNow = math.max(0, craftMissingNow - craftReqMissingNow)
            local optUnstarted = math.max(0, unstarted - reqUnstarted)

            if craftMissingNow == 0 then
                table.insert(tipLines, string.format("  %s: |c66EEFFMAX|r", spec.label))
            elseif craftReqMissingNow == 0 then
                if #stillActive > 0 then
                    table.insert(tipLines, string.format("  %s: |c76A5AFENOUGH (%d/%d active, %d optional remaining, next %s)|r",
                        spec.label, #stillActive, maxSlots, optMissingNow, DT.ResetTime.FormatDateTime(stillActive[1])))
                else
                    table.insert(tipLines, string.format("  %s: |c76A5AFENOUGH (%d optional remaining)|r",
                        spec.label, optMissingNow))
                end
            elseif reqUnstarted > 0 and #stillActive < maxSlots then
                if optMissingNow > 0 then
                    table.insert(tipLines, string.format("  %s: |cFFDD44OPEN SLOT (%d/%d active, %d req / %d opt remaining)|r",
                        spec.label, #stillActive, maxSlots, reqUnstarted, optMissingNow))
                else
                    table.insert(tipLines, string.format("  %s: |cFFDD44OPEN SLOT (%d/%d active, %d remaining)|r",
                        spec.label, #stillActive, maxSlots, reqUnstarted))
                end
            elseif reqUnstarted > 0 then
                local nextFin = stillActive[1]
                local optSuffix = (optUnstarted > 0) and string.format(", %d opt", optUnstarted) or ""
                table.insert(tipLines, string.format("  %s: %d/%d active, next slot %s (%d req%s unstarted)",
                    spec.label, #stillActive, maxSlots, DT.ResetTime.FormatDateTime(nextFin), reqUnstarted, optSuffix))
            else
                local lastFin = stillActive[#stillActive]
                local optSuffix = (optMissingNow > 0) and string.format(" |c76A5AF(+%d opt)|r", optMissingNow) or ""
                table.insert(tipLines, string.format("  %s: Finishing last required trait(s) (%s)%s",
                    spec.label, DT.ResetTime.FormatDateTime(lastFin), optSuffix))
            end
        end
    end
    if allAccessibleMaxed then
        table.insert(tipLines, "All accessible traits are researched!")
    elseif onlyOptional then
        table.insert(tipLines, "|c76A5AFENOUGH: All required traits done (only optional traits remain).|r")
    end
    table.insert(tipLines, "|cAAAAAA" .. FormatOptionalTraitsSummary(charRec, optionalTraits, isFirstPrimaryOrAlt) .. "|r")
    if needsRescanForJewelry then
        table.insert(tipLines, "|cAAAAAALog in on this character once to refresh per-trait Jewelry counts.|r")
    end
    table.insert(tipLines, (DT.IsGamepadMode and DT.IsGamepadMode())
        and "|cAAAAAA(Use Actions to configure optional research traits)|r"
        or "|cAAAAAA(Right-click to configure optional research traits)|r")
    return table.concat(tipLines, "\n")
end

local function EvalTraitResearch(charRec, todayKey, now, hasJewelry, isFirstPrimaryOrAlt)
    local tr = charRec.traitResearch
    local jewelryAllowed = (hasJewelry ~= false)
    local optionalTraits = (DT.DataStore and DT.DataStore.GetEffectiveOptionalResearchTraits)
        and DT.DataStore.GetEffectiveOptionalResearchTraits(charRec, isFirstPrimaryOrAlt)
        or EMPTY_TABLE
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if not tr or type(tr.crafts) ~= "table" or next(tr.crafts) == nil then
        cell.text = ""
        cell.fg = TEXT_DIM
        cell.tooltip = "Trait Research\nLog in on this character to snapshot research timers."
        return ApplyManualOverrides(cell, charRec, "trait_research", todayKey)
    end

    if tr.allMaxed or (tr.totalMissing or 0) == 0 then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
        cell.tooltip = "Trait Research\nAll Blacksmithing, Clothing, Woodworking, and Jewelry traits researched!"
        return ApplyManualOverrides(cell, charRec, "trait_research", todayKey)
    end

    local hasRequiredOpenSlot = false
    local segments = {}
    local earliestRequiredSlotOpen = nil
    local earliestOptionalActiveFinish = nil
    local latestRequiredFinish = nil
    local totalMissingNow = 0
    local totalReqMissingNow = 0

    for _, spec in ipairs(RESEARCH_STATION_ORDER) do
        local c = tr.crafts[spec.key]
        if spec.key == "jewelry" and not jewelryAllowed then
            table.insert(segments, { text = "", bg = RowBuilder.COLORS.NA, fg = TEXT_DIM })
        elseif type(c) == "table" then
            local maxSlots = c.maxSlots or 1
            local craftMissingNow, craftReqMissingNow, unstarted, reqUnstarted, stillActive, craftLatest =
                ComputeCraftTraitSummary(c, now, true, optionalTraits)

            totalMissingNow = totalMissingNow + craftMissingNow
            totalReqMissingNow = totalReqMissingNow + craftReqMissingNow

            if craftMissingNow == 0 then
                table.insert(segments, { text = "", bg = RowBuilder.COLORS.MAX, fg = TEXT_NORMAL })
            elseif craftReqMissingNow == 0 then
                -- Only optional traits remain on this craft: slate-blue blank (no nagging open-slot letter)
                if stillActive[1] and (not earliestOptionalActiveFinish or stillActive[1] < earliestOptionalActiveFinish) then
                    earliestOptionalActiveFinish = stillActive[1]
                end
                table.insert(segments, { text = "", bg = RowBuilder.COLORS.ENOUGH, fg = TEXT_NORMAL })
            elseif reqUnstarted > 0 and #stillActive < maxSlots then
                hasRequiredOpenSlot = true
                table.insert(segments, { text = spec.short, bg = RowBuilder.COLORS.STARTED_NOW, fg = TEXT_NORMAL })
            else
                -- Required traits remain and all slots on this craft are full (or last required traits finishing)
                if reqUnstarted > 0 and stillActive[1] then
                    if not earliestRequiredSlotOpen or stillActive[1] < earliestRequiredSlotOpen then
                        earliestRequiredSlotOpen = stillActive[1]
                    end
                elseif craftLatest then
                    if not latestRequiredFinish or craftLatest > latestRequiredFinish then
                        latestRequiredFinish = craftLatest
                    end
                end
                table.insert(segments, { text = "", bg = RowBuilder.COLORS.DONE, fg = TEXT_NORMAL })
            end
        else
            table.insert(segments, { text = "", bg = RowBuilder.COLORS.NA, fg = TEXT_DIM })
        end
    end

    if totalMissingNow == 0 then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
        cell.tooltipFunc = function()
            return BuildTraitResearchTooltip(charRec, tr, now, jewelryAllowed, true, false, optionalTraits, isFirstPrimaryOrAlt)
        end
        return ApplyManualOverrides(cell, charRec, "trait_research", todayKey)
    end

    local onlyOptional = (totalReqMissingNow == 0)

    if hasRequiredOpenSlot then
        cell.segments = segments
        cell.bg = RowBuilder.COLORS.NEUTRAL
        cell.text = ""
    elseif not onlyOptional then
        if earliestRequiredSlotOpen then
            cell.text = DT.ResetTime.FormatCompactDateTime(earliestRequiredSlotOpen)
            cell.bg = RowBuilder.COLORS.DONE
            cell.isDoneToday = true
        elseif latestRequiredFinish then
            cell.text = DT.ResetTime.FormatCompactDateTime(latestRequiredFinish)
            cell.bg = RowBuilder.COLORS.DONE
            cell.isDoneToday = true
        else
            cell.text = "READY"
            cell.bg = RowBuilder.COLORS.NEUTRAL
            cell.fg = TEXT_READY
        end
    else
        -- Only optional traits remain: show active optional timer or ENOUGH on slate-blue,
        -- suppressed from DO THIS / TO DO via isDoneToday = true.
        if earliestOptionalActiveFinish then
            cell.text = DT.ResetTime.FormatCompactDateTime(earliestOptionalActiveFinish)
        else
            cell.text = "ENOUGH"
        end
        cell.bg = RowBuilder.COLORS.ENOUGH
        cell.fg = TEXT_NORMAL
        cell.isDoneToday = true
    end

    cell.tooltipFunc = function()
        return BuildTraitResearchTooltip(charRec, tr, now, jewelryAllowed, false, onlyOptional, optionalTraits, isFirstPrimaryOrAlt)
    end
    return ApplyManualOverrides(cell, charRec, "trait_research", todayKey)
end

local function EvalResearchScroll(charRec, todayKey, now, hasJewelry, isFirstPrimaryOrAlt)
    local tr = charRec.traitResearch or EMPTY_TABLE
    local rs = charRec.researchScroll or EMPTY_TABLE
    local jewelryAllowed = (hasJewelry ~= false)
    local optionalTraits = (DT.DataStore and DT.DataStore.GetEffectiveOptionalResearchTraits)
        and DT.DataStore.GetEffectiveOptionalResearchTraits(charRec, isFirstPrimaryOrAlt)
        or EMPTY_TABLE
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    local hasSnapshot = (type(tr.crafts) == "table" and next(tr.crafts) ~= nil)
    local accMissing = 0
    local accReqMissing = 0
    if hasSnapshot then
        for _, spec in ipairs(RESEARCH_STATION_ORDER) do
            if spec.key ~= "jewelry" or jewelryAllowed then
                local c = tr.crafts[spec.key]
                if type(c) == "table" then
                    local craftMissingNow, craftReqMissingNow = ComputeCraftTraitSummary(c, now, false, optionalTraits)
                    accMissing = accMissing + craftMissingNow
                    accReqMissing = accReqMissing + craftReqMissingNow
                end
            end
        end
    end

    if tr.allMaxed or (hasSnapshot and accMissing == 0) then
        cell.text = "MAX"
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
        cell.tooltip = "Trait Research Scroll\nAll accessible traits researched (no scrolls needed)."
        return ApplyManualOverrides(cell, charRec, "research_scroll", todayKey)
    end

    local onlyOptional = hasSnapshot and (accMissing > 0) and (accReqMissing == 0)
    local readyAt = (type(rs.allReadyAt) == "number") and rs.allReadyAt or (rs.readyAt or 0)
    if rs.byCraft then
        for _, spec in ipairs(RESEARCH_STATION_ORDER) do
            if spec.key ~= "jewelry" or jewelryAllowed then
                local ts = rs.byCraft[spec.key]
                if type(ts) == "number" and ts > now and ts > readyAt then
                    readyAt = ts
                end
            end
        end
    end

    if readyAt > now then
        cell.text = DT.ResetTime.FormatCompactDateTime(readyAt)
        cell.bg = onlyOptional and RowBuilder.COLORS.ENOUGH or RowBuilder.COLORS.DONE
        cell.isDoneToday = true
    elseif onlyOptional then
        cell.text = "ENOUGH"
        cell.bg = RowBuilder.COLORS.ENOUGH
        cell.fg = TEXT_NORMAL
        cell.isDoneToday = true
    else
        cell.text = "READY"
        cell.bg = RowBuilder.COLORS.NEUTRAL
        cell.fg = TEXT_READY
    end

    cell.tooltipFunc = function()
        local tipLines = { "Trait Research Scroll (20h Cooldown)" }
        if readyAt > now then
            table.insert(tipLines, string.format("Next scroll ready: %s (%s)",
                DT.ResetTime.FormatDateTime(readyAt), DT.ResetTime.FormatDetailedCountdown(readyAt - now)))
        elseif onlyOptional then
            table.insert(tipLines, "|c76A5AFENOUGH: All required traits done (only optional traits remain).|r")
        else
            table.insert(tipLines, "Ready to use a Research Scroll now.")
        end
        if rs.byCraft then
            for _, spec in ipairs(RESEARCH_STATION_ORDER) do
                if spec.key ~= "jewelry" or jewelryAllowed then
                    local ts = rs.byCraft[spec.key]
                    if type(ts) == "number" and ts > now then
                        table.insert(tipLines, string.format("  %s: ready %s (%s)",
                            spec.label, DT.ResetTime.FormatDateTime(ts), DT.ResetTime.FormatDetailedCountdown(ts - now)))
                    end
                end
            end
        end
        if not jewelryAllowed then
            table.insert(tipLines, "  Jewelry: |c888888Locked (requires Summerset / ESO+)|r")
        end
        if onlyOptional and readyAt > now then
            table.insert(tipLines, "|c76A5AFAll required traits done (only optional traits remain).|r")
        end
        table.insert(tipLines, (DT.IsGamepadMode and DT.IsGamepadMode())
            and "|cAAAAAA(Auto-reads scrolls in bag/bank; use Actions to record manual scroll use)|r"
            or "|cAAAAAA(Auto-reads scrolls in bag/bank; right-click to record manual scroll use)|r")
        return table.concat(tipLines, "\n")
    end
    return ApplyManualOverrides(cell, charRec, "research_scroll", todayKey)
end

local function EvalCompanions(charRec, todayKey)
    local catalog = (DT.Trackers and DT.Trackers.COMPANION_CATALOG) or EMPTY_TABLE
    local comps = charRec.companions or EMPTY_TABLE
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }

    if next(comps) == nil then
        cell.text = ""
        cell.fg = TEXT_DIM
        cell.tooltip = "Companions (Summonable)\nLog in on this character to snapshot summonable companions."
        return ApplyManualOverrides(cell, charRec, "companions", todayKey)
    end

    local unlockedCount = 0
    for _, comp in ipairs(catalog) do
        if comps[comp.key] == true then
            unlockedCount = unlockedCount + 1
        end
    end

    if unlockedCount >= #catalog and #catalog > 0 then
        cell.text = string.format("ALL (%d)", unlockedCount)
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
    else
        local segments = {}
        for _, comp in ipairs(catalog) do
            if comps[comp.key] == true then
                table.insert(segments, { text = comp.letter, bg = RowBuilder.COLORS.DONE, fg = TEXT_NORMAL })
            else
                table.insert(segments, { text = "", bg = RowBuilder.COLORS.NA, fg = TEXT_DIM })
            end
        end
        cell.segments = segments
    end

    cell.tooltipFunc = function()
        local tipLines = { "Summonable Companions:" }
        for _, comp in ipairs(catalog) do
            if comps[comp.key] == true then
                table.insert(tipLines, string.format("  |c88FF88%s|r (%s) - Summonable", comp.name, comp.letter))
            else
                table.insert(tipLines, string.format("  |cAAAAAA%s|r (%s) - Not unlocked on this character", comp.name, comp.letter))
            end
        end
        return table.concat(tipLines, "\n")
    end
    return ApplyManualOverrides(cell, charRec, "companions", todayKey)
end

local function EvalAccountCompanionBuffs(acctRec)
    local catalog = (DT.Trackers and DT.Trackers.COMPANION_CATALOG) or EMPTY_TABLE
    local cell = { text = "", bg = RowBuilder.COLORS.NEUTRAL, fg = TEXT_NORMAL }
    if not acctRec then return cell end

    local buffs = acctRec.companionBuffs or EMPTY_TABLE
    if next(buffs) == nil then
        cell.text = ""
        cell.fg = TEXT_DIM
        cell.tooltipFunc = function()
            local acctLabel = acctRec.displayName or acctRec.account or ""
            local srvLabel = acctRec.server or ""
            return string.format("%s (%s) - Companion Keepsake Buffs\nLog in to snapshot permanent passive buffs.", acctLabel, srvLabel)
        end
        return cell
    end

    local unlockedCount = 0
    for _, comp in ipairs(catalog) do
        if buffs[comp.key] == true then
            unlockedCount = unlockedCount + 1
        end
    end

    if unlockedCount >= #catalog and #catalog > 0 then
        cell.text = string.format("ALL (%d)", unlockedCount)
        cell.bg = RowBuilder.COLORS.MAX
        cell.isMaxed = true
    else
        local segments = {}
        for _, comp in ipairs(catalog) do
            if buffs[comp.key] == true then
                table.insert(segments, { text = comp.letter, bg = RowBuilder.COLORS.MAX, fg = TEXT_NORMAL })
            else
                table.insert(segments, { text = "", bg = RowBuilder.COLORS.NA, fg = TEXT_DIM })
            end
        end
        cell.segments = segments
    end

    cell.tooltipFunc = function()
        local acctLabel = acctRec.displayName or acctRec.account or ""
        local srvLabel = acctRec.server or ""
        local tipLines = { string.format("%s (%s) - Permanent Companion Buffs (No Summon Needed):", acctLabel, srvLabel) }
        for _, comp in ipairs(catalog) do
            if buffs[comp.key] == true then
                table.insert(tipLines, string.format("  |c66EEFF%s|r (%s): %s - Unlocked", comp.name, comp.letter, comp.perk))
            else
                table.insert(tipLines, string.format("  |cAAAAAA%s|r (%s): %s - Locked", comp.name, comp.letter, comp.perk))
            end
        end
        return table.concat(tipLines, "\n")
    end
    return cell
end

Internal.ApplyManualOverrides = ApplyManualOverrides
Internal.HasActiveQuestEntry = HasActiveQuestEntry
Internal.IsQuestReadyToTurnIn = IsQuestReadyToTurnIn
Internal.FormatActiveQuestStatus = FormatActiveQuestStatus
Internal.MakeNoticeRow = MakeNoticeRow
Internal.GetEffectiveMailExpiry = GetEffectiveMailExpiry
Internal.FormatMailExpiry = FormatMailExpiry
Internal.FormatFullDayKey = FormatFullDayKey
Internal.IsAccountTalesOfTributeUnlocked = IsAccountTalesOfTributeUnlocked
Internal.EvalStandardDailyTask = EvalStandardDailyTask
Internal.EvalRiding = EvalRiding
Internal.EvalCrafting = EvalCrafting
Internal.EvalLFG = EvalLFG
Internal.EvalCharacterLevel = EvalCharacterLevel
Internal.EvalClassSkills = EvalClassSkills
Internal.EvalDualSkillLine = EvalDualSkillLine
Internal.EvalLegerdemain = EvalLegerdemain
Internal.EvalSkillWithOptionalDaily = EvalSkillWithOptionalDaily
Internal.EvalAccountLogin = EvalAccountLogin
Internal.EvalAccountMail = EvalAccountMail
Internal.EvalDragonguardChest = EvalDragonguardChest
Internal.EvalCraftingLeveled = EvalCraftingLeveled
Internal.EvalTraitResearch = EvalTraitResearch
Internal.EvalResearchScroll = EvalResearchScroll
Internal.EvalCompanions = EvalCompanions
Internal.EvalAccountCompanionBuffs = EvalAccountCompanionBuffs
