-- Raffle: sells raffle tickets for gold deposited into a guild bank and/or mailed to you, then draws
-- the winners. The guild is optional, so groups that aren't guilds (housing, fashion) can run a
-- mail-only raffle. Tickets: the amount alone decides.

local GT = FurysGuildToolset
local U = GT.Util
local Raffle = GT:RegisterModule("raffle", {})
GT.Raffle = Raffle

Raffle.historyReader = "raffle"   -- own LibHistoire reader and saved position (see Core/History.lua)

local KEEP_DAYS = 45
local UPDATE_NAME = "FurysGuildToolset_Raffle"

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
    -- The other fields of a raffle (sales times, hand changes, confirmations, the draw) are listed in
    -- docs/CODE-NOTES.md.
}
local RAFFLE_TABLES = { "adjust", "excluded", "changes", "confirmed" }

Raffle.defaults = {
    enabled = false,        -- every feature starts turned off on a new install
    buyNotice = false,      -- chat line when someone buys tickets
    -- { g =, id =, ts =, who =, amt =, src = "mail" or nil, subj =, got = } bank deposits and gold mails, kept KEEP_DAYS
    deposits = {},
    raffles = {},           -- the raffles, each like RAFFLE_DEFAULTS (before that one sv.raffle)
    current = 0,            -- id of the raffle shown on the tab and in the settings
    nextId = 1,
    assign = {},            -- [payment key] = raffle id, or "ignore": decided by hand from the Unassigned list
    locked = {},            -- [payment key] = raffle id: counted by a raffle whose winners are drawn
    mailCheckedAt = 0,      -- last time the mailbox was read
    past = {},              -- finished raffles (last 20)
    show = false,           -- draw show (countdown and winner reveal on screen)
    showCountdown = 5,      -- seconds of countdown before each winner
    showSpin = 4,           -- seconds of names spinning before each winner
    showSound = true,       -- sounds during the draw show
    showFull = false,       -- the draw show opens in full screen (for streaming)
    soonAlert = false,      -- a pop-up when ticket sales are about to end (off until turned on)
    soonHours = 12,         -- "ending soon" is the last this many hours (also the Command Center tile)
    confirm = false,        -- ticket confirmation mails (off until turned on)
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
    -- Gold mailed to you and then deposited by you counts once (see Raffle:Routing). A raffle whose
    -- winners were drawn before 1.29.0 keeps the count it was drawn with.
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
    -- New raffles number tickets in the order they were bought. Raffles made before have no numbering
    -- field. Since 1.20.1 every raffle keeps the numbers it has handed out (KeepNumbers).
    r.numbering = "time"
    r.hand = {}
    return FillRaffle(r)
end

function Raffle:Initialize(sv)
    self.sv = sv
    -- The amount alone decides, so mails no longer need "raffle" in the subject ('s default).
    if (sv.settingsVersion or 1) < 2 and sv.raffle and sv.raffle.mailSubject == "raffle" then
        sv.raffle.mailSubject = ""
    end
    -- One raffle (sv.raffle) became a list of raffles (sv.raffles).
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
        -- Also record a mail right before its gold is taken, so taking the gold always counts.
        ZO_PreHook("TakeMailAttachedMoney", function(mailId) self:BeforeTakeGold(mailId) end)
        ZO_PreHook("TakeMailAttachments", function(mailId) self:BeforeTakeGold(mailId) end)
        -- Ticket confirmations opened in the mail window count once the server takes them.
        ZO_PreHook("SendMail", function(to) self:OnSendMail(to) end)
        EVENT_MANAGER:RegisterForEvent(UPDATE_NAME, EVENT_MAIL_SEND_SUCCESS, function(_, playerName) self:OnMailSent(playerName) end)
        self:ConfirmSoon()
    end
end

-- How far back payments are still wanted: KEEP_DAYS, or the start of a raffle that began earlier and
-- is not drawn yet. A drawn raffle left in the list no longer counts here.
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

-- Raffles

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
    if #list > 1 then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_PRIZE_AND_MORE), list[1], #list - 1)
    end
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

-- History

function Raffle:GetHistoryCategories()
    if not self.sv.enabled then return {} end
    return { GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }
end

-- History is read only in ticked guilds. A raffle that takes bank deposits needs its guild's bank gold
-- history too, ticked or not.
function Raffle:WantsHistoryGuild(guildId)
    for _, r in ipairs(self.sv.raffles) do
        if r.useBank and r.guildId == guildId then return true end
    end
    return false
end

function Raffle:OnHistoryEvent(guildId, category, info, isLive)
    if info.currencyType ~= CURT_MONEY or info.eventType ~= GUILD_HISTORY_BANKED_CURRENCY_EVENT_DEPOSITED then
        return
    end
    local key = guildId .. ":" .. tostring(info.eventId)
    if self.seen[key] then return end
    self.seen[key] = true
    -- got: when this addon first saw it, so a deposit that came in after a draw can be told apart.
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
                U.Tell("raffle", "minor",
                    GetString(buyer.tickets == 1 and SI_FURYSGUILDTOOLSET_DEPOSITED_AND_NOW_HAS_1_TICKET
                        or SI_FURYSGUILDTOOLSET_DEPOSITED_AND_NOW_HAS_N_TICKETS),
                    self:Tag(r), d.who, U.FormatGold(d.amt), buyer.tickets)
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

-- Gap check: a LibHistoire reset can leave a stretch of bank gold history the raffle's reader never
-- gets (see Modules/EventLog.lua).
Raffle.gapId = "raffle"
Raffle.gapCategories = { GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }

function Raffle:StartGapCheck()
    if self.gapCheckStarted or not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY, nil, self.historyReader) then
        return
    end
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
    -- Only a deposit a raffle that is still selling (or closed, not yet drawn) could take. One for no
    -- raffle changes nothing; one for a raffle already drawn would change its ticket numbers after the
    -- draw.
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
    U.Tell("raffle", "minor",
        GetString(added == 1 and SI_FURYSGUILDTOOLSET_RAFFLE_GAP_CHECK_1_DEPOSIT_ADDED
            or SI_FURYSGUILDTOOLSET_RAFFLE_GAP_CHECK_N_DEPOSITS_ADDED),
        added)
    self:Dirty()
    self:ConfirmSoon()
    GT.Report:RefreshIfShown()
end

function Raffle:IsCaughtUp(r)
    if not r.useBank or r.guildId == 0 then return true end
    return GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY, r.guildId, self.historyReader)
