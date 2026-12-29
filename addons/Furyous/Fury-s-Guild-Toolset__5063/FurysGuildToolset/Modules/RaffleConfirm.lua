-- Raffle, ticket confirmations: a mail to each ticket holder saying their tickets are in: how many, their
-- numbers, when sales end. Off until turned on (Guild Toolset settings > Raffle > Ticket confirmations).

local GT = FurysGuildToolset
local U = GT.Util
local Raffle = GT.Raffle
local NiceLeft, IsMe, TicketsWord = Raffle.NiceLeft, Raffle.IsMe, Raffle.TicketsWord

local CONFIRM_SUBJECT = GetString(SI_FURYSGUILDTOOLSET_OUT_CONFIRM_SUBJECT)
local CONFIRM_BODY = GetString(SI_FURYSGUILDTOOLSET_OUT_CONFIRM_BODY)
-- Older versions saved the English subject as the setting; it now means "the built-in one".
local OLD_CONFIRM_SUBJECT = "Raffle tickets received"
local CONFIRM_MODES = { "button", "link", "auto" }
local CONFIRM_MODE_NAMES = { GetString(SI_FURYSGUILDTOOLSET_NOTHING_I_USE_THE_SEND_CONFIRMATIONS),
    GetString(SI_FURYSGUILDTOOLSET_CHAT_LINE_WITH_A_LINK_TO), GetString(SI_FURYSGUILDTOOLSET_SEND_IT_AUTOMATICALLY) }
local MAIL_BODY_MAX = 700
local CONFIRM_DELAY_MS = 30000   -- wait this long after a payment, so several payments in a row get one mail
local SECONDS_PER_MAIL = 15      -- rough pace of the background mail queue, for the pop-up

-- Texts sent to other players follow your game language. English keeps the old wording; other
-- languages get a plain number date (os.date only knows English names).
local function MailDate(ts)
    if LibFury.LANG ~= "en" then return os.date("%Y-%m-%d %H:%M", ts) end
    return (os.date("%a %b %d, %I:%M %p", ts):gsub(" 0(%d)", " %1"))
end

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
    if left <= 0 then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_END_ENDED), MailDate(finish))
    end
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
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
    GT.Report:RefreshIfShown()
end

