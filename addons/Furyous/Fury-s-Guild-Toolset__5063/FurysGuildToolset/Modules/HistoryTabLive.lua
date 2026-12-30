-- History tab: what it reads live from LibHistoire, and which entries the filters let through. See HistoryTab.lua.

local GT = FurysGuildToolset
local U = GT.Util
local HT = GT.HistoryTab
local I = HT.inner
local COLOR_DIM, TYPE_CHOICES, FindChoice, ItemName, Plain = I.COLOR_DIM, I.TYPE_CHOICES, I.FindChoice, I.ItemName, I.Plain

local LIVE_MAX_AGE = 120   -- seconds a category read from LibHistoire is reused before it's read again

-- Reading from LibHistoire

local KIOSK_TYPES
local function KioskTypes()
    if not KIOSK_TYPES then
        KIOSK_TYPES = {
            [GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID] = "kiosk_bid",
            [GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_PURCHASED] = "kiosk_buy",
            [GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID_REFUND] = "kiosk_refund",
            [GUILD_HISTORY_BANKED_CURRENCY_EVENT_HERALDRY_EDITED] = "heraldry",
        }
    end
    return KIOSK_TYPES
end

local CATEGORY_NAME
local function CategoryName(category)
    if not CATEGORY_NAME then
        CATEGORY_NAME = {
            [GUILD_HISTORY_EVENT_CATEGORY_ACTIVITY] = GetString(SI_GUILDHISTORYEVENTCATEGORY5),
            [GUILD_HISTORY_EVENT_CATEGORY_MILESTONE] = GetString(SI_GUILDHISTORYEVENTCATEGORY4),
            [GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY] = GetString(SI_FURYSGUILDTOOLSET_HIRED_TRADER_AND_HERALDRY),
            [GUILD_HISTORY_EVENT_CATEGORY_TRADER] = GetString(SI_FURYSGUILDTOOLSET_TRADER_SALES_2),
            [GUILD_HISTORY_EVENT_CATEGORY_AVA_ACTIVITY] = GetString(SI_GUILDHISTORYEVENTCATEGORY6),
        }
    end
    return CATEGORY_NAME[category] or GetString(SI_FURYSGUILDTOOLSET_HISTORY_2)
end

-- The categories this filter reads from LibHistoire (the rest come from the History log).
function HT:LiveCategories()
    local f = self.filter
    if f.cat == "activity" then return { GUILD_HISTORY_EVENT_CATEGORY_ACTIVITY } end
    if f.cat == "milestone" then return { GUILD_HISTORY_EVENT_CATEGORY_MILESTONE } end
    if f.cat == "trader" then return { GUILD_HISTORY_EVENT_CATEGORY_TRADER } end
    if f.cat == "ava" then return { GUILD_HISTORY_EVENT_CATEGORY_AVA_ACTIVITY } end
    if f.cat == "gold" then
        if f.type == "all" or f.type == "trader" or f.type == "heraldry" then
            return { GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }
        end
        return {}
    end
    -- "All" reads only bank gold (hired trader bids, heraldry), which the Toolset's own readers use
    -- anyway. Customization, Unlocks and Alliance War are read when picked.
    if f.cat == "all" then return { GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY } end
    return {}
end

-- One LibHistoire event as a plain table (the event object itself must not be kept).
function HT.FromLibHistoire(guildId, category, event)
    local info = GT.History.CopyEventInfo(event)
    if info.isRedacted or not info.eventId or not info.timestampS then return nil end
    local e = { g = guildId, id = info.eventId, ts = info.timestampS, live = true, who = "" }
    if category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then
        -- Deposits and withdrawals are already in the History log.
        if info.currencyType ~= CURT_MONEY then return nil end
        e.t = KioskTypes()[info.eventType]
        if not e.t then return nil end
        e.who, e.amount, e.kiosk = info.displayName or "", info.amount, info.kioskName
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_TRADER then
        e.t = "sale"
        e.who, e.target = info.sellerDisplayName or "", info.buyerDisplayName
        e.link, e.qty, e.amount, e.tax = info.itemLink, info.quantity, info.price, info.tax
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_ACTIVITY then
        e.t, e.who, e.text = "activity", info.displayName or "", event:GetText(false)
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_MILESTONE then
        e.t, e.text = "milestone", event:GetText(false)
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_AVA_ACTIVITY then
        e.t, e.who, e.text = "ava", info.displayName or "", event:GetText(false)
    else
        return nil
    end
    return e
end

-- Starts reading what isn't read yet (or was read over LIVE_MAX_AGE seconds ago). Rows come in
-- as LibHistoire hands them over; the tab redraws when each guild and category is done.
function HT:EnsureLive(guildIds, categories, since)
    if #categories == 0 then return end
    local now = GetTimeStamp()
    for _, guildId in ipairs(guildIds) do
        for _, category in ipairs(categories) do
            local rec = self.live[guildId .. ":" .. category]
            -- Only ticked guilds. Reading a guild makes LibHistoire download it.
            if not GT:IsAlertGuild(guildId) then
                -- nothing read for this guild
            elseif not rec or (not rec.loading and (since < rec.since or now - rec.loadedAt > LIVE_MAX_AGE)) then
                self:LoadLive(guildId, category, since, rec)
            end
        end
    end
end

