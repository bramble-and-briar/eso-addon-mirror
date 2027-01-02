-- Bank Watch: flags members who withdraw more than a set number of items (or gold) from
-- the guild bank within a rolling window, and offers warn / demote / kick by severity.
-- Deposits never count, so officers stocking the bank never trigger anything. A stack the
-- same member puts back whole (same item, same count) stops counting; a partly used one still counts.

local GT = FurysGuildToolset
local U = GT.Util

-- The Command Center's tile hears of a change through this; UI/CommandCenter.lua replaces it when that addon is on.
function GT.BankTileChanged() end

local BankWatch = GT:RegisterModule("bank", {})
BankWatch.inner = {}   -- what the Bank watch files share
local I = BankWatch.inner

BankWatch.rebuildsFromLog = true   -- Rescan rebuilds it from the History log (see History:PrepareBackfill)

local SEVERITY_NONE, SEVERITY_WARN, SEVERITY_DEMOTE, SEVERITY_KICK = 0, 1, 2, 3
local KEEP_CLOSED_CASES_SECONDS = 30 * 86400

BankWatch.defaults = {
    enabled = false,                 -- every feature starts turned off on a new install
    countMode = "withdrawals",       -- "withdrawals": each stack taken counts as 1. "quantity": every item in the stack counts
    windowMode = "day",              -- "day": per calendar day, midnight to midnight on this PC's clock. "rolling": any windowHours
    windowHours = 24,
    warnAt = 0,                      -- 0 = off; new installs start with only the demote limit
    demoteAt = 50,
    kickAt = 0,                      -- 0 = off
    goldEnabled = false,             -- not used: gold is watched when one of its limits is above 0
    goldWarnAt = 0,                  -- 0 = off, like the item limits
    goldDemoteAt = 0,
    goldKickAt = 0,
    excludeNames = "",
    excludeRanks = "",
    excludeTopRanks = 2,             -- ranks 1..2 (Guild Master and the next rank) are ignored
    openWindowOnLogin = false,
    warnMethod = "whisper",
    warnText = GetString(SI_FURYSGUILDTOOLSET_HI_ON_YOU_WITHDREW_FROM_THE),
    demoteText = GetString(SI_FURYSGUILDTOOLSET_HI_ON_YOU_WITHDREW_FROM_THE_2),
    rulesText = "",                  -- bank rules for <<6>>; empty = use the Crier's "Guild Bank 101" message
    autoDemote = false,              -- opt-in: demote automatically at the demote threshold
    autoDemoteSince = 0,             -- only withdrawals after this time (set when auto-demote is turned on)
    autoDemoteMaxPerSession = 5,
    autoDemoteMail = false,          -- opt-in: send the demotion mail by itself after an auto-demote
    autoDemoteNote = false,          -- after an auto-demote, add the reason to their guild note
    promoteMail = false,             -- opt-in: mail the bank rules to someone you promote
    promoteText = GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_BODY),
    demoteToRank = 0,                -- 0 = one step down, otherwise the rank number to set
    blacklistOnKick = false,
    ledger = {},                     -- [guildId][displayName] = { {id, ts, n, kind, link, qty, ret, retTs, retIds} }
    cases = {},
}

-- Settings each guild has its own copy of (see GT:GuildSettings). The rest are for all guilds.
BankWatch.guildKeys = { "countMode", "windowMode", "windowHours", "warnAt", "demoteAt", "kickAt", "goldEnabled",
    "goldWarnAt", "goldDemoteAt", "goldKickAt", "excludeNames", "excludeRanks", "excludeTopRanks", "warnMethod",
    "warnText", "demoteText", "rulesText", "autoDemote", "autoDemoteSince", "autoDemoteMail", "autoDemoteNote", "demoteToRank",
    "promoteMail", "promoteText", "blacklistOnKick" }

-- This guild's bank alert settings.
function BankWatch:G(guildId)
    local g = GT:GuildSettings(self, guildId)
    if not g.ignoreRanks then self:MakeRankChecklist(guildId, g) end
    return g
end

