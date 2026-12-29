-- Fury's Inventory Toolset - whose things the Summary shows.
-- The Account drop-down (one account or all of them), and what the page needs to know per account:
-- names, characters read, and saved days added up.

local FIL = FurysInventoryLedger

local View = {}
FIL.SummaryView = View

local ALL = "all"

local function ShortName(acctKey)
    return acctKey:match("^(%S+)") or acctKey
end

-- The accounts read so far, without the ones Stealth mode hides. A to Z by the @name alone, numbers in
-- number order (2 before 10); the same name on two servers: by server.
function FIL.VisibleAccounts()
    local keys, sortKey = {}, {}
    for acctKey in pairs(FIL.GetAllAccounts()) do
        if not FIL.Theme.HiddenAccount(acctKey) then
            keys[#keys + 1] = acctKey
            sortKey[acctKey] = zo_strlower(ShortName(acctKey)):gsub("%d+", function(digits)
                return string.format("%08d", tonumber(digits))
            end)
        end
    end
    table.sort(keys, function(a, b)
        if sortKey[a] == sortKey[b] then return a < b end
        return sortKey[a] < sortKey[b]
    end)
    return keys
end

-- The pick is saved as "all" or an account; nothing saved = the account you are logged in to. A picked
-- account that Stealth mode hides now stays picked, and is not shown until Stealth mode is off.
local function Picked(keys)
    local pick = FIL.GetSV().summaryAccount
    if pick == ALL then return ALL end
    local shown = {}
    for _, key in ipairs(keys) do shown[key] = true end
    if pick and shown[pick] then return pick end
    return shown[FIL.accountKey] and FIL.accountKey or ALL
end

-- What the page shows now: { keys = accounts, all = true for All accounts, own = yours is among them }.
function View.Now()
    local keys = FIL.VisibleAccounts()
    local pick = Picked(keys)
    local view = { visible = keys, pick = pick, all = pick == ALL, keys = pick == ALL and keys or { pick } }
    for _, key in ipairs(view.keys) do
        if key == FIL.accountKey then view.own = true end
    end
    return view
end

-- "@Name: " in front of another account's places, only when the page mixes accounts.
function View.Prefix(view, acctKey)
    return view.all and FIL.AccountPrefix(acctKey) or ""
end

-- Saved days
local FIELDS = { "items", "value", "market", "cur" }

local function SortedDays(history)
    local days = {}
    for day in pairs(history) do days[#days + 1] = day end
    table.sort(days)
    return days
end

local function FillGaps(held, snap)
    for _, field in ipairs(FIELDS) do held[field] = held[field] or snap[field] end
end

-- What an account counts with before its first saved day: that first day, or what it has now when it
-- never saved that total. So an account that was read later doesn't look like a gain.
local function FirstTotals(history, now)
    local held = {}
    for _, day in ipairs(SortedDays(history)) do FillGaps(held, history[day]) end
    FillGaps(held, now)
    return held
end

local function AddTotals(sum, held)
    sum.items = sum.items + held.items
    sum.value = sum.value + held.value
    sum.market = sum.market + held.market
    for name, qty in pairs(held.cur) do sum.cur[name] = (sum.cur[name] or 0) + qty end
end

-- One account's day, with the totals not saved that day carried over from the day before.
local function CarryOver(held, snap, savedToday)
    if not snap then return end
    for _, field in ipairs(FIELDS) do
        local saved = snap[field]
        savedToday[field] = savedToday[field] or saved ~= nil
        held[field] = saved or held[field]
    end
end

-- The saved days of the page. For several accounts: every day any of them saved, each account counted
-- with its last total up to that day. The vendor and market value stay out of a day nobody saved them.
-- `per` = each account's totals now (FIL.SummaryAggregate).
function View.History(view, per)
    local accounts = FIL.GetAllAccounts()
    if not view.all then return accounts[view.keys[1]].history or {} end
    local held, seen = {}, {}
    for _, key in ipairs(view.keys) do
        local history = accounts[key].history or {}
        held[key] = FirstTotals(history, per[key])
        for day in pairs(history) do seen[day] = true end
    end
    local merged = {}
    for _, day in ipairs(SortedDays(seen)) do
        local sum, savedToday = { items = 0, value = 0, market = 0, cur = {} }, {}
        for _, key in ipairs(view.keys) do
            CarryOver(held[key], (accounts[key].history or {})[day], savedToday)
            AddTotals(sum, held[key])
        end
        if not savedToday.value then sum.value = nil end
        if not savedToday.market then sum.market = nil end
        merged[day] = sum
    end
    return merged
end

-- Characters
-- Another account's characters are only known once it logged in with a Fury addon that keeps the list,
-- and the list is the one of the server it played on last: it counts when it holds one we read.
local function OtherRoster(acctKey, read)
    local list = LibFury.Chars.List(ShortName(acctKey))
    for _, entry in ipairs(list) do
        if read[entry.id] then return list end
    end
    return nil
end

local function AddCharacters(info, view, acctKey, read)
    local own = acctKey == FIL.accountKey
    local roster = own and LibFury.Chars.List() or OtherRoster(acctKey, read)
    if not roster then info.known = false end
    local listed = {}
    for _, entry in ipairs(roster or {}) do
        listed[entry.id] = true
        if not read[entry.id] then
            info.missing[#info.missing + 1] = View.Prefix(view, acctKey) .. entry.name
        end
    end
    for id, c in pairs(read) do
        c.gone = own and not listed[id]   -- deleted; only the account you are on can say so
        if not c.gone then info.read = info.read + 1 end
    end
end

-- The Characters read tile: the number in it and the line under it.
local function TileTexts(info)
    if #info.missing > 0 then
        info.note = GetString(SI_FURYSINVENTORYLEDGER_LOG_IN_ON_THE_REST)
    elseif info.known then
        info.note = GetString(SI_FURYSINVENTORYLEDGER_ALL_READ)
    end
    info.count = LibFury.Num(info.read)
    if info.known then info.count = zo_strformat("<<1>>/<<2>>", info.read, info.total) end
end

-- { read = , total = , missing = { names }, known = false when an account's characters are not listed,
-- count and note = the tile's texts }.
-- Marks each deleted character in `chars` with gone.
function View.Characters(view, chars)
    local readOn = {}
    for _, key in ipairs(view.keys) do readOn[key] = {} end
    for _, entry in ipairs(chars) do readOn[entry.acct][entry.id] = entry end
    local info = { read = 0, missing = {}, known = true }
    for _, key in ipairs(view.keys) do AddCharacters(info, view, key, readOn[key]) end
    info.total = info.read + #info.missing
    TileTexts(info)
    return info
end

-- The line beside the drop-down: "NA Megaserver  -  20 of 20 characters read".
function View.HeadText(view, info)
    local who = view.pick
    if view.all then
        who = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_ACCOUNTS_COUNT), #view.keys)
    elseif #view.visible > 1 then
        who = who:match("%((.-)%)") or who   -- the drop-down already says the @name
    end
    if info.known then
        return zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_OF_CHARACTERS_READ), who, info.read, info.total)
    end
    return zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_CHARACTERS_READ_COUNT), who, info.read)
