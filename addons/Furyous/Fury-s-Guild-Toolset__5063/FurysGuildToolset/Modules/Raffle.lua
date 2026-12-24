-- Raffle: sells raffle tickets for gold deposited into a guild bank and/or mailed to you, then
-- draws the winners. The guild is optional, so groups that aren't guilds (housing, fashion)
-- can run a mail-only raffle.
--
-- Tickets: the amount alone decides (Albert, 1.6.1). Every gold deposit into the raffle guild's
-- bank, and every mail with gold attached (optionally only with a word in the subject), between
-- the start and the end of the sale buys amount / ticket price tickets, rounded down. The
-- remainder of each payment is dropped, not carried over, and plain donations buy tickets too.
-- Tickets per person stop at the optional cap. Unused gold is shown as "Not used".
-- Tickets can also be added or removed by hand (right-click a row, or /gt raffle add).
-- Gold mailed to you and then deposited by you counts once, for the sender (1.29.0, see Routing).
--
-- Several raffles at once (1.9.0): each raffle has its own settings, sale, draw and posts.
-- A payment that only one raffle could take counts for it as above. When two or more raffles
-- could take it (same guild bank, or both take mail, and both selling at that moment):
--   mail counts for the raffle whose subject keyword is in the mail's subject;
--   a bank deposit counts for the raffle whose ticket price it is an exact multiple of
--   (so give each raffle an odd price: 1,001g, 1,003g, ...).
-- Anything still unclear (no match, or several) goes to the Unassigned list instead of being
-- dropped; you right-click it there to count it for a raffle or ignore it. When a raffle's
-- winners are drawn, every payment it counted is locked to it, so later raffles can't move it.
--
-- Bank deposits come from LibHistoire through the raffle's own reader, so the first time the
-- raffle is turned on it reads the whole look-back period, and every deposit is kept for
-- 45 days. A raffle can start in the past and still count every deposit since its start.
-- Mail: the game only lists your mail while the mailbox is open, so every time you open it,
-- each mail with gold attached is recorded once (by mail id) with the time it arrived. The
-- draw waits until you have opened the mailbox after the sale ended.
--
-- The draw numbers the tickets 1..N (buyers in order of their first deposit), then picks a
-- random ticket for each prize. With one win per person, tickets of earlier winners are
-- skipped. Results are put in the guild chat box for you to press Enter; nothing is sent
-- automatically.

local GT = FurysGuildToolset
local U = GT.Util
local T = GT.Theme

local Raffle = GT:RegisterModule("raffle", {})
GT.Raffle = Raffle

Raffle.historyReader = "raffle"   -- own LibHistoire reader and saved position (see Core/History.lua)

local KEEP_DAYS = 45
local DRAW_DELAY_S = 60           -- wait this long after the sale ends for late history events
local MAX_CHAT = 350
local UPDATE_NAME = "FurysGuildToolset_Raffle"
local COLLIDE_TICKETS = 100       -- warn when two prices share a multiple at or below this many tickets

-- Which prize a draw result is for: its own slot, or the draw number for results from before 1.7.0.
local function Slot(res) return res.slot or res.n end

-- One raffle's settings and state. Each raffle in sv.raffles is a table like this.
local RAFFLE_DEFAULTS = {
    id = 0,             -- set when the raffle is made; never reused
    name = "",          -- optional; blank = its prize
    guildId = 0,        -- 0 = no guild (mail-only raffle)
    useBank = true,     -- guild bank gold deposits buy tickets
    useMail = false,    -- gold mailed to you buys tickets
    mailSubject = "",   -- keyword: a mail counts only if its subject contains this (blank = any gold mail)
    prize = "",
    price = 1000,
    winners = 1,
    maxTickets = 0,     -- 0 = no limit
    oneWin = true,
    startText = "",     -- "YYYY-MM-DD HH:MM" local time; blank = when you click Start sales now
    hours = 72,
    -- startedAt, endedAt: set by Start sales now / End sales now
    -- adjust = { [name] = tickets added (+) or removed (-) by hand }
    -- excluded = { [name] = true }: left out of the draw
    -- changes = { { ts =, who =, text = } }: every change made by hand
    -- confirmed = { [name] = { n = tickets confirmed, ts =, how = } }: ticket confirmations (1.34.44)
    -- draw = { ts =, total =, results = { { n =, ticket =, who =, from =, to =, tickets =, void =, slot = } } }
}
local RAFFLE_TABLES = { "adjust", "excluded", "changes", "confirmed" }

Raffle.defaults = {
    enabled = false,        -- every feature starts turned off on a new install (Albert, 1.3.0)
    buyNotice = false,      -- chat line when someone buys tickets
    deposits = {},          -- { g =, id =, ts =, who =, amt =, src = "mail" or nil, subj =, got = } bank deposits and gold mails, kept KEEP_DAYS
    raffles = {},           -- the raffles, each like RAFFLE_DEFAULTS (1.9.0; before that one sv.raffle)
    current = 0,            -- id of the raffle shown on the tab and in the settings
    nextId = 1,
    assign = {},            -- [payment key] = raffle id, or "ignore": decided by hand from the Unassigned list
    locked = {},            -- [payment key] = raffle id: counted by a raffle whose winners are drawn
    mailCheckedAt = 0,      -- last time the mailbox was read
    past = {},              -- finished raffles (last 20)
    show = false,           -- 1.34.0: draw show (countdown and winner reveal on screen)
    showCountdown = 5,      -- seconds of countdown before each winner
    showSpin = 4,           -- seconds of names spinning before each winner
    showSound = true,       -- sounds during the draw show
    showFull = false,       -- 1.34.63: the draw show opens in full screen (for streaming)
    soonAlert = false,      -- 1.34.36: a pop-up when ticket sales are about to end (off until turned on)
    soonHours = 12,         -- "ending soon" is the last this many hours (also the Command Center tile)
    confirm = false,        -- 1.34.44: ticket confirmation mails (off until turned on)
    confirmMode = "link",   -- when a payment arrives: "button" (nothing), "link" (chat link) or "auto" (send it)
    confirmSince = 0,       -- "auto" only mails for payments after this time (when it was picked)
    confirmSubject = "",    -- empty = the built-in subject (CONFIRM_SUBJECT, in your game language)
    confirmBody = "",       -- empty = the built-in text (CONFIRM_BODY)
}

function Raffle.SeenKey(d)
    if d.src == "mail" then return "mail:" .. d.id end
    return d.g .. ":" .. tostring(d.id)
end

local function FillRaffle(r)
    -- 1.29.0: gold mailed to you and then deposited by you counts once (see Raffle:Routing).
    -- A raffle whose winners were drawn before 1.29.0 keeps the count it was drawn with.
    if r.passMail == nil then r.passMail = (r.draw == nil) end
    for key, value in pairs(RAFFLE_DEFAULTS) do
        if r[key] == nil then r[key] = value end
    end
    for _, key in ipairs(RAFFLE_TABLES) do
        if r[key] == nil then r[key] = {} end
    end
    return r
end

function Raffle:MakeRaffle(copyFrom)
    local sv = self.sv
    local r = { id = sv.nextId }
    sv.nextId = sv.nextId + 1
    if copyFrom then
        for _, key in ipairs({ "guildId", "useBank", "useMail", "price", "maxTickets", "oneWin", "hours" }) do r[key] = copyFrom[key] end
    end
    -- 1.20.0: new raffles number tickets in the order they were bought. Raffles made before
    -- have no numbering field. Since 1.20.1 every raffle keeps the numbers it has handed out (KeepNumbers).
    r.numbering = "time"
    r.hand = {}
    return FillRaffle(r)
end

function Raffle:Initialize(sv)
    self.sv = sv
    -- 1.6.1: the amount alone decides, so mails no longer need "raffle" in the subject (1.6.0's default).
    if (sv.settingsVersion or 1) < 2 and sv.raffle and sv.raffle.mailSubject == "raffle" then sv.raffle.mailSubject = "" end
    -- 1.9.0: one raffle (sv.raffle) became a list of raffles (sv.raffles).
    if sv.raffle then
        local r = sv.raffle
        sv.raffle = nil
        sv.mailCheckedAt = r.mailCheckedAt or 0
        r.mailCheckedAt = nil
        r.id = sv.nextId
        sv.nextId = sv.nextId + 1
        table.insert(sv.raffles, 1, r)
    end
    sv.settingsVersion = 3
    self.freeTop = {}
    for _, r in ipairs(sv.raffles) do
        local running = r.passMail == nil and r.issued ~= nil
        FillRaffle(r)
        -- A raffle that was already running when 1.29.0 arrived: see KeepNumbers.
        if running and r.passMail then self.freeTop[r.id] = true end
    end
    if #sv.raffles == 0 then sv.raffles[1] = self:MakeRaffle() end
    if not self:ById(sv.current) then sv.current = sv.raffles[1].id end

    self.seen = {}
    for _, d in ipairs(sv.deposits) do self.seen[Raffle.SeenKey(d)] = true end
    self.lastStatus = {}
    self.view = "raffle"   -- or "unassigned"
    self:Prune()
    self:RegisterTab()
    if sv.enabled then
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 1000, function() self:Tick() end)
        EVENT_MANAGER:RegisterForEvent(UPDATE_NAME, EVENT_MAIL_INBOX_UPDATE, function() self:ScanMail() end)
        EVENT_MANAGER:RegisterForEvent(UPDATE_NAME, EVENT_MAIL_OPEN_MAILBOX, function() self:ScanMail() end)
        EVENT_MANAGER:RegisterForEvent(UPDATE_NAME, EVENT_MAIL_READABLE, function(_, mailId) self:OnMailReadable(mailId) end)
        -- 1.6.2: also record a mail right before its gold is taken, so taking the gold always counts.
        ZO_PreHook("TakeMailAttachedMoney", function(mailId) self:BeforeTakeGold(mailId) end)
        ZO_PreHook("TakeMailAttachments", function(mailId) self:BeforeTakeGold(mailId) end)
        -- 1.34.44: ticket confirmations opened in the mail window count once the server takes them.
        ZO_PreHook("SendMail", function(to) self:OnSendMail(to) end)
        EVENT_MANAGER:RegisterForEvent(UPDATE_NAME, EVENT_MAIL_SEND_SUCCESS, function(_, playerName) self:OnMailSent(playerName) end)
        self:ConfirmSoon()
    end
end

-- How far back payments are still wanted: KEEP_DAYS, or the start of a raffle that began
-- earlier and is not drawn yet.
-- 2026.12.23.04 (full review B10): a drawn raffle left in the list no longer counts here. It
-- kept every gold deposit of every ticked guild for ever, and the saved file kept growing.
function Raffle:KeepFrom()
    local cutoff = GetTimeStamp() - KEEP_DAYS * 86400
    for _, r in ipairs(self.sv.raffles) do
        local start = self:StartTime(r)
        if start and start < cutoff and not r.draw then cutoff = start end
    end
    return cutoff
end

-- A payment older than KEEP_DAYS stays only while a raffle in the list still needs it: it
-- counts for one (also locked to a drawn raffle, or assigned by hand), or it still waits on the
-- Unassigned list with a reason.
function Raffle:Prune()
    local sv = self.sv
    local cutoff = GetTimeStamp() - KEEP_DAYS * 86400
    local kept = {}
    for _, d in ipairs(sv.deposits) do
        local keep = d.ts >= cutoff
        if not keep then
            local r, why = self:Route(d)
            keep = r ~= nil or why ~= nil
        end
        if keep then kept[#kept + 1] = d else self.seen[Raffle.SeenKey(d)] = nil end
    end
    sv.deposits = kept
    for _, list in ipairs({ sv.assign, sv.locked }) do
        local gone = {}
        for key in pairs(list) do if not self.seen[key] then gone[#gone + 1] = key end end
        for _, key in ipairs(gone) do list[key] = nil end
    end
end

-- Raffles ---------------------------------------------------------------------------

function Raffle:ById(id)
    for _, r in ipairs(self.sv.raffles) do
        if r.id == id then return r end
    end
end

function Raffle:Cur()
    return self:ById(self.sv.current) or self.sv.raffles[1]
end

-- Ticket counts, routing and the Unassigned list are worked out again after any change.
function Raffle:Dirty()
    self.routing = nil
    self.tallies = nil
end

function Raffle:Multi()
    return #self.sv.raffles > 1
end

-- The raffle's name in your lists: the name you gave it, its prize, or "Raffle 3".
function Raffle:Name(r)
    local name = zo_strtrim(r.name or "")
    if name ~= "" then return name end
    local list = self:Prizes(r)
    if #list == 1 then return list[1] end
    if #list > 1 then return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_PRIZE_AND_MORE), list[1], #list - 1) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_RAFFLE_N), r.id)
end

-- "Raffle: " in chat lines, or "Raffle (name): " when several raffles exist.
function Raffle:Tag(r)
    if self:Multi() then return string.format(GetString(SI_FURYSGUILDTOOLSET_RAFFLE), self:Name(r)) end
    return GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2)
end

function Raffle:Show(r)
    self.sv.current = r.id
    self.view = "raffle"
    GT.Report:Show("raffle")
    GT.Report:RefreshIfShown()
end

-- History -------------------------------------------------------------------------

function Raffle:GetHistoryCategories()
    if not self.sv.enabled then return {} end
    return { GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }
end

-- 1.34.47: history is read only in ticked guilds. A raffle that takes bank deposits needs
-- its guild's bank gold history too, ticked or not.
function Raffle:WantsHistoryGuild(guildId)
    for _, r in ipairs(self.sv.raffles) do
        if r.useBank and r.guildId == guildId then return true end
    end
    return false
end

function Raffle:OnHistoryEvent(guildId, category, info, isLive)
    if info.currencyType ~= CURT_MONEY or info.eventType ~= GUILD_HISTORY_BANKED_CURRENCY_EVENT_DEPOSITED then return end
    local key = guildId .. ":" .. tostring(info.eventId)
    if self.seen[key] then return end
    self.seen[key] = true
    -- got (2026.12.21.08): when this addon first saw it, so a deposit that came in after a draw can be told apart.
    local d = { g = guildId, id = info.eventId, ts = info.timestampS, got = GetTimeStamp(), who = info.displayName, amt = info.amount }
    table.insert(self.sv.deposits, d)
    self:Dirty()
    self:ConfirmSoon()
    if isLive then
        local r, why = self:Route(d)
        local passed = r and self:Routing().passed[d]
        if passed then
            U.Tell("raffle", "minor", GetString(SI_FURYSGUILDTOOLSET_OF_YOUR_DEPOSIT_IS_TICKET_GOLD), self:Tag(r),
                U.FormatGold(passed), U.FormatGold(d.amt))
        end
        if r and self.sv.buyNotice then
            local buyer = self:GetTally(r).byName[d.who]
            if buyer then
                U.Tell("raffle", "minor", GetString(buyer.tickets == 1 and SI_FURYSGUILDTOOLSET_DEPOSITED_AND_NOW_HAS_1_TICKET or SI_FURYSGUILDTOOLSET_DEPOSITED_AND_NOW_HAS_N_TICKETS), self:Tag(r), d.who, U.FormatGold(d.amt), buyer.tickets)
            end
        elseif why then
            U.Tell("raffle", "imp", GetString(SI_FURYSGUILDTOOLSET_RAFFLE_DEPOSITED_BUT_IT_S_UNCLEAR), d.who, U.FormatGold(d.amt), why)
        end
        GT.Report:RefreshIfShown()
    end
end

function Raffle:OnHistoryCaughtUp()
    self:Dirty()
    self:ConfirmSoon()
    GT.Report:RefreshIfShown()
    self:StartGapCheck()
end

-- 2026.12.09.01 gap check (Albert): a LibHistoire reset can leave a stretch of bank gold
-- history the raffle's reader never gets (see Modules/EventLog.lua). Once the raffle's reader
-- has caught up, the shared gap check in Core/History.lua (2026.12.10.02) reads the game's own
-- saved history (no server requests) of each guild a raffle takes bank deposits in, back to the
-- oldest deposit kept, and hands over the deposits the raffle is missing.
Raffle.gapId = "raffle"
Raffle.gapCategories = { GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }

function Raffle:StartGapCheck()
    if self.gapCheckStarted or not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY, nil, self.historyReader) then return end
    self.gapCheckStarted = true
    self.gapSkip = {}   -- this session: gold events that aren't deposits, so they aren't looked at again
    GT.History:GapStart(self)
end

function Raffle:GapWants(guildId, category)
    if not self:WantsHistoryGuild(guildId) then return nil end
    return self:KeepFrom()
end

function Raffle:GapSkip(guildId, category, eventId)
    local key = guildId .. ":" .. tostring(eventId)
    return self.seen[key] or self.gapSkip[key]
end

function Raffle:GapHandle(guildId, category, info)
    local key = guildId .. ":" .. tostring(info.eventId)
    -- 2026.12.09.06: only a deposit a raffle that is still selling (or closed, not yet drawn)
    -- could take. One for no raffle changes nothing; one for a raffle already drawn would change
    -- its ticket numbers after the draw.
    local candidates = self:Candidates({ g = guildId, ts = info.timestampS, who = info.displayName })
    local open = #candidates > 0
    for _, r in ipairs(candidates) do
        if not self:CanConfirm(r) then open = false end
    end
    if open then self:OnHistoryEvent(guildId, category, info, false) end
    if self.seen[key] then return true end
    self.gapSkip[key] = true
    return false
end

function Raffle:GapDone(added)
    U.Tell("raffle", "minor", GetString(added == 1 and SI_FURYSGUILDTOOLSET_RAFFLE_GAP_CHECK_1_DEPOSIT_ADDED or SI_FURYSGUILDTOOLSET_RAFFLE_GAP_CHECK_N_DEPOSITS_ADDED), added)
    self:Dirty()
    self:ConfirmSoon()
    GT.Report:RefreshIfShown()
end

function Raffle:IsCaughtUp(r)
    if not r.useBank or r.guildId == 0 then return true end
    return GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY, r.guildId, self.historyReader)
end

-- Mail ----------------------------------------------------------------------------

