local L = RaidTools.L
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("APShop")
local EVENT_MANAGER = RaidTools.Events("APShop", "APShop")
local NAME, DIALOG = "APShop", "APSHOP_CONFIRM"
local sv
local storeOpen = false

local function IdIn(...)
  local set = {}
  for _, id in ipairs({ ... }) do set[id] = true end
  return function(link) return set[GetItemLinkItemId(link)] == true end
end

-- порядок = приоритет покупки, если AP не хватает на всё
local ITEMS = {
  { key = "kit", name = "Ремонтный набор Сиродила", max = 200, default = 50,
    match = function(link) return GetItemLinkItemType(link) == ITEMTYPE_AVA_REPAIR end },
  { key = "camp", name = "Передовой лагерь", max = 40, default = 1, match = IdIn(29533, 29534, 29535) },
  { key = "stone", name = "Камень возврата в крепость", max = 40, default = 1,
    match = function(link) return GetItemLinkItemType(link) == ITEMTYPE_RECALL_STONE end },
  { key = "ram", name = "Таран", max = 40, default = 1,
    match = function(link)
      return GetItemLinkItemType(link) == ITEMTYPE_SIEGE
        and zo_strlower(GetItemLinkIcon(link)):find("ava_siege_weapon_004", 1, true) ~= nil
    end },
  { key = "ballista", name = "Баллиста (обычная)", max = 40, default = 2, match = IdIn(36567, 36568, 36569) },
}

local function Owned(item)
  local total = 0
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    local link = GetItemLink(BAG_BACKPACK, slot)
    if link ~= "" and item.match(link) then
      total = total + GetSlotStackSize(BAG_BACKPACK, slot)
    end
  end
  return total
end

-- товар лавки только за AP (без золота)
local function FindOffer(item)
  for i = 1, GetNumStoreItems() do
    local _, name, _, price, _, _, _, _, _, currency, cost = GetStoreEntryInfo(i)
    if price == 0 and currency == CURT_ALLIANCE_POINTS and cost > 0 and item.match(GetStoreItemLink(i)) then
      return i, cost, zo_strformat("<<C:1>>", name)
    end
  end
end

local function Damaged()
  local list = {}
  for slot = 0, GetBagSize(BAG_WORN) - 1 do
    if DoesItemHaveDurability(BAG_WORN, slot) and GetItemCondition(BAG_WORN, slot) < sv.threshold then
      table.insert(list, slot)
    end
  end
  return list
end

-- обычный набор (не кронный)
local function Kit()
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    if IsItemNonCrownRepairKit(BAG_BACKPACK, slot) then return slot end
  end
end

-- обычный заполненный камень душ; у кронного другой id (61080)
local SOUL_GEM_ID = 33271

local function SoulGem()
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    if GetItemLinkItemId(GetItemLink(BAG_BACKPACK, slot)) == SOUL_GEM_ID then return slot end
  end
end

local WEAPONS = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

local function Drained()
  for _, slot in ipairs(WEAPONS) do
    if IsItemChargeable(BAG_WORN, slot) then
      local charges, max = GetChargeInfoForItem(BAG_WORN, slot)
      if max > 0 and charges * 100 < max * sv.chargeThreshold then return slot end
    end
  end
end

-- по одному действию за раз: после него игра шлёт обновление слота, и проверка повторяется
local function Maintain()
  if IsUnitDead("player") then return end
  if sv.charge then
    local weapon, gem = Drained(), SoulGem()
    if weapon and gem then
      ChargeItemWithSoulGem(BAG_WORN, weapon, BAG_BACKPACK, gem)
      return
    end
  end
  -- наборы только вне боя
  if sv.repair == "kit" and not IsUnitInCombat("player") then
    local armor, kit = Damaged()[1], Kit()
    if armor and kit then RepairItemWithRepairKit(BAG_WORN, armor, BAG_BACKPACK, kit) end
  end
end

local pending = false
local function Schedule()
  if pending then return end
  pending = true
  zo_callLater(function()
    pending = false
    Maintain()
  end, 500)
end

local function BuildPlan()
  local plan = { buys = {}, lines = {}, ap = 0, isSiege = false }
  local money = GetCurrencyAmount(CURT_ALLIANCE_POINTS, CURRENCY_LOCATION_CHARACTER)
  local left = money - sv.reserve
  for _, item in ipairs(ITEMS) do
    local index, cost, name = FindOffer(item)
    if index then
      plan.isSiege = true
      local need = sv[item.key] - Owned(item)
      if need > 0 then
        local count = math.max(0, math.min(need, math.floor(left / cost)))
        if count > 0 then
          left = left - count * cost
          plan.ap = plan.ap + count * cost
          table.insert(plan.buys, { index = index, count = count })
          table.insert(plan.lines, string.format(L("%s: %d шт. = %d AP"), name, count, count * cost))
        end
        if count < need then
          table.insert(plan.lines, string.format(L("|cFF5555%s: не хватает AP на %d шт.|r"), name, need - count))
        end
      end
    elseif sv[item.key] > Owned(item) and plan.isSiege then
      table.insert(plan.lines, string.format(L("|c999999%s: нет в этой лавке за AP|r"), L(item.name)))
    end
  end
  plan.apLeft = money - plan.ap

  if sv.repair == "gold" and CanStoreRepair() and GetRepairAllCost() > 0 then
    plan.goldRepair = true
    table.insert(plan.lines, string.format(L("|cFFD700Починка всего у торговца: %d золота|r"), GetRepairAllCost()))
  end
  return plan
