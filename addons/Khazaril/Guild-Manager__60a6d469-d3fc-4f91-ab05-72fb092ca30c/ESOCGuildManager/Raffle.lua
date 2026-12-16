-- Guild Manager: raffles. Members buy tickets by depositing gold in the guild bank: a deposit that is
-- a whole number of tickets (2,000 at 1,000 a ticket is 2 tickets) counts, from the raffle's start to
-- its draw. Deposits that look like dues (a whole number of the dues amount in About Us) don't count.
-- Up to 5 prizes: a share of the pot ("50%"), gold ("25k") or an item ("Crown Experience Scroll").
-- The draw picks a random ticket for each prize in order; everyone can see the ticket numbers.

local GM = ESOC_GuildManager
local Raffle = {}
GM.Raffle = Raffle

Raffle.MAX_PRIZES = 5
Raffle.LABEL = "Raffle:"

local function trim(text)
    return (string.gsub(tostring(text or ""), "^%s*(.-)%s*$", "%1"))
end

-- "50%" -> { share = 50 }; "25k" or "25,000 gold" -> { gold = 25000 }; anything else -> { item = text }.
function Raffle.ParsePrize(text)
    text = trim(text)
    if text == "" then return nil end
    local share = string.match(text, "^(%d+)%s*%%")
    if share then
        share = tonumber(share)
        if share and share > 0 and share <= 100 then return { share = share, text = share .. "%" } end
        return nil
    end
    local lower = string.lower(text)
    if string.match(lower, "^[%d,%.]+%s*[km]?%s*g?o?l?d?$") then
        local gold = GM.ParseGold(lower)
        if gold and gold > 0 then return { gold = gold, text = GM.Gold(gold) .. " gold" } end
        return nil
    end
    return { item = text, text = text }
end

