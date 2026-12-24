-- Bank Watch: flags members who withdraw more than a set number of items (or gold) from
-- the guild bank within a rolling window, and offers warn / demote / kick by severity.
-- Deposits never count, so officers stocking the bank never trigger anything. A stack the
-- same member puts back whole (same item, same count) stops counting; a partly used one still counts.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions

local BankWatch = GT:RegisterModule("bank", {})
BankWatch.rebuildsFromLog = true   -- Rescan rebuilds it from the History log (see History:PrepareBackfill)

local SEVERITY_NONE, SEVERITY_WARN, SEVERITY_DEMOTE, SEVERITY_KICK = 0, 1, 2, 3
local SEVERITY_LABEL = {
    [SEVERITY_NONE] = GetString(SI_FURYSGUILDTOOLSET_OK),
    [SEVERITY_WARN] = GetString(SI_FURYSGUILDTOOLSET_WARN),
    [SEVERITY_DEMOTE] = GetString(SI_FURYSGUILDTOOLSET_DEMOTE),
    [SEVERITY_KICK] = GetString(SI_FURYSGUILDTOOLSET_KICK),
}
local STATUS_LABEL = {
    open = GetString(SI_FURYSGUILDTOOLSET_OPEN),
    warned = GetString(SI_FURYSGUILDTOOLSET_WARNED),
    demoted = GetString(SI_FURYSGUILDTOOLSET_DEMOTED_2),
    kicked = GetString(SI_FURYSGUILDTOOLSET_KICKED_3),
    rankset = GetString(SI_FURYSGUILDTOOLSET_RANK_SET),
    blacklisted = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_2),
    dismissed = GetString(SI_FURYSGUILDTOOLSET_DISMISSED),
    returned = GetString(SI_FURYSGUILDTOOLSET_UNDER_LIMITS_AFTER_RETURNS),
}
local KEEP_CLOSED_CASES_SECONDS = 30 * 86400

BankWatch.defaults = {
    enabled = false,                 -- every feature starts turned off on a new install (Albert, 1.3.0)
    countMode = "withdrawals",       -- "withdrawals": each stack taken counts as 1. "quantity": every item in the stack counts
    windowMode = "day",              -- "day": per calendar day, midnight to midnight on this PC's clock. "rolling": any windowHours
    windowHours = 24,
    warnAt = 0,                      -- 0 = off; new installs start with only the demote limit (Albert, 1.2.4)
    demoteAt = 50,
    kickAt = 0,                      -- 0 = off
    goldEnabled = false,             -- not used since 1.32.3: gold is watched when one of its limits is above 0
    goldWarnAt = 0,                  -- 0 = off, like the item limits (Albert, 1.32.3: all three start at 0)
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
    autoDemoteNote = false,          -- after an auto-demote, add the reason to their guild note (Albert asked, 0.4.28)
    demoteToRank = 0,                -- 0 = one step down, otherwise the rank number to set
    blacklistOnKick = false,
    ledger = {},                     -- [guildId][displayName] = { {id, ts, n, kind, link, qty, ret, retTs, retIds} }
    cases = {},
}

-- Settings each guild has its own copy of (see GT:GuildSettings). The rest are for all guilds.
BankWatch.guildKeys = { "countMode", "windowMode", "windowHours", "warnAt", "demoteAt", "kickAt", "goldEnabled",
    "goldWarnAt", "goldDemoteAt", "goldKickAt", "excludeNames", "excludeRanks", "excludeTopRanks", "warnMethod",
    "warnText", "demoteText", "rulesText", "autoDemote", "autoDemoteSince", "autoDemoteMail", "autoDemoteNote", "demoteToRank", "blacklistOnKick" }

-- This guild's bank alert settings.
function BankWatch:G(guildId)
    local g = GT:GuildSettings(self, guildId)
    if not g.ignoreRanks then self:MakeRankChecklist(guildId, g) end
    return g
end

-- 2026.12.20.05: ranks to ignore are one checkbox per rank, kept by rank id (so they follow a
-- rank that is moved or renamed). The first time, the old "top N ranks" number and rank name
-- list become the ticks. Waits while the game has no ranks for the guild yet.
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
    -- 2026.12.09.04, once: alerts the gap check in 2026.12.09.01-.03 made from weeks-old history
    -- (made more than 7 days after their last withdrawal) count as already seen.
    -- 2026.12.09.05: and they are not "escalated" (that came from working out old history), so
    -- the login summary leaves them out.
    if (sv.oldAlertsSeen or 0) < 2 then
        sv.oldAlertsSeen = 2
        for _, case in ipairs(sv.cases or {}) do
            if case.status == "open" and case.createdAt and case.lastTs and case.createdAt - case.lastTs > 7 * 86400 then
                case.seen, case.escalated = true, nil
            end
        end
    end
    -- v0.2.2: count stacks by default (Albert: a stack of recipes counts as one).
    if (sv.settingsVersion or 1) < 2 then
        sv.countMode = "withdrawals"
        sv.settingsVersion = 2
    end
    -- v0.3.5: warning names the date of the withdrawals and adds the bank rules.
    if sv.settingsVersion < 3 then
        if sv.warnText == "Hi <<1>>, the <<3>> bank shows you withdrew <<2>> in the last <<4>> hours. Please return what you don't need or talk to an officer." then sv.warnText = BankWatch.defaults.warnText end
        sv.settingsVersion = 3
    end
    -- v0.3.6: blank lines between the offense and the bank rules.
    if sv.settingsVersion < 4 then
        if sv.warnText == "Hi <<1>>, on <<5>> you withdrew <<2>> from the <<3>> guild bank in less than a <<4>> hour period. <<6>>" then sv.warnText = BankWatch.defaults.warnText end
        sv.settingsVersion = 4
    end
    if sv.cases then
        for _, c in ipairs(sv.cases) do c.mailSending = nil end  -- a reload interrupts sending
    end
    -- v0.3.11: auto-demote is back (Albert asked). Only withdrawals from now on count.
    if sv.settingsVersion < 5 then
        sv.autoDemoteSince = GetTimeStamp()
        sv.settingsVersion = 5
    end
    -- v0.4.17: limits count per calendar day (Albert), and the mails name the day instead of the hours.
    if sv.settingsVersion < 6 then
        sv.windowMode = "day"
        if sv.warnText == "Hi <<1>>, on <<5>> you withdrew <<2>> from the <<3>> guild bank in less than a <<4>> hour period.\n\n<<6>>" then sv.warnText = BankWatch.defaults.warnText end
        if sv.demoteText == "Hi <<1>>, on <<5>> you withdrew <<2>> from the <<3>> guild bank in less than a <<4>> hour period.\n\n<<6>>\n\nYou have been demoted until you contact the Guild Leader or one of the officers to discuss this." then sv.demoteText = BankWatch.defaults.demoteText end
        sv.settingsVersion = 6
    end
    -- 1.32.3: gold has three sliders like the items, 0 = off, and the "Watch gold withdrawals
    -- too" box is gone. Where that box was off the gold limits become 0, so nothing starts
    -- being watched by itself; where it was on the numbers stay as they are.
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
    for _, key in ipairs({ "autoEnabled", "autoSince", "autoRankName", "autoMail", "autoMailSubject", "autoMailText", "autoMaxPerSession" }) do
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
function BankWatch:Prune()
    local cutoff = GetTimeStamp() - 2 * math.max(GT:MaxGuildSetting(self, "windowHours"), 24) * 3600
    for _, members in pairs(self.sv.ledger) do
        for name, entries in pairs(members) do
            for i = #entries, 1, -1 do
                if entries[i].ts < cutoff then table.remove(entries, i) end
            end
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