end

local function Execute()
  if not storeOpen then return end
  local plan = BuildPlan()

  if plan.goldRepair then RepairAll() end

  for n, buy in ipairs(plan.buys) do
    zo_callLater(function()
      if storeOpen then BuyStoreItem(buy.index, buy.count) end
    end, n * 400)
  end
  if plan.ap > 0 then d(string.format(L("AP Shop: заказ отправлен на %d AP"), plan.ap)) end
end

local function Offer()
  if not (storeOpen and sv.enabled) then return end
  local plan = BuildPlan()
  if not plan.isSiege or #plan.lines == 0 then return end
  local body = string.format(L("%s\n\nИтого: %d AP\nОстанется: %d AP"),
    table.concat(plan.lines, "\n"), plan.ap, plan.apLeft)
  ZO_Dialogs_ShowPlatformDialog(DIALOG, nil, { mainTextParams = { body } })
end

local function BuildMenu()
  local LAM = LibAddonMenu2
  LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "AP Shop" })
  local options = {
    { type = "checkbox", name = "Предлагать закупку у осадного торговца",
      getFunc = function() return sv.enabled end, setFunc = function(v) sv.enabled = v end },
    { type = "header", name = "Сколько держать в инвентаре" },
  }
  local function Slider(label, key, min, max, step)
    table.insert(options, { type = "slider", name = label, min = min, max = max, step = step,
      getFunc = function() return sv[key] end, setFunc = function(v) sv[key] = v end })
  end
  for _, item in ipairs(ITEMS) do Slider(item.name, item.key, 0, item.max, 1) end
  Slider("Не тратить последние AP", "reserve", 0, 100000, 1000)
  table.insert(options, { type = "header", name = "Починка надетой брони" })
  table.insert(options, { type = "dropdown", name = "Способ починки",
    choices = { "Не чинить", "Наборами из инвентаря, автоматически", "У торговца за ЗОЛОТО" },
    choicesValues = { "off", "kit", "gold" },
    getFunc = function() return sv.repair end, setFunc = function(v) sv.repair = v end })
  Slider("Чинить наборами, если прочность ниже, %", "threshold", 1, 100, 1)
  table.insert(options, { type = "header", name = "Зарядка оружия" })
  table.insert(options, { type = "checkbox", name = "Заряжать автоматически обычными камнями душ",
    getFunc = function() return sv.charge end, setFunc = function(v) sv.charge = v; Schedule() end })
  Slider("Заряжать, если заряд ниже, %", "chargeThreshold", 1, 100, 1)
  LAM:RegisterOptionControls(NAME .. "Panel", options)
end

-- /apshop: что продаёт открытая лавка (для диагностики)
local function Scan()
  for i = 1, GetNumStoreItems() do
    local _, name, _, price, _, _, _, _, _, currency, cost = GetStoreEntryInfo(i)
    local link = GetStoreItemLink(i)
    d(string.format(L("%s | id %d | тип %d | золото %d | валюта %d: %d"),
      name, GetItemLinkItemId(link), GetItemLinkItemType(link), price, currency, cost))
  end
end

local function OnLoaded(_, addon)
  if addon ~= NAME then return end
  EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

  local defaults = { enabled = true, reserve = 0, repair = "kit", threshold = 75,
    charge = true, chargeThreshold = 20 }
  for _, item in ipairs(ITEMS) do defaults[item.key] = item.default end
  sv = ZO_SavedVars:NewAccountWide("APShopSV", 1, nil, defaults)
  BuildMenu()
  SLASH_COMMANDS["/apshop"] = Scan

  ZO_Dialogs_RegisterCustomDialog(DIALOG, {
    gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
    title = { text = L("Купить расходники?") },
    mainText = { text = "<<1>>" },
    buttons = {
      { text = SI_DIALOG_CONFIRM, callback = Execute },
      { text = SI_DIALOG_CANCEL },
    },
  })

  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_OPEN_STORE, function()
    storeOpen = true
    zo_callLater(Offer, 300)
  end)
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CLOSE_STORE, function()
    storeOpen = false
    ZO_Dialogs_ReleaseDialog(DIALOG)
  end)

  for _, event in ipairs({ EVENT_INVENTORY_SINGLE_SLOT_UPDATE, EVENT_PLAYER_COMBAT_STATE,
    EVENT_PLAYER_ACTIVATED, EVENT_PLAYER_ALIVE }) do
    EVENT_MANAGER:RegisterForEvent(NAME .. "Auto", event, Schedule)
  end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
