local ME = AllinOne
local TT = ME.TrialTimer
local Shared = TT.share

--------------------------------------------------
-- Config
--------------------------------------------------
local PART_GAP      = 5
local ICON_SCALE    = 1.1
local ICON_TIME     = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_timer32.dds"
local ICON_VITALITY = "EsoUI/Art/Trials/VitalityDepletion.dds"
local ICON_SCORE    = "EsoUI/Art/Trials/trialPoints_normal.dds"
local ICON_DEATHS   = "EsoUI/Art/TargetMarkers/Gamepad/Target_White_Skull.dds"

--------------------------------------------------
-- Text
--------------------------------------------------
function Shared.TextFont(size)
    return string.format("%s|%d|soft-shadow-thick", Shared.SV().trialTimerFont, size)
end

function Shared.SampleFont()
    return string.format("%s|40|soft-shadow-thick", Shared.SV().trialTimerFont)
end

function Shared.TextColor()
    local c = Shared.SV().trialTimerColor
    if type(c) ~= "table" then return 1, 1, 1 end
    return c.r or 1, c.g or 1, c.b or 1
end

local function FormatTime(ms)
    local total = zo_floor(zo_max(0, ms or 0) / 1000)
    local hours = zo_floor(total / 3600)
    local minutes = zo_floor((total % 3600) / 60)
    local seconds = total % 60
    if hours > 0 then
        return string.format("%d:%02d:%02d", hours, minutes, seconds)
    end
    return string.format("%d:%02d", minutes, seconds)
end

local function Part(icon, text, size)
    return zo_iconFormat(icon, size, size) .. " " .. text
end

local function Plural(count, word)
    return count .. " " .. word .. (count == 1 and "" or "s")
end

local function StagesAway(count)
    if count == 1 then return "next" end
    return "in " .. Plural(count, "stage")
end

local function NextBoss(info)
    local stage, cycle = info.stage or 1, info.cycle or 1
    if stage >= Shared.ARCHIVE.stages then
        if cycle >= Shared.ARCHIVE.cycles then return "Arc Boss now: " .. Shared.ARCHIVE.arcBoss end
        return "Cycle Boss now"
    end
    local toCycle = Shared.ARCHIVE.stages - stage
    local toArc = (Shared.ARCHIVE.cycles - cycle) * Shared.ARCHIVE.stages + toCycle
    if cycle >= Shared.ARCHIVE.cycles then
        return "Arc Boss " .. StagesAway(toCycle)
    end
    return "Cycle Boss " .. StagesAway(toCycle) .. "  ·  Arc Boss " .. StagesAway(toArc)
end

local function ArchiveText(info, size)
    local sv = Shared.SV()
    local iconSize = zo_floor(size * ICON_SCALE)
    local parts = {}
    if sv.trialTimerArchiveTime then parts[#parts + 1] = Part(ICON_TIME, FormatTime(info.duration), iconSize) end
    if sv.trialTimerArchiveRevives and info.remaining then parts[#parts + 1] = Part(ICON_VITALITY, tostring(info.remaining), iconSize) end
    if sv.trialTimerDeaths then parts[#parts + 1] = Part(ICON_DEATHS, tostring(info.deaths or 0), iconSize) end
    if sv.trialTimerArchiveScore then parts[#parts + 1] = Part(ICON_SCORE, ZO_CommaDelimitNumber(info.score or 0), iconSize) end
    local lines = {}
    if #parts > 0 then lines[#lines + 1] = table.concat(parts, string.rep(" ", PART_GAP)) end
    if sv.trialTimerProgress then
        local small = zo_floor(iconSize * 0.9)
        lines[#lines + 1] = Part(Shared.ARCHIVE.icons.arc, "Arc " .. (info.arc or 1), small) .. "   "
            .. Part(Shared.ARCHIVE.icons.cycle, "Cycle " .. (info.cycle or 1), small) .. "   "
            .. Part(Shared.ARCHIVE.icons.stage, "Stage " .. (info.stage or 1), small)
        lines[#lines + 1] = NextBoss(info)
    end
    return table.concat(lines, "\n")
end

function Shared.BuildText(info, size)
    if info.archive then return ArchiveText(info, size) end
    local sv = Shared.SV()
    local iconSize = zo_floor(size * ICON_SCALE)
    local parts = {}
    if sv.trialTimerTime then
        parts[#parts + 1] = Part(ICON_TIME, FormatTime(info.duration), iconSize)
    end
    if sv.trialTimerVitality and info.remaining and info.starting then
        parts[#parts + 1] = Part(ICON_VITALITY, info.remaining .. "/" .. info.starting, iconSize)
    end
    if sv.trialTimerTrialDeaths then
        parts[#parts + 1] = Part(ICON_DEATHS, tostring(info.deaths or 0), iconSize)
    end
    local scoreText
    if sv.trialTimerScore then scoreText = ZO_CommaDelimitNumber(info.score or 0) end
    if sv.trialTimerBest and (info.best or 0) > 0 then
        local bestText = "Best " .. ZO_CommaDelimitNumber(info.best)
        scoreText = scoreText and (scoreText .. " (" .. bestText .. ")") or bestText
    end
    if scoreText then parts[#parts + 1] = Part(ICON_SCORE, scoreText, iconSize) end
    return table.concat(parts, string.rep(" ", PART_GAP))
end

function Shared.SampleText()
    return Shared.BuildText(Shared.PreviewInfo(), 40)
end
