-- Optional (off by default): when a sale is marked as done, takes the gold out of its guild store mail, and the
-- game deletes the emptied mail.
--
-- The game lets a mail be emptied only while the mailbox is open, so the mailbox is opened in the background
-- (no mail screen), the mails of the waiting sales are taken one at a time, then it is closed again.
-- The mail holds no sale id: a sale is matched to the system mail with gold only, the same net amount and the link
-- of the same item in its text; the closest arrival time decides between equal ones. A mail that does not name the
-- item is left alone, and mails from players are not even read.
local SaleMailCollector = ZO_InitializingObject:Subclass()

local EVENT_NAMESPACE = "TradeQR_SaleMailCollector"
local TIMEOUT_UPDATE_NAME = "TradeQR_SaleMailCollector_Timeout"
local DELETE_ON_CLAIM = true
-- The store rounds its fees on its own: a couple of gold of difference is still the same sale.
local MAX_GOLD_DIFFERENCE = 2

local STATE_IDLE = "idle"
local STATE_OPENING = "opening"
local STATE_LOADING = "loading"
local STATE_READING = "reading"
local STATE_TAKING = "taking"

function SaleMailCollector:Initialize(savedVars, saleQueue, saleFees, priceHistory)
    self.savedVars = savedVars
    self.saleFees = saleFees
    -- Only for its item keys (same goods, whatever the link style).
    self.priceHistory = priceHistory
    self.state = STATE_IDLE
    self.waitingSales = {}
    self.candidates = {}
    -- Mails emptied in this session, by id: the inbox may still list them for a moment.
    self.takenMailKeys = {}
    -- Runtime-only counters shown by "/tradeqr diag".
    self.stats = { collected = 0, notFound = 0, failed = 0 }

    saleQueue:RegisterCallback("Done", function(record) self:OnRecordDone(record) end)
end

function SaleMailCollector:Start()
    local function Register(event, handler)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, event, function(_, ...) handler(self, ...) end)
    end
    Register(EVENT_MAIL_OPEN_MAILBOX, self.OnMailboxOpened)
    Register(EVENT_MAIL_INBOX_UPDATE, self.OnInboxUpdated)
    Register(EVENT_MAIL_READABLE, self.OnMailReadable)
    Register(EVENT_MAIL_TAKE_ATTACHED_MONEY_SUCCESS, self.OnMailTaken)
    Register(EVENT_MAIL_REMOVED, self.OnMailTaken)
    Register(EVENT_MAIL_CLOSE_MAILBOX, self.OnMailboxClosed)
end

function SaleMailCollector:GetStats()
    return self.stats
end

function SaleMailCollector:OnRecordDone(record)
    -- Records saved by 0.2.x have no kind: they are sales.
    local isSale = record.kind == nil or record.kind == TradeQR.RECORD_KIND_SALE
    if not isSale or not self.savedVars.isMailCollectEnabled then
        return
    end
    table.insert(self.waitingSales, record)
    if self.state == STATE_IDLE then
        self:OpenMailbox()
    end
end

function SaleMailCollector:OpenMailbox()
    self.state = STATE_OPENING
    self:StartTimeout(TradeQR.mailResponseTimeoutMs, function() self:Fail() end)
    RequestOpenMailbox()
end

function SaleMailCollector:OnMailboxOpened()
    if self.state ~= STATE_OPENING then
        return
    end
    self.state = STATE_LOADING
    -- The list normally follows right away. If it does not, what the game already has is used.
    self:StartTimeout(TradeQR.mailListTimeoutMs, function() self:TakeNext() end)
end

function SaleMailCollector:OnInboxUpdated()
    if self.state == STATE_LOADING then
        self:TakeNext()
    end
end

function SaleMailCollector:TakeNext()
    self:StopTimeout()
    local sale = self.waitingSales[1]
    if not sale then
        self:CloseMailbox()
        return
    end
    self.candidates = self:FindCandidates(sale)
    self:CheckNextCandidate()
end

function SaleMailCollector:CheckNextCandidate()
    self:StopTimeout()
    local candidate = self.candidates[1]
    if not candidate then
        local sale = table.remove(self.waitingSales, 1)
        self.stats.notFound = self.stats.notFound + 1
        d(string.format(GetString(TRADEQR_CHAT_MAIL_NOT_FOUND), sale.itemLink))
        self:TakeNext()
    elseif IsReadMailInfoReady(candidate.mailId) then
        self:CheckCandidateText()
    else
        self.state = STATE_READING
        self:StartTimeout(TradeQR.mailResponseTimeoutMs, function() self:Fail() end)
        RequestReadMail(candidate.mailId)
    end
end

function SaleMailCollector:OnMailReadable(mailId)
    if self.state == STATE_READING and AreId64sEqual(mailId, self.candidates[1].mailId) then
        self:CheckCandidateText()
    end
end

function SaleMailCollector:CheckCandidateText()
    local candidate = table.remove(self.candidates, 1)
    local text = ReadMail(candidate.mailId)
    self.stats.lastSearch.text = text
    if self:IsItemInText(self.waitingSales[1].itemLink, text) then
        self:TakeMail(candidate)
    else
        self:CheckNextCandidate()
    end
end

