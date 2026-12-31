-- Houser's Quartermaster: he comes shopping. The game hides your chests and the vault while you are in
-- town, so he writes down which furnishings you keep each time you see him at home, and checks those
-- notes at a merchant's counter and at the guild traders. One remark in chat when a shop opens or a rare
-- find turns up, and a line under the piece you point at. He never buys, sells or blocks anything.

local HQ = HousersQuartermaster
local P = {}
HQ.Shop = P

local EV, DAY, LISTED = "HousersQuartermasterShop", 86400, 5
local SOON = 8             -- weeks: he advises waiting only when a piece should be back this soon
local FINDS = 8            -- finds named per page at a trader
local DEAR = 1000          -- gold: below this he does not lecture you about a piece you once found yourself
-- in the tooltip, from this many of a piece on
local QUIPS = {
    { 100, "I have stopped asking what they are for." },
    { 50, "We could pave a road with them." },
    { 25, "I believe they are breeding." },
    { 10, "I mention it only because you are holding your purse." },
}
local MERRY = 5            -- from this many on: "...and that would be your 12th rock."
local LOW = 5              -- a found-only piece is worth a word when you keep no more than this
local lastWord, toldNoNotes, hooked
local pointed = {}         -- rare finds he has already pointed out since you logged in

local function Print(line) d("|cC5A45A[Quartermaster]|r " .. line) end

-- sv.keep = { time, items = { [item id] = { [place] = count } } }: bound or not, it is the same piece
function P.Note()
    if not IsOwnerOfCurrentHouse() or IsGuildBankOpen() then return end
    local items, pieces = {}, 0
    local function Read(bag, place)
        HQ.EachSlot(bag, function(slot)
            local stack = GetSlotStackSize(bag, slot)
            if stack > 0 and IsItemPlaceableFurniture(bag, slot) then
                local id = GetItemId(bag, slot)
                items[id] = items[id] or {}
                items[id][place] = (items[id][place] or 0) + stack
                pieces = pieces + stack
            end
        end)
    end
    for _, bag in ipairs(HQ.HOUSE_BAGS) do
        if GetBagSize(bag) > 0 then Read(bag, HQ.PlaceName(bag)) end
    end
    if pieces == 0 then return end        -- your chests can't be read just now: keep the old notes
    Read(BAG_FURNITURE_VAULT, "the Furnishing Vault")
    HQ.sv.keep = { time = GetTimeStamp(), items = items }
end

-- everything known about one piece: { { place words, count } }, most first, and the total
local function Kept(id)
    local places, total = {}, 0
    local function Add(words, n)
        if n > 0 then places[#places + 1] = { words = words, n = n }; total = total + n end
    end
    for place, n in pairs(HQ.sv.keep and HQ.sv.keep.items[id] or {}) do Add("in " .. place, n) end
    -- these two can be read anywhere, so they are always up to date
    local pack, bank = 0, 0
    for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        for slot = 0, GetBagSize(bag) - 1 do
            if GetSlotStackSize(bag, slot) > 0 and GetItemId(bag, slot) == id then
                if bag == BAG_BACKPACK then pack = pack + GetSlotStackSize(bag, slot) else bank = bank + GetSlotStackSize(bag, slot) end
            end
        end
    end
    Add("in your pack", pack)
    Add("in your bank", bank)
    local notes = HQ.Warehouse.Notes()
    local n = 0
    for _, kind in ipairs(notes and notes.list or {}) do if kind.id == id then n = n + kind.count end end
    Add("in the bank of " .. (HQ.Warehouse.GuildName() or "your guild"), n)
    -- your other characters, and what stands in the storehouses
    for i = 1, GetNumCharacters() do
        local name, _, _, _, _, _, who = GetCharacterInfo(i)
        if who ~= GetCurrentCharacterId() then
            n = 0
            for _, item in pairs(((HQ.sv.toons or {})[who] or {}).items or {}) do if item.id == id then n = n + item.count end end
            Add("with " .. zo_strformat("<<1>>", name), n)
        end
    end
    for house, book in pairs(HQ.sv.catalogue or {}) do
        n = 0
        for _, kind in ipairs(HQ.sv.storehouses[house] and book.list or {}) do
            if kind.key == id .. "b" or kind.key == id .. "u" then n = n + kind.count end
        end
        Add("standing in " .. HQ.Yard.HouseName(house), n)
    end
    table.sort(places, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.words < b.words end)
    return places, total
end

-- "4 in the Furnishing Vault, 2 in Rocks and 1 in your bank"
local function Words(places)
    local parts = {}
    for i, p in ipairs(places) do parts[i] = p.n .. " " .. p.words end
    if #parts == 1 then return parts[1] end
    return table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts]