function HT:LoadLive(guildId, category, since, old)
    local now = GetTimeStamp()
    local rec = { since = since, loading = true, loadedAt = now, list = old and old.list or {} }
    self.live[guildId .. ":" .. category] = rec
    if not LibHistoire:IsReady() then
        rec.loading, rec.note = false, GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_IS_STILL_STARTING)
        rec.loadedAt = now - LIVE_MAX_AGE + 10   -- try again soon
        return
    end
    if LibHistoire:IsGuildHistorySystemDisabled() then
        rec.loading, rec.note = false, GetString(SI_FURYSGUILDTOOLSET_THE_GAME_HAS_GUILD_HISTORY_TURNED)
        return
    end
    local processor = LibHistoire:CreateGuildHistoryProcessor(guildId, category, GT.name)
    if not processor then
        rec.loading, rec.note = false, GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_HAS_NOTHING_SAVED_YET)
        return
    end
    local found = {}
    local started = processor:StartIteratingTimeRange(since, now + 1, function(event)
        local e = HT.FromLibHistoire(guildId, category, event)
        if e then found[#found + 1] = e end
    end, function(reason)
        rec.list, rec.loading, rec.loadedAt = found, false, GetTimeStamp()
        -- Reaching the newest saved event is the normal end of the range (it ends at "now").
        rec.complete = (reason == LibHistoire.StopReason.ITERATION_COMPLETED or reason == LibHistoire.StopReason.LAST_CACHED_EVENT_REACHED)
        if not rec.complete then
            rec.note = GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_LOST_ITS_SAVED_RANGE_QUICK)
        end
        self:Changed()
    end)
    if not started then
        rec.loading, rec.note = false, GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_IS_BUSY_CLICK_RELOAD)
    end
end

function HT:ReloadLive()
    self.live = {}
    self:Redraw()
end

-- Notes for the top line on what LibHistoire is still reading or doesn't have.
function HT:LiveNote(guildIds, categories)
    local loading, missing = {}, {}
    for _, category in ipairs(categories) do
        for _, guildId in ipairs(guildIds) do
            local rec = self.live[guildId .. ":" .. category]
            if rec and rec.loading then
                loading[CategoryName(category)] = true
            elseif rec and rec.note then
                missing[#missing + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_IN_4), CategoryName(category), U.GuildName(guildId),
                    rec.note)
            end
        end
    end
    local parts = {}
    local names = {}
    for name in pairs(loading) do names[#names + 1] = name end
    table.sort(names)
    if #names > 0 then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_READING_NAMES_FROM_LIBHISTOIRE), table.concat(names, ", "))
    end
    if #missing > 0 then
        parts[#parts + 1] = COLOR_DIM .. missing[1]
            .. (#missing > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_HOVER_FOR_ALL), #missing - 1) or "") .. "|r"
    end
    return table.concat(parts, "  "), missing
end

-- Filtering

-- The Guild drop-down takes several ticks. This is the one guild picked, or nil for All guilds and for
-- several; GuildIds lists the guilds shown.
function HT:GuildFilter()
    return GT.Report.OneGuild(self.filter.guildId)
end

function HT:GuildIds()
    return GT.Report.GuildsShown(self.filter.guildId)
end

local function InCategory(cat, e)
    local info = I.EventLog.TYPES[e.t]
    if not info then return false end
    if cat == "all" then return info.group ~= "trader" end
    return info.group == cat
end

function HT:Filtered()
    return GT.Report:Cached("log:filtered", function() return self:BuildFiltered() end)
end

function HT:BuildFiltered()
    local f = self.filter
    local guildIds = self:GuildIds()
    local shown = {}
    for _, id in ipairs(guildIds) do shown[id] = true end
    local since, before = self:TimeRange()
    local choice = FindChoice(TYPE_CHOICES[f.cat], f.type)
    local tab = GT.Report:GetTab("log")
    local search = zo_strlower(zo_strtrim(tab and tab.searchText or ""))
    local returns = self.log:GetReturns()
    local list, live = {}, {}

    local function Consider(e, into)
        if e.ts < since or e.ts >= before then return end
        if not shown[e.g] then return end
        if not InCategory(f.cat, e) then return end
        if choice.types and not choice.types[e.t] then return end
        if choice.test and not choice.test(e, returns) then return end
        if search ~= "" then
            local hit = zo_strlower(e.who or ""):find(search, 1, true)
                or zo_strlower(e.target or ""):find(search, 1, true)
                or (e.link and zo_strlower(ItemName(e.link)):find(search, 1, true))
                or (e.rank and zo_strlower(e.rank):find(search, 1, true))
                or (e.kiosk and zo_strlower(e.kiosk):find(search, 1, true))
                or (e.text and zo_strlower(Plain(e.text)):find(search, 1, true))
            if not hit then return end
        end
        into[#into + 1] = e
    end

    -- The log comes newest first from EventLog:NewestFirst (sorted once per change), so only the
    -- events read live from the game are sorted, then the two lists are merged.
    for _, e in ipairs(self.log:NewestFirst()) do Consider(e, list) end
    local categories = self:LiveCategories()
    self:EnsureLive(guildIds, categories, since)
    for _, category in ipairs(categories) do
        for _, g in ipairs(guildIds) do
            local rec = self.live[g .. ":" .. category]
            for _, e in ipairs(rec and rec.list or {}) do Consider(e, live) end
        end
    end
    if #live == 0 then return list end
    table.sort(live, I.EventLog.Newer)
    local merged, i, j = {}, 1, 1
    while i <= #list or j <= #live do
        local a, b = list[i], live[j]
        if b == nil or (a ~= nil and I.EventLog.Newer(a, b)) then
            merged[#merged + 1] = a
            i = i + 1
        else
            merged[#merged + 1] = b
            j = j + 1
        end
    end
    return merged
end
