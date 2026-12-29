--[[------------------------------------------------------------------------------------------------
Title:          DateTime
Author:         Static_Recharge
Description:    Common date, time, and recurrence calculation utilities.

LS                                                - Parent object containing all functions, tables, variables, constants and other data managers.
├─ .GetDaysInMonth(year, month)                   - Returns the exact number of days in a month, accounting for leap years.
├─ .FormatTimestamp(timestamp, formatString)      - Formats a Unix timestamp into a human-readable date/time string.
└─ .CalculateNextRun(Schedule, fromTimestamp)     - Calculates the next wall-clock Unix timestamp from a recurrence rule table.
------------------------------------------------------------------------------------------------]]--


--[[------------------------------------------------------------------------------------------------
Libraries and Aliases
------------------------------------------------------------------------------------------------]]--
local LS = LibStatic


--[[------------------------------------------------------------------------------------------------
Globals
------------------------------------------------------------------------------------------------]]--
-- for use with LibStatic.CalculateNextRun
LIBSTATIC_RECURRENCE_MIN     = 1
LIBSTATIC_RECURRENCE_MAX     = 5
LIBSTATIC_RECURRENCE_YEARLY  = 1
LIBSTATIC_RECURRENCE_MONTHLY = 2
LIBSTATIC_RECURRENCE_WEEKLY  = 3
LIBSTATIC_RECURRENCE_DAILY   = 4
LIBSTATIC_RECURRENCE_HOURLY  = 5


--[[------------------------------------------------------------------------------------------------
LS.GetDaysInMonth(year, month)
Inputs:         year                                - 4-digit year (e.g., 2026)
                month                               - Month number (1 to 12)
Outputs:        days                                - Number of days in the given month (28 to 31)
Description:    Returns the exact number of days in a month, accounting for leap years.
------------------------------------------------------------------------------------------------]]--
function LS.GetDaysInMonth(year, month)
  return os.date("*t", os.time({ year = year, month = month + 1, day = 0 })).day
end


--[[------------------------------------------------------------------------------------------------
LS.FormatTimestamp(timestamp, formatString)
Inputs:         timestamp                           - (optional) Unix timestamp (defaults to now)
                formatString                        - (optional) os.date format string
Outputs:        formatted                           - Formatted date/time string
Description:    Formats a Unix timestamp into a human-readable date string.
------------------------------------------------------------------------------------------------]]--
function LS.FormatTimestamp(timestamp, formatString)
  return os.date(formatString or "%Y-%m-%d %H:%M:%S", timestamp or GetTimeStamp())
end


--[[------------------------------------------------------------------------------------------------
LS.CalculateNextRun(Schedule, fromTimestamp)
Inputs:         Schedule                            - Table containing recurrence parameters:
                                                      ├─ .recurrence (LIBSTATIC_RECURRENCE_*)
                                                      ├─ .every (number >= 1)
                                                      ├─ .month (1 to 12)
                                                      ├─ .dayOfMonth (1 to 31)
                                                      ├─ .dayOfWeek (1=Sunday to 7=Saturday)
                                                      ├─ .runTimeH (0 to 23)
                                                      └─ .runTimeM (0 to 59)
                fromTimestamp                       - (optional) Base Unix timestamp (defaults to now)
Outputs:        nextTimestamp                       - Next scheduled Unix timestamp
Description:    Calculates the next wall-clock Unix timestamp from a recurrence rule table.
------------------------------------------------------------------------------------------------]]--
function LS.CalculateNextRun(Schedule, fromTimestamp)
  local baseTime = fromTimestamp or GetTimeStamp()
  local nowParts = os.date("*t", baseTime)
  local rec = Schedule.recurrence or LIBSTATIC_RECURRENCE_DAILY
  local every = math.max(1, Schedule.every or 1)
  local targetH = Schedule.runTimeH or 0
  local targetM = Schedule.runTimeM or 0

  -- Hourly
  if rec == LIBSTATIC_RECURRENCE_HOURLY then
    local candidate = os.time({
      year = nowParts.year,
      month = nowParts.month,
      day = nowParts.day,
      hour = nowParts.hour,
      min = targetM,
      sec = 0,
    })
    while candidate <= baseTime do
      candidate = candidate + (every * 3600)
    end
    return candidate
  end

  -- Daily
  if rec == LIBSTATIC_RECURRENCE_DAILY then
    local candidate = os.time({
      year = nowParts.year,
      month = nowParts.month,
      day = nowParts.day,
      hour = targetH,
      min = targetM,
      sec = 0,
    })
    while candidate <= baseTime do
      candidate = candidate + (every * 86400)
    end
    return candidate
  end

  -- Weekly
  if rec == LIBSTATIC_RECURRENCE_WEEKLY then
    local targetWday = Schedule.dayOfWeek or 1
    local dayOffset = targetWday - nowParts.wday
    local candidate = os.time({
      year = nowParts.year,
      month = nowParts.month,
      day = nowParts.day + dayOffset,
      hour = targetH,
      min = targetM,
      sec = 0,
    })
    while candidate <= baseTime do
      candidate = candidate + (every * 7 * 86400)
    end
    return candidate
  end

  -- Monthly
  if rec == LIBSTATIC_RECURRENCE_MONTHLY then
    local monthOffset = 0
    while true do
      local year = nowParts.year + math.floor((nowParts.month - 1 + monthOffset) / 12)
      local month = ((nowParts.month - 1 + monthOffset) % 12) + 1
      local day = math.min(Schedule.dayOfMonth or 1, LS.GetDaysInMonth(year, month))
      local candidate = os.time({
        year = year,
        month = month,
        day = day,
        hour = targetH,
        min = targetM,
        sec = 0,
      })
      if candidate > baseTime then
        return candidate
      end
      monthOffset = monthOffset + every
    end
  end

  -- Yearly
  if rec == LIBSTATIC_RECURRENCE_YEARLY then
    local yearOffset = 0
    while true do
      local year = nowParts.year + yearOffset
      local month = Schedule.month or 1
      local day = math.min(Schedule.dayOfMonth or 1, LS.GetDaysInMonth(year, month))
      local candidate = os.time({
        year = year,
        month = month,
        day = day,
        hour = targetH,
        min = targetM,
        sec = 0,
      })
      if candidate > baseTime then
        return candidate
      end
      yearOffset = yearOffset + every
    end
  end

  return baseTime + 86400
end