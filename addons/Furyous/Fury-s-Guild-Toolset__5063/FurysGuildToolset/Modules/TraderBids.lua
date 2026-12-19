-- Trader bidding (2026.12.17.11): your own list of traders to bid on, next to the bids the game
-- says are in, the guild's own bid history, and travel to any trader.
--
-- You pick the traders and the amounts. The addon never suggests a trader, an amount or an
-- order: it only shows what the game and your guild's own history say, and checks the plain
-- mechanics (a planned bid that isn't in yet, an amount that differs from your plan, two bids
-- at the same amount, a bid that isn't on your list, a bank that can't cover them).
--
-- The Trader tab shows it (views Bids and Bid history, Modules/TraderWeek.lua). Your lists sit
-- with the trader week totals, once for all your accounts on this megaserver.

local GT = FurysGuildToolset
local U = GT.Util

local TB = GT:RegisterModule("traderBids", {})
GT.TraderBids = TB

local WEEK = 7 * 86400
local EVENTS = "FurysGuildToolset_TraderBids"
local ASK_SECONDS = 60              -- the game's weekly bids list is asked for at most once a minute per guild
local REMIND_TICK_MS = 5 * 60 * 1000
local REMIND_HOURS = 24

TB.defaults = {
    sayAtTrader = false,   -- every feature starts turned off on a new install
    fillBid = false,
    remind = false,
}

local function TW() return GT.modules.trader end

-- Names -----------------------------------------------------------------------------------
-- The game names a trader "Zulgozu in Daggerfall" in guild history and in the weekly bids list,
-- and plain "Zulgozu" when you talk to it. The name alone is the key.
function TB.Name(text)
    if not text or text == "" then return nil end
    local name = zo_strformat("<<1>>", text)
    name = name:match("^(.-) in ") or name:match("^(.-) near ") or name
    name = zo_strtrim(name)
    if name == "" then return nil end
    return name
end

function TB.Key(text)
    local name = TB.Name(text)
    return name and zo_strlower(name) or nil
end

local byKey

local function Index()
    if byKey then return byKey end
    byKey = {}
    for _, t in ipairs(GT.TRADER_LIST) do
        byKey[zo_strlower(t[1])] = { name = t[1], zone = t[2], spot = t[3] }
    end
    return byKey
end

-- Saved per trader, for all your accounts: learned places (traders not in Data/Traders.lua) and
-- wayshrine distances. spots[key] = { n = name, z = zone, s = spot, m = meters }
local function Spots()
    local data = TW().data
    data.spots = data.spots or {}
    return data.spots
end

-- { name, zone, spot, meters } for a trader, or nil when the addon doesn't know where it stands.
function TB:Info(text)
    local key = TB.Key(text)
    if not key then return nil end
    local known = Index()[key]
    local saved = Spots()[key]
    if not known and not (saved and saved.z) then return nil end
    return { name = known and known.name or saved.n, zone = known and known.zone or saved.z,
             spot = known and known.spot or saved.s, meters = saved and saved.m }
end

-- "Zone (Spot)" for a trader, or "" when unknown.
function TB:Place(text)
    local info = self:Info(text)
    if not info then return "" end
    return info.zone
end

