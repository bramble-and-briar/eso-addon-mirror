local ME = AllinOne
local JunkBank = {}
ME.JunkBank = JunkBank
JunkBank.featureName = "Junk & Bank"

--------------------------------------------------
-- Config
--------------------------------------------------
local JUNK_FEATURE  = "Junk"
local BANK_FEATURE  = "Bank"
local EVENT_NAME    = "AllinOne_JunkBank"
local GOLD_COLOR    = "F0C64A"
local TELVAR_COLOR  = "7FC4FF"
local TRADE_WAIT_MS = 2000
local SALE_TICK_MS  = 250
local SALE_IDLE_MS  = 2000
local UNLOCK_MS     = 500
local DEPOSIT_MS    = 2000

local DEFAULTS = {
    jbEnabled  = false,
    jbOrnate   = true,
    jbTrash    = true,
    jbSell     = true,
    jbKeepGold = 10000,
    jbGold     = true,
    jbTelVar   = true,
    jbChat     = true,
}

local scope = ME:NewScope("junkBankCharSettings")
scope:AddDefaults(DEFAULTS, "junkBank")
JunkBank.defaults = scope.defaults

JunkBank.junkChoices = {
    { name = "Ornate", value = "jbOrnate" },
    { name = "Trash",  value = "jbTrash"  },
}

JunkBank.depositChoices = {
    { name = "Gold",    value = "jbGold"   },
    { name = "Tel Var", value = "jbTelVar" },
}

JunkBank.keepChoices = {
    { name = "0",         value = 0       },
    { name = "1,000",     value = 1000    },
    { name = "5,000",     value = 5000    },
    { name = "10,000",    value = 10000   },
    { name = "25,000",    value = 25000   },
    { name = "50,000",    value = 50000   },
    { name = "100,000",   value = 100000  },
    { name = "250,000",   value = 250000  },
    { name = "500,000",   value = 500000  },
    { name = "1,000,000", value = 1000000 },
}

local NOT_LOOT = {
    [INTERACTION_BANK]         = true,
    [INTERACTION_GUILDBANK]    = true,
    [INTERACTION_VENDOR]       = true,
    [INTERACTION_TRADINGHOUSE] = true,
    [INTERACTION_MAIL]         = true,
    [INTERACTION_CRAFT]        = true,
}

local watching = {}
local tradedAt
local sale
local deposit

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return scope:Settings()
end

local function Say(feature, text)
    if SV().jbChat then ME:Chat(ME:ChatPrefix(feature) .. text) end
end

local function Amount(value, name, color)
    return "|c" .. color .. ZO_CommaDelimitNumber(value) .. " " .. name .. "|r"
end

local function ItemKey(slot)
    local id = GetItemUniqueId(BAG_BACKPACK, slot)
    return id and Id64ToString(id) or nil
end

--------------------------------------------------
-- Mark as Junk
--------------------------------------------------
local function FromLoot()
    if NOT_LOOT[GetInteractionType()] then return false end
    if SCENE_MANAGER:IsShowing("mailGamepad") or SCENE_MANAGER:IsShowing("mailInbox") then return false end
    if TRADE_WINDOW and TRADE_WINDOW:IsTrading() then return false end
    return not tradedAt or GetFrameTimeMilliseconds() - tradedAt > TRADE_WAIT_MS
end

local function IsWanted(bagId, slot)
    local sv = SV()
    if sv.jbTrash and GetItemType(bagId, slot) == ITEMTYPE_TRASH then return true end
    return sv.jbOrnate and GetItemTraitInformation(bagId, slot) == ITEM_TRAIT_INFORMATION_ORNATE
end

local function IsUncollected(bagId, slot)
    local itemLink = GetItemLink(bagId, slot)
    return IsItemLinkSetCollectionPiece(itemLink)
        and not IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(itemLink))
end

local function OnNewItem(_, bagId, slot, isNewItem)
    if not isNewItem or not IsWanted(bagId, slot) or not FromLoot() then return end
    if IsItemJunk(bagId, slot) or not CanItemBeMarkedAsJunk(bagId, slot) then return end
    if IsItemPlayerLocked(bagId, slot) or IsItemStolen(bagId, slot) then return end
    if IsItemBoPAndTradeable(bagId, slot) or IsUncollected(bagId, slot) then return end
    ME:CallGame("SetItemIsJunk", bagId, slot, true)