end

-- Mail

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
    -- Ask the game to write the saved file soon. Once the gold is taken the mail cannot be found
    -- again, so a crash before the next reload lost the payment.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
    local r, why = self:Route(d)
    if r then
        self:ConfirmSoon()
        local buyer = self:GetTally(r).byName[d.who]
        U.Tell("raffle", "minor",
            GetString(buyer.tickets == 1 and SI_FURYSGUILDTOOLSET_COUNTED_MAILED_BY_THEY_NOW_HAVE_1_TICKET
                or SI_FURYSGUILDTOOLSET_COUNTED_MAILED_BY_THEY_NOW_HAVE_N_TICKETS),
            self:Tag(r), U.FormatGold(d.amt), d.who, buyer.tickets)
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

-- Times

-- "2026-11-23 20:00" (or "2026-11-23 8:00 pm") in your local time -> timestamp, or nil.
function Raffle.ParseTime(text)
    text = zo_strtrim(text or "")
    local y, mo, d, h, mi = text:match("^(%d%d%d%d)%-(%d%d?)%-(%d%d?)%s+(%d%d?):(%d%d)")
    if not y then return nil end
    h = tonumber(h)
    local ampm = zo_strlower(text):match("([ap])%.?m%.?%s*$")
    if ampm == "p" and h < 12 then
        h = h + 12
    elseif ampm == "a" and h == 12 then
        h = 0
    end
    return os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = h, min = tonumber(mi), sec = 0 })
end

function Raffle:StartTime(r)
    return Raffle.ParseTime(r.startText) or r.startedAt
end

function Raffle:EndTime(r)
    if r.endedAt then return r.endedAt end
    -- An end picked on the calendar. Raffles set up before then (and any raffle whose end was never
    -- picked) still end r.hours after the start.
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
    return GT.Theme.OsDate("%a %b %d, ", ts):gsub(" 0(%d)", " %1") .. GT.Theme.Time(ts)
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

-- You can't mail yourself, so your own tickets never wait for a confirmation.
local function IsMe(who) return zo_strlower(who) == zo_strlower(GetDisplayName()) end

-- "1 ticket", "1,200 tickets" (ticket confirmations).
local function TicketsWord(n) return string.format(n == 1 and GetString(SI_FURYSGUILDTOOLSET_OUT_TICKETS_1)
    or GetString(SI_FURYSGUILDTOOLSET_OUT_TICKETS_N), LibFury.Num(n)) end

-- True while ticket sales run and end within the "ending soon" hours.
function Raffle:EndingSoon(r)
    if self:Status(r) ~= "selling" then return false end
    return self:EndTime(r) - GetTimeStamp() <= (self.sv.soonHours or 12) * 3600
end

-- Short status for menus: "not started", "starts in 2h 10m", "ends in 1d 3h", "sales ended", "drawn".
function Raffle:StatusShort(r)
    local status = self:Status(r)
    local now = GetTimeStamp()
    if status == "setup" then return GetString(SI_FURYSGUILDTOOLSET_NOT_STARTED) end
    if status == "scheduled" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_STARTS_IN_TIME), NiceLeft(self:StartTime(r) - now))
    end
    if status == "selling" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ENDS_IN_TIME), NiceLeft(self:EndTime(r) - now))
    end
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
                U.Tell("raffle", "minor", GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_ARE_OPEN_AGAIN_UNTIL), self:Tag(r),
                    NiceDate(self:EndTime(r)))
            elseif status == "selling" then
                U.Tell("raffle", "minor", GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_HAVE_STARTED), self:Tag(r))
            elseif status == "closed" then
                U.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_HAVE_ENDED_OPEN_FGT), self:Tag(r)),
                    { tab = "raffle", level = "bad" })
            end
            changed = true
        end
        self.lastStatus[r.id] = status
        -- One warning per raffle when sales enter the last hours. Moving the end later (out of the
        -- last hours again) lets it warn once more.
        if self:EndingSoon(r) then
            if self.sv.soonAlert and not r.soonTold then
                r.soonTold = true
                U.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_END_IN), self:Tag(r),
                        NiceLeft(self:EndTime(r) - GetTimeStamp()), NiceDate(self:EndTime(r))),
                    { tab = "raffle", level = "warn" })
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

-- For the other raffle files.
Raffle.Slot, Raffle.Clock, Raffle.IsMe, Raffle.TicketsWord = Slot, Clock, IsMe, TicketsWord
