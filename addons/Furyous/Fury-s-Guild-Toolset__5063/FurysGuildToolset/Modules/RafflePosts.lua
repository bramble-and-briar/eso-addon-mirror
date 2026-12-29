-- Raffle, posts for guild chat and Discord. The addon can't send chat: each part goes in the guild chat box
-- and you press Enter.

local GT = FurysGuildToolset
local U = GT.Util
local Raffle = GT.Raffle
local Slot, NiceLeft, TicketsWord = Raffle.Slot, Raffle.NiceLeft, Raffle.TicketsWord
local HeldText = Raffle.HeldText

local MAX_CHAT = 350

local function SplitParts(header, entries, closing)
    local parts, line = {}, header
    for _, entry in ipairs(entries) do
        local sep = (line == "") and "" or " "
        if #line + #sep + #entry > MAX_CHAT then
            if line ~= "" then parts[#parts + 1] = line end
            line, sep = "", ""
        end
        line = line .. sep .. entry
    end
    if closing then
        if #line + #closing + 1 <= MAX_CHAT then line = line .. " " .. closing
        else parts[#parts + 1] = line; line = closing end
    end
    parts[#parts + 1] = line
    return parts
end

-- Prizes: one per line or separated by ";". The first goes to the winner of draw 1, and so on. A
-- single prize is everyone's prize.
function Raffle:Prizes(r)
    local list = {}
    for raw in string.gmatch(r.prize or "", "[^;\n]+") do
        local prize = zo_strtrim(raw)
        if prize ~= "" then list[#list + 1] = prize end
    end
    return list
end

function Raffle:PrizeFor(r, slot)
    local list = self:Prizes(r)
    if #list == 1 then return list[1] end
    return list[slot]
end

-- The raffle's name in posts: its prize, "4 prizes", or "the raffle".
function Raffle:PrizeText(r)
    local list = self:Prizes(r)
    if #list == 1 then return list[1] end
    if #list > 1 then return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_PRIZES_N), #list) end
    return GetString(SI_FURYSGUILDTOOLSET_OUT_THE_RAFFLE)
end

-- "1) A, 2) B" for posts.
function Raffle:PrizeListText(r)
    local list, parts = self:Prizes(r), {}
    for i, prize in ipairs(list) do parts[#parts + 1] = string.format("%d) %s", i, prize) end
    return table.concat(parts, ", ")
end

function Raffle:SetPrizes(r, text)
    text = zo_strtrim(text or "")
    local changed = text ~= (r.prize or "")   -- only a changed list sets the number of winners
    self:SetValue(r, "prize", text)
    local count = #self:Prizes(r)
    if changed and count > 1 and count ~= r.winners then
        r.winners = math.min(20, count)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_PRIZES_LISTED_SO_THE_NUMBER_OF), self:Tag(r), count, r.winners)
    end
end

-- How to buy, for posts. With another raffle selling at the same time, says exactly what makes
-- a payment count for this one.
function Raffle:Ways(r)
    local ways = {}
    if r.useBank and r.guildId ~= 0 then
        ways[#ways + 1] = string.format(self:Shares(r, false) and GetString(SI_FURYSGUILDTOOLSET_OUT_WAY_BANK_EXACT)
            or GetString(SI_FURYSGUILDTOOLSET_OUT_WAY_BANK), U.GuildName(r.guildId))
    end
    if r.useMail then
        local word = zo_strtrim(r.mailSubject or "")
        ways[#ways + 1] = word ~= "" and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WAY_MAIL_SUBJECT), GetDisplayName(), word)
            or string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WAY_MAIL), GetDisplayName())
    end
    return ways
end

-- "A or B" for posts.
function Raffle:WaysText(r)
    return table.concat(self:Ways(r), " " .. GetString(SI_FURYSGUILDTOOLSET_OUT_OR) .. " ")
end

function Raffle:Rules(r)
    local id = r.winners == 1 and SI_FURYSGUILDTOOLSET_OUT_RULES_1
        or (r.oneWin and SI_FURYSGUILDTOOLSET_OUT_RULES_N_ONE_WIN or SI_FURYSGUILDTOOLSET_OUT_RULES_N)
    local rules = string.format(GetString(id), r.winners)
    if r.maxTickets > 0 then
        rules = rules .. " " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_UP_TO), r.maxTickets)
    end
    return rules
end

