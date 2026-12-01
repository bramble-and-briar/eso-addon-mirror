-- Guild Weekly Report - number/date formatting and template engine

local GWR = GuildWeeklyReport
local L = GWR.L
local Format = {}
GWR.Format = Format

local function GetSettings()
    return GWR.sv and GWR.sv.settings or {}
end

local function GetSeparator()
    return GetSettings().thousandsSeparator or L.DEFAULT_THOUSANDS_SEPARATOR
end

--- 1234567 -> "1,234,567" (separator from the settings)
function Format.Number(value)
    if value == nil then return L.UNKNOWN end
    value = zo_floor(value + 0.5)
    local sep = GetSeparator()
    local negative = value < 0
    local digits = tostring(math.abs(value))
    local result = digits:reverse():gsub("(%d%d%d)", "%1" .. sep:reverse()):reverse()
    if result:sub(1, #sep) == sep then result = result:sub(#sep + 1) end
    return (negative and "-" or "") .. result
end

-- decimal comma if the thousands separator is a period or a space
local function Decimal(value, decimals)
    local text = string.format("%." .. decimals .. "f", value)
    local sep = GetSeparator()
    if sep == "." or sep == " " then
        text = text:gsub("%.", ",")
    end
    return text
end

--- Short form: 1234567 -> "1.23M", 45600 -> "45.6k"
function Format.Short(value)
    if value == nil then return L.UNKNOWN end
    local abs = math.abs(value)
    if abs >= 1000000 then
        return Decimal(value / 1000000, 2) .. L.MILLION_SUFFIX
    elseif abs >= 10000 then
        return Decimal(value / 1000, 1) .. L.THOUSAND_SUFFIX
    end
    return Format.Number(value)
end

function Format.Change(current, previous)
    if not previous or previous == 0 or current == nil then return L.NOT_AVAILABLE end
    local pct = (current - previous) / previous * 100
    local sign = pct >= 0 and "+" or ""
    return sign .. Decimal(pct, 1) .. " %"
end

function Format.Date(timestamp)
    return os.date(GetSettings().dateFormat or L.DEFAULT_DATE_FORMAT, timestamp)
end

--- ISO 8601 calendar week
function Format.IsoWeek(timestamp)
    local t = os.date("!*t", timestamp)
    local isoWeekday = (t.wday + 5) % 7 + 1 -- Monday = 1 ... Sunday = 7
    -- the Thursday of the same week determines the year
    local thursday = timestamp + (4 - isoWeekday) * 86400
    local tt = os.date("!*t", thursday)
    return math.floor((tt.yday - 1) / 7) + 1, tt.year
end

local function NameList(list, valueFormatter)
    if not list or #list == 0 then return "-" end
    local parts = {}
    for i, entry in ipairs(list) do
        parts[i] = string.format("%s (%s)", entry.name, valueFormatter(entry.value))
    end
    return table.concat(parts, ", ")
end

local function ItemList(list)
    if not list or #list == 0 then return "-" end
    local parts = {}
    for i, entry in ipairs(list) do
        parts[i] = zo_strformat("<<t:1>>", GetItemLinkName(entry.link))
    end
    return table.concat(parts, ", ")
end

function Format.Percent(value)
    if value == nil then return L.NOT_AVAILABLE end
    if value >= 10 then return string.format("%d %%", zo_floor(value + 0.5)) end
    return Decimal(value, 1) .. " %"
end

-- "Materials 42 %, Consumables 31 %, ..."
local function CategoryShareList(categories, limit)
    if not categories or #categories == 0 then return "-" end
    local parts = {}
    for i = 1, math.min(limit, #categories) do
        local c = categories[i]
        parts[i] = string.format("%s %s", c.label, Format.Percent(c.share))
    end
    return table.concat(parts, ", ")
end

-- one line per category: "- Materials: 1.23M (42 %)"
local function CategoryLines(categories, limit)
    if not categories or #categories == 0 then return "-" end
    local lines = {}
    for i = 1, math.min(limit, #categories) do
        local c = categories[i]
        lines[i] = string.format("- %s: %s (%s)", c.label, Format.Short(c.value), Format.Percent(c.share))
    end
    return table.concat(lines, "\n")
end

local function TopCategory(categories)
    local c = categories and categories[1]
    if not c then return "-" end
    return string.format("%s (%s)", c.label, Format.Percent(c.share))
end

local function TraderName(trader)
    if trader and trader.name then return trader.name end
    return L.UNKNOWN
end

local function TraderLocation(trader)
    if trader and trader.location then return trader.location end
    return L.UNKNOWN
end

--- Builds the placeholder table for a LibGuildWeekStats report
function Format.BuildVariables(report)
    local sales = report.sales or {}
    local donations = report.donations or {}
    local snapshot = report.bankSnapshot
    local week = Format.IsoWeek(report.startTime + 2 * 86400)

    return {
        guild = report.guildName,
        week = tostring(week),
        weekStart = Format.Date(report.startTime),
        weekEnd = Format.Date(report.endTime),

        sales = Format.Number(sales.volume),
        salesShort = Format.Short(sales.volume),
        salesCount = Format.Number(sales.count),
        itemsSold = Format.Number(sales.items),
        sellerCount = Format.Number(sales.sellerCount),
        buyerCount = Format.Number(sales.buyerCount),
        salesChange = Format.Change(sales.volume, sales.previousVolume),
        tax = Format.Number(sales.tax),
        taxShort = Format.Short(sales.tax),
        taxChange = Format.Change(sales.tax, sales.previousTax),

        donations = Format.Number(donations.total),
        donationsShort = Format.Short(donations.total),
        donationCount = Format.Number(donations.count),
        donorCount = Format.Number(donations.donorCount),
        withdrawals = Format.Number(report.withdrawals and report.withdrawals.total),

        traderName = TraderName(report.trader),
        traderLocation = TraderLocation(report.trader),
        traderCost = Format.Number(report.trader and report.trader.cost),
        newTraderName = TraderName(report.newTrader),
        newTraderLocation = TraderLocation(report.newTrader),
        newTraderCost = Format.Number(report.newTrader and report.newTrader.cost),

        balance = Format.Number(report.balance),
        balanceShort = Format.Short(report.balance),

        bankTotalValue = snapshot and Format.Number(snapshot.value) or L.UNKNOWN,
        bankTotalValueShort = snapshot and Format.Short(snapshot.value) or L.UNKNOWN,
        bankGold = snapshot and snapshot.gold and Format.Number(snapshot.gold) or L.UNKNOWN,
        bankScanDate = snapshot and Format.Date(snapshot.time) or L.UNKNOWN,

        topSellers = NameList(sales.topSellers, Format.Short),
        topDonors = NameList(donations.topDonors, Format.Short),
        topItems = ItemList(sales.topItems),

        topCategory = TopCategory(sales.categories),
        topCategories = CategoryShareList(sales.categories, 4),
        categoryBreakdown = CategoryLines(sales.categories, 10),
    }
end

--- Replaces {placeholders} in the template. Unknown placeholders are left as they are.
function Format.ApplyTemplate(template, variables)
    template = (template or ""):gsub("\\n", "\n")
    return (template:gsub("{(%w+)}", function(key)
        local value = variables[key]
        if value == nil then return "{" .. key .. "}" end
        return tostring(value)
    end))
end