-- Ranks to ignore are one checkbox per rank, kept by rank id (so they follow a rank that is moved or
-- renamed). The first time, the old "top N ranks" number and rank name list become the ticks. Waits
-- while the game has no ranks for the guild yet.
function BankWatch:MakeRankChecklist(guildId, g)
    local numRanks = GetNumGuildRanks(guildId)
    if numRanks == 0 then return end
    local top, names, set = g.excludeTopRanks or 0, U.ParseList(g.excludeRanks), {}
    for rankIndex = 1, numRanks do
        if rankIndex <= top or names[zo_strlower(GetFinalGuildRankName(guildId, rankIndex))] then
            set[GetGuildRankId(guildId, rankIndex)] = true
        end
    end
    g.ignoreRanks = set
end

-- "Guildmaster, Officer" for the login summary.
function BankWatch:IgnoredRankNames(guildId, g)
    local names = {}
    for rankIndex = 1, GetNumGuildRanks(guildId) do
        if g.ignoreRanks and g.ignoreRanks[GetGuildRankId(guildId, rankIndex)] then
            names[#names + 1] = GetFinalGuildRankName(guildId, rankIndex)
        end
    end
    if #names == 0 then return GetString(SI_FURYSGUILDTOOLSET_NONE) end
    return table.concat(names, ", ")
end

function BankWatch:Initialize(sv)
    self.sv = sv
    -- Once: alerts an early gap check made from weeks-old history (made more than 7
    -- days after their last withdrawal) count as already seen.
    if (sv.oldAlertsSeen or 0) < 2 then
        sv.oldAlertsSeen = 2
        for _, case in ipairs(sv.cases or {}) do
            if case.status == "open" and case.createdAt and case.lastTs and case.createdAt - case.lastTs > 7 * 86400 then
                case.seen, case.escalated = true, nil
            end
        end
    end
    -- Count stacks by default.
    if (sv.settingsVersion or 1) < 2 then
        sv.countMode = "withdrawals"
        sv.settingsVersion = 2
    end
    -- v0.3.5: warning names the date of the withdrawals and adds the bank rules.
    if sv.settingsVersion < 3 then
        if sv.warnText == "Hi <<1>>, the <<3>> bank shows you withdrew <<2>> in the last <<4>> hours. Please return what you don't " ..
            "need or talk to an officer." then
            sv.warnText = BankWatch.defaults.warnText
        end
        sv.settingsVersion = 3
    end
    -- v0.3.6: blank lines between the offense and the bank rules.
    if sv.settingsVersion < 4 then
        if sv.warnText == "Hi <<1>>, on <<5>> you withdrew <<2>> from the <<3>> guild bank in less than a <<4>> hour period. <<6>>" then
            sv.warnText = BankWatch.defaults.warnText
        end
        sv.settingsVersion = 4
    end
    if sv.cases then
        for _, c in ipairs(sv.cases) do c.mailSending = nil end  -- a reload interrupts sending
    end
    -- Auto-demote is back. Only withdrawals from now on count.
    if sv.settingsVersion < 5 then
        sv.autoDemoteSince = GetTimeStamp()
        sv.settingsVersion = 5
    end
    -- Limits count per calendar day, and the mails name the day instead of the hours.
    if sv.settingsVersion < 6 then
        sv.windowMode = "day"
        if sv.warnText == "Hi <<1>>, on <<5>> you withdrew <<2>> from the <<3>> guild bank in less than a <<4>> hour period.\n\n<<6>>" then
            sv.warnText = BankWatch.defaults.warnText
        end
        if sv.demoteText == "Hi <<1>>, on <<5>> you withdrew <<2>> from the <<3>> guild bank in less than a <<4>> hour " ..
            "period.\n\n<<6>>\n\nYou have been demoted until you contact the Guild Leader or one of the officers to discuss this." then
            sv.demoteText = BankWatch.defaults.demoteText
        end
        sv.settingsVersion = 6
    end
    -- Gold has three sliders like the items, 0 = off, and the "Watch gold withdrawals too" box is
    -- gone. Where that box was off the gold limits become 0, so nothing starts being watched by
    -- itself; where it was on the numbers stay as they are.
    if sv.settingsVersion < 7 then
        for _, g in pairs(sv.guilds or {}) do
            local watched = g.goldEnabled
            if watched == nil then watched = sv.goldEnabled end
            if not watched then g.goldWarnAt, g.goldDemoteAt, g.goldKickAt = 0, 0, 0 end
        end
        if not sv.goldEnabled then sv.goldWarnAt, sv.goldDemoteAt, sv.goldKickAt = 0, 0, 0 end
        sv.settingsVersion = 7
    end
    self.autoDemotedThisSession = 0
    -- v0.2.3: the old auto settings had different names; clear them.
    for _,
            key in ipairs({ "autoEnabled", "autoSince", "autoRankName", "autoMail", "autoMailSubject", "autoMailText",
                "autoMaxPerSession" }) do
        sv[key] = nil
    end
    self.sessionStart = GetTimeStamp()
    self.caughtUp = {}
    self:Prune()
    self:RegisterTab()
end

function BankWatch:GetHistoryCategories()
    if not self.sv.enabled then return {} end
    return { GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM, GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }
end

-- The ledger only has to cover the counting window (Rescan rebuilds it from the History log),
-- so keep two windows' worth instead of a month.
local function DropOlder(entries, cutoff)
    for i = #entries, 1, -1 do
        if entries[i].ts < cutoff then table.remove(entries, i) end
    end
end

function BankWatch:Prune()
    local cutoff = GetTimeStamp() - 2 * math.max(GT:MaxGuildSetting(self, "windowHours"), 24) * 3600
    for _, members in pairs(self.sv.ledger) do
        for name, entries in pairs(members) do
            DropOlder(entries, cutoff)
            if #entries == 0 then members[name] = nil end
        end
    end
    local closedCutoff = GetTimeStamp() - KEEP_CLOSED_CASES_SECONDS
    for i = #self.sv.cases, 1, -1 do
        local case = self.sv.cases[i]
        if case.status ~= "open" and (case.closedAt or case.lastTs) < closedCutoff then
            table.remove(self.sv.cases, i)
        end
    end
end

function BankWatch:GetThresholds(kind, guildId)
    local g = self:G(guildId)
    if kind == "gold" then return g.goldWarnAt, g.goldDemoteAt, g.goldKickAt end
    return g.warnAt, g.demoteAt, g.kickAt
end

function BankWatch:GetSeverity(kind, total, guildId)
    local warnAt, demoteAt, kickAt = self:GetThresholds(kind, guildId)
    if kickAt > 0 and total >= kickAt then return SEVERITY_KICK end
    if demoteAt > 0 and total >= demoteAt then return SEVERITY_DEMOTE end
    if warnAt > 0 and total >= warnAt then return SEVERITY_WARN end
    return SEVERITY_NONE
end

-- unit: "stacks" or "items" (what the total counted when the case was opened)
local function FormatAmount(kind, total, unit)
    if kind == "gold" then return U.FormatGold(total) end
    if unit == "stacks" then return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_N_STACKS), total) end
    return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_N_ITEMS), total)