-- Records one mail with gold attached, once (by mail id): not system mail, not returned, not
-- cash on delivery. money/cod come from the caller, because the inbox list and the opened mail
-- report them through different functions.
function Raffle:RecordMail(mailId, money, cod)
    local key = "mail:" .. Id64ToString(mailId)
    if self.seen[key] or (money or 0) <= 0 or (cod or 0) > 0 then return false end
    local sender, _, subject, _, _, fromSystem, fromCustomerService, returned, _, _, _, _, secsSinceReceived = GetMailItemInfo(mailId)
    if fromSystem or fromCustomerService or returned or not sender or sender == "" then return false end
    self.seen[key] = true
    -- ts: when it arrived (decides which raffle it is for). got: when it was first seen in your
    -- mailbox, the earliest you could have taken its gold (decides which of your deposits pass it on).
    local d = { g = 0, id = Id64ToString(mailId), src = "mail", ts = GetTimeStamp() - (secsSinceReceived or 0), got = GetTimeStamp(),
        who = U.NormalizeName(sender), amt = money, subj = subject }
    table.insert(self.sv.deposits, d)
    self:Dirty()
    -- 2026.12.23.04 (full review A5): ask the game to write the saved file soon. Once the gold
    -- is taken the mail cannot be found again, so a crash before the next reload lost the payment.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
    local r, why = self:Route(d)
    if r then
        self:ConfirmSoon()
        local buyer = self:GetTally(r).byName[d.who]
        U.Tell("raffle", "minor", GetString(buyer.tickets == 1 and SI_FURYSGUILDTOOLSET_COUNTED_MAILED_BY_THEY_NOW_HAVE_1_TICKET or SI_FURYSGUILDTOOLSET_COUNTED_MAILED_BY_THEY_NOW_HAVE_N_TICKETS), self:Tag(r), U.FormatGold(d.amt), d.who, buyer.tickets)
    elseif why then
        U.Tell("raffle", "imp", GetString(SI_FURYSGUILDTOOLSET_RAFFLE_MAILED_BUT_IT_S_UNCLEAR), d.who, U.FormatGold(d.amt), why)
    end
    GT.Report:RefreshIfShown()
    return true
end

-- The inbox list, each time the mailbox opens or changes.
function Raffle:ScanMail()
    local mailId = GetNextMailId(nil)
    while mailId do
        local _, _, _, _, _, _, _, _, _, attachedMoney, codAmount = GetMailItemInfo(mailId)
        self:RecordMail(mailId, attachedMoney, codAmount)
        mailId = GetNextMailId(mailId)
    end
    self.sv.mailCheckedAt = GetTimeStamp()
    if GT.Report.currentTab == "raffle" then GT.Report:RefreshIfShown() end
end

-- An opened mail: its attachment info is certain to be loaded now.
function Raffle:OnMailReadable(mailId)
    local _, money, cod = GetMailAttachmentInfo(mailId)
    self:RecordMail(mailId, money, cod)
    self.sv.mailCheckedAt = GetTimeStamp()
end

-- Last chance: right before the gold is taken out of a mail (Take, Take all, or another addon).
function Raffle:BeforeTakeGold(mailId)
    if not mailId then return end
    local _, money, cod = GetMailAttachmentInfo(mailId)
    self:RecordMail(mailId, money, cod)
end

-- Times ---------------------------------------------------------------------------

-- "2026-11-23 20:00" (or "2026-11-23 8:00 pm") in your local time -> timestamp, or nil.
function Raffle.ParseTime(text)
    text = zo_strtrim(text or "")
    local y, mo, d, h, mi = text:match("^(%d%d%d%d)%-(%d%d?)%-(%d%d?)%s+(%d%d?):(%d%d)")
    if not y then return nil end
    h = tonumber(h)
    local ampm = zo_strlower(text):match("([ap])%.?m%.?%s*$")
    if ampm == "p" and h < 12 then h = h + 12 elseif ampm == "a" and h == 12 then h = 0 end
    return os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = h, min = tonumber(mi), sec = 0 })
end

function Raffle:StartTime(r)
    return Raffle.ParseTime(r.startText) or r.startedAt
end

function Raffle:EndTime(r)
    if r.endedAt then return r.endedAt end
    -- 1.34.18: an end picked on the calendar. Raffles set up before then (and any raffle whose
    -- end was never picked) still end r.hours after the start.
    if r.endAt then return r.endAt end
    local start = self:StartTime(r)
    return start and (start + r.hours * 3600) or nil
end

-- "setup", "scheduled", "selling", "closed" or "drawn"
function Raffle:Status(r)
    if r.draw then return "drawn" end
    local start, finish = self:StartTime(r), self:EndTime(r)
    if not start then return "setup" end
    local now = GetTimeStamp()
    if now < start then return "scheduled" end
    if now < finish then return "selling" end
    return "closed"
end

local function NiceDate(ts)
    return GT.Theme.OsDate("%a %b %d, %I:%M %p", ts):gsub(" 0(%d)", " %1")
end

-- 2026.12.21 (Albert): texts sent to other players follow your game language. English keeps
-- the old wording; other languages get a plain number date (os.date only knows English names).
local function MailDate(ts)
    if LibFury.LANG ~= "en" then return os.date("%Y-%m-%d %H:%M", ts) end
    return (os.date("%a %b %d, %I:%M %p", ts):gsub(" 0(%d)", " %1"))
end

local function NiceLeft(seconds)
    seconds = math.max(0, seconds)
    local d, h, m = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
    if d > 0 then return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_TIME_DH), d, h) end
    if h > 0 then return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_TIME_HM), h, m) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_TIME_M), m)
end

-- "1d 02:03:04", "2:03:04" or "3:04".
local function Clock(seconds)
    seconds = math.max(0, math.floor(seconds))
    local d, h, m, sec = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60), seconds % 60
    if d > 0 then return string.format("%dd %02d:%02d:%02d", d, h, m, sec) end
    if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) end
    return string.format("%d:%02d", m, sec)
end

Raffle.NiceDate, Raffle.NiceLeft = NiceDate, NiceLeft

-- 1.34.46: you can't mail yourself, so your own tickets never wait for a confirmation.
local function IsMe(who) return zo_strlower(who) == zo_strlower(GetDisplayName()) end


-- "1 ticket", "1,200 tickets" (1.34.44, ticket confirmations).
local function TicketsWord(n) return string.format(n == 1 and GetString(SI_FURYSGUILDTOOLSET_OUT_TICKETS_1) or GetString(SI_FURYSGUILDTOOLSET_OUT_TICKETS_N), LibFury.Num(n)) end

-- 1.34.36: true while ticket sales run and end within the "ending soon" hours.
function Raffle:EndingSoon(r)
    if self:Status(r) ~= "selling" then return false end
    return self:EndTime(r) - GetTimeStamp() <= (self.sv.soonHours or 12) * 3600
end

-- Short status for menus: "not started", "starts in 2h 10m", "ends in 1d 3h", "sales ended", "drawn".
function Raffle:StatusShort(r)
    local status = self:Status(r)
    local now = GetTimeStamp()
    if status == "setup" then return GetString(SI_FURYSGUILDTOOLSET_NOT_STARTED) end
    if status == "scheduled" then return string.format(GetString(SI_FURYSGUILDTOOLSET_STARTS_IN_TIME), NiceLeft(self:StartTime(r) - now)) end
    if status == "selling" then return string.format(GetString(SI_FURYSGUILDTOOLSET_ENDS_IN_TIME), NiceLeft(self:EndTime(r) - now)) end
    if status == "closed" then return GetString(SI_FURYSGUILDTOOLSET_SALES_ENDED_DRAW) end
    return GetString(SI_FURYSGUILDTOOLSET_WINNERS_DRAWN)
end

function Raffle:TabTitle()
    local r = self:Cur()
    local status = self:Status(r)
    if status == "selling" then
        local left = self:EndTime(r) - GetTimeStamp()
        return string.format(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_TIME_LEFT), left >= 86400 and NiceLeft(left) or Clock(left))
    end
    if status == "closed" then return GetString(SI_FURYSGUILDTOOLSET_RAFFLE_DRAW) end
    return GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2)
end

-- Every second while the feature is on: tells you when sales start and end, and keeps the
-- countdown on the Raffle tab button and the top line ticking without rebuilding the list.
function Raffle:Tick()
    local changed = false
    for _, r in ipairs(self.sv.raffles) do
        local status = self:Status(r)
        local last = self.lastStatus[r.id]
        if last and last ~= status then
            if status == "selling" and last == "closed" then
                U.Tell("raffle", "minor", GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_ARE_OPEN_AGAIN_UNTIL), self:Tag(r), NiceDate(self:EndTime(r)))
            elseif status == "selling" then
                U.Tell("raffle", "minor", GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_HAVE_STARTED), self:Tag(r))
            elseif status == "closed" then
                U.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_HAVE_ENDED_OPEN_FGT), self:Tag(r)), { tab = "raffle", level = "bad" })
            end
            changed = true
        end
        self.lastStatus[r.id] = status
        -- 1.34.36: one warning per raffle when sales enter the last hours. Moving the end later
        -- (out of the last hours again) lets it warn once more.
        if self:EndingSoon(r) then
            if self.sv.soonAlert and not r.soonTold then
                r.soonTold = true
                U.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_END_IN), self:Tag(r), NiceLeft(self:EndTime(r) - GetTimeStamp()), NiceDate(self:EndTime(r))), { tab = "raffle", level = "warn" })
            end
        elseif status == "selling" then
            r.soonTold = nil
        end
    end
    if changed then
        self:Dirty()
        GT.Report:RefreshIfShown()
        return
    end
    local Report = GT.Report
    if not Report.control or Report.control:IsHidden() then return end
    local r = self:Cur()
    local status = self:Status(r)
    if status ~= "selling" and status ~= "scheduled" then return end
    for i, tab in ipairs(Report.tabs) do
        if tab.id == "raffle" then Report.tabButtons[i]:SetText(self:TabTitle()) end
    end
    if Report.currentTab == "raffle" and self.view == "raffle" then
        local summary = self:TabSummary()
        if #self:GetTally(r).list > 0 then summary = summary .. "  " .. Report.MENU_HINT end
        Report.summary:SetText(summary)
    end
end

-- Which raffle a payment is for ------------------------------------------------------

local function Keyword(r)
    return zo_strlower(zo_strtrim(r.mailSubject or ""))
end

local function HasKeyword(r, subject)
    local word = Keyword(r)
    return word ~= "" and zo_strlower(subject or ""):find(word, 1, true) ~= nil
end