-- Midnight (on this PC's clock) at the start of the day that holds ts.
-- 2026.12.23.06: the last answer is kept. The loops over a member's withdrawals ask for the same
-- end time again and again; each asking made a new nine-field table (os.date), up to 3.4 million
-- of them when all bank alerts were worked out again from the History log.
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
        if case.guildId == guildId and case.name == name and case.kind == kind then
            if day then
                if DayStart(ts) == DayStart(case.lastTs) then return case end
            elseif ts - case.lastTs <= window and ts >= case.firstTs - window then
                return case
            end
        end
    end
end

function BankWatch:OnHistoryEvent(guildId, category, info, isLive)
    local sv = self.sv
    if not sv.enabled or not GT:IsAlertGuild(guildId) then return end
    local g = self:G(guildId)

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
        if g.goldWarnAt <= 0 and g.goldDemoteAt <= 0 and g.goldKickAt <= 0 then return end   -- gold not watched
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

    -- Total for this person over the day (or window) this withdrawal belongs to.
    -- 1.34.47: history can arrive late or out of order (LibHistoire hands over events it
    -- missed earlier), so withdrawals made after this one may already be in the ledger. They
    -- count too: the total is taken up to the newest withdrawal of that day or window, not
    -- up to this one.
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
            case.quiet = nil  -- 2026.12.23.02: and back in Fury's Command Center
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

-- 1.34.47: the highest total of any day (or window) that holds a withdrawal at ts, and the
-- time that day or window ends at. In day mode that is the whole calendar day. In rolling
-- mode every window ending at a withdrawal made at or after ts, while ts is still inside it,
-- is tried.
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
    -- 2026.12.23.04 (full review A4): only the alerts that hold a withdrawal this deposit was
    -- matched to are counted again. Every alert of the member was, and an alert older than the
    -- two days the ledger keeps then counted 0 and closed itself as "put back".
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
    -- 2026.12.23.04: nothing of this alert is in the ledger any more (it keeps two days), so
    -- there is nothing to count again and the alert stays as it is.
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
    -- 2026.12.23.04: Bank alerts turned off: nothing is wiped and nothing is rebuilt.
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
    -- 2026.12.09.05: "escalated" from replaying old history means nothing new; RestoreActions
    -- carries over the ones that were escalated before.
    for _, case in ipairs(self.sv.cases) do case.escalated = nil end
    self:RestoreActions(oldCases)
    return self:CountOpen()
end

-- After a rescan, put back what you already did (warned, demoted, set rank, dismissed...)
-- on the alert covering the same member, guild and withdrawals.
function BankWatch:RestoreActions(oldCases)
    for _, case in ipairs(self.sv.cases) do
        -- Keep "seen" for an alert you already looked at, unless it is now worse than when you saw it.
        for _, old in ipairs(oldCases or {}) do
            if old.seen and old.guildId == case.guildId and old.name == case.name and old.kind == case.kind
                and old.severity >= case.severity and (old.firstTs or old.lastTs) <= case.lastTs and old.lastTs >= (case.firstTs or case.lastTs) then
                case.seen = true
                break
            end
        end
        -- 2026.12.09.05: an alert that was already there keeps when it was made and whether it
        -- was escalated, so the login summary and auto-demote don't treat it as new.
        for _, old in ipairs(oldCases or {}) do
            if old.guildId == case.guildId and old.name == case.name and old.kind == case.kind
                and (old.firstTs or old.lastTs) <= case.lastTs and old.lastTs >= (case.firstTs or case.lastTs) then
                case.createdAt = math.min(case.createdAt, old.createdAt or case.createdAt)
                if old.escalated and case.status == "open" then case.escalated = true end
                break
            end
        end
        for _, old in ipairs(oldCases or {}) do
            -- "put back" is worked out again from the deposits, so it isn't carried over.
            if old.status ~= "open" and old.status ~= "returned" and old.guildId == case.guildId and old.name == case.name and old.kind == case.kind
                and (old.firstTs or old.lastTs) <= case.lastTs and old.lastTs >= (case.firstTs or case.lastTs) then
                case.status, case.closedAt, case.rankSetTo = old.status, old.closedAt, old.rankSetTo
                case.autoDemoted, case.mailPending, case.mailSentAt = old.autoDemoted, old.mailPending, old.mailSentAt
                break
            end
        end
    end
end

-- 2026.12.09.03 (Albert): after the History gap check added events LibHistoire skipped and the
-- alerts were worked out again, an alert that is new or worse than before pops up as usual, but
-- only while its withdrawals still fall in the current period (today, or the rolling window).
-- Older days just show on the Bank alerts tab. Nothing automatic happens either way.
function BankWatch:AlertUncovered(oldCases)
    local now = GetTimeStamp()
    for _, case in ipairs(self.sv.cases) do
        if case.status == "open" and self:InPeriod(case.lastTs, now, case.guildId) then
            local before
            for _, old in ipairs(oldCases or {}) do
                if old.guildId == case.guildId and old.name == case.name and old.kind == case.kind
                    and (old.firstTs or old.lastTs) <= case.lastTs and old.lastTs >= (case.firstTs or case.lastTs) then
                    before = old
                    break
                end
            end
            if not before or case.severity > before.severity then self:AlertCase(case, before ~= nil) end
        elseif case.status == "open" and not case.seen and now - case.lastTs > 7 * 86400 then
            -- 2026.12.09.04: an alert from weeks-old history the gap check uncovered comes in seen.
            local known = false
            for _, old in ipairs(oldCases or {}) do
                if old.guildId == case.guildId and old.name == case.name and old.kind == case.kind
                    and (old.firstTs or old.lastTs) <= case.lastTs and old.lastTs >= (case.firstTs or case.lastTs) then
                    known = true
                    break
                end
            end
            if not known then case.seen = true end
        end
    end
end

function BankWatch:AlertCase(case, escalated)
    U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_WITHDREW_FROM_FGT_BANK_TO_REVIEW),
        escalated and (GetString(SI_FURYSGUILDTOOLSET_ESCALATED)) or GetString(SI_FURYSGUILDTOOLSET_BANK_ALERT), case.name, FormatAmount(case.kind, case.total, case.unit),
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
-- Safeguards: only withdrawals after auto-demote was turned on, never anyone at or
-- above your rank, excluded names/ranks never get an alert in the first place, and
-- at most autoDemoteMaxPerSession per session. Every outcome (done, skipped, limit
-- reached) is announced and kept in the Auto tab with the withdrawals behind it.
function BankWatch:DemoteRule(case)
    local _, demoteAt = self:GetThresholds(case.kind, case.guildId)
    return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTE_AT_RULE), FormatAmount(case.kind, demoteAt, case.unit), self:PeriodLabel(case.guildId))