end

local function ItemName(link)
    local name = GetItemLinkName(link)
    if not name or name == "" then return link end
    return zo_strformat("<<t:1>>", name)
end

-- Midnight (on this PC's clock) at the start of the day that holds ts. The last answer is kept.
local dayAskedFor, dayAnswer
local function DayStart(ts)
    if ts == dayAskedFor then return dayAnswer end
    local t = os.date("*t", ts)
    dayAskedFor, dayAnswer = ts, ts - (t.hour * 3600 + t.min * 60 + t.sec)
    return dayAnswer
end

-- Whether a withdrawal at ts counts together with one at endTs: the same calendar day up to
-- endTs, or (rolling mode) within windowHours before endTs.
function BankWatch:InPeriod(ts, endTs, guildId)
    if ts > endTs then return false end
    local g = self:G(guildId)
    if g.windowMode == "day" then return ts >= DayStart(endTs) end
    return ts > endTs - g.windowHours * 3600
end

-- "per day" or "in 24h", for alerts, rules and the status line.
-- english: for the member's guild note, which stays in English like the rest of that line.
function BankWatch:PeriodLabel(guildId, english)
    local g = self:G(guildId)
    if g.windowMode == "day" then return english and "per day" or GetString(SI_FURYSGUILDTOOLSET_PER_DAY) end
    return string.format(english and "in %dh" or GetString(SI_FURYSGUILDTOOLSET_IN_HOURS), g.windowHours)
end

function BankWatch:FindCase(guildId, name, kind, ts)
    local g = self:G(guildId)
    local day = g.windowMode == "day"
    local window = g.windowHours * 3600
    for _, case in ipairs(self.sv.cases) do
        local same = case.guildId == guildId and case.name == name and case.kind == kind
        if same and day and DayStart(ts) == DayStart(case.lastTs) then return case end
        if same and not day and ts - case.lastTs <= window and ts >= case.firstTs - window then
            return case
        end
    end
end

function BankWatch:OnHistoryEvent(guildId, category, info, isLive)
    local sv = self.sv
    if not sv.enabled or not GT:IsAlertGuild(guildId) then return end
    local g = self:G(guildId)
    if not self.rebuilding then
        self.lastEntryMs = GetGameTimeMilliseconds()
        if g.autoDemote then self:RefreshDemotionsSoon() end
    end

    local name, kind, amount, link, qty
    if category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM then
        if info.eventType == GUILD_HISTORY_BANKED_ITEM_EVENT_ADDED then
            self:OnItemDeposit(guildId, info)
            return
        end
        if info.eventType ~= GUILD_HISTORY_BANKED_ITEM_EVENT_REMOVED then return end
        name, kind, link, qty = info.displayName, "items", info.itemLink, info.quantity or 1
        amount = (g.countMode == "withdrawals") and 1 or qty
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then
        -- gold not watched
        if g.goldWarnAt <= 0 and g.goldDemoteAt <= 0 and g.goldKickAt <= 0 then
            return
        end
        if info.eventType ~= GUILD_HISTORY_BANKED_CURRENCY_EVENT_WITHDRAWN then return end
        if info.currencyType ~= CURT_MONEY then return end
        name, kind, amount = info.displayName, "gold", info.amount or 0
    else
        return
    end
    if not name or name == "" then return end
    if U.IsExcluded(guildId, name, g) then return end

    sv.ledger[guildId] = sv.ledger[guildId] or {}
    local entries = sv.ledger[guildId][name] or {}
    sv.ledger[guildId][name] = entries
    for _, entry in ipairs(entries) do
        -- Event ids are only unique within one history category, so item and gold ids can match.
        if entry.id == info.eventId and entry.kind == kind then return end -- already counted
    end
    local ts = info.timestampS
    table.insert(entries, { id = info.eventId, ts = ts, n = amount, kind = kind, link = link, qty = qty })

    -- Total for this person over the day (or window) this withdrawal belongs to. History can arrive
    -- late or out of order (LibHistoire hands over events it missed earlier), so withdrawals made
    -- after this one may already be in the ledger.
    local total, endTs = self:PeakTotal(entries, kind, ts, guildId)
    local inWindow = {}
    local firstTs, lastTs = ts, ts
    for _, entry in ipairs(entries) do
        if entry.kind == kind and self:InPeriod(entry.ts, endTs, guildId) then
            inWindow[#inWindow + 1] = entry
            firstTs = math.min(firstTs, entry.ts)
            lastTs = math.max(lastTs, entry.ts)
        end
    end

    local severity = self:GetSeverity(kind, total, guildId)
    if severity == SEVERITY_NONE then return end

    local alert = (isLive or GT.History:IsCaughtUp(category, guildId)) and not self.rebuilding
    local case = self:FindCase(guildId, name, kind, ts)
    if case then
        case.total = math.max(case.total, total)
        case.lastTs = math.max(case.lastTs, ts)
        if link then case.items[link] = (case.items[link] or 0) + qty end
        if severity > case.severity then
            case.severity = severity
            case.seen = nil   -- it got worse, so it is new again
            case.quiet = nil  -- and back in Fury's Command Center
            if case.status ~= "open" then
                case.status = "open"
                case.escalated = true
            end
            if alert then self:AlertCase(case, true) end
        end
    else
        local rankIndex, rankName = U.GetMemberRank(guildId, name)
        case = {
            guildId = guildId,
            guildName = U.GuildName(guildId),
            name = name,
            kind = kind,
            unit = (kind == "items" and g.countMode == "withdrawals") and "stacks" or "items",
            total = total,
            firstTs = firstTs,
            lastTs = lastTs,
            severity = severity,
            status = "open",
            createdAt = GetTimeStamp(),
            rankName = rankIndex and rankName or nil,
            items = {},
        }
        for _, entry in ipairs(inWindow) do
            if entry.link then case.items[entry.link] = (case.items[entry.link] or 0) + (entry.qty or 1) end
        end
        table.insert(sv.cases, case)
        if alert then self:AlertCase(case, false) end
    end
    if alert then self:MaybeAutoDemote(case) end
    GT.Report:RefreshIfShown()
end

-- A withdrawal put back whole no longer counts toward the limits.
local function Counts(entry)
    return not (entry.ret and entry.ret >= (entry.qty or 1))
end

-- What counts toward the limits for one member over the day (or window) ending at endTs.
function BankWatch:WindowTotal(entries, kind, endTs, guildId)
    local stacks = self:G(guildId).countMode == "withdrawals"
    local total = 0
    for _, entry in ipairs(entries) do
        if entry.kind == kind and self:InPeriod(entry.ts, endTs, guildId) and Counts(entry) then
            -- Recomputed from the stored stack size so switching "Count by" applies to past withdrawals too.
            if kind == "items" then
                total = total + (stacks and 1 or (entry.qty or entry.n))
            else
                total = total + entry.n
            end
        end
    end
    return total
end

-- The highest total of any day (or window) that holds a withdrawal at ts, and the time that day or
-- window ends at. In day mode that is the whole calendar day.
function BankWatch:PeakTotal(entries, kind, ts, guildId)
    local best, bestEnd = self:WindowTotal(entries, kind, ts, guildId), ts
    for _, entry in ipairs(entries) do
        if entry.kind == kind and entry.ts > ts and self:InPeriod(ts, entry.ts, guildId) then
            local total = self:WindowTotal(entries, kind, entry.ts, guildId)
            if total > best or (total == best and entry.ts > bestEnd) then best, bestEnd = total, entry.ts end
        end
    end
    return best, bestEnd
end

-- A deposit of the same item (U.ItemKey: same item id for stackable items) by the same
-- member, within the History log's return time, is matched to their earliest withdrawals of
-- it that aren't put back yet.
function BankWatch:OnItemDeposit(guildId, info)
    local link, ts = info.itemLink, info.timestampS
    local itemKey = U.ItemKey(link)
    local entries = self.sv.ledger[guildId] and self.sv.ledger[guildId][info.displayName]
    if not entries or not link then return end
    for _, entry in ipairs(entries) do
        if entry.retIds and entry.retIds[info.eventId] then return end -- already matched
    end
    local maxAge = GT:GuildSettings(GT:GetModule("log"), guildId).returnHours * 3600
    local list = {}
    for _, entry in ipairs(entries) do
        if entry.kind == "items" and entry.link and U.ItemKey(entry.link) == itemKey and entry.ts <= ts and ts - entry.ts <= maxAge
            and (entry.ret or 0) < (entry.qty or 1) then
            list[#list + 1] = entry
        end
    end
    if #list == 0 then return end
    table.sort(list, function(a, b) if a.ts ~= b.ts then return a.ts < b.ts end return a.id < b.id end)
    local left = info.quantity or 1
    -- Only the alerts that hold a withdrawal this deposit was matched to are counted again. Every
    -- alert of the member was, and an alert older than the two days the ledger keeps then counted 0
    -- and closed itself as "put back".
    local fromTs, toTs
    for _, entry in ipairs(list) do
        if left == 0 then break end
        local give = math.min((entry.qty or 1) - (entry.ret or 0), left)
        entry.ret = (entry.ret or 0) + give
        entry.retTs = ts
        entry.retIds = entry.retIds or {}
        entry.retIds[info.eventId] = give
        left = left - give
        if give > 0 then
            fromTs = math.min(fromTs or entry.ts, entry.ts)
            toTs = math.max(toTs or entry.ts, entry.ts)
        end
    end
    if fromTs then
        for _, case in ipairs(self.sv.cases) do
            if case.guildId == guildId and case.name == info.displayName and case.kind == "items"
                and case.firstTs <= toTs and case.lastTs >= fromTs then
                self:RecountCase(case, entries)
            end
        end
    end
    GT.Report:RefreshIfShown()
end

-- After a stack is put back whole: the case total drops, and so can its severity.
-- An open case that falls below every limit is closed as "put back". Something already
-- done (warned, demoted...) stays as it was; an auto-demote can't be undone by a return.
function BankWatch:RecountCase(case, entries)
    local total = 0
    local known = false
    for _, entry in ipairs(entries) do
        if entry.kind == case.kind and entry.ts >= case.firstTs and entry.ts <= case.lastTs then
            known = true
            if Counts(entry) then
                total = math.max(total, self:WindowTotal(entries, case.kind, entry.ts, case.guildId))
            end
        end
    end
    -- Nothing of this alert is in the ledger any more (it keeps two days), so there is nothing to
    -- count again and the alert stays as it is.
    if not known then return end
    case.total = total
    local severity = self:GetSeverity(case.kind, total, case.guildId)
    if severity < case.severity then
        case.severity = severity
        if severity == SEVERITY_NONE and case.status == "open" then
            case.status = "returned"
            case.closedAt = GetTimeStamp()
            case.escalated = nil
        end
    end
end

-- Recomputes every bank alert from the History log with the current settings.
-- Used by /gt reset and the Rescan button, and needs no reload.
function BankWatch:RebuildFromLog(entries)
    local list = {}
    for _, e in ipairs(entries) do
        if e.t == "item_out" or e.t == "item_in" or e.t == "gold_out" then list[#list + 1] = e end
    end
    -- Oldest first; at the same second a withdrawal comes before a deposit (it can be put back).
    table.sort(list, function(a, b)
        if a.ts ~= b.ts then return a.ts < b.ts end
        if (a.t == "item_in") ~= (b.t == "item_in") then return b.t == "item_in" end
        return a.id < b.id
    end)
    -- Bank alerts turned off: nothing is wiped and nothing is rebuilt.
    if not self.sv.enabled then return 0 end
    local oldCases = self.sv.cases
    self.sv.cases, self.sv.ledger = {}, {}
    self.rebuilding = true
    for _, e in ipairs(list) do
        if e.t == "item_out" or e.t == "item_in" then
            self:OnHistoryEvent(e.g, GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM, { eventId = e.id, timestampS = e.ts,
                eventType = (e.t == "item_out") and GUILD_HISTORY_BANKED_ITEM_EVENT_REMOVED or GUILD_HISTORY_BANKED_ITEM_EVENT_ADDED,
                displayName = e.who, itemLink = e.link, quantity = e.qty }, false)
        else
            self:OnHistoryEvent(e.g, GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY, { eventId = e.id, timestampS = e.ts,
                eventType = GUILD_HISTORY_BANKED_CURRENCY_EVENT_WITHDRAWN, displayName = e.who, currencyType = CURT_MONEY,
                amount = e.amount }, false)
        end
    end
    self.rebuilding = false
    -- "escalated" from replaying old history means nothing new; RestoreActions carries over the ones
    -- that were escalated before.
    for _, case in ipairs(self.sv.cases) do case.escalated = nil end
    self:RestoreActions(oldCases)
    return self:CountOpen()
end

-- The first old alert that covers the same member, guild and kind over the same time, or nil.
local function FindOld(oldCases, case)
    for _, old in ipairs(oldCases or {}) do
        if old.guildId == case.guildId and old.name == case.name and old.kind == case.kind
            and (old.firstTs or old.lastTs) <= case.lastTs and old.lastTs >= (case.firstTs or case.lastTs) then
            return old
        end
    end
    return nil
end

local function KeepDemotion(case, old)
    case.rankSetTo, case.autoDemoted, case.rankState = old.rankSetTo, old.autoDemoted, old.rankState
    case.mailPending, case.mailSending, case.mailSentAt = old.mailPending, old.mailSending, old.mailSentAt
end

-- After a rescan, put back what you already did (warned, demoted, set rank, dismissed...)
-- on the alert covering the same member, guild and withdrawals.
function BankWatch:RestoreActions(oldCases)
    for _, case in ipairs(self.sv.cases) do
        -- Keep "seen" for an alert you already looked at, unless it is now worse than when you saw it.
        for _, old in ipairs(oldCases or {}) do
            if old.seen and old.guildId == case.guildId and old.name == case.name and old.kind == case.kind
                and old.severity >= case.severity and (old.firstTs or old.lastTs) <= case.lastTs
                    and old.lastTs >= (case.firstTs or case.lastTs) then
                case.seen = true
                break
            end
        end
        -- An alert that was already there keeps when it was made and whether it was escalated, so the
        -- login summary and auto-demote don't treat it as new.
        local was = FindOld(oldCases, case)
        if was then
            case.createdAt = math.min(case.createdAt, was.createdAt or case.createdAt)
            if was.escalated and case.status == "open" then case.escalated = true end
            if was.rankState == "failed" then KeepDemotion(case, was) end
        end
        for _, old in ipairs(oldCases or {}) do
            -- "put back" is worked out again from the deposits, so it isn't carried over.
            if old.status ~= "open" and old.status ~= "returned" and old.guildId == case.guildId and old.name == case.name
                    and old.kind == case.kind
                and (old.firstTs or old.lastTs) <= case.lastTs and old.lastTs >= (case.firstTs or case.lastTs) then
                case.status, case.closedAt = old.status, old.closedAt
                KeepDemotion(case, old)
                break
            end
        end
    end
end

-- After the History gap check added events LibHistoire skipped and the alerts were worked out again,
-- an alert that is new or worse than before pops up as usual, but only while its withdrawals still
-- fall in the current period (today, or the rolling window).
function BankWatch:AlertUncovered(oldCases)
    local now = GetTimeStamp()
    for _, case in ipairs(self.sv.cases) do
        if case.status == "open" and self:InPeriod(case.lastTs, now, case.guildId) then
            local before = FindOld(oldCases, case)
            if not before or case.severity > before.severity then
                self:AlertCase(case, before ~= nil)
                self:MaybeAutoDemote(case)
            end
        elseif case.status == "open" and not case.seen and now - case.lastTs > 7 * 86400 then
            -- An alert from weeks-old history the gap check uncovered comes in seen.
            if not FindOld(oldCases, case) then case.seen = true end
        end
    end
    self:RefreshDemotionsSoon()
end

function BankWatch:AlertCase(case, escalated)
    U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_WITHDREW_FROM_FGT_BANK_TO_REVIEW),
        escalated and (GetString(SI_FURYSGUILDTOOLSET_ESCALATED)) or GetString(SI_FURYSGUILDTOOLSET_BANK_ALERT), case.name,
            FormatAmount(case.kind, case.total, case.unit),
        case.guildName, self:PeriodText(case)), { tab = "bank", level = "bad" })
end

function BankWatch:OnHistoryCaughtUp(category)
    self.caughtUp[category] = true
    for _, wanted in ipairs(self:GetHistoryCategories()) do
        if not self.caughtUp[wanted] then return end
    end
    self:ShowLoginSummary()
end

-- Opt-in automatic demotion when an alert reaches the demote threshold.
function BankWatch:DemoteRule(case)
    local _, demoteAt = self:GetThresholds(case.kind, case.guildId)
    return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTE_AT_RULE), FormatAmount(case.kind, demoteAt, case.unit),
        self:PeriodLabel(case.guildId))
end

I.SEVERITY_NONE, I.SEVERITY_WARN, I.SEVERITY_DEMOTE = SEVERITY_NONE, SEVERITY_WARN, SEVERITY_DEMOTE
I.SEVERITY_KICK, I.FormatAmount, I.ItemName, I.DayStart = SEVERITY_KICK, FormatAmount, ItemName, DayStart