-- Raffles selling when the payment arrived that take this kind of payment.
function Raffle:Candidates(d)
    local list = {}
    if not d.who or d.who == "" then return list end
    for _, r in ipairs(self.sv.raffles) do
        local start, finish = self:StartTime(r), self:EndTime(r)
        if start and d.ts >= start and d.ts < finish then
            if d.src == "mail" then
                if r.useMail then list[#list + 1] = r end
            elseif r.useBank and r.guildId ~= 0 and d.g == r.guildId then
                list[#list + 1] = r
            end
        end
    end
    return list
end

local function NameList(self, list)
    local names = {}
    for _, r in ipairs(list) do names[#names + 1] = self:Name(r) end
    return table.concat(names, GetString(SI_LIST_AND_SEPARATOR))
end

-- The raffle a payment counts for, or nil. The second result says why it's unclear, when it
-- is (it then belongs on the Unassigned list); the third is "hand", "locked" or "ignored"
-- when the choice was made by hand or by a draw.
function Raffle:Route(d)
    local key = Raffle.SeenKey(d)
    local hand = self.sv.assign[key]
    if hand == "ignore" then return nil, nil, "ignored" end
    if hand then return self:ById(hand), nil, "hand" end   -- nil: its raffle was put away
    local locked = self.sv.locked[key]
    if locked then return self:ById(locked), nil, "locked" end
    local candidates = self:Candidates(d)
    -- 2026.12.21.08: a payment first seen after a raffle's winners were drawn (sales ended early
    -- with End and draw now, or the history or mail came in late) is not added to that raffle,
    -- which would hand out tickets after the draw. It goes on the Unassigned list instead.
    local late
    for i = #candidates, 1, -1 do
        local r = candidates[i]
        if r.draw and (d.got or 0) > r.draw.ts then
            if not (d.src == "mail" and Keyword(r) ~= "" and not HasKeyword(r, d.subj)) then late = r end
            table.remove(candidates, i)
        end
    end
    if #candidates == 0 then
        if late then return nil, zo_strformat(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_PAID_AFTER_DRAW), self:Name(late)) end
        return nil
    end
    if #candidates == 1 then
        -- Only one raffle could take it: as before 1.9.0, any amount counts, and a mail counts
        -- when the subject has the raffle's keyword (or it has none).
        local r = candidates[1]
        if d.src == "mail" and Keyword(r) ~= "" and not HasKeyword(r, d.subj) then return nil end
        return r
    end
    local hits = {}
    for _, r in ipairs(candidates) do
        if d.src == "mail" then
            if HasKeyword(r, d.subj) then hits[#hits + 1] = r end
        elseif d.amt % math.max(1, r.price) == 0 then
            hits[#hits + 1] = r
        end
    end
    if #hits == 1 then return hits[1] end
    if d.src == "mail" then
        if #hits == 0 then return nil, GetString(SI_FURYSGUILDTOOLSET_NO_RAFFLE_S_KEYWORD_IS_IN) end
        return nil, string.format(GetString(SI_FURYSGUILDTOOLSET_THE_SUBJECT_HAS_THE_KEYWORDS_OF_RAFFLES), NameList(self, hits))
    end
    if #hits == 0 then return nil, GetString(SI_FURYSGUILDTOOLSET_NOT_A_MULTIPLE_OF_ANY_RAFFLE) end
    return nil, string.format(GetString(SI_FURYSGUILDTOOLSET_A_MULTIPLE_OF_THE_PRICES_OF_RAFFLES), NameList(self, hits))
end

local function FlowOrder(a, b)
    if a.at ~= b.at then return a.at < b.at end
    if a.mail ~= b.mail then return a.mail end   -- at the same second the mail comes first
    return a.i < b.i
end

-- Every payment, routed once: { byRaffle = { [id] = { d, ... } }, unclear = { { d =, why =, candidates =, how =, r = } },
-- passed = { [d] = gold of this deposit that buys no tickets }, owed = mailed gold you still hold }
-- unclear holds the payments still to decide and those decided by hand (to undo).
--
-- 1.29.0 (Albert): gold mailed to you for tickets is the sender's payment. When you then put
-- that gold in the guild bank, your deposit is the same gold again, so it buys you no tickets
-- until every mailed gold piece is passed on. In time order: each counted mail adds to what
-- you hold, and each counted bank deposit of yours first pays that off (passed[d]); only the
-- rest of the deposit is yours. 100,000g mailed, then 101,000g deposited = 1,000g for you.
function Raffle:Routing()
    if self.routing then return self.routing end
    local byRaffle, unclear, open = {}, {}, 0
    local me = zo_strlower(GetDisplayName())
    local flow = {}
    for i, d in ipairs(self.sv.deposits) do
        local r, why, how = self:Route(d)
        if r then
            byRaffle[r.id] = byRaffle[r.id] or {}
            table.insert(byRaffle[r.id], d)
            if r.passMail then
                if d.src == "mail" then flow[#flow + 1] = { d = d, at = d.got or d.ts, mail = true, i = i }
                elseif zo_strlower(d.who) == me then flow[#flow + 1] = { d = d, at = d.ts, mail = false, i = i } end
            end
        end
        if why then open = open + 1 end
        if why or how == "hand" or how == "ignored" then
            unclear[#unclear + 1] = { d = d, why = why, how = how, r = r, candidates = self:Candidates(d) }
        end
    end
    table.sort(flow, FlowOrder)
    local passed, owed = {}, 0
    for _, f in ipairs(flow) do
        if f.mail then
            owed = owed + f.d.amt
        elseif owed > 0 then
            local part = math.min(owed, f.d.amt)
            passed[f.d] = part
            owed = owed - part
        end
    end
    self.routing = { byRaffle = byRaffle, unclear = unclear, open = open, passed = passed, owed = owed }
    return self.routing
end

-- The gold of a payment that buys tickets: all of it, except the part of your own bank deposit
-- that only passes mailed ticket gold on to the bank.
function Raffle:Counted(d)
    return d.amt - (self:Routing().passed[d] or 0)
end

-- Payments still on the Unassigned list that this raffle (or any raffle, without r) could take.
function Raffle:OpenUnclear(r)
    local count = 0
    for _, u in ipairs(self:Routing().unclear) do
        if u.why then
            if not r then count = count + 1
            else
                for _, c in ipairs(u.candidates) do if c == r then count = count + 1; break end end
            end
        end
    end
    return count
end

function Raffle:Assign(d, value)
    self.sv.assign[Raffle.SeenKey(d)] = value
    self:Dirty()
    GT.Report:RefreshIfShown()
end

-- Warnings when raffles selling at the same time can't tell their payments apart.
function Raffle:Overlaps(a, b)
    local sa, sb = self:StartTime(a), self:StartTime(b)
    if not sa or not sb or a.draw or b.draw then return false end
    return sa < self:EndTime(b) and sb < self:EndTime(a)
end

local function Gcd(a, b)
    while b ~= 0 do a, b = b, a % b end
    return a
end

function Raffle:Warnings(r)
    local list = {}
    for _, o in ipairs(self.sv.raffles) do
        if o ~= r and self:Overlaps(r, o) then
            if r.useBank and o.useBank and r.guildId ~= 0 and r.guildId == o.guildId then
                if r.price == o.price then
                    list[#list + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_HAS_THE_SAME_TICKET_PRICE_SO), self:Name(o))
                else
                    local both = math.floor(r.price / Gcd(r.price, o.price)) * o.price
                    if both / math.max(r.price, o.price) <= COLLIDE_TICKETS then
                        list[#list + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_A_DEPOSIT_OF_FITS_THE_PRICES), U.FormatGold(both), self:Name(o))
                    end
                end
            end
            if r.useMail and o.useMail then
                local a, b = Keyword(r), Keyword(o)
                if a == "" then
                    list[#list + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ALSO_TAKES_MAIL_SO_THIS_RAFFLE), self:Name(o))
                elseif b ~= "" and (a:find(b, 1, true) or b:find(a, 1, true)) then
                    list[#list + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_THE_KEYWORDS_AND_OVERLAP_SO_MAILS), r.mailSubject, o.mailSubject, self:Name(o))
                end
            end
        end
    end
    return list
end

function Raffle:PrintWarnings(r)
    for _, text in ipairs(self:Warnings(r)) do U.Print("%s: %s", self:Tag(r), text) end
end

-- Another raffle selling at the same time takes this kind of payment too.
function Raffle:Shares(r, mail)
    for _, o in ipairs(self.sv.raffles) do
        if o ~= r and self:Overlaps(r, o) then
            if mail and r.useMail and o.useMail then return true end
            if not mail and r.useBank and o.useBank and r.guildId ~= 0 and r.guildId == o.guildId then return true end
        end
    end
    return false
end

-- Tickets -------------------------------------------------------------------------

-- At least one way to buy tickets is set up.
function Raffle:HasSource(r)
    return r.useMail or (r.useBank and r.guildId ~= 0)
end

-- Buyers in ticket-number order (first deposit first), with ticket ranges.
-- Result: { list = { buyer, ... }, byName = { [name] = buyer }, total =, gold =, passed = }
-- buyer = { who, gold, paid, deposits, first, last, bought, adjust, tickets, refund, from, to, excluded, passed }
function Raffle:GetTally(r)
    self.tallies = self.tallies or {}
    if self.tallies[r.id] then return self.tallies[r.id] end
    local byName, list = {}, {}
    local function Buyer(who, ts)
        local b = byName[who]
        if not b then
            b = { who = who, gold = 0, paid = 0, deposits = 0, mails = 0, first = ts, last = 0, seen = 0 }
            byName[who] = b
            list[#list + 1] = b
        end
        return b
    end
    local price = math.max(1, r.price)
    local passed = 0
    for _, d in ipairs(self:Routing().byRaffle[r.id] or {}) do
        local amt = self:Counted(d)
        passed = passed + d.amt - amt
        -- A deposit of yours that only passes mailed gold on doesn't make you a buyer.
        if amt > 0 then
            local b = Buyer(d.who, d.ts)
            b.gold = b.gold + amt
            b.paid = b.paid + math.floor(amt / price)   -- each payment on its own; the remainder is dropped
            if d.src == "mail" then b.mails = b.mails + 1 else b.deposits = b.deposits + 1 end
            b.first = math.min(b.first, d.ts)
            b.last = math.max(b.last, d.ts)
            b.seen = math.max(b.seen, d.src == "mail" and d.got or d.ts)   -- 1.34.45: mail: when you opened the mailbox (bank: when paid)
        end
    end
    self:MergeNameCase(r, byName)
    for who in pairs(r.adjust) do Buyer(who, math.huge) end
    for who in pairs(r.excluded) do Buyer(who, math.huge) end
    table.sort(list, function(a, b)
        if a.first ~= b.first then return a.first < b.first end
        return a.who < b.who
    end)
    local total, gold = 0, 0
    for _, b in ipairs(list) do
        local bought = b.paid
        local paidFor = bought
        if r.maxTickets > 0 and bought > r.maxTickets then bought = r.maxTickets end
        b.bought = bought
        b.refund = b.gold - bought * price
        b.overCap = paidFor - bought
        b.adjust = r.adjust[b.who] or 0
        b.excluded = r.excluded[b.who] == true
        b.tickets = b.excluded and 0 or math.max(0, bought + b.adjust)
        b.ranges = {}
        if r.numbering ~= "time" and b.tickets > 0 then
            b.from, b.to = total + 1, total + b.tickets
            b.ranges[1] = { b.from, b.to }
            total = total + b.tickets
        end
        gold = gold + b.gold
    end
    if r.numbering == "time" then self:NumberByTime(r, byName, price) end
    total = self:KeepNumbers(r, list, byName, price)
    local tally = { list = list, byName = byName, total = total, gold = gold, passed = passed }
    self.tallies[r.id] = tally
    return tally
end

-- Numbering by time (1.20.0, new raffles): every payment's tickets, and every ticket added by
-- hand, get the next numbers at the time they came in, so someone who buys again later gets
-- numbers spread through the list. Tickets over the per-person cap are dropped from the later
-- payments, tickets removed by hand come off the person's latest tickets, and someone left out
-- of the draw gets no numbers. Returns the total number of tickets.
function Raffle:NumberByTime(r, byName, price)
    local real = {}
    for who in pairs(byName) do real[zo_strlower(who)] = who end
    local function Real(who) return real[zo_strlower(who)] or who end
    local blocks, bought, removed, logged = {}, {}, {}, {}
    for _, d in ipairs(self:Routing().byRaffle[r.id] or {}) do
        local n = math.floor(self:Counted(d) / price)
        if r.maxTickets > 0 then n = math.max(0, math.min(n, r.maxTickets - (bought[d.who] or 0))) end
        bought[d.who] = (bought[d.who] or 0) + n
        blocks[#blocks + 1] = { ts = d.ts, who = d.who, n = n }
    end
    for _, e in ipairs(r.hand or {}) do
        local who = Real(e.who)
        logged[who] = (logged[who] or 0) + e.n
        if e.n > 0 then blocks[#blocks + 1] = { ts = e.ts, who = who, n = e.n }
        else removed[who] = (removed[who] or 0) - e.n end
    end
    -- Hand changes made before they were timed (or merged from another spelling): the rest
    -- goes last, or comes off the latest tickets.
    for who, b in pairs(byName) do
        local rest = b.adjust - (logged[who] or 0)
        if rest > 0 then blocks[#blocks + 1] = { ts = math.huge, who = who, n = rest }
        elseif rest < 0 then removed[who] = (removed[who] or 0) - rest end
    end
    for i, block in ipairs(blocks) do block.i = i end
    table.sort(blocks, function(a, b)
        if a.ts ~= b.ts then return a.ts < b.ts end
        return a.i < b.i
    end)
    for i = #blocks, 1, -1 do
        local block = blocks[i]
        local take = math.min(removed[block.who] or 0, block.n)
        if take > 0 then
            block.n = block.n - take
            removed[block.who] = removed[block.who] - take
        end
    end
    local total = 0
    for _, block in ipairs(blocks) do
        local b = byName[block.who]
        if b and block.n > 0 and not b.excluded then
            local last = b.ranges[#b.ranges]
            if last and last[2] == total then last[2] = total + block.n   -- right after their previous tickets
            else b.ranges[#b.ranges + 1] = { total + 1, total + block.n } end
            total = total + block.n
        end
    end
    for _, b in pairs(byName) do
        local count = 0
        for _, range in ipairs(b.ranges) do count = count + range[2] - range[1] + 1 end
        b.tickets = count
        if count > 0 then b.from, b.to = b.ranges[1][1], b.ranges[#b.ranges][2] end
    end
    return total
end

-- 1.20.1: ticket numbers never move. Every number handed out is saved in r.issued (blocks of
-- { who, from, to }), and only new tickets get new numbers, always after the highest number so
-- far. Tickets taken away come off the person's highest numbers and those numbers are not used
-- again. The first time a raffle is seen, the numbers it shows right then are saved as they are.
-- Returns the number of tickets in the draw.
function Raffle:KeepNumbers(r, list, byName, price)
    if not r.issued then
        r.issued = {}
        for _, b in ipairs(list) do
            for _, range in ipairs(b.ranges) do r.issued[#r.issued + 1] = { who = b.who, from = range[1], to = range[2] } end
        end
        table.sort(r.issued, function(a, b) return a.from < b.from end)
    end
    -- What each person holds now, by lowercase name.
    local held, nextNo = {}, 1
    for _, block in ipairs(r.issued) do
        local key = zo_strlower(block.who)
        held[key] = held[key] or {}
        table.insert(held[key], block)
        nextNo = math.max(nextNo, block.to + 1)
    end
    r.nextTicket = math.max(r.nextTicket or 1, nextNo)
    local function Count(blocks)
        local n = 0
        for _, block in ipairs(blocks or {}) do n = n + block.to - block.from + 1 end
        return n
    end
    -- Take away tickets someone no longer has, from their highest numbers.
    local wanted = {}
    for _, b in ipairs(list) do wanted[zo_strlower(b.who)] = b.tickets end
    local lowestTaken, highestTaken
    for key, blocks in pairs(held) do
        local extra = Count(blocks) - (wanted[key] or 0)
        for i = #blocks, 1, -1 do
            if extra <= 0 then break end
            local block = blocks[i]
            local take = math.min(extra, block.to - block.from + 1)
            highestTaken = math.max(highestTaken or 0, block.to)
            block.to = block.to - take
            lowestTaken = math.min(lowestTaken or block.to + 1, block.to + 1)
            extra = extra - take
        end
    end
    for i = #r.issued, 1, -1 do
        if r.issued[i].to < r.issued[i].from then table.remove(r.issued, i) end
    end
    -- 1.29.0, once for a raffle that was already running: tickets your own deposits of mailed
    -- gold had been given come off here. When they were the last numbers handed out, those
    -- numbers are free again, so the list gets no hole.
    if self.freeTop[r.id] then
        self.freeTop[r.id] = nil
        local top = 0
        for _, block in ipairs(r.issued) do top = math.max(top, block.to) end
        if lowestTaken and lowestTaken > top and highestTaken == r.nextTicket - 1 then r.nextTicket = lowestTaken end
    end
    -- New tickets go after every number handed out so far, oldest payment first.
    local new = {}
    for _, b in ipairs(list) do
        local n = b.tickets - Count(held[zo_strlower(b.who)])
        if n > 0 then new[#new + 1] = { b = b, n = n } end
    end
    table.sort(new, function(x, y)
        local a, b = x.b.last > 0 and x.b.last or math.huge, y.b.last > 0 and y.b.last or math.huge
        if a ~= b then return a < b end
        return x.b.who < y.b.who
    end)
    for _, item in ipairs(new) do
        local block = { who = item.b.who, from = r.nextTicket, to = r.nextTicket + item.n - 1 }
        r.issued[#r.issued + 1] = block
        r.nextTicket = block.to + 1
    end
    -- Hand each buyer their numbers.
    local total = 0
    for _, b in ipairs(list) do b.ranges = {}; b.from, b.to = nil, nil end
    local byKey = {}
    for _, b in ipairs(list) do byKey[zo_strlower(b.who)] = b end
    for _, block in ipairs(r.issued) do
        local b = byKey[zo_strlower(block.who)]
        if b then
            local last = b.ranges[#b.ranges]
            if last and last[2] + 1 == block.from then last[2] = block.to
            else b.ranges[#b.ranges + 1] = { block.from, block.to } end
            total = total + block.to - block.from + 1
        end
    end
    for _, b in ipairs(list) do
        if b.ranges[1] then b.from, b.to = b.ranges[1][1], b.ranges[#b.ranges][2] end
    end
    return total
end

-- "#4", "#4-8" or "#4-6, #11, #20-21": a buyer's ticket numbers.
function Raffle.NumbersText(ranges)
    local parts = {}
    for _, range in ipairs(ranges) do
        parts[#parts + 1] = range[1] == range[2] and ("#" .. range[1]) or string.format("#%d-%d", range[1], range[2])
    end
    return table.concat(parts, ", ")
end

-- A draw result's holder's tickets, for posts: "4-8" or "#4-6, #11" (numbered by time).
local function HeldText(res)
    if res.numbers then return res.numbers end
    if res.from == res.to then return tostring(res.from) end
    return string.format("%d-%d", res.from, res.to)
end

-- 1.6.4: a name typed in the wrong case (@marthowolf for @MarthOWolf) made a second buyer.
-- Hand changes saved under another spelling of a buyer's name move to the buyer's real
-- spelling. If both spellings had tickets added, the wrong-case one is dropped as a repeat.
function Raffle:MergeNameCase(r, byName)
    local real = {}
    for who in pairs(byName) do real[zo_strlower(who)] = who end
    for _, list in ipairs({ r.adjust, r.excluded }) do
        local moves = {}
        for who, value in pairs(list) do
            local right = real[zo_strlower(who)]
            if right and right ~= who then moves[#moves + 1] = { who, right, value } end
        end
        for _, move in ipairs(moves) do
            local who, right, value = move[1], move[2], move[3]
            list[who] = nil
            local dropped = list == r.adjust and list[right] ~= nil
            if not dropped then list[right] = value end
            for _, c in ipairs(r.changes) do if c.who == who then c.who = right end end
            table.insert(r.changes, { ts = GetTimeStamp(), who = right, text = dropped
                and string.format("hand change under %s (%+d) dropped as a repeat of this one", who, value)
                or string.format("hand change typed as %s moved here", who) })
        end
    end
end

-- The real spelling of a typed name: a buyer, a member of any of your guilds, or a friend.
-- Returns the name, or nil plus up to 5 close matches.
function Raffle:FindAccount(r, typed)
    local want = zo_strlower(U.NormalizeName(typed))
    local close, seen = {}, {}
    local function Check(name)
        if not name or name == "" then return nil end
        local low = zo_strlower(name)
        if low == want then return name end
        if not seen[low] and #close < 5 and (low:find(want:sub(2), 1, true) or want:find(low:sub(2), 1, true)) then
            seen[low] = true
            close[#close + 1] = name
        end
    end
    for _, b in ipairs(self:GetTally(r).list) do
        local hit = Check(b.who)
        if hit then return hit end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        for i = 1, GetNumGuildMembers(guildId) do
            local hit = Check((GetGuildMemberInfo(guildId, i)))
            if hit then return hit end
        end
    end
    for i = 1, GetNumFriends() do
        local hit = Check((GetFriendInfo(i)))
        if hit then return hit end
    end
    return nil, close
end

function Raffle:Change(r, who, text)
    table.insert(r.changes, { ts = GetTimeStamp(), who = who, text = text })
    self:Dirty()
    GT.Report:RefreshIfShown()
end

function Raffle:CanChangeTickets(r)
    if r.draw then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_WINNERS_OF_ARE_ALREADY_DRAWN), self:Name(r))
        return false
    end
    return true
end

function Raffle:AddTickets(r, who, n, why)
    if not self:CanChangeTickets(r) then return end
    local new = (r.adjust[who] or 0) + n
    r.adjust[who] = new ~= 0 and new or nil
    if r.hand then table.insert(r.hand, { ts = GetTimeStamp(), who = who, n = n }) end   -- when, for numbering by time
    local text = string.format("%s %d %s by hand", n > 0 and "added" or "removed", math.abs(n), math.abs(n) == 1 and "ticket" or "tickets")
    if why and why ~= "" then text = text .. ": " .. why end
    self:Change(r, who, text)
    U.Print("%s: %s %s.", self:Tag(r), who, text)
    if n > 0 then self:ConfirmSoon() end
end

-- Asks how many tickets to add or remove by hand, then does it. Removing never takes more
-- than the person has.
function Raffle:AskTickets(r, who, add, why)
    if not self:CanChangeTickets(r) then return end
    local buyer = self:GetTally(r).byName[who]
    local has = buyer and buyer.tickets or 0
    local now = string.format(GetString(has == 1 and SI_FURYSGUILDTOOLSET_HAS_NOW_1_TICKET or SI_FURYSGUILDTOOLSET_HAS_NOW_N_TICKETS), who, has)
    if add then
        GT.Actions.AskNumber(GetString(SI_FURYSGUILDTOOLSET_ADD_RAFFLE_TICKETS), string.format(GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TICKETS_DO_YOU_WANT), who, now), function(n)
            self:AddTickets(r, who, n, why)
        end)
    else
        GT.Actions.AskNumber(GetString(SI_FURYSGUILDTOOLSET_REMOVE_RAFFLE_TICKETS), string.format(GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TICKETS_DO_YOU_WANT_2), who, now), function(n)
            local current = self:GetTally(r).byName[who]
            local most = current and current.tickets or 0
            if most == 0 then return end
            self:AddTickets(r, who, -math.min(n, most))
        end)
    end
end

function Raffle:SetExcluded(r, who, on)
    if not self:CanChangeTickets(r) then return end
    r.excluded[who] = on or nil
    self:Change(r, who, on and "left out of the draw" or "put back in the draw")
end

function Raffle:ResetHand(r, who)
    if not self:CanChangeTickets(r) then return end
    r.adjust[who], r.excluded[who] = nil, nil
    self:Change(r, who, "hand changes undone")
end

-- Sales ---------------------------------------------------------------------------

function Raffle:StartNow(r)
    if not self:HasSource(r) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CHOOSE_HOW_TICKETS_ARE_BOUGHT_IN))
        return
    end
    if r.endAt and r.endAt <= GetTimeStamp() then
        U.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_THE_END_YOU_PICKED_FOR_HAS), self:Name(r), NiceDate(r.endAt)))
        return
    end
    r.startText = ""
    r.startedAt = GetTimeStamp()
    r.endedAt = nil
    self:Dirty()
    U.Print(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_STARTED_THEY_END), self:Tag(r), NiceDate(self:EndTime(r)))
    self:PrintWarnings(r)
    GT.Report:RefreshIfShown()
end

function Raffle:EndNow(r)
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_END_TICKET_SALES), zo_strformat(GetString(SI_FURYSGUILDTOOLSET_END_TICKET_SALES_FOR_NOW_PAYMENTS), self:Name(r)), function()
        r.endedAt = GetTimeStamp()
        self:Dirty()
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_ENDED_CLICK_DRAW_WINNERS), self:Tag(r))
        GT.Report:RefreshIfShown()
    end)
end

-- Puts a raffle on the past list. Its payments stay with it (they are locked once drawn).
function Raffle:Archive(r)
    local tally = self:GetTally(r)
    table.insert(self.sv.past, 1, { id = r.id, name = self:Name(r), guildId = r.guildId, prize = r.prize, price = r.price, start = self:StartTime(r), finish = self:EndTime(r),
        tickets = tally.total, gold = tally.gold, buyers = #tally.list, draw = r.draw, changes = r.changes })
    while #self.sv.past > 20 do table.remove(self.sv.past) end
    -- Its payments stay with it, so no raffle that comes later counts them again.
    for _, d in ipairs(self:Routing().byRaffle[r.id] or {}) do
        local key = Raffle.SeenKey(d)
        if not self.sv.assign[key] then self.sv.locked[key] = r.id end
    end
end

-- Puts this raffle away and sets up a new one in its place with the same settings, then opens
-- the raffle settings (Albert, 1.8.1).
function Raffle:NewRaffle(r)
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_NEW_RAFFLE), zo_strformat(GetString(SI_FURYSGUILDTOOLSET_PUT_AWAY_AND_SET_UP_A), self:Name(r)), function()
        self:Archive(r)
        local fresh = self:MakeRaffle(r)
        fresh.mailSubject = r.mailSubject
        for i, o in ipairs(self.sv.raffles) do
            if o == r then self.sv.raffles[i] = fresh end
        end
        self.sv.current = fresh.id
        self.view = "raffle"
        self:Dirty()
        U.Print(GetString(SI_FURYSGUILDTOOLSET_READY_FOR_A_NEW_RAFFLE_SET))
        GT.Report:RefreshIfShown()
        self:OpenSettings()
    end)
end

-- A ticket price no raffle has yet, close to this one: 1,000 -> 1,001, 1,003, ...
function Raffle:FreePrice(base)
    local price = base % 2 == 0 and base + 1 or base + 2
    local function Taken(p)
        for _, o in ipairs(self.sv.raffles) do
            if o.price == p then return true end
            local both = math.floor(p / Gcd(p, o.price)) * o.price
            if both / math.max(p, o.price) <= COLLIDE_TICKETS then return true end
        end
        return false
    end
    while Taken(price) do price = price + 2 end
    return price
end

-- A second (third, ...) raffle that sells at the same time as the others (1.9.0).
function Raffle:AddRaffle()
    local from = self:Cur()
    local r = self:MakeRaffle(from)
    r.price = self:FreePrice(from.price)
    table.insert(self.sv.raffles, r)
    self.sv.current = r.id
    self.view = "raffle"
    self:Dirty()
    U.Print(GetString(SI_FURYSGUILDTOOLSET_NEW_RAFFLE_ADDED_A_TICKET_SO), U.FormatGold(r.price))
    GT.Report:RefreshIfShown()
    self:OpenSettings()
end

function Raffle:DeleteRaffle(r)
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_DELETE_RAFFLE), zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DELETE_IT_HASN_T_STARTED_SO), self:Name(r)), function()
        for i, o in ipairs(self.sv.raffles) do
            if o == r then table.remove(self.sv.raffles, i); break end
        end
        for key, id in pairs(self.sv.assign) do
            if id == r.id then self.sv.assign[key] = nil end
        end
        self.sv.current = self.sv.raffles[1].id
        self:Dirty()
        GT.Report:RefreshIfShown()
    end)
end

-- Draw ----------------------------------------------------------------------------

-- now: End and draw now skips the wait for late deposits and the mailbox check.
function Raffle:CanDraw(r, now)
    local status = self:Status(r)
    if status ~= "closed" then return false, GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_HAVEN_T_ENDED_YET) end
    if not now and r.useBank and r.guildId ~= 0 and GetTimeStamp() < self:EndTime(r) + DRAW_DELAY_S then return false, GetString(SI_FURYSGUILDTOOLSET_WAIT_A_MINUTE_AFTER_SALES_END) end
    if not now and r.useMail and self.sv.mailCheckedAt < self:EndTime(r) then return false, GetString(SI_FURYSGUILDTOOLSET_OPEN_YOUR_MAILBOX_ONCE_FIRST_SO) end
    if not self:IsCaughtUp(r) then return false, GetString(SI_FURYSGUILDTOOLSET_THE_BANK_HISTORY_IS_STILL_LOADING) end
    local open = self:OpenUnclear(r)
    if open > 0 then
        return false, string.format(GetString(open == 1 and SI_FURYSGUILDTOOLSET_UNASSIGNED_MIGHT_BE_FOR_THIS_RAFFLE_1_PAYMENT_IT or SI_FURYSGUILDTOOLSET_UNASSIGNED_MIGHT_BE_FOR_THIS_RAFFLE_N_PAYMENTS_THEM), open)
    end
    if self:GetTally(r).total == 0 then return false, GetString(SI_FURYSGUILDTOOLSET_NOBODY_HAS_ANY_TICKETS) end
    return true
end

-- Picks one ticket among the tickets that may still win. Returns the result or nil.
function Raffle:DrawOne(r, tally, results)
    local won, voided, usedTickets = {}, {}, {}
    for _, res in ipairs(results) do
        if res.void then voided[res.who] = true else won[res.who] = true end
        usedTickets[res.ticket] = true
    end
    -- Eligible tickets: every ticket not drawn before; with one win per person, none of a
    -- winner's; never those of someone whose win was voided (they couldn't take the prize).
    local pool = {}
    local poolSize = 0
    for _, b in ipairs(tally.list) do
        if b.tickets > 0 and not voided[b.who] and not (r.oneWin and won[b.who]) then
            for _, range in ipairs(b.ranges) do
                for t = range[1], range[2] do
                    if not usedTickets[t] then
                        poolSize = poolSize + 1
                        pool[poolSize] = t
                    end
                end
            end
        end
    end
    if poolSize == 0 then return nil end
    local ticket = pool[math.random(poolSize)]
    for _, b in ipairs(tally.list) do
        for _, range in ipairs(b.ranges) do
            if ticket >= range[1] and ticket <= range[2] then
                local res = { n = #results + 1, ticket = ticket, who = b.who, from = b.from, to = b.to, tickets = b.tickets, pool = poolSize, slot = #results + 1 }
                if #b.ranges > 1 then res.numbers = Raffle.NumbersText(b.ranges) end
                results[#results + 1] = res
                return res
            end
        end
    end
end

-- Ends sales this second and draws at once (Albert, 1.6.3). Asks first.
function Raffle:EndAndDraw(r)
    local why
    if not self:IsCaughtUp(r) then why = GetString(SI_FURYSGUILDTOOLSET_THE_BANK_HISTORY_IS_STILL_LOADING) end
    if self:GetTally(r).total == 0 then why = GetString(SI_FURYSGUILDTOOLSET_NOBODY_HAS_ANY_TICKETS_YET) end
    if why then U.Print(why); return end
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_END_RAFFLE_AND_DRAW_WINNERS), zo_strformat(GetString(SI_FURYSGUILDTOOLSET_END_TICKET_SALES_FOR_NOW_AND), self:Name(r), self.sv.show and (GetString(SI_FURYSGUILDTOOLSET_SALES_END_NOW_THE_DRAW_SHOW)) or ""), function()
        r.endedAt = GetTimeStamp() - 1
        self:Dirty()
        self.lastStatus[r.id] = "closed"
        self:Draw(r, true)
    end)
end

function Raffle:Draw(r, now)
    local ok, why = self:CanDraw(r, now)
    if not ok then U.Print(why); return end
    -- 1.34.63 (Albert): with the draw show on, Draw winners opens the show WAITING. The winners
    -- are drawn when you click Start in it, so the show can sit on screen (on stream) first.
    -- The report window hides during the show, so its list doesn't give the winners away, and
    -- comes back on the Raffle tab when the show ends.
    if self.sv.show then
        self:OpenShow(r, { count = r.winners, print = true, waiting = self:WaitingText(r, r.winners),
            start = function()
                local ok2, why2 = self:CanDraw(r, now)
                if not ok2 then U.Print(why2); return nil end
                local draw = self:DrawNow(r)
                return draw.results, draw.total
            end,
            after = function() self:DrawAfter(r); self:Show(r) end })
        return
    end
    local draw = self:DrawNow(r)
    for _, res in ipairs(draw.results) do self:PrintResult(r, res) end
    self:DrawAfter(r)
    self:Show(r)
end

-- The draw itself: picks and saves the winners. Can't be redone.
function Raffle:DrawNow(r)
    local tally = self:GetTally(r)
    local draw = { ts = GetTimeStamp(), total = tally.total, results = {} }
    for _ = 1, r.winners do
        if not self:DrawOne(r, tally, draw.results) then break end
    end
    r.draw = draw
    -- Every payment this raffle counted stays with it, whatever raffles come later.
    for _, d in ipairs(self:Routing().byRaffle[r.id] or {}) do
        local key = Raffle.SeenKey(d)
        if not self.sv.assign[key] then self.sv.locked[key] = r.id end
    end
    self:Dirty()
    -- 2026.12.23.04 (full review A5): written to disk soon, so a crash right after the draw
    -- does not bring the raffle back undrawn.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
    return draw
end

function Raffle:DrawAfter(r)
    local n = r.draw and #r.draw.results or 0
    if n < r.winners then
        U.Print(GetString(n == 1 and SI_FURYSGUILDTOOLSET_ONLY_COULD_BE_DRAWN_1_WINNER or SI_FURYSGUILDTOOLSET_ONLY_COULD_BE_DRAWN_N_WINNERS), n)
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_TO_ANNOUNCE_THE_WINNERS_CLICK_WINNERS))
end

function Raffle:PrintResult(r, res)
    if res.replaces then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_REPLACES_TICKET_OF_TICKETS), self:Tag(r), res.n, res.replaces, res.ticket, r.draw.total, res.who, HeldText(res), self:ForPrize(r, res))
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_TICKET_OF_TICKETS), self:Tag(r), res.n, res.ticket, r.draw.total, res.who, HeldText(res), self:ForPrize(r, res))
    end