function Raffle:AnnounceParts(r)
    local start, finish = self:StartTime(r), self:EndTime(r)
    local now = GetTimeStamp()
    local when
    if now < start then
        when = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SALES_OPEN_IN), NiceLeft(start - now), NiceLeft(finish - start))
    else
        when = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SALES_END_IN), NiceLeft(finish - now))
    end
    local head = #self:Prizes(r) > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_HEAD_PRIZES), self:PrizeListText(r))
        or string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_HEAD_PRIZE), self:PrizeText(r))
    -- Short wording, so the announcement with its totals fits one chat message. Each sentence is its
    -- own entry: if long prizes push it over, it splits between sentences.
    local entries = {
        head,
        string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_TICKETS_ARE), U.FormatGold(r.price), self:WaysText(r), U.FormatGold(r.price)),
        when,
        self:Rules(r),
    }
    -- The running totals go out with the announcement.
    if self:GetTally(r).total > 0 then
        entries[#entries + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SO_FAR), self:TotalsText(r))
    end
    return SplitParts("", entries, GetString(SI_FURYSGUILDTOOLSET_OUT_GOOD_LUCK))
end

function Raffle:Buyers(r)
    local buyers = 0
    for _, b in ipairs(self:GetTally(r).list) do if b.tickets > 0 then buyers = buyers + 1 end end
    return buyers
end

-- The running totals: "705 tickets, 14 buyers, 680,000g". Tickets are those in the draw (bought or
-- given by hand), buyers are the people holding at least one, and the gold is everything paid for this
-- raffle. After the draw, tickets is the number drawn from.
function Raffle:TotalsText(r)
    local tally = self:GetTally(r)
    local tickets = r.draw and r.draw.total or tally.total
    local buyers = self:Buyers(r)
    local buyersText = string.format(buyers == 1 and GetString(SI_FURYSGUILDTOOLSET_OUT_BUYERS_1)
        or GetString(SI_FURYSGUILDTOOLSET_OUT_BUYERS_N), LibFury.Num(buyers))
    return string.format("%s, %s, %s", TicketsWord(tickets), buyersText, U.FormatGold(tally.gold))
end

function Raffle:ResultParts(r)
    local draw = r.draw
    local header = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_DRAW_HEADER), self:PrizeText(r), self:TotalsText(r))
    local entries = {}
    for _, res in ipairs(draw.results) do
        if res.void then
            entries[#entries + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_DRAW_VOID), res.n, res.who)
        else
            entries[#entries + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_DRAW_WIN), res.n, res.ticket, res.who, HeldText(res),
                self:ForPrize(r, res), res.replaces and (", " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_REPLACING), res.replaces))
                    or "")
        end
    end
    return SplitParts(header, entries, GetString(SI_FURYSGUILDTOOLSET_OUT_CONGRATS))
end

-- Discord
-- The same posts as several lines with Discord's **bold**, shown in the copy window.

function Raffle:ShowCopy(text, what)
    local Report = GT.Report
    Report.exportParts = { text }
    Report.exportTitles = nil
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_IN_THE_COPY_WINDOW_CLICK), what)
end

function Raffle:DiscordAnnounce(r)
    local lines = { string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_TITLE), self:PrizeText(r)) }
    local list = self:Prizes(r)
    if #list > 1 then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_OUT_D_PRIZES)
        for i, prize in ipairs(list) do lines[#lines + 1] = string.format("%d. %s", i, prize) end
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_TICKETS),
        U.FormatGold(r.price), self:WaysText(r), U.FormatGold(r.price))
    -- Discord shows <t:...> timestamps in each reader's own time zone.
    local finish = self:EndTime(r)
    if GetTimeStamp() < self:StartTime(r) then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_OPEN), self:StartTime(r), finish)
    else
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_END), finish, finish)
    end
    lines[#lines + 1] = self:Rules(r) .. " " .. GetString(SI_FURYSGUILDTOOLSET_OUT_GOOD_LUCK)
    -- Who has tickets so far, so buyers can see theirs were counted.
    local tally = self:GetTally(r)
    if tally.total > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_SO_FAR), self:TotalsText(r))
        for _, b in ipairs(tally.list) do
            if b.tickets > 0 then
                lines[#lines + 1] = string.format("%s: %d (%s)", b.who, b.tickets, Raffle.NumbersText(b.ranges))
            end
        end
    end
    return table.concat(lines, "\n")
end

function Raffle:DiscordResults(r)
    local draw = r.draw
    local lines = { string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_RESULTS), self:PrizeText(r)), self:TotalsText(r) .. ".", "" }
    for _, res in ipairs(draw.results) do
        local prize = self:PrizeFor(r, Slot(res))
        if res.void then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_VOID), res.n, res.who)
        else
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_WIN), res.n, res.who,
                (#self:Prizes(r) > 1 and prize) and (" " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_WINS), prize)) or "",
                    res.ticket, HeldText(res),
                res.replaces and (", " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_REPLACING), res.replaces)) or "")
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_OUT_CONGRATS)
    return table.concat(lines, "\n")
end

function Raffle:Discord(r)
    local status = self:Status(r)
    if status == "drawn" then
        self:ShowCopy(self:DiscordResults(r), GetString(SI_FURYSGUILDTOOLSET_THE_WINNERS_POST))
    elseif self:HasSource(r) and (status == "selling" or status == "scheduled") then
        self:ShowCopy(self:DiscordAnnounce(r), GetString(SI_FURYSGUILDTOOLSET_THE_RAFFLE_ANNOUNCEMENT))
    end
end

-- With a guild: into that guild's chat box. Without one: in the copy window, to paste anywhere
-- (Discord, a group chat).
function Raffle:Post(r, parts)
    local guildId = r.guildId
    if guildId ~= 0 and U.IsPlayerInGuild(guildId) then
        GT:GetModule("trader"):PostToGuild(guildId, parts)
        return
    end
    local Report = GT.Report
    Report.exportParts = { table.concat(parts, "\n") }
    Report.exportTitles = nil
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_RAFFLE_GUILD_IS_SET_SO))
end

function Raffle:Announce(r)
    local status = self:Status(r)
    if status ~= "scheduled" and status ~= "selling" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_START_TICKET_SALES_FIRST_OR_SET))
        return
    end
    if not self:HasSource(r) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CHOOSE_HOW_TICKETS_ARE_BOUGHT_IN_2))
        return
    end
    self:Post(r, self:AnnounceParts(r))
end

function Raffle:PostResults(r)
    self:Post(r, self:ResultParts(r))
end