-- One background mail. tickets: what the mail says, saved as confirmed once the server takes it.
function Raffle:QueueConfirm(r, b, onDone)
    local key = r.id .. ":" .. b.who
    self.queued = self.queued or {}
    if self.queued[key] then return nil end
    local who, tickets = b.who, b.tickets
    local subject, body = self:ConfirmText(r, b)
    -- The text is made again right before it goes out, so tickets bought while it waited in the queue
    -- are in it (and a buyer marked by hand meanwhile is skipped).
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
        -- Anything that came in while this one was on its way gets its turn.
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
        GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_STOP_SENDING_CONFIRMATIONS),
            string.format(GetString(SI_FURYSGUILDTOOLSET_OF_CONFIRMATIONS_SENT_SO_FAR_STOP),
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
        if i > 8 then
            names[#names + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE), #waiting - 8)
            break
        end
        names[#names + 1] = string.format("%s (%s)", b.who, TicketsWord(b.tickets))
    end
    local textId = #waiting == 1
        and (minutes == 1 and SI_FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_1_BUYER_1_MINUTE
            or SI_FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_1_BUYER_N_MINUTES)
        or (minutes == 1 and SI_FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_N_BUYERS_1_MINUTE
            or SI_FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_N_BUYERS_N_MINUTES)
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
                U.Print(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_TO_DIDN_T_GO_THROUGH), self:Tag(r), who, why
                    or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN))
            end
            if batch.done + batch.failed + (batch.skipped or 0) >= batch.total then
                self.batch = nil
                U.Print(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATIONS_DONE_SENT), self:Tag(r), batch.done, batch.failed > 0
                    and string.format(GetString(SI_FURYSGUILDTOOLSET_FAILED), batch.failed) or "")
            end
            self:UpdateConfirmBar()
        end
        for _, b in ipairs(waiting) do
            local job = self:QueueConfirm(r, b, Done)
            if job then batch.jobs[#batch.jobs + 1] = job else batch.total = batch.total - 1 end
        end
        U.Print(GetString(batch.total == 1 and SI_FURYSGUILDTOOLSET_SENDING_IN_THE_BACKGROUND_1_CONFIRMATION
                or SI_FURYSGUILDTOOLSET_SENDING_IN_THE_BACKGROUND_N_CONFIRMATIONS),
            self:Tag(r), batch.total)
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
    if IsMe(who) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_S_YOUR_OWN_ACCOUNT_AND), self:Tag(r))
        return
    end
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
    local function CheckOne(r, b)
        local key = r.id .. ":" .. b.who
        if mode == "auto" then
            -- Only payments seen after Send it automatically was picked; older ones use the
            -- button. "seen", not "paid": a mail sent earlier but found in the mailbox now
            -- counts as new.
            self.autoFailed = self.autoFailed or {}
            if b.seen >= (self.sv.confirmSince or 0) and not self.queued[key] and b.tickets > (self.autoFailed[key] or 0) then
                local ahead = GT.Actions.MailsWaiting()
                if self:QueueConfirm(r, b, function(ok, why, who)
                    if ok then U.Tell("raffle", "minor", GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_SENT_TO), self:Tag(r), who)
                    elseif why ~= "stopped" and why ~= "skipped" and why ~= "self" then
                        self.autoFailed[key] = b.tickets   -- not again on its own until they buy more; the button still can
                        U.Tell("raffle", "imp", GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_TO_DIDN_T_GO_THROUGH_2), self:Tag(r), who, why
                            or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)) end
                end) and ahead > 0 then
                    U.Tell("raffle", "minor",
                        GetString(ahead == 1 and SI_FURYSGUILDTOOLSET_CONFIRMATION_FOR_IS_QUEUED_BEHIND_1_MAIL
                            or SI_FURYSGUILDTOOLSET_CONFIRMATION_FOR_IS_QUEUED_BEHIND_N_MAILS),
                        self:Tag(r), b.who, ahead)
                end
            end
        elseif (self.told[key] or 0) < b.tickets then
            self.told[key] = b.tickets
            links[#links + 1] = { r = r, b = b }
        end
    end
    for _, r in ipairs(self.sv.raffles) do
        if self:CanConfirm(r) and not self:IsCaughtUp(r) then loading = true end
        for _, b in ipairs(self:CanConfirm(r) and self:IsCaughtUp(r) and self:Waiting(r) or {}) do CheckOne(r, b) end
    end
    -- Bank history still loading: look again later instead of dropping the check.
    if loading then self:ConfirmSoon() end
    if #links > 3 then
        U.Tell("raffle", "imp", GetString(SI_FURYSGUILDTOOLSET_RAFFLE_TICKET_HOLDERS_ARE_WAITING_FOR), #links)
    else
        for _, l in ipairs(links) do
            local data = table.concat({ "furygmt", "raffleconfirm", l.r.id, l.b.who }, ":")
            U.Tell("raffle", "imp", GetString(SI_FURYSGUILDTOOLSET_HOLDS_NOT_CONFIRMED_YET_MAIL_CONFIRMATION), self:Tag(l.r), l.b.who,
                TicketsWord(l.b.tickets), data)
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
    if self.queued and self.queued[r.id .. ":" .. b.who] then
        return GetString(SI_FURYSGUILDTOOLSET_MAIL_QUEUED)
    end
    if not c then return GetString(SI_FURYSGUILDTOOLSET_NOT_CONFIRMED) end
    if b.tickets > (c.n or 0) then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_NOT_CONFIRMED_2), b.tickets - (c.n or 0))
    end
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
            return string.format(GetString(SI_FURYSGUILDTOOLSET_SENDING_TICKET_CONFIRMATIONS_IN_THE_BACKGROUND), self.batch.done,
                self.batch.total)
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
        self.confirmButton:SetText(n > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_SEND_CONFIRMATIONS_2), n)
            or GetString(SI_FURYSGUILDTOOLSET_SEND_CONFIRMATIONS))
    end
end

-- For the other raffle files.
Raffle.CONFIRM_SUBJECT, Raffle.CONFIRM_BODY = CONFIRM_SUBJECT, CONFIRM_BODY
Raffle.OLD_CONFIRM_SUBJECT, Raffle.CONFIRM_MODES = OLD_CONFIRM_SUBJECT, CONFIRM_MODES
Raffle.CONFIRM_MODE_NAMES = CONFIRM_MODE_NAMES
