-- Numbers, gold, dates and times: the same way in every Fury addon.

local L = LibFury
local Inner = L.inner

local NUM_DECIMAL = GetString(SI_DIGIT_DECIMAL_SEPARATOR)

Inner.AddPart(function(T)
    T.COIN = "|t16:16:EsoUI/Art/currency/currency_gold.dds|t"

    function T.Num(n)
        return L.Num(zo_round(n or 0))   -- the game's grouping mark
    end

    -- String.format, then every decimal point between two digits becomes the decimal mark of the
    -- game's language (12.5 in English, 12,5 in German). Use it wherever a text holds %.1f or %.2f.
    function T.Fmt(format, ...)
        if NUM_DECIMAL == "." then return string.format(format, ...) end
        local args, count, index = { ... }, select("#", ...), 0
        local plain = string.gsub(format, "%%[^%a%%]*[%a%%]", function(spec)
            if spec == "%%" then return spec end
            index = index + 1
            if string.sub(spec, -1) ~= "f" then return spec end
            args[index] = L.Decimal(string.format(spec, args[index]))
            return "%s"
        end)
        return string.format(plain, unpack(args, 1, count))
    end

    function T.Short(n)
        n = n or 0
        local size = math.abs(n)
        if size < 10000 then return T.Num(n) end
        local k = zo_round(n / 100) / 10
        if math.abs(k) < 1000 then return L.Decimal(tostring(k)) .. "k" end
        return L.Decimal(tostring(zo_round(n / 10000) / 100)) .. "M"
    end

    function T.Gold(n, short)
        if L:HidesGold() then return L.MASK_TEXT end   -- Stealth mode
        return "|c" .. T.HEX.GOLD .. (short and T.Short(n) or T.Num(n)) .. "|r " .. T.COIN
    end
end)

Inner.AddPart(function(T)
    -- True when the player picked a 24-hour clock in the host addon (Fury's Command Center).
    function T.Clock24()
        local host = L:Host()
        return host ~= nil and host.Clock24() == true
    end

    function T.Time(ts)
        ts = ts or os.time()
        if T.Clock24() then return os.date("%H:%M", ts) end
        local hour = tonumber(os.date("%H", ts))
        local shown = hour % 12
        if shown == 0 then shown = 12 end
        return shown .. os.date(":%M", ts) .. (hour < 12 and (GetString(SI_LIBFURY_AM)) or GetString(SI_LIBFURY_PM))
    end
end)

-- os.date with the game's own day and month names in every client language.
local dateWords
local function DateWords()
    if dateWords then return dateWords end
    local function Split(text)
        local list = {}
        for word in zo_strtrim(text):gmatch("%S+") do list[#list + 1] = word end
        return list
    end
    dateWords = { a = Split(GetString(SI_LIBFURY_DAYS_SHORT)), b = Split(GetString(SI_LIBFURY_MONTHS_SHORT)),
        p = { zo_strtrim(GetString(SI_LIBFURY_AM)), zo_strtrim(GetString(SI_LIBFURY_PM)) } }
    return dateWords
end

Inner.AddPart(function(T)
    function T.OsDate(format, ts)
        ts = ts or os.time()
        if L.LANG == "en" then return os.date(format, ts) end
        local t = os.date("*t", ts)
        return (format:gsub("%%(.)", function(code)
            if code == "A" then
                return zo_strformat("<<1>>", GetString("SI_GREGORIANCALENDARWEEKDAYS", t.wday))
            end
            if code == "B" then
                return zo_strformat("<<1>>", GetString("SI_GREGORIANCALENDARMONTHS", t.month))
            end
            if code == "a" then return DateWords().a[t.wday] or os.date("%a", ts) end
            if code == "b" then return DateWords().b[t.month] or os.date("%b", ts) end
            if code == "p" then return DateWords().p[t.hour < 12 and 1 or 2] end
            return os.date("%" .. code, ts)
        end))
    end

    function T.Date(ts)
        ts = ts or os.time()
        local text = T.OsDate("%b ", ts) .. tonumber(os.date("%d", ts))
        if os.date("%Y", ts) ~= os.date("%Y") then text = text .. ", " .. os.date("%Y", ts) end
        return text
    end

    function T.DateTime(ts)
        return T.Date(ts) .. " " .. T.Time(ts)
    end

    function T.Ago(ts)
        local seconds = os.time() - (ts or 0)
        if seconds < 60 then return GetString(SI_LIBFURY_JUST_NOW) end
        if seconds < 3600 then
            return string.format(GetString(SI_LIBFURY_N_MIN_AGO), math.floor(seconds / 60))
        end
        if seconds < 86400 then
            return string.format(GetString(SI_LIBFURY_N_H_AGO), math.floor(seconds / 3600))
        end
        local days = math.floor(seconds / 86400)
        if days == 1 then return GetString(SI_LIBFURY_N1_DAY_AGO) end
        if days < 7 then return string.format(GetString(SI_LIBFURY_N_DAYS_AGO), days) end
        return T.Date(ts)
    end
end)