end

-- The withdrawals counted in the case total (same window as OnHistoryEvent), oldest first.
function BankWatch:GetCaseWithdrawals(case)
    local entries = self.sv.ledger[case.guildId] and self.sv.ledger[case.guildId][case.name] or {}
    local list = {}
    for _, entry in ipairs(entries) do
        if entry.kind == case.kind and self:InPeriod(entry.ts, case.lastTs, case.guildId) then
            local text
            if case.kind == "gold" then
                text = U.FormatGold(entry.n)
            else
                text = string.format("%dx %s", entry.qty or 1, entry.link and ItemName(entry.link) or "item")
            end
            list[#list + 1] = { ts = entry.ts, text = text }
        end
    end
    table.sort(list, function(a, b) return a.ts < b.ts end)
    return list
end

-- Which of the case's item withdrawals were put back by the same member (see OnItemDeposit).
-- Stacks put back whole don't count toward the total; partly used ones do.
-- Also counts what was taken (stacks and items). The ledger only keeps two days, so the
-- counts are saved on the case and used once its withdrawals have left the ledger.
function BankWatch:GetCaseReturns(case)
    local out = { whole = 0, partial = 0, lines = {}, stacks = 0, items = 0 }
    if case.kind ~= "items" then return out end
    local entries = self.sv.ledger[case.guildId] and self.sv.ledger[case.guildId][case.name] or {}
    for _, entry in ipairs(entries) do
        local inCase = entry.kind == "items" and entry.ts <= case.lastTs
            and (entry.ts >= case.firstTs or self:InPeriod(entry.ts, case.firstTs, case.guildId))
        if inCase then
            out.stacks = out.stacks + 1
            out.items = out.items + (entry.qty or 1)
        end
        if inCase and (entry.ret or 0) > 0 then
            local taken, name = entry.qty or 1, entry.link and ItemName(entry.link) or "item"
            if entry.ret >= taken then
                out.whole = out.whole + 1
                out.lines[#out.lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_X_PUT_BACK_WHOLE_AFTER), taken, name, U.FormatDuration(entry.retTs - entry.ts))
            else
                out.partial = out.partial + 1
                out.lines[#out.lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OF_X_PUT_BACK_USED_OR), entry.ret, taken, name, taken - entry.ret)
            end
        end
    end
    if out.stacks > 0 then
        case.taken = { stacks = out.stacks, items = out.items, whole = out.whole, partial = out.partial }
    elseif case.taken then
        out.stacks, out.items, out.whole, out.partial = case.taken.stacks, case.taken.items, case.taken.whole, case.taken.partial
    else
        -- Flagged before 0.4.20 and no longer in the ledger: items from the case's own list.
        for _, count in pairs(case.items or {}) do out.items = out.items + count end
        out.stacks = (case.unit == "stacks") and case.total or nil
    end
    return out
end

function BankWatch:MaybeAutoDemote(case)
    local sv, g = self.sv, self:G(case.guildId)
    if not g.autoDemote or self.rebuilding then return end
    if case.status ~= "open" or case.severity < SEVERITY_DEMOTE then return end
    -- Already auto-demoted for these withdrawals: an escalation to kick waits for your click.
    if case.autoDemoted then return end
    if case.lastTs < (g.autoDemoteSince or 0) then return end
    local log = GT.AutoLog
    if (self.autoDemotedThisSession or 0) >= (sv.autoDemoteMaxPerSession or 5) then
        if not self.capWarned then
            self.capWarned = true
            log:RecordCapReached(sv.autoDemoteMaxPerSession or 5)
        end
        return
    end
    local ok, result, newRankIndex, oldRankName = A.DemoteNow(case.guildId, case.name, g.demoteToRank)
    if not ok then
        if case.autoSkipReason ~= result then
            case.autoSkipReason = result
            log:RecordSkipped(case.guildId, case.name, result, FormatAmount(case.kind, case.total, case.unit), self:DemoteRule(case))
        end
        return
    end
    self.autoDemotedThisSession = (self.autoDemotedThisSession or 0) + 1
    case.rankSetTo, case.autoDemoted, case.mailPending = result, true, true
    self:CloseCase(case, "demoted")
    local entry = log:RecordDemotion({
        guildId = case.guildId, name = case.name, fromRank = oldRankName, toRank = result, toRankIndex = newRankIndex,
        amount = FormatAmount(case.kind, case.total, case.unit), rule = self:DemoteRule(case),
        firstTs = case.firstTs, lastTs = case.lastTs, withdrawals = self:GetCaseWithdrawals(case),
        mail = g.autoDemoteMail and "queued" or "off",
    })
    if g.autoDemoteNote then self:AutoNote(case, entry) end
    if g.autoDemoteMail then self:AutoSendDemotionMail(case, entry) end
    -- 2026.12.23.04 (full review A4): ask the game to write the saved file soon. After a crash
    -- the old file knew nothing of this demotion, and the next login demoted one more rank.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
end

-- After an auto-demote: why, as one line at the end of their guild note (same line as the
-- Note button). Whether it was added is shown in chat and kept in the Auto tab.
function BankWatch:AutoNote(case, entry)
    local line = self:GetNoteLine(case)
    local ok, reason = A.AppendNoteNow(case.guildId, case.name, line)
    entry.note = ok and "added" or reason
    entry.noteLine = line
    if ok then
        case.notedAt = GetTimeStamp()
        U.Tell("auto", "minor", GetString(SI_FURYSGUILDTOOLSET_GUILD_NOTE_ADDED_2), line)
    else
        U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_GUILD_NOTE_NOT_ADDED_THE_NOTE), reason)
    end
end

-- Sends the demotion mail without opening the mail window. Sent/failed is reported only
-- from the server's answer. If it fails, the alert keeps its Send mail button.
function BankWatch:AutoSendDemotionMail(case, entry)
    case.mailSending = true
    A.SendMailNow(case.name, GetString(SI_FURYSGUILDTOOLSET_OUT_BANK_DEMOTED), self:BuildMessage(case, self:G(case.guildId).demoteText), function(ok, reason)
        case.mailSending = nil
        if ok then
            case.mailPending = nil
            case.mailSentAt = GetTimeStamp()
        end
        GT.AutoLog:MailResult(entry, ok, reason)
        GT.Report:RefreshIfShown()
    end)
end

function BankWatch:ShowLoginSummary()
    for _, case in ipairs(self.sv.cases) do
        if case.status == "open" and case.createdAt >= self.sessionStart then self:MaybeAutoDemote(case) end
    end
    local newCases, openCases = {}, 0
    for _, case in ipairs(self.sv.cases) do
        -- 2026.12.09.06 (Albert): the login line counts only alerts you haven't seen yet.
        if case.status == "open" and not case.seen and GT:IsAlertGuild(case.guildId) then
            openCases = openCases + 1
            if case.createdAt >= self.sessionStart or case.escalated then
                newCases[#newCases + 1] = case
            end
        end
    end
    if openCases == 0 then return end

    table.sort(newCases, function(a, b) return a.severity > b.severity end)
    if #newCases > 0 then
        U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_NEW_SINCE_YOUR_LAST), #newCases), { tab = "bank", level = "bad" })
        for i = 1, math.min(5, #newCases) do
            local case = newCases[i]
            U.Print(GetString(SI_FURYSGUILDTOOLSET_TOOK_FROM), SEVERITY_LABEL[case.severity], case.name,
                FormatAmount(case.kind, case.total, case.unit), case.guildName)
        end
        if #newCases > 5 then U.Print(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_TYPE_FGT_BANK_TO), #newCases - 5) end
        if self.sv.openWindowOnLogin then GT.Report:Show("bank") end
    else
        U.Print(GetString(openCases == 1 and SI_FURYSGUILDTOOLSET_GUILD_BANK_YOU_HAVEN_T_LOOKED_1_ALERT or SI_FURYSGUILDTOOLSET_GUILD_BANK_YOU_HAVEN_T_LOOKED_N_ALERTS), openCases)
    end
end

-- /gt status: shows the biggest withdrawers so it's clear why something did or didn't alert.

function BankWatch:PrintStatus()
    local log = GT:GetModule("log")
    local entries = log and log.entries or {}
    U.Print(GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_EACH_GUILD_HAS_ITS))

    -- Item withdrawals per guild and member, oldest first.
    local byMember = {}
    local totalWithdrawals = {}
    for _, e in ipairs(entries) do
        if e.t == "item_out" and e.who then
            local key = tostring(e.g) .. "\t" .. e.who
            byMember[key] = byMember[key] or { g = e.g, who = e.who, list = {} }
            table.insert(byMember[key].list, e)
            totalWithdrawals[e.g] = (totalWithdrawals[e.g] or 0) + 1
        end
    end

    local best = {}  -- [guildId] = list of { who, peak }
    for _, m in pairs(byMember) do
        table.sort(m.list, function(a, b) return a.ts < b.ts end)
        local stacks = self:G(m.g).countMode == "withdrawals"
        local peak, sum, first = 0, 0, 1
        for _, e in ipairs(m.list) do
            sum = sum + (stacks and 1 or (e.qty or 1))
            while not self:InPeriod(m.list[first].ts, e.ts, m.g) do
                sum = sum - (stacks and 1 or (m.list[first].qty or 1))
                first = first + 1
            end
            peak = math.max(peak, sum)
        end
        best[m.g] = best[m.g] or {}
        table.insert(best[m.g], { who = m.who, peak = peak })
    end

    for _, guildId in ipairs(U.GetGuildIds()) do
        local list = best[guildId] or {}
        table.sort(list, function(a, b) return a.peak > b.peak end)
        local g = self:G(guildId)
        local top = {}
        for i = 1, math.min(3, #list) do
            local excluded = U.IsExcluded(guildId, list[i].who, g)
            top[#top + 1] = string.format("%s %d%s", list[i].who, list[i].peak, excluded and (GetString(SI_FURYSGUILDTOOLSET_IGNORED)) or "")
        end
        if GT:IsAlertGuild(guildId) then
            local namesSuffix = ""
            if g.excludeNames ~= "" then namesSuffix = GetString(SI_FURYSGUILDTOOLSET_PLUS_YOUR_NAME_LIST) end
            U.Print(GetString(SI_FURYSGUILDTOOLSET_IGNORING_RANKS), U.GuildName(guildId), self:DescribeLimits(guildId),
                self:IgnoredRankNames(guildId, g), namesSuffix)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_ALERTS_OFF), U.GuildName(guildId))
        end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_WITHDRAWALS_LOGGED_MOST), totalWithdrawals[guildId] or 0,
            self:PeriodLabel(guildId), #top > 0 and table.concat(top, ", ") or GetString(SI_FURYSGUILDTOOLSET_NONE))
    end