end

-- A winner who can't take the prize: their win is voided and another ticket is drawn.
function Raffle:Redraw(r, who)
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_DRAW_A_REPLACEMENT), zo_strformat(self.sv.show and (GetString(SI_FURYSGUILDTOOLSET_VOID_S_WIN_AND_DRAW_A)) or GetString(SI_FURYSGUILDTOOLSET_VOID_S_WIN_AND_DRAW_A_2), who), function()
        -- 1.34.63: with the draw show on, this happens when you click Start in the show.
        if self.sv.show then
            self:OpenShow(r, { count = 1, print = true, waiting = string.format(GetString(SI_FURYSGUILDTOOLSET_REPLACEMENT_FOR), who),
                start = function()
                    local res = self:VoidAndRedraw(r, who)
                    GT.Report:RefreshIfShown()
                    return res and { res } or {}
                end,
                after = function() self:Show(r) end })
            return
        end
        local res = self:VoidAndRedraw(r, who)
        if res then self:PrintResult(r, res) end
        GT.Report:RefreshIfShown()
    end)
end

-- Voids who's win and draws a replacement. Returns the new result, or nil (said why).
function Raffle:VoidAndRedraw(r, who)
    do
        local draw = r.draw
        local voided
        for _, res in ipairs(draw.results) do
            if res.who == who and not res.void then res.void = true; voided = res; break end
        end
        if not voided then return nil end
        self:Dirty()
        local res = self:DrawOne(r, self:GetTally(r), draw.results)
        if res then
            res.replaces = who
            res.slot = Slot(voided)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_TICKETS_ARE_LEFT_TO_DRAW))
        end
        GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)   -- 2026.12.23.04
        return res
    end
end

-- " for (prize)" when the prizes differ per winner, else "".
function Raffle:ForPrize(r, res)
    if #self:Prizes(r) < 2 then return "" end
    local prize = self:PrizeFor(r, Slot(res))
    return prize and (" " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_FOR_PRIZE), prize)) or ""
end

function Raffle:WinsOf(r, who)
    local wins = {}
    for _, res in ipairs(r.draw and r.draw.results or {}) do
        if res.who == who then wins[#wins + 1] = res end
    end
    return wins
end

-- Draw show (1.34.0) ----------------------------------------------------------------
-- One winner at a time: countdown, the buyers' names spinning and slowing down, then the
-- winner. Next winner waits for your click.
-- 1.34.63 (Albert): the show opens WAITING, with nothing drawn, so it can sit on screen (or full
-- screen, for streaming) until you click Start. Start is the real draw (except in a rehearsal,
-- where it picks pretend winners): the winners are picked and saved that moment, and the show
-- reveals them. Closing the window before Start draws nothing. Once drawn, closing the window
-- or a reload changes nothing about who won. 2026.12.23.04: the draw also asks the game to
-- write the saved file soon; a crash in the seconds before the game does so can still lose it.
local SHOW_NAME = "FurysGuildToolset_RaffleShow"
local SHOW_TICK_MS = 40
local SHOW_KEYS = { "Title", "Prize", "Tag", "Big", "Sub", "Marks", "Close", "Solid" }
local SHOW_BUTTONS = { "Full", "Start", "Done", "Next" }
local MARK_DONE = "|t%d:%d:EsoUI/Art/Buttons/checkbox_checked.dds|t"
local MARK_TODO = "|t%d:%d:EsoUI/Art/Buttons/checkbox_unchecked.dds|t"

local function ShowFont(size)
    return string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", math.max(math.floor(size + 0.5), 12))
end

local function ShowSound(self, sound)
    if self.sv.showSound then PlaySound(sound) end
end

function Raffle:ShowParts()
    local win = FurysGuildToolset_RaffleShow
    if not win.furyParts then
        local parts = { win = win }
        for _, key in ipairs(SHOW_KEYS) do parts[key] = win:GetNamedChild(key) end
        win.furyParts = parts
    end
    return win.furyParts
end

-- Once, before the first show: the worn look (LIB 27 look "E"), skinned buttons, and the scene
-- manager (1.34.16: without it ShowTopLevel did nothing and the show ran unseen).
function Raffle:ShowSetup()
    if self.showReady then return end
    self.showReady = true
    local p = self:ShowParts()
    T.Window(p.win, { center = true, bar = 64, font = ShowFont(30) })
    p.lineL = p.win:GetNamedChild("ThemeLine")
    p.lineR = p.win:GetNamedChild("ThemeLine2")
    local r, g, b = T.PANEL:UnpackRGB()
    p.Solid:SetColor(r, g, b, 1)
    p.Solid:SetDrawLayer(DL_BACKGROUND)
    p.Solid:SetDrawLevel(0)
    -- 1.34.64: the buttons were declared in the XML with no place of their own and didn't show in
    -- game (Albert's screenshot of 1.34.63). Made here with T.Button, the way every other Fury
    -- window makes its buttons, and anchored at once; ShowPlaceButtons lines them up.
    local win = p.win
    p.Full = T.Button("$(parent)Full", win, GetString(SI_FURYSGUILDTOOLSET_FULL_SCREEN), function() self:ToggleFullScreen() end, function() return self:FullTip() end)
    p.Start = T.Button("$(parent)Start", win, GetString(SI_FURYSGUILDTOOLSET_START), function() self:ShowStart() end, function() return self:StartTip() end, "main")
    p.Done = T.Button("$(parent)Done", win, GetString(SI_DIALOG_CLOSE), function() self:HideShow() end, GetString(SI_FURYSGUILDTOOLSET_CLOSES_THE_DRAW_SHOW_ESC_DOES))
    p.Next = T.Button("$(parent)Next", win, GetString(SI_FURYSGUILDTOOLSET_NEXT_WINNER), function() self:ShowNext() end, GetString(SI_FURYSGUILDTOOLSET_STARTS_THE_COUNTDOWN_FOR_THE_NEXT), "main")
    for _, key in ipairs(SHOW_BUTTONS) do
        p[key]:SetAnchor(BOTTOM, win, BOTTOM, 0, -22)
    end
    p.Done:SetHidden(true)
    p.Next:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(p.win, false)
end

-- Sizes and places, for the window and for full screen. Full screen is laid out for a
-- 1920 by 1080 screen and scaled to yours.
function Raffle:ShowLayout()
    local p = self:ShowParts()
    local win = p.win
    local full = self.sv.showFull
    local w, h, L
    win:ClearAnchors()
    if full then
        w, h = GuiRoot:GetDimensions()
        local k = math.min(w / 1920, h / 1080)
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
        win:SetMovable(false)
        L = { title = 64 * k, prize = 44 * k, tag = 30 * k, big = 170 * k, sub = 48 * k, marks = 40 * k, button = 28 * k,
              bw = 300 * k, bh = 56 * k, gap = 26 * k, side = 160 * k,
              titleY = 70 * k, lineY = 168 * k, prizeY = 196 * k, tagY = 320 * k, bigY = 505 * k, subY = 650 * k, marksY = 750 * k,
              buttonsY = -90 * k, closeX = -36 * k, closeY = 30 * k }
    else
        w, h = 760, 420
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -80)
        win:SetMovable(true)
        L = { title = 30, prize = 20, tag = 16, big = 64, sub = 24, marks = 18, button = 18,
              bw = 170, bh = 30, gap = 12, side = 30,
              titleY = 22, lineY = 64, prizeY = 76, tagY = 112, bigY = 188, subY = 244, marksY = 284,
              buttonsY = -22, closeX = -12, closeY = 18 }
    end
    win:SetDimensions(w, h)
    L.width = w - 2 * L.side
    self.showL = L
    p.Solid:SetHidden(not full)

    local function Line(label, size, y)
        label:SetFont(GT.Theme.Font(ShowFont(size)))
        label:ClearAnchors()
        label:SetAnchor(TOP, win, TOP, 0, y)
        label:SetWidth(L.width)
    end
    Line(p.Title, L.title, L.titleY)
    Line(p.Prize, L.prize, L.prizeY)
    p.Prize:SetMaxLineCount(2)
    Line(p.Tag, L.tag, L.tagY)
    Line(p.Sub, L.sub, L.subY)
    Line(p.Marks, L.marks, L.marksY)
    -- The name has no set width, so it can be measured and stepped down until it fits.
    p.Big:ClearAnchors()
    p.Big:SetAnchor(CENTER, win, TOP, 0, L.bigY)

    if p.lineL then
        p.lineL:ClearAnchors()
        p.lineL:SetAnchor(TOPLEFT, win, TOPLEFT, L.side, L.lineY)
        p.lineL:SetAnchor(BOTTOMRIGHT, win, TOP, 0, L.lineY + (full and 3 or 2))
        p.lineR:ClearAnchors()
        p.lineR:SetAnchor(TOPLEFT, win, TOP, 0, L.lineY)
        p.lineR:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, -L.side, L.lineY + (full and 3 or 2))
    end
    p.Close:ClearAnchors()
    p.Close:SetAnchor(TOPRIGHT, win, TOPRIGHT, L.closeX, L.closeY)

    p.Full:SetText(full and (GetString(SI_FURYSGUILDTOOLSET_RESTORE_WINDOW)) or GetString(SI_FURYSGUILDTOOLSET_FULL_SCREEN))
    for _, key in ipairs(SHOW_BUTTONS) do
        p[key]:SetDimensions(L.bw, L.bh)
        -- 1.34.70 (Albert: the Start text looked blurry): Start and Next winner are light buttons,
        -- so their text has no shadow (Theme LIB 32).
        p[key]:SetFont(GT.Theme.Font(T.ButtonFont(L.button, key == "Start" or key == "Next")))
    end
    self:ShowPlaceButtons()
    -- The name again, at the new size.
    if self.showBigText then self:ShowSetBig(self.showBigText) end
end

-- The buttons that show sit in one row, centered at the bottom.
function Raffle:ShowPlaceButtons()
    local p, L = self:ShowParts(), self.showL
    -- 1.34.66: which buttons show is kept in p.wanted, not read back with IsHidden(): the layout
    -- runs before the window opens, and while the window is hidden the game answered "hidden"
    -- for every button, so none were placed (1.34.63 none showed, 1.34.65 two sat on one spot).
    local wanted = p.wanted or { Full = true, Start = true }
    local shown = {}
    for _, key in ipairs(SHOW_BUTTONS) do
        if wanted[key] then shown[#shown + 1] = p[key] end
    end
    local x = -(#shown * L.bw + (#shown - 1) * L.gap) / 2
    for _, button in ipairs(shown) do
        button:ClearAnchors()
        button:SetAnchor(BOTTOMLEFT, p.win, BOTTOM, x, L.buttonsY)
        x = x + L.bw + L.gap
    end
end

function Raffle:ShowButtons(start, done, nextOne)
    local p = self:ShowParts()
    p.wanted = { Full = true, Start = start, Done = done, Next = nextOne }
    p.Start:SetHidden(not start)
    p.Done:SetHidden(not done)
    p.Next:SetHidden(not nextOne)
    self:ShowPlaceButtons()
end

-- The big line (countdown, spinning names, the winner): steps down in size until it fits.
function Raffle:ShowSetBig(text)
    local p, L = self:ShowParts(), self.showL
    self.showBigText = text
    p.Big:SetText(GT.Theme.Scrub(text))   -- 1.34.78: Stealth mode (LibFury)
    local size = L.big
    p.Big:SetFont(GT.Theme.Font(ShowFont(size)))
    while p.Big:GetTextWidth() > L.width and size > 16 do
        size = size * 0.88
        p.Big:SetFont(GT.Theme.Font(ShowFont(size)))
    end
end

-- Under the ticket line: a ticked box for each winner shown, an empty one for each still to come
-- (shapes, not colors).
function Raffle:ShowMarks()
    local st = self.showState
    local p, L = self:ShowParts(), self.showL
    local count = st.list and #st.list or st.count
    if count < 2 then p.Marks:SetText(""); return end
    local size = math.floor(L.marks + 0.5)
    local marks = {}
    for i = 1, count do
        marks[i] = string.format(i <= (st.revealed or 0) and MARK_DONE or MARK_TODO, size, size)
    end
    p.Marks:SetText(table.concat(marks, "   "))
end

function Raffle:ShowTag(text)
    self:ShowParts().Tag:SetText(text)
end

-- opts.start(): run by Start. Returns the results to reveal (a list, maybe empty) and the ticket
--   total, or nil to stay waiting (it printed why).
-- opts.count: how many winners to expect (for the marks while waiting).
-- opts.print: print each winner in chat when shown; winners not shown yet are printed on close.
-- opts.after: called once a started show ends (or is closed). Default: back to the Raffle tab.
-- opts.rehearsal: a practice run (1.34.16): the title says so.
-- opts.waiting: what the prize line says while waiting.
function Raffle:OpenShow(r, opts)
    if self.showState then self:HideShow() end
    local names = {}
    for _, b in ipairs(self:GetTally(r).list) do
        if b.tickets > 0 then names[#names + 1] = b.who end
    end
    self.showState = { r = r, opts = opts, i = 0, names = names, count = opts.count or 1, phase = "ready",
        total = opts.total or (r.draw and r.draw.total) or self:GetTally(r).total }
    self:ShowSetup()
    local p = self:ShowParts()
    p.Title:SetText(opts.rehearsal and (GetString(SI_FURYSGUILDTOOLSET_REHEARSAL) .. self:Name(r)) or self:Name(r))
    self:ShowLayout()
    self:ShowReady()
    GT.Report:Hide()
    U.ShowOnTop(p.win)
    if p.win:IsHidden() then
        self.showState = nil
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_DRAW_SHOW_WINDOW_COULDN_T))
        self:Show(r)
    end
end

-- Waiting for Start: nothing drawn yet.
function Raffle:ShowReady()
    local st = self.showState
    local p = self:ShowParts()
    p.Prize:SetText(st.opts.waiting or "")
    self:ShowTag(GetString(SI_FURYSGUILDTOOLSET_READY))
    p.Big:SetColor(T.TEXT:UnpackRGBA())
    self:ShowSetBig(GetString(SI_FURYSGUILDTOOLSET_GOOD_LUCK))
    p.Sub:SetText(st.total > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_IN_THE_DRAW), LibFury.Num(st.total)) or GetString(SI_FURYSGUILDTOOLSET_PRACTICE_RUN_WITH_SAMPLE_NAMES))
    self:ShowMarks()
    self:ShowButtons(true, false, false)