-- The text holds the link of the sold item whatever the language: "An item you listed has sold. (<link>) ...".
function SaleMailCollector:IsItemInText(itemLink, text)
    local itemKey = self.priceHistory:BuildItemKey(itemLink)
    for mailLink in string.gmatch(text, "|H%d:item:[^|]*|h[^|]*|h") do
        if self.priceHistory:BuildItemKey(mailLink) == itemKey then
            return true
        end
    end
    return false
end

function SaleMailCollector:TakeMail(candidate)
    self.state = STATE_TAKING
    self.currentMail = candidate
    self:StartTimeout(TradeQR.mailResponseTimeoutMs, function() self:Fail() end)
    TakeMailAttachments(candidate.mailId, DELETE_ON_CLAIM)
end

-- Both the "money taken" and the "mail removed" events land here: the first one counts, the other finds
-- another current mail (or none).
function SaleMailCollector:OnMailTaken(mailId)
    if self.state ~= STATE_TAKING or not AreId64sEqual(mailId, self.currentMail.mailId) then
        return
    end
    local mail = self.currentMail
    self.takenMailKeys[Id64ToString(mailId)] = true
    self.currentMail = nil
    local sale = table.remove(self.waitingSales, 1)
    self.stats.collected = self.stats.collected + 1
    d(string.format(GetString(TRADEQR_CHAT_MAIL_COLLECTED), ZO_CommaDelimitNumber(mail.gold), sale.itemLink))
    self:TakeNext()
end

-- Closed by something else (the player, a loading screen) while mails were being taken. While opening it is
-- the late answer to the previous closing.
function SaleMailCollector:OnMailboxClosed()
    if self.state ~= STATE_IDLE and self.state ~= STATE_OPENING then
        self:Fail()
    end
end

-- The mails stay in the inbox: nothing is lost, the player takes them by hand.
function SaleMailCollector:Fail()
    local count = #self.waitingSales
    self.waitingSales = {}
    self.candidates = {}
    self.currentMail = nil
    self.stats.failed = self.stats.failed + count
    d(string.format(GetString(TRADEQR_CHAT_MAIL_FAILED), count))
    self:CloseMailbox()
end

function SaleMailCollector:CloseMailbox()
    self:StopTimeout()
    self.state = STATE_IDLE
    -- The player may have opened the mail screen in the meantime: it closes the mailbox by itself.
    if not MAIL_INTERACTION_FRAGMENT:IsShowing() then
        CloseMailbox()
    end
end

-- The mails that may hold the gold of the sale (net amount and time), closest in time first.
function SaleMailCollector:FindCandidates(sale)
    local net = self.saleFees:GetNet(sale.price)
    local nowS = GetTimeStamp()
    local lastSearch = { net = net, goldMails = 0 }
    self.stats.lastSearch = lastSearch
    local candidates = {}

    for mailIndex = 1, GetNumMailItemsByCategory(MAIL_CATEGORY_SYSTEM_MAIL) do
        local mailId = GetMailIdByIndex(MAIL_CATEGORY_SYSTEM_MAIL, mailIndex)
        local gold, receivedS = self:GetGoldMailInfo(mailId, nowS)
        if gold then
            local gapS = math.abs(receivedS - sale.timestamp)
            self:RememberClosest(lastSearch, gold, gapS)
            if math.abs(gold - net) <= MAX_GOLD_DIFFERENCE and gapS <= TradeQR.maxMailGapSeconds then
                table.insert(candidates, { mailId = mailId, gold = gold, gapS = gapS })
            end
        end
    end
    table.sort(candidates, function(a, b) return a.gapS < b.gapS end)
    return candidates
end

-- Gold and arrival time of a system mail that holds gold and nothing else, nil for any other mail.
function SaleMailCollector:GetGoldMailInfo(mailId, nowS)
    if self.takenMailKeys[Id64ToString(mailId)] then
        return nil
    end
    local _, _, _, _, _, isFromSystem, _, isReturned, numAttachments, attachedMoney, codAmount, _, secsSinceReceived = GetMailItemInfo(mailId)
    if not isFromSystem or isReturned or numAttachments > 0 or codAmount > 0 or attachedMoney == 0 then
        return nil
    end
    return attachedMoney, nowS - secsSinceReceived
end

-- For "/tradeqr diag": the mail with the closest amount tells why a sale found no match (fees or time).
function SaleMailCollector:RememberClosest(lastSearch, gold, gapS)
    lastSearch.goldMails = lastSearch.goldMails + 1
    local difference = math.abs(gold - lastSearch.net)
    local isCloser = not lastSearch.closestDifference
        or difference < lastSearch.closestDifference
        or (difference == lastSearch.closestDifference and gapS < lastSearch.closestGapS)
    if isCloser then
        lastSearch.closestDifference = difference
        lastSearch.closestGold = gold
        lastSearch.closestGapS = gapS
    end
end

function SaleMailCollector:StartTimeout(delayMs, callback)
    self:StopTimeout()
    EVENT_MANAGER:RegisterForUpdate(TIMEOUT_UPDATE_NAME, delayMs, function()
        self:StopTimeout()
        callback()
    end)
end

function SaleMailCollector:StopTimeout()
    EVENT_MANAGER:UnregisterForUpdate(TIMEOUT_UPDATE_NAME)
end

TradeQR.SaleMailCollector = SaleMailCollector