-- Prizes from the raffle's typed list, in order.
function Raffle.Prizes(list)
    local prizes = {}
    for _, text in ipairs(list or {}) do
        local prize = Raffle.ParsePrize(text)
        if prize then prizes[#prizes + 1] = prize end
        if #prizes >= Raffle.MAX_PRIZES then break end
    end
    return prizes
end

-- Gold a prize is worth with this pot (items are 0).
function Raffle.PrizeGold(prize, pot)
    if prize.share then return math.floor((pot or 0) * prize.share / 100) end
    return prize.gold or 0
end

-- How a prize reads to members: "18,500 gold (50% of the pot)" or the item's name.
function Raffle.PrizeText(prize, pot)
    if prize.share then
        if pot then return GM.Gold(Raffle.PrizeGold(prize, pot)) .. " gold (" .. prize.share .. "% of the pot)" end
        return prize.share .. "% of the pot"
    end
    return prize.text
end

-- Dues amounts the guild advertises (any line with "dues" in About Us or the Message of the Day).
function Raffle.DuesAmounts(guildId)
    local amounts = {}
    local text = (GM.Safe(GetGuildDescription, guildId) or "") .. "\n" .. (GM.Safe(GetGuildMotD, guildId) or "")
    for line in string.gmatch(text .. "\n", "(.-)\n") do
        if string.find(string.lower(line), "dues", 1, true) then
            for number in string.gmatch(line, "%d[%d,]*%.?%d*%s*[kKmM]?") do
                local amount = GM.ParseGold(number)
                if amount and amount >= 100 then amounts[#amounts + 1] = amount end
            end
        end
    end
    return amounts
end

-- Every deposit in the raffle's time, split into tickets and the ones that don't count.
-- Returns { entries, skipped, total, pot, holders }; entries carry first and last ticket numbers.
function Raffle.Tickets(guildId, raffle)
    local guild = GM.Guild(guildId)
    raffle = raffle or guild.raffle
    local result = { entries = {}, skipped = {}, total = 0, pot = 0, holders = {} }
    if not raffle then return result end
    local dues = Raffle.DuesAmounts(guildId)
    local list = {}
    for id, d in pairs(guild.deposits) do
        if d.t >= raffle.start and d.t <= raffle.drawAt then list[#list + 1] = { id = id, t = d.t, name = d.name, amount = d.amount } end
    end
    table.sort(list, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return a.id < b.id
    end)
    for _, d in ipairs(list) do
        local why
        if d.amount % raffle.price ~= 0 then
            why = "not a whole number of tickets"
        else
            for _, amount in ipairs(dues) do
                if amount >= raffle.price and d.amount % amount == 0 then why = "a dues amount" break end
            end
            if not why and raffle.maxTickets and raffle.maxTickets > 0 and math.floor(d.amount / raffle.price) > raffle.maxTickets then
                why = "more than " .. raffle.maxTickets .. " tickets"
            end
        end
        if why then
            d.why = why
            result.skipped[#result.skipped + 1] = d
        else
            d.tickets = math.floor(d.amount / raffle.price)
            d.first = result.total + 1
            d.last = result.total + d.tickets
            result.total = d.last
            result.pot = result.pot + d.amount
            result.entries[#result.entries + 1] = d
            local key = string.lower(d.name)
            result.holders[key] = (result.holders[key] or 0) + d.tickets
        end
    end
    return result
end

-- Who holds a ticket number.
function Raffle.Holder(tickets, number)
    for _, d in ipairs(tickets.entries) do
        if number >= d.first and number <= d.last then return d.name end
    end
    return nil
end

-- The day 'days' from now at the draw hour (UTC).
function Raffle.DrawTime(now, days, hour)
    return (math.floor(now / 86400) + days) * 86400 + (hour or 20) * 3600
end

-- Starts a new raffle with the guild's raffle settings. Returns ok, message.
function Raffle.Start(guildId)
    local guild = GM.Guild(guildId)
    local setup = guild.raffleSetup
    local current = guild.raffle
    if current and not current.drawn and not current.cancelled then
        return false, "a raffle is already running. Draw it or cancel it first."
    end
    local prizes = Raffle.Prizes(setup.prizes)
    if #prizes == 0 then return false, "add at least one prize first." end
    local shares = 0
    for _, prize in ipairs(prizes) do shares = shares + (prize.share or 0) end
    if shares > 100 then return false, "the prizes add up to more than 100% of the pot." end
    if not setup.price or setup.price <= 0 then return false, "set a ticket price first." end
    if current then
        table.insert(guild.past, 1, current)
        while #guild.past > 10 do table.remove(guild.past) end
    end
    local now = GM.Now()
    guild.raffleNumber = (guild.raffleNumber or 0) + 1
    guild.raffle = {
        number = guild.raffleNumber, start = now,
        drawAt = Raffle.DrawTime(now, setup.days or 7, setup.drawHour or 20),
        price = setup.price, maxTickets = setup.maxTickets or 100, onePrizeEach = setup.onePrizeEach ~= false,
        prizes = prizes, winners = {},
    }
    GM.Log(guild, "raffle " .. guild.raffleNumber .. " started, draw " .. GM.TimeText(guild.raffle.drawAt))
    return true, "raffle started. Draw " .. GM.TimeText(guild.raffle.drawAt) .. "."
end

function Raffle.Cancel(guildId)
    local guild = GM.Guild(guildId)
    if not guild.raffle or guild.raffle.drawn then return false, "there's no raffle running." end
    guild.raffle.cancelled = true
    GM.Log(guild, "raffle " .. guild.raffle.number .. " cancelled")
    return true, "raffle cancelled. Ticket gold stays in the guild bank; refund it by hand if you need to."
end

function Raffle.Running(guild)
    local r = guild.raffle
    return r ~= nil and not r.drawn and not r.cancelled
end

-- Draws a winner for every prize. random(n) returns 1..n (math.random by default). Returns ok, message.
function Raffle.Draw(guildId, random)
    local guild = GM.Guild(guildId)
    local raffle = guild.raffle
    if not Raffle.Running(guild) then return false, "there's no raffle to draw." end
    if GM.History.CanRead(guildId) and not GM.History.loaded[guildId] then
        return false, "the guild bank history hasn't loaded yet. Open the raffle screen first."
    end
    local tickets = Raffle.Tickets(guildId, raffle)
    if tickets.total == 0 then return false, "nobody has bought a ticket yet." end
    if not random then
        pcall(math.randomseed, GM.Now() + (GM.Safe(GetGameTimeMilliseconds) or 0))
        random = math.random
    end
    local won = {}
    raffle.winners = {}
    for index, prize in ipairs(raffle.prizes) do
        local name, number
        for _ = 1, 500 do
            number = random(tickets.total)
            name = Raffle.Holder(tickets, number)
            if not (raffle.onePrizeEach and won[string.lower(name)]) then break end
            name = nil
        end
        if not name then break end -- everyone with a ticket has already won
        won[string.lower(name)] = true
        raffle.winners[#raffle.winners + 1] = {
            name = name, ticket = number, prize = index,
            gold = Raffle.PrizeGold(prize, tickets.pot), item = prize.item, paid = false,
        }
    end
    raffle.drawn = GM.Now()
    raffle.total, raffle.pot = tickets.total, tickets.pot
    local parts = {}
    for _, w in ipairs(raffle.winners) do parts[#parts + 1] = w.name .. " (ticket " .. w.ticket .. ")" end
    GM.Log(guild, "raffle " .. raffle.number .. " drawn from " .. tickets.total .. " tickets: " .. table.concat(parts, ", "))
    return true, "drawn! " .. table.concat(parts, ", ")
end

function Raffle.WinnerPrize(raffle, w)
    if w.item then return w.item end
    return GM.Gold(w.gold) .. " gold"
end

-- The line for the Message of the Day and guild chat.
function Raffle.Line(guildId)
    local guild = GM.Guild(guildId)
    local raffle = guild.raffle
    if not raffle or raffle.cancelled then return nil end
    if raffle.drawn then
        local parts = {}
        for _, w in ipairs(raffle.winners) do parts[#parts + 1] = w.name .. " won " .. Raffle.WinnerPrize(raffle, w) end
        return Raffle.LABEL .. " " .. table.concat(parts, ", ") .. " (" .. GM.Plural(raffle.total or 0, "ticket") .. "). Congratulations!"
    end
    local tickets = Raffle.Tickets(guildId, raffle)
    local prizes = {}
    for _, prize in ipairs(raffle.prizes) do prizes[#prizes + 1] = Raffle.PrizeText(prize) end
    return Raffle.LABEL .. " " .. GM.Gold(raffle.price) .. " gold a ticket, deposit it in the guild bank"
        .. (raffle.maxTickets and raffle.maxTickets > 0 and (" (up to " .. raffle.maxTickets .. " per deposit)") or "")
        .. ". Prizes: " .. table.concat(prizes, ", ") .. ". Pot so far " .. GM.Gold(tickets.pot)
        .. ". Draw " .. GM.TimeText(raffle.drawAt) .. "."
end

-- Gold I'm carrying.
local function myGold()
    return GM.Safe(GetCurrencyAmount, CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0
end

-- The next winner whose prize hasn't been sent.
function Raffle.NextUnpaid(guild)
    local raffle = guild.raffle
    if not raffle or not raffle.drawn then return nil end
    for _, w in ipairs(raffle.winners) do
        if not w.paid then return w end
    end
    return nil
end

-- Mails the next prize: gold from what I'm carrying, or the item from my backpack. callback(ok, message).
function Raffle.SendNext(guildId, callback)
    local guild = GM.Guild(guildId)
    local w = Raffle.NextUnpaid(guild)
    if not w then return callback(false, "every prize has been sent.") end
    if GM.Mail.Busy() then return callback(false, "a mail is still being sent, try again in a moment.") end
    local options = {}
    if w.item then
        local item = GM.Mail.FindItem(w.item)
        if not item then return callback(false, "put '" .. w.item .. "' in your backpack first (it can't be bound).") end
        options.item = item
    else
        if myGold() < w.gold then
            return callback(false, "you need " .. GM.Gold(w.gold) .. " gold on you. Withdraw it from the guild bank first.")
        end
        options.money = w.gold
    end
    local guildName = guild.name or "Guild"
    local subject = guildName .. " raffle: you won!"
    local body = "Congratulations! Your ticket " .. w.ticket .. " won " .. Raffle.WinnerPrize(guild.raffle, w)
        .. " in raffle " .. guild.raffle.number .. ". Thanks for supporting the guild."
    GM.Mail.Send(w.name, subject, body, function(ok, reason)
        if ok then
            w.paid = GM.Now()
            GM.Log(guild, "raffle prize sent to " .. w.name .. ": " .. Raffle.WinnerPrize(guild.raffle, w))
            callback(true, "prize sent to " .. w.name .. ".")
        else
            GM.Log(guild, "couldn't send " .. w.name .. "'s prize: " .. tostring(reason))
            callback(false, "couldn't send " .. w.name .. "'s prize: " .. tostring(reason))
        end
    end, options)
end

-- For a prize handed over another way.
function Raffle.MarkSent(guildId)
    local guild = GM.Guild(guildId)
    local w = Raffle.NextUnpaid(guild)
    if not w then return false, "every prize has been sent." end
    w.paid = GM.Now()
    GM.Log(guild, "raffle prize for " .. w.name .. " marked as handed over")
    return true, w.name .. "'s prize marked as handed over."
end