end

function Raffle:ShowStart()
    local st = self.showState
    if not st or st.phase ~= "ready" then return end
    local list, total = st.opts.start()
    if not list then return end
    st.list, st.started = list, true
    if total then st.total = total end
    if #st.names == 0 then
        for _, res in ipairs(list) do st.names[#st.names + 1] = res.who end
    end
    if #list == 0 then self:HideShow(); return end
    self:ShowNext()
end

function Raffle:ToggleFullScreen()
    self.sv.showFull = not self.sv.showFull
    if self.showState then self:ShowLayout() end
end

function Raffle:FullTip()
    if self.sv.showFull then
        return GetString(SI_FURYSGUILDTOOLSET_BACK_TO_THE_DRAW_SHOW_WINDOW)
    end
    return GetString(SI_FURYSGUILDTOOLSET_FILLS_THE_WHOLE_SCREEN_WITH_THE)
end

function Raffle:StartTip()
    local st = self.showState
    if st and st.opts.rehearsal then
        return GetString(SI_FURYSGUILDTOOLSET_PICKS_PRETEND_WINNERS_AND_STARTS_THE)
    end
    if st and st.opts.replay then
        return GetString(SI_FURYSGUILDTOOLSET_PLAYS_THE_SHOW_AGAIN_WITH_THE)
    end
    return GetString(SI_FURYSGUILDTOOLSET_DRAWS_THE_WINNERS_NOW_AND_STARTS)
end

function Raffle:CloseTip()
    local st = self.showState
    if st and not st.started then
        return GetString(SI_FURYSGUILDTOOLSET_CLOSE_ESC_NOTHING_HAS_BEEN_DRAWN)
    end
    return GetString(SI_FURYSGUILDTOOLSET_CLOSE_ESC_WINNERS_NOT_SHOWN_YET)
end

-- 1.34.16: a practice run of the draw show, to try it before going live. At Start, pretend
-- winners are picked from the tickets sold so far (sample names when there are none yet).
-- Nothing is drawn, saved, printed as a result, posted or mailed, and the real draw is not affected.
function Raffle:RehearseShow(r)
    local wanted = math.max(r.winners or 1, 1)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_REHEARSAL_CLICK_START_FOR))
    self:OpenShow(r, { rehearsal = true, count = wanted, waiting = self:WaitingText(r, wanted),
        start = function()
            local tally = self:GetTally(r)
            local results, total = {}, tally.total
            if total > 0 then
                for _ = 1, wanted do
                    if not self:DrawOne(r, tally, results) then break end
                end
            end
            if #results == 0 then
                total = 100
                local sample = { "@Sample.Winner", "@Practice.Run", "@Test.Buyer", "@Rehearsal.Name" }
                for i = 1, wanted do
                    local ticket = math.random(total)
                    results[i] = { n = i, slot = i, ticket = ticket, who = sample[(i - 1) % #sample + 1], from = ticket, to = ticket, tickets = 1 }
                end
            end
            return results, total
        end,
        after = function()
            U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_REHEARSAL_OVER_NOTHING_WAS))
            self:Show(r)
        end })
end

function Raffle:ReplayShow(r)
    local list = {}
    for _, res in ipairs(r.draw and r.draw.results or {}) do
        if not res.void then list[#list + 1] = res end
    end
    if #list == 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_THIS_RAFFLE_HAS_NO_WINNERS_TO)); return end
    table.sort(list, function(a, b) return Slot(a) < Slot(b) end)
    self:OpenShow(r, { replay = true, count = #list, waiting = self:WaitingText(r, #list),
        start = function() return list end })
end

-- The prize line while waiting: "3 winners: prize; prize; prize" or "The prize: X".
function Raffle:WaitingText(r, count)
    local prizes = self:Prizes(r)
    local text = #prizes > 0 and table.concat(prizes, ", ") or ""
    if count > 1 then
        return text ~= "" and string.format(GetString(SI_FURYSGUILDTOOLSET_WINNERS_2), count, text) or string.format(GetString(SI_FURYSGUILDTOOLSET_WINNERS_3), count)
    end
    return text ~= "" and string.format(GetString(SI_FURYSGUILDTOOLSET_THE_PRIZE_TEXT), text) or ""
end

function Raffle:ShowNext()
    local st = self.showState
    if not st or not st.list then return end
    st.i = st.i + 1
    local res = st.list[st.i]
    if not res then self:HideShow(); return end
    local p = self:ShowParts()
    self:ShowButtons(false, false, false)
    local prize = self:PrizeFor(st.r, Slot(res))
    local count = #st.list > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_WINNER_OF), st.i, #st.list) or GetString(SI_FURYSGUILDTOOLSET_THE_WINNER)
    if res.replaces then count = GetString(SI_FURYSGUILDTOOLSET_REPLACEMENT_WINNER) end
    p.Prize:SetText(prize and prize ~= "" and (count .. ": " .. prize) or count)
    self:ShowTag(GetString(SI_FURYSGUILDTOOLSET_COUNTDOWN))
    p.Big:SetColor(T.VIOLET:UnpackRGBA())
    self:ShowSetBig("")
    p.Sub:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_IN_THE_DRAW), LibFury.Num(st.total)))
    self:ShowMarks()
    st.res = res
    st.phase = "count"
    st.start = GetGameTimeMilliseconds()
    st.shown = nil
    EVENT_MANAGER:RegisterForUpdate(SHOW_NAME, SHOW_TICK_MS, function() self:ShowTick() end)
    self:ShowTick()
end

function Raffle:ShowTick()
    local st = self.showState
    if not st then self:StopShowTimer(); return end
    local p = self:ShowParts()
    local now = GetGameTimeMilliseconds()
    if st.phase == "count" then
        local left = self.sv.showCountdown - math.floor((now - st.start) / 1000)
        if left > 0 then
            if st.shown ~= left then
                st.shown = left
                p.Big:SetColor(T.VIOLET:UnpackRGBA())
                self:ShowSetBig(tostring(left))
                ShowSound(self, SOUNDS.DEFAULT_CLICK)
            end
            return
        end
        st.phase, st.spinStart, st.nextFlip = "spin", now, now
        self:ShowTag(GetString(SI_FURYSGUILDTOOLSET_DRAWING))
        p.Big:SetColor(T.TEXT:UnpackRGBA())
    end
    if st.phase == "spin" then
        local spinMs = self.sv.showSpin * 1000
        local done = (now - st.spinStart) / spinMs
        if done >= 1 then
            self:Reveal()
            return
        end
        if now >= st.nextFlip then
            self:ShowSetBig(st.names[math.random(#st.names)])
            p.Sub:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKET_2), math.random(math.max(st.total, 1))))
            ShowSound(self, SOUNDS.DEFAULT_CLICK)
            -- Starts fast and slows down toward the end.
            st.nextFlip = now + 60 + math.floor(done * done * 450)
        end
    end
end

function Raffle:Reveal()
    local st = self.showState
    self:StopShowTimer()
    local res = st.res
    st.phase = "shown"
    st.revealed = st.i
    local p = self:ShowParts()
    self:ShowTag(GetString(SI_FURYSGUILDTOOLSET_WINNER_2))
    p.Big:SetColor(T.GOLD:UnpackRGBA())
    self:ShowSetBig(res.who)
    p.Sub:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKET_OF_HELD_TICKETS), res.ticket, LibFury.Num(st.total), HeldText(res)))
    self:ShowMarks()
    ShowSound(self, SOUNDS.LEVEL_UP)
    if st.opts.print then self:PrintResult(st.r, res) end
    self:ShowButtons(false, true, st.i < #st.list)
end

function Raffle:StopShowTimer()
    EVENT_MANAGER:UnregisterForUpdate(SHOW_NAME)
end

function Raffle:HideShow()
    SCENE_MANAGER:HideTopLevel(FurysGuildToolset_RaffleShow)
    self:ShowClosed()   -- the window's OnHide calls it too; it only runs once
end

-- The window closed (button, X or Esc). Before Start nothing was drawn. After Start, winners
-- not revealed yet go to chat, so nothing is lost.
function Raffle:ShowClosed()
    self:StopShowTimer()
    local st = self.showState
    if not st then return end
    self.showState = nil
    self.showBigText = nil
    if not st.started then
        if not st.opts.replay then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_CLOSED_BEFORE_START_NOTHING))
        end
        self:Show(st.r)
        return
    end
    if st.opts.print then
        for i = (st.revealed or 0) + 1, #st.list do self:PrintResult(st.r, st.list[i]) end
    end
    if st.opts.after then st.opts.after() else self:Show(st.r) end
end

-- Guild chat ----------------------------------------------------------------------
-- The addon can't send chat: each part goes in the guild chat box and you press Enter.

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

-- Prizes: one per line or separated by ";" (1.7.0). The first goes to the winner of draw 1,
-- and so on. A single prize is everyone's prize.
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
        ways[#ways + 1] = string.format(self:Shares(r, false) and GetString(SI_FURYSGUILDTOOLSET_OUT_WAY_BANK_EXACT) or GetString(SI_FURYSGUILDTOOLSET_OUT_WAY_BANK), U.GuildName(r.guildId))
    end
    if r.useMail then
        local word = zo_strtrim(r.mailSubject or "")
        ways[#ways + 1] = word ~= "" and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WAY_MAIL_SUBJECT), GetDisplayName(), word) or string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WAY_MAIL), GetDisplayName())
    end
    return ways
end

-- "A or B" for posts.
function Raffle:WaysText(r)
    return table.concat(self:Ways(r), " " .. GetString(SI_FURYSGUILDTOOLSET_OUT_OR) .. " ")
end

function Raffle:Rules(r)
    local id = r.winners == 1 and SI_FURYSGUILDTOOLSET_OUT_RULES_1 or (r.oneWin and SI_FURYSGUILDTOOLSET_OUT_RULES_N_ONE_WIN or SI_FURYSGUILDTOOLSET_OUT_RULES_N)
    local rules = string.format(GetString(id), r.winners)
    if r.maxTickets > 0 then rules = rules .. " " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_UP_TO), r.maxTickets) end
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
    local head = #self:Prizes(r) > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_HEAD_PRIZES), self:PrizeListText(r)) or string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_HEAD_PRIZE), self:PrizeText(r))
    -- 1.30.1 (Albert): short wording, so the announcement with its totals fits one chat message.
    -- Each sentence is its own entry: if long prizes push it over, it splits between sentences.
    local entries = {
        head,
        string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_TICKETS_ARE), U.FormatGold(r.price), self:WaysText(r), U.FormatGold(r.price)),
        when,
        self:Rules(r),
    }
    -- 1.30.0 (Albert): the running totals go out with the announcement.
    if self:GetTally(r).total > 0 then entries[#entries + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SO_FAR), self:TotalsText(r)) end
    return SplitParts("", entries, GetString(SI_FURYSGUILDTOOLSET_OUT_GOOD_LUCK))
end

function Raffle:Buyers(r)
    local buyers = 0
    for _, b in ipairs(self:GetTally(r).list) do if b.tickets > 0 then buyers = buyers + 1 end end
    return buyers
end

-- The running totals (1.30.0): "705 tickets, 14 buyers, 680,000g". Tickets are
-- those in the draw (bought or given by hand), buyers are the people holding at least one, and
-- the gold is everything paid for this raffle. After the draw, tickets is the number drawn from.
function Raffle:TotalsText(r)
    local tally = self:GetTally(r)
    local tickets = r.draw and r.draw.total or tally.total
    local buyers = self:Buyers(r)
    local buyersText = string.format(buyers == 1 and GetString(SI_FURYSGUILDTOOLSET_OUT_BUYERS_1) or GetString(SI_FURYSGUILDTOOLSET_OUT_BUYERS_N), LibFury.Num(buyers))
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
                self:ForPrize(r, res), res.replaces and (", " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_REPLACING), res.replaces)) or "")
        end
    end
    return SplitParts(header, entries, GetString(SI_FURYSGUILDTOOLSET_OUT_CONGRATS))
end

-- Discord ---------------------------------------------------------------------------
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
    -- 1.20.0: who has tickets so far, so buyers can see theirs were counted.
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
                (#self:Prizes(r) > 1 and prize) and (" " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_D_WINS), prize)) or "", res.ticket, HeldText(res),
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

-- Report tab ----------------------------------------------------------------------

local STATUS_TEXT = {
    setup = GetString(SI_FURYSGUILDTOOLSET_NOT_STARTED_SET_IT_UP_WITH),
    scheduled = GetString(SI_FURYSGUILDTOOLSET_SALES_START_IN),
    selling = GetString(SI_FURYSGUILDTOOLSET_SALES_END_IN),
    closed = GetString(SI_FURYSGUILDTOOLSET_SALES_ENDED),
    drawn = GetString(SI_FURYSGUILDTOOLSET_WINNERS_DRAWN_2),
}

function Raffle:TabSummary()
    if self.view == "unassigned" then return self:UnassignedSummary() end
    local r = self:Cur()
    local status = self:Status(r)
    local now = GetTimeStamp()
    local head
    if status == "setup" then head = STATUS_TEXT.setup
    elseif status == "scheduled" then head = string.format(STATUS_TEXT.scheduled, Clock(self:StartTime(r) - now), NiceDate(self:StartTime(r)))
    elseif status == "selling" then head = string.format(STATUS_TEXT.selling, Clock(self:EndTime(r) - now), NiceDate(self:EndTime(r)))
    elseif status == "closed" then head = string.format(STATUS_TEXT.closed, NiceDate(self:EndTime(r)))
    else head = string.format(STATUS_TEXT.drawn, NiceDate(r.draw.ts)) end
    if self:Multi() then head = string.format(GetString(SI_FURYSGUILDTOOLSET_RAFFLES), self:Name(r), #self.sv.raffles, head) end
    local open = self:OpenUnclear()
    local extra = open > 0 and string.format(GetString(open == 1 and SI_FURYSGUILDTOOLSET_UNASSIGNED_NEW_OTHER_RAFFLES_1_PAYMENT or SI_FURYSGUILDTOOLSET_UNASSIGNED_NEW_OTHER_RAFFLES_N_PAYMENTS), open) or ""
    if not self:HasSource(r) then return head .. extra end
    local tally = self:GetTally(r)
    local loading = self:IsCaughtUp(r) and "" or GetString(SI_FURYSGUILDTOOLSET_BANK_HISTORY_STILL_LOADING)
    local where = {}
    if r.useBank and r.guildId ~= 0 then where[#where + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_NAME), U.GuildName(r.guildId)) end
    if r.useMail then where[#where + 1] = "mail" .. (Keyword(r) ~= "" and string.format(" (\"%s\")", r.mailSubject) or "") end
    local warnings = ""
    for _, text in ipairs(self:Warnings(r)) do warnings = warnings .. "  |c" .. GT.Theme.HEX.ORANGE .. text .. "|r" end
    -- 1.29.0: mailed ticket gold you passed on to the bank, and what you still hold.
    local owed = r.passMail and self:Routing().owed or 0
    if tally.passed > 0 then extra = extra .. string.format(GetString(SI_FURYSGUILDTOOLSET_MAILED_GOLD_YOU_PUT_IN_THE), U.FormatGold(tally.passed)) end
    if owed > 0 then extra = extra .. string.format(GetString(SI_FURYSGUILDTOOLSET_MAILED_GOLD_YOU_STILL_HOLD_YOUR), U.FormatGold(owed)) end
    -- 1.30.0 (Albert): the running totals come first, right after the countdown.
    local sold = ""
    if status == "selling" then sold = string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_SO_FAR), self:TotalsText(r))
    elseif status == "closed" or status == "drawn" then sold = string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_3), self:TotalsText(r)) end
    return string.format(GetString(r.winners == 1 and SI_FURYSGUILDTOOLSET_A_TICKET_1_WINNER or SI_FURYSGUILDTOOLSET_A_TICKET_N_WINNERS), head, sold,
        table.concat(where, " + "), self:PrizeText(r),
        U.FormatGold(r.price), r.winners, (r.oneWin and r.winners > 1) and (GetString(SI_FURYSGUILDTOOLSET_ONE_EACH)) or "",
        loading) .. self:PrizeWarning(r) .. warnings .. extra
end

-- A warning on the top line when several prizes are listed but the number of winners differs.
function Raffle:PrizeWarning(r)
    local count = #self:Prizes(r)
    if count < 2 or count == r.winners then return "" end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_PRIZES_LISTED_FOR_WINNERS), count, r.winners)
end

function Raffle:ResultText(r, b)
    local parts = {}
    for _, res in ipairs(self:WinsOf(r, b.who)) do
        local prize = #self:Prizes(r) > 1 and self:PrizeFor(r, Slot(res))
        parts[#parts + 1] = res.void and string.format(GetString(SI_FURYSGUILDTOOLSET_DRAW_VOID), res.n)
            or (prize and string.format(GetString(SI_FURYSGUILDTOOLSET_WON), prize) or string.format(GetString(SI_FURYSGUILDTOOLSET_WON_DRAW), res.n))
    end
    if #parts > 0 then return table.concat(parts, ", ") end
    if b.excluded then return GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT) end
    return ""
