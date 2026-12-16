-- Currencies: the amounts a character holds (design section 8.4). Banked and account-wide amounts are asked of the
-- game when shown, so only the character's are read here.
--
--   Currencies.FIRST, Currencies.LAST      the currency types (CURT_ITERATION_BEGIN, _END)
--   Currencies.Held(type) -> amount | nil  the played character's amount when the type is held by a character
--                                          (GetCurrencyPlayerStoredLocation, GetCurrencyAmount)
--   Currencies.OnChange(fn)                fn(type, amount) for a character-held amount, from the value the
--                                          event carries (EVENT_CURRENCY_UPDATE)
--   Currencies.Valid(type) -> true|false   a currency the game itself lists (IsCurrencyValid and
--                                          ShouldShowCurrencyInCurrencyPanel, as inventorywallet.lua:180)
--   Currencies.Name(type) -> text          its icon and name (GetCurrencyName), as the game writes a currency
--   Currencies.OfCharacter(type) -> true|false   held by each character (GetCurrencyPlayerStoredLocation); else
--                                          by the account
--   Currencies.Banked(type) -> amount      GetCurrencyAmount at the bank; 0 where the bank cannot hold it
--   Currencies.Account(type) -> amount     GetCurrencyAmount at the account
--   Currencies.Amount(n) -> text           ZO_CommaDelimitNumber
local AI = AllInventories
local Events = AI.Events

local Currencies = {}

Currencies.FIRST, Currencies.LAST = CURT_ITERATION_BEGIN, CURT_ITERATION_END

function Currencies.Held(currencyType)
  if GetCurrencyPlayerStoredLocation(currencyType) == CURRENCY_LOCATION_CHARACTER then
    return GetCurrencyAmount(currencyType, CURRENCY_LOCATION_CHARACTER)
  end
end

function Currencies.Valid(currencyType)
  return IsCurrencyValid(currencyType) and ShouldShowCurrencyInCurrencyPanel(currencyType)
end

function Currencies.Name(currencyType)
  return zo_iconTextFormat(GetCurrencyGamepadIcon(currencyType), 28, 28,
    zo_strformat(SI_CURRENCY_NAME_FORMAT, GetCurrencyName(currencyType, false, false)))
end

function Currencies.OfCharacter(currencyType)
  return GetCurrencyPlayerStoredLocation(currencyType) == CURRENCY_LOCATION_CHARACTER
end

function Currencies.Banked(currencyType)
  if CanCurrencyBeStoredInLocation(currencyType, CURRENCY_LOCATION_BANK) then
    return GetCurrencyAmount(currencyType, CURRENCY_LOCATION_BANK)
  end
  return 0
end

function Currencies.Account(currencyType)
  return GetCurrencyAmount(currencyType, CURRENCY_LOCATION_ACCOUNT)
end

function Currencies.Amount(n)
  return ZO_CommaDelimitNumber(n)
end

local handler = nil

local function OnUpdate(currencyType, location, amount)
  if location == CURRENCY_LOCATION_CHARACTER then
    handler(currencyType, amount)
  end
end

function Currencies.OnChange(fn)
  handler = fn
  Events.On("currency", EVENT_CURRENCY_UPDATE, OnUpdate)
end

AI.Currencies = Currencies
