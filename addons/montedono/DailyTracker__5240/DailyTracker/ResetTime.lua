-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- ResetTime.lua: Server-day rollover calculations using LibServerResetTime.
-- Always uses PC-NA / PC-EU daily server reset boundaries, never local midnight.

local DT = DailyTracker
local LSRT = LibServerResetTime

local ResetTime = {}
DT.ResetTime = ResetTime

local SECONDS_IN_DAY = 86400

local function IsFiniteNumber(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function NormalizeTimestamp(timestamp)
    if not IsFiniteNumber(timestamp) or timestamp < SECONDS_IN_DAY then
        return GetTimeStamp()
    end
    return timestamp
end

-- Fallback daily reset offsets when LibServerResetTime is unavailable:
-- NA / PTS resets at 10:00 UTC; EU resets at 03:00 UTC.
local function GetFallbackResetOffsetSeconds(server)
    if type(server) == "string" then
        local norm = (DT.NormalizeServerName and DT.NormalizeServerName(server)) or server
        local lower = norm:lower()
        if lower == "eu" or lower:find("^eu%s") or lower:find("%-eu$") or lower:find("eu megaserver", 1, true) then
            return 3 * 3600
        end
    end
    return 10 * 3600
end

local function GetServerDateParts(server, ts)
    if LSRT and LSRT.GetServerDate then
        local ok, year, month, day = pcall(LSRT.GetServerDate, server, ts)
        if ok and type(year) == "number" and type(month) == "number" and type(day) == "number" then
            return year, month, day
        end
    end
    local offset = GetFallbackResetOffsetSeconds(server)
    local shifted = ts - offset
    if shifted < 0 then shifted = 0 end
    local d = os.date("!*t", shifted)
    if type(d) == "table" and type(d.year) == "number" and type(d.month) == "number" and type(d.day) == "number" then
        return d.year, d.month, d.day
    end
    return 1970, 1, 1
end

-- Convert (year, month, day) to sortable integer day key YYYYMMDD
local function MakeDayKey(year, month, day)
    return (year * 10000) + (month * 100) + day
end

-- Convert a Unix timestamp to server-day integer key YYYYMMDD for the given server ("NA", "EU", "PTS")
function ResetTime.GetServerDayKey(server, timestamp)
    server = server or DT.server
    local ts = NormalizeTimestamp(timestamp)
    local year, month, day = GetServerDateParts(server, ts)
    return MakeDayKey(year, month, day)
end

-- Return today's server-day key for the given server
function ResetTime.GetTodayKey(server)
    return ResetTime.GetServerDayKey(server, GetTimeStamp())
end

-- Seconds remaining until next daily reset on the given server
function ResetTime.GetSecondsUntilNextReset(server, timestamp)
    server = server or DT.server
    local ts = NormalizeTimestamp(timestamp)
    if LSRT and LSRT.GetSecondsUntilNextReset then
        local ok, secs = pcall(LSRT.GetSecondsUntilNextReset, false, server, ts)
        if ok and IsFiniteNumber(secs) then
            return secs
        end
    end
    local offset = GetFallbackResetOffsetSeconds(server)
    return SECONDS_IN_DAY - ((ts - offset) % SECONDS_IN_DAY)
end

local FALLBACK_RESET_UPDATE_NAME = "DailyTracker_FallbackDailyReset"
local fallbackResetCallback = nil

local function UnscheduleFallbackResetTimer()
    if EVENT_MANAGER and EVENT_MANAGER.UnregisterForUpdate then
        EVENT_MANAGER:UnregisterForUpdate(FALLBACK_RESET_UPDATE_NAME)
    end
end

local ScheduleFallbackResetTimer
ScheduleFallbackResetTimer = function()
    UnscheduleFallbackResetTimer()
    if type(fallbackResetCallback) ~= "function" then return end
    if not (EVENT_MANAGER and EVENT_MANAGER.RegisterForUpdate) then return end

    local secs = ResetTime.GetSecondsUntilNextReset(DT.server)
    local delayMs = math.max(2000, math.floor((secs + 2) * 1000))
    EVENT_MANAGER:RegisterForUpdate(FALLBACK_RESET_UPDATE_NAME, delayMs, function()
        UnscheduleFallbackResetTimer()
        local cb = fallbackResetCallback
        if type(cb) == "function" then
            cb()
            ScheduleFallbackResetTimer()
        end
    end)
end

-- Register an optional callback invoked shortly after the daily server reset occurs.
-- Defers execution by 1.5s so GetTimeStamp() has cleanly crossed the reset boundary
-- even under minor frame-timer jitter. Falls back to a once-per-day timer when LSRT is absent.
function ResetTime.RegisterResetCallback(callback)
    UnscheduleFallbackResetTimer()
    fallbackResetCallback = nil

    if LSRT and LSRT.RegisterForDailyResetCallback then
        if type(callback) ~= "function" then
            pcall(LSRT.RegisterForDailyResetCallback, DT.name, nil)
            return
        end
        local ok = pcall(LSRT.RegisterForDailyResetCallback, DT.name, function()
            zo_callLater(callback, 1500)
        end)
        if ok then
            return
        end
    end

    if type(callback) == "function" then
        fallbackResetCallback = callback
        ScheduleFallbackResetTimer()
    end
end

local function IsDayFirstDateFormat()
    return (DT.DataStore and DT.DataStore.GetDateFormat and DT.DataStore.GetDateFormat() == "DD/MM") == true
end

-- Format integer day key YYYYMMDD as "MM/DD" or "DD/MM" per user dateFormat setting
function ResetTime.FormatDayKey(dayKey)
    if type(dayKey) ~= "number" or dayKey <= 0 then return "" end
    local month = math.floor((dayKey % 10000) / 100)
    local day = dayKey % 100
    if IsDayFirstDateFormat() then
        return string.format("%02d/%02d", day, month)
    end
    return string.format("%02d/%02d", month, day)
end

-- Exact Gregorian calendar Julian Day Number (JDN) from YYYYMMDD integer key.
-- Pure integer arithmetic: immune to OS local timezone, DST, and Windows mktime limits.
local function DayKeyToJDN(dayKey)
    if not IsFiniteNumber(dayKey) or dayKey < 10000101 then return nil end
    local year = math.floor(dayKey / 10000)
    local month = math.floor((dayKey % 10000) / 100)
    local day = dayKey % 100
    if month < 1 or month > 12 or day < 1 or day > 31 then return nil end

    local a = math.floor((14 - month) / 12)
    local y = year + 4800 - a
    local m = month + (12 * a) - 3
    return day + math.floor((153 * m + 2) / 5) + (365 * y) + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) - 32045