end

-- Actions -------------------------------------------------------------------

function BankWatch:CloseCase(case, status)
    case.status = status
    case.closedAt = GetTimeStamp()
    case.escalated = nil
    GT.Report:RefreshIfShown()
end

-- Bank rules for the warning: the setting if filled in, otherwise the Crier message
-- that holds the bank rules ("Guild Bank 101..."), otherwise nothing.
function BankWatch:GetBankRules(guildId)
    local rulesText = self:G(guildId).rulesText
    if rulesText and zo_strtrim(rulesText) ~= "" then return zo_strtrim(rulesText) end
    local crier = GT.Crier
    local msgs = (crier.sv and crier.sv.messages) or GT.CrierMessages
    for _, m in ipairs(msgs) do
        if m.text:find("Bank 101", 1, true) then return m.text end
    end
    for _, m in ipairs(msgs) do
        if m.text:lower():find("bank", 1, true) and m.text:lower():find("take", 1, true) then return m.text end
    end
    return ""
end

-- "November 15" (or "November 14-15" when the withdrawals span two days).
local function OffenseDate(case)
    local function Day(ts) return (os.date("%B %d", ts):gsub(" 0", " ")) end
    local first, last = Day(case.firstTs or case.lastTs), Day(case.lastTs)
    if first == last then return last end
    if os.date("%B", case.firstTs) == os.date("%B", case.lastTs) then
        return first .. "-" .. tonumber(os.date("%d", case.lastTs))
    end
    return first .. " - " .. last
end

-- "on November 15" per day, or "in 24h" for a rolling window.
function BankWatch:PeriodText(case)
    local g = self:G(case.guildId)
    if g.windowMode == "day" then return string.format(GetString(SI_FURYSGUILDTOOLSET_ON_DATE), OffenseDate(case)) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_IN_HOURS), g.windowHours)
end

local MAIL_MAX = 700  -- ESO's mail body limit

-- Fills a warning/demotion template for a case.
function BankWatch:BuildMessage(case, template)
    -- string.gsub instead of zo_strformat so the rules text is inserted exactly as written.
    local values = { case.name, FormatAmount(case.kind, case.total, case.unit), case.guildName,
        tostring(self:G(case.guildId).windowHours), OffenseDate(case), self:GetBankRules(case.guildId) }
    local body = template:gsub("<<(%d)>>", function(n) return values[tonumber(n)] or "" end)
    body = zo_strtrim(body)
    if #body > MAIL_MAX then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOTE_THIS_MESSAGE_IS_CHARACTERS_ESO), #body, MAIL_MAX)
    end
    return body
end

local DEMOTE_MAIL_NOTE = GetString(SI_FURYSGUILDTOOLSET_A_MAIL_EXPLAINING_WHY_WILL_OPEN)