-- Every trader the addon knows, by zone: { [zone] = { info, ... } }, zones and traders A to Z.
function TB:ByZone()
    local zones, names = {}, {}
    local function Add(key)
        local info = self:Info(key)
        if info then
            zones[info.zone] = zones[info.zone] or {}
            table.insert(zones[info.zone], info)
        end
    end
    for key in pairs(Index()) do Add(key) end
    for key, s in pairs(Spots()) do
        if s.z and not Index()[key] then Add(key) end
    end
    for zone, list in pairs(zones) do
        names[#names + 1] = zone
        table.sort(list, function(a, b) return a.name < b.name end)
    end
    table.sort(names)
    return zones, names
end

-- Your lists --------------------------------------------------------------------------------
-- plans[guildId] = { { n = trader name, a = planned amount or 0 }, ... } in your order.

local function Plans()
    local data = TW().data
    data.plans = data.plans or {}
    return data.plans
end

function TB:Plan(guildId)
    local plans = Plans()
    plans[guildId] = plans[guildId] or {}
    return plans[guildId]
end

function TB:PlanIndex(guildId, text)
    local key = TB.Key(text)
    local plan = Plans()[guildId]
    if not (key and plan) then return nil end
    for i = 1, #plan do
        if zo_strlower(plan[i].n) == key then return i end
    end
    return nil
end

local function Changed()
    GT.Report:RefreshIfShown()
end

function TB:AddToPlan(guildId, text, amount)
    local name = TB.Name(text)
    if not name then return end
    if self:PlanIndex(guildId, name) then
        U.Print("%s is already on your %s list.", name, U.GuildName(guildId))
        return
    end
    local plan = self:Plan(guildId)
    plan[#plan + 1] = { n = name, a = amount or 0 }
    if amount and amount > 0 then
        U.Print("Added %s to your %s list as #%d at %s, the bid that is in.", name, U.GuildName(guildId), #plan, U.FormatGold(amount))
    else
        U.Print("Added %s to your %s list as #%d. Right-click it to type your amount.", name, U.GuildName(guildId), #plan)
    end
    Changed()
end

function TB:RemoveFromPlan(guildId, text)
    local i = self:PlanIndex(guildId, text)
    if not i then return end
    table.remove(self:Plan(guildId), i)
    Changed()
end

function TB:MovePlan(guildId, text, delta)
    local plan, i = self:Plan(guildId), self:PlanIndex(guildId, text)
    if not i then return end
    local j = i + delta
    if j < 1 or j > #plan then return end
    plan[i], plan[j] = plan[j], plan[i]
    Changed()
end

-- A small box for a gold amount (the game's own dialog, numbers only).
local AMOUNT_DIALOG = "FURYSGUILDTOOLSET_TRADER_AMOUNT"
local amountDialog = false

local function AmountEntered(dialog)
    local n = tonumber(ZO_Dialogs_GetEditBoxText(dialog))
    if n then dialog.data.onAmount(math.floor(n)) end
end

function TB:AskAmount(guildId, text)
    local i = self:PlanIndex(guildId, text)
    if not i then return end
    if not amountDialog then
        amountDialog = true
        ZO_Dialogs_RegisterCustomDialog(AMOUNT_DIALOG, {
            title = { text = "<<1>>" },
            mainText = { text = "<<1>>" },
            editBox = { defaultText = "Type an amount", maxInputCharacters = 10, textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT },
            buttons = {
                { text = SI_DIALOG_CONFIRM, requiresTextInput = true, callback = AmountEntered },
                { text = SI_DIALOG_CANCEL },
            },
        })
    end
    local entry = self:Plan(guildId)[i]
    ZO_Dialogs_ShowDialog(AMOUNT_DIALOG, { onAmount = function(n)
        entry.a = n
        Changed()
    end }, {
        titleParams = { "Planned amount" },
        mainTextParams = { string.format("Your planned bid on %s for %s (now %s). Only you see it; nothing is bid until you press Bid at the trader.",
            entry.n, U.GuildName(guildId), entry.a > 0 and U.FormatGold(entry.a) or "none") },
    })
end

-- The game's weekly bids list ------------------------------------------------------------------

TB.bids = {}      -- [guildId] = { list = { { name, key, a, who, at } }, at = when asked }
TB.asked = {}     -- [guildId] = when last asked
TB.waiting = {}   -- [guildId] = { callbacks } while an answer is out

function TB:Deadline()
    return TW():CurrentWeekStart() + WEEK
end

function TB.CanBid(guildId)
    return U.HasPermission(guildId, GUILD_PERMISSION_GUILD_KIOSK_BID)
end

local function ReadBids(guildId)
    local list = {}
    local now, cycleStart = GetTimeStamp(), TW():CurrentWeekStart()
    for i = 1, GetNumGuildKioskActiveBids(guildId) do
        local since, amount, kiosk, bidder = GetGuildKioskActiveBidInfo(guildId, i)
        local at = now - (since or 0)
        -- Only bids placed since the traders last changed: a list left from last week is not this week's.
        if at >= cycleStart then
            list[#list + 1] = { name = TB.Name(kiosk) or "?", key = TB.Key(kiosk) or "?", a = amount,
                                who = ZO_FormatUserFacingDisplayName(bidder), at = at }
        end
    end
    TB.bids[guildId] = { list = list, at = now, deadline = TB:Deadline() }
    -- 2026.12.17.13 (Albert): an empty list starts with the bids already in this week, highest
    -- first, each planned at the amount that is in. From then on the list is yours to change.
    local plan = TB:Plan(guildId)
    if #plan == 0 and #list > 0 then
        local sorted = {}
        for _, b in ipairs(list) do sorted[#sorted + 1] = b end
        table.sort(sorted, function(a, b) return a.a > b.a end)
        for _, b in ipairs(sorted) do plan[#plan + 1] = { n = b.name, a = b.a } end
        U.Print("Your %s list was empty, so it now holds the %d %s already in this week, highest first.", U.GuildName(guildId), #sorted, #sorted == 1 and "bid" or "bids")
    end
end

local function Answered(guildId)
    local waiting = TB.waiting[guildId]
    TB.waiting[guildId] = nil
    ReadBids(guildId)
    for _, fn in ipairs(waiting or {}) do fn() end
    Changed()
end

-- Asks the game for a guild's weekly bids (at most once a minute; force = now). onDone runs
-- once the answer is in (or right away when the last answer is fresh enough).
function TB:AskBids(guildId, onDone, force)
    if not self.CanBid(guildId) then
        if onDone then onDone() end
        return
    end
    local now = GetTimeStamp()
    if self.waiting[guildId] then
        if onDone then table.insert(self.waiting[guildId], onDone) end
        return
    end
    if not force and self.asked[guildId] and now - self.asked[guildId] < ASK_SECONDS and self.bids[guildId] then
        if onDone then onDone() end
        return
    end
    self.asked[guildId] = now
    if not self.bidEvent then
        self.bidEvent = true
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_KIOSK_ACTIVE_BIDS_RESPONSE, function(_, id)
            if TB.waiting[id] then Answered(id) end
        end)
    end
    local result = RequestGuildKioskActiveBids(guildId)
    if result == SOCIAL_RESULT_NO_ERROR then
        self.waiting[guildId] = { onDone }
        zo_callLater(function() if TB.waiting[guildId] then Answered(guildId) end end, 10000)
    else
        -- Asked again too soon: the game still has the last answer.
        ReadBids(guildId)
        if onDone then onDone() end
    end
end

-- This week's bids, or nil while none has been read this week.
function TB:GetBids(guildId)
    local b = self.bids[guildId]
    if b and b.deadline == self:Deadline() then return b.list end
    return nil
end

function TB:IsAsking(guildId)
    return self.waiting[guildId] ~= nil
end

-- Your list next to the game's bids -----------------------------------------------------------
-- Rows: { name, key, rank (nil = not on your list), planned, placed, who, at, note, warn }.
-- Returns rows and totals { planned, placedPlanned, inHold, missing, notes }.
function TB:Compare(guildId)
    local plan = self:Plan(guildId)
    local bids = self:GetBids(guildId) or {}
    local byBid = {}
    for _, b in ipairs(bids) do byBid[b.key] = b end
    local rows, onPlan = {}, {}
    local totals = { planned = 0, placedPlanned = 0, inHold = 0, missing = 0, warn = 0 }
    -- planned amounts used twice
    local amounts = {}
    for i = 1, #plan do
        local a = plan[i].a
        if a > 0 then amounts[a] = amounts[a] or {} table.insert(amounts[a], i) end
    end
    for i = 1, #plan do
        local p = plan[i]
        local key = zo_strlower(p.n)
        onPlan[key] = true
        local b = byBid[key]
        local row = { name = p.n, key = key, rank = i, planned = p.a, placed = b and b.a, who = b and b.who, at = b and b.at }
        totals.planned = totals.planned + 1
        if b then
            totals.placedPlanned = totals.placedPlanned + 1
            if p.a == 0 then
                row.note, row.state = "in, no planned amount", "warn"
            elseif b.a == p.a then
                row.note, row.state = "as planned", "ok"
            elseif b.a < p.a then
                row.note, row.state = string.format("%s under plan", ZO_CommaDelimitNumber(p.a - b.a)), "warn"
            else
                row.note, row.state = string.format("%s over plan", ZO_CommaDelimitNumber(b.a - p.a)), "warn"
            end
        else
            totals.missing = totals.missing + 1
            row.note, row.state = p.a > 0 and "not in yet" or "not in yet, no planned amount", "wait"
        end
        -- Two planned bids at the same amount: the game decides which one it opens first.
        local same = p.a > 0 and amounts[p.a]
        if same and #same > 1 then
            for _, j in ipairs(same) do
                if j ~= i then
                    row.note = row.note .. string.format("; same amount as #%d", j)
                    row.state = "warn"
                    break
                end
            end
        end
        rows[#rows + 1] = row
    end
    for _, b in ipairs(bids) do
        totals.inHold = totals.inHold + b.a
        if not onPlan[b.key] then
            rows[#rows + 1] = { name = b.name, key = b.key, placed = b.a, who = b.who, at = b.at, planned = 0,
                                note = "not on your list", state = "warn" }
        end
    end
    -- Two bids in at the same amount (placed, not just planned)
    local placedAt = {}
    for _, row in ipairs(rows) do
        if row.placed then
            local other = placedAt[row.placed]
            if other and not row.note:find("same amount", 1, true) then
                row.note = row.note .. "; same bid as " .. other.name
                row.state = "warn"
            end
            placedAt[row.placed] = placedAt[row.placed] or row
        end
    end
    for _, row in ipairs(rows) do
        if row.state == "warn" then totals.warn = totals.warn + 1 end
    end
    return rows, totals
end

-- The line above the Bids list for one guild.
function TB:StatusText(guildId)
    local deadline = self:Deadline()
    local parts = { string.format("%s: bidding closes %s (in %s).", U.GuildName(guildId), os.date("%a %b %d %H:%M", deadline),
        U.FormatDuration(deadline - GetTimeStamp())) }
    if not self.CanBid(guildId) then
        parts[#parts + 1] = "Your rank there can't see or place trader bids."
        return table.concat(parts, " ")
    end
    if self:IsAsking(guildId) then
        parts[#parts + 1] = "|cFFC857Asking the game for this week's bids...|r"
        return table.concat(parts, " ")
    end
    local _, totals = self:Compare(guildId)
    if totals.planned > 0 then
        parts[#parts + 1] = string.format("%d of %d planned %s in.", totals.placedPlanned, totals.planned, totals.planned == 1 and "bid is" or "bids are")
    end
    local gold = TW().sv.bankGold[guildId]
    parts[#parts + 1] = string.format("Bids in hold %s%s.", U.FormatGold(totals.inHold),
        gold and string.format("; the bank had %s when you last opened it (%s)", U.FormatGold(gold.amount), U.FormatAgo(gold.ts)) or "")
    -- Every bid is held from the bank until the traders change, so the rest of your list has to fit too.
    if gold then
        local still = 0
        for _, row in ipairs((self:Compare(guildId))) do
            if row.rank and row.planned > (row.placed or 0) then still = still + row.planned - (row.placed or 0) end
        end
        if still > gold.amount then
            parts[#parts + 1] = string.format("|cFFC857Your planned bids still to place need %s, more than the bank had.|r", U.FormatGold(still))
        end
    end
    return table.concat(parts, " ")
end

-- Says in chat how a guild's bids stand against your list.
function TB:CheckNow(guildId)
    if not self.CanBid(guildId) then
        U.Print("Your rank in %s can't see or place trader bids.", U.GuildName(guildId))
        return
    end
    self:AskBids(guildId, function()
        local rows, totals = self:Compare(guildId)
        if totals.planned == 0 and #rows == 0 then
            U.Print("%s: no bids in this week, and your list is empty.", U.GuildName(guildId))
            return
        end
        U.Print("%s: %d of %d planned bids are in. Bids in hold %s. Bidding closes in %s.", U.GuildName(guildId),
            totals.placedPlanned, totals.planned, U.FormatGold(totals.inHold), U.FormatDuration(self:Deadline() - GetTimeStamp()))
        for _, row in ipairs(rows) do
            if row.state == "warn" then
                U.Print("  %s%s: %s.", row.rank and ("#" .. row.rank .. " ") or "", row.name, row.note)
            end
        end
    end, true)
end

-- Travel to a trader ---------------------------------------------------------------------------
-- The game's own jumps, free ways first: from the wayshrine you stand at, to a group member,
-- guildmate or friend in the trader's zone, or to someone online elsewhere (from a wayshrine the
-- trip on is free). Wayshrine travel that costs gold asks first.

local zoneIds

local function ZoneKey(name)
    return (zo_strlower(zo_strformat("<<1>>", name or "")):gsub("[^%a]", ""))
end

local function ZoneId(zoneName)
    if not zoneIds then
        zoneIds = {}
        for i = 1, GetNumZones() do
            local zoneId = GetZoneId(i)
            local key = ZoneKey(GetZoneNameById(zoneId))
            if key ~= "" and (not zoneIds[key] or (CanJumpToPlayerInZone(zoneId) and not CanJumpToPlayerInZone(zoneIds[key]))) then
                zoneIds[key] = zoneId
            end
        end
    end
    local key = ZoneKey(zoneName)
    if zoneIds[key] then return zoneIds[key] end
    for name, zoneId in pairs(zoneIds) do
        if name:sub(1, #key) == key and CanJumpToPlayerInZone(zoneId) then return zoneId end
    end
    return nil
end

-- The known wayshrine in the zone that the trader's spot is named after, else any known one there.
local function Wayshrine(zoneId, spot)
    local zoneIndex = GetZoneIndex(zoneId)
    local want = zo_strlower(spot or "")
    want = (want:gsub(" outlaws refuge$", ""))
    want = (want:gsub("^%a+ of ", ""))
    want = (want:gsub(" wayshrine$", ""))
    -- 2026.12.17.15: an exact name wins over one that only contains it (Grahtwood lists
    -- "Elden Root Temple" before "Elden Root").
    local first, firstName, near, nearName
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, name, _, _, _, _, poiType = GetFastTravelNodeInfo(nodeIndex)
        if known and poiType == POI_TYPE_WAYSHRINE and GetFastTravelNodePOIIndicies(nodeIndex) == zoneIndex
                and not GetFastTravelNodeOutboundOnlyInfo(nodeIndex) then
            name = zo_strformat("<<1>>", name)
            local short = (zo_strlower(name):gsub(" wayshrine$", ""))
            if want ~= "" and short == want then return nodeIndex, name end
            if not near and want ~= "" and (zo_plainstrfind(short, want) or zo_plainstrfind(want, short)) then near, nearName = nodeIndex, name end
            if not first then first, firstName = nodeIndex, name end
        end
    end
    if near then return near, nearName end
    return first, firstName
end

-- The wayshrine you stand at while its map is open. The game ignores travel to it, so say so.
local atNode
local function AlreadyThere(nodeIndex, shrine, info)
    if not nodeIndex or nodeIndex ~= atNode then return false end
    U.Print("You're already at %s, the wayshrine for %s (%s).", shrine, info.name, info.spot)
    return true
end

local function TravelCost()
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, _, _, _, _, _, poiType = GetFastTravelNodeInfo(nodeIndex)
        if known and poiType == POI_TYPE_WAYSHRINE then return GetRecallCost(nodeIndex) end
    end
    return nil
end

local function PaidPort(t)
    local nodeIndex, shrine = Wayshrine(t.zoneId, t.info.spot)
    if not nodeIndex then
        U.Print("Nobody you can jump to for free is in %s, and you haven't found a wayshrine there yet.", t.info.zone)
        return
    end
    if AlreadyThere(nodeIndex, shrine, t.info) then return end
    local cost = TravelCost()
    GT.Theme.Confirm("Travel costs gold", string.format("Nobody you can jump to for free is in %s right now.\n\nTravel to %s for %s, for %s (%s)?",
        t.info.zone, shrine, cost and U.FormatGold(cost) or "gold", t.info.name, t.info.spot), nil, function()
        TB:Traveling(t.info)
        FastTravelToNode(nodeIndex)
    end)
end

local function IsOpenZone(zoneId)
    return zoneId ~= nil and zoneId ~= 0 and GetParentZoneId(zoneId) == zoneId and CanJumpToPlayerInZone(zoneId)
end

-- Everyone online you could jump to: group, then guildmates, then friends, each once.
local function OnlinePeople()
    local me, people, seen = GetDisplayName(), {}, {}
    local function Add(kind, name, key, zoneId)
        if key and key ~= "" and key ~= me and not seen[key] then
            seen[key] = true
            people[#people + 1] = { kind = kind, name = name, key = key, zoneId = zoneId }
        end
    end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and IsUnitOnline(tag) and not AreUnitsEqual(tag, "player") then
            Add("group", GetUnitName(tag), GetUnitDisplayName(tag), GetZoneId(GetUnitZoneIndex(tag)))
        end
    end
    for g = 1, GetNumGuilds() do
        local guildId = GetGuildId(g)
        for i = 1, GetNumGuildMembers(guildId) do
            local name, _, _, status = GetGuildMemberInfo(guildId, i)
            if status ~= PLAYER_STATUS_OFFLINE then
                local _, _, _, _, _, _, _, zoneId = GetGuildMemberCharacterInfo(guildId, i)
                Add("guild", name, name, zoneId)
            end
        end
    end
    for i = 1, GetNumFriends() do
        local name, _, status = GetFriendInfo(i)
        if status ~= PLAYER_STATUS_OFFLINE then
            local _, _, _, _, _, _, _, zoneId = GetFriendCharacterInfo(i)
            Add("friend", name, name, zoneId)
        end
    end
    return people
end

local MAX_STONES = 3

local function FindWays(zoneId)
    local ways, stones = {}, {}
    local here = GetZoneId(GetUnitZoneIndex("player"))
    for _, p in ipairs(OnlinePeople()) do
        if p.zoneId == zoneId then
            ways[#ways + 1] = p
        elseif p.zoneId ~= here and #stones < MAX_STONES and IsOpenZone(p.zoneId) then
            p.stone = true
            stones[#stones + 1] = p
        end
    end
    for _, p in ipairs(stones) do ways[#ways + 1] = p end
    return ways
end

local JUMP_EVENTS = "FurysGuildToolset_TraderJump"
local TRAVEL_TIMEOUT_MS = 15000
local RETRY_DELAY_MS = 2000
local MAX_TRIES = 8
local trip

local function StopListening()
    EVENT_MANAGER:UnregisterForEvent(JUMP_EVENTS, EVENT_SOCIAL_ERROR)
    EVENT_MANAGER:UnregisterForEvent(JUMP_EVENTS, EVENT_PLAYER_DEACTIVATED)
end

local Jump

-- The same refusal twice in a row is about you (combat, a travel cooldown), so the trip stops.
local function JumpFailed(t, reason)
    StopListening()
    t.token = nil
    local way = t.ways[t.index]
    U.Print("Couldn't travel to %s: %s.", way.key, (reason and reason ~= "") and reason or "the travel didn't start")
    if reason and reason ~= "" and reason == t.lastReason then
        trip = nil
        U.Print("The game gave the same answer twice, so it's about you right now. Try again in a moment.")
        return
    end
    t.lastReason = reason
    zo_callLater(function()
        if trip ~= t then return end
        if t.index < #t.ways and t.tries < MAX_TRIES then
            t.index = t.index + 1
            Jump(t)
        else
            trip = nil
            PaidPort(t)
        end
    end, RETRY_DELAY_MS)
end

Jump = function(t)
    local way, info = t.ways[t.index], t.info
    t.tries = t.tries + 1
    local token = {}
    t.token = token
    if way.stone then
        U.Print("Nobody to port to in %s. Porting free to %s in %s; take the wayshrine there to %s for %s (%s), also free.",
            info.zone, way.key, zo_strformat("<<C:1>>", GetZoneNameById(way.zoneId)), info.zone, info.name, info.spot)
    else
        U.Print("Porting to %s for %s (%s), free through %s.", info.zone, info.name, info.spot, way.key)
    end
    StopListening()
    EVENT_MANAGER:RegisterForEvent(JUMP_EVENTS, EVENT_SOCIAL_ERROR, function(_, result)
        if trip == t and t.token == token then JumpFailed(t, GetString("SI_SOCIALACTIONRESULT", result)) end
    end)
    EVENT_MANAGER:RegisterForEvent(JUMP_EVENTS, EVENT_PLAYER_DEACTIVATED, function()
        if trip == t and t.token == token then
            StopListening()
            trip = nil
        end
    end)
    TB:Traveling(info)
    if way.kind == "group" then
        JumpToGroupMember(way.name)
    elseif way.kind == "friend" then
        JumpToFriend(way.name)
    else
        JumpToGuildMember(way.name)
    end
    zo_callLater(function()
        if trip == t and t.token == token then JumpFailed(t) end
    end, TRAVEL_TIMEOUT_MS)
end

function TB:Port(text)
    local info = self:Info(text)
    if not info then
        U.Print("Guild Toolset doesn't know where %s stands yet. Talk to that trader once and it is remembered.", TB.Name(text) or "that trader")
        return
    end
    local zoneId = ZoneId(info.zone)
    if not zoneId then
        U.Print("Couldn't find the zone %s.", info.zone)
        return
    end
    if GetInteractionType() == INTERACTION_FAST_TRAVEL then
        local nodeIndex, shrine = Wayshrine(zoneId, info.spot)
        if AlreadyThere(nodeIndex, shrine, info) then return end
        if nodeIndex then
            U.Print("Traveling to %s in %s for %s (%s), free from this wayshrine.", shrine, info.zone, info.name, info.spot)
            self:Traveling(info)
            FastTravelToNode(nodeIndex)
            return
        end
    end
    local ways = FindWays(zoneId)
    if #ways == 0 then
        trip = nil
        PaidPort({ info = info, zoneId = zoneId })
        return
    end
    trip = { info = info, zoneId = zoneId, ways = ways, index = 1, tries = 0 }
    Jump(trip)
end

-- Next trader: the first one on your list that has no bid in yet or a bid under your plan.
function TB:NextTrader(guildId)
    if not guildId then
        U.Print("Pick one guild in the Trader tab's Guild drop-down first.")
        return
    end
    self:AskBids(guildId, function()
        for _, row in ipairs((self:Compare(guildId))) do
            if row.rank and (not row.placed or row.placed < row.planned) then
                local amount = row.planned > 0 and U.FormatGold(row.planned) or "no planned amount yet"
                if row.placed then
                    U.Print("Next: #%d %s (%s), raise from %s to %s for %s.", row.rank, row.name, self:Place(row.name),
                        U.FormatGold(row.placed), amount, U.GuildName(guildId))
                else
                    U.Print("Next: #%d %s (%s), %s for %s.", row.rank, row.name, self:Place(row.name), amount, U.GuildName(guildId))
                end
                self:Port(row.name)
                return
            end
        end
        U.Print(#self:Plan(guildId) > 0 and "Every bid on your %s list is in, none under your plan." or "Your %s list is empty. Add traders on the Trader tab, View: Bids.",
            U.GuildName(guildId))
    end)
end

-- The guild Next trader is for when you press its key: the one picked on the Trader tab, else
-- the only guild with a list.
function TB:KeyGuild()
    local picked = TW():GetGuildFilter()
    if picked then return picked end
    local found
    for _, guildId in ipairs(U.GetGuildIds()) do
        if #(Plans()[guildId] or {}) > 0 then
            if found then return nil end
            found = guildId
        end
    end
    return found
end

function TB.KeyNext()
    TB:NextTrader(TB:KeyGuild())
end

-- At the trader --------------------------------------------------------------------------------
-- Where you arrived after a trip that Guild Toolset started, to measure the trader's wayshrine
-- distance when you talk to it.

function TB:Traveling(info)
    self.travelFor = zo_strlower(info.name)
end

function TB:OnPlayerActivatedAfterTravel()
    if not self.travelFor then
        self.landing = nil
        return
    end
    local zoneId, x, y, z = GetUnitRawWorldPosition("player")
    self.landing = { zoneId = zoneId, x = x, y = y, z = z, key = self.travelFor }
    self.travelFor = nil
end

local function Meters(a, zoneId, x, y, z)
    if not a or a.zoneId ~= zoneId then return nil end
    return math.floor(math.sqrt((x - a.x) ^ 2 + (y - a.y) ^ 2 + (z - a.z) ^ 2) / 100 + 0.5)
end

function TB:OnConsiderBid()
    local name = TB.Name(GetUnitName("interact"))
    if not name then return end
    local key = zo_strlower(name)
    local spots = Spots()
    -- A trader that isn't in the list (a newer zone) is learned here.
    if not Index()[key] then
        local zoneId = GetParentZoneId(GetZoneId(GetUnitZoneIndex("player")))
        local zone = zo_strformat("<<C:1>>", GetZoneNameById(zoneId))
        local spot = zo_strformat("<<C:1>>", GetPlayerActiveSubzoneName())
        if spot == "" then spot = zone end
        spots[key] = spots[key] or {}
        spots[key].n, spots[key].z, spots[key].s = name, zone, spot
    end
    if self.landing and self.landing.key == key then
        local zoneId, x, y, z = GetUnitRawWorldPosition("player")
        local m = Meters(self.landing, zoneId, x, y, z)
        if m then
            spots[key] = spots[key] or { n = name }
            if not spots[key].m or m < spots[key].m then
                spots[key].m = m
                U.Tell("trader", "minor", "%s is about %d m from where you arrived. Saved as its wayshrine distance.", name, m)
            end
        end
        self.landing = nil
    end
    if self.sv.sayAtTrader then self:SayPlan(name) end
end

-- "Belkarth trader is #2 on your nUber list: 1,100,000. Your bid in: 1,000,000."
function TB:SayPlan(name)
    for _, guildId in ipairs(U.GetGuildIds()) do
        local i = self:PlanIndex(guildId, name)
        if i then
            local entry = self:Plan(guildId)[i]
            self:AskBids(guildId, function()
                local placed
                for _, b in ipairs(self:GetBids(guildId) or {}) do
                    if b.key == zo_strlower(name) then placed = b.a end
                end
                U.Print("%s is #%d on your %s list: %s.%s", name, i, U.GuildName(guildId),
                    entry.a > 0 and U.FormatGold(entry.a) or "no planned amount yet",
                    placed and (" Your bid in: " .. U.FormatGold(placed) .. ".") or " No bid in yet.")
            end)
        end
    end
end

-- Puts your planned amount in the game's bid window when it picks a guild. It only fills the
-- box: you still press Bid. A hook can't be taken off again, so it is added the first time the
-- setting is on and checks the setting each time.
function TB:HookBidWindow()
    if self.bidHooked then return end
    self.bidHooked = true
    SecurePostHook(BID_ON_KIOSK_DIALOG, "OnGuildSelected", function(dialog, guildId)
        if not self.sv.fillBid then return end
        local i = self:PlanIndex(guildId, GetUnitName("interact"))
        if not i then return end
        local amount = self:Plan(guildId)[i].a
        if amount <= 0 then return end
        local bank, existing, numBids = GetKioskGuildInfo(guildId)
        if existing > 0 and amount <= existing then return end
        if existing == 0 and numBids >= GetMaxKioskBidsPerGuild() then return end
        if amount > bank + existing then
            U.Print("The %s bank has only %s, not enough for your planned %s here.", U.GuildName(guildId), U.FormatGold(bank), U.FormatGold(amount))
            return
        end
        ZO_DefaultCurrencyInputField_SetCurrencyAmount(dialog.newBidInput, amount)
        dialog:RefreshUpdateBidEnabled(amount)
    end)
end

-- Bid reminder --------------------------------------------------------------------------------
-- At login and while you play: when bidding closes within 24 hours and a guild where you may
-- bid has planned bids not in yet, a small on-screen alert says so (once per window, and once
-- more in the last hour).

TB.reminded = {}

function TB:RemindCheck()
    local left = self:Deadline() - GetTimeStamp()
    if left <= 0 or left > REMIND_HOURS * 3600 then return end
    local slot = self:Deadline() .. (left <= 3600 and ":last" or ":window")
    if self.reminded[slot] then return end
    self.reminded[slot] = true
    for _, guildId in ipairs(U.GetGuildIds()) do
        if self.CanBid(guildId) and #(Plans()[guildId] or {}) > 0 then
            self:AskBids(guildId, function()
                local _, totals = self:Compare(guildId)
                if totals.missing > 0 then
                    U.Alert(string.format("%s: %d of your %d planned trader bids aren't in. Bidding closes in %s.", U.GuildName(guildId),
                        totals.missing, totals.planned, U.FormatDuration(self:Deadline() - GetTimeStamp())), { tab = "trader", level = "warn" })
                end
            end, true)
        end
    end
end

function TB:StartReminder()
    if self.reminding then return end
    self.reminding = true
    zo_callLater(function() self:RemindCheck() end, 8000)
    EVENT_MANAGER:RegisterForUpdate(EVENTS .. "Remind", REMIND_TICK_MS, function() self:RemindCheck() end)
end

function TB:StopReminder()
    if not self.reminding then return end
    self.reminding = false
    EVENT_MANAGER:UnregisterForUpdate(EVENTS .. "Remind")
end

-- Module ---------------------------------------------------------------------------------------

ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_TRADER_NEXT", "Trader: travel to the next trader on your list")

function TB:Initialize(sv)
    self.sv = sv
end

-- Everything here needs the Trader tab (Guild Toolset settings > Trader and sales) turned on.
function TB:OnPlayerActivated()
    local tw = TW()
    if not (tw.sv and tw.sv.enabled) or self.started then return end
    self.started = true
    EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_KIOSK_CONSIDER_BID_START, function() self:OnConsiderBid() end)
    EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_PLAYER_ACTIVATED, function() self:OnPlayerActivatedAfterTravel() end)
    EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_START_FAST_TRAVEL_INTERACTION, function(_, nodeIndex) atNode = nodeIndex end)
    EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_END_FAST_TRAVEL_INTERACTION, function() atNode = nil end)
    EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_KIOSK_RESULT, function()
        -- a bid was placed: the weekly bids list is out of date
        for guildId in pairs(self.asked) do self.asked[guildId] = nil end
        Changed()
    end)
    if self.sv.fillBid then self:HookBidWindow() end
    if self.sv.remind then self:StartReminder() end
end

function TB:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    options[#options + 1] = { type = "submenu", name = "Trader bidding",
      tooltip = "Your own list of traders to bid on, on the Trader tab (View: Bids). Needs Trader and sales turned on.", controls = {
        { type = "description", text = "You pick the traders and the amounts on the Trader tab, View: Bids. These only help you place them." },
        { type = "header", name = "What it shows" },
        { type = "checkbox", name = "Say your planned amount at the trader",
          tooltip = "When you talk to a trader that is on your list, chat says its place on your list, your planned amount and the bid already in.",
          getFunc = function() return sv.sayAtTrader end, setFunc = function(v) sv.sayAtTrader = v end, default = defaults.sayAtTrader },
        { type = "checkbox", name = "Fill in the planned amount",
          tooltip = "Puts your planned amount in the game's bid box when you pick the guild. You still press Bid yourself.",
          getFunc = function() return sv.fillBid end,
          setFunc = function(v)
              sv.fillBid = v
              if v and self.started then self:HookBidWindow() end
          end, default = defaults.fillBid },
        { type = "header", name = "When it shows" },
        { type = "checkbox", name = "Remind me when planned bids are missing",
          tooltip = "When bidding closes within 24 hours and a guild where you may bid has planned bids not in yet, a small alert says so: once when the 24 hours start (or at login) and once more in the last hour.",
          getFunc = function() return sv.remind end,
          setFunc = function(v)
              sv.remind = v
              if not self.started then return end
              if v then self:StartReminder() else self:StopReminder() end
          end, default = defaults.remind },
    } }
end