end

-- 1.34.44: before the draw, with ticket confirmations on, the Result column shows who is confirmed.
function Raffle:RowResult(r, b)
    local text = self:ResultText(r, b)
    if text == "" and self:ConfirmOn() and not r.draw then return self:ConfirmState(r, b) end
    return text
end

function Raffle:RowTooltip(r, b)
    local lines = { b.who }
    if #b.ranges > 0 then lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_TICKETS_2) .. Raffle.NumbersText(b.ranges) end
    local paid = b.deposits == 1 and (b.mails == 1 and SI_FURYSGUILDTOOLSET_PAID_BANK_1_DEPOSIT_1_MAIL or SI_FURYSGUILDTOOLSET_PAID_BANK_1_DEPOSIT_N_MAILS)
        or (b.mails == 1 and SI_FURYSGUILDTOOLSET_PAID_BANK_N_DEPOSITS_1_MAIL or SI_FURYSGUILDTOOLSET_PAID_BANK_N_DEPOSITS_N_MAILS)
    lines[#lines + 1] = string.format(GetString(paid), U.FormatGold(b.gold), b.deposits, b.mails)
    if b.overCap > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_OVER_THE_CAP_OF), b.overCap, r.maxTickets) end
    if b.refund > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_NOT_USED_EACH_PAYMENT_S_REMAINDER), U.FormatGold(b.refund), b.overCap > 0 and (GetString(SI_FURYSGUILDTOOLSET_AND_GOLD_OVER_THE_LIMIT)) or "") end
    if zo_strlower(b.who) == zo_strlower(GetDisplayName()) then
        local tally, owed = self:GetTally(r), self:Routing().owed
        if tally.passed > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OF_YOUR_BANK_DEPOSITS_WAS_TICKET), U.FormatGold(tally.passed)) end
        if owed > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_STILL_HOLD_OF_MAILED_TICKET), U.FormatGold(owed)) end
    end
    for _, c in ipairs(r.changes) do
        if c.who == b.who then lines[#lines + 1] = string.format("%s: %s", U.ShownDate(c.ts), c.text) end
    end
    if self:ConfirmOn() then
        local c = r.confirmed[b.who]
        if c then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION), c.how == "hand" and (GetString(SI_FURYSGUILDTOOLSET_MARKED)) or GetString(SI_FURYSGUILDTOOLSET_MAILED), U.ShownDate(c.ts), TicketsWord(c.n or 0))
        elseif b.tickets > 0 then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_NO_TICKET_CONFIRMATION_YET)
        end
    end
    for _, res in ipairs(self:WinsOf(r, b.who)) do
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_DRAW_TICKET_OF), res.n, res.ticket, r.draw.total, self:ForPrize(r, res), res.void and (GetString(SI_FURYSGUILDTOOLSET_VOIDED)) or "")
    end
    return table.concat(lines, "\n")
end

function Raffle:RowMenu(r, b)
    local items = GT.Report.ContactItems(b.who, { guildId = r.guildId })
    for _, res in ipairs(self:WinsOf(r, b.who)) do
        if not res.void then
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MAIL_PRIZE_TO) .. b.who, fn = function() self:MailWinner(r, res) end }
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_VOID_WIN_DRAW_A_REPLACEMENT), fn = function() self:Redraw(r, b.who) end }
            break
        end
    end
    if not r.draw then
        -- 1.29.0 (Albert): a box to type the amount, instead of Add 1 / Add 5 / Remove 1.
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ADD_TICKETS), fn = function() self:AskTickets(r, b.who, true) end }
        if b.tickets > 0 then items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REMOVE_TICKETS), fn = function() self:AskTickets(r, b.who, false) end } end
        items[#items + 1] = { label = b.excluded and (GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_IN_THE_DRAW)) or GetString(SI_FURYSGUILDTOOLSET_LEAVE_OUT_OF_THE_DRAW), fn = function() self:SetExcluded(r, b.who, not b.excluded) end }
        if b.adjust ~= 0 or b.excluded then items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_UNDO_HAND_CHANGES), fn = function() self:ResetHand(r, b.who) end } end
    end
    -- 1.34.44: ticket confirmations, one at a time.
    if self:ConfirmOn() and self:CanConfirm(r) and b.tickets > 0 and not IsMe(b.who) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MAIL_TICKET_CONFIRMATION), fn = function() self:WriteConfirm(r, b.who) end }
        if self:NeedsConfirm(r, b) then
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MARK_AS_CONFIRMED_NO_MAIL), fn = function() self:MarkConfirmed(r, b.who, b.tickets, "hand") end }
        elseif r.confirmed[b.who] then
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MARK_AS_NOT_CONFIRMED), fn = function() r.confirmed[b.who] = nil; GT.Report:RefreshIfShown() end }
        end
    end
    return items
end

function Raffle:MailWinner(r, res)
    local prize = self:PrizeFor(r, Slot(res)) or self:PrizeText(r)
    local body = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WIN_BODY), res.ticket, res.n, prize)
    GT.Actions.Warn(res.who, GetString(SI_FURYSGUILDTOOLSET_OUT_WIN_SUBJECT), body, "mail")
end

-- Ticket confirmations (1.34.44, Albert) ----------------------------------------------
-- A mail to each ticket holder saying their tickets are in: how many, their numbers, when
-- sales end. Off until turned on (Guild Toolset settings > Raffle > Ticket confirmations).
-- r.confirmed[who] = { n = tickets confirmed, ts = when }: someone whose tickets went up since
-- (or who never had one) is waiting for a confirmation.
-- How they go out:
--   * the Send confirmations button on the Raffle tab mails everyone waiting, after a
--     pop-up that says how many and roughly how long;
--   * when a payment arrives, depending on "When a payment arrives": nothing (button only),
--     a chat line with a [Mail confirmation] link that opens the mail for you to press Send,
--     or Send it automatically (only for payments that arrive after you picked that).
-- Background mails go through GT.Actions.SendMailNow, the queue the demotion and welcome mails
-- use: one mail at a time, each opening the mailbox quietly, waiting while you're in combat,
-- busy or at your own mailbox, and trying each mail up to 3 times. That paces them well below
-- the game's mail limits (roughly one every 15 seconds).

local CONFIRM_SUBJECT = GetString(SI_FURYSGUILDTOOLSET_OUT_CONFIRM_SUBJECT)
local CONFIRM_BODY = GetString(SI_FURYSGUILDTOOLSET_OUT_CONFIRM_BODY)
-- Before 2026.12.21 the English subject was saved as the setting; it now means "the built-in one".
local OLD_CONFIRM_SUBJECT = "Raffle tickets received"
local CONFIRM_MODES = { "button", "link", "auto" }
local CONFIRM_MODE_NAMES = { GetString(SI_FURYSGUILDTOOLSET_NOTHING_I_USE_THE_SEND_CONFIRMATIONS), GetString(SI_FURYSGUILDTOOLSET_CHAT_LINE_WITH_A_LINK_TO), GetString(SI_FURYSGUILDTOOLSET_SEND_IT_AUTOMATICALLY) }
local MAIL_BODY_MAX = 700
local CONFIRM_DELAY_MS = 30000   -- wait this long after a payment, so several payments in a row get one mail
local SECONDS_PER_MAIL = 15      -- rough pace of the background mail queue, for the pop-up


function Raffle:ConfirmOn()
    return self.sv.enabled and self.sv.confirm
end

-- Is this buyer waiting for a confirmation? (Holds tickets, and more than the last one said.)
function Raffle:NeedsConfirm(r, b)
    if b.tickets <= 0 or IsMe(b.who) then return false end
    local c = r.confirmed[b.who]
    return not c or b.tickets > (c.n or 0)
end

-- Can this raffle still send confirmations? While selling, and after sales end until the draw.
function Raffle:CanConfirm(r)
    local status = self:Status(r)
    return status == "selling" or status == "closed"
end

function Raffle:Waiting(r)
    local list = {}
    if not self:HasSource(r) then return list end
    for _, b in ipairs(self:GetTally(r).list) do
        if self:NeedsConfirm(r, b) then list[#list + 1] = b end
    end
    return list
end

local function FillConfirm(text, values)
    return ((text or ""):gsub("{(%a+)}", function(key) return values[key] end))
end

-- When sales end, for the mail: "Sat Dec 5, 9:20 PM (in 3d 2h)". Buyers may live in another
-- time zone, so the time left comes with it.
function Raffle:ConfirmEndText(r)
    local finish = self:EndTime(r)
    if not finish then return GetString(SI_FURYSGUILDTOOLSET_OUT_END_SOON) end
    local left = finish - GetTimeStamp()
    if left <= 0 then return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_END_ENDED), MailDate(finish)) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_END_IN), MailDate(finish), NiceLeft(left))
end

function Raffle:ConfirmText(r, b)
    local values = {
        name = b.who,
        raffle = self:Name(r),
        tickets = TicketsWord(b.tickets),
        numbers = #b.ranges > 0 and Raffle.NumbersText(b.ranges) or GetString(SI_FURYSGUILDTOOLSET_OUT_NUMBERED_AT_DRAW),
        gold = U.FormatGold(b.gold),
        ["end"] = self:ConfirmEndText(r),
    }
    local saved = self.sv.confirmSubject
    if saved == OLD_CONFIRM_SUBJECT then saved = "" end
    local subject = zo_strtrim(FillConfirm(saved, values))
    if subject == "" then subject = CONFIRM_SUBJECT end
    local template = zo_strtrim(self.sv.confirmBody or "") ~= "" and self.sv.confirmBody or CONFIRM_BODY
    local body = FillConfirm(template, values)
    -- A long list of ticket numbers can run past the game's mail length; shorten it.
    if #body > MAIL_BODY_MAX and #b.ranges > 1 then
        values.numbers = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_NUMBER_GROUPS), #b.ranges, b.ranges[1][1], b.ranges[#b.ranges][2])
        body = FillConfirm(template, values)
    end
    if #body > MAIL_BODY_MAX then body = body:sub(1, MAIL_BODY_MAX) end
    return subject, body
end

function Raffle:MarkConfirmed(r, who, n, how)
    r.confirmed[who] = { n = n, ts = GetTimeStamp(), how = how }
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)   -- 2026.12.23.04
    GT.Report:RefreshIfShown()
end

-- One background mail. tickets: what the mail says, saved as confirmed once the server takes it.
function Raffle:QueueConfirm(r, b, onDone)
    local key = r.id .. ":" .. b.who
    self.queued = self.queued or {}
    if self.queued[key] then return nil end
    local who, tickets = b.who, b.tickets
    local subject, body = self:ConfirmText(r, b)
    -- 1.34.45: the text is made again right before it goes out, so tickets bought while it
    -- waited in the queue are in it (and a buyer marked by hand meanwhile is skipped).
    local function Build()
        self:Dirty()
        local now = self:GetTally(r).byName[who]
        if not now or not self:NeedsConfirm(r, now) then return nil end
        tickets = now.tickets
        return self:ConfirmText(r, now)
    end
    local job = GT.Actions.SendMailNow(who, subject, body, function(ok, why)
        self.queued[key] = nil
        if ok then self:MarkConfirmed(r, who, tickets, "mail") end
        if onDone then onDone(ok, why, who) end
        -- 1.34.45: anything that came in while this one was on its way gets its turn.
        self:ConfirmSoon()
        GT.Report:RefreshIfShown()
    end, Build)
    self.queued[key] = job
    return job
end

-- The Send confirmations button: everyone waiting in the raffle shown, after a pop-up.
-- While a batch is sending, the same button stops it.
function Raffle:SendConfirmations(r)
    if self.batch then
        GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_STOP_SENDING_CONFIRMATIONS), string.format(GetString(SI_FURYSGUILDTOOLSET_OF_CONFIRMATIONS_SENT_SO_FAR_STOP),
            self.batch.done, self.batch.total), function() self:StopBatch() end)
        return
    end
    if not self:CanConfirm(r) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATIONS_GO_OUT_WHILE_TICKET_SALES), self:Tag(r))
        return
    end
    local waiting = {}
    self.queued = self.queued or {}
    for _, b in ipairs(self:Waiting(r)) do
        if not self.queued[r.id .. ":" .. b.who] then waiting[#waiting + 1] = b end
    end
    if #waiting == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_EVERYONE_HOLDING_TICKETS_HAS_HAD_A), self:Tag(r))
        return
    end
    local minutes = math.max(1, math.ceil(#waiting * SECONDS_PER_MAIL / 60))
    local names = {}
    for i, b in ipairs(waiting) do
        if i > 8 then names[#names + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE), #waiting - 8); break end
        names[#names + 1] = string.format("%s (%s)", b.who, TicketsWord(b.tickets))
    end
    local textId = #waiting == 1 and (minutes == 1 and SI_FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_1_BUYER_1_MINUTE or SI_FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_1_BUYER_N_MINUTES)
        or (minutes == 1 and SI_FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_N_BUYERS_1_MINUTE or SI_FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_N_BUYERS_N_MINUTES)
    local text = string.format(GetString(textId), #waiting, self:Name(r), table.concat(names, ", "), SECONDS_PER_MAIL, minutes)
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SEND_CONFIRMATIONS), text, GetString(SI_FURYSGUILDTOOLSET_SEND), function()
        local batch = { total = #waiting, done = 0, failed = 0, jobs = {}, r = r }
        self.batch = batch
        local function Done(ok, why, who)
            if self.batch ~= batch then return end
            if ok then
                batch.done = batch.done + 1
                U.Print(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_SENT_TO_OF), self:Tag(r), who, batch.done, batch.total)
            elseif why == "skipped" or why == "self" then
                batch.skipped = (batch.skipped or 0) + 1
            elseif why ~= "stopped" then
                batch.failed = batch.failed + 1
                U.Print(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_TO_DIDN_T_GO_THROUGH), self:Tag(r), who, why or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN))
            end
            if batch.done + batch.failed + (batch.skipped or 0) >= batch.total then
                self.batch = nil
                U.Print(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATIONS_DONE_SENT), self:Tag(r), batch.done, batch.failed > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_FAILED), batch.failed) or "")
            end
            self:UpdateConfirmBar()
        end
        for _, b in ipairs(waiting) do
            local job = self:QueueConfirm(r, b, Done)
            if job then batch.jobs[#batch.jobs + 1] = job else batch.total = batch.total - 1 end
        end
        U.Print(GetString(batch.total == 1 and SI_FURYSGUILDTOOLSET_SENDING_IN_THE_BACKGROUND_1_CONFIRMATION or SI_FURYSGUILDTOOLSET_SENDING_IN_THE_BACKGROUND_N_CONFIRMATIONS), self:Tag(r), batch.total)
        self:UpdateConfirmBar()
    end)
end

function Raffle:StopBatch()
    local batch = self.batch
    if not batch then return end
    self.batch = nil
    local stopped = 0
    for _, job in ipairs(batch.jobs) do
        if not job.token and not job.cancelled then
            job.cancelled = true
            stopped = stopped + 1
        end
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_STOPPED_SENT_NOT_SENT_THEY_STAY), self:Tag(batch.r), batch.done, stopped)
    self:UpdateConfirmBar()
end

-- Opens one confirmation in the mail window for you to press Send (chat link, right-click).
function Raffle:WriteConfirm(r, who)
    local b = self:GetTally(r).byName[who]
    if not b or b.tickets <= 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_HOLDS_NO_TICKETS_NOW), self:Tag(r), who)
        return
    end
    if IsMe(who) then U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_S_YOUR_OWN_ACCOUNT_AND), self:Tag(r)); return end
    local subject, body = self:ConfirmText(r, b)
    self.composing = { r = r, who = who, n = b.tickets, at = GetTimeStamp() }
    GT.Actions.Warn(who, subject, body, "mail")
end

-- SendMail is what the mail window's Send button calls; note who it went to, so a successful
-- send of a confirmation opened above marks it (EVENT_MAIL_SEND_SUCCESS).
function Raffle:OnSendMail(to)
    self.lastSendTo = zo_strlower(U.NormalizeName(to))
end

function Raffle:OnMailSent(playerName)
    local c = self.composing
    if not c then return end
    local to = (playerName and playerName ~= "") and zo_strlower(U.NormalizeName(playerName)) or self.lastSendTo
    if to == zo_strlower(c.who) and GetTimeStamp() - c.at < 3600 then
        self.composing = nil
        self:MarkConfirmed(c.r, c.who, c.n, "mail")
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_TO_SENT), self:Tag(c.r), c.who)
    end
end

-- After a payment (or bank history catching up): wait a little, then act on "When a payment arrives".
function Raffle:ConfirmSoon()
    if not self:ConfirmOn() or self.confirmTimer then return end
    self.confirmTimer = true
    zo_callLater(function()
        self.confirmTimer = nil
        self:CheckConfirms()
    end, CONFIRM_DELAY_MS)
end

function Raffle:CheckConfirms()
    if not self:ConfirmOn() then return end
    local mode = self.sv.confirmMode
    if mode == "button" then GT.Report:RefreshIfShown(); return end
    self.told = self.told or {}
    self.queued = self.queued or {}
    local links, loading = {}, false
    self:Dirty()
    for _, r in ipairs(self.sv.raffles) do
        if self:CanConfirm(r) and not self:IsCaughtUp(r) then loading = true end
        if self:CanConfirm(r) and self:IsCaughtUp(r) then
            for _, b in ipairs(self:Waiting(r)) do
                local key = r.id .. ":" .. b.who
                if mode == "auto" then
                    -- Only payments seen after Send it automatically was picked; older ones use the button.
                    -- 1.34.45: "seen", not "paid": a mail sent earlier but found in the mailbox now counts as new.
                    self.autoFailed = self.autoFailed or {}
                    if b.seen >= (self.sv.confirmSince or 0) and not self.queued[key] and b.tickets > (self.autoFailed[key] or 0) then
                        local ahead = GT.Actions.MailsWaiting()
                        if self:QueueConfirm(r, b, function(ok, why, who)
                            if ok then U.Tell("raffle", "minor", GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_SENT_TO), self:Tag(r), who)
                            elseif why ~= "stopped" and why ~= "skipped" and why ~= "self" then
                                self.autoFailed[key] = b.tickets   -- not again on its own until they buy more; the button still can
                                U.Tell("raffle", "imp", GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_TO_DIDN_T_GO_THROUGH_2), self:Tag(r), who, why or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)) end
                        end) and ahead > 0 then
                            U.Tell("raffle", "minor", GetString(ahead == 1 and SI_FURYSGUILDTOOLSET_CONFIRMATION_FOR_IS_QUEUED_BEHIND_1_MAIL or SI_FURYSGUILDTOOLSET_CONFIRMATION_FOR_IS_QUEUED_BEHIND_N_MAILS), self:Tag(r), b.who, ahead)
                        end
                    end
                elseif (self.told[key] or 0) < b.tickets then
                    self.told[key] = b.tickets
                    links[#links + 1] = { r = r, b = b }
                end
            end
        end
    end
    -- 1.34.45: bank history still loading: look again later instead of dropping the check.
    if loading then self:ConfirmSoon() end
    if #links > 3 then
        U.Tell("raffle", "imp", GetString(SI_FURYSGUILDTOOLSET_RAFFLE_TICKET_HOLDERS_ARE_WAITING_FOR), #links)
    else
        for _, l in ipairs(links) do
            local data = table.concat({ "furygmt", "raffleconfirm", l.r.id, l.b.who }, ":")
            U.Tell("raffle", "imp", GetString(SI_FURYSGUILDTOOLSET_HOLDS_NOT_CONFIRMED_YET_MAIL_CONFIRMATION), self:Tag(l.r), l.b.who, TicketsWord(l.b.tickets), data)
        end
    end
    GT.Report:RefreshIfShown()
end

-- The chat link (handled by Recruit:OnLink, which owns the "furygmt" link type).
function Raffle:FromLink(raffleId, who)
    local r = self:ById(tonumber(raffleId))
    if not r then U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_RAFFLE_IS_GONE)); return end
    self:WriteConfirm(r, who)