-- After a confirmed demotion, open the demotion mail (you press Send).
function BankWatch:MailDemotion(case)
    A.Warn(case.name, GetString(SI_FURYSGUILDTOOLSET_OUT_BANK_DEMOTED), self:BuildMessage(case, self:G(case.guildId).demoteText), "mail")
end

-- method: "whisper" or "mail"; nil uses the "Warn by" setting.
function BankWatch:WarnCase(case, method)
    local g = self:G(case.guildId)
    local body = self:BuildMessage(case, g.warnText)
    A.Warn(case.name, GetString(SI_FURYSGUILDTOOLSET_OUT_BANK_WITHDRAWALS), body, method or g.warnMethod)
    self:CloseCase(case, "warned")
end

function BankWatch:BlacklistNote(case)
    return zo_strformat("FGMT: took <<1>> from the bank on <<2>>", FormatAmount(case.kind, case.total, case.unit), U.FormatDate(case.lastTs))
end

-- One short line for the member's guild note, for example
-- "Bank Nov 18: took 41 stacks (157 items), back 0 whole/0 partly. Demoted."
local NOTE_STATUS = { warned = "Warned", demoted = "Demoted", rankset = "Rank changed", kicked = "Kicked",
    blacklisted = "Blacklisted", returned = "Under limits after returns" }
function BankWatch:GetNoteLine(case)
    local day = (os.date("%b %d", case.lastTs):gsub(" 0", " "))
    local text
    if case.kind == "gold" then
        text = string.format("Bank %s: took %s gold", day, ZO_CommaDelimitNumber(case.total))
    else
        local r = self:GetCaseReturns(case)
        local taken = r.stacks and string.format("%d stacks (%d items)", r.stacks, r.items) or string.format("%d items", r.items)
        text = string.format("Bank %s: took %s, put back %d whole/%d partly", day, taken, r.whole, r.partial)
    end
    local status = NOTE_STATUS[case.status]
    if case.status == "demoted" and case.autoDemoted then
        local _, demoteAt = self:GetThresholds(case.kind, case.guildId)
        status = string.format("Auto-demoted (limit %s %s)", case.kind == "gold" and ZO_CommaDelimitNumber(demoteAt) .. " gold" or tostring(demoteAt),
            self:PeriodLabel(case.guildId, true))
    end
    return text .. (status and (". " .. status .. ".") or ".")
end

function BankWatch:GetCaseRow(case)
    local stillMember = U.IsPlayerInGuild(case.guildId) and U.IsMember(case.guildId, case.name)
    -- 1.34.61 (Albert: the tabs should feel like Members): one row of columns, the same as the
    -- Members tab. The item list is in the hover and the export.
    local returns = self:GetCaseReturns(case)
    local took, stacks, back, partly
    if case.kind == "gold" then
        took, stacks, back, partly = U.FormatGold(case.total), "-", "-", "-"
    else
        took = LibFury.Num(returns.items or 0)
        stacks = returns.stacks and tostring(returns.stacks) or "-"
        back, partly = tostring(returns.whole), tostring(returns.partial)
    end
    local state
    if case.status == "rankset" and case.rankSetTo then
        state = string.format(GetString(SI_FURYSGUILDTOOLSET_SET_TO_RANK), case.rankSetTo)
    elseif case.status == "demoted" and case.autoDemoted then
        state = string.format(GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED_TO_RANK), case.rankSetTo or "?")
        if case.mailSending then state = state .. GetString(SI_FURYSGUILDTOOLSET_SENDING_MAIL)
        elseif case.mailPending then state = state .. GetString(SI_FURYSGUILDTOOLSET_MAIL_NOT_SENT)
        elseif case.mailSentAt then state = state .. GetString(SI_FURYSGUILDTOOLSET_MAIL_SENT_2) end
    else
        state = STATUS_LABEL[case.status] or case.status
    end
    if not stillMember then state = state .. GetString(SI_FURYSGUILDTOOLSET_LEFT_4) end
    -- 1.26.5 (Albert): the tab title counts "new" alerts (still open), so mark which ones they are.
    -- New = open and not looked at yet. Leaving the tab (or closing the window) marks them seen.
    local row = {
        cells = { self:IsNew(case) and (GetString(SI_FURYSGUILDTOOLSET_NEW)) or "", SEVERITY_LABEL[case.severity], case.name, case.guildName,
            took, stacks, back, partly, U.FormatAgo(case.lastTs), state },
        sortKeys = { [2] = case.severity, [9] = -(case.lastTs or 0) },
    }

    local lines = {
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_IN_3), case.name, case.guildName),
        string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_WHEN_FLAGGED_RANK), case.rankName or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_FROM_TO), U.ShownDate(case.firstTs), U.ShownDate(case.lastTs)),
    }
    if case.kind == "items" then
        local items = {}
        for link, count in pairs(case.items) do items[#items + 1] = { link = link, count = count } end
        table.sort(items, function(a, b) return a.count > b.count end)
        for i = 1, math.min(12, #items) do
            lines[#lines + 1] = string.format("%dx %s", items[i].count, ItemName(items[i].link))
        end
        if #items > 12 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_KINDS), #items - 12) end
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_COUNTED_TOWARD_YOUR_LIMITS), FormatAmount(case.kind, case.total, case.unit))
        if returns.whole + returns.partial > 0 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_WHOLE_NOT_COUNTED_PARTLY), returns.whole, returns.partial)
            for i = 1, math.min(10, #returns.lines) do lines[#lines + 1] = returns.lines[i] end
            if #returns.lines > 10 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_2), #returns.lines - 10) end
        end
    end

    row.tooltip = table.concat(lines, "\n")
    return GT.Report.AddMenu(row, self:CaseItems(case))
end

function BankWatch:KickCase(case, alsoBlacklist)
    A.Kick(case.guildId, case.name, alsoBlacklist, self:BlacklistNote(case), function() self:CloseCase(case, "kicked") end)
end

function BankWatch:BlacklistCase(case)
    A.ConfirmBlacklist(case.guildId, case.name, self:BlacklistNote(case), function() self:CloseCase(case, "blacklisted") end)
end

-- Everything you can do about a bank alert, for its right-click menu (Whisper first).
-- Nothing that changes the guild runs without its confirm window, and nothing is sent
-- until you press Enter or Send.
function BankWatch:CaseItems(case)
    local g = self:G(case.guildId)
    local stillMember = U.IsPlayerInGuild(case.guildId) and U.IsMember(case.guildId, case.name)
    local handled = case.status == "kicked" or case.status == "blacklisted"
    local items = GT.Report.ContactItems(case.name, { noRemove = true, guildId = case.guildId })
    local function Add(item) items[#items + 1] = item end
    if stillMember and not handled then
        if case.mailPending then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_SEND_THE_DEMOTION_MAIL), fn = function()
                case.mailPending = nil
                self:MailDemotion(case)
                GT.Report:RefreshIfShown()
            end })
        end
        -- Both ways to warn; the one picked under "Warn by" in settings comes first.
        for _, method in ipairs(g.warnMethod == "mail" and { "mail", "whisper" } or { "whisper", "mail" }) do
            Add({ label = GetString(method == "mail" and SI_FURYSGUILDTOOLSET_WARN_BY_MAIL or SI_FURYSGUILDTOOLSET_WARN_BY_WHISPER), fn = function() self:WarnCase(case, method) end })
        end
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_DEMOTE_ASKS_FIRST), fn = function()
            A.Demote(case.guildId, case.name, g.demoteToRank, function()
                self:CloseCase(case, "demoted")
                self:MailDemotion(case)
            end, DEMOTE_MAIL_NOTE)
        end })
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_SET_RANK), submenu = function()
            return A.RankEntries(case.guildId, case.name, function(rankName, lowered)
                case.rankSetTo = rankName
                self:CloseCase(case, "rankset")
                if lowered then self:MailDemotion(case) end
            end, DEMOTE_MAIL_NOTE)
        end })
        Add({ label = GetString(case.notedAt and SI_FURYSGUILDTOOLSET_ADD_TO_GUILD_NOTE_AGAIN_ASKS_FIRST or SI_FURYSGUILDTOOLSET_ADD_TO_GUILD_NOTE_ASKS_FIRST), fn = function()
            A.AppendNote(case.guildId, case.name, self:GetNoteLine(case), function()
                case.notedAt = GetTimeStamp()
                GT.Report:RefreshIfShown()
            end)
        end })
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_ASKS_FIRST), fn = function() self:KickCase(case, false) end })
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST), fn = function() self:KickCase(case, true) end })
    elseif not handled then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST), tip = GetString(SI_FURYSGUILDTOOLSET_THEY_ARE_NOT_IN_THE_GUILD), fn = function() self:BlacklistCase(case) end })
    end
    if self:IsNew(case) then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_MARK_SEEN), fn = function() case.seen = true; GT.Report:RefreshIfShown() end })
    end
    if case.status == "open" then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_DISMISS_ALERT), fn = function() self:CloseCase(case, "dismissed") end })
    else
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_LIST), fn = function()
            for i, c in ipairs(self.sv.cases) do
                if c == case then table.remove(self.sv.cases, i) break end
            end
            GT.Report:RefreshIfShown()
        end })
    end
    return items
