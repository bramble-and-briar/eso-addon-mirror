-- shared
-- Money, bag space and Champion Points spent.
--   c.gold, c.telvar, c.ap, c.vouchers   what the character carries
--   c.bagUsed, c.bagSize
--   c.cp = { { name =, spent =, unspent = }, ... }   one per Champion Point tree
--   account.bankGold, bankTelvar, bankAP, bankVouchers, bankUsed, bankSize
--   account.wallet = { "Transmute Crystals|1234", ... }   what the whole account shares
local CT = FurysCharacterTracker
local U = CT.Util


-- Game only.
local function Read(c, account)
    local function Carried(currency) return GetCurrencyAmount(currency, CURRENCY_LOCATION_CHARACTER) end
    local function Banked(currency) return GetCurrencyAmount(currency, CURRENCY_LOCATION_BANK) end
    c.gold, c.telvar = Carried(CURT_MONEY), Carried(CURT_TELVAR_STONES)
    c.ap, c.vouchers = Carried(CURT_ALLIANCE_POINTS), Carried(CURT_WRIT_VOUCHERS)
    c.bagUsed, c.bagSize = GetNumBagUsedSlots(BAG_BACKPACK), GetBagSize(BAG_BACKPACK)
    c.cp = {}
    for index = 1, GetNumChampionDisciplines() do
        local id = GetChampionDisciplineId(index)
        c.cp[index] = { name = U.Plain(GetChampionDisciplineName(id)), spent = GetNumSpentChampionPoints(id),
                        unspent = GetNumUnspentChampionPoints(id) }
    end
    account.bankGold, account.bankTelvar = Banked(CURT_MONEY), Banked(CURT_TELVAR_STONES)
    account.bankAP, account.bankVouchers = Banked(CURT_ALLIANCE_POINTS), Banked(CURT_WRIT_VOUCHERS)
    account.bankUsed = GetNumBagUsedSlots(BAG_BANK) + GetNumBagUsedSlots(BAG_SUBSCRIBER_BANK)
    account.bankSize = GetBagSize(BAG_BANK) + GetBagSize(BAG_SUBSCRIBER_BANK)
    -- Everything the account shares, under the game's own names.
    local shared = { CURT_TRANSMUTE_CRYSTALS, CURT_UNDAUNTED_KEYS, CURT_SEALS, CURT_ARCHIVAL_FORTUNES, CURT_IMPERIAL_FRAGMENTS,
                     CURT_TRADE_BARS, CURT_TOME_POINTS, CURT_TOME_TOKENS, CURT_TOME_POINT_CACHES, CURT_TOME_CHALLENGE_REROLLS,
                     CURT_UNDAUNTED_CRESTS, CURT_STYLE_STONES, CURT_CROWN_GEMS, CURT_CROWNS }
    local wallet = {}
    for _, currency in ipairs(shared) do
        if IsCurrencyValid(currency) and GetCurrencyPlayerStoredLocation(currency) == CURRENCY_LOCATION_ACCOUNT then
            local amount = GetCurrencyAmount(currency, CURRENCY_LOCATION_ACCOUNT)
            if amount > 0 then wallet[#wallet + 1] = U.Clean(U.Plain(GetCurrencyName(currency, false, false))) .. "|" .. amount end
        end
    end
    account.wallet, account.transmutes = wallet, nil
end

-- The top line of the Wallet tab: the bank, then what the account shares. Returns the line and,
-- for the hover text, the same thing one item per line.
function CT.WalletSummary(data)
    local a = data.account or {}
    if not a.bankGold then return GetString(SI_FURYSCHARACTERTRACKER_BANK_NOT_READ_YET_LOG_IN), nil end
    local short = string.format(GetString(SI_FURYSCHARACTERTRACKER_BANK_GOLD_TEL_VAR_AP_VOUCHERS),
        CT.Theme.Secret(U.Comma(a.bankGold)), U.Comma(a.bankTelvar), U.Comma(a.bankAP), U.Comma(a.bankVouchers), a.bankUsed or 0, a.bankSize or 0)
    local long = { GetString(SI_FURYSCHARACTERTRACKER_IN_THE_BANK), string.format(GetString(SI_FURYSCHARACTERTRACKER_BANK_GOLD_N), CT.Theme.Secret(U.Comma(a.bankGold))), string.format(GetString(SI_FURYSCHARACTERTRACKER_BANK_TEL_VAR_N), U.Comma(a.bankTelvar)), string.format(GetString(SI_FURYSCHARACTERTRACKER_BANK_ALLIANCE_POINTS_N), U.Comma(a.bankAP)),
                   string.format(GetString(SI_FURYSCHARACTERTRACKER_BANK_WRIT_VOUCHERS_N), U.Comma(a.bankVouchers)), string.format(GetString(SI_FURYSCHARACTERTRACKER_BANK_SPACE), a.bankUsed or 0, a.bankSize or 0) }
    local shared = {}
    for _, text in ipairs(a.wallet or {}) do
        local p = U.Split(text, "|")
        shared[#shared + 1] = { name = p[1], amount = tonumber(p[2]) or 0 }
    end
    if not a.wallet and a.transmutes then shared[1] = { name = "Transmute Crystals", amount = a.transmutes } end
    if #shared > 0 then
        long[#long + 1] = GetString(SI_FURYSCHARACTERTRACKER_SHARED_BY_THE_WHOLE_ACCOUNT)
        local parts = {}
        for _, item in ipairs(shared) do
            long[#long + 1] = string.format("  %s  %s", item.name, U.Comma(item.amount))
            parts[#parts + 1] = string.format("%s %s", U.Comma(item.amount), item.name)
        end
        short = short .. string.format(GetString(SI_FURYSCHARACTERTRACKER_ACCOUNT_CURRENCIES), table.concat(parts, "  ·  "))
    end
    return short, table.concat(long, "\n")
end

local function Money(key, title, width, field, what)
    return { key = key, title = title, width = width, sum = true, head = string.format(GetString(SI_FURYSCHARACTERTRACKER_VALUE_BY_THIS_CHARACTER_THE_BOTTOM_ROW), what),
             value = function(e) return e.c[field] or 0 end,
             -- 1.9.24: gold reads ••• in Stealth mode (LibFury)
             display = function(v)
                 if field == "gold" then return CT.Theme.Secret(U.Comma(v)) end
                 return U.Comma(v)
             end,
             -- 1.9.25: the bottom Total row hides gold the same way
             total = function(sum)
                 if field == "gold" then return CT.Theme.Secret(U.Comma(sum)) end
                 return U.Comma(sum)
             end,
             dim = function(v) return v == 0 end, tip = what }
end

local function Tree(e, index) return (e.c.cp or {})[index] end

local function ChampionTree(index)
    return { key = "cp" .. index, width = 96,
             -- Tree names come from the game; the first character that has them names the column.
             title = function()
                 for _, id in ipairs(CT.Data().order) do
                     local c = CT.Data().characters[id]
                     local tree = c and c.cp and c.cp[index]
                     if tree then return tree.name end
                 end
                 return string.format(GetString(SI_LIBFURY_W_CP_N), index)
             end,
             head = GetString(SI_FURYSCHARACTERTRACKER_CHAMPION_POINTS_SPENT_IN_THIS_TREE),
             -- Champion Points are shared by the account, so there is nothing to add up on the Total row.
             foot = function() return "" end,
             max = function(e) local t = Tree(e, index); return t and (t.spent + t.unspent) > 0 and (t.spent + t.unspent) or nil end,
             value = function(e) local t = Tree(e, index); return t and t.spent or 0 end,
             display = function(v, e) local t = Tree(e, index); return t and U.Of(v, t.spent + t.unspent) or "-" end,
             tip = function(e)
                 local t = Tree(e, index)
                 if not t then return GetString(SI_FURYSCHARACTERTRACKER_NOT_READ_YET) end
                 return string.format(GetString(SI_FURYSCHARACTERTRACKER_SPENT_NOT_SPENT_VIOLET_EVERY_POINT), t.name, t.spent, t.unspent)
             end }
end

CT.Track({
    id = "wallet",
    read = Read,
    events = { EVENT_MONEY_UPDATE, EVENT_CURRENCY_UPDATE, EVENT_CHAMPION_PURCHASE_RESULT, EVENT_UNSPENT_CHAMPION_POINTS_CHANGED },
    start = function(queue)
        EVENT_MANAGER:RegisterForEvent(CT.name .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, queue)
        EVENT_MANAGER:AddFilterForEvent(CT.name .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        -- 1.9.9: only items coming and going, not durability or charge changes on what is in the bag.
        EVENT_MANAGER:AddFilterForEvent(CT.name .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    end,
    columns = {
        Money("gold", GetString(SI_LIBFURY_W_GOLD), 112, "gold", GetString(SI_FURYSCHARACTERTRACKER_GOLD_CARRIED)), Money("telvar", GetString(SI_FURYSCHARACTERTRACKER_TEL_VAR_2), 88, "telvar", GetString(SI_FURYSCHARACTERTRACKER_TEL_VAR_STONES_CARRIED)),
        Money("ap", GetString(SI_FURYSCHARACTERTRACKER_AP), 100, "ap", GetString(SI_FURYSCHARACTERTRACKER_ALLIANCE_POINTS_HELD)), Money("vouchers", GetString(SI_FURYSCHARACTERTRACKER_VOUCHERS), 96, "vouchers", GetString(SI_FURYSCHARACTERTRACKER_WRIT_VOUCHERS_HELD)),
        { key = "bag", title = GetString(SI_FURYSCHARACTERTRACKER_BAG), width = 84, bar = false, value = function(e) return e.c.bagUsed or 0 end,
          head = GetString(SI_FURYSCHARACTERTRACKER_BAG_BACKPACK_SLOTS_USED_OUT_OF),
          display = function(v, e) return e.c.bagSize and U.Of(v, e.c.bagSize) or "-" end,
          dim = function(_, e) return not e.c.bagSize end,
          tip = function(e) return e.c.bagSize and string.format(GetString(SI_FURYSCHARACTERTRACKER_BACKPACK_USED_FREE), e.c.bagUsed, e.c.bagSize - e.c.bagUsed) or GetString(SI_FURYSCHARACTERTRACKER_NOT_READ_YET) end },
        ChampionTree(1), ChampionTree(2), ChampionTree(3),
    },
    sections = function(e)
        local c = e.c
        local section = { title = GetString(SI_FURYSCHARACTERTRACKER_WALLET_CP), items = {
            { GetString(SI_LIBFURY_W_GOLD), CT.Theme.Secret(U.Comma(c.gold)) }, { GetString(SI_FURYSCHARACTERTRACKER_TEL_VAR_2), U.Comma(c.telvar) }, { GetString(SI_FURYSCHARACTERTRACKER_ALLIANCE_POINTS_2), U.Comma(c.ap) }, { GetString(SI_FURYSCHARACTERTRACKER_WRIT_VOUCHERS_2), U.Comma(c.vouchers) },
            { GetString(SI_FURYSCHARACTERTRACKER_BAG), c.bagSize and (U.Whole(c.bagUsed) .. " / " .. U.Whole(c.bagSize)) or "-" } } }
        for _, t in ipairs(c.cp or {}) do
            section.items[#section.items + 1] = { t.name, U.Whole(t.spent) .. " / " .. U.Whole(t.spent + t.unspent), done = t.unspent == 0 and t.spent > 0 }
        end
        return { section }
    end,
    export = {
        { "Gold", function(e) if LibFury:HidesGold() then return LibFury.MASK end return e.c.gold end }, { "Tel Var", function(e) return e.c.telvar end },
        { "Alliance Points", function(e) return e.c.ap end }, { "Writ vouchers", function(e) return e.c.vouchers end },
        { "Bag used", function(e) return e.c.bagUsed end }, { "Bag size", function(e) return e.c.bagSize end },
    },
})