end

local function OnTraded()
    tradedAt = GetFrameTimeMilliseconds()
end

--------------------------------------------------
-- Sell at Merchants
--------------------------------------------------
local function AtMerchant()
    return GetInteractionType() == INTERACTION_VENDOR
end

local function JunkItems()
    local items, locked = {}, {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsItemJunk(BAG_BACKPACK, slot) then
            if IsItemPlayerLocked(BAG_BACKPACK, slot) then
                locked[#locked + 1] = slot
            elseif not IsItemStolen(BAG_BACKPACK, slot) then
                items[#items + 1] = { slot = slot, key = ItemKey(slot), count = GetSlotStackSize(BAG_BACKPACK, slot) }
            end
        end
    end
    return items, locked
end

local function CountSold(items)
    local sold, left = 0, 0
    for i = 1, #items do
        local item = items[i]
        if ItemKey(item.slot) == item.key and HasItemInSlot(BAG_BACKPACK, item.slot) then
            left = left + 1
        else
            sold = sold + item.count
        end
    end
    return sold, left
end

local function FinishSale(sold)
    local gold = sale.gold
    sale = nil
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Sale")
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Sale", EVENT_CARRIED_CURRENCY_UPDATE)
    if sold > 0 then
        local text = "Sold " .. ZO_CommaDelimitNumber(sold) .. (sold == 1 and " item" or " items")
        if gold > 0 then text = text .. " for " .. Amount(gold, "gold", GOLD_COLOR) end
        Say(JUNK_FEATURE, text .. ".")
    end
    if AtMerchant() and ME.Gear and ME.Gear.RetryMerchantRepair then ME.Gear:RetryMerchantRepair() end
end

local function SellNext(now)
    local item = sale.queue and table.remove(sale.queue, 1)
    if not item then return end
    sale.changed = now
    if ItemKey(item.slot) == item.key and not IsItemPlayerLocked(BAG_BACKPACK, item.slot) then
        ME:CallGame("SellInventoryItem", BAG_BACKPACK, item.slot, item.count)
    end
end

local function OnSaleTick()
    local now = GetFrameTimeMilliseconds()
    if AtMerchant() then SellNext(now) end
    local sold, left = CountSold(sale.items)
    if sold ~= sale.sold then
        sale.sold = sold
        sale.changed = now
    end
    local idle = now - sale.changed
    if idle >= SALE_IDLE_MS or (left == 0 and sale.gold > 0 and idle >= SALE_TICK_MS) then FinishSale(sold) end
end

local function OnSaleGold(_, currency, newAmount, oldAmount)
    if currency ~= CURT_MONEY or newAmount <= oldAmount then return end
    sale.gold = sale.gold + newAmount - oldAmount
    sale.changed = GetFrameTimeMilliseconds()
end

local function SellJunk(retried)
    if sale or (retried and not AtMerchant()) then return end
    local items, locked = JunkItems()
    if #locked > 0 and not retried then
        for i = 1, #locked do ME:CallGame("SetItemIsJunk", BAG_BACKPACK, locked[i], false) end
        zo_callLater(function() SellJunk(true) end, UNLOCK_MS)
        return
    end
    if #items == 0 then return end
    sale = { items = items, sold = 0, gold = 0, changed = GetFrameTimeMilliseconds() }
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Sale", EVENT_CARRIED_CURRENCY_UPDATE, OnSaleGold)
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Sale", SALE_TICK_MS, OnSaleTick)
    if #locked > 0 then
        sale.queue = ZO_ShallowTableCopy(items)
    else
        ME:CallGame("SellAllJunk")
    end
end

local function OnOpenStore()
    SellJunk(false)
end

--------------------------------------------------
-- Deposit
--------------------------------------------------
local function DepositAmount(currency, keep)
    local extra = GetCurrencyAmount(currency, CURRENCY_LOCATION_CHARACTER) - keep
    return math.min(extra, GetMaxCurrencyTransfer(currency, CURRENCY_LOCATION_CHARACTER, CURRENCY_LOCATION_BANK))
end

local function FinishDeposit()
    local parts = deposit.parts
    deposit = nil
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Deposit")
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Deposit", EVENT_CARRIED_CURRENCY_UPDATE)
    if #parts > 0 then Say(BANK_FEATURE, "Deposited " .. table.concat(parts, " and ") .. ".") end
end

local function NextDeposit()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Deposit")
    deposit.current = table.remove(deposit.queue, 1)
    local current = deposit.current
    if not current or (deposit.started and not IsBankOpen()) then
        FinishDeposit()
        return
    end
    local amount = DepositAmount(current.currency, current.keep)
    if amount <= 0 then
        NextDeposit()
        return
    end
    deposit.started = true
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Deposit", DEPOSIT_MS, NextDeposit)
    ME:CallGame("TransferCurrency", current.currency, amount, CURRENCY_LOCATION_CHARACTER, CURRENCY_LOCATION_BANK)
end

local function OnDeposited(_, currency, newAmount, oldAmount, reason)
    local current = deposit.current
    if not current or currency ~= current.currency or reason ~= CURRENCY_CHANGE_REASON_BANK_DEPOSIT then return end
    deposit.parts[#deposit.parts + 1] = Amount(oldAmount - newAmount, current.name, current.color)
    NextDeposit()
end

local function OnOpenBank(_, bankBag)
    if bankBag ~= BAG_BANK or deposit then return end
    local sv = SV()
    local queue = {}
    if sv.jbGold then
        queue[#queue + 1] = { currency = CURT_MONEY, keep = sv.jbKeepGold, name = "gold", color = GOLD_COLOR }
    end
    if sv.jbTelVar then
        queue[#queue + 1] = { currency = CURT_TELVAR_STONES, keep = 0, name = "Tel Var", color = TELVAR_COLOR }
    end
    deposit = { queue = queue, parts = {} }
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Deposit", EVENT_CARRIED_CURRENCY_UPDATE, OnDeposited)
    NextDeposit()
end

--------------------------------------------------
-- Apply
--------------------------------------------------
local function Watch(key, event, handler, on, ...)
    if on == (watching[key] == true) then return end
    watching[key] = on
    if not on then
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. key, event)
        return
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. key, event, handler)
    if select("#", ...) > 0 then EVENT_MANAGER:AddFilterForEvent(EVENT_NAME .. key, event, ...) end
end

function JunkBank:Refresh()
    local sv = SV()
    local on = sv.jbEnabled == true
    local marks = on and (sv.jbOrnate == true or sv.jbTrash == true)
    Watch("New", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnNewItem, marks,
        REGISTER_FILTER_BAG_ID, BAG_BACKPACK, REGISTER_FILTER_IS_NEW_ITEM, true)
    Watch("Trade", EVENT_TRADE_SUCCEEDED, OnTraded, marks)
    Watch("Store", EVENT_OPEN_STORE, OnOpenStore, on and sv.jbSell == true)
    Watch("Bank", EVENT_OPEN_BANK, OnOpenBank, on and (sv.jbGold == true or sv.jbTelVar == true))
end

--------------------------------------------------
-- Menu
--------------------------------------------------
local function ChecklistValues(choices)
    local sv = SV()
    local values = {}
    for i = 1, #choices do
        local key = choices[i].value
        if sv[key] then values[#values + 1] = key end
    end
    return values
end

local function SaveChecklist(choices, values)
    local sv = SV()
    local set = {}
    if type(values) == "table" then
        for i = 1, #values do set[values[i]] = true end
    end
    for i = 1, #choices do
        local key = choices[i].value
        sv[key] = set[key] == true
    end
    JunkBank:Refresh()
end

local function IsOff()
    return not SV().jbEnabled
end

function JunkBank:PageOption()
    return {
        type    = "submenu",
        name    = "Junk & Bank",
        tooltip = function()
            return "Sells your junk and deposits your gold and Tel Var for you.\n\n" .. ME:SavedTip(scope, "junkBank")
        end,
        options = {
            ME:CharacterOption(scope, "junkBank", function() JunkBank:Refresh() end),
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = DEFAULTS.jbEnabled,
                tooltip = "Takes care of your junk and your gold:\n" .. ME:Bullets({
                            "Marks loot as junk",
                            "Sells your junk at merchants",
                            "Deposits your gold and Tel Var",
                        }) .. "\n\n" .. ME:DefaultTip("No"),
                getFunc = function() return SV().jbEnabled end,
                setFunc = function(val)
                    SV().jbEnabled = val
                    JunkBank:Refresh()
                end,
            },
            { type = "header", name = "Junk" },
            {
                type     = "checklist",
                name     = "Mark as Junk",
                choices  = self.junkChoices,
                default  = { "jbOrnate", "jbTrash" },
                disabled = IsOff,
                details  = "Puts these in your junk when you loot them:\n" .. ME:Bullets({
                            "Ornate: gear that sells for extra gold",
                            "Trash: items only good for selling",
                        }) .. "\n\n" .. ME:TipWarn("Never touches locked items, stolen items or sets you haven't collected.")
                        .. "\n\nAlso skips set pieces you can still trade to your group.\n\n" .. ME:DefaultTip("Ornate, Trash"),
                getFunc  = function() return ChecklistValues(JunkBank.junkChoices) end,
                setFunc  = function(values) SaveChecklist(JunkBank.junkChoices, values) end,
            },
            {
                type     = "toggle",
                name     = "Sell at Merchants",
                preset   = "YES_NO",
                default  = DEFAULTS.jbSell,
                disabled = IsOff,
                tooltip  = "Sells everything in your junk when you talk to a merchant.\n\n"
                        .. "Console has no junk tab, so junk looks like your other items.\n\n"
                        .. ME:TipWarn("Only sells your junk. To keep something that's in your junk, lock it first.")
                        .. "\n\n" .. ME:DefaultTip("Yes"),
                getFunc  = function() return SV().jbSell end,
                setFunc  = function(val)
                    SV().jbSell = val
                    JunkBank:Refresh()
                end,
            },
            { type = "header", name = "Bank" },
            {
                type     = "dropdown",
                name     = "Gold to Keep on You",
                choices  = self.keepChoices,
                default  = DEFAULTS.jbKeepGold,
                disabled = function() return IsOff() or not SV().jbGold end,
                tooltip  = "How much gold stays on you when you open your bank. Anything above it is deposited.\n\n" .. ME:DefaultTip("10,000"),
                getFunc  = function() return SV().jbKeepGold end,
                setFunc  = function(val) SV().jbKeepGold = val end,
            },
            {
                type     = "checklist",
                name     = "Deposit",
                choices  = self.depositChoices,
                default  = { "jbGold", "jbTelVar" },
                disabled = IsOff,
                details  = "Deposits these when you open your bank:\n" .. ME:Bullets({
                            "Gold: anything above " .. ME:TipName("Gold to Keep on You"),
                            "Tel Var: all of it",
                        }) .. "\n\n" .. ME:TipWarn("Carrying less Tel Var lowers your Tel Var multiplier.") .. "\n\n" .. ME:DefaultTip("Gold, Tel Var"),
                getFunc  = function() return ChecklistValues(JunkBank.depositChoices) end,
                setFunc  = function(values) SaveChecklist(JunkBank.depositChoices, values) end,
            },
            {
                type     = "toggle",
                name     = "Show in Chat",
                preset   = "YES_NO",
                default  = DEFAULTS.jbChat,
                disabled = IsOff,
                tooltip  = "Tells you in chat what was sold and deposited.\n\n" .. ME:DefaultTip("Yes"),
                getFunc  = function() return SV().jbChat end,
                setFunc  = function(val) SV().jbChat = val end,
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function JunkBank:Init()
    self:Refresh()
end

function JunkBank:ResetSkipKeys()
    return scope:ResetSkipKeys()
end

function JunkBank:OnReset()
    scope:ResetCharacter()
    self:Refresh()
end

ME:RegisterFeature(JunkBank)