end

-- "stacks per day: warn 6, demote 15, kick off" for one guild.
function BankWatch:DescribeLimits(guildId)
    local g = self:G(guildId)
    local function At(n) return n > 0 and tostring(n) or GetString(SI_FURYSGUILDTOOLSET_OFF_2) end
    return string.format(GetString(g.countMode == "withdrawals" and SI_FURYSGUILDTOOLSET_STACKS_PERIOD_WARN_DEMOTE_KICK or SI_FURYSGUILDTOOLSET_ITEMS_PERIOD_WARN_DEMOTE_KICK),
        self:PeriodLabel(guildId), At(g.warnAt), At(g.demoteAt), At(g.kickAt))
end

function BankWatch:GetVisibleCases()
    local list = {}
    for _, case in ipairs(self.sv.cases) do
        -- 1.26.7 (Albert): alerts that cleared themselves (everything put back whole, e.g. a restack)
        -- aren't shown; they come back if the member takes more and goes over a limit again.
        if case.status ~= "dismissed" and case.status ~= "returned" and GT:IsAlertGuild(case.guildId) then list[#list + 1] = case end
    end
    -- Newest first, and a row keeps its place when you warn/demote it
    -- (it used to jump to the bottom, which looked like it disappeared).
    table.sort(list, function(a, b)
        if a.lastTs ~= b.lastTs then return a.lastTs > b.lastTs end
        return (a.firstTs or 0) > (b.firstTs or 0)
    end)
    return list
end

-- An open alert you haven't looked at yet (1.26.6, Albert: seeing it is enough, no need to dismiss).
function BankWatch:IsNew(case)
    return case.status == "open" and not case.seen
end

function BankWatch:CountNew()
    local n = 0
    for _, case in ipairs(self.sv.cases) do
        if self:IsNew(case) and GT:IsAlertGuild(case.guildId) then n = n + 1 end
    end
    return n
end

-- Called when you leave the Bank tab or close the window: what you saw is no longer new.
function BankWatch:MarkShownSeen()
    for _, case in ipairs(self:GetVisibleCases()) do case.seen = true end
end

function BankWatch:CountOpen()
    local n = 0
    for _, case in ipairs(self.sv.cases) do
        if case.status == "open" and GT:IsAlertGuild(case.guildId) then n = n + 1 end
    end
    return n
end

-- 1.34.61: the columns, the same look as the Members tab (click a heading to sort).
function BankWatch:TabColumns()
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_NEW_2), width = 44, tip = GetString(SI_FURYSGUILDTOOLSET_NEW_YOU_HAVEN_T_SEEN_THIS) },
        { title = GetString(SI_FURYSGUILDTOOLSET_ALERT_LEVEL), width = 90, tip = GetString(SI_FURYSGUILDTOOLSET_WHICH_OF_YOUR_LIMITS_THEY_WENT) },
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 160 },
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 140 },
        { title = GetString(SI_FURYSGUILDTOOLSET_TOOK_2), width = 100, tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN_OR_HOW_MANY_ITEMS) },
        { title = GetString(SI_FURYSGUILDTOOLSET_STACKS_2), width = 64, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_STACKS_WERE_TAKEN) },
        { title = GetString(SI_FURYSGUILDTOOLSET_BACK), width = 56, tip = GetString(SI_FURYSGUILDTOOLSET_STACKS_PUT_BACK_WHOLE_THEY_DON) },
        { title = GetString(SI_FURYSGUILDTOOLSET_PARTLY), width = 60, tip = GetString(SI_FURYSGUILDTOOLSET_STACKS_PUT_BACK_PARTLY_USED_THEY) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST), width = 96, tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_AGO_THEY_LAST_TOOK) },
    }
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_STATE), width = math.max(120, 1140 - used), tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_HAS_BEEN_DONE_ABOUT_IT) }
    return columns
end