end

function Raffle:ConfirmState(r, b)
    if b.tickets <= 0 then return "" end
    if IsMe(b.who) then return GetString(SI_FURYSGUILDTOOLSET_YOU_NO_MAIL) end
    local c = r.confirmed[b.who]
    if self.queued and self.queued[r.id .. ":" .. b.who] then return GetString(SI_FURYSGUILDTOOLSET_MAIL_QUEUED) end
    if not c then return GetString(SI_FURYSGUILDTOOLSET_NOT_CONFIRMED) end
    if b.tickets > (c.n or 0) then return string.format(GetString(SI_FURYSGUILDTOOLSET_NOT_CONFIRMED_2), b.tickets - (c.n or 0)) end
    return GetString(SI_FURYSGUILDTOOLSET_CONFIRMED)
end

-- The button in the title row of the Raffle tab.
function Raffle:ConfirmBar()
    if self.confirmBar then return self.confirmBar end
    local bar = WINDOW_MANAGER:CreateControl("FurysGuildToolset_RaffleConfirmBar", FurysGuildToolset_Report, CT_CONTROL)
    bar:SetDimensions(260, 30)
    bar:SetAnchor(RIGHT, FurysGuildToolset_ReportSettings, LEFT, -12, 0)
    bar:SetDrawLayer(DL_CONTROLS)
    bar:SetHidden(true)
    local button = GT.Theme.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Send", bar, "ZO_DefaultButton"))
    button:SetDimensions(260, 28)
    button:SetAnchor(RIGHT, bar, RIGHT, 0, 0)
    button:SetHandler("OnClicked", function() self:SendConfirmations(self:Cur()) end)
    GT.Report.SetTip(button, function()
        if self.batch then
            return string.format(GetString(SI_FURYSGUILDTOOLSET_SENDING_TICKET_CONFIRMATIONS_IN_THE_BACKGROUND), self.batch.done, self.batch.total)
        end
        return GetString(SI_FURYSGUILDTOOLSET_MAILS_A_TICKET_CONFIRMATION_HOW_MANY)
    end)
    self.confirmBar, self.confirmButton = bar, button
    return bar
end

function Raffle:UpdateConfirmBar()
    if not self.confirmBar then return end
    local r = self:Cur()
    local show = self:ConfirmOn() and self.view == "raffle" and GT.Report.currentTab == "raffle"
        and (self.batch ~= nil or (self:HasSource(r) and self:CanConfirm(r)))
    self.confirmBar:SetHidden(not show)
    if not show then return end
    if self.batch then
        self.confirmButton:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_STOP_SENDING_OF), self.batch.done, self.batch.total))
    else
        local n = #self:Waiting(r)
        self.confirmButton:SetText(n > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_SEND_CONFIRMATIONS_2), n) or GetString(SI_FURYSGUILDTOOLSET_SEND_CONFIRMATIONS))
    end
end

Raffle.columns = {
    { title = GetString(SI_FURYSGUILDTOOLSET_BUYER), width = 190, tip = GetString(SI_FURYSGUILDTOOLSET_WHO_DEPOSITED_OR_MAILED_GOLD_DURING) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TICKETS_3), width = 80, tip = GetString(SI_FURYSGUILDTOOLSET_TICKETS_IN_THE_DRAW_GOLD_TICKET) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NUMBERS), width = 160, tip = GetString(SI_FURYSGUILDTOOLSET_THIS_BUYER_S_TICKET_NUMBERS_THE) },
    { title = GetString(SI_LIBFURY_W_GOLD), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITED_OR_MAILED_DURING_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NOT_USED), width = 110, tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_THAT_DIDN_T_BUY_A) },
    { title = GetString(SI_FURYSGUILDTOOLSET_CHANCE), width = 80, tip = GetString(SI_FURYSGUILDTOOLSET_SHARE_OF_ALL_TICKETS) },
    { title = GetString(SI_FURYSGUILDTOOLSET_LAST_PAYMENT), width = 130 },
    { title = GetString(SI_FURYSGUILDTOOLSET_RESULT), width = 150, tip = GetString(SI_FURYSGUILDTOOLSET_WHO_WON_WHICH_PRIZE) },
}

Raffle.unassignedColumns = {
    { title = GetString(SI_FURYSGUILDTOOLSET_PAID_BY), width = 190, tip = GetString(SI_FURYSGUILDTOOLSET_WHO_DEPOSITED_OR_MAILED_THE_GOLD) },
    { title = GetString(SI_LIBFURY_W_GOLD), width = 100 },
    { title = GetString(SI_FURYSGUILDTOOLSET_HOW), width = 160, tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_BANK_IT_WENT_INTO) },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHEN), width = 150 },
    { title = GetString(SI_FURYSGUILDTOOLSET_MAIL_SUBJECT), width = 170 },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHY_IT_S_HERE), width = 250, tip = GetString(SI_FURYSGUILDTOOLSET_WHY_IT_COULDN_T_BE_COUNTED) },
}

function Raffle:TabRows()
    if self.view == "unassigned" then return self:UnassignedRows() end
    local r = self:Cur()
    if not self:HasSource(r) then return {} end
    local tally = self:GetTally(r)
    local rows = {}
    for _, b in ipairs(tally.list) do
        local adjust = b.adjust ~= 0 and string.format(" |c" .. GT.Theme.HEX.SUB .. "(%+d)|r", b.adjust) or ""
        local row = {
            cells = {
                b.who,
                tostring(b.tickets) .. adjust,
                Raffle.NumbersText(b.ranges),
                b.gold > 0 and U.FormatGold(b.gold) or "",
                b.refund > 0 and U.FormatGold(b.refund) or "",
                tally.total > 0 and string.format("%.1f%%", b.tickets * 100 / tally.total) or "",
                b.last > 0 and U.FormatDate(b.last) or "",
                self:RowResult(r, b),
            },
            -- 2026.12.23.05 (full review D3): worked out when the mouse comes over the row
            tooltip = function() return self:RowTooltip(r, b) end,
        }
        rows[#rows + 1] = GT.Report.AddMenu(row, self:RowMenu(r, b))
    end
    return rows
end

-- Unassigned payments ----------------------------------------------------------------

function Raffle:UnassignedSummary()
    local open = self:OpenUnclear()
    local head = GetString(SI_FURYSGUILDTOOLSET_UNASSIGNED_PAYMENTS_GOLD_THAT_MORE_THAN)
    if open == 0 then return string.format(GetString(SI_FURYSGUILDTOOLSET_HEAD_NOTHING_LEFT_TO_DECIDE), head) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_TO_DECIDE_RIGHT_CLICK_ONE_TO), head, open)
end

local function PaymentWhere(d)
    if d.src == "mail" then return "mail" end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_NAME), U.GuildName(d.g))
end

function Raffle:UnassignedState(u)
    if u.how == "ignored" then return GetString(SI_FURYSGUILDTOOLSET_IGNORED_BY_YOU) end
    if u.how == "hand" then
        return u.r and string.format(GetString(SI_FURYSGUILDTOOLSET_COUNTED_FOR_BY_YOU), self:Name(u.r)) or GetString(SI_FURYSGUILDTOOLSET_COUNTED_FOR_A_RAFFLE_YOU_PUT)
    end
    return "|c" .. GT.Theme.HEX.ORANGE .. u.why .. "|r"
end

function Raffle:UnassignedMenu(u)
    local d = u.d
    local items = GT.Report.ContactItems(d.who)
    if u.how == "hand" and (not u.r or u.r.draw) then return items end   -- that raffle is drawn or put away: keep it
    for _, r in ipairs(u.candidates) do
        if not r.draw and u.r ~= r then
            local n = math.floor(d.amt / math.max(1, r.price))
            items[#items + 1] = { label = string.format(GetString(n == 1 and SI_FURYSGUILDTOOLSET_COUNT_FOR_1_TICKET or SI_FURYSGUILDTOOLSET_COUNT_FOR_N_TICKETS), self:Name(r), n),
                fn = function() self:Assign(d, r.id) end }
        end
    end
    if u.how ~= "ignored" then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_IGNORE_NOT_A_RAFFLE_PAYMENT), fn = function() self:Assign(d, "ignore") end }
    end
    if u.how then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_UNDO_DECIDE_AGAIN), fn = function() self:Assign(d, nil) end }
    end
    return items
end

function Raffle:UnassignedRows()
    local rows = {}
    local list = {}
    for _, u in ipairs(self:Routing().unclear) do list[#list + 1] = u end
    -- Still to decide first, newest first.
    table.sort(list, function(a, b)
        if (a.why ~= nil) ~= (b.why ~= nil) then return a.why ~= nil end
        return a.d.ts > b.d.ts
    end)
    for _, u in ipairs(list) do
        local d = u.d
        local names = {}
        for _, r in ipairs(u.candidates) do
            names[#names + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_A_TICKET_2), self:Name(r), U.FormatGold(r.price), Keyword(r) ~= "" and string.format(GetString(SI_FURYSGUILDTOOLSET_KEYWORD), r.mailSubject) or "")
        end
        local row = {
            cells = { d.who, U.FormatGold(d.amt), PaymentWhere(d), U.FormatDate(d.ts), d.subj or "", self:UnassignedState(u) },
            tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_PAID_BY_ON_RAFFLES_SELLING_THEN), d.who, U.FormatGold(d.amt), PaymentWhere(d), U.ShownDate(d.ts),
                #names > 0 and table.concat(names, "; ") or GetString(SI_FURYSGUILDTOOLSET_NONE)),
        }
        rows[#rows + 1] = GT.Report.AddMenu(row, self:UnassignedMenu(u))
    end
    return rows
end

function Raffle:TabExportLines()
    if self.view == "unassigned" then
        local lines = { "Paid by\tGold\tHow\tWhen\tMail subject\tWhy" }
        for _, u in ipairs(self:Routing().unclear) do
            local d = u.d
            lines[#lines + 1] = table.concat({ d.who, d.amt, PaymentWhere(d), U.FormatDate(d.ts), d.subj or "",
                u.why or (u.how == "ignored" and "ignored" or ("counted for " .. (u.r and self:Name(u.r) or "a past raffle"))) }, "\t")
        end
        return lines
    end
    local r = self:Cur()
    local tally = self:GetTally(r)
    local lines = { "Buyer\tTickets\tTicket numbers\tGold\tNot used\tBank deposits\tMails\tHand changes\tLeft out\tResult" }
    for _, b in ipairs(tally.list) do
        local results = {}
        for _, res in ipairs(self:WinsOf(r, b.who)) do results[#results + 1] = string.format("draw %d ticket %d%s", res.n, res.ticket, res.void and " void" or "") end
        lines[#lines + 1] = table.concat({ b.who, b.tickets, Raffle.NumbersText(b.ranges), b.gold, b.refund, b.deposits, b.mails, b.adjust,
            b.excluded and "yes" or "", table.concat(results, "; ") }, "\t")
    end
    if r.draw then
        lines[#lines + 1] = ""
        for _, part in ipairs(self:ResultParts(r)) do lines[#lines + 1] = part end
    end
    return lines
end

-- Members tab (1.19.0): give a member raffle tickets as a gift from you, for example a helper.
-- Logged like any hand change ("gift from @you"), so it shows in the buyer's hover text.
function Raffle:GiftRaffles()
    if not self.sv.enabled then return {} end
    local list = {}
    for _, r in ipairs(self.sv.raffles) do
        if not r.draw then list[#list + 1] = r end
    end
    return list
end

-- 1.34.76: the ticket amounts as LibCustomMenu submenu entries (Members tab, "Give raffle tickets").
function Raffle:GiftEntries(who)
    local list = self:GiftRaffles()
    local why = "gift from " .. GetDisplayName()
    local entries = {}
    for _, r in ipairs(list) do
        local prefix = #list > 1 and (self:Name(r) .. ": ") or ""
        for _, n in ipairs({ 1, 2, 5, 10 }) do
            entries[#entries + 1] = { label = string.format(GetString(n == 1 and SI_FURYSGUILDTOOLSET_GIVE_1_TICKET or SI_FURYSGUILDTOOLSET_GIVE_N_TICKETS), prefix, n),
                callback = function() self:AddTickets(r, who, n, why) end }
        end
        entries[#entries + 1] = { label = prefix .. GetString(SI_FURYSGUILDTOOLSET_GIVE_ANOTHER_AMOUNT), callback = function() self:AskTickets(r, who, true, why) end }
    end
    if #entries == 0 then entries[1] = { label = GetString(SI_FURYSGUILDTOOLSET_NO_RAFFLE_IS_SELLING_TICKETS), disabled = true } end
    return entries
end

-- The "New / other raffles" button: switch raffles, the Unassigned list, new raffles.
function Raffle:RafflesMenu(control)
    local r = self:Cur()
    ClearMenu()
    if self:Multi() then
        for _, o in ipairs(self.sv.raffles) do
            local mark = (o == r and self.view == "raffle") and "> " or ""
            AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_SHOW_3), mark, self:Name(o), self:StatusShort(o)), function() self:Show(o) end)
        end
    end
    local open = self:OpenUnclear()
    if self:Multi() or #self:Routing().unclear > 0 then
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_UNASSIGNED_PAYMENTS_TO_DECIDE), self.view == "unassigned" and "> " or "", open), function()
            self.view = "unassigned"
            GT.Report:RefreshIfShown()
        end)
    end
    if self:Status(r) ~= "setup" then
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_NEW_RAFFLE_PUT_AWAY_AND_SET), self:Name(r)), function() self:NewRaffle(r) end)
    end
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_ADD_ANOTHER_RAFFLE_TO_SELL_AT), function() self:AddRaffle() end)
    if self:Multi() and self:Status(r) == "setup" then
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_DELETE_NOT_STARTED), self:Name(r)), function() self:DeleteRaffle(r) end)
    end
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_SETTINGS), function() self:OpenSettings() end)
    ShowMenu(control)
end

function Raffle:TabFooter()
    local menu = { label = GetString(SI_FURYSGUILDTOOLSET_NEW_OTHER_RAFFLES), tip = GetString(SI_FURYSGUILDTOOLSET_NEW_RAFFLE_PUTS_THIS_ONE_AWAY),
        fn = function(control) self:RafflesMenu(control) end }
    if self.view == "unassigned" then
        return { { label = GetString(SI_FURYSGUILDTOOLSET_BACK_TO_RAFFLE), tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_RAFFLE_AGAIN), fn = function() self:Show(self:Cur()) end }, menu }
    end
    local r = self:Cur()
    local status = self:Status(r)
    local footer = {}
    if status == "setup" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_SETTINGS), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_RAFFLE_SETUP_GUILD_PRIZES), fn = function() self:OpenSettings() end }
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_START_SALES_NOW), tip = GetString(SI_FURYSGUILDTOOLSET_STARTS_TICKET_SALES_NOW_THEY_RUN), fn = function() self:StartNow(r) end }
    elseif status == "selling" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_END_SALES_NOW), tip = GetString(SI_FURYSGUILDTOOLSET_ENDS_TICKET_SALES_EARLY_SO_YOU), fn = function() self:EndNow(r) end }
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_END_AND_DRAW_NOW), tip = GetString(SI_FURYSGUILDTOOLSET_ENDS_TICKET_SALES_AND_DRAWS_THE), fn = function() self:EndAndDraw(r) end }
    end
    if status == "scheduled" or status == "selling" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ANNOUNCE_IN_GUILD), tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_A_RAFFLE_ANNOUNCEMENT_PRIZES_PRICE), fn = function() self:Announce(r) end }
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_TEXT_FOR_DISCORD), tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_RAFFLE_ANNOUNCEMENT_AS_TEXT), fn = function() self:Discord(r) end }
    end
    if status == "closed" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DRAW_WINNERS), tip = function() local ok, why = self:CanDraw(r); if not ok then return why end
            return self.sv.show and (GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_NOTHING)) or GetString(SI_FURYSGUILDTOOLSET_DRAWS_THE_WINNERS_NOW_EACH_DRAW) end, fn = function() self:Draw(r) end }
    end
    if status == "drawn" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_WINNERS_TO_GUILD_CHAT), tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_THE_WINNERS_AND_THEIR_PRIZES), fn = function() self:PostResults(r) end }
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_WINNERS_FOR_DISCORD), tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_WINNERS_AND_THEIR_PRIZES), fn = function() self:Discord(r) end }
        if self.sv.show then
            footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REPLAY_DRAW_SHOW), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_START),
                fn = function() self:ReplayShow(r) end }
        end
    end
    -- 1.34.17: on every raffle, drawn or not (Albert looked for it after a draw).
    do
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REHEARSE_DRAW_SHOW), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_START_2),
            fn = function() self:RehearseShow(r) end }
    end
    footer[#footer + 1] = menu
    return footer
end

-- 1.34.19 (Albert): before anyone buys a ticket, the Raffle tab shows the raffle itself (when
-- sales run, prizes, price, how to buy, winners) instead of only saying what the tab is for.
local ABOUT = {
    GetString(SI_FURYSGUILDTOOLSET_RUNS_A_GUILD_RAFFLE_MEMBERS_BUY),
    GetString(SI_FURYSGUILDTOOLSET_SET_THE_PRIZE_THE_TICKET_PRICE),
}

function Raffle:AboutTitle()
    if not self.sv.enabled or self.view ~= "raffle" then return nil end
    local r = self:Cur()
    return string.format("%s (%s)", self:Name(r), self:StatusShort(r))
end

function Raffle:AboutLines()
    if not self.sv.enabled or self.view ~= "raffle" then return ABOUT end
    local r = self:Cur()
    local status = self:Status(r)
    local lines = {}
    local start = self:StartTime(r)
    if start then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_TO_YOUR_LOCAL_TIME), NiceDate(start), NiceDate(self:EndTime(r)))
    else
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_START_NOT_SET_SALES_END_TEXT), self:EndText(r))
    end
    local prizes = self:Prizes(r)
    if #prizes > 0 then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_PRIZES)
        for i, prize in ipairs(prizes) do lines[#lines + 1] = string.format("    %d. %s", i, prize) end
    else
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_PRIZES_NONE_LISTED_YET)
    end
    local ways = self:Ways(r)
    if #ways > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_EACH_TO_BUY), U.FormatGold(r.price), table.concat(ways, GetString(SI_FURYSGUILDTOOLSET_OR)))
    else
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_EACH_NOBODY_CAN_BUY_YET), U.FormatGold(r.price))
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_WINNERS_RULES), self:Rules(r))
    if status == "setup" then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_NOT_STARTED_CLICK_START_SALES_NOW)
    elseif status == "scheduled" then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SALES_HAVEN_T_STARTED_YET_BUYERS)
    elseif status == "selling" then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SALES_ARE_OPEN_NO_TICKETS_SOLD)
    elseif status == "closed" then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SALES_ENDED_WITH_NO_TICKETS_SOLD)
    end
    lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CHANGE_ANY_OF_THIS_IN_RAFFLE)
    return lines