end

local function Age()
    local days = HQ.sv.keep and math.floor((GetTimeStamp() - HQ.sv.keep.time) / DAY) or 0
    return days > 0 and days or nil
end

local function StorePiece(index)
    local link = GetStoreItemLink(index, LINK_STYLE_DEFAULT)
    if not link or link == "" or not IsItemLinkPlaceableFurniture(link) then return nil end
    return GetItemLinkItemId(link), zo_strformat("<<1>>", GetItemLinkName(link))
end

-- ---------------------------------------------------------------- at the counter

function P.Look()
    if not HQ.Setup.IsDone() then return end
    local found, seen, sold, wares = {}, {}, 0, 0
    for i = 1, GetNumStoreItems() do
        local id, name = StorePiece(i)
        if id then wares = wares + 1 end
        if id and not seen[id] then
            seen[id] = true
            sold = sold + 1
            local places, total = Kept(id)
            if total > 0 then found[#found + 1] = { name = name, places = places, total = total } end
        end
    end
    -- not a furnisher. Crafting merchants keep a trophy or two among their wares, and you are there for your
    -- writs or to sell: he speaks up only when at least half of the counter is furnishings. The tooltip stays.
    if sold == 0 or wares < GetNumStoreItems() / 2 then return end
    if not HQ.sv.keep and not toldNoNotes then
        toldNoNotes = true
        Print(HQ.Say("shopnonotes"))
    end
    if #found == 0 then return end
    table.sort(found, function(a, b) if a.total ~= b.total then return a.total > b.total end return a.name < b.name end)
    local line
    if #found == 1 then line = HQ.Say("shopone", { item = found[1].name, where = Words(found[1].places) })
    else line = HQ.Say("shopmany", { n = #found }) end
    local days = Age()
    if days then line = line .. " " .. HQ.Say("shopold", { days = HQ.Plural(days, "day", "days") }) end
    local list = {}
    if #found > 1 then
        for i = 1, math.min(#found, LISTED) do list[i] = "  " .. found[i].name .. ": " .. Words(found[i].places) end
        if #found > LISTED then list[#list + 1] = "  and " .. (#found - LISTED) .. " more. Point at a piece, and I will tell you." end
    end
    local word = line .. table.concat(list)
    if word == lastWord then return end    -- he does not repeat himself
    lastWord = word
    Print(line)
    for _, l in ipairs(list) do d(l) end
end

-- how a piece that nobody makes or sells is come by, or nil
local how
local HOW = {
    fishing = "from fishing", theft = "from pickpocketing and theft", harvest = "from harvesting", chest = "from chests and safeboxes",
    event = "from festivals and events", tribute = "from Tales of Tribute", battle = "from battlegrounds", archive = "from the Infinite Archive",
    daily = "from daily quests", hunt = "from hunting and looting",
}
local function Found(id)
    if not how then
        how = {}
        for kind, ids in pairs(HQ.RARE) do for n in ids:gmatch("%d+") do how[tonumber(n)] = kind end end
    end
    return how[id]
end

-- what the luxury furnisher asks for a piece, when he last had it ("August 2026"), when he should have it
-- again ("around January 22"), and how many weeks away that is; or nil. Most pieces come back 56 weeks after
-- the last time (2023 to 2026, give or take two weeks), so this is a guess, and he words it as one.
local ROUND = 56 * 7
local function Date(day)
    local year, month, date = GetDateElementsFromTimestamp(day * DAY + DAY / 2)
    return GetString("SI_GREGORIANCALENDARMONTHS", month), date, year
end
function P.TellsFinds() return HQ.sv.traderFinds ~= false end      -- in chat; the tooltips stay
function P.ToggleFinds() HQ.sv.traderFinds = not P.TellsFinds() end
function P.TellsDue() return HQ.sv.luxuryDue ~= false end
function P.ToggleDue() HQ.sv.luxuryDue = not P.TellsDue() end
local lux
local function Luxury(id)
    if not lux then
        lux = {}
        for item, gold, day in HQ.LUXURY:gmatch("(%d+):(%d+):(%d+)") do lux[tonumber(item)] = { tonumber(gold), tonumber(day) } end
    end
    local found = lux[id]
    if not found then return nil end
    local gold, last = found[1], found[2]
    -- seen on his counter since, at the same price: the notes from your own visit are newer than the list
    local sold = HQ.Past.Sold(id)
    if sold and sold.gold == gold and sold.day > last then last = sold.day - (sold.day - 1) % 7 end
    if last == 0 then return gold end
    local month, _, year = Date(last)
    local when, today = month .. " " .. year, math.floor(GetTimeStamp() / DAY)
    local due = last
    if today > last + 3 then due = last + ROUND end                 -- he sells from Friday evening to Monday morning
    if today > due + 3 then return gold end                         -- probably been back since: the notes are too old to name a date
    local dueMonth, dueDate = Date(due)
    return gold, when, dueMonth .. " " .. dueDate, math.max(0, (due - today) / 7)
end

-- 1st, 2nd, 3rd, 11th, 12th, 23rd
local function Nth(n)
    local tens, ones = n % 100, n % 10
    if tens >= 11 and tens <= 13 then return n .. "th" end
    return n .. (ones == 1 and "st" or ones == 2 and "nd" or ones == 3 and "rd" or "th")
end
P.Nth = Nth

-- a word about how many you have; below 25 the two remarks take turns, by number
local function Quip(id, total)
    if total >= MERRY and total < 25 and (total < 10 or total % 2 == 1) then
        local name = GetItemLinkName("|H1:item:" .. id .. ":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h")
        name = name and name ~= "" and zo_strformat("<<1>>", name) or "one of these"
        return "...and that would be your " .. Nth(total + 1) .. " " .. name .. ". The more the merrier, I say!"
    end
    for _, q in ipairs(QUIPS) do
        if total >= q[1] then return q[2] end
    end
end
P.Quip = Quip

-- under the piece you point at
local function Under(tooltip, id, trader)
    if not id then return end
    local places, total = Kept(id)
    local kind = Found(id)
    local past, sold = HQ.Past.Words(id), trader and HQ.Past.Sold(id)
    -- at a trader "none" is worth knowing too, but only if he has notes to say it from
    if total == 0 and not kind and not past and not sold and not (trader and (HQ.sv.keep or Luxury(id))) then return end
    local line
    if total > 0 then
        local days = Age()
        line = Words(places) .. (days and " (my notes are " .. HQ.Plural(days, "day", "days") .. " old)" or "")
    elseif HQ.sv.keep then line = "None in our storage" end
    local function Add(words)
        if line and not line:find("[%.%)]$") then line = line .. "." end
        line = (line and line .. " " or "") .. words
    end
    if past then Add(past) elseif kind then Add("It comes " .. HOW[kind] .. ".") end
    local gold, when, due, weeks = Luxury(id)
    if trader and gold then
        Add("The luxury furnisher asks " .. ZO_CommaDelimitNumber(gold) .. " gold" .. (when and ", last in " .. when or "") .. ".")
        if due and P.TellsDue() then
            line = line .. " " .. (weeks == 0 and "He may well have it this weekend." or "I expect him to have it again around " .. due .. ".")
        end
    end
    if sold and sold.gold ~= gold then
        local month, date = Date(sold.day)
        Add((sold.by or "A merchant") .. " asked " .. ZO_CommaDelimitNumber(sold.gold) .. " gold"
            .. (sold.zone and " in " .. sold.zone or "") .. " on " .. month .. " " .. date .. ".")
    end
    if not line then return end
    -- the same words for the same number: a tooltip is drawn again and again
    local quip = Quip(id, total)
    if quip then Add(quip) end
    ZO_Tooltip_AddDivider(tooltip)
    tooltip:AddLine("Quartermaster: " .. line, "ZoFontGame", 0.77, 0.64, 0.35)
end

-- ---------------------------------------------------------------- at the guild traders

-- Read through the game's own functions, which Awesome Guild Store also answers.
local function TraderPiece(index)
    local link = GetTradingHouseSearchResultItemLink(index, LINK_STYLE_DEFAULT)
    if not link or link == "" or not IsItemLinkPlaceableFurniture(link) then return nil end
    return GetItemLinkItemId(link), link
end

-- A page of offers has come in: point out the found-only pieces you have few or none of, each once per login.
-- Fished, stolen and harvested ones always; the rest from blue up. Luxury furnisher pieces always,
-- however many you keep, and the ones cheaper than he asks come first.
function P.Browse()
    if not HQ.Setup.IsDone() or not HQ.sv.keep or not P.TellsFinds() then return end
    local finds, at = {}, {}
    for i = 1, (GetTradingHouseSearchResultsInfo()) do
        local id, link = TraderPiece(i)
        local kind = id and Found(id)
        local mine = id and HQ.Past.Found(id)
        local gold, _, due, weeks
        if id then gold, _, due, weeks = Luxury(id) end
        local each = id and select(10, GetTradingHouseSearchResultItemInfo(i)) or 0
        if id and not pointed[id] and (kind == "fishing" or kind == "theft" or kind == "harvest"
            or kind and GetItemLinkDisplayQuality(link) >= ITEM_DISPLAY_QUALITY_ARCANE or gold or mine) then
            if at[id] then at[id].each = math.min(at[id].each, each)
            else
                local _, total = Kept(id)
                if total <= LOW or gold then
                    at[id] = { id = id, link = link, kind = kind, mine = mine, gold = gold, due = due, weeks = weeks, each = each, total = total }
                    finds[#finds + 1] = at[id]
                end
            end
        end
    end
    if #finds == 0 then return end
    for _, f in ipairs(finds) do f.bargain = f.gold ~= nil and f.each < f.gold end
    table.sort(finds, function(a, b)
        if a.bargain ~= b.bargain then return a.bargain end
        if a.total ~= b.total then return a.total < b.total end
        if a.each ~= b.each then return a.each < b.each end
        return a.id < b.id
    end)
    -- a piece you once found yourself, at a price worth a remark: that is what he opens with
    local own
    for i = 1, math.min(#finds, FINDS) do
        local f = finds[i]
        if f.mine and f.each >= DEAR and (not own or f.each > own.each) then own = f end
    end
    if own then
        Print(HQ.Say("own" .. HQ.Past.Word(own.mine), { item = zo_strformat("<<1>>", GetItemLinkName(own.link)), gold = ZO_CommaDelimitNumber(zo_round(own.each)) .. " gold" }))
    else Print(HQ.Say("finds")) end
    for i, f in ipairs(finds) do
        pointed[f.id] = true
        if i <= FINDS then
            d("  " .. f.link .. (f.kind and not f.mine and " " .. HOW[f.kind] or "") .. ", " .. ZO_CommaDelimitNumber(zo_round(f.each)) .. " gold each. "
                .. (f.gold and (f.bargain and "|c7FD67FLess than the luxury furnisher,|r who asks " or "The luxury furnisher asks ") .. ZO_CommaDelimitNumber(f.gold) .. ". " or "") .. "We have "
                .. (f.total == 0 and "none." or f.total <= LOW and "only " .. f.total .. "." or f.total .. ".")
                .. (f.mine and " " .. HQ.Past.Words(f.id) or "")
                .. (f.due and P.TellsDue() and f.weeks <= SOON and f.each > f.gold
                    and (f.weeks == 0 and " I would look there first: he may well have it this weekend."
                        or " I would wait: he should have it again around " .. f.due .. ".") or ""))
        end
    end
    if #finds > FINDS then d("  and " .. (#finds - FINDS) .. " more on this page. Point at a piece, and I will tell you.") end
end

function P.Start()
    ZO_PostHook(ItemTooltip, "SetStoreItem", function(tooltip, index) Under(tooltip, (StorePiece(index))) end)
    -- hooked at the first visit, when every other addon has had its turn with this tooltip
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_OPEN_TRADING_HOUSE, function()
        if hooked then return end
        hooked = true
        ZO_PostHook(ItemTooltip, "SetTradingHouseItem", function(tooltip, index) Under(tooltip, (TraderPiece(index)), true) end)
    end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, function(_, kind, result)
        if kind == TRADING_HOUSE_RESULT_SEARCH_PENDING and result == TRADING_HOUSE_RESULT_SUCCESS then zo_callLater(P.Browse, 100) end
    end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_OPEN_STORE, function() zo_callLater(P.Look, 200) end)
end