function BankWatch:TabRows()
    local rows = {}
    for _, case in ipairs(self:GetVisibleCases()) do rows[#rows + 1] = self:GetCaseRow(case) end
    return rows
end

function BankWatch:TabExportLines()
    local lines = { "Severity\tStatus\tGuild\tMember\tRank when flagged\tType\tAmount counted\tStacks taken\tItems taken\tPut back whole\tPut back partly\tFirst\tLast\tItems" }
    local names = { [SEVERITY_WARN] = "Warn", [SEVERITY_DEMOTE] = "Demote", [SEVERITY_KICK] = "Kick" }
    for _, case in ipairs(self:GetVisibleCases()) do
        local returns = self:GetCaseReturns(case)
        local items = {}
        for link, count in pairs(case.items or {}) do items[#items + 1] = count .. "x " .. ItemName(link) end
        lines[#lines + 1] = table.concat({ names[case.severity] or "", case.status, case.guildName, case.name,
            case.rankName or "", case.kind, case.total, returns.stacks or "", returns.items, returns.whole, returns.partial,
            U.FormatDate(case.firstTs), U.FormatDate(case.lastTs), (table.concat(items, ", "):gsub("[\t\n]", " ")) }, "\t")
    end
    return lines
end

-- 2026.12.11.03: "Today 23 stacks taken, 6 put back" from the ledger (members your limits watch;
-- ranks and names you ignore are not counted). nil while bank alerts are off.
function BankWatch:TodayText(guildId)
    if not self.sv.enabled then return nil end
    local from, taken, back = DayStart(GetTimeStamp()), 0, 0
    for _, entries in pairs(self.sv.ledger[guildId] or {}) do
        for _, entry in ipairs(entries) do
            if entry.kind == "items" and entry.ts >= from then
                taken = taken + 1
                if (entry.ret or 0) >= (entry.qty or 1) then back = back + 1 end
            end
        end
    end
    return string.format(GetString(taken == 1 and SI_FURYSGUILDTOOLSET_TODAY_1_STACK_TAKEN_PUT_BACK or SI_FURYSGUILDTOOLSET_TODAY_N_STACKS_TAKEN_PUT_BACK), taken, back)
end

-- 2026.12.11.03 (Albert): one line per ticked guild: space, today's withdrawals, last restack.
-- Each part only while its feature is on. Also the Command Center's "Guild banks" tile.
function BankWatch:GuildLines()
    local lines = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            local bits = { GT:GetModule("capacity"):SpaceText(guildId), self:TodayText(guildId), GT:GetModule("restack"):LastText(guildId) }
            local line = {}
            for i = 1, 3 do if bits[i] then line[#line + 1] = bits[i] end end
            if #line > 0 then lines[#lines + 1] = U.GuildName(guildId) .. ": " .. table.concat(line, ".  ") .. "." end
        end
    end
    return lines
end

function BankWatch:TabSummary()
    local parts = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then parts[#parts + 1] = U.GuildName(guildId) .. ": " .. self:DescribeLimits(guildId) end
    end
    if #parts == 0 then return "" end   -- the tab says so itself (GT:FeatureOffText)
    local lines = self:GuildLines()
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_LIMITS_STACKS_PUT_BACK_WHOLE_DON_T), table.concat(parts, ".  "))
    return table.concat(lines, "\n")
end

function BankWatch:RegisterTab()
    GT.Report:RegisterTab({
        id = "bank",
            GetOffText = function() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS), true) end,
        tip = GetString(SI_FURYSGUILDTOOLSET_EACH_GUILD_BANK_HOW_FULL_IT),
        title = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_BANK_NEW), self:CountNew()) end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_TOOK_MORE_FROM),
            GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_AN_ALERT_TO_WARN),
            GetString(SI_FURYSGUILDTOOLSET_STACKS_A_MEMBER_PUTS_BACK_WHOLE),
            GetString(SI_FURYSGUILDTOOLSET_THE_TOP_LINES_SHOW_EACH_GUILD),
        },
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_ONE_IS_OVER_YOUR_LIMITS),
        searchable = "rows",   -- 2026.12.11.08: search box on every list tab
        OnLeave = function() self:MarkShownSeen() end,
        GetSummary = function() return self:TabSummary() end,
        columns = function() return self:TabColumns() end,
        GetRows = function() return self:TabRows() end,
        GetExportLines = function() return self:TabExportLines() end,
        footer = {
            { label = GetString(SI_FURYSGUILDTOOLSET_RESCAN_WITH_SETTINGS), tip = GetString(SI_FURYSGUILDTOOLSET_CHECKS_THE_BANK_HISTORY_AGAIN_WITH), fn = function() GT:Rescan() end },
            { label = GetString(SI_FURYSGUILDTOOLSET_MARK_ALL_SEEN), tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_THE_NEW_TAG_OFF_EVERY), fn = function()
                self:MarkShownSeen()
                -- 2026.12.23.02 (Albert): the button also takes the open alerts off Fury's Command
                -- Center ("waiting for a warn or demote") until one gets worse. Leaving the tab does not.
                for _, case in ipairs(self:GetVisibleCases()) do
                    if case.status == "open" then case.quiet = true end
                end
                if GT.BankTileChanged then GT.BankTileChanged() end
                GT.Report:RefreshIfShown()
            end },
            { label = GetString(SI_FURYSGUILDTOOLSET_DISMISS_ALL_OPEN), tip = GetString(SI_FURYSGUILDTOOLSET_HIDES_EVERY_ALERT_YOU_HAVEN_T), fn = function()
                A.Confirm(GetString(SI_FURYSGUILDTOOLSET_DISMISS_ALERTS), GetString(SI_FURYSGUILDTOOLSET_DISMISS_EVERY_BANK_ALERT_YOU_HAVEN), function()
                    for _, case in ipairs(self.sv.cases) do
                        if case.status == "open" then self:CloseCase(case, "dismissed") end
                    end
                end)
            end },
            { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_HANDLED), tip = GetString(SI_FURYSGUILDTOOLSET_DELETES_ALERTS_THAT_ARE_NO_LONGER), fn = function()
                for i = #self.sv.cases, 1, -1 do
                    if self.sv.cases[i].status ~= "open" then table.remove(self.sv.cases, i) end
                end
                GT.Report:RefreshIfShown()
            end },
        },
    })
end

-- Settings ------------------------------------------------------------------

-- Settings for all guilds.
function BankWatch:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    local controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ENABLE_BANK_ALERTS), getFunc = LibFury.SvGet(sv, "enabled"),
          setFunc = LibFury.SvSet(sv, "enabled"), default = defaults.enabled, requiresReload = true },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_LIMITS_WHO_TO_IGNORE_MAIL_TEXTS) },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_3)),
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTE_AT_MOST_PER_SESSION), min = 1, max = 20, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_A_SAFETY_CAP_FOR_AUTO_DEMOTE),
          getFunc = LibFury.SvGet(sv, "autoDemoteMaxPerSession"), setFunc = LibFury.SvSet(sv, "autoDemoteMaxPerSession"),
          default = defaults.autoDemoteMaxPerSession },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_AT_LOGIN_WHEN),
          getFunc = LibFury.SvGet(sv, "openWindowOnLogin"), setFunc = LibFury.SvSet(sv, "openWindowOnLogin"),
          default = defaults.openWindowOnLogin },
    }
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS), state = function() return sv.enabled end, controls = controls }
end