end

function Raffle:RegisterTab()
    GT.Report:RegisterTab({
        id = "raffle",
        title = function() return self:TabTitle() end,
        tip = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_TICKETS_BOUGHT_WITH_GOLD_DEPOSITED),
        GetOffText = function() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_THE_RAFFLE)) end,
        about = function() return self:AboutLines() end,
        aboutTitle = function() return self:AboutTitle() end,
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_TICKETS_YET),
        GetSummary = function() return self:TabSummary() end,
        GetRows = function() return self:TabRows() end,
        columns = function() return self.view == "unassigned" and Raffle.unassignedColumns or Raffle.columns end,
        footer = function() return self:TabFooter() end,
        topBar = function() return self:ConfirmBar() end,         -- 1.34.44: Send confirmations
        UpdateTopBar = function() self:UpdateConfirmBar() end,
        GetExportLines = function() return self:TabExportLines() end,
    })
end

-- /gt raffle add @name 3 [reason], /gt raffle remove @name 3 [reason] -----------------
-- They change tickets in the raffle shown on the Raffle tab.

function Raffle:Slash(args)
    local verb, rest = args:match("^(%S+)%s*(.*)$")
    verb = verb and zo_strlower(verb) or ""
    if verb == "add" or verb == "remove" then
        local name, count, why = rest:match("^(%S+)%s+(%d+)%s*(.*)$")
        if not name then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_USAGE_FGT_RAFFLE_NAME_3_OPTIONAL), verb)
            return
        end
        if not self.sv.enabled then U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_RAFFLE_IS_TURNED_OFF_TURN)); return end
        local r = self:Cur()
        local n = tonumber(count)
        if verb == "remove" then n = -n end
        local found, close = self:FindAccount(r, name)
        if found then
            self:AddTickets(r, found, n, why)
            return
        end
        local typed = U.NormalizeName(name)
        local hint = #close > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_DID_YOU_MEAN_NAMES_NEW_PARAGRAPH), table.concat(close, ", ")) or ""
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ISN_T_A_RAFFLE_BUYER_A), typed, #close > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_DID_YOU_MEAN_NAMES), table.concat(close, ", ")) or "")
        GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_ACCOUNT), string.format(GetString(SI_FURYSGUILDTOOLSET_ISN_T_A_RAFFLE_BUYER_A_2), typed, hint, typed), function()
            self:AddTickets(r, typed, n, why)
        end)
    elseif verb == "rehearse" or verb == "test" then
        self:RehearseShow(self:Cur())
    else
        GT.Report:Show("raffle")
    end
end

-- Settings ------------------------------------------------------------------------

function Raffle:GuildChoices()
    local names, ids = { GetString(SI_FURYSGUILDTOOLSET_NO_GUILD) }, { 0 }
    for _, guildId in ipairs(U.GetGuildIds()) do
        names[#names + 1] = U.GuildName(guildId)
        ids[#ids + 1] = guildId
    end
    return names, ids
end

function Raffle:Started(r)
    local start = self:StartTime(r)
    return start ~= nil and GetTimeStamp() >= start
end

function Raffle:SetValue(r, key, value)
    r[key] = value
    if key == "guildId" or key == "useBank" then GT.History:CheckGuilds() end   -- 1.34.47: see WantsHistoryGuild
    self:Dirty()
    GT.Report:RefreshIfShown()
end

function Raffle:SetStartText(r, text)
    text = zo_strtrim(text or "")
    if text ~= "" and not Raffle.ParseTime(text) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_START_AS_YYYY_MM))
        return
    end
    -- clicking into the box and out again is no change: a running or ended sale stays as it is
    if text == (r.startText or "") then return end
    r.startedAt = nil
    r.endedAt = nil
    self:SetValue(r, "startText", text)
    local start = Raffle.ParseTime(text)
    if start and r.endAt and start >= r.endAt then
        U.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_NOW_STARTS_AFTER_ITS_PICKED_END), self:Name(r), NiceDate(r.endAt)))
    end
end

-- 1.34.18 (Albert): the start and end are picked on a calendar (Core/DatePicker.lua).
local function RoundUp(ts, step)
    return math.ceil(ts / step) * step
end

function Raffle:RefreshSettings()
    if self.panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", self.panel) end
end

function Raffle:PickStart(r)
    if r.draw then return end
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_WHEN_TICKET_SALES_START),
        what = GetString(SI_FURYSGUILDTOOLSET_SALES_START),
        value = self:StartTime(r) or RoundUp(GetTimeStamp(), 900),
        check = function(ts)
            if r.endAt and ts >= r.endAt then return string.format(GetString(SI_FURYSGUILDTOOLSET_THAT_S_AFTER_SALES_END_PICK), NiceDate(r.endAt)) end
        end,
        okText = GetString(SI_FURYSGUILDTOOLSET_SET_START),
        okTip = GetString(SI_FURYSGUILDTOOLSET_SALES_START_AT_THIS_DATE_AND),
        onPick = function(ts)
            self:SetStartText(r, os.date("%Y-%m-%d %H:%M", ts))
            U.Print(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_START), self:Tag(r), NiceDate(ts))
            self:RefreshSettings()
        end,
    })
end

function Raffle:PickEnd(r)
    if r.draw then return end
    local start = self:StartTime(r)
    local now = GetTimeStamp()
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_WHEN_TICKET_SALES_END),
        what = GetString(SI_FURYSGUILDTOOLSET_SALES_END),
        value = self:EndTime(r) or RoundUp(math.max(now, start or 0) + r.hours * 3600, 900),
        min = math.max(now, start or 0),
        check = function(ts)
            if ts <= GetTimeStamp() then return GetString(SI_FURYSGUILDTOOLSET_THAT_TIME_HAS_ALREADY_PASSED_PICK) end
            if start and ts <= start then return string.format(GetString(SI_FURYSGUILDTOOLSET_THAT_S_BEFORE_SALES_START_PICK), NiceDate(start)) end
        end,
        okText = GetString(SI_FURYSGUILDTOOLSET_SET_END),
        okTip = GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_END_AT_THIS_DATE),
        onPick = function(ts) self:SetEnd(r, ts) end,
    })
end

function Raffle:SetEnd(r, ts)
    if r.draw then return end
    r.endedAt = nil
    r.endAt = ts
    self:Dirty()
    GT.Report:RefreshIfShown()
    U.Print(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_END), self:Tag(r), NiceDate(ts))
    self:PrintWarnings(r)
    self:RefreshSettings()
end

-- The "Sales end" line in the raffle settings.
function Raffle:EndText(r)
    if r.draw then
        local finish = self:EndTime(r)
        return finish and string.format(GetString(SI_FURYSGUILDTOOLSET_DATE_THE_WINNERS_ARE_DRAWN), NiceDate(finish)) or GetString(SI_FURYSGUILDTOOLSET_THE_WINNERS_ARE_DRAWN_2)
    end
    if r.endedAt then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ENDED_EARLY_PICK_A_NEW_END), NiceDate(r.endedAt))
    end
    if r.endAt then return string.format(GetString(SI_FURYSGUILDTOOLSET_DATE_YOUR_LOCAL_TIME), NiceDate(r.endAt)) end
    local start = self:StartTime(r)
    if start then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_HOURS_AFTER_THE_START_PICK_A), NiceDate(start + r.hours * 3600), r.hours)
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_HOURS_AFTER_SALES_START_PICK_A), r.hours)
end

function Raffle:SetPrice(r, text)
    local price = tonumber((tostring(text or ""):gsub("[,%.%s]", "")))
    if not price or price < 1 or price > 10000000 or price ~= math.floor(price) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_TICKET_PRICE_AS_A))
        return
    end
    self:SetValue(r, "price", price)
    self:PrintWarnings(r)
end

-- The raffle settings have a page of their own, "Fury's Guild Toolset - Raffle" (1.8.1),
-- which New raffle and Raffle settings open. Since 1.10.0 the main page only points to it.
function Raffle:BuildSettings(options)
    self.panel = GT.Settings:AddPage("Raffle", GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2), self:SettingsControls(), false)
    GT.Settings:AddPointer(options, GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2), GetString(SI_FURYSGUILDTOOLSET_TURNING_THE_RAFFLE_ON_PRIZES_TICKET),
        function() self:OpenSettings() end, function() return self.sv.enabled end)
end

function Raffle:OpenSettings()
    LibAddonMenu2:OpenToPanel(self.panel)
end

-- Every control works on the raffle shown on the Raffle tab (1.9.0).
function Raffle:SettingsControls()
    local sv = self.sv
    local function R() return self:Cur() end
    local function Locked() return R().draw ~= nil end
    local function SalesLocked() return R().draw ~= nil or self:Started(R()) end
    local names, ids = self:GuildChoices()
    return {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_SELL_RAFFLE_TICKETS_FOR_GOLD_DEPOSITED) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_THE_RAFFLE), tooltip = GetString(SI_FURYSGUILDTOOLSET_READS_GUILD_BANK_GOLD_DEPOSITS_THROUGH),
          getFunc = LibFury.SvGet(sv, "enabled"), setFunc = LibFury.SvSet(sv, "enabled"), default = false, requiresReload = true },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_CHAT_LINE_WHEN_SOMEONE_BUYS_TICKETS), tooltip = GetString(SI_FURYSGUILDTOOLSET_PRINTS_A_LINE_IN_YOUR_CHAT),
          getFunc = LibFury.SvGet(sv, "buyNotice"), setFunc = LibFury.SvSet(sv, "buyNotice"), default = false },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WARN_WHEN_SALES_ARE_ENDING_SOON), tooltip = GetString(SI_FURYSGUILDTOOLSET_A_POP_UP_ONCE_PER_RAFFLE),
          getFunc = LibFury.SvGet(sv, "soonAlert"), setFunc = LibFury.SvSet(sv, "soonAlert"), default = false },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ENDING_SOON_THE_LAST_HOURS), min = 1, max = 48, step = 1, tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_HOURS_BEFORE_THE_END),
          getFunc = LibFury.SvGet(sv, "soonHours"), setFunc = LibFury.SvSet(sv, "soonHours"), default = 12 },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_TICKET_CONFIRMATIONS), tip = GetString(SI_FURYSGUILDTOOLSET_A_MAIL_TO_EACH_TICKET_HOLDER) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TICKET_CONFIRMATIONS), tooltip = GetString(SI_FURYSGUILDTOOLSET_LETS_TICKET_HOLDERS_KNOW_THEIR_ORDER),
          getFunc = function() return sv.confirm end, setFunc = function(v) sv.confirm = v; GT.Report:RefreshIfShown(); if v then self:ConfirmSoon() end end, default = false },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_PAYMENT_ARRIVES), choices = CONFIRM_MODE_NAMES, choicesValues = CONFIRM_MODES,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_NOTHING_YOU_SEND_CONFIRMATIONS_WITH_THE),
          getFunc = function() return sv.confirmMode end,
          setFunc = function(v)
            if v == "auto" and sv.confirmMode ~= "auto" then sv.confirmSince = GetTimeStamp() end
            sv.confirmMode = v
          end, default = "link", disabled = function() return not sv.confirm end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_SUBJECT), tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_S_SUBJECT_KEEP_IT),
          getFunc = function() return (sv.confirmSubject ~= "" and sv.confirmSubject ~= OLD_CONFIRM_SUBJECT) and sv.confirmSubject or CONFIRM_SUBJECT end,
          setFunc = function(v) sv.confirmSubject = (zo_strtrim(v or "") == "" or v == CONFIRM_SUBJECT) and "" or v end, default = CONFIRM_SUBJECT,
          disabled = function() return not sv.confirm end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_TEXT), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_NAME_THEIR_NAME_TICKETS_HOW_MANY),
          getFunc = function() return sv.confirmBody ~= "" and sv.confirmBody or CONFIRM_BODY end,
          setFunc = function(v) sv.confirmBody = (zo_strtrim(v or "") == "" or v == CONFIRM_BODY) and "" or v end, default = CONFIRM_BODY,
          disabled = function() return not sv.confirm end },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW), tip = GetString(SI_FURYSGUILDTOOLSET_THE_COUNTDOWN_SPINNING_NAMES_AND_SOUNDS) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW), tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_YOU_DRAW_THE_WINNERS_A),
          getFunc = LibFury.SvGet(sv, "show"), setFunc = LibFury.SvSet(sv, "show"), default = false },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_COUNTDOWN_SECONDS), min = 0, max = 10, step = 1, tooltip = GetString(SI_FURYSGUILDTOOLSET_COUNTDOWN_BEFORE_EACH_WINNER_0_NO),
          getFunc = LibFury.SvGet(sv, "showCountdown"), setFunc = LibFury.SvSet(sv, "showCountdown"), default = 5, disabled = function() return not sv.show end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_SPINNING_NAMES_SECONDS), min = 1, max = 10, step = 1, tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THE_BUYERS_NAMES_SPIN),
          getFunc = LibFury.SvGet(sv, "showSpin"), setFunc = LibFury.SvSet(sv, "showSpin"), default = 4, disabled = function() return not sv.show end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_SOUNDS), tooltip = GetString(SI_FURYSGUILDTOOLSET_A_TICK_FOR_EACH_SECOND_OF),
          getFunc = LibFury.SvGet(sv, "showSound"), setFunc = LibFury.SvSet(sv, "showSound"), default = true, disabled = function() return not sv.show end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_OPEN_IN_FULL_SCREEN), tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_DRAW_SHOW_COVERS_THE_WHOLE),
          getFunc = function() return sv.showFull end, setFunc = function(v) sv.showFull = v; if self.showState then self:ShowLayout() end end, default = false, disabled = function() return not sv.show end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_REHEARSE_DRAW_SHOW), tooltip = GetString(SI_FURYSGUILDTOOLSET_PLAYS_THE_DRAW_SHOW_WITH_PRETEND),
          func = function() self:RehearseShow(self:Cur()) end },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_PRIZES_PRICE_AND_SALE_TIMES), tip = GetString(SI_FURYSGUILDTOOLSET_THE_RAFFLE_YOU_ARE_SETTING_UP) },
        { type = "description", title = GetString(SI_FURYSGUILDTOOLSET_SETTING_UP), text = function()
            local r = R()
            return string.format("%s (%s)%s", self:Name(r), self:StatusShort(r), self:Multi() and string.format(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_OF_SWITCH_WITH_NEW_OTHER), self:IndexOf(r), #sv.raffles) or "")
          end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_NAME_OPTIONAL), tooltip = GetString(SI_FURYSGUILDTOOLSET_SHOWN_IN_YOUR_LISTS_AND_CHAT),
          getFunc = function() return R().name end, setFunc = function(v) self:SetValue(R(), "name", zo_strtrim(v or "")) end },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_GUILD), choices = names, choicesValues = ids, tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_WHOSE_BANK_DEPOSITS_BUY),
          getFunc = function() return R().guildId end, setFunc = function(v) self:SetValue(R(), "guildId", v) end, disabled = SalesLocked },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_DEPOSITS_BUY_TICKETS), tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITED_INTO_THE_RAFFLE_GUILD),
          getFunc = function() return R().useBank end, setFunc = function(v) self:SetValue(R(), "useBank", v) end, disabled = SalesLocked },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_MAILED_GOLD_BUYS_TICKETS), tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_MAILED_TO_YOU_DURING_THE),
          getFunc = function() return R().useMail end, setFunc = function(v) self:SetValue(R(), "useMail", v) end, disabled = SalesLocked },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_SUBJECT_KEYWORD), tooltip = GetString(SI_FURYSGUILDTOOLSET_EMPTY_THE_DEFAULT_EVERY_MAIL_WITH),
          getFunc = function() return R().mailSubject end, setFunc = function(v) self:SetValue(R(), "mailSubject", zo_strtrim(v or "")); self:PrintWarnings(R()) end, disabled = Locked },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_PRIZES_ONE_PER_LINE_OR_SEPARATE), isMultiline = true, tooltip = GetString(SI_FURYSGUILDTOOLSET_ONE_PRIZE_PER_WINNER_IN_ORDER),
          getFunc = function() return R().prize end, setFunc = function(v) self:SetPrizes(R(), v) end, disabled = Locked },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_TICKET_PRICE_GOLD), tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_PER_TICKET_ANY_WHOLE_NUMBER),
          getFunc = function() return tostring(R().price) end, setFunc = function(v) self:SetPrice(R(), v) end, disabled = SalesLocked },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_NUMBER_OF_WINNERS), min = 1, max = 20, step = 1, tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TICKETS_TO_DRAW_ONE),
          getFunc = function() return R().winners end, setFunc = function(v) self:SetValue(R(), "winners", v) end, disabled = Locked },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ONE_WIN_PER_PERSON), tooltip = GetString(SI_FURYSGUILDTOOLSET_ON_ONCE_SOMEONE_WINS_THEIR_OTHER),
          getFunc = function() return R().oneWin end, setFunc = function(v) self:SetValue(R(), "oneWin", v) end, disabled = Locked },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_MOST_TICKETS_PER_PERSON_0_NO), min = 0, max = 1000, step = 1, tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_OVER_THE_LIMIT_SHOWS_AS),
          getFunc = function() return R().maxTickets end, setFunc = function(v) self:SetValue(R(), "maxTickets", v) end, disabled = Locked },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_START_YYYY_MM_DD_HH_MM), tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_SALES_START_IN_YOUR_LOCAL),
          getFunc = function() return R().startText end, setFunc = function(v) self:SetStartText(R(), v) end, disabled = Locked },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_PICK_START_DATE_AND_TIME), tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_A_CALENDAR_CLICK_A_DAY),
          func = function() self:PickStart(R()) end, disabled = Locked },
        { type = "description", title = GetString(SI_FURYSGUILDTOOLSET_SALES_END), text = function() return self:EndText(R()) end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_PICK_END_DATE_AND_TIME), tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_A_CALENDAR_CLICK_A_DAY_2),
          func = function() self:PickEnd(R()) end, disabled = Locked },
    }
end

function Raffle:IndexOf(r)
    for i, o in ipairs(self.sv.raffles) do if o == r then return i end end
    return 0
end
