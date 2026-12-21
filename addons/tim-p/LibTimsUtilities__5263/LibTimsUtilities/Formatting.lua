local lib = LibTimsUtilities

function lib.UnCamelCase(str)
    str = str:gsub("(%l)(%u)", "%1 %2")
    str = str:gsub("(%u)(%u%l)", "%1 %2")
    str = str:gsub("(%a)(%d)", "%1 %2")
    return str
end

function lib.FormatTime(seconds)
    seconds = math.floor(seconds)
    if seconds < 60 then
        return seconds .. "s"
    end
    local minutes = math.floor(seconds / 60)
    local remaining = seconds % 60
    if remaining == 0 then
        return minutes .. "m"
    end
    return string.format("%dm %ds", minutes, remaining)
end

function lib.FormatBigNumber(value)
    if not value then return "0" end
    if value >= 1000000 then
        return string.format("%.2fm", value / 1000000):gsub("0+$", ""):gsub("%.$", "")
    elseif value >= 1000 then
        return string.format("%.1fk", value / 1000):gsub("%.0+", "")
    end
    return tostring(value)
end

function lib.EscapeEsoMarkup(text)
    return text:gsub("|", "||")
end