-- One guild's bank alert settings, inside that guild's Rules submenu.
function BankWatch:BuildGuildSettings(controls, guildId)
    local defaults = self.defaults
    local g = self:G(guildId)
    local rankChoices, rankValues = { GetString(SI_FURYSGUILDTOOLSET_ONE_RANK_DOWN) }, { 0 }
    for rankIndex = 1, GetNumGuildRanks(guildId) do
        rankChoices[#rankChoices + 1] = string.format("%d %s", rankIndex, GetFinalGuildRankName(guildId, rankIndex))
        rankValues[#rankValues + 1] = rankIndex
    end
    local list = {
        { type = "header", name = "Bank limits" },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_COUNT_BY),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_TAKING_A_STACK_OF_200),
          choices = { GetString(SI_FURYSGUILDTOOLSET_ITEM_QUANTITY), GetString(SI_FURYSGUILDTOOLSET_STACKS_EACH_WITHDRAWAL_1) }, choicesValues = { "quantity", "withdrawals" },
          getFunc = function() return g.countMode end, setFunc = function(v) g.countMode = v end, default = defaults.countMode },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_COUNT_PER),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_CALENDAR_DAY_EVERYTHING_TAKEN_FROM_MIDNIGHT),
          choices = { GetString(SI_FURYSGUILDTOOLSET_CALENDAR_DAY), GetString(SI_FURYSGUILDTOOLSET_ROLLING_WINDOW_HOURS) }, choicesValues = { "day", "rolling" },
          getFunc = function() return g.windowMode end, setFunc = function(v) g.windowMode = v end, default = defaults.windowMode },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ROLLING_WINDOW_HOURS), min = 1, max = 168, step = 1,
          getFunc = function() return g.windowHours end, setFunc = function(v) g.windowHours = v end, default = defaults.windowHours,
          disabled = function() return g.windowMode == "day" end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ITEMS_WARN_AT_0_NEVER), tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY), min = 0, max = 1000, step = 1,
          getFunc = function() return g.warnAt end, setFunc = function(v) g.warnAt = v end, default = defaults.warnAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ITEMS_DEMOTE_AT_0_NEVER), tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY_2), min = 0, max = 2000, step = 1,
          getFunc = function() return g.demoteAt end, setFunc = function(v) g.demoteAt = v end, default = defaults.demoteAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ITEMS_KICK_AT_0_NEVER), tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY_3), min = 0, max = 5000, step = 1,
          getFunc = function() return g.kickAt end, setFunc = function(v) g.kickAt = v end, default = defaults.kickAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_GOLD_WARN_AT_0_NEVER), min = 0, max = 1000000, step = 1000, clampInput = false,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_A_MEMBER_TAKES_FROM_THE),
          getFunc = function() return g.goldWarnAt end, setFunc = function(v) g.goldWarnAt = v end, default = defaults.goldWarnAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEMOTE_AT_0_NEVER), min = 0, max = 5000000, step = 1000, clampInput = false,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN_FROM_THE_GUILD_BANK),
          getFunc = function() return g.goldDemoteAt end, setFunc = function(v) g.goldDemoteAt = v end, default = defaults.goldDemoteAt },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_GOLD_KICK_AT_0_NEVER), min = 0, max = 10000000, step = 1000, clampInput = false,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN_FROM_THE_GUILD_BANK_2),
          getFunc = function() return g.goldKickAt end, setFunc = function(v) g.goldKickAt = v end, default = defaults.goldKickAt },
        { type = "header", name = "Bank: who to ignore" },
        { type = "description", title = GetString(SI_FURYSGUILDTOOLSET_IGNORE_THESE_RANKS), text = "" },
    }
    -- One checkbox per rank of this guild, top rank first (2026.12.20.05).
    for rankIndex = 1, GetNumGuildRanks(guildId) do
        local rankId = GetGuildRankId(guildId, rankIndex)
        list[#list + 1] = { type = "checkbox", name = string.format("%d %s", rankIndex, GetFinalGuildRankName(guildId, rankIndex)),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_NEVER_FLAG_THIS_RANK),
          getFunc = function() return g.ignoreRanks and g.ignoreRanks[rankId] or false end,
          setFunc = function(v)
              g.ignoreRanks = g.ignoreRanks or {}
              g.ignoreRanks[rankId] = v or nil
          end,
          default = rankIndex <= defaults.excludeTopRanks }
    end
    local rest = {
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_IGNORE_THESE_NAMES), tooltip = GetString(SI_FURYSGUILDTOOLSET_COMMA_OR_LINE_SEPARATED_FOR_EXAMPLE),
          isMultiline = true, getFunc = function() return g.excludeNames end, setFunc = function(v) g.excludeNames = v end },
        { type = "header", name = "Bank: actions and mail" },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_WARN_BY_2), tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_RIGHT_CLICK_MENU_ON_A), choices = { GetString(SI_FURYSGUILDTOOLSET_WHISPER_YOU_PRESS_ENTER), GetString(SI_FURYSGUILDTOOLSET_MAIL_YOU_PRESS_SEND) },
          choicesValues = { "whisper", "mail" }, getFunc = function() return g.warnMethod end,
          setFunc = function(v) g.warnMethod = v end, default = defaults.warnMethod },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WARNING_TEXT), isMultiline = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_NAME_AMOUNT_GUILD_HOURS_OF_THE),
          getFunc = function() return g.warnText end, setFunc = function(v) g.warnText = v end, default = defaults.warnText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_DEMOTION_MAIL_2), isMultiline = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_AFTER_YOU_CONFIRM_DEMOTE_OR),
          getFunc = function() return g.demoteText end, setFunc = function(v) g.demoteText = v end, default = defaults.demoteText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BANK_RULES_FOR), isMultiline = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_LEAVE_EMPTY_TO_USE_YOUR_CRIER),
          getFunc = function() return g.rulesText end, setFunc = function(v) g.rulesText = v end, default = defaults.rulesText },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_DEMOTE_TO), choices = rankChoices, choicesValues = rankValues,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_RANK_DEMOTE_AND_AUTO_DEMOTE),
          getFunc = function() return g.demoteToRank end, setFunc = function(v) g.demoteToRank = v end, default = defaults.demoteToRank },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTE_AT_THE_DEMOTE_THRESHOLD),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_DEMOTES_AUTOMATICALLY_NO_DIALOG_WHEN_SOMEONE),
          getFunc = function() return g.autoDemote end,
          setFunc = function(v) g.autoDemote = v; if v then g.autoDemoteSince = GetTimeStamp() end end, default = defaults.autoDemote },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_SEND_THE_DEMOTION_MAIL_AUTOMATICALLY),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_AFTER_AN_AUTO_DEMOTE_THE_DEMOTION),
          getFunc = function() return g.autoDemoteMail end, setFunc = function(v) g.autoDemoteMail = v end,
          default = defaults.autoDemoteMail, disabled = function() return not g.autoDemote end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_NOTE_THE_REASON_IN_THEIR_GUILD),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_AFTER_AN_AUTO_DEMOTE_ADDS_ONE),
          getFunc = function() return g.autoDemoteNote end, setFunc = function(v) g.autoDemoteNote = v end,
          default = defaults.autoDemoteNote, disabled = function() return not g.autoDemote end },
    }
    for _, control in ipairs(list) do controls[#controls + 1] = control end
    for _, control in ipairs(rest) do controls[#controls + 1] = control end
end