end

-- Still to read: what only the account you are on can tell (its coffers, vault and houses).
function View.OwnStillToRead(todo)
    local shared = FIL.GetAccount().shared
    local coffers = {}
    for _, bag in ipairs(FIL.HouseBankBags()) do
        local collectibleId = GetCollectibleForBag(bag)
        if not shared["housebank_" .. bag] and collectibleId ~= 0 and IsCollectibleUnlocked(collectibleId) then
            coffers[#coffers + 1] = FIL.CollectibleLabel(collectibleId)
        end
    end
    if #coffers > 0 then
        todo[#todo + 1] = { cells = { zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_STORAGE_COFFERS), #coffers),
            string.format(GetString(SI_FURYSINVENTORYLEDGER_OPEN_EACH_ONE_ONCE_IN_YOUR_HOUSE_NAMES), table.concat(coffers, ", ")) } }
    end
    if not shared.vault and GetBagSize(BAG_FURNITURE_VAULT) > 0 then
        todo[#todo + 1] = { cells = { GetString(SI_FURYSINVENTORYLEDGER_FURNITURE_VAULT),
            GetString(SI_FURYSINVENTORYLEDGER_OPEN_IT_ONCE_IN_ANY_HOUSE) } }
    end
    local housesRead = 0
    for key in pairs(shared) do
        if key:sub(1, 6) == "house_" then housesRead = housesRead + 1 end
    end
    local housesOwned = GetTotalUnlockedCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE)
    if housesRead < housesOwned then
        todo[#todo + 1] = { cells = { GetString(SI_FURYSINVENTORYLEDGER_PLACED_FURNITURE),
            zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_OF_YOUR_HOUSES_READ_VISIT_THE), housesRead, housesOwned) } }
    end
end

-- The drop-down
local drop

local function OnPick(id)
    -- Your own account is saved as nothing, so on another account the Summary opens on that one
    FIL.GetSV().summaryAccount = id ~= FIL.accountKey and id or nil
    FIL.RefreshSummary()
    ZO_Scroll_ResetToTop(FurysInventoryLedgerSummary:GetNamedChild("Body"))
end

local function Choices(view)
    local count = {}
    for _, key in ipairs(view.visible) do
        local name = ShortName(key)
        count[name] = (count[name] or 0) + 1
    end
    local choices = { { id = ALL, label = GetString(SI_FURYSINVENTORYLEDGER_ALL_ACCOUNTS) } }
    for _, key in ipairs(view.visible) do
        local name = ShortName(key)
        choices[#choices + 1] = { id = key, label = count[name] > 1 and key or name }
    end
    return choices
end

-- Made the first time there is more than one account to pick from.
local function MakeDrop(win)
    drop = FIL.Theme.DropDown("FurysInventoryLedgerSummaryAccount", win)
    drop:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 52)
end

function View.ShowDrop(view)
    local win = FurysInventoryLedgerSummary
    local several = #view.visible > 1
    if several and not drop then MakeDrop(win) end
    if not drop then return end
    drop:SetHidden(not several)
    local sub = win:GetNamedChild("Sub")
    sub:ClearAnchors()
    if not several then
        sub:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 54)
        sub:SetDimensions(620, 24)
        return
    end
    FIL.Theme.SetDrop(drop, { prefix = GetString(SI_LIBFURY_W_ACCOUNT) .. ": ", choices = Choices(view), value = view.pick,
        allId = ALL, min = 200, tip = GetString(SI_FURYSINVENTORYLEDGER_TIP_SUMMARY_ACCOUNT), onPick = OnPick })
    sub:SetAnchor(LEFT, drop, RIGHT, 12, 0)
    sub:SetAnchor(RIGHT, win:GetNamedChild("FindBg"), LEFT, -12, 0)
end