end

function ResetTime.DaysBetweenKeys(newerKey, olderKey)
    if type(newerKey) ~= "number" or type(olderKey) ~= "number" then return 9999 end
    if newerKey == olderKey then return 0 end
    local jdnNew = DayKeyToJDN(newerKey)
    local jdnOld = DayKeyToJDN(olderKey)
    if not jdnNew or not jdnOld then return 9999 end
    return jdnNew - jdnOld
end

-- Format detailed countdown for tooltips: e.g. "14h 22m"
function ResetTime.FormatDetailedCountdown(seconds)
    if not IsFiniteNumber(seconds) or seconds <= 0 then return "Ready now" end
    local hours = math.floor(seconds / 3600)
    local mins = math.floor((seconds % 3600) / 60)
    if hours > 0 then
        return string.format("%dh %02dm", hours, mins)
    end
    return string.format("%dm", math.max(1, mins))
end

-- Format live days remaining until a Unix expiration timestamp
function ResetTime.GetDaysRemaining(expiresAtTimestamp, now)
    if type(expiresAtTimestamp) ~= "number" or expiresAtTimestamp ~= expiresAtTimestamp then return nil end
    now = NormalizeTimestamp(now)
    return (expiresAtTimestamp - now) / SECONDS_IN_DAY
end

-- Format server-date header string, e.g. "NA: 2026-12-09 (reset in 11h 20m)"
function ResetTime.FormatServerHeader(server)
    local resolvedServer = tostring(server or DT.server or "NA")
    local now = NormalizeTimestamp(GetTimeStamp())
    local year, month, day = GetServerDateParts(resolvedServer, now)
    local secs = ResetTime.GetSecondsUntilNextReset(resolvedServer, now)
    return string.format("%s: %04d-%02d-%02d (reset in %s)", resolvedServer, year, month, day, ResetTime.FormatDetailedCountdown(secs))
end

local function FormatLocalDateTime(timestamp, fmt)
    if not IsFiniteNumber(timestamp) or timestamp <= 0 then return "" end
    local d = os.date("*t", timestamp)
    if not d then return "" end
    local first = d.month or 1
    local second = d.day or 1
    if IsDayFirstDateFormat() then
        first, second = second, first
    end
    return string.format(fmt, first, second, d.hour or 0, d.min or 0)
end

-- Format Unix timestamp in compact spreadsheet date/time form: "MM/DD HH:MM" or "DD/MM HH:MM" (local clock)
function ResetTime.FormatDateTime(timestamp)
    return FormatLocalDateTime(timestamp, "%02d/%02d %02d:%02d")
end

-- Format Unix timestamp as compact date/hour when space is tight: "MMDD HHMM" or "DDMM HHMM"
function ResetTime.FormatCompactDateTime(timestamp)
    return FormatLocalDateTime(timestamp, "%02d%02d %02d%02d")
end
